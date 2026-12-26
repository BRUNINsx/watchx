"""Campos de distância dos calçados (pé esquerdo) e o detalhe fino de cada um."""
import numpy as np

import detalhes as dt
from detalhes import suave
from sdf import *

# Peito do pé por onde sobem os ilhoses: (y, z) de baixo para cima.
PEITO = [(-0.108, 0.0835), (-0.084, 0.0925), (-0.060, 0.1030), (-0.036, 0.1140)]


def _contorno_sola(esc=1.0):
    """Planta do pé em 2D (vista de cima): bola na frente, cintura no meio, calcanhar."""
    def f(P):
        Q = P.copy()
        Q[:, 2] = 0
        a = cone((0.097, -0.150, 0), (0.096, -0.105, 0), 0.0520 * esc, 0.0550 * esc)(Q)
        b = cone((0.096, -0.105, 0), (0.0895, -0.020, 0), 0.0530 * esc, 0.0430 * esc)(Q)
        c = cone((0.0895, -0.020, 0), (0.0890, 0.066, 0), 0.0430 * esc, 0.0440 * esc)(Q)
        dedo = cone((0.080, -0.180, 0), (0.094, -0.150, 0), 0.036 * esc, 0.050 * esc)(Q)
        return smin(smin(smin(a, b, 0.02), c, 0.02), dedo, 0.03)
    return f


def _bico(P, y0=-0.135, sobe=0.014):
    """A ponta sobe um pouco (rocker)."""
    Q = P.copy()
    Q[:, 2] = P[:, 2] - sobe * np.clip((-P[:, 1] + y0) / 0.09, 0, 1) ** 2
    return Q


def _sola(alt, esc, sobe=0.014, barriga=0.0, r=0.006):
    """Prancha com borda arredondada; `alt(y)` = altura do topo."""
    c = _contorno_sola(esc)

    def f(P):
        Q = _bico(P, sobe=sobe)
        h = alt(P[:, 1])
        t = np.clip(Q[:, 2] / h, 0, 1)
        dz = np.abs(Q[:, 2] - h * 0.5) - (h * 0.5 - r)
        d2 = c(P) + r - barriga * np.sin(np.pi * t)
        return np.hypot(np.maximum(dz, 0), np.maximum(d2, 0)) + np.minimum(np.maximum(dz, d2), 0) - r
    return f


def assenta(f, p, folga):
    """Leva o ponto até a superfície de `f` e afasta `folga`."""
    q = np.array([p], float)
    for _ in range(12):
        n = gradiente(f, q, 1e-3)
        q = q - np.clip(f(q) - folga, -0.01, 0.01)[:, None] * n
    return tuple(q[0])


def _lacos(cab, pares, w, r, laco=True):
    """Cadarço cruzado sobre o peito do pé: cada fio sai do ilhós e sobe para o par seguinte do outro lado."""
    ponta = lambda s, y, z: assenta(cab, (0.0905 + s * w, y, z), r * 0.2)
    fios = []
    for (y0, z0), (y1, z1) in zip(pares[:-1], pares[1:]):
        for s in (1, -1):
            m = assenta(cab, (0.0905, (y0 + y1) / 2, (z0 + z1) / 2), r * (1.0 + 0.7 * (s > 0)))
            fios.append(tubo([ponta(s, y0, z0), m, ponta(-s, y1, z1)], [r] * 3, k=0.002))
    y, z = pares[0]
    fios.append(tubo([ponta(-1, y, z), assenta(cab, (0.0905, y, z), r * 0.9), ponta(1, y, z)], [r] * 3, k=0.002))
    y, z = pares[-1]
    no = assenta(cab, (0.0905, y, z), r * 1.8)
    fios.append(elipsoide(no, (r * 1.9, r * 1.6, r * 1.5)))
    for s in (1, -1) if laco else ():      # laço: alça e ponta caídas de cada lado
        a = [assenta(cab, (0.0905 + s * dx, y + dy, z), r * k) for dx, dy, k in ((0.020, -0.004, 2.4), (0.033, -0.016, 1.4), (0.019, -0.017, 1.4))]
        fios.append(tubo([no, *a, no], [r] * 5, k=0.002))
        fios.append(tubo([no, assenta(cab, (0.0905 + s * 0.013, y - 0.022, z - 0.006), r * 1.6), assenta(cab, (0.0905 + s * 0.024, y - 0.036, z - 0.020), r)], [r, r, r * 0.9], k=0.002))
    return uniao(*fios)


