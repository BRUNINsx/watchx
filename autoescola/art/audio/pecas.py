"""Peças do veículo que se ouvem uma vez: partida, morrer, câmbio, freio a ar, portas,
cinto, limpador, relé da seta."""
from motores import FAMILIAS, motor
from sint import *

PULSO = lambda d: contorno(d, [(0, 0), (d, -80)])


def trinco(hz, contato=.0002):
    return bate(.09, [(hz, .05, 1), (hz * 1.58, .035, .8), (hz * 2.63, .022, .5), (hz * 4.4, .012, .3)], contato)


def partida(familia, arranque, compressoes, pinhao, sobra):
    """Motor de arranque lutando contra a compressão, primeira queima e o giro que
    dispara e assenta na marcha lenta (o laço do motor assume no fim)."""
    t = relogio(arranque)
    aperto = np.abs(np.sin(np.pi * compressoes * t)) ** 1.5
    hz = pinhao * (1.12 - .22 * aperto) * np.minimum(.4 + t / .1, 1)
    fase = 2 * np.pi * np.cumsum(hz) / SR
    gira = sum(np.sin(k * fase + k) / k ** .8 for k in (1, 2, 3, 4, 7)) * (.6 + .4 * aperto)
    gira = gira + ruido(arranque, [(200, 0), (1200, -4), (4000, -12)]) * aperto * 1.1
    gira *= contorno(arranque, [(0, -30), (.02, 0), (arranque - .05, 0), (arranque, -80)])
    fam = FAMILIAS[familia]
    laco = motor(fam, 1, .5)
    alvo = fam["giros"][0] / fam["giros"][1]
    passo = np.interp(relogio(sobra), [0, .16, .5, sobra], [alvo * .5, 1.05, alvo * 1.35, alvo])
    pega = np.interp(np.cumsum(passo) % len(laco), np.arange(len(laco)), laco) * contorno(sobra, [(0, -26), (.07, 0), (.45, -4), (sobra - .5, -7), (sobra, -80)])
    return rua(soma(arranque + sobra, (trinco(640), -12, 0), (gira, -4, .015), (pega, 0, arranque - .08)), .15, -20)


def morre():
    """Solavancos de quem soltou a embreagem cedo: cada um mais lento, e silêncio."""
    ev = []
    quando = 0.0
    for espera, db in ((.085, 0), (.115, 0), (.16, -2), (.22, -6)):
        tranco = soma(.2, (bate(.2, [(44, .13, 1), (79, .1, .9), (150, .05, .6)], .009), 0, 0), (bate(.15, chapa(210, 8, .07), .0014), -9, .004),
                      (ruido(.08, [(150, 0), (800, -5), (2500, -20)]) * PULSO(.08), -6, 0))
        ev.append((tranco, db, quando))
        quando += espera
    return rua(soma(quando + .25, *ev), .14, -18)


def desliga():
    d = .9
    giro = np.interp(relogio(d), [0, .3, d], [54, 33, 7])
    queima = (np.cumsum(giro) / SR) % 1.0
    return equaliza(np.exp(-queima * 7) * contorno(d, [(0, 0), (.4, -8), (d, -80)]) + ruido(d, [(120, 0), (700, -10)]) * .12 * contorno(d, [(0, 0), (d, -80)]), [(60, -6), (200, 0), (900, 0), (2600, -14)])


def arranha():
    """Engrenagens que não casam: dentes repicando num ritmo que desacelera."""
    d = dado(.4, .55)
    quando, ev = 0.0, []
    espera = 1 / dado(135, 165)
    while quando < d:
        ev.append((quando, bate(.03, [(910 * dado(.96, 1.04), .02, 1), (1640, .015, .9), (2890, .011, .8), (4700, .007, .5)], .00012), dado(.5, 1)))
        quando += espera
        espera *= 1.006
    y = espalha(d + .06, ev)
    return rua(satura(y, 1.5) * contorno(d + .06, [(0, -6), (.03, 0), (d * .8, -2), (d + .06, -80)]), .1, -20)


def engate():
    return rua(soma(.2, (trinco(dado(330, 400), .0007), 0, 0), (bate(.12, [(92, .07, 1), (171, .05, .6)], .005), -1, .006), (trinco(730), -10, dado(.045, .06))), .07, -22)


