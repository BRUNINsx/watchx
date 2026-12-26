"""Ferramentas para modelar carros por script (bpy só como biblioteca).

Tudo é escrito no espaço do jogo: x = direita, y = cima, z = trás, origem no chão
entre os eixos. A lataria nasce de uma gaiola de controle suavizada por
Catmull-Clark; portas, capô e vãos são cortes projetados nessa superfície, e as
normais voltam da superfície lisa, então o corte nunca aparece no sombreado.
"""
import math

import bpy  # isort: skip  (vem antes: é ele que registra bmesh e mathutils)
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt

# classe -> (cor linear, aspereza, metal, máscara de tinta, luz)
# máscara: 1 carroceria, 0.66 segunda cor, 0.33 roda. luz: "head", "tail", "stop", "rev";
# "tread" e "cloth" usam o mesmo canal para o desenho da banda e a costura no shader.
MATS = {
    "paint": ((1, 1, 1), 0.17, 0.0, 1.0, None),
    "accent": ((1, 1, 1), 0.22, 0.0, 0.66, None),
    "rim": ((1, 1, 1), 0.32, 0.65, 0.33, None),
    "rim_dark": ((0.05, 0.05, 0.055), 0.5, 0.4, 0, None),
    "chrome": ((0.72, 0.73, 0.75), 0.16, 1.0, 0, None),
    "steel": ((0.35, 0.35, 0.37), 0.45, 0.8, 0, None),
    "plastic": ((0.022, 0.023, 0.026), 0.62, 0.0, 0, None),
    "gloss": ((0.008, 0.008, 0.01), 0.16, 0.0, 0, None),
    "rubber": ((0.012, 0.012, 0.013), 0.88, 0.0, 0, None),
    "tread": ((0.024, 0.024, 0.025), 0.95, 0.0, 0, "tread"),
    "under": ((0.03, 0.03, 0.032), 0.9, 0.0, 0, None),
    "interior": ((0.045, 0.042, 0.042), 0.85, 0.0, 0, None),
    "interior2": ((0.16, 0.14, 0.12), 0.85, 0.0, 0, None),
    "seat": ((0.25, 0.06, 0.03), 0.8, 0.0, 0, "cloth"),
    "head": ((0.95, 0.92, 0.82), 0.08, 0.0, 0, "head"),
    "lampcup": ((0.5, 0.51, 0.53), 0.2, 0.9, 0, None),
    "tail": ((0.55, 0.012, 0.012), 0.12, 0.0, 0, "tail"),
    "stop": ((0.6, 0.01, 0.01), 0.12, 0.0, 0, "stop"),
    "rev": ((0.75, 0.75, 0.72), 0.12, 0.0, 0, "rev"),
    "amber": ((0.85, 0.25, 0.01), 0.14, 0.0, 0, None),
    "yellow": ((0.95, 0.52, 0.015), 0.4, 0.0, 0, None),
    "black": ((0.012, 0.012, 0.014), 0.4, 0.0, 0, None),
    "white": ((0.82, 0.82, 0.78), 0.45, 0.0, 0, None),
    "red": ((0.62, 0.03, 0.02), 0.4, 0.0, 0, None),
    "engine": ((0.12, 0.12, 0.13), 0.5, 0.5, 0, None),
    "wood": ((0.28, 0.15, 0.07), 0.7, 0.0, 0, None),
    "box": ((0.78, 0.78, 0.75), 0.5, 0.0, 0, None),
    "chassis": ((0.085, 0.085, 0.09), 0.7, 0.2, 0, None),
    "rust": ((0.2, 0.135, 0.095), 0.62, 0.55, 0, None),
    "disc": ((0.42, 0.42, 0.44), 0.3, 0.9, 0, None),
    "letter": ((0.2, 0.2, 0.2), 0.8, 0.0, 0, None),
    "belt": ((0.07, 0.07, 0.075), 0.8, 0.0, 0, None),
    "screen": ((0.03, 0.22, 0.2), 0.2, 0.0, 0, None),
    "glass": ((0.05, 0.08, 0.1), 0.05, 0.0, 0, None),
}


