"""Miúdos: mecânica à mostra (motor, chassi, suspensão, freio) e painel."""
import math

from mathutils import Matrix, Vector

from carkit import RIGHT, Frame, Geo, box, decal, ellipse, euler, lathe, prism, rounded, tube
from carparts import glyph


def _at(geo, at, rot=(0, 0, 0), scale=1.0):
    return Geo().add(geo, Matrix.Translation(at) @ euler(*rot) @ Matrix.Diagonal((scale, scale, scale, 1)))


# --- Motor --------------------------------------------------------------------

def _cover(w, d, color):
    """Tampa de válvulas com nervuras, tampa do óleo e cabos de vela."""
    g = Geo()
    g.add(box((w, 0.07, d), (0, 0, 0), color, bevel=0.018))
    for i in range(3):
        g.add(box((w * 0.86, 0.014, 0.014), (0, 0.04, (i - 1) * d * 0.26), "steel", bevel=0))
    g.add(lathe([(0, 0.0), (0.0, 0.028), (0.025, 0.026), (0.025, 0)][::-1], 10, "black", axis="y"), Matrix.Translation((w * 0.32, 0.035, 0)))
    return g


def _pulley(r, x):
    return lathe([(x, r), (x + 0.03, r), (x + 0.03, r * 0.8), (x + 0.018, r * 0.5), (x + 0.03, r * 0.2), (x + 0.03, 0)], 12, "steel")


def engine_four(color="red"):
    """Quatro em linha, transversal: polias em +X, escape para a frente."""
    g = Geo()
    g.add(box((0.46, 0.24, 0.24), (0, -0.2, 0), "engine", bevel=0.02))
    g.add(box((0.48, 0.09, 0.26), (0, -0.045, 0), "steel", bevel=0.012))
    g.add(_cover(0.46, 0.17, color), Matrix.Translation((0, 0.035, 0)))
    for i in range(4):
        x = -0.165 + i * 0.11
        g.add(tube([(x, -0.03, 0.12), (x, 0.05, 0.19), (x, 0.03, 0.27)], 0.02, "steel", segs=5, caps=False))
        g.add(tube([(x, -0.05, -0.12), (x * 0.8, -0.1, -0.2), (x * 0.45, -0.26, -0.21)], 0.017, "rust", segs=5, caps=False))
        g.add(tube([(x, 0.07, 0.02), (x + 0.02, 0.105, 0.05), (0.2, 0.1, 0.09)], 0.006, "black", segs=4, caps=False))
    g.add(tube([(-0.22, 0.03, 0.28), (0.2, 0.03, 0.28)], 0.04, "steel", segs=8))
    g.add(tube([(-0.22, 0.03, 0.28), (-0.32, 0.05, 0.2), (-0.36, 0.05, 0.05)], 0.034, "black", segs=7))
    g.add(_pulley(0.075, 0.235), Matrix.Translation((0, -0.24, 0)))
    g.add(_pulley(0.045, 0.235), Matrix.Translation((0, -0.05, -0.12)))
    g.add(_pulley(0.045, 0.235), Matrix.Translation((0, -0.05, 0.12)))
    belt = [(0.252, -0.315, 0.0), (0.252, -0.26, -0.075), (0.252, -0.05, -0.167), (0.252, -0.005, -0.12),
            (0.252, -0.005, 0.12), (0.252, -0.05, 0.167), (0.252, -0.26, 0.075)]
    g.add(tube(belt, 0.009, "rubber", segs=4, closed=True))
    g.add(lathe([(-0.05, 0), (-0.05, 0.055), (0.05, 0.055), (0.05, 0)], 10, "steel"), Matrix.Translation((0.17, -0.1, -0.19)))
    return g


