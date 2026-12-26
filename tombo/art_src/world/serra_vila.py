"""Serra Gelada: vila de madeira, mirante, teleférico, rampa de esqui,
travessia do lago e floresta."""
import math

import numpy as np

import kit_natureza as kn
import kit_rua as k
import serra_base as sb
from kit_casas import janela, parede, porta_falsa
from geo import cor

MAD, MAD2, NEVE = "#a9713f", "#7d5230", (0.98, 0.99, 1.0)


def h(x, z):
    return float(sb.altura(x, z)[0])


def chale(c, x, z, yaw, w=7.0, d=6.0, aberto=False, seed=0, y=None):
    """Chalé de toras com telhado íngreme e capa de neve."""
    r = np.random.default_rng(seed)
    y = h(x, z) if y is None else y
    with c.em(x, y, z, ry=yaw):
        pe, alt, e = 2.9, 2.7, 0.24
        c.solido(-w / 2 - 0.7, -1.6, -d / 2 - 0.4, w / 2 + 0.7, 0.16, d / 2 + 2.3, "pedra", (0.72, 0.74, 0.80), "concrete", sem="d", div=3.0)
        c.b.caixa(-w / 2 - 0.5, 0.16, d / 2, w / 2 + 0.5, 0.21, d / 2 + 2.2, "madeira", MAD)
        tom = cor(MAD) * r.uniform(0.85, 1.08)
        px = -0.6
        vaos = [(px, 0.0, 1.1, 2.12)] + [(q, 0.95, 1.2, 1.15) for q in (-w / 2 + 0.8, w / 2 - 2.0)]
        for lado, L, vv in ((0, w, vaos), (180, w, [(-0.6, 0.95, 1.2, 1.15)]), (90, d, [(-0.6, 0.95, 1.2, 1.15)]), (-90, d, [])):
            D = d if lado in (0, 180) else w
            with c.em(0, 0.2, 0, ry=lado):
                with c.em(0, 0, D / 2):
                    parede(c.b, -L / 2, 0, L / 2, pe, vv, "madeira", tom)
                    for q in np.arange(0.24, pe, 0.29):       # toras
                        for a, b in _livre(-L / 2 - 0.2, L / 2 + 0.2, [v for v in vv if v[1] < q < v[1] + v[3]]):
                            c.d.tubo([(a, q, 0.02), (b, q, 0.02)], 0.13, 6, "madeira", tom * (0.92 if int(q / 0.29) % 2 else 1.06))
                    for v in vv:
                        if v[1] > 0.5:
                            janela(c.b, c.d, r, v[0], v[1], v[2], v[3], "#efe6d2", "#2f6a52" if seed % 2 else "#a83a30")
                            c.d.quad((v[0] + 0.07, v[1] + v[3], -0.10), (v[0] + v[2] - 0.07, v[1] + v[3], -0.10), (v[0] + v[2] - 0.07, v[1] + 0.06, -0.10), (v[0] + 0.07, v[1] + 0.06, -0.10), "liso", "#ffb54a", brilho=1.7)
                        elif not aberto:
                            porta_falsa(c.b, c.d, v[0], 0, v[2], v[3], "#efe6d2", "#7a3a2a", bandeira=False)
                    # Colisão por trechos em volta da porta.
                    corte = [(-L / 2, L / 2, 0, pe)] if lado or not aberto else [(-L / 2, px, 0, pe), (px + 1.1, L / 2, 0, pe), (px, px + 1.1, 2.12, pe)]
                    for a, b, y0, y1 in corte:
                        c.colisor(a, y0, -e, b, y1, 0.05, "wood")
        # Telhado: duas águas, laje de neve por cima.
        bz, bx = d / 2 + 1.0, w / 2 + 0.7
        cy, by = pe + 0.2 + alt, pe - 0.1
        for s in (-1, 1):
            with c.em(0, 0, 0, ry=0 if s > 0 else 180):
                P = lambda yy, k_: [(-bz, cy + yy, 0), (bz, cy + yy, 0), (bz, by + yy - k_, bx), (-bz, by + yy - k_, bx)]
                with c.em(0, 0, 0, ry=90):
                    c.b.quad(*P(0.0, 0.0), "madeira", MAD2, div=3.0, dupla=True)
                    c.b.quad(*P(0.34, 0.06), "neve", NEVE, div=2.5)
                    q0, q1 = P(0.0, 0.0), P(0.34, 0.06)
                    c.b.quad(q1[3], q1[2], q0[2], q0[3], "neve", (0.86, 0.92, 1.0))
                    for i, j in ((0, 3), (2, 1)):
                        c.b.quad(q1[i], q1[j], q0[j], q0[i], "neve", (0.88, 0.93, 1.0))
                    c.convexo(q0 + q1, "snow")
                    for q in range(9):                     # pingentes
                        a = -bz + 0.4 + q * (2 * bz - 0.8) / 8
                        with c.em(a, by - 0.02, bx - 0.03, rx=180):
                            c.d.cilindro(0.045, 0, r.uniform(0.18, 0.55), 5, "gelo", (0.85, 0.96, 1.0), r2=0.004, tampa="", brilho=0.7)
        for s in (0, 180):
            with c.em(0, 0.2, 0, ry=s):
                c.b.prisma([(-w / 2, pe), (w / 2, pe), (0, pe + alt - 0.35)], d / 2 - 0.12, d / 2, "madeira", tom * 0.94)
        with c.em(w / 4 + 0.3, 0, -d / 4):
            c.solido(-0.42, 0, -0.42, 0.42, cy + 0.9, 0.42, "pedra", (0.66, 0.68, 0.74), "concrete", sem="d")
            c.b.caixa(-0.5, cy + 0.9, -0.5, 0.5, cy + 1.05, 0.5, "neve", NEVE, b=0.04)
        for s in (-1, 1):
            c.solido(s * (w / 2 + 0.3) - 0.08, 0.2, d / 2 + 1.0 - 0.08, s * (w / 2 + 0.3) + 0.08, pe - 0.35, d / 2 + 1.0 + 0.08, "madeira", MAD2, "wood")
        if aberto:
            c.b.caixa(-w / 2 + 0.2, 0.16, -d / 2 + 0.2, w / 2 - 0.2, 0.2, d / 2, "madeira", MAD, div=2.0)
            c.porta(px + 0.04, 0.2, d / 2 - 0.1, 0, 100)
            with c.em(w / 2 - 0.62, 0.2, 0.6, ry=-90):          # lareira
                c.solido(-0.9, 0, -0.35, 0.9, 1.3, 0.3, "pedra", (0.70, 0.70, 0.74), "concrete")
                c.d.caixa(-0.5, 0.12, 0.28, 0.5, 0.85, 0.32, "liso", "#1c1512")
                c.d.caixa(-0.36, 0.14, 0.33, 0.36, 0.42, 0.36, "liso", "#ff8a2a", brilho=3.4)
            c.solido(-w / 2 + 0.3, 0.2, -d / 2 + 0.4, -w / 2 + 1.5, 0.75, -d / 2 + 2.5, "madeira", "#c4966a", "wood", b=0.02)
            c.b.caixa(-w / 2 + 0.34, 0.75, -d / 2 + 0.44, -w / 2 + 1.46, 0.92, -d / 2 + 2.46, "liso", "#b0392e", b=0.05)
            c.assento(0.6, 0.66, 0.7, -90)
            c.solido(0.35, 0.2, 0.45, 0.85, 0.64, 0.95, "madeira", MAD, "wood", b=0.02)
            c.d.caixa(-1.4, 0.21, -0.6, 1.2, 0.225, 1.4, "liso", "#a83a30")


