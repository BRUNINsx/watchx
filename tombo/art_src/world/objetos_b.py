"""Modelos: destrutíveis, decoração, mecanismos e peças de mapa."""
import math

import numpy as np

from geo import Malha, cor
from objetos_a import ACO, AMARELO, BRANCO, FERRO, LARANJA, MAD, MAD2, TEAL, TINTA, VERM, faixa, tabuas


def caixa_papelao(m):
    c = "#d6ab74"
    m.caixa(-0.3, 0, -0.3, 0.3, 0.6, 0.3, "liso", c, b=0.012)
    m.caixa(-0.302, 0.598, -0.035, 0.302, 0.604, 0.035, "liso", "#c9a86a", sem="d", brilho=0.5)
    for s in (1, -1):
        with m.em(0, 0, 0, ry=0 if s > 0 else 180):
            m.caixa(-0.035, 0.45, 0.298, 0.035, 0.602, 0.303, "liso", "#c9a86a", sem="n", brilho=0.5)
            m.placa("fragil", 0.12, 0.2, 0.3015, 0.24, 0.24)


def caixote(m, t=0.9, seed=0):
    h, e = t / 2, 0.05 * t / 0.9
    r = np.random.default_rng(seed)
    m.caixa(-h + e, e, -h + e, h - e, t - e, h - e, "madeira", "#b08a5c")
    for ang in (0, 90, 180, 270):
        with m.em(0, h, 0, ry=ang):
            _face_caixote(m, h, e, r)
    for rx in (90, -90):
        with m.em(0, h, 0, rx=rx):
            _face_caixote(m, h, e, r, False)


def _face_caixote(m, h, e, r, diagonal=True):
    n, w = 4, (2 * h - 0.24 * h) / 4
    for i in range(n):
        m.uv_desloca = r.random(2)
        a = -h + 0.12 * h + i * w
        m.caixa(-h * 0.9, a + 0.006, h - e * 1.2, h * 0.9, a + w - 0.006, h - e * 0.55, "madeira", cor(MAD) * r.uniform(0.82, 1.02), sem="n")
    l = 0.2 * h
    for s in (-1, 1):
        x = s * (h - l / 2)
        m.caixa(x - l / 2, -h, h - e * 1.2, x + l / 2, h, h, "madeira", MAD2, b=0.012, sem="n", gira=True)
        m.caixa(-h + l, x - l / 2, h - e * 1.2, h - l, x + l / 2, h - 0.002, "madeira", MAD2, b=0.01, sem="n")
    if diagonal:
        with m.em(0, 0, 0, rz=45):
            k = (h - l) * 1.36
            m.caixa(-k, -l * 0.42, h - e, k, l * 0.42, h - 0.006, "madeira", cor(MAD2) * 0.94, b=0.008, sem="n")
    m.uv_desloca = np.zeros(2)


def caixote_g(m):
    caixote(m, 1.5, 7)


def _tambor(m, c, tampa):
    p = [(0.27, 0.0), (0.295, 0.015), (0.295, 0.27), (0.308, 0.29), (0.295, 0.31), (0.295, 0.58), (0.308, 0.60), (0.295, 0.62), (0.295, 0.875), (0.27, 0.89)]
    m.torno(p, 18, "metal", c, 0.15)
    m.disco(0.275, 0.872, 18, "metal", tampa)
    m.disco(0.27, 0.002, 18, "metal", tampa, baixo=True)
    with m.em(0.15, 0.872, 0.05):
        m.cilindro(0.035, 0, 0.018, 8, "metal", ACO)


def barril(m):
    _tambor(m, "#2f7f8c", "#27636d")
    m.torno([(0.2985, 0.38), (0.2985, 0.51)], 18, "liso", BRANCO, 0.2)


def barril_explosivo(m):
    _tambor(m, "#d23a22", "#8f2415")
    m.torno([(0.2985, 0.335), (0.2985, 0.38)], 18, "liso", TINTA, 0.2)
    m.torno([(0.2985, 0.52), (0.2985, 0.565)], 18, "liso", TINTA, 0.2)
    for a in (0, 180):
        with m.em(0, 0, 0, ry=a):
            m.placa("inflamavel", 0, 0.45, 0.302, 0.26, 0.26)