def _boca(f, z, r, y, fundo=0.012, x=0.089):
    """Cano com borda plana e rebaixo raso: a perna atravessa o fundo do rebaixo num corte limpo."""
    f = inter(f, lambda P: P[:, 2] - z, k=0.004)
    return corta(f, lambda P: np.maximum(np.hypot(P[:, 0] - x, P[:, 1] - y) - r, z - fundo - P[:, 2]), k=0.003)


def _ilhos(P, pares, w, r=0.0042):
    """Distância ao ilhós mais próximo."""
    d = np.full(len(P), 1.0)
    for y, z in pares:
        d = np.minimum(d, np.hypot(np.hypot(P[:, 1] - y, P[:, 2] - z), 0.6 * (np.abs(P[:, 0] - 0.0905) - w)))
    return d


# --- Tênis -------------------------------------------------------------------------

def tenis_sola():
    return _sola(lambda y: 0.030 + 0.012 * suave(-0.06, 0.07, y), 1.05, barriga=0.0030)


def tenis_cabedal():
    bico = elipsoide((0.094, -0.142, 0.038), (0.0485, 0.074, 0.043))
    bola = elipsoide((0.096, -0.100, 0.050), (0.0490, 0.070, 0.044))
    meio = elipsoide((0.0905, -0.045, 0.066), (0.0415, 0.070, 0.054), rot(-20, 0, 0))
    calc = elipsoide((0.089, 0.048, 0.060), (0.0450, 0.055, 0.060))
    cano = tubo([(0.089, 0.018, 0.070), (0.089, 0.026, 0.100)], [0.0460, 0.0480], k=0.02)
    f = uniao(uniao(bico, bola, meio, k=0.03), uniao(calc, cano, k=0.025), k=0.03)
    # Gola acolchoada: baixa nos lados e sobe atrás e na lingueta.
    gola = espelha(tubo([(0.0, -0.022, 0.1200), (0.0330, 0.000, 0.1140), (0.0440, 0.032, 0.1110), (0.0290, 0.066, 0.1200), (0.0, 0.078, 0.1270)], [0.0060, 0.0075, 0.0080, 0.0075, 0.0065], k=0.01))
    f = uniao(f, lambda P: gola(P - [0.089, 0, 0]), k=0.010)
    f = corta(f, lambda P: np.maximum(np.hypot(P[:, 0] - 0.089, (P[:, 1] - 0.028) * 0.86) - 0.0375, 0.106 - P[:, 2]), k=0.004)
    lingua = elipsoide((0.0905, -0.030, 0.126), (0.0235, 0.0085, 0.036), rot(-32, 0, 0))
    aleta = elipsoide((0.089, 0.0755, 0.122), (0.0115, 0.0060, 0.018), rot(12, 0, 0))
    return uniao(f, lingua, aleta, k=0.007)


def tenis_cadarco():
    return _lacos(tenis_cabedal(), PEITO, 0.0225, 0.0040)


def meia():
    f = tubo([(0.089, 0.028, 0.09), (0.089, 0.0335, 0.130), (0.089, 0.0340, 0.175)], [0.0365, 0.0390, 0.0415], k=0.01)
    return _boca(f, 0.172, 0.0385, 0.034, 0.004)


