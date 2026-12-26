"""Arena: aro de fogo, loop, globo, piscina de espuma, torre de parkour,
pista de destruição e brinquedos do Instituto."""
import math

import numpy as np

import kit_rua as k
from arena_base import A, B, TERRA, _anel, contorno

AMARELO, TINTA = "#ffc21a", "#20232c"


def _rampa(c, x0, x1, z, larg, h, fim=None, n=14, exp=1.5, cc="#d8b584"):
    """Rampa que sobe de x0 para x1 (curva: começa rente ao chão), com patamar."""
    pts = [(x0 + (x1 - x0) * i / n, h * (i / n) ** exp) for i in range(n + 1)]
    if fim is not None:
        pts.append((fim, h))
    a, b = z - larg / 2, z + larg / 2
    d = 1 if x1 > x0 else -1
    for (xa, ya), (xb, yb) in zip(pts, pts[1:]):
        q = [(xa, ya, a), (xb, yb, a), (xb, yb, b), (xa, ya, b)]
        t = c.r.uniform(0.9, 1.0)
        c.b.quad(*(q if d > 0 else [q[1], q[0], q[3], q[2]]), "madeira", (0.88 * t, 0.72 * t, 0.54 * t), gira=True)
        c.convexo([(xa, ya, a), (xa, ya, b), (xb, yb, a), (xb, yb, b), (xa, -0.6, a), (xa, -0.6, b), (xb, -0.6, a), (xb, -0.6, b)], "wood")
        for s, zz in ((-1, a), (1, b)):
            p = [(xa, ya, zz), (xb, yb, zz), (xb, 0, zz), (xa, 0, zz)]
            c.b.quad(*(p if s * d > 0 else [p[1], p[0], p[3], p[2]]), "ondulado", "#c23a2c" if s > 0 else "#3a6fb0")
    xe, ye = pts[-1]
    q = [(xe, ye, b), (xe, ye, a), (xe, 0, a), (xe, 0, b)]
    c.b.quad(*(q if d > 0 else [q[1], q[0], q[3], q[2]]), "ondulado", "#9aa2c4")
    for zz in (a - 0.02, b + 0.02):                      # filete de luz na borda
        c.d.tubo([(x, y + 0.02, zz) for x, y in pts], 0.05, 4, "liso", AMARELO, brilho=1.8)
    return pts


