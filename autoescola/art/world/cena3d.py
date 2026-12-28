"""Grava o mapa: assets/world/<id>.glb (malhas por bloco e colisão do chão),
<id>_cena.json (caixas de colisão, árvores, postes, focos) e <id>_luz.webp
(mancha de luz dos postes vista de cima + altura do chão)."""
import json
import math
import os

import numpy as np
from PIL import Image

from malha3d import grava_glb, recorta

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/world")


class Cena:
    def __init__(self, piso):
        self.piso = piso
        self.d = {"caixas": [], "postes": [], "arvores": [], "focos": []}

    def caixa(self, x, y, z, w, h, d, yaw=0.0, tipo="concrete"):
        """Colisão em caixa: centro da base, tamanho e giro em radianos."""
        self.d["caixas"].append([round(float(v), 3) for v in (x, y, z, w, h, d, yaw)])


REGIAO = 192.0


def grava(nome, piso, predios, miudos, cena, limite, celula=96.0, fundo=None):
    """O chão e a colisão ficam num arquivo só; prédios e peças de rua, um por região."""
    nos, regioes, tris = [], {}, {}
    for rot, m, cel in (("chao", piso.m, celula * 1.5), ("fundo", fundo, 400.0), ("predio", predios, REGIAO), ("miudo", miudos, celula)):
        j = m.junta() if m is not None else None
        if j is None:
            continue
        tris[rot] = len(j["i"])
        for (a, b), q in recorta(j, cel):
            no = (f"{rot}_{a}_{b}".replace("-", "m"), q, "cenario")
            if rot in ("chao", "fundo"):
                nos.append(no)
            else:
                k = (math.floor(a * cel / REGIAO), math.floor(b * cel / REGIAO))
                regioes.setdefault(k, []).append(no)
    for sup, lista in piso.col.items():
        P = np.vstack(lista)
        m = {"p": P, "i": np.arange(len(P)).reshape(-1, 3), "n": P, "uv": P[:, :2], "x": P[:, :2], "c": P}
        for (a, b), q in recorta(m, 192.0):
            nos.append((f"{sup}_{a}_{b}".replace("-", "m") + "-colonly", q, None))
    pasta = os.path.join(RAIZ, nome)
    os.makedirs(pasta, exist_ok=True)
    _glb(os.path.join(RAIZ, nome + ".glb"), nos)
    novos = set()
    cena.d["regioes"] = []
    for (a, b), lista in sorted(regioes.items()):
        arq = f"r_{a}_{b}.glb".replace("-", "m")
        novos.add(arq)
        _glb(os.path.join(pasta, arq), lista)
        cena.d["regioes"].append([arq, (a + 0.5) * REGIAO, (b + 0.5) * REGIAO])
    for f in os.listdir(pasta):
        if f.endswith(".glb") and f not in novos:
            os.remove(os.path.join(pasta, f))
            if os.path.exists(os.path.join(pasta, f + ".import")):
                os.remove(os.path.join(pasta, f + ".import"))
    cena.d["limite"] = list(limite)
    _luz(nome, cena, piso, limite)
    with open(os.path.join(RAIZ, nome + "_cena.json"), "w") as f:
        json.dump(cena.d, f, separators=(",", ":"))
    kb = os.path.getsize(os.path.join(RAIZ, nome + ".glb")) + sum(os.path.getsize(os.path.join(pasta, f)) for f in novos)
    print(nome, tris, "tris;", len(regioes), "regiões;", len(cena.d["caixas"]), "caixas;", kb // 1024, "KB")


def _glb(arq, nos):
    """Grava o arquivo e, na primeira vez, um .import sem simplificação automática
    (ela rasga fios e placas)."""
    grava_glb(arq, nos)
    if not os.path.exists(arq + ".import"):
        fonte = "res://assets/world/" + os.path.relpath(arq, RAIZ)
        with open(arq + ".import", "w") as f:
            f.write(f'[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\nsource_file="{fonte}"\n\n[params]\n\n'
                    "meshes/ensure_tangents=true\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=true\nmeshes/light_baking=0\nanimation/import=false\n")


def _luz(nome, cena, piso, limite, passo=1.0):
    x0, z0, x1, z1 = limite
    w, h = int((x1 - x0) / passo), int((z1 - z0) / passo)
    gx, gz = np.meshgrid(x0 + (np.arange(w) + 0.5) * passo, z0 + (np.arange(h) + 0.5) * passo)
    L = np.zeros((h, w))
    for x, y, z in cena.d["postes"]:
        a, b = int((x - x0) / passo), int((z - z0) / passo)
        s = np.s_[max(0, b - 24):b + 25, max(0, a - 24):a + 25]
        r = np.hypot(gx[s] - x, gz[s] - z)
        k = 8.0
        L[s] += (k / np.hypot(r, k)) ** 4 * np.clip(1 - (r / 24) ** 2, 0, 1)
    rel = np.zeros((h, w))
    if any(abs(piso.h.f(x, z)) > 0.01 for x in gx[0, ::20] for z in gz[::20, 0]):
        rel[::4, ::4] = [[piso.h(x, z) for x in gx[0, ::4]] for z in gz[::4, 0]]
        rel = np.repeat(np.repeat(rel[::4, ::4], 4, 0), 4, 1)[:h, :w]
    im = np.dstack([np.clip(L, 0, 1), np.clip(rel / 32, 0, 1), np.zeros((h, w))])
    Image.fromarray((im * 255 + 0.5).astype(np.uint8)).save(os.path.join(RAIZ, nome + "_luz.webp"), quality=92)
