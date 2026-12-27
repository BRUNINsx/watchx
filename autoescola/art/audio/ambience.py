"""Ambientes em estéreo, laços montados em círculo (a cauda volta para o começo):
cidade de dia, passarada, noite e trânsito ao longe. E o trovão distante."""
import numpy as np
from dsp import *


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


def sabia():
    """Sabiá-laranjeira: frase flauteada, sem pressa."""
    y = []
    d = 0.0
    for _ in range(rng.integers(4, 7)):
        f = rng.choice([1750, 1980, 2230, 2360, 2650]) * rng.uniform(.98, 1.02)
        s = rng.uniform(.10, .24)
        y.append((note(f, f * rng.uniform(.88, 1.12), s, rng.uniform(-160, 220)), rng.uniform(.6, 1), d))
        d += s + rng.uniform(.02, .12)
    return mix(*y)


def far(x, bright=5200):
    return room(lp(x, bright, 1), .9, .6, 5000)


def bed(s, lo, hi, color, sway):
    """Ruído de fundo com balanço lento; cada canal com o próprio."""
    out = np.zeros((n_(s), 2))
    for ch in range(2):
        g = circ(noise(s, 0), band(.03, .25, 2))
        out[:, ch] = norm(circ(noise(s, color), band(lo, hi, 1.1)) * np.exp(g / np.std(g) * sway))
    return out


def day():
    """Rua de bairro: brisa nas folhas, cidade grave, alguém martelando longe."""
    seed(1300)
    s = 28.0
    out = bed(s, 150, 1500, .9, .30) * .16 + bed(s, 2600, 8000, 0, .6) * .03
    out += (norm(circ(noise(s, 1.6), band(60, 380, 1.5))) * .20)[:, None]
    for at in (5.0, 5.6, 6.2, 18.4, 19.0):
        place(out, far(modal([760, 1420, 2300], [.03, .02, .012], [1, .6, .4], .12), 2600), at, .035, .8)
    loop("amb_dia", -28.0, out, 2)


def birds():
    """Só os pássaros: o jogo soma ao fundo de dia e aumenta no amanhecer."""
    seed(1310)
    s = 31.0
    out = np.zeros((n_(s), 2))
    for at, pan, g in ((2.1, .5, .8), (3.4, .5, .7), (13.8, -.7, .45), (22.6, .3, .7), (23.8, .3, .55)):
        place(out, far(bem_te_vi()), at, g, pan)
    for at, pan, g in ((7.0, -.5, .5), (9.6, -.5, .45), (17.5, .7, .35), (27.2, -.3, .5)):
        place(out, far(sabia()), at, g, pan)
    for _ in range(20):
        place(out, far(sparrow()), rng.uniform(0, s), rng.uniform(.12, .38), rng.uniform(-.9, .9))
    loop("amb_passaros", -25.0, out, 2)


def night():
    """Grilos em dois coros, um sapo e um cachorro longe."""
    seed(1320)
    s = 26.0
    n = n_(s)
    t = np.arange(n) / SR
    out = bed(s, 80, 420, 1.5, .2) * .16
    for f, rate, duty, g, pan in ((4300, 3.0, .45, .10, -.7), (4720, 2.5, .40, .075, .6), (3650, 4.0, .35, .04, .1)):
        rate = round(rate * s) / s
        chirp = np.clip(np.sin(2 * np.pi * rate * t + rng.uniform(0, 6)) - (1 - 2 * duty), 0, None) ** .6
        pulse = .5 + .5 * np.sin(2 * np.pi * round(46 * s) / s * t)
        swell = circ(noise(s, 0), band(.05, .3, 2))
        x = np.sin(2 * np.pi * round(f * s) / s * t) * chirp * pulse * np.exp(swell / np.std(swell) * .25)
        place(out, norm(x), 0, g, pan)
    for at in (8.2, 8.75, 19.6):
        y = tone(points(.17, [(0, 520), (.05, 640), (.17, 380)])) + .6 * tone(points(.17, [(0, 1040), (.05, 1290), (.17, 760)]))
        place(out, far(drive(y, 2) * points(.17, [(0, 0), (.02, 1), (.17, 0)]), 1800), at, .035, .85)
    loop("amb_noite", -29.0, out, 2)


def traffic():
    """Avenida a uns quarteirões: ronco contínuo e passadas que vêm e vão."""
    seed(1330)
    s = 24.0
    out = bed(s, 70, 520, 1.3, .22) * .5
    for _ in range(11):
        d = rng.uniform(3.0, 5.5)
        lo = rng.uniform(140, 260)
        car = norm(bp(noise(d, .9), lo, lo * rng.uniform(3, 5), 1)) * np.sin(np.linspace(0, np.pi, n_(d))) ** 2.4
        a, b = rng.choice([-1, 1]) * np.array([.9, -.9])
        pan = np.linspace(a, b, len(car))
        i = (n_(rng.uniform(0, s)) + np.arange(len(car))) % len(out)
        g = rng.uniform(.10, .26)
        out[i, 0] += car * g * np.cos((pan + 1) * np.pi / 4)
        out[i, 1] += car * g * np.sin((pan + 1) * np.pi / 4)
    loop("amb_transito", -26.0, out, 2)


def thunder(i):
    s = 5.5
    roll = np.zeros(n_(s))
    at = 0.0
    for k in range(rng.integers(4, 7)):
        d = rng.uniform(1.0, 2.2)
        x = norm(lp(noise(d, 1.4), rng.uniform(150, 420))) * points(d, [(0, 0), (rng.uniform(.05, .3), 1), (d, 0)], 1.6)
        a = n_(at)
        m = min(len(x), len(roll) - a)
        roll[a:a + m] += x[:m] * rng.uniform(.4, 1) * np.exp(-at / 2.6)
        at += rng.uniform(.25, .8)
    return phone(room(norm(roll) * tail(len(roll), .4), 1.0, .4, 900), .45)


def build():
    day()
    birds()
    night()
    traffic()
    seed(1340)
    takes("trovao", 3, -21.0, thunder, 3)
