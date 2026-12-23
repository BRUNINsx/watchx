"""'O Último Ônibus' — teste 20 s (Cenas 1 e 2). python3 story.py r START END out.mp4 | one T out.png | sheet t1,t2,.. out.png"""
import sys, math, subprocess, os
import numpy as np
import skia
from core import *
from lucas import *
from gait import Gait, HS
from face import head_front

SC_BUS = 1.15
SEAT_Y = 548

# =============== util: luz, chuva ===============
def lamp_level(tg):
    bursts = [1.25, 3.05, 4.9, 6.7, 8.5, 12.4, 16.8]
    for b in bursts:
        d = tg - b
        if 0 <= d < 0.6:
            seq = [1, .12, .85, .08, .6, .2, 1, .15, .9, .1, 1, .35, .9, 1, 1, 1, 1, 1, 1]
            return seq[min(int(d * 30), len(seq) - 1)]
    return 0.96 + 0.04 * math.sin(tg * 41.0)

def rain(c, tg, n, span=(0, W, 0, H), ln=(14, 28), alpha=(40, 95), speed=1000, seed=0, wind=-0.12, w=1.3, color=(196, 214, 240)):
    x0, x1, y0, y1 = span
    sx, sy = x1 - x0, y1 - y0
    for i in range(n):
        u = hash01(seed * 7919 + i * 3 + 1); v = hash01(seed * 7919 + i * 3 + 2); q = hash01(seed * 7919 + i * 3 + 3)
        sp = speed * (0.75 + 0.5 * q)
        L = lerp(ln[0], ln[1], q)
        y = (v * (sy + 60) + sp * tg) % (sy + 60) + y0 - 30
        x = (u * (sx + 200) + wind * sp * tg) % (sx + 200) + x0 - 100 + wind * (y - y0)
        a = int(lerp(alpha[0], alpha[1], q))
        c.drawLine(x, y, x + wind * L, y + L, P(col(*color, a), 'stroke', w * (0.7 + 0.6 * q)))

def splashes(c, tg, y0, y1, x0, x1, n=26, seed=5, color=(190, 210, 235)):
    for i in range(n):
        per = 0.45 + 0.35 * hash01(seed + i)
        ph = (tg / per + hash01(seed * 3 + i)) % 1.0
        x = x0 + hash01(seed * 5 + i) * (x1 - x0); y = y0 + hash01(seed * 11 + i) * (y1 - y0)
        r = 3 + 16 * ph * (0.5 + (y - y0) / (y1 - y0))
        c.drawOval(skia.Rect.MakeLTRB(x - r, y - r * 0.28, x + r, y + r * 0.28), P(col(*color, int(110 * (1 - ph) ** 1.5)), 'stroke', 1.4))

def rect(c, x0, y0, x1, y1, color, r=0):
    if r:
        c.drawRoundRect(skia.Rect.MakeLTRB(x0, y0, x1, y1), r, r, P(color))
    else:
        c.drawRect(skia.Rect.MakeLTRB(x0, y0, x1, y1), P(color))

def blink_fn(t, events, dur=0.17):
    b = 0.0
    for e in events:
        d = (t - e) / dur
        if 0 <= d <= 1:
            b = max(b, 1 - abs(2 * d - 1))
    return b

def new_surface(w=W, h=H):
    return skia.Surface(w, h)

def to_img(surf):
    return surf.makeImageSnapshot()

