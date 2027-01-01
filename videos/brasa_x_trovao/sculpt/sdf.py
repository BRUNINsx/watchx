"""Escultura por campos de distância (SDF) -> malha com pesos de esqueleto. Unidades em metros, y para cima, personagem olhando para +z."""
import numpy as np, json
from skimage.measure import marching_cubes
from scipy.ndimage import map_coordinates
F = np.float32

def v(*a): return np.array(a, F)
def length(p): return np.sqrt((p * p).sum(-1))
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def seg_t(p, a, b):
    a = np.asarray(a, F); b = np.asarray(b, F); ab = b - a
    return np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
def seg_d(p, a, b):
    t = seg_t(p, a, b); a = np.asarray(a, F); b = np.asarray(b, F)
    return length(p - (a + t[..., None] * (b - a)))
def capsule(p, a, b, r1, r2=None):
    r2 = r1 if r2 is None else r2
    t = seg_t(p, a, b); a = np.asarray(a, F); b = np.asarray(b, F)
    return length(p - (a + t[..., None] * (b - a))) - (r1 + (r2 - r1) * t)
def ellipsoid(p, c, r):
    q = p - np.asarray(c, F); r = np.asarray(r, F)
    k0 = length(q / r); k1 = length(q / (r * r)) + 1e-9
    return k0 * (k0 - 1) / k1
def rot(ax, ay, az):
    ax, ay, az = np.radians([ax, ay, az])
    X = np.array([[1, 0, 0], [0, np.cos(ax), -np.sin(ax)], [0, np.sin(ax), np.cos(ax)]])
    Y = np.array([[np.cos(ay), 0, np.sin(ay)], [0, 1, 0], [-np.sin(ay), 0, np.cos(ay)]])
    Z = np.array([[np.cos(az), -np.sin(az), 0], [np.sin(az), np.cos(az), 0], [0, 0, 1]])
    return (Z @ Y @ X).astype(F)
def local(p, c, R=None):
    q = p - np.asarray(c, F); return q if R is None else q @ R     # R^T aplicado a q
def rbox(p, c, h, r, R=None):
    q = np.abs(local(p, c, R)) - (np.asarray(h, F) - r)
    return length(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r
def torus(p, c, R0, r, R=None, sx=1.0, sz=1.0):
    q = local(p, c, R); d = np.sqrt((q[..., 0] / sx) ** 2 + (q[..., 2] / sz) ** 2) - R0
    return np.sqrt(d * d + q[..., 1] ** 2) - r

_rng = np.random.default_rng(11); _G = _rng.uniform(-1, 1, (48, 48, 48)).astype(F)
def noise(p, f):
    q = (p * np.asarray(f, F)) % 48
    return map_coordinates(_G, q.reshape(-1, 3).T, order=1, mode='grid-wrap').reshape(p.shape[:-1])
def snoise(p, f):   # noise suavizado
    q = p * np.asarray(f, F); i = np.floor(q); u = q - i; u = u * u * (3 - 2 * u)
    return map_coordinates(_G, ((i + u) % 48).reshape(-1, 3).T, order=1, mode='grid-wrap').reshape(p.shape[:-1])
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def mesh(fn, lo, hi, h):
    lo = np.array(lo, F); hi = np.array(hi, F); n = np.ceil((hi - lo) / h).astype(int) + 1
    # avalia grosso, refina só perto da superfície (rápido)
    xs = [lo[i] + h * np.arange(n[i], dtype=F) for i in range(3)]
    P = np.stack(np.meshgrid(*xs, indexing='ij'), -1).astype(F)
    c = 4; Pc = P[::c, ::c, ::c]; dc = fn(Pc.reshape(-1, 3)).reshape(Pc.shape[:3])
    from scipy.ndimage import zoom
    idx = [np.minimum(np.round(np.arange(n[i]) / c).astype(int), Pc.shape[i] - 1) for i in range(3)]
    D = dc[np.ix_(*idx)].astype(F)
    near = np.abs(D) < h * c * 1.6 + 0.012
    D[near] = fn(P[near])
    V, T, N, _ = marching_cubes(D, 0.0, spacing=(h, h, h))
    V = (V + lo).astype(F)
    # normais pelo gradiente do SDF
    e = h * 0.7; g = np.stack([fn(V + v(*(e if j == i else 0 for j in range(3)))) - fn(V - v(*(e if j == i else 0 for j in range(3)))) for i in range(3)], -1)
    g /= (np.linalg.norm(g, axis=-1, keepdims=True) + 1e-9)
    # orientação dos triângulos para fora
    a, b, c_ = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]; fnm = np.cross(b - a, c_ - a)
    if (fnm * g[T[:, 0]]).sum(-1).mean() < 0: T = T[:, ::-1]
    return V, g.astype(F), T.astype(np.uint32)

