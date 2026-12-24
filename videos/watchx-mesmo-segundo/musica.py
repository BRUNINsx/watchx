"""Trilha original de "O mesmo segundo": 120 BPM, 17 compassos, 34 s. Tudo sintetizado aqui.

Gera assets/trilha.wav e assets/espectro.png (o espectrograma da própria trilha, que vira a cena C).
Uso: python3 musica.py
"""
import numpy as np
from pathlib import Path
from scipy.signal import fftconvolve, butter, sosfilt, stft
from scipy.io import wavfile
from PIL import Image

SR, BEAT, DUR = 48000, 0.5, 34.0
N = int(SR * DUR)
rng = np.random.default_rng(7)
A = Path(__file__).parent / "assets"
hz = lambda m: 440 * 2 ** ((m - 69) / 12)


def track():
    return np.zeros((N, 2))


def add(bus, t, s, g=1.0, pan=0.0):
    i = int(round(t * SR))
    if i >= N:
        return
    s = s[: N - i]
    bus[i : i + len(s), 0] += s * g * np.sqrt((1 - pan) / 2)
    bus[i : i + len(s), 1] += s * g * np.sqrt((1 + pan) / 2)


def filt(x, kind, fc, order=2):
    return sosfilt(butter(order, fc, kind, fs=SR, output="sos"), x, axis=0)


def tt(d):
    return np.arange(int(d * SR)) / SR


def piano(m, d=2.6):
    t, f = tt(d), hz(m)
    s = sum(np.sin(2 * np.pi * f * k * np.sqrt(1 + 4e-4 * k * k) * t) * np.exp(-t * (1.1 + 0.75 * k)) / k ** 1.35 for k in range(1, 9))
    return s * np.minimum(1, t / 0.004) * np.minimum(1, (d - t) / 0.05)


def saw(m, d, voices=5, det=0.10, cut=4000, a=0.01, r=0.08):
    t, s = tt(d), 0
    for v in np.linspace(-1, 1, voices):
        s = s + 2 * ((hz(m + v * det) * t + rng.random()) % 1) - 1
    s = filt(s / voices, "low", cut)
    return s * np.minimum(1, t / a) * np.minimum(1, np.maximum(0, d - t) / r)


def pluck(m, d=0.35, bright=5000):
    t = tt(d)
    return filt(2 * ((hz(m) * t) % 1) - 1, "low", bright) * np.exp(-t * 11) * np.minimum(1, t / 0.002)


def kick():
    t = tt(0.42)
    ph = 2 * np.pi * np.cumsum(47 + 130 * np.exp(-t * 34)) / SR
    return np.tanh(1.7 * np.sin(ph)) * np.exp(-t * 8) + 0.25 * rng.standard_normal(len(t)) * np.exp(-t * 400)


def clap():
    t = tt(0.3)
    e = sum(np.where(t > o, np.exp(-(t - o) * 90), 0) for o in (0, 0.011, 0.022)) + 0.6 * np.exp(-t * 17)
    return filt(rng.standard_normal(len(t)), "band", [900, 5200]) * e


def hat(d=0.05):
    t = tt(d * 4)
    return filt(rng.standard_normal(len(t)), "high", 8000) * np.exp(-t / d * 2)


def impact(d=2.8):
    t = tt(d)
    b = np.sin(2 * np.pi * np.cumsum(30 + 55 * np.exp(-t * 7)) / SR) * np.exp(-t * 1.9)
    return np.tanh(1.8 * b) + 0.5 * filt(rng.standard_normal(len(t)), "low", 2600) * np.exp(-t * 4.5)


def whoosh(d=0.4):
    t = tt(d)
    return filt(rng.standard_normal(len(t)), "band", [500, 4200]) * (t / d) ** 2.5 * np.minimum(1, (d - t) / 0.012)


def tick():
    t = tt(0.03)
    return filt(rng.standard_normal(len(t)), "band", [1800, 6500]) * np.exp(-t * 190)


