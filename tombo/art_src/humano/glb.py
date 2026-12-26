"""Escreve o GLB: malhas novas sobre os nós e a pele do UAL2, para o descanso sair idêntico."""
import json
import os
import struct

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(AQUI, "../character/base_ual2.glb")


def _base():
    raw = open(BASE, "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + n]), raw[20 + n + 8:]


def ossos_da_pele():
    g, _ = _base()
    return [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]


def _quatro(W):
    j = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, j, 1)
    w[w < 0.004] = 0
    w /= w.sum(1, keepdims=True)
    q = np.round(w * 65535).astype(int)
    q[np.arange(len(q)), q.argmax(1)] += 65535 - q.sum(1)
    j[w == 0] = 0
    return j.astype("u1"), q.astype("<u2")


def _tangentes(p, N):
    a, b, c = (p.V[p.T[:, i]] for i in range(3))
    u = p.UV * [1, -1]
    d1, d2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]
    r = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(np.abs(r) < 1e-14, 1e-14, r)[:, None]
    S = ((b - a) * d2[:, 1:] - (c - a) * d1[:, 1:]) / r
    B = ((c - a) * d1[:, :1] - (b - a) * d2[:, :1]) / r
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1, keepdims=True)
    S, B = S * area, B * area
    # Junta por ponto e por lado do espelho da UV.
    lado = np.sign(r[:, 0]).astype(int)
    ch = np.repeat(lado, 3) * 0 + (p.T.reshape(-1) * 2 + np.repeat(lado > 0, 3))
    uvk = np.round(u.reshape(-1, 2), 4)
    _, inv = np.unique(np.column_stack([ch, uvk]), axis=0, return_inverse=True)
    inv = inv.ravel()
    s, bt = np.zeros((inv.max() + 1, 3)), np.zeros((inv.max() + 1, 3))
    np.add.at(s, inv, np.repeat(S, 3, 0))
    np.add.at(bt, inv, np.repeat(B, 3, 0))
    n = N[p.T.reshape(-1)]
    t = s[inv] - n * (s[inv] * n).sum(1, keepdims=True)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-12)
    w = np.sign((np.cross(n, t) * bt[inv]).sum(1))
    w[w == 0] = 1
    return np.column_stack([t, w])


def exporta(pecas, saida, materiais):
    """pecas: {nome: Peca}; p.sup é o índice em `materiais`. "sombra_*" leva só posição, normal e pesos."""
    g, binario = _base()
    out, vistas, acs = bytearray(), [], []

    def grava(arr, tipo, comp, alvo=None, limites=False, norm=False):
        while len(out) % 4:
            out.append(0)
        arr = np.ascontiguousarray(arr)
        vistas.append({"buffer": 0, "byteOffset": len(out), "byteLength": arr.nbytes, **({"target": alvo} if alvo else {})})
        out.extend(arr.tobytes())
        a = {"bufferView": len(vistas) - 1, "componentType": comp, "count": len(arr) if arr.ndim > 1 else arr.size, "type": tipo}
        if norm:
            a["normalized"] = True
        if limites:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        acs.append(a)
        return len(acs) - 1
    pele = g["skins"][0]
    a = g["accessors"][pele["inverseBindMatrices"]]
    bv = g["bufferViews"][a["bufferView"]]
    ibm = np.frombuffer(binario, "<f4", a["count"] * 16, bv.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 16)
    velhos = [i for i, nd in enumerate(g["nodes"]) if "mesh" in nd]
    pele["inverseBindMatrices"] = grava(ibm.copy(), "MAT4", 5126)
    g["meshes"] = []
    g["materials"] = [{"name": n, "pbrMetallicRoughness": {"metallicFactor": 0}} for n in materiais]
    pai = next(nd for nd in g["nodes"] if any(c in velhos for c in nd.get("children", [])))
    pai["children"] = [c for c in pai["children"] if c not in velhos]
    livres = list(velhos)
    for nome, p in pecas.items():
        N = getattr(p, "N", None)
        N = p.normais() if N is None else N
        prims = []
        so_sombra = nome.startswith("sombra_")
        TG = None if so_sombra else _tangentes(p, N)
        for s in sorted(set(p.sup.tolist())):
            f = np.flatnonzero(p.sup == s)
            idx = p.T[f].reshape(-1)
            if so_sombra:
                v, inv = np.unique(idx, return_inverse=True)
            else:
                k = (f[:, None] * 3 + np.arange(3)).reshape(-1)
                uv, tg = p.UV.reshape(-1, 2)[k], TG[k]
                tin, ol = np.repeat(p.tinta[f], 3), np.repeat(p.olho[f], 3)
                ch = np.column_stack([idx, np.round(uv, 5), tg[:, 3], tin, ol])
                _, pri, inv = np.unique(ch, axis=0, return_index=True, return_inverse=True)
                v = idx[pri]
            j, w = _quatro(p.W[v])
            at = {"POSITION": grava(p.V[v].astype("<f4"), "VEC3", 5126, 34962, True),
                  "NORMAL": grava(N[v].astype("<f4"), "VEC3", 5126, 34962),
                  "JOINTS_0": grava(j, "VEC4", 5121, 34962), "WEIGHTS_0": grava(w, "VEC4", 5123, 34962, norm=True)}
            if not so_sombra:
                U = uv[pri] * [1, -1] + [0, 1]
                cor = np.column_stack([np.repeat(p.ao[v][:, None], 3, 1), tin[pri]])
                at |= {"TANGENT": grava(tg[pri].astype("<f4"), "VEC4", 5126, 34962),
                       "TEXCOORD_0": grava(U.astype("<f4"), "VEC2", 5126, 34962),
                       "TEXCOORD_1": grava(np.column_stack([p.gordo[v], ol[pri]]).astype("<f4"), "VEC2", 5126, 34962),
                       "COLOR_0": grava(np.round(np.clip(cor, 0, 1) * 255).astype("u1"), "VEC4", 5121, 34962, norm=True)}
            inv = inv.ravel()
            curto = len(v) < 65536
            pr = {"attributes": at, "indices": grava(inv.astype("<u2" if curto else "<u4"), "SCALAR", 5123 if curto else 5125, 34963), "material": s}
            if p.morfos:
                pr["targets"] = [{"POSITION": grava(d[v].astype("<f4"), "VEC3", 5126, 34962, True),
                                  "NORMAL": grava((p.normais(p.V + d)[v] - N[v]).astype("<f4"), "VEC3", 5126, 34962)} for d in p.morfos.values()]
            prims.append(pr)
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
    g["scenes"], g["scene"] = [{"name": "Voluntario", "nodes": [g["nodes"].index(pai)]}], 0
    g["skins"], g["accessors"], g["bufferViews"] = [pele], acs, vistas
    g["asset"] = {"version": "2.0", "generator": "TOMBO art_src/humano"}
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
