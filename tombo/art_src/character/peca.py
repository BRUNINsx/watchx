"""Peça de malha com tudo que o jogo precisa por canto: normal, UV, cor, tinta e pesos."""
import copy

import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import comum
import sdf
import pesos as pz
from assar import UV_NEUTRO
from atlas import BRANCO

FIXA, TINTA_A, TINTA_B = 0.0, 1.0, 0.5   # alfa da cor: quem pinta o vértice
SEL_NADA, SEL_BOCA, SEL_OLHO = 0.0, 0.5, 1.0  # UV2.y: qual deslocamento de atlas se aplica


class Peca:
    """V (n,3); T (m,3) triângulos; por canto: N (m,3,3) e UV (m,3,2); por vértice: cor, uv2, W."""

    def __init__(self, V, T, N=None, tipo="corpo"):
        self.V = np.asarray(V, float)
        self.T = np.asarray(T, int)
        self.N = N if N is not None else self._normais()
        self.UV = np.tile(np.array(BRANCO, float), (len(self.T), 3, 1))
        self.cor = np.ones((len(self.V), 4))
        self.uv2 = np.zeros((len(self.V), 2))
        self.uv2[:, 0] = 1.0
        self.W = None
        self.tipo = tipo
        self.morfos = {}
        self.sup = np.zeros(len(self.T), int)
        self.DUV = np.tile(np.array(UV_NEUTRO, float), (len(self.T), 3, 1))   # UV do atlas de detalhe
        self.TG = np.zeros((len(self.T), 3, 4))                               # tangente por canto
        t = np.cross(self.N, [0.31, 0.17, 0.94])
        self.TG[..., :3] = t / np.maximum(np.linalg.norm(t, axis=2, keepdims=True), 1e-9)
        self.TG[..., 3] = 1.0
        self.face_tipo = np.zeros(len(self.T), int)                           # 0 = tecido visto de fora
        self.det = {}

    def _normais(self):
        a, b, c = (self.V[self.T[:, i]] for i in range(3))
        fn = np.cross(b - a, c - a)
        n = np.zeros_like(self.V)
        for i in range(3):
            np.add.at(n, self.T[:, i], fn)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        return n[self.T]

    def pinta(self, rgb, canal=TINTA_A, inflar=1.0):
        self.cor[:, :3] = rgb
        self.cor[:, 3] = canal
        self.uv2[:, 0] = inflar
        return self

    def tinge(self, rgb, m):
        """Mistura rgb (multiplicado) com máscara m por vértice."""
        m = np.clip(m, 0, 1)[:, None]
        self.cor[:, :3] *= (1 - m) + m * np.array(rgb)
        return self

    def pesa(self, tipo=None, W=None, suave=2):
        self.W = pz.matriz(W if W is not None else pz.pesos(self.V, tipo or self.tipo), OSSOS)
        E = self.arestas()
        for _ in range(suave):
            self.W = 0.5 * self.W + 0.5 * comum.media(self.W, E)
        self.W /= self.W.sum(1, keepdims=True)
        return self

    def arestas(self):
        e = np.concatenate([self.T[:, [0, 1]], self.T[:, [1, 2]], self.T[:, [2, 0]]])
        return np.unique(np.sort(e, 1), axis=0)

    def projeta_uv(self, reg, u, v, mascara):
        """UV plana: u, v por vértice (0..1), nas faces em que `mascara` (por face) vale."""
        x0, y0, x1, y1 = reg
        uv = np.stack([x0 + np.clip(u, 0, 1) * (x1 - x0), y0 + (1 - np.clip(v, 0, 1)) * (y1 - y0)], 1)
        self.UV[mascara] = uv[self.T[mascara]]
        return self

    def centro_faces(self):
        return self.V[self.T].mean(1)

    def espelhada(self):
        q = Peca(self.V * [-1, 1, 1], self.T[:, ::-1], (self.N * [-1, 1, 1])[:, ::-1], self.tipo)
        q.UV, q.cor, q.uv2, q.sup = self.UV[:, ::-1].copy(), self.cor.copy(), self.uv2.copy(), self.sup.copy()
        q.DUV, q.face_tipo, q.det = self.DUV[:, ::-1].copy(), self.face_tipo.copy(), dict(self.det)
        q.TG = (self.TG * [-1, 1, 1, -1])[:, ::-1]
        if self.W is not None:
            troca = [OSSOS.index(o[:-2] + {"_l": "_r", "_r": "_l"}[o[-2:]]) if o[-2:] in ("_l", "_r") else i for i, o in enumerate(OSSOS)]
            q.W = self.W[:, troca]
        q.morfos = {k: d * [-1, 1, 1] for k, d in self.morfos.items()}
        return q

    def bvh(self):
        return BVHTree.FromPolygons([tuple(v) for v in self.V], [tuple(int(i) for i in t) for t in self.T])

    def oclusao(self, obstaculos, forca=0.62, alcance=0.10, raios=40):
        """Sombra de contato por vértice, multiplicada na cor."""
        i = np.arange(raios) + 0.5
        r, a = np.sqrt(i / raios), np.pi * (1 + 5 ** 0.5) * i
        disco = np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - r * r)], 1)
        n = np.zeros_like(self.V)
        for c in range(3):
            np.add.at(n, self.T[:, c], self.N[:, c])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        arv = [o.bvh() for o in obstaculos]
        oc = np.zeros(len(self.V))
        for k in range(len(self.V)):
            nn = n[k]
            t = np.cross(nn, [0, 0, 1] if abs(nn[2]) < 0.9 else [1, 0, 0])
            t /= np.linalg.norm(t)
            D = disco @ np.stack([t, np.cross(nn, t), nn])
            o = Vector(self.V[k] + nn * 0.003)
            s = 0.0
            for d in D:
                dd = Vector(d)
                perto = min((h[3] for h in (b.ray_cast(o, dd, alcance) for b in arv) if h[3] is not None), default=None)
                if perto is not None:
                    s += 1 - (perto / alcance) ** 0.8
            oc[k] = s / raios
        oc = 0.5 * oc + 0.5 * comum.media(oc, self.arestas())
        self.cor[:, :3] *= (1 - forca * np.clip(oc * 1.35, 0, 1))[:, None]
        return self


