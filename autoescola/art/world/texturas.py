"""Monta as texturas em lista do cenário: cor (1024 por camada) e relevo
(normal XY + rugosidade, 512). Uso: python texturas.py   (FONTES=pasta dos .ttf)"""
import os

import numpy as np
from PIL import Image

import nomes_ruas
import tex_fachada
import tex_materiais
import tex_placas
from camadas import CAMADAS, COLUNAS, LINHAS
from tecido import normal, reduz

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/world")
S, M = 1024, 512


def camada(nome):
    if hasattr(tex_materiais, nome):
        return getattr(tex_materiais, nome)(S)
    if nome in ("regulam", "advert", "nomes"):
        im = tex_placas.nomes(nomes_ruas.NOMES) if nome == "nomes" else getattr(tex_placas, nome)()
        return np.asarray(im, float) / 255, np.zeros((S, S)), 0.42, 0.0
    return getattr(tex_fachada, nome)()


def main():
    cor = np.zeros((LINHAS * S, COLUNAS * S, 3), np.uint8)
    rel = np.zeros((LINHAS * M, COLUNAS * M, 3), np.uint8)
    for nome, (i, _) in CAMADAS.items():
        c, h, r, forca = camada(nome)
        y, x = divmod(i, COLUNAS)
        cor[y * S:(y + 1) * S, x * S:(x + 1) * S] = np.clip(c, 0, 1) * 255 + 0.5
        nx, ny = normal(reduz(h, M), forca)
        rr = np.full((M, M), r) if np.ndim(r) == 0 else reduz(r, M)
        rel[y * M:(y + 1) * M, x * M:(x + 1) * M] = np.clip(np.dstack([nx, ny, rr]), 0, 1) * 255 + 0.5
    os.makedirs(RAIZ, exist_ok=True)
    Image.fromarray(cor).save(os.path.join(RAIZ, "cenario_cor.webp"), quality=90, method=4)
    Image.fromarray(rel).save(os.path.join(RAIZ, "cenario_relevo.webp"), quality=93, method=4)


if __name__ == "__main__":
    main()
