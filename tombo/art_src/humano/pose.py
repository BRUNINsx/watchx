"""Leva o corpo do MakeHuman (pose e medidas dele) para o descanso do esqueleto do jogo."""
import json
import os

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
REST = json.load(open(os.path.join(AQUI, "../character/rest_ual2.json")))
OSSOS = list(REST)


def _mat(q):
    x, y, z, w = np.array(q) / np.linalg.norm(q)
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def globais():
    """{osso: (rotação, posição)} do descanso do jogo."""
    G = {}
    for b, d in REST.items():
        R, t = _mat(d["r"]), np.array(d["t"], float)
        if d["parent"]:
            Rp, tp = G[d["parent"]]
            R, t = Rp @ R, Rp @ t + tp
        G[b] = (R, t)
    return G


FILHO = {"pelvis": "spine_01", "spine_01": "spine_02", "spine_02": "spine_03", "spine_03": "neck_01", "neck_01": "Head"}
for _s in "lr":
    FILHO |= {f"clavicle_{_s}": f"upperarm_{_s}", f"upperarm_{_s}": f"lowerarm_{_s}", f"lowerarm_{_s}": f"hand_{_s}",
              f"hand_{_s}": f"middle_01_{_s}", f"thigh_{_s}": f"calf_{_s}", f"calf_{_s}": f"foot_{_s}",
              f"foot_{_s}": f"ball_{_s}", f"ball_{_s}": f"ball_leaf_{_s}"}
    for _d in ("index", "middle", "ring", "pinky", "thumb"):
        FILHO |= {f"{_d}_01_{_s}": f"{_d}_02_{_s}", f"{_d}_02_{_s}": f"{_d}_03_{_s}", f"{_d}_03_{_s}": f"{_d}_04_leaf_{_s}"}


def _u(v):
    return v / np.linalg.norm(v)


def _entre(a, b):
    """Menor rotação que leva a em b."""
    a, b = _u(a), _u(b)
    v, c = np.cross(a, b), a @ b
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def _eixo(e, ang):
    e = _u(e)
    K = np.array([[0, -e[2], e[1]], [e[2], 0, -e[0]], [-e[1], e[0], 0]])
    return np.eye(3) + np.sin(ang) * K + (1 - np.cos(ang)) * K @ K


def _quadro(d, lado):
    d = _u(d)
    n = _u(np.cross(d, lado))
    return np.stack([d, np.cross(n, d), n], 1)


CABECA = 1.08   # um pouco maior que a real: o rosto lê melhor na tela do celular
TRONCO = ("root", "pelvis", "spine_01", "spine_02", "spine_03")


def _tronco(ini, P):
    """As vértebras dos dois esqueletos não coincidem: o tronco inteiro vai de quadril a pescoço."""
    a0, a1 = (ini["thigh_l"] + ini["thigh_r"]) / 2, ini["neck_01"]
    b0, b1 = (P["thigh_l"] + P["thigh_r"]) / 2, P["neck_01"]
    k = (b1[1] - b0[1]) / (a1[1] - a0[1])

    def f(V):
        t = (V[:, 1] - a0[1]) / (a1[1] - a0[1])
        o = V.copy()
        o[:, 1] = b0[1] + (V[:, 1] - a0[1]) * k
        t = np.clip(t, 0, 1)
        o[:, 2] = V[:, 2] + (b0[2] - a0[2]) * (1 - t) + (b1[2] - a1[2]) * t
        return o
    return f


def pesos_coluna(V, W):
    """Redistribui o peso do tronco pelas alturas das vértebras do jogo. V já no descanso."""
    P = {b: x[1] for b, x in globais().items()}
    W = W.copy()
    i = [OSSOS.index(b) for b in TRONCO]
    soma = W[:, i].sum(1)
    W[:, i] = 0
    y = V[:, 1]
    antes = np.ones(len(V))
    for b, f in (("pelvis", "spine_01"), ("spine_01", "spine_02"), ("spine_02", "spine_03")):
        t = np.clip((y - P[f][1]) / 0.11 + 0.5, 0, 1)
        t = t * t * (3 - 2 * t)
        W[:, OSSOS.index(b)] = soma * antes * (1 - t)
        antes = antes * t
    W[:, OSSOS.index("spine_03")] = soma * antes
    return W


