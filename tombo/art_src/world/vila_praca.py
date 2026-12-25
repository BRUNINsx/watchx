"""Vila Tombo: praça do coreto e o prédio do Instituto, com interior."""
import math

import numpy as np

import kit_casas as kc
import kit_rua as k
from geo import cor

Y = 0.15


def canteiro(c, x0, z0, x1, z1, y=Y, h=0.32):
    e = 0.22
    for a in ((x0, z0, x1, z0 + e), (x0, z1 - e, x1, z1), (x0, z0 + e, x0 + e, z1 - e), (x1 - e, z0 + e, x1, z1 - e)):
        c.b.caixa(a[0], y, a[1], a[2], y + h, a[3], "concreto", 1.1, sem="d", div=3.0)
    k.pista(c, x0 + e, z0 + e, x1 - e, z1 - e, "grama", 1.0, y + h - 0.06, 2.5)
    c.colisor(x0, y - 0.1, z0, x1, y + h, z1, "grass")


def praca(c):
    k.quadra(c, -62, -14, -14, 27.5, calc=3.0, miolo="calcada", camada="calcada")
    # Mosaico de ondas no eixo da escadaria.
    k.pista(c, -42, -13.5, -34, 27.0, "calcadao", 1.0, Y + 0.008, 2.5)
    for x0, z0, x1, z1 in ((-59, -9, -45, -1), (-31, -9, -17, -1), (-59, 15, -45, 23), (-31, 15, -17, 23)):
        canteiro(c, x0, z0, x1, z1)
        for q in range(3):
            c.planta(["ipe", "mangueira", "sibipiruna"][q % 3], x0 + 2.5 + q * 4.5, Y + 0.2, (z0 + z1) / 2 + (-1) ** q * 1.4, c.r.uniform(0.85, 1.1))
        for q in range(5):
            c.planta("arbusto" if q % 2 else "primavera", x0 + 1.2 + q * 2.9, Y + 0.24, z1 - 1.2 if q % 2 else z0 + 1.2, c.r.uniform(0.6, 0.9))
    coreto(c, -52, 7)
    chafariz(c, -24, 7)
    for x, z, yaw in ((-47, 1.5, 0), (-57, 1.5, 0), (-29, 1.5, 0), (-19, 1.5, 0), (-47, 12.8, 180), (-57, 12.8, 180), (-29, 12.8, 180), (-19, 12.8, 180), (-43.4, -6, 90), (-32.6, -6, -90)):
        c.objeto("banco", x, Y, z, yaw)
    for x, z in ((-43.5, 2), (-32.5, 2), (-43.5, 14), (-32.5, 14), (-60, 24.5), (-16, 24.5)):
        c.objeto("poste", x, Y, z, 90 if x < -38 else -90)
    for x, z in ((-43.6, -1.0), (-32.4, 11), (-60.5, 13)):
        c.objeto("lixeira", x, Y, z)
    c.objeto("orelhao", -15.6, Y, 20, 90)
    c.objeto("hidrante", -40, Y, 26.2)
    # Varais de festa do coreto até os postes da praça.
    for x, z in ((-43.5, 2), (-43.5, 14), (-60, 24.5)):
        k.bandeirinhas(c, (-52, 5.2, 7), (x, 5.3, z), 0.06)
    c.marca("spawn_player", -8, Y + 0.05, 21.5, 58)


