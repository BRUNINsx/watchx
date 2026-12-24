"""Efeitos do motor de edits. Cada um: f(im, c, **opcoes) -> im.
c = dict(t=tempo no take, T=tempo total, s=take, m=matte float 0-1 ou None, E=engine)."""
import math, functools, numpy as np, cv2

def _small(im, q): return cv2.resize(im, None, fx=q, fy=q, interpolation=cv2.INTER_AREA)
def _up(a, im): return cv2.resize(a, im.shape[1::-1], interpolation=cv2.INTER_LINEAR)
def screen(im, a): return cv2.subtract(np.full_like(im, 255), cv2.multiply(255 - im, 255 - a, scale=1 / 255))
def env(t, t0=0., tau=.18): return math.exp(-(t - t0) / tau) if t >= t0 else 0.

def rays(im, c, amt=.8, cx=.5, cy=.45, tau=.25, base=.25, thr=150):
    """raios de luz saindo das partes claras, com pico na batida"""
    k = amt * (base + (1 - base) * max(env(c['t'], b, tau) for b in [0] + c['s']['pulses'] if c['t'] >= b))
    if k < .03: return im
    a = cv2.subtract(_small(im, .25), (thr,) * 3 + (0,)); h, w = a.shape[:2]; acc = np.zeros((h, w, 3), np.float32)
    for i in range(14):
        z = 1 + i * .055; M = np.float32([[z, 0, w * cx * (1 - z)], [0, z, h * cy * (1 - z)]])
        acc += cv2.warpAffine(a, M, (w, h)).astype(np.float32) * (1 - i / 14)
    return screen(im, _up((acc * k * .30).clip(0, 255).astype(np.uint8), im))

def zoomblur(im, c, amt=.10, tau=.10):
    """desfoque radial que solta na batida"""
    k = amt * env(c['t'], 0, tau)
    if k < .004: return im
    H, W = im.shape[:2]; acc = np.zeros(im.shape, np.float32)
    for i in range(9):
        z = 1 + k * i / 8; cv2.accumulate(cv2.warpAffine(im, np.float32([[z, 0, W / 2 * (1 - z)], [0, z, H / 2 * (1 - z)]]), (W, H)), acc)
    return (acc / 9).astype(np.uint8)

def leak(im, c, amt=.8, cor=(40, 110, 255), lado=1):
    """vazamento de luz de filme atravessando o quadro"""
    x = c['t'] / c['s']['dur']; W, H = 135, 135; gx, gy = c['E'].grid(W, H); a = np.zeros((H, W, 3), np.float32)
    for i, (y, r, v) in enumerate([(.2, .34, 1.), (.65, .5, .8), (.95, .3, 1.25)]):
        px = (-.25 + 1.5 * ((x * v + i * .13) % 1.2)); px = px if lado > 0 else 1 - px
        a += np.exp(-(((gx / W - px) / r) ** 2 + ((gy / H - y) / (r * 1.5)) ** 2) * 2)[..., None] * (np.array(cor, np.float32) if i % 2 == 0 else np.array(cor[::-1], np.float32) * .55)
    return screen(im, _up((a * amt * math.sin(math.pi * min(1, x * 1.02)) ** .6).clip(0, 255).astype(np.uint8), im))

@functools.lru_cache(16)
def _parts(n, seed): return np.random.default_rng(seed).random((n, 7))
def particulas(im, c, n=70, cor=(60, 150, 255), sobe=.35, seed=1, tam=1., amt=1., atras=False):
    """brasas / poeira / neve com profundidade e rastro. sobe<0 = cai"""
    a = np.zeros((540, 540, 3), np.uint8); T = c['T']
    for x, y, z, v, f, p, s in _parts(n, seed):
        d = .4 + 1.6 * z ** 2; yy = (y - T * sobe * (.4 + v) * d) % 1.15 - .07; xx = (x + .05 * math.sin(T * (1 + f * 2) + p * 6) + T * .06 * (s - .3)) % 1.1 - .05
        b = (.45 + .55 * math.sin(T * (5 + 9 * f) + p * 9) ** 2) * amt; q = (int(xx * 540 * 16), int(yy * 540 * 16)); r = tam * d
        e = (q[0] - int(16 * r * 2 * (s - .3)), q[1] + int(16 * r * 5 * sobe * 2)); cv2.line(a, q, e, tuple(int(u * b) for u in cor), max(1, int(r * 1.6)), cv2.LINE_AA, 4)
    a = cv2.add(a, cv2.convertScaleAbs(cv2.GaussianBlur(a, (0, 0), 5), alpha=1.6)); a = _up(a, im)
    if atras and c['m'] is not None: a = c['E'].mul(a, 1 - c['m'])
    return screen(im, a)

