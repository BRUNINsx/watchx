"""Peças de rua e de laje: faixas, calçada, postes com fiação, caixa-d'água, varal..."""
import math

import numpy as np

from geo import cor

BRANCO, AMARELO = "#ece8dc", "#f2b92c"


def pista(c, x0, z0, x1, z1, camada="asfalto", tom=1.0, y=0.0, div=5.0):
    c.b.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), camada, tom, div=div)


def pintura(c, x0, z0, x1, z1, cc=BRANCO, y=0.012):
    """Tinta no asfalto: usa a camada do asfalto clareada para não parecer adesivo."""
    c.b.quad((x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1), "liso", cor(cc) * 0.92)


def tracejado(c, a0, a1, fixo, eixo="x", larg=0.14, traco=2.2, vao=3.2, cc=BRANCO, y=0.012):
    p = a0
    while p < a1:
        q = min(p + traco, a1)
        if eixo == "x":
            pintura(c, p, fixo - larg / 2, q, fixo + larg / 2, cc, y)
        else:
            pintura(c, fixo - larg / 2, p, fixo + larg / 2, q, cc, y)
        p += traco + vao


def zebra(c, x0, z0, x1, z1, eixo="x", y=0.013):
    """Travessia de pedestres; eixo = direção em que as listras se repetem."""
    L = (x1 - x0) if eixo == "x" else (z1 - z0)
    n = int(L / 1.0)
    for k in range(n):
        a = (k + 0.25) * L / n
        if eixo == "x":
            pintura(c, x0 + a, z0, x0 + a + 0.5, z1, y=y)
        else:
            pintura(c, x0, z0 + a, x1, z0 + a + 0.5, y=y)


def quadra(c, x0, z0, x1, z1, calc=2.5, h=0.15, miolo="concreto", tom=0.95, camada="calcada"):
    """Quarteirão elevado: meio-fio, calçada em volta e miolo."""
    m, b = c.b, 0.03
    g = 0.16  # largura da guia
    for a in ((x0, z0, x1, z0 + g), (x0, z1 - g, x1, z1), (x0, z0 + g, x0 + g, z1 - g), (x1 - g, z0 + g, x1, z1 - g)):
        m.caixa(a[0], -0.3, a[1], a[2], h, a[3], "concreto", 1.06, sem="d", div=6.0)
    X0, Z0, X1, Z1 = x0 + g, z0 + g, x1 - g, z1 - g
    k = calc - g
    if (X1 - X0) > 2 * k + 0.5 and (Z1 - Z0) > 2 * k + 0.5 and miolo:
        for a in ((X0, Z0, X1, Z0 + k), (X0, Z1 - k, X1, Z1), (X0, Z0 + k, X0 + k, Z1 - k), (X1 - k, Z0 + k, X1, Z1 - k)):
            pista(c, *a, camada, 1.0, h, 3.0)
        pista(c, X0 + k, Z0 + k, X1 - k, Z1 - k, miolo, tom, h, 4.0)
    else:
        pista(c, X0, Z0, X1, Z1, camada, 1.0, h, 3.0)
    c.colisor(x0, -0.8, z0, x1, h, z1, "concrete")