def engine_vee(color="red"):
    """V8 longitudinal, com coletores e corpos de admissão aparentes."""
    g = Geo()
    g.add(box((0.42, 0.24, 0.56), (0, -0.2, 0), "engine", bevel=0.03, taper=(0.7, 1)))
    for s in (1, -1):
        bank = Geo()
        bank.add(box((0.17, 0.1, 0.54), (0, 0, 0), "steel", bevel=0.012))
        bank.add(_cover(0.52, 0.14, color), Matrix.Translation((0, 0.08, 0)) @ euler(y=90))
        g.add(bank, Matrix.Translation((0.17 * s, -0.05, 0)) @ euler(z=-32 * s))
        for i in range(4):
            z = -0.2 + i * 0.133
            g.add(tube([(0.08 * s, 0.0, z), (0.05 * s, 0.09, z), (0.05 * s, 0.13, z)], 0.027, "steel", segs=7, caps=False))
            g.add(lathe([(0.0, 0.024), (0.035, 0.04), (0.03, 0.034), (0.0, 0.016), (0.0, 0)], 10, ["chrome", "chrome", "black", "black"], axis="y"), Matrix.Translation((0.05 * s, 0.13, z)))
            g.add(tube([(0.24 * s, -0.1, z), (0.33 * s, -0.12, z + 0.02), (0.34 * s, -0.22, z * 0.6 + 0.08)], 0.019, "rust", segs=5, caps=False))
        g.add(tube([(0.34 * s, -0.23, -0.1), (0.34 * s, -0.25, 0.24), (0.27 * s, -0.27, 0.48)], 0.034, "rust", segs=7))
    return g


def bay(half, y, z_rad, z_wall, z_tower, battery=(-1, 0.2), rad_h=0.28, rad_y=0.0):
    """Cofre: radiador com ventoinha, bateria, reservatórios, torres, mangueiras.
    `half` = meia largura útil, `y` = altura das tampas dos reservatórios."""
    g = Geo()
    ry = y - rad_h * 0.55 + rad_y
    g.add(box((half * 1.5, rad_h, 0.05), (0, ry, z_rad), "engine", bevel=0.008))
    g.add(box((half * 1.56, 0.03, 0.06), (0, ry + rad_h * 0.5, z_rad), "black", bevel=0.006))
    f = Frame((half * 0.35, ry, z_rad + 0.028), (0, 0, 1))
    g.add(decal(ellipse(0, 0, rad_h * 0.44, n=16), f, 0.0, "black"))
    for i in range(6):
        a = math.tau * i / 6
        r = rad_h * 0.42
        pts = [(math.cos(a + d) * r * k, math.sin(a + d) * r * k) for d, k in ((-0.25, 0.2), (-0.12, 1), (0.42, 1), (0.25, 0.2))]
        g.add(decal(pts, f, 0.006, "plastic"))
    side, back = battery
    bx, bz = half * 0.74 * side, z_wall - back
    g.add(box((0.2, 0.16, 0.16), (bx, y - 0.09, bz), "black", bevel=0.01))
    g.add(box((0.205, 0.06, 0.165), (bx, y - 0.1, bz), "yellow", bevel=0))
    for dx, m in ((-0.06, "red"), (0.06, "steel")):
        g.add(box((0.035, 0.03, 0.035), (bx + dx, y, bz), m, bevel=0.006))
    g.add(tube([(bx - 0.06, y + 0.01, bz), (bx * 0.6, y + 0.03, bz - 0.06), (bx * 0.3, y - 0.12, bz - 0.12)], 0.009, "red", segs=5))
    for sx, sz, m, cap in ((-side, z_wall - 0.12, "white", "black"), (-side * 0.62, z_wall - 0.08, "white", "yellow")):
        g.add(box((0.12, 0.13, 0.1), (half * 0.78 * sx, y - 0.08, sz), m, bevel=0.022))
        g.add(lathe([(0.03, 0), (0.03, 0.026), (0, 0.028)], 8, cap, axis="y"), Matrix.Translation((half * 0.78 * sx, y - 0.015, sz)))
    for s in (1, -1):
        g.add(lathe([(-0.12, 0.1), (-0.015, 0.085), (0.0, 0.06), (0.012, 0.028), (0.012, 0)], 12, ["chassis", "chassis", "black", "steel"], axis="y"), Matrix.Translation((half * 1.02 * s, y - 0.02, z_tower)))
    for x0, dy in ((-0.6, 0.35), (0.6, -0.3)):
        g.add(tube([(half * x0, ry + rad_h * dy, z_rad + 0.03), (half * x0 * 0.8, ry + rad_h * dy, z_rad + 0.14), (half * x0 * 0.35, ry + rad_h * dy * 0.6, z_rad + 0.24)], 0.021, "black", segs=6))
    return g


# --- Por baixo ----------------------------------------------------------------

def spring(r, y0, y1, turns=3, thick=0.011):
    n = turns * 5
    return tube([(r * math.cos(math.tau * i / 5), y0 + (y1 - y0) * i / n, r * math.sin(math.tau * i / 5)) for i in range(n + 1)], thick, "yellow", segs=4)


