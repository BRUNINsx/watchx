"""python monta.py pista|cidade : malha JSON + geometria do mapa.
Precisa de numpy, Pillow, shapely 2.1+, mapbox_earcut e fontTools;
FONTES = pasta com overpass-500/700/900.ttf (as mesmas de assets/fonts)."""
import importlib
import sys
import time

if __name__ == "__main__":
    for nome in sys.argv[1:]:
        t = time.time()
        importlib.import_module(nome + "_3d").gera()
        print(nome, round(time.time() - t, 1), "s")
