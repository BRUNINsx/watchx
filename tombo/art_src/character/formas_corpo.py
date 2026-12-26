"""Campos de distância do corpo do voluntário. Frente = -Y, esquerda do personagem = +X.
A cabeça é modelada grande e encolhe na montagem (ver `ajusta_cabeca` em gerar_voluntario)."""
import numpy as np

import detalhes as dt
from sdf import *

OMBRO, COTOVELO, PUNHO = (0.192, 0.0654, 1.4408), (0.4663, 0.0701, 1.4408), (0.7389, 0.0654, 1.4408)
QUADRIL, JOELHO, TORNOZELO = (0.089, -0.0014, 0.9321), (0.089, 0.0014, 0.5318), (0.089, 0.0358, 0.1037)
OLHO = (0.0475, -0.0985, 1.683)      # centro do globo (lado esquerdo)
OLHO_R = (0.0335, 0.0320, 0.0375)
BOCA_Z = 1.5815


def cranio():
    """Cabeça sem nariz, orelha nem pescoço: base de cabelo e chapéu."""
    return uniao(elipsoide((0, 0.014, 1.728), (0.130, 0.137, 0.122)), elipsoide((0, -0.020, 1.640), (0.118, 0.106, 0.100)), k=0.10)


def _na_face(f, x, z):
    """y da superfície da frente em (x, z)."""
    a, b = -0.20, -0.02
    for _ in range(30):
        m = (a + b) / 2
        if f(np.array([[x, m, z]]))[0] > 0:
            a = m
        else:
            b = m
    return (a + b) / 2


def _orelha():
    c, R = (0.1375, 0.024, 1.668), rot(8, 0, 20)
    o = elipsoide(c, (0.0105, 0.0295, 0.0400), R)
    aro = toro((0.1425, 0.0255, 1.6715), 0.0285, 0.0052, R @ rot(0, 90, 0), (1.22, 0.92, 1.0))
    o = uniao(o, aro, k=0.007)
    o = corta(o, elipsoide((0.1540, 0.0165, 1.6700), (0.0120, 0.0150, 0.0225), R), k=0.008)
    o = uniao(o, elipsoide((0.1330, 0.0055, 1.6310), (0.0105, 0.0125, 0.0140)), k=0.014)
    o = uniao(o, elipsoide((0.1330, -0.0060, 1.6620), (0.0085, 0.0070, 0.0095)), k=0.010)
    o = uniao(o, tubo([(0.1455, 0.0330, 1.6900), (0.1450, 0.0290, 1.6660), (0.1400, 0.0190, 1.6460)], [0.0035, 0.0045, 0.0040]), k=0.008)
    o = uniao(o, elipsoide((0.1290, 0.0020, 1.6440), (0.0085, 0.0130, 0.0150)), k=0.010)     # fecha o vão do lóbulo
    c = v(0.1290, 0.018, 1.664)      # encolhe em volta da base
    return lambda P: o((P - c) / 0.86 + c) * 0.86


