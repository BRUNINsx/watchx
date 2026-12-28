"""Chão em 3D: pista, sarjeta, meio-fio com guia baixa, calçada, quadras e a
colisão de cada piso. Tudo sai dos polígonos de chao2d."""
import math

import numpy as np
import shapely
from shapely.geometry import LineString, Polygon, box
from shapely.ops import unary_union

from chao2d import _linhas
from linha import dire
from malha3d import Malha

ALTO, BAIXO = 0.15, 0.02
BLOCO, CEL = 64.0, 3.0


class Relevo:
    """Altura do terreno, reta entre os nós de uma grade: a pintura e a pista usam a mesma."""

    def __init__(self, altura):
        self.f, self.c = altura, {}

    def no(self, i, j):
        k = (i, j)
        if k not in self.c:
            self.c[k] = self.f(i * CEL, j * CEL)
        return self.c[k]

    def __call__(self, x, z):
        i, j = math.floor(x / CEL), math.floor(z / CEL)
        u, v = x / CEL - i, z / CEL - j
        a, b, c, d = self.no(i, j), self.no(i + 1, j), self.no(i, j + 1), self.no(i + 1, j + 1)
        return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v

    def plano(self, x0, z0, x1, z1):
        q = [self.f(x, z) for x in np.linspace(x0, x1, 7) for z in np.linspace(z0, z1, 7)]
        return max(q) - min(q) < 0.004


def polis(g):
    if g.is_empty:
        return []
    if g.geom_type == "Polygon":
        return [g]
    return [q for p in getattr(g, "geoms", []) for q in polis(p)]


class Piso:
    def __init__(self, altura):
        self.h = Relevo(altura)
        self.m = Malha()                                   # desenho
        self.col = {}                                      # superfície -> Malha (só posição)
        self._cel = {}

    # --- polígono deitado no terreno ---
    def _celulas(self, g):
        """Pedaços por bloco; onde há morro, por célula da grade."""
        x0, z0, x1, z1 = g.bounds
        caixas = []
        for i in range(math.floor(x0 / BLOCO), math.floor(x1 / BLOCO) + 1):
            for j in range(math.floor(z0 / BLOCO), math.floor(z1 / BLOCO) + 1):
                if (i, j) not in self._cel:
                    a, b = i * BLOCO, j * BLOCO
                    if self.h.plano(a, b, a + BLOCO, b + BLOCO):
                        self._cel[i, j] = [box(a, b, a + BLOCO, b + BLOCO)]
                    else:
                        xs = _cortes(a, a + BLOCO)
                        zs = _cortes(b, b + BLOCO)
                        self._cel[i, j] = [box(p, q, r, s) for p, r in zip(xs, xs[1:]) for q, s in zip(zs, zs[1:])]
                caixas += self._cel[i, j]
        cs = np.array(caixas)
        shapely.prepare(g)
        cs = cs[shapely.intersects(g, cs)]
        return [q for p in shapely.intersection(g, cs) for q in polis(p)]

    def deita(self, g, camada, cor=1.0, dy=0.0, col=None, ver=True, giro=0.0):
        """Polígono(s) sobre o terreno. col = superfície que também recebe colisão."""
        for p in polis(g):
            for q in self._celulas(p):
                if q.area < 2e-4:
                    continue
                for t in shapely.constrained_delaunay_triangles(q).geoms:
                    a = np.array(t.exterior.coords)[:3]
                    if (a[1, 1] - a[0, 1]) * (a[2, 0] - a[0, 0]) - (a[1, 0] - a[0, 0]) * (a[2, 1] - a[0, 1]) < 0:
                        a = a[::-1]
                    self.tri([(x, self.h(x, z) + dy, z) for x, z in a], camada, cor, col, ver, giro)

    def tri(self, P, camada, cor=1.0, col=None, ver=True, giro=0.0, ao=1.0):
        from camadas import CAMADAS
        P = np.array(P)
        n = np.cross(P[1] - P[0], P[2] - P[0])
        L = np.linalg.norm(n)
        if L < 1e-9:
            return
        if ver:
            e = CAMADAS[camada][1]
            c, s = math.cos(giro), math.sin(giro)
            U = np.column_stack([P[:, 0] * c + P[:, 2] * s, P[:, 2] * c - P[:, 0] * s]) / e
            if abs(n[1]) < 0.5 * L:                        # em pé: corre pela parede
                U = np.column_stack([P[:, 0] * n[2] / L - P[:, 2] * n[0] / L, -P[:, 1]]) / e
            self.m.soma(P, n / L, U, [(0, 1, 2)], camada, cor, ao)
        if col:
            self.colide(P, col)

    def quad(self, a, b, c, d, camada, cor=1.0, col=None, ver=True, ao=1.0):
        self.tri([a, b, c], camada, cor, col, ver, ao=ao)
        self.tri([a, c, d], camada, cor, col, ver, ao=ao)

    def colide(self, P, sup):
        m = self.col.setdefault(sup, [])
        m.append(np.asarray(P, float).reshape(-1, 3))


