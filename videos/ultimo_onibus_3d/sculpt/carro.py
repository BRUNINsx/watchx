"""Sedã de garagem: carroceria por SDF (frente = +z). Partes: body (pid 0 lataria, 1 vidro), trim, wheel, light."""
from sdf import *
def poly(z, y, P):   # distância com sinal a um polígono 2D
    P = np.asarray(P, F); d = np.full(z.shape, 1e9, F); s = np.ones(z.shape, F); n = len(P)
    for i in range(n):
        a, b = P[i], P[i - 1]; e = b - a; wz, wy = z - a[0], y - a[1]; t = np.clip((wz * e[0] + wy * e[1]) / (e @ e), 0, 1); d = np.minimum(d, (wz - e[0] * t) ** 2 + (wy - e[1] * t) ** 2)
        c1 = y >= a[1]; c2 = y < b[1]; c3 = e[0] * wy > e[1] * wz; s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)
LOW = [(-2.12, .30), (2.10, .28), (2.16, .50), (2.10, .66), (1.55, .80), (.95, .90), (-1.55, .96), (-2.08, .93), (-2.16, .70), (-2.18, .45)]
TOP = [(1.02, .86), (.22, 1.375), (-.10, 1.42), (-.75, 1.41), (-1.05, 1.36), (-1.72, .93), (-1.60, .80), (.9, .78)]
WZ = (1.34, -1.32)
def body(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; r = .05
    wl = .865 - .10 * ss(1.35, 2.2, np.abs(z)) ** 1 - .03 * ss(.55, .28, y) + .012 * ss(.05, .0, np.abs(y - .74)); a = smax(poly(z, y, LOW) + r, x - wl + r, .10) - r
    wt = .80 - .42 * np.clip(y - .90, 0, 1) - .05 * ss(.2, 1.7, np.abs(z + .3)); b = smax(poly(z, y, TOP) + r, x - wt + r, .09) - r
    d = smin(a, b, .035)
    for wz in WZ: d = smax(d, -np.maximum(np.sqrt((y - .335) ** 2 + (z - wz) ** 2) - .375, .58 - x), .02)
    d = smax(d, .20 - y, .02); return d
V, N, T = mesh(body, (-.92, .14, -2.26), (.92, 1.48, 2.24), .030); m = Model('carro', [('root', -1, (0, 0, 0))]); x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]; O = lambda V: (np.zeros((len(V), 4), np.uint8), np.tile(np.array([1, 0, 0, 0], F), (len(V), 1)))
m.add('body', V, N, T, (1, 1, 1), 0.0, *O(V), kind='paint')
def wheels(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1] - .325, p[..., 2]; d = np.full(x.shape, 9., F)
    for wz in WZ:
        r = np.sqrt(y * y + (z - wz) ** 2); q = np.stack([r - .245, x - .745], -1); t = np.sqrt((np.maximum(np.abs(q) - v(.045, .070), 0) ** 2).sum(-1)) - .030; d = np.minimum(d, t)
    return d
V, N, T = mesh(wheels, (-.90, -.02, -1.72), (.90, .68, 1.72), .022); m.add('tire', V, N, T, hexc('16171a'), 0.0, *O(V), kind='rubber')
def rims(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1] - .325, p[..., 2]; d = np.full(x.shape, 9., F)
    for wz in WZ:
        zz = z - wz; r = np.sqrt(y * y + zz * zz); a = np.arctan2(y, zz); s = np.abs(((a / (2 * np.pi / 5)) % 1) - .5) * (2 * np.pi / 5) * r
        hub = np.maximum(r - .055, np.abs(x - .765) - .025); sp = np.maximum(np.maximum((np.pi / 5 * r - s) - .028 - .05 * (.22 - r), np.abs(x - .770 + .05 * (r / .22) * 0) - .014), r - .225); ring = np.maximum(np.abs(r - .218) - .014, np.abs(x - .755) - .045); disc = np.maximum(r - .20, np.abs(x - .70) - .01); d = np.minimum(d, np.minimum(np.minimum(hub, ring), np.minimum(smin(sp, hub, .02), disc)))
    return d
V, N, T = mesh(rims, (-.82, .06, -1.60), (.82, .60, 1.62), .015); m.add('rim', V, N, T, hexc('8d9096'), 0.0, *O(V), kind='rim')
def trim(p):   # retrovisores e para-choques
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]; q = np.stack([x, y, z], -1); d = rbox(q, (.93, .98, .62), (.085, .058, .045), .035); d = smin(d, capsule(q, (.78, .93, .64), (.88, .95, .63), .018, .016), .02); return d
V, N, T = mesh(trim, (-1.05, .86, .52), (1.05, 1.07, .74), .010); m.add('trim', V, N, T, (1, 1, 1), 0.0, *O(V), kind='paint')
m.save('assets')
