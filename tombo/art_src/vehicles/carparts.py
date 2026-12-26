"""Peças comuns: rodas, bancos, volante, painel, placa, faróis."""
import math

from mathutils import Matrix, Vector

from carkit import (FRONT, REAR, RIGHT, TOP, FlatSkin, Frame, Geo, box, ellipse, euler, lathe, lerp,
                    patch, prism, rounded, target, tube, decal)


def tyre(r, w, rim_r, segs=22, lugs=0):
    h = w / 2
    prof = [(-h * 0.82, rim_r), (-h, lerp(rim_r, r, 0.45)), (-h * 0.95, r * 0.955), (-h * 0.78, r),
            (h * 0.78, r), (h * 0.95, r * 0.955), (h, lerp(rim_r, r, 0.45)), (h * 0.82, rim_r)]
    mats = ["rubber", "rubber", "rubber", "tread", "rubber", "rubber", "rubber"]
    if not lugs:
        # Um sulco central dá leitura de banda sem textura.
        prof[4:4] = [(-h * 0.14, r), (0, r * 0.965), (h * 0.14, r)]
        mats[3:4] = ["tread"] * 4
    g = lathe(prof, segs, mats, angle=40)
    for i in range(lugs):
        for side in (-1, 1):
            a = math.tau * (i + (0.5 if side > 0 else 0)) / lugs
            lug = box((h * 0.86, 0.035, r * 0.15), (side * h * 0.53, r + 0.004, 0), "rubber", bevel=0)
            g.add(lug, Matrix.Rotation(a, 4, "X"))
    return g


def spoke(points, x0, x1, mat, bevel=0.006):
    return prism(points, Frame((0, 0, 0), (1, 0, 0)), x0, x1, mat, bevel=bevel)


def polar(r, a):
    return (r * math.cos(a), r * math.sin(a))


def seat(at, w=0.46, color="seat", recline=16, tall=0.6, headrest=True, low=False):
    """Banco: a origem `at` é o quadril do ocupante."""
    g = Geo()
    thick, drop = (0.08, 0.1) if low else (0.16, 0.13)
    g.add(box((w, thick, 0.5), (0, -drop, -0.1), color, bevel=thick * 0.32, rot=(8, 0, 0)))
    g.both(box((0.08, thick * 0.75, 0.46), (w * 0.44, 0.06 - drop, -0.1), "interior", bevel=0.02, rot=(8, 0, 0)))
    back = Geo()
    back.add(box((w * 0.94, tall, 0.13), (0, tall / 2, 0), color, bevel=0.05, taper=(0.82, 0.8)))
    back.both(box((0.08, tall * 0.72, 0.16), (w * 0.42, tall * 0.4, -0.02), "interior", bevel=0.03))
    if headrest:
        back.add(box((0.24, 0.16, 0.09), (0, tall + 0.1, -0.01), color, bevel=0.035))
        back.both(box((0.018, 0.08, 0.018), (0.06, tall + 0.01, 0), "steel", bevel=0))
    g.add(back, Matrix.Translation((0, -0.1, 0.16)) @ euler(x=recline))
    return Geo().add(g, Matrix.Translation(at))


def steering_wheel(r=0.18):
    """Volante no próprio plano: eixo = Z do nó (gira em torno dele)."""
    pts = [(r * math.cos(math.tau * i / 14), r * math.sin(math.tau * i / 14), 0) for i in range(14)]
    g = tube(pts, 0.016, "plastic", segs=5, closed=True)
    for a in (0, 180, 270):
        m = Matrix.Rotation(math.radians(a), 4, "Z")
        g.add(box((r * 0.95, 0.04, 0.02), (r * 0.5, 0, -0.01), "interior", bevel=0.006), m)
    g.add(box((0.11, 0.09, 0.05), (0, 0, -0.01), "interior", bevel=0.02))
    g.add(prism(ellipse(0, 0, 0.022, n=10), Frame((0, 0, 0), (0, 0, 1)), 0.012, 0.02, "yellow"))
    return g


def cockpit(car, r, dash_z, seat_w, tall, color="seat"):
    """Bancos e volante a partir de `seats` e `recline`: o volante vai onde a
    animação de dirigir deixa as mãos, e a coluna desce até o painel."""
    tilt = float(car.phys.get("recline", 0))
    for at in car.phys["seats"]:
        car.put("body", seat(at, w=seat_w, tall=tall, recline=tilt + 9, color=color, low=tilt > 30))
    x, y, z = car.phys["seats"][0]
    a = math.radians(tilt)
    up, fwd = 0.4, 0.4
    hub = (x, y + up * math.cos(a) + fwd * math.sin(a), z - fwd * math.cos(a) + up * math.sin(a))
    lean = 20 + tilt * 0.6
    car.put("volante", Geo().add(steering_wheel(r), Matrix.Translation(hub) @ euler(x=-lean)), hub)
    n = math.radians(lean)
    length = max((hub[2] - dash_z) / math.cos(n), 0.08)
    end = (x, hub[1] - math.sin(n) * length, hub[2] - math.cos(n) * length)
    car.put("body", tube([(x, hub[1] - 0.02, hub[2] - 0.03), end], 0.03, "interior", segs=6))


