"""Passos por superfície: calcanhar e ponta, cada um com baque, corpo e textura
do piso. 4 variações cada."""
import numpy as np
from dsp import *


def step(texture, body, gap=.055, toe=.55, low=95, low_gain=.6):
    """Calcanhar + ponta. `texture(g)` e `body(g)` devolvem camadas prontas."""
    def one(g):
        th = sweep(low * 1.7, low, .07, .5) * decay(.07, .018, .001)
        return mix((th, low_gain * g), (texture(), g), (body(), g))
    return mix((one(1.0), 1), (one(toe), 1, gap * rng.uniform(.8, 1.25)))


def grit(lo, hi, tau, seconds=.09, attack=.0015):
    return norm(bp(noise(seconds, .3), lo, hi)) * decay(seconds, tau, attack)


def crunch(seconds, rate, tau, lo, hi, size=.010):
    return norm(grains(seconds, rate, tau, lambda a: bp(rng.normal(size=n_(size)), lo, hi) * decay(size, size * .25, .0003) * a, 1.5))


def silent():
    return np.zeros(16)


def asphalt(i):
    return step(lambda: grit(500, 4200, .011) * .8 + crunch(.09, 260, .02, 1800, 7500)[:n_(.09)] * .25, silent, low=88)


def concrete(i):
    return step(lambda: grit(700, 5200, .008) * .8, lambda: modal([540, 980], [.012, .008], [1, .6], .05) * .4, low=105)


def dirt(i):
    return step(lambda: grit(260, 2300, .022, .12, .004), lambda: crunch(.12, 180, .03, 900, 4200) * .45, .06, .6, 72, .8)


def grass(i):
    swish = lambda: norm(bp(noise(.16), 1400, 8500)) * points(.16, [(0, 0), (.02, 1), (.06, .5), (.16, 0)])
    return step(lambda: swish() * .6, lambda: crunch(.14, 130, .035, 2200, 9000) * .3, .07, .7, 70, .45)


def sand(i):
    return step(lambda: norm(bp(noise(.17, .2), 700, 5200)) * points(.17, [(0, 0), (.025, 1), (.07, .55), (.17, 0)]) * .8, silent, .075, .75, 62, .4)


def wood(i):
    f = rng.uniform(150, 210)
    return step(lambda: grit(600, 3800, .006) * .45, lambda: modal([f, f * 2.3, f * 3.7, f * 5.6], [.04, .024, .014, .009], [1, .7, .4, .25], .14) * .7, .05, .5, 100, .5)


def metal(i):
    f = rng.uniform(260, 340)
    return step(lambda: grit(1200, 7000, .005) * .4, lambda: norm(plate(f, 10, .28, .09, .8, .5, .02)) * .6, .05, .4, 120, .35)


def tile(i):
    """Telha de barro: oca, estalada."""
    f = rng.uniform(620, 860)
    clink = lambda: modal([f, f * 1.52, f * 2.38, f * 3.3], [.032, .022, .013, .008], [1, .8, .5, .3], .12, 2)
    return step(lambda: grit(1000, 6500, .006) * .45, lambda: clink() * .7, .045, .6, 130, .3)


def snow(i):
    return step(lambda: crunch(.2, 420, .05, 700, 4200, .016), lambda: norm(bp(noise(.2, .4), 400, 2600)) * points(.2, [(0, 0), (.05, 1), (.2, 0)]) * .5, .08, .8, 70, .3)


def ice(i):
    return step(lambda: grit(2200, 9000, .005) * .6, lambda: modal([1350, 2240, 3900], [.02, .014, .008], [1, .7, .4], .08) * .3, .04, .4, 120, .25)


def build():
    for k, (name, make) in enumerate(dict(asphalt=asphalt, concrete=concrete, dirt=dirt, grass=grass, sand=sand, wood=wood,
                                          metal=metal, tile=tile, snow=snow, ice=ice).items()):
        seed(700 + k)
        takes("passo_" + name, 4, -21.0, lambda i: phone(room(make(i), .12, .05), .6 if name == "wood" else .25), rate=32000)
