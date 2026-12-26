"""Campos de distância das roupas. Cada peça envolve o corpo com folga própria."""
import numpy as np
from sdf import *
from detalhes import pregas
from formas_corpo import tronco


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ruga(P, esc=1.0, s=0.0):
    """Ondulação irregular (soma de senos em direções diferentes), entre -1 e 1."""
    x, y, z = np.abs(P[:, 0]) * esc, P[:, 1] * esc, P[:, 2] * esc
    return (np.sin(z * 58 + x * 33 + y * 21 + s) + 0.7 * np.sin(x * 71 - z * 37 + y * 15 + 1.7 + s)
            + 0.5 * np.sin(y * 83 + z * 29 - x * 18 + 0.6 + s)) / 2.2


def _lado(P, frente):
    return suave(0.03, -0.02, P[:, 1]) if frente else suave(0.02, 0.07, P[:, 1])


def dobra(P, lista, frente=True):
    """Pregas desenhadas em (x, z) na frente ou nas costas: (x0, z0, x1, z1, largura, altura)."""
    m = _lado(P, frente)
    return pregas(P * [1, 0, 1], [((a, 0, b), (c, 0, d), l, h) for a, b, c, d, l, h in lista]) * m


def dobra_manga(P, lista):
    """Pregas na manga em (x, ângulo): 0 = trás, 90 = cima, 180 = frente, 270 = baixo."""
    a = np.degrees(np.arctan2(P[:, 2] - 1.437, P[:, 1] - 0.067)) % 360
    Q = np.column_stack([np.abs(P[:, 0]), a / 360 * 0.44, np.zeros(len(P))])
    r = 0
    for volta in (-0.44, 0, 0.44):
        r = r + pregas(Q + [0, volta, 0], [((x0, a0 / 360 * 0.44, 0), (x1, a1 / 360 * 0.44, 0), l, h) for x0, a0, x1, a1, l, h in lista], espelho=False)
    return r


# Pano solto no tronco: puxa da axila para o peito e amontoa na cintura.
TORSO_F = [(0.165, 1.335, 0.060, 1.255, 0.0232, 0.0040), (0.170, 1.290, 0.085, 1.170, 0.0261, 0.0044), (0.168, 1.215, 0.110, 1.075, 0.0247, 0.0040),
           (0.020, 1.120, 0.150, 1.020, 0.0261, 0.0036), (0.010, 1.010, 0.140, 0.955, 0.0232, 0.0040), (0.155, 1.100, 0.060, 1.060, 0.0203, 0.0032),
           (0.120, 0.930, 0.030, 0.915, 0.0188, 0.0028)]
TORSO_C = [(0.165, 1.340, 0.075, 1.230, 0.0247, 0.0040), (0.160, 1.260, 0.050, 1.140, 0.0261, 0.0040), (0.150, 1.110, 0.020, 1.040, 0.0275, 0.0048),
           (0.155, 1.030, 0.040, 0.985, 0.0247, 0.0044), (0.100, 0.960, 0.000, 0.930, 0.0203, 0.0032)]
MANGA_CURTA = [(0.215, 265, 0.330, 215, 0.0188, 0.0036), (0.225, 285, 0.345, 325, 0.0188, 0.0036), (0.250, 240, 0.360, 175, 0.0174, 0.0024), (0.250, 300, 0.350, 20, 0.0174, 0.0024)]
MANGA_LONGA = MANGA_CURTA[:2] + [(0.400, 170, 0.500, 215, 0.0188, 0.0044), (0.430, 140, 0.470, 230, 0.0174, 0.0048), (0.455, 120, 0.500, 250, 0.0174, 0.0044),
                                 (0.500, 150, 0.560, 260, 0.0188, 0.0040), (0.560, 90, 0.600, 260, 0.0174, 0.0036), (0.610, 20, 0.640, 220, 0.0159, 0.0048),
                                 (0.645, 100, 0.665, 330, 0.0159, 0.0052), (0.675, 0, 0.680, 200, 0.0130, 0.0048), (0.620, 200, 0.650, 380, 0.0159, 0.0044)]


# --- Parte de cima --------------------------------------------------------------

def _corpo_solto(folga, barra, larg=0.0):
    """Tronco com queda reta até a barra (pano não entra na cintura como pele)."""
    f = desloca(tronco(), folga)
    saia = elipsoide((0, 0.004, 1.03), (0.152 + larg, 0.120 + larg, 0.30))
    f = uniao(f, saia, k=0.10)
    # Prolonga até a barra acompanhando o quadril; o corte vem depois.
    quadril = membro(2, [(barra - 0.08, 0, 0.008, 0.176 + larg), (barra, 0, 0.008, 0.173 + larg), (0.96, 0, 0.006, 0.165 + larg),
                         (1.10, 0, 0.002, 0.142 + larg)], 1.0)
    esp = lambda P: quadril(np.column_stack([P[:, 0], 0.008 + (P[:, 1] - 0.008) / 0.82, P[:, 2]])) * 0.86
    return uniao(f, esp, k=0.06)