def aro(c):
    """Rampa central, aro em chamas e a fila de carros por baixo."""
    c.marca("spawn_arena_salto", -A + 5.0, 0.1, 0, -90)
    _rampa(c, -27, -15, 0, 6.4, 3.4)
    for x in (-34, -40, -46, -52):
        with c.em(x, 0.02, 0, rx=-90):
            with c.em(0, 0, 0, rz=-90):
                c.d.placa("seta", 0, 0, 0, 2.6, 2.6)
    ax, ay, R = -4.0, 5.6, 3.9
    a = np.linspace(0, 2 * math.pi, 25)
    c.b.tubo([(ax, ay + math.cos(t) * R, math.sin(t) * R) for t in a], 0.22, 8, "metal", "#d14430")
    c.d.tubo([(ax, ay + math.cos(t) * (R - 0.1), math.sin(t) * (R - 0.1)) for t in a], 0.17, 6, "liso", "#ff8a1e", brilho=3.2)
    for i in range(12):
        t = (i + 0.5) / 12 * 2 * math.pi
        with c.em(ax, ay + math.cos(t) * R, math.sin(t) * R, rx=math.degrees(t)):
            c.colisor(-0.2, -0.2, -1.05, 0.2, 0.2, 1.05, "metal")
    for s in (-1, 1):
        c.solido(ax - 0.25, 0, s * (R + 0.5) - 0.25, ax + 0.25, ay, s * (R + 0.5) + 0.25, "metal", "#5a6168", "metal", b=0.04, sem="d")
        c.b.caixa(ax - 0.15, ay - 0.2, min(s * R, s * (R + 0.5)), ax + 0.15, ay + 0.2, max(s * R, s * (R + 0.5)), "metal", "#5a6168")
    c.extras["fire"] = [[ax, round(float(ay + math.cos(t) * R), 2), round(float(math.sin(t) * R), 2)] for t in np.linspace(0, 2 * math.pi, 11)[:-1]]
    c.zona("aro_1", ax, ay, 0, 2.4, 2 * R - 0.6, 2 * R - 0.6)
    for i in range(4):                                   # fila de carros debaixo do salto
        c.objeto("carcaca" if i % 2 else "carcaca_b", -12.4 + i * 2.5 + (2.2 if i > 2 else 0), 0.02, 0, 0, ("alvo_fila",))
    # Aterrissagem em descida, comprida e larga.
    _rampa(c, 37, 4.6, 0, 11.0, 2.4, exp=1.15)
    # Nariz inclinado: quem chega curto raspa e sobe, em vez de bater numa parede.
    bico = [(0.6, 1.0), (4.6, 2.4)]
    for za, zb in ((-5.5, 0), (0, 5.5)):
        c.b.quad((0.6, 1.0, zb), (4.6, 2.4, zb), (4.6, 2.4, za), (0.6, 1.0, za), "madeira", (0.84, 0.68, 0.50), gira=True, dupla=True)
    c.convexo([(x, y, z) for x, t in bico for y in (t, 0) for z in (-5.5, 5.5)], "wood")
    c.b.quad((0.6, 1.0, -5.5), (0.6, 1.0, 5.5), (0.6, 0, 5.5), (0.6, 0, -5.5), "ondulado", "#9aa2c4", dupla=True)
    for z in (-5.5, 5.5):
        c.b.quad((0.6, 1.0, z), (4.6, 2.4, z), (4.6, 0, z), (0.6, 0, z), "ondulado", "#c23a2c" if z > 0 else "#3a6fb0", dupla=True)
    c.d.caixa(0.55, 0.92, -5.5, 0.62, 1.04, 5.5, "liso", AMARELO, brilho=1.8)
    c.zona("arena_pouso", 32, 1.8, 0, 44, 5.0, 16)
    for s in (-1, 1):
        for i in range(3):
            c.objeto("cone", 42 + i * 4, 0.02, s * 6.2)


