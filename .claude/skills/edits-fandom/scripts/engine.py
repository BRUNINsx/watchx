"""Motor de edits (AMV / fandom): cortes na batida, velocity, camera com motion blur,
transicoes, recorte de personagem, correcao de cor, texto. Uso: ver SKILL.md."""
import os, math, subprocess, functools
import numpy as np, cv2
from multiprocessing import Pool
from PIL import Image, ImageDraw, ImageFont
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fx import FX, MATTE, ruido

cv2.setNumThreads(1)
SUAVE = (.165, .085)       # s antes do take: comeco e fim da fusao do zoom suave (suaveI aproxima, suaveO afasta)
OUT_FADE = .17          # s: aceleracao da camera antes do corte
IN_TAU = .076           # s: assentamento da camera depois do corte
P = None                # projeto atual (herdado pelos workers via fork)


# ---------- fonte: decodifica, estima fluxo e recorta ----------
def decode(src, t0, dur, crop=None, fps=24):
    w, h = map(int, subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
              'stream=width,height', '-of', 'csv=p=0', src]).decode().strip().strip(',').split(',')[:2])
    x0, cw = crop or (0, w)
    n = max(2, int(math.ceil(dur * fps)) + 1)
    # -noautorotate nao e usado: clipe de celular ja sai em pe
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', f'{t0:.4f}', '-i', src, '-frames:v', str(n), '-vf',
              f'fps={fps},crop={cw}:{h}:{x0}:0', '-pix_fmt', 'bgr24', '-f', 'rawvideo', '-'], capture_output=True).stdout
    fr = np.frombuffer(raw, np.uint8)
    fr = fr[:len(fr) // (cw * h * 3) * cw * h * 3].reshape(-1, h, cw, 3)
    if not len(fr):
        raise SystemExit(f'nenhum quadro em {src} @ {t0}')
    return fr


def _flow(ab):
    a, b = ab
    g = [cv2.cvtColor(cv2.resize(x, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA), 6) for x in (a, b)]
    if cv2.absdiff(*g).mean() > 38:      # corte dentro do take: nao interpola
        return None
    d = cv2.DISOpticalFlow_create(cv2.DISOPTICAL_FLOW_PRESET_MEDIUM)
    return np.concatenate([cv2.resize(cv2.GaussianBlur(d.calc(a, b, None), (0, 0), 1.2), None, fx=.5, fy=.5) for a, b in (g, g[::-1])], -1)


def _matte(args):
    model, imgs = args
    import onnxruntime as ort
    so = ort.SessionOptions(); so.intra_op_num_threads = 1
    s = ort.InferenceSession(model, so)
    r = []
    for im in imgs:
        h, w = im.shape[:2]
        x = cv2.cvtColor(cv2.resize(im, (1024, 1024)), 4).astype(np.float32) / 255
        x = ((x - .5) if 'anime' not in model else (x - (.485, .456, .406))).astype(np.float32).transpose(2, 0, 1)[None]
        m = s.run(None, {s.get_inputs()[0].name: x})[0][0, 0]
        m = (m - m.min()) / max(1e-6, m.max() - m.min())
        r.append((np.clip((cv2.resize(m, (w, h)) - .15) / .7, 0, 1) * 255).astype(np.uint8))
    return r


# ---------- velocity ----------
def src_time(s, tl):
    """tempo de fonte (s) andado em tl: rapido nas pontas, lento no meio."""
    a, m, b = s['speed']; D = s['dur']; k = .10
    f = lambda x: m * x + (a - m) * k * (1 - math.exp(-max(x, 0) / k)) + (b - m) * k * (math.exp(-(D - x) / k) - math.exp(-D / k))
    return f(tl) if 0 <= tl <= D else (a * tl if tl < 0 else f(D) + b * (tl - D))


def quadro(s, t):
    """tempo de fonte (s, desde o 1o quadro lido) -> indice em frames, que pode ter perdido os repetidos."""
    return float(np.interp(t, s['ts'], np.arange(len(s['ts']))))


def sem_repetidos(fr, fps):
    """Clipe de 24 q/s dentro de um de 30/60 repete quadros e o movimento engasga: tira os repetidos e espalha o tempo por igual."""
    g = fr[:, ::4, ::4].astype(np.int16); novo = np.r_[True, np.abs(np.diff(g, axis=0)).mean((1, 2, 3)) >= .08]; i = np.flatnonzero(novo)
    if len(i) < 8 or len(i) == len(fr): return fr, np.arange(len(fr)) / fps
    p = np.r_[i[0] - (i[2] - i[0]) / 2 * np.array([2, 1]), i, i[-1] + (i[-1] - i[-3]) / 2 * np.array([1, 2])]
    return fr[i], np.maximum.accumulate(np.convolve(p, np.ones(5) / 5, 'valid')) / fps


def src_frame(s, tl, matte=False):
    F = s['mattes'] if matte else s['frames']
    f = np.clip(quadro(s, s['pre'] + src_time(s, tl)), 0, len(F) - 1.001)
    i = int(f); a = float(f - i)
    fl = s['flows'][i] if i < len(s['flows']) else None
    if a < .08 or a > .92 or fl is None:
        return F[int(round(f))]
    h, w = F[i].shape[:2]; fl = cv2.resize(fl, (w, h)) * 2.; gx, gy = grid(w, h)      # fluxo ida e volta (menos fantasma)
    A = cv2.remap(F[i], gx + fl[..., 2] * a, gy + fl[..., 3] * a, 1, borderMode=cv2.BORDER_REPLICATE)
    B = cv2.remap(F[i + 1], gx + fl[..., 0] * (1 - a), gy + fl[..., 1] * (1 - a), 1, borderMode=cv2.BORDER_REPLICATE)
    return cv2.addWeighted(A, 1 - a, B, a, 0)


@functools.lru_cache(8)
def grid(w, h):
    x, y = np.meshgrid(np.arange(w, dtype=np.float32), np.arange(h, dtype=np.float32))
    return x, y


# ---------- camera ----------
DIRS = dict(L=(-1, 0), R=(1, 0), U=(0, -1), D=(0, 1))
def cam(s, tl):
    """zoom, dx, dy (px de saida), rot (graus), bulge."""
    D, S = s['dur'], P['size'][0]
    e = math.exp(-max(tl, -.03) / IN_TAU)                   # passa um pouco de zero para o 1o quadro ja nascer com desfoque de movimento
    o = np.clip((tl - (D - OUT_FADE)) / OUT_FADE, 0, 1) ** 3
    z = s['zoom'] + s['drift'] * tl / D; dx = dy = rot = k = 0.
    ci, co = s['cut'], s['cut_out']; amt = s['amt']
    q = s['float']; g = s['start'] + tl                     # flutuacao continua, igual em todos os takes
    dx += q * 13 * math.sin(g * 2.3); dy += q * 9 * math.sin(g * 3.1 + 1); rot += q * .55 * math.sin(g * 1.9 + .5); z *= 1 + .02 * q
    if ci == 'zoomout': z *= 1 + .42 * amt * e
    elif ci == 'zoomin': z *= 1 - .30 * amt * e
    elif ci == 'lens': z *= 1 - .22 * amt * e; k += .55 * e
    elif ci == 'spin': rot += 24 * amt * e; z *= 1 + .3 * e
    elif ci == 'vortex': rot -= 85 * amt * e; z *= 1 - .42 * e                       # giro e zoom continuam do take que saiu
    elif ci == 'dolly': z *= 1 - .36 * amt * e; k += .25 * e                          # a camera atravessa um take e chega no outro
    elif ci[:4] == 'wipe': u = max(tl + s['lead'], 0) / .19; z *= 1 + .15 * (1 + u) * math.exp(-u)      # abre o quadro e assenta, sem tranco
    elif ci[:5] == 'suave': u = math.exp(-max(tl + SUAVE[0], 0) / .11); z *= 1 - .15 * u if ci[5] == 'I' else 1 + .26 * u
    elif ci[:4] == 'whip': v = DIRS[ci[4]]; dx -= v[0] * S * .95 * e; dy -= v[1] * S * .95 * e
    elif ci == 'streak': dx += S * .8 * e
    elif ci in ('flash', 'hard', 'mix', 'luma', 'blot'): z *= 1 + .16 * amt * e
    if co == 'zoomout': z *= 1 - .22 * o
    elif co == 'zoomin': z *= 1 + .55 * o
    elif co == 'lens': z *= 1 + .35 * o; k += .5 * o
    elif co == 'spin': rot -= 20 * o; z *= 1 + .3 * o
    elif co == 'vortex': rot += 80 * o; z *= 1 + .8 * o
    elif co == 'dolly': z *= 1 + 1.15 * o; k += .3 * o
    elif co[:4] == 'wipe':
        q = np.clip((tl - D + .42) / .42, 0, 1) ** 2.2; v = DIRS[co[4]]; z *= 1 + .13 * q; dx += v[0] * S * .10 * q; dy += v[1] * S * .10 * q
    elif co[:5] == 'suave': q = np.clip((tl - (D - SUAVE[1]) + .26) / .26, 0, 1) ** 2.4; z *= 1 + .29 * q if co[5] == 'I' else 1 - .15 * q
    elif co[:4] == 'whip': v = DIRS[co[4]]; dx += v[0] * S * .75 * o; dy += v[1] * S * .75 * o
    elif co == 'streak': dx -= S * .6 * o
    elif co in ('flash', 'luma', 'burn', 'blot'): z *= 1 + .14 * o
    for b in s['pulses']:
        if tl >= b: z *= 1 + .09 * math.exp(-(tl - b) / .075)
    if s['shake']:
        for t0 in [0] + s['pulses']:
            if tl >= t0:
                a = s['shake'] * math.exp(-(tl - t0) / .16); w = tl * 60
                dx += a * math.sin(w * 1.9 + 1); dy += a * math.sin(w * 2.6); rot += a * .05 * math.sin(w * 1.5 + 2)
    return z, dx, dy, rot, k


def warp(img, s, tl, extra=(0, 0), interp=1, border=cv2.BORDER_REFLECT_101, blur=True):
    W, H = P['size']; h, w = img.shape[:2]; base = max(H / h, W / w if s['fit'] else 0)
    cx = (s['cx'] + s['pan'] * np.clip(tl / s['dur'], 0, 1)) * s['srcw'] - s['x0']; cy = s['cy'] * h
    def M(t):
        z, dx, dy, r, _ = cam(s, t); q = base * z; c, d = math.cos(math.radians(r)) * q, math.sin(math.radians(r)) * q
        ex = extra(t) if callable(extra) else extra
        return np.array([[c, -d, W / 2 + dx + ex[0] - c * cx + d * cy], [d, c, H / 2 + dy + ex[1] - d * cx - c * cy]])
    f = 1 / P['fps']; A, B = M(tl), M(tl - f * P['shutter'])
    corner = np.array([[0, 0, 1], [w, 0, 1], [0, h, 1], [w, h, 1.]]).T
    mv = np.abs(A @ corner - B @ corner).max()
    n = int(np.clip(mv / 7, 1, 22)) if blur else 1
    if n == 1:
        return cv2.warpAffine(img, A, (W, H), flags=interp, borderMode=border)
    acc = np.zeros((H, W) + img.shape[2:], np.float32)
    for i in range(n):
        cv2.accumulate(cv2.warpAffine(img, M(tl - f * P['shutter'] * i / n), (W, H), flags=1, borderMode=border), acc)
    return (acc / n).astype(np.uint8)


def bulge(img, k):
    k = float(k)
    if abs(k) < .01: return img
    H, W = img.shape[:2]; gx, gy = grid(W, H); u = gx / W * 2 - 1; v = gy / H * 2 - 1; r = u * u + v * v
    f = 1 / (1 + k * r) * (1 + k * .55)
    return cv2.remap(img, (u * f + 1) * W / 2, (v * f + 1) * H / 2, 1, borderMode=cv2.BORDER_REFLECT_101)


# ---------- cor ----------
# contraste, brilho, saturacao, sombra BGR, luz BGR, glow, vinheta
GRADES = {
    'neutro':  (1.15, .00, 1.10, (0, 0, 0), (0, 0, 0), .18, .20),
    'dialogo': (1.18, .05, 1.10, (6, 2, 0), (-8, 2, 10), .16, .40),
    'quente':  (1.16, -.03, 1.06, (8, 0, 4), (-10, -4, 0), .17, .32),
    'frio':    (1.30, .07, 1.25, (14, 6, 0), (8, 4, -6), .32, .30),
    'papel':   (1.12, .00, .78, (10, 12, 14), (-30, -10, -4), .16, .16),
    'escuro':  (1.36, .10, 1.10, (6, 3, 0), (0, 0, 6), .30, .45),
}
@functools.lru_cache(32)
def _lut(g):
    c, b, _, sh, hi, *_ = GRADES[g]; x = np.linspace(0, 1, 256)
    y = np.clip((x + b * (1 - x) - .45) * c + .45, 0, None); y = np.clip(y, 0, 1)
    y = np.where(y > .8, .8 + (y - .8) * .9, y)
    return np.stack([np.clip(y * 255 + s * (1 - y) ** 2 + h * y ** 2, 0, 255) for s, h in zip(sh, hi)], -1).astype(np.uint8)[None]


def grade(img, g):
    _, _, sat, _, _, gl, vg = GRADES[g]
    img = cv2.LUT(img, _lut(g))
    if sat != 1:
        gray = cv2.cvtColor(cv2.cvtColor(img, 6), 8); img = cv2.addWeighted(img, sat, gray, 1 - sat, 0)
    q = P.get('nitidez', .38); img = cv2.addWeighted(img, 1 + q, cv2.GaussianBlur(img, (0, 0), 2.2), -q, 0)
    if gl:
        sm = cv2.resize(img, None, fx=.2, fy=.2, interpolation=cv2.INTER_AREA)
        gl *= float(np.clip(1.5 - sm.mean() / 115, .1, 1)); sm = cv2.subtract(sm, (90, 90, 90, 0)); sm = cv2.merge([cv2.GaussianBlur(sm[..., i], (0, 0), q) for i, q in enumerate((12, 10, 8))])      # azul espalha mais que vermelho
        img = cv2.add(img, cv2.convertScaleAbs(cv2.resize(sm, img.shape[1::-1]), alpha=gl * 1.9))
    return mul(img, vign(img.shape[1], img.shape[0], vg))


@functools.lru_cache(16)
def vign(W, H, a):
    gx, gy = grid(W, H); r = ((gx / W * 2 - 1) ** 2 + (gy / H * 2 - 1) ** 2) / 2
    return (1 - a * np.clip(r, 0, 1) ** 1.3).astype(np.float32)


def mul(img, m):
    return (img * (m[..., None] if getattr(m, 'ndim', 0) == 2 else m)).clip(0, 255).astype(np.uint8)


def over(bg, fg, a):
    a = a if a.ndim == 3 else a[..., None]
    return (bg * (1 - a) + fg * a).astype(np.uint8)


def rgbsplit(img, p):
    if abs(p) < .5: return img
    M = lambda d: np.float32([[1, 0, d], [0, 1, 0]]); o = img.copy(); wh = img.shape[1::-1]
    o[..., 2] = cv2.warpAffine(img[..., 2], M(p), wh, borderMode=1); o[..., 0] = cv2.warpAffine(img[..., 0], M(-p), wh, borderMode=1)
    return o


# ---------- texto ----------
@functools.lru_cache(256)
def text_img(txt, font, size, color=(255, 255, 255), glow=0, stretch=1., track=0):
    f = ImageFont.truetype(font, size); pad = 24 + glow * 3
    ws = [f.getlength(c) + track for c in txt]; w = int(sum(ws) if track else f.getlength(txt)); a, d = f.getmetrics()
    im = Image.new('L', (w + pad * 2, a + d + pad * 2)); dr = ImageDraw.Draw(im)
    if track:
        x = pad
        for c, cw in zip(txt, ws): dr.text((x, pad), c, 255, f); x += cw
    else: dr.text((pad, pad), txt, 255, f)
    m = np.array(im).astype(np.float32) / 255
    if stretch != 1: m = cv2.resize(m, None, fx=1, fy=stretch, interpolation=cv2.INTER_CUBIC).clip(0, 1)
    if glow: m = np.maximum(m, (cv2.GaussianBlur(m, (0, 0), glow) * .75).clip(0, 1))
    return m, np.array(color[::-1], np.float32)


def paste(img, m, col, x, y, op=1., cover=None):
    """cola a mascara m centrada em x,y; cover = matte que passa na frente do texto."""
    H, W = img.shape[:2]; h, w = m.shape; x0 = int(x - w / 2); y0 = int(y - h / 2)
    a, b, c, d = max(0, x0), max(0, y0), min(W, x0 + w), min(H, y0 + h)
    if c <= a or d <= b: return img
    mm = m[b - y0:d - y0, a - x0:c - x0] * op
    if cover is not None: mm = mm * (1 - cover[b:d, a:c])
    img[b:d, a:c] = over(img[b:d, a:c], np.broadcast_to(col, mm.shape + (3,)), mm)
    return img


def caption(img, c, t):
    """legenda que cresce palavra a palavra dentro de uma caixa preta."""
    n = sum(1 for w in c['times'] if t >= w)
    if not n or t >= c['end']: return img
    txt = ' '.join(c['words'][:n]); f = c['font']; size = c.get('size', 46); W, H = P['size']
    m, col = text_img(txt, f, size, c.get('cor', (255, 255, 255)), stretch=c.get('stretch', 1)); x, y = W / 2, H * c.get('y', .875)
    pad = 24; bw, bh = m.shape[1] / 2 - pad + c.get('folga', 14), m.shape[0] / 2 - pad + 2
    if c.get('alto'):                                    # caixa de altura fixa, centrada no colchete
        r = np.flatnonzero(text_img('[', f, size, stretch=c.get('stretch', 1))[0].max(1) > .5); bh = c['alto']; ty = y + m.shape[0] / 2 - (r[0] + r[-1]) / 2
    else: ty = y
    img = img.copy(); cv2.rectangle(img, (int(x - bw), int(y - bh)), (int(x + bw), int(y + bh)), (8, 8, 8), -1)
    age = t - c['times'][n - 1]
    return paste(img, m, col, x, ty, 1 if c.get('firme') else min(1, .45 + age / .07))      # firme: a frase nao pisca a cada palavra


def cards(img, s, tl):
    """photo dump: fotos com borda branca que estalam na tela, uma por vez."""
    W, H = P['size']; fim = s['dur'] - .35; k = cam(s, tl)[0] / cam(s, fim)[0] if s['cut_out'][:5] == 'suave' and tl > fim else 1      # as fotos acompanham o zoom de saida
    for i, (cd, tb) in enumerate(zip(s['cards'], s['card_times'])):
        if tl < tb: break
        a = tl - tb; mole = s.get('cards_suaves'); z = 1 + (.12 * math.exp(-a / .13) + .015 * a if mole else .55 * math.exp(-a / .04)); r = [-7, 5, -3, 8, -5, 3][i % 6]
        h, w = cd.shape[:2]; M = cv2.getRotationMatrix2D((w / 2, h / 2), r, z * k)
        x, y = s.get('card_pos', (.72, .5)); x += [0, .03, -.04, .02, -.02, .04][i % 6]; y += [-.10, -.03, .02, .07, -.05, .1][i % 6]
        x = .5 + (x - .5) * k; y = .5 + (y - .5) * k; M[0, 2] += W * x - w / 2; M[1, 2] += H * y - h / 2
        m = cv2.warpAffine(np.full((h, w), 255, np.uint8), M, (W, H)).astype(np.float32) / 255 * (min(1, a / .05) if mole else min(1, a / .03 + .4))
        sh = np.roll(cv2.resize(cv2.GaussianBlur(cv2.resize(m, None, fx=.25, fy=.25), (0, 0), 5), (W, H)), 10, 0) * .5
        img = mul(img, 1 - sh); img = over(img, cv2.warpAffine(cd, M, (W, H)), m)
    return img


# ---------- quadro ----------
def shot_img(s, tl, extra=(0, 0)):
    im = bulge(warp(src_frame(s, tl), s, tl, extra), cam(s, tl)[4]); im = grade(im, s['grade'])
    cover = None
    if s.get('mattes') is not None and s['precisa'] and tl >= -1e-6:
        cover = bulge(warp(src_frame(s, tl, True), s, tl, extra, border=cv2.BORDER_CONSTANT), cam(s, tl)[4]).astype(np.float32) / 255
    ctx = dict(t=max(tl, 0.), T=s['start'] + tl, s=s, m=cover, E=sys.modules[__name__])
    for f, o in s['fx']:
        if f in MATTE: im = FX[f](im, ctx, **o)                # os que mexem na personagem vem antes do texto
    for b in s.get('behind', []) if tl >= 0 else []:
        if tl >= b.get('t', 0):
            a = tl - b.get('t', 0); m, col = text_img(b['txt'], b['font'], b['size'], stretch=b.get('stretch', 1), glow=b.get('glow', 0), track=b.get('track', 0), color=b.get('cor', (255, 255, 255)))
            im = paste(im, m, col, P['size'][0] * b['x'] - 26 * min(1, a / s['dur']), P['size'][1] * b['y'] + 90 * math.exp(-a / .08), min(1, a / .1), cover if b.get('atras', True) else None)
    for f, o in s['fx']:
        if f not in MATTE: im = FX[f](im, ctx, **o)
    if s.get('cards'): im = cards(im, s, tl)
    if s.get('shrink'):       # o quadro encolhe no preto com borda macia e RGB split
        x = np.clip((tl - s['shrink']) / (s['dur'] - s['shrink']), 0, 1); q = 1 - .62 * (1 - (1 - x) ** 3)
        if x > 0:
            W, H = P['size']; M = np.float32([[q, 0, W / 2 * (1 - q)], [0, q, H / 2 * (1 - q)]])
            m = cv2.resize(cv2.GaussianBlur(cv2.warpAffine(np.full((H // 4, W // 4), 255, np.uint8), np.float32([[q * .94, 0, W / 8 * (1 - q * .94)], [0, q * .94, H / 8 * (1 - q * .94)]]), (W // 4, H // 4)), (0, 0), 7), (W, H)).astype(np.float32) / 255
            im = mul(rgbsplit(cv2.warpAffine(im, M, (W, H)), 9 * x), m * (1 - max(0, (x - .72) / .28)))
    return im


def blot(im, x, T, seed=11):
    """manchas pretas organicas; x: 0 = nada, 1 = tudo preto"""
    H, W = im.shape[:2]; h, w = H // 4, W // 4; N = ruido(w, h, 34, seed, 1.7); N = np.roll(N, int(T * 90), 0)
    m = np.clip((x * 1.15 - N) / .10, 0, 1); return mul(im, 1 - cv2.resize(cv2.GaussianBlur(m, (0, 0), 1.2), (W, H)))


def streak(im, x, T, papel=(222, 236, 238)):
    """quase tudo papel, com riscos horizontais correndo"""
    H, W = im.shape[:2]; R = np.random.default_rng(int(T * 60)); b = cv2.blur(im, (401, 1)); a = np.full_like(im, 1) * np.array(papel, np.uint8)
    m = np.zeros((H, W), np.float32)
    for _ in range(26): y = int(R.integers(H)); q = int(R.integers(W)); m[y:y + int(R.integers(2, 12)), q:q + int(R.integers(120, 700))] = R.random() * .8
    a = over(a, b, cv2.blur(m, (81, 3))); return cv2.addWeighted(im, 1 - x, a, x, 0)


def flip(im, a):
    """carta girando no eixo vertical; a em graus"""
    H, W = im.shape[:2]; c, d = math.cos(math.radians(a)), math.sin(math.radians(a)); f = 2.2; P0 = np.float32([[0, 0], [W, 0], [W, H], [0, H]]); q = []
    for x, y in P0: u, v = x - W / 2, y - H / 2; z = 1 + u * d / (W * f); q.append([W / 2 + u * c / z, H / 2 + v / z])
    M = cv2.getPerspectiveTransform(P0, np.float32(q)); bg = mul(cv2.resize(cv2.GaussianBlur(cv2.resize(im, None, fx=.125, fy=.125), (0, 0), 6), (W, H)), .35)
    return over(bg, cv2.warpPerspective(im, M, (W, H)), cv2.warpPerspective(np.ones((H, W), np.float32), M, (W, H)))


def frame(n):
    t = n / P['fps']; S = P['shots']; W, H = P['size']
    i = max([j for j, s in enumerate(S) if t >= s['start'] - 1e-6], default=0); s = S[i]; tl = t - s['start']
    if tl >= s['dur'] and i == len(S) - 1: im = np.zeros((H, W, 3), np.uint8)
    else: im = shot_img(s, tl)
    if i + 1 < len(S):                                  # transicoes que comecam antes do corte
        b = S[i + 1]; left = b['start'] - t
        if b['cut'] == 'cutout' and left < b['lead']:   # personagem do proximo take entra recortado
            x = 1 - left / b['lead']; v = DIRS.get(b.get('from', 'D'), (0, 0))
            ex = lambda q: (v[0] * W * 1.05 * (1 - np.clip(1 + q / b['lead'], 0, 1)) ** 2.2, v[1] * H * 1.05 * (1 - np.clip(1 + q / b['lead'], 0, 1)) ** 2.2)
            bg = grade(bulge(warp(src_frame(b, -left), b, -left, ex, border=cv2.BORDER_REPLICATE), 0), b['grade'])
            m = warp(src_frame(b, -left, True), b, -left, ex, border=cv2.BORDER_CONSTANT).astype(np.float32) / 255
            if b.get('from') == 'Z':                    # vem da camera: grande, girando e desfocado, e assenta
                q = (1 - x) ** 1.8; zz = 1 + 1.9 * q; R = cv2.getRotationMatrix2D((W / 2, H / 2), 28 * q, zz); R[1, 2] += H * .5 * q
                bg, m = (cv2.warpAffine(a, R, (W, H), borderMode=e) for a, e in ((bg, cv2.BORDER_REPLICATE), (m, cv2.BORDER_CONSTANT)))
                if q > .03: bg, m = (cv2.GaussianBlur(a, (0, 0), 12 * q) for a in (bg, m))
            if x < .3 and m.mean() < .35: bg = cv2.addWeighted(bg, .25, np.full_like(bg, 250), .75, 0)       # entra como silhueta clara
            im = over(mul(cv2.GaussianBlur(im, (0, 0), 1 + 7 * x), 1 - .25 * x), bg, m)
        if b['cut'][:4] == 'wipe' and left < b['lead']:      # Smooth Transition: o proximo take desliza por cima do atual com borda bem macia
            v = DIRS[b['cut'][4]]; sm = lambda q: (lambda q: q * q * (3 - 2 * q))(float(np.clip(q, 0, 1))); p = sm(1 - left / b['lead']); F = .19
            nb = shot_img(b, -left, lambda q: tuple(-d * L * .20 * (1 - sm(1 + q / b['lead'])) for d, L in zip(v, (W, H))))
            n, eixo = (W, 1) if v[0] else (H, 0); c = np.arange(n, dtype=np.float32) / n; c = c if sum(v) > 0 else 1 - c
            m = np.clip((p * (1 + F) - c) / F, 0, 1); m = m * m * (3 - 2 * m); im = over(im, nb, np.broadcast_to(m[None] if eixo else m[:, None], (H, W)))
        if b['cut'] == 'luma' and left < b['lead']:     # o proximo take vaza pelas sombras do atual
            x = 1 - left / b['lead']; g = cv2.GaussianBlur(cv2.cvtColor(im, 6), (0, 0), 14).astype(np.float32) / 255
            g = (g - g.min()) / max(.01, g.max() - g.min()); m = np.clip((x * 1.35 - g) / .22, 0, 1)
            im = over(im, shot_img(b, -left), m)
        if b['cut'][:5] == 'suave' and left < SUAVE[0]:      # zoom curto: os dois takes andam no mesmo sentido e se fundem no meio do movimento
            x = float(np.clip((SUAVE[0] - left) / (SUAVE[0] - SUAVE[1]), 0, 1)); x = x * x * (3 - 2 * x); im = cv2.addWeighted(im, 1 - x, shot_img(b, -left), x, 0)
        if b['cut'] == 'mix' and left < b['lead']:
            x = 1 - left / b['lead']; im = cv2.addWeighted(im, 1 - x, shot_img(b, -left), x, 0)
        if b['cut'] == 'blot' and left < .26: im = blot(im, min(1, (1 - left / .26) * 1.7) ** 1.3 if left > .06 else 1 - (1 - left / .06) * .25, t)      # fecha antes: na batida a imagem ja aparece
        if b['cut'] == 'streak' and left < .07: im = streak(im, (1 - left / .07) ** .8, t)
        if b['cut'][:4] == 'push' and left < .15:       # o proximo take empurra o atual, com desfoque na direcao
            x = 1 - left / .15; v = DIRS[b['cut'][4]]; f = lambda x: (x * x * (3 - 2 * x)) ** 1.3; o, ax = f(x), 1 if v[0] else 0; L = (W if ax else H); d = int(L * o)
            nb = shot_img(b, 0.); par = [im, nb] if v[0] + v[1] < 0 else [nb, im]; k = d if v[0] + v[1] < 0 else L - d
            q = max(1, int(L * (f(min(1, x + .11)) - o) * .9)); tira = np.concatenate(par, ax)
            tira = cv2.blur(tira, (q, 1) if ax else (1, q)); im = np.ascontiguousarray(tira[:, k:k + L] if ax else tira[k:k + L])
        if b['cut'] == 'flip' and left < .13: im = flip(im, 84 * (1 - left / .13) ** 2)
        if b['cut'] == 'burn' and left < .12: im = mul(im, 1 + 1.6 * (1 - left / .12) ** 3)
    if s['cut'] == 'cutout' and i and tl < .2 and s.get('mattes') is not None:      # o fundo novo abre em circulo por tras da personagem
        x = tl / .2; a = S[i - 1]; velho = mul(cv2.GaussianBlur(shot_img(a, min(a['dur'] - 1e-3, a['dur'] - .02)), (0, 0), 8), .75); gx, gy = grid(W, H)
        r = np.hypot(gx - W * .5, gy - H * .5) / W; c = np.clip((r - x ** 1.3 * .85) / .06, 0, 1); m = bulge(warp(src_frame(s, tl, True), s, tl, border=cv2.BORDER_CONSTANT), cam(s, tl)[4]).astype(np.float32) / 255
        im = over(im, velho, c * (1 - m))
    if s['cut'] == 'blot' and tl < .2: im = blot(im, .5 * (1 - tl / .2) ** 1.2, t)
    if s['cut'] == 'streak' and tl < .08: im = streak(im, .6 * (1 - tl / .08) ** 1.3, t)
    if s['cut'] == 'flip' and tl < .3: im = flip(im, -84 * math.exp(-tl / .055))
    if s['cut'] == 'burn' and tl < .2: im = mul(im, 1 + 1.6 * math.exp(-tl / .03))
    if s['cut'] == 'flash' or s.get('flash'):
        a = max(0, 1 - tl / .2) ** 1.6 * s.get('flash', .95); im = cv2.addWeighted(im, 1 - a, np.full_like(im, 246), a, 0) if a > .01 else im
    if s.get('strobe') and tl < s['strobe']:            # pisca inversao/cor a cada 2 quadros de 30
        q = int(tl * 15) % 3
        if q == 1: im = mul(im, np.array([.35, .8, 1.7], np.float32))
        if q == 2: im = mul(im, np.array([1.6, 1., .35], np.float32))
    e = s.get('split', 0) * (math.exp(-tl / .09) + (sum(math.exp(-(tl - b) / .09) for b in s['pulses'] if tl >= b)))
    im = rgbsplit(im, e)
    if t < P.get('fadein', 0): im = mul(im, t / P['fadein'])
    for c in P.get('captions', []):
        if c['times'][0] <= t < c['end']: im = caption(im, c, t)
    for f in P.get('layers', []): im = f(im, t)
    if P.get('marca_fixa') and not s.get('behind'):                 # so se pedirem marca o video todo; o padrao sao 2 aparicoes com behind=
        m, col = text_img(P['marca'], P['marca_fonte'], 58, stretch=1.35, glow=3, track=3); x = W * P.get('marca_x', .5)
        sb = np.clip(cv2.GaussianBlur(cv2.copyMakeBorder(m, 24, 24, 24, 24, cv2.BORDER_CONSTANT), (0, 0), 7) * 2.2, 0, 1)      # halo escuro: le-se tambem no claro
        im = paste(paste(im.copy(), sb, np.zeros(3, np.float32), x, H * .945, .62), m, col, x, H * .945, .85)
    return im.astype(np.uint8)


def _bytes(n): return frame(n).tobytes()


# ---------- preparo + render ----------
def prepare(proj):
    global P; P = proj; P.setdefault('fps', 60); P.setdefault('size', (1080, 1080)); P.setdefault('shutter', 1.5); P.setdefault('sfps', 24); P.setdefault('marca', 'brunx')
    S = P['shots']
    for i, s in enumerate(S):
        for k, v in dict(cx=.5, cy=.5, zoom=1., drift=.05, pan=0., speed=(1, 1, 1), cut='hard', float=1., fx=[], grade='neutro', shake=0, amt=1., fit=False, pulses=[], lead=0.).items(): s.setdefault(k, v)
        s['dur'] = (S[i + 1]['start'] if i + 1 < len(S) else P['end']) - s['start']
        if s['cut'][:5] == 'suave' and not s['lead']: s['lead'] = .30
        if s['cut'][:4] == 'wipe' and not s['lead']: s['lead'] = .30
        if s['cut'] in ('cutout', 'luma', 'mix') and not s['lead']: s['lead'] = dict(cutout=.24, luma=.22, mix=.12)[s['cut']]
        s['cut_out'] = S[i + 1]['cut'] if i + 1 < len(S) else 'hard'
        if s['cut'] == 'suaveI' or s['cut_out'] == 'suaveO': s['zoom'] *= 1.17      # folga para afastar sem mostrar a borda
    def load(s):
        w = int(subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width', '-of', 'csv=p=0', s['src']]).decode().strip().strip(','))
        cw = min(w, s.get('cropw', 1500)) // 2 * 2; s['srcw'] = w; s['x0'] = int(np.clip((s['cx'] + s['pan'] / 2) * w - cw / 2, 0, w - cw)) // 2 * 2
        s['pre'] = min(s['lead'] * s['speed'][0] + .05, s['t']) if s['lead'] and not s.get('lock') else 0      # lock: congela o 1o quadro na entrada
        s['frames'] = decode(s['src'], s['t'] - s['pre'], s['pre'] + src_time(s, s['dur']) + .1, (s['x0'], cw), P['sfps'])
        s['frames'], s['ts'] = sem_repetidos(s['frames'], P['sfps'])
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(4) as ex: list(ex.map(load, S))
    for s in S: s['xm'] = s['x0']                        # chave do recorte: a previa sem ampliar serve para o final
    if P.get('amplia'):                                  # clipe pequeno: amplia com rede propria para anime (cache no disco)
        import upscale; key = lambda s: f"{P['cache']}/up_{s['t'] - s['pre']:.3f}_{s['x0']}_{len(s['frames'])}_{P['sfps']}.npy"; jobs = []; dono = []
        for s in S:
            if not os.path.exists(key(s)):
                for i in range(0, len(s['frames']), 5): jobs.append((P['amplia'], s['frames'][i:i + 5], P['size'][1])); dono.append(id(s))
        if jobs:
            with Pool(4) as po: res = po.map(upscale.lote, jobs, chunksize=1)
            for s in S:
                r = sum([x for x, d in zip(res, dono) if d == id(s)], [])
                if r: np.save(key(s), np.stack(r))
        for s in S: q = P['size'][1] / s['frames'].shape[1]; s['frames'] = np.load(key(s), mmap_mode='r'); s['srcw'] *= q; s['x0'] = s['x0'] * q
    with Pool(4) as po:
        for s in S:                                      # fluxo e recorte ficam em cache no disco
            key = f"{P['cache']}/flow2_{s['t'] - s['pre']:.3f}_{s['x0']:.0f}_{len(s['frames'])}_{P['sfps']}.npy"
            if not os.path.exists(key):
                fl = po.map(_flow, zip(s['frames'][:-1], s['frames'][1:]))
                np.save(key, np.array([np.full_like(next(x for x in fl if x is not None), np.nan) if f is None else f for f in fl], np.float16))
            s['flows'] = [None if np.isnan(f[0, 0, 0]) else f.astype(np.float32) for f in np.load(key)]
            used = int(quadro(s, s['pre'] + src_time(s, s['dur'])))
            for i, f in enumerate(s['flows'][:used]):
                if f is None: print(f"AVISO: corte dentro do take que comeca em {s['t']} (fonte {s['t'] - s['pre'] + s['ts'][i + 1]:.2f}s): mude t ou use lock=True")
    n = sum(any(b['txt'] == P['marca'] for b in s.get('behind', [])) for s in S)
    if P['marca'] and n != 2: print(f"AVISO: a marca {P['marca']} aparece em {n} takes; o combinado sao 2")
    for s in S:
        s['precisa'] = bool(s.get('behind')) or any(f in MATTE for f, _ in s['fx'])
        if s['cut'] == 'cutout' or s['precisa']:
            n = len(s['frames']) if s['precisa'] else min(len(s['frames']), int(quadro(s, s['pre'] + src_time(s, min(.22, s['dur'])))) + 3)      # cutout so precisa do trecho antes do corte
            s['mk'] = f"{P['cache']}/matte_{s['t']:.2f}_{s['xm']:.0f}_{n}_{P['sfps']}{'_c' if s.get('clareia') else ''}.npy"; s['mn'] = n
    falta = [s for s in S if s.get('mk') and not os.path.exists(s['mk'])]
    if falta:                                            # recorte: ~1 s por quadro, dividido entre 4 processos
        claro = lambda s, f: ((f / 255.) ** .45 * 255).astype(np.uint8) if s.get('clareia') else f      # cena escura: a rede acha a personagem na copia clareada
        jobs = [(P['model'], claro(s, s['frames'][i:min(i + 6, s['mn'])])) for s in falta for i in range(0, s['mn'], 6)]
        with Pool(4) as po: res = po.map(_matte, jobs, chunksize=1)
        for s in falta: k = -(-s['mn'] // 6); np.save(s['mk'], np.stack(sum(res[:k], []))); res = res[k:]
    for s in S:
        if s.get('mk'):
            m = np.load(s['mk']); q = m.reshape(len(m), -1).mean(1); bons = np.flatnonzero(q >= .7 * np.median(q))
            if np.median(q) < 13: print(f"AVISO: o recorte quase nao achou personagem no take {s['t']}: use clareia=True, outro t ou outro corte")
            m = m[[bons[np.abs(bons - i).argmin()] for i in range(len(m))]]      # quadro com recorte falho usa o vizinho bom
            wh = s['frames'].shape[2:0:-1]
            s['mattes'] = m if m.shape[2:0:-1] == wh else np.stack([cv2.resize(x, wh, interpolation=cv2.INTER_CUBIC) for x in m])
    return P


def render(out, audio=None, rng=None, crf=16, workers=4):
    a, b = rng or (0, P['end']); W, H = P['size']; fr = range(int(a * P['fps']), int(b * P['fps']))
    cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'bgr24', '-s', f'{W}x{H}', '-r', str(P['fps']), '-i', '-']
    if audio: cmd += ['-ss', str(a), '-t', str(b - a), '-i', audio, '-c:a', 'aac', '-b:a', '256k']
    cmd += ['-c:v', 'libx264', '-preset', 'veryfast', '-crf', str(crf), '-pix_fmt', 'yuv420p', '-colorspace', 'bt709', '-color_primaries', 'bt709', '-color_trc', 'bt709',
            '-vf', 'scale=out_color_matrix=bt709', '-movflags', '+faststart', out]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    with Pool(workers) as po:
        for x in po.imap(_bytes, fr, chunksize=6): p.stdin.write(x)
    p.stdin.close(); assert p.wait() == 0


def sheet(times, out, cols=8, w=300):
    with Pool(4) as po: ims = po.map(frame, [int(round(t * P['fps'])) for t in times])
    r = []
    for t, im in zip(times, ims):
        im = cv2.resize(im, (w, int(w * im.shape[0] / im.shape[1])), interpolation=cv2.INTER_AREA); cv2.putText(im, f'{t:.2f}', (4, 18), 0, .55, (0, 0, 0), 3); cv2.putText(im, f'{t:.2f}', (4, 18), 0, .55, (0, 255, 255), 1); r.append(im)
    while len(r) % cols: r.append(np.zeros_like(r[0]))
    cv2.imwrite(out, np.vstack([np.hstack(r[i:i + cols]) for i in range(0, len(r), cols)]), [1, 88])
