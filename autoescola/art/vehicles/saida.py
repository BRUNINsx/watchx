"""Do sólido ao arquivo: UV do atlas, oclusão assada nos vértices e GLB."""
import json
import os
import struct

import bpy
import numpy as np

import atlas
from solido import TAMPA, junta

A = np.array


class Modelo:
    """Peças de um arquivo .glb: nome -> (sólido no espaço do veículo, pivô, rotação do nó)."""

    def __init__(self, nome):
        self.nome = nome
        self.pecas = {}
        self.extra = {}                         # nome -> função(v) -> CUSTOM0 (n, 4) ou UV2 (n, 2)
        self.solta = set()                      # sem oclusão (acessórios, faixa)

    def poe(self, nome, sol, pivo=(0, 0, 0), M=None):
        """Acrescenta à peça; o pivô vale o da primeira vez."""
        sol = junta(sol) if isinstance(sol, (list, tuple)) else sol
        if sol is None or not len(sol.lv):
            return
        if nome in self.pecas:
            s, p, m = self.pecas[nome]
            self.pecas[nome] = (junta([s, sol]), p, m)
        else:
            self.pecas[nome] = (sol, A(pivo, float), np.eye(3) if M is None else M)

    def tris(self, roda="wheel_"):
        """Triângulos à vista: um jogo de rodas, sem acessórios."""
        total, vistos = 0, set()
        for n, (s, _, _) in self.pecas.items():
            if n.startswith("acc_"):
                continue
            if n.startswith("wheel_") or n.startswith("wheelr_"):
                fam = n.split("_")[0]
                if fam in vistos:
                    continue
                vistos.add(fam)
            total += s.tris() * self.vezes(n)
        return total

    def vezes(self, n):
        return self.rodas.get(n.split("_")[0], 1) if n.startswith(("wheel_", "wheelr_", "hub")) else 1

    rodas = {}


def _planifica(s):
    """Triângulos soltos: posição, normal, UV do atlas."""
    s = s.sem(TAMPA)
    me = s._bpy("saida")
    me.calc_loop_triangles()
    t = np.zeros(len(me.loop_triangles) * 3, int)
    me.loop_triangles.foreach_get("loops", t)
    tp = np.zeros(len(me.loop_triangles), int)
    me.loop_triangles.foreach_get("polygon_index", tp)
    bpy.data.meshes.remove(me)
    uv = np.zeros((len(s.lv), 2))
    c = s.conta()
    dono = np.repeat(np.arange(len(c)), c)
    mats = A(s.m, dtype=object)
    for m in set(s.m):
        k = mats[dono] == m
        if m.startswith("#"):
            q = s.t[k]
            x, y = atlas.atlas_uv(m[1:], np.clip(q[:, 0], 0, 1), np.clip(q[:, 1], 0, 1))
            uv[k] = np.stack([x, y], 1)
        else:
            uv[k] = atlas.swatch(m)
    v, n, uv = s.v[s.lv][t], s.n[t], uv[t]
    a, b, cc = v[0::3], v[1::3], v[2::3]
    ok = np.linalg.norm(np.cross(b - a, cc - a), axis=1) > 1e-9
    ok = np.repeat(ok, 3)
    return v[ok], n[ok], uv[ok]


def _oclusao(planas, chao, amostras, dist):
    """AO por canto com o Cycles, todas as peças na cena ao mesmo tempo."""
    v = np.concatenate([p[0] for p in planas])
    n = np.concatenate([p[1] for p in planas])
    k = len(v) // 3
    me = bpy.data.meshes.new("ao")
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", (v + n * 0.0008).ravel())
    me.loops.add(len(v))
    me.loops.foreach_set("vertex_index", np.arange(len(v)))
    me.polygons.add(k)
    me.polygons.foreach_set("loop_start", np.arange(k) * 3)
    me.update(calc_edges=True)
    me.normals_split_custom_set(n.tolist())
    cor = me.color_attributes.new("ao", "FLOAT_COLOR", "CORNER")
    me.color_attributes.active_color = cor
    ob = bpy.data.objects.new("ao", me)
    sc = bpy.context.scene
    sc.collection.objects.link(ob)
    extra = []
    if chao is not None:
        bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, 0))
        g = bpy.context.active_object
        g.rotation_euler = (np.pi / 2, 0, 0)
        g.location = (0, chao, 0)
        extra.append(g)
    sc.render.engine = "CYCLES"
    sc.cycles.device, sc.cycles.samples = "CPU", amostras
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    sc.world.light_settings.distance = dist
    for o in sc.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.bake(type="AO", target="VERTEX_COLORS", margin=0)
    c = np.zeros(len(v) * 4)
    cor.data.foreach_get("color", c)
    ao = c.reshape(-1, 4)[:, 0]
    for o in [ob] + extra:
        m = o.data
        bpy.data.objects.remove(o)
        bpy.data.meshes.remove(m)
    # Mesmo ponto e mesma normal: média, que tira o granulado.
    chave = np.round(np.concatenate([v * 500, n * 6], 1)).astype(np.int64)
    _, inv = np.unique(chave, axis=0, return_inverse=True)
    inv = inv.ravel()
    media = np.bincount(inv, ao) / np.bincount(inv)
    return 0.3 + 0.7 * np.clip(media[inv] ** 0.8 * 1.08, 0.0, 1.0)