# =============== cenário 1: ponto de ônibus ===============
_bus_bg = None
def bus_bg():
    global _bus_bg
    if _bus_bg is not None:
        return _bus_bg
    s = new_surface(); c = s.getCanvas()
    c.drawRect(skia.Rect.MakeLTRB(0, 0, W, 440), P(shader=lin(0, 0, 0, 440, col(8, 12, 30), col(34, 46, 78))))
    # névoa/nuvem baixa
    c.drawRect(skia.Rect.MakeLTRB(0, 300, W, 440), P(shader=lin(0, 300, 0, 440, col(60, 70, 100, 0), col(70, 86, 118, 90))))
    # prédios distantes
    rng = np.random.default_rng(3)
    x = -20
    while x < W:
        bw = int(rng.integers(70, 150)); bh = int(rng.integers(50, 170))
        shade = int(rng.integers(0, 10))
        rect(c, x, 440 - bh, x + bw, 440, col(14 + shade, 20 + shade, 40 + shade))
        for wy in range(440 - bh + 10, 430, 18):
            for wx in range(x + 8, x + bw - 10, 16):
                if rng.random() < 0.10:
                    rect(c, wx, wy, wx + 7, wy + 9, col(255, 206, 120, 200))
        x += bw + int(rng.integers(0, 12))
    # rua
    c.drawRect(skia.Rect.MakeLTRB(0, 440, W, 578), P(shader=lin(0, 440, 0, 578, col(26, 30, 44), col(42, 46, 62))))
    rect(c, 0, 438, W, 444, col(70, 76, 96))
    for dx in range(-40, W, 150):
        rect(c, dx, 506, dx + 80, 512, col(160, 160, 150, 120))
    rect(c, 0, 576, W, 590, col(84, 90, 110)); rect(c, 0, 586, W, 592, col(40, 44, 58))
    # calçada
    c.drawRect(skia.Rect.MakeLTRB(0, 590, W, H), P(shader=lin(0, 590, 0, H, col(58, 64, 84), col(40, 46, 62))))
    for yy in (616, 652, 700):
        c.drawLine(0, yy, W, yy, P(col(30, 34, 46), 'stroke', 2))
    for xx in range(-200, W + 400, 120):
        c.drawLine(xx, 590, xx + (xx - 640) * 0.9, H, P(col(30, 34, 46), 'stroke', 2))
    # ---- abrigo ----
    rect(c, 428, 176, 436, 652, col(36, 40, 54))                  # poste frontal
    rect(c, 908, 176, 922, 652, col(36, 40, 54))                  # poste de trás
    # painel de vidro (fundo)
    rect(c, 700, 180, 910, 600, col(58, 80, 104, 90))
    for k in range(5):
        c.drawLine(716 + k * 40, 180, 676 + k * 40 + 70, 600, P(col(190, 215, 240, 22), 'stroke', 9))
    c.drawRect(skia.Rect.MakeLTRB(700, 180, 910, 600), P(col(30, 34, 46), 'stroke', 5))
    # mapa de linhas iluminado (caixa de anúncio)
    rect(c, 748, 250, 880, 470, col(222, 232, 214), 4)
    rect(c, 748, 250, 880, 470, col(30, 34, 46), 4)
    rect(c, 754, 256, 874, 464, col(214, 228, 210), 3)
    pts = [(770, 290), (800, 290), (800, 342), (840, 342), (840, 400), (860, 400)]
    c.drawPath(poly(pts, close=False), P(col(200, 70, 60), 'stroke', 5, join=skia.Paint.kRound_Join))
    c.drawPath(poly([(770, 430), (815, 430), (815, 380), (860, 380)], close=False), P(col(60, 110, 190), 'stroke', 5))
    for (px, py) in pts[::2] + [(770, 430), (860, 380)]:
        c.drawCircle(px, py, 6, P(col(246, 246, 240))); c.drawCircle(px, py, 6, P(col(30, 34, 46), 'stroke', 2.2))
    # teto
    rect(c, 410, 150, 940, 178, col(34, 38, 52)); rect(c, 410, 150, 940, 156, col(86, 94, 116))
    rect(c, 410, 178, 940, 184, col(18, 20, 30))
    # banco
    rect(c, 508, SEAT_Y + 14, 516, 650, col(24, 26, 36)); rect(c, 632, SEAT_Y + 14, 640, 650, col(24, 26, 36))
    rect(c, 490, SEAT_Y, 668, SEAT_Y + 14, col(96, 78, 60), 3)
    for k in range(3):
        c.drawLine(490, SEAT_Y + 4 + k * 4.5, 668, SEAT_Y + 4 + k * 4.5, P(col(40, 30, 24), 'stroke', 1.2))
    bk = [(656, SEAT_Y + 14), (668, SEAT_Y + 14), (698, SEAT_Y - 128), (682, SEAT_Y - 128)]
    c.drawPath(poly(bk), P(col(86, 70, 56))); c.drawPath(poly(bk), P(OUTLINE, 'stroke', 2))
    # poste de luz
    rect(c, 242, 128, 258, 652, col(30, 32, 44))
    rect(c, 258, 134, 258 + 6, 652, col(60, 66, 84, 90))
    rect(c, 226, 640, 274, 656, col(26, 28, 38))
    c.drawPath(shape([(250, 150), (252, 124), (300, 108), (356, 112)], closed=False), P(col(30, 32, 44), 'stroke', 12))
    c.drawPath(shape([(340, 108), (394, 112), (384, 130), (350, 134)], k=0.2), P(col(40, 42, 56)))
    c.drawPath(shape([(346, 128), (388, 126), (380, 136), (352, 136)], k=0.2), P(col(255, 232, 170)))
    # poças
    for (px, py, pw) in [(340, 660, 130), (560, 676, 170), (860, 664, 120), (150, 690, 120)]:
        c.drawOval(skia.Rect.MakeLTRB(px - pw, py - 12, px + pw, py + 12), P(col(24, 30, 46, 200)))
    _bus_bg = to_img(s)
    return _bus_bg

LAMP = (352, 132)

def bus_lights(c, tg, extra=None):
    L = lamp_level(tg)
    lights = [(LAMP[0], LAMP[1], 640, L), (LAMP[0] + 20, 600, 330, 0.55 * L), (1000, 380, 380, 0.10), (790, 400, 220, 0.5)]
    if extra:
        lights += extra
    darkness(c, (3, 6, 16, 205), lights)
    # brilho quente do poste e cone
    c.save()
    c.clipPath(poly([(330, 134), (376, 134), (760, 660), (150, 660)]), doAntiAlias=True)
    glow(c, 360, 420, 360, (255, 196, 120), int(34 * L), 0.8, 1.5)
    c.restore()
    glow(c, LAMP[0] + 6, LAMP[1], 130, (255, 206, 130), int(120 * L))
    glow(c, LAMP[0] + 6, LAMP[1], 36, (255, 244, 210), int(210 * L))
    glow(c, 340, 662, 120, (255, 200, 130), int(46 * L), 1.0, 0.18)   # reflexo na poça
    glow(c, 820, 360, 150, (230, 240, 210), 70, 0.8, 1.4)               # caixa de anúncio
    return L

# =============== poses ===============
class SimBank:
    def __init__(self, headfn, hipfn, t0, t1):
        self.hair = simulate(headfn, t0, t1, 3.4, 0.22)
        self.hood = simulate(headfn, t0, t1, 2.4, 0.2)
        self.bag = simulate(hipfn, t0, t1, 1.7, 0.12)
    def at(self, t):
        def cl(v, m):
            n = float(np.hypot(*v)); return v if n <= m else v * (m / n)
        return {'hair': cl(self.hair(t) * 1.6, 7.0), 'hood': cl(self.hood(t) * 1.4, 7.0), 'bag': cl(self.bag(t) * 1.0, 9.0)}

def arms_fk(shoulder, a_n, a_f, flex_n=20, flex_f=20):
    def wr(a, fl):
        a = math.radians(a); b = a + math.radians(fl)
        return shoulder + np.array([UPARM * math.sin(a) + FOREARM * math.sin(b), UPARM * math.cos(a) + FOREARM * math.cos(b)])
    return {'n': wr(a_n, flex_n), 'f': wr(a_f, flex_f)}

def walk_pose(g, t, face_scale=1.0, lean=6.0, arm_amp=28.0, extra=None):
    hs, hy = g.hip(t)
    fn, ff = g.pose_feet(t)
    sw = g.swing_amount(t, hs)
    shoulder = np.array([-3.0 + 0.0, hy - 94.0])
    arms = arms_fk(shoulder, -arm_amp * sw, arm_amp * sw, 18 + 10 * abs(sw), 18 + 10 * abs(sw))
    p = dict(hip=(0.0, hy), lean=lean, headtilt=-2.0,
             feet={'n': np.array([fn[0] - hs, fn[1]]), 'f': np.array([ff[0] - hs, ff[1]]), 'n_ang': fn[2], 'f_ang': ff[2]},
             arms=arms, elbow_sign=-1, hand_n_ang=80, hand_f_ang=80)
    if extra:
        p.update(extra)
    return p, hs, hy

