"""Partes comuns dos calçados: contorno da sola, bico, cadarço, boca e ilhós."""
import numpy as np

import detalhes as dt
from detalhes import suave
from sdf import *

# Peito do pé por onde sobem os ilhoses: (y, z) de baixo para cima.
PEITO = [(-0.108, 0.0835), (-0.084, 0.0925), (-0.060, 0.1030), (-0.036, 0.1140)]


def _contorno_sola(esc=1.0):
    """Planta do pé em 2D (vista de cima): bola na frente, cintura no meio, calcanhar."""
    def f(P):
        Q = P.copy()
        Q[:, 2] = 0
        a = cone((0.097, -0.150, 0), (0.096, -0.105, 0), 0.0520 * esc, 0.0550 * esc)(Q)
        b = cone((0.096, -0.105, 0), (0.0895, -0.020, 0), 0.0530 * esc, 0.0430 * esc)(Q)
        c = cone((0.0895, -0.020, 0), (0.0890, 0.066, 0), 0.0430 * esc, 0.0440 * esc)(Q)
        dedo = cone((0.080, -0.180, 0), (0.094, -0.150, 0), 0.036 * esc, 0.050 * esc)(Q)
        return smin(smin(smin(a, b, 0.02), c, 0.02), dedo, 0.03)
    return f


def _bico(P, y0=-0.135, sobe=0.014):
    """A ponta sobe um pouco (rocker)."""
    Q = P.copy()
    Q[:, 2] = P[:, 2] - sobe * np.clip((-P[:, 1] + y0) / 0.09, 0, 1) ** 2
    return Q


def _sola(alt, esc, sobe=0.014, barriga=0.0, r=0.006):
    """Prancha com borda arredondada; `alt(y)` = altura do topo."""
    c = _contorno_sola(esc)

    def f(P):
        Q = _bico(P, sobe=sobe)
        h = alt(P[:, 1])
        t = np.clip(Q[:, 2] / h, 0, 1)
        dz = np.abs(Q[:, 2] - h * 0.5) - (h * 0.5 - r)
        d2 = c(P) + r - barriga * np.sin(np.pi * t)
        return np.hypot(np.maximum(dz, 0), np.maximum(d2, 0)) + np.minimum(np.maximum(dz, d2), 0) - r
    return f


def assenta(f, p, folga):
    """Leva o ponto até a superfície de `f` e afasta `folga`."""
    q = np.array([p], float)
    for _ in range(12):
        n = gradiente(f, q, 1e-3)
        q = q - np.clip(f(q) - folga, -0.01, 0.01)[:, None] * n
    return tuple(q[0])


def _lacos(cab, pares, w, r, laco=True):
    """Cadarço cruzado sobre o peito do pé: cada fio sai do ilhós e sobe para o par seguinte do outro lado."""
    ponta = lambda s, y, z: assenta(cab, (0.0905 + s * w, y, z), r * 0.2)
    fios = []
    for (y0, z0), (y1, z1) in zip(pares[:-1], pares[1:]):
        for s in (1, -1):
            m = assenta(cab, (0.0905, (y0 + y1) / 2, (z0 + z1) / 2), r * (1.0 + 0.7 * (s > 0)))
            fios.append(tubo([ponta(s, y0, z0), m, ponta(-s, y1, z1)], [r] * 3, k=0.002))
    y, z = pares[0]
    fios.append(tubo([ponta(-1, y, z), assenta(cab, (0.0905, y, z), r * 0.9), ponta(1, y, z)], [r] * 3, k=0.002))
    y, z = pares[-1]
    no = assenta(cab, (0.0905, y, z), r * 1.8)
    fios.append(elipsoide(no, (r * 1.9, r * 1.6, r * 1.5)))
    for s in (1, -1) if laco else ():      # laço: alça e ponta caídas de cada lado
        a = [assenta(cab, (0.0905 + s * dx, y + dy, z), r * k) for dx, dy, k in ((0.020, -0.004, 2.4), (0.033, -0.016, 1.4), (0.019, -0.017, 1.4))]
        fios.append(tubo([no, *a, no], [r] * 5, k=0.002))
        fios.append(tubo([no, assenta(cab, (0.0905 + s * 0.013, y - 0.022, z - 0.006), r * 1.6), assenta(cab, (0.0905 + s * 0.024, y - 0.036, z - 0.020), r)], [r, r, r * 0.9], k=0.002))
    return uniao(*fios)


def _boca(f, z, r, y, fundo=0.012, x=0.089):
    """Cano com borda plana e rebaixo raso: a perna atravessa o fundo do rebaixo num corte limpo."""
    f = inter(f, lambda P: P[:, 2] - z, k=0.004)
    return corta(f, lambda P: np.maximum(np.hypot(P[:, 0] - x, P[:, 1] - y) - r, z - fundo - P[:, 2]), k=0.003)


def _ilhos(P, pares, w, r=0.0042):
    """Distância ao ilhós mais próximo."""
    d = np.full(len(P), 1.0)
    for y, z in pares:
        d = np.minimum(d, np.hypot(np.hypot(P[:, 1] - y, P[:, 2] - z), 0.6 * (np.abs(P[:, 0] - 0.0905) - w)))
    return d
