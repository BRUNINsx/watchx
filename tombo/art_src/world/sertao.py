"""Monta o Sertão. Uso: /opt/blender-venv/bin/python -I sertao.py [sem_ao]"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)

import numpy as np  # noqa: E402
import kit_natureza as kn  # noqa: E402
import kit_rua as k  # noqa: E402
import saida  # noqa: E402,F401
import sertao_base as sb  # noqa: E402
import sertao_ferro  # noqa: E402
import sertao_posto  # noqa: E402
from cena import Cena  # noqa: E402
from geo import Malha, cor  # noqa: E402
from vila_horizonte import serra  # noqa: E402

RAIZ = os.path.normpath(os.path.join(AQUI, "..", ".."))
altura = sb.altura


def marcos(c):
    torre(c, -30, -30)
    catavento(c, 14, -30)
    capela(c, 127, -98)
    # Postes acompanham a rodovia.
    ps = [k.poste_fio(c, x, -10.5, 0.0, 8.2, 90, False, x == -84) for x in (-180, -148, -116, -84, -52, -20, 12, 40)]
    ps += [k.poste_fio(c, x, -10.5, 0.0, 8.2, 90, False) for x in (84, 112, 140, 168)]
    k.rede(c, ps)
    k.placa_rua(c, "br", -100, 7.8, 90, y=0.0, w=0.9, h=0.9)
    k.placa_rua(c, "br", 110, -7.8, -90, y=0.0, w=0.9, h=0.9)
    k.outdoor(c, "canion", 18, 0, -12.5, 6.4, 2.4, 58, 2.6)
    k.outdoor(c, "anuncio_c", -122, 0, 15, 11.0, 1.4, 60, 3.0)
    k.outdoor(c, "cartaz_a", 104, 0, 14, 3.4, 5.1, -70, 2.0)
    for x in (30, 34, 38):
        k.placa_rua(c, "curva", x, 7.9, -90, y=0.0, w=0.7, h=0.7, alt=1.6)


def torre(c, x, z, h=11.0):
    """Caixa-d'água de ferro em quatro pernas, com passarela."""
    with c.em(x, 0, z):
        for sx in (-1, 1):
            for sz in (-1, 1):
                c.b.tubo([(sx * 2.5, -0.2, sz * 2.5), (sx * 1.7, h, sz * 1.7)], 0.13, 6, "metal", "#8f4a34")
                c.colisor(sx * 2.1 - 0.35, 0, sz * 2.1 - 0.35, sx * 2.1 + 0.35, h, sz * 2.1 + 0.35, "metal")
        for f in range(4):
            with c.em(0, 0, 0, ry=f * 90):
                for q in range(3):
                    y0, y1 = q * h / 3 + 0.3, (q + 1) * h / 3
                    w0, w1 = 2.5 - 0.8 * y0 / h, 2.5 - 0.8 * y1 / h
                    c.d.tubo([(-w0, y0, w0), (w1, y1, w1)], 0.035, 4, "metal", "#7d4a34")
                    c.d.tubo([(w0, y0, w0), (-w1, y1, w1)], 0.035, 4, "metal", "#7d4a34")
                    c.d.tubo([(-w1, y1, w1), (w1, y1, w1)], 0.05, 4, "metal", "#7d4a34")
        c.solido(-3.0, h, -3.0, 3.0, h + 0.14, 3.0, "madeira", "#a8855c", "wood", div=1.5)
        for a, b in (((-3, -3), (3, -3)), ((3, -3), (3, 3)), ((3, 3), (-3, 3)), ((-3, 3), (-3, -3))):
            for y in (0.6, 1.1):
                c.d.tubo([(a[0], h + y, a[1]), (b[0], h + y, b[1])], 0.03, 4, "metal", "#8f4a34")
            if a != (3, 3):
                c.colisor(min(a[0], b[0]) - 0.04, h, min(a[1], b[1]) - 0.04, max(a[0], b[0]) + 0.04, h + 1.1, max(a[1], b[1]) + 0.04, "metal")
        c.b.cilindro(2.2, h + 0.14, h + 4.4, 18, "ondulado", "#c98a5c", tampa="")
        c.b.torno([(2.35, h + 4.35), (1.2, h + 5.3), (0, h + 5.7)], 18, "ondulado", "#b0523a")
        c.convexo([(math.cos(a) * 2.2, y, math.sin(a) * 2.2) for a in np.linspace(0, 6.28, 13)[:-1] for y in (h, h + 4.4)] + [(0, h + 5.7, 0)], "metal")
        with c.em(0, h + 2.4, 2.24):
            c.d.placa("logo", 0, 0, 0, 1.8, 2.25)
        with c.em(0, 0, 3.02, ry=0):
            c.escada_mao(0, 0, 0, h + 0.14)
        c.colisor(-0.4, 0, 2.7, 0.4, h, 3.0, "metal")