# ---------- Cena 1A: sentado ----------
def seated_track():
    ht = K([(0, 20), (0.7, 20), (1.25, -3), (2.2, -3), (2.8, 17), (3.6, 22), (4.4, 24)])
    ln = K([(0, 14), (0.7, 14), (1.25, 7), (2.2, 7), (2.8, 13), (4.4, 15)])
    lk = K([(0, 0.35), (1.25, 0.0), (2.2, 0.0), (2.8, 0.7), (4.4, 0.8)])
    return ht, ln, lk

def seated_pose(t, tg_offset=0.0):
    ht, ln, lk = seated_track()
    breath = 0.5 - 0.5 * math.cos(2 * math.pi * t / 3.4)
    tap = max(0.0, math.sin(2 * math.pi * 2.0 * (t - 1.0))) if 1.0 < t < 2.4 else 0.0
    lean = ln(t) + breath * 1.2
    raise_ = sm(3.3, 4.2, t) * 12
    wr = np.array([64.0, -134.0 - raise_ + math.sin(t * 7) * 0.4])
    p = dict(hip=(0.0, -106.0 + breath * 0.8), lean=lean, headtilt=ht(t), breath=breath,
             feet={'n': np.array([84.0, -2.0]), 'f': np.array([70.0, -2.0]), 'n_ang': 14 * tap, 'f_ang': 0.0},
             arms={'n': wr + np.array([0, 4]), 'f': wr + np.array([-6, 0])}, elbow_sign=-1,
             blink=blink_fn(t, [0.9, 2.45, 3.75]), look=(0.6 - lk(t) * 0.3, lk(t) * 0.9), mouth=0, hand_n=True,
             phone=dict(pos=(wr[0] + 8, wr[1] - 10), ang=-24, on=1.0))
    return p

_seat_bank = {}
def sim_seated(t0, t1):
    key = ('seat', t0)
    if key not in _seat_bank:
        def head(t):
            p = seated_pose(min(t, 4.39))
            ang = math.radians(p['lean'])
            return np.array([math.sin(ang) * 230, p['hip'][1] - math.cos(ang) * 230 + 0])
        def hip(t):
            return np.array([0.0, seated_pose(min(t, 4.39))['hip'][1]])
        _seat_bank[key] = SimBank(head, hip, 0.0, 4.4)
    return _seat_bank[key]

def draw_lucas_at(c, pose, x, y, sc, face=-1, sway=None, alpha=1.0):
    c.save(); c.translate(x, y); c.scale(face * sc, sc)
    pose = dict(pose); pose['sway'] = sway or {}
    out = lucas_profile(c, pose, alpha)
    c.restore()
    return out

def shot_1a(c, t, tg):
    c.drawImage(bus_bg(), 0, 0)
    # reflexo na vidraça do abrigo / chuva atrás
    rain(c, tg, 120, span=(0, W, 0, 600), ln=(10, 18), alpha=(24, 52), speed=720, seed=1, w=1.0)
    p = seated_pose(t)
    bank = sim_seated(0, 4.4)
    draw_lucas_at(c, p, 612, 650, SC_BUS, -1, bank.at(t))
    phone_glow = 0.5 + 0.1 * math.sin(tg * 3)
    # chuva frontal
    rain(c, tg, 140, span=(0, W, 0, H), ln=(18, 34), alpha=(46, 105), speed=1050, seed=2, w=1.5)
    splashes(c, tg, 598, 700, 40, 1240, 30, seed=7)
    L = bus_lights(c, tg, extra=[(520, 480, 120, 0.35)])
    glow(c, 540, 480, 120, (120, 180, 255), 38)
    return L