def tenis_detalhe(cab, sola, resto):
    """Biqueira, painéis, pesponto, acolchoado do cano e entressola em camadas."""
    biq = lambda P: P[:, 1] + 0.150 + 0.9 * np.maximum(P[:, 2] - 0.060, 0) - 1.6 * np.maximum(np.abs(P[:, 0] - 0.093) - 0.030, 0)
    calc = lambda P: 0.030 - P[:, 1] - 0.55 * (P[:, 2] - 0.05)

    def ilhosera(P):
        return np.where((P[:, 1] < -0.022) & (P[:, 1] > -0.128) & (P[:, 2] > 0.055), np.abs(P[:, 0] - 0.0905) - 0.0300, 1.0)

    def fc(P):
        d = cab(P)
        for k in (biq(P), ilhosera(P), calc(P)):
            d = d + dt.costura(k, 0.0020, 0.0018, 0.0009) - 0.0006 * dt.ponto(k, P[:, 0] + P[:, 1] + P[:, 2], 0.0060, 0.0090, 0.0014)
        i = _ilhos(P, PEITO, 0.0245)
        d = d + 0.0020 * suave(0.0036, 0.0020, i) - 0.0008 * np.exp(-((i - 0.0050) / 0.0010) ** 2)
        furo = np.sin(P[:, 0] * 2 * np.pi / 0.0085) * np.sin(P[:, 1] * 2 * np.pi / 0.0085)      # respiros da biqueira
        return d + 0.0012 * suave(0.45, 0.85, furo) * suave(0.004, 0.010, -biq(P)) * suave(0.066, 0.072, P[:, 2]) - 0.0010 * suave(0.112, 0.120, P[:, 2]) * np.cos(P[:, 2] * 2 * np.pi / 0.010)

    def fs(P):
        Q = _bico(P)
        d = sola(P) + dt.sulco(Q[:, 2] - 0.0100, 0.0012, 0.0016) + dt.sulco(Q[:, 2] - 0.0235 - 0.010 * suave(-0.06, 0.07, P[:, 1]), 0.0012, 0.0012)
        dente = 0.0012 * suave(0.2, 0.6, np.sin((P[:, 1] + P[:, 0] * 0.4) * 2 * np.pi / 0.011)) * suave(0.0098, 0.0085, Q[:, 2])
        return d + dente

    def fd(P):
        return np.minimum(np.minimum(fc(P), fs(P)), resto(P))

    def lum(P, n):
        naco = cab(P) < 0.0025
        c = np.ones(len(P))
        for k in (biq(P), ilhosera(P), calc(P)):
            c = c + naco * (0.55 * dt.ponto(k, P[:, 0] + P[:, 1] + P[:, 2], 0.0060, 0.0090, 0.0014) - 0.22 * np.exp(-(k / 0.0018) ** 2))
        i = _ilhos(P, PEITO, 0.0245)
        c = c * np.where(naco, 1 - 0.75 * suave(0.0040, 0.0022, i) - 0.10 * suave(0.0, 0.003, -ilhosera(P)) - 0.12 * suave(0.0, 0.002, -biq(P)), 1.0)
        z = _bico(P)[:, 2]
        return c * np.where((sola(P) < 0.0015) & ~naco, 1 - 0.55 * np.exp(-((z - 0.0100) / 0.0016) ** 2) - 0.35 * suave(0.0095, 0.0085, z), 1.0)
    return fd, lum


# --- Cano alto (lona) ----------------------------------------------------------------

PEITO_ALTO = PEITO + [(-0.0245, 0.140), (-0.0195, 0.166), (-0.0175, 0.190)]


def alto_sola():
    f = _sola(lambda y: 0.0 * y + 0.031, 1.045, barriga=0.0)
    biq = elipsoide((0.093, -0.170, 0.030), (0.0510, 0.050, 0.030))
    biq = inter(biq, lambda P: P[:, 1] + 0.158 - 0.5 * np.maximum(P[:, 2] - 0.03, 0), k=0.003)
    return uniao(f, biq, k=0.003)


