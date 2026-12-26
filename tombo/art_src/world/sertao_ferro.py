"""Sertão: ferro-velho com pilhas de carros e contêineres (percurso a pé) e
a ponte caída sobre o cânion."""
import math

import numpy as np

import kit_natureza as kn
import kit_rua as k
from objetos_c import _carro_velho
from sertao_base import FUNDO, altura, fundo, meia_boca, meio

CORES = [("#6f9a96", "#9a5a38"), ("#b0523a", "#7d4a34"), ("#c9b27a", "#8a6a48"), ("#5f7a9a", "#7a5a48"), ("#8c8f86", "#96583a"), ("#a8923c", "#7d5a34")]
X0, X1, Z0, Z1 = -168.0, -98.0, -104.0, -32.0


def carro(c, x, y, z, yaw, i):
    with c.em(x, y, z, ry=yaw):
        _carro_velho(c.b, *CORES[i % 6], i + 20)
        c.colisor(-0.8, 0.0, -2.0, 0.8, 0.84, 2.0, "metal")
        c.colisor(-0.62, 0.84, -0.6, 0.62, 1.31, 0.95, "metal")


def pilha(c, x, z, yaw, n, i):
    """Carros empilhados: cada andar pousa no teto do de baixo."""
    for q in range(n):
        carro(c, x + ((q * 7 + i) % 3 - 1) * 0.12, 0.02 - 0.12 + q * 1.22, z, yaw + ((q * 5 + i) % 5 - 2) * 3 + (180 if q % 2 else 0), i + q)
    return -0.1 + n * 1.22 + 0.09


def conteiner(c, x, y, z, yaw, cc, comp=6.0, aberto=False):
    a, h, l = comp / 2, 2.5, 1.22
    with c.em(x, y, z, ry=yaw):
        lados = ((-l, 0, -a, l, 0.12, a), (-l, h - 0.08, -a, l, h, a), (-l, 0.12, -a, -l + 0.07, h - 0.08, a), (l - 0.07, 0.12, -a, l, h - 0.08, a))
        for q, b in enumerate(lados):
            c.solido(*b, "ondulado" if q else "madeira", cc if q else "#8f6b48", "metal", gira=q > 1)
        if not aberto:
            c.solido(-l, 0, a - 0.05, l, h, a, "ondulado", cc, "metal")
        c.solido(-l, 0, -a, l, h, -a + 0.05, "ondulado", cc, "metal")
        for sx in (-l, l):
            for sz in (-a, a):
                c.d.caixa(sx - 0.05, 0, sz - 0.05, sx + 0.05, h + 0.02, sz + 0.05, "metal", cc)


def cercado(c):
    """Tapume de chapa em volta, com portão para a estrada."""
    r = np.random.default_rng(8)
    tons = ["#b7a08a", "#9c7a62", "#c4b8a4", "#8aa09c", "#a8643f"]

    def lado(p, q):
        p, q = np.array(p, float), np.array(q, float)
        L = np.linalg.norm(q - p)
        n = int(L / 2.2)
        yaw = -math.degrees(math.atan2(q[1] - p[1], q[0] - p[0]))
        with c.em(p[0], 0, p[1], ry=yaw):
            for i in range(n):
                a = L * i / n
                h = 2.5 + r.uniform(-0.25, 0.35)
                c.b.caixa(a, -0.4, -0.04, a + L / n - 0.02, h, 0.04, "ondulado", tons[int(r.integers(5))], sem="d", gira=True)
                if i % 2 == 0:
                    c.b.caixa(a - 0.06, -0.4, 0.04, a + 0.06, 2.4, 0.16, "madeira", "#6d5038", sem="d", gira=True)
            c.colisor(0, -0.5, -0.08, L, 2.6, 0.14, "metal")
    lado((X0, Z0), (X1, Z0))
    lado((X0, Z1), (X0, Z0))
    lado((X1, Z1), (X0, Z1))
    lado((X1, Z0), (X1, -69))
    lado((X1, -58), (X1, Z1))
    for z in (-69.0, -58.0):
        c.solido(X1 - 0.2, -0.3, z - 0.2, X1 + 0.2, 6.4, z + 0.2, "madeira", "#6d5038", "wood", sem="d", gira=True)
    c.b.caixa(X1 - 0.12, 4.7, -69.6, X1 + 0.12, 6.3, -57.4, "madeira", "#5a3a22", b=0.03)
    for a in (90, -90):
        with c.em(X1 + (0.13 if a > 0 else -0.13), 5.5, -63.5, ry=a):
            c.d.placa("ferrovelho", 0, 0, 0, 7.6, 1.43)


