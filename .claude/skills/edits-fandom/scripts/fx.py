"""Efeitos do motor de edits. Cada um: f(im, c, **opcoes) -> im.
c = dict(t=tempo no take, T=tempo total, s=take, m=matte float 0-1 ou None, E=engine)."""
import math, functools, numpy as np, cv2

def _small(im, q): return cv2.resize(im, None, fx=q, fy=q, interpolation=cv2.INTER_AREA)
def _up(a, im): return cv2.resize(a, im.shape[1::-1], interpolation=cv2.INTER_LINEAR)
def folga(im): return float(np.clip(1.45 - im[::16, ::16].mean() / 125, .15, 1))      # cena ja clara recebe menos luz
def screen(im, a): return cv2.subtract(np.full_like(im, 255), cv2.multiply(255 - im, 255 - a, scale=1 / 255))
def env(t, t0=0., tau=.18): return math.exp(-(t - t0) / tau) if t >= t0 else 0.

def rays(im, c, amt=.8, cx=.5, cy=.45, tau=.25, base=.25, thr=150):
    """raios de luz saindo das partes claras, com pico na batida"""
    k = amt * (base + (1 - base) * max(env(c['t'], b, tau) for b in [0] + c['s']['pulses'] if c['t'] >= b)) * folga(im)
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
        e = (q[0] - int(16 * r * 2 * (s - .3)), q[1] + int(16 * r * 5 * sobe * 2)); k = tuple(int(u * b) for u in cor)
        if math.hypot(e[0] - q[0], e[1] - q[1]) < 40: cv2.circle(a, q, max(12, int(r * 13)), k, -1, cv2.LINE_AA, 4)      # risco curto demais vira anel vazio no cv2.line
        else: cv2.line(a, q, e, k, max(1, int(r * 1.6)), cv2.LINE_AA, 4)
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
            d = (-1, 1)[i % 2] * dist * W * ab * j / 2; M = np.float32([[1, 0, d], [0, 1, 0]]); mm = cv2.warpAffine(c['m'], M, (W, H), borderMode=1); gg = cv2.warpAffine(g, M, (W, H), borderMode=1)      # repete a borda: o corpo cortado pelo quadro nao vira bloco reto
            if abs(d) > 1: x = np.arange(W, dtype=np.float32); mm = mm * np.clip((x if d > 0 else W - 1 - x) / abs(d), 0, 1)[None] ** 2      # some aos poucos na faixa repetida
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

# ---------- segunda leva: tirados das referencias e da pesquisa ----------
@functools.lru_cache(64)
def ruido(w, h, cel, seed, esticar=1.):
    """manchas suaves 0-1; esticar>1 = manchas altas"""
    a = np.random.default_rng(seed).random((max(2, int(h / cel / esticar)) + 2, max(2, int(w / cel)) + 2)).astype(np.float32)
    a = cv2.resize(np.tile(a, (3, 1)), (w, h * 3), interpolation=cv2.INTER_CUBIC)[h:2 * h]      # repete na vertical sem emenda
    return np.clip((a - a.min()) / (a.max() - a.min()), 0, 1)
def _pico(c, tau, base=0.):
    return base + (1 - base) * max(env(c['t'], b, tau) for b in [0] + c['s']['pulses'] if c['t'] >= b)
def _risco(g):
    """traco preto do desenho, 1 = papel"""
    q = cv2.GaussianBlur(g, (0, 0), 1.3) - .97 * cv2.GaussianBlur(g, (0, 0), 3.4); return np.clip(1 + np.tanh(q * 26), 0, 1)
def _radial(E, W, H, cx, cy, seed, n=170, pot=2.5):
    gx, gy = E.grid(W, H); an = np.arctan2(gy - H * cy, gx - W * cx); r = np.hypot(gx - W * cx, gy - H * cy) / W
    return (np.random.default_rng(seed).random(n + 1) ** pot)[((an + math.pi) / (2 * math.pi) * (n - .01)).astype(int)], r

