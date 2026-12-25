"""Oclusão de ambiente por vértice e gravação em .glb."""
import json
import math
import multiprocessing as mp
import struct

import bpy  # noqa: F401 (carrega mathutils e bmesh)
import numpy as np

_BVH = None


def _raios(n):
    """Direções na semiesfera +Z com distribuição de cosseno."""
    k = np.arange(n) + 0.5
    r, a = np.sqrt(k / n), k * 2.399963
    return np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)


def _ao_lote(args):
    pos, nrm, dist, n = args
    dirs = _raios(n)
    out = np.empty(len(pos), np.float32)
    cast = _BVH.ray_cast
    for i in range(len(pos)):
        z = nrm[i]
        x = np.cross((0.0, 1.0, 0.0) if abs(z[1]) < 0.9 else (1.0, 0.0, 0.0), z)
        x /= max(math.sqrt(x @ x), 1e-9)
        d = dirs @ np.stack([x, np.cross(z, x), z])
        o = (pos[i] + z * 0.02).tolist()
        soma = 0.0
        for v in d.tolist():
            _, face, _, h = cast(o, v, dist)
            # Raio que sai por dentro de outro sólido não é sombra.
            if h is not None and face[0] * v[0] + face[1] * v[1] + face[2] * v[2] < 0:
                soma += 1.0 - (h / dist) * (h / dist)
        out[i] = max(1.0 - 0.9 * soma / n, 0.35)
    return out


def oclusao(malhas, dist=3.5, n=24, extra=None, chao=None):
    """Grava 'ao' em cada malha. extra = outras malhas que só fazem sombra."""
    global _BVH
    from mathutils.bvhtree import BVHTree
    V, F, base = [], [], 0
    for m in list(malhas) + list(extra or []):
        V.append(m["pos"])
        F.append(m["idx"].astype(np.int64) + base)
        base += len(m["pos"])
    if chao is not None:
        q = 60.0
        V.append(np.array([(-q, chao, -q), (-q, chao, q), (q, chao, q), (q, chao, -q)], np.float32))
        F.append(np.array([(0, 1, 2), (0, 2, 3)]) + base)
    _BVH = BVHTree.FromPolygons(np.concatenate(V).tolist(), np.concatenate(F).tolist(), all_triangles=True)
    todos = np.concatenate([np.hstack([m["pos"], m["nrm"]]) for m in malhas])
    # Vértices repetidos (mesmo ponto e normal) calculam uma vez só.
    unico, volta = np.unique(np.round(todos, 2), axis=0, return_inverse=True)
    lotes = [(l[:, :3].astype(float), l[:, 3:].astype(float), dist, n) for l in np.array_split(unico, max(1, len(unico) // 3000))]
    if len(lotes) > 2:
        with mp.get_context("fork").Pool(3) as pool:
            ao = np.concatenate(pool.map(_ao_lote, lotes))
    else:
        ao = np.concatenate([_ao_lote(l) for l in lotes])
    ao, i = ao[volta.reshape(-1)], 0
    for m in malhas:
        m["ao"] = ao[i:i + len(m["pos"])]
        i += len(m["pos"])


def soldar(m):
    """Junta vértices idênticos: menos memória e melhor uso do cache da GPU."""
    ao = m.get("ao", np.ones(len(m["pos"]), np.float32))
    chave = np.hstack([np.round(m["pos"], 4), np.round(m["nrm"], 2), np.round(m["uv"], 4), m["cam"][:, None],
                       np.round(m["brilho"], 2)[:, None], np.round(m["cor"], 3), np.round(ao, 2)[:, None]]).astype(np.float32)
    _, primeiro, volta = np.unique(chave.view([("", np.float32)] * chave.shape[1]).reshape(-1), return_index=True, return_inverse=True)
    r = {k: v[primeiro] for k, v in m.items() if k != "idx"}
    r["idx"] = volta.reshape(-1)[m["idx"].reshape(-1)].reshape(-1, 3).astype(np.uint32)
    t = r["idx"]
    r["idx"] = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    return r


def gravar_glb(caminho, nos):
    """nos = [(nome, malha, material)]. Um nó e uma superfície por malha."""
    bin_, views, acc, meshes, nodes, mats = bytearray(), [], [], [], [], []

    def acessor(a, tipo, comp, alvo, norm=False, limites=False):
        while len(bin_) % 4:
            bin_.append(0)
        dados = a.tobytes()
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(dados), "target": alvo})
        bin_.extend(dados)
        x = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": tipo}
        if norm:
            x["normalized"] = True
        if limites:
            x["min"], x["max"] = a.min(0).astype(float).tolist(), a.max(0).astype(float).tolist()
        acc.append(x)
        return len(acc) - 1

    for nome, m, mat in nos:
        m = soldar(m)
        if mat not in mats:
            mats.append(mat)
        ao = m.get("ao", np.ones(len(m["pos"]), np.float32))
        rgba = (np.clip(np.hstack([m["cor"], ao[:, None]]), 0, 1) * 255 + 0.5).astype(np.uint8)
        at = {
            "POSITION": acessor(m["pos"].astype(np.float32), "VEC3", 5126, 34962, limites=True),
            "NORMAL": acessor(m["nrm"].astype(np.float32), "VEC3", 5126, 34962),
            "TEXCOORD_0": acessor(m["uv"].astype(np.float32), "VEC2", 5126, 34962),
            "TEXCOORD_1": acessor(np.stack([m["cam"], m["brilho"]], 1).astype(np.float32), "VEC2", 5126, 34962),
            "COLOR_0": acessor(rgba, "VEC4", 5121, 34962, norm=True),
        }
        curto = len(m["pos"]) < 65536
        idx = m["idx"].reshape(-1).astype(np.uint16 if curto else np.uint32)
        meshes.append({"name": nome, "primitives": [{"attributes": at, "indices": acessor(idx, "SCALAR", 5123 if curto else 5125, 34963), "material": mats.index(mat)}]})
        nodes.append({"name": nome, "mesh": len(meshes) - 1})
    g = {"asset": {"version": "2.0", "generator": "TOMBO"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}],
         "nodes": nodes, "meshes": meshes, "materials": [{"name": n} for n in mats], "accessors": acc, "bufferViews": views,
         "buffers": [{"byteLength": len(bin_)}]}
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    bin_ += b"\0" * (-len(bin_) % 4)
    with open(caminho, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))