def _pregueia(f, torso=1.0, manga=MANGA_CURTA, amp_manga=1.0):
    return onda(f, lambda P: torso * (dobra(P, TORSO_F) + dobra(P, TORSO_C, False)) + amp_manga * dobra_manga(P, manga))


def camiseta():
    f = _corpo_solto(0.010, 0.87)
    manga = membro(0, [(0.13, 0.054, 1.440, 0.066), (0.20, 0.062, 1.440, 0.0655), (0.30, 0.067, 1.436, 0.0665), (0.42, 0.068, 1.429, 0.0750)])
    f = uniao(f, espelha(manga), k=0.055)
    f = onda(f, lambda P: 0.0022 * ruga(P, 0.9) * suave(1.26, 1.06, P[:, 2]))
    return _pregueia(f)


def gola_camiseta():
    return toro((0, 0.0245, 1.4905), 0.0670, 0.0098, rot(17, 0, 0), (1.03, 1.0, 1.35))


def _manga_longa(r=0.0):
    return espelha(membro(0, [(0.13, 0.054, 1.440, 0.072 + r), (0.22, 0.063, 1.438, 0.0700 + r), (0.34, 0.068, 1.436, 0.0670 + r), (0.47, 0.070, 1.436, 0.0640 + r),
                              (0.58, 0.068, 1.434, 0.0650 + r), (0.665, 0.066, 1.436, 0.0610 + r), (0.705, 0.0655, 1.4395, 0.049)]))


def _punho():
    return espelha(membro(0, [(0.695, 0.0654, 1.4395, 0.0470), (0.760, 0.0654, 1.4400, 0.0445)]))


def moletom():
    f = uniao(_corpo_solto(0.022, 0.86, 0.012), _manga_longa(), k=0.06)
    f = _pregueia(f, 1.25, MANGA_LONGA, 1.15)
    # Punho e barra de ribana apertam o pano, que estufa logo antes.
    f = onda(f, lambda P: -0.0060 * np.exp(-((P[:, 2] - 0.925) / 0.022) ** 2) + 0.0060 * suave(0.905, 0.895, P[:, 2]))
    f = uniao(f, _punho(), k=0.012)
    # Capuz caído: rolo que nasce na frente do pescoço, engrossa atrás e termina em bico.
    rolo = uniao(cone((0.0, -0.066, 1.462), (0.060, -0.030, 1.478), 0.0150, 0.0210), cone((0.060, -0.030, 1.478), (0.094, 0.040, 1.500), 0.0210, 0.0290),
                 cone((0.094, 0.040, 1.500), (0.062, 0.112, 1.512), 0.0290, 0.0350), cone((0.062, 0.112, 1.512), (0.0, 0.140, 1.500), 0.0350, 0.0400), k=0.03)
    bico = uniao(elipsoide((0, 0.142, 1.440), (0.105, 0.040, 0.085)), elipsoide((0, 0.140, 1.360), (0.050, 0.030, 0.060)), k=0.06)
    capuz = uniao(espelha(rolo), bico, k=0.05)
    capuz = corta(capuz, elipsoide((0, 0.075, 1.530), (0.070, 0.062, 0.040)), k=0.02)
    f = uniao(f, capuz, k=0.012)
    base = desloca(_corpo_solto(0.022, 0.86, 0.012), 0.009)
    return uniao(f, inter(base, bolso_canguru, k=0.010), k=0.004)


def bolso_canguru(P):
    return np.maximum(np.maximum(np.abs(P[:, 2] - 1.000) - 0.066, np.abs(P[:, 0]) - 0.118 + 0.55 * np.maximum(P[:, 2] - 0.985, 0)), P[:, 1])


def colete():
    f = _corpo_solto(0.024, 0.90, 0.008)
    acolch = lambda P: 0.0050 * np.abs(np.sin((P[:, 2] - 0.90) * np.pi / 0.082))  # gomos horizontais
    f = onda(f, lambda P: -acolch(P))
    gola = toro((0, 0.030, 1.497), 0.078, 0.017, rot(18, 0, 0), (1.04, 1.0, 1.35))
    return uniao(f, gola, k=0.012)


def manga_de_baixo():
    """Mangas brancas que aparecem sob o colete."""
    m = membro(0, [(0.075, 0.048, 1.430, 0.060), (0.19, 0.060, 1.440, 0.0660), (0.30, 0.067, 1.437, 0.0675), (0.42, 0.068, 1.429, 0.0760)])
    return onda(m, lambda P: 0.9 * dobra_manga(P, MANGA_CURTA))