def loop(c, x=4.0, z=-27.0, larg=5.0):
    """Loop de verdade: entra por um lado, sai pelo outro (fita em leve espiral)."""
    n, desl, RB, RT = 64, larg + 0.6, 26.0, 3.9
    # Gota: curva aberta embaixo (a suspensão não bate no fim) e fechada no topo.
    G = np.linspace(0, 2 * math.pi, 721)
    raio = RT + (RB - RT) * np.exp(-((np.minimum(G, 2 * math.pi - G) / 0.45) ** 2))
    dG = G[1] - G[0]
    X = np.concatenate([[0], np.cumsum((raio[1:] * np.cos(G[1:]) + raio[:-1] * np.cos(G[:-1])) / 2 * dG)])
    Y = np.concatenate([[0], np.cumsum((raio[1:] * np.sin(G[1:]) + raio[:-1] * np.sin(G[:-1])) / 2 * dG)])
    S = np.concatenate([[0], np.cumsum((raio[1:] + raio[:-1]) / 2 * dG)])
    xf, alto_loop = x + X[-1], float(Y.max())
    print("loop: altura %.1f, comprimento %.1f, saída x %.1f" % (alto_loop, S[-1], xf))
    ang = lambda i: float(np.interp(i / n * S[-1], S, G))

    def f(t):
        u = float(np.interp(t, G, S)) / S[-1]
        u = min(max((u - 0.12) / 0.76, 0), 1)             # entra e sai reto
        return (x + float(np.interp(t, G, X)), float(np.interp(t, G, Y)), z + desl * (0.5 - u * u * (3 - 2 * u)))
    T, P = [], []
    for i in range(n + 1):
        t = ang(i)
        px, py, pz = f(t)
        P.append(((px, py + 0.008, pz - larg / 2), (px, py + 0.008, pz + larg / 2), np.array([-math.sin(t), math.cos(t), 0])))
    for i in range(n):
        a0, b0, n0 = P[i]
        a1, b1, n1 = P[i + 1]
        cc = "#e23b3b" if (i // 2) % 2 else "#f2ede0"
        c.b.quad(a0, a1, b1, b0, "metal", cc)
        o = lambda p, m: tuple(np.array(p) - m * 0.22)
        c.b.quad(o(b0, n0), o(b1, n1), o(a1, n1), o(a0, n0), "metal", "#5a6168")
        for p0, p1 in ((a0, a1), (b0, b1)):
            c.d.tubo([p0, p1], 0.09, 5, "liso", AMARELO, brilho=1.7)
        T += [a0, a1, b1, a0, b1, b0]
        c.convexo([a0, a1, b0, b1, o(a0, n0), o(a1, n1), o(b0, n0), o(b1, n1)], "metal")
        # Guia lateral: segura a roda na fita sem fechar a vista.
        for (p0, p1), s in (((a0, a1), -1), ((b0, b1), 1)):
            e = np.array([0, 0, s * 0.12])
            alto = lambda p, m, d: tuple(np.array(p) + m * 0.55 + d)
            q = [p0, p1, alto(p1, n1, 0), alto(p0, n0, 0)]
            c.d.quad(*(q if s > 0 else q[::-1]), "metal", AMARELO, dupla=True)
            c.convexo([p0, p1, alto(p0, n0, 0), alto(p1, n1, 0), tuple(np.array(p0) + e), tuple(np.array(p1) + e), alto(p0, n0, e), alto(p1, n1, e)], "metal")
    meio = [(np.array(q[0]) + np.array(q[1])) / 2 for q in P]
    for i in range(1, n - 1, 2):                         # setas acesas da fita turbo
        (u0, u1), (n0, n1) = (meio[i], meio[i + 1]), (P[i][2] * 0.03, P[i + 1][2] * 0.03)
        for s in (-1, 1):
            e0, e1 = np.array([0, 0, s * 1.1]), np.array([0, 0, 0])
            d = (u1 - u0) * 0.45
            q = [u0 + e0 + n0, u1 + e1 + n1 - d, u1 + e1 + n1, u0 + e0 + d + n0]
            c.d.quad(*[tuple(k_) for k_ in q], "liso", "#59d0ff", brilho=2.4, dupla=True)
    c.extras["turbo"] = {"centers": [[round(float(v), 3) for v in q] for q in meio], "ups": [[round(float(v), 3) for v in q[2]] for q in P],
                         "at": [round((x + xf) / 2, 2), alto_loop / 2, z], "size": [30, alto_loop + 3, 2 * larg + 2]}
    for t in (math.pi * 0.5, math.pi, math.pi * 1.5):    # estrutura
        px, py, pz = f(t)
        for s in (-1, 1):
            zz = z + s * (desl * 0.5 + larg / 2 + 0.35) if t == math.pi else pz + s * (larg / 2 + 0.35)
            fx = px + math.sin(t) * 0.6
            c.b.tubo([(fx + math.sin(t) * 2.4, 0, zz), (fx, py + (0.4 if t == math.pi else 0), zz)], 0.12, 5, "metal", "#5a6168")
    for a0 in (x - 0.6, xf + 0.3):
        k.pintura(c, a0, z + (desl if a0 < x else -desl) * 0.5 - larg / 2, a0 + 0.3, z + (desl if a0 < x else -desl) * 0.5 + larg / 2, "#ffc21a", 0.02)
    for q in range(4):
        with c.em(x - 16 - q * 6, 0.02, z + desl * 0.5, rx=-90):
            with c.em(0, 0, 0, rz=-90):
                c.d.placa("seta", 0, 0, 0, 2.2, 2.2)
    c.marca("spawn_loop", x - 72, 0.1, z + desl * 0.5, -90)
    c.zona("loop_topo", (x + xf) / 2, alto_loop - 1.4, z, 4.0, 2.6, larg + 1)
    c.zona("loop_fim", xf + 9, 1.6, z - desl * 0.5, 3.0, 3.2, 7)


def globo(c, x=56.0, z=-15.0, R=6.0):
    """Globo da Queda: gaiola escalável por fora, com trampolim no fundo."""
    with c.em(x, 0, z):
        cy = R + 0.4
        for j in range(1, 9):
            la = -math.pi / 2 + math.pi * j / 9
            r, y = math.cos(la) * R, cy + math.sin(la) * R
            vao = -1.2 < y - 1.5 < 1.7
            a = np.linspace(0.32 if vao else 0, 2 * math.pi - (0.32 if vao else 0), 29)
            c.b.tubo([(math.cos(t) * r, y, math.sin(t) * r) for t in a], 0.07, 5, "metal", "#c9ced2")
        for i in range(16):
            t = i / 16 * 2 * math.pi
            la = np.linspace(-1.45 if i else -0.35, 1.45, 15)
            c.b.tubo([(math.cos(t) * math.cos(b) * R, cy + math.sin(b) * R, math.sin(t) * math.cos(b) * R) for b in la], 0.07, 5, "metal", "#c9ced2" if i % 4 else "#e23b3b")
        for i in range(16):                              # colisão: 16 gomos por 7 faixas, com porta a leste
            for j in range(7):
                if i in (0, 15) and j in (0, 1, 2):
                    continue
                pts = []
                for rr in (R - 0.06, R + 0.06):
                    for u in (0, 1):
                        for v in (0, 1):
                            t, b = (i + u) / 16 * 2 * math.pi, -1.30 + (j + v) * 2.75 / 7
                            pts.append((math.cos(t) * math.cos(b) * rr, cy + math.sin(b) * rr, math.sin(t) * math.cos(b) * rr))
                c.convexo(pts, "metal")
        c.solido(-2.6, 0, -2.6, 2.6, 0.4, 2.6, "metal", "#5a6168", "metal", b=0.05, sem="d")
        for s in (-1, 1):
            for q in (-1, 1):
                c.b.tubo([(s * 4.6, 0, q * 4.6), (s * 3.6, 2.4, q * 3.6)], 0.14, 6, "metal", "#5a6168")
        c.convexo([(1.6, 0.4, -1.2), (1.6, 0.4, 1.2), (1.6, 0.0, -1.2), (1.6, 0.0, 1.2), (7.4, 0, -1.2), (7.4, 0, 1.2)], "metal")
        c.b.quad((1.6, 0.41, -1.2), (7.4, 0.01, -1.2), (7.4, 0.01, 1.2), (1.6, 0.41, 1.2), "ondulado", "#8d969c")
        c.objeto("trampolim", 0, 0.42, 0)
        for a in (90, -90):
            with c.em(0, 2 * R + 1.5, 0, ry=a):
                c.d.placa("globo", 0, 0, 0.05, 6.4, 1.2, brilho=1.7)
        c.solido(-0.05, 2 * R + 0.8, -3.3, 0.05, 2 * R + 2.2, 3.3, "metal", "#22252f", "metal")


def piscina(c, x=52.0, z=26.0):
    """Piscina de espuma com torre de salto de três alturas."""
    L = 5.2
    with c.em(x, 0, z):
        for a in ((-L, -L, L, -L + 0.4), (-L, L - 0.4, L, L), (-L, -L + 0.4, -L + 0.4, L - 0.4), (L - 0.4, -L + 0.4, L, L - 0.4)):
            c.solido(a[0], 0, a[1], a[2], 1.15, a[3], "liso", "#e23b3b" if a[2] - a[0] > 2 else "#f2ede0", "wood", b=0.08, sem="d")
        k.pista(c, -L, -L, L, L, "liso", "#2a5f8f", 0.03)
        for i in range(6):
            for j in range(6):
                c.objeto("bloco_espuma", -3.35 + i * 1.34, 0.05, -3.35 + j * 1.34)
        for i in range(4):
            for j in range(4):
                c.objeto("bloco_espuma", -2.01 + i * 1.34, 0.96, -2.01 + j * 1.34)
        with c.em(-L - 2.6, 0, 0):                       # torre
            for sx in (-1.4, 1.4):
                for sz in (-1.6, 1.6):
                    c.solido(sx - 0.12, 0, sz - 0.12, sx + 0.12, 9.2, sz + 0.12, "metal", "#5a6168", "metal", sem="ud")
            for y, l in ((3.2, 2.6), (6.0, 3.2), (9.0, 3.8)):
                c.solido(-1.5, y, -1.7, l, y + 0.14, 1.7, "madeira", "#d8b584", "wood", b=0.02)
                c.d.caixa(l - 0.02, y - 0.02, -1.7, l + 0.03, y + 0.16, 1.7, "liso", AMARELO, brilho=1.7)
            with c.em(-1.52, 0, 0, ry=-90):
                c.escada_mao(0, 0, 0, 9.14)
        with c.em(L + 0.02, 0, 0, ry=90):
            pass


def parkour(c):
    """Percurso suspenso no lado norte, do chão até a passarela dos refletores."""
    z = 33.0
    c.marca("spawn_parkour", -52, 0.06, z, -90)
    rosa, azul, verde = "#e0508a", "#3a86c8", "#2f9e62"

    def bloco(x, zz, w, d, h, cc, y0=0.0):
        c.solido(x - w / 2, y0, zz - d / 2, x + w / 2, h, zz + d / 2, "liso", cc, "wood", b=0.06, sem="d" if y0 == 0 else "")
        c.d.caixa(x - w / 2 - 0.01, h - 0.16, zz - d / 2 - 0.01, x + w / 2 + 0.01, h - 0.08, zz + d / 2 + 0.01, "liso", "#fff2c0", brilho=1.8, sem="ud")
    bloco(-46, z, 3, 3, 1.0, rosa)
    bloco(-41, z, 3, 3, 2.2, azul)
    bloco(-35, z, 4, 3, 3.2, verde)
    c.zona("park_1", -35, 4.2, z, 4, 2, 3)
    c.solido(-33.0, 3.02, z - 0.16, -27.0, 3.2, z + 0.16, "metal", AMARELO, "metal")       # trave de equilíbrio
    bloco(-25, z, 4, 3, 3.2, rosa)
    for i in range(3):                                     # postes de salto
        bloco(-19.6 + i * 3.4, z + (1.0 if i % 2 else -1.0), 1.3, 1.3, 3.4 + i * 0.35, [azul, verde, rosa][i])
    c.zona("park_2", -12.8, 5.1, z - 1.0, 1.6, 2, 1.6)
    c.solido(-9.4, 0, z + 1.3, -1.4, 7.4, z + 1.6, "liso", azul, "wood", b=0.04, sem="d")  # parede para correr
    c.d.caixa(-9.4, 6.0, z + 1.26, -1.4, 6.2, z + 1.3, "liso", "#fff2c0", brilho=1.8)
    bloco(-6.8, z - 0.6, 4.0, 2.0, 4.1, rosa)              # apoio para quem não corre na parede
    bloco(1.6, z, 4.4, 3, 4.2, verde)
    c.zona("park_3", 1.6, 5.2, z, 4.4, 2, 3)
    bloco(7.6, z, 3, 3, 5.6, rosa)
    bloco(13.6, z, 3, 3, 6.6, azul)
    c.zona("park_4", 13.6, 7.6, z, 3, 2, 3)
    c.solido(15.2, 6.42, z - 0.4, 21.0, 6.6, z + 0.4, "madeira", "#d8b584", "wood")
    bloco(27, z, 12, 5, 6.6, verde)                        # chegada comprida: quem vem a 9 m/s ainda freia
    c.zona("park_fim", 25, 7.6, z, 4, 2, 4)
    c.objeto("canhao", 31.6, 6.62, z, -90)
    for x in (-30, -16, -5, 7.6):                          # queda macia
        c.objeto("bloco_espuma", x, 0.02, z + 3.2, 10)
        c.objeto("bloco_espuma", x + 1.1, 0.02, z + 3.3, -8)


def destruicao(c):
    """Lado sul: carros parados, barris e pilhas. O sinal do 'quebra tudo'."""
    c.marca("spawn_arena", -66, 0.1, 17.5, -90)
    for x, z, y in ((-34, 13.5, 20), (-24, 21.5, -70), (-10, 13, 100), (4, 22, 10), (20, 14, -30), (30, 21, 80), (-44, 23.0, 150), (12, 16.8, 45)):
        c.marca("spawn_transito", x, 0.1, z, y)
    for x, z in ((-37.5, 17), (-28, 14.5), (-16, 17.5), (-4, 18.5), (8, 12.8), (24.5, 18.5), (36, 14.5)):
        c.objeto("barril_explosivo", x, 0.02, z, 0, ("alvo_arena",))
        c.objeto("barril", x + 0.8, 0.02, z + 0.5, 0, ("alvo_arena",))
    for x, z in ((-20, 25), (16, 25.5)):                   # paredes de caixotes
        for i in range(4):
            for j in range(3):
                c.objeto("caixote", x + i * 0.92, 0.02 + j * 0.84, z, 0, ("alvo_arena",))
    for i in range(5):
        c.objeto("pino_boliche", 42 + abs(i - 2) * -0.9, 0.02, 12 + i * 1.7, 0, ("alvo_arena",))


def entorno(c):
    c.marca("spawn_player", -63, 0.06, 27.0, -62)
    for x in (-24, -17, 6):
        c.marca("spawn_vehicle", x, 0.1, -40.5, -90)
    for x, z, y in ((66, 10, 90), (68, -27, 90)):
        c.objeto("ventilador", x, 0.02, z, y)
    c.objeto("martelo", -58, 0.02, -8)
    c.objeto("pendulo", 24, 0.02, -40.5, 90)
    c.objeto("bola_gigante", -64, 0.02, -34)
    c.objeto("bola_gigante", -40, 0.02, -40)
    # Pilhas de sucata nos cantos, só cenário firme.
    from sertao_ferro import pilha
    for i, (x, z, y, n) in enumerate(((-70, 34, 40, 4), (-66, 38, 38, 3), (70, 34, -40, 4), (66, 38, -42, 2), (-70, -35, -40, 3), (69, -36, 42, 4), (65, -39.5, 40, 3))):
        pilha(c, x, z, y, n, i)
    P, M, s = contorno(-1.0)
    for i in range(0, len(P) - 1):                          # pneus pintados no pé da mureta
        if abs(P[i][1]) > 9 and i % 2 == 0:
            for q in range(3):
                x, z = P[i] + (P[i + 1] - P[i]) * q / 3
                _pneu(c, x, z, (i + q) % 2)
    for sx in (-1, 1):                                      # canhões de papel picado
        for sz in (-1, 1):
            with c.em(sx * 62, 0, sz * 42, rz=-sx * 25):
                c.b.cilindro(0.35, 0, 1.8, 10, "metal", AMARELO, r2=0.45, tampa="d")


def _pneu(c, x, z, claro):
    for y in (0.13, 0.38):
        with c.em(x, y, z):
            c.d.rosca(0.30, 0.13, 10, 5, "liso", "#e9e4d6" if claro else "#2a2c34")
    c.colisor(x - 0.38, 0, z - 0.38, x + 0.38, 0.5, z + 0.38, "metal")


def montar(c):
    aro(c)
    loop(c)
    globo(c)
    piscina(c)
    parkour(c)
    destruicao(c)
    entorno(c)
