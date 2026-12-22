"""Ear-proxy checks for rendered SFX WAVs (tools/sfx/render.ts output).

    python3 tools/sfx/analyze.py tools/sfx/.out

Per sound: duration, sample peak (dBFS), RMS over the loudest 50 ms, spectral
centroid, share of energy above 4 kHz, time to peak, attack time (first sample within 6 dB of peak; hitsounds must be < 3 ms), first/last sample (click
check). Flags menu sounds with harsh top end and any edge > -60 dBFS.
"""
import sys, wave, pathlib
import numpy as np

def load(p):
    with wave.open(str(p)) as w:
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768
    return x, sr

def db(v):
    return 20 * np.log10(max(v, 1e-9))

d = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).parent / ".out")
bad = 0
print(f"{'sound':15} {'dur s':>6} {'peak':>6} {'rms50':>6} {'cent Hz':>8} {'>4k %':>6} {'tpk ms':>6} {'t-6dB':>6} {'edges':>7}")
for p in sorted(d.glob("*.wav")):
    x, sr = load(p)
    peak = np.max(np.abs(x))
    win = int(0.05 * sr)
    c = np.convolve(x * x, np.ones(win) / win, mode="valid") if len(x) > win else np.array([np.mean(x * x)])
    rms = np.sqrt(np.max(c))
    S = np.abs(np.fft.rfft(x * np.hanning(len(x)), n=1 << int(np.ceil(np.log2(len(x)))))) ** 2
    f = np.fft.rfftfreq((len(S) - 1) * 2, 1 / sr)
    cent = float(np.sum(f * S) / np.sum(S))
    hi = float(np.sum(S[f > 4000]) / np.sum(S)) * 100
    tpk = np.argmax(np.abs(x)) / sr * 1000
    t6 = np.argmax(np.abs(x) >= peak * 0.5) / sr * 1000  # attack: first sample within 6 dB of peak
    edge = db(max(abs(x[0]), abs(x[-1])))
    name = p.stem
    flags = []
    if not name.startswith(("hit-", "click-")) and hi > 3:
        flags.append("HARSH")
    if edge > -60:
        flags.append("CLICK")
    if name.startswith(("hit-", "click-")) and t6 > 3:
        flags.append("SLOW-ATTACK")
    bad += len(flags)
    print(f"{name:15} {len(x)/sr:6.3f} {db(peak):6.1f} {db(rms):6.1f} {cent:8.0f} {hi:6.2f} {tpk:6.1f} {t6:6.1f} {edge:7.0f} {' '.join(flags)}")
sys.exit(1 if bad else 0)
