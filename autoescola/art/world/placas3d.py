"""Placas, semáforos, postes com fiação, pontos de ônibus, orelhões, lixeiras e
árvores de rua. Tudo na malha "miudo", que some de longe."""
import math

import numpy as np
from shapely.geometry import Point
from shapely.ops import unary_union

import nomes_ruas
import tex_placas
from linha import dire, frente, yaw

FERRO, PRETO, CONC = "#8b9094", "#17181a", "#b8b4aa"


class Rua3D:
    def __init__(self, rede, chao, piso, m, cena, rampas, rng):
        self.r, self.c, self.piso, self.m, self.cena, self.rng = rede, chao, piso, m, cena, rng
        self.ocup = []                                     # (x, z, raio)
        self.proib = unary_union([q.poli.buffer(0.35) for q in rampas])

    def livre(self, x, z, r):
        p = Point(x, z)
        if self.c.asfalto.distance(p) < 0.5:               # quinas em curva: a guia não é reta ali
            return False
        return not self.proib.intersects(p.buffer(r)) and all(math.hypot(x - a, z - b) > r + q for a, b, q in self.ocup)

    def ocupa(self, x, z, r):
        self.ocup.append((x, z, r))

    # --- placas ---
    def placas(self):
        pilha = {}
        for s in self.r.signs:
            x, y, z = s["pos"]
            k = (round(x, 2), round(z, 2))
            n = pilha.get(k, 0)
            pilha[k] = n + 1
            velho = self.m.base(x, y, z, math.degrees(s["yaw"]))
            self._placa(s["code"], s["value"], n)
            self.m.t = velho
            if n == 0:
                self.ocupa(x, z, 0.5)
                self.cena.caixa(x, y, z, 0.09, 2.2, 0.09)

    def _placa(self, cod, val, n):
        m = self.m
        if cod == "I-RUA":
            alt = 2.75 + n * 0.0
            if n == 0:
                m.tubo((0, 0, 0), (0, 3.1, 0), 0.03, 5, cor=FERRO)
            y = alt + (0.17 if n else -0.17)
            uv = tex_placas.uv_nome(nomes_ruas.NOMES.index(val)) if val in nomes_ruas.NOMES else None
            if uv:
                w, h = 0.42, 0.155
                for sz in (-1, 1):
                    m.quad((-sz * w, y + h, sz * 0.03), (-sz * w, y - h, sz * 0.03), (sz * w, y - h, sz * 0.03), (sz * w, y + h, sz * 0.03), "nomes", 1.0, uv=uv)
            return
        k = {"R-19": f"R-19:{val}", "R-24a": f"R-24a:{val}"}.get(cod, cod)
        folha, camada = (tex_placas.REGULAM, "regulam") if k in tex_placas.REGULAM else (tex_placas.ADVERT, "advert")
        if k not in folha:
            raise ValueError(f"placa sem desenho: {k}")
        u0, v0, u1, v1 = tex_placas.uv(folha, k)
        cen = 2.35
        m.tubo((0, 0, 0.03), (0, cen + 0.28, 0.03), 0.028, 5, cor=FERRO)
        if cod == "R-1":
            r, pts = 0.32, [(1.02 * math.cos(math.radians(22.5 + 45 * i)), 1.02 * math.sin(math.radians(22.5 + 45 * i))) for i in range(8)]
        elif cod == "R-2":
            r, pts = 0.40, [(0.96, 0.91), (-0.96, 0.91), (0.0, -0.75)]
        elif cod[0] == "R":
            r, pts = 0.29, [(0.985 * math.cos(2 * math.pi * i / 18), 0.985 * math.sin(2 * math.pi * i / 18)) for i in range(18)]
        elif cod[0] == "A":
            r, pts = 0.40, [(0.99, 0), (0, 0.99), (-0.99, 0), (0, -0.99)]
        else:
            r, pts = 0.27, [(0.98, 0.98), (-0.98, 0.98), (-0.98, -0.98), (0.98, -0.98)]
        # (px, py) vistos de frente; a direita de quem olha é -X.
        P = [(-px * r, cen + py * r, -0.015) for px, py in pts]
        U = [(u0 + (0.5 + px / 2) * (u1 - u0), v0 + (0.5 - py / 2) * (v1 - v0)) for px, py in pts]
        m.poligono(P, (0, 0, -1), camada, uv=U)
        m.poligono([(x, y, 0.0) for x, y, _ in P[::-1]], (0, 0, 1), "liso", "#85898c")

    # --- semáforos ---
    def semaforos(self, sup):
        m = self.m
        for q in sup:
            x, y, z = q["pos"]
            velho = m.base(x, y, z, math.degrees(q["yaw"]))
            h, b = q["altura"], q["braco"]
            m.tubo((0, 0, 0), (0, h, 0), 0.085 if b else 0.05, 7, cor="#4c5155", r1=0.06 if b else 0.045)
            if b:
                m.tubo((0, h - 0.45, 0), (b + 0.25, h - 0.05, -0.3), 0.055, 6, cor="#4c5155", r1=0.035)
            m.t = velho
            self.ocupa(x, z, 0.5)
            self.cena.caixa(x, y, z, 0.18, h, 0.18)
        for l in self.r.lights:
            for c in l["heads"]:
                x, y, z = c["pos"]
                velho = m.base(x, y, z, math.degrees(c["yaw"]))
                n = 3 if c["kind"] == "car" else 2
                a = n * 0.29 / 2 + 0.05
                m.caixa(-0.16, -a, -0.11, 0.16, a, 0.12, "liso", PRETO)
                if n == 3:                                 # anteparo com filete claro
                    m.caixa(-0.27, -a - 0.1, 0.02, 0.27, a + 0.1, 0.04, "liso", "#d8d8d2", faces="ns")
                    m.quad((0.25, a + 0.08, 0.017), (0.25, -a - 0.08, 0.017), (-0.25, -a - 0.08, 0.017), (-0.25, a + 0.08, 0.017), "liso", PRETO)
                for k in range(n):                         # pala sobre cada lente
                    yy = ((n - 1) * 0.5 - k) * 0.29 + 0.115
                    m.quad((-0.12, yy, -0.11), (-0.12, yy - 0.03, -0.30), (0.12, yy - 0.03, -0.30), (0.12, yy, -0.11), "liso", PRETO, dupla=True)
                    for s in (-1, 1):
                        m.quad((s * 0.12, yy, -0.11), (s * 0.12, yy - 0.16, -0.11), (s * 0.12, yy - 0.12, -0.22), (s * 0.12, yy - 0.03, -0.30), "liso", PRETO, dupla=True)
                m.t = velho

    def radares(self, lista):
        m = self.m
        for p, giro, dy in lista:
            y = self.piso.h(*p) + dy
            velho = m.base(p[0], y, p[1], math.degrees(giro))
            m.tubo((0, -0.2, 0), (0, 3.6, 0), 0.08, 8, cor="#d9dcdd")
            m.caixa(-0.26, 3.4, -0.28, 0.26, 4.0, 0.28, "liso", "#e8c22c", "nsewud")
            m.caixa(-0.17, 3.52, -0.30, 0.17, 3.86, -0.28, "liso", "#15181a", "nsewud")
            m.t = velho
            self.ocupa(p[0], p[1], 0.6)
            self.cena.caixa(p[0], y, p[1], 0.2, 4.0, 0.2)

    # --- postes e fios ---
    def postes(self, passo=31.0, sem=()):
        for e in self.r.ruas:
            if e.nome in sem:
                continue
            a, b = e.Ta + 13.0, e.eixo.L - e.Tb - 13.0     # longe da esquina: a frente do ônibus varre a calçada
            if b - a < 4:
                continue
            n = max(1, round((b - a) / passo))
            lados = (1, -1) if e.perf["canteiro"] else ((1,) if e.k % 2 else (-1,))
            for sd in lados:
                ant = None
                meia = e.perf["hd"] if sd > 0 else e.perf["he"]
                for k in range(n + 1 if b - a > 25 else 1):
                    s = a + (b - a) * k / n
                    for d_ in (0, 1.2, -1.2, 2.4, -2.4, 3.6, -3.6, 4.8, -4.8):
                        p, d = e.eixo.em(s + d_)
                        q = p + dire(d) * sd * (meia + 0.75 + (0.4 if e.perf["folga"] else 0.0))
                        if self.livre(q[0], q[1], 0.22):
                            break
                    else:
                        continue
                    self.ocupa(q[0], q[1], 0.45)
                    y = self.piso.h(*q) + 0.15
                    topo = self._poste(q, y, dire(d) * -sd, trafo=k == n // 2 and e.k % 3 == 0)
                    if ant is not None:
                        self._fios(ant, topo)
                    ant = topo

    def _poste(self, q, y, para, trafo):
        """`para` = direção da pista. Devolve os pontos de amarração dos fios."""
        m = self.m
        velho = m.base(q[0], y, q[1], math.degrees(yaw(para)))
        m.tubo((0, 0, 0), (0, 8.8, 0), 0.15, 7, "concreto", CONC, r1=0.10)
        m.caixa(-0.9, 8.35, -0.06, 0.9, 8.47, 0.06, "madeira", "#8d7a66")
        m.tubo((0, 7.35, 0), (0, 7.75, -2.1), 0.035, 5, cor=FERRO)
        m.caixa(-0.14, 7.70, -2.75, 0.14, 7.82, -2.05, "liso", "#9da2a6", faces="nsewu")
        m.quad((-0.12, 7.695, -2.7), (0.12, 7.695, -2.7), (0.12, 7.695, -2.15), (-0.12, 7.695, -2.15), "liso", "#fff4dc", noite=2.5)
        if trafo:
            m.tubo((0.33, 6.2, 0.1), (0.33, 7.1, 0.1), 0.24, 9, cor="#7e8488")
            m.tubo((0.33, 7.1, 0.1), (0.33, 7.2, 0.1), 0.24, 9, cor="#7e8488", r1=0.02)
        am = [m.ponto(x, h, 0) for x, h in ((-0.8, 8.5), (0.0, 8.5), (0.8, 8.5), (0.12, 6.7), (0.12, 6.2))]
        luz = m.ponto(0, 7.6, -2.4)
        m.t = velho
        self.cena.caixa(q[0], y, q[1], 0.28, 8.5, 0.28)
        self.cena.d["postes"].append([round(float(v), 2) for v in luz])
        return am

    def _fios(self, a, b):
        # Os braços podem estar invertidos entre um poste e outro.
        if np.linalg.norm(a[0] - b[0]) > np.linalg.norm(a[0] - b[2]):
            b = [b[2], b[1], b[0], b[3], b[4]]
        for k, (p, q) in enumerate(zip(a, b)):
            L = np.linalg.norm(q - p)
            f = L * (0.018 if k < 3 else 0.03)
            pts = [p + (q - p) * t - np.array([0, 4 * f * t * (1 - t), 0]) for t in np.linspace(0, 1, 6)]
            for u, v in zip(pts, pts[1:]):
                self.m.tubo(u, v, 0.012 if k < 3 else 0.022, 3, cor="#1c1d1f")

    # --- mobiliário ---
    def onibus(self):
        m = self.m
        for e in self.r.ruas:
            for s, sd in e.op.get("onibus", []):
                meia = e.perf["hd"] if sd > 0 else e.perf["he"]
                p, d = e.eixo.em(s - sd * 1.5)
                q = p + dire(d) * sd * (meia + 2.0)
                y = self.piso.h(*q) + 0.15
                velho = m.base(q[0], y, q[1], math.degrees(yaw(-dire(d) * sd)))
                for x in (-1.9, 1.9):
                    m.tubo((x, 0, 0.55), (x, 2.45, 0.55), 0.045, 6, cor="#39424a")
                    m.tubo((x, 2.35, 0.55), (x, 2.55, -0.75), 0.04, 6, cor="#39424a")
                m.caixa(-2.1, 2.45, -0.9, 2.1, 2.55, 0.75, "liso", "#2f6f8f")
                m.quad((1.85, 2.2, 0.6), (1.85, 0.5, 0.6), (-1.0, 0.5, 0.6), (-1.0, 2.2, 0.6), "liso", "#9fb6bf", dupla=True)
                m.quad((-1.05, 2.2, 0.56), (-1.05, 0.5, 0.56), (-1.85, 0.5, 0.56), (-1.85, 2.2, 0.56), "avisos", uv=_cel(1 + e.k % 3), noite=0.5)
                m.caixa(-1.0, 0.42, 0.1, 1.7, 0.48, 0.5, "madeira", "#b98a5c")
                for x in (-0.8, 1.5):
                    m.caixa(x - 0.04, 0, 0.15, x + 0.04, 0.42, 0.45, "liso", "#39424a", faces="nsew")
                m.t = velho
                self.ocupa(q[0], q[1], 2.4)
                self.cena.caixa(*[*(q + dire(d) * sd * 0.55)][:1], y, (q + dire(d) * sd * 0.55)[1], 3.9, 2.4, 0.12, yaw(-dire(d) * sd))

    def espalha(self, tipos, rng):
        """Lixeiras, orelhões e bancos nas calçadas. tipos = {nome da rua: [peças]}"""
        for e in self.r.ruas:
            for sd in (1, -1):
                meia = e.perf["hd"] if sd > 0 else e.perf["he"]
                for s in np.arange(e.Ta + 16, e.eixo.L - e.Tb - 15, 25.0):
                    pecas = tipos.get(e.nome, ())
                    if not pecas:
                        continue
                    p, d = e.eixo.em(s + rng.uniform(-4, 4))
                    q = p + dire(d) * sd * (meia + 0.6 + (0.5 if e.perf["folga"] else 0.0))
                    if not self.livre(q[0], q[1], 0.5):
                        continue
                    self.ocupa(q[0], q[1], 0.6)
                    y = self.piso.h(*q) + 0.15
                    velho = self.m.base(q[0], y, q[1], math.degrees(yaw(dire(d) * sd)))
                    getattr(self, "_" + pecas[int(rng.integers(len(pecas)))])()
                    self.m.t = velho
                    self.cena.caixa(q[0], y, q[1], 0.45, 1.1, 0.45)

    def _lixeira(self):
        m = self.m
        m.tubo((0, 0, 0), (0, 1.0, 0), 0.03, 5, cor=FERRO)
        m.tubo((0, 0.42, -0.2), (0, 0.98, -0.2), 0.15, 8, cor="#d8842a", r1=0.19)
        m.tubo((0, 0.95, -0.2), (0, 0.96, -0.2), 0.16, 8, cor="#1b1b1b", r1=0.01)

    def _orelhao(self):
        m = self.m
        m.tubo((0, 0, 0), (0, 1.3, 0), 0.04, 6, cor=FERRO)
        m.caixa(-0.13, 1.15, -0.12, 0.13, 1.6, 0.02, "liso", "#2c3f5c")
        # Concha: meia esfera aberta para a calçada.
        n, k = 9, 5
        P = lambda i, j: (0.42 * math.sin(math.pi * j / k) * math.cos(math.pi * i / n), 1.62 + 0.46 * math.cos(math.pi * j / k), 0.02 + 0.42 * math.sin(math.pi * j / k) * math.sin(math.pi * i / n))
        for i in range(n):
            for j in range(k - 1):
                m.quad(P(i + 1, j), P(i + 1, j + 1), P(i, j + 1), P(i, j), "liso", "#1f8f6b", dupla=True)

    def _banco(self):
        m = self.m
        for x in (-0.6, 0.6):
            m.caixa(x - 0.05, 0, -0.2, x + 0.05, 0.42, 0.2, "concreto", "#b9b5aa", faces="nsew")
        m.caixa(-0.85, 0.42, -0.22, 0.85, 0.48, 0.22, "madeira", "#a87448")

    def arvores(self, ruas, rng, passo=15.0):
        """ruas = {nome: [tipos]}; a árvore fica no canteiro junto da guia."""
        for e in self.r.ruas:
            tipos = ruas.get(e.nome)
            if not tipos:
                continue
            if e.perf["canteiro"]:
                for s in np.arange(e.Ta + 7, e.eixo.L - e.Tb - 6, 13.0):
                    if any(abs(s - t["s"]) < 6 for t in e.op.get("travessias", [])):
                        continue
                    self._arvore(e.eixo.em(s)[0], tipos[0], rng, 0.0)
                tipos = tipos[1:]
                if not tipos:
                    continue
            for sd in (1, -1):
                meia = e.perf["hd"] if sd > 0 else e.perf["he"]
                for s in np.arange(e.Ta + 8 + (sd > 0) * 4, e.eixo.L - e.Tb - 6, passo):
                    if rng.random() < 0.18:
                        continue
                    p, d = e.eixo.em(s + rng.uniform(-2, 2))
                    q = p + dire(d) * sd * (meia + 0.75 + (0.4 if e.perf["folga"] else 0.0))
                    if self.livre(q[0], q[1], 0.9):
                        self._arvore(q, tipos[int(rng.integers(len(tipos)))], rng, 1.0)

    def _arvore(self, q, tipo, rng, cova):
        y = self.piso.h(*q) + 0.15
        if cova:
            m = self.m
            velho = m.base(q[0], y, q[1], 0)
            m.quad((-0.45, 0.012, -0.45), (-0.45, 0.012, 0.45), (0.45, 0.012, 0.45), (0.45, 0.012, -0.45), "terra", "#a08a78")
            m.t = velho
        self.ocupa(q[0], q[1], 0.8)
        self.cena.d["arvores"].append([round(float(q[0]), 2), round(y, 2), round(float(q[1]), 2), round(float(rng.uniform(0, 6.28)), 2), round(float(rng.uniform(0.8, 1.15)), 2), tipo])
        self.cena.caixa(q[0], y, q[1], 0.3, 2.5, 0.3)


def _cel(i):
    from tex_fachada import uv
    return uv(4, 4, i)
