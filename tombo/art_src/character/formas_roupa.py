"""Campos de distância das roupas. Cada peça envolve o corpo com folga própria."""
import numpy as np
from sdf import *
from formas_corpo import tronco, OMBRO, COTOVELO, PUNHO


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ruga(P, esc=1.0, s=0.0):
    """Ondulação irregular (soma de senos em direções diferentes), entre -1 e 1."""
    x, y, z = np.abs(P[:, 0]) * esc, P[:, 1] * esc, P[:, 2] * esc
    return (np.sin(z * 58 + x * 33 + y * 21 + s) + 0.7 * np.sin(x * 71 - z * 37 + y * 15 + 1.7 + s)
            + 0.5 * np.sin(y * 83 + z * 29 - x * 18 + 0.6 + s)) / 2.2


# --- Parte de cima --------------------------------------------------------------

def _corpo_solto(folga, barra, larg=0.0):
    """Tronco com queda reta até a barra (pano não entra na cintura como pele)."""
    f = desloca(tronco(), folga)
    saia = elipsoide((0, 0.004, 1.03), (0.158 + larg, 0.124 + larg, 0.30))
    f = uniao(f, saia, k=0.10)
    # Prolonga até a barra acompanhando o quadril; o corte vem depois.
    quadril = membro(2, [(barra - 0.08, 0, 0.008, 0.186 + larg), (barra, 0, 0.008, 0.183 + larg), (0.96, 0, 0.006, 0.170 + larg),
                         (1.10, 0, 0.002, 0.142 + larg)], 1.0)
    esp = lambda P: quadril(np.column_stack([P[:, 0], 0.008 + (P[:, 1] - 0.008) / 0.82, P[:, 2]])) * 0.86
    return uniao(f, esp, k=0.06)


def camiseta():
    f = _corpo_solto(0.010, 0.87)
    manga = membro(0, [(0.13, 0.054, 1.440, 0.070), (0.20, 0.062, 1.440, 0.0715), (0.30, 0.067, 1.436, 0.0735), (0.42, 0.068, 1.428, 0.0850)])
    f = uniao(f, espelha(manga), k=0.055)
    f = onda(f, lambda P: 0.0036 * ruga(P, 0.9) * suave(1.26, 1.06, P[:, 2])
             + 0.0030 * ruga(P, 1.2, 2.0) * suave(0.20, 0.27, np.abs(P[:, 0])))
    return f


def gola_camiseta():
    return toro((0, 0.0245, 1.4905), 0.0670, 0.0098, rot(17, 0, 0), (1.03, 1.0, 1.35))


def moletom():
    f = _corpo_solto(0.022, 0.86, 0.012)
    manga = membro(0, [(0.13, 0.054, 1.440, 0.079), (0.22, 0.063, 1.438, 0.0790), (0.34, 0.068, 1.436, 0.0715), (0.47, 0.070, 1.436, 0.0680),
                       (0.58, 0.068, 1.434, 0.0700), (0.665, 0.066, 1.436, 0.0660), (0.705, 0.0655, 1.4395, 0.050)])
    f = uniao(f, espelha(manga), k=0.06)
    ax = lambda P: np.abs(P[:, 0])
    f = onda(f, lambda P: 0.0050 * ruga(P * np.array([1.5, 0.8, 0.8]), 1.0, 1.0) * suave(0.40, 0.50, ax(P)) * suave(0.70, 0.64, ax(P))
             + 0.0032 * ruga(P, 0.9, 3.0) * suave(0.22, 0.30, ax(P))
             + 0.0045 * ruga(P, 0.9) * suave(1.14, 1.00, P[:, 2]) * suave(0.22, 0.18, ax(P)))
    # Punhos e barra de ribana: apertam o pano.
    punho = espelha(membro(0, [(0.695, 0.0654, 1.4395, 0.0480), (0.760, 0.0654, 1.4400, 0.0455)]))
    f = uniao(f, punho, k=0.012)
    # Capuz caído: rolo que nasce na frente do pescoço, engrossa atrás e termina em bico.
    rolo = uniao(cone((0.0, -0.066, 1.462), (0.060, -0.030, 1.478), 0.0150, 0.0210), cone((0.060, -0.030, 1.478), (0.094, 0.040, 1.500), 0.0210, 0.0290),
                 cone((0.094, 0.040, 1.500), (0.062, 0.112, 1.512), 0.0290, 0.0350), cone((0.062, 0.112, 1.512), (0.0, 0.140, 1.500), 0.0350, 0.0400), k=0.03)
    bico = uniao(elipsoide((0, 0.142, 1.440), (0.105, 0.040, 0.085)), elipsoide((0, 0.140, 1.360), (0.050, 0.030, 0.060)), k=0.06)
    capuz = uniao(espelha(rolo), bico, k=0.05)
    capuz = corta(capuz, elipsoide((0, 0.075, 1.530), (0.070, 0.062, 0.040)), k=0.02)
    f = uniao(f, capuz, k=0.012)
    # Bolso canguru: placa levemente saltada, mais larga embaixo.
    base = desloca(_corpo_solto(0.022, 0.86, 0.012), 0.009)
    corte = lambda P: np.maximum(np.maximum(np.abs(P[:, 2] - 1.000) - 0.066, np.abs(P[:, 0]) - 0.118 + 0.55 * np.maximum(P[:, 2] - 0.985, 0)), P[:, 1])
    bolso = inter(base, corte, k=0.010)
    return uniao(f, bolso, k=0.004)


