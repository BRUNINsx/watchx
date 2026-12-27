"""Batidas do veículo e do chão, por dureza do contato e peso do corpo."""
from sint import *


def amassa(d, quantos, some):
    """Chapa dobrando: estalos curtos que rareiam."""
    ev = []
    for _ in range(quantos):
        quando = sorte.exponential(some)
        if quando < d * .8:
            h = dado(420, 3100)
            ev.append((quando, bate(.05, [(h, .035, 1), (h * 1.53, .02, .7), (h * 2.4, .012, .4)], .0002), sorte.lognormal(-1, .6) * np.exp(-quando / some / 2)))
    y = espalha(d, ev)
    return y


def fraca():
    return rua(soma(.4, (bate(.3, chapa(dado(240, 310), 11, .16), .0011), 0, 0), (bate(.2, [(105, .12, 1), (160, .08, .5)], .004), -2, 0),
                    (ruido(.03, [(700, 0), (4000, -6)]) * contorno(.03, [(0, 0), (.03, -80)]), -8, 0)), .18, -18)


def media():
    return rua(satura(soma(.9, (bate(.6, chapa(dado(150, 190), 20, .34), .0008), 0, 0), (amassa(.8, 90, .09), 0, .004), (bate(.4, [(62, .26, 1), (118, .16, .7)], .006), 1, 0),
                           (ruido(.09, [(300, 0), (5000, -4)]) * contorno(.09, [(0, 0), (.02, -8), (.09, -80)]), -2, 0)), .9), .3, -14)


def forte():
    vidros = espalha(1.2, [(sorte.exponential(.28), bate(.08, [(h, .06, 1), (h * 1.61, .03, .5)], .00008), sorte.lognormal(-1.4, .6)) for h in (dado(2800, 7800) for _ in range(70))])
    return rua(satura(soma(1.9, (bate(1.3, chapa(dado(88, 112), 30, .7, .08), .0006), 0, 0), (amassa(1.6, 260, .19), 2, .006), (bate(.8, [(41, .5, 1), (77, .34, .8), (131, .2, .5)], .008), 3, 0),
                           (ruido(.2, [(150, 0), (3000, -2), (9000, -10)]) * contorno(.2, [(0, 0), (.05, -9), (.2, -80)]), 1, 0), (vidros, -11, .07),
                           (bate(.5, chapa(380, 9, .22), .0005), -9, dado(.4, .7))), 1.6), .6, -12)


def vidro():
    ev = [(0, bate(.12, [(1700, .05, 1), (3900, .03, .8)], .00006), 1)]
    for _ in range(160):
        h = dado(2500, 9000)
        ev.append((sorte.exponential(.22), bate(.1, [(h, dado(.03, .09), 1), (h * 1.47, .03, .5)], .00005), sorte.lognormal(-1.8, .7)))
    return rua(espalha(1.4, ev), .3, -16, 6000)


def plastico():
    h = dado(300, 480)
    return rua(bate(.25, [(h, .11, 1), (h * 1.66, .08, .8), (h * 2.71, .05, .6), (h * 4.2, .03, .4)], .0009), .12, -20)


def muro():
    return rua(soma(.5, (bate(.3, [(54, .2, 1), (97, .15, .8), (330, .05, .5), (720, .03, .4)], .003), 0, 0), (ruido(.3, [(500, 0), (2500, -4), (6000, -16)]) * contorno(.3, [(0, 0), (.05, -10), (.3, -80)]), -7, .002)), .2, -16)


def pessoa():
    """Batida em pedestre: abafada, sem dramatizar."""
    return rua(soma(.35, (bate(.3, [(68, .2, 1), (120, .13, .8), (210, .07, .5)], .011), 0, 0), (ruido(.12, [(200, 0), (900, -8), (2500, -24)]) * contorno(.12, [(0, -6), (.015, 0), (.12, -80)]), -5, 0)), .15, -20)


def guia():
    borracha = lambda: bate(.2, [(58, .15, 1), (103, .1, .9), (245, .06, 1.2), (610, .03, 1.1)], .002)
    return rua(soma(.45, (borracha(), 0, 0), (borracha(), -5, dado(.075, .1)), (bate(.12, [(840, .06, 1), (1390, .04, .6)], .0008), -17, .006)), .12, -20)


def lombada():
    return soma(.4, (bate(.35, [(47, .24, 1), (88, .15, .7), (300, .06, .9), (520, .03, .5)], .0022), 0, 0), (bate(.2, [(69, .13, 1), (350, .04, .8)], .002), -7, .13))


def gera():
    for nome, quantas, alvo, receita in (("batida_fraca", 3, -21, fraca), ("batida_media", 3, -17, media), ("batida_forte", 3, -14, forte), ("vidro_quebra", 2, -18, vidro),
                                         ("plastico_bate", 3, -22, plastico), ("muro_bate", 2, -20, muro), ("pessoa_bate", 2, -21, pessoa), ("guia_sobe", 3, -22, guia), ("lombada_passa", 2, -25, lombada)):
        tomadas(nome, quantas, alvo, receita)
