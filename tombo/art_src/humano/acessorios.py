"""Capacete, cone, óculos de proteção e moicano vêm do modelo da 0.2.1 e são ajustados à cabeça nova.
Uso: python -I acessorios.py voluntario_0.2.1.glb voluntario.glb saida.glb"""
import json
import struct
import sys

import numpy as np

FICA = ("hat_capacete", "hat_cone", "face_protecao", "hair_moicano", "hair_moicano_chapeu")


def le(p):
    raw = open(p, "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + n]), bytearray(raw[20 + n + 8:])


def pos(g, b, nome):
    m = next(m for m in g["meshes"] if m["name"] == nome)
    out = []
    for p in m["primitives"]:
        a = g["accessors"][p["attributes"]["POSITION"]]
        out.append(np.frombuffer(b, "<f4", a["count"] * 3, g["bufferViews"][a["bufferView"]]["byteOffset"]).reshape(-1, 3).copy())
    return out


def caixa(g, b, nome, corte):
    """Crânio acima das orelhas: centro, meia largura, meia profundidade e topo."""
    V = np.concatenate(pos(g, b, nome))
    topo = V[:, 1].max()
    f = V[V[:, 1] > topo - corte]
    return (f.min(0) + f.max(0)) / 2, np.ptp(f, 0) / 2, topo


gv, bv = le(sys.argv[1])
gn, bn = le(sys.argv[2])
c0, h0, t0 = caixa(gv, bv, "pele_cabeca", 0.09)
c1, h1, t1 = caixa(gn, bn, "rosto", 0.09)
e = h1 / h0
print("crânio antigo", c0.round(3), h0.round(3), round(float(t0), 3), "novo", c1.round(3), h1.round(3), round(float(t1), 3))
AJUSTE = {"hat_capacete": (1.02, 0.002), "hat_cone": (1.0, -0.004), "face_protecao": (1.02, 0.0), "hair_moicano": (1.075, 0.004), "hair_moicano_chapeu": (1.06, 0.0)}
for m in gv["meshes"]:
    nome = m["name"].replace("sombra_", "")
    if nome not in FICA:
        continue
    k, dy = AJUSTE[nome]
    for p in m["primitives"]:
        a = gv["accessors"][p["attributes"]["POSITION"]]
        o = gv["bufferViews"][a["bufferView"]]["byteOffset"]
        V = np.frombuffer(bv, "<f4", a["count"] * 3, o).reshape(-1, 3).copy()
        s = np.array([e[0], (e[0] + e[2]) / 2, e[2]]) * k
        V = (V - [c0[0], t0, c0[2]]) * s + [c1[0], t1 + dy, c1[2]]
        V = V.astype("<f4")
        bv[o:o + V.nbytes] = V.tobytes()
        a["min"], a["max"] = V.min(0).tolist(), V.max(0).tolist()
# Compacta: só o que ficou.
fica = [i for i, m in enumerate(gv["meshes"]) if m["name"].replace("sombra_", "") in FICA]
novo = {i: j for j, i in enumerate(fica)}
usados, vistas, out = {}, [], bytearray()


def copia(i):
    if i in usados:
        return usados[i]
    a = dict(gv["accessors"][i])
    v = dict(gv["bufferViews"][a["bufferView"]])
    while len(out) % 4:
        out.append(0)
    ini = v.get("byteOffset", 0)
    v["byteOffset"] = len(out)
    out.extend(bv[ini:ini + v["byteLength"]])
    vistas.append(v)
    a["bufferView"] = len(vistas) - 1
    acs.append(a)
    usados[i] = len(acs) - 1
    return usados[i]


acs = []
gv["meshes"] = [gv["meshes"][i] for i in fica]
for m in gv["meshes"]:
    for p in m["primitives"]:
        p["attributes"] = {k: copia(v) for k, v in p["attributes"].items()}
        p["indices"] = copia(p["indices"])
s = gv["skins"][0]
s["inverseBindMatrices"] = copia(s["inverseBindMatrices"])
fora = {i for i, n in enumerate(gv["nodes"]) if "mesh" in n and n["mesh"] not in novo}
for i, n in enumerate(gv["nodes"]):
    if "children" in n:
        n["children"] = [c for c in n["children"] if c not in fora]
    if i in fora:
        gv["nodes"][i] = {"name": f"vago{i}"}
    elif "mesh" in n:
        n["mesh"] = novo[n["mesh"]]
gv["accessors"], gv["bufferViews"] = acs, vistas
while len(out) % 4:
    out.append(0)
gv["buffers"] = [{"byteLength": len(out)}]
js = json.dumps(gv, separators=(",", ":")).encode()
js += b" " * (-len(js) % 4)
with open(sys.argv[3], "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(out)))
    f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(out), b"BIN\0") + bytes(out))
print("ok", len(out), [m["name"] for m in gv["meshes"]])
