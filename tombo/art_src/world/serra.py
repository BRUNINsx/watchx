"""Monta a Serra Gelada. Uso: /opt/blender-venv/bin/python -I serra.py [sem_ao]"""
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)

import saida  # noqa: E402,F401
import serra_base  # noqa: E402
import serra_vila  # noqa: E402
from cena import Cena  # noqa: E402
from geo import Malha, cor  # noqa: E402
import numpy as np  # noqa: E402
import math  # noqa: E402

RAIZ = os.path.normpath(os.path.join(AQUI, "..", ".."))


def pico(m, x, z, r0, alt, seed, n=28):
    """Montanha facetada: cristas que descem do cume, granito com neve por cima."""
    r = np.random.default_rng(seed)
    P, I = [], []
    niveis = [(1.0, 0.0), (0.82, 0.12), (0.64, 0.27), (0.46, 0.46), (0.29, 0.66), (0.14, 0.86), (0.04, 0.97), (0.0, 1.0)]
    fase, cr = r.uniform(0, 6.28, 4), int(r.integers(4, 7))
    dx, dz = r.uniform(-0.18, 0.18, 2) * r0                 # cume fora do centro
    for q, y in niveis:
        for i in range(n):
            a = 2 * math.pi * i / n
            crista = abs(math.sin(a * cr / 2 + fase[0] + 0.5 * y))
            f = 0.80 + 0.36 * crista + 0.10 * math.sin(a * 9 + fase[1] + y * 5) + r.uniform(-0.05, 0.05)
            yy = y * (0.86 + 0.20 * crista * (1 - y) + r.uniform(-0.03, 0.03)) if 0 < y < 0.9 else y
            P.append((x + dx * y + math.cos(a) * r0 * q * f, -8 + alt * yy, z + dz * y + math.sin(a) * r0 * q * f))
    for j in range(len(niveis) - 1):
        for i in range(n):
            p, s = j * n + i, j * n + (i + 1) % n
            I += [(p, p + n, s), (s, p + n, s + n)]
    P, I = np.array(P), np.array(I)
    c = P[I].mean(1)
    nf = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
    nf /= np.maximum(np.linalg.norm(nf, axis=1, keepdims=True), 1e-9)
    neve = (c[:, 1] + 8) / alt * 0.55 + nf[:, 1] * 0.9 + r.uniform(-0.10, 0.10, len(I)) > 0.92
    m.uv_escala = 7.0
    m.crua(P, I[neve].tolist(), "neve", (0.88, 0.94, 1.0), suave=False)
    m.crua(P, I[~neve].tolist(), "rocha", tuple(serra_base.ROCHA * 0.86), suave=False)
    m.uv_escala = 1.0


def horizonte():
    m, r = Malha(), np.random.default_rng(3)
    m.quad((-1100, -9, -1100), (1100, -9, -1100), (1100, -9, 1100), (-1100, -9, 1100), "neve", (0.84, 0.90, 1.0))
    for i in range(22):
        a = i / 22 * 6.283 + r.uniform(-0.1, 0.1)
        d = r.uniform(430, 680)
        pico(m, math.cos(a) * d, math.sin(a) * d * 0.95, r.uniform(130, 220), r.uniform(90, 190) * (1.2 if math.sin(a) < 0 else 0.8), i)
    return m.juntar()


def main():
    c = Cena("serra_gelada")
    c.celula = 80.0
    for f in (serra_base.montar, serra_vila.montar):
        n0 = sum(len(p[6]) for p in c.b.partes + c.d.partes)
        f(c)
        print(f.__module__, sum(len(p[6]) for p in c.b.partes + c.d.partes) - n0, "tri")
    print("estrada %.0f m, desnível %.0f m" % (serra_base.TOTAL, serra_base.COTA[0] - serra_base.COTA[-1]))
    c.extras["bounds"] = [-154, -8, -134, 308, 130, 268]
    c.extras["air"] = "neve"
    c.extras["env"] = {"sky": "ceu_serra", "sun_dir": [-0.70, 0.52, 0.55], "sun": [1.0, 0.90, 0.76], "sun_energy": 1.65, "ambient": [0.66, 0.77, 0.98], "ambient_energy": 0.80,
                       "fog": [0.74, 0.84, 0.96], "fog_begin": 80.0, "fog_end": 720.0, "fog_density": 0.65}
    c.gravar(os.path.join(RAIZ, "src/world/maps/serra_gelada"), os.path.join(AQUI, "layout"), "sem_ao" not in sys.argv, [("horizonte", horizonte(), "mundo")])


if __name__ == "__main__":
    main()
