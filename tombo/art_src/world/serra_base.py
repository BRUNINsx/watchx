"""Serra Gelada: relevo, estrada em curvas, lago congelado e rampa de esqui."""
import math

import numpy as np

import kit_natureza as kn
import kit_rua as k
from vila_chao import _ruido

LX, LZ = 150, 130                      # metade do mapa
PASSO = 3.0
LARG = 4.3                             # meia largura da estrada
NEVE = np.array([0.97, 0.985, 1.0])
ROCHA = np.array([0.50, 0.69, 1.0])   # esfria a rocha do sertão até virar granito
TOPO = 46.0
# Do mirante (noroeste) à vila (sudeste).
ESTRADA = [(-122, -92), (-96, -93), (-58, -97), (-8, -91), (44, -93), (84, -84), (98, -64), (78, -46), (40, -41), (-8, -46), (-58, -44), (-90, -32), (-97, -12), (-76, 4), (-34, 5), (10, 2), (54, 0), (88, 10), (99, 34), (86, 56), (66, 72), (52, 82)]
LAGO = (-40.0, 88.0, 46.0, 26.0)       # centro e raios
SX, SZ0, SZ1 = -128.0, -70.0, -8.0     # rampa de esqui: x, topo e lábio
SALTO_Y0, SALTO_Y1 = 45.6, 24.0


def _suave(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


EIXO = kn.curva(ESTRADA, 2.5)
COMP = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(EIXO, axis=0), axis=1))])
TOTAL = float(COMP[-1])
_u = np.clip((COMP - 16) / (TOTAL - 16 - 34), 0, 1)
COTA = TOPO + (1.2 - TOPO) * (0.82 * _u + 0.18 * _suave(0, 1, _u))


def esqui(z):
    """Altura da pista de esqui: desce firme e levanta um pouco no lábio."""
    u = np.clip((np.asarray(z, float) - SZ0) / (SZ1 - SZ0), 0, 1)
    return SALTO_Y0 + (SALTO_Y1 - SALTO_Y0) * (1 - (1 - np.clip(u * 1.04, 0, 1)) ** 1.35) + 1.6 * _suave(0.84, 1.0, u)


def queda(z):
    """Encosta de pouso, abaixo do lábio."""
    u = np.clip((np.asarray(z, float) - SZ1) / 84.0, 0, 1)
    return 1.0 + 17.5 * (1 - u) ** 1.25


def altura(x, z):
    x, z = np.atleast_1d(np.asarray(x, float)), np.atleast_1d(np.asarray(z, float))
    d2 = (x[:, None] - EIXO[None, ::3, 0]) ** 2 + (z[:, None] - EIXO[None, ::3, 1]) ** 2
    w = 1 / (d2 + 30) ** 1.6
    h = (w * COTA[None, ::3]).sum(1) / w.sum(1)
    full = (x[:, None] - EIXO[None, :, 0]) ** 2 + (z[:, None] - EIXO[None, :, 1]) ** 2
    i = full.argmin(1)
    d = np.sqrt(full[np.arange(len(x)), i])
    solto = _suave(9, 26, d)
    ondas = np.array([_ruido(a * 0.42, b * 0.42) for a, b in zip(x, z)]) - 0.5
    h = h + solto * (ondas * 7.0)
    # Cristas no contorno.
    h += 15 * _suave(LZ - 30, LZ + 6, -z) + 12 * _suave(LX - 26, LX + 8, x) * _suave(60, -20, z) + 9 * _suave(LX - 12, LX + 8, -x)
    # Lago.
    r = np.sqrt(((x - LAGO[0]) / LAGO[2]) ** 2 + ((z - LAGO[1]) / LAGO[3]) ** 2)
    h = h * _suave(1.08, 2.0, r) + 0.35 * (1 - _suave(1.08, 2.0, r))
    h = h * _suave(0.94, 1.08, r) - 1.3 * (1 - _suave(0.94, 1.08, r))
    # Largo da vila, quase plano.
    v = 1 - _suave(31, 50, np.hypot(x - 54, z - 88))
    h = h * (1 - v) + (0.8 + 0.16 * ondas) * v
    # Rampa de esqui e pouso.
    dx = np.abs(x - SX)
    pista = np.where(z < SZ1, esqui(z) - 1.4 - 3.4 * _suave(SZ0 + 6, SZ1 - 14, z), queda(z))
    m = (1 - _suave(10, 34, dx)) * _suave(SZ0 - 4, SZ0 + 8, z)
    h = h * (1 - m) + pista * m
    # A pista passa por cima do terreno nivelado.
    e = _suave(9.5, 24, d)
    return (COTA[i] - 0.4) * (1 - e) + h * e


