"""Helpers do estúdio (reconstruídos): tempo, curvas, formas, luz, pós."""
import math
import numpy as np
import skia
from scipy.interpolate import PchipInterpolator

W, H = 1280, 720
FPS = 30

# ---------- tempo / curvas ----------
def clamp(x, a=0.0, b=1.0):
    return a if x < a else b if x > b else x

def sm(a, b, t):
    """smootherstep entre a e b"""
    if b == a:
        return 1.0 if t >= b else 0.0
    x = clamp((t - a) / (b - a))
    return x * x * x * (x * (x * 6 - 15) + 10)

def lerp(a, b, t):
    return a + (b - a) * t

def K(pts):
    """Hermite monótono por keyframes [(t, v), ...]; v escalar ou tupla."""
    ts = np.array([p[0] for p in pts], float)
    vs = np.array([p[1] for p in pts], float)
    f = PchipInterpolator(ts, vs, axis=0, extrapolate=False)
    t0, t1 = ts[0], ts[-1]
    def g(t):
        t = min(max(t, t0), t1)
        r = f(t)
        return float(r) if np.ndim(r) == 0 else r
    return g

def hash01(n):
    n = (int(n) * 374761393 + 668265263) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    n ^= n >> 16
    return (n & 0xFFFF) / 65535.0

class Follower:
    """sistema de 2ª ordem: x persegue u(t); usado em cabelo, capuz, bolsa."""
    def __init__(self, hz, zeta):
        self.w = 2 * math.pi * hz
        self.z = zeta

def simulate(fn, t0, t1, hz, zeta, dt=1 / 240.0):
    """fn(t)-> np.array alvo. retorna função t-> deslocamento (x - alvo)."""
    w, z = 2 * math.pi * hz, zeta
    n = int((t1 - t0) / dt) + 2
    u0 = np.asarray(fn(t0), float)
    x = u0.copy(); v = np.zeros_like(u0)
    out = np.zeros((n,) + u0.shape)
    for i in range(n):
        t = t0 + i * dt
        u = np.asarray(fn(t), float)
        a = w * w * (u - x) - 2 * z * w * v
        v += a * dt
        x += v * dt
        out[i] = x - u
    def at(t):
        f = clamp((t - t0) / dt, 0, n - 1.001)
        i = int(f); r = f - i
        return out[i] * (1 - r) + out[i + 1] * r
    return at

# ---------- cor / paint ----------
def col(r, g=None, b=None, a=255):
    if g is None:
        r, g, b = r[:3]
    return skia.ColorSetARGB(int(a), int(r), int(g), int(b))

def mix(c1, c2, t):
    return tuple(c1[i] + (c2[i] - c1[i]) * t for i in range(3))

def P(color=None, style='fill', w=1.0, blend=None, shader=None, cap=None, join=None, aa=True):
    p = skia.Paint(AntiAlias=aa)
    if color is not None:
        p.setColor(color)
    p.setStyle(skia.Paint.kFill_Style if style == 'fill' else skia.Paint.kStroke_Style)
    p.setStrokeWidth(w)
    if blend is not None:
        p.setBlendMode(blend)
    if shader is not None:
        p.setShader(shader)
    p.setStrokeCap(cap if cap is not None else skia.Paint.kRound_Cap)
    p.setStrokeJoin(join if join is not None else skia.Paint.kRound_Join)
    return p

def lin(x0, y0, x1, y1, c0, c1, mid=None):
    cols = [c0, c1]; pos = [0, 1]
    if mid is not None:
        cols = [c0, mid[1], c1]; pos = [0, mid[0], 1]
    return skia.GradientShader.MakeLinear([(x0, y0), (x1, y1)], cols, pos)

def rad(cx, cy, r, stops):
    """stops: [(pos, color), ...]"""
    return skia.GradientShader.MakeRadial((cx, cy), r, [s[1] for s in stops], [s[0] for s in stops])

# ---------- formas ----------
def poly(pts, close=True):
    p = skia.Path()
    p.moveTo(*pts[0][:2])
    for q in pts[1:]:
        p.lineTo(*q[:2])
    if close:
        p.close()
    return p

def shape(pts, closed=True, k=1 / 6.0):
    """Catmull-Rom -> cúbicas; ponto com 3º valor truthy vira quina viva."""
    n = len(pts)
    P_ = [np.array(q[:2], float) for q in pts]
    sharp = [len(q) > 2 and bool(q[2]) for q in pts]
    path = skia.Path()
    path.moveTo(*P_[0])
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        i0, i1, i2, i3 = (i - 1) % n, i, (i + 1) % n, (i + 2) % n
        if not closed:
            i0 = max(i - 1, 0); i3 = min(i + 2, n - 1)
        p0, p1, p2, p3 = P_[i0], P_[i1], P_[i2], P_[i3]
        c1 = p1 if sharp[i1] else p1 + (p2 - p0) * k
        c2 = p2 if sharp[i2] else p2 - (p3 - p1) * k
        path.cubicTo(c1[0], c1[1], c2[0], c2[1], p2[0], p2[1])
    if closed:
        path.close()
    return path