def _cortes(a, b):
    k = np.arange(math.floor(a / CEL) + 1, math.ceil(b / CEL)) * CEL
    return [a] + [float(q) for q in k if a + 1e-6 < q < b - 1e-6] + [b]


class Rebaixo:
    """Trecho de guia baixa: rampa de dentro da calçada até a pista."""
    FUNDO, ABA = 1.2, 0.8

    def __init__(self, chao, p, fora, larg):
        """p = ponto na borda da pista (ou perto); fora = para dentro da calçada."""
        self.p, self.fora, self.along = np.array(p, float), np.array(fora, float), dire(fora)
        self.meia = larg / 2
        b = chao.pista.boundary
        n = max(5, int((larg + 2 * self.ABA) / 0.4))
        est = sorted(set([round(q, 3) for q in np.linspace(-self.meia - self.ABA, self.meia + self.ABA, n)] + [-self.meia, self.meia]))
        self.pts = []
        for u in est:
            q = self.p + self.along * u
            r = LineString([q - self.fora * 2.5, q + self.fora * 2.5]).intersection(b)
            cs = [np.array(g.coords[0]) for g in getattr(r, "geoms", [r]) if not g.is_empty]
            if not cs:
                self.pts = []
                return
            self.pts.append((u, min(cs, key=lambda c: abs(float((c - q) @ self.fora)))))
        self.poli = Polygon([c for _, c in self.pts] + [c + self.fora * self.FUNDO for _, c in self.pts[::-1]]).buffer(0)

    def alt(self, u):
        k = min(max((abs(u) - self.meia) / self.ABA, 0.0), 1.0)
        return BAIXO + (ALTO - BAIXO) * k


def rebaixos(rede, chao):
    """Uma rampa em cada ponta de travessia e em cada entrada de carro."""
    out, usado = [], []

    def tenta(p, fora, larg):
        r = Rebaixo(chao, p, fora, larg)
        if not r.pts or r.poli.area < 0.5 or not chao.calcada.buffer(0.02).contains(r.poli):
            return
        if any(r.poli.intersects(q) for q in usado):
            return
        usado.append(r.poli.buffer(0.05))
        out.append(r)
    for c in rede.crosswalks:
        a, b = np.array([c["a"][0], c["a"][2]]), np.array([c["b"][0], c["b"][2]])
        d = (b - a) / np.linalg.norm(b - a)
        # Perto da esquina a guia já faz curva: a rampa fica na metade de fora da faixa.
        cen = (a + b) / 2
        no = min((n for n in rede.nos.values()), key=lambda n: np.linalg.norm(n.p - cen))
        v = dire(d)
        lado = 0.9 * np.sign(float((cen - no.p) @ v)) if np.linalg.norm(no.p - cen) < 40 else 0.0
        tenta(a + d * 0.6 + v * lado, -d, 1.8)
        tenta(b - d * 0.6 + v * lado, d, 1.8)
    for e in rede.ruas:
        for s, sd, g in getattr(e, "guias", []):
            p, d = e.eixo.em(s)
            meia = e.perf["hd"] if sd > 0 else e.perf["he"]
            tenta(p + dire(d) * sd * meia, dire(d) * sd, g)
    return out


