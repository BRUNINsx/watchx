"""Apoio dos clipes de ação: a pose do Idle_Loop (CC0) em canais do rig e o cruzamento das pontas."""
import json
import os

import numpy as np
from scipy.spatial.transform import Rotation as Rot

import emotes_rig
from emotes_base import G_POS, G_ROT, LADO, OSSOS, PAI, un

OCIOSO = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pose_ocioso.json")))


def fk(rot, pelvis):
    """Posição e rotação globais (Z para cima) de uma pose local."""
    P, G = {"root": np.zeros(3)}, {"root": np.eye(3)}
    for b in OSSOS:
        if "leaf" in b or b == "root":
            continue
        p = PAI[b]
        G[b] = G[p] @ Rot.from_quat(rot[b]).as_matrix()
        P[b] = np.array(pelvis) if b == "pelvis" else P[p] + G[p] @ (G_ROT[p].T @ (G_POS[b] - G_POS[p]))
    return P, G


def _canais_ocioso():
    r = OCIOSO["rot"]
    P, G = fk(r, OCIOSO["pelvis"])
    D = {b: G[b] @ G_ROT[b].T for b in G if b != "root"}
    ang = lambda M: np.degrees(Rot.from_matrix(M).as_euler("ZXY"))
    c = {"q": (P["pelvis"] - G_POS["pelvis"]) * [1, -1, 1], "qr": ang(D["pelvis"]), "col": ang(D["pelvis"].T @ D["spine_03"])}
    peito = Rot.from_matrix(D["spine_03"]).as_rotvec()
    c["cab"] = ang(Rot.from_rotvec(peito * 0.35).as_matrix().T @ D["Head"])
    for s in "lr":
        bola, tor = P["ball_" + s], P["foot_" + s]
        d = un((bola - tor) * [1, 1, 0])
        c["p" + s] = (LADO[s] * (bola[0] - G_POS["ball_" + s][0]), -(bola[1] - G_POS["ball_" + s][1]), 0, np.degrees(np.arctan2(LADO[s] * d[0], -d[1])), 0)
        v = []
        for a, b in (("upperarm_", "lowerarm_"), ("lowerarm_", "hand_")):
            e = D["spine_03"].T @ un(P[b + s] - P[a + s])
            v += [np.degrees(np.arctan2(LADO[s] * e[0], -e[1])), np.degrees(np.arcsin(e[2]))]
        c["b" + s] = v
        c["m" + s], c["x" + s], c["o" + s], c["j" + s] = "solta", (10, 6), (0, 0), (14, 0)
    return c


PARADO = _canais_ocioso()


def ocioso(c, *ts, menos=()):
    """Chave com a pose do Idle_Loop nesses tempos."""
    for t in ts:
        c.k(t, **{k: v for k, v in PARADO.items() if k not in menos})
    return c


def fixa(pose):
    """Pose parada como alvo de cruzamento."""
    return lambda t: (pose["rot"], pose["pelvis"])


def ciclo(assado, fase, quando):
    """Clipe em loop como alvo: no instante `quando` ele está na `fase`."""
    n = len(assado["pelvis"]) - 1

    def f(t):
        i = ((fase + (t - quando) / assado["length"]) % 1.0) * n
        a, w = int(i), i - int(i)
        r = {}
        for b, q in assado["rot"].items():
            x, y = np.array(q[a]), np.array(q[min(a + 1, n)])
            r[b] = un(x * (1 - w) + y * w * np.sign(x @ y))
        p = np.array(assado["pelvis"])
        return r, p[a] * (1 - w) + p[min(a + 1, n)] * w
    return f


def emenda(d, ini=None, fim=None, ti=0.12, tf=0.18):
    """Cruza o começo e o fim do clipe com a pose vizinha: a transição no jogo não dá tranco."""
    n = len(d["pelvis"])
    for i in range(n):
        t = d["length"] * i / (n - 1)
        for alvo, w in ((ini, 1 - t / ti if ini else 0), (fim, 1 - (d["length"] - t) / tf if fim else 0)):
            if w <= 0:
                continue
            w = w * w * (3 - 2 * w)
            r, p = alvo(t)
            for b in d["rot"]:
                a, c = np.array(d["rot"][b][i]), np.array(r[b])
                c = c * (1 if a @ c >= 0 else -1)
                ang = np.arccos(np.clip(a @ c, -1, 1))
                q = a if ang < 1e-5 else (np.sin((1 - w) * ang) * a + np.sin(w * ang) * c) / np.sin(ang)
                d["rot"][b][i] = np.round(q / np.linalg.norm(q), 5).tolist()
            d["pelvis"][i] = np.round(np.array(d["pelvis"][i]) * (1 - w) + np.array(p) * w, 5).tolist()
    return d


class Acao(emotes_rig.Clipe):
    """Clipe de ação com as pontas cruzadas. `ini`/`fim` são funções t -> (rotações, quadril)."""

    def __init__(self, nome, seg, ini=None, fim=None, ti=0.12, tf=0.18, **kw):
        super().__init__(nome, seg, False, **{"solto": 0.4, "desliza": True, **kw})
        self.pontas = (ini, fim, ti, tf)

    def assa(self):
        return emenda(super().assa(), *self.pontas)
