"""Conferência dos sons sem ouvido: pico, nível, emenda dos laços, centro
espectral e uma folha de espectrogramas. Uso:
  python -I check.py [filtro] [--sheet saida.png]"""
import glob
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from PIL import Image, ImageDraw
from dsp import OUT, SR, loudness


def read(path):
    p = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ar", str(SR), "-ac", "1", "-"], capture_output=True, check=True)
    return np.frombuffer(p.stdout, "<f4").astype(float)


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


def main():
    args = [a for a in sys.argv[1:]]
    sheet = args[args.index("--sheet") + 1] if "--sheet" in args else ""
    flt = args[0] if args and not args[0].startswith("--") else ""
    paths = sorted(p for p in glob.glob(OUT + "/*.*") if p.endswith((".wav", ".ogg")) and flt in os.path.basename(p))
    tiles = []
    bad = 0
    for p in paths:
        x = read(p)
        name = os.path.basename(p)
        pk = 20 * np.log10(np.max(np.abs(x)) + 1e-9)
        spec = np.abs(np.fft.rfft(x)) ** 2
        f = np.fft.rfftfreq(len(x), 1 / SR)
        cen = np.sum(f * spec) / np.sum(spec)
        mid = np.sum(spec[(f > 300) & (f < 5000)]) / np.sum(spec)
        flags = []
        if pk > -0.3:
            flags.append("CLIP")
        if abs(np.mean(x)) > 0.01:
            flags.append("DC")
        with open(p, "rb") as fh:
            loop = b"smpl" in fh.read(200) or name.startswith(("musica", "ambiente"))
        if loop:
            # Salto na emenda comparado ao maior salto normal entre amostras.
            jump = abs(x[0] - x[-1]) / (np.max(np.abs(np.diff(x))) + 1e-9)
            flags.append(f"laço {jump:.2f}")
            if jump > 1.02:
                flags.append("CLIQUE")
        elif abs(x[-1]) > 0.02:
            flags.append("FIM-SECO")
        bad += any(s.isupper() for s in flags)
        print(f"{name:34s} {len(x) / SR:5.2f}s pico {pk:6.1f} nível {loudness(x):6.1f} centro {cen:6.0f} Hz  médio {mid * 100:3.0f}%  {' '.join(flags)}")
        tiles.append((name, x))
    if sheet and tiles:
        cols = 5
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


main()