def percurso(c):
    """Rota: caixote -> carros -> contêineres -> lança do guindaste -> cabine."""
    c.marca("spawn_ferro", -103.5, 0.06, -63.5, 90)
    conteiner(c, -112, 0, -52, 90, "#3a7f8c", 6.0)                       # 2,5 m
    c.objeto("caixote_g", -107.8, 0.02, -52)
    c.objeto("fardo_feno", -107.6, 0.02, -50.4)
    c.zona("ferro_1", -112, 3.5, -52, 6.0, 2.0, 2.4)
    y = pilha(c, -121.5, -52, 90, 3, 1)                                  # ~3,6 m
    c.solido(-124.2, y - 0.1, -53.2, -118.8, y, -50.8, "madeira", "#c79f6c", "wood", b=0.02)
    conteiner(c, -133, 0, -53, 0, "#c65a2c", 6.0)
    conteiner(c, -133, 2.5, -53, 0, "#d8b23c", 6.0)                      # 5,0 m
    c.zona("ferro_2", -121.5, y + 1.0, -52, 5.4, 2.0, 2.4)
    with c.em(-131.78, 0, -53, ry=90):
        c.escada_mao(0, 0, 0, 5.0)
    c.solido(-131.9, 4.0, -53.6, -129.9, 4.12, -52.4, "metal", "#8d969c", "metal")   # ressalto para o pulo
    c.zona("ferro_3", -133, 6.0, -53, 2.6, 2.0, 6.0)
    conteiner(c, -133, 0, -66, 0, "#6f8f4a", 6.0)
    conteiner(c, -133, 2.5, -66, 90, "#3a6fa8", 6.0)
    c.solido(-133.45, 5.0, -64.78, -132.55, 5.09, -56.0, "madeira", "#d8b584", "wood", b=0.012, gira=True)
    c.zona("ferro_4", -133, 6.0, -66, 6.0, 2.0, 2.6)
    y2 = pilha(c, -142.0, -66, 0, 4, 3)
    c.solido(-144.6, y2 - 0.3, -68.0, -139.2, y2, -64.0, "madeira", "#c79f6c", "wood", b=0.02)
    # Cabine do guindaste: chegada, com vista do pátio inteiro.
    conteiner(c, -150.2, 0, -66, 0, "#8a4a2c", 6.0)
    conteiner(c, -150.2, 2.5, -66, 0, "#a8923c", 6.0)
    c.solido(-151.42, 5.0, -69.2, -148.8, 5.15, -62.8, "metal", "#8d969c", "metal")
    c.zona("ferro_fim", -150.2, 6.1, -66, 2.8, 2.0, 6.0)
    with c.em(-151.44, 0, -66, ry=-90):
        c.escada_mao(0, 0, 0, 5.15)
    guindaste(c, -160, -66)


def guindaste(c, x, z):
    """Pórtico de sucata com eletroímã sobre a pilha."""
    am = "#e0a020"
    for zz in (z - 10, z + 10):
        c.solido(x - 0.3, 0, zz - 0.3, x + 0.3, 11, zz + 0.3, "metal", am, "metal", sem="d", b=0.04)
        c.d.tubo([(x, 8, zz), (x, 10.8, zz + (3 if zz < z else -3))], 0.09, 5, "metal", am)
    c.solido(x - 0.35, 10.9, z - 11, x + 0.35, 11.6, z + 11, "metal", am, "metal", b=0.04)
    for q in range(9):
        with c.em(x + 0.36, 11.25, z - 9 + q * 2.25, ry=90):
            c.d.placa("faixa", 0, 0, 0, 1.6, 0.35)
    k.fio(c, c.ponto(x, 10.9, z + 4), c.ponto(x, 6.4, z + 4), 0, 0.04, 2)
    with c.em(x, 5.9, z + 4):
        c.b.cilindro(1.0, 0, 0.45, 14, "metal", "#33363f", b=0.06)
    carro(c, x, 4.55, z + 4, 20, 2)