# ---------- Cena 1B: celular ----------
def shot_1b(c, t, tg):
    L = lamp_level(tg)
    c.drawRect(skia.Rect.MakeLTRB(0, 0, W, H), P(shader=lin(0, 0, 0, H, col(10, 14, 28), col(24, 28, 44))))
    # bokeh de fundo: poste de luz desfocado + luz da rua
    for (bx, by, br, cc, a) in [(210, 150, 150, (255, 196, 120), 120 * L), (330, 260, 70, (255, 206, 140), 60 * L), (1050, 120, 120, (180, 210, 255), 50),
                                (980, 300, 60, (255, 180, 110), 50), (120, 420, 60, (150, 190, 255), 40), (1150, 440, 90, (255, 190, 120), 45 * L)]:
        glow(c, bx, by, br, cc, int(a))
    # ripas do banco desfocadas
    for k in range(4):
        c.drawLine(0, 560 + k * 38, W, 560 + k * 38 - 20, P(col(70, 56, 44, 90), 'stroke', 18))
    # chuva em primeiro plano (desfocada)
    rain(c, tg, 38, ln=(40, 90), alpha=(26, 60), speed=1500, seed=11, w=5, wind=-0.05)
    rain(c, tg, 120, ln=(16, 30), alpha=(34, 80), speed=1100, seed=12, w=1.6, wind=-0.1)
    # mãos de trás + celular
    tr = (math.sin(t * 5.1) * 0.8, math.sin(t * 3.3) * 1.2 + (0.5 - 0.5 * math.cos(2 * math.pi * t / 3.2)) * 3)
    c.save(); c.translate(640 + tr[0], 420 + tr[1]); c.rotate(-5)
    PW, PH = 310, 620
    # sombra da tela no ambiente
    glow(c, 0, 0, 430, (110, 170, 255), 40)
    # dedos de trás da lateral
    for sx in (-1, 1):
        for i in range(4):
            fy = -70 + i * 62
            f = shape([(sx * (PW / 2 - 8), fy - 22), (sx * (PW / 2 + 34), fy - 20), (sx * (PW / 2 + 48), fy), (sx * (PW / 2 + 34), fy + 22), (sx * (PW / 2 - 8), fy + 22)], k=0.2)
            outlined(c, [f], P(col(*mix(SKIN, (0, 0, 0), 0.25))), ol=3)
    # corpo do celular
    body = skia.RRect.MakeRectXY(skia.Rect.MakeLTRB(-PW / 2, -PH / 2, PW / 2, PH / 2), 34, 34)
    c.drawRRect(body, P(col(18, 18, 24))); c.drawRRect(body, P(col(120, 130, 150), 'stroke', 3))
    # tela
    bright = 1.0 - 0.55 * sm(6.6, 7.4, t)
    scr = skia.RRect.MakeRectXY(skia.Rect.MakeLTRB(-PW / 2 + 10, -PH / 2 + 10, PW / 2 - 10, PH / 2 - 10), 26, 26)
    c.save(); c.clipRRect(scr, doAntiAlias=True)
    c.drawRect(skia.Rect.MakeLTRB(-PW, -PH, PW, PH), P(shader=lin(0, -PH / 2, 0, PH / 2, col(*[int(v * bright) for v in (20, 60, 78)]), col(*[int(v * bright) for v in (6, 14, 26)]))))
    f_big = skia.Font(skia.Typeface('Inter'), 96); f_sm = skia.Font(skia.Typeface('Inter'), 19); f_md = skia.Font(skia.Typeface('Inter'), 22)
    def txt(s_, x, y, f, color, center=True):
        w_ = f.measureText(s_) if center else 0
        c.drawString(s_, x - w_ / 2, y, f, P(color))
    wh = col(int(240 * bright), int(246 * bright), int(250 * bright))
    txt('23:47', 0, -130, f_big, wh)
    txt('terça-feira, 15 de dezembro', 0, -96, f_sm, col(int(190 * bright), int(210 * bright), int(225 * bright)))
    # barra de status
    txt('sem sinal', -PW / 2 + 70, -PH / 2 + 38, f_sm, col(int(170 * bright), int(180 * bright), int(190 * bright)), center=True)
    # bateria 3% piscando em vermelho
    blinkon = 1.0 if (int(t * 2.6) % 2 == 0 or t < 4.9) else 0.25
    bx, by = PW / 2 - 78, -PH / 2 + 26
    rcol = col(int(235 * bright), 52, 52, int(255 * (0.35 + 0.65 * blinkon)))
    c.drawRoundRect(skia.Rect.MakeLTRB(bx, by, bx + 40, by + 20), 5, 5, P(rcol, 'stroke', 2.6))
    c.drawRect(skia.Rect.MakeLTRB(bx + 40, by + 6, bx + 44, by + 14), P(rcol))
    c.drawRect(skia.Rect.MakeLTRB(bx + 3, by + 3, bx + 8, by + 17), P(rcol))
    txt('3%', bx + 66, by + 17, f_sm, rcol, center=True)
    # alerta de bateria fraca
    ap = sm(5.0, 5.5, t) * (1 - sm(7.0, 7.4, t))
    if ap > 0.01:
        ay = lerp(-PH / 2 - 90, -PH / 2 + 78, ap)
        c.drawRoundRect(skia.Rect.MakeLTRB(-PW / 2 + 24, ay, PW / 2 - 24, ay + 96), 22, 22, P(col(46, 52, 66, 235)))
        c.drawRoundRect(skia.Rect.MakeLTRB(-PW / 2 + 40, ay + 26, -PW / 2 + 100, ay + 52), 6, 6, P(col(235, 64, 64), 'stroke', 3))
        c.drawRect(skia.Rect.MakeLTRB(-PW / 2 + 45, ay + 31, -PW / 2 + 52, ay + 47), P(col(235, 64, 64)))
        c.drawString('Bateria fraca', -PW / 2 + 112, ay + 40, f_md, P(col(244, 246, 250)))
        c.drawString('Restam 3% de carga', -PW / 2 + 112, ay + 68, f_sm, P(col(184, 196, 212)))
    # gota de chuva na tela
    if t > 5.7:
        dx, dy = 40, 150 + 14 * sm(5.7, 7.6, t)
        c.drawOval(skia.Rect.MakeLTRB(dx - 14, dy - 18, dx + 14, dy + 18), P(col(200, 225, 255, 60)))
        c.drawOval(skia.Rect.MakeLTRB(dx - 14, dy - 18, dx + 14, dy + 18), P(col(230, 244, 255, 150), 'stroke', 2))
        c.drawCircle(dx - 5, dy - 8, 4, P(col(255, 255, 255, 180)))
    c.restore()
    # reflexo
    c.drawPath(poly([(-PW / 2 + 10, -PH / 2 + 10), (-30, -PH / 2 + 10), (-PW / 2 + 10, 120)]), P(col(255, 255, 255, 12)))
    # polegares (sobre a tela, embaixo)
    sk = col(*SKIN); thum = [(-100, 280), (-62, 150), (-36, 112), (-10, 124), (-6, 170), (-34, 300)]
    for sx in (-1, 1):
        th = shape([(sx * 150, 340), (sx * 118, 214 + (6 if sx > 0 else 0)), (sx * 96, 182), (sx * 70, 190), (sx * 66, 232), (sx * 88, 340)], k=0.18)
        outlined(c, [th], P(shader=lin(0, 170, 0, 340, col(*SKIN), col(*SKIN_SH))), ol=3.2)
        # unha
        c.drawPath(shape([(sx * 90, 186), (sx * 72, 192), (sx * 70, 214), (sx * 88, 208)], k=0.2), P(col(245, 205, 190)))
        c.drawPath(shape([(sx * 90, 186), (sx * 72, 192), (sx * 70, 214), (sx * 88, 208)], k=0.2), P(OUTLINE, 'stroke', 1.8))
        # palma / base da mão
    c.restore()
    # mangas do moletom na base
    for sx in (-1, 1):
        sl = shape([(640 + sx * 330, 760), (640 + sx * 300, 640), (640 + sx * 220, 584), (640 + sx * 110, 640), (640 + sx * 90, 760)], k=0.18)
        outlined(c, [sl], P(shader=lin(0, 584, 0, 760, col(*HOOD), col(*HOOD_SH))), ol=3.4)
    # chuva na frente (leve)
    rain(c, tg, 30, ln=(60, 140), alpha=(14, 34), speed=1700, seed=21, w=7, wind=-0.04)
    darkness(c, (2, 4, 12, 120), [(640, 330, 520, 1.0)])
    return L

