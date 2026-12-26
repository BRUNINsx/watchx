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


def glass_crack(i):
    y = grains(.22, 220, .035, lambda a: modal([rng.uniform(1800, 4200), rng.uniform(4500, 9000)], [.012, .006], [1, .8], .04) * a)
    return room(mix((norm(y), 1), (slap(.02, 2500, 11000, .003), .9), (thump(420, 260, .05, .012), .35)), .15, .10)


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


def wood_hit(i):
    f = rng.uniform(190, 330)
    y = mix((modal([f, f * 2.42, f * 4.1, f * 6.3], [.055, .035, .02, .012], [1, .7, .5, .3], .25, 4), 1),
            (slap(.03, 500, 4500, .006), .6), (thump(170, 90, .12, .03), .6))
    return room(norm(y), .15, .10)


def wood_break(i):
    s = .95

    def splinter(a):
        f = rng.uniform(350, 2100)
        return mix((modal([f, f * 2.3, f * 3.9], [.016, .010, .006], [1, .7, .5], .07), a), (click(.004, 1200, 7000), a * .7))

    snap = mix((slap(.05, 600, 9000, .008), 1), (modal([240, 610, 1130, 1880], [.05, .035, .02, .014], [1, .9, .7, .5], .2, 8), .9))
    y = mix((snap, 1.1), (snap * .7, 1, rng.uniform(.05, .10)), (norm(grains(s, 170, .13, splinter)), .95),
            (thump(160, 60, .22, .05), .9), (norm(grains(.5, 26, .2, splinter, 1.3)), .35, .32))
    return room(drive(norm(y), 1.5), .25, .13)


def concrete_hit(i):
    y = mix((thump(180, 62, .2, .04), 1.1), (slap(.08, 250, 2600, .014), .9), (modal([410, 760, 1290], [.022, .014, .009], [1, .7, .5], .1), .5),
            (grains(.3, 80, .06, lambda a: bp(noise(.02), 900, 4200) * decay(.02, .004) * a), .35))
    return room(norm(y), .18, .12)


def concrete_break(i):
    s = 1.3

    def rubble(a):
        f = rng.uniform(220, 1500)
        return mix((modal([f, f * 1.7], [.014, .008], [1, .6], .06), a), (norm(bp(noise(.03), 500, 3600)) * decay(.03, .006), a * .8))

    dust = norm(bp(noise(s, .6), 400, 5000)) * points(s, [(0, 0), (.03, 1), (.3, .45), (s, 0)], 1.4)
    y = mix((slap(.12, 160, 3800, .024), 1.1), (thump(120, 38, .45, .1), 1.4), (norm(grains(s, 240, .22, rubble)), 1.0), (dust, .16))
    return room(drive(norm(y), 1.8), .35, .15, 3500)


def plastic_hit(i):
    f = rng.uniform(330, 620)
    y = mix((modal([f, f * 1.83, f * 2.9, f * 4.4], [.045, .028, .016, .01], [1, .8, .5, .35], .2, 14), 1), (slap(.02, 900, 7000, .004), .5))
    return room(norm(y), .12, .08)


def plastic_break(i):
    def bit(a):
        f = rng.uniform(700, 3200)
        return modal([f, f * 1.9], [.014, .008], [1, .6], .06, 10) * a
    y = mix((slap(.05, 900, 9000, .008), 1), (modal([360, 700, 1240], [.04, .025, .015], [1, .8, .6], .2, 18), .9), (norm(grains(.6, 120, .10, bit)), .8))
    return room(norm(y), .2, .1)


def barrel(i):
    """Tambor vazio: modos graves longos, com batimento."""
    f = rng.uniform(98, 128)
    ratios = [1, 1.012, 1.59, 2.14, 2.17, 2.92, 3.6, 4.71, 6.1, 8.3]
    y = mix((modal([f * r for r in ratios], [.30, .28, .24, .19, .19, .14, .11, .08, .05, .03], [1, .8, .8, .7, .5, .55, .4, .4, .3, .25], .9, 5), 1),
            (slap(.04, 500, 6000, .008), .55), (thump(150, 80, .12, .03), .5))
    return room(drive(norm(y), 1.3), .3, .16)


def rubber_hit(i):
    y = mix((sweep(190, 95, .16, .6) * decay(.16, .035), 1), (slap(.03, 400, 2400, .007), .4), (modal([240, 420], [.03, .02], [1, .6], .12), .4))
    return room(norm(y), .12, .07)


