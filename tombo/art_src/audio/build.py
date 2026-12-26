"""Gera todos os sons do jogo. Uso (da pasta tombo):
  /opt/blender-venv/bin/python -I art_src/audio/build.py [módulo...]"""
import importlib
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
MODULES = ["engines", "loops", "impacts", "steps", "body", "gadgets", "interface", "ambience", "places", "music_menu", "music_dance", "music_maps", "manifest"]
for name in sys.argv[1:] or MODULES:
    t = time.time()
    importlib.import_module(name).build()
    print(f"{name}: {time.time() - t:.1f}s")
