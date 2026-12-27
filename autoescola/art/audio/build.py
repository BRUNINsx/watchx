"""Gera todos os sons do jogo e data/sounds.json. Precisa de numpy, scipy e ffmpeg.
Uso, da pasta autoescola: python -I art/audio/build.py [módulo...]"""
import importlib
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
for name in sys.argv[1:] or ["engines", "loops", "impacts", "gadgets", "interface", "ambience", "manifest"]:
    t = time.time()
    importlib.import_module(name).build()
    print(f"{name}: {time.time() - t:.1f}s")