def cabeca():
    cr = elipsoide((0, 0.014, 1.728), (0.130, 0.137, 0.122))
    face = elipsoide((0, -0.020, 1.640), (0.110, 0.104, 0.100))
    m = uniao(cr, face, k=0.10)
    m = uniao(m, elipsoide((0, -0.036, 1.588), (0.084, 0.080, 0.052)), k=0.05)
    m = uniao(m, tubo([(0.092, 0.004, 1.612), (0.070, -0.056, 1.573), (0.026, -0.104, 1.553)], [0.025, 0.024, 0.019], k=0.02), k=0.045)
    m = uniao(m, elipsoide((0, -0.110, 1.550), (0.027, 0.018, 0.018)), k=0.030)
    m = uniao(m, elipsoide((0.070, -0.078, 1.636), (0.037, 0.030, 0.030), rot(0, -18, 0)), k=0.050)      # maçã do rosto
    m = uniao(m, elipsoide((0.046, -0.101, 1.741), (0.050, 0.020, 0.0150), rot(0, 9, 13)), k=0.040)      # arcada
    m = uniao(m, elipsoide((0, -0.102, 1.590), (0.043, 0.028, 0.034)), k=0.040)                          # volume da boca
    m = corta(m, elipsoide((0.0485, -0.1400, 1.683), (0.0370, 0.0300, 0.0360)), k=0.024)
    # Nariz: ponte que nasce entre os olhos, ponta redonda, asas e base.
    nariz = uniao(cone((0, -0.106, 1.704), (0, -0.1430, 1.652), 0.0105, 0.0135), elipsoide((0, -0.1475, 1.6430), (0.0180, 0.0180, 0.0160)),
                  elipsoide((0.0180, -0.1360, 1.6350), (0.0110, 0.0145, 0.0112)), cone((0, -0.1480, 1.6310), (0, -0.1280, 1.6230), 0.0065, 0.0060), k=0.013)
    m = uniao(m, nariz, k=0.016)
    # Lábios: dois rolos assentados na superfície, com arco do cupido.
    y = lambda x, z, dentro: _na_face(m, x, z) + dentro
    cima = tubo([(x, y(x, z, r * 0.55), z) for x, z, r in ((0, 1.5880, 0.0050), (0.010, 1.5893, 0.0055), (0.023, 1.5868, 0.0044), (0.0375, 1.5862, 0.0018))], [0.0050, 0.0056, 0.0046, 0.0020])
    baixo = tubo([(x, y(x, z, r * 0.45), z) for x, z, r in ((0, 1.5735, 0.0070), (0.013, 1.5742, 0.0066), (0.025, 1.5776, 0.0046), (0.0365, 1.5848, 0.0018))], [0.0070, 0.0066, 0.0048, 0.0020])
    m = uniao(m, uniao(cima, baixo, k=0.0015), k=0.005)
    f = espelha(uniao(m, _orelha(), k=0.010))
    pescoco = cone((0, 0.036, 1.40), (0, 0.012, 1.60), 0.0600, 0.0560)
    musculo = espelha(tubo([(0.018, -0.022, 1.462), (0.046, -0.022, 1.530), (0.078, 0.012, 1.618)], [0.0085, 0.0125, 0.0120]))
    pescoco = uniao(pescoco, musculo, k=0.022)
    pescoco = uniao(pescoco, elipsoide((0, -0.044, 1.518), (0.011, 0.010, 0.014)), k=0.018)
    # Colo: a parte do tronco que aparece dentro da gola.
    colo = inter(desloca(tronco(), -0.0045), elipsoide((0, 0.010, 1.445), (0.108, 0.100, 0.075)), k=0.01)
    return uniao(f, uniao(pescoco, colo, k=0.022), k=0.034)


def cabeca_detalhe():
    f = cabeca()
    narina = espelha(elipsoide((0.0095, -0.1430, 1.6265), (0.0046, 0.0068, 0.0042), rot(0, 0, 14)))
    risco = [(x, _na_face(f, x, z), z) for x, z in ((0, 1.5808), (0.012, 1.5818), (0.025, 1.5822), (0.0395, 1.5876))]
    bigode = [(x, _na_face(f, x, z), z) for x, z in ((0.0255, 1.6290), (0.0345, 1.6120), (0.0400, 1.5930))]
    queixo = [(x, _na_face(f, x, z), z) for x, z in ((0, 1.5630), (0.012, 1.5640), (0.020, 1.5670))]
    olheira = [(x, _na_face(f, x, z), z) for x, z in ((0.0220, 1.6500), (0.0450, 1.6410), (0.0700, 1.6480))]
    filtro = [(0.0042, _na_face(f, 0.0042, z), z) for z in (1.6130, 1.5960)]

    def g(P):
        d = -smin(-f(P), narina(P), 0.003)
        d = d + dt.sulco(dt.poli(P, risco)[0], 0.0016, 0.0011) + dt.sulco(dt.poli(P, bigode)[0], 0.0070, 0.0006)
        d = d + dt.sulco(dt.poli(P, queixo)[0], 0.0055, 0.0014) + dt.sulco(dt.poli(P, olheira)[0], 0.0050, 0.0007)
        d = d - dt.sulco(dt.poli(P, filtro)[0], 0.0022, 0.0007)
        return d
    return g


DEDOS = ((0.0285, 0.0205, 0.842, 0.967, 0.0146, 0.0118), (0.0560, 0.0545, 0.846, 0.978, 0.0150, 0.0121),
         (0.0835, 0.0885, 0.842, 0.966, 0.0144, 0.0117), (0.1090, 0.1205, 0.832, 0.942, 0.0126, 0.0102))
JUNTAS = ((0.8995, 0.9343), (0.9028, 0.9367), (0.8973, 0.9282), (0.8868, 0.9144))


