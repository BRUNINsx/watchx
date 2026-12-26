"""Cena de mapa: malha base e de detalhe, colisores, marcas, zonas e objetos,
todos sob a mesma pilha de transformações. Grava .glb por setor + layout.json."""
import json
import math
import os

import numpy as np

import saida
from geo import Malha, cor



def _quat(m):
    t = np.trace(m)
    if t > 0:
        s = math.sqrt(t + 1) * 2
        return [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4]
    i = int(np.argmax(np.diag(m)))
    j, k = (i + 1) % 3, (i + 2) % 3
    s = math.sqrt(max(m[i, i] - m[j, j] - m[k, k] + 1, 1e-9)) * 2
    q = [0, 0, 0, 0]
    q[i], q[j], q[k], q[3] = s / 4, (m[j, i] + m[i, j]) / s, (m[k, i] + m[i, k]) / s, (m[k, j] - m[j, k]) / s
    return q


def arred(v, n=3):
    return [round(float(x), n) + 0.0 for x in v]


class Cena:
    celula = 50.0                              # lado do setor (uma malha por setor)

    def __init__(self, nome):
        self.nome = nome
        self.b, self.d = Malha(), Malha()     # base (faz sombra) e detalhe (some de longe)
        self.d.pilha = self.b.pilha
        self.col = {}                          # superfície -> {"box": [...], "hull": [...], "mesh": [...]}
        self.marcas, self.zonas, self.objetos, self.plantas = [], [], [], {}
        self.portas, self.escadas, self.assentos, self.extras = [], [], [], {}
        self.r = np.random.default_rng(7)

    def em(self, *a, **k):
        return self.b.em(*a, **k)

    def suja(self, pe):
        """Paredes feitas daqui em diante têm o pé sujo a partir da altura pe (None desliga)."""
        self.b.pe = self.d.pe = pe

    def ponto(self, x, y, z):
        return (self.b.m @ np.array([x, y, z, 1.0]))[:3]

    def giro(self):
        m = self.b.m[:3, :3]
        return m / np.linalg.norm(m, axis=0)

    # --- colisão ---
    def _col(self, sup, tipo, dado):
        self.col.setdefault(sup, {"box": [], "hull": [], "mesh": []})[tipo].append(dado)

    def colisor(self, x0, y0, z0, x1, y1, z1, sup="concrete"):
        c = self.ponto((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
        q = _quat(self.giro())
        self._col(sup, "box", arred([*c, abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), *q], 4))

    def convexo(self, pts, sup="concrete"):
        self._col(sup, "hull", [arred(self.ponto(*p)) for p in pts])

    def triangulos(self, P, I, sup="concrete"):
        P = np.asarray(P, float) @ self.b.m[:3, :3].T + self.b.m[:3, 3]
        self._col(sup, "mesh", [arred(P[i]) for t in I for i in t])

    def solido(self, x0, y0, z0, x1, y1, z1, camada="concreto", c=1.0, sup="concrete", det=False, **k):
        (self.d if det else self.b).caixa(x0, y0, z0, x1, y1, z1, camada, c, **k)
        self.colisor(x0, y0, z0, x1, y1, z1, sup)

    # --- pontos do jogo ---
    def _yaw(self, extra=0.0):
        g = self.giro()
        return math.degrees(math.atan2(g[0, 2], g[2, 2])) + extra

    def marca(self, grupo, x, y, z, yaw=0.0):
        """Marker3D. yaw em graus: 0 olha para -Z, 90 para -X, 180 para +Z, -90 para +X."""
        self.marcas.append([grupo, arred(self.ponto(x, y, z)), round(self._yaw(yaw), 2)])

    def zona(self, nome, x, y, z, sx, sy, sz):
        self.zonas.append([nome, arred(self.ponto(x, y, z)), arred([sx, sy, sz]), round(self._yaw(), 2)])

    def objeto(self, id, x, y, z, yaw=0.0, grupos=(), escala=1.0, estado=None):
        o = {"id": id, "pos": arred(self.ponto(x, y, z)), "yaw": round(self._yaw(yaw), 2)}
        if grupos:
            o["groups"] = list(grupos)
        if escala != 1.0:
            o["scale"] = escala
        if estado:
            o["mech"] = estado
        self.objetos.append(o)

    def planta(self, tipo, x, y, z, escala=1.0, yaw=None, tom=1.0):
        yaw = self.r.uniform(0, 360) if yaw is None else yaw
        self.plantas.setdefault(tipo, []).append(arred([*self.ponto(x, y, z), yaw, escala, tom]))

    def porta(self, x, y, z, yaw=0.0, abre=100.0):
        self.portas.append([arred(self.ponto(x, y, z)), round(self._yaw(yaw), 2), abre])

    def escada_mao(self, x, y, z, altura, yaw=0.0):
        """Escada de marinheiro presa à parede atrás de -Z local; sobe olhando para -Z."""
        with self.em(x, y, z, ry=yaw):
            for s in (-0.24, 0.24):
                self.d.caixa(s - 0.025, 0.1, 0.10, s + 0.025, altura + 0.9, 0.15, "metal", "#8d969c", sem="d")
                for k in range(int(altura // 1.5) + 1):
                    self.d.caixa(s - 0.015, 0.3 + k * 1.5, 0.0, s + 0.015, 0.34 + k * 1.5, 0.12, "metal", "#8d969c", sem="n")
            for k in range(int(altura / 0.3)):
                self.d.caixa(-0.22, 0.28 + k * 0.3, 0.11, 0.22, 0.31 + k * 0.3, 0.14, "metal", "#ffc21a", sem="ew")
            self.escadas.append([arred(self.ponto(0, 0, 0.02)), round(self._yaw(), 2), round(altura, 2)])

    def assento(self, x, y, z, yaw=0.0):
        self.assentos.append([arred(self.ponto(x, y, z)), round(self._yaw(yaw), 2)])

    # --- saída ---
    def _setores(self, m, sufixo):
        if m is None:
            return
        cen = m["pos"][m["idx"]].mean(1)
        cel = np.floor(cen[:, [0, 2]] / self.celula).astype(int)
        for cx, cz in np.unique(cel, axis=0):
            t = m["idx"][(cel[:, 0] == cx) & (cel[:, 1] == cz)]
            u, inv = np.unique(t.reshape(-1), return_inverse=True)
            s = {k: v[u] for k, v in m.items() if k != "idx"}
            s["idx"] = inv.reshape(-1, 3).astype(np.uint32)
            yield f"s_{cx + 20}_{cz + 20}_{sufixo}", s

    def gravar(self, pasta_glb, pasta_layout, ao=True, extras=()):
        base, det = self.b.juntar(), self.d.juntar()
        malhas = [m for m in (base, det) if m]
        outras = [m for _, m, _ in extras]
        if ao:
            saida.oclusao(malhas + outras, dist=4.5, n=int(os.environ.get("AO_RAIOS", "20")))
        nos = [(n, m, "mundo") for n, m in self._setores(base, "base")]
        nos += [(n, m, "mundo") for n, m in self._setores(det, "det")]
        nos += list(extras)
        os.makedirs(pasta_glb, exist_ok=True)
        os.makedirs(pasta_layout, exist_ok=True)
        saida.gravar_glb(os.path.join(pasta_glb, self.nome + ".glb"), nos)
        layout = {"map": self.nome, "collision": self.col, "markers": self.marcas, "zones": self.zonas, "props": self.objetos,
                  "plants": self.plantas, "doors": self.portas, "ladders": self.escadas, "seats": self.assentos, **self.extras}
        with open(os.path.join(pasta_layout, self.nome + ".json"), "w") as f:
            json.dump(layout, f, separators=(",", ":"))
        n = lambda m: 0 if m is None else len(m["idx"])
        print(f"{self.nome}: base {n(base)} tri, detalhe {n(det)} tri, extras {sum(n(m) for m in outras)}, "
              f"{sum(len(v['box']) for v in self.col.values())} caixas, {len(self.objetos)} objetos, {len(nos)} malhas")
