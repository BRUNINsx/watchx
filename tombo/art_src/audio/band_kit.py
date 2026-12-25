"""Banda sintética: instrumentos e mesa de som das músicas. A faixa é montada em
círculo (a cauda do fim entra no começo), então o laço não tem emenda."""
import numpy as np
from dsp import *
from interface import hz, marimba


class Track:
    def __init__(self, bpm, bars, swing=0.0):
        self.step = 60.0 / bpm / 4
        self.bars = bars
        self.swing = swing
        self.n = int(round(bars * 16 * self.step * SR))
        self.buses = {}

    def at(self, bar, step):
        """Instante do passo; ímpares atrasam `swing` de passo."""
        s = step + (self.swing if int(step) % 2 else 0.0)
        return (bar * 16 + s) * self.step

    def add(self, bus, x, when, gain=1.0, pan=0.0, human=0.003):
        b = self.buses.setdefault(bus, np.zeros((self.n, 2)))
        i = (int((when + rng.normal(0, human)) * SR) + np.arange(len(x))) % self.n
        g = gain * rng.uniform(.93, 1.07)
        np.add.at(b[:, 0], i, x * g * np.cos((pan + 1) * np.pi / 4))
        np.add.at(b[:, 1], i, x * g * np.sin((pan + 1) * np.pi / 4))

    def mixdown(self, levels, sends, room_s=.55, wet=.30, glue=1.25):
        """levels: ganho por barramento, medido só onde ele está tocando (senão
        instrumento esparso sai altíssimo); sends: quanto vai para a sala."""
        dry = np.zeros((self.n, 2))
        send = np.zeros((self.n, 2))
        for name, b in self.buses.items():
            p = np.convolve(np.sum(b ** 2, 1), np.ones(882) / 882, "same")
            b = b / np.sqrt(np.mean(p[p > np.max(p) * .02])) * levels.get(name, .1)
            dry += b
            send += b * sends.get(name, 0.0)
        r = np.random.default_rng(5)
        m = n_(room_s)
        for ch in range(2):
            ir = r.normal(size=m) * np.exp(-np.arange(m) / SR / (room_s / 5))
            ir = signal.sosfilt(signal.butter(1, [260, 5200], "bandpass", fs=SR, output="sos"), ir)
            ir /= np.sqrt(np.sum(ir ** 2))
            pad = np.zeros(self.n)
            pad[:m] = ir
            dry[:, ch] += np.fft.irfft(np.fft.rfft(send[:, ch]) * np.fft.rfft(pad), self.n) * wet
        dry = dry / np.max(np.abs(dry))
        # Cola: leve saturação nos picos, circular por ser amostra a amostra.
        dry = np.tanh(dry * glue * 1.6) / np.tanh(glue * 1.6)
        # Equalização final: menos subgrave, mais presença (caixinha de celular).
        def master(f):
            f = np.maximum(f, 1)
            low = 1 / np.sqrt(1 + (170 / f) ** 2 * .6)
            high = 1 + .9 / np.sqrt(1 + (2600 / f) ** 3)
            return band(40, 17000, 2)(f) * low * high
        return np.stack([circ(dry[:, c], master) for c in range(2)], 1)


def pluck(f, s, bright=.5, damp=.996, body=()):
    """Corda dedilhada (Karplus-Strong), com corpo opcional."""
    n = n_(s)
    w = .5 * (1.0 - .55 * bright)
    p = SR / f - w            # o filtro da corda atrasa w amostra: compensa na afinação
    N = int(p)
    ex = rng.uniform(-1, 1, N)
    ex = lp(np.tile(ex, 2), 1200 + 9000 * bright, 1)[N:]
    buf = np.zeros(n + N + 2)
    buf[:N] = ex - np.mean(ex)
    # y[i] = damp * ((1-w) y[i-N] + w y[i-N-1]): filtro IIR puro.
    frac = p - N
    a = np.zeros(N + 3)
    a[0] = 1
    a[N] = -damp * (1 - w) * (1 - frac)
    a[N + 1] = -damp * (w * (1 - frac) + (1 - w) * frac)
    a[N + 2] = -damp * w * frac
    x = np.zeros(n)
    x[:N] = buf[:N]
    y = signal.lfilter([1], a, x)
    if body:
        y = y + sum(bp(y, fc * .85, fc * 1.18, 1) * g for fc, g in body)
    return norm(y) * tail(n)