def meio_fio(piso, chao, rb):
    """Guia de concreto acompanhando o contorno da pista, com colisão em rampa curta."""
    arv = shapely.STRtree([r.poli for r in rb]) if rb else None
    fora_ = lambda q: not chao.asfalto.contains(shapely.Point(q))
    for linha in chao.guias():
        L = LineString(linha)
        cortes = {0.0, L.length}
        for q in linha:
            cortes.add(round(L.project(shapely.Point(q)), 3))
        rs = [rb[k] for k in arv.query(L.buffer(0.1))] if arv else []
        rs = [r for r in rs if L.distance(shapely.Point(r.pts[0][1])) < 0.05]
        for r in rs:
            cortes.update(round(L.project(shapely.Point(c)), 3) for _, c in r.pts)
        for s in np.arange(0, L.length, 3.0 if any(piso.h.f(*q) for q in linha[::4]) else 30.0):
            cortes.add(float(s))
        ss = sorted(cortes)
        ss = [s for k, s in enumerate(ss) if k == 0 or s - ss[k - 1] > 0.01]
        P = [np.array(L.interpolate(s).coords[0]) for s in ss]
        fech = np.linalg.norm(P[0] - P[-1]) < 0.02
        N = []
        for k in range(len(P)):
            a = P[k - 1] if k else (P[-2] if fech else P[0])
            b = P[k + 1] if k + 1 < len(P) else (P[1] if fech else P[-1])
            d = b - a
            N.append(dire(d / max(np.linalg.norm(d), 1e-9)))
        m = len(P) // 2
        sn = 1.0 if fora_((P[m - 1] + P[m]) / 2 + N[m] * 0.05) else -1.0
        H = []
        for q in P:
            h = ALTO
            for r in rs:
                w = q - r.p
                u = float(w @ r.along)
                if abs(u) <= r.meia + r.ABA + 0.02 and min(np.linalg.norm(q - c) for _, c in r.pts) < 0.5:
                    h = min(h, r.alt(u))
            H.append(h)
        for k in range(len(P) - 1):
            i, j = (k, k + 1) if sn > 0 else (k + 1, k)
            q = []
            for t in (i, j):
                n, y = N[t] * sn, piso.h(*P[t])
                f = P[t] + n * 0.15
                q.append((np.array([P[t][0], y, P[t][1]]), H[t], np.array([f[0], y, f[1]]), np.array([n[0], 0, n[1]])))
            (a, ha, fa, na), (b, hb, fb, nb) = q
            Y = lambda p, h: p + np.array([0, h, 0])
            topo = lambda h: h + (ALTO - h) * 0.125 + 0.005
            cor = "#c9c5bb"
            piso.quad(Y(b, hb), Y(b, -0.06), Y(a, -0.06), Y(a, ha), "concreto", cor, ao=0.8)
            piso.quad(Y(fb, topo(hb)), Y(b, hb + 0.002), Y(a, ha + 0.002), Y(fa, topo(ha)), "concreto", cor)
            piso.colide([Y(b, hb), Y(b - nb * 0.12, -0.005), Y(a - na * 0.12, -0.005)], "sidewalk")
            piso.colide([Y(b, hb), Y(a - na * 0.12, -0.005), Y(a, ha)], "sidewalk")


def rampas(piso, rb, camada="concreto", cor="#cfcabf"):
    for r in rb:
        for (u0, a), (u1, b) in zip(r.pts, r.pts[1:]):
            fa, fb = a + r.fora * r.FUNDO, b + r.fora * r.FUNDO
            v = lambda q, h: (q[0], piso.h(*q) + h, q[1])
            P = [v(fa, ALTO), v(a, r.alt(u0)), v(b, r.alt(u1)), v(fb, ALTO)]
            for t in ((0, 1, 2), (0, 2, 3)):
                T = np.array([P[k] for k in t])
                n = np.cross(T[1] - T[0], T[2] - T[0])
                piso.tri(T if n[1] > 0 else T[::-1], camada, cor, "sidewalk")


