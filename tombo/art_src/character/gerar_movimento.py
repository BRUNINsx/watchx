"""Assa a locomoção própria. /opt/blender-venv/bin/python -I gerar_movimento.py saida.json
Depois: godot --headless --path . --script res://art_src/character/montar_emotes.gd -- saida.json movimento"""
import importlib.util
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import emotes_rig  # noqa: E402

emotes_rig.FPS = 60   # passo de corrida é curto: 30 quadros por segundo cortaria o apoio
from movimento_parado import grava_pose, parado  # noqa: E402

PARADO = parado().assa()
grava_pose(PARADO)   # antes de importar os outros, que leem essa pose
from movimento_corrida import CORRIDAS  # noqa: E402

lista = list(CORRIDAS)
if importlib.util.find_spec("movimento_acoes"):
    from movimento_acoes import ACOES
    lista += ACOES
saida = [PARADO]
for f in lista:
    c = f()
    saida.append(c.assa())
    if hasattr(c, "alcance"):
        print("%s: ciclo %.3f s, passada %.2f m, perna no apoio até %.3f de 0.829 m" % (c.nome, c.seg, c.d["passada"], c.alcance))
json.dump(saida, open(sys.argv[1], "w"))
print("assado", len(saida))
