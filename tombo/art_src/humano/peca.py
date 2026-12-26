"""Malha de uma peça vestível e as operações sobre ela (cortar, simplificar, medir sombra)."""
import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree


class Peca:
    """V pontos, W pesos, T triângulos, UV por canto, `tinta` por triângulo (1: A, 0.5: B, 0: ninguém),
    `sup` superfície por triângulo, `olho` por triângulo, morfos {nome: deslocamento}."""

    def __init__(self, V, W, T, UV, tinta=1.0, sup=0, olho=0.0, morfos=None):
        n = len(T)
        self.V, self.W, self.T, self.UV = V, W, np.array(T).reshape(-1, 3), UV
        self.tinta = np.full(n, tinta, float) if np.isscalar(tinta) else tinta
        self.sup = np.full(n, sup, int) if np.isscalar(sup) else sup
        self.olho = np.full(n, olho, float) if np.isscalar(olho) else olho
        self.morfos = morfos or {}
        self.ao = np.ones(len(V))
        self.gordo = np.ones(len(V))   # quanto o porte engorda ali

    def corta(self, fica):
        """Só os triângulos marcados; joga fora os pontos soltos."""
        T = self.T[fica]
        u, inv = np.unique(T, return_inverse=True)
        p = Peca(self.V[u], self.W[u], inv.reshape(-1, 3), self.UV[fica], self.tinta[fica], self.sup[fica], self.olho[fica],
                 {k: d[u] for k, d in self.morfos.items()})
        p.ao, p.gordo = self.ao[u], self.gordo[u]
        return p

    def apara(self, campo, nivel):
        """Fica com `campo` >= nivel cortando os triângulos no meio: borda lisa, sem dente de serra."""
        V, W, G, AO = list(self.V), list(self.W), list(self.gordo), list(self.ao)
        mor = {k: list(d) for k, d in self.morfos.items()}
        T, UV, fonte, meio = [], [], [], {}

        def corte(a, b):
            k = (min(a, b), max(a, b))
            t = (nivel - campo[a]) / (campo[b] - campo[a])
            if k not in meio:
                meio[k] = len(V)
                for l, x in ((V, self.V), (W, self.W), (G, self.gordo), (AO, self.ao), *((mor[m], self.morfos[m]) for m in mor)):
                    l.append(x[a] * (1 - t) + x[b] * t)
            return meio[k], t
        for f, t in enumerate(self.T):
            pol = []
            for i in range(3):
                a, b = t[i], t[(i + 1) % 3]
                ua, ub = self.UV[f, i], self.UV[f, (i + 1) % 3]
                if campo[a] >= nivel:
                    pol.append((a, ua))
                if (campo[a] >= nivel) != (campo[b] >= nivel):
                    j, k = corte(a, b)
                    pol.append((j, ua * (1 - k) + ub * k))
            for i in range(1, len(pol) - 1):
                T.append([pol[0][0], pol[i][0], pol[i + 1][0]])
                UV.append([pol[0][1], pol[i][1], pol[i + 1][1]])
                fonte.append(f)
        fonte = np.array(fonte)
        p = Peca(np.array(V), np.array(W), np.array(T), np.array(UV), self.tinta[fonte], self.sup[fonte], self.olho[fonte],
                 {k: np.array(d) for k, d in mor.items()})
        p.ao, p.gordo = np.array(AO), np.array(G)
        return p.corta(np.ones(len(T), bool))

    def centro(self):
        return self.V[self.T].mean(1)

    def normais(self, V=None):
        V = self.V if V is None else V
        a, b, c = (V[self.T[:, i]] for i in range(3))
        f = np.cross(b - a, c - a)
        # Pontos no mesmo lugar (costura) dividem a normal.
        _, inv = np.unique(np.round(self.V, 5), axis=0, return_inverse=True)
        inv = inv.ravel()
        N = np.zeros((inv.max() + 1, 3))
        for i in range(3):
            np.add.at(N, inv[self.T[:, i]], f)
        N = N[inv]
        return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)

    def ilhas(self):
        """Rótulo de componente por triângulo, da maior para a menor."""
        pai = np.arange(len(self.V))

        def a(i):
            while pai[i] != i:
                pai[i] = pai[pai[i]]
                i = pai[i]
            return i
        for x, y, z in self.T:
            r = a(x)
            pai[a(y)] = r
            pai[a(z)] = r
        r = np.array([a(i) for i in self.T[:, 0]])
        u, c = np.unique(r, return_counts=True)
        ordem = {k: j for j, k in enumerate(u[np.argsort(-c)])}
        return np.array([ordem[k] for k in r])


