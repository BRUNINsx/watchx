"""Vila Tombo: áreas de teste do Instituto. Boliche de carros, corredor dos
martelos, quintal de mecanismos e pátio de demolição."""
import math

import numpy as np

import kit_casas as kc
import kit_rua as k
from geo import cor

Y = 0.15


def boliche(c):
    """Pista de 78 m até dez pinos de 2,6 m, com canaletas e parede de pneus no fim."""
    x0, x1, z = 0.0, 95.0, -86.0
    zn, zs = z - 4.5, z + 4.5
    c.solido(x0, -0.1, zn, x1, 0.03, zs, "madeira", "#e8c48c", "wood", sem="d", div=4.0)
    for q in range(5):                                      # setas de mira
        with c.em(24 + abs(q - 2) * -1.6, 0.045, z + (q - 2) * 1.5, ry=0, rx=-90):
            c.d.placa("seta", 0, 0, 0, 1.1, 1.1)
    k.pintura(c, 12.0, zn, 12.35, zs, "#e23b3b", 0.045)     # linha de falta
    for zz, s in ((zn, -1), (zs, 1)):
        a, b = sorted((zz, zz + s * 0.9))
        c.b.quad((x0 + 10, 0.02, a), (x1, 0.02, a), (x1, 0.02, b), (x0 + 10, 0.02, b), "metal", "#5a6168")
        e = zz + s * 0.9
        a, b = sorted((e, e + s * 0.35))
        c.solido(x0 + 10, 0, a, x1, 0.7, b, "concreto", 1.08, "concrete", b=0.04, sem="d", div=5.0)
        c.b.caixa(x0 + 10, 0.7, a, x1, 0.78, b, "metal", "#e23b3b" if s > 0 else "#2f7fd0", b=0.0, sem="d")
    # Retorno de fundo com pneus e letreiro.
    c.solido(x1 + 1.0, 0, z - 7, x1 + 1.6, 6.4, z + 7, "liso", "#20232c", "concrete", sem="d", b=0.05)
    with c.em(x1 + 0.98, 4.3, z, ry=-90):
        c.d.placa("boliche", 0, 0, 0, 12.0, 3.0)
    for lin in range(2):
        for q in range(12):
            with c.em(x1 + 0.62, 0.36 + lin * 0.62, z - 5.0 + q * 0.92, rz=90):
                c.d.rosca(0.24, 0.12, 12, 6, "liso", "#22242b" if (q + lin) % 2 else "#e9e4d6")
    c.colisor(x1 + 0.3, 0, z - 5.6, x1 + 1.0, 1.4, z + 5.6, "metal")
    for i, n in enumerate((1, 2, 3, 4)):
        for q in range(n):
            c.objeto("pino_boliche", 79 + i * 1.75, 0.04, z + (q - (n - 1) / 2) * 1.75, 0, ("alvo_boliche",))
    # Pórtico de largada e arquibancada.
    for zz in (zn - 0.8, zs + 0.8):
        c.solido(9.7, 0, zz - 0.2, 10.1, 5.4, zz + 0.2, "metal", "#ffc21a", "metal", b=0.03, sem="d")
    c.b.caixa(9.6, 5.0, zn - 1.0, 10.2, 6.2, zs + 1.0, "liso", "#20232c", b=0.05)
    with c.em(9.58, 5.6, z, ry=-90):
        c.d.placa("faixa", 0, 0, 0, 10.4, 0.95)
    arquibancada(c, 30, 60, -76.6, 4)
    c.objeto("bola_gigante", 6.0, 0, -76.0)
    c.objeto("bola_gigante", 3.0, 0, -96.5)
    for q in range(4):
        c.objeto("cone", 1.5 + q * 2.4, 0, -91.8)
    c.marca("spawn_boliche", 3.0, 0.12, z, -90)