def coreto(c, x, z):
    """Coreto oitavado com telha de barro."""
    with c.em(x, Y, z):
        R = 3.6
        c.b.cilindro(R, 0, 0.75, 8, "concreto", 1.0)
        c.b.torno([(R + 0.12, 0.66), (R + 0.12, 0.80), (0, 0.80)], 8, "concreto", 1.12, suave=False)
        v = [(math.cos(a) * R, math.sin(a) * R) for a in np.arange(8) * math.pi / 4]
        c.convexo([(p[0], y, p[1]) for p in v for y in (0, 0.8)], "concrete")
        for i in range(3):
            c.solido(-1.1, 0, R * 0.92 + 0.3 * i, 1.1, 0.8 - 0.2 * (i + 1), R * 0.92 + 0.3 * (i + 1), "concreto", 1.06, "concrete", sem="d")
        for i, (px, pz) in enumerate(v):
            px, pz = px * 0.93, pz * 0.93
            with c.em(px, 0.8, pz):
                c.b.torno([(0.13, 0), (0.13, 0.25), (0.075, 0.32), (0.065, 2.5), (0.12, 2.62), (0.12, 2.8)], 8, "liso", "#f6efdf")
                c.colisor(-0.09, 0, -0.09, 0.09, 2.8, 0.09, "metal")
            qx, qz = v[(i + 1) % 8]
            qx, qz = qx * 0.93, qz * 0.93
            if i not in (1,):
                L = math.hypot(qx - px, qz - pz)
                with c.em(px, 0.8, pz, ry=math.degrees(math.atan2(-(qz - pz), qx - px))):
                    kc.grade(c.d, 0.05, L - 0.05, 0, 0, 0.85, 0.16, "#2f7d62")
                    c.colisor(0.05, 0, -0.03, L - 0.05, 0.85, 0.03, "metal")
        c.b.torno([(R + 0.55, 3.55), (R + 0.55, 3.68), (1.7, 4.9), (0.0, 5.7)], 8, "telha", 1.0, suave=False)
        c.b.torno([(0.0, 3.8), (R + 0.55, 3.55)], 8, "madeira", "#c9a06a", suave=False)
        with c.em(0, 5.6, 0):
            c.b.torno([(0.10, 0), (0.18, 0.25), (0.05, 0.5), (0.0, 0.95)], 8, "metal", "#e8b23a")
        c.convexo([(math.cos(a) * (R + 0.5), 3.6, math.sin(a) * (R + 0.5)) for a in np.arange(8) * math.pi / 4] + [(0, 5.7, 0)], "tile")


def chafariz(c, x, z):
    """Chafariz com o Monumento ao Tombo: o alvo de crash-test em pé."""
    with c.em(x, Y, z):
        c.b.torno([(3.2, 0.0), (3.2, 0.42), (3.05, 0.5), (2.8, 0.5), (2.75, 0.42), (2.75, 0.2)], 20, "concreto", 1.08, suave=False)
        c.b.disco(2.78, 0.36, 20, "liso", "#4fa9b8", brilho=1.0)
        for i in range(10):
            a = i * math.pi / 5
            with c.em(math.cos(a) * 2.98, 0, math.sin(a) * 2.98, ry=-math.degrees(a)):
                c.colisor(-0.22, 0, -0.98, 0.22, 0.5, 0.98, "concrete")
        c.colisor(-2.7, 0, -2.7, 2.7, 0.2, 2.7, "tile")
        c.b.cilindro(0.75, 0.2, 1.1, 12, "concreto", 1.0, r2=0.55, b=0.05)
        c.b.cilindro(0.18, 1.1, 1.7, 10, "metal", "#e8b23a")
        c.colisor(-0.55, 0.2, -0.55, 0.55, 1.6, 0.55, "concrete")
        with c.em(0, 2.85, 0, ry=25, rx=90):
            c.b.cilindro(1.25, -0.12, 0.12, 24, "metal", "#1c1e25", b=0.03, tampa="")
            for s, r in ((0.121, 0), (-0.121, 180)):
                with c.em(0, s, 0, rx=r):
                    c.b.disco(1.24, 0, 24, "placas", recorte="alvo")
        with c.em(0, 2.85, 0, ry=25):
            c.colisor(-1.15, -1.15, -0.12, 1.15, 1.15, 0.12, "metal")


# --- Instituto ----------------------------------------------------------------------