def patio(c):
    r = np.random.default_rng(41)
    i = 0
    for x, z, yaw, n in ((-106, -100, 90, 3), (-112, -100, 88, 2), (-118.5, -100, 92, 4), (-125, -100, 90, 3), (-131, -99.5, 85, 2), (-164, -96, 0, 4),
                         (-164, -90, 4, 3), (-161, -96, 0, 2), (-164, -84, 0, 2), (-164, -44, 0, 3), (-161.4, -44, 3, 2), (-164, -38, 0, 2),
                         (-150, -36, 90, 3), (-143.5, -36, 92, 2), (-120, -36, 90, 2), (-126, -36, 90, 3), (-146, -84, 30, 1), (-122, -82, 110, 1)):
        pilha(c, x, z, yaw, n, i)
        i += 1
    # Sucata solta: estas o jogador empurra, bate e explode.
    for q, (x, z, yaw) in enumerate(((-114, -72, 20), (-120, -76, -40), (-128, -84, 70), (-138, -80, 10), (-112, -86, 100), (-150, -52, 60), (-116, -62.5, 80))):
        c.objeto("carcaca" if q % 2 else "carcaca_b", x, altura(x, z) + 0.02, z, yaw, ("alvo_ferro",))
    for x, z in ((-110, -78), (-133, -90), (-147, -75), (-108, -90), (-140, -46)):
        c.objeto("barril_explosivo", x, 0.03, z, 0, ("alvo_ferro",))
    for x, z in ((-109, -78.4), (-134, -90.5), (-107.2, -90), (-126, -72)):
        c.objeto("barril", x, 0.03, z, 0, ("alvo_ferro",))
    for q in range(9):                                 # torres de pneus
        x, z = (-155.5, -78) if q < 5 else (-155.2, -80.4)
        c.objeto("pneu", x, 0.03 + (q % 5) * 0.225, z)
    for _ in range(60):                                # miudeza de metal pelo chão
        x, z = r.uniform(X0 + 3, X1 - 2), r.uniform(Z0 + 3, Z1 - 2)
        with c.em(x, 0.03, z, ry=r.uniform(0, 360), rz=r.uniform(-14, 14)):
            c.d.caixa(-r.uniform(0.1, 0.5), 0, -0.15, r.uniform(0.1, 0.5), 0.04, r.uniform(0.0, 0.3), "metal", CORES[int(r.integers(6))][int(r.integers(2))])
    # Barraco do Tião.
    with c.em(-104, 0, -43, ry=0):
        c.solido(-3, 0, -3, 3, 2.7, 3, "madeira", "#a8855c", "wood", sem="d", div=1.5, gira=True)
        c.solido(-3.4, 2.7, -3.9, 3.4, 2.85, 3.4, "ondulado", "#b7bdc2", "metal")
        with c.em(0, 0, -3.01, ry=180):
            c.d.caixa(-1.9, 0, 0, -0.9, 2.05, 0.05, "madeira", "#6d5038", sem="n", gira=True)
            c.d.caixa(0.3, 1.0, 0, 1.9, 2.0, 0.05, "madeira", "#f2ede0", sem="n")
            c.d.caixa(0.4, 1.08, 0.05, 1.8, 1.92, 0.055, "liso", "#22303a", sem="n", brilho=0.8)
        k.antena(c, 2, 2.85, 1, 40)
        c.objeto("sofa", 1.2, 0.02, -4.4, 0)
        c.objeto("geladeira", 3.6, 0.02, -2.0, -90)