def lerp(a, b, t):
    return a + (b - a) * t


def curve(pts, x):
    """Interpolação suave (Catmull-Rom monotônica simples) de [(x, y)...]."""
    if x <= pts[0][0]:
        return pts[0][1]
    if x >= pts[-1][0]:
        return pts[-1][1]
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        if x <= x1:
            t = (x - x0) / (x1 - x0)
            m0 = (y1 - pts[i - 1][1]) / (x1 - pts[i - 1][0]) if i > 0 else (y1 - y0) / (x1 - x0)
            m1 = (pts[i + 2][1] - y0) / (pts[i + 2][0] - x0) if i + 2 < len(pts) else (y1 - y0) / (x1 - x0)
            h = x1 - x0
            t2, t3 = t * t, t * t * t
            return ((2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * h * m0
                    + (-2 * t3 + 3 * t2) * y1 + (t3 - t2) * h * m1)
    return pts[-1][1]


# --- Quadros de projeção ------------------------------------------------------

class Frame:
    """Plano (u, v) visto de fora, olhando contra `d`."""

    def __init__(self, origin, d, up=(0, 1, 0)):
        self.o = Vector(origin)
        self.d = Vector(d).normalized()
        self.u = Vector(up).cross(self.d).normalized()
        self.v = self.d.cross(self.u)

    def to2(self, p):
        r = p - self.o
        return r.dot(self.u), r.dot(self.v)

    def to3(self, u, v, h=0.0):
        return self.o + self.u * u + self.v * v + self.d * h


RIGHT = Frame((0, 0, 0), (1, 0, 0))    # u = -z, v = y
LEFT = Frame((0, 0, 0), (-1, 0, 0))    # u = z, v = y
TOP = Frame((0, 0, 0), (0, 1, 0), (0, 0, -1))   # u = x, v = -z
FRONT = Frame((0, 0, 0), (0, 0, -1))   # u = -x, v = y
REAR = Frame((0, 0, 0), (0, 0, 1))     # u = x, v = y


def rounded(poly, radius, segs=4):
    """Arredonda os cantos de um polígono 2D. `radius` pode ser lista por canto."""
    n = len(poly)
    out = []
    for i in range(n):
        r = radius[i] if isinstance(radius, (list, tuple)) else radius
        p = Vector(poly[i])
        a = (Vector(poly[i - 1]) - p)
        b = (Vector(poly[(i + 1) % n]) - p)
        la, lb = a.length, b.length
        if r <= 1e-5:
            out.append(tuple(p))
            continue
        a.normalize()
        b.normalize()
        half = math.acos(max(-1, min(1, a.dot(b)))) / 2
        d = min(r / math.tan(half), la * 0.48, lb * 0.48)
        p0, p1 = p + a * d, p + b * d
        for k in range(segs + 1):
            t = k / segs
            q = p0 * (1 - t) ** 2 + p * 2 * t * (1 - t) + p1 * t * t
            out.append((q.x, q.y))
    return out


def ellipse(cx, cy, rx, ry=None, n=24, a0=0.0):
    ry = rx if ry is None else ry
    return [(cx + rx * math.cos(a0 + math.tau * i / n), cy + ry * math.sin(a0 + math.tau * i / n)) for i in range(n)]


def ccw(poly):
    area = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly)))
    return poly if area > 0 else poly[::-1]


# --- Gaiola e superfície ------------------------------------------------------

