"""Ambientes dos mapas novos (laços estéreo montados em círculo), reação da
torcida, zumbido no ouvido e passo na água."""
import numpy as np
from ambience import place, note, far
from body import voice
from dsp import *


def wind_bed(s, lo, hi, gust_db, color=.9, slow=(.03, .2)):
    """Vento: ruído filtrado com rajada. Cada canal com o próprio sopro."""
    n = n_(s)
    out = np.zeros((n, 2))
    shared = circ(noise(s, 0), band(slow[0], slow[1], 2))
    for ch in range(2):
        own = circ(noise(s, 0), band(slow[0], slow[1], 2))
        g = shared / np.std(shared) * .8 + own / np.std(own) * .5
        out[:, ch] = norm(circ(noise(s, color), band(lo, hi, 1.1))) * np.exp(g * gust_db / 8.7)
    return out, np.exp(shared / np.std(shared) * gust_db / 8.7)


def whistle_wind(s, freqs, gust):
    """Assobio do vento na quina: ruído muito estreito que sobe com a rajada."""
    y = np.zeros(n_(s))
    for f, g in freqs:
        x = circ(noise(s, 0), lambda q, f=f: 1 / (1 + ((q - f) / (f * .022)) ** 4))
        y += norm(x) * g
    return y * (gust / np.max(gust)) ** 2.2


def snow_wind():
    seed(1410)
    s = 30.0
    out, gust = wind_bed(s, 190, 1300, 4.2)
    out = norm(out) * .5
    howl = whistle_wind(s, ((430, .7), (610, 1.0), (905, .45)), gust)
    out[:, 0] += howl * .15
    out[:, 1] += np.roll(howl, n_(.021)) * .15
    # Flocos secos raspando: chiado fino que só aparece na rajada.
    for ch in range(2):
        out[:, ch] += norm(circ(noise(s, 0), band(4200, 11000, 1.4)) * (gust / np.max(gust)) ** 3) * .07
    save_ogg("ambiente_neve", finish(out, -27.0, loop=True), 3)


def cicada(s, f):
    t = t_(s)
    buzz = np.maximum(np.sin(2 * np.pi * 92 * t + 1.5 * np.sin(2 * np.pi * 3.1 * t)), 0) ** 3
    x = bp(noise(s), f * .86, f * 1.14, 2) + .5 * np.sin(2 * np.pi * f * t)
    return norm(x * buzz) * np.sin(np.linspace(0, np.pi, len(t))) ** .8


def caracara():
    """Gavião longe: grito rouco que cai."""
    f0 = rng.uniform(1500, 1750)
    x = note(f0, f0 * .72, .5, 160, .05, 31)
    return x * (1 + .5 * norm(lp(noise(.5), 400))[:len(x)])


def desert_wind():
    seed(1420)
    s = 32.0
    out, gust = wind_bed(s, 120, 800, 3.4)
    out = norm(out) * .5
    for ch in range(2):
        out[:, ch] += norm(circ(noise(s, 0), band(2600, 7500, 1.2)) * (gust / np.max(gust)) ** 2) * .10   # areia correndo
    for at, d, f, g, pan in ((1.0, 7.5, 4300, .034, -.7), (11.0, 9.0, 3900, .040, .6), (20.5, 8.0, 4600, .030, -.2)):
        place(out, cicada(d, f), at, g, pan)
    for at, g, pan in ((6.0, .07, .5), (6.9, .05, .5), (24.5, .055, -.6)):
        place(out, far(caracara()), at, g, pan)
    # Chocalho de bode ao longe.
    for at in (14.2, 14.55, 15.1, 28.0, 28.4):
        place(out, far(modal([1240, 1905, 2870], [.09, .06, .035], [1, .6, .4], .35)), at + rng.uniform(0, .1), .035, .8)
    save_ogg("ambiente_deserto", finish(out, -27.5, loop=True), 3)


def crowd(s, lo, hi, talk):
    """Multidão: ruído com formantes de vogal e fala em sílabas desencontradas."""
    n = n_(s)
    out = np.zeros((n, 2))
    for ch in range(2):
        for k in range(7):
            f1, f2 = rng.uniform(380, 780), rng.uniform(1000, 2100)
            x = circ(noise(s, .8), lambda f: resonances([(f1, 170, 1.0), (f2, 260, .55), (2700, 500, .18)], .02)(f) * band(lo, hi, 1.5)(f))
            syll = circ(noise(s, 0), band(1.8, 5.5, 2))
            out[:, ch] += x / np.std(x) * np.exp(syll / np.std(syll) * talk)
    return norm(out)


