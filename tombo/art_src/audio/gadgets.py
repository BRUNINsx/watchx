"""Portas, buzinas, mecanismos dos mapas e ferramentas do Sandbox."""
import numpy as np
from body import whoosh
from dsp import *


def latch(f=900, g=1.0):
    return mix((click(.004, 1200, 8000), .8 * g), (modal([f, f * 1.7, f * 2.9], [.014, .01, .006], [1, .7, .5], .06), .8 * g))


def door_open(i):
    creak = tone(points(.22, [(0, 340), (.1, 420), (.22, 300)]) * (1 + .03 * rng.normal())) * points(.22, [(0, 0), (.05, 1), (.22, 0)])
    creak = drive(creak * (1 + .8 * np.sign(np.sin(np.arange(len(creak)) * 2 * np.pi * 62 / SR))), 2)
    return room(mix((latch(980), 1), (latch(700), .7, .045), (whoosh(.25, 300, 1800, .4), .35, .05), (creak, .10, .10)), .12, .1)


def door_close(i):
    y = mix((sweep(170, 62, .2, .5) * decay(.2, .045), 1.2), (norm(plate(210, 14, .35, .06, .7, .5, bend=6)), .6),
            (norm(bp(noise(.08), 250, 4200)) * decay(.08, .014, .0004), .8), (latch(760), .6, .028))
    return room(norm(y), .18, .14)


def house_door(i):
    y = mix((latch(620), .8), (latch(520), .5, .07), (modal([150, 390, 720], [.05, .03, .015], [1, .7, .4], .2), .8, .20), (sweep(140, 70, .14) * decay(.14, .035), .9, .20))
    return room(norm(y), .3, .16)


def horn(freqs, s, bright, rough=0.0):
    t = t_(s)
    y = np.zeros(len(t))
    for f in freqs:
        ph = 2 * np.pi * f * t
        w = sum(np.sin(k * ph + k * .3) / k ** bright for k in range(1, 14) if k * f < 9000)
        y += w * (1 + rough * np.sin(2 * np.pi * 31 * t))
    y = drive(norm(y), 1.8) * points(s, [(0, 0), (.012, 1), (s - .05, .95), (s, 0)])
    return room(circ(np.concatenate([y, np.zeros(n_(.02))]), resonances([(850, 700, 1), (2100, 1200, .8)], .35)), .25, .14)


def trampoline(i):
    """Boing: mola que sobe de tom com vibrato largo."""
    s = .85
    t = t_(s)
    f = 105 * (1 + 1.25 * (1 - np.exp(-t / .16))) * (1 + .16 * np.exp(-t / .3) * np.sin(2 * np.pi * (15 + 5 * i) * t))
    spring = tone(f) + .7 * tone(f * 2.01, .5) + .45 * tone(f * 3.03, 1) + .25 * tone(f * 5.1, 2)
    hit = norm(bp(noise(.09), 200, 2600)) * decay(.09, .015)
    return room(mix((spring * decay(s, .24, .004), 1), (hit, .8), (sweep(160, 70, .12) * decay(.12, .03), .9)), .2, .1)


def hammer_swing(i):
    return mix((whoosh(.75, 120, 1500, .5, 1.8, .9), 1), (whoosh(.6, 500, 2600, .5, 2.2, .3), .25, .07))


def hammer_hit(i):
    y = mix((sweep(150, 40, .45, .45) * decay(.45, .10), 1.4), (norm(plate(128, 18, 1.0, .28, .6, .35, .05, bend=6)), .75), (norm(bp(noise(.12), 200, 5000)) * decay(.12, .02, .0004), 1))
    return room(drive(norm(y), 2.2), .4, .18)


def cannon(i):
    s = 1.8
    blast = norm(lp_env(noise(s, .7), 6000 * np.exp(-t_(s) / .07) + 220)) * decay(s, .19, .002)
    y = mix((sweep(180, 32, .9, .4) * decay(.9, .2), 1.5), (blast, 1.4), (norm(plate(150, 12, .7, .2)), .3), (norm(hp(noise(.05), 1200)) * decay(.05, .008, .0002), .9))
    return room(drive(norm(y), 2.6), .7, .2, 3200)


def zap(f0, f1, s, depth=2.2, ratio=1.41):
    f = f0 * (f1 / f0) ** (np.linspace(0, 1, n_(s)) ** .7)
    m = np.sin(2 * np.pi * np.cumsum(f * ratio) / SR)
    return np.sin(2 * np.pi * np.cumsum(f) / SR + depth * m * np.linspace(1, .2, n_(s)))


