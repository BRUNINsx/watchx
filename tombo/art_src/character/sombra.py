"""Malha que só projeta sombra, uma por peça: casca fechada, sem costura de UV e bem leve.

O LOD do importador não serve aqui: ele para nas costuras do atlas (tênis e cabelo
cacheado entravam inteiros na sombra) e guarda o forro das roupas, que ninguém vê."""
import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import peca as pc

ENCOLHE = 0.017   # m para dentro: a sombra do corpo não mancha a própria roupa
# Triângulos por peça; quem dá o tamanho é a silhueta (dedos e mechas pedem mais).
ALVO = {"pele_cabeca": 320, "pele_bracos": 520, "pele_maos": 400, "pele_pernas": 240, "top": 660, "bottom": 560,
        "shoes": 320, "hair": 440, "hat": 320}
SEM_SOMBRA = ("rosto", "face")   # não mudam a silhueta


def _casca(p):
    """Só o lado de fora, soldado e com as aberturas tampadas."""
    q = pc.solda(pc.so_faces(p, (p.face_tipo == 0) & (p.sup == 0)))
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in q.V]
    for t in q.T:
        if len(set(t)) == 3 and bm.faces.get([vs[i] for i in t]) is None:
            bm.faces.new([vs[i] for i in t])
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    return bm, q


def malha(p, alvo, funde=False):
    """funde: várias ilhas que se cruzam (sola, cano, mechas) viram antes um volume só."""
    bm, q = _casca(p)
    me = bpy.data.meshes.new("sombra")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("sombra", me)
    bpy.context.collection.objects.link(ob)
    if funde:
        r = ob.modifiers.new("r", "REMESH")
        r.mode, r.voxel_size = "VOXEL", 0.006
        ob.modifiers.new("t", "TRIANGULATE")
    grau = bpy.context.evaluated_depsgraph_get()
    n = len(ob.evaluated_get(grau).data.polygons)
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, alvo / n)
    fino = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    fino.calc_loop_triangles()
    V = np.array([v.co for v in fino.vertices])
    T = np.array([t.vertices[:] for t in fino.loop_triangles])
    bpy.data.objects.remove(ob)
    # Pesos: do ponto mais próximo na peça original, para dobrar junto com ela.
    arv = BVHTree.FromPolygons([tuple(v) for v in q.V], [tuple(int(i) for i in t) for t in q.T])
    W = np.zeros((len(V), q.W.shape[1]))
    for i, v in enumerate(V):
        co, _, f, _ = arv.find_nearest(Vector(v))
        d = np.linalg.norm(q.V[q.T[f]] - np.array(co), axis=1) + 1e-5
        W[i] = (q.W[q.T[f]] / d[:, None]).sum(0) / (1 / d).sum()
    s = pc.Peca(V, T, tipo=p.tipo)
    n = np.zeros_like(V)
    for k in range(3):
        n[T[:, k]] = s.N[:, k]
    # Braço, dedo e aba são finos: encolher o mesmo tanto os faria sumir na sombra.
    casca = s.bvh()
    fundo = [casca.ray_cast(Vector(v - m * 1e-4), Vector(-m), 0.2)[3] for v, m in zip(V, n)]
    s.V = V - n * np.minimum(ENCOLHE, 0.2 * np.array([d or 0.2 for d in fundo]))[:, None]
    s.W = W / W.sum(1, keepdims=True)
    return s


def de_todas(pecas):
    out = {}
    for nome, p in pecas.items():
        if nome.startswith(SEM_SOMBRA):
            continue
        alvo = ALVO.get(nome) or ALVO[nome.split("_")[0]]
        out["sombra_" + nome] = malha(p, alvo, nome.startswith(("shoes", "hair")))
    return out
