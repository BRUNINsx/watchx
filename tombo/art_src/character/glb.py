"""Escreve o GLB final reaproveitando os nós e a pele do UAL2: o descanso sai idêntico."""
import json
import struct

import numpy as np

from comum import BASE_GLB
from peca import so_faces
from pesos import quatro


def le_base():
    raw = open(BASE_GLB, "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + n]), raw[20 + n + 8:]


def ossos_da_pele():
    g, _ = le_base()
    return [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]


def _unicos(p):
    """Um vértice por combinação de posição, normal e UV."""
    m = len(p.T)
    idx = p.T.reshape(-1)
    n = np.round(p.N.reshape(-1, 3), 3)
    uv = np.round(p.UV.reshape(-1, 2), 6)
    duv, tg = p.DUV.reshape(-1, 2), p.TG.reshape(-1, 4)
    ch = np.column_stack([idx, n, uv, np.round(duv, 6), tg[:, 3]])
    _, pri, inv = np.unique(ch, axis=0, return_index=True, return_inverse=True)
    v = idx[pri]
    nn = p.N.reshape(-1, 3)[pri]
    nn = nn / np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
    return v, nn, p.UV.reshape(-1, 2)[pri], duv[pri], tg[pri], inv.reshape(m, 3)


def _yup(a):
    return np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)


def exporta(pecas, saida):
    """pecas: {nome: Peca}. Superfícies: p.sup (0 = material opaco, 1 = lente)."""
    g, binario = le_base()
    out = bytearray()
    vistas, acs = [], []

    def grava(arr, tipo, comp, alvo=None, limites=False):
        while len(out) % 4:
            out.append(0)
        arr = np.ascontiguousarray(arr)
        vistas.append({"buffer": 0, "byteOffset": len(out), "byteLength": arr.nbytes, **({"target": alvo} if alvo else {})})
        out.extend(arr.tobytes())
        a = {"bufferView": len(vistas) - 1, "componentType": comp, "count": len(arr) if arr.ndim > 1 else arr.size, "type": tipo}
        if limites:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        acs.append(a)
        return len(acs) - 1
    pele = g["skins"][0]
    a = g["accessors"][pele["inverseBindMatrices"]]
    bv = g["bufferViews"][a["bufferView"]]
    ibm = np.frombuffer(binario, dtype="<f4", count=a["count"] * 16, offset=bv.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 16)
    velhos = [i for i, nd in enumerate(g["nodes"]) if "mesh" in nd]
    pele["inverseBindMatrices"] = grava(ibm.copy(), "MAT4", 5126)
    g["meshes"] = []
    g["materials"] = [{"name": "Personagem", "pbrMetallicRoughness": {"roughnessFactor": 0.8, "metallicFactor": 0}},
                      {"name": "Lente", "alphaMode": "BLEND", "pbrMetallicRoughness": {"baseColorFactor": [0.55, 0.9, 1, 0.25], "metallicFactor": 0}}]
    pai = next(nd for nd in g["nodes"] if any(c in velhos for c in nd.get("children", [])))
    pai["children"] = [c for c in pai["children"] if c not in velhos]
    # Reaproveita o nó do manequim (e remove sobras) sem mexer nos índices dos ossos.
    livres = list(velhos)
    total = 0
    for nome, p in pecas.items():
        prims = []
        for s in sorted(set(p.sup.tolist())):
            q = _filtra(p, p.sup == s)
            v, n, uv, duv, tg, T = _unicos(q)
            j, w = quatro(q.W[v])
            at = {
                "POSITION": grava(_yup(q.V[v]).astype("<f4"), "VEC3", 5126, 34962, True),
                "NORMAL": grava(_yup(n).astype("<f4"), "VEC3", 5126, 34962),
                "TANGENT": grava(np.column_stack([_yup(tg[:, :3]), tg[:, 3]]).astype("<f4"), "VEC4", 5126, 34962),
                "TEXCOORD_0": grava(uv.astype("<f4"), "VEC2", 5126, 34962),
                "TEXCOORD_1": grava(q.uv2[v].astype("<f4"), "VEC2", 5126, 34962),
                "TEXCOORD_2": grava(duv.astype("<f4"), "VEC2", 5126, 34962),   # vira CUSTOM0 no Godot
                "COLOR_0": grava(np.clip(q.cor[v], 0, 1).astype("<f4"), "VEC4", 5126, 34962),
                "JOINTS_0": grava(j.astype("<u2"), "VEC4", 5123, 34962),
                "WEIGHTS_0": grava(w.astype("<f4"), "VEC4", 5126, 34962),
            }
            pr = {"attributes": at, "indices": grava(T.reshape(-1).astype("<u4"), "SCALAR", 5125, 34963), "material": s}
            if q.morfos:
                # O GL Compatibility some com malha de morfos que traz CUSTOM0; o shader cai na célula neutra.
                at.pop("TEXCOORD_2")
                pr["targets"] = [{"POSITION": grava(_yup(d[v]).astype("<f4"), "VEC3", 5126, 34962, True)} for d in q.morfos.values()]
            prims.append(pr)
            total += len(T)
        m = {"name": nome, "primitives": prims}
        if p.morfos:
            m["extras"] = {"targetNames": list(p.morfos)}
            m["weights"] = [0.0] * len(p.morfos)
        g["meshes"].append(m)
        nd = {"name": nome, "mesh": len(g["meshes"]) - 1, "skin": 0}
        if livres:
            i = livres.pop(0)
            g["nodes"][i] = nd
        else:
            i = len(g["nodes"])
            g["nodes"].append(nd)
        pai.setdefault("children", []).append(i)
    # Só o que está ligado à armadura entra na cena.
    raiz = g["nodes"].index(pai)
    g["scenes"] = [{"name": "Voluntario", "nodes": [raiz]}]
    g["scene"] = 0
    g["skins"] = [pele]
    g["accessors"], g["bufferViews"] = acs, vistas
    g["asset"] = {"version": "2.0", "generator": "TOMBO art_src/character"}
    for k in ("extensionsUsed", "extensionsRequired", "cameras", "extensions"):
        g.pop(k, None)
    while len(out) % 4:
        out.append(0)
    g["buffers"] = [{"byteLength": len(out)}]
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(saida, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(out)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js)
        f.write(struct.pack("<I4s", len(out), b"BIN\0") + bytes(out))
    return total


def _filtra(p, m):
    if m.all():
        return p
    q = so_faces(p, m)
    if all(np.abs(d).max() < 1e-9 for d in q.morfos.values()):
        q.morfos = {}
    return q
