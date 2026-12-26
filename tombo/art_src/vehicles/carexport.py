"""Monta o veículo: oclusão assada nos vértices e escrita do .glb."""
import json
import math
import os
import random
import struct

import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from carkit import MATS, Geo

LAMPS = {"head": (1, 2), "tail": (3, 4), "stop": (5, 5), "rev": (6, 6), "tread": (7, 7), "cloth": (8, 8)}
# Peças que vivem no escuro: a oclusão não pode apagar o que o capô esconde.
LIT = {"interior": 0.4, "interior2": 0.4, "seat": 0.45, "under": 0.35, "chassis": 0.5, "engine": 0.5, "steel": 0.45, "rust": 0.5,
       "red": 0.45, "yellow": 0.45, "white": 0.45, "black": 0.4, "chrome": 0.4, "disc": 0.5, "belt": 0.4, "screen": 0.7, "box": 0.72}
WHEELS = ("wheel", "hub")
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))


def load_def(vid):
    with open(os.path.join(ROOT, "data", "vehicles.json"), encoding="utf-8") as f:
        return next(v for v in json.load(f) if v["id"] == vid)


class Car:
    """`parts[nome] = (Geo no espaço do carro, origem do nó)`."""

    def __init__(self, vid):
        self.id = vid
        self.phys = load_def(vid)["physics"]
        self.parts = {}

    def put(self, name, geo, origin=(0, 0, 0)):
        if os.environ.get("CARKIT_DEBUG") and geo.tris() > 120:
            import sys
            print(f"  +{geo.tris():5d} {name} (linha {sys._getframe(1).f_lineno})")
        if name in self.parts:
            self.parts[name][0].add(geo)
        else:
            self.parts[name] = (Geo().add(geo), Vector(origin))

    def export(self, rays=40):
        occl = Geo()
        for name, (geo, _) in self.parts.items():
            if "glass" not in name and not name.startswith(WHEELS):
                occl.add(geo)
        p = self.phys
        for i, axle in enumerate(("axle_front", "axle_rear")):
            src = "wheel_rear" if i and "wheel_rear" in self.parts else "wheel"
            for side in (1, -1):
                xf = Matrix.Translation((side * p["track"] / 2, p["wheel_radius"], p[axle]))
                if side < 0:
                    xf = xf @ Matrix.Rotation(math.pi, 4, "Y")
                occl.add(self.parts[src][0], xf)
        body = _bvh(occl)
        dirs = _hemisphere(rays)
        meshes = []
        for name, (geo, origin) in self.parts.items():
            tree = _bvh(geo) if name.startswith(WHEELS) else body
            if "glass" in name:
                tree = None
            meshes.append((name, _pack(geo, origin, tree, dirs, tree is body), origin))
        merged = {m[0]: m for m in meshes}
        opaque = [m for m in meshes if "glass" not in m[0] and m[0] not in ("wheel", "wheel_rear", "hub", "hub_rear", "volante")]
        glass = [m for m in meshes if "glass" in m[0]]
        meshes.append(("intact", _join(opaque), Vector()))
        meshes.append(("intact_glass", _join(glass), Vector()))
        out = os.path.join(ROOT, "assets", "vehicles", self.id + ".glb")
        os.makedirs(os.path.dirname(out), exist_ok=True)
        _write_glb(out, meshes)
        tri = {m[0]: len(m[1]["idx"]) // 3 for m in meshes}
        rear = tri.get("wheel_rear", tri["wheel"])
        total = tri["intact"] + tri["intact_glass"] + tri["wheel"] * 2 + rear * 2 + tri.get("volante", 0) + tri.get("hub", 0) * 2 + tri.get("hub_rear", tri.get("hub", 0)) * 2
        print(f"{self.id}: {total} triângulos na tela, {os.path.getsize(out) // 1024} KB")
        print("  ", {k: v for k, v in sorted(tri.items(), key=lambda kv: -kv[1])})


def _bvh(geo):
    n = len(geo.p)
    return BVHTree.FromPolygons(geo.p, [(i, i + 1, i + 2) for i in range(0, n, 3)])


def _hemisphere(n):
    """Direções cosseno-ponderadas em torno de +Z (espiral de Fibonacci)."""
    out = []
    for i in range(n):
        r = math.sqrt((i + 0.5) / n)
        a = i * 2.399963
        out.append((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - r * r))))
    return out


def _occlusion(tree, p, n, dirs, ground, lift):
    t = n.orthogonal().normalized()
    b = n.cross(t)
    start = p + n * lift
    open_sky = 0.0
    for x, y, z in dirs:
        d = t * x + b * y + n * z
        hit = tree.ray_cast(start, d, 1.4)
        if hit[0] is None:
            # O chão devolve parte da luz: embaixo do carro é escuro, não preto.
            open_sky += 0.45 if ground and d.y < -0.05 else 1.0
        else:
            open_sky += 0.35 * min(1.0, hit[3] / 1.4)
    return min(1.0, open_sky / len(dirs) * 1.12)


