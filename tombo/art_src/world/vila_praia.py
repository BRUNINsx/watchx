"""Vila Tombo: orla, com quiosques, barcos e a mega-rampa sobre a areia."""
import math

import numpy as np

import kit_casas as kc
import kit_rua as k
from geo import cor
from vila_chao import praia

RZ, RW = 124.0, 4.0        # eixo e meia largura da mega-rampa
AREIA = -0.12


def perfil(x):
    """Altura da rampa ao longo de X: topo, descida, vale e lançamento."""
    if x <= -134:
        return 15.0
    if x <= -94:                      # descida com entrada e saída suaves (smoothstep)
        t = (x + 134) / 40.0
        return 15.0 + (0.25 - 15.0) * (t * t * (3 - 2 * t))
    if x <= -90:
        return 0.25
    t = (x + 90) / 12.0               # curva até ~27 graus
    return 0.25 + 3.4 * t * t * (0.55 + 0.45 * t)


def mega_rampa(c):
    xs = np.concatenate([[-146, -134], np.linspace(-132, -94, 20), np.linspace(-90, -78, 9)])
    P, I = [], []
    for a, b in zip(xs, xs[1:]):
        ya, yb = perfil(a), perfil(b)
        faixa = int((a + 146) / 8) % 2
        c.b.quad((a, ya, RZ - RW), (b, yb, RZ - RW), (b, yb, RZ + RW), (a, ya, RZ + RW), "madeira", "#e2bd85" if faixa else "#d2aa72", div=3.0)
        c.b.quad((a, ya - 0.18, RZ + RW), (b, yb - 0.18, RZ + RW), (b, yb - 0.18, RZ - RW), (a, ya - 0.18, RZ - RW), "madeira", "#8a6b4c", div=3.0)
        for z, s in ((RZ - RW, -1), (RZ + RW, 1)):
            q = [(a, ya + 0.55, z), (b, yb + 0.55, z), (b, yb - 0.3, z), (a, ya - 0.3, z)]
            t = "#e23b3b" if faixa else "#f4efe2"
            z2 = z + s * 0.16
            fora = [(p[0], p[1], z2) for p in q]
            c.b.quad(*(fora if s > 0 else [fora[1], fora[0], fora[3], fora[2]]), "metal", t)
            c.b.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "metal", t)
            tp = [(a, ya + 0.55, min(z, z2)), (b, yb + 0.55, min(z, z2)), (b, yb + 0.55, max(z, z2)), (a, ya + 0.55, max(z, z2))]
            c.b.quad(*tp, "metal", t)
            c.convexo([(p[0], p[1], zz) for p in q for zz in (z, z2)], "metal")
        n = len(P)
        P += [(a, ya, RZ - RW), (b, yb, RZ - RW), (b, yb, RZ + RW), (a, ya, RZ + RW)]
        I += [(n, n + 3, n + 1), (n + 1, n + 3, n + 2)]
        c.convexo([(x, y - d, z) for x, y in ((a, ya), (b, yb)) for d in (0.06, 0.5) for z in (RZ - RW, RZ + RW)], "wood")
    c.triangulos(P, I, "wood")
    # Setas de "vai" e linha de decolagem.
    for x in (-126, -118, -110):
        i = math.degrees(math.atan2(perfil(x + 1) - perfil(x - 1), 2))
        with c.em(x, perfil(x) + 0.05, RZ, rz=i):
            with c.em(0, 0, 0, rx=-90):
                c.d.placa("seta", 0, 0, 0, 3.0, 3.0)
    # Andaime em treliça.
    for x in (-145.4, -140, -134.6, -128, -121, -114, -107):
        y = perfil(x) - 0.3
        for z in (RZ - RW + 0.2, RZ + RW - 0.2):
            c.b.caixa(x - 0.13, -1.0, z - 0.13, x + 0.13, y, z + 0.13, "metal", "#4f8fb8", sem="ud")
            c.colisor(x - 0.13, -1.0, z - 0.13, x + 0.13, y, z + 0.13, "metal")
        for q in range(max(1, int(y / 4))):
            y0, y1 = y * q / max(1, int(y / 4)), y * (q + 1) / max(1, int(y / 4))
            c.d.tubo([(x, y0, RZ - RW + 0.2), (x, y1, RZ + RW - 0.2)], 0.05, 5, "metal", "#4f8fb8")
            c.d.tubo([(x, y0, RZ + RW - 0.2), (x, y1, RZ - RW + 0.2)], 0.05, 5, "metal", "#4f8fb8")
    for xa, xb in ((-145.4, -140), (-140, -134.6), (-134.6, -128), (-128, -121), (-121, -114)):
        for z in (RZ - RW + 0.2, RZ + RW - 0.2):
            c.d.tubo([(xa, 0, z), (xb, perfil(xb) - 0.4, z)], 0.05, 5, "metal", "#4f8fb8")
            c.d.tubo([(xa, perfil(xa) - 0.4, z), (xb, 0, z)], 0.05, 5, "metal", "#4f8fb8")
    # Fundo do topo, escada e letreiro voltado para a avenida.
    c.solido(-146.2, 14.8, RZ - RW, -146.0, 16.3, RZ + RW, "metal", "#e23b3b", "metal")
    with c.em(-137.0, AREIA, RZ - RW - 0.18, ry=180):
        c.escada_mao(0, 0, 0, 15.2)
    with c.em(-139.8, 11.2, RZ - RW - 0.24, ry=180):
        c.b.caixa(-5.6, -1.15, -0.1, 5.6, 1.15, 0.0, "liso", "#20232c", b=0.03)
        c.d.placa("rampa", 0, 0, 0.004, 10.8, 1.9)
    c.marca("spawn_mega_rampa", -141.5, 15.08, RZ, -90)
    pouso(c)


