"""Campos de distância: descrevem as formas por fórmula, sem malha.

Um campo é uma função f(P) sobre pontos (n, 3), negativa por dentro. `solido.forma`
projeta uma grade sobre f = 0 e tira a normal do próprio campo, então o nível de
detalhe é só quantas linhas a grade tem."""
import numpy as np

A = np.array


def suave_curva(xs, ys):
    """Função y(x) monótona por trechos (Hermite com tangentes limitadas)."""
    xs, ys = A(xs, float), A(ys, float)
    h, d = np.diff(xs), np.diff(ys) / np.diff(xs)
    m = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / np.where(d[:-1] + d[1:] == 0, 1, d[:-1] + d[1:]), 0), [d[-1]]])

    def f(x):
        x = np.clip(x, xs[0], xs[-1])
        i = np.clip(np.searchsorted(xs, x) - 1, 0, len(h) - 1)
        t = (x - xs[i]) / h[i]
        return (ys[i] * (1 + 2 * t) * (1 - t) ** 2 + m[i] * h[i] * t * (1 - t) ** 2 + ys[i + 1] * t * t * (3 - 2 * t) + m[i + 1] * h[i] * t * t * (t - 1))
    return f


def contorno(pts, passo=6.0, r=0.0, erro=0.0005):
    """Polígono com cantos em arco: pts = [(a, b[, raio[, barriga]])]. `barriga` curva o
    lado que sai do ponto (flecha em metros, para fora se positivo no sentido anti-horário)."""
    ps = [(tuple(p) + (r, 0.0)[len(p) - 2:]) if len(p) < 4 else tuple(p) for p in pts]
    n, out = len(ps), []
    P = A([p[:2] for p in ps], float)
    ends = []
    for i in range(n):
        a, p, b = P[i - 1], P[i], P[(i + 1) % n]
        u, v = a - p, b - p
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        u, v = u / lu, v / lv
        ang = np.arccos(np.clip(u @ v, -1, 1))
        rr = ps[i][2]
        if rr < 1e-5 or ang > np.pi - 1e-3:
            ends.append((p, p, [p]))
            continue
        t = min(rr / np.tan(ang / 2), lu * 0.49, lv * 0.49)
        rr = t * np.tan(ang / 2)
        c = p + (u + v) / np.linalg.norm(u + v) * rr / np.sin(ang / 2)
        p0, p1 = p + u * t, p + v * t
        # arco pequeno leva poucos lados: o erro da corda fica abaixo de meio milímetro
        minimo = np.degrees(2 * np.arccos(max(1 - erro / rr, 0.0)))
        k = max(2, int(np.ceil(np.degrees(np.pi - ang) / max(passo, minimo))))
        a0 = np.arctan2(*(p0 - c)[::-1])
        da = (np.arctan2(*(p1 - c)[::-1]) - a0 + np.pi) % (2 * np.pi) - np.pi
        ends.append((p0, p1, [c + rr * A([np.cos(a0 + da * j / k), np.sin(a0 + da * j / k)]) for j in range(k + 1)]))
    for i in range(n):
        out += ends[i][2]
        bow = ps[i][3]
        if bow:
            p, q = ends[i][1], ends[(i + 1) % n][0]
            d = q - p
            nor = A([d[1], -d[0]]) / (np.linalg.norm(d) + 1e-9)
            out += [p + d * t + nor * bow * 4 * t * (1 - t) for t in np.linspace(0, 1, 13)[1:-1]]
    return A(out)


def area(q):
    x, y = q[:, 0], q[:, 1]
    return 0.5 * np.sum(x * np.roll(y, -1) - np.roll(x, -1) * y)


def cresce(q, d):
    """Polígono deslocado para fora (d > 0) ou para dentro."""
    q = A(q, float)
    keep = np.linalg.norm(q - np.roll(q, 1, 0), axis=1) > 1e-6
    q = q[keep]
    s = 1.0 if area(q) > 0 else -1.0
    e = np.roll(q, -1, 0) - q
    n = np.stack([e[:, 1], -e[:, 0]], 1) * s
    n /= np.linalg.norm(n, axis=1)[:, None]
    m = n + np.roll(n, 1, 0)
    m /= np.maximum(np.sum(m * n, 1), 0.35)[:, None]
    return q + m * d