def dirt_hit(i):
    y = mix((thump(140, 55, .16, .035), 1), (norm(bp(noise(.18, .5), 250, 2600)) * decay(.18, .035, .003), .7),
            (grains(.3, 90, .07, lambda a: bp(noise(.015), 1200, 5000) * decay(.015, .003) * a), .3))
    return norm(y)


def explosion(i):
    s = 2.8
    crack = norm(hp(noise(.12), 900)) * decay(.12, .016, .0003)
    n = noise(s, .8)
    cut = 9000 * np.exp(-t_(s) / .16) + 260
    fire = norm(lp_env(n, cut, .05)) * decay(s, .42, .003)
    sub = sweep(92, 26, 1.4, .45) * decay(1.4, .38, .003)
    rumble = norm(lp(noise(s, 1.6), 190)) * points(s, [(0, 0), (.08, 1), (.7, .55), (s, 0)], 1.5)
    debris = norm(grains(s, 90, .5, lambda a: norm(bp(noise(.03), 700, 4800)) * decay(.03, .006) * a, 1.4))
    y = mix((crack, 1.0), (fire, 1.5), (sub, 1.5), (rumble, .75), (debris, .28, .22))
    return room(drive(norm(y), 3.2), .8, .22, 3000)


def car_explosion(i):
    """Carro inteiro: estalo, soco grave, rugido do fogo, eco nas fachadas e a
    lataria caindo depois."""
    s = 5.2
    crack = norm(hp(noise(.16), 700)) * decay(.16, .02, .0003)
    n = noise(s, .7)
    roar = norm(lp_env(n, 7000 * np.exp(-t_(s) / .22) + 420 * np.exp(-t_(s) / 1.6) + 110, .05)) * decay(s, .75, .004)
    sub = sweep(74, 21, 2.2, .5) * decay(2.2, .62, .004)
    gulp = norm(bp(noise(1.6), 60, 420)) * points(1.6, [(0, 0), (.10, .2), (.26, 1), (1.6, 0)], 1.6)
    rumble = norm(lp(noise(s, 1.7), 130)) * points(s, [(0, 0), (.12, 1), (1.4, .6), (s, 0)], 1.4)
    rain = norm(grains(3.2, 26, 1.1, lambda a: norm(modal([rng.uniform(500, 2600), rng.uniform(1200, 4200)], [.07, .04], [1, .7], .35)) * a))
    dry = mix((crack, 1.0), (roar, 1.7), (sub, 1.7), (gulp, .9), (rumble, .8), (rain, .20, .75))
    y = norm(drive(norm(dry), 3.0))
    # Eco: cada fachada devolve mais tarde, mais fraca e mais abafada.
    for delay, gain, cut in ((.31, .30, 1500), (.52, .21, 1000), (.86, .14, 700), (1.4, .08, 480)):
        y = mix((y, 1.0), (lp(y[:int(2.2 * SR)], cut), gain, delay))
    y = y[:int(s * SR)]
    return room(y * tail(len(y)), 1.0, .26, 2400)


def build():
    # nome, receita, variações, nível, inclinação para o médio
    jobs = [
        ("lataria_leve", metal_light, 5, -17, 0), ("lataria_media", metal_mid, 5, -13.5, .55), ("lataria_forte", metal_heavy, 5, -10.5, .62),
        ("peca_solta", part_clank, 4, -17, 0), ("vidro_trinca", glass_crack, 4, -18, 0), ("vidro_estilhaca", glass_shatter, 4, -14, 0),
        ("madeira_batida", wood_hit, 4, -18, .35), ("madeira_quebra", wood_break, 4, -14, .15), ("concreto_batida", concrete_hit, 4, -17, .5),
        ("concreto_quebra", concrete_break, 4, -13, .65), ("plastico_batida", plastic_hit, 4, -19, 0), ("plastico_quebra", plastic_break, 3, -16, 0),
        ("barril", barrel, 4, -15.5, 1.0), ("borracha", rubber_hit, 3, -18, .6), ("terra_batida", dirt_hit, 4, -18, .7), ("explosao", explosion, 3, -8.5, .75), ("explosao_carro", car_explosion, 2, -8.6, .6),
    ]
    for k, (name, make, count, level, tilt) in enumerate(jobs):
        seed(500 + k)
        takes(name, count, level, (lambda i: phone(make(i), tilt)) if tilt else make)