def alto_cabedal():
    base = tenis_base()
    cano = tubo([(0.089, 0.020, 0.090), (0.089, 0.030, 0.150), (0.089, 0.032, 0.205)], [0.0450, 0.0480, 0.0520], k=0.02)
    f = uniao(base, cano, k=0.03)
    f = onda(f, lambda P: 0.0022 * np.sin(P[:, 2] * 190 + P[:, 1] * 45) * suave(0.10, 0.12, P[:, 2]) * suave(0.175, 0.155, P[:, 2]))
    f = _boca(f, 0.222, 0.0465, 0.032)
    lingua = elipsoide((0.0905, -0.0175, 0.198), (0.0230, 0.0075, 0.034), rot(-4, 0, 0))
    return uniao(f, lingua, k=0.004)


def tenis_base():
    bico = elipsoide((0.094, -0.142, 0.036), (0.0480, 0.072, 0.040))
    bola = elipsoide((0.096, -0.100, 0.048), (0.0485, 0.068, 0.043))
    meio = elipsoide((0.0905, -0.045, 0.066), (0.0415, 0.070, 0.054), rot(-20, 0, 0))
    calc = elipsoide((0.089, 0.048, 0.060), (0.0430, 0.053, 0.058))
    return uniao(uniao(bico, bola, meio, k=0.03), calc, k=0.03)


def alto_cadarco():
    return _lacos(alto_cabedal(), PEITO_ALTO, 0.0225, 0.0034, False)


def alto_detalhe(cab, sola, resto):
    selo = lambda P: np.where(P[:, 0] > 0.10, np.hypot(P[:, 1] - 0.030, P[:, 2] - 0.152), 1.0)       # emblema de alvo no tornozelo
    vista = lambda P: np.where((P[:, 1] < 0.0) & (P[:, 2] > 0.055) & (P[:, 1] > -0.130), np.abs(P[:, 0] - 0.0905) - 0.0290, 1.0)
    tras = lambda P: np.where(P[:, 1] > 0.05, np.abs(P[:, 0] - 0.089) - 0.0110, 1.0)

    def fd(P):
        d = cab(P) - 0.0012 * suave(0.0205, 0.0190, selo(P)) + 0.0003 * dt.acaso(P, 200)
        for k in (vista(P), tras(P)):
            d = d + dt.costura(k, 0.0013, 0.0012, 0.0006) - 0.0005 * dt.ponto(k, P[:, 1] + P[:, 2], 0.004, 0.0065, 0.0009, dois=True)
        d = d + 0.0018 * suave(0.0036, 0.0020, _ilhos(P, PEITO_ALTO, 0.0235)) - 0.0008 * np.exp(-((_ilhos(P, PEITO_ALTO, 0.0235) - 0.005) / 0.001) ** 2)
        s = sola(P) + dt.sulco(_bico(P)[:, 2] - 0.0220, 0.0011, 0.0012) + dt.sulco(_bico(P)[:, 2] - 0.0075, 0.0011, 0.0014)
        return np.minimum(np.minimum(d, s), resto(P))

    def lum(P, n):
        naco, r = cab(P) < 0.002, selo(P)
        alvo = np.where((P[:, 1] - 0.030) * (P[:, 2] - 0.152) > 0, 1.95, 0.25)
        c = np.where(r < 0.0195, np.where(r > 0.0165, 0.25, alvo), 1.0)
        for k in (vista(P), tras(P)):
            c = c + 0.5 * dt.ponto(k, P[:, 1] + P[:, 2], 0.004, 0.0065, 0.0010, dois=True)
        i = _ilhos(P, PEITO_ALTO, 0.0235)
        c = np.where(i < 0.0060, np.where(i < 0.0032, 0.3, 1.9), c)
        z = _bico(P)[:, 2]
        faixa = 1 - 0.80 * np.exp(-((z - 0.0220) / 0.0018) ** 4) - 0.45 * suave(0.0075, 0.0065, z)
        return np.where(naco, c, np.where(sola(P) < 0.0015, faixa, 1.0))
    return fd, lum


