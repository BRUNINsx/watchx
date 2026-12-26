"""Monta a Arena. Uso: /opt/blender-venv/bin/python -I arena.py [sem_ao]"""
import math
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)

import numpy as np  # noqa: E402
import saida  # noqa: E402,F401
import arena_base  # noqa: E402
import arena_provas  # noqa: E402
from cena import Cena  # noqa: E402
from geo import Malha, cor  # noqa: E402
from vila_horizonte import serra  # noqa: E402

RAIZ = os.path.normpath(os.path.join(AQUI, "..", ".."))


def horizonte():
    """Cidade em volta, só silhueta e janelas acesas."""
    m, r = Malha(), np.random.default_rng(8)
    m.quad((-700, -0.4, -700), (700, -0.4, -700), (700, -0.4, 700), (-700, -0.4, 700), "asfalto", (0.5, 0.48, 0.62))
    for q in range(95):
        a = r.uniform(0, 6.283)
        d = r.uniform(1.0, 2.1)
        x, z = math.cos(a) * 170 * d, math.sin(a) * 135 * d
        w, p, h = r.uniform(14, 26), r.uniform(14, 24), r.uniform(16, 62) * (0.6 + 0.5 * (d - 1))
        with m.em(x, 0, z, ry=math.degrees(math.atan2(-x, -z)) + r.uniform(-20, 20)):
            m.caixa(-w / 2, 0, -p / 2, w / 2, h, p / 2, "concreto", cor(["#3c3d63", "#4a3f66", "#35466b", "#574463"][q % 4]), sem="dn")
            n, col = int(h / 4.2), int(w / 3.4)
            for i in range(n):
                for j in range(col):
                    if r.random() < 0.42:
                        x0, y0 = -w / 2 + 1.2 + j * (w - 2) / col, 2.4 + i * 4.2
                        cc = "#ffd98a" if r.random() < 0.8 else "#a8d8ff"
                        m.quad((x0, y0 + 1.7, p / 2 + 0.06), (x0 + 1.7, y0 + 1.7, p / 2 + 0.06), (x0 + 1.7, y0, p / 2 + 0.06), (x0, y0, p / 2 + 0.06), "liso", cc, brilho=1.0 + r.uniform(0.5, 1.4))
    serra(m, 430, 80, 0, 360, "#3b3a5e", 1.7, 70, -3)
    return m.juntar()


def main():
    c = Cena("arena")
    c.celula = 66.0
    for f in (arena_base.montar, arena_provas.montar):
        n0 = sum(len(p[6]) for p in c.b.partes + c.d.partes)
        f(c)
        print(f.__module__, sum(len(p[6]) for p in c.b.partes + c.d.partes) - n0, "tri")
    c.extras["bounds"] = [-100, -6, -72, 200, 110, 144]
    c.extras["air"] = "confete"
    # Crepúsculo com refletor: a luz principal é branca, alta e projeta sombra.
    c.extras["env"] = {"sky": "ceu_arena", "sun_dir": [0.45, 1.0, 0.55], "sun": [0.96, 0.97, 1.0], "sun_energy": 1.7, "ambient": [0.62, 0.56, 0.86], "ambient_energy": 0.75,
                       "fog": [0.42, 0.33, 0.52], "fog_begin": 120.0, "fog_end": 620.0, "fog_density": 0.7, "glow": 0.75, "glow_from": 1.0, "contrast": 1.06, "saturation": 1.08}
    c.gravar(os.path.join(RAIZ, "src/world/maps/arena"), os.path.join(AQUI, "layout"), "sem_ao" not in sys.argv, [("horizonte", horizonte(), "mundo")])


if __name__ == "__main__":
    main()