BX0, BX1, BZ0, BZ1 = 4.0, 50.0, -24.0, 6.0
HX1, HZ0 = 24.3, -8.3
CLARO, ESCURO = 1.05, "#4a4f59"


def instituto(c):
    k.quadra(c, -14, -72, 68, 27.5, calc=2.5, miolo="grama", tom=1.0)
    b, d = c.b, c.d
    k.pista(c, -11.6, 6, 65.6, 25.2, "calcada", 1.04, Y + 0.006, 3.5)
    k.pista(c, 8, 6, 20, 27.3, "calcadao", 1.0, Y + 0.014, 3.0)
    with c.em(0, Y, 0):
        # Blocos cheios: ala dos laboratórios, fundos e torre do alvo.
        _bloco(c, HX1, BX1, BZ0, BZ1, 0, 9.0, "sew")
        _bloco(c, BX0, HX1, BZ0, HZ0, 0, 9.0, "nw")
        c.solido(34, 9.0, -20, 50, 19, 4, "concreto", CLARO, "concrete", sem="d", div=3.2)
        for x0, x1, z0, z1 in ((33.6, 50.4, -20.4, 4.4),):
            b.caixa(x0, 19, z0, x1, 19.5, z1, "concreto", 1.12, div=5.0)
            c.colisor(x0, 19, z0, x1, 19.5, z1)
        # O alvo da fachada: 8 m, visto da rua inteira.
        with c.em(42, 13.6, 4.0, rx=90):
            b.cilindro(4.3, 0.0, 0.25, 40, "metal", "#1c1e25", tampa="")
            b.disco(4.28, 0.25, 40, "placas", recorte="alvo")
        d.placa("instituto", 34.6, 7.4, 6.36, 14.0, 2.8)
        b.caixa(27.4, 5.9, 6.0, 41.8, 8.9, 6.35, "liso", "#16181d", sem="n")
        hall(c)
        telhado_instituto(c)
    frente(c)


def _bloco(c, x0, x1, z0, z1, y0, h, faces):
    """Volume de concreto com brises e janelas em fita."""
    b, d = c.b, c.d
    c.colisor(x0, y0 - 0.2, z0, x1, y0 + h, z1, "concrete")
    b.quad((x0, y0 + h, z0), (x1, y0 + h, z0), (x1, y0 + h, z1), (x0, y0 + h, z1), "concreto", 0.96, div=4.0)
    for f in faces:
        orig = {"s": (x0, z1, 0, x1 - x0), "n": (x1, z0, 180, x1 - x0), "e": (x1, z1, 90, z1 - z0), "w": (x0, z0, -90, z1 - z0)}[f]
        with c.em(orig[0], y0, orig[1], ry=orig[2]):
            w = orig[3]
            m = max(1, round(w / 4.2))
            vaos = [(w * (i + 0.5) / m - 1.5, y, 3.0, 1.7) for i in range(m) for y in (1.0, 5.2 if f != "s" else 3.4)]
            if f == "s":
                vaos = [v for v in vaos if v[1] < 2]
            kc.parede(b, 0, -0.2, w, h, vaos, "concreto", CLARO, fundo=0.35, c_vao=ESCURO, div=3.2)
            for x, y, ww, hh in vaos:
                kc._vidraca(b, c.r, x, y, ww, hh, -0.32)
                for q in (1, 2):
                    d.caixa(x + ww * q / 3 - 0.03, y, -0.32, x + ww * q / 3 + 0.03, y + hh, -0.24, "metal", "#2b2e37", sem="nud")
                for q in range(4):
                    d.caixa(x + 0.35 + q * 0.77, y - 0.1, -0.05, x + 0.43 + q * 0.77, y + hh + 0.1, 0.42, "metal", "#ffc21a" if (q + int(x)) % 5 == 0 else "#d9d4c6", sem="n")
            d.caixa(0, h - 0.5, 0, w, h - 0.15, 0.05, "concreto", 1.15, sem="n")