def shell(cols, f, deck_height, crease_rows=None, crease_cols=None):
    """Casca fechada em cima. `cols` = colunas da metade direita, da frente
    (x=0) até trás (x=0); cada uma é a lista de pontos de baixo para cima.
    `f` = quantas colunas vão do centro até o canto. `deck_height(xn, z, edge)`
    dá a altura do tampo. Devolve (malha de trabalho, BVH liso, normais lisas)."""
    bm = bmesh.new()
    crease = bm.edges.layers.float.new("crease_edge")
    n = len(cols)
    rows = len(cols[0])
    grid = {}

    def vert(key, p):
        if key not in grid:
            grid[key] = bm.verts.new(p)
        return grid[key]

    for side in (1, -1):
        for c, col in enumerate(cols):
            for r, p in enumerate(col):
                centre = abs(p[0]) < 1e-6
                vert(("w", 0 if centre else side, c, r), (p[0] * side, p[1], p[2]))
        j0, j1 = f, n - 1 - f
        for j in range(j0 + 1, j1):
            edge = cols[j][-1]
            for i in range(f):
                xn = cols[i][-1][0] / cols[f][-1][0]
                xn = lerp(xn, cols[n - 1 - i][-1][0] / cols[j1][-1][0], (j - j0) / (j1 - j0))
                y = deck_height(xn, edge[2], edge[1])
                vert(("d", 0 if i == 0 else side, i, j), (edge[0] * xn * side, y, edge[2]))

        def w(c, r):
            s = 0 if abs(cols[c][r][0]) < 1e-6 else side
            return grid[("w", s, c, r)]

        def d(i, j):
            if i == f:
                return w(j, rows - 1)
            if j == j0:
                return w(i, rows - 1)
            if j == j1:
                return w(n - 1 - i, rows - 1)
            return grid[("d", 0 if i == 0 else side, i, j)]

        def face(vs):
            vs = vs if side > 0 else vs[::-1]
            if len(set(vs)) >= 3:
                try:
                    bm.faces.new(vs)
                except ValueError:
                    pass

        for c in range(n - 1):
            for r in range(rows - 1):
                face([w(c, r), w(c, r + 1), w(c + 1, r + 1), w(c + 1, r)])
        for i in range(f):
            for j in range(j0, j1):
                face([d(i, j), d(i, j + 1), d(i + 1, j + 1), d(i + 1, j)])
        for r, value in (crease_rows or {}).items():
            for c in range(n - 1):
                e = bm.edges.get((w(c, r), w(c + 1, r)))
                if e:
                    e[crease] = value
        for c, value in (crease_cols or {}).items():
            for r in range(rows - 1):
                e = bm.edges.get((w(c, r), w(c, r + 1)))
                if e:
                    e[crease] = value
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f_.normal.y for f_ in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cage")
    bm.to_mesh(me)
    bm.free()
    return Skin(me)


def columns(plan, rows):
    """Colunas da gaiola a partir da planta. `plan` = [(x, z)...] da frente ao
    fundo; `rows` = [(recuo(c), altura(c))...] de baixo para cima; o recuo anda
    para dentro na normal da planta."""
    out = []
    n = len(plan)
    for c, (x, z) in enumerate(plan):
        a = plan[c - 1] if c > 0 else (-plan[1][0], plan[1][1])
        b = plan[c + 1] if c < n - 1 else (-plan[-2][0], plan[-2][1])
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        no = Vector((t.y, -t.x))
        col = []
        for inset, height in rows:
            k = inset(c) if callable(inset) else inset
            y = height(c) if callable(height) else height
            px = 0.0 if abs(x) < 1e-6 else x - no.x * k
            col.append((px, y, z - no.y * k))
        out.append(col)
    return out


