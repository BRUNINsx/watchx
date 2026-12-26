"""Gera as malhas e texturas do voluntário a partir do acervo CC0 do MakeHuman.
  MH_DIR=/pasta/do/acervo python -I art_src/humano/gerar.py [--so=nome,nome]
Saída: assets/characters/voluntario.glb e assets/characters/tex/*.png"""
import os
import pickle
import sys
import time

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import bpy  # noqa: E402

import glb  # noqa: E402
import peca as pc  # noqa: E402
import pecas  # noqa: E402

SAIDA = os.path.join(AQUI, "../../assets/characters")
SOMBRA = {"rosto": 420, "pele_bracos": 520, "pele_maos": 400, "pele_pernas": 240, "top": 660, "bottom": 560, "shoes": 320, "hair": 440, "hat": 320}


def main():
    so = next((a[5:].split(",") for a in sys.argv if a.startswith("--so=")), None)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(os.path.join(SAIDA, "tex"), exist_ok=True)
    guarda = os.environ.get("CACHE")
    prontas = {}
    if so and guarda and os.path.exists(guarda):
        prontas = pickle.load(open(guarda, "rb"))
    c = pecas.Corpo(os.path.join(SAIDA, "tex"))
    for nome, faz in pecas.TODAS.items():
        if so and nome not in so and nome in prontas:
            continue
        t = time.time()
        p = faz(c)
        prontas[nome] = p
        if not nome.startswith("face_"):
            alvo = SOMBRA.get(nome) or SOMBRA[nome.split("_")[0]]
            prontas["sombra_" + nome] = pc.aneis_sombra(p.corta(p.sup == 0)) if nome == "rosto" else pc.casca_sombra(p, alvo)
        print(f"{nome:22s} {len(p.T):5d} tri {time.time() - t:5.1f}s", flush=True)
    if guarda:
        pickle.dump(prontas, open(guarda, "wb"))
    ordem = [n for n in pecas.TODAS if n in prontas]
    glb.exporta({n: prontas[n] for n in ordem + ["sombra_" + n for n in ordem if "sombra_" + n in prontas]},
                os.path.join(SAIDA, "voluntario.glb"), pecas.MATERIAIS)


main()