def arena_bed():
    seed(1430)
    s = 28.0
    out = crowd(s, 170, 4200, .45) * .5
    swell = circ(noise(s, 0), band(.04, .16, 2))
    out *= np.exp(swell / np.std(swell) * .22)[:, None]
    # Bateria da arquibancada, longe: surdo e caixa abafados.
    beat = 60 / 104
    for k in range(int(s / beat)):
        at = k * s / int(s / beat)
        place(out, far(sweep(105, 62, .3, .4) * decay(.3, .08, .002)), at, .10 if k % 2 else .16, -.35)
        for sub_at in (.5, .75):
            place(out, far(bp(noise(.08), 900, 4200) * decay(.08, .02, .0005) * .3), at + beat * sub_at, .06, -.35)
    for _ in range(9):
        place(out, far(whistle_call()), rng.uniform(0, s), rng.uniform(.02, .045), rng.uniform(-.9, .9))
    # Corneta de plástico.
    for at, f, d, pan in ((5.2, 233, .8, .7), (17.6, 233, .5, .7), (18.3, 233, 1.1, .7), (23.4, 262, .7, -.8)):
        t = t_(d)
        horn = sum(np.sin(2 * np.pi * f * k * t + k) / k ** .8 for k in range(1, 14)) * points(d, [(0, 0), (.04, 1), (d - .08, .9), (d, 0)])
        place(out, far(norm(horn)), at, .055, pan)
    save_ogg("ambiente_torcida", finish(out, -27.0, loop=True), 3)


def whistle_call():
    f = rng.uniform(1900, 2600)
    return np.concatenate([note(f, f * 1.35, .16, 100), np.zeros(n_(.05)), note(f * 1.3, f * .8, .34, 250)])


def cheer(i):
    """Vibração da torcida: "ôôÔÔ" que estoura e se desfaz em palma e assobio."""
    s = 3.4
    x = crowd(s, 260, 5200, .3)[:, 0]
    env = points(s, [(0, 0), (.22, .55), (.5, 1), (1.3, .75), (s, 0)], 1.3)
    y = x * env
    for _ in range(26):
        f = rng.uniform(210, 420)
        shout = norm(voice([(0, f), (.25, f * 1.35), (.9, f * .95)], [(0, "o"), (.35, "a"), (.9, "o")], 1.0, (6, 0)))
        y = mix(y, (shout, rng.uniform(.02, .06), rng.uniform(.05, .6)))
    claps = grains(2.6, 95, 1.6, lambda a: bp(rng.normal(size=n_(.02)), 900, 5200) * decay(.02, .004, .0003) * (.4 + a))
    y = mix(y, (norm(claps), .30, .5))
    for _ in range(3):
        y = mix(y, (whistle_call(), rng.uniform(.05, .10), rng.uniform(.4, 1.6)))
    return room(lp(y, 6500, 1), .9, .5, 4000)


def ringing():
    """Depois do estouro: agudo que bate consigo mesmo e abafado de concha."""
    s = 3.6
    t = t_(s)
    y = .8 * np.sin(2 * np.pi * 4150 * t) + .55 * np.sin(2 * np.pi * 4157.3 * t) + .22 * np.sin(2 * np.pi * 6230 * t)
    y *= points(s, [(0, 0), (.06, 1), (.8, .7), (s, 0)], 1.4)
    hush = norm(lp(noise(s, 1.2), 420)) * points(s, [(0, 0), (.1, 1), (1.4, .5), (s, 0)], 1.3)
    return mix((y, .30), (hush, .45))


def bubble(f, tau):
    t = t_(.09)
    fr = f * (1 + .9 * t / .09)
    return tone(fr) * decay(.09, tau, .002)


def water_step(i):
    slap = norm(bp(noise(.16, .4), 350, 5200)) * decay(.16, .028, .002)
    drops = grains(.32, 170, .10, lambda a: bubble(rng.uniform(700, 2600), .012) * (.3 + a))
    return mix((slap, .8), (norm(drops), .55, .02), (sweep(190, 95, .08, .5) * decay(.08, .02, .001), .5), (norm(bp(noise(.22), 1600, 8000)) * points(.22, [(0, 0), (.05, .7), (.22, 0)], 1.8), .28, .03))


def build():
    snow_wind()
    desert_wind()
    arena_bed()
    seed(1440)
    takes("torcida_vibra", 2, -17.5, cheer, ogg=True)
    seed(1450)
    takes("zumbido", 1, -24.0, lambda i: ringing(), ogg=True)
    seed(1460)
    takes("passo_water", 4, -20.0, lambda i: phone(room(water_step(i), .15, .08), .25), rate=32000)