def colete():
    f = _corpo_solto(0.024, 0.90, 0.010)
    acolch = lambda P: 0.0045 * np.abs(np.sin((P[:, 2] - 0.90) * np.pi / 0.082))  # gomos horizontais
    f = onda(f, lambda P: -acolch(P))
    gola = toro((0, 0.030, 1.497), 0.078, 0.017, rot(18, 0, 0), (1.04, 1.0, 1.35))
    return uniao(f, gola, k=0.012)


def manga_de_baixo():
    """Mangas brancas que aparecem sob o colete."""
    m = membro(0, [(0.075, 0.048, 1.430, 0.060), (0.19, 0.060, 1.440, 0.0665), (0.30, 0.067, 1.437, 0.070), (0.42, 0.068, 1.429, 0.081)])
    return onda(m, lambda P: 0.0028 * ruga(P, 1.2, 2.0) * suave(0.20, 0.27, P[:, 0]))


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


def calca():
    perna = membro(2, [(0.0, 0.0905, 0.030, 0.0750), (0.10, 0.0905, 0.031, 0.0735), (0.22, 0.0905, 0.029, 0.0700), (0.36, 0.091, 0.020, 0.0720),
                       (0.53, 0.092, 0.000, 0.0720), (0.70, 0.0935, -0.002, 0.0825), (0.90, 0.090, 0.004, 0.0930)])
    f = uniao(espelha(perna), _quadril(0.006), k=0.045)
    # Pano acumulado no tornozelo, vinco atrás do joelho e na virilha.
    return onda(_some_sob_barra(f), lambda P: 0.0065 * ruga(P * np.array([0.6, 0.8, 1.5]), 1.0, 0.4) * suave(0.30, 0.14, P[:, 2]) * suave(0.055, 0.085, P[:, 2])
                + 0.0042 * ruga(P, 1.1, 1.3) * np.exp(-((P[:, 2] - 0.53) / 0.085) ** 2) * suave(-0.05, 0.04, P[:, 1])
                + 0.0034 * ruga(P, 0.9, 2.2) * np.exp(-((P[:, 2] - 0.84) / 0.08) ** 2))


def bermuda():
    perna = membro(2, [(0.50, 0.107, 0.004, 0.0960), (0.62, 0.104, 0.003, 0.0940), (0.76, 0.098, 0.001, 0.0920), (0.90, 0.090, 0.004, 0.0950)])
    f = uniao(espelha(perna), _quadril(0.008), k=0.04)
    return onda(_some_sob_barra(f), lambda P: 0.0050 * np.sin(np.arctan2(P[:, 1], np.abs(P[:, 0]) - 0.10) * 5 + 0.6) * suave(0.78, 0.58, P[:, 2])
                + 0.0036 * ruga(P, 0.9, 2.2) * np.exp(-((P[:, 2] - 0.84) / 0.08) ** 2))


# --- Calçados (pé esquerdo) --------------------------------------------------------

def _contorno_sola(esc=1.0):
    """Planta do pé em 2D (vista de cima): bola na frente, cintura no meio, calcanhar."""
    def f(P):
        Q = P.copy()
        Q[:, 2] = 0
        a = cone((0.096, -0.150, 0), (0.092, -0.110, 0), 0.0560 * esc, 0.0590 * esc)(Q)
        b = cone((0.092, -0.110, 0), (0.089, 0.062, 0), 0.0560 * esc, 0.0480 * esc)(Q)
        dedo = cone((0.082, -0.178, 0), (0.092, -0.150, 0), 0.040 * esc, 0.052 * esc)(Q)
        return smin(smin(a, b, 0.03), dedo, 0.03)
    return f


