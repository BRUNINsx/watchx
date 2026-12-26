"""Lê o corpo, os alvos de forma, as roupas e o esqueleto do MakeHuman (CC0).
Espaço de trabalho: metros, Y para cima, frente em +Z (o mesmo do GLB)."""
import gzip
import json
import os

import numpy as np

FONTE = os.environ.get("MH_DIR", os.path.expanduser("~/.cache/tombo_mh"))   # baixar.sh enche esta pasta
DADOS = os.path.join(FONTE, "mpfb/mpfb2-master/src/mpfb/data")
ALVOS = os.path.join(DADOS, "targets")


class Malha:
    """Polígonos com UV por canto. `F` e `FT` são listas de tuplas."""

    def __init__(self, V, F, VT, FT, G=None):
        self.V, self.F, self.VT, self.FT, self.G = V, F, VT, FT, G


def le_obj(caminho, escala=0.1):
    V, VT, F, FT, G = [], [], [], [], []
    g = ""
    for l in open(caminho, errors="ignore"):
        s = l.split()
        if not s:
            continue
        if s[0] == "v":
            V.append([float(x) for x in s[1:4]])
        elif s[0] == "vt":
            VT.append([float(x) for x in s[1:3]])
        elif s[0] == "g":
            g = s[1] if len(s) > 1 else ""
        elif s[0] == "f":
            c = [x.split("/") for x in s[1:]]
            F.append(tuple(int(x[0]) - 1 for x in c))
            FT.append(tuple(int(x[1]) - 1 if len(x) > 1 and x[1] else 0 for x in c))
            G.append(g)
    return Malha(np.array(V) * escala, F, np.array(VT) if VT else np.zeros((1, 2)), FT, np.array(G))


def le_alvo(caminho, n):
    """Alvo do MakeHuman: deslocamento por vértice, em metros."""
    if not os.path.exists(caminho):
        caminho += ".gz"
    ab = gzip.open if caminho.endswith(".gz") else open
    D = np.zeros((n, 3))
    with ab(caminho, "rt") as f:
        for l in f:
            s = l.split()
            if len(s) >= 4 and s[0][0] != "#":
                D[int(s[0])] = [float(x) for x in s[1:4]]
    return D * 0.1


def corpo(macro, detalhes):
    """Corpo com a mistura de `macro` {caminho do alvo: peso} e `detalhes`."""
    m = le_obj(os.path.join(DADOS, "3dobjs/base.obj"))
    for k, w in {**macro, **detalhes}.items():
        nomes = [k.replace("*", s) for s in "lr"] if "*" in k else [k]
        for nome in nomes:
            m.V = m.V + w * le_alvo(os.path.join(ALVOS, nome + ".target"), len(m.V))
    return m


def expressao(nome, n):
    return le_alvo(os.path.join(FONTE, "p/faceunits01/targets/faceunits", nome + ".target"), n)


# --- Esqueleto ------------------------------------------------------------------

def juntas(m):
    """{osso: (cabeça, cauda)} no corpo já moldado."""
    grupo = {}
    for f, g in zip(m.F, m.G):
        if g.startswith("joint-"):
            grupo.setdefault(g, set()).update(f)
    centro = {g: m.V[sorted(v)].mean(0) for g, v in grupo.items()}
    rig = json.load(open(os.path.join(DADOS, "rigs/standard/rig.game_engine.json")))
    return {("Head" if b == "head" else b): (centro[d["head"]["cube_name"]], centro[d["tail"]["cube_name"]])
            for b, d in rig.items() if b != "Root"}


def pesos(n, ossos):
    w = json.load(open(os.path.join(DADOS, "rigs/standard/weights.game_engine.json")))["weights"]
    W = np.zeros((n, len(ossos)))
    for b, l in w.items():
        b = {"head": "Head", "Root": "root"}.get(b, b)
        if not l:
            continue
        i = np.array([x[0] for x in l])
        W[i, ossos.index(b)] += np.array([x[1] for x in l])
    s = W.sum(1, keepdims=True)
    W[s[:, 0] < 1e-6, ossos.index("Head")] = 1
    return W / np.maximum(W.sum(1, keepdims=True), 1e-9)


# --- Roupas ---------------------------------------------------------------------

class Presa:
    """Malha presa ao corpo por três vértices (arquivo .mhclo ou .proxy)."""

    def __init__(self, caminho):
        pasta = os.path.dirname(caminho)
        idx, bar, des, self.some = [], [], [], set()
        esc = {}
        obj = None
        parte = ""
        for l in open(caminho, errors="ignore"):
            s = l.split()
            if not s or s[0][0] == "#":
                continue
            if s[0] == "verts":
                parte = "verts"
            elif s[0] == "delete_verts":
                parte = "some"
            elif s[0] in ("x_scale", "y_scale", "z_scale"):
                esc["xyz".index(s[0][0])] = (int(s[1]), int(s[2]), float(s[3]))
            elif s[0] == "obj_file":
                obj = s[1]
            elif parte == "verts" and s[0].lstrip("-").isdigit():
                if len(s) == 1:
                    idx.append([int(s[0])] * 3)
                    bar.append([1, 0, 0])
                    des.append([0, 0, 0])
                elif len(s) >= 9:
                    idx.append([int(x) for x in s[:3]])
                    bar.append([float(x) for x in s[3:6]])
                    des.append([float(x) for x in s[6:9]])
                elif len(s) >= 6:
                    idx.append([int(x) for x in s[:3]])
                    bar.append([float(x) for x in s[3:6]])
                    des.append([0, 0, 0])
            elif parte == "some":
                i = 0
                while i < len(s):
                    if i + 2 < len(s) and s[i + 1] == "-":
                        self.some.update(range(int(s[i]), int(s[i + 2]) + 1))
                        i += 3
                    else:
                        if s[i].isdigit():
                            self.some.add(int(s[i]))
                        i += 1
        self.idx, self.bar, self.des, self.esc = np.array(idx), np.array(bar), np.array(des, float), esc
        self.malha = le_obj(os.path.join(pasta, obj or os.path.basename(pasta) + ".obj"))
        assert len(self.malha.V) == len(self.idx), (caminho, len(self.malha.V), len(self.idx))

    def veste(self, V):
        """Posição da peça sobre o corpo `V`."""
        S = np.full(3, 0.1)
        for k, (a, b, den) in self.esc.items():
            S[k] = abs(V[a, k] - V[b, k]) / den
        return (V[self.idx] * self.bar[:, :, None]).sum(1) + self.des * S

    def leva(self, D):
        """Leva um campo por vértice do corpo (pesos, morfos) para a peça."""
        return (D[self.idx] * self.bar[:, :, None]).sum(1)
