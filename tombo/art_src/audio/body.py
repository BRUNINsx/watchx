"""Corpo do personagem: cartunesco e seco, sem nada molhado. Quedas, "crec",
pulo, rolamento, agarrar, vozes sintéticas de susto."""
import numpy as np
from dsp import *


def whoosh(seconds, lo, hi, peak_at=.4, shape=1.6, color=.4):
    """Ar passando: ruído com banda que sobe e desce junto com o volume."""
    t = np.linspace(0, 1, n_(seconds))
    e = np.where(t < peak_at, (t / peak_at) ** shape, ((1 - t) / (1 - peak_at)) ** (shape * 1.1))
    x = noise(seconds, color)[: len(t)]
    return norm(hp(lp_env(x, lo + (hi - lo) * e, .12), lo * .5)) * e


def cloth(seconds=.12, g=1.0):
    return norm(bp(noise(seconds, .5), 500, 5200)) * points(seconds, [(0, 0), (.006, 1), (seconds * .4, .35), (seconds, 0)]) * g


def body_soft(i):
    f = rng.uniform(120, 155)
    tok = modal([f * 2.6, f * 4.1], [.03, .018], [1, .6], .12, 10)
    return mix((sweep(f * 1.5, f * .55, .18, .5) * decay(.18, .04), 1), (cloth(.14), .55), (tok, .4), (cloth(.10), .25, rng.uniform(.07, .11)))


def body_hard(i):
    """Tombo cheio: baque, "poc" oco de boneco e um rebote."""
    f = rng.uniform(105, 135)
    thud = sweep(f * 2.0, f * .45, .26, .45) * decay(.26, .06)
    poc = modal([f * 3.1, f * 4.9, f * 7.6], [.04, .024, .012], [1, .7, .4], .16, 16)
    hit = norm(bp(noise(.08), 300, 5200)) * decay(.08, .012, .0004)
    y = mix((thud, 1.2), (poc, .75), (hit, .7), (cloth(.18), .5), (thud * .45, 1, .15), (poc * .3, 1, .152))
    return room(drive(norm(y), 1.6), .15, .1)


def crack(i):
    """"Crec" de desenho: dois a quatro estalos secos subindo de tom."""
    y = np.zeros(n_(.32))
    t = 0.0
    f = rng.uniform(620, 820)
    count = rng.integers(3, 5)
    for k in range(count):
        snap = mix((modal([f, f * 1.9, f * 3.1], [.010, .007, .004], [1, .8, .6], .05, 20), 1), (click(.003, 1500, 9000), .9))
        a = n_(t)
        y[a:a + len(snap)] += snap[: len(y) - a] * (.6 + .4 * (k == count - 1))
        t += rng.uniform(.022, .048)
        f *= rng.uniform(1.12, 1.3)
    return room(norm(y), .1, .08, 7000)


def jump(i):
    return mix((whoosh(.24, 350, 2600, .3), .8), (cloth(.10), .5), (sweep(170, 300, .10) * decay(.10, .03, .006), .25))


def spin(i):
    return mix((whoosh(.24, 400, 3400, .45), .8), (whoosh(.26, 400, 2800, .45), .7, .17), (cloth(.12), .2, .02))


def tuck(i):
    """Rolamento: três contatos macios em sequência."""
    y = [(cloth(.42), .35)]
    for k, d in enumerate((0, .11, .23)):
        y.append((sweep(150, 80, .12, .6) * decay(.12, .035, .004), .9 - .2 * k, d))
        y.append((cloth(.13), .6 - .1 * k, d))
    return mix(*y)


def slide(i):
    s = .6
    y = norm(bp(noise(s, .4), 450, 4600)) * points(s, [(0, 0), (.03, 1), (.25, .6), (s, 0)], 1.2)
    return mix((y, 1), (sweep(120, 70, .12) * decay(.12, .03), .5))


def grab(i):
    """Mão batendo na borda e segurando."""
    slap = norm(bp(noise(.06), 700, 6500)) * decay(.06, .009, .0003)
    return room(mix((slap, 1), (modal([330, 560], [.022, .014], [1, .6], .08, 8), .6), (slap * .55, 1, rng.uniform(.03, .05)), (cloth(.14), .35, .06)), .12, .08)


def climb(i):
    return mix((cloth(.20), .7), (norm(bp(noise(.09, .3), 600, 5000)) * decay(.09, .02, .006), .6, .08), (cloth(.16), .5, .17), (sweep(130, 80, .1) * decay(.1, .025), .5, .19))