def suspension(car, z, top, inner=0.3, arm=None):
    """Braços, mola e amortecedor dos dois lados do eixo em `z`."""
    p = car.phys
    x1 = p["track"] / 2 - p["wheel_width"] / 2 - 0.01
    y = arm or p["wheel_radius"] - 0.05
    g = Geo()
    side = Geo()
    for dz in (-0.17, 0.17):
        side.add(tube([(inner, y + 0.02, z + dz), (x1, y - 0.02, z)], 0.02, "chassis", segs=4))
    side.add(tube([(inner, y + 0.09, z + 0.1), (x1, y + 0.05, z + 0.06)], 0.012, "steel", segs=5))
    xs = x1 - 0.09
    side.add(tube([(xs, y, z), (xs - 0.02, top, z)], 0.02, "steel", segs=6))
    side.add(spring(0.05, y + 0.1, top - 0.02), Matrix.Translation((xs - 0.01, 0, z)))
    g.both(side)
    return g


def exhaust(points, r, muffler=None, tip=None, size=(0.13, 0.4)):
    """Linha de escape; `muffler` = centro do silencioso, eixo Z."""
    g = tube(points, r, "rust", segs=6)
    if muffler:
        a, b = size
        can = lathe([(-b / 2, r), (-b / 2 + 0.02, a * 0.8), (-b / 2 + 0.05, a), (b / 2 - 0.05, a), (b / 2 - 0.02, a * 0.8), (b / 2, r)], 12, "steel", axis="z", angle=50)
        g.add(can, Matrix.Translation(muffler) @ Matrix.Diagonal((1.25, 0.7, 1, 1)))
    if tip:
        g.add(lathe([(-0.1, r * 1.02), (0.0, r * 1.18), (0.0, r * 0.95), (-0.05, r * 0.9), (-0.05, 0)], 12, ["chrome", "chrome", "black", "black"], axis="z", angle=50), Matrix.Translation(tip))
    return g


def driveshaft(z0, z1, y0, y1, r=0.032):
    g = tube([(0, y0, z0), (0, y1, z1)], r, "steel", segs=8)
    for z, y in ((z0, y0), (z1, y1)):
        g.add(lathe([(-0.04, 0), (-0.04, r * 1.7), (0.04, r * 1.7), (0.04, 0)], 8, "chassis", axis="z"), Matrix.Translation((0, y, z)))
    return g


def diff(z, y, s=1.0):
    g = lathe([(-0.13, 0), (-0.12, 0.05), (-0.05, 0.11), (0.05, 0.11), (0.12, 0.05), (0.13, 0)], 10, "chassis", axis="x", angle=50)
    g.add(lathe([(-0.16, 0.0), (-0.16, 0.05), (0.0, 0.08)], 10, "chassis", axis="z"))
    return _at(g, (0, y, z), scale=s)


def tank(at, size):
    """Tanque de combustível com cintas."""
    g = box(size, at, "steel", bevel=0.045)
    for s in (1, -1):
        g.add(box((0.035, size[1] + 0.012, size[2] + 0.012), (at[0] + size[0] * 0.27 * s, at[1], at[2]), "chassis", bevel=0.052))
    return g


def ribs(xs, y, z0, z1, h=0.035, mat="chassis"):
    g = Geo()
    for x in xs:
        g.both(box((0.07, h, z1 - z0), (x, y, (z0 + z1) / 2), mat, bevel=0.012))
    return g


def hub(r, x, caliper="red", drum=False):
    """Cubo que não gira: disco, pinça e manga. Lado direito, origem na roda."""
    g = Geo()
    g.add(tube([(x - 0.1, 0, 0), (x, 0, 0)], r * 0.24, "chassis", segs=8))
    if drum:
        g.add(lathe([(x - 0.1, 0), (x - 0.1, r), (x, r), (x + 0.02, r * 0.92), (x + 0.02, 0)], 18, ["chassis", "chassis", "steel", "steel"], angle=40))
        return g
    g.add(lathe([(x - 0.024, r * 0.4), (x - 0.024, r), (x, r), (x, r * 0.46), (x + 0.035, r * 0.42), (x + 0.035, 0)], 18, ["disc", "steel", "disc", "steel", "steel"], angle=40))
    arc = [(r * k * math.cos(a), r * k * math.sin(a)) for k, sgn in ((1.1, 1), (0.6, -1)) for a in [math.radians(180 + sgn * d) for d in (-28, -9, 9, 28)]]
    g.add(prism(arc, RIGHT, x - 0.05, x + 0.034, caliper, bevel=0.01))
    for s in (1, -1):
        a = math.radians(180 + 17 * s)
        g.add(prism(ellipse(r * 0.85 * math.cos(a), r * 0.85 * math.sin(a), 0.013, n=6), RIGHT, x + 0.034, x + 0.042, "steel"))
    return g


