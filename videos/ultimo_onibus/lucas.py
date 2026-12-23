"""Lucas — rig 2D no estilo da ficha (anime, contorno preto, sombreado suave).
Tudo é desenhado olhando para +x; quem chama espelha (scale -1) para olhar à esquerda.
Coordenadas locais: origem = ponto no chão sob o quadril; y negativo = para cima."""
import math
import numpy as np
import skia
from core import *

# paleta da ficha
HOOD = (30, 104, 112); HOOD_SH = (16, 62, 72); HOOD_HI = (58, 142, 148)
PANTS = (66, 66, 72); PANTS_SH = (38, 38, 46); PANTS_HI = (92, 92, 100)
SKIN = (222, 176, 136); SKIN_SH = (190, 140, 104)
HAIR = (20, 20, 27); HAIR_HI = (66, 70, 96)
BAG = (30, 30, 36); BAG_HI = (62, 62, 72)
WHITE = (238, 238, 242); BLACK = (22, 22, 28)

THIGH, SHIN, ANKLE = 86.0, 78.0, 18.0
UPARM, FOREARM = 56.0, 54.0
TORSO = 100.0

def R(a):
    a = math.radians(a)
    return np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])

def lim(c, p0, p1, w0, w1, base, shade, hi=None, ol=3.2):
    poly_, circ = capsule_parts(p0, p1, w0, w1)
    d = np.array(p1, float) - np.array(p0, float)
    L = np.hypot(*d) + 1e-6
    n = np.array([-d[1], d[0]]) / L
    mid = (np.array(p0) + np.array(p1)) / 2
    sh = lin(mid[0] - n[0] * w0 / 2, mid[1] - n[1] * w0 / 2, mid[0] + n[0] * w0 / 2, mid[1] + n[1] * w0 / 2,
             col(*base), col(*shade), mid=(0.45, col(*base)))
    outlined(c, [poly_] + circ, P(shader=sh), ol=ol)
    return n

# ---------------- mão ----------------
def hand_relaxed(c, wrist, ang, s=1.0, skin=SKIN, flip=1):
    """mão relaxada de perfil: punho frouxo + polegar; 4 dedos marcados."""
    c.save(); c.translate(*wrist); c.rotate(ang); c.scale(s, s * flip)
    palm = shape([(-3, -8), (8, -10), (19, -8), (25, -2), (24, 6), (16, 11), (4, 11), (-4, 6)])
    outlined(c, [palm], P(col(*skin)), ol=2.4)
    for i, (x0, y0) in enumerate([(12, -8), (15, -3), (15, 2), (13, 7)]):  # 4 dedos
        c.drawLine(x0, y0, x0 + 10, y0 + 1.5, P(col(*SKIN_SH), 'stroke', 1.8))
    th = shape([(0, 4), (10, 9), (19, 12), (22, 8), (14, 4)])
    outlined(c, [th], P(col(*skin)), ol=2.2)
    c.restore()

# ---------------- sapato ----------------
def shoe(c, ankle, ang, tone=1.0):
    c.save(); c.translate(*ankle); c.rotate(ang)
    body = shape([(-15, 6, 1), (-17, -6), (-12, -20), (2, -22), (8, -14), (22, -6), (38, 2), (47, 10), (47, 17, 1), (-14, 18, 1)], k=0.14)
    outlined(c, [body], P(col(*WHITE)), ol=3)
    # painel preto (colarinho + contraforte + swoosh)
    c.save(); c.clipPath(body, doAntiAlias=True)
    c.drawPath(poly([(-20, -10), (-12, -22), (3, -24), (6, -12), (-4, -6), (-12, 6), (-20, 8)]), P(col(*BLACK)))
    c.drawPath(shape([(-6, 8), (10, 2), (26, 4), (34, 9), (22, 10), (8, 12)], k=0.12), P(col(*BLACK)))
    c.drawPath(poly([(-20, 14), (46, 14), (46, 20), (-20, 20)]), P(col(150, 150, 158)))
    c.drawPath(poly([(10, -12), (18, -9), (12, -5), (6, -8)]), P(col(*BLACK)))  # ilhós
    c.restore()
    c.drawPath(body, P(OUTLINE, 'stroke', 3))
    c.drawLine(-14, 14, 47, 14, P(OUTLINE, 'stroke', 2))
    # cadarço
    for i in range(3):
        c.drawLine(6 + i * 5, -14 + i * 4, 12 + i * 5, -10 + i * 4, P(col(*BLACK), 'stroke', 1.4))
    c.restore()