# ---------- Cena 1C: levanta e sai ----------
STAND_T0 = 1.0
def c1_falls():
    # após levantar: dois passos curtos no asfalto da calçada rumo à esquerda
    base = 96.0
    return [(1.75, base + 60, 0.0), (2.2, base + 60 + 80, 0.0), (2.65, base + 60 + 160, 0.0)]

def c1c_pose(t):
    """t: tempo local da cena 1C (0..1.8). retorna pose, hip_s"""
    g = _c1_gait()
    # fase sentado -> em pé por keyframes; depois gait
    ht = K([(0, 24), (0.25, 4), (0.65, -4), (0.95, 8), (1.15, 10), (1.5, 0)])
    if t < 1.55:
        hips = K([(0, 0.0), (0.7, 0.0), (0.95, 20.0), (1.2, 62.0), (1.55, 100.0)])
        hipy = K([(0, -106.0), (0.7, -106.0), (0.95, -112.0), (1.22, -150.0), (1.55, -180.0)])
        lean = K([(0, 14), (0.7, 14), (0.95, 30), (1.25, 22), (1.55, 6)])
        s_hip = hips(t); y_hip = hipy(t)
        feet_s_n = 84.0 - 18 * sm(0.6, 0.95, t); feet_s_f = 70.0 - 14 * sm(0.6, 0.95, t)
        feet_s_n = lerp(feet_s_n, 100.0 + 10, sm(1.2, 1.55, t)); feet_s_f = lerp(feet_s_f, 100.0 - 18, sm(1.2, 1.55, t))
        arm_ang = lerp(25, 6, sm(1.2, 1.55, t))
        shoulder = np.array([-3 + math.sin(math.radians(lean(t))) * 94, y_hip - 94 * math.cos(math.radians(lean(t)))])
        a_t = lerp(-48.0, 4.0, sm(0.9, 1.5, t))
        # braços: guarda celular no bolso (t 0.4..0.9) e depois balança
        hold = 1 - sm(0.35, 0.8, t)
        wr_hold = np.array([64.0 - s_hip, -134.0])
        arms = arms_fk(shoulder, a_t, -a_t * 0.5, 22, 22)
        arms['n'] = lerp_vec(arms['n'], wr_hold + np.array([0, 4]), hold)
        arms['f'] = lerp_vec(arms['f'], wr_hold + np.array([-6, 0]), hold)
        p = dict(hip=(0.0, y_hip), lean=lean(t), headtilt=ht(t),
                 feet={'n': np.array([feet_s_n - s_hip, -2.0]), 'f': np.array([feet_s_f - s_hip, -2.0]), 'n_ang': 0.0, 'f_ang': 0.0},
                 arms=arms, elbow_sign=-1, blink=blink_fn(t, [0.55, 1.3]), look=(1.0, 0.0), mouth=0, breath=0.3,
                 phone=dict(pos=(arms['n'][0] + 8, arms['n'][1] - 10), ang=-24, on=1.0) if hold > 0.6 else None)
        if p['phone'] is None:
            del p['phone']
        return p, s_hip
    p, hs, hy = walk_pose(g, t, lean=6.0, arm_amp=24.0)
    return p, hs

def lerp_vec(a, b, t):
    return np.array(a, float) * (1 - t) + np.array(b, float) * t

_c1g = None
def _c1_gait():
    global _c1g
    if _c1g is None:
        # estado de pé: pés em s=110 (perto) e s=82 (longe); quadril em s=100
        falls = [(1.75, 190.0, 0.0), (2.25, 276.0, 0.0), (2.75, 362.0, 0.0)]
        _c1g = Gait(falls, init=[(110.0, 0.0), (82.0, 0.0)])
    return _c1g

def shot_1c(c, t, tg):
    c.drawImage(bus_bg(), 0, 0)
    rain(c, tg, 120, span=(0, W, 0, 600), ln=(10, 18), alpha=(24, 52), speed=720, seed=1, w=1.0)
    p, hs = c1c_pose(t + 0.0)
    sc = SC_BUS
    x = 612 - hs * sc        # forward = esquerda
    # sim de cabelo para esta cena
    bank = _c1_bank()
    draw_lucas_at(c, p, x, 650, sc, -1, bank.at(t))
    rain(c, tg, 140, span=(0, W, 0, H), ln=(18, 34), alpha=(46, 105), speed=1050, seed=2, w=1.5)
    splashes(c, tg, 598, 700, 40, 1240, 30, seed=7)
    L = bus_lights(c, tg)
    return L

_c1b = None
def _c1_bank():
    global _c1b
    if _c1b is None:
        def head(t):
            p, hs = c1c_pose(min(t, 1.79)); a = math.radians(p['lean'])
            return np.array([hs + math.sin(a) * 230, p['hip'][1] - math.cos(a) * 230])
        def hip(t):
            p, hs = c1c_pose(min(t, 1.79))
            return np.array([hs, p['hip'][1]])
        _c1b = SimBank(head, hip, 0.0, 1.8)
    return _c1b

# =============== cena 2A: passagem subterrânea (corte lateral) ===============
SC_2A = 0.8
ST_X, ST_Y = 740, 340      # topo da escada (nível da rua)
TREAD, RISE, NST = 31, 27, 8

