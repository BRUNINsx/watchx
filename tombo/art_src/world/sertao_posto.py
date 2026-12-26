"""Sertão: Posto do Tombo (bombas explosivas, loja aberta) e o Bar Seco."""
import math

import numpy as np

import kit_rua as k

CREME, VERM, TEAL = "#f3e6c8", "#c8321f", "#2c7f78"
Y = 0.12


def _parede_vaos(c, x0, x1, z, h, vaos, cc, e=0.2):
    """Parede em X com vãos [(a, b, y0, y1)], colisor por pano."""
    x = x0
    for a, b, y0, y1 in sorted(vaos) + [(x1, x1, 0, 0)]:
        if a > x:
            c.solido(x, Y, z - e / 2, a, Y + h, z + e / 2, "reboco", cc, "concrete", sem="d", div=1.5)
        if b > a:
            if y0 > 0:
                c.solido(a, Y, z - e / 2, b, Y + y0, z + e / 2, "reboco", cc, "concrete", sem="d")
            c.solido(a, Y + y1, z - e / 2, b, Y + h, z + e / 2, "reboco", cc, "concrete")
        x = b


def posto(c):
    k.quadra(c, -86, 9.5, -34, 47, calc=0.6, h=Y, miolo="concreto", tom=(0.98, 0.93, 0.86), camada="concreto")
    for x0, x1 in ((-84, -70), (-50, -36)):             # rampas de acesso
        c.b.quad((x0, Y, 9.6), (x1, Y, 9.6), (x1, 0.03, 7.0), (x0, 0.03, 7.0), "concreto", (0.95, 0.9, 0.84))
        c.convexo([(x0, Y, 9.6), (x1, Y, 9.6), (x0, 0.02, 7.0), (x1, 0.02, 7.0), (x0, -1, 9.6), (x1, -1, 9.6), (x0, -1, 7.0), (x1, -1, 7.0)], "concrete")
    r = np.random.default_rng(4)
    from sertao_base import trinca
    for _ in range(16):
        trinca(c, r.uniform(-84, -36), r.uniform(11, 30), Y + 0.006, r, 1.3)
    for _ in range(9):                                  # óleo
        x, z, w = r.uniform(-76, -44), r.uniform(13, 27), r.uniform(0.4, 1.1)
        with c.em(x, Y + 0.004, z):
            c.d.disco(w, 0, 11, "liso", (0.24, 0.22, 0.20), brilho=0.55)
    # Cobertura: quatro pilares, testeira vermelha e luminárias.
    X0, X1, Z0, Z1, H = -74.0, -46.0, 13.0, 27.0, 5.4
    for x in (X0 + 4, X1 - 4):
        for z in (Z0 + 1.2, Z1 - 1.2):
            c.solido(x - 0.22, Y, z - 0.22, x + 0.22, H, z + 0.22, "metal", "#e8e4d8", "metal", b=0.04, sem="ud")
            c.d.caixa(x - 0.24, Y, z - 0.24, x + 0.24, Y + 1.0, z + 0.24, "metal", VERM, sem="ud")
    c.solido(X0, H, Z0, X1, H + 0.9, Z1, "metal", "#efe9da", "metal", sem="ud")
    c.b.quad((X0, H + 0.6, Z0), (X1, H + 0.6, Z0), (X1, H + 0.6, Z1), (X0, H + 0.6, Z1), "ondulado", "#d8dfe0", div=4.0)
    c.b.quad((X0, H, Z1), (X1, H, Z1), (X1, H, Z0), (X0, H, Z0), "liso", "#f7f2e4", div=4.0)
    c.b.caixa(X0 - 0.06, H + 0.12, Z0 - 0.06, X1 + 0.06, H + 0.42, Z1 + 0.06, "liso", VERM, sem="ud")
    for x in np.arange(X0 + 3.5, X1, 7.0):
        for z in (Z0 + 3, Z1 - 3):
            c.d.caixa(x - 0.6, H - 0.06, z - 0.3, x + 0.6, H - 0.001, z + 0.3, "liso", "#fff6da", sem="u", brilho=0.9)
    for z, a in ((Z0 - 0.08, 180), (Z1 + 0.08, 0)):
        with c.em((X0 + X1) / 2, H + 0.45, z, ry=a):
            c.d.placa("posto", 0, 0, 0, 5.6, 1.4)
    for x, a in ((X0 - 0.08, -90), (X1 + 0.08, 90)):
        with c.em(x, H + 0.45, (Z0 + Z1) / 2, ry=a):
            c.d.placa("posto", 0, 0, 0, 4.4, 1.1)
    # Ilhas com as bombas.
    for z in (17.0, 23.0):
        for x in (-66, -54):
            c.solido(x - 3.2, Y, z - 0.75, x + 3.2, Y + 0.16, z + 0.75, "concreto", 1.0, "concrete", b=0.03, sem="d")
            for q in (-1, 1):
                c.objeto("bomba_gasolina", x + q * 1.6, Y + 0.17, z, 90, ("alvo_posto",))
            for q in (-2.7, 2.7):
                c.objeto("cone", x + q, Y + 0.17, z)
            c.objeto("lixeira", x, Y + 0.17, z, 0)
    loja(c)
    # Totem alto, visto da estrada.
    with c.em(-32.0, 0, 11.0):
        c.solido(-0.25, 0, -0.25, 0.25, 9.0, 0.25, "metal", "#5a6168", "metal", sem="d")
        c.solido(-0.35, 4.0, -1.5, 0.35, 11.6, 1.5, "liso", "#20232c", "metal", b=0.06)
        for a in (90, -90):
            with c.em(0.36 if a > 0 else -0.36, 0, 0, ry=a):
                c.d.placa("precos", 0, 6.2, 0, 2.7, 4.05)
                c.d.placa("logo", 0, 9.9, 0, 2.2, 2.75)
    # Fundos: gaiola de botijões, tambores e um tanque.
    for i in range(6):
        c.objeto("botijao", -41.0 + (i % 3) * 0.55, Y + 0.02, 33.2 + (i // 3) * 0.55, 0, ("alvo_posto",))
    for i in range(4):
        c.objeto("barril_explosivo", -83.5 + (i % 2) * 0.8, Y + 0.02, 30.0 + (i // 2) * 0.8, 0, ("alvo_posto",))
    with c.em(-81, Y, 40):
        with c.em(0, 1.9, 0, rx=90):
            c.b.cilindro(1.3, -3.6, 3.6, 16, "metal", "#f0ece0", b=0.25)
        for z in (-2.2, 2.2):
            c.b.caixa(-1.0, 0, z - 0.25, 1.0, 1.0, z + 0.25, "concreto", 0.95, sem="d")
        c.colisor(-1.0, 0, -3.5, 1.0, 3.0, 3.5, "metal")
        with c.em(1.31, 1.9, 0, ry=90):
            c.d.placa("inflamavel", 0, 0, 0, 0.9, 0.9)
        c.escada_mao(-1.0, 0, 0.0, 3.1, -90)
    for x in (-78, -76.9, -44, -42.8):
        c.objeto("pneu", x, Y + 0.02, 30.2)
    for x, z, y in ((-62, 29.6, 0), (-58, 29.7, 180)):
        c.objeto("banco", x, Y + 0.02, z, y)
    c.objeto("cone", -70, Y + 0.02, 11.0)
    c.objeto("cone", -50, Y + 0.02, 11.0)
    c.objeto("placa_transito", -87.4, 0.02, 8.4, 0)


def loja(c):
    """Conveniência: porta, balcão, prateleiras, vitrines que quebram e laje."""
    x0, x1, z0, z1, h = -74.0, -46.0, 31.0, 43.0, 3.3
    vidros = [(-71, -68.6), (-68.0, -65.6), (-56.4, -54.0), (-53.4, -51.0), (-50.4, -48.0)]
    _parede_vaos(c, x0, x1, z0, h, [(a, b, 0.5, 2.5) for a, b in vidros] + [(-61.6, -60.4, 0, 2.2)], CREME)
    _parede_vaos(c, x0, x1, z1, h, [], CREME)
    for x in (x0 + 0.1, x1 - 0.1):
        c.solido(x - 0.1, Y, z0 + 0.1, x + 0.1, Y + h, z1 - 0.1, "reboco", CREME, "concrete", sem="d", div=1.5)
    c.b.caixa(x0 - 0.02, Y, z0 - 0.12, x1 + 0.02, Y + 0.42, z0 - 0.1, "liso", VERM, sem="s")
    k.pista(c, x0, z0, x1, z1, "azulejo", 1.0, Y + 0.012, 3.0)
    c.solido(x0 - 0.3, Y + h, z0 - 0.9, x1 + 0.3, Y + h + 0.25, z1 + 0.3, "concreto", 0.98, "concrete", div=4.0)
    for a in ((x0 - 0.3, z0 - 0.9, x1 + 0.3, z0 - 0.7), (x0 - 0.3, z1 + 0.1, x1 + 0.3, z1 + 0.3), (x0 - 0.3, z0 - 0.7, x0 - 0.1, z1 + 0.1), (x1 + 0.1, z0 - 0.7, x1 + 0.3, 39.3), (x1 + 0.1, 40.7, x1 + 0.3, z1 + 0.1)):
        k.mureta(c, *a, Y + h + 0.25, 0.5, cc=VERM)
    for a, b in vidros:
        c.objeto("vitrine", (a + b) / 2, Y + 0.5, z0, 0, escala=1.0)
        c.d.caixa(a - 0.05, Y + 0.44, z0 - 0.14, b + 0.05, Y + 0.5, z0 + 0.14, "metal", "#c9ced2")
    c.porta(-61.59, Y + 0.02, z0, 0, 100)
    with c.em(-61, Y + 2.85, z0 - 0.92, ry=180):
        c.d.placa("mercadinho", 0, 0.62, 0, 4.6, 1.38, brilho=0.0)
    for x, n in ((-72.0, "cartaz_d"), (-63.6, "cartaz_e"), (-58.2, "cartaz_c")):
        with c.em(x + 0.5, Y + 1.5, z0 - 0.105, ry=180):
            c.d.placa(n, 0, 0, 0, 0.7, 1.05)
    # Interior: balcão, geladeiras de parede e gôndolas.
    c.solido(-52, Y, 37.5, -48, Y + 1.05, 38.2, "madeira", "#b98f62", "wood", sem="d")
    c.b.caixa(-52.1, Y + 1.05, 37.4, -47.9, Y + 1.11, 38.3, "liso", "#efe9da", brilho=0.4)
    for i in range(3):
        x = -70.5 + i * 4.4
        c.solido(x, Y, 35.8, x + 3.0, Y + 1.7, 36.5, "metal", "#d9ddd6", "metal", sem="d", b=0.02)
        for a, z in ((180, 35.79), (0, 36.51)):
            with c.em(x + 1.5, Y + 0.9, z, ry=a):
                c.d.placa("vitrine_a" if i % 2 else "vitrine_b", 0, 0, 0, 2.9, 1.5)
    for i in range(5):
        with c.em(-71.5 + i * 2.7, Y, 42.6):
            c.b.caixa(-1.3, 0, -0.35, 1.3, 2.2, 0.35, "metal", "#e8ecee", sem="ds")
            with c.em(0, 1.15, -0.36, ry=180):
                c.d.placa("vitrine_b" if i % 2 else "vitrine_a", 0, 0, 0, 2.4, 1.8)
    c.colisor(-73, Y, 42.2, -59.3, Y + 2.2, 42.9, "metal")
    for i in range(3):
        c.objeto("geladeira", -56.5 + i * 1.2, Y + 0.02, 42.2, 0)
    c.objeto("mesa", -57.5, Y + 0.02, 34.0)
    c.objeto("cadeira", -57.5, Y + 0.02, 35.2, 0)
    c.objeto("cadeira", -57.5, Y + 0.02, 32.9, 180)
    for i in range(4):
        c.objeto("melancia", -50.8 + i * 0.6, Y + 1.13, 37.85)
    # Laje: escada de mão nos fundos, caixa d'água e ar-condicionado.
    c.solido(x1, Y, 39.5, x1 + 0.3, Y + h, 40.5, "concreto", 0.98, "concrete", sem="ud")
    with c.em(x1 + 0.32, 0, 40, ry=90):
        c.escada_mao(0, Y, 0, h + 0.25)
    k.caixa_dagua(c, -71, Y + h + 0.25, 40, 0.6)
    k.ar_condicionado(c, -64, Y + h + 0.25, 41)
    k.ar_condicionado(c, -62.4, Y + h + 0.25, 41)
    k.antena(c, -48.5, Y + h + 0.25, 41.5, 30, True)
    # Prancha da laje para a cobertura das bombas.
    c.solido(-60.6, Y + h + 0.25, 30.1, -59.6, Y + h + 1.45, 31.1, "madeira", "#c79f6c", "wood", b=0.03)
    c.objeto("caixote_g", -61.2, Y + h + 0.27, 32.0)


def bar(c):
    """Bar Seco: casa de taipa com alpendre, rede e mesas."""
    with c.em(-8, 0, 24):
        c.solido(-9.2, -0.3, -7.6, 9.2, 0.25, 6.2, "calcada", (1.0, 0.92, 0.82), "concrete", div=3.0, sem="d")
        cc = "#d98a4a"
        for a in ((-8, -2.4, 8, -2.2), (-8, 5.0, 8, 5.2), (-8, -2.2, -7.8, 5.0), (7.8, -2.2, 8, 5.0)):
            c.solido(a[0], 0.25, a[1], a[2], 3.3, a[3], "reboco", cc, "concrete", sem="d", div=1.5)
        c.b.caixa(-8.03, 0.25, -2.43, 8.03, 0.85, 5.23, "liso", "#8f3f2a", sem="ud")
        # Telhado de duas águas; a da frente cobre o alpendre.
        for q, w in (([(-9.4, 5.0, 1.4), (9.4, 5.0, 1.4), (9.4, 2.75, -7.8), (-9.4, 2.75, -7.8)], False), ([(9.4, 5.0, 1.4), (-9.4, 5.0, 1.4), (-9.4, 3.2, 6.4), (9.4, 3.2, 6.4)], False)):
            c.b.quad(*(q[::-1] if w else q), "telha", (1.0, 0.94, 0.88), div=3.0, dupla=True)
        c.convexo([(-9.4, 2.7, -7.8), (9.4, 2.7, -7.8), (-9.4, 4.98, 1.4), (9.4, 4.98, 1.4), (-9.4, 3.0, 6.4), (9.4, 3.0, 6.4)], "tile")
        c.b.caixa(-9.4, 4.93, 1.2, 9.4, 5.08, 1.6, "telha", (1.0, 0.9, 0.8))
        for x in (-7.8, 7.8):
            with c.em(x, 3.3, 1.4, ry=90 if x > 0 else -90):
                c.b.prisma([(-3.8, 0), (3.7, 0), (0, 1.6)], -0.02, 0.02, "reboco", cc)
        for x in (-8.6, -4.3, 0, 4.3, 8.6):
            c.solido(x - 0.09, 0.25, -7.2, x + 0.09, 2.85, -7.02, "madeira", "#7a5638", "wood", sem="ud", gira=True)
        from kit_casas import janela, porta_falsa
        with c.em(0, 0.25, -2.4, ry=180):
            for x in (-5.4, 5.4):
                c.d.caixa(x - 0.75, 0.95, 0, x + 0.75, 2.15, 0.05, "madeira", TEAL, sem="n", gira=True)
                c.d.caixa(x - 0.02, 0.95, 0.05, x + 0.02, 2.15, 0.07, "liso", "#1c4f4a", sem="n")
            for x in (-1.7, 1.7):
                c.d.caixa(x - 0.5, 0, 0, x + 0.5, 2.15, 0.05, "madeira", TEAL, sem="n", gira=True)
            c.d.placa("cartaz_e", 3.3, 1.5, 0.02, 0.6, 0.9)
            c.d.placa("cartaz_d", -3.3, 1.5, 0.02, 0.6, 0.9)
        for x in (-6, 1.5, 6.2):
            c.objeto("mesa", x, 0.27, -5.0)
            c.objeto("cadeira", x - 1.0, 0.27, -5.0, -90)
            c.objeto("cadeira", x + 1.0, 0.27, -5.0, 90)
        c.objeto("barril", 8.3, 0.27, -3.0)
        c.objeto("vaso", -8.3, 0.27, -3.0)
        for q in range(3):
            c.objeto("caixote", 7.0 - q * 0.9, 0.27, 6.9 - 1.2)
        for z, a in ((-7.24, 180), (-6.98, 0)):
            with c.em(-2.15, 2.28, z, ry=a):
                c.d.placa("bar", 0, 0, 0, 2.2, 0.82)
        # Rede armada entre dois esteios.
        n = 8
        for i in range(n):
            f = lambda t: (-8.5 + 4.1 * t, 1.55 - 0.95 * math.sin(math.pi * t))
            (a, ya), (b, yb) = f(i / n), f((i + 1) / n)
            w0, w1 = 0.42 * math.sin(math.pi * i / n) ** 0.5, 0.42 * math.sin(math.pi * (i + 1) / n) ** 0.5
            c.d.quad((a, ya, -7.1 - w0), (b, yb, -7.1 - w1), (b, yb, -7.1 + w1), (a, ya, -7.1 + w0), "liso", ["#e2574c", "#f4efe2", "#3a86c8", "#f0b93a"][i % 4], dupla=True)
    k.varal(c, -14, -7, 0.0, 35, 6)
    c.objeto("sofa", -1.5, 0.27, 17.6, 180)


def montar(c):
    posto(c)
    bar(c)
    c.marca("spawn_player", -40.0, 0.06, 7.6, 60)
    c.marca("spawn_vehicle", -46.0, 0.06, 2.6, 90)
    c.marca("spawn_vehicle", -30.0, 0.06, 2.6, 90)
    c.marca("spawn_vehicle", -46.0, 0.06, -2.6, -90)
    c.marca("spawn_posto", -170.0, 0.06, 2.6, -90)