def contorno(im, c, cor=(60, 160, 255), larg=7, tau=.35, base=.25, desloca=0):
    """contorno neon em volta da personagem, com brilho"""
    if c['m'] is None: return im
    m = _small(c['m'], .5); k = base + (1 - base) * max(env(c['t'], b, tau) for b in [0] + c['s']['pulses'] if c['t'] >= b)
    ker = cv2.getStructuringElement(2, (larg, larg)); e = np.clip(cv2.dilate(m, ker) - m, 0, 1); g = np.clip(e * 1.1 + cv2.GaussianBlur(e, (0, 0), 6) * 2.2 + cv2.GaussianBlur(e, (0, 0), 20) * 2., 0, 1.6) * (1 - .8 * m) * k
    a = _up((g[..., None] * np.array(cor, np.float32) + (e * k * 150)[..., None]).clip(0, 255).astype(np.uint8), im); return screen(im, a)

def _fundo(im, m):
    """fundo sem a personagem (preenchido por borrao)"""
    q = _small(im, .125).astype(np.float32); w = np.clip(1 - _small(cv2.dilate(m, np.ones((25, 25))), .125), 0, 1)[..., None]
    f = cv2.GaussianBlur(q * w, (0, 0), 9) / (cv2.GaussianBlur(w[..., 0], (0, 0), 9)[..., None] + 1e-3); f = _up(f.clip(0, 255).astype(np.uint8), im)
    d = cv2.GaussianBlur(_small(cv2.dilate(m, np.ones((25, 25))), .25), (0, 0), 4); return f, _up(d, im)

def paralaxe(im, c, amt=.16, borra=2.5, dx=0.):
    """2.5D: o fundo afasta enquanto a personagem fica: da profundidade e fluidez"""
    if c['m'] is None: return im
    E = c['E']; f, d = _fundo(im, c['m']); bg = E.over(im, f, d); H, W = im.shape[:2]; x = c['t'] / c['s']['dur']; z = 1 + amt * (1 - (1 - x) ** 2)
    bg = cv2.warpAffine(bg, np.float32([[z, 0, W / 2 * (1 - z) + dx * W * (x - .5)], [0, z, H / 2 * (1 - z)]]), (W, H), borderMode=4)
    if borra: bg = _up(cv2.GaussianBlur(_small(bg, .5), (0, 0), borra), im)
    return E.over(bg, im, c['m'])

def clones(im, c, cores=((255, 120, 30), (30, 140, 255)), dist=.34, tau=.16):
    """copias coloridas da personagem abrindo para os lados, atras dela"""
    if c['m'] is None: return im
    E = c['E']; H, W = im.shape[:2]; o = im; g = cv2.cvtColor(im, 6).astype(np.float32) / 255; ab = 1 - env(c['t'], 0, tau); fim = np.clip((c['s']['dur'] - c['t']) / .12, 0, 1)
    for i, cor in enumerate(cores):
        for j in (2, 1):
            d = (-1, 1)[i % 2] * dist * W * ab * j / 2; M = np.float32([[1, 0, d], [0, 1, 0]]); mm = cv2.warpAffine(c['m'], M, (W, H)); gg = cv2.warpAffine(g, M, (W, H))
            o = E.over(o, (gg[..., None] ** .8 * 1.5 * np.array(cor, np.float32)).clip(0, 255), mm * (.42 if j == 2 else .7) * float(fim))
    return E.over(o, im, c['m'])

def rastro(im, c, n=4, dt=.045):
    """eco: posicoes anteriores da personagem ficam para tras"""
    E, s = c['E'], c['s']; H, W = im.shape[:2]; o = im
    for i in range(n, 0, -1):
        t = c['t'] - dt * i
        if t < 0: continue
        a = E.grade(E.warp(E.src_frame(s, t), s, t, blur=False), s['grade']); m = E.warp(E.src_frame(s, t, True), s, t, border=0, blur=False).astype(np.float32) / 255
        o = E.over(o, cv2.addWeighted(a, .6, np.full_like(a, (190, 90, 40)), .4, 0), m * (.5 - .09 * i))
    return E.over(o, im, c['m']) if c['m'] is not None else o

