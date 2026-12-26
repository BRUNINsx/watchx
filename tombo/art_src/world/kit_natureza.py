"""Rochas, paredões, chapadas e estradas de terra dos mapas abertos."""
import math

import numpy as np

from geo import Malha, cor
from vila_chao import _ruido

_BASES = {}


def _icosfera(sub):
    if sub in _BASES:
        return _BASES[sub]
    f = (1 + 5 ** 0.5) / 2
    V = [np.array(v, float) / math.hypot(1, f) for v in ((-1, f, 0), (1, f, 0), (-1, -f, 0), (1, -f, 0), (0, -1, f), (0, 1, f), (0, -1, -f), (0, 1, -f), (f, 0, -1), (f, 0, 1), (-f, 0, -1), (-f, 0, 1))]
    F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(sub):
        meio, G = {}, []

        def m(a, b):
            q = (min(a, b), max(a, b))
            if q not in meio:
                p = V[a] + V[b]
                V.append(p / np.linalg.norm(p))
                meio[q] = len(V) - 1
            return meio[q]
        for a, b, c in F:
            x, y, z = m(a, b), m(b, c), m(c, a)
            G += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        F = G
    _BASES[sub] = (np.array(V), np.array(F))
    return _BASES[sub]


def pedregulho(c, x, y, z, sx, sy, sz, yaw=0.0, tom=(1, 0.86, 0.72), camada="rocha", colide=True, sub=1, neve=False, sup="concrete"):
    """Rocha facetada com topo mais claro; colisor convexo dos próprios vértices."""
    V, F = _icosfera(sub)
    r = c.r
    f = 1 + r.uniform(-0.17, 0.17, len(V))
    P = V * f[:, None]
    P[:, 1] = np.maximum(P[:, 1], -0.45)
    P = P * np.array([sx, sy, sz])
    with c.em(x, y, z, ry=yaw):
        base = cor(tom) if not isinstance(tom, tuple) else np.array(tom, float)
        luz = 0.72 + 0.28 * np.clip(V[:, 1:2] * 0.8 + 0.5, 0, 1)
        C = np.clip(base * luz * r.uniform(0.92, 1.05), 0, 1)
        c.b.uv_escala = 1.8
        c.b.crua(P, F, camada, C, suave=False)
        c.b.uv_escala = 1.0
        if neve:                                   # capuz de neve no topo
            T = [t for t in F if V[t][:, 1].mean() > 0.45]
            c.b.crua(P * np.array([1.04, 1.05, 1.04]) + np.array([0, 0.04, 0]), T, "neve", 1.0, suave=True)
        if colide:
            c.convexo([tuple(p) for p in P], sup)


def chapada(m, x, z, rx, rz, h, seed, tom=(1.0, 0.80, 0.64), base=-3.0, n=22, topo=None):
    """Morro de topo plano com paredão em camadas e saia de detritos. Só visual."""
    r = np.random.default_rng(seed)
    a = np.linspace(0, 2 * math.pi, n + 1)[:-1]
    f = 1 + r.uniform(-0.13, 0.13, n) + 0.10 * np.sin(a * 3 + seed) + 0.06 * np.sin(a * 7 + seed)
    perfil = [(1.45, 0.0, 0.92), (1.12, 0.30, 0.95), (1.04, 0.36, 0.70), (1.02, 0.66, 1.0), (0.965, 0.68, 0.74), (0.95, 0.985, 1.0), (0.90, 1.0, 0.95), (0.0, 1.03, 0.92)]
    P, C, I = [], [], []
    t = np.array(tom)
    for q, y, luz in perfil:
        jit = 1 + r.uniform(-0.02, 0.02, n)
        for i in range(n):
            P.append((x + math.cos(a[i]) * rx * f[i] * q * jit[i], base + h * y, z + math.sin(a[i]) * rz * f[i] * q * jit[i]))
            C.append(np.clip(t * luz, 0, 1) if topo is None or y < 0.98 else np.array(topo))
    for j in range(len(perfil) - 1):
        for i in range(n):
            p, q = j * n + i, j * n + (i + 1) % n
            I += [(p, p + n, q), (q, p + n, q + n)]
    m.uv_escala = 3.4
    m.crua(P, I, "rocha", np.array(C), suave=False)
    m.uv_escala = 1.0


def trilha(c, pts, larg, camada="terra", tom=(1.0, 0.86, 0.74), y=0.02, passo=4.0, altura=None, borda=None, sup=None):
    """Faixa de estrada seguindo a curva suave que passa por pts [(x, z)...].
    Devolve os pontos do eixo."""
    eixo = curva(pts, passo)
    d = np.gradient(eixo, axis=0)
    d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(eixo, axis=0), axis=1))])
    r, h = np.random.default_rng(len(pts)), altura or (lambda x, z: 0.0)

    def faixa(a, b, cam, cc, yy, jit=0.0):
        P, U, I, N, C = [], [], [], [], []
        esc = 3.0 if cam != "asfalto" else 4.0
        for i, p in enumerate(eixo):
            for k in range(4):
                q = a + (b - a) * k / 3 + (r.uniform(-jit, jit) if k in (0, 3) else 0)
                v = p + n[i] * q
                P.append((v[0], h(v[0], v[1]) + yy, v[1]))
                U.append((comp[i] / esc, q / esc))
                N.append((0, 1, 0))
                C.append(np.array(cc) * (1.0 if k in (0, 3) else 0.93) * (0.97 + 0.04 * math.sin(comp[i] * 0.3)))
            if i:
                for k in range(3):
                    A, B = (i - 1) * 4 + k, i * 4 + k
                    I += [(A, A + 1, B), (B, A + 1, B + 1)]
        P = np.array(P)
        nf = np.cross(P[I[0][1]] - P[I[0][0]], P[I[0][2]] - P[I[0][0]])
        if nf[1] < 0:
            I = [t[::-1] for t in I]
        c.b.add(P, N, U, I, cam, np.clip(np.array(C), 0, 1))
        if sup:
            c.triangulos(P, I, sup)
    faixa(-larg / 2, larg / 2, camada, tom, y, larg * 0.05)
    if borda:
        for s in (-1, 1):                              # sulcos de pneu
            faixa(s * larg * 0.21 - 0.28, s * larg * 0.21 + 0.28, camada, borda, y + 0.012)
    return eixo


def curva(pts, passo=4.0):
    """Catmull-Rom reamostrada a cada `passo` metros."""
    p = np.array([pts[0]] + list(pts) + [pts[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        a, b, e, f = p[i - 1], p[i], p[i + 1], p[i + 2]
        for t in np.linspace(0, 1, 24, endpoint=False):
            out.append(0.5 * (2 * b + (e - a) * t + (2 * a - 5 * b + 4 * e - f) * t * t + (3 * b - a - 3 * e + f) * t ** 3))
    out = np.array(out + [p[-1]])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    s = np.linspace(0, L[-1], max(2, int(L[-1] / passo) + 1))
    return np.stack([np.interp(s, L, out[:, k]) for k in range(out.shape[1])], 1)


def dist_eixo(eixo, x, z):
    return float(np.sqrt(((eixo[:, :2] - (x, z)) ** 2).sum(1).min()))