def catavento(c, x, z, h=9.0):
    """Catavento de poço, com bebedouro."""
    with c.em(x, 0, z):
        for sx in (-1, 1):
            for sz in (-1, 1):
                c.b.tubo([(sx * 1.2, -0.2, sz * 1.2), (sx * 0.12, h, sz * 0.12)], 0.05, 5, "metal", "#a9b0b2")
        for y in (2.2, 4.4, 6.4):
            w = 1.2 - 1.08 * y / h
            for f in range(4):
                with c.em(0, y, 0, ry=f * 90):
                    c.d.tubo([(-w, 0, w), (w, 0, w)], 0.028, 4, "metal", "#a9b0b2")
        c.colisor(-0.8, 0, -0.8, 0.8, 3.2, 0.8, "metal")
        with c.em(0, h, 0.0, ry=35):
            for q in range(16):
                with c.em(0, 0, 0.5, rz=q * 22.5):
                    c.d.quad((-0.10, 1.65, 0.1), (0.26, 1.60, -0.04), (0.10, 0.5, -0.02), (-0.05, 0.5, 0.04), "metal", "#d8dde0", dupla=True)
            with c.em(0, 0, 0.5, rx=90):
                c.d.rosca(1.2, 0.02, 20, 3, "metal", "#a9b0b2")
            c.b.caixa(-0.04, -0.04, -1.9, 0.04, 0.04, 0.5, "metal", "#8f4a34")
            c.d.quad((0, 0.6, -2.6), (0, 0.45, -1.6), (0, -0.45, -1.6), (0, -0.6, -2.6), "metal", "#c23a2c", dupla=True)
        c.solido(2.0, 0, -1.6, 3.2, 0.6, 1.6, "concreto", 0.95, "concrete", b=0.03, sem="d")
        c.d.quad((2.12, 0.55, -1.48), (3.08, 0.55, -1.48), (3.08, 0.55, 1.48), (2.12, 0.55, 1.48), "liso", "#4a7a86", brilho=0.95)
    for q in range(5):
        c.objeto("cerca_madeira", x - 5 + q * 2.6, altura(x - 5 + q * 2.6, z + 6) + 0.02, z + 6)