# --- Bota --------------------------------------------------------------------------

PEITO_BOTA = [(-0.0700, 0.1080), (-0.0470, 0.1220), (-0.0330, 0.1440), (-0.0270, 0.1700), (-0.0255, 0.1970), (-0.0260, 0.2240)]


def bota_sola():
    c = _contorno_sola(1.10)
    base = _sola(lambda y: 0.0 * y + 0.036, 1.10, 0.010)
    vao = caixa((0.092, -0.022, 0.0), (0.09, 0.020, 0.0125), 0.004)      # vão antes do salto
    garra = lambda P: np.where(P[:, 2] < 0.013, 0.0030 * suave(-0.1, 0.3, np.sin(P[:, 1] * 2 * np.pi / 0.021)), 0)
    return corta(lambda P: base(P) + garra(P) * (c(P) > -0.02), vao, k=0.004)


def bota_cabedal():
    bico = elipsoide((0.093, -0.140, 0.048), (0.0520, 0.076, 0.048))
    bola = elipsoide((0.095, -0.095, 0.058), (0.0500, 0.066, 0.050))
    meio = elipsoide((0.0905, -0.045, 0.078), (0.0450, 0.072, 0.062), rot(-20, 0, 0))
    calc = elipsoide((0.089, 0.048, 0.066), (0.0455, 0.056, 0.064))
    cano = tubo([(0.089, 0.018, 0.09), (0.089, 0.028, 0.15), (0.089, 0.029, 0.205), (0.089, 0.028, 0.250)], [0.0485, 0.0485, 0.0520, 0.0550], k=0.03)
    f = uniao(uniao(bico, bola, meio, k=0.03), uniao(calc, cano, k=0.03), k=0.04)
    f = onda(f, lambda P: 0.0030 * np.sin(P[:, 2] * 170 + P[:, 1] * 60) * suave(0.095, 0.115, P[:, 2]) * suave(0.175, 0.150, P[:, 2]))
    f = onda(f, lambda P: 0.0022 * np.sin(P[:, 1] * 240 + P[:, 2] * 60) * suave(-0.120, -0.108, P[:, 1]) * suave(-0.062, -0.078, P[:, 1]))   # vinco da passada
    gola = uniao(toro((0.089, 0.029, 0.254), 0.0525, 0.0090), toro((0.089, 0.029, 0.240), 0.0525, 0.0080), k=0.002)
    f = uniao(f, gola, k=0.004)
    f = _boca(f, 0.263, 0.0475, 0.0295)
    lingua = elipsoide((0.0905, -0.0200, 0.252), (0.0260, 0.0095, 0.036), rot(4, 0, 0))
    return uniao(f, lingua, elipsoide((0.089, 0.0850, 0.262), (0.0110, 0.0060, 0.018)), k=0.005)


def bota_cadarco():
    return _lacos(bota_cabedal(), PEITO_BOTA, 0.0240, 0.0036, False)