# ---------------- cabeça de perfil ----------------
def head_profile(c, head, tilt, hairoff, blink=0.0, look=(0.0, 0.0), mouth=0.0, brow=0.0, sweat=0.0, wind=0.0):
    c.save(); c.translate(*head); c.rotate(tilt)
    ho = np.asarray(hairoff, float)
    # cabelo de trás (massa)
    back = shape([(-6, 8, 1), (-30, 12), (-37, -6), (-35, -24), (-22, -37), (-4, -42), (14, -39), (28, -31), (30, -14), (10, -6)], k=0.15)
    # pontas de trás balançam
    bk = [(-7 + ho[0] * .2, 9 + ho[1] * .1, 1), (-30 + ho[0] * .7, 14 + ho[1] * .7), (-40 + ho[0] * 1.0, -2 + ho[1] * .9), (-36, -24),
          (-22, -37), (-4, -42), (14, -39), (28, -31), (30, -14), (10, -6)]
    back = shape(bk, k=0.15)
    outlined(c, [back], P(col(*HAIR)), ol=2.6)
    # pescoço
    neck = poly([(-14, 20), (6, 18), (10, 44), (-12, 46)])
    outlined(c, [neck], P(col(*SKIN_SH)), ol=2.6)
    # orelha
    ear = shape([(-12, -2), (-6, -8), (0, -4), (0, 6), (-5, 12), (-11, 8)])
    outlined(c, [ear], P(col(*SKIN)), ol=2.2)
    c.drawLine(-9, 0, -3, 2, P(col(*SKIN_SH), 'stroke', 1.4))
    # rosto
    face = shape([(-20, -24), (8, -28), (21, -21), (26, -12), (25, -4), (32, 8, 1), (25, 11, 1), (27, 15), (24, 19), (27, 22), (23, 26),
                  (21, 32), (12, 35), (0, 31), (-10, 22), (-20, 6)], k=0.16)
    sh = lin(-20, 0, 30, 0, col(*SKIN_SH), col(*SKIN), mid=(0.35, col(*SKIN)))
    outlined(c, [face], P(shader=sh), ol=2.8)
    # sombra sob a franja
    c.save(); c.clipPath(face, doAntiAlias=True)
    c.drawPath(shape([(-20, -24), (26, -24), (26, -12), (14, -10), (0, -12), (-10, -8)]), P(col(0, 0, 0, 38)))
    c.restore()
    # olho (grande, de perfil)
    ex, ey = 15, -5
    c.save()
    eye = shape([(ex - 6, ey - 2), (ex - 3, ey - 9), (ex + 4, ey - 10), (ex + 9, ey - 4), (ex + 8, ey + 5), (ex + 2, ey + 10), (ex - 4, ey + 8), (ex - 7, ey + 3)], k=0.16)
    bl = 1 - 0.88 * blink
    c.translate(0, ey); c.scale(1, bl); c.translate(0, -ey)
    c.clipPath(eye, doAntiAlias=True)
    c.drawPath(eye, P(col(250, 250, 252)))
    ix, iy = ex + 3 + look[0] * 3.2, ey + 0.5 + look[1] * 3.0
    c.drawOval(skia.Rect.MakeLTRB(ix - 5.4, iy - 8, ix + 5.4, iy + 8.5), P(col(70, 44, 32)))
    c.drawOval(skia.Rect.MakeLTRB(ix - 2.8, iy - 4.4, ix + 2.8, iy + 4.4), P(col(10, 8, 12)))
    c.drawCircle(ix + 2.4, iy - 3.6, 1.9, P(col(255, 255, 255)))
    c.drawCircle(ix - 1.6, iy + 3.4, 1.0, P(col(255, 255, 255, 200)))
    c.restore()
    c.save(); c.translate(0, ey); c.scale(1, bl); c.translate(0, -ey)
    c.drawPath(eye, P(OUTLINE, 'stroke', 2.0))
    c.drawLine(ex - 7, ey - 3, ex + 4, ey - 10.5, P(OUTLINE, 'stroke', 3.4))   # pálpebra superior grossa
    c.drawLine(ex + 4, ey - 10.5, ex + 10, ey - 6, P(OUTLINE, 'stroke', 3.0))
    c.restore()
    # sobrancelha
    by = -19 - brow * 4
    c.drawPath(shape([(7, by + 2 + brow * 1.5), (15, by - 1), (24, by + 1 + brow * 2)], closed=False), P(col(*HAIR), 'stroke', 3.0))
    # nariz / boca
    c.drawLine(26, 8, 29, 9, P(col(*SKIN_SH), 'stroke', 1.6))
    if mouth < 0.1:
        c.drawPath(shape([(19, 25), (23, 26.5), (26.5, 25)], closed=False), P(col(70, 30, 30), 'stroke', 1.8))
    else:
        m = shape([(19, 24.5), (24, 23.5), (27, 25), (25, 28 + 4 * mouth), (21, 28 + 3 * mouth)], k=0.2)
        c.drawPath(m, P(col(60, 20, 26))); c.drawPath(m, P(OUTLINE, 'stroke', 1.8))
    # franja / cabelo da frente
    f = ho
    tips = [
        [(10, -36, 1), (30, -27), (34 + f[0] * .8, -12 + f[1] * .5, 1), (24, -20), (28 + f[0] * .6, -5 + f[1] * .4, 1), (18, -17), (20, -8 + f[1] * .2, 1), (10, -18), (4, -12, 1), (-6, -20)],
    ]
    fr = shape(tips[0] + [(-18, -22)], k=0.14)
    outlined(c, [fr], P(col(*HAIR)), ol=2.4)
    # topo volumoso com tufos
    top = shape([(-34, -8), (-39 + f[0] * .5, -24), (-33, -38 + f[1] * .3, 1), (-26, -42), (-20, -48 + f[1] * .4, 1), (-10, -43), (0, -52 + f[1] * .5, 1), (10, -43), (18, -47 + f[1] * .3, 1), (24, -38), (33 + f[0] * .6, -33 + f[1] * .3, 1), (28, -28), (6, -30), (-14, -26)], k=0.15)
    outlined(c, [top], P(col(*HAIR)), ol=2.6)
    # brilho do cabelo
    c.drawPath(shape([(-16, -40), (-4, -45), (8, -43)], closed=False), P(col(*HAIR_HI, 150), 'stroke', 2.2))
    c.drawPath(shape([(-26, -28), (-24, -37)], closed=False), P(col(*HAIR_HI, 120), 'stroke', 1.8))
    if sweat > 0:
        sx_, sy_ = -8 + 0, -18 + sweat * 36
        c.drawPath(shape([(sx_, sy_ - 7, 1), (sx_ + 3.4, sy_ + 1), (sx_, sy_ + 5), (sx_ - 3.4, sy_ + 1)], k=0.2), P(col(190, 225, 255, int(200 * min(1, sweat * 3)))))
    c.restore()