def grava(mod, pasta, sufixo="", amostras=24, dist=0.6, chao=0.0):
    nomes = [n for n in mod.pecas if len(mod.pecas[n][0].lv)]
    planas = {n: _planifica(mod.pecas[n][0]) for n in nomes}
    livres = [n for n in nomes if n.startswith(("acc_", "school", "glass", "window", "wheel", "hub")) or n in mod.solta]
    dentro = [n for n in nomes if n not in livres]
    ao = {}
    if dentro:
        tudo = _oclusao([planas[n] for n in dentro], chao, amostras, dist)
        i = 0
        for n in dentro:
            ao[n] = tudo[i:i + len(planas[n][0])]
            i += len(planas[n][0])
    for n in livres:
        roda = n.startswith(("wheel", "hub"))
        ao[n] = _oclusao([planas[n]], None, amostras, 0.12) if roda else np.ones(len(planas[n][0]))
    bin_, views, acc, meshes, nodes = bytearray(), [], [], [], []

    def buf(dados, tipo, comp, norm=False, alvo=34962, lim=False):
        while len(bin_) % 4:
            bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": dados.nbytes, "target": alvo})
        bin_.extend(dados.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": comp, "count": len(dados), "type": tipo}
        if norm:
            a["normalized"] = True
        if lim:
            a["min"], a["max"] = [float(x) for x in dados.min(0)], [float(x) for x in dados.max(0)]
        acc.append(a)
        return len(acc) - 1

    for nome in nomes:
        v, n, uv = planas[nome]
        _, pivo, M = mod.pecas[nome]
        extra = mod.extra.get(nome)
        cols = [((v - pivo) @ M).astype("<f4"), (n @ M).astype("<f4"), uv.astype("<f4"), np.repeat((ao[nome] * 255).round()[:, None], 4, 1).astype("u1")]
        cols[3][:, 3] = 255
        if extra is not None:
            cols.append(extra(v).astype("<f4"))
        chave = np.concatenate([np.round(cols[0] * 20000), np.round(cols[1] * 60), np.round(cols[2] * 8192), cols[3][:, :1] // 4] + ([np.round(cols[4] * 1000)] if extra is not None else []), 1).astype(np.int64)
        _, pri, inv = np.unique(chave, axis=0, return_index=True, return_inverse=True)
        inv = inv.ravel()
        c = [x[pri] for x in cols]
        at = {"POSITION": buf(c[0], "VEC3", 5126, lim=True), "NORMAL": buf(c[1], "VEC3", 5126), "TEXCOORD_0": buf(c[2], "VEC2", 5126), "COLOR_0": buf(c[3], "VEC4", 5121, True)}
        if extra is not None and c[4].shape[1] == 2:
            at["TEXCOORD_1"] = buf(c[4], "VEC2", 5126)
        elif extra is not None:
            at["TEXCOORD_1"] = buf(np.zeros((len(pri), 2), "<f4"), "VEC2", 5126)
            at["TEXCOORD_2"] = buf(np.ascontiguousarray(c[4][:, :2]), "VEC2", 5126)
            at["TEXCOORD_3"] = buf(np.ascontiguousarray(c[4][:, 2:]), "VEC2", 5126)
        idx = inv.astype("<u4") if len(pri) > 65535 else inv.astype("<u2")
        ind = buf(idx, "SCALAR", 5125 if len(pri) > 65535 else 5123, alvo=34963)
        meshes.append({"name": nome, "primitives": [{"attributes": at, "indices": ind, "material": 0}]})
        no = {"name": nome, "mesh": len(meshes) - 1, "translation": [float(x) for x in pivo]}
        if not np.allclose(M, np.eye(3)):
            no["rotation"] = _quat(M)
        nodes.append(no)
    while len(bin_) % 4:
        bin_.append(0)
    doc = {"asset": {"version": "2.0", "generator": "autoescola"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes,
           "materials": [{"name": "corpo"}], "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    cam = os.path.join(pasta, mod.nome + sufixo + ".glb")
    with open(cam, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(bin_)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(bin_), b"BIN\0") + bytes(bin_))
    _importacao(cam, sufixo == "")
    return cam


def _quat(M):
    import mathutils
    q = mathutils.Matrix(M.tolist()).to_quaternion()
    return [q.x, q.y, q.z, q.w]


def _importacao(glb, _nivel0):
    """Importação enxuta: sem tangentes, sem animação, sem níveis automáticos."""
    cam = glb + ".import"
    if os.path.exists(cam):
        return
    with open(cam, "w") as f:
        f.write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[deps]\n\nsource_file="res://assets/vehicles/%s"\n\n[params]\n\n'
                'nodes/apply_root_scale=true\nnodes/root_scale=1.0\nmeshes/ensure_tangents=false\nmeshes/generate_lods=false\nmeshes/create_shadow_meshes=false\n'
                'meshes/light_baking=0\nmeshes/force_disable_compression=false\nanimation/import=false\nmaterials/extract=0\n' % os.path.basename(glb))