def janela_vidro(m):
    for x in (-0.75, 0.69):
        m.caixa(x, 0, -0.05, x + 0.06, 2.0, 0.05, "madeira", BRANCO, b=0.012, gira=True)
    for y in (0, 0.97, 1.94):
        m.caixa(-0.69, y, -0.04, 0.69, y + 0.06, 0.04, "madeira", BRANCO, b=0.01)
    for x in (-0.6, 0.6):
        m.caixa(x - 0.05, 0, -0.25, x + 0.05, 0.05, 0.25, "madeira", MAD2, b=0.01, gira=True)


def janela_vidro__vidro(m):
    vidraca(m, -0.69, 0.06, 0.69, 1.94)


def vidraca(m, x0, y0, x1, y1):
    for s in (1, -1):
        z = 0.008 * s
        a = [(x0, y1, z), (x1, y1, z), (x1, y0, z), (x0, y0, z)]
        m.quad(*(a if s > 0 else [a[i] for i in (1, 0, 3, 2)]), "liso", "#bfe3ea", 1.0)


def vitrine(m):
    """Folha de vidro solta, para vãos do mapa: 2,4 x 2,2 m."""
    vidraca(m, -1.2, 0, 1.2, 2.2)


def melancia(m):
    with m.em(0, 0.17, 0, s=(1.32, 1.0, 1.0)):
        m.bola(0.17, 16, 10, "placas", 1.0, 0.45, uv=(833.5 / 1024, 737.5 / 1024, 1022.5 / 1024, 862.5 / 1024))
    with m.em(0.215, 0.19, 0, rz=-70):
        m.cilindro(0.012, 0, 0.05, 6, "liso", "#7d6a34", r2=0.007)


def caixa_dagua(m):
    a = "#2a78c2"
    m.torno([(0.0, 0.0), (0.62, 0.0), (0.66, 0.03), (0.70, 0.35), (0.725, 0.36), (0.70, 0.38), (0.74, 0.72), (0.765, 0.73), (0.74, 0.75), (0.77, 0.98)], 22, "liso", a, 0.3)
    m.torno([(0.80, 0.96), (0.81, 1.02), (0.77, 1.06), (0.40, 1.15), (0.0, 1.17)], 22, "liso", "#3488d4", 0.3)
    m.disco(0.80, 0.96, 22, "liso", a, baixo=True)
    for k in range(8):
        with m.em(0, 0, 0, ry=k * 45):
            m.caixa(0.35, 1.085, -0.03, 0.74, 1.125, 0.03, "liso", "#2a78c2", b=0.012, brilho=0.3)


def vaso(m):
    m.torno([(0.0, 0.0), (0.15, 0.0), (0.17, 0.03), (0.23, 0.30), (0.26, 0.32), (0.26, 0.40), (0.23, 0.40), (0.21, 0.34), (0.0, 0.34)], 14, "liso", "#c06a3e")
    r = np.random.default_rng(3)
    for i in range(16):
        a, t = i * 2.4, r.uniform(0.25, 1.1)
        with m.em(0, 0.33, 0, ry=math.degrees(a)):
            h, d = r.uniform(0.35, 0.62), r.uniform(0.16, 0.36) * t
            p = [(0, 0, 0), (d * 0.45, h * 0.6, 0), (d, h, 0), (d * 1.7, h * 0.92, 0)]
            for j in range(3):
                w0, w1 = (0.03, 0.055, 0.05, 0.0)[j], (0.03, 0.055, 0.05, 0.0)[j + 1]
                q = p[j], p[j + 1]
                m.quad((q[1][0], q[1][1], -w1), (q[1][0], q[1][1], w1), (q[0][0], q[0][1], w0), (q[0][0], q[0][1], -w0), "liso",
                       (0.22 + 0.1 * t, 0.50 + 0.12 * j * t, 0.20), dupla=True)