_2a_bg = None
def bg_2a():
    global _2a_bg
    if _2a_bg is not None:
        return _2a_bg
    s = new_surface(); c = s.getCanvas()
    c.drawRect(skia.Rect.MakeLTRB(0, 0, W, 360), P(shader=lin(0, 0, 0, 360, col(8, 12, 30), col(32, 44, 76))))
    rng = np.random.default_rng(8)
    x = 740
    while x < W:
        bw = int(rng.integers(70, 140)); bh = int(rng.integers(60, 190))
        rect(c, x, 340 - bh, x + bw, 340, col(14, 20, 40))
        for wy in range(340 - bh + 12, 330, 20):
            for wx in range(x + 8, x + bw - 10, 17):
                if rng.random() < 0.09:
                    rect(c, wx, wy, wx + 7, wy + 9, col(255, 206, 120, 190))
        x += bw + 6
    # rua/calçada na superfície (lado direito)
    rect(c, 740, 340, W, 352, col(96, 102, 122)); rect(c, 740, 352, W, 362, col(40, 44, 58))
    # fundo do poço da escada
    stair = [(ST_X, ST_Y)]
    for k in range(1, NST + 1):
        stair += [(ST_X - TREAD * (k - 1), ST_Y + RISE * k), (ST_X - TREAD * k, ST_Y + RISE * k)]
    # parede de fundo do poço (concreto mais claro)
    wall = [(ST_X, ST_Y)] + stair[1:] + [(ST_X - TREAD * NST, ST_Y + RISE * NST), (480, 556), (480, 150), (ST_X, 150)]
    # fundo geral do poço e túnel (parede de azulejo)
    c.drawRect(skia.Rect.MakeLTRB(0, 150, 740, 560), P(shader=lin(0, 150, 0, 560, col(54, 70, 78), col(40, 54, 62))))
    for xx in range(0, 740, 52):
        c.drawLine(xx, 226, xx, 556, P(col(34, 46, 54), 'stroke', 1.6))
    c.drawLine(0, 420, 740, 420, P(col(34, 46, 54), 'stroke', 1.6))
    rect(c, 0, 440, 740, 452, col(30, 40, 50))
    # laje de teto do túnel
    rect(c, 0, 150, 478, 232, col(44, 48, 58)); rect(c, 0, 226, 478, 236, col(24, 26, 34))
    # entrada do poço: parte de cima aberta; parede de fundo acima da escada some no céu
    c.drawPath(poly([(478, 150), (ST_X + 6, 150), (ST_X + 6, ST_Y), (478, 232)]), P(col(0, 0, 0, 0)))
    # concreto abaixo da escada (corte)
    mass = poly([(ST_X, ST_Y)] + [(p[0], p[1]) for p in stair[1:]] + [(0, 556), (0, H), (W, H), (W, 362), (W, 340)])
    c.drawPath(mass, P(shader=lin(0, 340, 0, H, col(84, 92, 112), col(40, 46, 62))))
    c.drawPath(mass, P(col(150, 160, 180, 230), 'stroke', 4))
    for k in range(0, 30):   # textura leve do concreto
        px = rng.integers(0, W); py = rng.integers(570, H)
        c.drawLine(px, py, px + rng.integers(10, 60), py + rng.integers(-3, 4), P(col(16, 20, 30, 120), 'stroke', 1.4))
    # degraus: face iluminada
    for k in range(1, NST + 1):
        tx0 = ST_X - TREAD * k; ty = ST_Y + RISE * k
        rect(c, tx0, ty - 1, tx0 + TREAD, ty + 5, col(196, 204, 220))
        rect(c, tx0 + TREAD - 2, ty - RISE, tx0 + TREAD + 1, ty, col(30, 34, 46))
    rect(c, 0, 555, 492, 562, col(190, 198, 214))
    # corrimão (de fundo)
    c.drawLine(ST_X + 10, ST_Y - 78, ST_X - TREAD * NST + 6, ST_Y + RISE * NST - 78, P(col(26, 30, 40), 'stroke', 7))
    c.drawLine(ST_X + 10, ST_Y - 80, ST_X - TREAD * NST + 6, ST_Y + RISE * NST - 80, P(col(150, 160, 180, 160), 'stroke', 2.2))
    for k in range(0, NST + 1, 2):
        c.drawLine(ST_X - TREAD * k, ST_Y + RISE * k - 78, ST_X - TREAD * k, ST_Y + RISE * k, P(col(26, 30, 40), 'stroke', 4))
    # placa
    rect(c, 1000, 190, 1006, 342, col(34, 38, 50))
    rect(c, 880, 150, 1128, 190, col(28, 70, 150), 6)
    f = skia.Font(skia.Typeface('Inter SemiBold'), 18)
    s_ = 'PASSAGEM SUBTERRÂNEA'
    c.drawString(s_, 1004 - f.measureText(s_) / 2, 177, f, P(col(236, 242, 250)))
    c.drawRoundRect(skia.Rect.MakeLTRB(880, 150, 1128, 190), 6, 6, P(col(160, 190, 240), 'stroke', 2))
    # lâmpadas fluorescentes no teto do túnel
    for lx in (360, 150):
        rect(c, lx - 62, 236, lx + 62, 246, col(220, 236, 226))
    # escuridão do túnel à esquerda
    c.drawRect(skia.Rect.MakeLTRB(0, 232, 220, 556), P(shader=lin(0, 0, 220, 0, col(0, 0, 0, 235), col(0, 0, 0, 0))))
    _2a_bg = to_img(s)
    return _2a_bg

def fall_list_2a():
    falls = []
    sc = SC_2A
    x0 = 960.0
    # rua: 3 passos
    for i in range(3):
        falls.append((0.25 + 0.5 * i, 88.0 * (i + 1) + 6, 0.0))
    # escada: tread k centro
    for k in range(1, NST + 1):
        xc = ST_X - TREAD * (k - 1) - TREAD / 2
        falls.append((1.62 + 0.34 * (k - 1), (x0 - xc) / sc, RISE * k / sc))
    return falls

_g2a = None
def gait_2a():
    global _g2a
    if _g2a is None:
        _g2a = Gait(fall_list_2a(), init=[(-30.0, 0.0), (18.0, 0.0)], lift=16.0)
    return _g2a

def pose_2a(t):
    g = gait_2a()
    p, hs, hy = walk_pose(g, t, lean=6.0, arm_amp=24.0)
    # descendo: inclina um pouco para trás ao pisar; mão da frente toca o corrimão
    return p, hs

_b2a = None
def bank_2a():
    global _b2a
    if _b2a is None:
        def head(t):
            p, hs = pose_2a(min(t, 3.99)); return np.array([hs, p['hip'][1] - 230])
        def hip(t):
            p, hs = pose_2a(min(t, 3.99)); return np.array([hs, p['hip'][1]])
        _b2a = SimBank(head, hip, 0.0, 4.0)
    return _b2a

