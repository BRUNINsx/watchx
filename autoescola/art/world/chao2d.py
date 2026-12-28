"""Polígonos do chão tirados da malha viária: pista, ilhas, meio-fio, calçada e
miolo das quadras. Tudo em shapely, no plano (x, z)."""
import math

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

GUIA = 0.15           # largura do meio-fio


def faixa_poli(eixo, s0, s1, esq, dir_, passo=1.4):
    ss = eixo.amostras(s0, s1, 20.0, passo)
    a, b = eixo.paralela(ss, -esq), eixo.paralela(ss, dir_)
    return Polygon(np.vstack([a, b[::-1]])).buffer(0)


def pista(rede):
    """União das ruas com as esquinas arredondadas. Guarda também cada tipo de piso."""
    tiras = {}
    for e in rede.ruas:
        tiras[e.k] = faixa_poli(e.eixo, 0, e.eixo.L, e.perf["he"], e.perf["hd"])
    disc = [Point(*c).buffer(R, 48) for c, R in rede.discos]
    base = unary_union(list(tiras.values()) + disc)
    extra = []
    for n in rede.nos.values():
        ps = n.pernas
        if len(ps) < 2:
            continue
        perto = unary_union([tiras[q.e.k] for q in ps] + [d for d, (c, _) in zip(disc, rede.discos) if np.allclose(c, n.p)])
        miolo = [n.p + s * np.array([-q.u[1], q.u[0]]) * m for q in ps for s, m in ((1, q.hd), (-1, q.he))]
        perto = perto.union(Polygon(shapely.MultiPoint(miolo).convex_hull) if len(ps) > 2 else shapely.MultiPoint(miolo).convex_hull)
        for r in {n.r, *n.op.get("cantos", {}).values()}:
            zona = [q for q in n.cantos if q[3] == r] if n.controle != "roundabout" else n.cantos
            if not zona:
                continue
            f = perto.intersection(Point(*n.p).buffer(90)).buffer(r, 16).buffer(-r, 16)
            if n.controle == "roundabout":
                extra.append(f.intersection(Point(*n.p).buffer(max(q.T for q in ps) + 2)))
                continue
            for i, j, c, _ in zona:
                raio = r / math.tan(((j.ang - i.ang) % (2 * math.pi)) / 2) * 1.1 + 0.5
                extra.append(f.intersection(Point(*c).buffer(raio + 1.0)))
        extra.append(perto.intersection(Point(*n.p).buffer(max(q.borda for q in ps) + 0.5)))
    return shapely.set_precision(unary_union([base] + extra).buffer(0.01, join_style="mitre").buffer(-0.01, join_style="mitre"), 0.001), tiras


def canteiros(rede):
    out = []
    for e in rede.ruas:
        c = e.perf["canteiro"]
        if c <= 0.3:
            continue
        cortes = [e.Ta + 0.6] + [x for t in e.op.get("travessias", []) for x in (t["s"] - 2.6, t["s"] + 2.6)] + [e.eixo.L - e.Tb - 0.6]
        for a, b in zip(cortes[::2], cortes[1::2]):
            f = faixa_poli(e.eixo, a, b, c / 2 - 0.25, c / 2 - 0.25)
            r = min(c / 2 - 0.3, 1.2)
            out.append(f.buffer(-r).buffer(r, 8))
    return out


class Chao:
    def __init__(self, rede, limite, patios=()):
        """limite = (x0, z0, x1, z1); patios = [(polígono, piso)] pavimentados sem calçada."""
        self.rede, self.limite = rede, box(*limite)
        self.pista, self.tiras = pista(rede)
        self.canteiros = canteiros(rede)
        self.ilhas = [Point(*c).buffer(r, 32) for c, r in rede.ilhas]
        self.patios = list(patios)
        elevado = unary_union(self.canteiros + self.ilhas) if self.canteiros or self.ilhas else Polygon()
        pat = unary_union([p for p, _ in self.patios]) if self.patios else Polygon()
        self.asfalto = self.pista.difference(elevado)
        self.elevado = elevado
        cal = rede.calcada
        fora = self.pista.buffer(cal, 16).difference(self.pista)
        self.calcada = fora.difference(pat).intersection(self.limite)
        # Estrada: sem guia nem calçada; o mato encosta no pavimento.
        sem = [self.tiras[e.k].buffer(cal + 2, cap_style="flat") for e in rede.ruas if not e.perf["guia"]]
        sem += [Point(*n.p).buffer(max(q.T for q in n.pernas) + 6) for n in rede.nos.values() if n.op.get("guia") is False]
        self.semguia = unary_union(sem) if sem else Polygon()
        self.calcada = self.calcada.difference(self.semguia)
        terra = [self.tiras[e.k] for e in rede.ruas if e.perf["piso"] == "terra"]
        self.terra = unary_union(terra).intersection(self.asfalto) if terra else Polygon()
        self.quadras = [g for g in _polis(self.limite.difference(self.pista.buffer(cal, 16)).difference(pat)) if g.area > 2]

    def quadra(self, x, z):
        for g in self.quadras:
            if g.contains(Point(x, z)):
                return g
        raise ValueError(f"sem quadra em {x}, {z}")

    def guias(self):
        """Contornos onde a pista encontra calçada, canteiro ou ilha, com a calçada à esquerda... do lado de fora."""
        linhas = []
        borda = self.asfalto.boundary
        pat = unary_union([p for p, _ in self.patios]).buffer(0.05) if self.patios else None
        dentro = borda.intersection(self.limite.buffer(-0.05))
        if pat is not None:
            dentro = dentro.difference(pat)
        if not self.semguia.is_empty:
            dentro = dentro.difference(self.semguia.difference(self.elevado.buffer(0.05)))
        for g in _linhas(shapely.line_merge(dentro) if dentro.geom_type != "LineString" else dentro):
            if g.length > 0.3:
                linhas.append(np.array(g.coords))
        return linhas


def _polis(g):
    if g.is_empty:
        return []
    if g.geom_type == "Polygon":
        return [g]
    return [q for p in getattr(g, "geoms", []) for q in _polis(p)]


def _linhas(g):
    if g.is_empty:
        return []
    if g.geom_type in ("LineString", "LinearRing"):
        return [g]
    return [q for p in getattr(g, "geoms", []) for q in _linhas(p)]