def banco(m):
    for x in (-0.62, 0.62):
        m.caixa(x - 0.05, 0, -0.18, x + 0.05, 0.40, -0.10, "metal", "#2c4a3e", b=0.012)
        m.caixa(x - 0.05, 0, 0.12, x + 0.05, 0.40, 0.20, "metal", "#2c4a3e", b=0.012)
        m.caixa(x - 0.05, 0.36, -0.22, x + 0.05, 0.41, 0.24, "metal", "#2c4a3e", b=0.012)
        with m.em(x, 0.40, 0.2, rx=12):
            m.caixa(-0.05, 0, 0, 0.05, 0.48, 0.05, "metal", "#2c4a3e", b=0.012)
    for i in range(4):
        m.caixa(-0.8, 0.41, -0.24 + i * 0.12, 0.8, 0.45, -0.14 + i * 0.12, "madeira", cor(MAD) * (0.92 + 0.04 * i), b=0.012)
    with m.em(0, 0.40, 0.2, rx=12):
        for i in range(3):
            m.caixa(-0.8, 0.12 + i * 0.125, -0.04, 0.8, 0.22 + i * 0.125, -0.002, "madeira", cor(MAD) * (0.9 + 0.05 * i), b=0.012)


def cadeira(m):
    c = "#e9b52c"
    for x in (-0.2, 0.2):
        for z in (-0.2, 0.2):
            with m.em(x, 0, z, rz=-x * 14, rx=z * 14):
                m.caixa(-0.02, 0, -0.02, 0.02, 0.45, 0.02, "metal", FERRO, b=0.006)
    m.caixa(-0.23, 0.43, -0.23, 0.23, 0.47, 0.23, "liso", c, b=0.018, brilho=0.35)
    with m.em(0, 0.46, 0.21, rx=10):
        m.caixa(-0.02 - 0.18, 0, -0.012, -0.16, 0.2, 0.012, "metal", FERRO)
        m.caixa(0.16, 0, -0.012, 0.2, 0.2, 0.012, "metal", FERRO)
        m.caixa(-0.22, 0.16, -0.018, 0.22, 0.45, 0.018, "liso", c, b=0.016, brilho=0.35)


def sofa(m):
    c, d = cor("#b4513c"), cor("#c96448")
    m.caixa(-1.0, 0.10, -0.42, 1.0, 0.32, 0.42, "liso", c * 0.8, b=0.04)
    for s in (-1, 1):
        x = s * 0.92
        m.caixa(x - 0.12, 0.08, -0.45, x + 0.12, 0.64, 0.44, "liso", c, b=0.07)
        m.caixa(s * 0.405 - 0.395, 0.30, -0.44, s * 0.405 + 0.395, 0.46, 0.24, "liso", d, b=0.06)
        with m.em(s * 0.405, 0.42, 0.22, rx=10):
            m.caixa(-0.39, 0, 0, 0.39, 0.46, 0.18, "liso", d, b=0.07)
        for z in (-0.36, 0.36):
            m.caixa(s * 0.9 - 0.03, 0, z - 0.03, s * 0.9 + 0.03, 0.1, z + 0.03, "madeira", MAD2)
    m.caixa(-0.92, 0.10, 0.26, 0.92, 0.80, 0.45, "liso", c, b=0.06)
    with m.em(-0.55, 0.47, -0.02, ry=18, rx=62):
        m.caixa(-0.19, -0.19, -0.05, 0.19, 0.19, 0.05, "liso", AMARELO, b=0.048)


def mesa(m):
    tabuas(m, -0.7, 0.7, -0.4, 0.4, 0.71, 0.75, larg=0.2, seed=8)
    for x in (-0.6, 0.6):
        for z in (-0.31, 0.31):
            m.caixa(x - 0.035, 0, z - 0.035, x + 0.035, 0.71, z + 0.035, "madeira", MAD2, b=0.01, gira=True)
    for z in (-0.31, 0.31):
        m.caixa(-0.57, 0.62, z - 0.015, 0.57, 0.71, z + 0.015, "madeira", MAD2)


def geladeira(m):
    c = "#e4e0d2"
    m.caixa(-0.34, 0.05, -0.30, 0.34, 1.68, 0.32, "liso", c, b=0.04, brilho=0.4)
    m.caixa(-0.335, 1.18, -0.36, 0.335, 1.66, -0.30, "liso", c, b=0.03, brilho=0.5)
    m.caixa(-0.335, 0.10, -0.36, 0.335, 1.16, -0.30, "liso", c, b=0.03, brilho=0.5)
    for y0, y1 in ((1.24, 1.44), (0.80, 1.08)):
        m.caixa(-0.29, y0, -0.40, -0.25, y1, -0.355, "metal", ACO, b=0.012, brilho=0.5)
    m.caixa(-0.31, 0, -0.28, 0.31, 0.05, 0.28, "liso", TINTA)
    with m.em(0, 0, -0.362, ry=180):
        m.placa("logo", -0.17, 1.44, 0, 0.12, 0.15)
        m.placa("cartaz_c", -0.1, 0.86, 0, 0.17, 0.25)
    m.caixa(-0.27, 0.2, 0.32, 0.27, 1.5, 0.335, "liso", TINTA, sem="n")