class Skin:
    def __init__(self, cage, level=1):
        self.work = self._subdivide(cage, level)
        ref = self._subdivide(cage, 3)
        verts = [v.co.copy() for v in ref.vertices]
        self.normals = [Vector(v.normal) for v in ref.vertices]
        ref.calc_loop_triangles()
        self.tris = [tuple(t.vertices) for t in ref.loop_triangles]
        self.verts = verts
        self.bvh = BVHTree.FromPolygons(verts, self.tris)

    @staticmethod
    def _subdivide(cage, level):
        ob = bpy.data.objects.new("s", cage)
        bpy.context.scene.collection.objects.link(ob)
        mod = ob.modifiers.new("s", "SUBSURF")
        mod.levels = level
        mod.render_levels = level
        mod.use_limit_surface = True
        mod.quality = 4
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        bpy.data.objects.remove(ob)
        return me

    def normal_at(self, p):
        loc, nor, idx, dist = self.bvh.find_nearest(p)
        if idx is None:
            return None, 1e9
        a, b, c = self.tris[idx]
        va, vb, vc = self.verts[a], self.verts[b], self.verts[c]
        v0, v1, v2 = vb - va, vc - va, loc - va
        d00, d01, d11, d20, d21 = v0.dot(v0), v0.dot(v1), v1.dot(v1), v2.dot(v0), v2.dot(v1)
        den = d00 * d11 - d01 * d01
        if abs(den) < 1e-14:
            return nor, dist
        v = (d11 * d20 - d01 * d21) / den
        w = (d00 * d21 - d01 * d20) / den
        return (self.normals[a] * (1 - v - w) + self.normals[b] * v + self.normals[c] * w).normalized(), dist

    def cast(self, frame, u, v, far=4.0):
        """Ponto e normal da superfície vistos ao longo do quadro."""
        loc, nor, idx, dist = self.bvh.ray_cast(frame.to3(u, v, far), -frame.d)
        if loc is None:
            return None, None
        return loc, self.normal_at(loc)[0]


# --- Cortes -------------------------------------------------------------------

class Panel:
    """Casca em edição: faces com uma etiqueta de peça."""

    def __init__(self, skin):
        self.skin = skin
        self.bm = bmesh.new()
        self.bm.from_mesh(skin.work)
        self.tag = self.bm.faces.layers.int.new("part")
        self.names = ["body"]

    def cut(self, poly, frame, name, only=None, facing=0.05, src=("body",)):
        """Corta um contorno convexo projetado; as faces de dentro viram `name`."""
        poly = ccw([tuple(p) for p in poly])
        if name not in self.names:
            self.names.append(name)
        tid = self.names.index(name)
        srcs = [self.names.index(s) for s in src if s in self.names]
        bm = self.bm
        bm.normal_update()
        inside = [f for f in bm.faces if f[self.tag] in srcs
                  and (facing is None or f.normal.dot(frame.d) > facing)
                  and (only is None or only(f.calc_center_median()))]
        for i in range(len(poly)):
            p, q = Vector(poly[i - 1]), Vector(poly[i])
            if (q - p).length < 1e-6:
                continue
            e = (q - p).normalized()
            no = frame.u * e.y - frame.v * e.x
            co = frame.to3(p.x, p.y)
            geom = list(set(inside) | {e_ for f in inside for e_ in f.edges} | {v for f in inside for v in f.verts})
            ret = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no, dist=1e-4)
            cand = {g for g in ret["geom"] if isinstance(g, bmesh.types.BMFace)}
            inside = [f for f in cand if f.is_valid and (f.calc_center_median() - co).dot(no) < 0]
        for f in inside:
            f[self.tag] = tid
        return inside

    def remove(self, name):
        tid = self.names.index(name)
        bmesh.ops.delete(self.bm, geom=[f for f in self.bm.faces if f[self.tag] == tid], context="FACES")

    def piece(self, name, gap=0.004, lip=0.022, lip_mat="under", mat="paint", weld=0.007):
        """Extrai uma peça com borda recuada (vão) e aba virada para dentro."""
        tid = self.names.index(name)
        bm = self.bm.copy()
        tag = bm.faces.layers.int["part"]
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[tag] != tid], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=weld)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)
        _weld_slivers(bm)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.normal_update()
        border = [e for e in bm.edges if len(e.link_faces) == 1]
        shift = {}
        for e in border:
            f = e.link_faces[0]
            mid = (e.verts[0].co + e.verts[1].co) / 2
            d = (e.verts[1].co - e.verts[0].co).normalized().cross(f.normal)
            if d.dot(f.calc_center_median() - mid) < 0:
                d = -d
            for v in e.verts:
                shift.setdefault(v, Vector()).__iadd__(d)
        normals = {v: self.skin.normal_at(v.co)[0] for v in shift}
        for v, d in shift.items():
            if d.length > 1e-6:
                v.co += d.normalized() * gap
        geo = Geo()
        geo.add_bm(bm, mat, skin=self.skin)
        if lip > 0 and border:
            lipbm = bmesh.new()
            top, low = {}, {}
            for v in shift:
                top[v] = lipbm.verts.new(v.co)
                low[v] = lipbm.verts.new(v.co - normals[v] * lip)
            for e in border:
                loop = e.link_loops[0]
                a, b = loop.vert, loop.link_loop_next.vert
                lipbm.faces.new((top[b], top[a], low[a], low[b]))
            geo.add_bm(lipbm, lip_mat, angle=40)
            lipbm.free()
        bm.free()
        return geo


