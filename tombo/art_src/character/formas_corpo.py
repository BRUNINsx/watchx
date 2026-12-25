"""Campos de distância do corpo do voluntário. Frente = -Y, esquerda do personagem = +X."""
from sdf import *

OMBRO, COTOVELO, PUNHO = (0.192, 0.0654, 1.4408), (0.4663, 0.0701, 1.4408), (0.7389, 0.0654, 1.4408)
QUADRIL, JOELHO, TORNOZELO = (0.089, -0.0014, 0.9321), (0.089, 0.0014, 0.5318), (0.089, 0.0358, 0.1037)
OLHO = (0.0480, -0.1005, 1.683)      # centro do globo (lado esquerdo)
OLHO_R = (0.0365, 0.0340, 0.0440)


def cranio():
    """Cabeça sem nariz, orelha nem pescoço: base de cabelo e chapéu."""
    return uniao(elipsoide((0, 0.014, 1.728), (0.130, 0.137, 0.122)), elipsoide((0, -0.020, 1.640), (0.118, 0.106, 0.100)), k=0.10)


def cabeca():
    cranio = elipsoide((0, 0.014, 1.728), (0.130, 0.137, 0.122))
    face = elipsoide((0, -0.020, 1.640), (0.118, 0.106, 0.100))
    mandibula = elipsoide((0, -0.036, 1.584), (0.100, 0.084, 0.058))
    queixo = elipsoide((0, -0.100, 1.550), (0.040, 0.022, 0.022))
    bochecha = elipsoide((0.066, -0.080, 1.612), (0.040, 0.036, 0.034))
    metade = uniao(cranio, face, k=0.10)
    metade = uniao(metade, mandibula, k=0.06)
    metade = uniao(metade, queixo, k=0.045)
    metade = uniao(metade, bochecha, k=0.05)
    testa = elipsoide((0.045, -0.100, 1.742), (0.058, 0.024, 0.020), rot(0, 8, 12))
    metade = uniao(metade, testa, k=0.04)
    # Órbita rasa: o globo assenta nela em vez de saltar.
    metade = corta(metade, elipsoide((0.050, -0.146, 1.683), (0.040, 0.026, 0.044)), k=0.03)
    ponte = cone((0, -0.116, 1.684), (0, -0.142, 1.644), 0.012, 0.018)
    ponta = elipsoide((0, -0.150, 1.638), (0.025, 0.024, 0.0215))
    asa = elipsoide((0.019, -0.134, 1.632), (0.013, 0.015, 0.012))
    nariz = uniao(ponte, ponta, asa, k=0.018)
    metade = uniao(metade, nariz, k=0.020)
    # Orelha: concha com cavidade e lóbulo.
    R = rot(8, 0, 22)
    orelha = elipsoide((0.142, 0.022, 1.668), (0.0145, 0.034, 0.043), R)
    orelha = uniao(orelha, elipsoide((0.134, 0.006, 1.631), (0.012, 0.016, 0.016)), k=0.02)
    orelha = corta(orelha, elipsoide((0.158, 0.012, 1.671), (0.013, 0.020, 0.027), R), k=0.012)
    metade = uniao(metade, orelha, k=0.012)
    f = espelha(metade)
    pescoco = cone((0, 0.036, 1.40), (0, 0.014, 1.60), 0.062, 0.054)
    return uniao(f, pescoco, k=0.04)


def mao():
    """Mão esquerda (T-pose, palma para baixo), dedos abertos em leque para caber grossos."""
    z = 1.4400
    palma = caixa((0.8020, 0.0690, z), (0.060, 0.0505, 0.0205), 0.0195)
    dorso = elipsoide((0.815, 0.068, z + 0.008), (0.055, 0.046, 0.020))
    polegar_base = cone((0.763, 0.036, 1.428), (0.803, 0.010, 1.402), 0.0235, 0.0205)
    f = uniao(palma, dorso, k=0.02)
    f = uniao(f, polegar_base, k=0.030)
    f = uniao(f, cone((0.700, 0.0654, 1.4408), (0.770, 0.0654, z), 0.0345, 0.0300, ((0, 0, 1), 0.80)), k=0.035)
    dedos = []
    for y0, y1, x0, x1, r0, r1 in (
            (0.0285, 0.0205, 0.842, 0.967, 0.0148, 0.0128),
            (0.0560, 0.0545, 0.846, 0.978, 0.0152, 0.0130),
            (0.0835, 0.0885, 0.842, 0.966, 0.0146, 0.0126),
            (0.1090, 0.1205, 0.832, 0.942, 0.0130, 0.0112)):
        m = lambda t: (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z - 0.0035 * t * t)
        dedos.append(tubo([m(0), m(0.5), m(1)], [r0, r0 * 0.97, r1], k=0.004))
    d = uniao(*dedos)
    f = uniao(f, d, k=0.010)
    pol = tubo([(0.800, 0.012, 1.4005), (0.839, -0.0085, 1.3785), (0.868, -0.024, 1.3620)], [0.0185, 0.0170, 0.0145], k=0.006)
    return uniao(f, pol, k=0.012)


def braco():
    """Do ombro ao punho; a mão entra fundida."""
    f = membro(0, [(0.27, 0.0665, 1.441, 0.0480), (0.31, 0.067, 1.442, 0.0490), (0.40, 0.069, 1.4415, 0.0450),
                   (0.4663, 0.0701, 1.4408, 0.0430), (0.545, 0.0675, 1.440, 0.0475), (0.65, 0.066, 1.4405, 0.0405),
                   (0.7389, 0.0654, 1.4408, 0.0335)])
    return uniao(f, mao(), k=0.02)


def perna():
    f = membro(2, [(0.135, 0.089, 0.0350, 0.0400), (0.20, 0.089, 0.0340, 0.0440), (0.36, 0.089, 0.0260, 0.0600),
                   (0.46, 0.089, 0.0080, 0.0560), (0.5318, 0.089, -0.004, 0.0555), (0.62, 0.089, -0.004, 0.0620),
                   (0.90, 0.089, 0.0, 0.0820)])
    joelho = elipsoide((0.089, -0.040, 0.532), (0.030, 0.022, 0.034))
    return uniao(f, joelho, k=0.03)


def tronco():
    """Volume do corpo que as roupas vestem (nunca aparece)."""
    peito = elipsoide((0, 0.020, 1.335), (0.166, 0.116, 0.165))
    barriga = elipsoide((0, 0.000, 1.130), (0.137, 0.112, 0.170))
    quadril = elipsoide((0, 0.012, 0.965), (0.152, 0.120, 0.115))
    ombro = cone((0.05, 0.040, 1.455), (0.185, 0.062, 1.438), 0.070, 0.060)
    f = uniao(peito, barriga, k=0.12)
    f = uniao(f, quadril, k=0.10)
    return espelha(uniao(f, ombro, k=0.07))
