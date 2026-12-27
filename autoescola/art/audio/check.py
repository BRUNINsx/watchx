"""Conferência dos sons sem ouvido: pico, nível, emenda dos laços, centro
espectral e uma folha de espectrogramas (só com --sheet). Sai com 1 se achar problema.
  python -I art/audio/check.py [filtro] [--sheet saida.png]"""
import glob
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
from dsp import OUT, SR, hp, loudness


def channels(path):
    """Vorbis: nº de canais no byte 11 do cabeçalho de identificação."""
    with open(path, "rb") as f:
        head = f.read(200)
    return head[head.index(b"\x01vorbis") + 11]


def read(path):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ar", str(SR), "-"], capture_output=True, check=True)
    return np.frombuffer(p.stdout, "<f4").astype(float).reshape(-1, channels(path))


def spectro(x, w=300, h=150):
    win = 1024
    hop = max((len(x) - win) // w, 32)
    frames = [x[i:i + win] for i in range(0, max(len(x) - win, 1), hop)][:w]
    s = np.array([np.abs(np.fft.rfft(np.pad(f, (0, win - len(f))) * np.hanning(win))) for f in frames]).T
    s = 20 * np.log10(s + 1e-5)
    # Eixo de frequência em escala log, 60 Hz a 18 kHz.
    fb = np.geomspace(60, 18000, h) / (SR / 2) * (s.shape[0] - 1)
    s = s[np.clip(fb.astype(int), 0, s.shape[0] - 1)][::-1]
    v = np.clip((s - s.max() + 75) / 75, 0, 1)
    rgb = np.stack([np.clip(v * 1.8, 0, 1), np.clip(v * 1.8 - .6, 0, 1), np.clip(.35 + v * .4 - v ** 3, 0, 1) * (v > .02)], -1)
    return Image.fromarray((rgb * 255).astype("uint8")).resize((w, h))


def wave(x, w=300, h=50):
    img = Image.new("RGB", (w, h), (20, 22, 27))
    d = ImageDraw.Draw(img)
    step = max(len(x) / w, 1)
    for i in range(w):
        seg = x[int(i * step):int((i + 1) * step) + 1]
        if len(seg):
            d.line([(i, h / 2 - seg.max() * h / 2), (i, h / 2 - seg.min() * h / 2)], fill=(255, 194, 26))
    return img


def seam(x):
    """Estalo na emenda: energia aguda nos 64 pontos em volta dela, comparada com a
    do trecho mais áspero do próprio laço. Até 1 = não dá para achar a emenda."""
    y = hp(np.concatenate([x, x, x]), 2500, 4)
    n = len(x)
    w = 64
    p = np.convolve(y ** 2, np.ones(w), "same")
    joint = np.max(p[2 * n - w:2 * n + w])
    rest = np.percentile(p[n + 2000:2 * n - 2000], 99.7)
    jump = abs(x[0] - x[-1]) / (np.max(np.abs(np.diff(x))) + 1e-9)
    return max(np.sqrt(joint / (rest + 1e-12)), jump)


def main():
    args = sys.argv[1:]
    sheet = args[args.index("--sheet") + 1] if "--sheet" in args else ""
    flt = args[0] if args and not args[0].startswith("--") else ""
    with open(os.path.join(OUT, "..", "..", "data", "sounds.json")) as f:
        loops = {os.path.basename(p) for d in json.load(f) if d.get("loop") for p in d["files"]}
    tiles = []
    bad = 0
    for p in sorted(p for p in glob.glob(OUT + "/*.ogg") if flt in os.path.basename(p)):
        full = read(p)
        x = full.mean(axis=1)
        name = os.path.basename(p)
        pk = 20 * np.log10(np.max(np.abs(full)) + 1e-9)
        spec = np.abs(np.fft.rfft(x)) ** 2
        f = np.fft.rfftfreq(len(x), 1 / SR)
        cen = np.sum(f * spec) / np.sum(spec)
        mid = np.sum(spec[(f > 300) & (f < 5000)]) / np.sum(spec)
        flags = []
        if pk > -0.3:
            flags.append("ESTOURA")
        if abs(np.mean(x)) > 0.01:
            flags.append("DC")
        if name in loops:
            worst = max(seam(full[:, c]) for c in range(full.shape[1]))
            flags.append(f"emenda {worst:.2f}")
            if worst > 1.1:
                flags.append("ESTALO")
        elif np.max(np.abs(full[-1])) > 0.02:
            flags.append("FIM-SECO")
        bad += any(s.isupper() for s in flags)
        print(f"{name:34s} {len(x) / SR:5.2f}s pico {pk:6.1f} nível {loudness(x):6.1f} centro {cen:6.0f} Hz  médio {mid * 100:3.0f}%  {' '.join(flags)}")
        tiles.append((name, x))
    if sheet and tiles:
        cols = 8
        rows = (len(tiles) + cols - 1) // cols
        img = Image.new("RGB", (cols * 310, rows * 225), (10, 11, 14))
        d = ImageDraw.Draw(img)
        for i, (name, x) in enumerate(tiles):
            ox, oy = (i % cols) * 310 + 5, (i // cols) * 225 + 4
            d.text((ox, oy), f"{name} {len(x) / SR:.2f}s", fill=(240, 240, 230))
            img.paste(wave(x), (ox, oy + 14))
            img.paste(spectro(x), (ox, oy + 66))
        img.save(sheet)
    print("problemas:", bad)
    sys.exit(1 if bad else 0)


main()