def veste_esqueleto(V, W, J, fala=False):
    """V na pose do MakeHuman, W pesos (OSSOS), J juntas -> V no descanso do jogo."""
    G = globais()
    P = {b: G[b][1] for b in OSSOS}
    ini = {b: J[b][0] for b in J}
    R, S, torce = {}, {}, {}
    tronco = _tronco(ini, P)
    if fala:
        for b in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "clavicle_l", "upperarm_l", "thigh_l", "hand_l", "foot_l"):
            print(f"{b:11s} mh {np.round(ini[b], 3)} tronco {np.round(tronco(ini[b][None])[0], 3)} jogo {np.round(P[b], 3)}")
    for b in OSSOS:
        if b not in J:
            continue
        pai = REST[b]["parent"]
        while pai and pai not in R:
            pai = REST[pai]["parent"]
        Rp = R.get(pai, np.eye(3))
        if b in TRONCO:
            continue
        if b == "Head":
            R[b], S[b] = np.eye(3), CABECA
            continue
        if b.startswith("clavicle"):   # as juntas não batem: só desloca, sem girar o ombro
            R[b], S[b] = np.eye(3), 1.0
            continue
        f = FILHO[b]
        a = (ini[f] if f in ini else J[b][1]) - ini[b]
        c = P[f] - P[b]
        if b == "neck_01":
            R[b] = _entre(a, c)
        elif b.startswith("hand"):
            s = b[-1]
            R[b] = _quadro(c, P["index_01_" + s] - P["pinky_01_" + s]) @ _quadro(a, ini["index_01_" + s] - ini["pinky_01_" + s]).T
            # O giro que sobra entre antebraço e mão se espalha pelo antebraço.
            Rf = R["lowerarm_" + s]
            e = _u(P[b] - P["lowerarm_" + s])
            Q = R[b] @ Rf.T
            v = np.array([Q[2, 1] - Q[1, 2], Q[0, 2] - Q[2, 0], Q[1, 0] - Q[0, 1]])
            torce["lowerarm_" + s] = (e, np.arctan2(v @ e, np.trace(Q) - 1))
        else:
            R[b] = _entre(Rp @ a, c) @ Rp
        S[b] = np.linalg.norm(c) / np.linalg.norm(a)
        if fala and b[-2:] != "_r":
            print(f"{b:12s} estica {S[b]:.3f} gira {np.degrees(np.arccos(np.clip((np.trace(R[b]) - 1) / 2, -1, 1))):5.1f}")
    if fala:
        print("torção do antebraço", {k: round(float(np.degrees(v[1])), 1) for k, v in torce.items()})
    out = np.zeros_like(V)
    w = W[:, [OSSOS.index(b) for b in TRONCO]].sum(1)
    out += w[:, None] * tronco(V)
    for b in R:
        w = W[:, OSSOS.index(b)]
        m = w > 0
        if not m.any():
            continue
        if b.startswith("clavicle"):
            o = "upperarm_" + b[-1]
            out[m] += w[m, None] * (tronco(V[m]) + P[o] - tronco(ini[o][None])[0])
            continue
        q = V[m] - ini[b]
        if b != "Head":
            f = FILHO[b]
            e = _u((ini[f] if f in ini else J[b][1]) - ini[b])
            t = q @ e
            esp = 1.0 if not b.startswith(("index", "middle", "ring", "pinky", "thumb")) else min(S[b], 1.1)
            q = (q - t[:, None] * e) * esp + (t * S[b])[:, None] * e
            q = q @ R[b].T
            if b in torce:
                e2, ang = torce[b]
                L = np.linalg.norm(P["hand_" + b[-1]] - P[b])
                k = np.clip((q @ e2) / L, 0, 1)
                x = np.cross(e2, q)
                q = q * np.cos(k * ang)[:, None] + x * np.sin(k * ang)[:, None] + np.outer((q @ e2) * (1 - np.cos(k * ang)), e2)
        else:
            q = q * S[b]
        out[m] += w[m, None] * (q + P[b])
    return out
