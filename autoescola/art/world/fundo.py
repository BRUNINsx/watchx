"""O que se vê além do fim do mapa: morros, mata e prédios distantes."""
import math

import numpy as np

import tex_fachada
from predios import PREDIO

DIST = (0, 18, 45, 85, 140, 210, 300, 420)


def _contorno(l, n):
    x0, z0, x1, z1 = l
    P, L = [], 2 * (x1 - x0 + z1 - z0)
    for k in range(n):
        s = L * k / n
        for (ax, az), (bx, bz) in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
            t = abs(bx - ax) + abs(bz - az)
            if s <= t:
                P.append((ax + (bx - ax) * s / t, az + (bz - az) * s / t))
                break
            s -= t
    return np.array(P)


def horizonte(m, cena, piso, limite, rng, alto=60.0, predios=40, arvores=220, livre=()):
    """Anel de morros em volta do mapa. livre = ângulos (rad) com vale, para a estrada seguir."""
    n = 132
    P = _contorno(limite, n)
    c = np.array([(limite[0] + limite[2]) / 2, (limite[1] + limite[3]) / 2])
    d = P - c
    ang = np.arctan2(d[:, 1], d[:, 0])
    d = d / np.linalg.norm(d, axis=1)[:, None]
    f = rng.uniform(0, 6.28, 6)
    onda = 0.55 + 0.20 * np.sin(3 * ang + f[0]) + 0.16 * np.sin(5 * ang + f[1]) + 0.10 * np.sin(11 * ang + f[2]) + 0.05 * np.sin(23 * ang + f[3])
    for a in livre:
        onda *= 1 - 0.8 * np.exp(-((np.angle(np.exp(1j * (ang - a)))) / 0.16) ** 2)
    base = np.array([piso.h(*p) for p in P]) + 0.15
    V = np.zeros((len(DIST), n, 3))
    for k, q in enumerate(DIST):
        xz = P + d * q
        t = q / DIST[-1]
        fino = 0.12 * np.sin(17 * ang + k * 1.7 + f[4]) * t
        h = base * max(0, 1 - q / 120) + alto * np.clip(onda + fino, 0.03, 2) * (t * t * (3 - 2 * t)) * 1.5
        V[k] = np.column_stack([xz[:, 0], h, xz[:, 1]])
    cor = ["#8c8f6c", "#7f8a66", "#74845f", "#6a7d5c", "#647a5c", "#5f7560", "#5c7264"]
    for k in range(len(DIST) - 1):
        for i in range(n):
            j = (i + 1) % n
            a, b, e, g = V[k, i], V[k, j], V[k + 1, j], V[k + 1, i]
            nn = np.cross(b - a, g - a)
            q = [a, b, e, g] if nn[1] > 0 else [a, g, e, b]
            nn = nn if nn[1] > 0 else -nn
            m.soma(q, nn / np.linalg.norm(nn), [(p[0] / 9, p[2] / 9) for p in q], [(0, 1, 2), (0, 2, 3)], "grama", cor[k])
    y = lambda k, i: V[k, i] * 0.5 + V[k + 1, i] * 0.5
    for _ in range(arvores):                               # mata nas primeiras encostas
        k, i, t = int(rng.integers(0, 4)), int(rng.integers(n)), rng.random()
        p = V[k, i] * (1 - t) + V[k + 1, (i + int(rng.integers(2))) % n] * t
        cena.d["arvores"].append([round(float(p[0]), 1), round(float(p[1]) - 0.3, 1), round(float(p[2]), 1), round(float(rng.uniform(0, 6.28)), 2), round(float(rng.uniform(1.1, 1.9)), 2), str(rng.choice(["sibipiruna", "oiti", "oiti"]))])
    for _ in range(predios):
        k, i = int(rng.integers(1, 5)), int(rng.integers(n))
        if any(abs(np.angle(np.exp(1j * (ang[i] - a)))) < 0.2 for a in livre):
            continue
        _distante(m, y(k, i), -math.degrees(ang[i]) - 90, rng)


def _distante(m, p, giro, rng):
    """Prédio de longe: caixa e uma tira de janelas por andar."""
    velho = m.base(p[0], p[1] - 3, p[2], giro)
    w, d, n = rng.uniform(12, 20), rng.uniform(12, 18), int(rng.integers(5, 15))
    cor = PREDIO[int(rng.integers(len(PREDIO)))]
    h = 4 + n * 3.0
    m.caixa(-w / 2, 0, -d / 2, w / 2, h, d / 2, "reboco", cor, "nsewu")
    uv = tex_fachada.uv(4, 4, int(rng.integers(0, 4)))
    for a in range(n):
        y0 = 4.2 + a * 3
        for k in range(3):
            u = -w / 2 + w * (k + 0.5) / 3
            on = 0.8 if rng.random() < 0.35 else 0.0
            m.quad((u - 1.4, y0 + 1.4, d / 2 + 0.05), (u - 1.4, y0, d / 2 + 0.05), (u + 1.4, y0, d / 2 + 0.05), (u + 1.4, y0 + 1.4, d / 2 + 0.05), "janelas", uv=uv, noite=on)
            m.quad((u + 1.4, y0 + 1.4, -d / 2 - 0.05), (u + 1.4, y0, -d / 2 - 0.05), (u - 1.4, y0, -d / 2 - 0.05), (u - 1.4, y0 + 1.4, -d / 2 - 0.05), "janelas", uv=uv, noite=on)
    m.t = velho
