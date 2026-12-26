"""Gera assets/props/objetos.glb (todos os objetos) e assets/props/cacos.glb.

Uso: /opt/blender-venv/bin/python -I art_src/world/objetos.py
Um nó por peça; "id__parte" são as partes móveis dos mecanismos.
"""
import os
import sys

import bpy  # noqa: F401 (precisa vir antes do bmesh)
import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import objetos_a
import objetos_b
import objetos_c
import objetos_d
import saida
from geo import Malha

OUT = os.path.join(AQUI, "../../assets/props")
AUX = {"faixa", "tabuas", "rampa", "vidraca", "cor", "rot", "mover"}


def modelos():
    for mod in (objetos_a, objetos_b, objetos_c, objetos_d):
        for nome, f in vars(mod).items():
            if callable(f) and getattr(f, "__module__", "") == mod.__name__ and nome not in AUX and not nome.startswith("_"):
                yield nome, f


def cacos():
    """Pedaços genéricos de ~1 m; o jogo escala, tinge e reaproveita."""
    import bmesh
    r = np.random.default_rng(12)
    tipos = {"madeira": ("madeira", (1.0, 0.22, 0.5), 0.12), "tijolo": ("tijolo", (1.0, 0.6, 0.6), 0.10), "concreto": ("concreto", (1.0, 0.75, 0.85), 0.25),
             "metal": ("metal", (1.0, 0.10, 0.8), 0.10), "plastico": ("liso", (1.0, 0.16, 0.8), 0.18), "vidro": ("liso", (1.0, 0.03, 0.8), 0.45),
             "polpa": ("liso", (1.0, 0.7, 0.8), 0.25), "papelao": ("liso", (1.0, 0.03, 0.8), 0.15), "terra": ("terra", (1.0, 0.8, 0.9), 0.25)}
    for nome, (camada, dim, jit) in tipos.items():
        bm = bmesh.new()
        n = 14 if nome in ("concreto", "polpa", "terra") else 8
        for i in range(n):
            s = np.array([(i & 1) * 2 - 1, ((i >> 1) & 1) * 2 - 1, ((i >> 2) & 1) * 2 - 1], float) if i < 8 else r.normal(size=3)
            if i >= 8:
                s /= np.linalg.norm(s) / 1.15
            bm.verts.new((s * (1 - r.random(3) * jit * 1.6) * np.array(dim) / 2).tolist())
        h = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=list({v for v in h["geom_interior"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.verts.index_update()
        m = Malha()
        m.crua([v.co[:] for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], camada, 1.0, 0.9 if nome == "vidro" else 0.0, suave=False)
        bm.free()
        yield nome, m


def main():
    nos, total = [], 0
    for nome, f in modelos():
        m = Malha()
        f(m)
        j = m.juntar()
        saida.oclusao([j], dist=0.9, n=32, chao=None if "__" in nome else 0.0)
        tri = len(j["idx"])
        total += tri
        if tri > 1500:
            print("pesado:", nome, tri)
        nos.append((nome, j, "vidro_objeto" if nome in ("janela_vidro__vidro", "vitrine") else "objeto"))
    saida.gravar_glb(os.path.join(OUT, "objetos.glb"), nos)
    saida.gravar_glb(os.path.join(OUT, "cacos.glb"), [(n, m.juntar(), "objeto") for n, m in cacos()])
    print(len(nos), "peças,", total, "triângulos")


main()