def letters(text, r, x, size, mat="letter", step=None):
    """Letreiro em arco no flanco do pneu, dos dois lados do centro."""
    g = Geo()
    step = step or size * 0.95 / r
    for half in (math.pi / 2, -math.pi / 2):
        for i, ch in enumerate(text):
            a = half - (i - (len(text) - 1) / 2) * step
            c, s = math.cos(a), math.sin(a)
            for poly in glyph(ch):
                pts = []
                for px, py in poly:
                    u, v = (px - 0.5) * size * 0.72, r + (py - 0.5) * size
                    # RIGHT vê -z para a direita; o texto corre no sentido horário.
                    pts.append((v * c + u * s, v * s - u * c))
                g.add(decal(pts, RIGHT, x, mat))
    return g


# --- Cabine -------------------------------------------------------------------

def dash_kit(car, pod, r=0.042, centre=None, w=0.3, lean=0.3, floor=None):
    """Mostradores no `pod` (centro da face), rádio, difusores e pedais."""
    g = Geo()
    f = Frame(pod, (0, lean, 1))
    for s, ang in ((-1, 215), (1, 160)):
        cx = r * 1.18 * s
        g.add(lathe([(0.0, r * 1.02), (0.01, r * 1.08), (0.014, r), (0.006, r * 0.96)], 16, "chrome", axis="z", angle=50),
              Matrix.Translation(f.to3(cx, 0)) @ Vector((0, 0, 1)).rotation_difference(f.d).to_matrix().to_4x4())
        g.add(decal(ellipse(cx, 0, r, n=16), f, 0.004, "black"))
        for i in range(9):
            a = math.radians(225 - i * 33.75)
            c, sn = math.cos(a), math.sin(a)
            t = 0.0016 if i % 2 else 0.0028
            m = "red" if s < 0 and i > 6 else "white"
            g.add(decal([(cx + r * 0.7 * c - sn * t, r * 0.7 * sn + c * t), (cx + r * 0.7 * c + sn * t, r * 0.7 * sn - c * t),
                         (cx + r * 0.9 * c + sn * t, r * 0.9 * sn - c * t), (cx + r * 0.9 * c - sn * t, r * 0.9 * sn + c * t)], f, 0.005, m))
        a = math.radians(ang)
        c, sn = math.cos(a), math.sin(a)
        g.add(decal([(cx - sn * 0.003, c * 0.003), (cx + sn * 0.003, -c * 0.003), (cx + r * 0.78 * c, r * 0.78 * sn)], f, 0.007, "red"))
    if centre:
        y, z = centre
        g.add(box((w, 0.07, 0.02), (0, y, z), "gloss", bevel=0.005))
        g.add(box((w * 0.5, 0.03, 0.008), (0, y + 0.008, z + 0.011), "screen", bevel=0))
        for s in (1, -1):
            g.add(lathe([(0, 0.014), (0.016, 0.012), (0.016, 0)], 10, "chrome", axis="z"), Matrix.Translation((w * 0.38 * s, y, z + 0.01)))
            for k in range(3):
                g.add(box((w * 0.36, 0.007, 0.012), (w * 0.26 * s, y + 0.06 + k * 0.014, z), "gloss", bevel=0))
        for k in range(3):
            g.add(lathe([(0, 0.016), (0.014, 0.014), (0.014, 0)], 8, "plastic", axis="z"), Matrix.Translation(((k - 1) * w * 0.3, y - 0.065, z)))
    if floor:
        y, z = floor
        for dx, wd in ((-0.13, 0.05), (0.0, 0.06), (0.12, 0.045)):
            g.add(box((wd, 0.075, 0.012), (pod[0] + dx, y, z), "rubber", bevel=0.003, rot=(-30, 0, 0)))
            g.add(tube([(pod[0] + dx, y, z - 0.01), (pod[0] + dx, y + 0.16, z - 0.09)], 0.008, "steel", segs=4))
    car.put("body", g)