def _malha(c, xs, zs, colide=True, pula=None, baixa=0.0):
    X, Z = np.meshgrid(xs, zs)
    f = lambda a, b: altura(a.ravel(), b.ravel())
    H = f(X, Z)
    e = 1.0
    N = np.stack([f(X - e, Z) - f(X + e, Z), np.full(H.shape, 2 * e), f(X, Z - e) - f(X, Z + e)], 1)
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    P = np.stack([X.ravel(), H - baixa, Z.ravel()], 1)
    n, I = len(xs), []
    for j in range(len(zs) - 1):
        for i in range(n - 1):
            a = j * n + i
            if pula and pula(P[a], P[a + n + 1]):
                continue
            I += [(a, a + n, a + 1), (a + 1, a + n, a + n + 1)]
    tom = np.array([0.90 + 0.12 * _ruido(a * 0.9, b * 0.9) for a, b in zip(P[:, 0], P[:, 2])])[:, None]
    C = np.clip(NEVE * tom, 0, 1)
    # Barranco vira rocha, escolhida por quadra para a borda não ficar serrilhada.
    I = np.array(I)
    giz = np.array([_ruido(a * 2.1, b * 2.1) for a, b in P[I[::2, 0]][:, [0, 2]]]) * 0.16
    roc = np.repeat((N[I[::2]].mean(1)[:, 1] + N[I[1::2]].mean(1)[:, 1]) / 2 + giz < 0.76, 2)
    c.b.add(P, N, c.b._uv(P, (1, 0, 0), (0, 0, 1), "neve"), I[~roc].tolist(), "neve", C)
    if colide:                                                # pedras soltas quebram a borda do paredão
        r, q = np.random.default_rng(9), roc[::2]
        borda = [j for j in range(1, len(q)) if q[j] != q[j - 1]]
        for j in r.permutation(borda)[:90]:
            p = P[I[2 * j][0]]
            if abs(p[0] - SX) > 9 and kn.dist_eixo(EIXO, p[0], p[2]) > 10:
                s = r.uniform(0.9, 2.3)
                kn.pedregulho(c, p[0], p[1] - 0.1, p[2], s * 1.3, s * 0.8, s, r.uniform(0, 180), tuple(ROCHA * 0.95), colide=s > 1.5, neve=True)
    if roc.any():
        c.b.uv_escala = 2.2
        c.b.crua(P, I[roc].tolist(), "rocha", np.clip(ROCHA * (0.72 + 0.3 * tom), 0, 1), suave=True)
        c.b.uv_escala = 1.0
    if colide:
        c.triangulos(P, I.tolist(), "snow")


def relevo(c):
    _malha(c, np.arange(-LX - 9.37, LX + 9.1, PASSO), np.arange(-LZ - 9.37, LZ + 9.1, PASSO))
    # Fora do limite a encosta continua, grossa e sem colisão.
    a, b = LX + 4, LZ + 4
    for xs, zs in ((np.linspace(-330, 330, 34), np.linspace(-300, -b, 9)), (np.linspace(-330, 330, 34), np.linspace(b, 300, 9)),
                   (np.linspace(-330, -a, 10), np.linspace(-b, b, 15)), (np.linspace(a, 330, 10), np.linspace(-b, b, 15))):
        _malha(c, xs, zs, False, None, 1.0)