def bota_detalhe(cab, sola, resto):
    biq = lambda P: P[:, 1] + 0.138 + 0.7 * np.maximum(P[:, 2] - 0.070, 0) - 1.2 * np.maximum(np.abs(P[:, 0] - 0.093) - 0.032, 0)
    vista = lambda P: np.where((P[:, 1] < 0.0) & (P[:, 2] > 0.075) & (P[:, 1] > -0.098), np.abs(P[:, 0] - 0.0905) - 0.0310, 1.0)
    calc = lambda P: np.where(P[:, 2] < 0.18, 0.036 - P[:, 1] - 0.35 * (P[:, 2] - 0.05), 1.0)

    def fd(P):
        d = cab(P) + 0.0005 * dt.acaso(P, 160, 2.0)
        for k in (biq(P), vista(P), calc(P)):
            d = d + dt.costura(k, 0.0015, 0.0016, 0.0008)
            for o in (0.0045, 0.0085):
                d = d - 0.0006 * dt.ponto(k, P[:, 0] + P[:, 1] + P[:, 2], o, 0.0070, 0.0010)
        i = _ilhos(P, PEITO_BOTA, 0.0255)
        d = d + 0.0022 * suave(0.0038, 0.0022, i) - 0.0012 * np.exp(-((i - 0.0055) / 0.0012) ** 2)
        z = _bico(P, sobe=0.010)[:, 2]
        vira = 0.0006 * np.sin((P[:, 0] + P[:, 1]) * 2 * np.pi / 0.0070) * suave(0.029, 0.031, z)
        s = sola(P) + dt.sulco(z - 0.0275, 0.0014, 0.0018) + vira
        return np.minimum(np.minimum(d, s), resto(P))

    def lum(P, n):
        naco = cab(P) < 0.002
        c = 1 + 0.05 * dt.acaso(P, 120)
        for k in (biq(P), vista(P), calc(P)):
            c = c - 0.25 * np.exp(-(k / 0.002) ** 2) + 0.5 * (dt.ponto(k, P[:, 0] + P[:, 1] + P[:, 2], 0.0045, 0.0070, 0.0010) + dt.ponto(k, P[:, 0] + P[:, 1] + P[:, 2], 0.0085, 0.0070, 0.0010))
        i = _ilhos(P, PEITO_BOTA, 0.0255)
        c = np.where(i < 0.0068, np.where(i < 0.0035, 0.25, 1.7), c)
        c = c * (1 - 0.30 * suave(0.232, 0.236, P[:, 2]))
        gasto = 1 + 0.22 * suave(-0.165, -0.200, P[:, 1])
        z = _bico(P, sobe=0.010)[:, 2]
        return np.where(naco, c * gasto, np.where(sola(P) < 0.0015, 1 + 2.5 * suave(0.029, 0.031, z), 1.0))
    return fd, lum


# --- Chinelo -----------------------------------------------------------------------

def chinelo_sola():
    c = _contorno_sola(1.02)
    f = _sola(lambda y: 0.017 + 0.008 * suave(-0.05, 0.05, y), 1.02, 0.008, r=0.0045)
    return lambda P: f(P) + 0.0012 * suave(0.0, 0.02, -c(P))


def _z_sola(y):
    return 0.0155 + 0.008 * suave(-0.05, 0.05, y) + 0.008 * np.clip((-y - 0.135) / 0.09, 0, 1) ** 2


DEDOS_PE = [(0.0640, -0.158, 0.0165, -0.196, 0.0635), (0.0905, -0.160, 0.0118, -0.192, 0.0890), (0.1100, -0.154, 0.0108, -0.180, 0.1080), (0.1265, -0.143, 0.0102, -0.165, 0.1240),
            (0.1415, -0.128, 0.0100, -0.146, 0.1375)]


def pe():
    """Pé descalço até o tornozelo, com dedos."""
    z = 0.020
    corpo = uniao(elipsoide((0.099, -0.112, z + 0.020), (0.0455, 0.050, 0.0245)), elipsoide((0.092, -0.055, z + 0.030), (0.0360, 0.060, 0.0350), rot(-14, 0, 0)),
                  elipsoide((0.0885, 0.050, z + 0.030), (0.0340, 0.040, 0.0330)), k=0.03)
    corpo = uniao(corpo, tubo([(0.089, 0.018, z + 0.040), (0.089, 0.033, 0.105), (0.089, 0.0345, 0.150)], [0.0370, 0.0365, 0.0350], k=0.02), k=0.03)
    corpo = uniao(corpo, elipsoide((0.1205, 0.036, 0.104), (0.0095, 0.013, 0.014)), elipsoide((0.0585, 0.030, 0.110), (0.0095, 0.013, 0.014)), k=0.014)
    dedos = []
    for x, y, r, y1, x1 in DEDOS_PE:
        dedos.append(uniao(cone((x + 0.002, y + 0.030, z + r + 0.006), (x, y, z + r + 0.003), r * 1.02, r * 0.90), elipsoide((x1, y1, z + r * 0.92), (r * 1.02, r * 1.15, r * 0.95)), k=0.006))
    f = uniao(corpo, uniao(*dedos, k=0.0015), k=0.012)
    return inter(f, lambda P: z - 0.002 - P[:, 2], k=0.006)


