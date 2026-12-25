"""Campo Aberto: mapa plano e leve para o Sandbox. Uso: blender-python -I campo.py"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)

import numpy as np  # noqa: E402
import kit_rua as k  # noqa: E402
import saida  # noqa: E402,F401
from cena import Cena  # noqa: E402
from geo import Malha, cor  # noqa: E402
from vila_chao import _ruido, terreno  # noqa: E402
from vila_horizonte import casinha, serra  # noqa: E402

M, BORDA = 130.0, 104.0          # meia largura do mapa e onde a grama começa a subir


def altura(x, z):
    """Plano no meio; colinas baixas na borda, para o céu e a serra aparecerem."""
    d = (abs(x) ** 5 + abs(z) ** 5) ** 0.2 - BORDA
    if d <= 0:
        return 0.0
    t = 1 - math.exp(-(d / 42.0) ** 2)
    return t * (11.0 + 6.0 * _ruido(x * 0.6, z * 0.6) + 2.0 * _ruido(x * 1.7 + 9, z * 1.7))


def oval(n=72, a=74.0, b=46.0):
    """Eixo da pista: oval com um lado apertado."""
    t = np.linspace(0, 2 * math.pi, n + 1)
    f = 1 + 0.13 * np.sin(2 * t + 0.6) + 0.08 * np.cos(3 * t)
    return np.stack([np.cos(t) * a * f, np.sin(t) * b * f], 1)


def pista(c, larg=9.0, y=0.02):
    p = oval()
    d = np.roll(p[:-1], -1, 0) - np.roll(p[:-1], 1, 0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    n = np.vstack([n, n[:1]])
    comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])

    def faixa(a, b, camada, tom, yy, cond=lambda i: True):
        for i in range(len(p) - 1):
            if not cond(i):
                continue
            q = [p[i] + n[i] * a, p[i + 1] + n[i + 1] * a, p[i + 1] + n[i + 1] * b, p[i] + n[i] * b]
            P = [(v[0], yy, v[1]) for v in q]
            U = np.array([(comp[i], a), (comp[i + 1], a), (comp[i + 1], b), (comp[i], b)]) / 4.0
            I = [(0, 1, 2), (0, 2, 3)]
            nf = np.cross(np.subtract(P[1], P[0]), np.subtract(P[2], P[0]))
            if nf[1] < 0:
                I = [t[::-1] for t in I]
            c.b.add(P, [(0, 1, 0)] * 4, U, I, camada, cor(tom))
    faixa(-larg / 2, larg / 2, "asfalto", 1.0, y)
    for s in (-1, 1):
        faixa(s * (larg / 2 - 0.35), s * (larg / 2 - 0.2), "liso", "#ece8dc", y + 0.008)
        faixa(s * larg / 2, s * (larg / 2 + 0.8), "liso", "#e23b3b", y + 0.004, lambda i: i % 2 == 0)
        faixa(s * larg / 2, s * (larg / 2 + 0.8), "liso", "#f4efe2", y + 0.004, lambda i: i % 2 == 1)
    faixa(-0.07, 0.07, "liso", "#f2b92c", y + 0.008, lambda i: i % 2 == 0)
    return p


def montar(c):
    c.colisor(-BORDA - 1, -4, -BORDA - 1, BORDA + 1, 0, BORDA + 1, "grass")
    for x in np.arange(-BORDA, BORDA, 52):
        for z in np.arange(-BORDA, BORDA, 52):
            c.b.quad((x, 0, z), (x + 52, 0, z), (x + 52, 0, z + 52), (x, 0, z + 52), "grama", 0.97, div=13)
    L = M + 90
    for x0, z0, x1, z1 in ((-L, -L, L, -BORDA), (-L, BORDA, L, L), (-L, -BORDA, -BORDA, BORDA), (BORDA, -BORDA, L, BORDA)):
        terreno(c, x0, z0, x1, z1, altura, "grama", "grass", 13.0)
    pista(c)
    # Pátio de concreto no meio: onde construir sem grama no caminho.
    k.pista(c, -26, -16, 26, 16, "concreto", 1.0, 0.03, 4.0)
    c.colisor(-26, -1, -16, 26, 0.03, 16, "concrete")
    for x in range(-24, 25, 4):
        k.pintura(c, x - 0.03, -15.5, x + 0.03, 15.5, "#cfc8b8", 0.036)
    for z in range(-14, 15, 4):
        k.pintura(c, -25.5, z - 0.03, 25.5, z + 0.03, "#cfc8b8", 0.036)
    for i in range(-2, 3):
        with c.em(-25.0, 0.04, i * 6.0, rx=-90):
            c.d.placa("faixa", 0, 0, 0, 1.6, 0.5)
    # Largada com pórtico e arquibancada.
    x = float(oval()[54][0])
    z = float(oval()[54][1])
    for s in (-1, 1):
        c.solido(x - 0.2, 0, z + s * 5.8 - 0.2, x + 0.2, 5.2, z + s * 5.8 + 0.2, "metal", "#ffc21a", "metal", b=0.03, sem="d")
    c.b.caixa(x - 0.25, 4.6, z - 6.2, x + 0.25, 6.0, z + 6.2, "liso", "#20232c", b=0.05)
    for r, dx in ((90, 0.256), (-90, -0.256)):
        with c.em(x + dx, 5.3, z, ry=r):
            c.d.placa("xadrez", 0, 0, 0, 11.6, 1.2)
    from vila_provas import arquibancada
    with c.em(x, 0, z - 9.0, ry=180):
        arquibancada(c, -12, 12, 0, 4)
    # Galpão, birutas, árvores em grupos e casinhas nos morros.
    with c.em(86, 0, 84):
        c.solido(-9, 0, -6, 9, 5.0, 6, "ondulado", "#d8dfe0", "metal", sem="d", div=3.0)
        c.convexo([(-9.5, 5, -6.5), (9.5, 5, -6.5), (-9.5, 5, 6.5), (9.5, 5, 6.5), (-9.5, 6.8, 0), (9.5, 6.8, 0)], "metal")
        for s in (1, -1):
            q = [(-9.5, 6.8, 0), (9.5, 6.8, 0), (9.5, 5, s * 6.5), (-9.5, 5, s * 6.5)]
            c.b.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "ondulado", "#d1482f", gira=True)
        for xx, a in ((-8.99, -90), (8.99, 90)):
            with c.em(xx, 5, 0, ry=a):
                c.b.prisma([(-6, 0), (6, 0), (0, 1.75)], -0.02, 0.0, "ondulado", "#d8dfe0")
        with c.em(0, 0, -6.01, ry=180):
            c.d.caixa(-3, 0, 0, 3, 4, 0.05, "ondulado", "#4a7f8c", sem="n", gira=True)
            c.d.placa("instituto", 0, 4.5, 0.06, 4.6, 0.92)
    r = c.r
    for gx, gz, n in ((-90, 80, 7), (-88, -84, 8), (88, -86, 7), (0, 94, 6), (-96, 6, 5), (97, 8, 5), (48, 92, 4), (-40, -92, 6)):
        for _ in range(n):
            x1, z1 = gx + r.uniform(-9, 9), gz + r.uniform(-8, 8)
            c.planta(["mangueira", "sibipiruna", "ipe"][int(r.integers(3))], x1, altura(x1, z1), z1, r.uniform(0.9, 1.4))
        for _ in range(n):
            x1, z1 = gx + r.uniform(-11, 11), gz + r.uniform(-10, 10)
            c.planta(["arbusto", "primavera", "arbusto"][int(r.integers(3))], x1, altura(x1, z1), z1, r.uniform(0.8, 1.2))
    for q in range(90):
        a = r.uniform(0, 6.28)
        x1, z1 = math.cos(a) * r.uniform(108, 170), math.sin(a) * r.uniform(108, 170)
        c.planta(["mangueira", "sibipiruna"][q % 2], x1, altura(x1, z1), z1, r.uniform(1.0, 1.6))
    for a in ((M, 0, -M, M + 4, 60, M), (-M - 4, 0, -M, -M, 60, M), (-M, 0, M, M, 60, M + 4), (-M, 0, -M - 4, M, 60, -M)):
        c.colisor(*a, "limite")
    c.marca("spawn_player", 0, 0.08, 12, 0)
    c.marca("spawn_vehicle", 8, 0.08, 9, 0)
    c.marca("spawn_vehicle", -8, 0.08, 9, 0)


def horizonte():
    m, r = Malha(), np.random.default_rng(5)
    m.quad((-700, -4, -700), (700, -4, -700), (700, -4, 700), (-700, -4, 700), "grama", 0.8)
    for _ in range(26):
        a = r.uniform(0, 6.28)
        x, z = math.cos(a) * r.uniform(150, 200), math.sin(a) * r.uniform(150, 200)
        casinha(m, r, x, altura(x, z), z, math.degrees(math.atan2(-x, -z)) + r.uniform(-20, 20))
    serra(m, 290, 60, 0, 360, "#5f7d4e", 1.0, 110, -6)
    serra(m, 420, 120, 0, 360, "#6f8a72", 2.4, 110, -6)
    return m.juntar()


if __name__ == "__main__":
    raiz = os.path.normpath(os.path.join(AQUI, "..", ".."))
    cena = Cena("campo_aberto")
    montar(cena)
    cena.extras["bounds"] = [-140, -6, -140, 280, 140, 280]
    cena.gravar(os.path.join(raiz, "src/world/maps/campo_aberto"), os.path.join(AQUI, "layout"), True, [("horizonte", horizonte(), "mundo")])