# ---------------- corpo completo de perfil ----------------
def lucas_profile(c, pose, alpha=1.0):
    """pose: dict em coordenadas locais (origem no chão sob o quadril)."""
    hip = np.array(pose['hip'], float)
    lean = pose.get('lean', 4.0)
    tilt = pose.get('headtilt', 0.0)
    breath = pose.get('breath', 0.0)
    sw = pose.get('sway', {})
    hair = sw.get('hair', np.zeros(2)); hood = sw.get('hood', np.zeros(2)); bag = sw.get('bag', np.zeros(2))
    Rt = R(lean)
    shoulder = hip + Rt @ np.array([-3.0, -94.0 - breath * 1.2])
    neckb = hip + Rt @ np.array([2.0, -104.0 - breath * 1.4])
    head = neckb + R(lean + tilt) @ np.array([5.0, -34.0])
    tl = pose.get('feet', {})
    fn, ff = np.array(tl['n']), np.array(tl['f'])
    an, af = tl.get('n_ang', 0.0), tl.get('f_ang', 0.0)
    An, Af = fn + np.array([0, -ANKLE]), ff + np.array([0, -ANKLE])   # origem do sapato
    jn, jf = An + np.array([0, -8.0]), Af + np.array([0, -8.0])       # fim da canela
    kn = ik2(hip + np.array([2.0, 0]), jn, THIGH, SHIN, sign=-1)   # joelho para frente
    kf = ik2(hip + np.array([-2.0, 0]), jf, THIGH, SHIN, sign=-1)

    def sleeve_arm(sh, tgt, near, flex_sign=1):
        el = ik2(sh, tgt, UPARM, FOREARM, sign=pose.get('elbow_sign', 1))
        return el

    # ---- braço de trás ----
    arms = pose['arms']
    sh_f = shoulder + Rt @ np.array([-2.0, 2.0])
    sh_n = shoulder + Rt @ np.array([0.0, 3.0])
    def reach(sh, t):
        t = np.array(t, float); d = t - sh; L = np.hypot(*d) + 1e-6
        mx = UPARM + FOREARM - 1.0
        return sh + d / L * min(L, mx)
    arms = dict(n=reach(sh_n, arms['n']), f=reach(sh_f, arms['f']))
    ef = ik2(sh_f, arms['f'], UPARM, FOREARM, sign=pose.get('elbow_sign', 1))
    en = ik2(sh_n, arms['n'], UPARM, FOREARM, sign=pose.get('elbow_sign', 1))
    far_shade = lambda base: mix(base, (0, 0, 0), 0.28)
    c.saveLayer(None, skia.Paint(Alpha=int(255 * alpha))) if alpha < 1 else c.save()

    # braço (longe)
    lim(c, sh_f, ef, 26, 24, far_shade(HOOD), far_shade(HOOD_SH))
    lim(c, ef, arms['f'], 23, 18, far_shade(HOOD), far_shade(HOOD_SH))
    hand_relaxed(c, arms['f'], pose.get('hand_f_ang', 70), 0.95, skin=mix(SKIN, (0, 0, 0), 0.25))
    # perna longe
    lim(c, hip + np.array([-2, 0]), kf, 33, 26, far_shade(PANTS), far_shade(PANTS_SH))
    lim(c, kf, jf, 26, 21, far_shade(PANTS), far_shade(PANTS_SH))
    shoe(c, Af, af)
    # perna perto
    lim(c, hip + np.array([2, 0]), kn, 35, 27, PANTS, PANTS_SH)
    # bolso cargo na coxa
    d = kn - hip; L = np.hypot(*d); ang = math.degrees(math.atan2(d[1], d[0]))
    c.save(); c.translate(*(hip + d * 0.5)); c.rotate(ang)
    pk = poly([(-12, -8), (14, -9), (14, 13), (-12, 14)])
    c.drawPath(pk, P(col(*mix(PANTS, PANTS_HI, .3)))); c.drawPath(pk, P(OUTLINE, 'stroke', 2.2))
    c.drawLine(-12, -1, 14, -1, P(OUTLINE, 'stroke', 1.6))
    c.drawLine(1, 3, 1, 9, P(col(*PANTS_SH), 'stroke', 1.2))
    c.restore()
    lim(c, kn, jn, 27, 22, PANTS, PANTS_SH)
    # dobra no joelho
    c.drawLine(kn[0] - 7, kn[1] - 6, kn[0] + 7, kn[1] + 4, P(col(*PANTS_SH, 180), 'stroke', 1.6))
    shoe(c, An, an)

    # ---- capuz (atrás do pescoço) ----
    c.save(); c.translate(*neckb); c.rotate(lean)
    hd = shape([(-4, -4), (-18, -1), (-36 + hood[0] * .5, -8 + hood[1] * .4), (-40 + hood[0] * .8, -22 + hood[1] * .7), (-26 + hood[0] * .5, -36 + hood[1] * .6), (-6, -34), (10, -26), (12, -8)], k=0.17)
    outlined(c, [hd], P(shader=lin(-40, -30, 10, 0, col(*HOOD_SH), col(*HOOD))), ol=3)
    c.drawPath(shape([(-30 + hood[0] * .5, -14 + hood[1] * .4), (-14, -20), (4, -14)], closed=False), P(col(*HOOD_SH), 'stroke', 2.0))
    c.restore()

    # ---- tronco ----
    c.save(); c.translate(*hip); c.rotate(lean)
    bx = 1 + 0.015 * breath
    c.scale(bx, 1)
    tor = shape([(-31, 9, 1), (-34, -30), (-33, -76), (-26, -98), (-8, -106), (11, -104), (26, -90), (34, -66), (38, -36), (37, -8), (33, 9, 1)], k=0.15)
    shd = lin(-38, -60, 40, -40, col(*HOOD_SH), col(*HOOD), mid=(0.55, col(*HOOD)))
    outlined(c, [tor], P(shader=shd), ol=3.2)
    c.save(); c.clipPath(tor, doAntiAlias=True)
    # luz de topo no ombro
    c.drawPath(shape([(-26, -100), (6, -106), (28, -94), (10, -90), (-14, -88)], k=0.2), P(col(*HOOD_HI, 150)))
    # barra do moletom
    c.drawPath(poly([(-40, -3), (42, -3), (42, 18), (-40, 18)]), P(col(*HOOD_SH, 200)))
    c.drawLine(-40, -3, 42, -3, P(OUTLINE, 'stroke', 1.8))
    # bolso canguru
    c.drawPath(shape([(8, -30), (28, -34), (40, -26), (40, 2), (8, 4)], k=0.12), P(col(*HOOD_SH, 90)))
    c.drawLine(10, -29, 40, -22, P(OUTLINE, 'stroke', 1.8))
    # dobras
    c.drawPath(shape([(-30, -50), (-12, -44), (-6, -26)], closed=False), P(col(*HOOD_SH, 160), 'stroke', 2.0))
    c.drawPath(shape([(-28, -72), (-14, -66)], closed=False), P(col(*HOOD_SH, 130), 'stroke', 1.6))
    c.restore()
    # cordões
    c.drawLine(12, -98, 14 + hood[0] * 0.1, -64, P(col(220, 224, 226), 'stroke', 2.0))
    c.drawLine(18, -98, 21 + hood[0] * 0.1, -58, P(col(220, 224, 226), 'stroke', 2.0))
    c.restore()

    # ---- bolsa (preta) pendurada no quadril ----
    bpos = hip + Rt @ np.array([-18.0, -18.0]) + np.array(bag) * 1.0
    bang = lean * 0.4 + bag[0] * 0.9
    c.save(); c.translate(*bpos); c.rotate(bang)
    bg = shape([(-22, -14), (18, -16), (24, 6), (20, 22), (-20, 24), (-26, 4)], k=0.1)
    outlined(c, [bg], P(shader=lin(-24, -14, 24, 24, col(*BAG_HI), col(*BAG))), ol=3)
    c.drawPath(shape([(-22, -6), (20, -8)], closed=False), P(OUTLINE, 'stroke', 2.0))
    c.drawRect(skia.Rect.MakeLTRB(-4, -10, 8, 0), P(col(60, 60, 68)))
    c.restore()
    # alça: do ombro à bolsa
    sa = shoulder + Rt @ np.array([10.0, -4.0])
    sb = bpos + np.array([-4.0, -13.0])
    st = skia.Path(); st.moveTo(*sa); st.quadTo((sa[0] + sb[0]) / 2 + 8, (sa[1] + sb[1]) / 2 - 3, sb[0], sb[1])
    c.drawPath(st, P(OUTLINE, 'stroke', 8)); c.drawPath(st, P(col(*BAG_HI), 'stroke', 4.2, cap=skia.Paint.kButt_Cap))

    # ---- braço perto ----
    lim(c, sh_n, en, 29, 26, HOOD, HOOD_SH)
    lim(c, en, arms['n'], 25, 19, HOOD, HOOD_SH)
    # punho do moletom
    d2 = np.array(arms['n']) - en; a2 = math.degrees(math.atan2(d2[1], d2[0]))
    c.save(); c.translate(*arms['n']); c.rotate(a2)
    c.drawRoundRect(skia.Rect.MakeLTRB(-8, -11, 4, 11), 3, 3, P(col(*HOOD_SH))); c.drawRoundRect(skia.Rect.MakeLTRB(-8, -11, 4, 11), 3, 3, P(OUTLINE, 'stroke', 2.2))
    c.restore()
    if pose.get('hand_n', True):
        hand_relaxed(c, arms['n'] + (d2 / (np.hypot(*d2) + 1e-6)) * 2, pose.get('hand_n_ang', a2), 1.0)
    if pose.get('phone'):
        pp = pose['phone']
        c.save(); c.translate(*pp['pos']); c.rotate(pp.get('ang', 0))
        c.drawRoundRect(skia.Rect.MakeLTRB(-6, -20, 8, 20), 3, 3, P(col(16, 16, 22))); c.drawRoundRect(skia.Rect.MakeLTRB(-6, -20, 8, 20), 3, 3, P(OUTLINE, 'stroke', 1.8))
        c.drawRoundRect(skia.Rect.MakeLTRB(-4, -18, 6, 18), 2, 2, P(col(130, 190, 255, int(220 * pp.get('on', 1)))))
        c.restore()
    # ---- cabeça ----
    head_profile(c, head, lean + tilt, hair, blink=pose.get('blink', 0), look=pose.get('look', (0, 0)), mouth=pose.get('mouth', 0),
                 brow=pose.get('brow', 0), sweat=pose.get('sweat', 0))
    c.restore()
    return dict(head=head, hip=hip, shoulder=shoulder)
