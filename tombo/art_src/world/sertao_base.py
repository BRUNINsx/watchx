"""Sertão: terreno, cânion, rodovia e estradas de terra.

Eixos: a rodovia corre em X (z = 0); o cânion corta em Z perto de x = 60.
"""
import math

import numpy as np

import kit_natureza as kn
import kit_rua as k
from geo import cor
from vila_chao import _ruido

LX, LZ = 185.0, 135.0               # meia largura jogável
FUNDO = 13.0                        # profundidade do cânion
Z_FIM = 84.0                        # onde o cânion morre no chão
SECO, BARRO, PEDRA = (1.0, 0.88, 0.72), (0.96, 0.70, 0.54), (1.0, 0.80, 0.64)

RACHA = [(-168, 34), (-150, 58), (-112, 72), (-60, 66), (-10, 84), (48, 104), (104, 96), (146, 78), (160, 40), (156, 8),
         (150, -34), (126, -74), (102, -64), (103, -38), (99, -16), (86, -3)]
PISTA_SALTO = [(-74, -55), (40, -55)]
CHEGADA = [(78, -55), (100, -56), (126, -74)]
FERRO = [(-28, -5), (-52, -26), (-84, -52), (-98, -64)]

eixo_racha = kn.curva(RACHA, 4.0)
_eixos = [eixo_racha, kn.curva(PISTA_SALTO, 4.0), kn.curva(CHEGADA, 4.0), kn.curva(FERRO, 4.0)]
PLANOS = [(-LX - 60, -12, LX + 60, 12), (-104, 8, 8, 52), (-172, -108, -88, -26), (-50, -46, 34, -8), (112, -112, 142, -84)]


def meio(z):
    return 60.0 + 7.0 * math.sin(z * 0.035 + 0.4) * min(1.0, abs(z + 28) / 28)


def meia_boca(z):
    """Metade da largura do cânion no alto."""
    return 12.0 + 2.5 * math.sin(z * 0.06 + 1.0) * min(1.0, abs(z + 28) / 28)


def fundo(z):
    t = min(max((z - 8.0) / (Z_FIM - 8.0), 0.0), 1.0)
    return FUNDO * (1 - t * t * (3 - 2 * t))