def camisa():
    """Camisa de botão aberta no colarinho, manga dobrada até o cotovelo."""
    f = _corpo_solto(0.013, 0.86, 0.003)
    manga = membro(0, [(0.13, 0.054, 1.440, 0.068), (0.20, 0.062, 1.440, 0.0670), (0.30, 0.067, 1.437, 0.0660), (0.40, 0.069, 1.436, 0.0650), (0.50, 0.070, 1.436, 0.0640)])
    f = _pregueia(uniao(f, espelha(manga), k=0.055), 1.1, MANGA_CURTA, 1.1)
    dobrada = espelha(membro(0, [(0.352, 0.0685, 1.436, 0.0705), (0.41, 0.0690, 1.436, 0.0715)]))
    f = uniao(f, inter(dobrada, lambda P: np.maximum(0.352 - np.abs(P[:, 0]), np.abs(P[:, 0]) - 0.45), k=0.006), k=0.004)
    vista = inter(desloca(_corpo_solto(0.013, 0.86, 0.003), 0.0045), lambda P: np.maximum(np.abs(P[:, 0]) - 0.0165, np.maximum(P[:, 1], P[:, 2] - 1.42)), k=0.003)
    return uniao(f, vista, k=0.002)


def gola_camisa():
    """Pé de gola e duas pontas viradas."""
    pe = toro((0, 0.0270, 1.4950), 0.0650, 0.0085, rot(20, 0, 0), (1.04, 1.0, 1.9))
    volta = uniao(tubo([(0.0, 0.106, 1.512), (0.050, 0.088, 1.508), (0.080, 0.036, 1.492), (0.066, -0.022, 1.470), (0.036, -0.052, 1.456)],
                       [0.0125, 0.0125, 0.0130, 0.0120, 0.0100], k=0.01),
                  cone((0.050, -0.050, 1.458), (0.062, -0.094, 1.412), 0.0150, 0.0070, ((0.1, -0.8, 0.6), 0.45)),
                  cone((0.020, -0.058, 1.452), (0.062, -0.094, 1.412), 0.0100, 0.0070, ((0.1, -0.8, 0.6), 0.45)), k=0.012)
    return uniao(pe, espelha(volta), k=0.006)


GOLA_JAQUETA = toro((0, 0.030, 1.499), 0.0745, 0.0160, rot(18, 0, 0), (1.04, 1.0, 1.55))


def jaqueta():
    """Corpo da jaqueta colegial, sem mangas."""
    f = _corpo_solto(0.027, 0.89, 0.012)
    f = onda(f, lambda P: 1.1 * (dobra(P, TORSO_F[1:6]) + dobra(P, TORSO_C)))
    f = onda(f, lambda P: -0.0080 * np.exp(-((P[:, 2] - 0.965) / 0.026) ** 2) + 0.0070 * suave(0.945, 0.932, P[:, 2]))
    return uniao(f, GOLA_JAQUETA, k=0.010)


def manga_jaqueta():
    m = uniao(_manga_longa(0.003), membro(0, [(0.06, 0.048, 1.434, 0.064), (0.14, 0.055, 1.440, 0.0700)]), k=0.01)
    return uniao(onda(m, lambda P: 1.2 * dobra_manga(P, MANGA_LONGA)), _punho(), k=0.010)


# --- Parte de baixo --------------------------------------------------------------

def _quadril(folga):
    q = uniao(elipsoide((0, 0.010, 0.955), (0.150 + folga, 0.118 + folga, 0.12)),
              cone((0, 0.004, 1.06), (0, 0.006, 0.96), 0.128 + folga, 0.140 + folga, ((0, 1, 0), 0.82)), k=0.05)
    bumbum = elipsoide((0.062, 0.058, 0.905), (0.072, 0.068, 0.075))
    q = uniao(q, espelha(bumbum), k=0.05)
    return q


def _some_sob_barra(f):
    """A parte da calça que fica debaixo da blusa afina: não disputa espaço com a barra."""
    return onda(f, lambda P: 0.010 * suave(0.880, 0.925, P[:, 2]))


def dobra_perna(P, lista):
    """Pregas em volta da perna em (ângulo, z): 0 = fora, 90 = trás, 180 = dentro, 270 = frente."""
    a = np.degrees(np.arctan2(P[:, 1] - 0.012, np.abs(P[:, 0]) - 0.091)) % 360
    Q = np.column_stack([a / 360 * 0.46, np.zeros(len(P)), P[:, 2]])
    r = 0
    for volta in (-0.46, 0, 0.46):
        r = r + pregas(Q + [volta, 0, 0], [((a0 / 360 * 0.46, 0, z0), (a1 / 360 * 0.46, 0, z1), l, h) for a0, z0, a1, z1, l, h in lista], espelho=False)
    return r