def shot_2a(c, t, tg):
    c.drawImage(bg_2a(), 0, 0)
    rain(c, tg, 150, span=(560, W, 0, 345), ln=(16, 30), alpha=(40, 95), speed=1000, seed=31, w=1.4)
    p, hs = pose_2a(t)
    sc = SC_2A
    x = 960 - hs * sc
    draw_lucas_at(c, p, x, ST_Y, sc, -1, bank_2a().at(t))
    rain(c, tg, 60, span=(740, W, 0, 345), ln=(16, 30), alpha=(46, 100), speed=1050, seed=32, w=1.5)
    splashes(c, tg, 346, 358, 750, 1240, 14, seed=9)
    L = lamp_level(tg - 3.0)
    Ltun = 0.8 + 0.2 * lamp_level(tg * 0.7 + 1)
    darkness(c, (3, 6, 16, 188), [(930, 260, 620, 0.95), (760, 420, 460, 0.95), (360, 270, 300, 0.95 * Ltun), (150, 270, 280, 0.85 * Ltun * (0.5 + 0.5 * lamp_level(tg + 0.4)))])
    glow(c, 360, 244, 120, (210, 245, 230), int(60 * Ltun), 1.3, 0.5)
    glow(c, 150, 244, 110, (210, 245, 230), int(50 * Ltun), 1.3, 0.5)
    glow(c, 1004, 170, 160, (120, 170, 255), 40)
    return L

# =============== cena 2B: túnel (travelling) ===============
SC_2B = 1.05
TUN_FLOOR = 640
def tun_x_lamps(): return [i * 430 + 150 for i in range(-4, 40)]