def junta(*ps):
    morfos = {k for p in ps for k in p.morfos}
    b = np.cumsum([0] + [len(p.V) for p in ps])
    c = np.concatenate
    q = Peca(c([p.V for p in ps]), c([p.W for p in ps]), c([p.T + o for p, o in zip(ps, b)]), c([p.UV for p in ps]),
             c([p.tinta for p in ps]), c([p.sup for p in ps]), c([p.olho for p in ps]),
             {k: c([p.morfos.get(k, np.zeros_like(p.V)) for p in ps]) for k in sorted(morfos)})
    q.ao, q.gordo = c([p.ao for p in ps]), c([p.gordo for p in ps])
    return q


def triangula(F, FT, VT):
    """Leques: devolve triângulos e UV por canto."""
    T, U = [], []
    for f, t in zip(F, FT):
        for i in range(1, len(f) - 1):
            T.append((f[0], f[i], f[i + 1]))
            U.append((t[0], t[i], t[i + 1]))
    return np.array(T), VT[np.array(U)]


def _malha(p, solda=True):
    me = bpy.data.meshes.new("p")
    if solda:
        _, pri, inv = np.unique(np.round(p.V, 6), axis=0, return_index=True, return_inverse=True)
        V, T = p.V[pri], inv.ravel()[p.T]
    else:
        V, T = p.V, p.T
    ok = (T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])
    me.from_pydata(V.tolist(), [], T[ok].tolist())
    uv = me.uv_layers.new(name="uv")
    uv.data.foreach_set("uv", p.UV[ok].astype("f").ravel())
    ob = bpy.data.objects.new("p", me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def simplifica(p, alvo, na_uv=None):
    """Reduz para ~`alvo` triângulos. UV acompanha; pesos voltam pelo ponto mais próximo. Com morfos
    a busca é na UV: lábio de cima e de baixo se tocam, mas não na folha."""
    if len(p.T) <= alvo:
        return p
    ob = _malha(p)
    m = ob.modifiers.new("d", "DECIMATE")
    m.use_symmetry = False
    m.ratio = alvo / len(p.T)
    for _ in range(5):   # acerta a razão até chegar perto
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        me.calc_loop_triangles()
        n = len(me.loop_triangles)
        if abs(n - alvo) < alvo * 0.03 or n <= 0:
            break
        m.ratio = min(1.0, m.ratio * alvo / n)
    V = np.array([v.co[:] for v in me.vertices])
    T = np.array([t.vertices[:] for t in me.loop_triangles])
    L = np.array([t.loops[:] for t in me.loop_triangles])
    uv = np.zeros(len(me.loops) * 2, "f")
    me.uv_layers[0].data.foreach_get("uv", uv)
    UV = uv.reshape(-1, 2)[L]
    bpy.data.objects.remove(ob)
    # Procura na UV: triângulos originais deitados em z = 0.
    na_uv = bool(p.morfos) if na_uv is None else na_uv
    flat = np.concatenate([p.UV, np.zeros(p.UV.shape[:2] + (1,))], 2).reshape(-1, 3) if na_uv else p.V[p.T].reshape(-1, 3)
    arv = BVHTree.FromPolygons(flat.tolist(), np.arange(len(flat)).reshape(-1, 3).tolist())
    W, mor = np.zeros((len(V), p.W.shape[1])), {k: np.zeros_like(V) for k in p.morfos}
    ao, gordo, fonte = np.ones(len(V)), np.ones(len(V)), np.zeros(len(T), int)
    peso = np.zeros(len(V))
    for t in range(len(T)):
        for c in range(3):
            i = T[t, c]
            if na_uv:
                co, _, f, _ = arv.find_nearest(Vector((*UV[t, c], 0)))
                b = _bar(np.array(co)[:2], p.UV[f])
            else:
                co, _, f, _ = arv.find_nearest(Vector(V[i]))
                b = 1 / (np.linalg.norm(p.V[p.T[f]] - np.array(co), axis=1) + 1e-5)
                b /= b.sum()
            vs = p.T[f]
            if c == 0:
                fonte[t] = f
            W[i] += b @ p.W[vs]
            for k, d in p.morfos.items():
                mor[k][i] += b @ d[vs]
            peso[i] += 1
    peso = np.maximum(peso, 1)[:, None]
    q = Peca(V, W / np.maximum(W.sum(1, keepdims=True), 1e-9), T, UV, p.tinta[fonte], p.sup[fonte], p.olho[fonte],
             {k: d / peso for k, d in mor.items()})
    q.ao, q.gordo = ao, gordo
    return q


def _bar(x, t):
    a, b, c = t
    d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
    if abs(d) < 1e-14:
        return np.array([1.0, 0, 0])
    u = ((x[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (x[1] - a[1])) / d
    v = ((b[0] - a[0]) * (x[1] - a[1]) - (x[0] - a[0]) * (b[1] - a[1])) / d
    r = np.clip([1 - u - v, u, v], 0, 1)
    return r / r.sum()


def arvore(*ps):
    b, V, T = 0, [], []
    for p in ps:
        V += p.V.tolist()
        T += (p.T + b).tolist()
        b += len(p.V)
    return BVHTree.FromPolygons(V, T)


def _hemisferio(n):
    i = np.arange(n) + 0.5
    r, a = np.sqrt(i / n), np.pi * (1 + 5 ** 0.5) * i
    return np.stack([r * np.cos(a), r * np.sin(a), np.sqrt(1 - i / n)], 1)


def sombra_contato(p, arv, forca, alcance=0.16, raios=40):
    """Oclusão por ponto: 1 = aberto. Multiplica a que já existe."""
    H = _hemisferio(raios)
    N = p.normais()
    for i, (v, n) in enumerate(zip(p.V, N)):
        if n @ n < 0.5:   # ponto de triângulo sem área
            continue
        t = np.cross(n, [0, 1, 0] if abs(n[1]) < 0.9 else [1, 0, 0])
        t /= np.linalg.norm(t)
        D = H[:, :1] * t + H[:, 1:2] * np.cross(n, t) + H[:, 2:] * n
        o = Vector(v + n * 0.004)
        s = 0.0
        for d in D:
            dist = arv.ray_cast(o, Vector(d), alcance)[3]
            if dist is not None:
                s += 1 - dist / alcance
        p.ao[i] *= 1 - forca * min(1.0, 1.35 * s / raios)


def casca_sombra(p, alvo, encolhe=0.015):
    """Malha leve que só projeta sombra, um pouco para dentro da peça."""
    ob = _malha(p)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    n = len(bm.faces)
    bm.free()
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, alvo / n)
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    me.calc_loop_triangles()
    V = np.array([v.co[:] for v in me.vertices])
    T = np.array([t.vertices[:] for t in me.loop_triangles])
    bpy.data.objects.remove(ob)
    arv = arvore(p)
    W = np.zeros((len(V), p.W.shape[1]))
    for i, v in enumerate(V):
        co, _, f, _ = arv.find_nearest(Vector(v))
        d = np.linalg.norm(p.V[p.T[f]] - np.array(co), axis=1) + 1e-5
        W[i] = (p.W[p.T[f]] / d[:, None]).sum(0) / (1 / d).sum()
    q = Peca(V, W, T, np.zeros((len(T), 3, 2)))
    N = q.normais()
    casca = arvore(q)
    fundo = np.array([casca.ray_cast(Vector(v - m * 1e-4), Vector(-m), 0.2)[3] or 0.2 for v, m in zip(V, N)])
    q.V = V - N * np.minimum(encolhe, 0.25 * fundo)[:, None]
    return q


def aneis_sombra(p, folga=0.80, aneis=11, lados=12):
    """Sombra da cabeça: pilha de elipses por dentro da pele. Uma malha reduzida furaria boca e olhos."""
    y0, y1 = p.V[:, 1].min(), p.V[:, 1].max()
    V = []
    for y in np.linspace(y0 + 0.01, y1 - 0.02, aneis):
        f = p.V[np.abs(p.V[:, 1] - y) < 0.012]
        a, b = f.min(0), f.max(0)
        t = np.arange(lados) * 2 * np.pi / lados
        r = np.minimum((b - a) / 2 * folga, 0.075)
        c = (a + b) / 2 - [0, 0, 0.006]
        V.append(np.column_stack([c[0] + r[0] * np.sin(t), np.full(lados, y), c[2] + r[2] * np.cos(t)]))
    T = []
    for i in range(aneis - 1):
        for j in range(lados):
            a, b = i * lados + j, i * lados + (j + 1) % lados
            T += [(a, b, b + lados), (a, b + lados, a + lados)]
    for j in range(1, lados - 1):
        k = (aneis - 1) * lados
        T += [(0, j + 1, j), (k, k + j, k + j + 1)]
    V, T = np.concatenate(V), np.array(T)
    W = np.array([p.W[np.argmin(((p.V - v) ** 2).sum(1))] for v in V])
    return Peca(V, W, T, np.zeros((len(T), 3, 2)))


def por_fora(p, arv, folga, alcance=0.03, onde=None):
    """Empurra para fora os pontos que ficaram dentro (ou rente demais) de outra peça."""
    for i, v in enumerate(p.V):
        if onde is not None and not onde[i]:
            continue
        co, n, _, d = arv.find_nearest(Vector(v), alcance)
        if co is None:
            continue
        s = (Vector(v) - co).dot(n)
        if s < folga:
            p.V[i] = np.array(co + n * folga)