def lixeira(m):
    c = "#2f7d4f"
    m.torno([(0.0, 0.0), (0.20, 0.0), (0.22, 0.02), (0.26, 0.74), (0.275, 0.75), (0.275, 0.79), (0.25, 0.80)], 16, "liso", c, 0.2)
    m.torno([(0.285, 0.78), (0.285, 0.82), (0.22, 0.92), (0.0, 0.96)], 16, "liso", cor(c) * 0.8, 0.25)
    m.caixa(-0.13, 0.80, -0.30, 0.13, 0.90, -0.18, "liso", TINTA, b=0.01)
    with m.em(0, 0, 0, ry=180):
        m.placa("logo", 0, 0.45, 0.246, 0.16, 0.2)


def hidrante(m):
    c = VERM
    m.torno([(0.0, 0.0), (0.20, 0.0), (0.20, 0.05), (0.13, 0.07), (0.115, 0.10), (0.115, 0.52), (0.145, 0.54), (0.145, 0.59), (0.12, 0.61), (0.09, 0.71), (0.035, 0.76), (0.035, 0.81), (0.0, 0.81)],
            14, "metal", c, 0.25)
    for a, r in ((0, 0.07), (90, 0.055), (270, 0.055)):
        with m.em(0, 0.42, 0, ry=a):
            with m.em(0, 0, 0, rx=-90):
                m.cilindro(r, 0.08, 0.18, 10, "metal", c)
                m.cilindro(r * 1.25, 0.18, 0.22, 10, "metal", AMARELO)


def placa_transito(m):
    m.cilindro(0.24, 0, 0.07, 14, "concreto", 0.9, b=0.02)
    m.cilindro(0.03, 0.05, 2.5, 8, "metal", ACO)
    m.caixa(-0.32, 1.86, -0.036, 0.32, 2.50, -0.03, "metal", ACO)
    with m.em(0, 0, 0, ry=180):
        m.placa("atencao", 0, 2.18, 0.037, 0.62, 0.62, brilho=0.2)


def poste(m):
    m.cilindro(0.28, 0, 0.08, 12, "concreto", 0.9, b=0.02)
    m.cilindro(0.12, 0.08, 0.75, 10, "metal", "#27403a", r2=0.10)
    m.cilindro(0.065, 0.75, 5.2, 10, "metal", "#27403a", r2=0.05, tampa="")
    m.tubo([(0, 5.1, 0), (0, 5.42, -0.06), (0, 5.62, -0.32), (0, 5.62, -0.95)], 0.035, 7, "metal", "#27403a", tampa=True)
    m.caixa(-0.13, 5.56, -1.42, 0.13, 5.68, -0.86, "metal", "#27403a", b=0.03)
    m.caixa(-0.10, 5.545, -1.38, 0.10, 5.562, -0.92, "liso", "#fff2cc", brilho=0.8)


def orelhao(m):
    """Telefone público em forma de ovo, marca das ruas brasileiras."""
    m.cilindro(0.2, 0, 0.06, 12, "concreto", 0.9)
    m.caixa(-0.05, 0.05, 0.12, 0.05, 1.5, 0.2, "metal", ACO, b=0.015)
    n, k = 18, 9
    C, D = np.array([0.0, 1.62, -0.08]), np.array([0.44, 0.56, 0.46])
    for raio, sinal, c in ((1.0, 1, "#2a66c8"), (0.94, -1, "#e9e6dc")):
        P, N, I, linha = [], [], [], []
        for j in range(k + 1):
            t = math.pi * j / k
            for i in range(n + 1):
                a = 2 * math.pi * i / n
                v = np.array([math.sin(t) * math.cos(a), math.cos(t), math.sin(t) * math.sin(a)])
                P.append(C + v * D * raio)
                N.append(v / D * sinal)
        P = np.array(P)
        for j in range(k):
            for i in range(n):
                q = [j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i, (j + 1) * (n + 1) + i + 1]
                meio = P[q].mean(0) - C
                if meio[2] < -0.12 and meio[1] < 0.34:
                    continue  # boca do ovo, virada para -Z
                t1, t2 = (q[0], q[1], q[2]), (q[1], q[3], q[2])
                I += [t1, t2] if sinal > 0 else [t1[::-1], t2[::-1]]
        m.add(P, N, P[:, :2] / 2, I, "liso", c, 0.45)
    m.caixa(-0.13, 1.40, 0.10, 0.13, 1.78, 0.26, "metal", "#3a3f48", b=0.02)
    m.caixa(-0.11, 1.44, 0.05, -0.05, 1.72, 0.10, "liso", TINTA, b=0.015, brilho=0.3)
    m.caixa(-0.01, 1.46, 0.09, 0.10, 1.60, 0.102, "metal", ACO)


