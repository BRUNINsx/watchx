"""Trilha original de "Noite de filme": 120 BPM, 33 compassos, 66 s. Tudo sintetizado aqui.

Gera assets/trilha.wav. Uso: python3 musica.py
"""
import numpy as np
from pathlib import Path
from scipy.signal import fftconvolve, butter, sosfilt
from scipy.io import wavfile

SR, BEAT, DUR = 48000, 0.5, 66.0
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


def bell(m, d=1.4):
    t, f = tt(d), hz(m)
    return (np.sin(2 * np.pi * f * t + 1.6 * np.sin(2 * np.pi * f * 3.01 * t) * np.exp(-t * 9))) * np.exp(-t * 4.2) * np.minimum(1, t / 0.002)


def pop(m, d=0.16):
    t = tt(d)
    return np.sin(2 * np.pi * np.cumsum(hz(m) * (1 + 0.9 * np.exp(-t * 60))) / SR) * np.exp(-t * 26)


def crash(d=2.2):
    t = tt(d)
    return filt(rng.standard_normal(len(t)), "high", 5200) * np.exp(-t * 2.4)


def pad(bus, t0, k, d, cut, g=0.085, oit=(0,)):
    for i, m in enumerate(CH[k]):
        for o in oit:
            add(bus, t0, saw(m + o, d, 7, 0.13, cut, a=0.02 if bus is duck else 0.25, r=0.06 if bus is duck else 0.35), g, (-1) ** (i + o // 12) * 0.7)


LEAD = [[(0, 76), (.75, 79), (1.5, 81), (2.5, 79), (3, 83)], [(0, 84), (.75, 83), (1.5, 81), (2.5, 79), (3, 76)],
        [(0, 79), (.75, 76), (1.5, 79), (2.5, 84), (3, 83)], [(0, 81), (.75, 83), (1.5, 79), (2.5, 74), (3, 76)]]
dry, wet, duck, drums = track(), track(), track(), track()
kicks = []


def bumbo(t, g=0.72, side=True):
    add(drums, t, kick(), g)
    if side:
        kicks.append(t)


def groove(t0, bars, cheio, cut, lead=True, k0=0):
    """compassos de drop: acordes, baixo em colcheias, bateria e melodia"""
    for b in range(bars):
        k, t = (k0 + b) % 4, t0 + b * 2
        pad(duck, t, k, 2.0, cut, 0.085 if cheio else 0.06, (0, 12) if cheio else (0,))
        for e in range(8):
            o = 12 if e in (3, 6) else 0
            add(duck, t + e * 0.25, saw(ROOT[k] - 12 + o, 0.23, 3, 0.04, 900 if cheio else 520), 0.34 if cheio else 0.28)
            add(duck, t + e * 0.25, np.sin(2 * np.pi * hz(ROOT[k] - 12) * tt(0.23)) * np.minimum(1, (0.23 - tt(0.23)) / 0.02), 0.28)
        for x in range(4):
            bumbo(t + x * 0.5, 0.72 if cheio else 0.55)
            if x % 2:
                add(drums, t + x * 0.5, clap(), 0.36 if cheio else 0.22)
            add(drums, t + x * 0.5 + 0.25, hat(0.09), 0.16, 0.25)
        for s in range(16):
            add(drums, t + s * 0.125, hat(), 0.045 + 0.04 * (s % 2), -0.25)
            if not cheio:
                add(wet, t + s * 0.125, pluck(CH[k][(s * 3) % 4] + 12 * (1 + (s // 3) % 2), bright=2600 + 1800 * np.sin(s)), 0.075, np.sin(s * 1.7) * 0.7)
        if lead:
            for x, m in LEAD[k]:
                add(wet, t + x * 0.5, saw(m, 0.36, 3, 0.07, 4800, r=0.12), 0.12, 0.1)
                add(wet, t + x * 0.5, bell(m + 12, 0.9), 0.045, -0.3)


# 0 a 8: piano e o motivo. A mesma frase volta em 60 s.
for bar, ch in ((0, 0), (1, 1), (2, 2), (30, 0), (31, 1), (32, 2)):
    for i, m in enumerate(CH[ch]):
        add(wet, bar * 2, piano(m - 12 if m > 60 else m), 0.10, rng.uniform(-0.4, 0.4))
    for b, m in MOTIF:
        add(wet, (bar * 4 + b) * BEAT, piano(m), 0.17, 0.2)
    pad(wet, bar * 2, ch, 2.1, 700, 0.045)
for t in (0.0, 1.0, 2.0):  # cada janela acende
    add(wet, t, bell(64 + int(t * 3.5), 1.6), 0.07, t - 1)
chuva = filt(rng.standard_normal((int(6.2 * SR), 2)), "band", [900, 7000]) * 0.012
dry[: len(chuva)] += chuva * np.minimum(1, (6.2 - np.arange(len(chuva)) / SR) / 0.6)[:, None]
a = int(60 * SR)
dry[a : a + len(chuva)] += (chuva * np.minimum(1, np.arange(len(chuva)) / SR / 0.8)[:, None])[: N - a]
add(wet, 6.0, impact(1.6), 0.22)
r = tt(1.72)
add(wet, 6.0, filt(rng.standard_normal(len(r)), "high", 1200) * (r / 1.72) ** 3, 0.22)
add(dry, 6.0, np.sin(2 * np.pi * np.cumsum(82 * 2 ** (r / 1.72 * 2.6)) / SR) * (r / 1.72) ** 3, 0.14)
for i in range(3):
    add(wet, 7 + i * 0.25, piano(69 + 3 * i, 1.0), 0.10)

# 8 a 22: marca e passeio pelo site
add(wet, 8, impact(), 0.8); add(wet, 8, crash(), 0.10)
groove(8, 1, True, 5000)
groove(10, 6, False, 2600, lead=False, k0=1)
for b in range(3, 7):
    for x, m in LEAD[(b + 2) % 4]:
        add(wet, 8 + b * 2 + x * 0.5, bell(m, 0.8), 0.07, 0.25)
for i in range(6):  # a câmera viaja e chega na batida
    add(wet, 10 + i * 2 - 0.34, whoosh(0.36), 0.20, (-1) ** i * 0.6)
for i in range(3):
    add(dry, 10.25 + i * 0.25, tick(), 0.12)
add(dry, 11.5, pop(76), 0.12); add(dry, 17.0, pop(79), 0.12)
for i in range(6):
    add(dry, 18.25 + i * 0.07, tick(), 0.08, 0.2)

# 22 a 24: respiro
pad(wet, 22, 1, 2.2, 1200, 0.10)
for b, m in MOTIF:
    add(wet, 22 + b * BEAT, piano(m), 0.16, 0.1)
add(wet, 23.6, whoosh(0.4), 0.22)

# 24 a 34: a sala. Cada estado da tela tem um som.
groove(24, 5, False, 1900, lead=False, k0=2)
for i, m in enumerate((69, 72, 76)):
    add(dry, 24 + i * 0.5, tick(), 0.16); add(wet, 24 + i * 0.5, pluck(m, 0.3, 3000), 0.08)
add(wet, 25.5, bell(81), 0.12); add(wet, 26.5, bell(84), 0.10); add(wet, 26.6, whoosh(0.5), 0.18)
add(wet, 27.0, bell(88), 0.10, -0.6); add(wet, 27.5, bell(91), 0.10, 0.6)
for i, m in enumerate((72, 76, 79, 84)):
    add(dry, 28 + i * 0.5, pop(m), 0.26, (-1) ** i * 0.4)
for i, m in enumerate((76, 74, 83)):
    add(wet, 30.5 + i * 0.5, bell(m, 0.9), 0.15); add(dry, 30.5 + i * 0.5, tick(), 0.2)
for i, m in enumerate((69, 76, 84)):
    add(wet, 32.5 + i * 0.5, bell(m, 1.6), 0.14, i - 1); add(wet, 32.5 + i * 0.5, bell(m + 7, 1.6), 0.07, i - 1)

# 34 a 36: contagem e silêncio
for i in range(3):
    add(wet, 34 + i * 0.5, impact(0.9), 0.32); add(dry, 34 + i * 0.5, bell(57, 0.5), 0.16)
r = tt(1.5)
add(wet, 34, filt(rng.standard_normal(len(r)), "high", 1500) * (r / 1.5) ** 3, 0.22)
for i in range(12):
    add(drums, 34.75 + i * 0.0625, clap(), 0.05 + 0.02 * i)

# 36 a 56: o drop inteiro
add(wet, 36, impact(), 0.85); add(wet, 36, crash(), 0.13); add(wet, 40, crash(), 0.08); add(wet, 40, impact(2.0), 0.35)
groove(36, 10, True, 5600)
for t in (44, 46, 48):
    add(wet, t - 0.34, whoosh(0.36), 0.20, 0.5)
for i in range(8):
    add(wet, 50 + i * 0.5 - 0.2, whoosh(0.2), 0.16, (-1) ** i * 0.6); add(wet, 50 + i * 0.5, bell(76 + [0, 3, 5, 7, 8, 10, 12, 15][i], 0.5), 0.06)
r = tt(1.95)
add(wet, 54, filt(rng.standard_normal(len(r)), "high", 1400) * (r / 1.95) ** 3, 0.20)

# 56 a 60: a marca, em meio tempo
add(wet, 56, impact(), 0.85); add(wet, 56, crash(), 0.12)
for b, k in ((0, 0), (1, 1)):
    pad(duck, 56 + b * 2, k, 2.1, 3600 - 1500 * b, 0.085, (0, 12))
    add(duck, 56 + b * 2, saw(ROOT[k] - 12, 2.0, 3, 0.05, 500, r=0.3), 0.40)
    for x in (0, 2.5):
        bumbo(56 + b * 2 + x * 0.5, 0.6)
    add(drums, 57 + b * 2, clap(), 0.35)
    for x, m in LEAD[k]:
        add(wet, 56 + b * 2 + x * 0.5, piano(m, 1.6), 0.13, 0.1)
add(wet, 64.0, piano(81, 2.0), 0.14)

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
for a, b in ((7.75, 8.0), (35.5, 36.0)):  # silêncio antes de cada impacto
    g = (T > a) & (T < b)
    mix[g] *= np.maximum(0, 1 - (T[g] - a) / 0.05)[:, None]
mix = filt(mix, "high", 28)
mix = np.tanh(mix * 1.05)
mix *= np.minimum(1, (DUR - T) / 1.2)[:, None]
mix *= 0.875 / np.abs(mix).max()
wavfile.write(A / "trilha.wav", SR, (mix * 32767).astype(np.int16))
print("ok", mix.shape, "pico", np.abs(mix).max())