def gun_grab(i):
    return room(mix((zap(180, 720, .20) * points(.20, [(0, 0), (.01, 1), (.20, 0)]), 1), (whoosh(.22, 600, 5000, .7), .4), (tone(np.full(n_(.12), 1440.0)) * decay(.12, .035), .3, .12)), .2, .1)


def gun_release(i):
    return room(mix((zap(620, 150, .20) * points(.20, [(0, 0), (.008, 1), (.20, 0)]), 1), (whoosh(.2, 400, 3200, .2), .3)), .2, .1)


def gun_launch(i):
    y = mix((zap(1500, 90, .32, 3.4) * decay(.32, .08, .002), 1), (sweep(260, 48, .3, .4) * decay(.3, .07), 1.2), (norm(hp(noise(.14), 700)) * decay(.14, .03, .0006), .6), (whoosh(.5, 300, 4200, .15), .5))
    return room(drive(norm(y), 1.8), .3, .14)


def gun_freeze(i):
    y = [(tone(np.full(n_(.4), f)) * decay(.4, .07 + .02 * k, .001), .5 - .08 * k, .028 * k) for k, f in enumerate((1318.5, 1975.5, 2637, 3951))]
    return room(mix(*y, (click(.004, 2500, 11000), .7), (grains(.3, 60, .08, lambda a: modal([rng.uniform(4000, 8000)], [.012], [1], .05) * a), .3)), .3, .18, 9000)


def weld(i):
    """Solda: arco elétrico curto e chiado."""
    s = .42
    arc = np.sign(np.sin(2 * np.pi * 120 * t_(s))) * bp(noise(s), 900, 8000) * points(s, [(0, 0), (.01, 1), (.25, .7), (s, 0)])
    pops = grains(s, 120, .15, lambda a: click(.003, 1500, 9000) * a)
    return room(mix((norm(arc), .8), (norm(pops), .9), (sweep(190, 120, .1) * decay(.1, .03), .5)), .15, .08)


def gunshot(i):
    """Estampido seco: estalo, corpo grave curto e eco de rua."""
    s = 1.1
    crack = norm(bp(noise(.05), 900, 9500)) * decay(.05, .007, .0002)
    body = norm(lp_env(noise(s, .4), 7000 * np.exp(-t_(s) / .035) + 260)) * decay(s, .075, .0006)
    y = mix((crack, 1.1), (body, 1), (sweep(210, 55, .16, .5) * decay(.16, .035), 1.2), (latch(1500), .16, .07))
    return room(drive(norm(y), 2.4), .55, .24)


def spawn(i):
    return room(mix((sweep(260, 780, .09, .8) * points(.09, [(0, 0), (.01, 1), (.09, 0)]), 1), (modal([780, 1560], [.05, .03], [1, .4], .16), .7, .07), (click(.003, 1500, 7000), .4, .07)), .15, .1)


def erase(i):
    return room(mix((sweep(820, 190, .16, .7) * points(.16, [(0, 0), (.008, 1), (.16, 0)]), 1), (whoosh(.2, 500, 4200, .25), .45)), .15, .1)


def build():
    jobs = [
        ("porta_abrir", door_open, 2, -20, 0), ("porta_fechar", door_close, 3, -16.5, .45), ("porta", house_door, 2, -18, .4),
        ("buzina", lambda i: horn([415, 523], .55, .55), 1, -15, 0), ("buzina_esportivo", lambda i: horn([349, 440, 523], .6, .5), 1, -15, 0),
        ("buzina_caminhao", lambda i: horn([156, 185, 233], 1.0, .35, .08), 1, -13.5, .3),
        ("trampolim", trampoline, 3, -16, .4), ("martelo", hammer_swing, 3, -19, .4), ("martelo_batida", hammer_hit, 3, -11.5, .5), ("canhao", cannon, 2, -9.5, .7),
        ("fisica_pegar", gun_grab, 2, -19, 0), ("fisica_soltar", gun_release, 2, -21, 0), ("fisica_lancar", gun_launch, 2, -14.5, .3),
        ("fisica_congelar", gun_freeze, 2, -20, 0), ("solda", weld, 2, -19, 0), ("criar", spawn, 2, -20, 0), ("apagar", erase, 2, -21, 0),
        ("tiro", gunshot, 3, -11.5, .6),
    ]
    for k, (name, make, count, level, tilt) in enumerate(jobs):
        seed(900 + k)
        takes(name, count, level, (lambda i: phone(make(i), tilt)) if tilt else make)