# --- Mecanismos -------------------------------------------------------------------

def trampolim(m):
    for x in (-1.1, 1.1):
        for z in (-1.1, 1.1):
            m.caixa(x - 0.05, 0, z - 0.05, x + 0.05, 0.42, z + 0.05, "metal", FERRO, b=0.012)
            m.caixa(x - 0.09, 0, z - 0.09, x + 0.09, 0.03, z + 0.09, "liso", TINTA)
    for s in (-1, 1):
        m.caixa(-1.25, 0.38, s * 1.12 - 0.13, 1.25, 0.48, s * 1.12 + 0.13, "liso", "#2478b8", b=0.035, brilho=0.2)
        m.caixa(s * 1.12 - 0.13, 0.38, -0.99, s * 1.12 + 0.13, 0.48, 0.99, "liso", "#2478b8", b=0.035, brilho=0.2)
    for s in (-1, 1):
        for i in range(9):
            t = -0.9 + i * 0.225
            m.caixa(t - 0.012, 0.415, s * 0.93 - 0.08, t + 0.012, 0.43, s * 0.93 + 0.08, "metal", ACO, sem="d")
            m.caixa(s * 0.93 - 0.08, 0.415, t - 0.012, s * 0.93 + 0.08, 0.43, t + 0.012, "metal", ACO, sem="d")


def trampolim__lona(m):
    m.caixa(-0.9, -0.012, -0.9, 0.9, 0.012, 0.9, "liso", "#2b2e37", div=0.45)
    m.disco(0.42, 0.016, 20, "placas", 1.0, recorte="alvo")


def ventilador(m):
    m.caixa(-0.7, 0, -0.35, 0.7, 0.10, 0.35, "metal", AMARELO, b=0.03)
    for x in (-0.62, 0.62):
        m.caixa(x - 0.05, 0.08, -0.06, x + 0.05, 1.05, 0.06, "metal", AMARELO, b=0.015)
    with m.em(0, 1.05, 0, rx=90):
        for y in (-0.18, 0.18):
            with m.em(0, y, 0):
                m.rosca(0.9, 0.035, 28, 6, "metal", FERRO)
                for r in (0.3, 0.6):
                    m.rosca(r, 0.01, 22, 4, "metal", ACO)
                for k in range(8):
                    with m.em(0, 0, 0, ry=k * 45):
                        m.caixa(0.1, -0.008, -0.008, 0.9, 0.008, 0.008, "metal", ACO, sem="ew")
        m.torno([(0.9, -0.18), (0.9, 0.18)], 28, "metal", AMARELO)
        m.torno([(0.888, 0.18), (0.888, -0.18)], 28, "metal", TINTA)
        with m.em(0, 0.12, 0):
            m.cilindro(0.18, 0, 0.26, 12, "metal", FERRO, b=0.03)


def ventilador__helice(m):
    """Gira em Z; pá larga de ventilador industrial."""
    with m.em(0, 0, 0, rx=90):
        m.cilindro(0.13, -0.06, 0.06, 12, "metal", VERM, b=0.02)
    for k in range(4):
        with m.em(0, 0, 0, rz=k * 90 + 20):
            with m.em(0, 0, 0, ry=0):
                p = [(0.1, 0.06, -0.05), (0.82, 0.21, -0.07), (0.82, -0.17, 0.07), (0.1, -0.06, 0.05)]
                m.quad(*p, "metal", "#d9dde0", dupla=True)


