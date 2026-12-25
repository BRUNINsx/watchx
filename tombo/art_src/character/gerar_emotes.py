"""Assa danças, gestos, poses e reações. /opt/blender-venv/bin/python -I gerar_emotes.py saida.json
Depois: godot --headless --path . --script res://art_src/character/montar_emotes.gd -- saida.json"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emotes_dancas import DANCAS  # noqa: E402
from emotes_gestos import GESTOS, POSES, REACOES  # noqa: E402

json.dump([f().assa() for f in DANCAS + GESTOS + POSES + REACOES], open(sys.argv[1], "w"))
print("assado", len(DANCAS + GESTOS + POSES + REACOES))
