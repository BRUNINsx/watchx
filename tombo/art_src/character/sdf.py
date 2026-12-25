"""Modelagem por campo de distância (SDF): volumes que se fundem de forma orgânica.

Cada forma é uma função P(N,3) -> distância (N). `malha` transforma o campo em
polígonos (surface nets) e projeta os vértices na superfície exata.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator


def v(*a):
    return np.array(a, dtype=float)


def rot(rx=0, ry=0, rz=0):
    """Matriz de rotação em graus (X, depois Y, depois Z)."""
    rx, ry, rz = np.radians([rx, ry, rz])
    cx, sx, cy, sy, cz, sz = np.cos(rx), np.sin(rx), np.cos(ry), np.sin(ry), np.cos(rz), np.sin(rz)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Z @ Y @ X


# --- Primitivas ---------------------------------------------------------------

def esfera(c, r):
    c = v(*c)
    return lambda P: np.linalg.norm(P - c, axis=1) - r


def elipsoide(c, r, R=None):
    c, r = v(*c), v(*r)

    def f(P):
        q = P - c
        if R is not None:
            q = q @ R
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -r.min())
    return f


def cone(a, b, ra, rb, achata=None):
    """Cápsula com raio variando de ra a rb. `achata`=(eixo, fator) espreme numa direção."""
    a, b = v(*a), v(*b)

    def f(P):
        Q, A, B = P, a, b
        if achata is not None:
            e = v(*achata[0])
            e = e / np.linalg.norm(e)
            s = 1.0 / achata[1] - 1.0
            Q = P + ((P - a) @ e)[:, None] * e * s
            B = b + ((b - a) @ e) * e * s
        ab = B - A
        t = np.clip(((Q - A) @ ab) / (ab @ ab), 0, 1)
        d = np.linalg.norm(Q - (A + t[:, None] * ab), axis=1) - (ra + (rb - ra) * t)
        return d if achata is None else d * min(1.0, achata[1])
    return f


def caixa(c, meia, r=0.0, R=None):
    c, meia = v(*c), v(*meia)

    def f(P):
        q = P - c
        if R is not None:
            q = q @ R
        q = np.abs(q) - (meia - r)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r
    return f


def toro(c, raio, r, R=None, esc=(1, 1, 1)):
    """Anel no plano XY local."""
    c, esc = v(*c), v(*esc)

    def f(P):
        q = P - c
        if R is not None:
            q = q @ R
        q = q / esc
        a = np.hypot(q[:, 0], q[:, 1]) - raio
        return (np.hypot(a, q[:, 2]) - r) * esc.min()
    return f


def tubo(pts, raios, k=0.0):
    """Cadeia de cones por uma lista de pontos."""
    return uniao(*[cone(pts[i], pts[i + 1], raios[i], raios[i + 1]) for i in range(len(pts) - 1)], k=k)


def membro(eixo, est, achata=1.0, fim=0.0):
    """Membro liso ao longo de X (eixo 0) ou Z (eixo 2). est = [(pos, c1, c2, raio)], com
    c1/c2 os outros dois eixos em ordem. O raio segue uma curva, sem calombo nas emendas."""
    e = np.array(sorted(est), dtype=float)
    curvas = [PchipInterpolator(e[:, 0], e[:, i]) for i in (1, 2, 3)]
    a, b = e[0, 0], e[-1, 0]
    outros = [i for i in range(3) if i != eixo]

    def f(P):
        t = P[:, eixo]
        tc = np.clip(t, a, b)
        u = P[:, outros[0]] - curvas[0](tc)
        w = (P[:, outros[1]] - curvas[1](tc)) / achata
        r = curvas[2](tc)
        rad = np.hypot(u, w)
        fora = t - tc
        d = np.hypot(np.maximum(rad - r + fim, 0) if fim else rad, fora) - (r if not fim else fim)
        lado = rad - r
        return np.where(fora == 0, lado, np.where(np.abs(fora) > 0, d, lado)) * 0.92
    return f


def plano(p, n):
    """Negativo do lado oposto a n."""
    p, n = v(*p), v(*n)
    n = n / np.linalg.norm(n)
    return lambda P: (P - p) @ n


# --- Operações ----------------------------------------------------------------

def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6.0


def uniao(*fs, k=0.0):
    def f(P):
        d = fs[0](P)
        for g in fs[1:]:
            d = smin(d, g(P), k)
        return d
    return f


def corta(a, b, k=0.0):
    """a menos b."""
    return lambda P: -smin(-a(P), b(P), k)


def inter(a, b, k=0.0):
    return lambda P: -smin(-a(P), -b(P), k)


def desloca(a, r):
    return lambda P: a(P) - r


def espelha(f):
    """Repete a forma do lado +X no lado -X."""
    def g(P):
        Q = P.copy()
        Q[:, 0] = np.abs(Q[:, 0])
        return f(Q)
    return g


def onda(f, fn):
    """Soma fn(P) à distância (rugas, tufos)."""
    return lambda P: f(P) + fn(P)


def gradiente(f, P, e=5e-4):
    g = np.empty_like(P)
    for i in range(3):
        d = np.zeros(3)
        d[i] = e
        g[:, i] = f(P + d) - f(P - d)
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


# --- Malha --------------------------------------------------------------------

def malha(f, lo, hi, h, projeta=3):
    """Surface nets. Devolve (vértices, quads) com normais para fora."""
    lo, hi = v(*lo), v(*hi)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * h for i in range(3)]
    # Avalia em fatias para não estourar memória.
    D = np.empty(n)
    YZ = np.stack(np.meshgrid(ax[1], ax[2], indexing="ij"), -1).reshape(-1, 2)
    step = max(1, 400000 // len(YZ))
    for s in range(0, n[0], step):
        xs = ax[0][s:s + step]
        P = np.empty((len(xs) * len(YZ), 3))
        P[:, 0] = np.repeat(xs, len(YZ))
        P[:, 1:] = np.tile(YZ, (len(xs), 1))
        D[s:s + step] = f(P).reshape(len(xs), n[1], n[2])
    S = D < 0
    cn = n - 1
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    cs = [S[i:n[0] - 1 + i, j:n[1] - 1 + j, k:n[2] - 1 + k] for i, j, k in corners]
    tot = sum(c.astype(np.int8) for c in cs)
    ativo = (tot > 0) & (tot < 8)
    idx = np.full(cn, -1, dtype=np.int64)
    cel = np.argwhere(ativo)
    idx[ativo] = np.arange(len(cel))
    soma = np.zeros((len(cel), 3))
    cont = np.zeros(len(cel))
    for a in corners:
        for e in range(3):
            if a[e]:
                continue
            b = list(a)
            b[e] = 1
            da = D[cel[:, 0] + a[0], cel[:, 1] + a[1], cel[:, 2] + a[2]]
            db = D[cel[:, 0] + b[0], cel[:, 1] + b[1], cel[:, 2] + b[2]]
            m = (da < 0) != (db < 0)
            t = np.where(m, da / np.where(m, da - db, 1), 0)
            p = np.array(a, dtype=float)[None].repeat(len(cel), 0)
            p[:, e] = t
            soma[m] += p[m]
            cont[m] += 1
    V = lo + (cel + soma / cont[:, None]) * h
    quads = []
    for e in range(3):
        u, w = (e + 1) % 3, (e + 2) % 3
        sl0 = [slice(None)] * 3
        sl1 = [slice(None)] * 3
        sl0[e] = slice(0, n[e] - 1)
        sl1[e] = slice(1, n[e])
        A, B = S[tuple(sl0)], S[tuple(sl1)]
        g = np.argwhere(A != B)
        ok = (g[:, u] > 0) & (g[:, w] > 0) & (g[:, u] < cn[u]) & (g[:, w] < cn[w])
        g = g[ok]
        dentro = A[g[:, 0], g[:, 1], g[:, 2]]

        def cid(du, dw):
            c = g.copy()
            c[:, u] -= du
            c[:, w] -= dw
            return idx[c[:, 0], c[:, 1], c[:, 2]]
        q = np.stack([cid(1, 1), cid(0, 1), cid(0, 0), cid(1, 0)], 1)
        q[~dentro] = q[~dentro][:, ::-1]
        quads.append(q)
    F = np.concatenate(quads)
    for _ in range(projeta):
        V -= gradiente(f, V) * f(V)[:, None] * 0.8
    return V, F
