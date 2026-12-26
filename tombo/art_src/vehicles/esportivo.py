"""Raio GT: cupê de motor central, baixo e largo, faixas e aerofólio."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carkit import *          # noqa: F401,F403,E402
from carparts import *        # noqa: F401,F403,E402
from cardetail import *       # noqa: F401,F403,E402
from carexport import Car     # noqa: E402

car = Car("esportivo")
P = car.phys
AF, AR, WR = P["axle_front"], P["axle_rear"], P["wheel_radius"]

F = 3
plan = [(0, -2.23), (0.46, -2.17), (0.8, -1.98), (0.945, -1.66), (0.97, -1.32), (0.955, -0.92), (0.915, -0.5), (0.9, 0.0),
        (0.925, 0.45), (0.975, 0.9), (0.995, 1.32), (0.975, 1.75), (0.87, 2.06), (0.5, 2.18), (0, 2.21)]
N = len(plan)
front = lambda c: 1.0 if c < F else (0.6 if c == F else 0.0)
rear = lambda c: 1.0 if c > N - 1 - F else (0.5 if c == N - 1 - F else 0.0)
top = lambda c: curve([(-2.23, 0.47), (-1.9, 0.56), (-1.6, 0.74), (-1.28, 0.815), (-0.8, 0.77), (-0.2, 0.755), (0.5, 0.79),
                       (1.0, 0.87), (1.4, 0.9), (2.0, 0.87), (2.21, 0.86)], plan[c][1])
low = lambda c: 0.135 + 0.02 * front(c) + 0.05 * rear(c)
side_waist = lambda c: curve([(-1.6, 0.0), (-0.6, 0.035), (0.1, 0.05), (0.7, 0.03), (1.2, 0.0)], plan[c][1])
rows = [
    (lambda c: 0.05 + 0.02 * front(c), low),
    (0.0, lambda c: low(c) + 0.075),
    (lambda c: side_waist(c) + 0.01 * front(c), lambda c: lerp(low(c), top(c), 0.48)),
    (lambda c: 0.0 + 0.05 * front(c) + 0.02 * rear(c), lambda c: lerp(low(c), top(c), 0.76)),
    (lambda c: 0.045 + 0.09 * front(c) + 0.02 * rear(c), lambda c: lerp(low(c), top(c), 0.94)),
    (lambda c: 0.13 + 0.17 * front(c) + 0.05 * rear(c), top),
]


def deck(xn, z, e):
    dip = curve([(-2.2, 0.02), (-1.65, -0.04), (-1.28, -0.095), (-0.85, -0.01), (0.4, 0.02), (1.2, -0.035), (2.2, 0.01)], z)
    return e + dip * (1 - xn ** 3)


body = shell(columns(plan, rows), F, deck, crease_rows={3: 0.3})

base = [(0, -1.12), (0.36, -1.08), (0.62, -0.95), (0.74, -0.66), (0.755, -0.25), (0.755, 0.15), (0.745, 0.55), (0.71, 1.0), (0.6, 1.5), (0.36, 1.72), (0, 1.78)]
roof = [(0, -0.16), (0.27, -0.15), (0.43, -0.11), (0.505, 0.0), (0.52, 0.14), (0.52, 0.28), (0.51, 0.42), (0.49, 0.55), (0.42, 0.66), (0.26, 0.71), (0, 0.72)]
levels = [(0.68, 0.0, 0), (0.8, 0.17, 0.012), (0.98, 0.56, 0.022), (1.1, 0.88, 0.012), (1.14, 1.0, -0.035)]
cols = [[(lerp(b[0], r[0], t) + (o if b[0] > 0.5 else 0), y + (0.018 if (y > 0.9 and b[0] < 0.4) else 0), lerp(b[1], r[1], t)) for y, t, o in levels] for b, r in zip(base, roof)]
cabin = shell(cols, 3, lambda xn, z, e: e + 0.028 * (1 - xn ** 2))

R, ACY = 0.378, WR + 0.008
low_p = Panel(body)
for z in (AF, AR):
    for fr, s in ((RIGHT, 1), (LEFT, -1)):
        low_p.cut(ellipse(-z * s, ACY, R, n=32), fr, "arch", facing=0.1, only=lambda c: abs(c.x) > 0.7)
low_p.remove("arch")
low_p.cut([(-0.67, 0.9), (0.67, 0.9), (0.67, -0.75), (0.47, -1.42), (-0.47, -1.42), (-0.67, -0.75)], TOP, "cabinhole", facing=0.3)
low_p.remove("cabinhole")
low_p.cut(rounded([(-0.5, 1.98), (-0.64, 1.03), (0.64, 1.03), (0.5, 1.98)], [0.16, 0.05, 0.05, 0.16]), TOP, "hood", facing=0.35)
dz0, dz1 = -0.72, 0.5
door = rounded([(dz0 + 0.05, 0.215), (dz1 - 0.05, 0.215), (dz1 + 0.08, 1.0), (dz0 - 0.03, 1.0)], [0.08, 0.1, 0, 0])
low_p.cut([(-u, v) for u, v in door], RIGHT, "door_r", facing=0.15)
low_p.cut(door, LEFT, "door_l", facing=0.15)
low_p.cut([(-3, 0), (AF - R * 0.985, 0), (AF - R * 0.985, 0.47), (-2.2, 0.385), (-3, 0.385)], LEFT, "bumper_f", facing=None)
low_p.cut([(AR + R * 0.985, 0), (3, 0), (3, 0.56), (AR + R * 0.985, 0.56)], LEFT, "bumper_r", facing=None)

up_p = Panel(cabin)
wind = rounded([(-0.63, 0.785), (0.63, 0.785), (0.415, 1.115), (-0.415, 1.115)], [0.06, 0.06, 0.06, 0.06])
up_p.cut(wind, FRONT, "glass_front", facing=0.12)
side = rounded([(-0.72, 0.79), (0.56, 0.81), (0.47, 1.095), (-0.07, 1.095)], [0.02, 0.08, 0.06, 0.08])
up_p.cut(side, LEFT, "glass_l", facing=0.2)
up_p.cut([(-u, v) for u, v in side], RIGHT, "glass_r", facing=0.2)
up_p.cut(rounded([(-0.36, -0.79), (0.36, -0.79), (0.42, -1.52), (-0.42, -1.52)][::-1], 0.05), TOP, "engine_lid", facing=0.1)

car.put("body", low_p.piece("body", lip=0.03))
car.put("body", up_p.piece("body", lip=0.016, lip_mat="gloss"))
HINGE = {"hood": (0, 0.79, -1.04), "door_l": (-0.92, 0.5, dz0), "door_r": (0.92, 0.5, dz0),
         "bumper_f": (0, 0.27, -2.0), "bumper_r": (0, 0.36, 2.0)}
for name in HINGE:
    car.put(name, low_p.piece(name, lip=0.03), HINGE[name])
car.put("trunk", up_p.piece("engine_lid", lip=0.02, mat="gloss"), (0, 1.12, 0.8))
for pane in ("glass_front", "glass_l", "glass_r"):
    car.put(pane, up_p.piece(pane, gap=0.001, lip=0.0, mat="glass"))
# Aletas da tampa do motor
for i in range(5):
    z = 0.92 + i * 0.125
    y = cabin.cast(TOP, 0, -z)[0].y + 0.012
    car.put("trunk", box((0.72 + i * 0.012, 0.012, 0.07), (0, y, z), "plastic", bevel=0, rot=(-14, 0, 0)))

# --- Faixas
for x0, x1 in ((-0.21, -0.045), (0.045, 0.21)):
    car.put("hood", patch(body, TOP, [(x0, 1.05), (x1, 1.05), (x1 * 0.86, 1.95), (x0 * 0.86, 1.95)], "accent", offset=0.0045, rim=0, step=0.11))
    car.put("body", patch(cabin, TOP, [(x0, 0.12), (x1, 0.12), (x1, -0.72), (x0, -0.72)], "accent", offset=0.0035, rim=0, step=0.14))
    car.put("body", patch(body, TOP, [(x0, -1.8), (x1, -1.8), (x1, -2.12), (x0, -2.12)], "accent", offset=0.006, rim=0, step=0.08))

# --- Frente: farol afilado, bocas de ar e lâmina
for s in (1, -1):
    f = Frame((0, 0, 0), (0.62 * s, 0.35, -1))
    q = lambda x, y, z: f.to2(Vector((x * s, y, z)))
    lamp = rounded([q(0.47, 0.5, -2.02), q(0.86, 0.555, -1.72), q(0.86, 0.64, -1.68), q(0.52, 0.585, -1.94)], 0.025, 3)
    car.put("body", patch(body, f, lamp, "gloss", offset=0.007, step=0.05))
    bar = rounded([q(0.52, 0.522, -1.99), q(0.83, 0.57, -1.735), q(0.83, 0.6, -1.72), q(0.54, 0.55, -1.96)], 0.01, 2)
    car.put("body", patch(body, f, bar, "head", offset=0.012, dome=0.008, step=0.07))
    m = rounded([(0.36 * s, 0.185), (0.8 * s, 0.2), (0.83 * s, 0.345), (0.45 * s, 0.33)], 0.035)
    car.put("bumper_f", patch(body, FRONT, m, "gloss", offset=0.007, step=0.06))
    pts = [body.cast(FRONT, x * s, y)[0] + Vector((0, 0, -0.012)) for x, y in ((0.42, 0.265), (0.6, 0.27), (0.78, 0.275))]
    car.put("bumper_f", tube(pts, 0.008, "plastic", segs=5))
mouth = rounded([(-0.3, 0.175), (0.3, 0.175), (0.34, 0.3), (-0.34, 0.3)], 0.04)
car.put("bumper_f", patch(body, FRONT, mouth, "gloss", offset=0.007, step=0.065))
edge = [(-0.96, 1.7), (-0.86, 1.98), (-0.5, 2.2), (0, 2.27), (0.5, 2.2), (0.86, 1.98), (0.96, 1.7)]
for a, b in zip(edge, edge[1:]):
    car.put("bumper_f", prism([a, b, (b[0] * 0.8, b[1] - 0.14), (a[0] * 0.8, a[1] - 0.14)], TOP, 0.105, 0.125, "plastic"))
p, n = body.cast(TOP, 0, 2.06)
bd = Frame(p + n * 0.004, n, (0, 0.3, 1))
car.put("body", target(FlatSkin(bd), bd, 0, 0, 0.05, offset=0.002, n=16))
car.put("bumper_f", plate(Frame((0, 0.235, body.cast(FRONT, 0, 0.235)[0].z - 0.014), (0, 0, -1)), 0.34, 0.1))

# --- Traseira: barra de luz, difusor e quatro escapes
rz = lambda u, v: body.cast(REAR, u, v)[0].z
tail = rounded([(-0.81, 0.655), (0.81, 0.655), (0.81, 0.79), (-0.81, 0.79)], 0.04)
car.put("body", patch(body, REAR, tail, "gloss", offset=0.007, step=0.09))
pipe = lathe([(-0.12, 0.04), (0.02, 0.046), (0.02, 0.036), (-0.06, 0.034), (-0.06, 0)], 12, ["steel", "chrome", "black", "black"], axis="z", angle=50)
for s in (1, -1):
    bar = rounded([(0.12 * s, 0.735), (0.78 * s, 0.735), (0.78 * s, 0.766), (0.12 * s, 0.766)], 0.012, 2)
    car.put("body", patch(body, REAR, bar, "tail", offset=0.014, dome=0.008, step=0.08))
    car.put("bumper_r", patch(body, REAR, rounded([(0.52 * s, 0.47), (0.74 * s, 0.49), (0.74 * s, 0.525), (0.52 * s, 0.505)], 0.01, 2), "rev", offset=0.008, step=0.1))
    for x in (0.16, 0.27):
        car.put("bumper_r", Geo().add(pipe, Matrix.Translation((x * s, 0.4, rz(0, 0.4) + 0.075))))
car.put("body", patch(body, REAR, rounded([(-0.1, 0.738), (0.1, 0.738), (0.1, 0.763), (-0.1, 0.763)], 0.01, 2), "stop", offset=0.014, step=0.1))
dif = rounded([(-0.66, 0.19), (0.66, 0.19), (0.72, 0.33), (-0.72, 0.33)], 0.03)
car.put("bumper_r", patch(body, REAR, dif, "plastic", offset=0.006, step=0.12))
for i in range(5):
    x = -0.4 + i * 0.2
    car.put("bumper_r", box((0.014, 0.13, 0.3), (x, 0.215, rz(x, 0.3) - 0.08), "black", bevel=0))
car.put("bumper_r", plate(Frame((0, 0.505, rz(0, 0.505) + 0.004), (0, 0, 1)), 0.4, 0.12))
# Aerofólio
wing = Geo()
foil = [(-0.17, 0.0), (-0.1, 0.028), (0.02, 0.03), (0.15, 0.052), (0.15, 0.042), (0.0, 0.0), (-0.12, -0.008)]
wing.add(prism([(-z, y) for z, y in foil], RIGHT, -0.86, 0.86, "paint", angle=50), Matrix.Translation((0, 1.16, 1.98)))
plate_end = prism(rounded([(-0.2, -0.05), (0.2, -0.03), (0.2, 0.1), (-0.17, 0.07)], 0.03, 3), LEFT, -0.012, 0.012, "gloss")
wing.both(Geo().add(plate_end, Matrix.Translation((0.865, 1.16, 1.98))))
for s in (1, -1):
    y0 = body.cast(TOP, 0.42 * s, -1.98)[0].y - 0.01
    wing.add(prism([(1.9, y0), (2.06, y0), (2.03, 1.165), (1.93, 1.165)], LEFT, -0.012, 0.012, "gloss"), Matrix.Translation((0.42 * s, 0, 0)))
car.put("wing", wing, (0, 1.1, 1.98))

# --- Lateral
for s, fr, tag in ((1, RIGHT, "r"), (-1, LEFT, "l")):
    x = lambda y, z: body.cast(fr, -z * s, y)[0].x
    scoop = rounded([(0.62, 0.42), (0.9, 0.5), (0.9, 0.7), (0.64, 0.66)], 0.04)
    car.put("body", patch(body, fr, [(-u * s, v) for u, v in scoop], "gloss", offset=0.004, step=0.1))
    car.put("body", tube([(x(0.66, 0.64) + 0.01 * s, 0.67, 0.62), (x(0.73, 0.9) + 0.012 * s, 0.725, 0.94)], 0.016, "paint", segs=5))
    car.put("door_" + tag, handle(body, fr, -0.36 * s, 0.665, w=0.14, h=0.026, mat="gloss"))
    car.put("door_" + tag, target(body, fr, 0.1 * s, 0.5, 0.125))
    m = mirror((abs(x(0.74, -0.6)) - 0.05, 0.77, -0.6), "paint", size=(0.19, 0.095, 0.12), arm=0.09)
    car.put("mirror_" + tag, m if s > 0 else m.mirrored(), (0.95 * s, 0.82, -0.6))
    car.put("door_" + tag, box((0.03, 0.42, 1.08), (0.8 * s, 0.46, -0.12), "interior", bevel=0.01))
    car.put("door_" + tag, box((0.012, 0.13, 0.72), (0.782 * s, 0.56, -0.1), "seat", bevel=0))
    car.put("door_" + tag, box((0.06, 0.03, 0.34), (0.77 * s, 0.47, 0.0), "interior2", bevel=0.01))
for z in (AF, AR):
    car.parts["body"][0].both(arch_flare(body, z, ACY, R, 0.035, 0.012, "paint", segs=18, a0=2, a1=178))
    car.parts["body"][0].both(well(body, z, ACY, R + 0.004, 0.52))
skirt = Geo()
for a, b in ((-0.88, -0.2), (-0.2, 0.42), (0.42, 0.88)):
    xa, xb = body.cast(RIGHT, -a, 0.2)[0].x, body.cast(RIGHT, -b, 0.2)[0].x
    skirt.add(prism([(xa - 0.06, -a), (xb - 0.06, -b), (xb + 0.035, -b), (xa + 0.035, -a)], TOP, 0.12, 0.145, "plastic"))
car.parts["body"][0].both(skirt)
car.put("body", wiper(cabin, FRONT, 0.1, 0.8, 0.42, 0.94))
car.put("body", fuel_door(body, LEFT, 1.02, 0.77, 0.06))
p, n = body.cast(REAR, 0, 0.69)
car.put("body", word("RAIO GT", Frame(p + n * 0.009, n), 0.52, 0.04, "chrome", lift=0.003, slant=0.25))

# --- Interior e motor
g = Geo()
g.add(box((1.6, 0.04, 3.7), (0, 0.15, 0.0), "under", bevel=0))
g.add(box((1.42, 0.42, 0.05), (0, 0.46, -0.98), "interior", bevel=0))
g.add(box((1.2, 0.16, 0.34), (0, 0.69, -0.79), "interior", bevel=0.05, rot=(-8, 0, 0)))
g.add(box((0.36, 0.08, 0.14), (-0.38, 0.785, -0.68), "interior2", bevel=0.025))
g.add(box((0.26, 0.26, 1.1), (0, 0.3, 0.0), "interior", bevel=0.05))
g.add(tube([(0.0, 0.42, -0.12), (0.0, 0.52, -0.15)], 0.012, "chrome", segs=6))
g.add(box((1.3, 0.5, 0.05), (0, 0.58, 0.62), "interior", bevel=0))
car.put("body", g)
cockpit(car, r=0.165, dash_z=-0.62, seat_w=0.48, tall=0.56)
car.put("body", Geo().add(engine_vee("red"), Matrix.Translation((0, 0.62, 1.12))))
# Travessas do chassi por cima do motor
car.parts["body"][0].both(tube([(0.62, 0.72, 0.72), (0.3, 0.77, 1.12), (0.62, 0.7, 1.52)], 0.016, "yellow", segs=6))
car.put("body", box((1.1, 0.04, 0.9), (0, 0.32, -1.5), "under", bevel=0))
car.put("body", box((0.8, 0.16, 0.5), (0, 0.42, -1.45), "interior2", bevel=0.04))
for x in (-0.2, 0.2):
    car.put("body", box((0.05, 0.17, 0.51), (x, 0.42, -1.45), "belt", bevel=0))
# Por baixo: assoalho nervurado, transeixo, braços e escapes
car.put("body", suspension(car, AF, 0.52, inner=0.36))
car.put("body", suspension(car, AR, 0.56, inner=0.36))
car.put("body", ribs((0.3, 0.62), 0.11, -0.85, 0.85, h=0.045))
car.put("body", diff(AR, 0.2, 1.2))
car.put("body", box((0.3, 0.1, 0.46), (0, 0.16, 1.0), "chassis", bevel=0.03))
car.parts["body"][0].both(exhaust([(0.27, 0.36, 1.55), (0.24, 0.32, 1.7), (0.21, 0.36, 1.95), (0.21, 0.4, 2.05)], 0.034))
car.put("body", exhaust([(-0.4, 0.34, 1.78), (0.4, 0.34, 1.78)], 0.075))
# Cabine
dash_kit(car, (-0.38, 0.79, -0.6), 0.036, centre=(0.64, -0.6), w=0.28, floor=(0.26, -0.9))
car.put("body", mirror_in((0, 1.04, -0.12), 0.2))
car.parts["body"][0].both(belt((0.72, 0.6), (0.56, 1.02), 0.44))

# --- Rodas: cinco raios duplos com disco à mostra
W = P["wheel_width"]
rr, h = WR * 0.74, W / 2
wheel = tyre(WR, W, rr, segs=26)
wheel.add(lathe([(-h * 0.8, rr), (h * 0.0, rr * 0.92), (h * 0.5, rr * 0.9)], 22, "rim_dark"))
wheel.add(lathe([(h * 0.5, rr * 0.9), (h * 0.84, rr * 0.95), (h * 0.92, rr * 1.0), (h * 0.8, rr * 1.03)], 26, "rim", angle=50))
for i in range(5):
    for d in (-0.16, 0.16):
        a = math.tau * i / 5
        pts = [polar(rr * 0.12, a - 1.2), polar(rr * 0.94, a + d - 0.055), polar(rr * 0.94, a + d + 0.055), polar(rr * 0.12, a + 1.2)]
        wheel.add(prism(pts, RIGHT, h * 0.34, h * 0.72, "rim", bevel=0.007))
wheel.add(lathe([(h * 0.6, rr * 0.2), (h * 0.8, rr * 0.17), (h * 0.84, rr * 0.1), (h * 0.84, 0)], 12, "yellow", angle=50))
for i in range(5):
    a = math.tau * (i + 0.5) / 5
    wheel.add(prism(ellipse(rr * 0.24 * math.cos(a), rr * 0.24 * math.sin(a), 0.011, n=6), RIGHT, h * 0.6, h * 0.78, "chrome"))
wheel.add(letters("TOMBO", lerp(rr, WR, 0.46), h + 0.001, WR * 0.13, "white"))
car.put("wheel", wheel)
car.put("hub", hub(rr * 0.8, 0.0, "yellow"))
car.export()
