"""Ambiente da Vila Tombo: brisa, mar da praia, cidade ao longe, bem-te-vi e passarada.
Estéreo, laço de 32 s montado em círculo (cauda volta para o começo)."""
import numpy as np
from dsp import *

S = 32.0


def place(track, x, at, gain, pan):
    n = track.shape[0]
    i = (n_(at) + np.arange(len(x))) % n
    track[i, 0] += x * gain * np.cos((pan + 1) * np.pi / 4)
    track[i, 1] += x * gain * np.sin((pan + 1) * np.pi / 4)


def note(f0, f1, s, bend=0.0, vib=0.0, rate=28):
    t = np.linspace(0, 1, n_(s))
    f = f0 + (f1 - f0) * t + bend * np.sin(np.pi * t)
    f = f * (1 + vib * np.sin(2 * np.pi * rate * t * s))
    y = tone(f) + .12 * tone(2 * f)
    return y * np.sin(np.pi * np.clip(t * 1.02, 0, 1)) ** .6


def bem_te_vi():
    """As três notas: "bem", "te", "viii"."""
    k = rng.uniform(.96, 1.05)
    return mix((note(2500 * k, 2900 * k, .16, 250), 1), (note(2700 * k, 2500 * k, .10), .8, .20), (note(3350 * k, 2550 * k, .36, 500, .02, 38), 1.1, .34))


def sparrow():
    y = []
    d = 0.0
    for _ in range(rng.integers(3, 8)):
        f = rng.uniform(3600, 5200)
        y.append((note(f, f * rng.uniform(.75, 1.2), rng.uniform(.04, .08), rng.uniform(-400, 600)), rng.uniform(.5, 1), d))
        d += rng.uniform(.09, .17)
    return mix(*y)


def trill():
    f = rng.uniform(4200, 5400)
    return note(f, f * .9, .7, 300, .09, rng.uniform(17, 24))


def far(x):
    return room(lp(x, 5200, 1), .9, .6, 5000)


def build():
    seed(1300)
    n = n_(S)
    out = np.zeros((n, 2))
    for ch in range(2):
        breeze = circ(noise(S, .9), band(140, 1500, 1.0))
        gust = circ(noise(S, 0), band(.03, .22, 2))
        gust = np.exp(gust / np.std(gust) * .38)
        leaves = circ(noise(S, 0), band(2600, 8000, 1.0)) * gust ** 1.8
        out[:, ch] += norm(breeze * gust) * .20 + norm(leaves) * .035
    city = norm(circ(noise(S, 1.6), band(60, 380, 1.5)))
    out += (city * .17)[:, None]
    # Mar: uma onda a cada ~8 s; quebra grave e recua em chiado.
    for at, g, pan in ((1.5, .9, -.5), (9.6, 1.0, -.3), (17.2, .8, -.6), (25.4, 1.0, -.4)):
        s = 7.5
        lift = points(s, [(0, 0), (2.4, 1), (3.2, .7), (s, 0)], 1.6)
        surf = norm(circ(noise(s, 1.0), band(180, 1500, 1.1))) * lift
        foam = norm(circ(noise(s, .2), band(1800, 7000, 1.0))) * points(s, [(0, 0), (2.5, .2), (3.6, 1), (s, 0)], 1.7)
        place(out, surf + foam * .35, at, .13 * g, pan)
    # Dois carros passando longe.
    for at, pan in ((4.0, -.6), (19.5, .7)):
        s = 6.0
        car = norm(circ(noise(s, 1.0), band(160, 900, 1.2))) * np.sin(np.linspace(0, np.pi, n_(s))) ** 3
        place(out, car, at, .11, pan)
    for at, pan, g in ((2.1, .5, .115), (3.4, .5, .10), (12.8, -.7, .06), (21.6, .3, .09), (22.8, .3, .075)):
        place(out, far(bem_te_vi()), at, g, pan)
    for _ in range(17):
        place(out, far(sparrow()), rng.uniform(0, S), rng.uniform(.02, .06), rng.uniform(-.9, .9))
    for _ in range(4):
        place(out, far(trill()), rng.uniform(0, S), rng.uniform(.015, .035), rng.uniform(-.9, .9))
    save_ogg("ambiente_cidade", finish(out, -27.0, loop=True), 3)