def capela(c, x, z):
    """Capelinha caiada, com sineiro onde dá para subir."""
    y = 0.0
    with c.em(x, y, z, ry=180):
        c.solido(-5.2, -0.4, -7.5, 7.6, 0.5, 7.0, "pedra", (1.0, 0.92, 0.84), "concrete", sem="d", div=2.5)
        for i in range(2):
            c.solido(-2.0, -0.3, -8.2 - i * 0.35 + 0.35, 2.0, 0.34 - i * 0.17, -7.5, "concreto", 0.98, "concrete", sem="d")
        cal, azul = "#f8f4ea", "#2f6fa8"
        c.solido(-4, 0.5, -5, 4, 5.0, 6, "reboco", cal, "concrete", sem="d", div=1.8)
        c.b.prisma([(-4, 5.0), (4, 5.0), (0, 7.6)], -5.0, -4.7, "reboco", cal)
        c.b.prisma([(-4, 5.0), (4, 5.0), (0, 7.6)], 5.7, 6.0, "reboco", cal)
        for s in (1, -1):
            q = [(0, 7.7, -5.2), (0, 7.7, 6.2), (s * 4.4, 4.85, 6.2), (s * 4.4, 4.85, -5.2)]
            c.b.quad(*(q[::-1] if s < 0 else q), "telha", (1.0, 0.92, 0.84), div=3.0, gira=True, dupla=True)
        c.convexo([(-4.4, 4.8, -5.2), (4.4, 4.8, -5.2), (-4.4, 4.8, 6.2), (4.4, 4.8, 6.2), (0, 7.68, -5.2), (0, 7.68, 6.2)], "tile")
        c.solido(4.0, 0.5, -5.0, 6.4, 8.0, -2.6, "reboco", cal, "concrete", sem="d", div=1.8)     # sineiro
        for sx in (4.12, 6.28):
            for sz in (-4.88, -2.72):
                c.solido(sx - 0.14, 8.0, sz - 0.14, sx + 0.14, 10.0, sz + 0.14, "reboco", cal, "concrete", sem="d")
        c.solido(3.8, 10.0, -5.2, 6.6, 10.25, -2.4, "concreto", azul, "concrete")
        c.b.torno([(1.7, 10.25), (0.9, 11.3), (0, 12.0)], 4, "telha", (1.0, 0.9, 0.82), suave=False)
        with c.em(5.2, 9.0, -3.8):
            c.d.torno([(0.42, 0), (0.30, 0.2), (0.24, 0.55), (0, 0.7)], 12, "metal", "#c9a23a")
        with c.em(0, 0, -5.02, ry=180):
            c.d.caixa(-1.0, 0.5, 0, 1.0, 3.4, 0.06, "madeira", azul, sem="n", gira=True)
            c.d.caixa(-0.02, 0.5, 0.06, 0.02, 3.4, 0.08, "liso", "#1c3f66", sem="n")
            c.d.caixa(-1.2, 0.5, 0, -1.0, 3.6, 0.1, "liso", azul, sem="n")
            c.d.caixa(1.0, 0.5, 0, 1.2, 3.6, 0.1, "liso", azul, sem="n")
            with c.em(0, 5.4, 0.02, rx=90):
                c.d.cilindro(0.5, 0, 0.06, 14, "liso", azul)
        for zz, a in ((-1.0, 90), (3.0, 90), (0.8, -90), (3.6, -90)):
            with c.em(4.01 if a > 0 else -4.01, 0.5, zz, ry=a):
                c.d.caixa(-0.45, 1.5, 0, 0.45, 3.1, 0.05, "madeira", azul, sem="n", gira=True)
        for d in ((-0.09, 7.6, 0.09, 9.4), (-0.55, 8.6, 0.55, 8.8)):
            c.b.caixa(d[0], d[1], -5.0, d[2], d[3], -4.85, "liso", azul)
        with c.em(6.42, 0, -3.8, ry=90):
            c.escada_mao(0, 0.5, 0, 7.5)
        for s in (-1, 1):
            c.objeto("banco", s * 3.4, 0.52, -6.3, 0)
            c.objeto("vaso", s * 1.7, 0.52, -5.7)


