"""Pista da autoescola: circuito de rua com sinalização e o pátio de manobras."""
import json
import math
import os
import sys

import numpy as np
from shapely.geometry import box
from shapely.ops import unary_union

import chao2d
import confere
import sinais
from percursos import rota
from rede import Rede, perfil

LIMITE = (-190, -130, 180, 110)
PATIO = (-152, -92, -3, 62)
RUA = perfil((3.4,), (3.4,))
N, S, L, O = 0.0, math.pi, -math.pi / 2, math.pi / 2       # yaw olhando para norte, sul, leste, oeste


def malha():
    r = Rede("pista")
    r.no("O", 14, -30, "roundabout", 9.0, raio=11.5, larg=4.8, nome="Rotatória da pista", nomes=False)
    r.no("N", 78, -84, "stop", 9.0, pref="Circuito norte", nomes=False)
    r.no("X", 78, -30, "light", 9.0, verdes=[14, 12], nomes=False)
    r.no("L", 142, -30, "stop", 9.0, pref=("Circuito norte", "Circuito sul"), nomes=False)
    r.no("S", 78, 24, "yield", 9.0, pref="Circuito sul", nomes=False)
    r.rua("Circuito norte", "O", "N", RUA, 30, via=[(14, -84, 14)])
    r.rua("Circuito norte", "N", "L", RUA, 30, via=[(142, -84, 14)])
    r.rua("Circuito sul", "L", "S", RUA, 30, via=[(142, 24, 14)])
    r.rua("Circuito sul", "S", "O", RUA, 30, via=[(14, 24, 14)])
    r.rua("Transversal", "O", "X", RUA, 30)
    r.rua("Transversal", "X", "L", RUA, 30, lombadas=[32])
    r.rua("Central", "N", "X", RUA, 30)
    r.rua("Central", "X", "S", RUA, 30)
    return r.montar()


def _vaga(r, id, x, z, yaw, comp, larg, kind, curb="", free=True, res="", lane=-1):
    r.parking.append({"id": id, "pos": [round(x, 2), 0.0, round(z, 2)], "yaw": round(yaw, 4), "len": comp, "width": larg, "kind": kind,
                      "reserved": res, "lane": lane, "side": 0.0, "curb": curb, "free": free})


def vagas(r):
    # Meio-fio leste do pátio (x = -3): baliza de carro, de frente para o norte.
    for k, (id, livre) in enumerate((("p_atras", False), ("baliza_carro", True), ("p_frente", False))):
        _vaga(r, id, -3 - 1.3, 40 - (k + 0.5) * 5.9, N, 5.9, 2.6, "parallel", "right", livre)
    # Meio-fio oeste: baliza de pesado, de frente para o sul.
    _vaga(r, "baliza_pesado", -152 + 1.9, 2, S, 18, 3.8, "parallel", "right")
    # Fileira sul, com corredor de 9 m.
    z = 62 - 2.6
    for k, (id, livre, yaw) in enumerate((("s0", False, S), ("perp_carro", True, S), ("s1", False, S), ("s2", True, S), ("s3", False, N), ("perp_re", True, N), ("s4", False, N))):
        _vaga(r, id, -10 - k * 2.6, z, yaw, 5.2, 2.6, "perp", "", livre)
    # 45°: entra de frente vindo do leste para o oeste
    for k, (id, livre) in enumerate((("o1", False), ("obliqua_carro", True), ("o2", False))):
        _vaga(r, id, -37 - k * 3.7, 62 - 2.8, S - math.radians(45), 5.2, 2.6, "angle", "", livre)
    _vaga(r, "garagem", -58, 62 - 3.1, S, 6.0, 3.0, "perp")
    for k, livre in enumerate((False, True, True, False)):
        _vaga(r, "vaga_moto" if k == 1 else f"m{k}", -66 - k * 1.3, 62 - 1.25, S, 2.4, 1.3, "perp", "", livre)
    _vaga(r, "doca", -138, -92 + 9.2, S, 18, 3.8, "perp")
    _vaga(r, "doca_2", -138 + 4.4, -92 + 9.2, S, 18, 3.8, "perp")


def _p(x, z, y=0.0):
    return [round(x, 2), round(y, 2), round(z, 2)]


def _g(x, z, yaw, w, y=0.0):
    return {"pos": _p(x, z, y), "yaw": round(yaw, 4), "width": w}