def xf(pts, ox, oy, ang=0.0, sx=1.0, sy=1.0):
    """transforma pontos locais -> mundo (rot em graus)"""
    a = math.radians(ang); ca, sa = math.cos(a), math.sin(a)
    out = []
    for q in pts:
        x, y = q[0] * sx, q[1] * sy
        r = (ox + x * ca - y * sa, oy + x * sa + y * ca)
        out.append(r + tuple(q[2:]))
    return out

def capsule_parts(p0, p1, w0, w1):
    """limb cônico: polígono + 2 círculos (para união por contorno)."""
    d = np.array(p1, float) - np.array(p0, float)
    L = np.hypot(*d) + 1e-6
    n = np.array([-d[1], d[0]]) / L
    a = np.array(p0) + n * w0 / 2; b = np.array(p0) - n * w0 / 2
    c = np.array(p1) - n * w1 / 2; e = np.array(p1) + n * w1 / 2
    return poly([a, e, c, b]), [(p0, w0 / 2), (p1, w1 / 2)]

OUTLINE = col(10, 10, 16)

def outlined(c, items, fill_paint, ol=3.2, outline=OUTLINE):
    """items: lista de paths ou (center, r). Contorno em união + preenchimento."""
    pol = P(outline, 'stroke', ol * 2, join=skia.Paint.kRound_Join)
    polf = P(outline, 'fill')
    for it in items:
        if isinstance(it, skia.Path):
            c.drawPath(it, polf); c.drawPath(it, pol)
        else:
            (x, y), r = it
            c.drawCircle(x, y, r, polf); c.drawCircle(x, y, r, pol)
    for it in items:
        if isinstance(it, skia.Path):
            c.drawPath(it, fill_paint)
        else:
            (x, y), r = it
            c.drawCircle(x, y, r, fill_paint)

def ik2(a, b, l1, l2, sign=1):
    """2 ossos: devolve junta. sign define para que lado dobra."""
    a = np.array(a, float); b = np.array(b, float)
    d = b - a
    dist = np.hypot(*d)
    dist = min(max(dist, 1e-3), l1 + l2 - 0.01)
    dist = max(dist, abs(l1 - l2) + 0.01)
    base = math.atan2(d[1], d[0])
    cosA = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)
    A = math.acos(clamp(cosA, -1, 1))
    ang = base + sign * A
    return a + l1 * np.array([math.cos(ang), math.sin(ang)])

# ---------- luz ----------
def darkness(c, ambient, lights, w=W, h=H):
    """camada escura com furos (DstOut) onde há luz. lights=[(x,y,r,I)]"""
    c.saveLayer(skia.Rect.MakeWH(w, h), None)
    c.drawColor(col(*ambient))
    for (x, y, r, I) in lights:
        if I <= 0.001:
            continue
        a = int(255 * min(I, 1))
        sh = rad(x, y, r, [(0, col(0, 0, 0, a)), (0.45, col(0, 0, 0, int(a * 0.55))), (1, col(0, 0, 0, 0))])
        c.drawRect(skia.Rect.MakeLTRB(x - r, y - r, x + r, y + r), P(blend=skia.BlendMode.kDstOut, shader=sh))
    c.restore()

def glow(c, x, y, r, color, a, sx=1.0, sy=1.0):
    c.save(); c.translate(x, y); c.scale(sx, sy)
    sh = rad(0, 0, r, [(0, col(*color, a)), (0.4, col(*color, a * 0.35)), (1, col(*color, 0))])
    c.drawCircle(0, 0, r, P(blend=skia.BlendMode.kPlus, shader=sh))
    c.restore()

# ---------- pós ----------
from scipy.ndimage import gaussian_filter

_vig = None
def vignette_mask(w=W, h=H, strength=0.55):
    global _vig
    if _vig is None:
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        r = np.hypot((xx - w / 2) / (w / 2), (yy - h / 2) / (h / 2))
        _vig = (1 - strength * np.clip(r - 0.35, 0, 1.2) ** 1.6)[..., None].astype(np.float32)
    return _vig

def post(img, frame, bloom=0.35, grain=0.022, chroma=1.2, vig=0.55):
    f = img.astype(np.float32) / 255.0
    # bloom em baixa resolução
    small = f[::4, ::4]
    br = np.clip(small - 0.45, 0, 1) * 1.6
    br = gaussian_filter(br, sigma=(5, 5, 0))
    br = np.repeat(np.repeat(br, 4, 0), 4, 1)[:f.shape[0], :f.shape[1]]
    f = f + br * bloom
    # aberração cromática leve
    if chroma:
        s = int(round(chroma))
        f[:, s:, 0] = f[:, :-s, 0] * 0 + f[:, :-s, 0]
        f[:, :-s, 2] = f[:, s:, 2]
    f = f * vignette_mask(f.shape[1], f.shape[0], vig)
    rng = np.random.default_rng(frame * 7 + 1)
    g = rng.normal(0, grain, f.shape[:2]).astype(np.float32)[..., None]
    f = f + g
    return np.clip(f * 255, 0, 255).astype(np.uint8)