def skin(V, bones, segs, s=0.018, bias=None):
    """segs: {bone: (a,b)}; retorna 4 índices/pesos"""
    names = list(segs); D = np.stack([seg_d(V, *segs[k]) + (bias or {}).get(k, 0) for k in names], -1)
    W = np.exp(-(D - D.min(-1, keepdims=True)) / s)
    o = np.argsort(-W, -1)[:, :4]; w = np.take_along_axis(W, o, -1)
    if o.shape[1] < 4:
        pad = 4 - o.shape[1]; o = np.pad(o, ((0, 0), (0, pad))); w = np.pad(w, ((0, 0), (0, pad)))
    w = w / w.sum(-1, keepdims=True); m = np.array([bones.index(k) for k in names])
    return m[o].astype(np.uint8), w.astype(F)

class Model:
    def __init__(s, name, bones): s.name, s.bones, s.parts = name, bones, []   # bones: [(nome, pai, pos)]
    def add(s, name, V, N, T, col, pid, si, sw, **mat):
        n = len(V); col = np.broadcast_to(np.asarray(col, F), (n, 3)); pid = np.broadcast_to(np.asarray(pid, F), (n,))
        s.parts.append((name, V, N, T, col, pid, si, sw, mat)); print(f'{s.name}.{name}: {n} v {len(T)} t')
    def save(s, d):
        def w8(w):   # soma exata = 255, senão o vértice escorrega
            q = np.floor(w * 255 + 1e-6).astype(np.int32); q[np.arange(len(q)), w.argmax(-1)] += 255 - q.sum(-1); return q.astype(np.uint8)
        blob = b''; man = dict(bones=[dict(name=b[0], parent=b[1], pos=[float(x) for x in b[2]]) for b in s.bones], parts=[])
        def put(a):
            nonlocal blob
            blob += b'\0' * (-len(blob) % 4); o = len(blob); blob += a.tobytes(); return [o, int(a.size)]
        for (name, V, N, T, col, pid, si, sw, mat) in s.parts:
            man['parts'].append(dict(name=name, mat=mat, pos=put(V.astype(F)), nor=put((np.clip(N, -1, 1) * 127).astype(np.int8)), idx=put(np.ascontiguousarray(T).astype(np.uint32)),
                col=put((np.clip(col, 0, 1) * 255).astype(np.uint8)), pid=put(pid.astype(F)), si=put(si), sw=put(w8(sw))))
        open(f'{d}/{s.name}.bin', 'wb').write(blob); json.dump(man, open(f'{d}/{s.name}.json', 'w')); print(s.name, len(blob) // 1024, 'KB')
def hexc(h): return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))

def seam(T, mask, it=2):
    """máscara booleana por vértice -> campo suave 0..1 na malha (iso .5 = costura lisa)"""
    f = mask.astype(np.float64); n = len(f); I = np.concatenate([T[:, 0], T[:, 1], T[:, 2], T[:, 1], T[:, 2], T[:, 0]]).astype(np.int64); J = np.concatenate([T[:, 1], T[:, 2], T[:, 0], T[:, 0], T[:, 1], T[:, 2]]).astype(np.int64)
    c = np.bincount(I, minlength=n) + 1e-9
    for _ in range(it): f = .35 * f + .65 * np.bincount(I, f[J], minlength=n) / c
    return np.clip(f, .02, .98)