def mato(c):
    r = np.random.default_rng(77)
    n = 0
    while n < 560:
        x, z = r.uniform(-sb.LX, sb.LX), r.uniform(-sb.LZ, sb.LZ)
        f = sb._livre(x, z)
        if f < 0.35:
            continue
        n += 1
        y = altura(x, z)
        q = r.random()
        if q < 0.045:
            c.planta("mandacaru", x, y, z, r.uniform(0.8, 1.35))
            c.colisor(x - 0.18, y, z - 0.18, x + 0.18, y + 3.0, z + 0.18, "wood")
        elif q < 0.10:
            c.planta("galhada", x, y, z, r.uniform(0.8, 1.3))
            c.colisor(x - 0.15, y, z - 0.15, x + 0.15, y + 2.2, z + 0.15, "wood")
        elif q < 0.13:
            c.planta("juazeiro", x, y, z, r.uniform(0.8, 1.2))
            c.colisor(x - 0.22, y, z - 0.22, x + 0.22, y + 2.5, z + 0.22, "wood")
        elif q < 0.24:
            c.planta("xiquexique", x, y - 0.03, z, r.uniform(0.7, 1.4))
        elif q < 0.42:
            c.planta("macambira", x, y, z, r.uniform(0.7, 1.4))
        elif q < 0.90:
            c.planta("capim_seco", x, y, z, r.uniform(0.8, 1.6))
        elif q < 0.97:
            s = r.uniform(0.25, 0.8)
            kn.pedregulho(c, x, y + s * 0.2, z, s * 1.3, s, s, r.uniform(0, 360), sb.PEDRA, colide=s > 0.45, sub=1)
        else:
            c.objeto("cacto", x, y + 0.02, z, r.uniform(0, 360))
    for x, z, s in ((20, 62, 3.2), (-140, 100, 4.2), (112, 44, 3.4), (166, -92, 4.6), (-26, -92, 4.0), (22, -96, 3.0), (-150, 18, 2.6), (134, 118, 3.4), (-36, 112, 3.6)):
        y = altura(x, z)
        for q in range(5):                               # matacões para escalar
            a = q * 1.3 + x
            kk = s * (1.0 - q * 0.15)
            kn.pedregulho(c, x + math.cos(a) * s * 0.95 * (q > 0), y + kk * 0.16, z + math.sin(a) * s * 0.95 * (q > 0), kk, kk * r.uniform(0.7, 1.0), kk * 0.9, r.uniform(0, 360), sb.PEDRA)
    for a in np.linspace(0, 1, 130):                     # beira da estrada
        for s in (-1, 1):
            x = -sb.LX + 2 * sb.LX * a + r.uniform(-1, 1)
            if abs(x - 60) > 18:
                c.planta("capim_seco", x, 0.0, s * r.uniform(7.6, 11.5) if not (s > 0 and -88 < x < -32) else 7.4, r.uniform(0.7, 1.3))
    for q in range(120):                                 # mata além do limite
        a = r.uniform(0, 6.28)
        x, z = math.cos(a) * r.uniform(200, 280), math.sin(a) * r.uniform(150, 230)
        if abs(z) > 14 and (abs(x) > sb.LX + 6 or abs(z) > sb.LZ + 6):
            c.planta(["juazeiro", "mandacaru", "galhada", "mandacaru"][q % 4], x, altura(x, z), z, r.uniform(1.0, 1.7))


def rota(c):
    """Portões do racha: arco de bambu com bandeirinhas e zona no vão."""
    e = sb.eixo_racha
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(e, axis=0), axis=1))])
    print("  racha: %.0f m por terra + %.0f m de asfalto" % (L[-1], 88 + 128))
    c.marca("spawn_racha_sertao", e[1][0], 0.1, e[1][1], math.degrees(math.atan2(-(e[4] - e[1])[0], -(e[4] - e[1])[1])))
    for i, s in enumerate((110, 225, 345, 470)):
        p = np.array([np.interp(s, L, e[:, 0]), np.interp(s, L, e[:, 1])])
        q = np.array([np.interp(s + 2, L, e[:, 0]), np.interp(s + 2, L, e[:, 1])]) - p
        portao(c, "racha_%d" % (i + 1), p[0], p[1], math.degrees(math.atan2(-q[0], -q[1])))
    portao(c, "racha_5", 60.0, 0.0, 90, 11.4)
    portao(c, "racha_fim", -128.0, 0.0, 90, 13.0)