OSSOS = []


def junta(*ps):
    V, T, N, UV, cor, uv2, W, sup = [], [], [], [], [], [], [], []
    base = 0
    nomes = {k for p in ps for k in p.morfos}
    morfos = {k: [] for k in nomes}
    for p in ps:
        V.append(p.V); T.append(p.T + base); N.append(p.N); UV.append(p.UV); cor.append(p.cor); uv2.append(p.uv2); W.append(p.W); sup.append(p.sup)
        for k in nomes:
            morfos[k].append(p.morfos.get(k, np.zeros_like(p.V)))
        base += len(p.V)
    q = Peca(np.concatenate(V), np.concatenate(T), np.concatenate(N), ps[0].tipo)
    q.UV, q.cor, q.uv2, q.sup = np.concatenate(UV), np.concatenate(cor), np.concatenate(uv2), np.concatenate(sup)
    q.DUV, q.TG, q.face_tipo = (np.concatenate([getattr(p, a) for p in ps]) for a in ("DUV", "TG", "face_tipo"))
    q.det = {k: d for p in ps for k, d in p.det.items()}
    q.W = np.concatenate(W) if all(w is not None for w in W) else None
    q.morfos = {k: np.concatenate(d) for k, d in morfos.items()}
    return q


def so_faces(p, m):
    """Peça só com as faces da máscara (vértices sem uso somem)."""
    q = copy.copy(p)
    usados = np.unique(p.T[m])
    mapa = np.full(len(p.V), -1)
    mapa[usados] = np.arange(len(usados))
    q.V, q.cor, q.uv2 = p.V[usados], p.cor[usados], p.uv2[usados]
    q.W = None if p.W is None else p.W[usados]
    q.T, q.N, q.UV, q.sup, q.DUV, q.TG, q.face_tipo = mapa[p.T[m]], p.N[m], p.UV[m], p.sup[m], p.DUV[m], p.TG[m], p.face_tipo[m]
    if hasattr(p, "direcao"):
        q.direcao = p.direcao[m]
    q.det = dict(p.det)
    q.morfos = {k: d[usados] for k, d in p.morfos.items()}
    return q


def solda(p):
    """Une vértices na mesma posição (a emenda do espelho); normal e UV são por canto."""
    _, pri, inv = np.unique(np.round(p.V, 5), axis=0, return_index=True, return_inverse=True)
    q = copy.copy(p)
    q.V, q.cor, q.uv2, q.T = p.V[pri], p.cor[pri], p.uv2[pri], inv.ravel()[p.T]
    q.W = None if p.W is None else p.W[pri]
    q.morfos = {k: d[pri] for k, d in p.morfos.items()}
    return q