def _livre(a, b, vv):
    out, x = [], a
    for v in sorted(vv):
        out.append((x, v[0] - 0.04))
        x = v[0] + v[2] + 0.04
    return out + [(x, b)]


def vila(c):
    chale(c, 78.6, 85.3, -130, 9.0, 7.0, True, 0)
    chale(c, 66, 97, -170, 7.0, 6.0, False, 1)
    chale(c, 48, 99, 178, 7.0, 6.0, False, 2)
    chale(c, 31, 90, 120, 7.0, 6.0, False, 3)
    chale(c, 34, 72, 55, 6.4, 6.0, False, 5)
    x, y, z, rumo = sb.ponto_estrada(sb.TOTAL - 5)
    c.zona("neve_fim", x, y + 1.6, z, 14, 4.5, 14)
    # Fogueira com bancos no meio da vila.
    fx, fz = 50, 88
    y = h(fx, fz)
    with c.em(fx, y, fz):
        for i in range(9):
            a = i / 9 * 6.283
            with c.em(math.cos(a) * 0.75, 0.08, math.sin(a) * 0.75):
                c.d.caixa(-0.16, -0.2, -0.14, 0.16, 0.14, 0.14, "pedra", (0.6, 0.6, 0.65), b=0.05)
        for a in (0, 60, 120):
            with c.em(0, 0.18, 0, ry=a, rz=14):
                c.d.tubo([(-0.6, 0, 0), (0.6, 0, 0)], 0.09, 6, "madeira", "#4a3324", tampa=True)
        c.d.disco(0.5, 0.12, 9, "liso", "#ff7a1e", brilho=2.6)
        c.extras["fire"] = [[fx, round(y + 0.25, 2), fz]]
        for a in (20, 140, 250):
            with c.em(math.sin(math.radians(a)) * 2.4, 0, math.cos(math.radians(a)) * 2.4, ry=a):
                c.solido(-0.9, -0.1, -0.22, 0.9, 0.44, 0.22, "madeira", MAD2, "wood", b=0.08)
                c.assento(0, 0.46, 0, 0)
    for x, z in ((44, 84), (72, 90), (41, 95)):
        c.objeto("boneco_neve", x, h(x, z) + 0.03, z, float(c.r.uniform(0, 360)))
    for i in range(3):
        c.objeto("tora", 40.5, h(40.5, 79 + i * 0.7) + 0.05, 79 + i * 0.7, 0)
    k.outdoor(c, "cafe", 70, h(70, 103) - 0.1, 103, 4.4, 2.2, 160, 3.0)
    ps = [k.poste_fio(c, x, z, h(x, z), 7.0, a) for x, z, a in ((24, 80, 30), (40, 104, 0), (58, 105, 0), (76, 101, -30), (92, 88, -60))]
    k.rede(c, ps)
    P = [(38.5, h(38.5, 87) + 4.2, 87), (50, h(50, 95) + 4.6, 95), (61, h(61, 90) + 4.4, 90), (72, h(72, 82) + 4.4, 82)]
    for q in (P[0], P[2]):
        c.solido(q[0] - 0.07, q[1] - 4.6, q[2] - 0.07, q[0] + 0.07, q[1] + 0.1, q[2] + 0.07, "madeira", MAD2, "wood")
    c.solido(P[1][0] - 0.07, P[1][1] - 5, P[1][2] - 0.07, P[1][0] + 0.07, P[1][1] + 0.1, P[1][2] + 0.07, "madeira", MAD2, "wood")
    c.solido(P[3][0] - 0.07, P[3][1] - 5, P[3][2] - 0.07, P[3][0] + 0.07, P[3][1] + 0.1, P[3][2] + 0.07, "madeira", MAD2, "wood")
    for a, b in zip(P, P[1:]):
        k.bandeirinhas(c, a, b, 0.05)
        t = np.linspace(0, 1, 9)[1:-1]
        for u in t:                                        # lâmpadas
            p = np.array(a) + (np.array(b) - np.array(a)) * u
            with c.em(p[0], p[1] - 0.2 * 4 * u * (1 - u) * 4 - 0.12, p[2]):
                c.d.bola(0.07, 6, 4, "liso", "#ffd27a", brilho=4.0)
    c.marca("spawn_player", 44, h(44, 76.5) + 0.06, 76.5, 20)
    for x, z, a in ((58, 90, 120), (57, 101, 0), (27, 102, 90)):
        c.marca("spawn_vehicle", x, max(h(x + i, z + j) for i in (-2, 0, 2) for j in (-2, 0, 2)) + 0.06, z, a)