def _normais():
    d = np.gradient(EIXO, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    return d, np.stack([-d[:, 1], d[:, 0]], 1)


def ponto_estrada(s, lado=0.0):
    """(x, y, z, rumo) a s metros do início, deslocado para o lado."""
    d, n = _normais()
    i = int(np.clip(np.searchsorted(COMP, s), 0, len(COMP) - 1))
    p = EIXO[i] + n[i] * lado
    return float(p[0]), float(COTA[i]), float(p[1]), math.degrees(math.atan2(-d[i][0], -d[i][1]))


def curvatura():
    d, _ = _normais()
    a = np.unwrap(np.arctan2(d[:, 1], d[:, 0]))
    return np.gradient(a) / 2.5


def tom_neve(x, z):
    """Cor da neve do relevo em cada ponto; toda neve do chão usa esta para não haver emenda."""
    return np.clip(NEVE * (0.90 + 0.12 * _ruido(x * 0.9, z * 0.9)), 0, 1)


def _ponta_nevada(c, o, cota, lado, frente):
    """Neve que cobre a ponta do asfalto e desce até o relevo, com colisão igual ao desenho."""
    r = np.random.default_rng(4)
    ts, vs = np.linspace(-LARG - 4.4, LARG + 4.4, 19), np.array([0.0, 0.25, 1.2, 2.5, 4.0, 5.6])
    P = []
    for j, v in enumerate(vs):
        for k_, t in enumerate(ts):
            dentro = abs(t) < LARG + 0.3
            f = v if j else (r.uniform(-2.6, -0.5) if dentro else -0.4)   # borda rasgada sobre a pista
            q = o + lado * t + frente * f
            chao = float(np.ravel(altura(q[0], q[1]))[0]) - (0.06 if j == len(vs) - 1 or k_ in (0, len(ts) - 1) else -0.02)
            w = (1 - _suave(0.25, 5.6, f)) * (1 - _suave(LARG, LARG + 4.4, abs(t)))
            P.append((q[0], chao + (cota + 0.022 - chao) * w if j else (cota + 0.022 if dentro else chao + (cota - chao) * w), q[1]))
    m, I = len(ts), []
    for j in range(len(vs) - 1):
        for k_ in range(m - 1):
            a = j * m + k_
            I += [(a, a + m, a + 1), (a + 1, a + m, a + m + 1)]
    P = np.array(P)
    nf = np.cross(P[I[0][1]] - P[I[0][0]], P[I[0][2]] - P[I[0][0]])
    if nf[1] < 0:
        I = [t[::-1] for t in I]
    c.b.crua(P, I, "neve", np.array([tom_neve(a, b) for a, _, b in P]), suave=True)
    c.triangulos(P, I, "snow")


def _monte(c, s, n, altos):
    """Monte do limpa-neve ao lado da pista. A última fileira usa a normal do relevo: sem emenda de luz."""
    ts = np.array([LARG, LARG + 0.45, LARG + 0.9, LARG + 1.7, LARG + 2.9, LARG + 4.4])
    ys = np.array([0.0, 0.40, 0.60, 0.58, 0.05, -0.75])
    P, N, I, m = [], [], [], len(ts)
    for i in range(len(EIXO)):
        y = np.where(ys > 0, ys * altos[i], ys)
        g = np.gradient(y, ts)
        for k_ in range(m):
            x, z = EIXO[i] + n[i] * s * ts[k_]
            P.append((x, COTA[i] + y[k_], z))
            if k_ < m - 2:
                N.append((-g[k_] * n[i][0] * s, 1.0, -g[k_] * n[i][1] * s))
            else:
                e = [float(np.ravel(altura(x + a, z + b))[0]) for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1))]
                N.append(((e[0] - e[1]) / 2, 1.0, (e[2] - e[3]) / 2))
    for i in range(1, len(EIXO)):
        for k_ in range(m - 1):
            a, b = (i - 1) * m + k_, i * m + k_
            I += [(a, a + 1, b), (b, a + 1, b + 1)]
    P, N = np.array(P), np.array(N)
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    nf = np.cross(P[I[0][1]] - P[I[0][0]], P[I[0][2]] - P[I[0][0]])
    if nf[1] < 0:
        I = [t[::-1] for t in I]
    c.b.add(P, N, c.b._uv(P, (1, 0, 0), (0, 0, 1), "neve"), I, "neve", np.array([tom_neve(a, b) for a, _, b in P]))
    c.triangulos(P, I, "snow")


