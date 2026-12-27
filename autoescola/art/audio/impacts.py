"""Batidas e quebras por material. Receita comum: baque grave (massa), corpo
ressonante (material), grãos (o que se parte) e um pouco de sala."""
import numpy as np
from dsp import *


def thump(f0, f1, seconds, tau, weight=1.0):
    return sweep(f0, f1, seconds, .5) * decay(seconds, tau, .0015) * weight


def slap(seconds, lo, hi, tau):
    return norm(bp(noise(seconds), lo, hi)) * decay(seconds, tau, .0004)


def metal_light(i):
    s = .45
    y = mix((slap(.05, 700, 6500, .007), .7), (plate(330 * rng.uniform(.85, 1.2), 16, s, .13, .8, .45, bend=6), .8),
            (thump(210, 95, .16, .035), .8), (grains(.25, 60, .05, lambda a: click(.003, 2000, 9000) * a), .5))
    return room(drive(norm(y), 1.4), .18, .12)


def metal_mid(i):
    s = .9
    sheet = norm(plate(150 * rng.uniform(.88, 1.15), 26, s, .20, .7, .35, .07, bend=9))
    crumple = norm(grains(s, 260, .10, lambda a: modal([rng.uniform(300, 2600), rng.uniform(1200, 5200)], [.018, .008], [1, .6], .06) * a))
    y = mix((slap(.09, 300, 7500, .014), .9), (sheet, .75), (crumple, .9), (thump(150, 48, .35, .075), 1.25))
    return room(drive(norm(y), 2.0), .28, .16)


def metal_heavy(i):
    s = 1.7
    sheet = norm(plate(92 * rng.uniform(.9, 1.12), 34, s, .34, .6, .25, .08, bend=14))
    crumple = norm(grains(s, 620, .17, lambda a: modal([rng.uniform(180, 1800), rng.uniform(900, 4800)], [.03, .011], [1, .7], .09) * a))
    glass = norm(grains(s, 70, .35, lambda a: modal([rng.uniform(3200, 8500)], [rng.uniform(.01, .04)], [1], .09) * a))
    clank = norm(plate(410 * rng.uniform(.8, 1.2), 12, .5, .16)) * rng.uniform(.25, .5)
    y = mix((slap(.16, 180, 8000, .026), 1.1), (sheet, .7), (crumple, 1.05), (thump(125, 34, .6, .14), 1.6),
            (glass, .22, .05), (clank, 1, rng.uniform(.28, .5)), (clank * .5, 1, rng.uniform(.6, .85)))
    return room(drive(norm(y), 2.8), .5, .2)


def part_clank(i):
    """Peça caindo e quicando no asfalto."""
    y = np.zeros(n_(1.1))
    t, g = 0.0, 1.0
    base = rng.uniform(260, 520)
    gap = rng.uniform(.17, .26)
    while t < .85 and g > .06:
        hit = mix((plate(base, 14, .4, .11, .8, .4, .03), .8), (slap(.03, 900, 8000, .005), .5), (thump(190, 100, .08, .02), .6))
        a = n_(t)
        m = min(len(hit), len(y) - a)
        y[a:a + m] += hit[:m] * g
        t += gap
        gap *= rng.uniform(.55, .74)
        g *= .56
    return room(norm(y), .2, .12)


def glass_shatter(i):
    s = 1.5

    def shard(a):
        f = rng.uniform(2300, 7600)
        return modal([f, f * rng.uniform(1.45, 1.75), f * rng.uniform(2.2, 2.7)], [rng.uniform(.02, .09), .03, .015], [1, .5, .3], .3) * a

    burst = norm(hp(noise(.25), 2400)) * decay(.25, .035, .0004)
    rain = norm(grains(s, 210, .26, shard, 1.3))
    late = norm(grains(.9, 40, .3, shard, 1.2))
    y = mix((burst, .75), (rain, 1.0, .008), (late, .35, .38), (slap(.05, 900, 4000, .012), .6), (thump(260, 120, .09, .02), .4))
    return room(y, .35, .16, 8000)


def plastic_hit(i):
    f = rng.uniform(330, 620)
    y = mix((modal([f, f * 1.83, f * 2.9, f * 4.4], [.045, .028, .016, .01], [1, .8, .5, .35], .2, 14), 1), (slap(.02, 900, 7000, .004), .5))
    return room(norm(y), .12, .08)


def concrete_hit(i):
    y = mix((thump(180, 62, .2, .04), 1.1), (slap(.08, 250, 2600, .014), .9), (modal([410, 760, 1290], [.022, .014, .009], [1, .7, .5], .1), .5),
            (grains(.3, 80, .06, lambda a: bp(noise(.02), 900, 4200) * decay(.02, .004) * a), .35))
    return room(norm(y), .18, .12)


def body_hit(i):
    """Atropelamento: baque surdo, sem exagero."""
    y = mix((thump(130, 50, .3, .06), 1.2), (norm(bp(noise(.12, .6), 160, 1500)) * decay(.12, .025, .002), .8), (norm(plate(170, 10, .3, .06, .7, .5)), .25))
    return room(norm(y), .2, .12)


def curb(i):
    """Pneu subindo a guia: borracha, aro e suspensão no fim do curso."""
    y = mix((thump(105, 44, .28, .05), 1.2), (norm(bp(noise(.1, .5), 200, 1900)) * decay(.1, .02, .002), .7),
            (thump(150, 80, .16, .03), .7, .07), (modal([520, 910, 1480], [.03, .02, .012], [1, .6, .4], .15), .22, .075))
    return room(drive(norm(y), 1.3), .16, .1)


def suspension(i):
    y = mix((thump(95, 46, .3, .06), 1), (norm(bp(noise(.16, .6), 220, 1300)) * decay(.16, .035, .004), .35), (thump(120, 70, .2, .04), .5, .11))
    return norm(y)


def build():
    jobs = [
        ("lataria_leve", metal_light, 4, -17, 0), ("lataria_media", metal_mid, 4, -13.5, .55), ("lataria_forte", metal_heavy, 3, -10.5, .62),
        ("peca_solta", part_clank, 3, -17, 0), ("vidro", glass_shatter, 2, -14, 0),
        ("plastico", plastic_hit, 3, -19, 0), ("concreto", concrete_hit, 3, -16, .5),
        ("corpo", body_hit, 3, -16, .7), ("guia", curb, 3, -17, .6), ("suspensao", suspension, 3, -20, .7),
    ]
    for k, (name, make, count, level, tilt) in enumerate(jobs):
        seed(500 + k)
        takes(name, count, level, (lambda i: phone(make(i), tilt)) if tilt else make)