def martelo(m):
    """Base do martelo giratório: coluna com motor em cima."""
    m.caixa(-0.8, 0, -0.8, 0.8, 0.22, 0.8, "metal", AMARELO, b=0.05)
    for a in range(4):
        with m.em(0, 0, 0, ry=a * 90):
            faixa(m, -0.72, 0.05, 0.72, 0.17, 0.803, 0.3)
    m.cilindro(0.26, 0.22, 0.80, 14, "metal", FERRO, r2=0.20, b=0.03)
    m.cilindro(0.30, 0.80, 0.87, 14, "metal", AMARELO, b=0.015)


def martelo__braco(m):
    """Gira em Y no topo da coluna; origem no eixo."""
    m.cilindro(0.27, -0.10, 0.16, 14, "metal", TINTA, b=0.03)
    m.caixa(0.2, -0.07, -0.09, 2.35, 0.11, 0.09, "metal", VERM, b=0.02)
    m.caixa(-0.75, -0.12, -0.2, -0.2, 0.15, 0.2, "metal", FERRO, b=0.04)
    with m.em(2.65, 0.02, 0, rx=90):
        m.cilindro(0.33, -0.42, 0.42, 16, "metal", AMARELO, b=0.05)
        m.torno([(0.336, -0.10), (0.336, 0.10)], 16, "liso", TINTA)
        for y, r in ((0.421, 0), (-0.421, 180)):
            with m.em(0, y, 0, rx=r):
                m.disco(0.26, 0.002, 16, "placas", recorte="alvo")


def pendulo(m):
    """Pórtico com marreta pendurada (balança em volta de Z)."""
    for z in (-0.75, 0.75):
        for s in (-1, 1):
            m.tubo([(s * 1.5, 0.05, z), (s * 0.12, 4.2, z * 0.8)], 0.09, 8, "metal", AMARELO)
        m.caixa(-1.65, 0, z - 0.14, 1.65, 0.12, z + 0.14, "metal", FERRO, b=0.03)
    with m.em(0, 4.2, 0, rx=90):
        m.cilindro(0.13, -0.8, 0.8, 12, "metal", TINTA, b=0.02)


def pendulo__braco(m):
    m.caixa(-0.05, -2.7, -0.07, 0.05, 0.1, 0.07, "metal", FERRO, b=0.015)
    with m.em(0, -3.0, 0, rz=90):
        m.cilindro(0.42, -0.55, 0.55, 18, "metal", VERM, b=0.06)
        for y in (-0.38, 0.30):
            m.torno([(0.426, y), (0.426, y + 0.08)], 18, "liso", AMARELO)
        for y, r in ((0.551, 0), (-0.551, 180)):
            with m.em(0, y, 0, rx=r):
                m.disco(0.33, 0.002, 18, "placas", recorte="alvo")


def esteira(m):
    for x in (-0.80, 0.68):
        m.caixa(x, 0.10, -2.1, x + 0.12, 0.42, 2.1, "metal", AMARELO, b=0.025)
        for z in (-1.7, 0, 1.7):
            m.caixa(x + 0.02, 0, z - 0.08, x + 0.10, 0.10, z + 0.08, "metal", FERRO)
    for i in range(9):
        with m.em(0, 0.27, -1.9 + i * 0.475, rz=90):
            m.cilindro(0.10, -0.68, 0.68, 8, "metal", ACO, tampa="")
    for s in (1, -1):
        with m.em(s * 0.801, 0.26, 0, ry=90 * s):
            for i in range(5):
                with m.em(-1.6 + i * 0.8, 0, 0.002, rz=0 if s > 0 else 180):
                    m.placa("seta", 0, 0, 0, 0.2, 0.2)


def esteira__lona(m):
    """Correia de 1,36 x 4 m com taliscas; o jogo desliza a peça e volta (passo 0,5 m)."""
    m.caixa(-0.67, 0.36, -2.05, 0.67, 0.39, 2.05, "liso", "#30333b", sem="d")


def esteira__talisca(m):
    for i in range(8):
        z = -1.75 + i * 0.5
        m.caixa(-0.64, 0.388, z - 0.03, 0.64, 0.405, z + 0.03, "liso", "#4d525e", sem="d")


