"""Vila Tombo: ladeira de casas, mirante e escadaria com os patamares coloridos."""
import math

import numpy as np

import kit_casas as kc
import kit_rua as k
from geo import cor
from vila_chao import LAD_Z0, LAD_Z1, TOPO, ladeira

DEG, FUNDO, LANCES = TOPO / 88, 0.32, 4          # 88 degraus de 18 cm
PATAMAR = 1.4
ESC_X0, ESC_X1 = -41.0, -35.0
ESC_Z = -14.0                                     # pé da escadaria


def _faixa_inclinada(c, x0, x1, z0, z1, dy, camada, tom, sup, passo=3.0):
    zs = np.linspace(z0, z1, max(2, round((z1 - z0) / passo)) + 1)
    P, I = [], []
    for a, b in zip(zs, zs[1:]):
        ya, yb = ladeira(a) + dy, ladeira(b) + dy
        c.b.quad((x0, ya, a), (x1, ya, a), (x1, yb, b), (x0, yb, b), camada, tom, div=3.6)
        n = len(P)
        P += [(x0, ya, a), (x1, ya, a), (x1, yb, b), (x0, yb, b)]
        I += [(n, n + 3, n + 1), (n + 1, n + 3, n + 2)]
    c.triangulos(P, I, sup)


def rua(c):
    # Miolo plano no alto, para o carro embalar.
    _faixa_inclinada(c, -83.5, -76.5, -104, 27.5, 0.0, "paralelepipedo", 1.0, "asphalt", 2.6)
    for x0, x1, g in ((-87, -83.5, -83.5), (-76.5, -73, -76.5)):
        _faixa_inclinada(c, x0, x1, -78, 24, 0.15, "calcada", 1.0, "concrete")
        zs = np.linspace(-78, 24, 40)
        for a, b in zip(zs, zs[1:]):
            ya, yb = ladeira(a), ladeira(b)
            s = 1 if g == -83.5 else -1
            xa, xb = (g, g + 0.02 * s)
            q = [(g, ya + 0.15, a), (g, yb + 0.15, b), (g, yb - 0.1, b), (g, ya - 0.1, a)]
            c.b.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "concreto", 1.08)
    k.zebra(c, -83.3, 21.6, -76.7, 24.6)


def casas(c):
    r = c.r
    tipos = [("telhado", 1), ("telhado", 2), ("platibanda", 2), ("platibanda", 1), ("telhado", 2), ("laje", 3), ("platibanda", 2)]
    lojas = {3: "barbearia", 9: "acai"}
    pal = list(range(12))
    topos = []
    for lado in (0, 1):
        z, i = 12.5, 0
        while z > -70:
            w = float(r.uniform(5.5, 6.9))
            if z - w < -72:
                w = z + 72
            if w < 4.8:
                break
            topo, n = tipos[(i * 3 + lado * 2 + int(r.integers(2))) % len(tipos)]
            y = ladeira(z - w / 2) + 0.28
            baixo = y - ladeira(z) + 0.6
            tij = topo == "laje"
            p = pal[(i * 5 + lado * 7) % 12]
            if lado == 0:   # oeste, olha para +X
                esc = c.em(-87, y, z, ry=90)
            else:           # leste, olha para -X
                esc = c.em(-73, y, z - w, ry=-90)
            with esc:
                H = kc.casa(c, w - 0.02, 9.5, n, p, topo, baixo, tijolo=tij, loja=lojas.get(i) if lado == 1 else None,
                            vista="" if i else ("w" if lado == 0 else "e"))
                for x, larg in c.ultimas_portas:
                    c.solido(x, -0.75, 0, x + larg, 0.0, 0.42, "concreto", 1.0, "concrete", sem="nd")
                    c.solido(x, -0.95, 0.42, x + larg, -0.2, 0.84, "concreto", 1.0, "concrete", sem="nd")
                laje_viva(c, w, 9.5, H, topo, i)
            topos.append((lado, z - w / 2, y + H))
            z -= w
            i += 1
    # Bandeirinhas atravessando a rua, casa a casa.
    for z in (6, -4.5, -15, -26, -37, -48, -59):
        y = ladeira(z)
        k.bandeirinhas(c, (-87, y + 4.6, z), (-73, y + 4.6, z + 1.2), 0.05)
        k.bandeirinhas(c, (-87, y + 4.9, z - 1.0), (-73, y + 4.3, z - 2.6), 0.055)
    # Postes do lado leste e fios até as casas.
    ps = []
    for z in (18, -4, -26, -48, -70):
        ps.append(k.poste_fio(c, -75.9, z, ladeira(z) + 0.15, 8.0, yaw=90, trafo=z == -26))
    k.rede(c, ps)
    for p, z in zip(ps, (18, -4, -26, -48, -70)):
        for lado, dz in ((-87, 3), (-73, -4), (-87, -5)):
            k.fio(c, p[4], (lado, ladeira(z + dz) + 3.1, z + dz), 0.02, 0.01, 6)
    for z in (14, -30, -64):
        k.placa_rua(c, "ladeira", -84.1, z, 180, ladeira(z) + 0.15)