def ponte_caida(c):
    """Rampa de pranchas de um lado, chegada em declive do outro."""
    z = -55.0
    xe, xd = meio(z) - meia_boca(z), meio(z) + meia_boca(z)
    # Rampa: 9 m, sobe 1,7 m.
    a, b, h = xe - 9.5, xe + 0.6, 1.8
    n = 14
    for i in range(n):
        p0, p1 = i / n, (i + 1) / n
        ya, yb = h * p0 ** 1.35, h * p1 ** 1.35
        xa, xb = a + (b - a) * p0, a + (b - a) * p1 - 0.03
        q = [(xa, ya, z - 3.2), (xb, yb, z - 3.2), (xb, yb, z + 3.2), (xa, ya, z + 3.2)]
        tom = c.r.uniform(0.82, 1.0)
        c.b.quad(*q, "madeira", (0.86 * tom, 0.68 * tom, 0.50 * tom), gira=False)
        c.b.quad((xb, yb, z - 3.2), (xb, yb, z + 3.2), (xb, yb - 0.12, z + 3.2), (xb, yb - 0.12, z - 3.2), "madeira", 0.6)
        c.convexo([(xa, ya, z - 3.2), (xa, ya, z + 3.2), (xb + 0.03, yb, z - 3.2), (xb + 0.03, yb, z + 3.2), (xa, min(ya, 0) - 0.5, z - 3.2), (xa, -0.5, z + 3.2), (xb + 0.03, -0.5, z - 3.2), (xb + 0.03, -0.5, z + 3.2)], "wood")
    for s in (-1, 1):
        c.b.quad(*([(a, 0.02, z + s * 3.2), (b, h, z + s * 3.2), (b, -0.3, z + s * 3.2), (a, -0.3, z + s * 3.2)] if s > 0 else [(b, h, z + s * 3.2), (a, 0.02, z + s * 3.2), (a, -0.3, z + s * 3.2), (b, -0.3, z + s * 3.2)]), "madeira", (0.7, 0.54, 0.4))
    # Restos: esteios inclinados, vigas penduradas e tábuas no leito.
    for x, ang in ((xe + 3.6, 7), (xd - 3.6, -9)):
        for dz in (-2.4, 2.4):
            with c.em(x, -FUNDO - 0.4, z + dz, rz=ang):
                c.solido(-0.22, 0, -0.22, 0.22, FUNDO - 1.6, 0.22, "madeira", "#7a5a3c", "wood", gira=True)
    for dz, ang, L in ((-2.4, -52, 6.0), (2.4, -63, 5.0), (0.4, -58, 4.2)):
        with c.em(xd - 0.2, -0.15, z + dz, rz=-ang):
            c.solido(-L, -0.12, -0.14, 0, 0.12, 0.14, "madeira", "#8a6846", "wood")
    for q in range(9):
        x = c.r.uniform(xe + 9, xd - 9)
        with c.em(x, -FUNDO + 0.35, z + c.r.uniform(-7, 7), ry=c.r.uniform(0, 180), rz=c.r.uniform(-12, 12)):
            c.solido(-1.5, 0, -0.16, 1.5, 0.08, 0.16, "madeira", "#a8855c", "wood")
    # Chegada: mesa de terra que recebe o carro, com barris de cada lado.
    P = [(xd + 0.2, 0.0), (xd + 16, 0.0)]
    c.zona("canion_pouso", xd + 18, 1.6, z, 28.0, 5.0, 26.0)
    for i in range(6):
        c.objeto("barril_explosivo", xd + 27 + (i % 3) * 1.1, 0.03, z - 1.1 + (i // 3) * 2.2, 0, ("alvo_barris",))
    for i in range(3):
        c.objeto("barril", xd + 30.5, 0.03, z - 1.4 + i * 1.4, 0, ("alvo_barris",))
    for s in (-1, 1):
        c.objeto("fardo_feno", xd + 25, 0.03, z + s * 5.5, 90)
        c.objeto("fardo_feno", xd + 26.6, 0.03, z + s * 5.5, 90)
        c.objeto("cerca_madeira", xe - 11.5, 0.03, z + s * 5.4, 90)
        k.placa_rua(c, "perigo", xe - 24, z + s * 5.4, -90, y=0.0, w=1.0, h=1.0, alt=2.6)
        with c.em(xe - 1.0, 0, z + s * 3.7):
            c.solido(-0.12, 0, -0.12, 0.12, 4.4, 0.12, "madeira", "#7a5a3c", "wood", sem="d", gira=True)
    k.bandeirinhas(c, (xe - 1.0, 4.35, z - 3.7), (xe - 1.0, 4.35, z + 3.7), 0.05)
    c.marca("spawn_canion", -72.0, 0.1, z, -90)
    print("  vão da ponte caída: %.1f m" % (xd - xe - 0.6))


def pinguela(c, z=-98.0):
    """Ponte pênsil estreita: travessia a pé, com balaústres e tábuas faltando."""
    x0, x1 = meio(z) - meia_boca(z) - 0.8, meio(z) + meia_boca(z) + 0.8
    y0, y1 = altura(x0, z) + 0.05, altura(x1, z) + 0.05
    n = 40
    f = lambda t: y0 + (y1 - y0) * t - 1.6 * 4 * t * (1 - t)
    for i in range(n):
        if i in (13, 14, 25):
            continue
        t = (i + 0.5) / n
        x = x0 + (x1 - x0) * t
        ang = math.degrees(math.atan2(f(t + 0.01) - f(t - 0.01), (x1 - x0) * 0.02))
        with c.em(x, f(t), z, rz=ang):
            c.solido(-(x1 - x0) / n * 0.46, -0.05, -0.75, (x1 - x0) / n * 0.46, 0.0, 0.75, "madeira", "#a8855c" if i % 3 else "#8a6846", "wood", gira=True)
    for s in (-0.8, 0.8):
        c.d.tubo([(x0 + (x1 - x0) * t, f(t) + 1.0, z + s) for t in np.linspace(0, 1, 13)], 0.03, 4, "liso", "#5a4632")
        for t in np.linspace(0.05, 0.95, 15):
            c.d.tubo([(x0 + (x1 - x0) * t, f(t), z + s), (x0 + (x1 - x0) * t, f(t) + 1.0, z + s)], 0.015, 3, "liso", "#5a4632")
        for x, y in ((x0, y0), (x1, y1)):
            c.solido(x - 0.12, y - 0.8, z + s - 0.12, x + 0.12, y + 1.35, z + s + 0.12, "madeira", "#6d5038", "wood", sem="d", gira=True)


def descida(c):
    """Escada de marinheiro e carreiro de terra: ninguém fica preso no fundo."""
    z = -20.0
    x = meio(z) - meia_boca(z)
    with c.em(x + 7.0, 0, z):
        pass
    kn.trilha(c, [(meio(q), q) for q in range(-110, 80, 12)], 4.0, "terra", (0.95, 0.74, 0.58), 0.04, altura=lambda a, b: -fundo(b) + 0.03)


def montar(c):
    cercado(c)
    percurso(c)
    patio(c)
    ponte_caida(c)
    pinguela(c)
    descida(c)