def pouso(c):
    """Rampa de recepção: topo a 3,2 m e descida longa de 9 graus."""
    a, b, d, h = -57.0, -53.0, -30.0, 3.2
    y0 = AREIA - 0.05
    c.b.quad((a, h, RZ - 5), (b, h, RZ - 5), (b, h, RZ + 5), (a, h, RZ + 5), "madeira", "#e2bd85", div=3.0)
    c.b.quad((b, h, RZ - 5), (d, y0, RZ - 5), (d, y0, RZ + 5), (b, h, RZ + 5), "madeira", "#d2aa72", div=3.0)
    for z, s in ((RZ + 5, 1), (RZ - 5, -1)):
        q = [(a, h, z), (b, h, z), (b, y0, z), (a, y0, z)]
        c.b.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "liso", "#e23b3b")
        t = [(b, h, z), (d, y0, z), (d, y0, z), (b, y0, z)]
        c.b.quad(*(t if s > 0 else [t[1], t[0], t[3], t[2]]), "liso", "#f4efe2")
    with c.em(a, 0, RZ, ry=-90):
        c.b.quad((-5, h, 0), (5, h, 0), (5, y0, 0), (-5, y0, 0), "liso", "#20232c")
        for yy in (0.7, 1.6, 2.5):
            c.d.placa("faixa", -2.5, yy, 0.01, 5.0, 0.6)
            c.d.placa("faixa", 2.5, yy, 0.01, 5.0, 0.6)
    c.convexo([(x, y, z) for z in (RZ - 5, RZ + 5) for x, y in ((a, h), (b, h), (d, y0), (a, -1.0), (d, -1.0))], "wood")
    # Comprida: carro melhorado voa mais de 70 m e passa da rampa de recepção.
    c.zona("salto_pouso", 0.0, 2.6, RZ, 120.0, 5.6, 20.0)
    # No vão: colchão de caixas e melancias.
    for i in range(3):
        for q in range(3):
            c.objeto("caixa_papelao", -70 + i * 1.6, AREIA, RZ - 1.6 + q * 1.6, 7 * (i + q))
    for q in range(4):
        c.objeto("melancia", -66 + 0.5 * q, AREIA, RZ + 3.4, 40 * q)
    for q in range(2):
        c.objeto("bola_gigante", -63.5, AREIA, RZ - 2.4 + q * 4.8)
    for z in (RZ - 6.4, RZ + 6.4):
        for q in range(6):
            x = -88 + q * 5.4
            c.objeto("cone", x, AREIA, z)