def _weld_slivers(bm, along=0.03, across=0.045):
    """Tira as lascas que o corte deixa: junta pontos vizinhos na borda reta e
    puxa para a borda os vértices internos colados nela."""
    def border_edges(v):
        return [e for e in v.link_edges if len(e.link_faces) == 1]

    for _ in range(3):
        targets, busy = {}, set()
        for v in bm.verts:
            es = border_edges(v)
            if len(es) != 2 or v in busy:
                continue
            a, b = es[0].other_vert(v), es[1].other_vert(v)
            turn = (v.co - a.co).angle(b.co - v.co, 0.0)
            near = a if (a.co - v.co).length < (b.co - v.co).length else b
            if (near.co - v.co).length < along and turn < 0.22 and near not in busy:
                targets[v] = near
                busy |= {v, a, b}
        if not targets:
            break
        bmesh.ops.weld_verts(bm, targetmap=targets)
    rim = {v for v in bm.verts if border_edges(v)}
    targets = {}
    for v in bm.verts:
        if v in rim:
            continue
        cand = [(e.calc_length(), e.other_vert(v)) for e in v.link_edges if e.other_vert(v) in rim]
        if cand:
            d, w = min(cand, key=lambda c: c[0])
            if d < across:
                targets[v] = w
    if targets:
        bmesh.ops.weld_verts(bm, targetmap=targets)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-4)


# --- Acumulador de geometria --------------------------------------------------

class Geo:
    """Triângulos soltos por canto: posição, normal e classe de material."""

    def __init__(self):
        self.p, self.n, self.m = [], [], []

    def add(self, other, xf=None):
        if xf is None:
            self.p += other.p
            self.n += other.n
        else:
            rot = xf.to_3x3().inverted_safe().transposed()
            flip = xf.to_3x3().determinant() < 0
            ps = [xf @ q for q in other.p]
            ns = [(rot @ q).normalized() for q in other.n]
            if flip:
                for i in range(0, len(ps), 3):
                    ps[i + 1], ps[i + 2] = ps[i + 2], ps[i + 1]
                    ns[i + 1], ns[i + 2] = ns[i + 2], ns[i + 1]
            self.p += ps
            self.n += ns
        self.m += other.m
        return self

    def mirrored(self):
        return Geo().add(self, Matrix.Diagonal((-1, 1, 1, 1)))

    def both(self, geo):
        """Acrescenta a peça e a cópia espelhada."""
        self.add(geo)
        self.add(geo.mirrored())
        return self

    def add_bm(self, bm, mat, skin=None, angle=35.0, xf=None):
        bm = bm.copy()
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.normal_update()
        cos = math.cos(math.radians(angle))
        sub = Geo()
        for f in bm.faces:
            if f.calc_area() < 1e-9:
                continue
            for loop in f.loops:
                v = loop.vert
                n = None
                if skin is not None:
                    n, dist = skin.normal_at(v.co)
                    if dist > 0.02 or n.dot(f.normal) < 0.2:
                        n = None
                if n is None:
                    s = Vector()
                    for g in v.link_faces:
                        if g.normal.dot(f.normal) >= cos:
                            s += g.normal * g.calc_area()
                    n = s.normalized() if s.length > 1e-12 else f.normal.copy()
                sub.p.append(v.co.copy())
                sub.n.append(n)
            sub.m.append(mat if isinstance(mat, str) else mat(f))
        bm.free()
        self.add(sub, xf)
        return self

    def tris(self):
        return len(self.m)


