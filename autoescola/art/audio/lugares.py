"""Fundos em estéreo (laço) e trovão. Nada de gravação: passarinho, grilo e carro ao
longe são tons e ruídos desenhados."""
from sint import *


class Palco:
    """Faixa estéreo circular: cada fonte entra com lado (-1..1) e distância."""

    def __init__(self, d):
        self.d = d
        self.y = np.zeros((amostras(d), 2))

    def fundo(self, curva, db, rapidez=.2, balanco=1.5):
        for c in range(2):
            self.y[:, c] += ruido(self.d, curva) * vaivem(self.d, rapidez, balanco) * 10 ** (db / 20)

    def poe(self, x, quando, lado, db, longe=0.0):
        if longe > 0:
            x = rua(equaliza(np.pad(x, (0, amostras(.05))), [(150, 0), (2500, -4 * longe), (6000, -12 * longe)]), .5 + longe, -10 + 6 * longe, 2500)
        i = (amostras(quando) + np.arange(len(x))) % len(self.y)
        x = x / np.max(np.abs(x)) * 10 ** (db / 20)
        lado = np.broadcast_to(lado, len(x)) if np.isscalar(lado) else np.interp(np.linspace(0, 1, len(x)), [0, 1], lado)
        np.add.at(self.y[:, 0], i, x * np.sqrt((1 - lado) / 2))
        np.add.at(self.y[:, 1], i, x * np.sqrt((1 + lado) / 2))


def assobio(pedacos):
    """Canto: lista de (duração, Hz no começo, no meio, no fim, pausa depois)."""
    partes = []
    for d, a, m, b, pausa in pedacos:
        x = nota(d, [(0, a), (d / 2, m), (d, b)])
        partes += [x * contorno(d, [(0, -50), (d * .25, 0), (d * .7, -1), (d, -80)]), np.zeros(amostras(pausa))]
    return np.concatenate(partes)


def bemtevi():
    k = dado(.95, 1.05)
    return assobio([(.17, 2300 * k, 2750 * k, 2600 * k, .05), (.1, 2550 * k, 2450 * k, 2300 * k, .05), (.38, 2900 * k, 3450 * k, 2350 * k, 0)])


def pardal():
    return assobio([(dado(.04, .07), dado(3400, 4600), dado(4200, 5400), dado(3200, 4200), dado(.05, .14)) for _ in range(int(dado(2, 7)))])


def rolinha():
    """Fogo-apagou: três notas graves e redondas."""
    return assobio([(.16, 620, 700, 660, .07), (.13, 660, 720, 690, .06), (.22, 640, 700, 600, 0)])


def rua_dia():
    p = Palco(27.0)
    p.fundo([(60, -4), (160, 0), (500, -12), (1500, -26)], -16)
    p.fundo([(1500, -6), (4200, 0), (9000, -8)], -33, .3, 3)
    for quando in (6.0, 6.45, 6.9, 7.35, 20.2, 20.65):       # alguém numa obra
        p.poe(bate(.15, [(690, .09, 1), (1270, .06, .7), (2240, .03, .4)], .0004), quando, .75, -31, .9)
    return p.y


def passaros():
    p = Palco(33.0)
    for quando, lado in ((1.5, .4), (3.1, .4), (15.0, -.6), (25.5, .2), (27.0, .2)):
        p.poe(bemtevi(), quando, lado, dado(-5, 0), .5)
    for quando, lado in ((8.0, -.7), (9.4, -.7), (10.8, -.7), (20.0, .8), (21.4, .8)):
        p.poe(rolinha(), quando, lado, -7, .5)
    for _ in range(22):
        p.poe(pardal(), dado(0, 33), dado(-1, 1), dado(-20, -8), dado(.3, .9))
    return p.y


def noite():
    p = Palco(24.0)
    p.fundo([(60, 0), (200, -6), (700, -22)], -17)
    t = relogio(p.d)
    for hz, cantos, lado, db in ((4080, 68, -.8, -20), (4530, 57, .7, -22), (3720, 92, 0, -28)):
        # Cada grilo: rajadas de três pulsos, em número inteiro no laço.
        ciclo = (t * cantos / p.d + dado(0, 1)) % 1.0
        pulsos = np.where(ciclo < .5, np.sin(np.pi * ciclo * 6) ** 2, 0)
        p.poe(np.sin(2 * np.pi * round(hz * p.d) / p.d * t) * pulsos * vaivem(p.d, .3, 2), 0, lado, db)
    for quando in (9.0, 9.5, 18.3):
        late = sum(np.sin(2 * np.pi * k * np.cumsum(np.interp(relogio(.16), [0, .05, .16], [430, 560, 350])) / SR) / k for k in range(1, 7))
        p.poe(late * contorno(.16, [(0, -30), (.02, 0), (.09, -2), (.16, -80)]), quando, .9, -30, 1.0)
    return p.y


def avenida():
    p = Palco(25.0)
    p.fundo([(50, -3), (130, 0), (420, -9), (1200, -22)], -10, .25, 1.6)
    for _ in range(12):
        d = dado(3, 6)
        grave = dado(110, 220)
        carro = ruido(d, [(grave * .6, -6), (grave, 0), (grave * 5, -7), (grave * 14, -24)]) * contorno(d, [(0, -60), (d / 2, 0), (d, -60)])
        s = 1 if dado(0, 1) > .5 else -1
        p.poe(carro, dado(0, 25), [-.9 * s, .9 * s], dado(-9, -2))
    return p.y


def trovao():
    d = 6.0
    y = np.zeros(amostras(d))
    quando = 0.0
    for k in range(int(dado(3, 6))):
        g = dado(1.2, 2.4)
        rola = ruido(g, [(30, 0), (90, 0), (260, -8), (900, -28)]) * vaivem(g, 9, 3) * contorno(g, [(0, -40), (dado(.05, .25), 0), (g, -80)])
        i = amostras(quando)
        rola = rola[: len(y) - i]
        y[i:i + len(rola)] += rola * np.exp(-quando / 2.2)
        quando += dado(.4, 1.0)
    return rua(equaliza(y, [(40, -8), (120, 0), (400, 5), (1200, 0)]), 1.0, -8, 700)


def gera():
    for nome, receita, alvo in (("fundo_dia", rua_dia, -31), ("fundo_passaros", passaros, -28), ("fundo_noite", noite, -32), ("fundo_avenida", avenida, -29)):
        semente(nome)
        grava(nome, receita(), alvo, True, 4)
    tomadas("trovao", 3, -24, trovao)