def plataforma_movel(m):
    """Trilho em X; a mesa corre 4 m por cima."""
    for z in (-0.75, 0.75):
        m.caixa(-3.1, 0.08, z - 0.09, 3.1, 0.20, z + 0.09, "metal", FERRO, b=0.02)
        for x in (-2.8, -1.4, 0, 1.4, 2.8):
            m.caixa(x - 0.12, 0, z - 0.16, x + 0.12, 0.08, z + 0.16, "metal", TINTA, b=0.015)
    for x in (-3.1, 3.1):
        m.caixa(x - 0.08, 0.05, -0.9, x + 0.08, 0.24, 0.9, "metal", AMARELO, b=0.025)
    m.caixa(-3.0, 0.10, -0.05, 3.0, 0.15, 0.05, "metal", ACO, sem="d")


def elevador(m):
    m.caixa(-1.1, 0, -1.1, 1.1, 0.10, 1.1, "metal", FERRO, b=0.02)
    for a in range(4):
        with m.em(0, 0, 0, ry=a * 90):
            m.caixa(0.85, 0.10, 0.85, 1.05, 0.20, 1.05, "metal", TINTA, b=0.02)
    m.cilindro(0.28, 0.10, 0.19, 14, "metal", AMARELO, b=0.02)


def elevador__haste(m):
    """1 m de altura; o jogo estica em Y."""
    m.cilindro(0.13, 0, 1.0, 12, "metal", ACO, tampa="", brilho=0.4)


def plataforma_movel__mesa(m):
    m.caixa(-1.1, 0, -1.1, 1.1, 0.16, 1.1, "metal", TEAL, b=0.03)
    for a in range(4):
        with m.em(0, 0, 0, ry=a * 90):
            faixa(m, -1.05, 0.03, 1.05, 0.13, 1.104, 0.3)
    m.disco(0.6, 0.163, 24, "placas", recorte="alvo")


def canhao(m):
    m.caixa(-0.8, 0.25, -0.75, 0.8, 0.45, 0.95, "madeira", MAD2, b=0.03)
    for x in (-0.68, 0.68):
        m.caixa(x - 0.09, 0.45, -0.45, x + 0.09, 1.15, 0.35, "madeira", "#a4462f", b=0.03, gira=True)
    for x in (-0.88, 0.88):
        for z in (-0.55, 0.7):
            with m.em(x, 0.32, z, rz=90):
                m.cilindro(0.32, -0.07, 0.07, 14, "madeira", "#8a3a26", b=0.015)
                m.cilindro(0.10, -0.10, 0.10, 10, "metal", AMARELO)


def canhao__cano(m):
    """Aponta para -Z com 45° aplicados pelo jogo; origem no munhão."""
    with m.em(0, 0, 0, rx=-90):
        m.torno([(0.0, -0.72), (0.34, -0.66), (0.50, -0.45), (0.52, -0.2), (0.50, 0.2), (0.47, 1.35), (0.55, 1.42), (0.55, 1.62), (0.47, 1.66)], 18, "metal", "#2f3a56", 0.2)
        m.torno([(0.47, 1.66), (0.40, 1.60), (0.40, 0.3), (0.0, 0.3)], 18, "liso", "#15161a")
        for y in (-0.1, 0.75):
            m.torno([(0.525 if y < 0 else 0.495, y), (0.525 if y < 0 else 0.495, y + 0.12)], 18, "metal", AMARELO)
        m.cilindro(0.09, -0.86, -0.68, 10, "metal", AMARELO, b=0.02)
    with m.em(0, 0, 0, rz=90):
        m.cilindro(0.11, -0.66, 0.66, 10, "metal", FERRO)


def porta(m):
    """Folha de porta 0,95 x 2,08; origem na base, no lado da dobradiça."""
    c = "#2f7f74"
    m.caixa(0, 0, -0.025, 0.95, 2.08, 0.025, "madeira", c, b=0.008, gira=True)
    for s in (1, -1):
        z = 0.025 * s
        for y0, y1 in ((0.15, 0.9), (1.05, 1.9)):
            for x0, x1 in ((0.12, 0.44), (0.51, 0.83)):
                m.caixa(x0, y0, min(z, z * 1.5), x1, y1, max(z, z * 1.5), "madeira", cor(c) * 0.86, b=0.01, gira=True)
        with m.em(0.87, 1.0, z, rx=90 * s):
            m.cilindro(0.028, 0, 0.05, 8, "metal", AMARELO, brilho=0.5)