def laje_viva(c, w, d, H, topo, i):
    """O que o povo guarda em cima da laje."""
    if topo == "laje":
        k.mureta(c, 0, -0.16, w, 0, H, 0.5)
        k.mureta(c, 0, -d, 0.16, -0.16, H, 0.5)
        for x in (0.5, w - 0.5):
            k.vergalhao(c, x, H, -0.6)
        k.caixa_dagua(c, w * 0.5, H, -d + 1.6, 0.9)
        k.varal(c, 0.8, w - 0.8, H, -d * 0.45, 5)
        k.antena(c, w - 0.8, H, -d + 0.8, 30, True)
    elif topo == "platibanda":
        k.caixa_dagua(c, w * 0.3, H, -d + 1.8, 0.6)
        if i % 2:
            k.antena(c, w * 0.75, H, -d * 0.5)
        else:
            k.ar_condicionado(c, w * 0.7, H, -d * 0.6)
    elif i % 3 == 0:
        k.antena(c, w * 0.8, H + 1.6, -d * 0.62)


def mirante(c):
    # Platô com calçamento, guarda-corpo voltado para o mar e a torre de água.
    c.solido(-73, -1, -112, -14, TOPO, -47.8, "pedra", 1.0, "concrete", sem="du", div=4.0)
    c.solido(-97, -1, -112, -87, TOPO, -78, "pedra", 1.0, "concrete", sem="duw", div=4.0)
    c.solido(-87, -1, -112, -73, TOPO - 0.02, -104, "pedra", 1.0, "concrete", sem="du", div=4.0)
    k.pista(c, -73, -78, -62, -47.8, "calcada", 1.0, TOPO)
    k.pista(c, -73, -104, -14, -78, "calcada", 1.0, TOPO, 4.0)
    k.pista(c, -97, -112, -87, -78, "grama", 1.0, TOPO, 4.0)
    k.pista(c, -87, -112, -73, -104, "paralelepipedo", 1.0, TOPO, 4.0)
    k.pista(c, -73, -112, -14, -104, "grama", 1.0, TOPO, 4.0)
    k.pista(c, -87, -104, -83.5, -78, "calcada", 1.0, TOPO, 4.0)
    k.pista(c, -76.5, -104, -73, -78, "calcada", 1.0, TOPO, 4.0)
    c.colisor(-87, TOPO - 4, -104, -83.5, TOPO, -78, "concrete")
    c.colisor(-76.5, TOPO - 4, -104, -73, TOPO, -78, "concrete")
    k.pista(c, -62, -78, -14, -47.8, "calcada", 0.98, TOPO, 4.0)
    for a, b in ((-62, -41.2), (-34.8, -14)):
        balaustrada(c, a, b, TOPO, -39.6)
    with c.em(-14.2, 0, 0, ry=90):
        balaustrada(c, 39.8, 112, TOPO, 0.0)
    with c.em(0, 0, 0, ry=90):
        for x in (ESC_X0 - 0.2, ESC_X1 + 0.2):
            balaustrada(c, 39.8, 46.3, TOPO, x)
    # Torre d'água: o marco da vila, visível de todo canto.
    with c.em(-46, TOPO, -88):
        for a in range(6):
            with c.em(0, 0, 0, ry=a * 60):
                c.b.caixa(2.3, 0, -0.18, 2.7, 9.6, 0.18, "concreto", 1.0, b=0.0, sem="d")
                c.colisor(2.3, 0, -0.18, 2.7, 9.6, 0.18, "concrete")
        for y in (3.2, 6.4):
            c.b.torno([(2.35, y), (2.78, y), (2.78, y + 0.3), (2.35, y + 0.3), (2.35, y)], 18, "concreto", 0.97, suave=False)
        c.b.torno([(0.0, 9.5), (2.9, 9.5), (4.4, 11.0), (4.4, 11.4)], 28, "concreto", 1.0, suave=False)
        c.b.torno([(4.4, 11.4), (4.4, 15.0)], 28, "liso", "#f4efe2")
        c.b.torno([(4.42, 11.9), (4.42, 12.4)], 28, "liso", "#ffc21a")
        c.b.torno([(4.65, 15.0), (4.65, 15.3), (2.4, 16.5), (0.0, 16.9)], 28, "liso", "#d1482f", suave=False)
        c.b.disco(4.65, 15.0, 28, "liso", 0.8, baixo=True)
        with c.em(0, 9.5, 0):
            c.colisor(-3.4, 0, -3.4, 3.4, 7.0, 3.4, "concrete")
        for ang in (20, 110, 200, 290):
            with c.em(0, 13.4, 0, ry=ang):
                _placa_curva(c, "logo", 4.43, 2.0, 2.5)
        k.antena(c, 0, 16.8, 0, 0)
        # Passarela em volta do tanque e a escada até ela.
        c.b.torno([(4.35, 11.2), (5.7, 11.2), (5.7, 11.4), (4.35, 11.4)], 28, "metal", "#5a6168", suave=False)
        for a in range(12):
            with c.em(0, 0, 0, ry=a * 30):
                c.colisor(-1.55, 11.2, 4.2, 1.55, 11.4, 5.7, "metal")
                c.d.caixa(-0.03, 11.4, 5.6, 0.03, 12.4, 5.66, "metal", "#ffc21a", sem="d")
                if a not in (0, 11):
                    with c.em(0, 0, 0, ry=15):
                        c.d.caixa(-1.48, 12.35, 5.45, 1.48, 12.42, 5.51, "metal", "#ffc21a")
                        c.d.caixa(-1.48, 11.85, 5.45, 1.48, 11.9, 5.51, "metal", "#ffc21a")
        with c.em(0, 0, 5.72):
            c.escada_mao(0, 0, 0, 11.4)
            for y in (3.3, 6.5):
                c.d.caixa(-0.24, y, -3.0, 0.24, y + 0.08, 0.1, "metal", "#8d969c")
    for x, z in ((-30, -60), (-24, -70), (-56, -62), (-66, -90), (-30, -100), (-60, -106), (-92, -84), (-92, -96), (-20, -92), (-68, -100)):
        c.planta(["mangueira", "sibipiruna", "ipe"][int(c.r.integers(3))], x, TOPO, z, c.r.uniform(0.9, 1.2))
    for x in (-58, -50, -46, -30, -26, -19):
        c.objeto("banco", x, TOPO, -42.2, 180)
    for x in (-58, -42.6, -24):
        c.objeto("poste", x, TOPO, -58, 0)
    c.marca("spawn_ladeira_topo", -80, TOPO + 0.1, -92, 180)
    c.marca("spawn_escadaria_topo", -39.6, TOPO + 0.1, -50.5, 180)
    k.placa_rua(c, "atencao", -42.2, -49.5, 0, TOPO)


