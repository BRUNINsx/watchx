"""Monta a Vila Tombo. Uso: /opt/blender-venv/bin/python -I vila.py [sem_ao]"""
import os
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)

import saida  # noqa: E402
import vegetacao  # noqa: E402
import vila_chao  # noqa: E402
import vila_detalhes  # noqa: E402
import vila_horizonte  # noqa: E402
import vila_morro  # noqa: E402
import vila_praca  # noqa: E402
import vila_praia  # noqa: E402
import vila_provas  # noqa: E402
import vila_quadras  # noqa: E402
import vila_telhados  # noqa: E402
from cena import Cena  # noqa: E402

RAIZ = os.path.normpath(os.path.join(AQUI, "..", ".."))


def plantas():
    nos = list(vegetacao.malhas())
    for _, m in nos:
        saida.oclusao([m], dist=1.6, n=16, chao=0.0)
    saida.gravar_glb(os.path.join(RAIZ, "assets/props/plantas.glb"), [(n, m, "folhagem") for n, m in nos])
    print("plantas:", {n: len(m["idx"]) for n, m in nos})


def main():
    c = Cena("vila_tombo")
    for setor in (vila_chao, vila_morro, vila_praca, vila_telhados, vila_quadras, vila_provas, vila_praia, vila_detalhes):
        n0 = sum(len(p[6]) for p in c.b.partes + c.d.partes)
        setor.montar(c)
        print(setor.__name__, sum(len(p[6]) for p in c.b.partes + c.d.partes) - n0, "tri")
    c.extras["sea"] = [139.0, -0.62]
    c.gravar(os.path.join(RAIZ, "src/world/maps/vila_tombo"), os.path.join(AQUI, "layout"), "sem_ao" not in sys.argv,
             [("horizonte", vila_horizonte.malha(), "mundo")])


if __name__ == "__main__":
    plantas()
    if "so_plantas" not in sys.argv:
        main()