def plate(frame, w=0.42, h=0.14):
    """Placa do Instituto: branca, borda preta e o alvo de crash-test."""
    s = FlatSkin(frame)
    g = Geo()
    g.add(prism(rounded([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], 0.015, 2), frame, 0, 0.008, "black"))
    e = 0.008
    g.add(prism(rounded([(-w / 2 + e, -h / 2 + e), (w / 2 - e, -h / 2 + e), (w / 2 - e, h / 2 - e), (-w / 2 + e, h / 2 - e)], 0.01, 2), frame, 0.008, 0.012, "white"))
    f2 = Frame(frame.to3(0, 0, 0.012), frame.d, frame.v)
    g.add(target(FlatSkin(f2), f2, -w * 0.3, 0, h * 0.34, offset=0.001, n=16, step=1.0))
    # "Letras" de placa: blocos, legíveis como TB 01 a distância de jogo.
    for text, x0 in (("TOMBO", -w * 0.13),):
        cell = w * 0.095
        for i, ch in enumerate(text):
            for poly in glyph(ch):
                pts = [(x0 + i * cell + px * cell * 0.72, (py - 0.5) * h * 0.52) for px, py in poly]
                g.add(decal(pts, f2, 0.002, "black"))
    return g


def glyph(ch):
    t = 0.26
    bars = {
        "T": [[(0, 1 - t * 0.6), (1, 1 - t * 0.6), (1, 1), (0, 1)], [(0.5 - t / 2, 0), (0.5 + t / 2, 0), (0.5 + t / 2, 1), (0.5 - t / 2, 1)]],
        "O": [[(0, 0), (t, 0), (t, 1), (0, 1)], [(1 - t, 0), (1, 0), (1, 1), (1 - t, 1)], [(0, 0), (1, 0), (1, t * 0.6), (0, t * 0.6)],
              [(0, 1 - t * 0.6), (1, 1 - t * 0.6), (1, 1), (0, 1)]],
        "M": [[(0, 0), (t, 0), (t, 1), (0, 1)], [(1 - t, 0), (1, 0), (1, 1), (1 - t, 1)], [(0, 1), (0.42, 0.35), (0.58, 0.35), (t, 1)],
              [(1 - t, 1), (0.42, 0.35), (0.58, 0.35), (1, 1)]],
        "B": [[(0, 0), (t, 0), (t, 1), (0, 1)], [(1 - t, 0.05), (1, 0.05), (1, 0.45), (1 - t, 0.45)], [(1 - t, 0.55), (0.94, 0.55), (0.94, 0.95), (1 - t, 0.95)],
              [(0, 0), (0.92, 0), (0.92, t * 0.6), (0, t * 0.6)], [(0, 0.42), (0.92, 0.42), (0.92, 0.58), (0, 0.58)],
              [(0, 1 - t * 0.6), (0.9, 1 - t * 0.6), (0.9, 1), (0, 1)]],
    }
    k = t * 0.6
    left, right = [(0, 0), (t, 0), (t, 1), (0, 1)], [(1 - t, 0), (1, 0), (1, 1), (1 - t, 1)]
    bar = lambda y, x0=0, x1=1: [(x0, y), (x1, y), (x1, y + k), (x0, y + k)]
    mid = 0.5 - k / 2
    bars.update({
        "I": [[(0.5 - t / 2, 0), (0.5 + t / 2, 0), (0.5 + t / 2, 1), (0.5 - t / 2, 1)]],
        "P": [left, bar(1 - k), bar(0.4), [(1 - t, 0.4), (1, 0.4), (1, 1), (1 - t, 1)]],
        "C": [left, bar(0), bar(1 - k)],
        "A": [left, right, bar(1 - k), bar(0.38)],
        "J": [right, bar(0), [(0, 0), (t, 0), (t, 0.36), (0, 0.36)]],
        "E": [left, bar(0), bar(1 - k), bar(mid, 0, 0.82)],
        "G": [left, bar(0), bar(1 - k), [(1 - t, 0), (1, 0), (1, 0.52), (1 - t, 0.52)], bar(0.38, 0.5, 1)],
        "U": [left, right, bar(0)],
        "R": [left, bar(1 - k), bar(0.4), [(1 - t, 0.4), (1, 0.4), (1, 1), (1 - t, 1)], [(0.4, 0.44), (1 - t, 0), (1, 0), (0.66, 0.44)]],
        "V": [[(0, 1), (0.36, 0), (0.6, 0), (t, 1)], [(1 - t, 1), (0.4, 0), (0.64, 0), (1, 1)]],
        "4": [right, bar(0.36), [(0, 0.36), (t, 0.36), (t, 1), (0, 1)]],
        "X": [[(0, 0), (t, 0), (1, 1), (1 - t, 1)], [(1 - t, 0), (1, 0), (t, 1), (0, 1)]],
    })
    return bars[ch]