def _livre(x, z):
    """0 nas áreas planas (estrada, posto, trilhas) e 1 no mato."""
    d = min(kn.dist_eixo(e, x, z) - 5.0 for e in _eixos)
    for x0, z0, x1, z1 in PLANOS:
        d = min(d, math.hypot(max(x0 - x, 0, x - x1), max(z0 - z, 0, z - z1)))
    if z < Z_FIM + 6:
        d = min(d, max(abs(x - meio(z)) - meia_boca(z) - 2.0, 0.0))
    t = min(max(d / 14.0, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def altura(x, z):
    f = _livre(x, z)
    y = f * (0.9 * _ruido(x * 0.9, z * 0.9) + 0.45 * _ruido(x * 2.4 + 4, z * 2.2) + 0.5)
    # Beira do mapa sobe para esconder o fim do chão.
    b = max(abs(z) - LZ + 10, 0.0) if abs(z) > abs(x) * LZ / LX or abs(z) > LZ else 0.0
    if abs(z) > 14:
        b = max(b, abs(x) - LX + 10)
    return y + min(b * 0.16, 6.0) * (1 if abs(z) > 14 else 0)


def _grade(c, linhas, camada, tom, sup, colide=True):
    """Chão a partir de linhas de pontos (x, z) de mesmo tamanho."""
    P, N, C, I, n = [], [], [], [], len(linhas[0])
    for lin in linhas:
        for x, z in lin:
            P.append((x, altura(x, z), z))
            e = 0.8
            v = np.array([altura(x - e, z) - altura(x + e, z), 2 * e, altura(x, z - e) - altura(x, z + e)])
            N.append(v / np.linalg.norm(v))
            C.append(np.array(tom) * (0.90 + 0.10 * _ruido(x * 1.6, z * 1.4)))
    for j in range(len(linhas) - 1):
        for i in range(n - 1):
            a = j * n + i
            I += [(a, a + n, a + 1), (a + 1, a + n, a + n + 1)]
    P = np.array(P)
    c.b.add(P, N, c.b._uv(P, (1, 0, 0), (0, 0, 1), camada), I, camada, np.clip(np.array(C), 0, 1))
    if colide:
        c.triangulos(P, I, sup)


def chao(c):
    zs = np.arange(-LZ, Z_FIM + 0.1, 5.0).tolist()
    if zs[-1] < Z_FIM:
        zs.append(Z_FIM)
    n = 44
    _grade(c, [[(x, z) for x in np.linspace(-LX, meio(z) - meia_boca(z), n)] for z in zs], "seco", SECO, "dirt")
    _grade(c, [[(x, z) for x in np.linspace(meio(z) + meia_boca(z), LX, 22)] for z in zs], "seco", SECO, "dirt")
    zs2 = [Z_FIM] + np.arange(90, LZ + 1, 5.0).tolist()
    xs = np.unique(np.concatenate([np.linspace(-LX, meio(Z_FIM) - meia_boca(Z_FIM), n), np.linspace(meio(Z_FIM) - meia_boca(Z_FIM), meio(Z_FIM) + meia_boca(Z_FIM), 6),
                                   np.linspace(meio(Z_FIM) + meia_boca(Z_FIM), LX, 22)]).round(4))
    _grade(c, [[(x, z) for x in xs] for z in zs2], "seco", SECO, "dirt")
    # Além do limite: chão grosso, sem colisão.
    for x0, z0, x1, z1 in ((-330, -300, 330, -LZ), (-330, LZ, 330, 300), (-330, -LZ, -LX, LZ), (LX, -LZ, 330, LZ)):
        nx, nz = max(2, round((x1 - x0) / 24)), max(2, round((z1 - z0) / 18))
        _grade(c, [[(x, z) for x in np.linspace(x0, x1, nx + 1)] for z in np.linspace(z0, z1, nz + 1)], "seco", SECO, "dirt", False)


# (afastamento da borda, profundidade relativa): degraus de arenito agarráveis
PERFIL = [(0.0, 0.0), (0.35, 0.05), (0.9, 0.27), (2.3, 0.30), (2.7, 0.52), (3.9, 0.555), (4.4, 0.80), (5.3, 0.85), (6.8, 1.0)]


def canion(c):
    r = np.random.default_rng(23)
    zs = np.arange(-LZ, Z_FIM + 0.1, 5.0).tolist()
    if zs[-1] < Z_FIM:
        zs.append(Z_FIM)
    for s in (-1, 1):
        P, C, I, n = [], [], [], len(PERFIL)
        for z in zs:
            for k, (d, p) in enumerate(PERFIL):
                j = r.uniform(-0.35, 0.35) if 1 < k < n - 1 else 0.0
                y = -fundo(z) * p
                P.append((meio(z) + s * (meia_boca(z) - d - j) if k else meio(z) + s * meia_boca(z), y if k else altura(meio(z) + s * meia_boca(z), z), z + (r.uniform(-0.8, 0.8) if 0 < k < n - 1 and -LZ < z < Z_FIM else 0)))
                C.append(np.array(PEDRA) * (0.80 if k % 2 == 1 else 0.98) * r.uniform(0.94, 1.02))
        for j in range(len(zs) - 1):
            for k in range(n - 1):
                a = j * n + k
                q = [(a, a + 1, a + n), (a + 1, a + n + 1, a + n)]
                I += q if s > 0 else [t[::-1] for t in q]
        c.b.uv_escala = 1.5
        c.b.crua(P, I, "rocha", np.clip(np.array(C), 0, 1), suave=False)
        c.b.uv_escala = 1.0
        c.triangulos(P, I, "concrete")
    # Leito seco do rio, areia com barro rachado no meio.
    P, I, C, m = [], [], [], 5
    for z in zs:
        w = meia_boca(z) - PERFIL[-1][0]
        for k in range(m):
            t = k / (m - 1) * 2 - 1
            P.append((meio(z) + t * w, -fundo(z) + 0.35 * t * t - 0.05 if fundo(z) > 1 else -fundo(z), z))
            C.append(np.array((1.0, 0.86, 0.66)) * r.uniform(0.93, 1.0))
    for j in range(len(zs) - 1):
        for k in range(m - 1):
            a = j * m + k
            I += [(a, a + m, a + 1), (a + 1, a + m, a + m + 1)]
    P = np.array(P)
    c.b.add(P, [(0, 1, 0)] * len(P), c.b._uv(P, (1, 0, 0), (0, 0, 1), "areia"), I, "areia", np.clip(np.array(C), 0, 1))
    c.triangulos(P, I, "sand")
    # Fim norte: paredão que fecha o vale.
    x = meio(-LZ)
    c.b.quad((x - 24, 3, -LZ - 0.5), (x + 24, 3, -LZ - 0.5), (x + 24, -FUNDO - 1, -LZ - 0.5), (x - 24, -FUNDO - 1, -LZ - 0.5), "rocha", PEDRA, div=6.0)
    for i in range(5):
        kn.pedregulho(c, x - 10 + i * 5, -FUNDO + 3, -LZ + 1.5, 4.4, 9.5 + (i % 2) * 2.5, 4.0, r.uniform(0, 360), PEDRA)
    for _ in range(26):                                 # blocos caídos
        z = r.uniform(-118, 40)
        w = meia_boca(z) - PERFIL[-1][0]
        s = r.uniform(0.35, 1.3)
        kn.pedregulho(c, meio(z) + r.choice([-1, 1]) * r.uniform(w - 0.2, w + 1.6), -fundo(z) + s * 0.3, z, s * 1.2, s, s, r.uniform(0, 360), PEDRA)


def rodovia(c):
    m0, m1 = meio(0) - meia_boca(0), meio(0) + meia_boca(0)
    for x0, x1 in ((-330, -LX), (-LX, m0), (m1, LX), (LX, 330)):
        k.pista(c, x0, -7.2, x1, 7.2, "terra", 0.98, 0.012, 6.0)
        k.pista(c, x0, -5.2, x1, 5.2, "asfalto", (1.0, 0.95, 0.90), 0.035, 6.0)
    for a, b in ((-LX, m0 + 0.2), (m1 - 0.2, LX)):
        c.colisor(a, -0.8, -5.2, b, 0.035, 5.2, "asphalt")
    k.tracejado(c, -LX, LX, 0.0, larg=0.16, traco=3.2, vao=5.0, cc=k.AMARELO, y=0.052)
    for z in (-4.75, 4.75):
        k.pintura(c, -LX, z - 0.07, LX, z + 0.07, y=0.05)
    ponte(c, m0, m1)
    r = np.random.default_rng(3)
    for _ in range(34):                                 # remendos e trincas
        x, z = r.uniform(-180, 180), r.uniform(-4.3, 4.3)
        if m0 - 4 < x < m1 + 4:
            continue
        if r.random() < 0.45:
            w, d = r.uniform(0.8, 2.6), r.uniform(0.5, 1.2)
            c.d.quad((x - w, 0.047, z - d), (x + w, 0.047, z - d * 0.9), (x + w * 0.96, 0.047, z + d), (x - w * 0.95, 0.047, z + d * 0.94), "asfalto", 0.80)
        else:
            trinca(c, x, z, 0.049, r)
    for x, z in ((-120, 2.2), (-15, -2.4), (130, 2.0)):  # freada
        for s in (-0.7, 0.7):
            c.d.quad((x - 9, 0.049, z + s - 0.11), (x + 9, 0.049, z + s - 0.09), (x + 9, 0.049, z + s + 0.09), (x - 9, 0.049, z + s + 0.12), "liso", (0.29, 0.28, 0.275))


def trinca(c, x, z, y, r, tam=1.0):
    a = a0 = r.uniform(0, 6.28)
    for _ in range(11):
        x1, z1 = x + math.cos(a) * 0.22 * tam, z + math.sin(a) * 0.22 * tam
        w = r.uniform(0.005, 0.014)
        dx, dz = -math.sin(a) * w, math.cos(a) * w
        q = [(x + dx, y, z + dz), (x1 + dx, y, z1 + dz), (x1 - dx, y, z1 - dz), (x - dx, y, z - dz)]
        c.d.quad(*q[::-1], "liso", (0.24, 0.235, 0.23))
        x, z, a = x1, z1, a0 + r.uniform(-0.8, 0.8)


def ponte(c, x0, x1):
    c.solido(x0 - 1.5, -0.55, -6.2, x1 + 1.5, 0.0, 6.2, "concreto", 0.95, "asphalt", div=4.0)
    k.pista(c, x0 - 1.5, -5.2, x1 + 1.5, 5.2, "asfalto", (0.98, 0.93, 0.88), 0.035, 6.0)
    c.colisor(x0, -0.2, -5.2, x1, 0.035, 5.2, "asphalt")
    for z in (-3.6, 0, 3.6):
        c.b.caixa(x0, -1.5, z - 0.3, x1, -0.55, z + 0.3, "concreto", 0.86, sem="u", div=4.0)
    m = (x0 + x1) / 2
    for x in (m - 5.2, m + 5.2):                        # pilares até o leito
        for z in (-3.6, 3.6):
            c.solido(x - 0.6, -FUNDO - 0.6, z - 0.6, x + 0.6, -1.5, z + 0.6, "concreto", 0.92, "concrete", sem="ud", div=3.0)
        c.solido(x - 0.8, -2.2, -5.0, x + 0.8, -1.5, 5.0, "concreto", 0.9, "concrete")
    for s in (-1, 1):
        z = s * 5.95
        c.solido(x0 - 6, 0.0, z - 0.14, x1 + 6, 0.38, z + 0.14, "concreto", 1.0, "concrete", sem="d", div=4.0)
        for x in np.arange(x0 - 5.5, x1 + 6, 2.2):
            c.b.caixa(x - 0.06, 0.38, z - 0.06, x + 0.06, 0.95, z + 0.06, "metal", "#c9ced2", sem="d")
        c.b.caixa(x0 - 6, 0.68, z - s * 0.10 - 0.03, x1 + 6, 0.98, z - s * 0.10 + 0.03, "metal", "#d8dde0", b=0.0)
        c.colisor(x0 - 6, 0.38, z - 0.1, x1 + 6, 0.98, z + 0.1, "metal")


def trilhas(c):
    kn.trilha(c, RACHA, 8.0, "terra", BARRO, 0.03, borda=(0.80, 0.56, 0.42))
    kn.trilha(c, [(88, -7), (70, -1.5), (30, 0)], 1.0, "terra", BARRO, 0.0)
    kn.trilha(c, PISTA_SALTO, 7.0, "terra", BARRO, 0.032, borda=(0.80, 0.56, 0.42))
    kn.trilha(c, CHEGADA, 8.0, "terra", BARRO, 0.026)
    kn.trilha(c, FERRO, 6.0, "terra", BARRO, 0.028, borda=(0.80, 0.56, 0.42))


def limites(c):
    for a in ((LX, -20, -LZ - 4, LX + 4, 60, LZ + 4), (-LX - 4, -20, -LZ - 4, -LX, 60, LZ + 4), (-LX, -20, LZ, LX, 60, LZ + 4), (-LX, -20, -LZ - 4, LX, 60, -LZ)):
        c.colisor(*a, "limite")
    r = np.random.default_rng(9)
    # Cordão de rochas na divisa: o limite tem motivo para existir.
    for x in np.arange(-LX, LX, 11.0):
        for s in (-1, 1):
            if s < 0 and abs(x - meio(-LZ)) < 16:
                continue
            h = r.uniform(3.0, 7.5)
            kn.pedregulho(c, x + r.uniform(-3, 3), altura(x, s * LZ) + h * 0.2, s * (LZ + r.uniform(1.5, 6)), r.uniform(5, 8.5), h, r.uniform(4, 6), r.uniform(-20, 20), PEDRA, colide=False)
    for z in np.arange(-LZ, LZ, 11.0):
        for s in (-1, 1):
            if abs(z) < 15:
                continue
            h = r.uniform(3.0, 8.0)
            kn.pedregulho(c, s * (LX + r.uniform(2, 6)), altura(s * LX, z) + h * 0.2, z, r.uniform(4, 6.5), h, r.uniform(5, 8), r.uniform(-20, 20), PEDRA, colide=False)
    for s in (-1, 1):                                   # estrada interditada
        x = s * (LX - 1.2)
        for q in range(5):
            with c.em(x, 0.03, -4.2 + q * 2.1, ry=90):
                c.b.caixa(-1.0, 0, -0.3, 1.0, 0.3, 0.3, "concreto", 1.0, sem="d")
                c.b.caixa(-1.0, 0.3, -0.12, 1.0, 1.0, 0.12, "concreto", 1.0, sem="d")
                for a in (0, 180):
                    with c.em(0, 0.66, 0, ry=a):
                        c.d.placa("faixa", 0, 0, 0.125, 1.9, 0.3)
        c.colisor(x - 0.3, 0, -5.4, x + 0.3, 1.05, 5.4, "concrete")


def montar(c):
    chao(c)
    canion(c)
    rodovia(c)
    trilhas(c)
    limites(c)
