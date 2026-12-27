"""Geometria 2D no plano do chão, em (x, z) metros. Frente do jogo = -Z.

Direita do sentido `d` é (-dz, dx); yaw 0 olha para -Z, como no Godot.
"""
import math

import numpy as np


def v(*a):
    return np.array(a, float)


def unit(a):
    n = math.hypot(a[0], a[1])
    return np.array([a[0] / n, a[1] / n]) if n > 1e-9 else np.array([0.0, -1.0])


def dire(d):
    return np.array([-d[1], d[0]])


def yaw(d):
    return math.atan2(-d[0], -d[1])


def frente(y):
    return np.array([-math.sin(y), -math.cos(y)])


def cruza(a, b):
    return a[0] * b[1] - a[1] * b[0]


def comprimento(p):
    p = np.asarray(p, float)
    return float(np.hypot(*np.diff(p[:, :2], axis=0).T).sum()) if len(p) > 1 else 0.0


class Eixo:
    """Linha de centro: retas ligadas por arcos. Tudo por comprimento `s`."""

    def __init__(self, pts, raios=None):
        """pts: vértices (x, z); raios: raio do arco em cada vértice interno."""
        pts = [np.asarray(p, float) for p in pts]
        self.tr = []                                      # (s0, 'r'|'a', dados)
        s, ini = 0.0, pts[0]
        for i in range(1, len(pts)):
            fim = pts[i]
            d = unit(fim - ini)
            arco = None
            if i < len(pts) - 1:
                d2 = unit(pts[i + 1] - pts[i])
                fi = math.acos(max(-1.0, min(1.0, float(d @ d2))))
                if fi > 1e-3:
                    R = raios[i - 1]
                    t = R * math.tan(fi / 2)
                    sinal = 1.0 if d2 @ dire(d) > 0 else -1.0     # +1 vira à direita
                    a = pts[i] - d * t
                    arco = (a, d, R, sinal, R * fi)
                    fim = a
            L = float(np.linalg.norm(fim - ini))
            if L > 1e-6:
                self.tr.append((s, "r", (ini, d), L))
                s += L
            if arco:
                a, d, R, sinal, La = arco
                self.tr.append((s, "a", (a, d, R, sinal), La))
                s += La
                d2 = unit(pts[i + 1] - pts[i])
                fim = pts[i] + d2 * R * math.tan(La / R / 2)
            ini = fim
        self.L = s

    def em(self, s):
        """(ponto, direção) em `s`; fora do intervalo segue reto."""
        tr = self.tr[0]
        for q in self.tr:
            if q[0] <= s + 1e-9:
                tr = q
        s0, tipo, dados, L = tr
        t = s - s0
        if tipo == "r":
            return dados[0] + dados[1] * t, dados[1]
        a, d, R, sn, _ = (*dados, 0)
        f = t / R
        cen = a + dire(d) * R * sn
        c, si = math.cos(f), math.sin(f)
        d1 = d * c + dire(d) * si * sn
        return cen - dire(d1) * R * sn, d1

    def curva_em(self, s):
        for s0, tipo, _d, L in self.tr:
            if s0 - 1e-6 <= s <= s0 + L + 1e-6 and tipo == "a":
                return True
        return False

    def amostras(self, s0, s1, reta=6.0, curva=1.4):
        """Valores de s de s0 a s1, com passo curto nas curvas."""
        out = [s0]
        for a, tipo, dados, L in self.tr:
            b = a + L
            x0, x1 = max(a, s0), min(b, s1)
            if x1 - x0 < 1e-6:
                continue
            passo = reta if tipo == "r" else min(curva, dados[2] * 0.12)
            n = max(1, math.ceil((x1 - x0) / passo - 1e-6))
            out += [x0 + (x1 - x0) * k / n for k in range(1, n + 1)]
        if s1 - out[-1] > 1e-6:
            out.append(s1)
        limpo = [out[0]]
        for q in out[1:]:
            if q - limpo[-1] > 0.02:
                limpo.append(q)
        if s1 - limpo[-1] > 1e-6:
            limpo[-1] = s1
        return limpo

    def paralela(self, ss, off):
        """Pontos a `off` metros à direita do eixo."""
        out = []
        for s in ss:
            p, d = self.em(s)
            out.append(p + dire(d) * off)
        return np.array(out)


def reamostra(p, passo=1.4):
    p = np.asarray(p, float)
    c = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T))])
    n = max(1, math.ceil(c[-1] / passo))
    s = np.linspace(0, c[-1], n + 1)
    return np.stack([np.interp(s, c, p[:, 0]), np.interp(s, c, p[:, 1])], 1)


def hermite(p0, d0, p1, d1, k0, k1, n=40):
    t = np.linspace(0, 1, n + 1)[:, None]
    m0, m1 = d0 * k0, d1 * k1
    return (2 * t ** 3 - 3 * t ** 2 + 1) * p0 + (t ** 3 - 2 * t ** 2 + t) * m0 + (-2 * t ** 3 + 3 * t ** 2) * p1 + (t ** 3 - t ** 2) * m1


def raio_min(p):
    """Menor raio de curva de uma linha amostrada."""
    p = reamostra(p, 1.0)
    d = np.diff(p, axis=0)
    a = np.arctan2(d[:, 1], d[:, 0])
    da = np.abs((np.diff(a) + math.pi) % (2 * math.pi) - math.pi)
    l = np.hypot(*d.T)[1:]
    k = da / np.maximum(l, 1e-6)
    return 1.0 / max(float(k.max()), 1e-6) if len(k) else 1e6


def suave(p0, d0, p1, d1):
    """Hermite com as alças que dão a curva mais aberta."""
    D = float(np.linalg.norm(p1 - p0))
    melhor, mr = None, -1.0
    for a in (0.6, 0.8, 1.0, 1.2, 1.45, 1.7):
        for b in (0.6, 0.8, 1.0, 1.2, 1.45, 1.7):
            q = hermite(p0, d0, p1, d1, D * a, D * b)
            r = raio_min(q)
            if r > mr:
                melhor, mr = q, r
    return reamostra(melhor, 1.4)


def ligacao(p0, d0, p1, d1, rmax=1e9):
    """Caminho da ponta de uma faixa ao começo de outra: reta, arco, reta."""
    cr, cs = float(cruza(d0, d1)), float(d0 @ d1)
    if abs(cr) < 0.02 and cs > 0:
        lado = abs(float((p1 - p0) @ dire(d0)))
        if lado < 0.03:
            L = float(np.linalg.norm(p1 - p0))
            n = max(1, math.ceil(L / 6.0))
            return np.array([p0 + (p1 - p0) * k / n for k in range(n + 1)])
        return suave(p0, d0, p1, d1)
    if abs(cr) > 0.02:
        w = p1 - p0
        t0 = float(cruza(w, d1)) / cr
        t1 = float(cruza(w, d0)) / cr                     # p0 + d0 t0 = p1 + d1 t1
        if t0 > 0.5 and t1 < -0.5:
            fi = math.acos(max(-1.0, min(1.0, cs)))
            R = min(min(t0, -t1) / math.tan(fi / 2), rmax)
            x = p0 + d0 * t0
            eixo = Eixo([p0, x, p1], [R * 0.9999])
            return eixo.paralela(eixo.amostras(0, eixo.L, 6.0, 1.3), 0.0)
    return suave(p0, d0, p1, d1)
