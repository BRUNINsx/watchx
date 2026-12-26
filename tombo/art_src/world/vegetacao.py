"""Plantas em malha única (sem transparência). O brilho do vértice guarda quanto
a ponta balança com o vento; o shader de folhagem lê isso."""
import math

import numpy as np

from geo import Malha, cor

UP = np.array([0, 1.0, 0])


def _folhas(m, cen, raio, n, tam, c0, c1, r, achata=0.8, base=0.0):
    """Folhas em losango na superfície de uma bola, com normal da bola (volume macio)."""
    P, N, I, C, B = [], [], [], [], []
    for i in range(n):
        y = 1 - 2 * (i + 0.5) / n
        a = i * 2.39996 + r.uniform(-0.3, 0.3)
        q = math.sqrt(max(1 - y * y, 0))
        nrm = np.array([q * math.cos(a), y, q * math.sin(a)])
        p = cen + nrm * np.array([1, achata, 1]) * raio * r.uniform(0.86, 1.08)
        t = np.cross(nrm, r.normal(size=3))
        t /= np.linalg.norm(t)
        t = t + nrm * r.uniform(-0.1, 0.75) - UP * 0.25
        t /= np.linalg.norm(t)
        s = np.cross(nrm, t)
        s /= np.linalg.norm(s)
        l = tam * r.uniform(0.75, 1.25)
        k = len(P)
        P += [p - t * l * 0.5, p + s * l * 0.34, p + t * l * 0.6, p - s * l * 0.34]
        luz = np.clip(0.5 + 0.55 * nrm[1] + r.uniform(-0.18, 0.18), 0, 1)
        c = c0 * (1 - luz) + c1 * luz
        C += [c * 0.86, c, c * 1.1, c]
        N += [nrm * 0.8 + UP * 0.25] * 4
        B += [0.5, 0.8, 1.0, 0.8]
        I += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    _bruto(m, P, N, C, B, I)


def _bruto(m, P, N, C, B, I):
    P, N = np.array(P, float), np.array(N, float)
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    m.add(P, N, np.zeros((len(P), 2)), I, "liso", np.clip(np.array(C), 0, 1))
    p = list(m.partes[-1])
    p[4] = np.array(B, np.float32)
    m.partes[-1] = tuple(p)


def _tronco(m, pts, raios, c):
    pts = np.array(pts, float)
    for a, b, ra, rb in zip(pts, pts[1:], raios, raios[1:]):
        d = b - a
        L = np.linalg.norm(d)
        d /= L
        x = np.cross(d, [0, 0, 1.0] if abs(d[2]) < 0.9 else [1.0, 0, 0])
        x /= np.linalg.norm(x)
        z = np.cross(x, d)
        P, N, I = [], [], []
        for k in range(7):
            an = 2 * math.pi * k / 6
            n = x * math.cos(an) + z * math.sin(an)
            P += [a + n * ra, b + n * rb]
            N += [n, n]
        for k in range(6):
            i = k * 2
            I += [(i, i + 1, i + 2), (i + 2, i + 1, i + 3)]
        _bruto(m, P, N, [cor(c)] * len(P), [0.0] * len(P), [t[::-1] for t in I])


def arvore(m, seed, c0, c1, h=5.6, copa=2.2, miolo="#1f3d1c", folhas=62, tronco="#6d5640"):
    r = np.random.default_rng(seed)
    topo = np.array([r.uniform(-0.3, 0.3), h * 0.5, r.uniform(-0.3, 0.3)])
    _tronco(m, [(0, -0.2, 0), (0.05, h * 0.25, 0.03), topo], [0.26, 0.19, 0.15], tronco)
    bolas = [(topo + np.array([0, copa * 0.75, 0]), copa * 0.72)]
    for k in range(5):
        a = k * 2 * math.pi / 5 + r.uniform(-0.3, 0.3)
        p = topo + np.array([math.cos(a) * copa * 0.72, copa * r.uniform(0.12, 0.42), math.sin(a) * copa * 0.72])
        bolas.append((p, copa * r.uniform(0.46, 0.6)))
        _tronco(m, [topo - UP * 0.3, p], [0.10, 0.05], tronco)
    for k in range(3):                                      # andar de cima: copa em cúpula, não em prato
        a = k * 2 * math.pi / 3 + 0.5
        bolas.append((topo + np.array([math.cos(a) * copa * 0.42, copa * r.uniform(0.95, 1.2), math.sin(a) * copa * 0.42]), copa * r.uniform(0.40, 0.5)))
    baixo = min(p[1] - ra for p, ra in bolas)
    for p, ra in bolas:
        a = Malha()
        a.bola(ra * 0.86, 8, 5)
        q = a.partes[0]
        P = q[0] * np.array([1, 0.92, 1]) + p
        k = np.clip((q[1][:, 1:2] + 0.6) * 0.6, 0, 1)
        _bruto(m, P, q[1], cor(miolo) * (1 - k * 0.7) + cor(c0) * k * 0.7, [0.3] * len(P), q[6])
        _folhas(m, p, ra, folhas, 0.61, cor(c0), cor(c1), r)


def mangueira(m):
    arvore(m, 3, "#2c5a22", "#7fae3a")


