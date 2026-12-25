"""Extrai do UAL2_Standard.glb (CC0, Quaternius) só o esqueleto e o manequim, sem animações.
Uso: python -I base_ual2.py /pasta/UAL2_Standard.glb  -> base_ual2.glb e rest_ual2.json
"""
import json
import os
import struct
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))


def main(orig):
    raw = open(orig, "rb").read()
    n = struct.unpack_from("<I", raw, 12)[0]
    g = json.loads(raw[20:20 + n])
    binario = raw[20 + n + 8:]
    ossos = {}
    juntas = g["skins"][0]["joints"]
    pai = {c: i for i, nd in enumerate(g["nodes"]) for c in nd.get("children", [])}
    for j in juntas:
        nd = g["nodes"][j]
        p = pai.get(j)
        ossos[nd["name"]] = {
            "parent": g["nodes"][p]["name"] if p in juntas else "",
            "t": [round(x, 6) for x in nd.get("translation", [0, 0, 0])],
            "r": [round(x, 6) for x in nd.get("rotation", [0, 0, 0, 1])],
        }
    json.dump(ossos, open(os.path.join(AQUI, "rest_ual2.json"), "w"), indent=0)
    # Descarta animações e reaproveita só os dados que a malha e a pele usam.
    g.pop("animations", None)
    novo, vistas = bytearray(), []

    def copia(ac):
        bv = g["bufferViews"][g["accessors"][ac]["bufferView"]]
        ini = bv.get("byteOffset", 0)
        while len(novo) % 4:
            novo.append(0)
        nb = dict(bv, byteOffset=len(novo))
        novo.extend(binario[ini:ini + bv["byteLength"]])
        vistas.append(nb)
        return len(vistas) - 1
    usados = {}
    acs = []

    def troca(ac):
        if ac not in usados:
            a = dict(g["accessors"][ac])
            a["bufferView"] = copia(ac)
            acs.append(a)
            usados[ac] = len(acs) - 1
        return usados[ac]
    for m in g["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: troca(a) for k, a in p["attributes"].items()}
            p["indices"] = troca(p["indices"])
    for s in g["skins"]:
        s["inverseBindMatrices"] = troca(s["inverseBindMatrices"])
    g["accessors"], g["bufferViews"] = acs, vistas
    g["buffers"] = [{"byteLength": len(novo)}]
    for k in ("images", "textures", "samplers"):
        g.pop(k, None)
    g["materials"] = [{"name": m["name"]} for m in g.get("materials", [])]
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    while len(novo) % 4:
        novo.append(0)
    with open(os.path.join(AQUI, "base_ual2.glb"), "wb") as fo:
        fo.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(j) + 8 + len(novo)))
        fo.write(struct.pack("<I4s", len(j), b"JSON") + j)
        fo.write(struct.pack("<I4s", len(novo), b"BIN\0") + novo)
    print("ossos", len(ossos), "bytes", len(novo))


main(sys.argv[1])
