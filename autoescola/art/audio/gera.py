"""Refaz todos os sons e o catálogo: python gera.py [módulos]. Precisa de numpy e ffmpeg."""
import importlib
import sys

for m in sys.argv[1:] or ["motores", "rodagem", "pancadas", "pecas", "avisos", "lugares", "catalogo"]:
    print(m, flush=True)
    importlib.import_module(m).gera()
