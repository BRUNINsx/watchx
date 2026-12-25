"""Laços contínuos: vento, pneu cantando, rolagem, lataria raspando, corpo
deslizando, Physics Gun. Moduladores também são periódicos."""
import numpy as np
from dsp import *


def lfo(n, cycles, depth, phase=0.0):
    return depth * np.sin(2 * np.pi * cycles * np.arange(n) / n + phase)


def slow(seconds, hz, depth):
    """Modulação aleatória lenta e periódica, centrada em 0."""
    m = circ(noise(seconds, 0.0), band(0.05, hz, 2))
    return m / (np.std(m) + 1e-9) * depth


def wind():
    s = 7.0
    base = circ(noise(s, 1.2), band(90, 900, 1.0))
    whistle = circ(noise(s, 0.0), resonances([(620, 60, 1), (930, 70, .7), (1420, 110, .5)], 0.0))
    air = circ(noise(s, 0.4), band(1500, 7000, 1.0))
    g1, g2 = np.exp(slow(s, 1.6, .28)), np.exp(slow(s, 1.1, .5))
    return norm(base) * g1 + norm(whistle) * .22 * g2 + norm(air) * .16 * g1 * g2


def squeal():
    """Borracha: gruda-solta por volta de 900 Hz, três sulcos quase afinados,
    aspereza de 40-70 Hz e chiado por cima."""
    s = 3.0
    n = n_(s)
    y = np.zeros(n)
    drift = slow(s, 5.0, 0.010) + slow(s, 24.0, 0.006)
    for f0, a in ((742, 1.0), (903, .8), (1118, .45)):
        cyc = round(f0 * s)
        phase = 2 * np.pi * cyc * np.arange(n) / n + np.cumsum(drift) * 2 * np.pi * f0 / SR
        phase -= (phase[-1] - phase[0] - 2 * np.pi * cyc * (n - 1) / n) * np.arange(n) / (n - 1)
        am = 1 + slow(s, 60.0, .30)
        y += a * am * (np.sin(phase) + .55 * np.sin(2 * phase + .4) + .30 * np.sin(3 * phase + 1.1) + .12 * np.sin(5 * phase))
    hiss = circ(noise(s, 0.0), band(1400, 6500, 1.5))
    y = norm(y) * (0.8 + slow(s, 7.0, .10)) + norm(hiss) * .28
    return circ(drive(y, 1.3), band(350, 9000, 1.5))


def roll():
    s = 4.0
    rumble = circ(noise(s, 1.0), band(70, 420, 1.5)) * (1 + slow(s, 14, .22))
    grit = circ(noise(s, 0.0), band(700, 3600, 1.0)) * np.abs(1 + slow(s, 90, .55))
    hum = circ(noise(s, 0.0), resonances([(178, 24, 1), (356, 40, .5)], 0.0))
    return norm(rumble) + norm(grit) * .30 + norm(hum) * .35


def scrape():
    """Chapa arrastando: ruído granulado excitando modos de lataria."""
    s = 2.6
    n = n_(s)
    grit = noise(s, 0.0) * np.maximum(0, 1 + slow(s, 140, .9)) ** 2
    peaks = [(f * rng.uniform(.96, 1.04), f * .035, a) for f, a in
             ((310, .8), (523, 1), (817, .9), (1240, 1), (1730, .8), (2480, .9), (3390, .6), (4700, .5))]
    y = circ(grit, resonances(peaks, 0.05))
    y = norm(y) * (1 + slow(s, 9, .30)) + norm(circ(noise(s, 1.0), band(90, 300))) * .3
    chirps = np.zeros(n)
    for _ in range(9):
        i = rng.integers(0, n)
        g = sweep(rng.uniform(1700, 2600), rng.uniform(2300, 3400), .09) * points(.09, [(0, 0), (.02, 1), (.09, 0)])
        chirps[(i + np.arange(len(g))) % n] += g * rng.uniform(.1, .3)
    return drive(y * .8 + chirps, 1.4)


def cloth():
    """Corpo ou sola deslizando no chão."""
    s = 2.0
    y = circ(noise(s, .5), band(350, 3800, 1.0)) * (1 + slow(s, 30, .35))
    return norm(y) + norm(circ(noise(s, 1.0), band(80, 260))) * .35


def gun_hold():
    """Physics Gun segurando: zumbido de campo com batimento e brilho."""
    s = 2.0
    n = n_(s)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for f, a in ((110, 1), (110.5, .8), (165, .55), (220, .5), (331, .3), (440.5, .2)):
        y += a * np.sin(2 * np.pi * f * t + 1.6 * np.sin(2 * np.pi * 7 * t) * (f / 220))
    shimmer = np.sin(2 * np.pi * 1760 * t + 5 * np.sin(2 * np.pi * 3.5 * t)) * (.5 + .5 * np.sin(2 * np.pi * 14 * t))
    air = norm(circ(noise(s, 0), band(2500, 6500))) * (.5 + .5 * np.sin(2 * np.pi * 7 * t))
    return circ(drive(norm(y), 2.6), lambda f: (np.clip(f, 90, 1500) / 90) ** .8) * .3 + shimmer * .10 + air * .07


def fire():
    s = 3.2
    n = n_(s)
    body = norm(circ(noise(s, 1.4), band(70, 700))) * (1 + slow(s, 8, .3))
    pops = np.zeros(n)
    for _ in range(46):
        g = click(rng.uniform(.002, .008), 900, 6000) * rng.uniform(.2, 1)
        pops[(rng.integers(0, n) + np.arange(len(g))) % n] += g
    return body + norm(pops) * .7


def build():
    for k, (name, make, level, rate) in enumerate((
            ("vento", wind, -20.0, 32000), ("pneu_cantando", squeal, -18.0, SR), ("rolagem", roll, -21.0, 32000),
            ("raspando", scrape, -17.0, SR), ("arrasto_corpo", cloth, -20.0, 32000),
            ("fisica_loop", gun_hold, -20.0, 32000), ("fogo_loop", fire, -20.0, 32000))):
        seed(300 + k)
        save_wav(name, finish(make(), level, loop=True), loop=True, rate=rate)
