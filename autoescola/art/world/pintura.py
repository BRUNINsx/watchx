"""Sinalização horizontal. Cada traço sai da regra que a faixa já tem na malha:
quem muda a malha muda a pintura."""
import math
import os

import numpy as np
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

from chao2d import faixa_poli
from linha import dire, frente

FINA = 0.12


class Letras:
    """Texto como polígono, tirado do contorno da Overpass."""

    def __init__(self):
        self.f = TTFont(os.path.join(os.environ.get("FONTES", "/tmp"), "overpass-700.ttf"))
        self.gs, self.cmap, self.hmtx = self.f.getGlyphSet(), self.f.getBestCmap(), self.f["hmtx"]
        self.alto = self.f["OS/2"].sCapHeight
        self.c = {}

    def _glifo(self, ch):
        if ch not in self.c:
            pen = DecomposingRecordingPen(self.gs)
            self.gs[self.cmap[ord(ch)]].draw(pen)
            aneis, cur = [], []
            for op, a in pen.value:
                if op == "moveTo":
                    cur = [a[0]]
                elif op == "lineTo":
                    cur.append(a[0])
                elif op == "qCurveTo":
                    pts, p0 = list(a), cur[-1]
                    for i in range(len(pts) - 1):
                        c = pts[i]
                        fim = pts[i + 1] if i == len(pts) - 2 else ((c[0] + pts[i + 1][0]) / 2, (c[1] + pts[i + 1][1]) / 2)
                        for t in (0.34, 0.67, 1.0):
                            cur.append(tuple((1 - t) ** 2 * p0[k] + 2 * t * (1 - t) * c[k] + t * t * fim[k] for k in (0, 1)))
                        p0 = fim
                elif op == "curveTo":
                    p0 = cur[-1]
                    for t in (0.25, 0.5, 0.75, 1.0):
                        cur.append(tuple((1 - t) ** 3 * p0[k] + 3 * t * (1 - t) ** 2 * a[0][k] + 3 * t * t * (1 - t) * a[1][k] + t ** 3 * a[2][k] for k in (0, 1)))
                elif op in ("closePath", "endPath"):
                    aneis.append(cur)
            g = Polygon()
            for r in sorted((Polygon(q).buffer(0) for q in aneis if len(q) > 2), key=lambda q: -q.area):
                g = g.symmetric_difference(r)
            self.c[ch] = (g, self.hmtx[self.cmap[ord(ch)]][0])
        return self.c[ch]

    def texto(self, s, larg, alto):
        """Centrado em x, base em y = 0 (y cresce para a frente do motorista)."""
        x, out = 0.0, []
        for ch in s:
            g, av = self._glifo(ch) if ch != " " else (Polygon(), 300)
            out.append(affinity.translate(g, x))
            x += av + 25
        g = unary_union(out)
        return affinity.scale(affinity.translate(g, -x / 2), larg / x, alto / self.alto, origin=(0, 0))