def ink(im, c, dur=.55, papel=(214, 232, 238), seed=3):
    """Ink Reveal: nasce em traco no papel e a cor escorre para dentro"""
    x = c['t'] / dur
    if x >= 1: return im
    H, W = im.shape[:2]; g = cv2.cvtColor(im, 6).astype(np.float32) / 255; li = _risco(g) * np.where(g < .16, .25, 1)
    p = li[..., None] * np.array(papel, np.float32) + (1 - li[..., None]) * np.array((40, 30, 34), np.float32)
    m = np.clip((x * 1.5 - .15 - ruido(W, H, 150, seed)) / .25, 0, 1); return c['E'].over(p, im, m)

def impact(im, c, dur=.1, em=(0.,), cx=.5, cy=.45, cor=(255, 255, 255), fps=24):
    """Impact Frame: 2 a 3 quadros so de preto e branco, invertendo"""
    for t0 in em:
        a = c['t'] - t0
        if 0 <= a < dur:
            H, W = im.shape[:2]; k = int(a * fps); g = cv2.GaussianBlur(cv2.cvtColor(im, 6), (0, 0), 1.6).astype(np.float32) / 255
            b = (g > np.clip(cv2.GaussianBlur(g, (0, 0), 60), .22, .7)).astype(np.float32); L, r = _radial(c['E'], W, H, cx, cy, int(c['T'] * 24)); f = (L > .5) & (r > .62 - .34 * L)
            if c['m'] is not None: f &= c['m'] < .5
            b = np.where(f, 0. if k % 2 else 1., b); b = 1 - b if k % 2 == 0 else b; b = cv2.GaussianBlur(b, (0, 0), .9)
            return (b[..., None] * np.array(cor, np.float32)).astype(np.uint8)
    return im

def speedlines(im, c, cx=.5, cy=.45, amt=.8, cor=(255, 255, 255), raio=.5, tau=None):
    """Speed Lines: riscos radiais atras da personagem"""
    k = amt * (_pico(c, tau) if tau else 1.)
    if k < .04: return im
    H, W = im.shape[:2]; L, r = _radial(c['E'], W, H, cx, cy, int(c['T'] * 20), 220, 3); f = np.clip((L - .35) * 3, 0, 1) * np.clip((r - raio + .22 * L) / .16, 0, 1) * k
    if c['m'] is not None: f = f * (1 - c['m'])
    return c['E'].over(im, np.full_like(im, 1) * np.array(cor, np.uint8), cv2.GaussianBlur(f.astype(np.float32), (0, 0), .8))

def _raio(R, a, b, rug=.22, niv=5):
    p = np.array([a, b], np.float32)
    for i in range(niv):
        d = p[1:] - p[:-1]; n = np.stack([-d[:, 1], d[:, 0]], -1); q = (p[1:] + p[:-1]) / 2 + n * R.normal(0, rug, (len(d), 1)); o = np.empty((len(p) + len(q), 2), np.float32); o[::2] = p; o[1::2] = q; p = o
    return p
