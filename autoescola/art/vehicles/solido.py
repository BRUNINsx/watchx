"""Sólidos: malha fechada guardada em numpy, com normal exata por canto, e as operações
de juntar, furar e recortar (booleanas exatas do Blender). Tudo o que existe nos veículos
nasce de um destes: `forma` (campo), `barra` (polígono esticado), `torno`, `cano`, `placa`."""
import bmesh  # noqa: F401
import bpy
import numpy as np

from campo import A, area, giro

TAMPA = "_tampa"                 # material das faces que só existem para fechar o sólido


AVISOS = []                      # booleanas que nenhum método resolveu direito


class Solido:
    """v: vértices; f: lista de faces (índices); m: material por face; n, t: normal e UV por canto."""

    solto = False                # partes que podem se cruzar

    def __init__(self, v, lv, ini, m, n, t=None):
        self.v, self.lv, self.ini, self.m, self.n = A(v, float).reshape(-1, 3), A(lv, int), A(ini, int), list(m), A(n, float).reshape(-1, 3)
        self.t = np.zeros((len(self.lv), 2)) if t is None else A(t, float).reshape(-1, 2)

    def copia(self):
        return Solido(self.v.copy(), self.lv.copy(), self.ini.copy(), self.m, self.n.copy(), self.t.copy())

    def conta(self):
        return np.diff(np.append(self.ini, len(self.lv)))

    def tris(self):
        return int(np.sum(self.conta() - 2))

    def pinta(self, mat):
        self.m = [mat] * len(self.m)
        return self

    def move(self, pos=(0, 0, 0), M=None, s=1.0):
        s = A(s, float) * np.ones(3)
        v, n = self.v * s, self.n / s
        if M is not None:
            v, n = v @ M.T, n @ M.T
        o = Solido(v + A(pos, float), self.lv, self.ini, self.m, n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None], self.t.copy())
        return o.vira() if np.prod(s) < 0 else o

    def espelha(self):
        """Cópia do outro lado do carro (x trocado)."""
        return self.move(s=(-1, 1, 1))

    def vira(self):
        c = self.conta()
        idx = np.concatenate([np.arange(i, i + k)[::-1] for i, k in zip(self.ini, c)]) if len(c) else np.zeros(0, int)
        return Solido(self.v, self.lv[idx], self.ini, self.m, self.n[idx], self.t[idx])

    def avesso(self):
        """Superfície vista por dentro."""
        o = self.vira()
        o.n = -o.n
        return o

    # --- booleanas ---------------------------------------------------------------
    def _bpy(self, nome):
        me = bpy.data.meshes.new(nome)
        c = self.conta()
        me.vertices.add(len(self.v))
        me.vertices.foreach_set("co", self.v.ravel())
        me.loops.add(len(self.lv))
        me.loops.foreach_set("vertex_index", self.lv)
        me.polygons.add(len(c))
        me.polygons.foreach_set("loop_start", self.ini)
        nomes = sorted(set(self.m))
        for k in nomes:
            me.materials.append(bpy.data.materials.get(k) or bpy.data.materials.new(k))
        me.polygons.foreach_set("material_index", [nomes.index(k) for k in self.m])
        me.attributes.new("nrm", "FLOAT_VECTOR", "CORNER").data.foreach_set("vector", self.n.ravel())
        me.attributes.new("uvr", "FLOAT2", "CORNER").data.foreach_set("vector", self.t.ravel())
        me.update(calc_edges=True)
        return me

    def _opera(self, outro, modo):
        """Booleana conferida pelo volume: se um método falhar, tenta o próximo."""
        if not len(outro.lv) or not len(self.lv):
            return self if modo != "INTERSECT" else self.filtra([False] * len(self.m))
        va, vb = self.volume(), outro.volume()
        aberto = self.solto or outro.solto
        faixa = {"DIFFERENCE": (va - vb, va), "INTERSECT": (0, min(va, vb)), "UNION": (max(va, vb), va + vb)}[modo]
        tol = 2e-6 + 2e-4 * min(va, vb)
        melhor, erro = None, 1e9
        for metodo, solto, treme in (("MANIFOLD", False, 0), ("EXACT", False, 0), ("EXACT", True, 0), ("MANIFOLD", False, 1.3e-4), ("EXACT", True, 1.7e-4), ("MANIFOLD", False, -2.9e-4)):
            o = outro.move((treme, treme * 0.7, treme * 1.3)) if treme else outro
            r = self._tenta(o, modo, metodo, solto)
            if r is None or (metodo == "MANIFOLD" and aberto and not len(r.lv)):
                continue
            v = r.volume()
            e = max(faixa[0] - v, v - faixa[1], 0.0)
            if e < erro:
                melhor, erro = r, e
            if e <= tol:
                return r
        AVISOS.append(f"{modo} com erro de volume {erro:.5f}")
        return melhor

    def _tenta(self, outro, modo, metodo, solto):
        a, b = (bpy.data.objects.new(k, s._bpy(k)) for k, s in (("a", self), ("b", outro)))
        for o in (a, b):
            bpy.context.scene.collection.objects.link(o)
        mod = a.modifiers.new("b", "BOOLEAN")
        mod.object, mod.operation, mod.solver = b, modo, metodo
        mod.material_mode = "TRANSFER"
        if metodo == "EXACT":
            mod.use_self, mod.use_hole_tolerant = solto or outro.solto or self.solto, solto
        r = bpy.data.meshes.new_from_object(a.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        v, lv = np.zeros(len(r.vertices) * 3), np.zeros(len(r.loops), int)
        r.vertices.foreach_get("co", v)
        r.loops.foreach_get("vertex_index", lv)
        ini, mi = np.zeros(len(r.polygons), int), np.zeros(len(r.polygons), int)
        r.polygons.foreach_get("loop_start", ini)
        r.polygons.foreach_get("material_index", mi)
        n, t = np.zeros(len(r.loops) * 3), np.zeros(len(r.loops) * 2)
        s = None
        if "nrm" in r.attributes or not len(lv):
            if len(lv):
                r.attributes["nrm"].data.foreach_get("vector", n)
                r.attributes["uvr"].data.foreach_get("vector", t)
            nomes = [x.name if x else "void" for x in r.materials] or ["void"]
            s = Solido(v, lv, ini, [nomes[min(i, len(nomes) - 1)] for i in mi], n, t)
            s._acerta()
        for o in (a, b):
            me = o.data
            bpy.data.objects.remove(o)
            bpy.data.meshes.remove(me)
        bpy.data.meshes.remove(r)
        return s

    def _faces_n(self):
        """Normal geométrica de cada face (método de Newell)."""
        c = self.conta()
        dono = np.repeat(np.arange(len(c)), c)
        prox = np.arange(len(self.lv)) + 1
        prox[self.ini + c - 1] = self.ini
        p, q = self.v[self.lv], self.v[self.lv[prox]]
        cr = np.cross(p, q)
        g = np.stack([np.bincount(dono, cr[:, k], len(c)) for k in range(3)], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1), 1e-12)[:, None], dono

    def _acerta(self):
        """Depois do corte, a parede do furo aponta para o lado contrário do cortador."""
        if not len(self.lv):
            return
        g, dono = self._faces_n()
        d = np.sum(self.n * g[dono], 1)
        self.n = np.where((d < -0.05)[:, None], -self.n, self.n)
        k = np.linalg.norm(self.n, axis=1)
        self.n = np.where((k < 0.3)[:, None], g[dono], self.n / np.maximum(k, 1e-9)[:, None])

    def volume(self):
        if not len(self.lv):
            return 0.0
        g, dono = self._faces_n()
        p = self.v[self.lv[self.ini]]
        c = self.conta()
        prox = np.arange(len(self.lv)) + 1
        prox[self.ini + c - 1] = self.ini
        cr = np.cross(self.v[self.lv], self.v[self.lv[prox]])
        a = np.stack([np.bincount(dono, cr[:, k], len(c)) for k in range(3)], 1)
        return float(np.sum(a * p) / 6)

    def direito(self):
        """Garante as faces de um sólido fechado viradas para fora."""
        if self.volume() < 0:
            s = self.vira()
            s.n = -s.n
            return s
        return self

    def menos(self, *outros):
        s = self
        for o in outros:
            s = s._opera(o, "DIFFERENCE")
        return s

    def comum(self, o):
        return self._opera(o, "INTERSECT")

    def mais(self, *outros):
        s = self
        for o in outros:
            s = s._opera(o, "UNION")
        return s

    def separa(self, corte):
        """(parte dentro do corte, resto). As paredes do corte viram TAMPA nas duas."""
        c = corte.copia().pinta(TAMPA)
        return self.comum(c), self.menos(c)

    def enxuga(self, graus=1.0, solda=2e-5):
        """Junta triângulos vizinhos quase no mesmo plano (sobras das booleanas)."""
        if not len(self.lv):
            return self
        me = self._bpy("enxuga")
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=solda)
        bmesh.ops.dissolve_degenerate(bm, dist=solda, edges=bm.edges)
        bmesh.ops.dissolve_limit(bm, angle_limit=np.radians(graus), use_dissolve_boundaries=False, verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
        bm.to_mesh(me)
        bm.free()
        v, lv = np.zeros(len(me.vertices) * 3), np.zeros(len(me.loops), int)
        me.vertices.foreach_get("co", v)
        me.loops.foreach_get("vertex_index", lv)
        ini, mi = np.zeros(len(me.polygons), int), np.zeros(len(me.polygons), int)
        me.polygons.foreach_get("loop_start", ini)
        me.polygons.foreach_get("material_index", mi)
        n, t = np.zeros(len(lv) * 3), np.zeros(len(lv) * 2)
        me.attributes["nrm"].data.foreach_get("vector", n)
        me.attributes["uvr"].data.foreach_get("vector", t)
        s = Solido(v, lv, ini, [me.materials[i].name for i in mi], n, t)
        bpy.data.meshes.remove(me)
        return s

    # --- faces -------------------------------------------------------------------
    def filtra(self, manter):
        c = self.conta()
        k = np.asarray(manter, bool)
        laco = np.repeat(k, c)
        c2 = c[k]
        s = Solido(self.v, self.lv[laco], np.concatenate([[0], np.cumsum(c2)[:-1]]) if len(c2) else [], [x for x, y in zip(self.m, k) if y], self.n[laco], self.t[laco])
        return s

    def apara(self, y0, y1):
        """Só a fatia entre duas alturas, face a face: não depende de a malha ser fechada."""
        dados, ini, m = [], [], []
        for i, (a, c) in enumerate(zip(self.ini, self.conta())):
            k = self.lv[a:a + c]
            p = np.hstack([self.v[k], self.n[a:a + c], self.t[a:a + c]])
            for corte, sinal in ((y0, 1), (y1, -1)):
                d, novo = (p[:, 1] - corte) * sinal, []
                for j in range(len(p)):
                    b = (j + 1) % len(p)
                    if d[j] >= 0:
                        novo.append(p[j])
                    if (d[j] >= 0) != (d[b] >= 0):
                        novo.append(p[j] + (p[b] - p[j]) * d[j] / (d[j] - d[b]))
                p = A(novo).reshape(-1, 8)
                if len(p):                                                      # pontos colados travam a limpeza do Blender
                    p = p[np.linalg.norm(p[:, :3] - np.roll(p[:, :3], 1, 0), axis=1) > 1e-4]
                if len(p) < 3:
                    break
            if len(p) >= 3:
                ini.append(sum(map(len, dados)))
                dados.append(p)
                m.append(self.m[i])
        if not dados:
            return self.filtra([False] * len(self.m))
        q = np.vstack(dados)
        v, lv = np.unique(np.round(q[:, :3], 6), axis=0, return_inverse=True)
        return Solido(v, lv.ravel(), ini, m, q[:, 3:6], q[:, 6:])

    def sem(self, *mats):
        return self.filtra([x not in mats for x in self.m])

    def so(self, *mats):
        return self.filtra([x in mats for x in self.m])

    def troca(self, **de_para):
        self.m = [de_para.get(x, x) for x in self.m]
        return self

    def centros(self):
        g, dono = self._faces_n()
        k = np.maximum(self.conta(), 1)
        return np.stack([np.bincount(dono, self.v[self.lv][:, e], len(k)) / k for e in range(3)], 1), g

    def pinta_onde(self, regra, mat, de=None):
        """regra(centros, normais) -> máscara de faces que mudam de acabamento."""
        c, g = self.centros()
        k = regra(c, g)
        self.m = [mat if a and (de is None or x == de) else x for x, a in zip(self.m, k)]
        return self

    def texto(self, regiao, u, v, ref=None):
        """Desenho do atlas projetado: u, v = (vetor, valor no 0, valor no 1)."""
        p = self.v[self.lv]
        self.t = np.stack([(p @ A(e, float) - a) / (b - a) for e, a, b in (u, v)], 1)
        return self.pinta("#" + regiao)

    def afasta(self, d):
        """Desloca a superfície ao longo da normal média de cada vértice."""
        acc = np.zeros_like(self.v)
        np.add.at(acc, self.lv, self.n)
        self.v = self.v + acc / np.maximum(np.linalg.norm(acc, axis=1), 1e-9)[:, None] * d
        return self


def junta(lista):
    lista = [s for s in lista if s is not None and len(s.lv)]
    if not lista:
        return Solido(np.zeros((0, 3)), [], [], [], np.zeros((0, 3)))
    dv = np.cumsum([0] + [len(s.v) for s in lista])
    dl = np.cumsum([0] + [len(s.lv) for s in lista])
    o = Solido(np.concatenate([s.v for s in lista]), np.concatenate([s.lv + a for s, a in zip(lista, dv)]), np.concatenate([s.ini + a for s, a in zip(lista, dl)]),
               sum([s.m for s in lista], []), np.concatenate([s.n for s in lista]), np.concatenate([s.t for s in lista]))
    o.solto = True
    return o


# --- geradores ------------------------------------------------------------------------

def quads(v, q, mat, nv=None, t=None):
    """Malha de quadriláteros com normal por vértice (nv) ou por face."""
    v, q = A(v, float), A(q, int)
    if nv is None:
        g = np.cross(v[q[:, 2]] - v[q[:, 0]], v[q[:, 3]] - v[q[:, 1]])
        n = np.repeat(g / np.maximum(np.linalg.norm(g, axis=1), 1e-12)[:, None], 4, 0)
    else:
        n = nv[q.ravel()]
    return Solido(v, q.ravel(), np.arange(len(q)) * 4, [mat] * len(q), n, None if t is None else A(t).reshape(-1, 2))


def linhas(n, aperta=0.0):
    """n+1 posições em [-1, 1]; `aperta` > 0 junta as linhas nas pontas."""
    t = np.linspace(-1, 1, n + 1)
    return (1 - aperta) * t + aperta * np.sin(t * np.pi / 2)


def forma(f, nucleo, grade, mat, alcance=None, aperta=0.35, inclina=5.0, eps=0.004):
    """Projeta uma caixa em grade sobre f = 0. nucleo = (x0, x1, y0, y1, z0, z1) dentro da
    forma; grade = divisões (x, y, z), ou listas de posições em [-1, 1]."""
    lo, hi = A(nucleo[::2], float), A(nucleo[1::2], float)
    g = [linhas(k, aperta) if np.isscalar(k) else A(k, float) for k in grade]
    pts, dirs, faces, ids = [], [], [], {}
    tilt = lambda t: np.sign(t) * np.abs(t) ** inclina

    def vert(i, j, k):
        if (i, j, k) not in ids:
            ids[(i, j, k)] = len(pts)
            t = A([g[0][i], g[1][j], g[2][k]])
            pts.append(lo + (hi - lo) * (t + 1) / 2)
            dirs.append(tilt(t))
        return ids[(i, j, k)]
    N = [len(x) - 1 for x in g]
    for eixo in range(3):
        a, b = (eixo + 1) % 3, (eixo + 2) % 3
        for lado in (0, N[eixo]):
            for i in range(N[a]):
                for j in range(N[b]):
                    c = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        k = [0, 0, 0]
                        k[eixo], k[a], k[b] = lado, i + di, j + dj
                        c.append(vert(*k))
                    faces.append(c if lado else c[::-1])
    o, d = A(pts), A(dirs)
    d /= np.linalg.norm(d, axis=1)[:, None]
    far = alcance or 1.2
    ts = np.linspace(0, 1, 49) ** 1.4 * far
    t0, t1, achou = np.zeros(len(o)), np.full(len(o), far), np.zeros(len(o), bool)
    ant = np.zeros(len(o))
    for t in ts:
        fora = f(o + d * t) > 0
        novo = fora & ~achou
        t0[novo], t1[novo] = ant[novo], t
        achou |= fora
        ant[:] = t
    for _ in range(16):
        tm = (t0 + t1) / 2
        fora = f(o + d * tm[:, None]) > 0
        t1, t0 = np.where(fora, tm, t1), np.where(fora, t0, tm)
    v = o + d * ((t0 + t1) / 2)[:, None]
    n = np.stack([f(v + e) - f(v - e) for e in np.eye(3) * eps], 1)
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    return quads(v, faces, mat, n)


def barra(poly, eixo, a, b, mat="void", suave=40.0, tampa=None):
    """Polígono esticado de a até b. eixo x: poly em (z, y); y: (x, z); z: (x, y)."""
    q = A(poly, float)
    keep = np.linalg.norm(q - np.roll(q, 1, 0), axis=1) > 1e-6
    q = q[keep]
    if (area(q) > 0) != (eixo != "x" and eixo != "y"):
        q = q[::-1]
    k = len(q)
    monta = {"x": lambda p, h: [h, p[1], p[0]], "y": lambda p, h: [p[0], h, p[1]], "z": lambda p, h: [p[0], p[1], h]}[eixo]
    a, b = min(a, b), max(a, b)
    v = A([monta(p, a) for p in q] + [monta(p, b) for p in q])
    e = np.roll(q, -1, 0) - q
    s = 1.0 if area(q) > 0 else -1.0
    en = np.stack([e[:, 1], -e[:, 0]], 1) * s
    en /= np.linalg.norm(en, axis=1)[:, None]
    ante = np.roll(en, 1, 0)
    liso = np.sum(en * ante, 1) > np.cos(np.radians(suave))
    med = en + ante
    med /= np.maximum(np.linalg.norm(med, axis=1), 1e-9)[:, None]
    lv, ini, n = [], [], []
    for i in range(k):
        j = (i + 1) % k
        ini.append(len(lv))
        lv += [i, j, j + k, i + k]
        ni, nj = med[i] if liso[i] else en[i], med[j] if liso[j] else en[i]
        n += [monta(ni, 0), monta(nj, 0), monta(nj, 0), monta(ni, 0)]
    ini.append(len(lv))
    lv += list(range(k))[::-1]
    n += [monta((0, 0), -1)] * k
    ini.append(len(lv))
    lv += list(range(k, 2 * k))
    n += [monta((0, 0), 1)] * k
    return Solido(v, lv, ini, [mat] * k + [tampa or mat] * 2, n)


def torno(perfil, seg, mat, eixo="x", volta=1.0, suave=35.0, fase=0.0):
    """Perfil [(raio, posição no eixo[, material])] girado. Fechado se começa e termina no raio 0
    ou se o primeiro ponto repete no fim."""
    p = [tuple(x) for x in perfil]
    r, h = A([x[0] for x in p]), A([x[1] for x in p])
    k = len(p)
    ang = fase + np.arange(seg) / seg * 2 * np.pi
    d = np.stack([np.diff(h), -np.diff(r)], 1)
    d /= np.maximum(np.linalg.norm(d, axis=1), 1e-9)[:, None]
    lim = np.cos(np.radians(suave))
    anel = abs(r[0] - r[-1]) < 1e-9 and abs(h[0] - h[-1]) < 1e-9 and r[0] > 1e-9
    if eixo == "x":
        P = lambda r_, h_, a: np.stack([h_ + 0 * a, r_ * np.cos(a), r_ * np.sin(a)], -1)
    elif eixo == "y":
        P = lambda r_, h_, a: np.stack([r_ * np.sin(a), h_ + 0 * a, r_ * np.cos(a)], -1)
    else:
        P = lambda r_, h_, a: np.stack([r_ * np.cos(a), r_ * np.sin(a), h_ + 0 * a], -1)
    v, base = [], []
    for i in range(k):
        if anel and i == k - 1:
            base.append(base[0])
            continue
        base.append(len(v))
        v += list(P(r[i], h[i], ang)) if r[i] > 1e-9 else [P(0.0, h[i], A(0.0))]
    lv, ini, m, n = [], [], [], []
    for i in range(k - 1):
        def nor(j, outro):
            if 0 <= outro < k - 1 and d[i] @ d[outro] > lim:
                s = d[i] + d[outro]
                return s / np.linalg.norm(s)
            return d[i]
        ap = (k - 2 if anel and i == 0 else i - 1)
        dp = (0 if anel and i == k - 2 else i + 1)
        n0, n1 = nor(i, ap), nor(i + 1, dp)
        if max(r[i], r[i + 1]) < 1e-9:
            continue
        for s in range(seg):
            s2 = (s + 1) % seg
            a, b = ang[s], ang[s2]
            q = []
            if r[i] > 1e-9:
                q += [(base[i] + s, n0, a), (base[i] + s2, n0, b)]
            else:
                q += [(base[i], n0, (a + b) / 2)]
            if r[i + 1] > 1e-9:
                q += [(base[i + 1] + s2, n1, b), (base[i + 1] + s, n1, a)]
            else:
                q += [(base[i + 1], n1, (a + b) / 2)]
            ini.append(len(lv))
            lv += [x[0] for x in q]
            n += [P(x[1][0], x[1][1], A(x[2])) for x in q]
            m.append(p[i][2] if len(p[i]) > 2 else mat)
    s = Solido(v, lv, ini, m, n)
    g, dono = s._faces_n()
    if np.sum(s.n * g[dono]) < 0:
        s.n = -s.n
    return s.direito()


def cano(pts, r, seg, mat, fechado=False, tampas=True, chato=1.0, cima=(0, 1, 0)):
    """Tubo ao longo dos pontos; r pode variar por ponto. `chato` achata a seção."""
    p = A(pts, float)
    k = len(p)
    r = np.broadcast_to(A(r, float), (k,))
    t = np.roll(p, -1, 0) - np.roll(p, 1, 0) if fechado else np.gradient(p, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]
    u = np.cross(cima, t[0])
    if np.linalg.norm(u) < 1e-3:
        u = np.cross((1, 0, 0.01), t[0])
    U = []
    for i in range(k):
        u = u - t[i] * (u @ t[i])
        u = u / np.linalg.norm(u)
        U.append(u)
    U = A(U)
    W = np.cross(t, U)
    a = np.arange(seg) / seg * 2 * np.pi
    d = U[:, None] * np.cos(a)[None, :, None] + W[:, None] * np.sin(a)[None, :, None] * chato
    nn = U[:, None] * np.cos(a)[None, :, None] * chato + W[:, None] * np.sin(a)[None, :, None]
    v = (p[:, None] + d * r[:, None, None]).reshape(-1, 3)
    nn = nn.reshape(-1, 3)
    nn /= np.linalg.norm(nn, axis=1)[:, None]
    q = []
    for i in range(k if fechado else k - 1):
        i2 = (i + 1) % k
        for s in range(seg):
            s2 = (s + 1) % seg
            q.append([i * seg + s, i * seg + s2, i2 * seg + s2, i2 * seg + s])
    o = quads(v, q, mat, nn)
    if not fechado and tampas:
        o.lv = np.concatenate([o.lv, np.arange(seg)[::-1], np.arange(seg) + (k - 1) * seg])
        o.ini = np.concatenate([o.ini, [len(q) * 4, len(q) * 4 + seg]])
        o.m += [mat] * 2
        o.n = np.concatenate([o.n, np.repeat(-t[:1], seg, 0), np.repeat(t[-1:], seg, 0)])
        o.t = np.zeros((len(o.lv), 2))
    return o


def curva3(pts, n=8, fechado=False):
    """Curva que passa pelos pontos, para `cano`."""
    p = A(pts, float)
    k = len(p)
    pega = (lambda i: p[i % k]) if fechado else (lambda i: p[i] if 0 <= i < k else (2 * p[0] - p[1] if i < 0 else 2 * p[-1] - p[-2]))
    out = []
    for i in range(k if fechado else k - 1):
        a, b, c, d = pega(i - 1), pega(i), pega(i + 1), pega(i + 2)
        for t in np.arange(n) / n:
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not fechado:
        out.append(p[-1])
    return A(out)


def bloco(c, tam, r, mat, n=2, M=None):
    """Caixa de cantos redondos; n = divisões do arredondado. tam = lados inteiros."""
    m = A(tam, float) / 2
    r = min(r, m.min() * 0.98)
    if r <= 0.0005:
        s = barra([(-m[0], -m[1]), (m[0], -m[1]), (m[0], m[1]), (-m[0], m[1])], "z", -m[2], m[2], mat, 1)
        return s.move(c, M)
    n = max(n, 1)
    q = m - r
    ids, v, nn, faces = {}, [], [], []
    N = 2 * (n + 1)

    def vert(k):
        if k not in ids:
            d, p = np.zeros(3), np.zeros(3)
            for e in range(3):
                i = k[e]
                lado = -1 if i <= n else 1
                j = i if i <= n else i - (n + 1)
                # -1..0 no lado negativo, 0..1 no positivo
                w = (j / n - 1) if lado < 0 else j / n
                d[e] = np.tan(w * np.pi / 4)
                p[e] = lado * q[e]
            d /= np.linalg.norm(d)
            ids[k] = len(v)
            v.append(p + d * r)
            nn.append(d)
        return ids[k]
    for e in range(3):
        a, b = (e + 1) % 3, (e + 2) % 3
        for lado in (0, N - 1):
            for i in range(N - 1):
                for j in range(N - 1):
                    f = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        k = [0, 0, 0]
                        k[e], k[a], k[b] = lado, i + di, j + dj
                        f.append(vert(tuple(k)))
                    faces.append(f if lado else f[::-1])
    return quads(v, faces, mat, A(nn)).move(c, M)


def placa(regiao, c, larg, alt, M=None, disco=0, inclui=1.0):
    """Face com desenho do atlas, virada para +Z (o motorista). disco > 0: recorte redondo."""
    if disco:
        a = np.arange(disco) / disco * 2 * np.pi
        p = np.stack([np.cos(a), np.sin(a)], 1)
    else:
        p = A([[-1, -1], [1, -1], [1, 1], [-1, 1]], float)
    v = np.concatenate([p * A([larg / 2, alt / 2]), np.zeros((len(p), 1))], 1)
    mat = "#" + regiao if regiao[0] != "=" else regiao[1:]
    s = Solido(v, np.arange(len(p)), [0], [mat], np.tile([0, 0, 1.0], (len(p), 1)), 0.5 + p * 0.5 * inclui)
    return s.move(c, M)
