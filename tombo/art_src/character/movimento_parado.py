"""Parado de verdade: corpo ereto, pés na largura do quadril, braços soltos. O Idle_Loop da biblioteca é guarda de luta."""
import json
import os

from emotes_base import _mao
from emotes_rig import Clipe

# Mão caída: dedos meio curvos e polegar encostado no indicador.
MAO = _mao((16, 24, 14), (20, 28, 16), (24, 31, 18), (27, 33, 20), (0.93, -0.33, -0.16), 12, 0)


def parado():
    c = Clipe("Parado_Loop", 6.8, True, respira=0.9, estab=0.8)
    pes = {"pl": (0.030, 0.035, 0, 13, 0), "pr": (0.030, -0.025, 0, 16, 0)}
    c.k(0, q=(0.012, 0, -0.010), qr=(-4, 0, 1.4), col=(4, 1.5, -2.2), cab=(1, 1, 0.5),
        bl=(62, -80, 22, -73), br=(68, -81, 26, -75), m=MAO, x=(12, 6), o=(-2, 0), jl=(10, 0), jr=(14, 0), **pes)
    c.k(3.4, q=(-0.010, 0.004, -0.012), qr=(-2, 0, -1.0), col=(2, 2.5, 1.4), cab=(-2, 0, -0.5),
        bl=(64, -79, 24, -74), br=(66, -80, 24, -73), x=(9, 8), **pes)
    return c


def grava_pose(d):
    """Primeiro quadro vira a pose de onde partem e aonde chegam os outros clipes."""
    p = {"pelvis": d["pelvis"][0], "rot": {b: q[0] for b, q in sorted(d["rot"].items())}}
    json.dump(p, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pose_ocioso.json"), "w"), separators=(",", ":"))