def mao():
    """Mão esquerda (T-pose, palma para baixo), dedos em leque, juntas e almofadas marcadas."""
    z = 1.4400
    palma = caixa((0.8020, 0.0690, z), (0.060, 0.0495, 0.0190), 0.0180)
    dorso = elipsoide((0.812, 0.066, z + 0.0075), (0.056, 0.045, 0.0195))
    f = uniao(palma, dorso, k=0.02)
    f = uniao(f, elipsoide((0.795, 0.104, z - 0.011), (0.040, 0.019, 0.0145)), k=0.016)              # hipotenar
    f = uniao(f, cone((0.763, 0.036, 1.428), (0.803, 0.010, 1.402), 0.0235, 0.0200), k=0.028)       # tenar
    f = uniao(f, cone((0.700, 0.0654, 1.4408), (0.770, 0.0654, z), 0.0345, 0.0290, ((0, 0, 1), 0.80)), k=0.035)
    dedos = []
    for (y0, y1, x0, x1, r0, r1), (j2, j3) in zip(DEDOS, JUNTAS):
        m = lambda x: (x, y0 + (y1 - y0) * (x - x0) / (x1 - x0), z - 0.0035 * ((x - x0) / (x1 - x0)) ** 2)
        d = tubo([m(x0), m((x0 + j2) / 2), m(j2), m((j2 + j3) / 2), m(j3), m(x1)],
                 [r0 * 1.02, r0 * 0.95, r0 * 1.00, r0 * 0.89, r0 * 0.91, r1], k=0.003)
        dedos.append(uniao(d, elipsoide((x0 + 0.010, y0, z + 0.010), (0.013, 0.0105, 0.0085)), k=0.010))   # nó do dedo
    f = uniao(f, uniao(*dedos), k=0.009)
    pol = tubo([(0.800, 0.012, 1.4005), (0.822, 0.0005, 1.3880), (0.839, -0.0085, 1.3785), (0.853, -0.0160, 1.3705), (0.868, -0.024, 1.3620)],
               [0.0180, 0.0160, 0.0168, 0.0152, 0.0128], k=0.005)
    return uniao(f, pol, k=0.012)


def _unhas():
    """(centro, eixo do dedo, para cima) de cada unha."""
    u = [((x1 - 0.0025, y1, 1.4365 + r1 * 0.72), (1, (y1 - y0) / (x1 - x0), -0.35), (0.35, 0, 1), r1) for y0, y1, x0, x1, r0, r1 in DEDOS]
    e = np.array([0.0288, -0.0155, -0.0165])
    c = np.cross(np.cross(e, [0.5, 0.75, 0.6]), e)
    c /= np.linalg.norm(c)
    u.append((tuple(np.array([0.8685, -0.0245, 1.3615]) + c * 0.0105), tuple(e), tuple(c), 0.0132))
    return u


def _unha(P, c, e, n, r):
    """Coordenadas elípticas no plano da unha (< 1 dentro)."""
    e, n = v(*e), v(*n)
    e = e / np.linalg.norm(e)
    n = n / np.linalg.norm(n)
    q = np.abs(P) * [1, 0, 0] + P * [0, 1, 1] - v(*c)
    a, b, h = q @ e, q @ np.cross(n, e), q @ n
    return (np.abs((a - 0.001) / 0.0098) ** 2.6 + np.abs(b / (r * 0.74)) ** 2.6) ** (1 / 2.6) + 40 * np.maximum(-h - 0.007, 0) / 0.007


def mao_detalhe(f):
    unhas = _unhas()

    def g(P):
        Q = np.abs(P) * [1, 0, 0] + P * [0, 1, 1]
        d = f(P)
        for c, e, n, r in unhas:
            k = _unha(P, c, e, n, r)
            d = d - 0.0006 * dt.suave(1.0, 0.86, k) + 0.0006 * np.exp(-((k - 1.10) / 0.10) ** 2)
        for (y0, y1, x0, x1, r0, r1), js in zip(DEDOS, JUNTAS):
            y = y0 + (y1 - y0) * (Q[:, 0] - x0) / (x1 - x0)
            perto = np.exp(-((Q[:, 1] - y) / 0.010) ** 4) * (Q[:, 2] > 1.40)
            for j in js:
                for o in (-0.0030, 0.0, 0.0030):      # rugas de cima
                    d = d + perto * dt.sulco(Q[:, 0] - j - o, 0.0009, 0.00045) * (Q[:, 2] > 1.443)
                d = d + perto * dt.sulco(Q[:, 0] - j, 0.0012, 0.0007) * (Q[:, 2] < 1.436)
            # Tendão no dorso da mão.
            t, _ = dt.poli(P, [(0.765, 0.0654 + (y0 - 0.0654) * 0.35, 1.462), (x0 + 0.004, y0, 1.461)])
            d = d - dt.sulco(t, 0.0040, 0.0011)
        for l in (((0.770, 0.047, 1.419), (0.800, 0.043, 1.419), (0.828, 0.028, 1.421)), ((0.822, 0.022, 1.421), (0.812, 0.060, 1.420), (0.800, 0.100, 1.420)),
                  ((0.838, 0.050, 1.421), (0.828, 0.080, 1.420), (0.822, 0.112, 1.422))):
            d = d + dt.sulco(dt.poli(P, l)[0], 0.0015, 0.0010)
        for x in (0.7410, 0.7475):                    # dobra do punho
            d = d + dt.sulco(Q[:, 0] - x, 0.0013, 0.0006) * (Q[:, 2] < 1.436)
        return d
    return g