def _sola(alt, esc, bico=0.012, topo_extra=0.0):
    c = _contorno_sola(esc)

    def f(P):
        # Ponta sobe um pouco (rocker) e o salto fica reto.
        z = P[:, 2] - bico * np.clip((-P[:, 1] - 0.135) / 0.09, 0, 1) ** 2
        dz = np.abs(z - alt * 0.5) - (alt * 0.5 - 0.007)
        d2 = c(P) + 0.007
        return np.hypot(np.maximum(dz, 0), np.maximum(d2, 0)) + np.minimum(np.maximum(dz, d2), 0) - 0.007
    return f


def tenis_sola():
    return _sola(0.036, 1.05)


def tenis_cabedal():
    bico = elipsoide((0.092, -0.138, 0.040), (0.052, 0.078, 0.046))
    meio = elipsoide((0.090, -0.060, 0.060), (0.047, 0.075, 0.056), rot(-14, 0, 0))
    calc = elipsoide((0.089, 0.048, 0.062), (0.0455, 0.056, 0.060))
    cano = cone((0.089, 0.022, 0.07), (0.089, 0.030, 0.118), 0.048, 0.0465)
    f = uniao(uniao(bico, meio, k=0.03), uniao(calc, cano, k=0.03), k=0.04)
    boca = cone((0.089, 0.026, 0.108), (0.089, 0.032, 0.20), 0.0375, 0.040)
    f = corta(f, boca, k=0.008)
    lingua = elipsoide((0.089, -0.026, 0.118), (0.026, 0.0115, 0.034), rot(-30, 0, 0))
    puxador = elipsoide((0.089, 0.073, 0.118), (0.012, 0.007, 0.018), rot(8, 0, 0))
    return uniao(f, lingua, puxador, k=0.010)


def meia():
    return tubo([(0.089, 0.030, 0.07), (0.089, 0.0345, 0.130), (0.089, 0.0345, 0.178)], [0.0415, 0.0425, 0.0445], k=0.01)


def cadarco():
    ps = []
    for i, (y, z) in enumerate(((-0.030, 0.1135), (-0.054, 0.1035), (-0.078, 0.0930), (-0.100, 0.0850))):
        w = 0.0235 + 0.002 * i
        ps.append(cone((0.090 - w, y - 0.003, z - 0.007), (0.090 + w, y + 0.003, z - 0.004 + 0.001 * i), 0.0048, 0.0048))
        ps.append(elipsoide((0.090, y, z - 0.001), (w * 0.9, 0.0055, 0.0055)))
    return uniao(*ps, k=0.004)


def bota_sola():
    base = _sola(0.040, 1.07, 0.010)
    salto = caixa((0.089, 0.050, 0.012), (0.046, 0.050, 0.013), 0.006)
    return uniao(base, salto, k=0.004)


def bota_cabedal():
    bico = elipsoide((0.092, -0.136, 0.050), (0.054, 0.080, 0.050))
    meio = elipsoide((0.090, -0.055, 0.075), (0.048, 0.080, 0.064), rot(-16, 0, 0))
    calc = elipsoide((0.089, 0.046, 0.066), (0.048, 0.060, 0.066))
    cano = tubo([(0.089, 0.020, 0.09), (0.089, 0.030, 0.17), (0.089, 0.028, 0.262)], [0.0505, 0.0520, 0.0580], k=0.03)
    f = uniao(uniao(bico, meio, k=0.03), uniao(calc, cano, k=0.03), k=0.05)
    f = onda(f, lambda P: 0.0022 * np.sin(P[:, 2] * 150 + P[:, 1] * 40) * suave(0.10, 0.13, P[:, 2]) * suave(0.21, 0.18, P[:, 2]))
    boca = cone((0.089, 0.028, 0.235), (0.089, 0.028, 0.34), 0.0480, 0.0505)
    gola = toro((0.089, 0.028, 0.258), 0.0535, 0.0085)
    return uniao(corta(f, boca, k=0.006), gola, k=0.004)


def bota_cadarco():
    ps = []
    for i, (y, z) in enumerate(((-0.0235, 0.232), (-0.0235, 0.200), (-0.0245, 0.168), (-0.0340, 0.138), (-0.0560, 0.1235))):
        ps.append(elipsoide((0.089, y - 0.002, z), (0.026, 0.0065, 0.0060)))
    return uniao(*ps)
