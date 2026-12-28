"""Malha acumulada do cenário e gravação em .glb.

Por vértice: posição, normal, UV (em repetições da camada), UV2 = (camada, noite),
cor linear 8 bits e oclusão no alfa. `noite` > 0 acende a janela/letreiro à noite.
"""
import json
import math
import struct

import numpy as np

from camadas import CAMADAS


def linear(c):
    """'#rrggbb', cinza ou tupla sRGB -> linear 0..1."""
    if isinstance(c, str):
        c = [int(c[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    a = np.full(3, c, float) if np.ndim(c) == 0 else np.asarray(c, float)
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


class Malha:
    def __init__(self):
        self.p, self.n, self.uv, self.x, self.c, self.i = [], [], [], [], [], []
        self.nv = 0
        self.t = np.eye(4)

    # --- posição local ---
    def base(self, x=0.0, y=0.0, z=0.0, ry=0.0):
        """Troca o referencial (graus). Devolve o antigo para repor."""
        velho = self.t
        a = math.radians(ry)
        c, s = math.cos(a), math.sin(a)
        self.t = velho @ np.array([[c, 0, s, x], [0, 1, 0, y], [-s, 0, c, z], [0, 0, 0, 1.0]])
        return velho

    def ponto(self, x, y, z):
        return (self.t @ np.array([x, y, z, 1.0]))[:3]

    # --- entrada ---
    def soma(self, P, N, UV, I, camada, cor=1.0, ao=1.0, noite=0.0):
        P, N = np.asarray(P, float).reshape(-1, 3), np.asarray(N, float)
        k = len(P)
        N = np.broadcast_to(N, (k, 3))
        P = P @ self.t[:3, :3].T + self.t[:3, 3]
        N = N @ self.t[:3, :3].T
        c = linear(cor) if not isinstance(cor, np.ndarray) or cor.ndim == 1 else cor
        rgba = np.empty((k, 4))
        rgba[:, :3] = c
        rgba[:, 3] = ao
        self.p.append(P)
        self.n.append(N)
        self.uv.append(np.broadcast_to(np.asarray(UV, float), (k, 2)))
        self.x.append(np.column_stack([np.full(k, CAMADAS[camada][0], float), np.full(k, noite, float)]))
        self.c.append(rgba)
        self.i.append(np.asarray(I, np.int64).reshape(-1, 3) + self.nv)
        self.nv += k

    def quad(self, a, b, c, d, camada, cor=1.0, ao=1.0, noite=0.0, uv=None, dupla=False, ini=(0.0, 0.0)):
        """a, b, c, d em volta da face, anti-horário para quem olha: a = canto de cima à
        esquerda, b = de baixo à esquerda, c = de baixo à direita, d = de cima à direita."""
        a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
        n = np.cross(b - a, d - a)
        if n @ n < 1e-14:
            n = np.cross(c - b, d - b)
        n = n / max(np.linalg.norm(n), 1e-9)
        if uv is None:
            e = CAMADAS[camada][1]
            w, h = np.linalg.norm(d - a) / e, np.linalg.norm(b - a) / e
            u0, v0 = ini[0] / e, ini[1] / e
            U = [(u0, v0), (u0, v0 + h), (u0 + w, v0 + h), (u0 + w, v0)]
        else:
            U = [(uv[0], uv[1]), (uv[0], uv[3]), (uv[2], uv[3]), (uv[2], uv[1])]
        self.soma([a, b, c, d], n, U, [(0, 1, 2), (0, 2, 3)], camada, cor, ao, noite)
        if dupla:
            self.soma([a, b, c, d], -n, U, [(0, 2, 1), (0, 3, 2)], camada, cor, ao, noite)

    def caixa(self, x0, y0, z0, x1, y1, z1, camada, cor=1.0, faces="nsewu", pe=0.0, noite=0.0):
        """Paralelepípedo. faces: n = -Z, s = +Z, e = +X, w = -X, u, d. pe = escurece a base."""
        ao = np.array([1.0, 1.0 - pe, 1.0 - pe, 1.0]) if pe else 1.0
        A = lambda *q: self.quad(*q, camada, cor, ao, noite)
        if "n" in faces:
            A((x1, y1, z0), (x1, y0, z0), (x0, y0, z0), (x0, y1, z0))
        if "s" in faces:
            A((x0, y1, z1), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1))
        if "e" in faces:
            A((x1, y1, z1), (x1, y0, z1), (x1, y0, z0), (x1, y1, z0))
        if "w" in faces:
            A((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1))
        if "u" in faces:
            self.quad((x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0), camada, cor)
        if "d" in faces:
            self.quad((x0, y0, z1), (x0, y0, z0), (x1, y0, z0), (x1, y0, z1), camada, cor, 0.7)

    def tubo(self, p0, p1, r, lados=6, camada="liso", cor=1.0, r1=None, noite=0.0):
        """Cilindro ou cone entre dois pontos, sem tampas."""
        p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
        d = p1 - p0
        L = np.linalg.norm(d)
        d = d / L
        u = np.cross(d, (0, 0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0, 0))
        u /= np.linalg.norm(u)
        w = np.cross(d, u)
        a = np.linspace(0, 2 * math.pi, lados + 1)
        N = np.cos(a)[:, None] * u + np.sin(a)[:, None] * w
        r1 = r if r1 is None else r1
        P = np.vstack([p0 + N * r, p1 + N * r1])
        e = CAMADAS[camada][1]
        U = np.vstack([np.column_stack([a * r / e, np.full(lados + 1, L / e)]), np.column_stack([a * r / e, np.zeros(lados + 1)])])
        k = lados + 1
        I = [t for i in range(lados) for t in ((i, i + 1, k + i), (i + 1, k + i + 1, k + i))]
        self.soma(P, np.vstack([N, N]), U, I, camada, cor, 1.0, noite)

    def poligono(self, pts, normal, camada, cor=1.0, uv=None, noite=0.0, ao=1.0):
        """Polígono convexo plano, anti-horário para quem olha."""
        P = np.asarray(pts, float)
        U = np.zeros((len(P), 2)) if uv is None else uv
        self.soma(P, normal, U, [(0, i, i + 1) for i in range(1, len(P) - 1)], camada, cor, ao, noite)

    def junta(self):
        if not self.p:
            return None
        return {"p": np.vstack(self.p), "n": np.vstack(self.n), "uv": np.vstack(self.uv), "x": np.vstack(self.x), "c": np.vstack(self.c), "i": np.vstack(self.i)}


def recorta(m, celula):
    """Separa em blocos quadrados: um desenho por bloco, para a câmera cortar."""
    cen = m["p"][m["i"]].mean(1)
    k = np.floor(cen[:, [0, 2]] / celula).astype(int)
    for a, b in np.unique(k, axis=0):
        t = m["i"][(k[:, 0] == a) & (k[:, 1] == b)]
        u, inv = np.unique(t, return_inverse=True)
        o = {**{q: m[q][u] for q in ("p", "n", "uv", "x", "c")}, "i": inv.reshape(-1, 3)}
        # UV pequena por bloco: a compressão da malha guarda 16 bits por eixo.
        for l in np.unique(o["x"][:, 0]):
            f = o["x"][:, 0] == l
            o["uv"][f] -= np.floor(o["uv"][f].min(0) + 1e-4)
        yield (int(a), int(b)), o


def solda(m):
    chave = np.hstack([np.round(m["p"], 3), np.round(m["n"], 2), np.round(m["uv"], 4), np.round(m["x"], 2), np.round(m["c"], 2)]).astype(np.float32) + 0.0
    _, pri, inv = np.unique(chave.view([("", np.float32)] * chave.shape[1]).ravel(), return_index=True, return_inverse=True)
    out = {q: m[q][pri] for q in ("p", "n", "uv", "x", "c")}
    out["i"] = inv.reshape(-1)[m["i"]]
    i = out["i"]
    out["i"] = i[(i[:, 0] != i[:, 1]) & (i[:, 1] != i[:, 2]) & (i[:, 0] != i[:, 2])]
    return out


def grava_glb(arq, nos):
    """nos = [(nome, malha junta, material ou None)]; None grava só posição (colisão)."""
    dados, vistas, acs, malhas, ns, mats = bytearray(), [], [], [], [], []

    def ac(a, tipo, comp, alvo, norm=False, lim=False):
        dados.extend(b"\0" * (-len(dados) % 4))
        vistas.append({"buffer": 0, "byteOffset": len(dados), "byteLength": a.nbytes, "target": alvo})
        if comp == 5120:                                   # normal em bytes: 3 + 1 de folga
            vistas[-1]["byteStride"] = 4
        dados.extend(a.tobytes())
        d = {"bufferView": len(vistas) - 1, "componentType": comp, "count": len(a), "type": tipo}
        if norm:
            d["normalized"] = True
        if lim:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        acs.append(d)
        return len(acs) - 1
    for nome, m, mat in nos:
        if mat is None:
            u, inv = np.unique(np.round(m["p"], 3), axis=0, return_inverse=True)
            m = {"p": u, "i": inv.reshape(-1)[m["i"]]}
            at = {"POSITION": ac(m["p"].astype(np.float32), "VEC3", 5126, 34962, lim=True)}
        else:
            m = solda(m)
            nb = np.zeros((len(m["n"]), 4), np.int8)
            nb[:, :3] = np.round(np.clip(m["n"], -1, 1) * 127)
            at = {"POSITION": ac(m["p"].astype(np.float32), "VEC3", 5126, 34962, lim=True), "NORMAL": ac(nb, "VEC3", 5120, 34962, norm=True),
                  "TEXCOORD_0": ac(m["uv"].astype(np.float32), "VEC2", 5126, 34962), "TEXCOORD_1": ac(m["x"].astype(np.float32), "VEC2", 5126, 34962),
                  "COLOR_0": ac((np.clip(m["c"], 0, 1) * 255 + 0.5).astype(np.uint8), "VEC4", 5121, 34962, norm=True)}
            if mat not in mats:
                mats.append(mat)
        pr = {"attributes": at, "indices": ac(m["i"].reshape(-1).astype(np.uint32), "SCALAR", 5125, 34963) if len(m["p"]) > 65000 else ac(m["i"].reshape(-1).astype(np.uint16), "SCALAR", 5123, 34963)}
        if mat is not None:
            pr["material"] = mats.index(mat)
        malhas.append({"name": nome, "primitives": [pr]})
        ns.append({"name": nome, "mesh": len(malhas) - 1})
    dados.extend(b"\0" * (-len(dados) % 4))
    g = {"asset": {"version": "2.0", "generator": "Autoescola 3D"}, "scene": 0, "scenes": [{"nodes": list(range(len(ns)))}], "nodes": ns, "meshes": malhas,
         "accessors": acs, "bufferViews": vistas, "buffers": [{"byteLength": len(dados)}]}
    if mats:
        g["materials"] = [{"name": q} for q in mats]
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(arq, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(j) + len(dados)))
        f.write(struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(dados), b"BIN\0") + bytes(dados))