def estrada(c):
    d, n = _normais()
    kk = np.convolve(curvatura(), np.ones(7) / 7, "same")
    gelo = np.zeros(len(EIXO), bool)
    for s0, s1 in ((330, 348), (468, 484), (610, 630)):       # placas de gelo na pista
        gelo |= (COMP > s0) & (COMP < s1)
    monte = np.array([0.78 + 0.55 * _ruido(s * 0.7, lado) for s, lado in zip(COMP, COMP * 0)])
    ponta = np.clip(np.minimum(COMP, TOTAL - COMP) / 9.0, 0.0, 1)
    def faixa(a, ya, b, yb, camada, cc, sup, onde=None, seg=2, y=0.0):
        P, U, N, C = [], [], [], []
        for i in range(len(EIXO)):
            for q in range(seg + 1):
                t = a + (b - a) * q / seg
                v = EIXO[i] + n[i] * t
                alt = ya + (yb - ya) * q / seg
                P.append((v[0], COTA[i] + alt + y, v[1]))
                U.append((COMP[i] / 4, t / 4))
                nn = np.array([-(yb - ya) * n[i][0], b - a, -(yb - ya) * n[i][1]])
                N.append(nn / np.linalg.norm(nn) * (1 if b > a else -1))
                C.append(tom_neve(v[0], v[1]) * cc if camada == "neve" else np.array(cc) * (0.95 + 0.05 * math.sin(COMP[i] * 0.21)))
        I = []
        for i in range(1, len(EIXO)):
            if onde is not None and not onde[i]:
                continue
            for q in range(seg):
                A, B = (i - 1) * (seg + 1) + q, i * (seg + 1) + q
                I += [(A, A + 1, B), (B, A + 1, B + 1)]
        P = np.array(P)
        nf = np.cross(P[I[0][1]] - P[I[0][0]], P[I[0][2]] - P[I[0][0]])
        if nf[1] < 0:
            I = [t[::-1] for t in I]
        N = np.array(N)
        N[N[:, 1] < 0] *= -1
        c.b.add(P, N, U, I, camada, np.clip(np.array(C), 0, 1), 0.55 if camada == "gelo" else 0.0)
        if sup:
            c.triangulos(P, I, sup)
    faixa(-LARG, 0, LARG, 0, "asfalto", (0.80, 0.84, 0.92), "asphalt", ~gelo, 4)
    faixa(-LARG, 0, LARG, 0, "gelo", (0.86, 0.96, 1.0), "ice", gelo, 4)
    for s in (-1, 1):
        faixa(s * (LARG - 0.6), 0.015, s * (LARG + 0.1), 0.03, "neve", 0.98, None)          # neve invadindo a pista
        _monte(c, s, n, monte * ponta)
        faixa(s * (LARG * 0.42) - 0.3, 0.012, s * (LARG * 0.42) + 0.3, 0.012, "asfalto", (0.55, 0.57, 0.62), None, ~gelo)   # rodeiras
    faixa(-0.07, 0.016, 0.07, 0.016, "liso", (0.95, 0.72, 0.16), None, (~gelo) & ((COMP % 7) < 3.4), 1)
    # Guard-rail e setas por fora das curvas fechadas.
    for i in range(4, len(EIXO) - 4, 2):
        if abs(kk[i]) > 0.020:
            s = -1 if kk[i] > 0 else 1
            a, b = EIXO[i] + n[i] * s * (LARG + 0.55), EIXO[min(i + 2, len(EIXO) - 1)] + n[min(i + 2, len(EIXO) - 1)] * s * (LARG + 0.55)
            m, L = (a + b) / 2, float(np.linalg.norm(b - a))
            with c.em(m[0], (COTA[i] + COTA[min(i + 2, len(EIXO) - 1)]) / 2, m[1], ry=-math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))):
                c.d.caixa(-L / 2 - 0.05, 0.62, -0.04, L / 2 + 0.05, 0.94, 0.04, "metal", "#c9ced2", b=0.02)
                c.d.caixa(-0.06, 0.0, -0.05, 0.06, 0.9, 0.05, "metal", "#7a8288", sem="d")
                c.colisor(-L / 2, 0.2, -0.05, L / 2, 0.95, 0.05, "metal")
            if i % 8 == 0:
                x, y, z, rumo = ponto_estrada(COMP[max(i - 4, 0)], s * (LARG + 1.6))
                k.placa_rua(c, "curva", x, z, rumo + 180, y=y + 0.4, w=0.7, h=0.7, alt=1.5)
    for i, s in ((0, -1), (len(EIXO) - 1, 1)):
        _ponta_nevada(c, EIXO[i], COTA[i], n[i], d[i] / np.linalg.norm(d[i]) * s)
    return gelo