CH = [(57, 60, 64, 71), (53, 57, 60, 64), (48, 55, 64, 67), (55, 59, 62, 69)]  # Am9 Fmaj7 C G(add9)
ROOT = [45, 41, 48, 43]
MOTIF = [(0, 76), (1, 79), (1.5, 81), (3, 76)]
dry, wet, duck, drums = track(), track(), track(), track()

# A e H: piano sozinho, o mesmo motivo abre e fecha
for bar, ch in ((0, 0), (1, 1), (15, 0), (16, 2)):
    for m in CH[ch]:
        add(wet, bar * 2 + 0.0, piano(m - 12 if m > 60 else m), 0.10, rng.uniform(-0.4, 0.4))
    for b, m in MOTIF:
        add(wet, (bar * 4 + b) * BEAT, piano(m), 0.17, 0.2)
for txt, t0, dt in (("Você tá aí?", 0.25, 0.09), ("Tô. Só que longe.", 2.0, 0.075), ("Tá aí?", 30.25, 0.10), ("Tô.", 32.0, 0.12)):
    for i, c in enumerate(txt):
        if c != " ":
            add(dry, t0 + i * dt, tick(), 0.10 * rng.uniform(0.7, 1), rng.uniform(-0.3, 0.3))

# B: pulso + pad.  C: arpejo que abre, caixa acelerando, subida
for bar in range(2, 6):
    c = CH[bar % 4]
    for i, m in enumerate(c):
        add(wet, bar * 2, saw(m, 2.05, cut=700 + 500 * (bar - 2), a=0.25, r=0.3), 0.085, (-1) ** i * 0.5)
    for e in range(8):
        add(dry, bar * 2 + e * 0.25, saw(ROOT[bar % 4] - 12, 0.22, 3, 0.05, 300 + 120 * (bar - 2)), 0.30)
    for b in (0, 0.5) if bar < 4 else (0, 1, 2, 3):
        add(drums, bar * 2 + b * BEAT, kick(), 0.35 if bar < 4 else 0.45)
    for b, m in MOTIF:
        add(wet, (bar * 4 + b) * BEAT, piano(m), 0.13, -0.2)
