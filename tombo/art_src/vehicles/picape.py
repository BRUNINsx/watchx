"""Jegue 4x4: picape quadradona de cabine simples, santantônio e pneu de barro."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carkit import *          # noqa: F401,F403,E402
from carparts import *        # noqa: F401,F403,E402
from cardetail import *       # noqa: F401,F403,E402
from carexport import Car     # noqa: E402

car = Car("picape")
P = car.phys
AF, AR, WR = P["axle_front"], P["axle_rear"], P["wheel_radius"]

F = 3
plan = [(0, -2.45), (0.42, -2.44), (0.76, -2.38), (0.905, -2.15), (0.93, -1.85), (0.935, -1.55), (0.93, -1.1), (0.92, -0.6),
        (0.92, -0.1), (0.92, 0.4), (0.925, 0.9), (0.935, 1.55), (0.93, 2.05), (0.905, 2.4), (0.78, 2.51), (0.42, 2.535), (0, 2.54)]
N = len(plan)
front = lambda c: 1.0 if c < F else (0.5 if c == F else 0.0)
rear = lambda c: 1.0 if c > N - 1 - F else (0.5 if c == N - 1 - F else 0.0)
top = lambda c: curve([(-2.45, 1.07), (-1.5, 1.13), (-0.8, 1.16), (0, 1.16), (2.5, 1.16)], plan[c][1])
low = lambda c: 0.46 + 0.02 * front(c) + 0.06 * rear(c)
rows = [
    (0.05, low),
    (0.012, lambda c: low(c) + 0.09),
    (0.0, lambda c: lerp(low(c), top(c), 0.45)),
    (0.0, lambda c: lerp(low(c), top(c), 0.74)),
    (lambda c: 0.014 + 0.02 * front(c), lambda c: top(c) - 0.05),
    (lambda c: 0.075 + 0.05 * front(c), top),
]
bulge = lambda xn: 0.035 * (1 - min(1.0, max(0.0, (xn - 0.38) / 0.16)) ** 2 * (3 - 2 * min(1.0, max(0.0, (xn - 0.38) / 0.16))))
body = shell(columns(plan, rows), F, lambda xn, z, e: e + 0.022 * (1 - xn ** 2) + (bulge(xn) if z < -0.8 else 0), crease_rows={3: 0.35, 4: 0.3})

base = [(0, -0.93), (0.42, -0.915), (0.72, -0.86), (0.85, -0.68), (0.86, -0.3), (0.86, 0.1), (0.86, 0.45), (0.83, 0.72), (0.7, 0.8), (0.4, 0.815), (0, 0.82)]
roof = [(0, -0.42), (0.36, -0.41), (0.58, -0.37), (0.685, -0.22), (0.7, 0.0), (0.7, 0.2), (0.7, 0.42), (0.67, 0.6), (0.57, 0.68), (0.34, 0.7), (0, 0.7)]
levels = [(1.05, 0.0, 0), (1.2, 0.14, 0.008), (1.5, 0.55, 0.012), (1.725, 0.93, 0.008), (1.785, 1.0, -0.03)]
cols = [[(lerp(b[0], r[0], t) + (o if b[0] > 0.6 else 0), y, lerp(b[1], r[1], t)) for y, t, o in levels] for b, r in zip(base, roof)]
cabin = shell(cols, 3, lambda xn, z, e: e + 0.045 * (1 - xn ** 2))

R, ACY = 0.5, WR + 0.035
low_p = Panel(body)
for z in (AF, AR):
    for fr, s in ((RIGHT, 1), (LEFT, -1)):
        low_p.cut(ellipse(-z * s, ACY, R, n=30), fr, "arch", facing=0.0)
low_p.remove("arch")
for name, poly in (("cabhole", [(-0.76, 0.62), (-0.76, -0.76), (0.76, -0.76), (0.76, 0.62)]),
                   ("bedhole", rounded([(-0.735, -0.92), (-0.735, -2.44), (0.735, -2.44), (0.735, -0.92)], 0.02, 2))):
    low_p.cut(poly, TOP, name, facing=0.3)
    low_p.remove(name)
low_p.cut(rounded([(-0.75, 2.33), (-0.77, 0.9), (0.77, 0.9), (0.75, 2.33)], [0.06, 0.02, 0.02, 0.06]), TOP, "hood", facing=0.4)
low_p.cut([(-0.76, 0.65), (0.76, 0.65), (0.77, 0.9), (-0.77, 0.9)], TOP, "cowl", facing=0.6)
dz0, dz1 = -0.66, 0.6
door = rounded([(dz0, 0.56), (dz1, 0.56), (dz1, 1.4), (dz0, 1.4)], [0.06, 0.06, 0, 0])
low_p.cut([(-u, v) for u, v in door], RIGHT, "door_r", facing=0.2)
low_p.cut(door, LEFT, "door_l", facing=0.2)
low_p.cut([(-3, 0), (AF - R * 0.98, 0), (AF - R * 0.98, 0.715), (-3, 0.715)], LEFT, "bumper_f", facing=None)
low_p.cut([(AR + R * 0.98, 0), (3, 0), (3, 0.665), (AR + R * 0.98, 0.665)], LEFT, "bumper_r", facing=None)
low_p.cut([(-0.735, 0.68), (0.735, 0.68), (0.735, 1.4), (-0.735, 1.4)], REAR, "trunk", facing=None, only=lambda c: c.z > 2.42)

up_p = Panel(cabin)
up_p.cut(rounded([(-0.735, 1.185), (0.735, 1.185), (0.605, 1.71), (-0.605, 1.71)], [0.05, 0.05, 0.06, 0.06]), FRONT, "glass_front", facing=0.15)
up_p.cut(rounded([(-0.62, 1.21), (0.62, 1.21), (0.55, 1.66), (-0.55, 1.66)], 0.05), REAR, "glass_rear", facing=0.15)
side = rounded([(-0.655, 1.185), (0.565, 1.185), (0.525, 1.715), (-0.31, 1.715)], [0.03, 0.05, 0.05, 0.08])
up_p.cut(side, LEFT, "glass_l", facing=0.2)
up_p.cut([(-u, v) for u, v in side], RIGHT, "glass_r", facing=0.2)

car.put("body", low_p.piece("body", lip=0.03))
car.put("body", low_p.piece("cowl", lip=0.0, gap=0.0, mat="plastic"))
car.put("body", up_p.piece("body", lip=0.018, lip_mat="gloss"))
HINGE = {"hood": (0, 1.17, -0.9), "door_l": (-0.9, 0.9, dz0), "door_r": (0.9, 0.9, dz0), "trunk": (0, 0.68, 2.5),
         "bumper_f": (0, 0.6, -2.3), "bumper_r": (0, 0.58, 2.4)}
for name in HINGE:
    m = "plastic" if name.startswith("bumper") else "paint"
    car.put(name, low_p.piece(name, lip=0.035, mat=m), HINGE[name])
for pane in ("glass_front", "glass_rear", "glass_l", "glass_r"):
    car.put(pane, up_p.piece(pane, gap=0.001, lip=0.0, mat="glass"))

# --- Frente
sz = lambda u, v: body.cast(FRONT, u, v)[0].z
grille = rounded([(-0.8, 0.745), (0.8, 0.745), (0.8, 1.005), (-0.8, 1.005)], 0.04)
car.put("body", patch(body, FRONT, grille, "gloss", offset=0.006, step=0.14))
for i in range(4):
    y = 0.785 + i * 0.06
    car.put("body", tube([(u, y, sz(-u, y) - 0.014) for u in (-0.45, -0.22, 0, 0.22, 0.45)], 0.011, "paint", segs=4))
badge = Frame((0, 0.875, sz(0, 0.875) - 0.03), (0, 0, -1))
car.put("body", prism(ellipse(0, 0, 0.1, n=20), badge, -0.03, 0.0, "chrome", bevel=0.008))
car.put("body", target(FlatSkin(badge), badge, 0, 0, 0.082, offset=0.002))
for s in (1, -1):
    lamp = rounded([(0.5 * s, 0.775), (0.72 * s, 0.775), (0.72 * s, 0.975), (0.5 * s, 0.975)], 0.03)
    car.put("body", patch(body, FRONT, [(u * 1.0, v) for u, v in lamp], "lampcup", offset=0.012, step=0.12))
    car.put("body", patch(body, FRONT, ellipse(0.61 * s, 0.875, 0.078, n=16), "head", offset=0.018, dome=0.02, rim=0.006, step=0.07))
    f = Frame((0, 0, 0), (s, 0, -1.3))
    c = f.to2(Vector((0.855 * s, 0.875, -2.28)))
    car.put("body", patch(body, f, rounded([(c[0] - 0.05, 0.78), (c[0] + 0.05, 0.78), (c[0] + 0.05, 0.97), (c[0] - 0.05, 0.97)], 0.02), "amber", offset=0.008))
    hook = [(0.42 * s, 0.56, -2.4), (0.42 * s, 0.56, -2.56), (0.42 * s, 0.49, -2.56), (0.42 * s, 0.48, -2.42)]
    car.put("bumper_f", tube(hook, 0.02, "red", segs=6))
bar = [(-0.62, 0.55, -2.44), (-0.6, 0.78, -2.53), (-0.42, 0.93, -2.55), (0.42, 0.93, -2.55), (0.6, 0.78, -2.53), (0.62, 0.55, -2.44)]
car.put("bumper_f", tube(bar, 0.032, "black", segs=6))
car.put("bumper_f", tube([(-0.6, 0.7, -2.5), (0.6, 0.7, -2.5)], 0.026, "black", segs=6))
car.put("bumper_f", plate(Frame((0, 0.585, sz(0, 0.585) - 0.006), (0, 0, -1)), 0.42, 0.13))

# --- Traseira e caçamba
rz = lambda u, v: body.cast(REAR, u, v)[0].z
for s in (1, -1):
    f = Frame((0, 0, 0), (0.35 * s, 0, 1))
    c = f.to2(Vector((0.835 * s, 0.9, 2.45)))
    r4 = lambda y0, y1, m: car.put("body", lens_bar(body, f, rounded([(c[0] - 0.045, y0), (c[0] + 0.045, y0), (c[0] + 0.045, y1), (c[0] - 0.045, y1)], 0.012, 2), m))
    r4(0.9, 1.05, "tail")
    r4(0.82, 0.885, "amber")
    r4(0.74, 0.805, "rev")
car.put("trunk", box((0.2, 0.045, 0.03), (0, 1.03, rz(0, 1.03) + 0.004), "plastic", bevel=0.01))
FR = Frame((0, 0.88, rz(0, 0.88) + 0.004), (0, 0, 1))
for i, ch in enumerate("TOMBO"):
    for poly in glyph(ch):
        car.put("trunk", decal([((i - 2.36 + x * 0.72) * 0.2, (y - 0.5) * 0.17) for x, y in poly], FR, 0.002, "accent"))
car.put("trunk", box((1.42, 0.42, 0.03), (0, 0.92, 2.47), "under", bevel=0))
car.put("bumper_r", plate(Frame((0, 0.585, rz(0, 0.585) + 0.004), (0, 0, 1)), 0.42, 0.13))
bed = tub(-0.735, 0.735, 0.72, 1.15, 0.9, 2.45, "plastic", open_back=True)
car.put("body", bed)
for i in range(7):
    car.put("body", box((0.09, 0.02, 1.5), (-0.6 + i * 0.2, 0.728, 1.68), "rubber", bevel=0))
car.parts["body"][0].both(box((0.2, 0.24, 0.9), (0.66, 0.82, AR), "plastic", bevel=0.04))
# Santantônio com faróis de milha
hoop = [(-0.66, 1.1, 0.98), (-0.62, 1.7, 0.95), (-0.52, 1.84, 0.94), (0.52, 1.84, 0.94), (0.62, 1.7, 0.95), (0.66, 1.1, 0.98)]
car.put("body", tube(hoop, 0.035, "black", segs=6))
car.parts["body"][0].both(tube([(0.6, 1.74, 0.95), (0.66, 1.16, 1.75)], 0.028, "black", segs=6))
for x in (-0.36, -0.12, 0.12, 0.36):
    car.put("body", round_lamp((x, 1.93, 0.9), (0, 0, -1), 0.075, bezel="black", pod="black", depth=0.07, segs=10))
# Estepe deitado e galão na caçamba
spare = tyre(0.36, 0.22, 0.24, segs=14)
spare.add(lathe([(0.02, 0.24), (0.05, 0.12), (0.05, 0.0)], 12, "steel"))
car.parts["body"][0].add(spare, Matrix.Translation((0.22, 0.86, 1.95)) @ Matrix.Rotation(math.pi / 2, 4, "Z"))
car.put("body", box((0.16, 0.36, 0.3), (-0.52, 0.92, 1.14), "red", bevel=0.03))
car.put("body", box((0.06, 0.05, 0.06), (-0.52, 1.12, 1.06), "black", bevel=0.01))

# --- Lateral
for s, fr, tag in ((1, RIGHT, "r"), (-1, LEFT, "l")):
    x = lambda y, z: body.cast(fr, -z * s, y)[0].x
    car.put("door_" + tag, handle(body, fr, -0.47 * s, 1.045, w=0.17, h=0.04, mat="plastic"))
    car.put("door_" + tag, target(body, fr, 0.03 * s, 0.85, 0.15))
    m = mirror((abs(x(1.13, -0.5)) - 0.03, 1.15, -0.5), "plastic", size=(0.2, 0.2, 0.09), arm=0.08)
    car.put("mirror_" + tag, m if s > 0 else m.mirrored(), (0.98 * s, 1.2, -0.5))
    car.put("door_" + tag, box((0.03, 0.55, 1.16), (0.82 * s, 0.84, -0.03), "interior", bevel=0.01))
    car.put("door_" + tag, box((0.012, 0.18, 0.8), (0.8 * s, 0.93, -0.02), "seat", bevel=0))
    car.put("door_" + tag, box((0.07, 0.04, 0.36), (0.785 * s, 0.84, 0.06), "interior2", bevel=0.012))
    for a, b, who in ((-1.98, dz0 - 0.012, "body"), (dz0 + 0.012, dz1 - 0.012, "door_" + tag), (dz1 + 0.012, 2.28, "body")):
        car.put(who, patch(body, fr, [(-a * s, 0.94), (-b * s, 0.94), (-b * s, 0.985), (-a * s, 0.985)], "accent", offset=0.004, rim=0, step=0.13))
for z in (AF, AR):
    car.parts["body"][0].both(arch_flare(body, z, ACY, R, 0.085, 0.045, "plastic", segs=15))
    car.parts["body"][0].both(well(body, z, ACY, R + 0.004, 0.52, segs=10))
car.parts["body"][0].both(tube([(0.9, 0.44, -0.92), (0.98, 0.4, -0.8), (0.98, 0.4, 0.8), (0.9, 0.44, 0.92)], 0.035, "black", segs=6))
car.parts["body"][0].both(box((0.3, 0.26, 0.015), (0.8, 0.42, AR + R + 0.03), "rubber", bevel=0))
# Snorkel do lado direito
snk = [(0.96, 1.05, -1.2), (0.97, 1.16, -0.98), (0.93, 1.3, -0.84), (0.76, 1.78, -0.42), (0.75, 1.9, -0.4)]
car.put("body", tube(snk, 0.032, "plastic", segs=6))
car.put("body", box((0.1, 0.12, 0.09), (0.75, 1.95, -0.42), "plastic", bevel=0.02))
for x0 in (-0.1, 0.46):
    car.put("body", wiper(cabin, FRONT, -x0, 1.2, -(x0 - 0.36), 1.33, r=0.008))
car.put("body", fuel_door(body, LEFT, 1.12, 1.04, 0.08))
# Nome no para-lama, dos dois lados
for s, fr in ((1, RIGHT), (-1, LEFT)):
    p, n = body.cast(fr, 0.98 * s, 1.065)
    car.put("body", word("4X4", Frame(p + n * 0.003, n), 0.2, 0.07, "chrome"))

# --- Chassi e interior
g = Geo()
g.both(box((0.1, 0.14, 4.5), (0.42, 0.47, 0.0), "chassis", bevel=0.01))
g.add(box((1.6, 0.05, 1.75), (0, 0.55, 0.05), "under", bevel=0))
for z in (AF, AR):
    g.add(tube([(-0.68, WR, z), (0.68, WR, z)], 0.045, "chassis", segs=7))
    g.add(diff(z, WR, 1.15))
    g.add(suspension(car, z, 0.86, inner=0.42))
g.add(driveshaft(-0.5, AF + 0.16, 0.45, WR, 0.028))
g.add(driveshaft(0.1, AR - 0.16, 0.45, WR, 0.034))
g.add(box((0.3, 0.2, 0.62), (0, 0.46, -0.2), "chassis", bevel=0.05))
g.add(tank((-0.62, 0.47, 0.62), (0.34, 0.2, 0.8)))
for z in (-2.05, -0.75, 0.9, 2.2):
    g.add(box((0.84, 0.09, 0.08), (0, 0.47, z), "chassis", bevel=0.01))
g.add(exhaust([(0.26, 0.6, -1.5), (0.28, 0.42, -1.1), (0.27, 0.41, 0.5), (0.3, 0.42, 1.0), (0.32, 0.6, 1.5), (0.6, 0.52, 2.2), (0.66, 0.49, 2.58)], 0.032, (0.27, 0.41, 0.35), (0.66, 0.49, 2.64), (0.12, 0.55)))
g.add(box((1.6, 0.6, 0.06), (0, 0.85, -0.74), "interior", bevel=0.01))
g.add(box((1.6, 0.2, 0.3), (0, 1.1, -0.6), "interior", bevel=0.05))
g.add(box((0.42, 0.1, 0.18), (-0.42, 1.21, -0.56), "interior2", bevel=0.03))
g.add(tube([(0.0, 0.6, -0.35), (0.02, 0.96, -0.3)], 0.013, "chrome", segs=6))
g.add(box((1.5, 0.6, 0.06), (0, 0.88, 0.7), "interior", bevel=0.01))
car.put("body", g)
cockpit(car, r=0.19, dash_z=-0.62, seat_w=0.5, tall=0.58)
car.put("body", box((1.3, 0.05, 1.3), (0, 0.6, -1.6), "under", bevel=0))
car.put("body", Geo().add(engine_four("yellow"), Matrix.Translation((0, 0.99, -1.55)) @ euler(y=90) @ Matrix.Diagonal((1.3, 1.15, 1.25, 1))))
car.put("body", bay(0.68, 1.06, -2.16, -0.95, AF, rad_h=0.4, rad_y=-0.02))
# Cabine
dash_kit(car, (-0.42, 1.21, -0.468), 0.042, centre=(1.07, -0.447), w=0.34, floor=(0.7, -0.66))
car.put("body", mirror_in((0, 1.69, -0.14)))
car.put("body", visors(1.73, -0.1, 0.46, 0.34))
car.parts["body"][0].both(belt((0.82, 0.7), (0.69, 1.6), 0.6))

# --- Rodas
W = P["wheel_width"]
rr, h = WR * 0.55, W / 2
wheel = tyre(WR * 0.965, W, rr, segs=20, lugs=11)
wheel.add(lathe([(-h * 0.8, rr), (h * 0.4, rr * 0.86)], 18, "rim_dark"))
wheel.add(lathe([(h * 0.4, rr * 0.86), (h * 0.82, rr * 0.94), (h * 0.95, rr * 1.02), (h * 0.8, rr * 1.06)], 20, "rim", angle=50))
for i in range(6):
    a = math.tau * i / 6
    pts = [polar(rr * 0.24, a - 0.6), polar(rr * 0.92, a - 0.24), polar(rr * 0.95, a), polar(rr * 0.92, a + 0.24), polar(rr * 0.24, a + 0.6)]
    wheel.add(spoke(pts, h * 0.2, h * 0.68, "rim", bevel=0.012))
wheel.add(lathe([(h * 0.6, rr * 0.34), (h * 0.95, rr * 0.28), (h * 1.05, rr * 0.18), (h * 1.05, 0)], 12, "black", angle=50))
wheel.add(letters("TOMBO", lerp(rr, WR, 0.42), h + 0.002, WR * 0.13))
car.put("wheel", wheel)
car.put("hub", hub(rr * 0.76, 0.0, "yellow"))
car.export()