def _pack(geo, origin, tree, dirs, ground):
    keys, pos, nor, col, uv, uv2, idx = {}, [], [], [], [], [], []
    ao = {}
    for t, mat in enumerate(geo.m):
        color, rough, metal, mask, lamp = MATS[mat]
        cx = (geo.p[t * 3].x + geo.p[t * 3 + 1].x + geo.p[t * 3 + 2].x) / 3
        lid = LAMPS[lamp][0 if cx < 0 else 1] / 8.0 if lamp else 0.0
        for k in range(t * 3, t * 3 + 3):
            p, n = geo.p[k], geo.n[k]
            key = (round(p.x, 4), round(p.y, 4), round(p.z, 4), round(n.x, 2), round(n.y, 2), round(n.z, 2), mat, lid)
            if key not in keys:
                keys[key] = len(pos)
                spot = key[:7]
                if spot not in ao:
                    # A lataria ignora enfeite colado nela: maçaneta não mancha a porta.
                    lift = 0.06 if mat in ("paint", "accent") and ground else 0.012
                    ao[spot] = _occlusion(tree, p, n, dirs, ground, lift) if tree else 1.0
                    ao[spot] = max(ao[spot], LIT.get(mat, 0.0))
                q = p - origin
                pos.append((q.x, q.y, q.z))
                nor.append((n.x, n.y, n.z))
                col.append((*color, ao[spot]))
                uv.append((rough, metal))
                uv2.append((mask, lid))
            idx.append(keys[key])
    return {"pos": np.array(pos, "f4"), "nor": np.array(nor, "f4"), "col": np.array(col, "f4"),
            "uv": np.array(uv, "f4"), "uv2": np.array(uv2, "f4"), "idx": np.array(idx, "u4")}


def _join(meshes):
    out = {k: [] for k in ("pos", "nor", "col", "uv", "uv2", "idx")}
    base = 0
    for _, m, origin in meshes:
        out["pos"].append(m["pos"] + np.array(origin, "f4"))
        for k in ("nor", "col", "uv", "uv2"):
            out[k].append(m[k])
        out["idx"].append(m["idx"] + base)
        base += len(m["pos"])
    return {k: np.concatenate(v) for k, v in out.items()}


def _write_glb(path, meshes):
    gltf = {"asset": {"version": "2.0", "generator": "TOMBO carkit"}, "scene": 0, "scenes": [{"nodes": []}],
            "nodes": [], "meshes": [], "materials": [{"name": "veiculo"}], "accessors": [], "bufferViews": [], "buffers": []}
    blob = bytearray()

    def accessor(arr, kind, comp, target, normalized=False, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        raw = arr.tobytes()
        gltf["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(raw), "target": target})
        blob.extend(raw)
        acc = {"bufferView": len(gltf["bufferViews"]) - 1, "componentType": comp, "count": len(arr), "type": kind}
        if normalized:
            acc["normalized"] = True
        if bounds:
            acc["min"] = [float(x) for x in arr.min(axis=0)]
            acc["max"] = [float(x) for x in arr.max(axis=0)]
        gltf["accessors"].append(acc)
        return len(gltf["accessors"]) - 1

    root = {"name": "Veiculo", "children": []}
    gltf["nodes"].append(root)
    gltf["scenes"][0]["nodes"].append(0)
    for name, m, origin in meshes:
        col = np.clip(np.round(m["col"] * 65535), 0, 65535).astype("u2")
        prim = {"attributes": {
            "POSITION": accessor(m["pos"], "VEC3", 5126, 34962, bounds=True),
            "NORMAL": accessor(m["nor"], "VEC3", 5126, 34962),
            "COLOR_0": accessor(col, "VEC4", 5123, 34962, normalized=True),
            "TEXCOORD_0": accessor(m["uv"], "VEC2", 5126, 34962),
            "TEXCOORD_1": accessor(m["uv2"], "VEC2", 5126, 34962)},
            "indices": accessor(m["idx"], "SCALAR", 5125, 34963), "material": 0}
        gltf["meshes"].append({"name": name, "primitives": [prim]})
        node = {"name": name, "mesh": len(gltf["meshes"]) - 1}
        if origin.length > 0:
            node["translation"] = [origin.x, origin.y, origin.z]
        root["children"].append(len(gltf["nodes"]))
        gltf["nodes"].append(node)
    while len(blob) % 4:
        blob.append(0)
    gltf["buffers"].append({"byteLength": len(blob)})
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(blob)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