def mirante(c):
    """Alto da serra: largada da descida e porta da rampa de esqui."""
    x, y, z, rumo = sb.ponto_estrada(5)
    c.marca("spawn_pico", x, y + 0.1, z, rumo)
    x, y, z, rumo = sb.ponto_estrada(22)
    with c.em(x, y, z, ry=rumo):
        for s in (-1, 1):
            c.solido(s * 5.0 - 0.2, -0.6, -0.2, s * 5.0 + 0.2, 5.2, 0.2, "madeira", MAD2, "wood")
        c.solido(-5.6, 5.0, -0.25, 5.6, 5.4, 0.25, "madeira", MAD, "wood")
        c.b.caixa(-5.8, 5.4, -0.4, 5.8, 5.6, 0.4, "neve", NEVE, b=0.06)
        for a in (0, 180):
            with c.em(0, 4.35, 0, ry=a):
                c.d.placa("faixa", 0, 0, 0.05, 9.2, 0.9)
    for i, f in enumerate((0.20, 0.42, 0.62, 0.83)):
        x, y, z, rumo = sb.ponto_estrada(sb.TOTAL * f)
        with c.em(x, y, z, ry=rumo):
            c.zona("neve_%d" % (i + 1), 0, 1.8, 0, 13, 5, 4)
            for s in (-1, 1):                               # balizas da passagem
                c.d.caixa(s * 4.8 - 0.05, 0.3, -0.05, s * 4.8 + 0.05, 3.0, 0.05, "liso", "#e23b3b", b=0.01)
                c.d.placa("pista_azul", s * 4.8, 2.7, 0.07, 0.9, 0.9, dupla=True)
    for s, lado in ((300, -1), (440, 1), (585, -1)):
        x, y, z, rumo = sb.ponto_estrada(s, lado * 6.2)
        k.placa_rua(c, "gelo_fino", x, z, rumo + 180, y=y + 0.4, w=0.85, h=0.85, alt=1.7)
    chale(c, -102.5, -106, 0, 7.0, 6.0, False, 7)
    for i in range(5):
        x = 44 + i * 2.6
        c.objeto("cerca_madeira", x, h(x, 106.5) + 0.04, 106.5, 0)


