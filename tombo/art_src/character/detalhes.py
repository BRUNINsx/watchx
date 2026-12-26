"""Tijolos do detalhe fino: sulco, pesponto, prega, trama. Tudo soma na distância do campo
(positivo afunda, negativo salta) ou devolve claridade (1 = igual)."""
import numpy as np


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def poli(P, pts, espelho=True):
    """Distância a uma linha quebrada e comprimento percorrido nela."""
    Q = np.abs(P) * [1, 0, 0] + P * [0, 1, 1] if espelho else P
    pts = np.asarray(pts, float)
    melhor, s = np.full(len(P), 9.0), np.zeros(len(P))
    acum = 0.0
    for a, b in zip(pts[:-1], pts[1:]):
        ab = b - a
        L = np.linalg.norm(ab)
        t = np.clip((Q - a) @ ab / (L * L), 0, 1)
        d = np.linalg.norm(Q - a - t[:, None] * ab, axis=1)
        m = d < melhor
        melhor, s = np.where(m, d, melhor), np.where(m, acum + t * L, s)
        acum += L
    return melhor, s


def sulco(d, larg=0.0016, prof=0.0012):
    return prof * np.exp(-(d / larg) ** 2)


def costura(d, larg=0.0018, prof=0.0011, fofo=0.0008):
    """Sulco com o pano estufado dos dois lados."""
    return sulco(d, larg, prof) - fofo * np.exp(-((np.abs(d) - larg * 3) / (larg * 1.8)) ** 2)


def ponto(d, s, afasta=0.004, passo=0.0075, larg=0.0011, dois=False):
    """Máscara 0..1 dos pontos de linha paralelos à costura; `d` com sinal se for de um lado só."""
    q = np.abs(d) if dois else d
    return np.exp(-((q - afasta) / larg) ** 2) * suave(-0.35, 0.15, np.sin(s * 2 * np.pi / passo))


def pregas(P, lista, espelho=True):
    """Dobras de tecido: cada uma vai de a até b, some nas pontas e tem vale ao lado da crista."""
    Q = np.abs(P) * [1, 0, 0] + P * [0, 1, 1] if espelho else P
    f = np.zeros(len(P))
    for a, b, larg, amp in lista:
        a, b = np.array(a, float), np.array(b, float)
        ab = b - a
        t = (Q - a) @ ab / (ab @ ab)
        tc = np.clip(t, 0, 1)
        d = np.linalg.norm(Q - a - tc[:, None] * ab, axis=1)
        u = (d / larg) ** 2
        f -= amp * (1 - 0.9 * u) * np.exp(-u) * np.sin(np.pi * np.clip(0.06 + 0.88 * tc, 0, 1)) ** 0.7
    return f


def volta(P, cx=0.0, cy=0.0, raio=0.15):
    """Coordenada em volta de um eixo vertical, em metros."""
    return np.arctan2(P[:, 1] - cy, np.abs(P[:, 0]) - cx) * raio


def malha_fina(u, v, passo=0.0036, amp=0.00012):
    """Tricô: colunas em V."""
    return amp * np.sin(2 * np.pi * u / passo) * (0.7 + 0.3 * np.sin(2 * np.pi * (v / passo) + 2 * np.sin(2 * np.pi * u / passo)))


def sarja(u, v, passo=0.0040, amp=0.00012):
    """Diagonal do jeans."""
    return amp * np.sin(2 * np.pi * (u + v) / passo)


def canelado(u, passo=0.0075, amp=0.0008):
    return amp * np.cos(2 * np.pi * u / passo)


def acaso(P, esc, s=0.0):
    """Ruído suave barato entre -1 e 1."""
    x, y, z = P[:, 0] * esc, P[:, 1] * esc, P[:, 2] * esc
    return (np.sin(x + 1.7 * y + s) * np.sin(1.3 * z - 0.6 * x + 2.1 * s) + np.sin(0.8 * y + 1.9 * z + 1.1 * s) * np.sin(1.6 * x + 0.5 * y)) / 1.6