def lombada(piso, e, s, comp=3.7, alto=0.08):
    """Relevo de verdade, com as faixas amarelas inclinadas."""
    he, hd = e.perf["he"] - 0.32, e.perf["hd"] - 0.32
    n, w = 8, 0.5
    cols = np.arange(-he, hd - 0.05, w).tolist() + [hd]
    arco = lambda t: alto * (1 - (2 * t - 1) ** 2)
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        for i, (u0, u1) in enumerate(zip(cols, cols[1:])):
            q = []
            for t, u in ((t0, u0), (t0, u1), (t1, u1), (t1, u0)):
                p, d = e.eixo.em(s + (t - 0.5) * comp)
                p = p + dire(d) * u
                q.append((p[0], piso.h(*p) + arco(t) + 0.004, p[1]))
            am = (i + k // 2) % 4 < 2
            for idx in ((0, 1, 2), (0, 2, 3)):
                T = np.array([q[v] for v in idx])
                nn = np.cross(T[1] - T[0], T[2] - T[0])
                piso.tri(T if nn[1] > 0 else T[::-1], "tinta" if am else "asfalto", "#f0b41c" if am else 1.0, "bump")


def chao(piso, rede, c, lotes_piso=(), piso_quadra="grama"):
    """Monta tudo. lotes_piso = [(polígono, camada, cor, superfície)] por cima das quadras."""
    rb = rebaixos(rede, c)
    asf = c.asfalto
    pat = unary_union([p for p, _ in c.patios]) if c.patios else Polygon()
    # Sarjeta de concreto junto da guia.
    borda = unary_union([LineString(g) for g in c.guias()])
    piso.sarjeta = borda.buffer(0.30, cap_style="flat").intersection(asf)
    piso.deita(asf.union(pat).difference(piso.sarjeta).difference(c.terra), "asfalto", col="asphalt")
    if not c.terra.is_empty:
        piso.deita(c.terra, "terra", "#b9b2a6", col="dirt")
    piso.deita(piso.sarjeta, "concreto", "#a9a59c", col="asphalt")
    cal = c.calcada.difference(unary_union([r.poli for r in rb])) if rb else c.calcada
    piso.deita(cal, "ladrilho", "#e6e1d6", ALTO, col="sidewalk")
    if c.elevado.area > 0:
        piso.deita(c.elevado, "grama", 1.0, ALTO, col="sidewalk")
    rampas(piso, rb)
    meio_fio(piso, c, rb)
    q = unary_union(c.quadras)
    if lotes_piso:
        q = q.difference(unary_union([p for p, *_ in lotes_piso]).buffer(0.001))
    piso.deita(q, piso_quadra, 1.0, ALTO, col="grass")
    if getattr(c, "margem", None) is not None:             # beira de estrada, no nível do pavimento
        piso.deita(c.margem, "grama", 1.0, 0.0, col="grass")
        alta = q.union(unary_union([p for p, *_ in lotes_piso])).union(c.calcada)
        for g in _linhas(c.margem.buffer(0.02).intersection(alta.boundary)):      # degrau até a quadra
            for a, b in zip(g.coords, g.coords[1:]):
                ya, yb = piso.h(*a), piso.h(*b)
                for (i, y0), (j, y1) in (((a, ya), (b, yb)), ((b, yb), (a, ya))):
                    piso.quad((i[0], y0 + ALTO, i[1]), (i[0], y0 - 0.02, i[1]), (j[0], y1 - 0.02, j[1]), (j[0], y1 + ALTO, j[1]), "terra", "#9a8f78", col="grass")
    for p, camada, cor, sup in lotes_piso:
        piso.deita(p, camada, cor, ALTO, col=sup)
    for e in rede.ruas:
        for s in e.op.get("lombadas", []):
            lombada(piso, e, s)
    return rb
