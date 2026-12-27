"""Sons que avisam: buzinas, sirene, painel, ré, semáforo sonoro e a interface.
A interface usa um só timbre (lâmina de madeira com tubo) na escala de dó pentatônica."""
from sint import *


def corneta(tons, brilho, d=1.0):
    """Diafragma que corta a onda: soma de harmônicos fechando exatamente em `d` segundos."""
    t = relogio(d)
    y = np.zeros(len(t))
    for hz in tons:
        hz = round(hz * d) / d
        for k in range(1, int(9000 / hz)):
            y += np.cos(2 * np.pi * hz * k * t + .9 * k * k) / k ** brilho / (1 + (k * hz / 3600) ** 3)
    return equaliza(satura(y, 1.0), [(150, -6), (600, 0), (1900, 5), (3200, 2), (8000, -14)])


def buzinada(tons, brilho, d):
    n = round(d * 10) / 10
    return rua(corneta(tons, brilho, 1.0)[: amostras(n)] * contorno(n, [(0, -40), (.018, 0), (n - .04, 0), (n, -80)]), .35, -17)


def sirene():
    """Duas varreduras lentas, depois um trinado: soa como ambulância sem imitar gravação."""
    d = 8.0
    t = relogio(d)
    lenta = (1 - np.cos(2 * np.pi * t / 2.5)) / 2
    curta = (1 - np.cos(2 * np.pi * (t - 5) / .3)) / 2
    hz = 560 * 2 ** (1.35 * np.where(t < 5, lenta, curta))
    voltas = np.cumsum(hz) / SR
    voltas *= round(voltas[-1]) / voltas[-1]
    y = sum(np.sin(2 * np.pi * k * voltas + k) / k ** 1.1 for k in range(1, 9))
    y = equaliza(y, [(400, 0), (1300, 4), (2800, 2), (6500, -14)])
    # Fachada do outro lado da rua devolve o som, também em círculo.
    return y + .22 * np.roll(equaliza(y, [(300, 0), (1500, -3), (4000, -18)]), amostras(.19))


def sino(hz, dura):
    return bate(dura, [(hz, dura * .9, 1), (hz * 2.76, dura * .4, .22), (hz * 5.4, dura * .2, .08)], .0009)


def bipe(hz, d):
    t = relogio(d)
    return (np.sin(2 * np.pi * hz * t) + .28 * np.sin(6 * np.pi * hz * t)) * contorno(d, [(0, -40), (.006, 0), (d - .01, 0), (d, -80)])


GRAUS = [0, 2, 4, 7, 9]


def tom(grau):
    """Grau da pentatônica a partir do dó5."""
    return 523.25 * 2 ** ((GRAUS[grau % 5] + 12 * (grau // 5)) / 12)


def lamina(grau, d=.45):
    h = tom(grau)
    return bate(d, [(h, d * .8, 1), (h * 3.98, d * .22, .25), (h * 9.7, d * .07, .09)], .0006)


def frase(*passos, d=.45):
    fim = max(q for _, q, _ in passos) + d + .02
    return rua(soma(fim, *[(lamina(g, d), db, q) for g, q, db in passos]), .2, -19, 5000)


def caneta():
    """O examinador anota: dois traços no papel e um toque grave."""
    def traco(d):
        return ruido(d, [(1300, -5), (3800, 0), (8000, -7)]) * vaivem(d, 60, 2) * contorno(d, [(0, -30), (d * .35, 0), (d, -80)])
    return rua(soma(.75, (traco(.1), -8, 0), (traco(.13), -7, .14), (bate(.4, [(294, .34, 1), (1170, .1, .3)], .0011), 0, .29), (bate(.4, [(277, .3, 1)], .0011), -5, .29)), .15, -20)


def folha():
    return ruido(.24, [(700, -6), (2600, 0), (7500, -6)]) * vaivem(.24, 30, 2) * contorno(.24, [(0, -40), (.07, -4), (.14, 0), (.24, -80)])


def gera():
    for nome, tons, brilho, alvo in (("buzina_carro", (392, 494), .75, -18), ("buzina_moto", (440,), .55, -20), ("buzina_pesado", (165, 208, 247), .6, -16)):
        semente(nome)
        grava(nome, corneta(tons, brilho), alvo, True)
        tomadas(nome.replace("buzina", "toque"), 2, alvo, lambda t=tons, b=brilho: buzinada(t, b, dado(.3, .55) + (.3 if t[0] < 200 else 0)))
    semente("sirene")
    grava("sirene", sirene(), -18, True)
    for nome, quantas, alvo, receita in (
            ("painel_cinto", 1, -26, lambda: sino(880, .9)), ("painel_porta", 1, -26, lambda: soma(1.1, (sino(698, .7), 0, 0), (sino(587, .8), -1, .2))),
            ("painel_pronto", 1, -26, lambda: soma(1.0, (sino(784, .6), 0, 0), (sino(1175, .8), -1, .13))), ("re_bipe", 1, -23, lambda: rua(bipe(1050, .4), .2, -20)),
            ("pedestre_toque", 1, -25, lambda: bate(.16, [(860, .11, 1), (1720, .06, .35), (3300, .03, .15)], .0004)),
            ("ui_toque", 3, -27, lambda: soma(.12, (lamina(5 + int(dado(0, 2.99)), .1), 0, 0))), ("ui_confirma", 1, -24, lambda: frase((5, 0, -2), (8, .07, 0))),
            ("ui_volta", 1, -26, lambda: frase((5, 0, 0), (2, .07, -2))), ("ui_erro", 1, -23, lambda: frase((0, 0, 0), (0, .1, -1), d=.2)), ("ui_chave", 1, -27, lambda: lamina(7, .14)),
            ("ui_pagina", 2, -29, folha), ("ui_meta", 1, -23, lambda: frase((7, 0, -3), (9, .08, -1), (12, .16, 0))), ("ui_infracao", 1, -21, caneta),
            ("ui_aprovado", 1, -20, lambda: frase((0, 0, -3), (2, .11, -2), (4, .22, -1), (5, .33, 0), (7, .33, -2), (10, .5, -1), d=.9)),
            ("ui_reprovado", 1, -22, lambda: frase((4, 0, 0), (2, .2, -1), (1, .4, -2), (0, .66, 0), d=.7))):
        tomadas(nome, quantas, alvo, receita)