for s in range(int(3.75 / 0.125)):
    t = 8 + s * 0.125
    add(wet, t, pluck(CH[(4 + s // 16) % 4][s % 4] + 12 * (1 + (s // 4) % 2), bright=900 + 6000 * (s / 30) ** 2), 0.09 + 0.08 * s / 30, np.sin(s))
t = 10.0
while t < 11.7:
    step = 0.25 if t < 11 else 0.125 if t < 11.5 else 0.0625
    add(drums, t, clap(), 0.10 + 0.22 * (t - 10) / 1.75)
    t += step
r = tt(3.72)
add(wet, 8.0, filt(rng.standard_normal(len(r)), "high", 1500) * (r / 3.72) ** 3, 0.20)
add(dry, 8.0, np.sin(2 * np.pi * np.cumsum(110 * 2 ** (r / 3.72 * 2.5)) / SR) * (r / 3.72) ** 3, 0.12)

# D, E, F: o drop (12 a 26 s)
LEAD = [[(0, 76), (.75, 79), (1.5, 81), (2.5, 79), (3, 83)], [(0, 84), (.75, 83), (1.5, 81), (2.5, 79), (3, 76)],
        [(0, 79), (.75, 76), (1.5, 79), (2.5, 84), (3, 83)], [(0, 81), (.75, 83), (1.5, 79), (2.5, 74), (3, 76)]]
kicks = []
for bar in range(6, 13):
    k = (bar - 6) % 4
    for i, m in enumerate(CH[k]):
        for o in (0, 12):
            add(duck, bar * 2, saw(m + o, 2.0, 7, 0.14, 5200, a=0.004, r=0.03), 0.085, (-1) ** (i + o // 12) * 0.75)
    for e in range(8):
        add(duck, bar * 2 + e * 0.25, saw(ROOT[k] - 12, 0.24, 3, 0.04, 900), 0.36)
        add(duck, bar * 2 + e * 0.25, np.sin(2 * np.pi * hz(ROOT[k] - 12) * tt(0.23)) * np.minimum(1, (0.23 - tt(0.23)) / 0.02), 0.30)
    for b, m in LEAD[k]:
        add(wet, (bar * 4 + b) * BEAT, saw(m, 0.36, 3, 0.07, 4800, r=0.12), 0.12, 0.1)
        add(wet, (bar * 4 + b) * BEAT, piano(m + 12, 1.2), 0.05, -0.3)
    for b in range(4):
        kicks.append((bar * 4 + b) * BEAT)
        add(drums, kicks[-1], kick(), 0.72)
        if b % 2:
            add(drums, kicks[-1], clap(), 0.36)
        add(drums, kicks[-1] + 0.25, hat(0.09), 0.17, 0.25)
    for s in range(16):
        add(drums, bar * 2 + s * 0.125, hat(), 0.05 + 0.04 * (s % 2), -0.25)
for i in range(8):  # cada mundo entra com um sopro
    add(wet, 14 + i - 0.30, whoosh(0.30), 0.16, (-1) ** i * 0.5)
for t, g in ((12, 0.75), (14, 0.35), (22, 0.45), (26, 0.80)):
    add(wet, t, impact(), g)
add(wet, 25.2, whoosh(0.8), 0.35)

# G: a marca, em meio tempo
for bar, k in ((13, 0), (14, 1)):
    for i, m in enumerate(CH[k]):
        for o in (0, 12):
            add(duck, bar * 2, saw(m + o, 2.1, 7, 0.12, 3600 - 1500 * (bar - 13), a=0.005, r=0.4), 0.085, (-1) ** i * 0.8)
    add(duck, bar * 2, saw(ROOT[k] - 12, 2.0, 3, 0.05, 500, r=0.3), 0.40)
    for b in (0, 2.5):
        add(drums, (bar * 4 + b) * BEAT, kick(), 0.6)
    add(drums, (bar * 4 + 2) * BEAT, clap(), 0.35)
    for b, m in MOTIF:
        add(wet, (bar * 4 + b) * BEAT, piano(m + 12), 0.13, 0.2)

env = np.ones(N)  # sidechain
T = np.arange(N) / SR
for k in kicks:
    i = int(k * SR); j = min(N, i + int(0.3 * SR))
    env[i:j] = np.minimum(env[i:j], 0.22 + 0.78 * ((T[i:j] - k) / 0.3) ** 0.8)
duck *= env[:, None]
ir = rng.standard_normal((int(2.4 * SR), 2)) * np.exp(-np.arange(int(2.4 * SR)) / SR * 2.9)[:, None]
ir = filt(filt(ir, "low", 6000), "high", 250); ir /= np.sqrt((ir ** 2).sum(0))
send = wet + 0.22 * duck
rev = np.stack([fftconvolve(send[:, c], ir[:, c])[:N] for c in (0, 1)], 1)
mix = dry + wet + duck + drums + 0.42 * rev
gap = (T > 11.76) & (T < 12.0)  # o silêncio de meio tempo antes do drop
mix[gap] *= np.maximum(0, 1 - (T[gap] - 11.76) / 0.05)[:, None]
mix = filt(mix, "high", 28)
mix = np.tanh(mix * 1.05)
mix *= np.minimum(1, (DUR - T) / 0.9)[:, None]
mix *= 0.89 / np.abs(mix).max()
wavfile.write(A / "trilha.wav", SR, (mix * 32767).astype(np.int16))

# espectrograma: x = tempo (8 colunas/s... 1024 no total), y = 256 bandas log de 40 Hz a 12 kHz
f, tm, Z = stft(mix.mean(1), SR, nperseg=8192, noverlap=8192 - 1024)
db = 20 * np.log10(np.abs(Z) + 1e-7)
fq = np.geomspace(40, 12000, 256); tq = np.linspace(0, DUR, 1024, endpoint=False)
fi = np.clip(np.searchsorted(f, fq), 0, len(f) - 1); ti = np.clip(np.searchsorted(tm, tq), 0, len(tm) - 1)
img = np.clip((db[np.ix_(fi, ti)] + 90) / 65, 0, 1)
Image.fromarray((img * 255).astype(np.uint8)).save(A / "espectro.png")
print("ok", mix.shape, "pico", np.abs(mix).max())