def arquibancada(c, x0, x1, z, n):
    """Degraus de concreto e assentos coloridos virados para -Z."""
    cores = ["#e23b3b", "#ffc21a", "#2f7fd0", "#2f9e62"]
    for i in range(n):
        c.solido(x0, 0, z + i * 0.9, x1, 0.45 * (i + 1), z + (i + 1) * 0.9 + 0.02, "concreto", 1.0, "concrete", sem="d", div=4.0)
        m = int((x1 - x0) / 0.62)
        for q in range(m):
            if q % 12 in (5, 6):
                continue
            x = x0 + (q + 0.5) * (x1 - x0) / m
            c.d.caixa(x - 0.22, 0.45 * (i + 1), z + i * 0.9 + 0.32, x + 0.22, 0.45 * (i + 1) + 0.10, z + i * 0.9 + 0.76, "liso", cores[i % 4], sem="d", brilho=0.3)


def martelos(c):
    """Corredor elevado de 7 m de largura. A cerca impede contornar os golpes."""
    x0, x1, z, dy = 6.0, 62.0, -45.0, 1.25 + Y
    h = 3.5
    for a, b in ((x0, 29.2), (36.0, x1)):
        c.solido(a, 0, z - h, b, dy, z + h, "concreto", 1.0, "concrete", sem="d", div=3.0)
        c.b.quad((a, dy + 0.004, z - h + 0.3), (b, dy + 0.004, z - h + 0.3), (b, dy + 0.004, z + h - 0.3), (a, dy + 0.004, z + h - 0.3), "liso", "#d8d2c4")
        for q in range(int((b - a) / 2.0)):
            x = a + 1 + q * 2.0
            c.d.quad((x, dy + 0.008, z - h + 0.3), (x + 0.12, dy + 0.008, z - h + 0.3), (x + 0.12, dy + 0.008, z + h - 0.3), (x, dy + 0.008, z + h - 0.3), "liso", "#b9b2a2")
    # Fosso com espuma: dá para sair subindo 1 m.
    c.solido(29.2, -0.1, z - h, 36.0, 0.34, z + h, "liso", "#2f7fd0", "wood", sem="d")
    for q in range(26):
        with c.em(c.r.uniform(29.8, 35.4), 0.34, c.r.uniform(z - 3, z + 3), ry=c.r.uniform(0, 90)):
            c.d.caixa(-0.3, -0.05, -0.3, 0.3, c.r.uniform(0.12, 0.3), 0.3, "liso", ["#3f8fe0", "#ffc21a", "#e23b3b"][q % 3], b=0.03, sem="d")
    for zz in (z - h, z + h):
        s = 1 if zz > z else -1
        a, b = sorted((zz, zz + s * 0.25))
        c.solido(x0, 0, a, x1, dy + 1.0, b, "concreto", 1.05, "concrete", sem="d", div=3.0)
        c.b.caixa(x0, dy + 1.0, a - 0.02, x1, dy + 1.1, b + 0.02, "metal", "#ffc21a", sem="d")
        n = 14
        for q in range(n + 1):
            x = x0 + (x1 - x0) * q / n
            c.b.caixa(x - 0.05, dy + 1.1, (a + b) / 2 - 0.05, x + 0.05, dy + 3.3, (a + b) / 2 + 0.05, "metal", "#2b2e37", sem="d")
        for yy in (1.7, 2.3, 2.9, 3.28):
            c.d.caixa(x0, dy + yy, (a + b) / 2 - 0.02, x1, dy + yy + 0.035, (a + b) / 2 + 0.02, "metal", "#8d969c")
        c.colisor(x0, dy + 1.0, a, x1, dy + 5.2, b, "limite")
        for q in range(4):
            with c.em(14 + q * 13.2, dy / 2 + 0.5, b + 0.006 if s > 0 else a - 0.006, ry=0 if s > 0 else 180):
                c.d.placa("martelos" if q % 2 else "faixa", 0, 0, 0, 6.4, 0.8 if q % 2 else 0.6)
    # Pórticos: dois pêndulos lado a lado fecham a largura; fases trocadas.
    for i, x in enumerate((53.0, 46.5, 20.5, 14.5)):
        for q, s in enumerate((-1, 1)):
            c.objeto("pendulo", x, dy, z + s * 1.72, 90, ("prova_martelos",), 1.0, {"time": (0.0 if (q + i) % 2 else 1.45) + i * 0.35, "strength": 0.8 + 0.1 * i})
    for i, x in enumerate((40.0, 25.4)):
        c.objeto("martelo", x, dy, z, 0, ("prova_martelos",), 1.0, {"time": i * 1.2, "strength": 0.75 + i * 0.2})
    c.objeto("plataforma_movel", 32.6, 1.16, z, 0, ("prova_martelos",))
    c.b.caixa(29.2, 0.34, z - 1.2, 36.0, 1.16, z + 1.2, "metal", "#5a6168", sem="d")
    c.colisor(29.2, 0.34, z - 0.9, 36.0, 1.15, z + 0.9, "metal")
    # Entrada e saída: escadas e pórticos com letreiro.
    for xa, s in ((x1, 1), (x0, -1)):
        for q in range(4):
            a, b = sorted((xa + s * 0.34 * q, xa + s * 0.34 * (q + 1)))
            c.solido(a, 0, z - 1.6, b, dy - 0.25 * (q + 1), z + 1.6, "concreto", 1.1, "concrete", sem="d")
        for zz in (z - h, z + h):
            c.solido(xa - 0.2, 0, zz - 0.2, xa + 0.2, dy + 4.3, zz + 0.2, "metal", "#ffc21a", "metal", b=0.03, sem="d")
        c.b.caixa(xa - 0.22, dy + 3.5, z - h, xa + 0.22, dy + 4.8, z + h, "liso", "#20232c", b=0.04)
        for r, dx in ((90, 0.226), (-90, -0.226)):
            with c.em(xa + dx, dy + 4.15, z, ry=r):
                c.d.placa("martelos", 0, 0, 0, 6.4, 0.8)
    c.b.quad((x0 + 0.3, dy + 0.01, z - 3.2), (x0 + 3.4, dy + 0.01, z - 3.2), (x0 + 3.4, dy + 0.01, z + 3.2), (x0 + 0.3, dy + 0.01, z + 3.2), "azulejo", "#ffffff", div=1.0)
    c.marca("spawn_martelos", 60.0, dy + 0.05, z, 90)
    c.zona("martelos_fim", x0 + 1.6, dy + 1.75, z, 3.4, 3.5, 6.8)