def hall(c):
    """Saguão de pé-direito duplo: porta, balcão, cadeiras, escada e mezanino."""
    b, d, e = c.b, c.d, 0.3
    x0, x1, z0, z1, h = BX0, HX1, HZ0, BZ1, 9.0
    porta = (13.6, 0.0, 0.97, 2.12)
    vit = [(5.1, 0.45), (7.9, 0.45), (16.4, 0.45), (19.2, 0.45)]
    vaos = [porta] + [(x, y, 2.44, 2.24) for x, y in vit] + [(x, 4.4, 2.44, 2.24) for x in (5.1, 7.9, 12.9, 16.4, 19.2)]
    loc = [(x - x0, y, w, hh) for x, y, w, hh in vaos]
    with c.em(x0, 0, z1):
        kc.parede(b, 0, -0.2, x1 - x0, h, loc, "concreto", CLARO, fundo=e, c_vao=ESCURO, div=3.0)
    with c.em(x1, 0, z1 - e, ry=180):
        kc.parede(b, 0, 0, x1 - x0, h, [(x1 - x - w, y, w, hh) for x, y, w, hh in vaos], "reboco", "#eef0ea", fundo=0.0, div=3.0)
    # Colisão da frente: um pedaço por trecho cheio.
    def cheio(a, y0, bb, y1):
        c.colisor(a, y0, z1 - e, bb, y1, z1, "concrete")
    cols = sorted([(v[0], v[0] + v[2]) for v in vaos if v[1] < 3])
    p = x0
    for a, bb in cols + [(x1, x1)]:
        if a - p > 0.02:
            cheio(p, -0.2, a, 2.9)
        p = bb
    for x, y in vit:
        cheio(x, -0.2, x + 2.44, y)
        cheio(x, y + 2.24, x + 2.44, 2.9)
    cheio(porta[0], porta[3], porta[0] + porta[2], 2.9)
    cheio(x0, 2.9, x1, 4.4)
    cheio(x0, 6.64, x1, h)
    p = x0
    for x in (5.1, 7.9, 12.9, 16.4, 19.2):
        cheio(p, 4.4, x, 6.64)
        p = x + 2.44
    cheio(p, 4.4, x1, 6.64)
    for x, y in vit:
        c.objeto("vitrine", x + 1.22, y + 0.02, z1 - 0.15)
    for x in (5.1, 7.9, 12.9, 16.4, 19.2):
        c.objeto("vitrine", x + 1.22, 4.42, z1 - 0.15)
    c.porta(porta[0] + 0.01, 0.02, z1 - 0.1, 0, 100)
    # Paredes internas, piso xadrez, forro e parede oeste com janelas.
    b.quad((x0 + e, 0.012, z0), (x1, 0.012, z0), (x1, 0.012, z1 - e), (x0 + e, 0.012, z1 - e), "azulejo", "#d9e2e0", 0.5, div=2.0)
    c.colisor(x0, -0.3, z0, x1, 0.012, z1, "tile")
    b.quad((x0 + e, h - 0.3, z1), (x1, h - 0.3, z1), (x1, h - 0.3, z0), (x0 + e, h - 0.3, z0), "reboco", 0.95, div=3.0)
    b.quad((x0, h, z0), (x1, h, z0), (x1, h, z1), (x0, h, z1), "concreto", 0.96, div=4.0)
    c.colisor(x0, h - 0.3, z0, x1, h, z1, "concrete")
    b.quad((x0, h, z0), (x0, h, z1), (x0, -0.2, z1), (x0, -0.2, z0), "concreto", CLARO, div=3.0)
    b.quad((x0 + e, h, z1), (x0 + e, h, z0), (x0 + e, 0, z0), (x0 + e, 0, z1), "reboco", "#eef0ea", div=2.5)
    c.colisor(x0, -0.2, z0, x0 + e, h, z1, "concrete")
    b.quad((x0, h, z0 + 0.005), (x1, h, z0 + 0.005), (x1, 0, z0 + 0.005), (x0, 0, z0 + 0.005), "reboco", "#eef0ea", div=2.5)
    b.quad((x1 - 0.005, h, z0), (x1 - 0.005, h, z1), (x1 - 0.005, 0, z1), (x1 - 0.005, 0, z0), "reboco", "#ffc21a", div=2.5)
    with c.em(x1 - 0.02, 0, 0, ry=-90):
        d.placa("logo", -0.5, 1.9, 0, 1.6, 2.0)
        for i, n in enumerate(("cartaz_a", "cartaz_b", "cartaz_c")):
            d.placa(n, 2.2 + i * 1.1, 1.6, 0, 0.8, 1.2)
    # Mezanino e escada de 19 degraus.
    my, mz = 3.42, -2.2
    b.caixa(x0 + e, my - 0.25, z0, x1, my, mz, "madeira", "#d9b98c", div=2.5)
    c.colisor(x0 + e, my - 0.25, z0, x1, my, mz, "wood")
    kc.grade(d, x0 + e + 1.55, x1, my, mz - 0.05, 0.95, 0.2, "#2b2e37")
    c.colisor(x0 + e + 1.55, my, mz - 0.1, x1, my + 0.95, mz, "metal")
    n, dz = 19, 0.30
    for i in range(n):
        y1 = my * (i + 1) / n
        z = mz + 0.0 + (n - i) * dz - dz
        c.solido(x0 + e, y1 - 0.18 if i else 0, z, x0 + e + 1.45, y1, z + dz + 0.03, "madeira", "#c99a63", "wood", sem="w")
        if i > 2 and y1 < 1.6:
            c.colisor(x0 + e, 0, z, x0 + e + 1.45, y1 - 0.1, z + dz, "wood")
    d.tubo([(x0 + e + 1.45, 0.95, mz + n * dz), (x0 + e + 1.45, my + 0.95, mz)], 0.03, 6, "metal", "#ffc21a")
    for t in (0.0, 0.25, 0.5, 0.75, 1.0):
        d.caixa(x0 + e + 1.43, my * t, mz + n * dz * (1 - t) - 0.02, x0 + e + 1.47, my * t + 0.95, mz + n * dz * (1 - t) + 0.02, "metal", "#ffc21a", sem="ud")
    # Balcão, bancada de monitores e luminárias.
    c.solido(16.5, 0.01, -1.2, 21.5, 1.08, -0.5, "madeira", "#8a5a3a", "wood", b=0.03)
    b.caixa(16.4, 1.08, -1.3, 21.6, 1.14, -0.4, "liso", "#f2ede0", b=0.01, brilho=0.4)
    d.placa("faixa", 19, 0.55, -0.49, 4.8, 0.45)
    for x in (17.4, 19.6):
        d.caixa(x, 1.14, -1.05, x + 0.6, 1.58, -0.98, "liso", "#1c1e25", b=0.01)
        with c.em(x + 0.3, 1.36, -1.052, ry=180):
            d.placa("tv", 0, 0, 0, 0.54, 0.38, brilho=0.5)
    for x in (8, 12, 16, 20):
        d.caixa(x - 0.6, h - 0.5, 1.4, x + 0.6, h - 0.42, 1.6, "liso", "#fff6dc", brilho=0.7)
        d.caixa(x - 0.01, h - 0.42, 1.49, x + 0.01, h - 0.3, 1.51, "metal", "#2b2e37", sem="ud")
    for i in range(3):
        c.objeto("cadeira", 9.2 + i * 0.75, 0.02, 0.2, 180)
        c.objeto("cadeira", 9.4 + i * 1.6, my + 0.01, -6.2, 180)
    c.objeto("vaso", 23.4, 0.02, 4.8)
    c.objeto("vaso", 5.0, my + 0.01, -7.4)
    c.objeto("mesa", 18.5, my + 0.01, -5.4)
    c.objeto("caixa_papelao", 22.6, my + 0.01, -7.2, 14)
    c.objeto("caixa_papelao", 22.8, 0.02, -3.2, 30)