def throw(i):
    """Arremessado: rajada larga com queda de tom."""
    return mix((whoosh(.62, 260, 3600, .22, 1.3, .6), 1), (whoosh(.5, 900, 6500, .18, 1.8, .1), .3), (sweep(210, 110, .3) * points(.3, [(0, 0), (.05, 1), (.3, 0)]), .22))


def voice(pitch, vowels, rasp=.25, vib=(5.5, .02)):
    """Voz de boneco por formantes. pitch: [(t, Hz)]; vowels: [(t, vogal)]."""
    table = dict(a=(780, 1250, 2550, 3400), o=(480, 870, 2450, 3300), e=(480, 1850, 2600, 3500), i=(310, 2250, 2950, 3600), u=(340, 760, 2300, 3200))
    s = pitch[-1][0]
    t = t_(s)
    f = np.interp(t, [p[0] for p in pitch], [p[1] for p in pitch])
    f = f * (1 + vib[1] * np.sin(2 * np.pi * vib[0] * t + 1) + lp(rng.normal(size=len(t)), 14) * .10)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    # Pulso glotal: dente de serra amaciado, com um pouco de sopro no mesmo compasso.
    src = lp(saw, 2600, 1) + rng.normal(size=len(t)) * rasp * .25 * (.4 + .6 * (ph % 1 < .5))
    y = np.zeros(len(t))
    vt = [v[0] for v in vowels]
    for k, (bw, g) in enumerate(((95, 1.0), (120, .75), (180, .40), (260, .22))):
        fc = np.interp(t, vt, [table[v[1]][k] for v in vowels])
        # Formante móvel: ressonador atualizado em blocos.
        zi = np.zeros(2)
        for a in range(0, len(t), 256):
            r = np.exp(-np.pi * bw / SR)
            th = 2 * np.pi * fc[a] / SR
            seg, zi = signal.lfilter([1 - r], [1, -2 * r * np.cos(th), r * r], src[a:a + 256], zi=zi)
            y[a:a + 256] += seg * g * 6
    env = points(s, [(0, 0), (.035, 1), (s * .75, .85), (s, 0)])
    return norm(hp(y, 160) * env)


def fall_scream(i):
    lines = [
        ([(0, 300), (.12, 430), (.5, 415), (1.25, 215)], [(0, "a"), (.9, "a"), (1.25, "o")]),
        ([(0, 260), (.10, 380), (.35, 470), (1.1, 190)], [(0, "u"), (.12, "a"), (.8, "a"), (1.1, "u")]),
        ([(0, 340), (.08, 500), (.6, 450), (1.4, 240)], [(0, "e"), (.15, "a"), (1.0, "a"), (1.4, "a")]),
    ]
    return room(drive(voice(*lines[i % 3], rasp=.35, vib=(6.5, .035)), 1.3), .3, .1)


def oof(i):
    lines = [([(0, 260), (.05, 230), (.24, 130)], [(0, "o"), (.24, "u")]), ([(0, 300), (.04, 280), (.2, 170)], [(0, "a"), (.2, "o")]),
             ([(0, 230), (.06, 260), (.28, 120)], [(0, "u"), (.1, "o"), (.28, "u")]), ([(0, 350), (.05, 330), (.18, 220)], [(0, "a"), (.18, "e")])]
    return room(voice(*lines[i % 4], rasp=.5, vib=(5, .0)), .12, .07)


def fall_whistle(i):
    """Apito de êmbolo descendo, o clássico da queda longa."""
    s = 1.5
    t = t_(s)
    f = 1750 * (520 / 1750) ** ((t / s) ** 1.25) * (1 + .012 * np.sin(2 * np.pi * 6.2 * t))
    y = tone(f) + .18 * tone(f * 2) + .05 * tone(f * 3)
    air = norm(bp(noise(s), 900, 4500)) * .05
    return room((y + air) * points(s, [(0, 0), (.05, .8), (1.2, 1), (s, 0)]), .3, .12)


def build():
    jobs = [("corpo_leve", body_soft, 4, -18.5, .45), ("corpo_forte", body_hard, 5, -13.5, .45), ("osso", crack, 4, -17, 0), ("pulo", jump, 3, -23, 0),
            ("giro", spin, 3, -21, 0), ("rolamento", tuck, 3, -20, .4), ("deslize", slide, 3, -21, 0), ("agarrar", grab, 3, -19, 0), ("escalar", climb, 3, -21, .2),
            ("arremesso", throw, 3, -17, .2), ("grito_queda", fall_scream, 3, -18, 0), ("ai", oof, 4, -19, 0), ("assobio_queda", fall_whistle, 1, -22, 0)]
    for k, (name, make, count, level, tilt) in enumerate(jobs):
        seed(800 + k)
        takes(name, count, level, (lambda i: phone(make(i), tilt)) if tilt else make)