def round_lamp(centre, normal, r, bezel="chrome", lens="head", pod="paint", depth=0.12, segs=20):
    """Farol redondo: carcaça pintada, aro e lente estufada."""
    f = Frame(centre, normal)
    m = Matrix((
        (f.u.x, f.v.x, f.d.x, f.o.x), (f.u.y, f.v.y, f.d.y, f.o.y), (f.u.z, f.v.z, f.d.z, f.o.z), (0, 0, 0, 1)))
    g = Geo()
    prof = [(-depth, r * 0.86), (-depth * 0.35, r * 1.12), (0.0, r * 1.14), (0.006, r * 1.1), (0.014, r * 1.04), (0.01, r * 0.94), (0.0, r * 0.9)]
    g.add(lathe(prof, segs, [pod, pod, pod, bezel, bezel, bezel], axis="z", angle=55), m)
    g.add(lathe([(0.0, r * 0.92), (0.008, r * 0.62), (0.016, r * 0.56), (0.03, 0.0)], segs, ["lampcup", "gloss", lens], axis="z", angle=80), m)
    return g


def lens_bar(skin, frame, poly, mat, n=1):
    """Lanterna lisa com moldura escura."""
    g = Geo()
    cx = sum(p[0] for p in poly) / len(poly)
    cy = sum(p[1] for p in poly) / len(poly)
    grown = [(cx + (x - cx) * 1.0 + math.copysign(0.014, x - cx), cy + math.copysign(0.014, y - cy) + (y - cy)) for x, y in poly]
    g.add(patch(skin, frame, grown, "gloss", offset=0.004, rim=0.01))
    g.add(patch(skin, frame, poly, mat, offset=0.008, rim=0.004, dome=0.012, step=0.06))
    return g


def _arch_point(skin, z, y, r, a):
    """Ponto da lataria direita sobre o arco; abaixo da saia, repete o último."""
    u, v = -z + r * math.cos(a), y + r * math.sin(a)
    for dv in (0.0, 0.04, 0.08, 0.14):
        p, _ = skin.cast(RIGHT, u, v + dv)
        if p is not None:
            return Vector((p.x, v, -u))
    return Vector((0.7, v, -u))


def well(skin, z, y, r, x_in, segs=12):
    """Caixa de roda: calha escura do para-lama direito até `x_in`."""
    import bmesh
    bm = bmesh.new()
    rows = []
    hub = bm.verts.new((x_in, y, z))
    for i in range(segs + 1):
        a = math.radians(-10 + 200 * i / segs)
        p = _arch_point(skin, z, y, r, a)
        row = [bm.verts.new((p.x - 0.012, p.y, p.z))]
        for x in ((p.x + x_in) / 2, x_in):
            # O capô desce para o meio: a calha não pode furar a chapa.
            roof, _ = skin.cast(TOP, x, -p.z)
            row.append(bm.verts.new((x, min(p.y, roof.y - 0.02) if roof else p.y, p.z)))
        rows.append(row)
    for i in range(segs):
        (a0, a1, a2), (b0, b1, b2) = rows[i], rows[i + 1]
        bm.faces.new((a0, a1, b1, b0))
        bm.faces.new((a1, a2, b2, b1))
        bm.faces.new((a2, hub, b2))
    bm.normal_update()
    if sum(f.normal.x for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    g = Geo()
    g.add_bm(bm, "under", angle=50)
    bm.free()
    return g


def arch_flare(skin, z, y, r, width, bulge, mat, a0=-8, a1=188, segs=16):
    """Aba do para-lama: fita que acompanha o arco e estufa para fora."""
    import bmesh
    bm = bmesh.new()
    rows = []
    for i in range(segs + 1):
        a = math.radians(a0 + (a1 - a0) * i / segs)
        ring = []
        for k, (dr, lift) in enumerate(((-0.004, -0.03), (-0.002, bulge), (width * 0.6, bulge * 0.8), (width, -0.004))):
            p = _arch_point(skin, z, y, r + dr, a)
            ring.append(bm.verts.new((p.x + lift, p.y, p.z)))
        rows.append(ring)
    for i in range(segs):
        for k in range(len(rows[0]) - 1):
            bm.faces.new((rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.x for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    g = Geo()
    g.add_bm(bm, mat, angle=60)
    bm.free()
    return g


def mirror(at, mat="paint", size=(0.17, 0.12, 0.1), arm=0.07):
    """Retrovisor direito; `at` = base na porta."""
    g = Geo()
    c = Vector(at) + Vector((arm + size[0] * 0.45, 0.05, 0.0))
    g.add(tube([at, Vector(at) + Vector((arm * 0.7, 0.02, 0)), c], 0.014, "plastic", segs=6))
    g.add(box(size, c, mat, bevel=0.03, segs=2, taper=(0.92, 0.85)))
    g.add(box((size[0] * 0.84, size[1] * 0.76, 0.012), c + Vector((0, -0.002, size[2] * 0.5)), "chrome", bevel=0.004))
    return g
