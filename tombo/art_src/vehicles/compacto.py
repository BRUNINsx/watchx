"""Compacto Pipoca: hatch de duas portas, simpático, teto claro e farol redondo."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carkit import *          # noqa: F401,F403,E402
from carparts import *        # noqa: F401,F403,E402
from cardetail import *       # noqa: F401,F403,E402
from carexport import Car     # noqa: E402

car = Car("compacto")
P = car.phys
AF, AR, WR = P["axle_front"], P["axle_rear"], P["wheel_radius"]

# --- Superfícies ---------------------------------------------------------------
F = 3
plan = [(0, -1.78), (0.36, -1.755), (0.62, -1.66), (0.785, -1.43), (0.835, -1.16), (0.83, -0.86), (0.815, -0.5),
        (0.815, -0.1), (0.82, 0.3), (0.83, 0.7), (0.845, 1.16), (0.80, 1.45), (0.66, 1.69), (0.38, 1.79), (0, 1.81)]
N = len(plan)
front = lambda c: 1.0 if c < F else (0.5 if c == F else 0.0)
rear = lambda c: 1.0 if c > N - 1 - F else (0.5 if c == N - 1 - F else 0.0)
top = lambda c: curve([(-1.8, 0.735), (-1.4, 0.79), (-0.86, 0.9), (0, 0.94), (1.2, 0.96), (1.8, 0.95)], plan[c][1])
low = lambda c: 0.2 + 0.03 * front(c) + 0.05 * rear(c)
rows = [
    (lambda c: 0.07 + 0.03 * front(c) + 0.02 * rear(c), low),
    (lambda c: 0.012, lambda c: low(c) + 0.1),
    (lambda c: 0.0, lambda c: lerp(low(c), top(c), 0.44)),
    (lambda c: 0.016 + 0.035 * front(c), lambda c: lerp(low(c), top(c), 0.72)),
    (lambda c: 0.035 + 0.07 * front(c), lambda c: lerp(low(c), top(c), 0.9)),
    (lambda c: 0.1 + 0.16 * front(c) + 0.02 * rear(c), top),
]
body = shell(columns(plan, rows), F,
             lambda xn, z, e: e + curve([(-1.7, 0.03), (-0.9, 0.055), (0, 0.02), (1.7, 0.02)], z) * (1 - xn ** 2.4))

base = [(0, -1.06), (0.34, -1.03), (0.6, -0.93), (0.735, -0.66), (0.745, -0.2), (0.745, 0.3), (0.74, 0.8), (0.72, 1.2),
        (0.64, 1.5), (0.4, 1.63), (0, 1.66)]
roof = [(0, -0.3), (0.26, -0.28), (0.44, -0.22), (0.545, -0.04), (0.565, 0.2), (0.57, 0.5), (0.565, 0.8), (0.55, 1.05),
        (0.46, 1.25), (0.28, 1.33), (0, 1.35)]
levels = [(0.82, 0.0, 0), (0.98, 0.2, 0.012), (1.2, 0.56, 0.02), (1.37, 0.88, 0.012), (1.425, 1.0, -0.035)]
cols = []
for c in range(len(base)):
    col = []
    for y, t, out in levels:
        x, z = lerp(base[c][0], roof[c][0], t), lerp(base[c][1], roof[c][1], t)
        col.append((x + (out if x > 0.5 else 0), y - (0.012 if c in (0, 1, len(base) - 1) else 0) * t, z))
    cols.append(col)
cabin = shell(cols, 3, lambda xn, z, e: e + 0.045 * (1 - xn ** 2) + curve([(-0.3, 0.0), (0.4, 0.02), (1.3, 0.0)], z))

# --- Cortes --------------------------------------------------------------------
R = 0.355
low_p = Panel(body)
for z in (AF, AR):
    for fr, s in ((RIGHT, 1), (LEFT, -1)):
        low_p.cut(ellipse(-z * s, WR + 0.015, R, n=30), fr, "arch", facing=0.0)
low_p.remove("arch")
low_p.cut([(-0.68, -1.5), (0.68, -1.5), (0.68, 0.8), (-0.68, 0.8)], TOP, "cabinhole", facing=0.3)
low_p.remove("cabinhole")
low_p.cut([(-0.64, 0.8), (0.64, 0.8), (0.655, 0.97), (-0.655, 0.97)], TOP, "cowl", facing=0.6)
hood = rounded([(-0.55, 1.63), (-0.655, 0.97), (0.655, 0.97), (0.55, 1.63)], [0.12, 0.03, 0.03, 0.12])
low_p.cut(hood, TOP, "hood", facing=0.35)
door_z0, door_z1 = -0.7, 0.46
door = rounded([(door_z0 + 0.03, 0.29), (door_z1, 0.29), (door_z1 + 0.03, 1.2), (door_z0 - 0.02, 1.2)], [0.09, 0.09, 0, 0])
low_p.cut([(-u, v) for u, v in door], RIGHT, "door_r", facing=0.2)
low_p.cut(door, LEFT, "door_l", facing=0.2)
bz = AF - R * 0.985
low_p.cut([(-3, 0), (bz, 0), (bz + 0.01, 0.5), (-3, 0.525)], LEFT, "bumper_f", facing=None)
bz = AR + R * 0.985
low_p.cut([(bz, 0), (3, 0), (3, 0.56), (bz - 0.01, 0.53)], LEFT, "bumper_r", facing=None)
hatch = rounded([(-0.53, 0.575), (0.53, 0.575), (0.6, 0.97), (0.44, 1.41), (-0.44, 1.41), (-0.6, 0.97)], [0.07, 0.07, 0.05, 0.06, 0.06, 0.05])
low_p.cut(hatch, REAR, "trunk", facing=0.2)

up_p = Panel(cabin)
wind = rounded([(-0.625, 0.945), (0.625, 0.945), (0.455, 1.372), (-0.455, 1.372)], [0.05, 0.05, 0.07, 0.07])
up_p.cut(wind, FRONT, "glass_front", facing=0.15)
back = rounded([(-0.49, 1.03), (0.49, 1.03), (0.4, 1.345), (-0.4, 1.345)], [0.06] * 4)
up_p.cut(back, REAR, "glass_rear", facing=0.15)
up_p.cut(hatch, REAR, "trunk", facing=0.15)
side1 = rounded([(-0.705, 0.965), (0.4, 0.965), (0.4, 1.375), (-0.17, 1.375)], [0.03, 0.045, 0.045, 0.12])
side2 = rounded([(0.47, 0.965), (1.22, 0.985), (1.07, 1.365), (0.47, 1.375)], [0.045, 0.09, 0.09, 0.045])
for fr, s, tag in ((LEFT, 1, "l"), (RIGHT, -1, "r")):
    up_p.cut([(u * s, v) for u, v in side1], fr, "glass_" + tag, facing=0.2)
    up_p.cut([(u * s, v) for u, v in side2], fr, "glass_%s2" % tag, facing=0.2)
up_p.cut([(-1, 1.383), (2, 1.383), (2, 2), (-1, 2)], LEFT, "roof", facing=None)

car.put("body", low_p.piece("body", lip=0.03))
car.put("body", low_p.piece("cowl", lip=0.0, gap=0.0, mat="plastic"))
car.put("body", up_p.piece("body", lip=0.018, lip_mat="gloss"))
car.put("body", up_p.piece("roof", lip=0.0, gap=0.0, mat="accent"))
HINGE = {"hood": (0, 0.95, -0.97), "door_l": (-0.8, 0.6, door_z0), "door_r": (0.8, 0.6, door_z0),
         "trunk": (0, 1.42, 1.28), "bumper_f": (0, 0.36, -1.6), "bumper_r": (0, 0.36, 1.62)}
for name in ("hood", "door_l", "door_r", "bumper_f", "bumper_r", "trunk"):
    car.put(name, low_p.piece(name, lip=0.035), HINGE[name])
car.put("trunk", up_p.piece("trunk", lip=0.018, lip_mat="gloss"))
for pane in ("glass_front", "glass_rear", "glass_l", "glass_r", "glass_l2", "glass_r2"):
    car.put(pane, up_p.piece(pane, gap=0.001, lip=0.0, mat="glass"))

# --- Frente --------------------------------------------------------------------
for s in (1, -1):
    p, n = body.cast(FRONT, -0.545 * s, 0.655)
    car.put("body", round_lamp(p + n * 0.012, (n + Vector((0, 0, -0.7))).normalized(), 0.108))
grille = rounded([(-0.36, 0.585), (0.36, 0.585), (0.385, 0.675), (-0.385, 0.675)], 0.035)
car.put("body", patch(body, FRONT, grille, "gloss", offset=0.004))
for i in range(3):
    y = 0.605 + i * 0.024
    pts = [body.cast(FRONT, u, y)[0] + Vector((0, 0, -0.008)) for u in (-0.36, -0.18, 0, 0.18, 0.36)]
    car.put("body", tube(pts, 0.005, "chrome", segs=5))
badge = Frame(body.cast(FRONT, 0, 0.63)[0] + Vector((0, 0, -0.014)), body.cast(FRONT, 0, 0.63)[1])
car.put("body", target(FlatSkin(badge), badge, 0, 0, 0.052, offset=0.004))
intake = rounded([(-0.42, 0.285), (0.42, 0.285), (0.47, 0.375), (-0.47, 0.375)], 0.03)
car.put("bumper_f", patch(body, FRONT, intake, "plastic", offset=0.004))
band = rounded([(-0.79, 0.41), (0.79, 0.41), (0.79, 0.468), (-0.79, 0.468)], 0.02)
for sgn, fr, who in ((1, FRONT, "bumper_f"), (1, REAR, "bumper_r")):
    car.put(who, patch(body, fr, [(u * 0.93, v) for u, v in band], "plastic", offset=0.012, rim=0.02))
for s in (1, -1):
    car.put("bumper_f", patch(body, FRONT, ellipse(0.6 * s, 0.33, 0.045, n=14), "amber", offset=0.008, rim=0.01))
p, n = body.cast(FRONT, 0, 0.385)
car.put("bumper_f", plate(Frame((0, 0.345, p.z - 0.012), (0, 0.05, -1)), 0.36, 0.12))

# --- Traseira ------------------------------------------------------------------
for s in (1, -1):
    f = Frame((0, 0, 0), (0.42 * s, 0, 1))
    c = f.to2(Vector((0.685 * s, 0.78, 1.62)))
    pts = rounded([(c[0] - 0.075, 0.62), (c[0] + 0.075, 0.62), (c[0] + 0.07, 0.9), (c[0] - 0.065, 0.9)], 0.055)
    car.put("body", lens_bar(body, f, pts, "tail"))
    car.put("body", patch(body, f, ellipse(c[0], 0.71, 0.036, n=14), "rev", offset=0.022, rim=0.012))
    car.put("body", patch(body, f, ellipse(c[0], 0.8, 0.036, n=14), "amber", offset=0.022, rim=0.012))
p, n = body.cast(REAR, 0, 0.72)
car.put("trunk", plate(Frame((0, 0.7, p.z + 0.004), n), 0.4, 0.13))
car.put("trunk", box((0.3, 0.03, 0.03), (0, 0.8, body.cast(REAR, 0, 0.8)[0].z + 0.008), "chrome", bevel=0.01))
car.put("trunk", patch(cabin, REAR, rounded([(-0.12, 1.36), (0.12, 1.36), (0.12, 1.383), (-0.12, 1.383)], 0.008, 2), "stop", offset=0.006))
car.put("trunk", tube([(0, 1.05, cabin.cast(REAR, 0, 1.05)[0].z + 0.012), (0.2, 1.1, cabin.cast(REAR, 0.2, 1.1)[0].z + 0.014)], 0.007, "plastic", segs=5))
car.put("body", exhaust([(0.05, 0.42, -1.45), (0.05, 0.2, -1.3), (0.06, 0.185, -0.7), (0.14, 0.185, 0.7), (0.4, 0.2, 1.2)], 0.024, (0.42, 0.215, 1.45), (0.42, 0.215, 1.83)))
car.put("trunk", word("PIPOCA", Frame((-0.33, 0.86, body.cast(REAR, -0.33, 0.86)[0].z + 0.004), body.cast(REAR, -0.33, 0.86)[1]), 0.24, 0.034, "chrome"))
for s in (1, -1):
    car.put("bumper_r", patch(body, REAR, rounded([(0.44 * s, 0.35), (0.62 * s, 0.35), (0.62 * s, 0.385), (0.44 * s, 0.385)], 0.01, 2), "stop", offset=0.006))

# --- Lateral -------------------------------------------------------------------
for s, fr, tag in ((1, RIGHT, "r"), (-1, LEFT, "l")):
    x = lambda y, z: body.cast(fr, -z * s, y)[0].x
    car.put("door_" + tag, handle(body, fr, -0.32 * s, 0.8))
    # Friso cromado na base dos vidros
    for z0, z1, who in ((door_z0 + 0.05, door_z1 - 0.02, "door_" + tag), (door_z1 + 0.03, 1.36, "body")):
        pts = [body.cast(fr, -lerp(z0, z1, i / 5) * s, 0.885)[0] + fr.d * 0.004 for i in range(6)]
        car.put(who, tube(pts, 0.006, "chrome", segs=5))
    trim = rounded([(-door_z0 - 0.03, 0.475), (-door_z1 + 0.015, 0.475), (-door_z1 + 0.015, 0.515), (-door_z0 - 0.03, 0.515)], 0.012, 2)
    car.put("door_" + tag, patch(body, fr, [(u * s, v) for u, v in trim], "plastic", offset=0.01))
    car.put("door_" + tag, target(body, fr, 0.12 * s, 0.665, 0.115))
    m = mirror((x(0.93, -0.55) - 0.02, 0.945, -0.53), "accent") if s > 0 else mirror((-x(0.93, -0.55) - 0.02, 0.945, -0.53), "accent").mirrored()
    car.put("mirror_" + tag, m, (0.88 * s, 0.97, -0.53))
for z in (AF, AR):
    fl = arch_flare(body, z, WR + 0.015, R, 0.05, 0.018, "plastic")
    car.parts["body"][0].both(fl)
    car.parts["body"][0].both(well(body, z, WR + 0.015, R + 0.004, 0.5))
car.parts["body"][0].both(box((0.07, 0.07, 1.42), (0.755, 0.215, 0.0), "plastic", bevel=0.02))
# Limpadores e antena
for x0 in (-0.08, 0.42):
    car.put("body", wiper(cabin, FRONT, -x0, 0.955, -(x0 - 0.33), 1.06))
car.put("body", fuel_door(body, RIGHT, -1.02, 0.8, 0.07))
car.put("body", tube([(0.3, 1.47, 1.1), (0.31, 1.72, 1.24)], 0.004, "plastic", segs=5))

# --- Interior ------------------------------------------------------------------
fl = Geo()
fl.add(box((1.36, 0.05, 3.1), (0, 0.24, 0.0), "under", bevel=0))
fl.add(box((1.3, 0.5, 0.06), (0, 0.6, -0.78), "interior", bevel=0.01))
fl.both(box((0.04, 0.42, 0.98), (0.7, 0.68, 0.99), "interior", bevel=0.01))
# Caixa dos pés: esconde os sapatos de quem olha pelo arco da roda.
fl.add(box((1.17, 0.36, 0.03), (0, 0.37, -0.88), "interior", bevel=0))
fl.both(box((0.03, 0.36, 0.3), (0.6, 0.37, -0.74), "interior", bevel=0))
fl.add(box((1.34, 0.16, 0.3), (0, 0.87, -0.66), "interior", bevel=0.05, rot=(-6, 0, 0)))
fl.add(box((0.4, 0.09, 0.16), (-0.36, 0.955, -0.62), "interior2", bevel=0.03))
fl.add(box((0.2, 0.2, 0.7), (0, 0.4, -0.1), "interior", bevel=0.03))
fl.add(tube([(0.0, 0.48, -0.2), (0.0, 0.62, -0.24)], 0.012, "chrome", segs=6))
fl.add(lathe([(0, 0.0), (0.015, 0.025), (0.05, 0.025), (0.065, 0)], 10, "yellow", axis="y"), Matrix.Translation((0, 0.61, -0.24)))
fl.add(box((1.24, 0.03, 0.42), (0, 0.93, 1.32), "interior", bevel=0.01))
car.put("body", fl)
car.put("body", box((1.12, 0.15, 0.42), (0, 0.42, 0.72), "seat", bevel=0.04))
car.put("body", box((1.12, 0.52, 0.12), (0, 0.7, 0.98), "seat", bevel=0.04, rot=(14, 0, 0)))
cockpit(car, r=0.17, dash_z=-0.62, seat_w=0.46, tall=0.6)
# Cofre do motor e fundo do porta-malas, para quando as tampas voarem
car.put("body", box((1.0, 0.05, 0.75), (0, 0.42, -1.25), "under", bevel=0))
car.put("body", Geo().add(engine_four("red"), Matrix.Translation((0.04, 0.68, -1.22))))
car.put("body", bay(0.6, 0.76, -1.52, -0.92, AF, rad_h=0.24, rad_y=-0.09))
# Por baixo
car.put("body", suspension(car, AF, 0.6))
car.put("body", suspension(car, AR, 0.56))
car.put("body", tank((-0.2, 0.2, 0.72), (0.6, 0.12, 0.42)))
car.put("body", ribs((0.28, 0.58), 0.205, -0.75, 0.9))
car.put("body", box((0.5, 0.05, 0.4), (0, 0.24, -1.2), "chassis", bevel=0.015))
car.put("body", box((1.16, 0.02, 0.76), (0, 0.585, 1.3), "interior", bevel=0))
# Cabine
dash_kit(car, (-0.36, 0.955, -0.535), 0.034, centre=(0.83, -0.5), w=0.3, floor=(0.36, -0.72))
car.put("body", mirror_in((0, 1.325, -0.16)))
car.put("body", visors(1.375, -0.12, 0.4, 0.27))
car.parts["body"][0].both(belt((0.7, 0.42), (0.575, 1.25), 0.47))
for s, tag in ((1, "r"), (-1, "l")):
    car.put("door_" + tag, box((0.03, 0.56, 1.08), (0.735 * s, 0.61, -0.12), "interior", bevel=0.01))
    car.put("door_" + tag, box((0.012, 0.2, 0.72), (0.714 * s, 0.68, -0.08), "seat", bevel=0))
    car.put("door_" + tag, box((0.06, 0.035, 0.34), (0.7 * s, 0.62, 0.02), "interior2", bevel=0.012))
    car.put("door_" + tag, tube([(0.71 * s, 0.76, -0.42), (0.685 * s, 0.76, -0.4), (0.685 * s, 0.76, -0.3), (0.71 * s, 0.76, -0.28)], 0.007, "chrome", segs=5))

# --- Rodas ---------------------------------------------------------------------
W = P["wheel_width"]
rr = WR * 0.64
wheel = tyre(WR, W, rr)
h = W / 2
wheel.add(lathe([(-h * 0.8, rr), (-h * 0.7, rr * 0.9), (h * 0.3, rr * 0.86)], 20, "rim_dark"))
wheel.add(lathe([(h * 0.3, rr * 0.86), (h * 0.78, rr * 0.93), (h * 0.9, rr), (h * 0.8, rr * 1.03)], 20, "chrome", angle=50))
wheel.add(lathe([(h * 0.42, rr * 0.88), (h * 0.62, rr * 0.72), (h * 0.66, rr * 0.5), (h * 0.52, rr * 0.36)], 20, "rim", angle=50))
wheel.add(lathe([(h * 0.52, rr * 0.37), (h * 0.86, rr * 0.3), (h * 0.98, rr * 0.14), (h * 1.0, 0)], 14, "chrome", angle=50))
for i in range(8):
    a = math.tau * i / 8
    wheel.add(decal(ellipse(rr * 0.71 * math.cos(a), rr * 0.71 * math.sin(a), rr * 0.085, n=8), RIGHT, h * 0.645, "black"))
wheel.add(decal(ellipse(0, 0, rr * 0.88, n=16), RIGHT, h * 0.36, "rim_dark"))
wheel.add(letters("TOMBO", lerp(rr, WR, 0.52), h + 0.001, WR * 0.15))
car.put("wheel", wheel)
car.put("hub", hub(rr * 0.72, -0.005))
car.export()