def quiosque(c, x, nome, cc):
    with c.em(x, 0.15, 104.2):
        R = 2.1
        c.b.cilindro(R, 0, 1.05, 8, "madeira", "#c99a63", b=0.0)
        c.b.torno([(R + 0.25, 1.05), (R + 0.25, 1.13), (0, 1.13)], 8, "liso", "#f4efe2", 0.3, suave=False)
        v = [(math.cos(a) * R, math.sin(a) * R) for a in np.arange(8) * math.pi / 4]
        c.convexo([(px, y, pz) for px, pz in v for y in (0, 1.12)], "wood")
        for px, pz in v[::2]:
            c.b.caixa(px * 0.9 - 0.06, 1.1, pz * 0.9 - 0.06, px * 0.9 + 0.06, 2.6, pz * 0.9 + 0.06, "madeira", "#8a6b4c", sem="ud")
        c.b.torno([(R + 1.1, 2.35), (R + 1.0, 2.5), (1.2, 3.55), (0, 4.0)], 8, "madeira", "#d9b777", suave=False)
        c.b.torno([(0, 2.7), (R + 1.1, 2.35)], 8, "madeira", "#9a7a50", suave=False)
        c.convexo([(math.cos(a) * (R + 1.0), 2.4, math.sin(a) * (R + 1.0)) for a in np.arange(8) * math.pi / 4] + [(0, 4.0, 0)], "wood")
        for r in (0, 180):
            with c.em(0, 0, 0, ry=r):
                c.d.caixa(-1.2, 2.1, R + 0.62, 1.2, 2.62, R + 0.68, "liso", cc, sem="n")
                c.d.placa(nome, 0, 2.36, R + 0.685, 2.3, 0.46)
    for q in range(3):
        a = 0.6 + q * 1.2
        c.objeto("cadeira", x + math.cos(a) * 3.6, 0.15, 104.2 - math.sin(a) * 3.2, 90 - math.degrees(a) + 180)


def guarda_sol(c, x, z, cc, inc=8):
    y = praia(z)
    with c.em(x, y, z, rz=inc, ry=c.r.uniform(0, 360)):
        c.d.cilindro(0.025, -0.2, 2.1, 6, "metal", "#e9e4d6")
        n = 10
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            p = lambda a, r, yy: (math.cos(a) * r, yy, math.sin(a) * r)
            t = cc if i % 2 else "#f7f2e6"
            c.b.quad(p(a1, 0.05, 2.15), p(a0, 0.05, 2.15), p(a0, 1.25, 1.72), p(a1, 1.25, 1.72), "liso", t, dupla=True)
    for s in (-0.8, 0.8):
        with c.em(x + s, praia(z + 0.5), z + 0.6, ry=c.r.uniform(-20, 20)):
            c.d.quad((-0.35, 0.02, -0.9), (0.35, 0.02, -0.9), (0.35, 0.02, 0.9), (-0.35, 0.02, 0.9), "liso", ["#e26a5a", "#3a9fb8", "#f0c04a"][int(c.r.integers(3))])


def barco(c, x, z, yaw, cc, nome=None):
    """Bote de pesca puxado para a areia."""
    y = praia(z) + 0.05
    with c.em(x, y, z, ry=yaw, rz=5):
        secs = [(-2.5, 0.62, 0.0), (-1.4, 0.82, 0.0), (0.0, 0.86, 0.0), (1.4, 0.66, 0.02), (2.3, 0.30, 0.1), (2.9, 0.02, 0.3)]
        pts = []
        for zz, w, base in secs:
            h = 0.82 + 0.10 * abs(zz) / 2.0 + (0.12 if zz > 2 else 0)
            pts.append([(-w, h, -zz), (-w * 0.78, base + 0.22, -zz), (0, base, -zz), (w * 0.78, base + 0.22, -zz), (w, h, -zz)])
        for a, b in zip(pts, pts[1:]):
            for i in range(4):
                t = cc if i in (0, 3) else "#f4efe2"
                c.b.quad(a[i], b[i], b[i + 1], a[i + 1], "madeira", t, dupla=True)
        p = pts[0]
        c.b.quad(p[4], p[0], p[1], p[3], "madeira", cc, dupla=True)
        for zz in (-1.2, 0.3):
            c.b.caixa(-0.72, 0.52, -zz - 0.16, 0.72, 0.58, -zz + 0.16, "madeira", "#c99a63")
        c.convexo([q for s in pts for q in s], "wood")


def torre_salva_vidas(c, x, z):
    y = praia(z)
    with c.em(x, y, z):
        for sx in (-0.9, 0.9):
            for sz in (-0.9, 0.9):
                c.solido(sx - 0.08, -0.4, sz - 0.08, sx + 0.08, 2.4, sz + 0.08, "madeira", "#c99a63", "wood", sem="ud", gira=True)
        c.solido(-1.4, 2.4, -1.4, 1.4, 2.55, 1.4, "madeira", "#d9b98c", "wood")
        c.solido(-1.1, 2.55, -1.1, 1.1, 4.3, 0.4, "madeira", "#e23b3b", "wood", sem="d")
        c.d.caixa(-0.8, 3.2, 0.4, 0.8, 3.95, 0.42, "liso", "#1d2c3c", brilho=0.9)
        c.b.caixa(-1.5, 4.3, -1.5, 1.5, 4.45, 1.3, "madeira", "#f4efe2")
        c.escada_mao(0.9, 0, 1.4, 2.55, 0)