def poste_fio(c, x, z, y=0.15, h=8.2, yaw=0.0, luz=True, trafo=False):
    """Poste de concreto com cruzeta. Devolve os pontos de ancoragem dos fios."""
    with c.em(x, y, z, ry=yaw):
        c.b.cilindro(0.17, -0.3, h, 8, "concreto", 0.98, r2=0.11)
        c.colisor(-0.15, -0.3, -0.15, 0.15, h, 0.15, "concrete")
        for yy, l in ((h - 0.35, 1.1), (h - 1.5, 0.75)):
            c.b.caixa(-l, yy, 0.10, l, yy + 0.1, 0.2, "madeira", "#8a6b4c")
            for s in (-1, 0, 1):
                with c.em(s * (l - 0.1), 0, 0.15):
                    c.d.cilindro(0.045, yy + 0.1, yy + 0.22, 6, "liso", "#6a4030", brilho=0.5)
        if trafo:
            with c.em(0, h - 3.4, 0.42):
                c.b.cilindro(0.30, 0, 1.0, 12, "metal", "#a9b0b2", b=0.03)
                for s in (-0.13, 0.13):
                    with c.em(s, 1.0, 0):
                        c.d.cilindro(0.04, 0, 0.22, 6, "liso", "#6a4030")
        if luz:
            c.d.tubo([(0, h - 2.4, 0.12), (0, h - 1.95, 0.9), (0, h - 1.85, 1.7)], 0.035, 6, "metal", "#8d969c")
            c.d.caixa(-0.13, h - 1.93, 1.55, 0.13, h - 1.80, 2.15, "metal", "#9aa3a8", b=0.03)
            c.d.caixa(-0.09, h - 1.945, 1.62, 0.09, h - 1.93, 2.08, "liso", "#fff2cc", brilho=0.8)
        if c.r.random() < 0.4:
            c.d.placa("cartaz_a" if c.r.random() < 0.5 else "cartaz_b", 0, 1.75, 0.175, 0.34, 0.5)
        return [c.ponto(s * (l - 0.1), yy + 0.2, 0.15) for yy, l in ((h - 0.35, 1.1), (h - 1.5, 0.75)) for s in (-1, 0, 1)]


def fio(c, a, b, barriga=0.035, r=0.014, n=7):
    a, b = np.asarray(a), np.asarray(b)
    L = np.linalg.norm(b - a)
    t = np.linspace(0, 1, n)
    p = a + (b - a) * t[:, None]
    p[:, 1] -= 4 * barriga * L * t * (1 - t)
    inv = np.linalg.inv(c.b.m)
    p = np.column_stack([p, np.ones(n)]) @ inv.T
    c.d.tubo(p[:, :3], r, 3, "liso", "#1b1c20")


def rede(c, postes):
    """Liga os postes em sequência com 6 fios."""
    for a, b in zip(postes, postes[1:]):
        for k, (p, q) in enumerate(zip(a, b)):
            fio(c, p, q, 0.028 + 0.006 * (k % 3))


