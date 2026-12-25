"""Medidas do esqueleto UAL2, álgebra de rotação e formas de mão usadas pelo rig de emotes."""
import json
import os

import numpy as np
from scipy.spatial.transform import Rotation as Rot

FPS = 30
_D = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "rest_ual2.json")))
OSSOS = list(_D)
PAI = {b: _D[b]["parent"] for b in OSSOS}
G_POS, G_ROT = {}, {}
for _b in OSSOS:
    _t, _r = np.array(_D[_b]["t"]), Rot.from_quat(_D[_b]["r"]).as_matrix()
    if not PAI[_b]:
        G_POS[_b], G_ROT[_b] = np.zeros(3), np.eye(3)   # raiz em espaço Z-cima
    else:
        G_ROT[_b] = G_ROT[PAI[_b]] @ _r
        G_POS[_b] = G_POS[PAI[_b]] + G_ROT[PAI[_b]] @ _t
LADO = {"l": 1.0, "r": -1.0}
Z = np.array([0, 0, 1.0])


def E(a):
    g, i, t = np.radians(a)
    return Rot.from_euler("ZXY", [g, i, t]).as_matrix()


def eixo(e, graus):
    n = np.linalg.norm(e)
    return Rot.from_rotvec(np.asarray(e) / n * np.radians(graus)).as_matrix()


def un(a):
    return a / max(np.linalg.norm(a), 1e-9)


def direcao(lado, az, el):
    a, e = np.radians([az, el])
    return np.array([LADO[lado] * np.sin(a) * np.cos(e), -np.cos(a) * np.cos(e), np.sin(e)])


def base(d, h):
    d = un(d)
    h = un(h - d * (h @ d))
    return np.stack([d, h, np.cross(d, h)], 1)


def leva(a, b):
    """Menor rotação que leva a em b."""
    c = np.cross(a, b)
    s, k = np.linalg.norm(c), a @ b
    return np.eye(3) if s < 1e-7 else eixo(c, np.degrees(np.arctan2(s, k)))


def desdobra(M):
    u, _, vt = np.linalg.svd(M)
    return u @ vt


# Mãos: 4 dedos x (falange 1, 2, 3), direção do polegar (mão esquerda), dobra do polegar, abertura.
POL0 = un(np.array([0.793, -0.41, -0.452]))


def _mao(i, m, a, p, pol=None, dp=0, ab=0):
    return np.array([*i, *m, *a, *p, *(un(np.array(pol, float)) if pol else POL0), dp, ab], float)


MAOS = {
    "solta": _mao((14, 20, 12), (20, 24, 14), (25, 28, 16), (28, 30, 18), (0.82, -0.36, -0.44), 14, 0),
    "aberta": _mao((-4, 2, 2), (-3, 2, 2), (-3, 2, 2), (-4, 2, 2), (0.62, -0.76, -0.20), 0, 7),
    "plana": _mao((0, 3, 3), (0, 3, 3), (0, 3, 3), (0, 3, 3), (0.88, -0.42, -0.22), 4, 0),
    "punho": _mao((72, 92, 60), (76, 95, 62), (78, 95, 62), (80, 92, 60), (0.70, 0.18, -0.69), 44, 0),
    "joinha": _mao((74, 94, 62), (78, 96, 62), (80, 96, 62), (82, 94, 60), (0.02, -1.0, 0.10), -8, 0),
    "aponta": _mao((0, 2, 2), (76, 95, 62), (80, 95, 62), (82, 92, 60), (0.72, 0.10, -0.69), 42, 0),
    "paz": _mao((2, 2, 2), (0, 2, 2), (80, 95, 62), (82, 92, 60), (0.66, 0.30, -0.69), 46, 13),
    "garra": _mao((20, 38, 26), (22, 40, 26), (24, 40, 28), (26, 42, 28), (0.60, -0.66, -0.45), 12, 6),
    "chama": _mao((55, 45, 25), (60, 48, 28), (64, 50, 30), (66, 50, 30), (0.80, -0.44, -0.40), 10, 0),
}


def torcao(R, e):
    q = Rot.from_matrix(desdobra(R)).as_quat()
    a = np.degrees(2 * np.arctan2(q[:3] @ e, q[3]))
    return (a + 180) % 360 - 180