def tira():
    """Tiras em V que saem de entre os dedos."""
    p = pe()

    def topo(x, y):
        a = np.array([[x, y, q] for q in np.linspace(0.13, 0.02, 60)])
        d = p(a)
        if not (d < 0).any():
            return _z_sola(y) + 0.003
        i = np.argmax(d < 0)
        return a[i, 2]
    no = (0.0775, -0.150)
    lados = []
    for pts in (((0.0600, -0.112), (0.0560, -0.075), (0.0520, -0.040)), ((0.0990, -0.118), (0.1220, -0.082), (0.1290, -0.040))):
        c = [(no[0], no[1], topo(*no) + 0.004)] + [(x, y, topo(x, y) + 0.0020) for x, y in pts[:2]]
        x, y = pts[2]
        c += [(x, y, _z_sola(y) + 0.003)]
        lados.append(tubo(c, [0.0068, 0.0078, 0.0085, 0.0085], k=0.004))
    pino = cone((no[0], no[1], topo(*no) + 0.003), (no[0], no[1] - 0.004, 0.015), 0.0058, 0.0050)
    return uniao(*lados, pino, k=0.004)


def chinelo_detalhe(pe_, sola, tira_):
    unha = [((x1, y1 - r * 0.35, 0.020 + r * 1.75), r) for x, y, r, y1, x1 in DEDOS_PE]

    def _k(P):
        k = np.full(len(P), 9.0)
        for (x, y, z), r in unha:
            k = np.minimum(k, np.hypot((P[:, 0] - x) / (r * 0.70), (P[:, 1] - y) / (r * 0.62)) + 9 * (P[:, 2] < z - r * 0.75))
        return k

    def fd(P):
        k = _k(P)
        d = pe_(P) - 0.0006 * suave(1.0, 0.86, k) + 0.0006 * np.exp(-((k - 1.12) / 0.10) ** 2)
        for x, y, r, y1, x1 in DEDOS_PE:
            d = d + 0.0005 * np.exp(-((P[:, 1] - y1 - r * 1.5) / 0.0012) ** 2) * (np.abs(P[:, 0] - x) < r) * (P[:, 2] > 0.03)
        for x, y, r, y1, x1 in DEDOS_PE:      # tendões
            d = d - 0.0010 * np.exp(-((P[:, 0] - x + (x - 0.089) * suave(-0.13, -0.02, P[:, 1]) * 0.7) / 0.0035) ** 2) * suave(-0.03, -0.06, P[:, 1]) * suave(-0.140, -0.125, P[:, 1]) * (P[:, 2] > 0.045)
        z = P[:, 2] - 0.008 * np.clip((-P[:, 1] - 0.135) / 0.09, 0, 1) ** 2
        s = sola(P) + dt.sulco(z - 0.0085, 0.0011, 0.0014) + 0.0
        return np.minimum(np.minimum(d, s), tira_(P))

    def lum(P, n):
        k = _k(P)
        c = 1 + 0.28 * suave(1.0, 0.9, k) - 0.14 * np.exp(-((k - 1.14) / 0.10) ** 2)
        return np.where(pe_(P) < 0.0012, c, 1.0)
    return fd, lum