def whistle(f0, f1, s, legato):
    """Assobio humano: seno com ataque deslizado, vibrato que cresce e sopro."""
    t = t_(s)
    f = f1 + (f0 - f1) * np.exp(-t / (.022 if legato else .008))
    f = f * (1 + .008 * np.clip(t / .25 - .4, 0, 1) * np.sin(2 * np.pi * 5.6 * t))
    e = points(s, [(0, 0), (.025, 1), (max(s - .06, .03), .8), (s, 0)])
    air = bp(rng.normal(size=len(t)), f1 * .8, min(f1 * 1.5, 9000), 1)
    return (tone(f) + .06 * tone(f * 2) + norm(air) * .10) * e


def bass(f, s, grit=.6):
    t = t_(s)
    e = np.exp(-t / (.28 + s * .4)) * points(s, [(0, 0), (.004, 1), (max(s - .03, .01), .9), (s, 0)])
    y = tone(np.full(len(t), f)) + .55 * tone(np.full(len(t), 2 * f), .3) * np.exp(-t / .16) + .30 * tone(np.full(len(t), 3 * f), .9) * np.exp(-t / .08)
    return drive(y * e, 1 + grit) + np.pad(click(.005, 500, 2600) * .10, (0, max(len(t) - n_(.009), 0)))[: len(t)]


def surdo(f=68, s=.5, tau=.17):
    return mix((sweep(f * 1.5, f, s, .25) * decay(s, tau, .002), 1), (norm(bp(noise(.05), 120, 1400)) * decay(.05, .010), .35), (modal([f * 2.3, f * 3.1], [.05, .03], [.5, .3], .2), .5))


def jingles(s=.10, g=1.0):
    x = norm(hp(noise(s), 5200)) * decay(s, s * .28, .0006)
    return (x + modal([6400, 7900, 9300, 11200], [.03, .025, .02, .015], [.4, .4, .3, .2], s)) * g


def pandeiro_thumb():
    return mix((modal([142, 268, 405], [.075, .035, .02], [1, .5, .3], .25, 6), 1), (jingles(.08), .22))


def pandeiro_slap():
    return mix((norm(bp(noise(.05), 700, 5200)) * decay(.05, .009, .0003), 1), (modal([610, 1080], [.016, .01], [1, .6], .06), .5), (jingles(.12), .6))


def tamborim():
    return mix((modal([780, 1330, 2050, 3300], [.030, .020, .012, .007], [1, .7, .5, .35], .12, 6), 1), (click(.002, 2000, 9000), .5))


def agogo(high):
    f = 1180 if high else 830
    return modal([f, f * 1.51, f * 2.68, f * 4.1], [.10, .06, .035, .02], [1, .6, .4, .2], .35)


def cuica(f0, f1, s):
    """Cuíca: pele friccionada, guinchando de f0 a f1."""
    t = np.linspace(0, 1, n_(s))
    f = f0 * (f1 / f0) ** (np.sin(t * np.pi / 2) ** 1.5) * (1 + .02 * np.sin(2 * np.pi * 27 * t * s))
    y = tone(f) + .5 * tone(f * 2, .6) + .3 * tone(f * 3, 1.1) + .12 * tone(f * 4)
    return bp(drive(y, 1.5), 300, 3800, 1) * np.sin(np.pi * np.clip(t, 0, 1)) ** .5


def shaker(s=.06, g=1.0):
    return norm(bp(noise(s), 3800, 11000)) * points(s, [(0, 0), (s * .35, 1), (s, 0)]) * g


def kick(f=52, punch=1.0):
    return mix((sweep(f * 3.6, f, .32, .22) * decay(.32, .10, .0008), 1), (click(.004, 1200, 6000), .35 * punch))


def clap():
    y = np.zeros(n_(.25))
    for d in (0, .009, .019, .028):
        x = norm(bp(noise(.03), 900, 4200)) * decay(.03, .005, .0002)
        y[n_(d):n_(d) + len(x)] += x
    x = norm(bp(noise(.2), 900, 5200)) * decay(.2, .035, .001)
    y[n_(.03):n_(.03) + len(x)] += x * .7
    return y