def bandeirinhas(c, a, b, barriga=0.06, passo=0.42):
    """Varal de bandeirinhas de festa entre dois pontos do mundo."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    n = max(4, int(L / passo))
    cores = ["#e23b3b", "#ffc21a", "#2f9e62", "#2f7fd0", "#f26a9c", "#f7f0df"]
    pt = lambda t: a + (b - a) * t - np.array([0, 4 * barriga * L * t * (1 - t), 0])
    inv = np.linalg.inv(c.b.m)
    loc = lambda p: (inv @ np.append(p, 1.0))[:3]
    u = (b - a) / L
    for k in range(n):
        p0, p1 = pt((k + 0.12) / n), pt((k + 0.88) / n)
        h = 0.34
        meio = (p0 + p1) / 2 - np.array([0, h * 0.72, 0])
        q0, q1 = p0 - np.array([0, h, 0]), p1 - np.array([0, h, 0])
        cc = cor(cores[k % 6])
        nrm = np.cross(u, [0, 1.0, 0])
        for s in (1, -1):
            P = [loc(v) for v in (p0, p1, q1, meio, q0)]
            I = np.array([(0, 3, 1), (0, 4, 3), (1, 3, 2)])
            c.d.add(P, [nrm * s] * 5, np.zeros((5, 2)), I if s > 0 else I[:, ::-1], "liso", cc)
    fio(c, a, b, barriga, 0.008, 9)


def placa_rua(c, nome, x, z, yaw=0.0, y=0.15, w=0.62, h=0.62, alt=2.4):
    with c.em(x, y, z, ry=yaw):
        c.b.cilindro(0.035, -0.1, alt, 6, "metal", "#a9b0b2")
        c.d.caixa(-w / 2 - 0.02, alt - h - 0.02, 0.035, w / 2 + 0.02, alt + 0.02, 0.05, "metal", "#a9b0b2")
        c.d.placa(nome, 0, alt - h / 2, 0.052, w, h)
        c.colisor(-0.04, 0, -0.04, 0.04, alt, 0.04, "metal")


def outdoor(c, nome, x, y, z, w, h, yaw=0.0, pes=3.0):
    with c.em(x, y, z, ry=yaw):
        for s in (-w * 0.36, w * 0.36):
            c.solido(s - 0.09, -0.2, -0.22, s + 0.09, pes + h * 0.9, -0.06, "metal", "#5a6168", "metal")
        c.solido(-w / 2 - 0.1, pes - 0.1, -0.06, w / 2 + 0.1, pes + h + 0.1, 0.04, "metal", "#2b2e37", "metal", b=0.02)
        c.d.placa(nome, 0, pes + h / 2, 0.045, w, h)


# --- Laje -----------------------------------------------------------------------

def caixa_dagua(c, x, y, z, base=0.0):
    with c.em(x, y, z):
        if base:
            c.solido(-0.85, 0, -0.85, 0.85, base, 0.85, "tijolo", 1.0, "concrete", b=0.0, sem="d")
        with c.em(0, base, 0):
            c.b.torno([(0.62, 0.0), (0.70, 0.36), (0.74, 0.72), (0.77, 0.98)], 14, "liso", "#2a78c2", 0.3)
            c.b.torno([(0.80, 0.96), (0.80, 1.03), (0.40, 1.14), (0.0, 1.17)], 14, "liso", "#3a8ad6", 0.3)
        c.colisor(-0.68, base, -0.68, 0.68, base + 1.1, 0.68, "metal")


def ar_condicionado(c, x, y, z, yaw=0.0):
    with c.em(x, y, z, ry=yaw):
        c.solido(-0.42, 0, -0.18, 0.42, 0.62, 0.18, "metal", "#e8e6dc", "metal", b=0.02)
        with c.em(0.1, 0.31, 0.182, rx=90):
            c.d.disco(0.23, 0, 12, "liso", "#3a3f48")
            c.d.rosca(0.23, 0.015, 12, 4, "metal", "#b7bdc2")


def antena(c, x, y, z, yaw=0.0, parab=False):
    with c.em(x, y, z, ry=yaw):
        c.d.cilindro(0.022, 0, 1.9 if not parab else 0.7, 5, "metal", "#a9b0b2")
        if parab:
            with c.em(0, 0.85, 0.05, rx=-50):
                P = [(0.0, 0.0), (0.22, 0.03), (0.40, 0.12)]
                c.d.torno(P, 12, "metal", "#c9ced2")
                c.d.torno(P[::-1], 12, "metal", "#9aa3a8")
        else:
            for k in range(6):
                c.d.caixa(-0.45 + k * 0.03, 1.35 + k * 0.1, -0.008, 0.45 - k * 0.03, 1.365 + k * 0.1, 0.008, "metal", "#a9b0b2")
            c.d.caixa(-0.012, 1.3, -0.012, 0.012, 1.9, 0.012, "metal", "#a9b0b2")


def varal(c, x0, x1, y, z, n=6):
    """Varal com roupas entre dois mourões."""
    for x in (x0, x1):
        c.b.caixa(x - 0.04, y, z - 0.04, x + 0.04, y + 1.9, z + 0.04, "madeira", "#a58257", gira=True)
    fio(c, c.ponto(x0, y + 1.82, z), c.ponto(x1, y + 1.82, z), 0.02, 0.008, 5)
    cores = ["#e2574c", "#f4efe2", "#3a86c8", "#f0b93a", "#57a86a", "#e58fb0", "#6a6fb8"]
    L = x1 - x0
    for k in range(n):
        w = L / n * c.r.uniform(0.5, 0.8)
        xx = x0 + L * (k + 0.5) / n
        yy = y + 1.80 - 0.07 * math.sin(math.pi * (k + 0.5) / n)
        h = c.r.uniform(0.5, 0.95)
        z1 = z + c.r.uniform(-0.12, 0.12)
        c.d.quad((xx - w / 2, yy, z), (xx + w / 2, yy, z), (xx + w / 2, yy - h, z1), (xx - w / 2, yy - h, z1), "liso", cores[int(c.r.integers(7))], dupla=True)


def vergalhao(c, x, y, z):
    """Espera de coluna: o pavimento que um dia vem."""
    c.b.caixa(x - 0.12, y, z - 0.12, x + 0.12, y + 0.45, z + 0.12, "concreto", 0.9, sem="d")
    for a, b in ((-0.08, -0.08), (0.08, -0.08), (0.08, 0.08), (-0.08, 0.08)):
        c.d.tubo([(x + a, y + 0.4, z + b), (x + a * 1.2, y + 1.0, z + b * 1.2), (x + a * 2.2 + 0.04, y + 1.25, z + b * 1.6)], 0.011, 4, "metal", "#8a5238")


def cano(c, pts, r=0.06, cc="#d8dde0"):
    """Tubulação com colisão por trecho reto."""
    c.b.tubo(pts, r, 7, "metal", cc, tampa=True)
    for a, b in zip(pts, pts[1:]):
        lo, hi = np.minimum(a, b) - r, np.maximum(a, b) + r
        c.colisor(*lo, *hi, "metal")


def mureta(c, x0, z0, x1, z1, y, h=0.45, e=0.16, cc="#efe6d4", topo="#c9c2b4", sup="concrete"):
    c.b.caixa(x0, y, z0, x1, y + h - 0.06, z1, "reboco", cc, sem="d")
    c.b.caixa(x0 - 0.03, y + h - 0.06, z0 - 0.03, x1 + 0.03, y + h, z1 + 0.03, "concreto", topo, b=0.0)
    c.colisor(x0 - 0.03, y, z0 - 0.03, x1 + 0.03, y + h, z1 + 0.03, sup)


def painel_solar(c, x, y, z, n=3, yaw=0.0):
    with c.em(x, y, z, ry=yaw):
        for k in range(n):
            with c.em(k * 1.12, 0.62, 0, rx=24):
                c.b.caixa(-0.52, -0.02, -0.85, 0.52, 0.02, 0.85, "liso", "#1d2c52", brilho=0.9, sem="d")
                for q in range(1, 5):
                    c.d.caixa(-0.52, 0.02, -0.85 + q * 0.34 - 0.008, 0.52, 0.024, -0.85 + q * 0.34 + 0.008, "liso", "#aab4c0", sem="dew")
            for zz, h in ((-0.7, 0.9), (0.7, 0.3)):
                c.d.caixa(k * 1.12 - 0.02, 0, zz - 0.02, k * 1.12 + 0.02, h, zz + 0.02, "metal", "#a9b0b2", sem="ud")
        c.convexo([(-0.55, 0, -0.8), (n * 1.12 - 0.55, 0, -0.8), (-0.55, 0, 0.8), (n * 1.12 - 0.55, 0, 0.8), (-0.55, 0.98, -0.78), (n * 1.12 - 0.55, 0.98, -0.78), (-0.55, 0.28, 0.78), (n * 1.12 - 0.55, 0.28, 0.78)], "metal")


def casinha(c, x0, z0, x1, z1, y, h=2.6, cc="#f5ecd8", cobertura="ondulado", porta="s"):
    """Casa de escada/máquinas no topo da laje."""
    c.solido(x0, y, z0, x1, y + h, z1, "reboco", cc, "concrete", sem="d", div=1.6)
    c.solido(x0 - 0.18, y + h, z0 - 0.18, x1 + 0.18, y + h + 0.12, z1 + 0.18, cobertura, "#c9d0d4", "metal")
    xm = (x0 + x1) / 2
    if porta == "s":
        c.d.caixa(xm - 0.45, y, z1, xm + 0.45, y + 2.05, z1 + 0.03, "metal", "#4a7f8c", sem="n", b=0.0)
    elif porta == "n":
        c.d.caixa(xm - 0.45, y, z0 - 0.03, xm + 0.45, y + 2.05, z0, "metal", "#4a7f8c", sem="s")


def tabua(c, x0, z0, x1, z1, y, e=0.06, larg=0.5):
    """Prancha fixa ligando dois telhados (eixo X ou Z)."""
    if abs(x1 - x0) > abs(z1 - z0):
        c.solido(x0, y, z0 - larg / 2, x1, y + e, z0 + larg / 2, "madeira", "#d8b584", "wood", b=0.012)
    else:
        c.solido(x0 - larg / 2, y, z0, x0 + larg / 2, y + e, z1, "madeira", "#d8b584", "wood", b=0.012, gira=True)