VIRILHA = [(190, 0.835, 285, 0.880, 0.0203, 0.0040), (195, 0.800, 300, 0.840, 0.0203, 0.0036), (170, 0.810, 90, 0.845, 0.0217, 0.0044), (165, 0.770, 60, 0.800, 0.0203, 0.0032)]
JOELHO = [(40, 0.575, 140, 0.560, 0.0174, 0.0044), (50, 0.545, 150, 0.530, 0.0159, 0.0048), (35, 0.510, 135, 0.500, 0.0174, 0.0040), (120, 0.585, 215, 0.600, 0.0174, 0.0032),
          (330, 0.490, 400, 0.470, 0.0174, 0.0032), (210, 0.485, 280, 0.470, 0.0188, 0.0028), (60, 0.470, 160, 0.450, 0.0188, 0.0032)]
BARRA = [(250, 0.185, 370, 0.165, 0.0126, 0.0059), (170, 0.170, 290, 0.150, 0.0126, 0.0059), (20, 0.155, 150, 0.140, 0.0126, 0.0063), (230, 0.130, 350, 0.118, 0.0115, 0.0054),
         (100, 0.200, 200, 0.215, 0.0138, 0.0045), (300, 0.225, 390, 0.245, 0.0149, 0.0040), (60, 0.120, 170, 0.112, 0.0103, 0.0045), (190, 0.250, 270, 0.270, 0.0149, 0.0032)]


def _calca(larg=0.0, barra=0.0):
    perna = membro(2, [(0.0, 0.0905, 0.024, 0.0740 + barra), (0.10, 0.0905, 0.025, 0.0715 + barra), (0.22, 0.0905, 0.026, 0.0665 + larg), (0.36, 0.091, 0.020, 0.0670 + larg),
                       (0.53, 0.092, 0.000, 0.0680 + larg), (0.70, 0.0935, -0.002, 0.0795 + larg), (0.90, 0.090, 0.004, 0.0910)])
    return _some_sob_barra(uniao(espelha(perna), _quadril(0.005), k=0.045))


def calca():
    return onda(_calca(), lambda P: dobra_perna(P, VIRILHA + JOELHO + BARRA))


def bolso_cargo(folga):
    """Bolso de fole na lateral da coxa."""
    return espelha(caixa((0.1665, 0.004, 0.655), (0.0150 + folga, 0.052, 0.066), 0.010, rot(0, -4, 0)))


def cargo():
    f = onda(_calca(0.009, 0.004), lambda P: 1.15 * dobra_perna(P, VIRILHA + JOELHO + BARRA))
    f = uniao(f, bolso_cargo(0), k=0.006)
    aba = espelha(caixa((0.1735, 0.004, 0.700), (0.0135, 0.055, 0.020), 0.006, rot(0, -4, 0)))
    return uniao(f, aba, k=0.002)


def calca_moletom():
    """Jogger: afina no tornozelo e fecha com ribana."""
    f = onda(_calca(0.007), lambda P: 0.9 * dobra_perna(P, VIRILHA + JOELHO + [(a, z + 0.035, b, w + 0.035, l, h) for a, z, b, w, l, h in BARRA]))
    perna = membro(2, [(0.0, 0.0905, 0.032, 0.047), (0.125, 0.0905, 0.032, 0.047), (0.142, 0.0905, 0.032, 0.056), (0.175, 0.0905, 0.031, 0.075), (0.26, 0.0905, 0.029, 0.10), (0.4, 0.091, 0.02, 0.16), (1.2, 0.09, 0.0, 0.30)])
    return inter(f, espelha(perna), k=0.008)


def bermuda():
    perna = membro(2, [(0.50, 0.104, 0.004, 0.0900), (0.62, 0.102, 0.003, 0.0890), (0.76, 0.097, 0.001, 0.0890), (0.90, 0.090, 0.004, 0.0930)])
    f = uniao(espelha(perna), _quadril(0.007), k=0.04)
    f = onda(_some_sob_barra(f), lambda P: 0.0035 * np.sin(np.arctan2(P[:, 1], np.abs(P[:, 0]) - 0.10) * 5 + 0.6) * suave(0.78, 0.58, P[:, 2]))
    return onda(f, lambda P: dobra_perna(P, VIRILHA + [(280, 0.60, 330, 0.735, 0.015, 0.0040), (60, 0.62, 95, 0.74, 0.015, 0.0045), (215, 0.61, 235, 0.72, 0.014, 0.0040)]))