def ipe(m):
    arvore(m, 5, "#c98a0c", "#ffd83a", h=5.2, copa=1.9, miolo="#8a6410", tronco="#75634f")


def sibipiruna(m):
    arvore(m, 9, "#3a6b28", "#a3c24a", h=6.6, copa=2.5, folhas=64)


def coqueiro(m):
    r = np.random.default_rng(4)
    pts = [(0, -0.3, 0), (0.12, 1.6, 0), (0.42, 3.4, 0.05), (0.9, 5.2, 0.1), (1.45, 6.8, 0.12)]
    _tronco(m, pts, [0.21, 0.16, 0.135, 0.12, 0.11], "#8d7a63")
    topo = np.array(pts[-1], float)
    for k in range(3):
        a = k * 2.1
        q = Malha()
        q.bola(0.16, 7, 5)
        p = q.partes[0]
        _bruto(m, p[0] + topo + np.array([math.cos(a) * 0.2, -0.12, math.sin(a) * 0.2]), p[1], [cor("#6d8a35")] * len(p[0]), [0.0] * len(p[0]), p[6])
    for k in range(13):
        a = k * 2.39996
        sobe = r.uniform(0.15, 0.95)
        L = r.uniform(2.3, 2.9)
        dr = np.array([math.cos(a), 0, math.sin(a)])
        lado = np.array([-dr[2], 0, dr[0]])
        n, espinha = 9, []
        for i in range(n + 1):
            t = i / n
            espinha.append(topo + dr * L * t * (1 - 0.12 * t) + UP * (sobe * L * t * 0.75 - L * t * t * (0.55 + 0.35 * sobe)))
        P, N, C, B, I = [], [], [], [], []
        for i in range(n):
            t = (i + 0.5) / n
            lf = 0.78 * math.sin(math.pi * min(t * 0.92 + 0.12, 1.0)) + 0.08
            a0, a1 = espinha[i], espinha[i + 1]
            for s in (-1, 1):
                ponta = (a0 + a1) / 2 + lado * s * lf + (a1 - a0) * 0.9 - UP * lf * 0.42
                q = len(P)
                P += [a0, a1, ponta]
                nn = UP * 0.9 + lado * s * 0.35
                N += [nn, nn, nn]
                c = cor("#4d7f2a") * r.uniform(0.85, 1.12)
                C += [c * 0.85, c, c * np.array([1.35, 1.25, 1.0])]
                B += [t * 0.8, t * 0.9, 0.3 + t]
                I.append((q, q + 1, q + 2))
        _bruto(m, P, N, C, B, I)


def arbusto(m):
    r = np.random.default_rng(8)
    for p, ra in (((0, 0.38, 0), 0.5), ((0.42, 0.3, 0.12), 0.36), ((-0.36, 0.28, 0.2), 0.36), ((0.05, 0.28, -0.38), 0.34)):
        a = Malha()
        a.bola(ra * 0.85, 7, 4)
        q = a.partes[0]
        _bruto(m, q[0] + np.array(p), q[1], [cor("#274a1e")] * len(q[0]), [0.2] * len(q[0]), q[6])
        _folhas(m, np.array(p), ra, 22, 0.34, cor("#2f6224"), cor("#8dbb45"), r, 0.9)


def primavera(m):
    """Buganvília: moita florida cor-de-rosa."""
    r = np.random.default_rng(18)
    for p, ra in (((0, 0.5, 0), 0.55), ((0.5, 0.35, 0.1), 0.4), ((-0.45, 0.32, 0.12), 0.42), ((0.1, 0.9, -0.1), 0.36)):
        a = Malha()
        a.bola(ra * 0.85, 7, 4)
        q = a.partes[0]
        _bruto(m, q[0] + np.array(p), q[1], [cor("#3b5a26")] * len(q[0]), [0.2] * len(q[0]), q[6])
        _folhas(m, np.array(p), ra, 24, 0.32, cor("#a81f66"), cor("#ff6fb0"), r, 0.9)


def capim(m):
    r = np.random.default_rng(2)
    P, N, C, B, I = [], [], [], [], []
    for k in range(18):
        a, d = r.uniform(0, 6.28), r.uniform(0, 0.32)
        base = np.array([math.cos(a) * d, 0, math.sin(a) * d])
        s = np.array([-math.sin(a), 0, math.cos(a)]) * 0.028
        h = r.uniform(0.28, 0.6)
        ponta = base + np.array([math.cos(a), 0, math.sin(a)]) * h * 0.45 + UP * h
        q = len(P)
        P += [base - s, base + s, ponta]
        N += [UP] * 3
        c = cor("#6f9a3a") * r.uniform(0.8, 1.15)
        C += [c * 0.6, c * 0.6, c * 1.15]
        B += [0, 0, 1]
        I.append((q, q + 1, q + 2))
    _bruto(m, P, N, C, B, I)


TODAS = {f.__name__: f for f in (mangueira, ipe, sibipiruna, coqueiro, arbusto, primavera, capim)}


def malhas():
    import vegetacao2
    for nome, f in {**TODAS, **vegetacao2.NOVAS}.items():
        m = Malha()
        f(m)
        yield nome, m.juntar()