def lago(c):
    """Duas chapas de gelo e um canal de água aberta entre elas."""
    cx, cz, rx, rz = LAGO
    a = np.linspace(0, 2 * math.pi, 73)[:-1]
    E = np.stack([cx + np.cos(a) * rx * 1.05, cz + np.sin(a) * rz * 1.05], 1)
    r = np.random.default_rng(5)
    xs = np.linspace(cx - rx * 1.05, cx + rx * 1.05, 25)
    norte = [(x, 81.0 + r.uniform(-1.3, 1.0)) for x in xs]
    sul = [(x, 95.0 + r.uniform(-1.0, 1.3)) for x in xs]
    for borda, s in ((norte, -1), (sul, 1)):
        for (x0, z0), (x1, z1) in zip(borda, borda[1:]):
            f = lambda x: cz + s * rz * 1.05 * math.sqrt(max(0.0, 1 - ((x - cx) / (rx * 1.05)) ** 2))
            zz0, zz1 = f(x0), f(x1)
            if (zz0 - z0) * s < 0.5 and (zz1 - z1) * s < 0.5:
                continue
            zz0, zz1 = (max(zz0, z0 + 0.2), max(zz1, z1 + 0.2)) if s > 0 else (min(zz0, z0 - 0.2), min(zz1, z1 - 0.2))
            q = [(x0, 0, z0), (x1, 0, z1), (x1, 0, zz1), (x0, 0, zz0)]
            c.b.quad(*(q[::-1] if s < 0 else q), "gelo", (0.86, 0.95, 1.0), 0.75)
            b = [(x0, 0, z0), (x1, 0, z1), (x1, -0.6, z1), (x0, -0.6, z0)]
            c.b.quad(*(b[::-1] if s < 0 else b), "gelo", (0.60, 0.86, 1.0), 0.6)
            c.convexo([(p[0], y, p[2]) for p in q for y in (0, -0.35)], "ice")
    c.b.quad((cx - rx * 1.05, -0.32, 79), (cx + rx * 1.05, -0.32, 79), (cx + rx * 1.05, -0.32, 97), (cx - rx * 1.05, -0.32, 97), "liso", (0.13, 0.36, 0.46), 0.92, div=8.0)
    c.colisor(cx - rx, -2.2, 79, cx + rx, -0.95, 97, "water")
    # Riscos de patins, montes de neve e balizas.
    for i in range(20):
        p = (cx + r.uniform(-24, 24), r.uniform(66, 78) if i % 2 else r.uniform(98, 108))
        t = np.linspace(0, r.uniform(1.5, 4.5), 9)
        R, f = r.uniform(1.5, 4), r.uniform(0, 6.28)
        c.d.tubo([(p[0] + math.cos(v + f) * R, 0.0, p[1] + math.sin(v + f) * R * 0.5) for v in t], 0.012, 3, "liso", "#f6fbff")


def bloco_gelo(c, x, z, raio, alto, seed, neve=True):
    """Placa de gelo boiando: polígono com topo de neve."""
    r = np.random.default_rng(seed)
    n = 8
    a = np.linspace(0, 2 * math.pi, n + 1)[:-1] + r.uniform(0, 0.6)
    q = r.uniform(0.86, 1.06, n) * raio
    T = [(x + math.cos(t) * k_, alto, z + math.sin(t) * k_) for t, k_ in zip(a, q)]
    B = [(x + math.cos(t) * k_ * 1.08, -1.0, z + math.sin(t) * k_ * 1.08) for t, k_ in zip(a, q)]
    for i in range(n):
        j = (i + 1) % n
        c.b.quad(T[i], T[j], B[j], B[i], "gelo", (0.66, 0.90, 1.0), 0.5)
    P = [(x, alto + 0.03, z)] + [(x + (p[0] - x) * 0.93, alto + 0.03, z + (p[2] - z) * 0.93) for p in T]
    c.b.crua(P, [(0, (i + 1) % n + 1, i + 1) for i in range(n)], "neve", (0.90, 0.92, 0.94))
    c.b.crua([(x, alto, z)] + T, [(0, (i + 1) % n + 1, i + 1) for i in range(n)], "gelo", (0.8, 0.95, 1.0), 0.5)
    c.convexo(T + B, "snow" if neve else "ice")


def limites(c):
    x, z = LX, LZ
    for a in ((x, -5, -z - 4, x + 4, 110, z + 4), (-x - 4, -5, -z - 4, -x, 110, z + 4), (-x, -5, z, x, 110, z + 4), (-x, -5, -z - 4, x, 110, -z)):
        c.colisor(*a, "limite")


def montar(c):
    relevo(c)
    estrada(c)
    lago(c)
    limites(c)