def abre(ob, f, cortes, esp=0.006, fundo=0.035, tipo="corpo", planar=True):
    """Corta a malha fechada nas aberturas e dobra a borda para dentro (espessura do pano).
    cortes = [(ponto, normal que aponta para fora, regiao(P)->bool)]. Devolve Peca."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    planos = bm.faces.layers.float_vector.new("pl")
    tp = bm.faces.layers.int.new("tp")
    ng = bm.verts.layers.float_vector.new("ng")
    for p, n, regiao in cortes:
        n = Vector(n).normalized()
        fs = [q for q in bm.faces if regiao(np.array(q.calc_center_median()))]
        geom = list({e for q in fs for e in q.edges}) + list({v for q in fs for v in q.verts}) + fs
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=p, plane_no=n, clear_outer=True, dist=0.0015)
        bm.verts.ensure_lookup_table()
    if cortes:
        soltos = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=soltos, context="VERTS")
        bordas = {e for e in bm.edges if e.is_boundary}
        bmesh.ops.dissolve_degenerate(bm, dist=0.002, edges=[e for e in bm.edges])
        # Vértices de borda muito próximos viram um só: menos triângulo fino.
        bv = list({v for e in bm.edges if e.is_boundary for v in e.verts})
        bmesh.ops.remove_doubles(bm, verts=bv, dist=0.004)
    vs = list(bm.verts)
    co = np.array([v.co for v in vs])
    g = sdf.gradiente(f, co, 1.5e-3)
    for v, q in zip(vs, g):
        v[ng] = Vector(q)
    if cortes:
        def plano_de(e):
            m = np.array((e.verts[0].co + e.verts[1].co) / 2)
            d = [(abs((m - np.array(p)) @ np.array(Vector(n).normalized())) + (0 if r(m) else 1), i) for i, (p, n, r) in enumerate(cortes)]
            return Vector(cortes[min(d)[1]][1]).normalized()
        borda = [e for e in bm.edges if e.is_boundary]
        normal_v = {}
        for e in borda:
            for v in e.verts:
                normal_v[v] = plano_de(e)
        r = bmesh.ops.extrude_edge_only(bm, edges=borda)
        novos = [x for x in r["geom"] if isinstance(x, bmesh.types.BMVert)]
        for x in r["geom"]:
            if isinstance(x, bmesh.types.BMFace):
                x[tp] = 1
        dono = {}
        for v in novos:
            viz = [e.other_vert(v) for e in v.link_edges if e.other_vert(v) in normal_v]
            o = min(viz, key=lambda w: (w.co - v.co).length)
            dono[v] = o
        for v, o in dono.items():
            v[ng] = o[ng]
            v.co = o.co - o[ng] * esp
        for q in bm.faces:
            if q[tp] == 1:
                q[planos] = normal_v[next(v for v in q.verts if v in normal_v)]
        borda2 = [e for e in bm.edges if e.is_boundary]
        r = bmesh.ops.extrude_edge_only(bm, edges=borda2)
        novos2 = [x for x in r["geom"] if isinstance(x, bmesh.types.BMVert)]
        for x in r["geom"]:
            if isinstance(x, bmesh.types.BMFace):
                x[tp] = 2
        for v in novos2:
            o = min((e.other_vert(v) for e in v.link_edges if e.other_vert(v) in dono), key=lambda w: (w.co - v.co).length)
            pn = normal_v[dono[o]]
            v[ng] = o[ng]
            v.co = o.co - pn * fundo - o[ng] * 0.004
        # Tampa no fundo da abertura: ninguém enxerga através da roupa oca.
        for q in bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)["faces"]:
            q[tp] = 3
            q[planos] = normal_v[dono[min((e.other_vert(v) for v in q.verts for e in v.link_edges if e.other_vert(v) in dono), key=lambda w: (w.co - q.verts[0].co).length)]]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces) if False else None
    bmesh.ops.triangulate(bm, faces=bm.faces, quad_method="SHORT_EDGE")
    bm.verts.index_update()
    V = np.array([v.co for v in bm.verts])
    T, N, tipos = [], [], []
    for q in bm.faces:
        tipos.append(q[tp])
        T.append([v.index for v in q.verts])
        if q[tp] == 3:
            N.append([list(q[planos])] * 3)
        elif q[tp] == 1:
            N.append([list((Vector(q[planos]) * 0.85 + v[ng] * 0.3).normalized()) for v in q.verts])
        else:
            s = -1.0 if q[tp] == 2 else 1.0
            N.append([list(v[ng] * s) for v in q.verts])
    bm.free()
    p = Peca(V, T, np.array(N), tipo)
    p.face_tipo[:] = tipos
    # Orientação: faces cuja normal geométrica discorda da normal de luz são viradas.
    a, b, c = (p.V[p.T[:, i]] for i in range(3))
    fn = np.cross(b - a, c - a)
    vira = (fn * p.N.mean(1)).sum(1) < 0
    p.T[vira] = p.T[vira][:, ::-1]
    p.N[vira] = p.N[vira][:, ::-1]
    return p