class Pintura:
    def __init__(self, rede, chao):
        self.r, self.c, self.l = rede, chao, Letras()
        self.cores = {}

    def poe(self, cor, g):
        self.cores.setdefault(cor, []).append(g)

    def no(self, g, p, d):
        """Desenho local (x = direita, y = frente) posto em p, olhando para d."""
        r = dire(d)
        return affinity.affine_transform(g, [r[0], d[0], r[1], d[1], p[0], p[1]])

    def tira(self, cor, e, s0, s1, off, larg=FINA, seq=None):
        if s1 - s0 < 0.2:
            return
        if seq is None:
            self.poe(cor, faixa_poli(e.eixo, s0, s1, -(off - larg / 2), off + larg / 2, 1.0))
            return
        cheio, vazio = seq
        n = max(1, round((s1 - s0 + vazio) / (cheio + vazio)))
        passo = (s1 - s0 + vazio) / n
        for k in range(n):
            a = s0 + k * passo
            self.poe(cor, faixa_poli(e.eixo, a, min(a + cheio, s1), -(off - larg / 2), off + larg / 2, 1.0))

    # --- ruas ---
    def ruas(self):
        for e in self.r.ruas:
            for a, b, ids in e.secoes:
                self._secao(e, a, b, ids)
            self._bordas(e)

    def _secao(self, e, a, b, ids):
        p, fx = e.perf, e.perf["faixas"]
        L = self.r.lanes
        if not p["unica"] and not p["canteiro"]:
            ida = next(L[ids[i]] for i, f in enumerate(fx) if f["sent"] > 0 and f["i"] == 0)["overtake"]
            volta = next(L[ids[i]] for i, f in enumerate(fx) if f["sent"] < 0 and f["i"] == 0)["overtake"]
            if ida and volta:
                self.tira("amarela", e, a, b, 0.0, FINA, (2.0, 4.0))
            elif not ida and not volta:
                if e.lim >= 60 or p["nf"] > 1:
                    for o in (-0.12, 0.12):
                        self.tira("amarela", e, a, b, o)
                else:
                    self.tira("amarela", e, a, b, 0.0)
            else:                                          # a linha do lado de quem não pode é contínua
                self.tira("amarela", e, a, b, 0.12, FINA, (2.0, 4.0) if ida else None)
                self.tira("amarela", e, a, b, -0.12, FINA, (2.0, 4.0) if volta else None)
        for i, f in enumerate(fx):
            l = L[ids[i]]
            borda = f["off"] + (f["w"] / 2) * (1 if f["off"] > 0 or p["unica"] and f["sent"] > 0 else -1)
            if f["kind"] == "bike":
                dentro = f["off"] - math.copysign(f["w"] / 2, f["off"])
                self.tira("vermelha", e, a, b, f["off"], f["w"] - 0.3)
                self.tira("branca", e, a, b, dentro, 0.2)
                continue
            if l["right"] >= 0 and L[l["right"]]["kind"] == "drive":
                self.tira("branca", e, a, b, borda, FINA, (2.0, 4.0) if l["change_right"] else None)

    def _bordas(self, e):
        p, a, b = e.perf, e.Ta, e.eixo.L - e.Tb
        for sd in ((1, "hd", "est_d", "bici_d"), (-1, "he", "est_e", "bici_e")):
            s, meia, est, bici = sd[0], p[sd[1]], p[sd[2]], p[sd[3]]
            if est or bici:
                continue
            if p["bordo"]:
                self.tira("branca", e, a, b, s * (meia - max(0.42, p["folga"])))
                if p["canteiro"]:
                    self.tira("branca", e, a, b, s * (p["canteiro"] / 2 + 0.25))
            else:
                self.tira("amarela", e, a, b, s * (meia - 0.40), 0.10)

    # --- cruzamentos ---
    def retencoes(self):
        for e, s, sent, tipo in self.r.retencoes:
            fs = [f for f in e.perf["faixas"] if f["sent"] == sent]
            if not fs:
                continue
            x0 = min(f["off"] - f["w"] / 2 for f in fs) + 0.15
            x1 = max(f["off"] + f["w"] / 2 for f in fs) - 0.15
            p, d = e.eixo.em(s)
            d = d * sent
            lo, hi = sorted((x0 * sent, x1 * sent))
            if tipo == "stop":
                self.poe("branca", self.no(box(lo, -0.4, hi, 0.0), p, d))
            else:
                n = max(1, int((hi - lo + 0.3) / 0.8))
                w = (hi - lo + 0.3) / n
                for k in range(n):
                    self.poe("branca", self.no(box(lo + k * w, -0.3, lo + (k + 1) * w - 0.3, 0.0), p, d))

    def em_faixa(self, lane, s):
        P = np.array(lane["pts"])[:, [0, 2]]
        for a, b in zip(P, P[1:]):
            L = float(np.linalg.norm(b - a))
            if s <= L or b is P[-1]:
                return a + (b - a) / L * s, (b - a) / L
            s -= L
        return P[-1], (P[-1] - P[-2]) / np.linalg.norm(P[-1] - P[-2])

    def chegadas(self):
        L = self.r.lanes
        feitos = set()
        for q in self.r.stops:
            l = L[q["lane"]]
            if q["junction"] < 0 or l["kind"] != "drive" or l["id"] in feitos:
                continue
            feitos.add(l["id"])
            comp = float(np.linalg.norm(np.diff(np.array(l["pts"]), axis=0), axis=1).sum())
            if q["control"] == "stop" and comp > 9:
                p, d = self.em_faixa(l, q["s"] - 4.6)
                self.poe("branca", self.no(self.l.texto("PARE", min(l["width"] - 0.7, 2.5), 2.4), p, d))
            elif q["control"] == "yield" and comp > 9:
                p, d = self.em_faixa(l, q["s"] - 5.4)
                t = Polygon([(0, 0), (0.8, 3.2), (-0.8, 3.2)])
                self.poe("branca", self.no(t.difference(Polygon([(0, 0.9), (0.52, 2.95), (-0.52, 2.95)])), p, d))
            multi = l["left"] >= 0 or l["right"] >= 0 and L[l["right"]]["kind"] == "drive"
            if comp > 19 and (multi or q["control"] == "light"):
                v = {L[k]["turn"] for k in l["next"]}
                p, d = self.em_faixa(l, q["s"] - 14.0)
                self.poe("branca", self.no(seta(v), p, d))

    def travessias(self):
        for c in self.r.crosswalks:
            a, b = np.array([c["a"][0], c["a"][2]]), np.array([c["b"][0], c["b"][2]])
            L = float(np.linalg.norm(b - a))
            d = (b - a) / L
            m = c["width"] / 2
            n = int((L + 0.6) // 1.0)
            ini = (L - (n * 1.0 - 0.6)) / 2
            g = unary_union([box(-m, ini + k, m, ini + k + 0.4) for k in range(n)])
            self.poe("branca", self.no(g, a, d).intersection(self.c.asfalto.buffer(-0.32)))

    # --- vagas ---
    def vagas(self):
        t = 0.10
        for v in self.r.parking:
            p, d = np.array([v["pos"][0], v["pos"][2]]), frente(v["yaw"])
            w, c = v["width"] / 2, v["len"] / 2
            r = box(-w, -c, w, c)
            if v["kind"] == "parallel":
                g = r.buffer(t / 2, join_style="mitre").difference(r.buffer(-t / 2, join_style="mitre"))
                guia = box(w - 0.31, -99, w + 1, 99) if v["curb"] == "right" else box(-w - 1, -99, -w + 0.31, 99)
                g = g.difference(guia)                     # o lado do meio-fio fica sem linha
            else:                                          # aberta na entrada
                g = unary_union([box(-w - t / 2, -c, -w + t / 2, c), box(w - t / 2, -c, w + t / 2, c), box(-w, c - t, w, c)])
                if v["id"] in ("perp_re", "garagem", "doca", "doca_2", "s3", "s4"):
                    g = affinity.scale(g, 1, -1, origin=(0, 0))
            self.poe("branca", self.no(g, p, d))
            if v["reserved"]:
                self.poe("azul" if v["reserved"] == "pcd" else "branca", self.no(box(-0.7, -0.7, 0.7, 0.7) if v["reserved"] == "pcd" else self.l.texto("IDOSO", 1.7, 1.2), p, d))
            elif v["id"].startswith(("vaga_p", "doca")):
                self.poe("amarela", self.no(self.l.texto("CARGA", 2.4, 1.6), p, d))

    def onibus(self):
        for e in self.r.ruas:
            for s, sd in e.op.get("onibus", []):
                meia = e.perf["hd"] if sd > 0 else e.perf["he"]
                larg = e.perf["est_d"] or e.perf["faixas"][e.da_ponta(sd)]["w"]
                p, d = e.eixo.em(s - sd * 3)
                p, d = p + dire(d) * sd * (meia - 0.35 - larg / 2 + 0.2), d * sd
                r = box(-larg / 2 + 0.3, -8.5, larg / 2 - 0.1, 8.5)
                self.poe("amarela", self.no(r.difference(r.buffer(-0.12, join_style="mitre")), p, d))
                self.poe("amarela", self.no(self.l.texto("ÔNIBUS", 2.0, 2.2), p, d))

    def bicicletas(self):
        for e in self.r.ruas:
            for f in e.perf["faixas"]:
                if f["kind"] == "bike":
                    a, b = e.Ta + 5, e.eixo.L - e.Tb - 5
                    for s in np.arange(a, b, 32.0):
                        p, d = e.eixo.em(s)
                        self.poe("branca", self.no(bicicleta(), p + dire(d) * f["off"], d * f["sent"]))

    def escola(self):
        for e in self.r.ruas:
            if e.lim == 30 and any(t.get("escola") for t in e.op.get("travessias", [])):
                for sent in (1, -1):
                    i = e.da_ponta(sent)
                    s = e.Ta + 14 if sent > 0 else e.eixo.L - e.Tb - 14
                    p, d = e.eixo.em(s)
                    self.poe("branca", self.no(self.l.texto("ESCOLA", 2.6, 2.2), p + dire(d) * e.perf["faixas"][i]["off"], d * sent))

    def cursos(self):
        """Caixas e raias dos exercícios do pátio."""
        for c in self.r.courses:
            q = c["stop"]
            if q:
                p, d = np.array([q["pos"][0], q["pos"][2]]), frente(q["yaw"])
                r = box(-q["width"] / 2, -q["len"] / 2, q["width"] / 2, q["len"] / 2)
                self.poe("amarela", self.no(r.buffer(0.06, join_style="mitre").difference(r.buffer(-0.06, join_style="mitre")), p, d))
            s = c["start"]
            p, d = np.array([s["pos"][0], s["pos"][2]]), frente(s["yaw"])
            w = min(max((g["width"] for g in c["gates"][:1]), default=2), 4) / 2
            self.poe("branca", self.no(box(-w, 0.4, w, 0.7), p, d))
            if c["kind"] in ("prancha", "oito"):
                pts = [np.array([g["pos"][0], g["pos"][2]]) for g in c["gates"]]
                if c["kind"] == "prancha":
                    f = frente(c["gates"][0]["yaw"])
                    a = pts[0]
                    self.poe("branca", self.no(unary_union([box(-0.36, 0, -0.30, 8), box(0.30, 0, 0.36, 8), box(-0.36, 0, 0.36, 0.06), box(-0.36, 7.94, 0.36, 8)]), a, f))
                else:
                    for k in (-1, 1):
                        m = Point(pts[0][0] + 5 * k, pts[0][1])
                        self.poe("branca", m.buffer(5.05, 32).difference(m.buffer(4.95, 32)))

    def tudo(self):
        for f in (self.ruas, self.retencoes, self.chegadas, self.travessias, self.vagas, self.onibus, self.bicicletas, self.escola, self.cursos):
            f()
        return self

    COR = {"branca": "#f2f1ea", "amarela": "#f7c21a", "vermelha": "#a8372c", "azul": "#1d5aa8"}

    def deita(self, piso, area=None):
        lim = (self.c.asfalto if area is None else area).difference(self.c.terra)
        fora = getattr(piso, "sarjeta", None)
        cima = Polygon()
        for cor in ("branca", "amarela", "azul", "vermelha"):  # a de cima recorta a de baixo
            gs = self.cores.get(cor)
            if not gs:
                continue
            g = unary_union(gs).intersection(lim)
            if fora is not None and cor != "vermelha":
                g = g.difference(fora)
            g = g.difference(cima)
            piso.deita(g.simplify(0.004), "tinta", self.COR[cor], 0.006)
            cima = cima.union(g)


def seta(v):
    """Setas de conversão: v = conjunto de straight/left/right."""
    out = []
    haste = lambda a, b, w=0.16: LineString([a, b]).buffer(w / 2, cap_style="flat")
    if "straight" in v or not v:
        out += [haste((0, 0), (0, 3.4)), Polygon([(-0.32, 3.3), (0.32, 3.3), (0, 5.0)])]
    for k, s in (("left", -1), ("right", 1)):
        if k in v:
            y = 1.6 if "straight" in v else 2.6
            c = [(0, 0), (0, y - 0.4)] + [(s * 0.55 * (1 - math.cos(t)), y - 0.4 + 0.9 * math.sin(t)) for t in np.linspace(0.2, 1.4, 6)]
            out += [LineString(c).buffer(0.08, cap_style="flat"), Polygon([(s * 0.42, y - 0.15), (s * 0.42, y + 1.15), (s * 1.0, y + 0.5)])]
    return unary_union(out)


def bicicleta():
    w = 0.05
    roda = lambda y: Point(0, y).buffer(0.34, 12).difference(Point(0, y).buffer(0.27, 12))
    q = LineString([(0, -0.55), (0.22, -0.2), (0, 0.55), (0.42, 0.42)]).buffer(w)
    g = unary_union([roda(-0.55), roda(0.55), q, LineString([(0.22, -0.2), (0.38, 0.40)]).buffer(w), LineString([(0.30, -0.36), (0.30, -0.10)]).buffer(w)])
    return affinity.scale(g, 1.0, 1.35, origin=(0, 0))