# --- Primitivas ---------------------------------------------------------------

def box(size, at=(0, 0, 0), mat="plastic", bevel=0.01, segs=1, rot=None, taper=None):
    """Caixa com quina chanfrada. `taper` = (sx, sz) da face de cima."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        if taper and v.co.y > 0:
            v.co.x *= taper[0]
            v.co.z *= taper[1]
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges, offset=min(bevel, min(size) * 0.45), segments=segs, profile=0.5, affect="EDGES")
    xf = Matrix.Translation(at)
    if rot:
        xf = xf @ euler(*rot)
    g = Geo()
    g.add_bm(bm, mat, angle=50 if segs > 1 else 30, xf=xf)
    bm.free()
    return g


def euler(x=0.0, y=0.0, z=0.0):
    return (Matrix.Rotation(math.radians(y), 4, "Y") @ Matrix.Rotation(math.radians(x), 4, "X")
            @ Matrix.Rotation(math.radians(z), 4, "Z"))


def lathe(profile, segs, mat, axis="x", angle=35, a0=0.0, a1=math.tau):
    """Gira [(posição no eixo, raio)...]. `mat` pode ser uma lista por trecho."""
    bm = bmesh.new()
    full = abs(a1 - a0 - math.tau) < 1e-6
    rings = []
    count = segs if full else segs + 1
    for h, r in profile:
        ring = []
        for i in range(count):
            a = a0 + (a1 - a0) * i / segs
            c, s = math.cos(a) * r, math.sin(a) * r
            p = {"x": (h, c, s), "y": (s, h, c), "z": (c, s, h)}[axis]
            ring.append(bm.verts.new(p))
        rings.append(ring)
    lay = bm.faces.layers.int.new("m")
    for k in range(len(profile) - 1):
        for i in range(segs):
            j = (i + 1) % count
            vs = [rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]]
            try:
                bm.faces.new(vs)[lay] = k
            except ValueError:
                pass
    # Eixo colapsado (raio zero) vira leque.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    g = _by_layer(bm, "m", [mat] if isinstance(mat, str) else mat, angle)
    bm.free()
    return g


def _by_layer(bm, layer, mats, angle):
    bmesh.ops.triangulate(bm, faces=bm.faces)
    lay = bm.faces.layers.int[layer]
    order = [mats[min(f[lay], len(mats) - 1)] for f in bm.faces if f.calc_area() >= 1e-9]
    g = Geo()
    it = iter(order)
    bm.normal_update()
    cos = math.cos(math.radians(angle))
    for f in bm.faces:
        if f.calc_area() < 1e-9:
            continue
        for loop in f.loops:
            s = Vector()
            for h in loop.vert.link_faces:
                if h.normal.dot(f.normal) >= cos:
                    s += h.normal * h.calc_area()
            g.p.append(loop.vert.co.copy())
            g.n.append(s.normalized() if s.length > 1e-12 else f.normal.copy())
        g.m.append(next(it))
    return g


def tube(points, radius, mat, segs=8, closed=False, caps=True):
    """Tubo por uma lista de pontos (barras, escape, volante)."""
    pts = [Vector(p) for p in points]
    bm = bmesh.new()
    rings = []
    n = len(pts)
    ref = None
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if closed or i > 0 else p
        b = pts[(i + 1) % n] if closed or i < n - 1 else p
        t = (b - a).normalized()
        if ref is None:
            ref = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
        x = ref.cross(t).normalized()
        y = t.cross(x)
        ref = y
        rings.append([bm.verts.new(p + (x * math.cos(math.tau * k / segs) + y * math.sin(math.tau * k / segs)) * radius) for k in range(segs)])
    for i in range(n if closed else n - 1):
        r0, r1 = rings[i], rings[(i + 1) % n]
        for k in range(segs):
            bm.faces.new((r0[k], r0[(k + 1) % segs], r1[(k + 1) % segs], r1[k]))
    if caps and not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    g = Geo()
    g.add_bm(bm, mat, angle=60)
    bm.free()
    return g


def prism(poly, frame, h0, h1, mat, bevel=0.0, angle=35):
    """Extrusão de um contorno 2D do quadro entre as alturas h0 e h1."""
    poly = ccw([tuple(p) for p in poly])
    bm = bmesh.new()
    lo = [bm.verts.new(frame.to3(u, v, h0)) for u, v in poly]
    hi = [bm.verts.new(frame.to3(u, v, h1)) for u, v in poly]
    n = len(poly)
    top = bm.faces.new(hi)
    bm.faces.new(lo[::-1])
    for i in range(n):
        bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(top.edges), offset=bevel, segments=1, profile=0.5, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    g = Geo()
    g.add_bm(bm, mat, angle=angle)
    bm.free()
    return g


def decal(poly, frame, h, mat):
    """Polígono chato no quadro (letra, furo pintado)."""
    poly = ccw([tuple(p) for p in poly])
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(frame.to3(u, v, h)) for u, v in poly])
    g = Geo()
    g.add_bm(bm, mat)
    bm.free()
    return g


def patch(skin, frame, poly, mat, offset=0.005, rim=0.012, step=0.09, rim_mat=None, dome=0.0):
    """Adesivo de geometria que acompanha a lataria: farol, grade, emblema.
    `dome` estufa o centro (lentes)."""
    poly = _split_edges(ccw([tuple(p) for p in poly]), step * 1.25)
    n = len(poly)
    us, vs = [p[0] for p in poly], [p[1] for p in poly]
    pts = [Vector(p) for p in poly]
    nu = int((max(us) - min(us)) / step)
    nv = int((max(vs) - min(vs)) / step)
    for i in range(1, nu + 1):
        for j in range(1, nv + 1):
            q = Vector((min(us) + (max(us) - min(us)) * i / (nu + 1), min(vs) + (max(vs) - min(vs)) * j / (nv + 1)))
            if _inside(q, poly) and min(_seg_dist(q, poly[k - 1], poly[k]) for k in range(n)) > step * 0.35:
                pts.append(q)
    out = delaunay_2d_cdt(pts, [(i, (i + 1) % n) for i in range(n)], [list(range(n))], 1, 1e-6)
    bm = bmesh.new()
    verts = []
    size = max(max(us) - min(us), max(vs) - min(vs)) * 0.5
    for q in out[0]:
        p, no = skin.cast(frame, q.x, q.y)
        if p is None:
            p, no = frame.to3(q.x, q.y), frame.d.copy()
        lift = offset
        if dome:
            lift += dome * min(1.0, min(_seg_dist(q, poly[k - 1], poly[k]) for k in range(n)) / (size * 0.6)) ** 0.7
        verts.append(bm.verts.new(p + no * lift))
    for tri in out[2]:
        vs_ = [verts[i] for i in tri]
        if len(set(vs_)) == 3:
            f = bm.faces.new(vs_)
            f.normal_update()
            if f.normal.dot(frame.d) < 0:
                f.normal_flip()
    g = Geo()
    if dome:
        g.add_bm(bm, mat, angle=80)
    else:
        g.add_bm(bm, mat, skin=skin)
    if rim > 0:
        edge = bmesh.new()
        ring = []
        for u, v in poly:
            p, no = skin.cast(frame, u, v)
            if p is None:
                p, no = frame.to3(u, v), frame.d.copy()
            ring.append((edge.verts.new(p + no * offset), edge.verts.new(p - no * rim)))
        for i in range(n):
            a, b = ring[i - 1], ring[i]
            edge.faces.new((a[0], a[1], b[1], b[0]))
        g.add_bm(edge, rim_mat or mat, angle=40)
        edge.free()
    bm.free()
    return g


def _split_edges(poly, step):
    """Quebra lados longos: a borda precisa acompanhar a curva da lataria."""
    out = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        k = max(1, math.ceil((Vector(q) - Vector(p)).length / step))
        out += [(lerp(p[0], q[0], j / k), lerp(p[1], q[1], j / k)) for j in range(k)]
    return out


def _inside(q, poly):
    c = False
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i - 1], poly[i]
        if (y0 > q.y) != (y1 > q.y) and q.x < (x1 - x0) * (q.y - y0) / (y1 - y0) + x0:
            c = not c
    return c


def _seg_dist(q, a, b):
    a, b = Vector(a), Vector(b)
    ab = b - a
    t = max(0.0, min(1.0, (q - a).dot(ab) / max(ab.length_squared, 1e-12)))
    return (q - a - ab * t).length


def target(skin, frame, cx, cy, r, offset=0.004, n=24, step=0.12):
    """Alvo de crash-test do Instituto: anel e quatro quadrantes."""
    g = Geo()
    g.add(patch(skin, frame, ellipse(cx, cy, r, n=n), "black", offset, rim=0.0, step=step))
    k = n // 4
    for q in (0, 2):
        a0 = q * math.pi / 2
        arc = [(cx + r * 0.88 * math.cos(a0 + i * math.pi / 2 / k), cy + r * 0.88 * math.sin(a0 + i * math.pi / 2 / k)) for i in range(k + 1)]
        g.add(patch(skin, frame, [(cx, cy)] + arc, "yellow", offset + 0.003, rim=0, step=step))
    return g


class FlatSkin:
    """Plano fazendo papel de lataria (placas, baú do caminhão)."""

    def __init__(self, frame):
        self.frame = frame

    def normal_at(self, p):
        return self.frame.d.copy(), 0.0

    def cast(self, frame, u, v, far=4.0):
        return frame.to3(u, v), frame.d.copy()


def tub(x0, x1, y0, y1, z0, z1, mat, open_top=True, open_back=False):
    """Caixa vista por dentro (caçamba, porta-malas)."""
    bm = bmesh.new()
    v = [bm.verts.new((x, y, z)) for y in (y0, y1) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]
    c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
    quads = [(0, 1, 2, 3), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)] + ([] if open_top else [(4, 5, 6, 7)])
    if open_back:
        quads.remove((2, 3, 7, 6))
    for q in quads:
        f = bm.faces.new([v[i] for i in q])
        f.normal_update()
        if f.normal.dot(c - f.calc_center_median()) < 0:
            f.normal_flip()
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=2, use_grid_fill=True)
    g = Geo()
    g.add_bm(bm, mat)
    bm.free()
    return g


def slab(size, at, mat, cell=0.4, bevel=0.0):
    """Placa grande com malha regular, para amassar direito."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    for axis in range(3):
        n = int(size[axis] / cell)
        for i in range(1, n + 1):
            co, no = Vector((0, 0, 0)), Vector((0, 0, 0))
            co[axis] = -size[axis] / 2 + size[axis] * i / (n + 1)
            no[axis] = 1
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    g = Geo()
    g.add_bm(bm, mat, xf=Matrix.Translation(at))
    bm.free()
    return g