def engate_moto():
    return rua(soma(.16, (trinco(dado(520, 590), .0004), 0, 0), (bate(.1, [(140, .05, 1), (262, .035, .7)], .003), 0, .002)), .06, -22)


def freio_ar():
    d = dado(.8, 1.1)
    escapa = ruido(d, [(500, -12), (2200, -2), (5500, 0), (12000, -6)]) * contorno(d, [(0, -20), (.01, 0), (.12, -5), (d * .6, -18), (d, -80)])
    return rua(soma(d, (escapa, 0, 0), (trinco(450, .0006), -7, 0), (trinco(610), -14, d * .8)), .15, -20, 7000)


def passada():
    """Uma ida do limpador: motor elétrico, borracha no vidro e a virada na ponta."""
    d = .6
    t = relogio(d)
    zum = np.sin(2 * np.pi * 96 * t) + .5 * np.sin(2 * np.pi * 192 * t + 1) + .3 * np.sin(2 * np.pi * 480 * t)
    borracha = ruido(d, [(350, -8), (1300, 0), (3500, -9)]) * (1 + .35 * np.sin(2 * np.pi * 27 * t))
    env = contorno(d, [(0, -30), (.1, 0), (.48, -1), (d, -80)])
    return soma(d + .08, (zum * env, -8, 0), (borracha * env, -3, 0), (bate(.09, [(118, .06, 1), (290, .03, .4)], .006), -4, .5))


def porta_abre():
    return rua(soma(.4, (trinco(860), 0, 0), (trinco(590), -4, .05), (ruido(.26, [(250, 0), (1100, -6), (3000, -18)]) * contorno(.26, [(0, -40), (.12, 0), (.26, -80)]), -13, .06)), .1, -20)


def porta_fecha():
    return rua(soma(.45, (bate(.3, [(57, .17, 1), (102, .12, .8), (188, .07, .5)], .006), 0, 0), (bate(.25, chapa(165, 10, .1), .0018), -5, 0), (trinco(690), -6, .022),
                    (ruido(.06, [(200, 0), (2200, -6)]) * PULSO(.06), -7, 0)), .16, -18)


def cinto():
    fita = ruido(.32, [(900, -6), (2800, 0), (7000, -8)]) * (1 + .5 * np.sin(2 * np.pi * 58 * relogio(.32))) * contorno(.32, [(0, -40), (.2, 0), (.32, -80)])
    return soma(.5, (fita, -13, 0), (trinco(1180), 0, .32), (trinco(1560), -6, .335))


def capacete():
    pano = ruido(.35, [(180, 0), (900, -4), (3000, -18)]) * contorno(.35, [(0, -40), (.17, 0), (.35, -80)])
    return soma(.6, (pano, -4, 0), (trinco(830), 0, .4), (trinco(990), -3, .47))


def cavalete():
    mola = bate(.5, [(388, .3, 1), (811, .22, .7), (1490, .15, .6), (2510, .09, .4)], .0004)
    return rua(soma(.55, (trinco(500), -2, 0), (mola, -8, .05), (bate(.12, [(170, .06, 1), (340, .04, .7)], .002), 0, .05)), .08, -20)


def freio_mao():
    return soma(.32, *[(trinco(760 + 35 * k), -8 + 1.6 * k, .042 * k + dado(0, .005)) for k in range(5)])


def rele(hz):
    return soma(.05, (bate(.04, [(hz, .022, 1), (hz * 2.17, .012, .6), (hz * 3.9, .007, .4)], .0002), 0, 0), (bate(.03, [(260, .02, 1)], .001), -6, 0))


# --- Cabine que se mexe com o dedo: tudo curto e seco, sem reflexo de rua -------------

def dente():
    """Trava do banco caindo no próximo furo do trilho."""
    return soma(.12, (trinco(dado(410, 450), .0005), 0, 0), (bate(.08, [(165, .04, 1), (298, .03, .6)], .002), -3, .003))


def articula():
    """Bola de plástico girando apertada no soquete."""
    d = .09
    return soma(d, (ruido(d, [(600, -4), (1500, 0), (3200, -12)]) * (.4 + .6 * np.sin(2 * np.pi * 74 * relogio(d)) ** 8) * contorno(d, [(0, -30), (.02, 0), (d, -80)]), 0, 0),
                (bate(.05, [(980, .02, 1), (1730, .012, .5)], .0004), -8, .01))