def salto(c):
    """Rampa de esqui de madeira sobre cavaletes, com pouso em encosta."""
    zs = np.linspace(sb.SZ0, sb.SZ1, 23)
    ys = [float(v) for v in sb.esqui(zs)]
    a, b = sb.SX - 3.6, sb.SX + 3.6
    y0 = ys[0]
    c.solido(a - 1.0, y0 - 3.0, sb.SZ0 - 12, b + 1.0, y0, sb.SZ0, "madeira", MAD, "wood", div=3.0, sem="d")
    c.b.quad((a - 1, y0 + 0.02, sb.SZ0 - 12), (b + 1, y0 + 0.02, sb.SZ0 - 12), (b + 1, y0 + 0.02, sb.SZ0), (a - 1, y0 + 0.02, sb.SZ0), "neve", (0.87, 0.89, 0.91), div=3.0)
    for i in range(len(zs) - 1):
        z0, z1, v0, v1 = zs[i], zs[i + 1], ys[i], ys[i + 1]
        c.b.quad((a, v0, z0), (b, v0, z0), (b, v1, z1), (a, v1, z1), "neve", (0.86, 0.89, 0.92))
        c.b.quad((a, v1 - 0.3, z1), (b, v1 - 0.3, z1), (b, v0 - 0.3, z0), (a, v0 - 0.3, z0), "madeira", MAD2)
        c.convexo([(x, y - q, z) for x in (a, b) for y, z in ((v0, z0), (v1, z1)) for q in (0, 0.3)], "snow")
        for s, x in ((-1, a), (1, b)):
            c.convexo([(x + s * e, y + q, z) for e in (0, 0.18) for y, z in ((v0, z0), (v1, z1)) for q in (-0.3, 0.7)], "wood")
            for x_, ss in ((x + s * 0.18, s), (x, -s)):
                q = [(x_, v0 + 0.7, z0), (x_, v1 + 0.7, z1), (x_, v1 - 0.3, z1), (x_, v0 - 0.3, z0)]
                c.b.quad(*(q[::-1] if ss < 0 else q)[::-1], "madeira", "#c23a2c" if (i // 2) % 2 else "#f2ede0", dupla=True)
            c.d.tubo([(x + s * 0.09, v0 + 0.72, z0), (x + s * 0.09, v1 + 0.72, z1)], 0.07, 5, "neve", NEVE)
        if i % 3 == 2:                                    # cavaletes
            for x in (a + 0.2, b - 0.2):
                t = h(x, z1)
                if v1 - 0.3 - t > 0.4:
                    c.b.tubo([(x, t - 0.6, z1), (x, v1 - 0.25, z1)], 0.14, 6, "madeira", MAD2)
            t = h(sb.SX, z1)
            if v1 - t > 2.5:
                c.d.tubo([(a + 0.2, t, z1), (b - 0.2, v1 - 0.4, z1)], 0.08, 5, "madeira", MAD2)
                c.d.tubo([(b - 0.2, t, z1), (a + 0.2, v1 - 0.4, z1)], 0.08, 5, "madeira", MAD2)
    c.marca("spawn_salto", sb.SX, y0 + 0.12, sb.SZ0 - 6, 180)
    c.zona("salto_voo", sb.SX, 29, 6, 12, 14, 4)
    c.zona("salto_pouso", sb.SX, 9, 62, 24, 20, 76)
    k.placa_rua(c, "pista_preta", b + 2.4, sb.SZ0 - 1, 0, y=h(b + 2.4, sb.SZ0 - 1), w=0.9, h=0.9)
    # Marcas de distância na neve do pouso.
    for d in (20, 30, 40, 50, 60, 70):
        z = sb.SZ1 + d
        for x in np.arange(sb.SX - 7, sb.SX + 7, 2.0):
            c.b.quad(*[(px, h(px, pz) + 0.05, pz) for px, pz in ((x, z), (x + 2, z), (x + 2, z + 0.4), (x, z + 0.4))], "liso", "#d8432f" if d % 20 else "#2f6fb8")


def travessia(c):
    """Trilha a pé: placas de gelo pelo canal e subida ao mirante do lago."""
    c.marca("spawn_trilha", 11.5, h(11.5, 88) + 0.06, 88, 90)
    k.placa_rua(c, "gelo_fino", 9.5, 91.5, -90, y=h(9.5, 91.5), w=0.9, h=0.9)
    P = [(-0.5, 88, 2.4, 0.30), (-8.2, 89.2, 2.1, 0.45), (-16, 86.8, 2.3, 0.35), (-23.8, 89.4, 2.0, 0.70), (-32.0, 88.2, 2.9, 0.55), (-40.6, 86.4, 2.1, 0.90),
         (-48.4, 89.0, 2.2, 0.60), (-56.2, 87.2, 2.0, 1.10), (-64.2, 88.8, 2.4, 0.70), (-72.4, 87.2, 2.1, 1.20), (-80.0, 88.4, 2.4, 0.80)]
    for i, (x, z, r, y) in enumerate(P):
        sb.bloco_gelo(c, x, z, r, y, i, i % 4 != 2)
    for n, i in enumerate((1, 3, 5, 7, 9)):
        x, z, r, y = P[i]
        c.zona("gelo_%d" % (n + 1), x, y + 1.0, z, 3.6, 2.2, 3.6)
    kn.pedregulho(c, -34.0, 0.2, 89.6, 0.9, 1.7, 0.8, 20, tuple(sb.ROCHA), neve=True)
    for i in range(16):                                   # placas soltas, só vista
        x, z = c.r.uniform(-80, -2), c.r.choice([82.6, 93.4]) + c.r.uniform(-0.6, 0.6)
        with c.em(x, -0.30, z, ry=c.r.uniform(0, 90)):
            c.d.caixa(-0.7, 0, -0.5, 0.6, 0.12, 0.6, "gelo", (0.85, 0.96, 1.0), b=0.05, brilho=0.6, sem="d")
    # Pedras em degrau e deque com vista.
    bx, bz = -90.0, 88.0
    y0 = h(bx, bz)
    for x, z, w, t in ((-87.6, 88.2, 1.7, 1.5), (-91.4, 87.0, 1.7, 2.7), (-95.0, 88.8, 1.7, 3.9)):
        with c.em(x, 0, z):
            c.solido(-w, y0 - 2.5, -w * 0.9, w, t, w * 0.9, "pedra", (0.70, 0.74, 0.82), "concrete", b=0.12, sem="d", div=2.0)
            c.b.caixa(-w * 0.98, t, -w * 0.88, w * 0.98, t + 0.07, w * 0.88, "neve", NEVE, b=0.03, sem="d")
            for q in range(3):
                kn.pedregulho(c, c.r.uniform(-1, 1), y0 - 0.3, (1 if q % 2 else -1) * (w + 0.1), 0.9, 1.0, 0.8, q * 70, tuple(sb.ROCHA), neve=True, colide=False)
    c.zona("gelo_6", -95.0, 4.9, 88.8, 3.2, 2.0, 3.0)
    x, z, y = -101.5, 88.0, 5.0
    c.solido(x - 3.4, y - 0.18, z - 3.2, x + 3.4, y, z + 3.2, "madeira", MAD, "wood", div=2.0)
    for sx in (-3.1, 3.1):
        for sz in (-2.9, 2.9):
            c.solido(x + sx - 0.14, h(x + sx, z + sz) - 0.6, z + sz - 0.14, x + sx + 0.14, y - 0.18, z + sz + 0.14, "madeira", MAD2, "wood", sem="ud")
    for a, b in (((-3.3, -3.1), (3.3, -3.1)), ((-3.3, -3.1), (-3.3, 3.1)), ((-3.3, 3.1), (3.3, 3.1))):
        for q in (0.5, 1.0):
            c.d.tubo([(x + a[0], y + q, z + a[1]), (x + b[0], y + q, z + b[1])], 0.05, 5, "madeira", MAD2)
        c.colisor(x + min(a[0], b[0]) - 0.05, y, z + min(a[1], b[1]) - 0.05, x + max(a[0], b[0]) + 0.05, y + 1.05, z + max(a[1], b[1]) + 0.05, "wood")
    c.zona("gelo_fim", x - 0.4, y + 1.0, z, 4.6, 2.2, 5.0)


def teleferico(c):
    """Linha com torres; as cabines andam (cable_car.gd)."""
    A, B = np.array([100.0, h(100, 92) + 7.4, 92.0]), np.array([-92.0, h(-92, -110) + 10.2, -110.0])
    d = B - A
    d[1] = 0
    L = np.linalg.norm(d)
    d /= L
    n = np.array([-d[2], 0, d[0]])
    yaw = math.degrees(math.atan2(-d[0], -d[2]))
    # As duas últimas torres ficam uma de cada lado da estrada: o piso da cabine
    # passa a mais de 5 m do asfalto, com folga para o caminhão.
    T = [A]
    for t, y in ((0.27, 0), (0.52, 0), (0.76, 47.0), (0.843, 57.2), (0.959, 56.8)):
        p = A + (B - A) * t
        T.append(np.array([p[0], max(y, p[1] if y == 0 else y), p[2]]))
    T.append(B)
    for i, p in enumerate(T):
        g = h(p[0], p[2])
        topo = p[1] if i in (0, len(T) - 1) else max(p[1], g + 13)
        p[1] = topo
        with c.em(p[0], 0, p[2], ry=yaw):
            c.b.cilindro(0.42, g - 1.5, topo + 0.2, 10, "metal", "#8a949c", r2=0.26, tampa="")
            c.colisor(-0.4, g - 1.5, -0.4, 0.4, topo, 0.4, "metal")
            c.b.caixa(-2.9, topo + 0.15, -0.16, 2.9, topo + 0.45, 0.16, "metal", "#c23a2c", b=0.03)
            for s in (-1, 1):
                for q in (-0.6, 0.6):
                    with c.em(s * 2.4, topo + 0.12, q, rz=90):
                        c.d.cilindro(0.18, -0.06, 0.06, 10, "metal", "#2a2c34")
    for s in (-1, 1):
        for a, b in zip(T, T[1:]):
            c.b.tubo([tuple(a + n * 2.4 * s), tuple(b + n * 2.4 * s)], 0.035, 4, "liso", "#23262c")
    for p, s in ((A, 1), (B, -1)):                        # estações
        alto = 0.0 if s > 0 else 1.8                        # a de cima fica sobre um deque, na altura do cabo
        g, pe, longe = h(p[0], p[2]) + alto, -0.6 - alto, 7.0 + alto * 2.2
        with c.em(p[0], g, p[2], ry=yaw):
            c.solido(-4.8, -2.2 - alto, -4.0, 4.8, 0.5, 4.0, "concreto", (0.8, 0.82, 0.88), "concrete", sem="d", div=3.0)
            c.convexo([(-1.6, 0.5, 4.0 * s), (1.6, 0.5, 4.0 * s), (-1.6, pe, longe * s), (1.6, pe, longe * s), (-1.6, pe - 0.2, 4.0 * s), (1.6, pe - 0.2, 4.0 * s)], "wood")
            q = [(-1.6, 0.5, 4.0 * s), (1.6, 0.5, 4.0 * s), (1.6, pe, longe * s), (-1.6, pe, longe * s)]
            c.b.quad(*(q if s > 0 else q[::-1]), "madeira", MAD)
            for sx in (-4.4, 4.4):
                for sz in (-3.4, 3.4):
                    c.solido(sx - 0.14, 0.5, sz - 0.14, sx + 0.14, 9.6, sz + 0.14, "madeira", MAD2, "wood")
            c.solido(-5.4, 9.6, -4.6, 5.4, 9.85, 4.6, "madeira", MAD, "wood")
            c.b.caixa(-5.5, 9.85, -4.7, 5.5, 10.2, 4.7, "neve", NEVE, b=0.1)
            with c.em(0, 8.6, 4.62 * s, ry=0 if s > 0 else 180):
                c.d.placa("estacao", 0, 0, 0.0, 6.6, 1.4)
    c.extras["cable"] = {"points": [[round(float(v), 2) for v in p] for p in T], "side": 2.4, "cabins": 6}


def floresta(c):
    r = np.random.default_rng(12)
    usados, n = [], 0
    casas = [(78.6, 85.3), (66, 97), (48, 99), (31, 90), (34, 72), (-102.5, -106), (50, 88), (100, 92), (-92, -110), (47, 79), (60, 88), (27, 102), (44, 78), (8, 90), (70, 103)]
    X, Z = r.uniform(-147, 147, 2600), r.uniform(-127, 127, 2600)
    H, H2, H3 = sb.altura(X, Z), sb.altura(X + 1, Z), sb.altura(X, Z + 1)
    for x, z, y, a, b in zip(X, Z, H, H2, H3):
        if n >= 300:
            break
        if kn.dist_eixo(sb.EIXO, x, z) < 10.5 or abs(x - sb.SX) < 13 or math.hypot((x + 40) / 46, (z - 88) / 26) < 1.2:
            continue
        if math.hypot(a - y, b - y) > 0.75 or any(math.hypot(x - p, z - q) < 11 for p, q in casas) or (x < -84 and abs(z - 88) < 9):
            continue
        if abs((x - 100) * 0.7248 - (z - 92) * 0.6889) < 6.5:   # corredor do teleférico
            continue
        # Bosques: mais denso onde o ruído é alto.
        if sb._ruido(x * 0.5 + 9, z * 0.5) < 0.42 or any(math.hypot(x - p, z - q) < 3.4 for p, q in usados):
            continue
        usados.append((x, z))
        e = float(r.uniform(0.75, 1.3))
        c.planta("pinheiro_alto" if r.random() < 0.45 else "pinheiro", x, y - 0.1, z, e, None, float(r.uniform(0.85, 1.08)))
        c.colisor(x - 0.2, y - 0.5, z - 0.2, x + 0.2, y + 5, z + 0.2, "wood")
        n += 1
    for _ in range(420):                                  # floresta de fundo
        a, q = r.uniform(0, 6.283), r.uniform(1.06, 1.75)
        x, z = math.cos(a) * 165 * q, math.sin(a) * 148 * q
        if abs(x) < 151 and abs(z) < 131:
            continue
        c.planta("pinheiro_alto", x, h(x, z) - 0.2, z, float(r.uniform(0.9, 1.7)), None, float(r.uniform(0.75, 1.0)))
    for _ in range(150):
        x, z = r.uniform(-146, 146), r.uniform(-126, 126)
        if kn.dist_eixo(sb.EIXO, x, z) > 9.5 and abs(x - sb.SX) > 11 and math.hypot((x + 40) / 46, (z - 88) / 26) > 1.15:
            c.planta("moita_neve", x, h(x, z) - 0.05, z, float(r.uniform(0.7, 1.4)))
    q = 0
    while q < 46:
        x, z = r.uniform(-144, 144), r.uniform(-124, 124)
        if kn.dist_eixo(sb.EIXO, x, z) < 11 or abs(x - sb.SX) < 14 or math.hypot((x + 40) / 46, (z - 88) / 26) < 1.25 or any(math.hypot(x - a, z - b) < 10 for a, b in casas):
            continue
        s = r.uniform(0.7, 2.6)
        kn.pedregulho(c, x, h(x, z) + s * 0.15, z, s * r.uniform(1, 1.5), s * r.uniform(0.8, 1.3), s, r.uniform(0, 180), tuple(sb.ROCHA), neve=True)
        q += 1
    # Cascata congelada no barranco ao norte do lago.
    for i in range(5):
        x = -48 + i * 3.4
        kn.pedregulho(c, x, h(x, 50) - 0.6, 50 + (i % 2), 2.4, 4.6 + (i % 3) * 0.8, 2.0, i * 50, tuple(sb.ROCHA), neve=True, sub=2)
    for i in range(16):
        x = -46.5 + i * 0.72
        y = h(x, 53)
        c.b.tubo([(x, y + 4.6 - (i % 3) * 0.4, 51.6), (x + 0.1, y + 3.0, 52.7), (x, y - 0.4, 53.2 + (i % 2) * 0.4)], 0.34 - (i % 4) * 0.05, 7, "gelo", (0.78, 0.94, 1.0), 0.6)


def montar(c):
    vila(c)
    mirante(c)
    salto(c)
    travessia(c)
    teleferico(c)
    floresta(c)
