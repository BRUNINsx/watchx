"""Modelos: construção, rampas e obstáculos. Origem de todo objeto = centro da base."""
import math

import numpy as np

from geo import Malha

AMARELO, TINTA, LARANJA, BRANCO = "#ffc21a", "#1c1e25", "#f26a21", "#f2ede0"
MAD, MAD2, FERRO, ACO, VERM = "#e8cda6", "#b98f62", "#6d747c", "#b7bdc2", "#c23a2c"
TEAL = "#2f8f8b"


def faixa(m, x0, y0, x1, y1, z, passo=0.3):
    """Listra de alerta em +Z, com geometria (sem textura esticada)."""
    m.caixa(x0, y0, z - 0.012, x1, y1, z, "liso", AMARELO, sem="n")
    h, n = y1 - y0, int((x1 - x0) / passo) + 1
    for i in range(n):
        a = x0 + i * passo
        pts = [(a, y0), (a + passo * 0.5, y0), (a + passo * 0.5 + h * 0.6, y1), (a + h * 0.6, y1)]
        pts = [(min(max(px, x0), x1), py) for px, py in pts]
        if pts[1][0] - pts[0][0] > 0.01 or pts[2][0] - pts[3][0] > 0.01:
            m.quad((*pts[3], z + 0.004), (*pts[2], z + 0.004), (*pts[1], z + 0.004), (*pts[0], z + 0.004), "liso", TINTA)