def telhado_instituto(c):
    for a in ((BX0, BZ0, BX1, BZ0 + 0.3), (BX0, BZ1 - 0.3, 34, BZ1), (BX0, BZ0 + 0.3, BX0 + 0.3, BZ1 - 0.3), (BX1 - 0.3, BZ0 + 0.3, BX1, BZ1 - 0.3)):
        k.mureta(c, *a, 9.0, 0.7, cc="#d9d4c6")
    k.painel_solar(c, 8, 9.0, -18, 5)
    k.painel_solar(c, 8, 9.0, -14.6, 5)
    k.casinha(c, 25, -20, 29.5, -15.5, 9.0, 2.7, "#ffc21a")
    for x in (16, 18.2, 20.4):
        k.ar_condicionado(c, x, 9.0, -9.5)
    k.antena(c, 46, 19.5, -16, 0, True)
    k.antena(c, 38, 19.5, -8, 40)
    with c.em(36, 19.5, -12):
        c.b.cilindro(0.08, 0, 7, 6, "metal", "#d14430")
        for y in (1.5, 3.5, 5.5):
            c.d.cilindro(0.085, y, y + 0.8, 6, "liso", "#f4efe2")
    with c.em(BX0 - 0.02, 0, -18, ry=-90):
        c.escada_mao(0, 0, 0, 9.0)