class Plano:
    """Distância com sinal a um polígono 2D, guardada numa grade para consulta rápida."""

    def __init__(self, poly, res=None, folga=0.35):
        q = A(poly, float)
        lo, hi = q.min(0) - folga, q.max(0) + folga
        self.h = res or max(0.006, float((hi - lo).max()) / 640)
        self.lo = lo
        n = np.ceil((hi - lo) / self.h).astype(int) + 2
        gx, gy = lo[0] + np.arange(n[0]) * self.h, lo[1] + np.arange(n[1]) * self.h
        X, Y = np.meshgrid(gx, gy, indexing="ij")
        a, b = q, np.roll(q, -1, 0)
        best, inside = np.full(X.shape, 1e9), np.zeros(X.shape, bool)
        for (ax, ay), (bx, by) in zip(a, b):
            ex, ey = bx - ax, by - ay
            t = np.clip(((X - ax) * ex + (Y - ay) * ey) / (ex * ex + ey * ey + 1e-12), 0, 1)
            best = np.minimum(best, (X - ax - t * ex) ** 2 + (Y - ay - t * ey) ** 2)
            if ay != by:
                c = (ay > Y) != (by > Y)
                inside ^= c & (X < ax + (Y - ay) / (by - ay) * ex)
        self.g = np.sqrt(best) * np.where(inside, -1, 1)
        self.n = n

    def __call__(self, x, y):
        u, v = (x - self.lo[0]) / self.h, (y - self.lo[1]) / self.h
        uc, vc = np.clip(u, 0, self.n[0] - 1.001), np.clip(v, 0, self.n[1] - 1.001)
        i, j = uc.astype(int), vc.astype(int)
        s, t = uc - i, vc - j
        g = self.g
        d = (g[i, j] * (1 - s) + g[i + 1, j] * s) * (1 - t) + (g[i, j + 1] * (1 - s) + g[i + 1, j + 1] * s) * t
        return d + (np.abs(u - uc) + np.abs(v - vc)) * self.h


def juntos(a, b, r):
    """Interseção com canto de raio r (número ou vetor)."""
    r = np.maximum(r, 1e-5)
    return np.minimum(np.maximum(a, b), -r) + np.hypot(np.maximum(a + r, 0), np.maximum(b + r, 0))


def soma(a, b, k):
    """União macia: k = largura da mistura."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def caixa(c, meio, r=0.01):
    c, meio = A(c, float), A(meio, float)

    def f(P):
        q = np.abs(P - c) - (meio - r)
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
    return f


def elipse(c, s):
    c, s = A(c, float), A(s, float)

    def f(P):
        k = np.linalg.norm((P - c) / s, axis=1)
        return (k - 1) * s.min()
    return f


def capsula(a, b, ra, rb=None):
    a, b = A(a, float), A(b, float)
    rb = ra if rb is None else rb

    def f(P):
        d = b - a
        t = np.clip((P - a) @ d / (d @ d), 0, 1)
        return np.linalg.norm(P - a - t[:, None] * d, axis=1) - (ra + (rb - ra) * t)
    return f


def giro(rx=0.0, ry=0.0, rz=0.0):
    """Matriz de rotação Y·X·Z (a mesma ordem do Godot)."""
    cx, sx, cy, sy, cz, sz = np.cos(rx), np.sin(rx), np.cos(ry), np.sin(ry), np.cos(rz), np.sin(rz)
    X = A([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    Y = A([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = A([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Y @ X @ Z


def em(f, pos=(0, 0, 0), M=None):
    """O campo f, desenhado na origem, levado para `pos` com a rotação M."""
    pos = A(pos, float)
    M = np.eye(3) if M is None else M
    return lambda P: f((P - pos) @ M)