def tabuas(m, x0, x1, z0, z1, y0, y1, larg=0.24, c=MAD, seed=0, ao_longo="x"):
    """Piso de tábuas com folga e tom variado."""
    r = np.random.default_rng(seed)
    ini, fim = (z0, z1) if ao_longo == "x" else (x0, x1)
    n = max(1, round((fim - ini) / larg))
    w = (fim - ini) / n
    base = np.array([int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    for i in range(n):
        a = ini + i * w + 0.006
        m.uv_desloca = r.random(2)
        t = base * r.uniform(0.84, 1.08)
        if ao_longo == "x":
            m.caixa(x0, y0, a, x1, y1, a + w - 0.012, "madeira", t, b=0.008)
        else:
            m.caixa(a, y0, z0, a + w - 0.012, y1, z1, "madeira", t, b=0.008, gira=True)
    m.uv_desloca = np.zeros(2)


def plataforma(m, l=4.0, p=4.0):
    a, b = l / 2, p / 2
    tabuas(m, -a + 0.06, a - 0.06, -b + 0.06, b - 0.06, 0.2, 0.29)
    for z in (-b, b - 0.12):
        m.caixa(-a, 0, z, a, 0.3, z + 0.12, "metal", AMARELO, b=0.02)
    for x in (-a, a - 0.12):
        m.caixa(x, 0, -b + 0.12, x + 0.12, 0.3, b - 0.12, "metal", AMARELO, b=0.02)
    for k in range(1, int(p)):
        m.caixa(-a + 0.12, 0.06, -b + k - 0.05, a - 0.12, 0.2, -b + k + 0.05, "metal", FERRO, sem="ew")


def plataforma_p(m):
    plataforma(m, 2.0, 2.0)


def parede(m):
    m.caixa(-2, 0, -0.125, 2, 3, 0.125, "concreto", 0.96, b=0.03)
    for x in (-1.0, 1.0):
        for z, s in ((0.125, 1), (-0.125, -1)):
            m.caixa(x - 0.02, 0.05, min(z, z + s * 0.004), x + 0.02, 2.95, max(z, z + s * 0.004), "liso", 0.42, sem="ud")
    with m.em(0, 2.55, 0.13):
        m.placa("logo", 1.55, 0, 0, 0.42, 0.5)
    with m.em(0, 2.55, -0.13, ry=180):
        m.placa("logo", 1.55, 0, 0, 0.42, 0.5)
    for x in (-1.4, 1.4):
        with m.em(x, 3.0, 0):
            m.tubo([(-0.12, -0.02, 0), (-0.1, 0.1, 0), (0.1, 0.1, 0), (0.12, -0.02, 0)], 0.018, 5, "metal", FERRO)


def muro_tijolo(m):
    m.caixa(-1, 0, -0.1, 1, 1.14, 0.1, "tijolo", 1.0, b=0.012)
    m.caixa(-1.04, 1.14, -0.14, 1.04, 1.22, 0.14, "concreto", 0.95, b=0.02)


def bloco_concreto(m):
    m.caixa(-0.5, 0, -0.25, 0.5, 0.5, 0.25, "concreto", 0.98, b=0.035)
    for x in (-0.25, 0.25):
        m.tubo([(x - 0.07, 0.49, 0), (x - 0.06, 0.56, 0), (x + 0.06, 0.56, 0), (x + 0.07, 0.49, 0)], 0.014, 5, "metal", "#8a5a3a")
    m.caixa(-0.501, 0.2, -0.252, 0.501, 0.3, 0.252, "liso", AMARELO, sem="ud")


def viga_metal(m):
    for y in (0, 0.27):
        m.caixa(-3, y, -0.14, 3, y + 0.03, 0.14, "metal", "#a8432e", b=0.008)
    m.caixa(-3, 0.03, -0.014, 3, 0.27, 0.014, "metal", "#a8432e", sem="ud")
    for x in (-2.4, 0, 2.4):
        m.caixa(x - 0.012, 0.03, -0.12, x + 0.012, 0.27, 0.12, "metal", "#973a28", sem="ud")


def prancha(m):
    tabuas(m, -2, 2, -0.21, 0.21, 0.02, 0.075, larg=0.21, seed=4)
    for x in (-1.6, 0, 1.6):
        m.caixa(x - 0.06, 0, -0.2, x + 0.06, 0.03, 0.2, "madeira", MAD2, b=0.006, gira=True)


def escada_mao(m):
    for x in (-0.24, 0.24):
        m.caixa(x - 0.03, 0, -0.035, x + 0.03, 4.0, 0.035, "metal", "#d8dde0", b=0.01)
        m.caixa(x - 0.036, 0, -0.045, x + 0.036, 0.07, 0.045, "liso", TINTA, b=0.01)
    for k in range(13):
        with m.em(0, 0.28 + k * 0.29, 0, rz=90):
            m.cilindro(0.017, -0.22, 0.22, 7, "metal", AMARELO, tampa="")


def escada_degraus(m):
    for i in range(8):
        y, z = 0.25 * (i + 1), 1.2 - 0.3 * i
        m.caixa(-0.75, y - 0.06, z - 0.32, 0.75, y, z, "madeira", MAD, b=0.012)
        m.caixa(-0.70, y - 0.25, z - 0.03, 0.70, y - 0.06, z - 0.01, "madeira", MAD2, sem="ud")
    for x in (-0.75, 0.70):
        with m.em(x + 0.05, 0, 0, ry=-90):
            m.prisma([(1.2, 0.0), (1.2, 0.19), (-1.2, 1.94), (-1.2, 1.66), (0.92, 0.0)], 0, 0.05, "metal", FERRO)
        m.caixa(x, 0, -1.19, x + 0.05, 1.7, -1.13, "metal", FERRO, b=0.008)
    m.caixa(-0.7, 0.1, -1.17, 0.7, 0.16, -1.13, "metal", FERRO)


def tubo_concreto(m):
    with m.em(0, 1.0, 0, rx=90):
        L, R, r, n = 1.25, 1.0, 0.86, 20
        m.torno([(R, -L), (R, L)], n, "concreto", 0.98)
        a = np.linspace(0, 2 * math.pi, n + 1)
        for i in range(n):
            c0, s0, c1, s1 = math.cos(a[i]), math.sin(a[i]), math.cos(a[i + 1]), math.sin(a[i + 1])
            m.quad((r * c1, L, r * s1), (r * c0, L, r * s0), (r * c0, -L, r * s0), (r * c1, -L, r * s1), "concreto", 0.72)
            m.quad((r * c0, L, r * s0), (r * c1, L, r * s1), (R * c1, L, R * s1), (R * c0, L, R * s0), "concreto", 0.94)
            m.quad((r * c1, -L, r * s1), (r * c0, -L, r * s0), (R * c0, -L, R * s0), (R * c1, -L, R * s1), "concreto", 0.94)
        m.torno([(R + 0.004, -0.09), (R + 0.004, 0.09)], n, "liso", AMARELO)


def rampa(m, l, c, h, seed):
    """Sobe de +Z para -Z. Estrutura de andaime por baixo do tabuado."""
    ang = math.atan2(h, c)
    comp = math.hypot(h, c)
    with m.em(0, 0, c / 2, rx=math.degrees(ang)):
        tabuas(m, -l / 2 + 0.05, l / 2 - 0.05, -comp, 0, -0.09, -0.005, larg=0.26, seed=seed)
        for x in (-l / 2, l / 2 - 0.07):
            m.caixa(x, -0.13, -comp, x + 0.07, 0.0, 0, "metal", AMARELO, b=0.012)
        n = max(2, round(comp / 0.9))
        for i in range(n):
            for x in (-l / 2, l / 2 - 0.071):
                a, b = -comp * i / n, -comp * (i + 0.5) / n
                m.caixa(x - 0.001, -0.131, b, x + 0.072, 0.002, a, "liso", TINTA, sem="nsd")
    m.quad((-l / 2 + 0.02, h - 0.13, -c / 2 + 0.03), (l / 2 - 0.02, h - 0.13, -c / 2 + 0.03), (l / 2 - 0.02, h - 0.30, -c / 2 + 0.03),
           (-l / 2 + 0.02, h - 0.30, -c / 2 + 0.03), "metal", FERRO, dupla=True)
    postes = max(2, round(c / 2.2) + 1)
    for i in range(postes):
        t = (i + 0.35) / (postes - 0.6)
        z = c / 2 - c * min(t, 0.985)
        y = h * min(t, 0.985) - 0.1
        for x in (-l / 2 + 0.05, l / 2 - 0.05):
            m.caixa(x - 0.035, 0, z - 0.035, x + 0.035, y, z + 0.035, "metal", FERRO, b=0.008)
        if y > 0.5:
            m.tubo([(-l / 2 + 0.05, 0.1, z), (l / 2 - 0.05, y - 0.1, z)], 0.02, 5, "metal", FERRO)
            m.tubo([(l / 2 - 0.05, 0.1, z), (-l / 2 + 0.05, y - 0.1, z)], 0.02, 5, "metal", FERRO)
    for x in (-l / 2 + 0.05, l / 2 - 0.05):
        m.caixa(x - 0.03, 0, -c / 2 + 0.05, x + 0.03, 0.06, c / 2 - 0.25, "metal", FERRO)


def rampa_p(m):
    rampa(m, 2.0, 2.2, 0.6, 1)


def rampa_m(m):
    rampa(m, 3.0, 5.0, 1.5, 2)


def rampa_g(m):
    rampa(m, 4.0, 9.0, 3.2, 3)


def cone(m):
    m.caixa(-0.2, 0, -0.2, 0.2, 0.035, 0.2, "liso", "#d9541a", b=0.012, brilho=0.25)
    pts = [(0.15, 0.035), (0.118, 0.22), (0.118, 0.22), (0.085, 0.40), (0.085, 0.40), (0.068, 0.50), (0.03, 0.70)]
    m.torno(pts[:2], 12, "liso", LARANJA, 0.3)
    m.torno(pts[2:4], 12, "liso", BRANCO, 0.35)
    m.torno([(0.085, 0.40), (0.068, 0.49)], 12, "liso", LARANJA, 0.3)
    m.torno([(0.068, 0.49), (0.050, 0.585)], 12, "liso", BRANCO, 0.35)
    m.torno([(0.050, 0.585), (0.028, 0.70)], 12, "liso", LARANJA, 0.3)
    m.disco(0.028, 0.70, 8, "liso", "#a33c10")


def barreira_concreto(m):
    perfil = [(0.30, 0.0), (0.30, 0.08), (0.15, 0.30), (0.09, 0.82), (-0.09, 0.82), (-0.15, 0.30), (-0.30, 0.08), (-0.30, 0.0)]
    with m.em(0, 0, 0, ry=90):
        # Perfil côncavo: tampa em duas partes convexas.
        m.prisma(perfil, -1, 1, "concreto", 1.0, tampas=False)
        for z, s in ((1, 1), (-1, -1)):
            for q in (perfil[2:6], [perfil[0], perfil[1], perfil[2], perfil[5], perfil[6], perfil[7]]):
                q = q if s > 0 else q[::-1]
                m.add([(x, y, z) for x, y in q], [(0, 0, s)] * len(q), [(x / 3.5, -y / 3.5) for x, y in q],
                      [(0, i, i + 1) for i in range(1, len(q) - 1)], "concreto", 0.95)
    for s in (1, -1):
        with m.em(0, 0, 0, ry=0 if s > 0 else 180):
            with m.em(0, 0.56, 0.1235, rx=-6.6):
                faixa(m, -0.98, -0.11, 0.98, 0.11, 0.004, 0.4)


def barreira_plastica(m):
    for k, c in ((0, LARANJA), (1, BRANCO)):
        with m.em(0, 0.45 * k, 0):
            m.caixa(-0.6 + 0.02 * k, 0, -0.22 + 0.05 * k, 0.6 - 0.02 * k, 0.45, 0.22 - 0.05 * k, "liso", c, b=0.05, brilho=0.35)
    for z in (0.172, -0.172):
        m.caixa(-0.45, 0.52, min(z, z * 1.02), 0.45, 0.60, max(z, z * 1.02), "liso", LARANJA, b=0.0)
        m.caixa(-0.45, 0.70, min(z, z * 1.02), 0.45, 0.78, max(z, z * 1.02), "liso", LARANJA, b=0.0)
    with m.em(0.3, 0.9, 0):
        m.cilindro(0.05, 0, 0.03, 8, "liso", TINTA)


def cavalete(m):
    for x in (-0.55, 0.55):
        for s in (1, -1):
            with m.em(x, 0, s * 0.24, rx=-s * 13):
                m.caixa(-0.03, 0, -0.02, 0.03, 1.02, 0.02, "madeira", BRANCO, b=0.008, gira=True)
    for y in (0.78, 0.42):
        for s in (1, -1):
            z = (0.075 if y > 0.6 else 0.158) * s
            with m.em(0, 0, z, ry=0 if s > 0 else 180):
                m.caixa(-0.62, y, -0.02, 0.62, y + 0.2, 0.012, "madeira", AMARELO, b=0.006)
                faixa(m, -0.61, y + 0.01, 0.61, y + 0.19, 0.018, 0.28)
    with m.em(0, 1.0, 0):
        m.cilindro(0.06, 0, 0.1, 10, "liso", "#ff8a1e", brilho=0.6, b=0.02)


def pneu(m):
    """Deitado; rola pela banda de rodagem."""
    with m.em(0, 0.11, 0):
        m.torno([(0.19, -0.085), (0.235, -0.108), (0.30, -0.105), (0.33, -0.07), (0.333, 0.0), (0.33, 0.07), (0.30, 0.105), (0.235, 0.108), (0.19, 0.085)],
                20, "liso", "#33353b", 0.1)
        m.torno([(0.19, 0.085), (0.18, 0.0), (0.19, -0.085)], 20, "liso", "#1e1f23")
        for i in range(20):
            with m.em(0, 0, 0, ry=i * 18 + 9):
                m.caixa(0.322, -0.075, -0.016, 0.345, 0.075, 0.016, "liso", "#292b30", sem="w")


def pino_boliche(m):
    p = [(0.0, 0.0), (0.24, 0.0), (0.27, 0.05), (0.36, 0.45), (0.40, 0.78), (0.37, 1.10), (0.27, 1.45), (0.19, 1.72), (0.165, 1.90),
         (0.19, 2.08), (0.235, 2.26), (0.22, 2.42), (0.14, 2.55), (0.0, 2.60)]
    m.torno(p, 20, "liso", BRANCO, 0.55)
    for y0, y1, r0, r1 in ((1.60, 1.68, 0.226, 0.202), (1.76, 1.84, 0.184, 0.172)):
        m.torno([(r0 + 0.006, y0), (r1 + 0.006, y1)], 20, "liso", VERM, 0.5)


def bola_gigante(m):
    with m.em(0, 1.2, 0):
        cores = [VERM, BRANCO, "#2478b8", BRANCO, AMARELO, BRANCO]
        a = np.linspace(0, 2 * math.pi, 25)
        t = np.linspace(-math.pi / 2, math.pi / 2, 13)
        for g in range(6):
            P, I = [], []
            for j in range(13):
                for i in range(5):
                    an = a[g * 4 + i]
                    P.append((math.cos(t[j]) * math.cos(an) * 1.2, math.sin(t[j]) * 1.2, math.cos(t[j]) * math.sin(an) * 1.2))
            for j in range(12):
                for i in range(4):
                    k = j * 5 + i
                    I += [(k, k + 5, k + 1), (k + 1, k + 5, k + 6)]
            P = np.array(P)
            m.add(P, P / 1.2, np.column_stack([P[:, 0], P[:, 1]]) / 2, I, "liso", cores[g], 0.45)
        for s in (1, -1):
            with m.em(0, s * 1.19, 0):
                m.cilindro(0.16, -0.02, 0.02, 14, "liso", TINTA, brilho=0.4)