def quintal(c):
    """Atrás do Instituto: mecanismos para brincar no modo livre."""
    k.pista(c, -8, -70, 62, -52, "calcada", 0.95, Y + 0.006, 3.5)
    k.pista(c, 50, -37, 62, -26, "calcada", 0.95, Y + 0.006, 3.5)
    y = Y + 0.01
    for x in (2, 6, 10):
        c.objeto("trampolim", x, y, -29.0, 0)
    c.objeto("canhao", 56, y, -31, 180, (), 1.0, {"pitch": 50})
    c.objeto("ventilador", 60, y, -60, 90)
    for q in range(4):
        c.objeto("caixa_papelao", 55 + (q % 2) * 0.7, y + (q // 2) * 0.61, -60 + (q % 2) * 0.1, 4 * q)
    c.objeto("esteira", 46, y, -61, 90)
    c.objeto("rampa_m", 34, y, -61, 90)
    c.objeto("tubo_concreto", 25, y, -61, 90)
    c.objeto("tubo_concreto", 25, y, -56.5, 90)
    c.objeto("elevador", 16, y, -66, 0)
    c.objeto("bola_gigante", 8, y, -62)
    c.objeto("sofa", -4, y, -58, 200)
    for q in range(6):
        c.objeto("pneu", 0.0 + (q % 2) * 0.05, y + q * 0.223, -66, 20 * q)
    for x in range(-10, 66, 9):
        c.planta(["sibipiruna", "mangueira"][x % 2], x, Y, -33.2 if x < 46 and x > 14 else -34, c.r.uniform(0.7, 0.9))
        c.planta("arbusto", x + 3, Y, -71.0, c.r.uniform(0.7, 1.0))
    # Galpão de garagem, encostado no fundo do Instituto.
    c.solido(30, Y, -33.4, 44, Y + 4.6, -25.0, "ondulado", "#dfe5e6", "metal", sem="d", div=3.0)
    c.convexo([(29.6, Y + 4.6, -33.8), (44.4, Y + 4.6, -33.8), (29.6, Y + 4.6, -24.6), (44.4, Y + 4.6, -24.6), (29.6, Y + 5.9, -29.2), (44.4, Y + 5.9, -29.2)], "metal")
    for s in (1, -1):
        q = [(29.6, Y + 5.9, -29.2), (44.4, Y + 5.9, -29.2), (44.4, Y + 4.6, -29.2 + s * 4.6), (29.6, Y + 4.6, -29.2 + s * 4.6)]
        c.b.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "ondulado", "#d1682f", gira=True)
    for x, s in ((29.99, -90), (44.01, 90)):
        with c.em(x, Y + 4.6, -29.2, ry=s):
            c.b.prisma([(-4.2, 0), (4.2, 0), (0, 1.3)], -0.02, 0.0, "ondulado", "#dfe5e6")
    for x in (33.5, 40.5):
        with c.em(x, Y, -33.41, ry=180):
            c.d.caixa(-2.4, 0, 0, 2.4, 3.4, 0.05, "ondulado", "#4a7f8c", sem="n", gira=True)


def demolicao(c):
    """Pátio de terra com tapume, guindaste e construções para derrubar."""
    x0, x1, z0, z1 = 84.0, 145.0, -52.0, 20.0
    c.colisor(76, -0.5, -72, 148, 0.02, 25, "dirt")
    k.pista(c, 76, -72, 148, 25, "terra", 0.96, 0.02, 4.0)
    # Tapume em volta, aberto a oeste em dois portões.
    def tapume(ax, az, bx, bz):
        L = math.hypot(bx - ax, bz - az)
        with c.em(ax, 0, az, ry=-math.degrees(math.atan2(bz - az, bx - ax))):
            n = max(1, round(L / 2.4))
            for i in range(n):
                t = ["#d9dfe0", "#4f8fb8", "#d9dfe0", "#e0a63a"][int(c.r.integers(4))]
                c.b.caixa(i * L / n, 0, -0.03, (i + 1) * L / n - 0.02, 2.5 + 0.12 * (i % 3), 0.03, "ondulado", t, sem="d", gira=True, div=3.0)
                c.b.caixa(i * L / n - 0.05, 0, 0.03, i * L / n + 0.05, 2.7, 0.13, "madeira", "#a58257", sem="d", gira=True)
            c.colisor(0, 0, -0.08, L, 2.8, 0.12, "metal")
    for a in ((x0, z0, x0, -24), (x0, -8, x0, 4), (x0, 13, x0, z1), (x0, z1, x1, z1), (x1, z1, x1, z0), (x1, z0, x0, z0)):
        tapume(*a)
    for z in (-24, -8, 4, 13):
        c.solido(x0 - 0.2, 0, z - 0.2, x0 + 0.2, 5.0, z + 0.2, "metal", "#ffc21a", "metal", b=0.03, sem="d")
    c.b.caixa(x0 - 0.12, 4.0, -24, x0 + 0.12, 5.9, -8, "liso", "#20232c", b=0.04)
    for r, dx in ((-90, -0.126), (90, 0.126)):
        with c.em(x0 + dx, 4.95, -16, ry=r):
            c.d.placa("demolicao", 0, 0, 0, 13.0, 1.63)
    alvos(c)
    # Montes de entulho nas bordas.
    for x, z, r, h in ((139, 14, 6.5, 2.6), (141, -46, 7, 3.2), (90, 15, 4.5, 1.6), (112, -48, 6, 2.0)):
        monte(c, x, z, r, h)
    # Containers empilhados e guindaste de torre.
    for x, y, z, a, t in ((139.5, 0, -30, 90, "#d1482f"), (139.5, 2.6, -29.4, 90, "#2f7fd0"), (136.4, 0, -30, 90, "#e0a63a"), (98, 0, -48, 0, "#2f9e62"), (124, 0, 16.5, 4, "#d1482f")):
        with c.em(x, y + 0.02, z, ry=a):
            c.solido(-3.05, 0, -1.22, 3.05, 2.58, 1.22, "ondulado", t, "metal", sem="d", gira=True, div=2.6)
            for sx in (-3.05, 3.0):
                for sz in (-1.24, 1.16):
                    c.d.caixa(sx - 0.02, 0, sz, sx + 0.07, 2.62, sz + 0.08, "metal", cor(t) * 0.7, sem="d")
    guindaste(c, 116, 2.0)
    k.placa_rua(c, "atencao", 82.6, -25.4, -90, 0)
    c.marca("spawn_demolicao", 87.5, 0.12, -16, -90)


def alvos(c):
    """Tudo aqui conta para a fase: grupo alvo_demolicao."""
    G = ("alvo_demolicao",)
    y = 0.03
    # Muro de tijolo em duas fiadas atravessado na entrada.
    for i in range(3):
        for h in range(2):
            c.objeto("muro_tijolo", 101, y + h * 1.225, -18.1 + i * 2.04, 90, G)
    # Barraco: três paredes e telhado de prancha.
    for i, (x, z, a) in enumerate(((112, -9, 0), (114.05, -9, 0), (110.9, -7.85, 90), (115.2, -7.85, 90))):
        for h in range(2):
            c.objeto("muro_tijolo", x, y + h * 1.225, z, a, G)
    for q in range(4):
        c.objeto("prancha", 113, y + 2.46, -8.8 + q * 0.6, 0)
    # Pilha de caixotes grandes com barris explosivos na base.
    for i, (x, h, z) in enumerate(((121, 0, -17), (121, 0, -15.4), (122.6, 0, -16.2), (121.2, 1, -16.2), (122.4, 1, -16.0))):
        c.objeto("caixote_g", x, y + h * 1.505, z, 0, G)
    for x, z in ((119.4, -17.3), (119.5, -15.0), (124.4, -16.4), (104.5, -10), (109.0, -6.4), (128, -28)):
        c.objeto("barril_explosivo", x, y, z, 0, G)
    # Exposição de sucata doméstica.
    for q, id in enumerate(("geladeira", "sofa", "geladeira", "orelhao", "geladeira", "caixa_dagua")):
        c.objeto(id, 106 + q * 2.6, y, -30 + (q % 2) * 0.8, 180 + 10 * q, G)
    for q in range(5):
        c.objeto("janela_vidro", 107 + q * 2.0, y, 4.5, 0, G)
    for q in range(3):
        c.objeto("caixa_dagua", 129, y, -10 + q * 2.4, 0, G)
    for camada, n in enumerate((4, 3, 2)):
        for q in range(n):
            c.objeto("barril", 131.5, y + camada * 0.9, -24 + (q - (n - 1) / 2) * 0.64, 0, G)
    for q in range(4):
        c.objeto("melancia", 104 + q * 0.6, y, -5.0, 30 * q, G)
    c.objeto("rampa_m", 96, y, -29, -90)
    c.objeto("rampa_g", 95, y, 8.5, -90)
    for q in range(5):
        c.objeto("cone", 90 + q * 2.4, y, -10.5)


def monte(c, x, z, r, h):
    """Montinho de terra: cone irregular com colisão convexa."""
    n = 14
    a = np.arange(n) * 2 * math.pi / n
    ra = r * (1 + 0.16 * np.sin(a * 3 + x) + 0.08 * np.cos(a * 5 + z))
    aneis = [(1.0, -0.05), (0.72, 0.36), (0.42, 0.78), (0.16, 0.98)]
    P = [(x + math.cos(t) * q * k1, 0.02 + h * k2, z + math.sin(t) * q * k1) for k1, k2 in aneis for t, q in zip(a, ra)] + [(x, h, z)]
    I = []
    for j in range(3):
        for i in range(n):
            p, q = j * n + i, j * n + (i + 1) % n
            I += [(p, p + n, q), (q, p + n, q + n)]
    I += [(3 * n + i, 4 * n, 3 * n + (i + 1) % n) for i in range(n)]
    P = np.array(P)
    N = np.zeros_like(P)
    for t in I:
        f = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]])
        for i in t:
            N[i] += f
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    c.b.add(P, N, c.b._uv(P, (1, 0, 0), (0, 0, 1), "terra"), I, "terra", cor(0.86))
    c.convexo(P, "dirt")