def draw_tunnel(c, cam, tg, lampfn):
    # parede
    c.drawRect(skia.Rect.MakeLTRB(0, 130, W, 600), P(shader=lin(0, 130, 0, 600, col(62, 80, 86), col(44, 58, 66))))
    c.drawRect(skia.Rect.MakeLTRB(0, 600, W, H), P(shader=lin(0, 600, 0, H, col(54, 60, 70), col(34, 38, 48))))
    c.drawRect(skia.Rect.MakeLTRB(0, 0, W, 134), P(col(34, 38, 46)))
    # azulejos: juntas verticais e faixa horizontal
    off = (-cam) % 64
    for k in range(-1, W // 64 + 2):
        c.drawLine(off + k * 64, 134, off + k * 64, 600, P(col(36, 48, 56), 'stroke', 1.6))
    for yy in (200, 270, 340, 410, 480, 550):
        c.drawLine(0, yy, W, yy, P(col(36, 48, 56, 130), 'stroke', 1.2))
    rect(c, 0, 440, W, 456, col(30, 40, 50)); rect(c, 0, 458, W, 462, col(120, 140, 148, 60))
    rect(c, 0, 596, W, 612, col(110, 116, 128)); rect(c, 0, 608, W, 616, col(26, 30, 38))
    # tubulações no teto
    rect(c, 0, 150, W, 166, col(56, 62, 72)); rect(c, 0, 150, W, 154, col(110, 120, 138, 120))
    rect(c, 0, 176, W, 186, col(70, 52, 44))
    # pilares estruturais a cada 860
    for k in range(-3, 20):
        px = k * 860 + 480 - cam
        if -120 < px < W + 120:
            rect(c, px - 40, 134, px + 40, 600, col(50, 56, 66)); rect(c, px - 40, 134, px - 34, 600, col(100, 108, 124, 90)); rect(c, px + 34, 134, px + 40, 600, col(16, 18, 26))
    # cartaz sem texto / moldura
    for k in range(-2, 18):
        px = k * 860 + 150 - cam
        if -200 < px < W + 200:
            rect(c, px - 70, 250, px + 70, 400, col(24, 28, 36)); rect(c, px - 62, 258, px + 62, 392, col(150, 120, 90, 120))
    # luminárias
    for lx in tun_x_lamps():
        x = lx - cam
        if -130 < x < W + 130:
            rect(c, x - 70, 186, x + 70, 198, col(26, 28, 36)); rect(c, x - 62, 190, x + 62, 198, col(228, 244, 234))
    # piso molhado: reflexos dos tubos
    for lx in tun_x_lamps():
        x = lx - cam
        if -130 < x < W + 130:
            c.drawRect(skia.Rect.MakeLTRB(x - 22, 620, x + 22, H), P(shader=lin(0, 620, 0, H, col(220, 240, 230, 60), col(220, 240, 230, 0))))

def tun_lights(c, cam, tg, flick_idx=None):
    lights = []
    for i, lx in enumerate(tun_x_lamps()):
        x = lx - cam
        if -420 < x < W + 420:
            I = 0.95
            if flick_idx is not None and i == flick_idx:
                I = lamp_level(tg)
            lights.append((x, 200, 400, I))
    darkness(c, (3, 6, 16, 214), lights)
    for i, lx in enumerate(tun_x_lamps()):
        x = lx - cam
        if -200 < x < W + 200:
            I = 0.95
            if flick_idx is not None and i == flick_idx:
                I = lamp_level(tg)
            glow(c, x, 196, 150, (210, 245, 230), int(54 * I), 1.4, 0.5)
            glow(c, x, 640, 120, (210, 245, 230), int(34 * I), 1.8, 0.25)

_g2b = None
def gait_2b():
    global _g2b
    if _g2b is None:
        step = 100.0
        falls = []
        s = 50.0
        t = 0.30
        for i in range(5):
            falls.append((t + 0.5 * i, s + step * i, 0.0))
        # passo de acomodação: o pé de trás se junta ao da frente
        ls = falls[-1][1]
        falls.append((falls[-1][0] + 0.45, ls - 22.0, 0.0))
        _g2b = Gait(falls, init=[(-150.0, 0.0), (-50.0, 0.0)], lift=15.0)
    return _g2b

X0_2B = 4000.0
def pose_2b(t):
    g = gait_2b()
    p, hs, hy = walk_pose(g, t, lean=7.0, arm_amp=26.0)
    # parada: encolhe os ombros, mãos fecham, cabeça baixa levemente
    stop = sm(3.32, 3.5, t) if False else 0.0
    return p, hs

_b2b = None
def bank_2b():
    global _b2b
    if _b2b is None:
        def head(t):
            p, hs = pose_2b(min(t, 3.39)); return np.array([hs, p['hip'][1] - 230])
        def hip(t):
            p, hs = pose_2b(min(t, 3.39)); return np.array([hs, p['hip'][1]])
        _b2b = SimBank(head, hip, 0.0, 3.4)
    return _b2b

def shot_2b(c, t, tg):
    sc = SC_2B
    p, hs = pose_2b(t)
    # parada: mãos sobem para o peito, cabeça abaixa
    stopt = sm(2.55, 2.95, t)
    p = dict(p); p['headtilt'] = p['headtilt'] + 8 * stopt; p['lean'] = p['lean'] - 3 * stopt
    xw = X0_2B - hs * sc       # mundo (x diminui ao andar para a esquerda)
    cam = xw - 800
    draw_tunnel(c, cam, tg, None)
    # reflexo no piso (sombra suave)
    c.drawOval(skia.Rect.MakeLTRB(800 - 70, TUN_FLOOR - 8, 800 + 70, TUN_FLOOR + 10), P(col(0, 0, 0, 90)))
    draw_lucas_at(c, p, 800, TUN_FLOOR, sc, -1, bank_2b().at(t))
    tun_lights(c, cam, tg, flick_idx=None)
    # lâmpada que pisca acima dele no fim
    L = lamp_level(tg)
    return L

# =============== cena 2C: rosto (close) ===============
def shot_2c(c, t, tg):
    # fundo: parede de azulejo desfocada com luzes
    c.drawRect(skia.Rect.MakeLTRB(0, 0, W, H), P(shader=lin(0, 0, 0, H, col(34, 52, 58), col(14, 20, 28))))
    for k in range(0, 24):
        c.drawLine(k * 60 - 40, 0, k * 60 - 40, H, P(col(26, 40, 46, 120), 'stroke', 2))
    glow(c, 160, 80, 260, (200, 240, 225), 70)
    glow(c, 1100, 60, 220, (200, 240, 225), 50)
    glow(c, 960, 520, 160, (190, 230, 215), 22)
    # medo: progressão
    fear = K([(0, 0.45), (0.5, 0.55), (0.9, 0.85), (1.6, 1.0), (2.6, 1.0)])(t)
    # olhar: reto, desvia para o lado (de onde vêm os passos), volta ao susto
    lk = K([(0, (-0.3, 0.2)), (0.45, (-0.3, 0.25)), (0.7, (0.95, -0.05)), (1.5, (0.95, -0.05)), (1.8, (0.55, 0.1)), (2.2, (0.95, 0.0)), (2.6, (0.95, 0.0))])(t)
    brow = fear * 0.8
    mouth = 0.18 + 0.16 * math.sin(t * 7.5) * 0.5 + 0.2 * fear
    flinch = math.exp(-((t - 1.95) / 0.07) ** 2)
    tilt = -3 * sm(0.6, 1.2, t) + 5 * flinch
    breath = 0.5 - 0.5 * math.cos(2 * math.pi * t / 1.1)
    sweat = clamp((t - 0.3) / 2.0)
    blink = blink_fn(t, [0.2, 1.7], 0.14)
    hair = (math.sin(t * 9) * 1.2 - 8 * flinch, 3 * flinch)
    sc = 1.95 + 0.03 * t
    ctr = (640 + 3 * flinch * 6, 335 + 4 * (breath - 0.5))
    head_front(c, ctr, sc, tilt=tilt, look=(float(lk[0]), float(lk[1])), blink=blink, fear=fear, mouth=clamp(mouth), brow=brow,
               sweat=sweat, hair=hair, breath=breath)
    # luz fria de cima e escuridão nas bordas
    glow(c, 560, 120, 420, (190, 240, 225), 30, 1.2, 0.9)
    darkness(c, (2, 4, 10, 150), [(620, 300, 640, 1.0)])
    return 1.0

# =============== linha do tempo ===============
SHOTS = [(0.0, 4.4, shot_1a), (4.4, 8.2, shot_1b), (8.2, 10.0, shot_1c), (10.0, 14.0, shot_2a), (14.0, 17.4, shot_2b), (17.4, 20.0, shot_2c)]
DUR = 20.0

def draw_global(c, tg):
    for (a, b, fn) in SHOTS:
        if a <= tg < b or (fn is SHOTS[-1][2] and tg >= a):
            return fn(c, tg - a, tg)

SUB = [-1 / 90.0, 0.0, 1 / 90.0]

def render(i, sub=True):
    tg0 = i / FPS
    acc = None
    sams = SUB if sub else [0.0]
    for d in sams:
        tg = min(max(tg0 + d, 0.0), DUR - 1e-4)
        # não atravessar corte: manter no plano atual
        for (a, b, fn) in SHOTS:
            if a <= tg0 < b:
                tg = min(max(tg, a), b - 1e-4)
        s = new_surface(); c = s.getCanvas()
        draw_global(c, tg)
        arr = s.makeImageSnapshot().toarray(colorType=skia.kRGBA_8888_ColorType, alphaType=skia.kUnpremul_AlphaType)[:, :, :3].astype(np.float32)
        acc = arr if acc is None else acc + arr
    img = (acc / len(sams)).astype(np.uint8)
    return post(img, i, bloom=0.32, grain=0.02, chroma=1.0, vig=0.6)

def encode(first, last, out):
    cmd = ['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
           '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-pix_fmt', 'yuv420p', out + '.tmp.mp4']
    pr = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for i in range(first, last):
        pr.stdin.write(render(i).tobytes())
    pr.stdin.close()
    if pr.wait() == 0:
        os.rename(out + '.tmp.mp4', out)

if __name__ == '__main__':
    from PIL import Image
    m = sys.argv[1]
    if m == 'r':
        encode(int(sys.argv[2]), int(sys.argv[3]), sys.argv[4])
    elif m == 'one':
        Image.fromarray(render(int(float(sys.argv[2]) * FPS))).save(sys.argv[3])
    elif m == 'sheet':
        ts = [float(x) for x in sys.argv[2].split(',')]
        ims = [Image.fromarray(render(int(t * FPS), sub=False)).resize((640, 360)) for t in ts]
        cols = 3; rows = (len(ims) + cols - 1) // cols
        sh = Image.new('RGB', (640 * cols, 360 * rows))
        for k, im in enumerate(ims):
            sh.paste(im, ((k % cols) * 640, (k // cols) * 360))
        sh.save(sys.argv[3])