def exercicios(r):
    """Todos correm de leste para oeste, em raias paralelas."""
    def curso(id, kind, x, z, yaw, gates, cones=(), stop=None, y=0.0):
        r.courses.append({"id": id, "kind": kind, "start": {"pos": _p(x, z, y), "yaw": round(yaw, 4)}, "gates": gates,
                          "cones": [_p(*c) for c in cones], "stop": stop})
    caixa = lambda x, z, yaw, comp, larg, y=0.0: {"pos": _p(x, z, y), "yaw": round(yaw, 4), "len": comp, "width": larg}
    # Frenagem: 60 m de reta até a caixa.
    x0, z = -6.0, -64.0
    curso("frenagem", "frenagem", x0, z, O, [_g(x0 - 40, z, O, 4.0), _g(x0 - 60, z, O, 4.0)],
          [(x0 - d, z + s * 2.2) for d in (50, 60, 74) for s in (-1, 1)], caixa(x0 - 67, z, O, 14, 4))
    # Slalom de carro: 5 cones a 8 m.
    z, x1 = -54.0, -24.0
    curso("slalom_carro", "slalom", -6, z, O, [_g(x1 - 8 * k, z + (1 if k % 2 else -1) * 2.0, O, 3.2) for k in range(5)] + [_g(x1 - 40, z, O, 4.0)],
          [(x1 - 8 * k, z) for k in range(5)])
    # Slalom de moto: 5 cones a 3,5 m.
    z, x1 = -44.0, -18.0
    curso("slalom", "slalom", -8, z, O, [_g(x1 - 3.5 * k, z + (1 if k % 2 else -1) * 0.95, O, 1.6) for k in range(5)] + [_g(x1 - 19, z, O, 2.0)],
          [(x1 - 3.5 * k, z) for k in range(5)], caixa(x1 - 24, z, O, 3, 2))
    # Prancha: 0,6 m por 8 m, pintada.
    curso("prancha", "prancha", -50, z, O, [_g(-58, z, O, 0.6), _g(-62, z, O, 0.6), _g(-66, z, O, 0.6)], [], caixa(-72, z, O, 3, 2))
    # Corredor estreito, bem devagar.
    curso("corredor", "corredor", -82, z, O, [_g(-88 - 6 * k, z, O, 1.2) for k in range(4)], [(-88 - 3 * k, z + s * 0.75) for k in range(7) for s in (-1, 1)], caixa(-111, z, O, 3, 2))
    # Sequência em S: três meias-voltas de 4,5 m de raio.
    z, cx = -31.0, -20.0
    gs, cs, R = [], [], 4.5
    for k in range(3):
        c, sn = cx - 2 * R * k, 1 if k % 2 == 0 else -1
        for t in (40, 90, 140):
            a = math.radians(t)
            px, pz = c + R * math.cos(a), z - sn * R * math.sin(a)
            tx, tz = -math.sin(a), -sn * math.cos(a)
            gs.append(_g(px, pz, math.atan2(-tx, -tz), 1.8))
        for t in range(20, 161, 20):
            a = math.radians(t)
            for rr in (R - 1.15, R + 1.15):
                if rr < R or 30 < t < 150:
                    cs.append((c + rr * math.cos(a), z - sn * rr * math.sin(a)))
    curso("curvas", "curvas", cx + R, z + 10, N, gs, cs, caixa(cx - 5 * R, z + 7, S, 3, 2))
    # Oito: dois círculos de 5 m de raio que se tocam em (-68, -31).
    x8, R = -68.0, 5.0
    gs = [_g(x8, z, S, 2.0)]
    for lado in (-1, 1):                                   # círculo oeste para a esquerda, leste para a direita
        c = x8 + lado * R
        for t in (90, 180, 270):
            a = math.radians(t)
            # Do centro sai para o sul; a oeste vira à direita, a leste à esquerda.
            px, pz = c - lado * R * math.cos(a), z + R * math.sin(a)
            tx, tz = lado * math.sin(a), math.cos(a)
            gs.append(_g(px, pz, math.atan2(-tx, -tz), 2.0))
        gs.append(_g(x8, z, S, 2.0))
    curso("oito", "oito", x8, z - 9, S, gs, [(x8 + s * R, z) for s in (-1, 1)] + [(x8 + s * R + (R + 1.4) * math.cos(a), z + (R + 1.4) * math.sin(a)) for s in (-1, 1) for a in (np.radians([60, 120, 240, 300]))])
    # Desvio de obstáculo: 35 m de lançamento e a saída para o lado.
    curso("desvio", "desvio", -80, z, O, [_g(-117, z, O, 2.2), _g(-129, z - 2.6, O, 2.4), _g(-134, z - 2.6, O, 2.4)],
          [(-125, z + s) for s in (-1.0, 0.0, 1.0)] + [(-117, z + 1.4), (-117, z - 1.4)], caixa(-141, z - 2.6, O, 4, 2.4))
    # Ladeira de 12%: sobe 20 m até 2,4 m, patamar de 10 m, desce 20 m.
    z = -80.0
    curso("ladeira", "ladeira", -6, z, O, [_g(-20, z, O, 5.0, 0.3), _g(-40, z, O, 5.0, 2.4)], [], caixa(-30, z, O, 6, 5, 1.2))
    # Ré em linha reta por 25 m: a frente aponta para leste e o carro anda para oeste.
    z = 0.0
    curso("re_reta", "re_reta", -10, z, L, [_g(-10 - 5 * k, z, L, 3.0) for k in range(1, 6)], [(-10 - 5 * k, z + s * 1.7) for k in range(1, 6) for s in (-1, 1)], caixa(-38, z, L, 7, 3))
    # Passagem de 3,1 m para pesados.
    curso("estreita", "estreita", -44, z, O, [_g(-66 - 5 * k, z, O, 3.1) for k in range(4)], [(-66 - 5 * k, z + s * 1.6) for k in range(4) for s in (-1, 1)], caixa(-96, z, O, 16, 4))
    # Curva de 90° para pesados: raio de 15 m no eixo, corredor de 6 m.
    cx, cz, R = -112.0, 28.0, 15.0                          # entra para oeste em z=13, sai para o sul em x=-127
    gs, cs = [_g(-104, 13, O, 6.0)], []
    for t in (22, 45, 68):
        a = math.radians(t)
        gs.append(_g(cx - R * math.sin(a), cz - R * math.cos(a), O + a, 6.0))
    gs.append(_g(-127, 38, S, 6.0))
    for t in range(0, 91, 15):
        a = math.radians(t)
        cs += [(cx - q * math.sin(a), cz - q * math.cos(a)) for q in (R - 3.3, R + 3.3)]
    curso("curva_pesado", "curva", -78, 13, O, gs, cs, caixa(-127, 50, S, 18, 4))


