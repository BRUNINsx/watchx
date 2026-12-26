"""Modelo da 0.2.1. Hoje só fornece capacete, cone, óculos de proteção e moicano (ver art_src/humano/acessorios.py).
Escreve art_src/humano/antigo/voluntario.glb e assets/characters/voluntario_detalhe.png.
/opt/blender-venv/bin/python -I gerar_voluntario.py [--so=peca1,peca2]   (as outras vêm do cache)
"""
import os
import pickle
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import assar  # noqa: E402
import comum  # noqa: E402
import peca as pc  # noqa: E402
import glb  # noqa: E402
import porte  # noqa: E402
import sombra  # noqa: E402

pc.OSSOS[:] = glb.ossos_da_pele()
from pecas_cabeca import (CABELOS, bone, cabelo, capacete, cone, oculos, oculos_escuros, oculos_protecao,  # noqa: E402
                          palha)
from pecas_pele import pele_bracos, pele_cabeca, pele_maos, pele_pernas  # noqa: E402
from pecas_roupa import (bermuda, bota, calca, calca_moletom, camisa, camiseta, cano_alto, cargo, chinelo,  # noqa: E402
                         colete, jaqueta, moletom, tenis)
import rosto  # noqa: E402

PECAS = {
    "pele_cabeca": pele_cabeca, "pele_bracos": pele_bracos, "pele_maos": pele_maos, "pele_pernas": pele_pernas,
    "rosto": rosto.monta_rosto,
    "top_camiseta": camiseta, "top_moletom": moletom, "top_colete": colete, "top_camisa": camisa, "top_jaqueta": jaqueta,
    "bottom_calca": calca, "bottom_bermuda": bermuda, "bottom_cargo": cargo, "bottom_moletom": calca_moletom,
    "shoes_tenis": tenis, "shoes_bota": bota, "shoes_cano_alto": cano_alto, "shoes_chinelo": chinelo,
    **{"hair_" + n: cabelo(n, False) for n in CABELOS}, **{"hair_" + n + "_chapeu": cabelo(n, True) for n in CABELOS},
    "hat_bone": bone, "hat_capacete": capacete, "hat_palha": palha, "hat_cone": cone,
    "face_oculos": oculos, "face_escuros": oculos_escuros, "face_protecao": oculos_protecao,
}
# Quem faz sombra de contato em quem (além de si mesma).
SOMBRA = {
    "pele_bracos": ["top_camiseta"], "pele_maos": ["top_moletom"], "pele_pernas": ["bottom_bermuda"],
    "top_camiseta": ["pele_cabeca"], "top_moletom": ["pele_cabeca"], "top_colete": ["pele_cabeca"], "top_camisa": ["pele_cabeca"], "top_jaqueta": ["pele_cabeca"],
    "bottom_calca": ["top_camiseta"], "bottom_bermuda": ["top_camiseta"], "bottom_cargo": ["top_camiseta"], "bottom_moletom": ["top_camiseta"],
    "shoes_tenis": ["bottom_bermuda"], "shoes_bota": ["bottom_bermuda"], "shoes_cano_alto": ["bottom_bermuda"], "shoes_chinelo": ["bottom_bermuda"],
}


# A cabeça é modelada grande (sobra resolução) e encolhe aqui, com cabelo, chapéu e óculos junto.
ESCALA_CABECA, PIVO_CABECA, SOBE_CABECA = np.array([0.845, 0.885, 0.885]), np.array([0.0, 0.012, 1.540]), 0.016


def ajusta_cabeca(p):
    """Escala em volta da base do crânio, na medida do peso do osso Head."""
    w = p.W[:, pc.OSSOS.index("Head")][:, None]
    m = 1 + w * (ESCALA_CABECA - 1)
    p.V = PIVO_CABECA + (p.V - PIVO_CABECA) * m + w * [0, 0, SOBE_CABECA]
    p.morfos = {k: d * m for k, d in p.morfos.items()}
    n = p.N / m[p.T]
    p.N = n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)


def main():
    so = next((a[5:].split(",") for a in sys.argv if a.startswith("--so=")), None)
    cache = os.environ.get("CACHE", os.path.join(tempfile.gettempdir(), "tombo_personagem"))
    os.makedirs(cache, exist_ok=True)
    comum.limpa_cena()
    prontas, novas = {}, []
    for nome, fn in PECAS.items():
        arq = os.path.join(cache, nome + ".pkl")
        if os.path.exists(arq) and (so is None or not any(nome.startswith(s) for s in so)) and "--tudo" not in sys.argv:
            prontas[nome] = pickle.load(open(arq, "rb"))
            continue
        t = time.time()
        prontas[nome] = fn()
        novas.append((nome, arq))
        print("%-26s %5d tri  %.1fs" % (nome, len(prontas[nome].T), time.time() - t), flush=True)
    for nome, arq in novas:
        if nome != "rosto" and not nome.startswith("face"):
            forca = 0.30 if nome.startswith("pele") else 0.45
            prontas[nome].oclusao([prontas[nome]] + [prontas[s] for s in SOMBRA.get(nome, [])], forca, 0.10)
        pickle.dump(prontas[nome], open(arq, "wb"))
    for nome, p in prontas.items():
        ajusta_cabeca(p)
        porte.barras(p)
        porte.tornozelo(nome, p)
    dest = os.path.join(comum.PROJETO, "art_src/humano/antigo/voluntario.glb")
    leves = sombra.de_todas(prontas)
    n = glb.exporta({**prontas, **leves}, dest)
    print("sombra:", {k[7:]: len(s.T) for k, s in leves.items()})
    assar.compoe(prontas.values(), os.path.join(comum.PROJETO, "assets/characters/voluntario_detalhe.png"))
    print("GLB", n, "tri no total,", os.path.getsize(dest) // 1024, "KB")
    tri = lambda prefixo: max(len(p.T) for n, p in prontas.items() if n.startswith(prefixo) and "chapeu" not in n)
    print("maiores por espaço:", {k: tri(k) for k in ("pele_", "hair_", "hat_", "face_", "top_", "bottom_", "shoes_")})


main()