def portao(c, nome, x, z, yaw, larg=12.0):
    with c.em(x, 0, z, ry=yaw):
        for s in (-1, 1):
            c.solido(s * larg / 2 - 0.1, -0.3, -0.1, s * larg / 2 + 0.1, 4.6, 0.1, "madeira", "#d8b03c", "wood", sem="d", gira=True)
            c.objeto("pneu", s * (larg / 2 - 0.0), 0.04, 0.9)
        k.bandeirinhas(c, c.ponto(-larg / 2, 4.5, 0), c.ponto(larg / 2, 4.5, 0), 0.04)
        if nome == "racha_fim":
            for a in (0, 180):
                with c.em(0, 5.0, 0, ry=a):
                    c.d.placa("xadrez", 0, 0, 0.06, larg, 0.9)
        c.zona(nome, 0, 1.8, 0, larg, 4.0, 3.0)


def horizonte():
    m, r = Malha(), np.random.default_rng(5)
    for a in ((-900, -900, 900, -290), (-900, 290, 900, 900), (-900, -290, -320, 290), (320, -290, 900, 290)):   # vão no meio: o cânion é mais fundo
        m.quad((a[0], -1.0, a[1]), (a[2], -1.0, a[1]), (a[2], -1.0, a[3]), (a[0], -1.0, a[3]), "seco", sb.SECO)
    for i, (x, z, rx, rz, h) in enumerate(((-250, -230, 60, 34, 62), (-110, -270, 74, 40, 78), (40, -300, 60, 36, 56), (170, -250, 46, 40, 84), (270, -190, 40, 44, 60),
                                           (330, 60, 44, 60, 74), (290, 190, 58, 36, 52), (150, 270, 70, 38, 66), (-20, 300, 60, 34, 44), (-170, 260, 72, 40, 72),
                                           (-320, 150, 44, 60, 58), (-340, -70, 40, 52, 80), (200, -210, 13, 12, 62), (-290, 60, 11, 12, 44))):
        kn.chapada(m, x, z, rx, rz, h, i + 3, (1.0, 0.78, 0.62))
    serra(m, 480, 90, 0, 360, "#b08d78", 1.0, 80, -6)
    for i, (x, z) in enumerate(((-110, -268), (-140, -276), (-80, -272), (150, 268), (180, 272))):   # eólicas na chapada
        y = (78 if i < 3 else 66) - 3
        with m.em(x, y, z, ry=0 if i < 3 else 180):
            m.cilindro(1.3, 0, 42, 8, "liso", "#f4f4f0", r2=0.7)
            m.caixa(-1, 41, -1.5, 1, 43, 2.5, "liso", "#f4f4f0")
            for q in range(3):
                with m.em(0, 42, 2.8, rz=q * 120 + i * 37):
                    m.quad((-0.35, 24, 0), (0.15, 24, 0), (0.9, 1, 0), (-0.9, 1, 0), "liso", "#f4f4f0", dupla=True)
    return m.juntar()


def main():
    c = Cena("sertao")
    c.celula = 74.0
    for f in (sb.montar, sertao_posto.montar, sertao_ferro.montar, marcos, rota, mato):
        n0 = sum(len(p[6]) for p in c.b.partes + c.d.partes)
        f(c)
        print(f.__module__, f.__name__, sum(len(p[6]) for p in c.b.partes + c.d.partes) - n0, "tri")
    c.extras["bounds"] = [-195, -24, -145, 390, 140, 290]
    c.extras["air"] = "poeira"
    c.extras["env"] = {"sky": "ceu_sertao", "sun_dir": [-0.62, 0.80, 0.70], "sun": [1.0, 0.90, 0.72], "sun_energy": 2.0, "ambient": [0.80, 0.78, 0.82], "ambient_energy": 0.85,
                       "fog": [0.93, 0.80, 0.66], "fog_begin": 90.0, "fog_end": 620.0, "fog_density": 0.62}
    c.gravar(os.path.join(RAIZ, "src/world/maps/sertao"), os.path.join(AQUI, "layout"), "sem_ao" not in sys.argv, [("horizonte", horizonte(), "mundo")])


if __name__ == "__main__":
    main()