def mirror_in(at, w=0.22):
    g = tube([(at[0], at[1] + 0.05, at[2] - 0.05), at], 0.007, "plastic", segs=5)
    g.add(box((w, 0.06, 0.025), at, "plastic", bevel=0.01, rot=(8, 0, 0)))
    g.add(box((w * 0.9, 0.046, 0.004), (at[0], at[1] - 0.002, at[2] + 0.014), "chrome", bevel=0, rot=(8, 0, 0)))
    return g


def visors(y, z, w, x):
    g = Geo()
    g.both(box((w, 0.014, 0.15), (x, y, z), "interior2", bevel=0.006, rot=(-12, 0, 0)))
    return g


def belt(low, top, z):
    """Cinto recolhido na coluna direita: `low` e `top` = (x, y)."""
    dx, dy = top[0] - low[0], top[1] - low[1]
    g = box((0.008, math.hypot(dx, dy), 0.045), ((low[0] + top[0]) / 2, (low[1] + top[1]) / 2, z), "belt", bevel=0, rot=(0, 0, -math.degrees(math.atan2(dx, dy))))
    g.add(box((0.02, 0.05, 0.05), (low[0] + dx * 0.35, low[1] + dy * 0.35, z), "chrome", bevel=0.005))
    g.add(box((0.03, 0.05, 0.06), (top[0], top[1], z), "plastic", bevel=0.01))
    return g


def wiper(skin, frame, u0, v0, u1, v1, r=0.007):
    """Braço em cotovelo e palheta encostada no vidro."""
    def on(u, v, h):
        p, n = skin.cast(frame, u, v)
        return p + n * h
    a, b = on(u0, v0, 0.02), on(u1, v1, 0.02)
    mid = on((u0 + u1) / 2, (v0 + v1) / 2, 0.026)
    g = lathe([(-0.012, r * 2.2), (0.012, r * 1.8), (0.012, 0)], 8, "plastic", axis="y")
    g = _at(g, a)
    g.add(tube([a, mid, b], r, "plastic", segs=5))
    k = 0.42
    g.add(tube([on(u1 - (u1 - u0) * k, v1 - (v1 - v0) * k * 0.55, 0.008), on(u1, v1, 0.008), on(u1 + (u1 - u0) * k * 0.7, v1 + (v1 - v0) * k * 0.4, 0.008)], r * 0.8, "rubber", segs=4))
    return g


def handle(skin, frame, u, v, w=0.15, h=0.034, mat="chrome", cup=True):
    """Maçaneta de verdade: concha escura, puxador e miolo da chave."""
    from carkit import patch
    g = Geo()
    if cup:
        g.add(patch(skin, frame, ellipse(u, v, w * 0.42, h * 0.95, n=14), "gloss", offset=0.003, rim=0, step=0.2))
    a, _ = skin.cast(frame, u - w / 2, v)
    b, _ = skin.cast(frame, u + w / 2, v)
    d = frame.d
    g.add(tube([a, a + d * 0.022 + (b - a) * 0.12, b + d * 0.022 - (b - a) * 0.12, b], h * 0.36, mat, segs=6))
    c, n = skin.cast(frame, u - w * 0.72, v)
    g.add(prism(ellipse(0, 0, 0.012, n=8), Frame(c, n), 0, 0.005, "chrome"))
    return g


def word(text, frame, w, h, mat, lift=0.002, slant=0.0):
    """Letreiro plano centrado no quadro."""
    g = Geo()
    n = len(text)
    for i, ch in enumerate(text):
        for poly in glyph(ch) if ch != " " else ():
            g.add(decal([(((i + px * 0.74 + 0.13) / n - 0.5) * w + (py - 0.5) * h * slant, (py - 0.5) * h) for px, py in poly], frame, lift, mat))
    return g


def fuel_door(skin, frame, u, v, r=0.075):
    from carkit import patch
    sq = lambda k: rounded([(u - k, v - k), (u + k, v - k), (u + k, v + k), (u - k, v + k)], k * 0.35, 3)
    g = patch(skin, frame, sq(r), "gloss", offset=0.002, rim=0, step=0.2)
    return g.add(patch(skin, frame, sq(r - 0.006), "paint", offset=0.0035, rim=0, step=0.2))