def manga(im, c, ate=1e9, papel=(222, 238, 244), de=0.):
    """vira pagina de manga: tinta, reticula e linhas de velocidade"""
    if not de <= c['t'] < ate: return im
    H, W = im.shape[:2]; g = cv2.bilateralFilter(cv2.cvtColor(im, 6), 7, 40, 7); g = cv2.createCLAHE(2.5, (6, 6)).apply(g).astype(np.float32) / 255
    gx, gy = c['E'].grid(W, H); p = 9.; u = (gx + gy) / p; v = (gx - gy) / p; dot = (np.sin(u * math.pi) * np.sin(v * math.pi) + 1) / 2
    ton = np.where(g > .62, 1., np.clip((g * 1.25 - dot * .75) * 6 + .5, 0, 1)); ton = np.where(g < .2, 0., ton)
    q = cv2.GaussianBlur(g, (0, 0), 1.2) - cv2.GaussianBlur(g, (0, 0), 3.2); ton *= np.clip(1 + q * 26, 0, 1)
    an = np.arctan2(gy - H * .45, gx - W / 2); r = np.hypot(gx - W / 2, gy - H * .45) / W; sd = int(c['T'] * 15); L = np.random.default_rng(sd).random(180) ** 2.5
    li = L[((an + math.pi) / (2 * math.pi) * 179.9).astype(int)]; f = (li > .45) & (r > .74 - .25 * li)
    if c['m'] is not None: f &= c['m'] < .5
    ton = np.where(f, 0, ton); return (ton[..., None] * np.array(papel, np.float32) + (1 - ton[..., None]) * np.array((26, 18, 20), np.float32)).astype(np.uint8)

def glitch(im, c, dur=.16, forca=1., t0=0.):
    a = c['t'] - t0
    if not 0 <= a < dur: return im
    R = np.random.default_rng(int(c['T'] * 30)); H, W = im.shape[:2]; o = im.copy()
    for _ in range(int(9 * forca)):
        y = int(R.integers(0, H - 20)); h = int(R.integers(10, 110)); d = int(R.normal(0, 90 * forca)); o[y:y + h] = np.roll(o[y:y + h], d, 1)
        if R.random() < .3: o[y:y + h // 3] = o[y:y + h // 3][:, :, ::-1]
    o = c['E'].rgbsplit(o, 14 * forca); o[::4] = (o[::4] * .72).astype(np.uint8); return o

def negativo(im, c, q=.035, t0=0.): return 255 - im if 0 <= c['t'] - t0 < q else im

def tiras(im, c, n=3, atraso=.07, lead=.16):
    """quadro dividido em tiras que entram em tempos diferentes, com zoom proprio"""
    E, s = c['E'], c['s']; H, W = im.shape[:2]; o = _up((cv2.GaussianBlur(_small(im, .125), (0, 0), 5) * .6).astype(np.uint8), im)
    for i in range(n):
        x0, x1 = W * i // n, W * (i + 1) // n; k = env(c['t'], i * atraso, .06) if c['t'] >= i * atraso else 1.; dy = int((-1) ** i * H * k); z = 1.35 - .35 * min(1, c['t'] / .45) if i != 1 else 1.
        a = cv2.warpAffine(im, np.float32([[z, 0, W / 2 * (1 - z)], [0, z, H / 2 * (1 - z) + dy]]), (W, H), borderValue=(0, 0, 0))
        y0, y1 = max(0, dy), min(H, H + dy)                # so a parte ja coberta pela tira; o resto fica no fundo borrado
        if y1 > y0: o[y0:y1, x0:x1] = a[y0:y1, x0:x1]
        g = int(5 * (1 - np.clip((c['t'] - .3) / .12, 0, 1)))
        if i and g: o[:, x0 - g:x0 + g] = 0
    return o

def grao(im, c, amt=.05):
    R = np.random.default_rng(int(c['T'] * 24) % 8); n = cv2.resize(R.normal(0, 255 * amt, (540, 540)).astype(np.float32), im.shape[1::-1]); return (im + n[..., None]).clip(0, 255).astype(np.uint8)

FX = {k: v for k, v in globals().items() if callable(v) and k in 'rays zoomblur leak particulas contorno paralaxe clones rastro manga glitch negativo tiras grao'.split()}
MATTE = {'contorno', 'paralaxe', 'clones', 'rastro'}