def mao_claridade(P, n):
    k = np.min([_unha(P, *u) for u in _unhas()], 0)
    return 1 + 0.30 * dt.suave(1.0, 0.9, k) - 0.14 * np.exp(-((k - 1.12) / 0.10) ** 2)


def braco():
    """Do ombro ao punho; a mão entra fundida."""
    f = membro(0, [(0.27, 0.0665, 1.441, 0.0485), (0.31, 0.067, 1.442, 0.0500), (0.38, 0.069, 1.4415, 0.0460),
                   (0.4663, 0.0701, 1.4408, 0.0405), (0.535, 0.0675, 1.440, 0.0470), (0.60, 0.066, 1.4405, 0.0435), (0.68, 0.0655, 1.4408, 0.0350),
                   (0.7389, 0.0654, 1.4408, 0.0315)])
    f = uniao(f, elipsoide((0.345, 0.046, 1.442), (0.075, 0.036, 0.038)), elipsoide((0.350, 0.092, 1.440), (0.070, 0.030, 0.038)), k=0.022)   # bíceps e tríceps
    f = uniao(f, elipsoide((0.5350, 0.046, 1.446), (0.062, 0.028, 0.034)), k=0.022)
    f = uniao(f, elipsoide((0.4680, 0.1020, 1.4405), (0.020, 0.011, 0.014)), k=0.018)                    # cotovelo
    return uniao(f, mao(), k=0.02)


def perna():
    f = membro(2, [(0.085, 0.089, 0.0350, 0.0345), (0.135, 0.089, 0.0350, 0.0350), (0.20, 0.089, 0.0330, 0.0385), (0.30, 0.089, 0.0290, 0.0490), (0.38, 0.089, 0.0220, 0.0560),
                   (0.46, 0.089, 0.0080, 0.0520), (0.5318, 0.089, -0.004, 0.0525), (0.62, 0.089, -0.004, 0.0610), (0.90, 0.089, 0.0, 0.0820)])
    f = uniao(f, elipsoide((0.104, 0.052, 0.375), (0.034, 0.030, 0.078)), elipsoide((0.074, 0.050, 0.360), (0.030, 0.028, 0.070)), k=0.025)   # panturrilha
    f = uniao(f, elipsoide((0.089, -0.042, 0.534), (0.029, 0.020, 0.031)), elipsoide((0.089, -0.036, 0.482), (0.016, 0.014, 0.016)), k=0.022)  # joelho
    return uniao(f, elipsoide((0.126, 0.036, 0.107), (0.010, 0.013, 0.014)), elipsoide((0.054, 0.032, 0.113), (0.010, 0.013, 0.014)), k=0.014)  # tornozelo


def tronco():
    """Volume do corpo que as roupas vestem (nunca aparece)."""
    peito = elipsoide((0, 0.020, 1.335), (0.168, 0.114, 0.165))
    barriga = elipsoide((0, 0.000, 1.130), (0.132, 0.106, 0.170))
    quadril = elipsoide((0, 0.012, 0.965), (0.150, 0.118, 0.115))
    ombro = cone((0.05, 0.040, 1.452), (0.187, 0.062, 1.440), 0.064, 0.0575)
    peitoral = elipsoide((0.070, -0.066, 1.345), (0.070, 0.036, 0.055))
    f = uniao(peito, barriga, k=0.12)
    f = uniao(f, quadril, k=0.10)
    f = uniao(f, peitoral, k=0.05)
    return espelha(uniao(f, ombro, k=0.07))