def _placa_curva(c, nome, r, w, h, n=6):
    from camadas import PLACAS
    px, py, pw, ph = (v / 1024 for v in PLACAS[nome])
    a = np.linspace(-w / 2 / r, w / 2 / r, n + 1)
    for i in range(n):
        p = [(math.sin(a[j]) * r, math.cos(a[j]) * r) for j in (i, i + 1)]
        c.b.quad((p[0][0], h / 2, p[0][1]), (p[1][0], h / 2, p[1][1]), (p[1][0], -h / 2, p[1][1]), (p[0][0], -h / 2, p[0][1]), "placas",
                 uv=(px + pw * (i / n * 0.98 + 0.01), py + 0.003, px + pw * ((i + 1) / n * 0.98 + 0.01), py + ph - 0.003))


def balaustrada(c, x0, x1, y, z, h=0.95):
    c.b.caixa(x0, y, z - 0.12, x1, y + 0.16, z + 0.12, "concreto", 1.08, sem="d", div=4.0)
    c.b.caixa(x0, y + h - 0.13, z - 0.15, x1, y + h, z + 0.15, "concreto", 1.1, div=4.0)
    n = max(1, round((x1 - x0) / 3.2))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        c.b.caixa(x - 0.17, y, z - 0.17, x + 0.17, y + h + 0.1, z + 0.17, "concreto", 1.1, sem="d")
    m = int((x1 - x0) / 0.36)
    for i in range(m):
        x = x0 + (i + 0.5) * (x1 - x0) / m
        with c.em(x, y + 0.16, z):
            c.d.torno([(0.05, 0.0), (0.085, 0.2), (0.045, 0.5), (0.07, 0.66)], 6, "liso", "#efe8da")
    c.colisor(x0, y, z - 0.15, x1, y + h, z + 0.15, "concrete")


