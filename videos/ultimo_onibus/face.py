"""Cabeça e ombros de frente (close) — mesma ficha: cabelo preto volumoso, olhos castanhos grandes, moletom petróleo."""
import math
import numpy as np
import skia
from core import *
from lucas import HOOD, HOOD_SH, HOOD_HI, SKIN, SKIN_SH, HAIR, HAIR_HI, BAG, BAG_HI

def _lock(x0, x1, tx, ty, by=-72, bend=0.0):
    mx = (x0 + x1) / 2
    return shape([(x0, by, 1), (x0 + (tx - x0) * 0.35 - 3 + bend, by + (ty - by) * 0.55), (tx, ty, 1),
                  (x1 + (tx - x1) * 0.35 + 3 + bend, by + (ty - by) * 0.5), (x1, by, 1)], k=0.2)

def head_front(c, ctr, sc, tilt=0.0, look=(0.0, 0.0), blink=0.0, fear=0.0, mouth=0.0, brow=0.0,
               sweat=0.0, hair=(0.0, 0.0), breath=0.0, tint=None):
    ho = np.asarray(hair, float)
    c.save(); c.translate(*ctr); c.rotate(tilt); c.scale(sc, sc)
    # ---------- corpo / capuz / ombros ----------
    hood = shape([(-104, 120), (-98, 50), (-80, 12), (-30, 10), (30, 10), (80, 12), (98, 50), (104, 120)], k=0.16)
    outlined(c, [hood], P(shader=lin(-120, 0, 120, 0, col(*HOOD_SH), col(*HOOD), mid=(0.5, col(*HOOD_SH)))), ol=3.4)
    b = breath
    sh = shape([(-230, 330), (-214, 190 - b * 3), (-150, 132 - b * 5), (-72, 108 - b * 4), (-30, 98), (30, 98), (72, 108 - b * 4), (150, 132 - b * 5), (214, 190 - b * 3), (230, 330)], k=0.15)
    outlined(c, [sh], P(shader=lin(-200, 100, 200, 300, col(*HOOD), col(*HOOD_SH), mid=(0.6, col(*HOOD)))), ol=3.6)
    c.save(); c.clipPath(sh, doAntiAlias=True)
    c.drawPath(shape([(-160, 140), (-80, 112), (-30, 108), (-60, 128), (-150, 160)], k=0.2), P(col(*HOOD_HI, 120)))
    c.drawPath(shape([(-150, 220), (-90, 190), (-40, 230), (-20, 330), (-150, 330)], k=0.2), P(col(*HOOD_SH, 90)))
    # alça da bolsa (ombro direito -> quadril esquerdo)
    strap = poly([(-118, 110), (-80, 106), (110, 330), (62, 330)])
    c.drawPath(strap, P(col(*BAG))); c.drawPath(strap, P(OUTLINE, 'stroke', 3))
    c.drawLine(-100, 112, 86, 330, P(col(*BAG_HI, 120), 'stroke', 2.0))
    c.restore()
    # gola + pescoço
    neck = shape([(-30, 40), (30, 40), (34, 100 - b * 2), (0, 112), (-34, 100 - b * 2)], k=0.18)
    outlined(c, [neck], P(col(*SKIN_SH)), ol=3)
    collar = shape([(-44, 92 - b * 2), (-24, 112), (0, 120), (24, 112), (44, 92 - b * 2)], closed=False)
    c.drawPath(collar, P(OUTLINE, 'stroke', 9)); c.drawPath(collar, P(col(*HOOD_SH), 'stroke', 5))
    for sx in (-1, 1):
        c.drawLine(sx * 22, 118, sx * 26, 196, P(col(224, 228, 230), 'stroke', 3.2))
        c.drawCircle(sx * 26, 198, 3.2, P(col(224, 228, 230)))
    # ---------- cabelo de trás ----------
    dome = shape([(-78, 34, 1), (-86, -6), (-84, -40), (-76, -64), (-80 + ho[0] * .3, -84, 1), (-60, -80), (-54, -106, 1), (-36, -98), (-24, -122, 1), (-6, -108),
                  (8, -128 + ho[1] * .4, 1), (24, -108), (38, -122 + ho[1] * .3, 1), (48, -98), (64, -108, 1), (68, -82), (84 + ho[0] * .3, -86, 1), (78, -62), (86, -38), (82, -4), (76, 34, 1),
                  (62, -6), (40, -58), (0, -72), (-40, -58), (-62, -6)], k=0.13)
    outlined(c, [dome], P(col(*HAIR)), ol=3)
    # ---------- orelhas ----------
    for sx in (-1, 1):
        e = shape([(sx * 58, -8), (sx * 74, -4), (sx * 76, 14), (sx * 66, 32), (sx * 56, 26)], k=0.2)
        outlined(c, [e], P(col(*SKIN)), ol=2.8)
    # ---------- rosto ----------
    face = shape([(-62, -34), (-64, 6), (-56, 44), (-34, 74), (0, 86), (34, 74), (56, 44), (64, 6), (62, -34), (40, -62), (0, -72), (-40, -62)], k=0.17)
    outlined(c, [face], P(shader=lin(-60, -40, 60, 60, col(*mix(SKIN, (255, 230, 200), 0.18)), col(*SKIN), mid=(0.55, col(*SKIN)))), ol=3.2)
    c.save(); c.clipPath(face, doAntiAlias=True)
    # sombra da franja + queixo + lado
    c.drawPath(shape([(-66, -40), (66, -40), (66, -6), (30, -14), (0, -8), (-30, -14), (-66, -6)], k=0.16), P(col(120, 70, 50, 70 + int(60 * fear))))
    c.drawPath(shape([(-40, 80), (0, 92), (40, 80), (30, 100), (-30, 100)], k=0.2), P(col(*SKIN_SH, 110)))
    c.drawPath(shape([(40, -50), (70, -30), (70, 50), (50, 56), (56, 0)], k=0.2), P(col(*SKIN_SH, 80)))
    if fear > 0:   # rubor de medo/olheiras
        for sx in (-1, 1):
            c.drawPath(shape([(sx * 14, 34), (sx * 30, 38), (sx * 46, 34)], closed=False), P(col(120, 70, 70, int(120 * fear)), 'stroke', 2.2))
    c.restore()
    # ---------- olhos ----------
    for sx in (-1, 1):
        cx, cy = sx * 30, 10
        rx = 19 * (1 + 0.12 * fear); ry = 21 * (1 + 0.28 * fear)
        bl = max(0.06, 1 - blink)
        c.save(); c.translate(cx, cy)
        eye = skia.Path(); eye.addOval(skia.Rect.MakeLTRB(-rx, -ry * bl, rx, ry * bl))
        c.save(); c.clipPath(eye, doAntiAlias=True)
        c.drawPath(eye, P(col(250, 250, 252)))
        # sombra da pálpebra no globo
        c.drawRect(skia.Rect.MakeLTRB(-rx, -ry, rx, -ry * 0.35), P(col(60, 40, 60, 40)))
        irr = 13.5 * (1 - 0.30 * fear)
        ix, iy = look[0] * 7.5, look[1] * 6.0 + 1
        iris = skia.Path(); iris.addOval(skia.Rect.MakeLTRB(ix - irr, iy - irr * 1.18, ix + irr, iy + irr * 1.18))
        c.drawPath(iris, P(shader=rad(ix, iy, irr * 1.3, [(0, col(110, 70, 46)), (0.75, col(68, 42, 30)), (1, col(34, 22, 20))])))
        c.drawOval(skia.Rect.MakeLTRB(ix - irr * 0.46 * (1 - .35 * fear), iy - irr * 0.52, ix + irr * 0.46 * (1 - .35 * fear), iy + irr * 0.52), P(col(8, 6, 10)))
        c.drawCircle(ix + irr * 0.45, iy - irr * 0.5, irr * 0.32, P(col(255, 255, 255)))
        c.drawCircle(ix - irr * 0.38, iy + irr * 0.5, irr * 0.17, P(col(255, 255, 255, 210)))
        c.restore()
        # contorno / pálpebra superior grossa + cílios
        up = shape([(-rx - 1, 2), (-rx * 0.92, -ry * bl * 0.45), (-rx * 0.6, -ry * bl * 0.86), (-rx * 0.2, -ry * bl * 1.0), (rx * 0.25, -ry * bl * 1.0),
                    (rx * 0.62, -ry * bl * 0.84), (rx * 0.93, -ry * bl * 0.42), (rx + 1, 2)], closed=False, k=0.17)
        c.drawPath(up, P(OUTLINE, 'stroke', 5.0 - 1.0 * fear))
        c.drawPath(shape([(-rx, 2), (-rx * 0.9, ry * bl * 0.55), (-rx * 0.5, ry * bl * 0.92), (0, ry * bl * 1.0), (rx * 0.5, ry * bl * 0.92), (rx * 0.9, ry * bl * 0.55), (rx, 2)], closed=False, k=0.17),
                   P(col(70, 40, 40, 120), 'stroke', 1.6))
        c.drawLine(sx * rx + sx * 0.5, 0, sx * (rx + 7), -6 - 3 * fear, P(OUTLINE, 'stroke', 3.4))
        c.restore()
    # ---------- nariz / boca ----------
    c.drawPath(shape([(-3, 36), (5, 44), (-1, 47)], closed=False), P(col(*SKIN_SH), 'stroke', 2.4))
    my = 64
    if mouth < 0.08:
        c.drawPath(shape([(-14, my - 1), (0, my + 3), (14, my - 2)], closed=False), P(col(80, 36, 36), 'stroke', 3.0))
    else:
        mh = 6 + 26 * mouth; mw = 12 + 8 * mouth
        m = shape([(-mw, my - 2), (0, my - 5 + (0)), (mw, my - 2), (mw * 0.8, my + mh * 0.75), (0, my + mh), (-mw * 0.8, my + mh * 0.75)], k=0.2)
        c.drawPath(m, P(col(70, 22, 30)))
        c.save(); c.clipPath(m, doAntiAlias=True)
        c.drawRect(skia.Rect.MakeLTRB(-mw, my - 5, mw, my + 5 + 3 * mouth), P(col(244, 244, 246)))   # dentes de cima
        c.drawOval(skia.Rect.MakeLTRB(-mw * 0.6, my + mh * 0.55, mw * 0.6, my + mh * 1.2), P(col(180, 70, 80)))
        c.restore()
        c.drawPath(m, P(OUTLINE, 'stroke', 2.8))
    # suor
    if sweat > 0:
        for (dx, dy, s_) in [(-54, -20, 1.0), (58, 10, 0.8)]:
            y = dy + sweat * 38 * s_
            c.drawPath(shape([(dx, y - 11, 1), (dx + 5.5, y + 2), (dx, y + 8), (dx - 5.5, y + 2)], k=0.2), P(col(200, 232, 255, int(210 * min(1, sweat * 3)))))
            c.drawCircle(dx - 1.5, y + 2, 1.6, P(col(255, 255, 255, 200)))
    # ---------- franja ----------
    locks = [(-72, -46, -62 + ho[0] * .5, -14 + ho[1] * .5), (-54, -22, -40 + ho[0] * .6, -42 + ho[1] * .5), (-34, -2, -16 + ho[0] * .5, -50 + ho[1] * .6),
             (-10, 24, 8 + ho[0] * .5, -44 + ho[1] * .5), (14, 46, 34 + ho[0] * .6, -48 + ho[1] * .5), (38, 70, 62 + ho[0] * .5, -16 + ho[1] * .5)]
    for (a, b_, tx, ty) in locks:
        outlined(c, [_lock(a, b_, tx, ty, -74)], P(col(*HAIR)), ol=2.6)
    # ---------- sobrancelhas ----------
    for sx in (-1, 1):
        r = brow
        pin = (sx * (14 - 2 * fear), -30 - 4 * r - 9 * fear)
        pmid = (sx * 30, -37 - 5 * r - 6 * fear)
        pout = (sx * (50 + 2 * fear), -29 - 3 * r + 2 * fear)
        c.drawPath(shape([pin, pmid, pout], closed=False), P(col(*HAIR), 'stroke', 5.0))
    c.drawPath(shape([(-40, -96), (-18, -108), (8, -112)], closed=False), P(col(*HAIR_HI, 150), 'stroke', 3))
    c.drawPath(shape([(-66, -70), (-58, -92)], closed=False), P(col(*HAIR_HI, 110), 'stroke', 2.4))
    c.restore()