def lightning(im, c, n=4, cor=(190, 255, 90), amt=1., tau=.3, base=.35, larg=2, fps=20):
    """Arc Lightning: raios que correm pelo contorno da personagem"""
    k = amt * _pico(c, tau, base); H, W = im.shape[:2]; R = np.random.default_rng(int(c['T'] * fps) * 7 + 1); a = np.zeros((540, 540, 3), np.uint8)
    pts = None
    if c['m'] is not None:
        cs, _ = cv2.findContours((cv2.resize(c['m'], (540, 540)) > .5).astype(np.uint8), 0, 1)
        if cs: pts = max(cs, key=len)[:, 0].astype(np.float32); pts = pts[(pts > 8).all(1) & (pts < 532).all(1)]
    for _ in range(n):
        if pts is not None and len(pts) > 60: i = int(R.integers(len(pts))); p, q = pts[i], pts[(i + int(R.integers(40, 40 + len(pts) // 5))) % len(pts)]
        else: p, q = R.random(2) * 540, R.random(2) * 540
        z = _raio(R, p, q, .25); cv2.polylines(a, [(z * 16).astype(np.int32)], False, cor, larg, cv2.LINE_AA, 4)
        if R.random() < .7: j = int(R.integers(len(z))); w = _raio(R, z[j], z[j] + R.normal(0, 70, 2), .25, 4); cv2.polylines(a, [(w * 16).astype(np.int32)], False, cor, 1, cv2.LINE_AA, 4)
    b = cv2.GaussianBlur(a, (0, 0), 5); d = cv2.GaussianBlur(a, (0, 0), 16); nuc = cv2.convertScaleAbs(cv2.cvtColor(cv2.cvtColor(a, 6), 8), alpha=.8)
    a = cv2.add(cv2.add(a, nuc), cv2.add(cv2.convertScaleAbs(b, alpha=2.), cv2.convertScaleAbs(d, alpha=1.8))); return screen(im, _up(cv2.convertScaleAbs(a, alpha=min(1, k)), im))

def aura(im, c, cor=(150, 255, 60), alt=1., amt=.9, tau=.4, base=.55):
    """Aura Flame: chama subindo por tras da personagem"""
    if c['m'] is None: return im
    H, W = im.shape[:2]; w = h = 270; m = cv2.resize(c['m'], (w, h), interpolation=cv2.INTER_AREA); gx, gy = c['E'].grid(w, h); T = c['T']; k = amt * _pico(c, tau, base); a = np.zeros((h, w), np.float32)
    o = int(T * 420) % h; nz = np.roll(ruido(w, h, 26, 5, 2.), -o, 0)
    for i in range(1, 15):
        u = i / 14; sx = (nz - .5) * 46 * u + 5 * math.sin(T * 9 + i * .5) * u; a = np.maximum(a, cv2.remap(m, gx + sx, gy + i * 6.2 * alt * (.45 + nz), 1, borderMode=cv2.BORDER_REPLICATE) * (1 - u) ** 1.1)
    a = cv2.GaussianBlur(np.maximum(a, cv2.GaussianBlur(m, (0, 0), 9) * .8), (0, 0), 1.8) * (.55 + .75 * nz)
    ch = (np.clip(a * 1.25, 0, 1)[..., None] * np.array(cor, np.float32) + np.clip(a - .62, 0, 1)[..., None] * 300) * k
    return c['E'].over(screen(im, _up(ch.clip(0, 255).astype(np.uint8), im)), im, c['m'])

def subjectlock(im, c, amt=1., ang=0., tau=.16, base=.25, radial=False):
    """Subject Lock: o fundo corre borrado e a personagem fica nitida"""
    if c['m'] is None: return im
    k = amt * _pico(c, tau, base); H, W = im.shape[:2]; f, d = _fundo(im, c['m']); bg = _small(c['E'].over(im, f, d), .5); h, w = bg.shape[:2]
    if radial:
        ac = np.zeros(bg.shape, np.float32)
        for i in range(12): z = 1 + .34 * k * i / 11; cv2.accumulate(cv2.warpAffine(bg, np.float32([[z, 0, w / 2 * (1 - z)], [0, z, h * .45 * (1 - z)]]), (w, h)), ac)
        bg = (ac / 12).astype(np.uint8)
    else:
        n = max(3, int(120 * k)) | 1; q = np.zeros((n, n), np.float32); a = math.radians(ang); r = (n - 1) / 2; cv2.line(q, (int(round(r - r * math.cos(a))), int(round(r - r * math.sin(a)))), (int(round(r + r * math.cos(a))), int(round(r + r * math.sin(a)))), 1.); bg = cv2.filter2D(bg, -1, q / q.sum(), borderType=cv2.BORDER_REFLECT_101)
    return c['E'].over(_up(bg, im), im, c['m'])

def smear(im, c, dur=.13, fim=True, dirc='U'):
    """Pixel Smear: a imagem estica em riscos na saida (ou na entrada)"""
    a = (c['t'] - (c['s']['dur'] - dur)) / dur if fim else 1 - c['t'] / dur
    if a <= 0: return im
    if dirc in 'LR': im = im.transpose(1, 0, 2)
    H = im.shape[0]; y0 = int((H - 1) * (1 - min(1, a) ** 1.4)); o = im.copy(); n = H - y0
    if n > 2: b = cv2.GaussianBlur(im[max(0, y0 - 3):y0 + 1].mean(0)[None].astype(np.float32), (0, 0), 1.2); o[y0:] = (b * np.linspace(1.12, .8, n, dtype=np.float32)[:, None, None]).clip(0, 255).astype(np.uint8)
    return np.ascontiguousarray(o.transpose(1, 0, 2) if dirc in 'LR' else o)

def duotone(im, c, dur=.3, t0=0., fps=15, pares=(((60, 10, 20), (90, 220, 255)), ((40, 20, 0), (230, 255, 120)), None)):
    """Duotone Flicker: pisca entre pares de cor"""
    a = c['t'] - t0
    if not 0 <= a < dur: return im
    p = pares[int(a * fps) % len(pares)]
    if p is None: return im
    x = np.linspace(0, 1, 256)[:, None] ** .9; return cv2.LUT(cv2.cvtColor(cv2.cvtColor(im, 6), 8), (np.array(p[0]) * (1 - x) + np.array(p[1]) * x).clip(0, 255).astype(np.uint8)[None])

def flare(im, c, amt=1., cor=(255, 190, 90), thr=205, tau=.3, base=.25):
    """Anamorphic Flare: risco horizontal de luz saindo dos brilhos"""
    k = amt * _pico(c, tau, base) * folga(im)
    if k < .04: return im
    a = cv2.subtract(cv2.cvtColor(_small(im, .25), 6), thr).astype(np.float32); b = cv2.blur(cv2.blur(a, (91, 1)), (61, 1)) * 5 + cv2.GaussianBlur(a, (0, 0), 7) * .9; b = cv2.GaussianBlur(b, (0, 0), .8)
    return screen(im, _up((np.minimum(b, 70)[..., None] / 45 * k * np.array(cor, np.float32) * .55).clip(0, 255).astype(np.uint8), im))

def shockwave(im, c, em=(0.,), cx=.5, cy=.5, amt=1., vel=2.2):
    """Shockwave: anel que entorta a imagem a partir do impacto"""
    H, W = im.shape[:2]; gx, gy = c['E'].grid(W, H); dx = gx - W * cx; dy = gy - H * cy; r = np.hypot(dx, dy) + 1; mx = my = 0; on = False; br = 0
    for t0 in em:
        a = c['t'] - t0
        if 0 <= a < .45: q = np.exp(-((r - a * vel * W) / (W * .07)) ** 2) * (1 - a / .45); mx = mx - dx / r * q * 60 * amt; my = my - dy / r * q * 60 * amt; br = br + q; on = True
    if not on: return im
    o = cv2.remap(im, (gx + mx).astype(np.float32), (gy + my).astype(np.float32), 1, borderMode=cv2.BORDER_REFLECT_101); return c['E'].mul(o, (1 + .5 * br * amt).astype(np.float32))

def chroma(im, c, amt=.012, tau=.2, base=.3):
    """Lens Chroma: cores separando nas bordas da lente"""
    k = amt * _pico(c, tau, base); H, W = im.shape[:2]; o = im.copy()
    for ch, z in ((0, 1 - k), (2, 1 + k)): o[..., ch] = cv2.warpAffine(im[..., ch], np.float32([[z, 0, W / 2 * (1 - z)], [0, z, H / 2 * (1 - z)]]), (W, H), borderMode=1)
    return o

FX = {k: v for k, v in globals().items() if callable(v) and k in ('rays zoomblur leak particulas contorno paralaxe clones rastro manga glitch negativo tiras grao '
      'ink impact speedlines lightning aura subjectlock smear duotone flare shockwave chroma').split()}
MATTE = {'contorno', 'paralaxe', 'clones', 'rastro', 'aura', 'subjectlock', 'lightning', 'speedlines'}