def escadaria(c):
    """Quatro lances de 22 degraus; o espelho de cada degrau é azulejo colorido."""
    paleta = ["#e23b3b", "#f07d2a", "#ffc21a", "#7ab648", "#2f9e62", "#2fa7b8", "#2f6fd0", "#8a5fc0", "#e2589a"]
    z, y, d = ESC_Z, 0.15, (TOPO - 0.15) / (LANCES * 22)
    corrim = [[], [], []]
    n = 0
    for l in range(LANCES):
        for i in range(22):
            y1 = y + d
            c.b.quad((ESC_X0, y1, z - FUNDO), (ESC_X1, y1, z - FUNDO), (ESC_X1, y1, z), (ESC_X0, y1, z), "concreto", 1.04, div=2.0)
            for q in range(6):
                x = ESC_X0 + q
                c.b.quad((x, y1, z), (x + 1, y1, z), (x + 1, y, z), (x, y, z), "azulejo", cor(paleta[(n + q * (1 if (n // 11) % 2 else -1)) % 9]),
                         0.2, uv=(q * 0.25, 0.0, q * 0.25 + 0.9, 0.16))
            c.d.caixa(ESC_X0, y1 - 0.03, z, ESC_X1, y1, z + 0.02, "concreto", 1.12, sem="nd")
            c.colisor(ESC_X0, y1 - 1.0, z - FUNDO - 0.3, ESC_X1, y1, z, "concrete")
            y, z, n = y1, z - FUNDO, n + 1
        for t in range(3):
            corrim[t].append((y, z))
        if l < LANCES - 1:
            c.b.quad((ESC_X0, y, z - PATAMAR), (ESC_X1, y, z - PATAMAR), (ESC_X1, y, z), (ESC_X0, y, z), "calcada", 1.0, div=1.5)
            c.colisor(ESC_X0, y - 1.0, z - PATAMAR, ESC_X1, y, z, "concrete")
            z -= PATAMAR
    c.b.quad((ESC_X0, y, -47.8), (ESC_X1, y, -47.8), (ESC_X1, y, z), (ESC_X0, y, z), "calcada", 1.0)
    c.colisor(ESC_X0, y - 2.0, -47.8, ESC_X1, y, z, "concrete")
    _patamares(c, paleta)
    # Muros laterais em degraus e corrimão central (dá para deslizar nele).
    alt = (TOPO - 0.15) / LANCES
    comp = 22 * FUNDO + PATAMAR
    for l in range(LANCES):
        z0, y0 = ESC_Z - l * comp, 0.15 + l * alt
        z1, y1 = z0 - 22 * FUNDO, y0 + alt
        c.d.tubo([(-38, y0 + 0.0, z0 + 0.25), (-38, y0 + 0.95, z0 + 0.25), (-38, y1 + 0.95, z1), (-38, y1, z1)], 0.032, 7, "metal", "#f2b92c")
        for t in (0.25, 0.5, 0.75):
            zz, yy = z0 + 0.25 + (z1 - z0) * t, y0 + alt * t
            c.d.caixa(-38.02, yy, zz - 0.02, -37.98, yy + 0.92, zz + 0.02, "metal", "#f2b92c", sem="ud")
        L = math.hypot(z1 - z0, alt)
        with c.em(-38, (y0 + y1) / 2 + 0.95, (z0 + z1) / 2, rx=math.degrees(math.atan2(alt, z0 - z1))):
            c.colisor(-0.04, -0.04, -L / 2, 0.04, 0.04, L / 2, "metal")


def _patamares(c, paleta):
    """Terraços de pedra com casinhas dos dois lados: o anfiteatro da praça."""
    alt = (TOPO - 0.15) / LANCES
    comp = 22 * FUNDO + PATAMAR
    pal = [0, 3, 5, 2, 8, 1, 4, 11, 6, 9, 7, 10]
    i = 0
    for l in range(LANCES):
        y1 = 0.15 + (l + 1) * alt if l < LANCES - 1 else TOPO
        za, zb = ESC_Z - l * comp, ESC_Z - (l + 1) * comp if l < LANCES - 1 else -47.8
        for x0, x1 in ((-62, ESC_X0), (ESC_X1, -14)):
            c.solido(x0, y1 - alt - 0.5, zb - 0.3, x1, y1, za, "pedra", 1.0, "concrete", sem="ud", div=2.5)
            if l == LANCES - 1:
                k.pista(c, x0, zb, x1, za, "calcada", 1.0, y1, 3.0)
                continue
            k.pista(c, x0, zb, x1, za, "calcada", 1.0, y1, 3.0)
            c.b.caixa(x0, y1 - 0.02, za - 0.3, x1, y1 + 0.12, za + 0.06, "concreto", 1.08, div=4.0)
            c.colisor(x0, y1, za - 0.3, x1, y1 + 0.12, za + 0.06, "concrete")
            # Casinhas recuadas, com um caminho de 2 m na frente.
            x = x0 + 0.4 if x0 < -50 else x0 + 1.4
            fim = x1 - 1.4 if x0 < -50 else x1 - 0.4
            q = 0
            while fim - x > 4.6:
                w = min(float(c.r.uniform(4.8, 6.2)), fim - x)
                if fim - x - w < 2.0:
                    w = fim - x
                with c.em(x, y1, za - 2.6):
                    topo = ["telhado", "laje", "platibanda"][(i + l) % 3]
                    H = kc.casa(c, w - 0.02, comp - 2.8, 1, pal[i % 12], topo, 0.3, fundos=False)
                    if topo != "telhado":
                        k.caixa_dagua(c, w * 0.5, H, -comp + 4.6, 0.5)
                x += w
                i += 1
                q += 1
            for xx in (x0 + 0.8, x1 - 0.8, (x0 + x1) / 2):
                c.planta(["primavera", "arbusto", "primavera"][int(c.r.integers(3))], xx, y1, za - 0.9, c.r.uniform(0.7, 1.0))


def montar(c):
    rua(c)
    casas(c)
    mirante(c)
    escadaria(c)
    c.zona("escadaria_fim", -38, 1.6, ESC_Z + 3.2, 10, 3.0, 5.0)
