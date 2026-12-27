"""O que o veículo faz contra o chão, o ar e a água. Tudo em laço."""
from sint import *


def asfalto():
    d = 5.0
    ronco = ruido(d, [(60, -4), (140, 0), (420, -9)]) * vaivem(d, 6, 1.2)
    textura = ruido(d, [(500, -6), (1100, 0), (2600, -8), (6000, -22)]) * vaivem(d, 40, 1.6)
    return ronco + textura * .55


def molhado():
    """O sulco joga a água para trás: chuveiro largo que nunca para."""
    d = 5.0
    return ruido(d, [(500, -10), (1800, -2), (4500, 0), (9000, -4)]) * vaivem(d, 25, .9) + ruido(d, [(150, -4), (600, 0), (1500, -10)]) * .5


def pedrisco(d, por_segundo, hz):
    ev = []
    for _ in range(int(por_segundo * d)):
        h = dado(*hz)
        ev.append((dado(0, d), bate(.02, [(h, .010, 1), (h * 1.72, .006, .6)], .00012), sorte.lognormal(-1.2, .8)))
    y = espalha(d, ev)
    return y / np.std(y)


def terra():
    d = 5.0
    return ruido(d, [(50, -2), (120, 0), (500, -12)]) * vaivem(d, 8, 2.4) + pedrisco(d, 220, (900, 5200)) * .55 + ruido(d, [(400, -4), (1500, 0), (5000, -12)]) * .3


def grama():
    d = 5.0
    return ruido(d, [(50, 0), (200, -4), (450, -16)]) * vaivem(d, 7, 2) + ruido(d, [(1200, -8), (3500, 0), (8000, -6)]) * vaivem(d, 18, 2.6) * .5


def pedra():
    """Calçamento: uma pancada por pedra, no compasso do passo entre elas."""
    d = 5.0
    passos = 110
    ev = [((k + sorte.normal(0, .13)) * d / passos, bate(.09, [(82, .07, 1), (190, .05, .8), (430, .03, .7), (980, .016, .35)], .0016), dado(.5, 1.1)) for k in range(passos)]
    y = espalha(d, ev)
    return y / np.std(y) + ruido(d, [(70, 0), (300, -3), (1400, -16)]) * .4


def chia():
    """Borracha prendendo e soltando: dente de serra que treme no tom, em três blocos
    da banda de rodagem com afinações próximas."""
    d = 3.5
    n = amostras(d)
    y = np.zeros(n)
    for hz, peso in ((655, .8), (812, 1), (1043, .55)):
        foge = ruido(d, [(2, -4), (9, 0), (30, -6)]) * hz * .009
        foge -= foge.mean()
        fase = np.cumsum(round(hz * d) / d + foge) / SR
        fase += np.arange(n) / n * (np.round(fase[-1]) - fase[-1])
        for k in range(1, 7):
            y += peso * np.sin(2 * np.pi * k * fase + k * k) / k ** 1.25 * vaivem(d, 55, 1.6)
    return equaliza(y, [(500, 0), (1800, 2), (5000, -6), (10000, -16)]) / 2 + ruido(d, [(1500, -6), (3200, 0), (7000, -8)]) * .22


def arrasta_solto():
    d = 3.0
    return ruido(d, [(200, -4), (700, 0), (2800, -6), (7000, -18)]) * vaivem(d, 30, 2.4) + pedrisco(d, 300, (700, 4000)) * .45


def raspa_metal():
    d = 3.0
    atrito = ruido(d, [(200, 0), (9000, 0)]) * np.clip(vaivem(d, 90, 5), 0, 6)
    modos = [(395, 9), (690, 14), (1130, 12), (1610, 15), (2370, 11), (3480, 12), (5100, 6)]
    pts = []
    for hz, db in modos:
        pts += [(hz * .93, 0), (hz, db), (hz * 1.07, 0)]
    return equaliza(atrito, pts) * vaivem(d, 6, 1.6)


def vento():
    d = 8.0
    return ruido(d, [(70, -8), (220, 0), (700, -5), (2500, -17)]) * vaivem(d, 1.2, 1.8) + ruido(d, [(1500, -6), (3800, 0), (8000, -8)]) * vaivem(d, 1.8, 2.5) * .16


def chuva(aberta):
    """Estéreo. Fora: cortina clara e gota no asfalto. Dentro: teto de lata tamborilando."""
    d = 10.0
    lados = []
    for _ in range(2):
        if aberta:
            y = ruido(d, [(400, -12), (1500, -3), (5000, 0), (10000, -5)])
            faixa, queda, qtd, peso = (1600, 4800), .012, 120, .5
        else:
            y = ruido(d, [(120, -4), (350, 0), (900, -6), (3000, -18)])
            faixa, queda, qtd, peso = (420, 1500), .045, 170, .9
        ev = [(dado(0, d), bate(queda * 2.2, [(h, queda, 1), (h * 2.31, queda * .5, .5)], .0003), sorte.lognormal(-1.5, .7)) for h in (dado(*faixa) for _ in range(int(qtd * d)))]
        g = espalha(d, ev)
        lados.append(y * vaivem(d, .6, .7) + g / np.std(g) * peso)
    return np.stack(lados, 1)


def gera():
    for nome, receita, alvo in (
            ("piso_asfalto", asfalto, -24), ("piso_molhado", molhado, -24), ("piso_terra", terra, -23), ("piso_grama", grama, -24), ("piso_pedra", pedra, -22),
            ("pneu_chia", chia, -20), ("pneu_arrasta", arrasta_solto, -21), ("metal_raspa", raspa_metal, -20), ("vento_carro", vento, -24),
            ("chuva_rua", lambda: chuva(True), -26), ("chuva_teto", lambda: chuva(False), -26)):
        semente(nome)
        grava(nome, receita(), alvo, True)
