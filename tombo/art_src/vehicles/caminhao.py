"""Trovão 7500: cavalo de cabine avançada com baú do Instituto."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carkit import *          # noqa: F401,F403,E402
from carparts import *        # noqa: F401,F403,E402
from cardetail import *       # noqa: F401,F403,E402
from carexport import Car     # noqa: E402

car = Car("caminhao")
P = car.phys
AF, AR, WR = P["axle_front"], P["axle_rear"], P["wheel_radius"]

# --- Cabine
F = 3
plan = [(0, -3.3), (0.56, -3.285), (0.95, -3.2), (1.12, -2.97), (1.15, -2.6), (1.15, -2.1), (1.15, -1.72), (1.12, -1.5), (0.95, -1.42), (0.56, -1.41), (0, -1.41)]
N = len(plan)
front = lambda c: 1.0 if c < F else (0.5 if c == F else 0.0)
rows = [
    (lambda c: 0.05, 0.5),
    (0.005, 0.62),
    (0.0, 0.92),
    (lambda c: 0.012 + 0.012 * front(c), 1.26),
    (lambda c: 0.03 + 0.03 * front(c), 1.5),
    (lambda c: 0.09 + 0.05 * front(c), 1.62),
]
body = shell(columns(plan, rows), F, lambda xn, z, e: e + 0.01 * (1 - xn ** 2))
base = [(0, -3.25), (0.52, -3.235), (0.9, -3.15), (1.07, -2.92), (1.095, -2.6), (1.095, -2.1), (1.095, -1.74), (1.07, -1.53), (0.92, -1.45), (0.54, -1.44), (0, -1.44)]
roof = [(0, -2.88), (0.48, -2.87), (0.8, -2.82), (0.95, -2.66), (0.975, -2.42), (0.975, -2.06), (0.975, -1.8), (0.95, -1.6), (0.82, -1.53), (0.5, -1.52), (0, -1.52)]
levels = [(1.48, 0.0, 0), (1.66, 0.1, 0.004), (2.1, 0.5, 0.012), (2.5, 0.92, 0.006), (2.6, 1.0, -0.05)]
cols = [[(lerp(b[0], r[0], t) + (o if b[0] > 0.8 else 0), y, lerp(b[1], r[1], t)) for y, t, o in levels] for b, r in zip(base, roof)]
cabin = shell(cols, 3, lambda xn, z, e: e + 0.06 * (1 - xn ** 2))

R, ACY = 0.6, WR + 0.03
low_p = Panel(body)
for fr, s in ((RIGHT, 1), (LEFT, -1)):
    low_p.cut(ellipse(-AF * s, ACY, R, n=32), fr, "arch", facing=0.1, only=lambda c: abs(c.x) > 0.8)
low_p.remove("arch")
low_p.cut([(-0.98, 3.12), (-0.98, 1.5), (0.98, 1.5), (0.98, 3.12)], TOP, "hole", facing=0.4)
low_p.remove("hole")
low_p.cut(rounded([(-0.82, 0.98), (0.82, 0.98), (0.84, 1.565), (-0.84, 1.565)], 0.06), FRONT, "hood", facing=0.2)
dz0, dz1 = -2.86, -1.72
door = rounded([(dz0, 0.6), (dz1, 0.6), (dz1, 1.9), (dz0, 1.9)], [0.05, 0.05, 0, 0])
low_p.cut([(-u, v) for u, v in door], RIGHT, "door_r", facing=0.2)
low_p.cut(door, LEFT, "door_l", facing=0.2)
low_p.cut([(-4, 0), (AF - R * 0.98, 0), (AF - R * 0.98, 0.88), (-4, 0.88)], LEFT, "bumper_f", facing=None)

up_p = Panel(cabin)
up_p.cut(rounded([(-0.985, 1.7), (0.985, 1.7), (0.86, 2.42), (-0.86, 2.42)], 0.08), FRONT, "glass_front", facing=0.2)
side = rounded([(-2.88, 1.7), (-1.8, 1.7), (-1.8, 2.42), (-2.62, 2.42)], [0.05, 0.06, 0.06, 0.1])
up_p.cut(side, LEFT, "glass_l", facing=0.2)
up_p.cut([(-u, v) for u, v in side], RIGHT, "glass_r", facing=0.2)
up_p.cut(rounded([(-0.6, 1.8), (0.6, 1.8), (0.58, 2.3), (-0.58, 2.3)], 0.06), REAR, "glass_rear", facing=0.2)

car.put("body", low_p.piece("body", lip=0.035))
car.put("body", up_p.piece("body", lip=0.022, lip_mat="gloss"))
HINGE = {"hood": (0, 1.56, -3.24), "door_l": (-1.13, 1.1, dz0), "door_r": (1.13, 1.1, dz0), "bumper_f": (0, 0.7, -3.1)}
for name in HINGE:
    car.put(name, low_p.piece(name, lip=0.035, mat="accent" if name == "bumper_f" else "paint"), HINGE[name])
for pane in ("glass_front", "glass_l", "glass_r", "glass_rear"):
    car.put(pane, up_p.piece(pane, gap=0.001, lip=0.0, mat="glass"))

# --- Frente
sz = lambda u, v: body.cast(FRONT, u, v)[0].z
grille = rounded([(-0.72, 1.06), (0.72, 1.06), (0.76, 1.42), (-0.76, 1.42)], 0.05)
car.put("hood", patch(body, FRONT, grille, "gloss", offset=0.006, step=0.18))
for i in range(5):
    y = 1.1 + i * 0.07
    car.put("hood", tube([(u, y, sz(-u, y) - 0.016) for u in (-0.7, -0.35, 0, 0.35, 0.7)], 0.014, "chrome", segs=4))
badge = Frame((0, 1.24, sz(0, 1.24) - 0.045), (0, 0, -1))
car.put("hood", prism(ellipse(0, 0, 0.15, n=20), badge, -0.04, 0.0, "chrome", bevel=0.01))
car.put("hood", target(FlatSkin(badge), badge, 0, 0, 0.125, offset=0.002))
for s in (1, -1):
    lamp = rounded([(0.6 * s, 0.62), (0.98 * s, 0.62), (0.98 * s, 0.82), (0.6 * s, 0.82)], 0.04)
    car.put("bumper_f", patch(body, FRONT, lamp, "gloss", offset=0.006, step=0.12))
    for x in (0.7, 0.87):
        car.put("bumper_f", patch(body, FRONT, ellipse(x * s, 0.72, 0.068, n=14), "head", offset=0.012, dome=0.02, rim=0.005, step=0.07))
    f = Frame((0, 0, 0), (1.3 * s, 0, -1))
    c = f.to2(Vector((1.07 * s, 0.72, -3.05)))
    car.put("bumper_f", patch(body, f, rounded([(c[0] - 0.06, 0.64), (c[0] + 0.06, 0.64), (c[0] + 0.06, 0.8), (c[0] - 0.06, 0.8)], 0.02), "amber", offset=0.008))
    c = f.to2(Vector((1.07 * s, 1.4, -3.05)))
    car.put("body", patch(body, f, rounded([(c[0] - 0.05, 1.3), (c[0] + 0.05, 1.3), (c[0] + 0.05, 1.45), (c[0] - 0.05, 1.45)], 0.02), "amber", offset=0.008))
slot = rounded([(-0.5, 0.55), (0.5, 0.55), (0.5, 0.62), (-0.5, 0.62)], 0.02)
car.put("bumper_f", patch(body, FRONT, slot, "gloss", offset=0.006, step=0.2))
car.put("bumper_f", plate(Frame((0, 0.75, sz(0, 0.75) - 0.006), (0, 0, -1)), 0.46, 0.14))
# Quebra-sol, luzes do teto e defletor
visor = [cabin.cast(FRONT, -x, 2.47)[0] for x in (-0.8, -0.4, 0, 0.4, 0.8)]
for a, b in zip(visor, visor[1:]):
    car.put("body", prism([(a.x, -a.z - 0.02), (b.x, -b.z - 0.02), (b.x, -b.z + 0.2), (a.x, -a.z + 0.2)], TOP, 2.44, 2.462, "gloss"))
for x in (-0.6, -0.3, 0, 0.3, 0.6):
    p = cabin.cast(TOP, x, 2.68)[0]
    car.put("body", box((0.11, 0.05, 0.07), (x, p.y + 0.02, -2.68), "amber", bevel=0.015))
defl = [(-2.62, 2.6), (-2.0, 3.0), (-1.62, 3.12), (-1.62, 2.6)]
car.put("body", prism(defl, LEFT, -0.86, 0.86, "accent", bevel=0.05))
for x0 in (-0.35, 0.05, 0.5):
    car.put("body", wiper(cabin, FRONT, -x0, 1.72, -(x0 - 0.42), 1.86, r=0.01))
p, n = body.cast(FRONT, 0, 0.88)
car.put("bumper_f", word("TROVAO", Frame(p + n * 0.006, n), 0.62, 0.055, "black", lift=0.004))

# --- Lateral da cabine
for s, fr, tag in ((1, RIGHT, "r"), (-1, LEFT, "l")):
    car.put("door_" + tag, box((0.035, 0.04, 0.18), (1.155 * s, 1.36, -1.86), "chrome", bevel=0.01))
    car.put("door_" + tag, box((0.008, 0.1, 0.24), (1.142 * s, 1.36, -1.86), "gloss", bevel=0))
    car.put("door_" + tag, box((0.012, 0.3, 0.8), (1.028 * s, 1.36, -2.26), "seat", bevel=0))
    car.put("door_" + tag, box((0.08, 0.05, 0.4), (1.0 * s, 1.3, -2.2), "interior2", bevel=0.012))
    car.put("body", tube([(1.15 * s, 1.2, -1.56), (1.2 * s, 1.24, -1.56), (1.2 * s, 1.95, -1.6), (1.12 * s, 2.0, -1.6)], 0.016, "chrome", segs=6))
    car.put("door_" + tag, target(body, fr, 2.3 * s, 1.32, 0.13))
    g = Geo()
    g.add(tube([(1.09, 2.3, -2.72), (1.3, 2.32, -2.9), (1.3, 1.72, -2.92), (1.12, 1.66, -2.84)], 0.018, "black", segs=6))
    g.add(box((0.24, 0.42, 0.1), (1.32, 2.06, -2.93), "plastic", bevel=0.03))
    g.add(box((0.2, 0.36, 0.012), (1.32, 2.06, -2.876), "chrome", bevel=0.004))
    car.put("mirror_" + tag, g if s > 0 else g.mirrored(), (1.3 * s, 2.06, -2.9))
    car.put("door_" + tag, box((0.04, 0.86, 1.0), (1.05 * s, 1.18, -2.28), "interior", bevel=0.01))
step = Geo()
step.add(box((0.2, 0.05, 0.34), (1.06, 0.44, -2.9), "steel", bevel=0.01))
car.parts["body"][0].both(step)
car.parts["body"][0].both(arch_flare(body, AF, ACY, R, 0.07, 0.03, "plastic", segs=18, a0=0, a1=180))
car.parts["body"][0].both(well(body, AF, ACY, R + 0.004, 0.62))

# --- Baú: laterais com nervuras, cantoneiras e a marca do Instituto
Z0, Z1, Y0, Y1, HX = -1.28, 3.62, 1.02, 3.2, 1.2
L, H, CZ, CY = Z1 - Z0, Y1 - Y0, (Z0 + Z1) / 2, (Y0 + Y1) / 2
g = Geo()
for s in (1, -1):
    g.add(slab((0.05, H, L), ((HX - 0.025) * s, CY, CZ), "box", cell=0.62))
g.add(slab((HX * 2 - 0.1, 0.05, L), (0, Y1 - 0.025, CZ), "box", cell=0.8))
g.add(slab((HX * 2 - 0.1, H, 0.05), (0, CY, Z0 + 0.025), "box", cell=0.8))
g.add(box((HX * 2 - 0.1, 0.06, L), (0, Y0 + 0.03, CZ), "wood", bevel=0))
for s in (1, -1):
    for y in (Y0 + 0.05, Y1 - 0.04):
        g.add(box((0.07, 0.11, L + 0.03), (HX * s, y, CZ), "steel", bevel=0.015))
    for z in (Z0, Z1 - 0.01):
        g.add(box((0.08, H, 0.08), (HX * s - 0.01 * s, CY, z), "steel", bevel=0.015))
g.add(box((HX * 2, 0.1, 0.08), (0, Y1 - 0.04, Z0), "steel", bevel=0.015))
g.add(box((HX * 2, 0.12, 0.09), (0, Y1 - 0.05, Z1 - 0.02), "steel", bevel=0.015))
g.add(box((HX * 2, 0.12, 0.09), (0, Y0 + 0.05, Z1 - 0.02), "steel", bevel=0.015))
for s, fr in ((1, RIGHT), (-1, LEFT)):
    side = Frame((HX * s, 0, 0), (s, 0, 0))
    flat = FlatSkin(side)
    zc = lambda z: -z * s
    g.add(decal([(zc(Z0 + 0.05), 1.14), (zc(Z1 - 0.06), 1.14), (zc(Z1 - 0.06), 1.42), (zc(Z0 + 0.05), 1.42)], side, 0.003, "paint"))
    n = 9
    for i in range(n):
        a = Z0 + 0.05 + (L - 0.2) * i / n
        w = (L - 0.2) / n
        g.add(decal([(zc(a), 1.42), (zc(a + w * 0.5), 1.42), (zc(a + w), 1.58), (zc(a + w * 0.5), 1.58)], side, 0.003, "yellow"))
        g.add(decal([(zc(a + w * 0.5), 1.42), (zc(a + w), 1.42), (zc(a + w * 1.5), 1.58), (zc(a + w), 1.58)], side, 0.003, "black"))
    tz = Z0 + 0.85 if s < 0 else Z1 - 0.95
    g.add(target(flat, side, zc(tz), 2.38, 0.55, offset=0.004, n=32, step=0.7))
    # Texto lido da esquerda para a direita dos dois lados
    x0 = zc(tz) + 0.8 if s < 0 else zc(tz) + 0.8
    for i, ch in enumerate("TOMBO"):
        for poly in glyph(ch):
            g.add(decal([(x0 + (i + x * 0.74) * 0.56, 2.08 + y * 0.6) for x, y in poly], side, 0.004, "paint"))
car.put("body", g)
for s, name in ((-1, "trunk"), (1, "trunk_r")):
    d = Geo()
    d.add(slab((HX - 0.06, H - 0.18, 0.05), ((HX / 2 - 0.02) * s, CY, Z1 + 0.012), "box", cell=0.62))
    for x in (0.14, 0.5):
        d.add(tube([(x * s, Y0 + 0.1, Z1 + 0.055), (x * s, Y1 - 0.1, Z1 + 0.055)], 0.016, "steel", segs=5))
        d.add(box((0.16, 0.03, 0.03), ((x + 0.06) * s, 1.62, Z1 + 0.07), "steel", bevel=0.005))
    bk = Frame((0, 0, Z1 + 0.038), (0, 0, 1))
    for i in range(5):
        a = i * 0.23 + 0.02
        d.add(decal([(a * s, 1.16), ((a + 0.115) * s, 1.16), ((a + 0.21) * s, 1.32), ((a + 0.095) * s, 1.32)], bk, 0.003, "red"))
    d.add(target(FlatSkin(bk), bk, 0.82 * s, 2.5, 0.24, offset=0.004, n=20, step=1.0))
    car.put(name, d, ((HX - 0.03) * s, CY, Z1))

# --- Chassi
g = Geo()
g.both(box((0.12, 0.24, 6.3), (0.42, 0.8, 0.35), "chassis", bevel=0.01))
for z in (-1.0, 0.4, 1.2, 2.7, 3.3):
    g.add(box((0.8, 0.14, 0.1), (0, 0.8, z), "under", bevel=0))
g.add(lathe([(-0.55, 0), (-0.55, 0.25), (-0.5, 0.28), (0.5, 0.28), (0.55, 0.25), (0.55, 0)], 14, "steel", axis="z"), Matrix.Translation((-0.82, 0.66, 0.05)))
g.add(box((0.5, 0.42, 0.7), (0.82, 0.68, -0.2), "plastic", bevel=0.03))
for s in (1, -1):
    for y in (0.62, 0.86):
        g.add(box((0.03, 0.09, 1.0), (1.14 * s, y, 0.72), "steel", bevel=0.005))
g.add(tube([(-0.8, WR, AF), (-0.5, WR - 0.08, AF), (0.5, WR - 0.08, AF), (0.8, WR, AF)], 0.06, "chassis", segs=6))
g.add(tube([(-0.62, WR, AR), (0.62, WR, AR)], 0.085, "chassis", segs=8))
g.add(diff(AR, WR, 1.9))
g.add(driveshaft(-1.2, 0.35, 0.7, 0.66, 0.05))
g.add(driveshaft(0.4, AR - 0.3, 0.66, WR + 0.02, 0.05))
g.add(box((0.36, 0.34, 0.8), (0, 0.72, -1.55), "chassis", bevel=0.06))
# Feixes de molas: lâminas empilhadas com grampos
for z in (AF, AR):
    for i in range(3):
        half = 0.62 - i * 0.16
        y = WR + 0.14 - i * 0.022
        leaf = Geo()
        for s in (1, -1):
            leaf.add(box((0.075, 0.017, half), (0.5, y + 0.03, z + half * 0.5 * s), "steel", bevel=0, rot=(-6 * s, 0, 0)))
        g.both(leaf)
    g.both(box((0.1, 0.16, 0.05), (0.5, WR + 0.08, z), "chassis", bevel=0.008))
# Reservatórios de ar e escape com silencioso
for z in (1.35, 2.75):
    g.add(lathe([(-0.3, 0), (-0.28, 0.08), (-0.22, 0.12), (0.22, 0.12), (0.28, 0.08), (0.3, 0)], 10, "chrome", axis="z"), Matrix.Translation((0, 0.72, z + 0.2)))
g.add(exhaust([(0.3, 0.75, -2.5), (0.62, 0.6, -1.4), (0.62, 0.52, -0.95), (0.66, 0.5, 0.7), (0.98, 0.5, 0.98)], 0.045, (0.64, 0.51, -0.62), None, (0.15, 0.5)))
g.add(lathe([(-0.02, 0.046), (0.1, 0.05), (0.1, 0.04), (0.0, 0.036), (0.0, 0)], 10, ["chrome", "chrome", "black", "black"]), Matrix.Translation((1.0, 0.5, 0.98)))
g.both(box((0.62, 0.45, 0.02), (0.84, 0.55, AR + 0.68), "rubber", bevel=0))
g.both(box((0.66, 0.03, 1.2), (0.84, 1.0, AR), "plastic", bevel=0.01))
g.add(box((2.1, 0.08, 1.75), (0, 0.62, -2.3), "under", bevel=0))
car.put("body", g)
b = Geo()
b.add(box((2.3, 0.16, 0.12), (0, 0.62, 3.56), "accent", bevel=0.02))
b.both(box((0.08, 0.3, 0.08), (0.5, 0.78, 3.5), "steel", bevel=0))
for s in (1, -1):
    b.add(box((0.46, 0.13, 0.05), (0.86 * s, 0.83, 3.6), "plastic", bevel=0.01))
    b.add(box((0.18, 0.09, 0.03), (0.98 * s, 0.83, 3.635), "tail", bevel=0.01))
    b.add(box((0.1, 0.09, 0.03), (0.83 * s, 0.83, 3.635), "amber", bevel=0.01))
    b.add(box((0.09, 0.09, 0.03), (0.72 * s, 0.83, 3.635), "rev", bevel=0.01))
    for i in range(3):
        f2 = Frame((0, 0.62, 3.622), (0, 0, 1))
        a = 0.3 + i * 0.28
        b.add(decal([(a * s, -0.06), ((a + 0.14) * s, -0.06), ((a + 0.22) * s, 0.06), ((a + 0.08) * s, 0.06)], f2, 0.002, "red"))
b.add(plate(Frame((0, 0.83, 3.6), (0, 0, 1)), 0.46, 0.14))
b.add(box((0.3, 0.025, 0.03), (0, 0.94, 3.6), "stop", bevel=0.005))
car.put("bumper_r", b, (0, 0.72, 3.55))

# --- Interior
g = Geo()
g.add(box((2.0, 0.06, 1.7), (0, 0.98, -2.28), "interior", bevel=0))
g.add(box((1.96, 0.3, 0.38), (0, 1.52, -2.98), "interior", bevel=0.06))
g.add(box((0.5, 0.12, 0.2), (-0.6, 1.7, -2.9), "interior2", bevel=0.03))
g.add(box((0.56, 0.34, 0.8), (0, 1.15, -2.3), "interior", bevel=0.05))
g.add(tube([(0.02, 1.3, -2.45), (0.0, 1.66, -2.52)], 0.013, "chrome", segs=6))
g.add(lathe([(0, 0), (0.015, 0.03), (0.055, 0.03), (0.07, 0)], 10, "black", axis="y"), Matrix.Translation((0, 1.65, -2.52)))
g.add(box((1.9, 0.8, 0.05), (0, 1.4, -1.52), "interior", bevel=0))
g.add(engine_four("yellow"), Matrix.Translation((0, 1.12, -2.72)) @ Matrix.Diagonal((1.7, 1.5, 1.2, 1)))
g.add(box((1.3, 0.5, 0.05), (0, 1.12, -3.09), "engine", bevel=0.01))
car.put("body", g)
dash_kit(car, (-0.6, 1.71, -2.795), 0.052, centre=(1.5, -2.785), w=0.42, floor=(1.12, -2.94))
car.put("body", visors(2.42, -2.72, 0.7, 0.45))
car.parts["body"][0].both(belt((1.03, 1.35), (0.94, 2.2), -1.72))
cockpit(car, r=0.23, dash_z=-2.86, seat_w=0.54, tall=0.62)

# --- Rodas: dianteira convexa; traseira dupla e côncava
W = P["wheel_width"]
rr, h = WR * 0.6, W / 2
nuts = lambda g, r, x, n=8: [g.add(prism(ellipse(r * math.cos(math.tau * i / n), r * math.sin(math.tau * i / n), 0.018, n=5), RIGHT, x, x + 0.03, "chrome")) for i in range(n)]
wheel = tyre(WR, W, rr, segs=22)
wheel.add(lathe([(-h * 0.8, rr), (h * 0.35, rr * 0.88), (h * 0.8, rr * 0.93), (h * 0.95, rr * 1.0), (h * 0.8, rr * 1.04)], 20, ["rim_dark", "rim", "rim", "rim"], angle=50))
wheel.add(lathe([(h * 0.35, rr * 0.9), (h * 0.7, rr * 0.7), (h * 0.86, rr * 0.52), (h * 0.84, rr * 0.3)], 20, "rim", angle=50))
wheel.add(lathe([(h * 0.84, rr * 0.32), (h * 1.12, rr * 0.28), (h * 1.2, rr * 0.2), (h * 1.2, 0)], 14, "chrome", angle=50))
for i in range(8):
    a = math.tau * i / 8
    wheel.add(decal(ellipse(rr * 0.74 * math.cos(a), rr * 0.74 * math.sin(a), rr * 0.075, n=8), RIGHT, h * 0.7, "black"))
nuts(wheel, rr * 0.42, h * 0.84)
wheel.add(letters("TOMBO", lerp(rr, WR, 0.5), h + 0.001, WR * 0.13))
car.put("wheel", wheel)
car.put("hub", hub(rr * 0.8, 0.0, drum=True))
rear = Geo().add(tyre(WR, W * 0.92, rr, segs=22), Matrix.Translation((W * 0.52, 0, 0)))
rear.add(tyre(WR, W * 0.92, rr, segs=22), Matrix.Translation((-W * 0.52, 0, 0)))
x1 = W * 0.98
rear.add(lathe([(-0.02, rr * 0.9), (x1 - 0.02, rr * 0.94), (x1, rr * 1.0), (x1 - 0.02, rr * 1.04)], 20, "rim", angle=50))
m = Geo().add(lathe([(0.0, rr * 0.92), (-0.02, rr * 0.6), (0.0, rr * 0.4)], 20, "rim", angle=50), Matrix.Translation((0.03, 0, 0)))
rear.add(m)
rear.add(lathe([(0.0, rr * 0.42), (0.16, rr * 0.36), (0.2, rr * 0.26), (0.2, 0)], 14, "steel", angle=50))
nuts(rear, rr * 0.52, 0.02)
car.put("wheel_rear", rear)
car.export()