def frente(c):
    # Totem, mastros, canteiros e vagas.
    with c.em(26, Y, 21.5):
        c.solido(-4.2, 0, -0.35, 4.2, 1.85, 0.35, "concreto", 1.08, "concrete", b=0.05)
        c.d.placa("instituto", 0, 1.0, 0.36, 7.6, 1.52)
    for i, cc in enumerate(("#2f9e62", "#ffc21a", "#e23b3b")):
        x = 1.0 - i * 2.2
        with c.em(x, Y, 12):
            c.b.cilindro(0.06, 0, 8.5, 7, "metal", "#d5dadd", r2=0.04)
            c.colisor(-0.06, 0, -0.06, 0.06, 8.5, 0.06, "metal")
            n = 6
            for q in range(n):
                f = lambda t: 0.16 * math.sin(t * 6.0 + i) * t
                a, bb = q / n, (q + 1) / n
                c.d.quad((0.05 + a * 1.9, 8.3 - a * 0.1, f(a)), (0.05 + bb * 1.9, 8.3 - bb * 0.1, f(bb)), (0.05 + bb * 1.9, 7.1 - bb * 0.1, f(bb)), (0.05 + a * 1.9, 7.1 - a * 0.1, f(a)), "liso", cc, dupla=True)
    for x0, x1 in ((-9, 5), (31, 47)):
        canteiro(c, x0, 14, x1, 19)
        for q in range(3):
            c.planta("coqueiro" if x0 > 0 else "ipe", x0 + 2.5 + q * (x1 - x0 - 5) / 2, Y + 0.2, 16.5, c.r.uniform(0.9, 1.1))
        for q in range(6):
            c.planta("arbusto", x0 + 1.2 + q * (x1 - x0 - 2.4) / 5, Y + 0.24, 18.0, c.r.uniform(0.55, 0.8))
    for x in (7, 21):
        c.objeto("vaso", x, Y + 0.02, 8.0)
    for x in (4, 24, 52):
        c.objeto("poste", x, Y, 25.6, 180)
    for i in range(4):
        x = 52.5 + i * 3.4
        k.pintura(c, x, 9, x + 0.12, 15, y=Y + 0.02)
    k.placa_rua(c, "atencao", 66, 24.5, 0)
    c.marca("spawn_vehicle", 27, 0.1, 29.6, 90)


def montar(c):
    praca(c)
    instituto(c)