def guindaste(c, x, z, h=27.0):
    """Guindaste de torre em treliça: o marco do pátio."""
    aco = "#ffc21a"
    with c.em(x, 0, z):
        c.solido(-1.6, 0, -1.6, 1.6, 0.9, 1.6, "concreto", 0.95, "concrete", b=0.06, sem="d")
        c.colisor(-0.7, 0.9, -0.7, 0.7, h, 0.7, "metal")
        L = 0.62
        for sx in (-L, L):
            for sz in (-L, L):
                c.b.caixa(sx - 0.06, 0.9, sz - 0.06, sx + 0.06, h, sz + 0.06, "metal", aco, sem="ud")
        n = 13
        for q in range(n):
            y0, y1 = 0.9 + (h - 0.9) * q / n, 0.9 + (h - 0.9) * (q + 1) / n
            for f in range(4):
                with c.em(0, 0, 0, ry=f * 90):
                    s = 1 if q % 2 else -1
                    c.d.tubo([(-L * s, y0, L), (L * s, y1, L)], 0.035, 4, "metal", aco)
                    c.d.caixa(-L, y1 - 0.04, L - 0.03, L, y1 + 0.04, L + 0.03, "metal", aco, sem="ew")
        c.b.caixa(-1.0, h, -1.0, 1.0, h + 0.5, 1.0, "metal", "#5a6168")
        c.b.caixa(0.9, h + 0.4, -0.7, 2.3, h + 2.3, 0.9, "metal", "#f4efe2", b=0.04)
        c.b.caixa(2.25, h + 1.0, -0.55, 2.32, h + 2.1, 0.75, "liso", "#1d2c3c", brilho=0.9)
        with c.em(0, h + 0.5, 0, ry=158):
            # Lança, contralança e tirantes.
            for a, b in ((0, 26), (-9, 0)):
                c.b.caixa(a, 0, -0.55, b, 0.12, -0.43, "metal", aco)
                c.b.caixa(a, 0, 0.43, b, 0.12, 0.55, "metal", aco)
                c.b.caixa(a, 1.05, -0.06, b, 1.17, 0.06, "metal", aco)
                m = int((b - a) / 1.3)
                for q in range(m):
                    xa, xb = a + (b - a) * q / m, a + (b - a) * (q + 1) / m
                    for s in (-0.49, 0.49):
                        c.d.tubo([(xa, 0.06, s), ((xa + xb) / 2, 1.1, 0), (xb, 0.06, s)], 0.03, 3, "metal", aco)
            c.b.caixa(-0.12, 0, -0.12, 0.12, 5.0, 0.12, "metal", aco)
            k.fio(c, c.ponto(0, 5, 0), c.ponto(20, 1.1, 0), 0.0, 0.03, 2)
            k.fio(c, c.ponto(0, 5, 0), c.ponto(-8, 1.1, 0), 0.0, 0.03, 2)
            c.b.caixa(-9.0, -1.9, -0.8, -6.6, 0.1, 0.8, "concreto", 0.9, b=0.05)
            k.fio(c, c.ponto(17, 0, 0), c.ponto(17, -15, 0), 0.0, 0.03, 2)
            with c.em(17, -16.4, 0):
                c.b.bola(1.3, 14, 9, "metal", "#33363f")


def montar(c):
    boliche(c)
    martelos(c)
    quintal(c)
    demolicao(c)