def montar():
    r = malha()
    # O pátio encosta na rua por duas bocas largas.
    bocas = [box(-3.5, 2, 11.5, 12), box(-3.5, -66, 11.5, -56)]
    patio = unary_union([box(*PATIO)] + bocas)
    c = chao2d.Chao(r, LIMITE, [(patio, "asfalto")])
    vagas(r)
    exercicios(r)
    for e in r.ruas:
        e.guias = []
    s = sinais.Sinais(r)
    s.nos()
    s.ruas()
    s.afasta(c)
    # Partida junto à recepção, no Circuito sul, sentido leste.
    r.spot("start", 40, 25.7, L)
    r.spot("start_moto", -8, -14, O)
    r.spot("start_pesado", -60, 24, O)
    r.spot("recepcao", 56, 41, N)
    rota(r, "circuito", "Volta no circuito", ["A", "B", "ACC"], ["O", "S", "X", "N", "O", "X", "L", "S", "O"], "", None, 0)
    r.routes[-1]["start"] = "start"
    r.zones.append({"kind": "yard", "rect": [PATIO[0], PATIO[1], PATIO[2] - PATIO[0], PATIO[3] - PATIO[1]], "limit": 20})
    return r, c, s


if __name__ == "__main__":
    r, c, s = montar()
    j = r.json()
    for e in confere.malha(j):
        print("ERRO", e)
    from cidade import salvar
    salvar(r, "pista")
    print(len(j["lanes"]), "faixas", len(j["signs"]), "placas")
    if "--desenho" in sys.argv:
        ex = [([(q["pos"][0] - .3, q["pos"][2] - .3), (q["pos"][0] + .3, q["pos"][2] - .3), (q["pos"][0] + .3, q["pos"][2] + .3)], (255, 0, 0)) for cu in j["courses"] for q in cu["gates"]]
        for cu in j["courses"]:
            for q in cu["gates"]:
                x, _, z = q["pos"]
                f = (-math.sin(q["yaw"]), -math.cos(q["yaw"]))
                w = q["width"] / 2
                ex.append(([(x + f[1] * w, z - f[0] * w), (x - f[1] * w, z + f[0] * w), (x + f[0], z + f[1])], (255, 80, 0)))
            for q in cu["cones"]:
                ex.append(([(q[0] - .2, q[2]), (q[0], q[2] - .2), (q[0] + .2, q[2]), (q[0], q[2] + .2)], (255, 200, 0)))
            if cu["stop"]:
                q = cu["stop"]
                a, b = (q["len"], q["width"]) if abs(math.sin(q["yaw"])) > 0.7 else (q["width"], q["len"])
                x, _, z = q["pos"]
                ex.append(([(x - a / 2, z - b / 2), (x + a / 2, z - b / 2), (x + a / 2, z + b / 2), (x - a / 2, z + b / 2)], (0, 255, 0)))
        confere.desenhar(j, sys.argv[sys.argv.index("--desenho") + 1], 4.5, c, ex)