def orla(c):
    for x, n, cc in ((-122, "acai", "#6a3fa0"), (-20, "lanches", "#e23b3b"), (38, "acai", "#6a3fa0"), (112, "lanches", "#e8793a")):
        quiosque(c, x, n, cc)
    r = c.r
    for x in np.arange(-144, 146, 15.0):
        c.planta("coqueiro", x + r.uniform(-1, 1), AREIA, 110.2 + r.uniform(0, 2.4), r.uniform(0.9, 1.25))
        if r.random() < 0.6:
            c.planta("coqueiro", x + 2.4, AREIA, 112.0 + r.uniform(0, 2), r.uniform(0.7, 1.0))
    for x in range(-100, 146, 24):
        c.objeto("banco", x, 0.15, 106.6, 180)
    for i in range(9):                              # postes de luz do calçadão
        x = -140 + i * 34.5
        with c.em(x, 0.15, 101.2):
            c.b.cilindro(0.09, 0, 6.5, 8, "metal", "#4f6f78", r2=0.06)
            c.b.tubo([(0, 6.4, 0), (0, 6.8, 0.5), (0, 6.7, 1.3)], 0.045, 6, "metal", "#4f6f78")
            c.b.caixa(-0.14, 6.55, 1.1, 0.14, 6.68, 1.75, "liso", "#fff2cc", brilho=0.8)
            c.colisor(-0.09, 0, -0.09, 0.09, 6.5, 0.09, "metal")
    cores = ["#e23b3b", "#2f7fd0", "#ffc21a", "#2f9e62", "#e2589a"]
    for i in range(22):
        x = -8 + i * 6.6 + r.uniform(-1.5, 1.5)
        guarda_sol(c, x, r.uniform(120, 137), cores[i % 5], r.uniform(4, 14))
    for x, z, a, t in ((-14, 141, 30, "#2f7fd0"), (-20, 139, 70, "#e23b3b"), (72, 142, -20, "#2f9e62"), (134, 140, 40, "#ffc21a")):
        barco(c, x, z, a, t)
    torre_salva_vidas(c, 48, 132)
    # Rede de vôlei.
    for x in (18, 27):
        c.solido(x - 0.05, -0.4, 125.95, x + 0.05, 2.6, 126.05, "metal", "#ffc21a", "metal", sem="d")
    for q in range(5):
        c.d.caixa(18, 1.6 + q * 0.2, 125.99, 27, 1.62 + q * 0.2, 126.01, "liso", "#f4efe2")
    for q in range(24):
        c.d.caixa(18 + q * 0.375, 1.6, 125.99, 18.015 + q * 0.375, 2.42, 126.01, "liso", "#f4efe2", sem="ud")
    pier(c)


def pier(c):
    """Píer de madeira que avança no mar a leste."""
    x0, x1 = 96.0, 100.0
    c.solido(x0, 0.35, 118, x1, 0.55, 158, "madeira", "#c99a63", "wood", div=3.0, gira=True)
    c.convexo([(x0, 0.55, 118), (x1, 0.55, 118), (x0, AREIA, 114), (x1, AREIA, 114), (x0, AREIA, 118), (x1, AREIA, 118)], "wood")
    c.b.quad((x0, AREIA, 114), (x0, 0.55, 118), (x0, 0.55, 118), (x0, AREIA, 118), "madeira", "#8a6b4c")
    c.b.quad((x0, 0.55, 118), (x1, 0.55, 118), (x1, AREIA, 114), (x0, AREIA, 114), "madeira", "#c99a63", dupla=True)
    for z in range(119, 159, 5):
        for x in (x0 + 0.15, x1 - 0.15):
            with c.em(x, 0, z):
                c.b.cilindro(0.14, -2.6, 1.5, 7, "madeira", "#8a6b4c")
    for x in (x0 + 0.15, x1 - 0.15):
        k.fio(c, (x, 1.4, 119), (x, 1.4, 154), 0.0, 0.03, 2)


def montar(c):
    mega_rampa(c)
    orla(c)