def certo():
    return soma(.34, (bate(.3, [(1046, .24, 1), (2090, .1, .15)], .0009), 0, 0), (bate(.25, [(1568, .2, 1), (3130, .07, .12)], .0009), -2, .06))


def fita():
    """Cinto saindo do carretel: pano raspando e a mola por trás."""
    d = .22
    pano = ruido(d, [(1100, -6), (3000, 0), (6500, -9)]) * (1 + .6 * np.sin(2 * np.pi * 63 * relogio(d)))
    return pano * contorno(d, [(0, -40), (.05, 0), (.14, -3), (d, -80)])


def fivela():
    return soma(.16, (trinco(1240), 0, 0), (trinco(1710), -5, .012), (bate(.08, [(310, .04, 1), (520, .03, .7)], .0012), -4, .002))


def fivela_solta():
    return soma(.2, (bate(.05, [(620, .02, 1), (1180, .012, .6)], .0006), -3, 0), (trinco(1480), 0, .045), (trinco(940), -8, .085))


def chave():
    miolo = bate(.07, [(1650, .03, 1), (2580, .02, .8), (4120, .012, .6)], .00015)
    return soma(.13, (miolo, -4, 0), (trinco(880, .0003), 0, .028))


def botao():
    return soma(.09, (bate(.05, [(720, .02, 1), (1490, .012, .5)], .0006), 0, 0), (bate(.04, [(1010, .014, 1)], .0005), -7, .045))


def alavanca():
    """Haste da seta ou do limpador passando pelo ressalto."""
    return soma(.12, (bate(.07, [(430, .03, 1), (890, .02, .7), (1720, .01, .4)], .0008), 0, 0), (bate(.05, [(560, .02, 1), (1260, .012, .4)], .0008), -6, .03))


def cambio():
    """Mão levando a alavanca: coifa e encosto, sem o metal da caixa (esse é da marcha)."""
    return soma(.16, (ruido(.11, [(250, 0), (900, -5), (2400, -20)]) * contorno(.11, [(0, -30), (.05, 0), (.11, -80)]), -5, 0), (bate(.09, [(230, .05, 1), (410, .03, .6)], .0022), 0, .055))


def viseira():
    return soma(.14, (bate(.1, [(560, .04, 1), (1130, .03, .8), (2240, .015, .4)], .0006), 0, .03), (articula(), -8, 0))


CABINE = (("trilho", 3, -26, dente), ("espelho", 3, -30, articula), ("certo", 1, -29, certo), ("cinto_puxa", 2, -29, fita), ("cinto_clique", 1, -24, fivela), ("cinto_solta", 1, -25, fivela_solta),
          ("chave", 2, -26, chave), ("botao", 2, -28, botao), ("catraca", 3, -27, lambda: soma(.1, (trinco(dado(760, 860)), 0, 0))), ("alavanca", 2, -28, alavanca), ("cambio", 2, -27, cambio), ("viseira", 1, -25, viseira))


def gera():
    for nome, quantas, alvo, receita in CABINE:
        tomadas("cabine_" + nome, quantas, alvo, receita)
    for nome, quantas, alvo, receita in (
            ("partida_carro", 2, -20, lambda: partida("flex", dado(.7, .85), 9, 190, 1.2)), ("partida_moto", 2, -21, lambda: partida("moto_leve", dado(.45, .55), 12, 310, 1.1)),
            ("partida_pesado", 1, -18, lambda: partida("caminhao", 1.0, 6.5, 128, 1.5)), ("motor_morre", 2, -19, morre), ("motor_desliga", 1, -25, desliga),
            ("marcha_arranha", 3, -18, arranha), ("marcha_entra", 3, -25, engate), ("marcha_moto", 3, -23, engate_moto), ("ar_alivia", 3, -21, freio_ar), ("limpador_passa", 2, -29, passada),
            ("porta_abre", 1, -24, porta_abre), ("porta_fecha", 2, -20, porta_fecha), ("cinto_trava", 1, -24, cinto), ("capacete_poe", 1, -24, capacete), ("cavalete_move", 1, -23, cavalete),
            ("freio_mao_puxa", 1, -25, freio_mao), ("seta_liga", 1, -30, lambda: rele(1320)), ("seta_solta", 1, -31, lambda: rele(960))):
        tomadas(nome, quantas, alvo, receita)
