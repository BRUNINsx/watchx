"""Paper Doll Collage: cenas de papel com bonecos recortados que deslizam por cima da cena anterior.

peca(...)   um trecho do clipe; com recorte= vira boneco de papel (contorno de tesoura fixo, desenho vivo dentro)
cena(...)   fundo (take, papel ou a cena anterior desfocada) + bonecos + camera lenta; entra com uma transicao
preparar()  decodifica, amplia, recorta (tudo em cache) ; render() e folha() como no engine
"""
import os, sys, math, functools, hashlib, subprocess
from multiprocessing import Pool
import numpy as np, cv2
import engine as E
P = {}
DIR = dict(U=(0, 1), D=(0, -1), L=(1, 0), R=(-1, 0))     # de onde o boneco entra: U = vem de baixo, D = de cima, L = da direita, R = da esquerda
suave = lambda x: (lambda x: x * x * x * (x * (6 * x - 15) + 10))(float(np.clip(x, 0, 1)))
macio = lambda x: (lambda x: x * x * (3 - 2 * x))(float(np.clip(x, 0, 1)))


def peca(t, dur, x=(0, 1036), recorte=None, vel=1.1, grade='papel', tinta=0., tinta_em=.15, borda=13, apaga=()):
    """t na fonte, dur em segundos de video, x = faixa horizontal da fonte. recorte: None, 'anime', 'branco' / 'branco4' (fundo branco; 4 = tambem pela borda de baixo) ou 'folha' (foto rasgada).
    tinta: nasce em traco e ganha cor em `tinta` s, a partir de tinta_em. apaga: retangulos da fonte pintados de branco antes do recorte."""
    return dict(t=t, dur=dur, x=x, recorte=recorte, speed=(vel,) * 3, pre=0., grade=grade, tinta=tinta, tinta_em=tinta_em, borda=borda, apaga=apaga)


def cena(n, *bonecos, fundo='papel', entra='suaveI', cam=(1., 1.06), anda=(0, 0), **k):
    """n = meia batida em que a cena comeca. fundo: peca, 'anterior' ou nome de papel."""
    return dict(n=n, bonecos=list(bonecos), fundo=fundo, entra=entra, cam=cam, anda=anda, **k)


def boneco(p, x, y, alt, rot=0., vem='U', em=0., prof=1.25, **k):
    """x,y = centro na tela (0-1), alt = altura do trecho em telas, em = s depois do comeco da cena, prof = quanto anda com a camera."""
    return dict(p=p, x=x, y=y, alt=alt, rot=rot, vem=vem, em=em, prof=prof, **k)


# ---------- papel ----------
@functools.lru_cache(12)
def papel(cor='creme', seed=1, W=1080, H=1080):
    r = np.random.default_rng(seed); base = np.float32(dict(creme=(216, 233, 240), verde=(128, 150, 96), azul=(150, 118, 78), tinta=(50, 40, 40), kraft=(140, 176, 204))[cor])
    g = lambda s, a: cv2.resize(cv2.GaussianBlur(r.normal(0, 1, (H // s + 8, W // s + 8)).astype(np.float32), (0, 0), 1.2), (W, H), interpolation=cv2.INTER_CUBIC) * a
    n = g(1, 5) + g(6, 5) + g(60, 9); fib = np.zeros((H, W), np.float32)
    for _ in range(420):
        x, y = r.random(2) * (W, H); a = r.random() * 6.3; l = 6 + 26 * r.random(); cv2.line(fib, (int(x), int(y)), (int(x + l * math.cos(a)), int(y + l * math.sin(a))), float(r.choice([-9, 7])), 1, cv2.LINE_AA)
    im = base + (n + cv2.GaussianBlur(fib, (0, 0), .7))[..., None]
    return im.clip(0, 255).astype(np.uint8)


@functools.lru_cache(12)
def fundo_papel(tipo, seed=1):
    """papel com decoracao: creme = folha com reticula nos cantos; caderno = quadriculado; verde / azul / kraft / tinta lisos com faixa rasgada creme"""
    W, H = 1240, 1240; gx, gy = E.grid(W, H)
    if tipo in ('creme', 'caderno'):
        im = papel('creme', seed, W, H).astype(np.float32)
        if tipo == 'caderno': im *= (1 - .13 * ((gx % 54 < 2) | (gy % 54 < 2)))[..., None]
        d = np.minimum(np.hypot(gx - W, gy), np.hypot(gx, gy - H)) / W; k = np.clip(.62 - d, 0, 1) * 1.1
        dot = np.hypot((gx + gy) % 26 - 13, (gx - gy) % 26 - 13) / 13; a = np.clip((k - dot) * 9, 0, 1) * .55
        return (im * (1 - a[..., None]) + np.float32((116, 142, 88)) * a[..., None]).astype(np.uint8)
    im = papel(tipo, seed, W, H); m = faixa(W, H, .16 + .1 * (seed % 3), .30, seed)
    return cola(im, papel('creme', seed + 5, W, H), m)


def rasgado(n, amp, seed):
    """linha de rasgo: ondas grandes + fibra fina"""
    r = np.random.default_rng(seed); s = lambda k, a: np.interp(np.arange(n), np.linspace(0, n, k), r.normal(0, a, k))
    return (s(7, amp) + s(28, amp * .35) + s(150, amp * .10) + s(n // 3, amp * .05)).astype(np.float32)


def faixa(W, H, y, alt, seed):
    gx, gy = E.grid(W, H); a = H * y + gx * .10 + rasgado(W, 13, seed)[None]; b = a + H * alt + rasgado(W, 13, seed + 9)[None]
    return np.clip(np.minimum(gy - a, b - gy) + .5, 0, 1)


def sombra(im, m, d=(7, 12), s=5, a=.42):
    h, w = m.shape; q = cv2.GaussianBlur(cv2.resize(m, (w // 4, h // 4), interpolation=cv2.INTER_AREA), (0, 0), s)
    q = cv2.warpAffine(q, np.float32([[1, 0, d[0] / 4], [0, 1, d[1] / 4]]), (w // 4, h // 4), borderMode=cv2.BORDER_REPLICATE); return E.mul(im, 1 - a * cv2.resize(q, (w, h)))


def cola(im, fg, m, **k): return E.over(sombra(im, m, **k), fg, m)


# ---------- preparo ----------
def _limpa(m):
    n, l, st, _ = cv2.connectedComponentsWithStats((m > 40).astype(np.uint8)); return m if n < 2 else np.where(l == 1 + st[1:, 4].argmax(), m, 0).astype(np.uint8)


def _firme(m): return _limpa(np.clip((m.astype(np.float32) - 95) * 255 / 70, 0, 255).astype(np.uint8))      # borda do isnet mais justa, so a maior mancha


def _branco(a):
    """fundo branco: tira o branco ligado as bordas, entao olho e dente brancos ficam."""
    f, quatro, apaga = a; f = f.copy()
    for x0, y0, x1, y1 in apaga: f[y0:y1, x0:x1] = 255
    n, l = cv2.connectedComponents((f.min(2) >= 232).astype(np.uint8), connectivity=4); e = np.r_[l[0], l[:, 0], l[:, -1]]; e = np.r_[e, l[-1]] if quatro else e
    return cv2.GaussianBlur(_limpa((~np.isin(l, e[e > 0])).astype(np.uint8) * 255), (3, 3), 0)


def _folha(h, w, seed):
    """foto rasgada: (parte impressa, papel com fibra)"""
    gx, gy = E.grid(w, h)
    def m(d, sd, amp): return np.clip(np.minimum.reduce([gy - d - rasgado(w, amp, sd)[None], h - d - gy - rasgado(w, amp, sd + 1)[None], gx - d - rasgado(h, amp, sd + 2)[:, None], w - d - gx - rasgado(h, amp, sd + 3)[:, None]]) + .5, 0, 1)
    fora = m(16, seed, 6); return np.minimum(m(34, seed + 7, 5), fora), fora


def _forma(ms, borda, seed, q):
    """contorno de tesoura: uniao dos recortes no tempo, folga de papel, cantos retos. sai com 1080 de altura"""
    u = (np.asarray(ms, np.float32).mean(0) > 70).astype(np.uint8) * 255; u = cv2.threshold(cv2.resize(u, None, fx=q, fy=q, interpolation=cv2.INTER_CUBIC), 127, 255, 0)[1]; h, w = u.shape; b = borda; g = b * 3
    u = cv2.copyMakeBorder(u, g, g, g, g, cv2.BORDER_REPLICATE)      # o corpo que sai do quadro continua: o papel nao faz canto la
    u = cv2.morphologyEx(u, cv2.MORPH_CLOSE, cv2.getStructuringElement(2, (b * 4 + 1,) * 2)); u = cv2.dilate(u, cv2.getStructuringElement(2, (b * 2 + 1,) * 2))
    cs, _ = cv2.findContours(u, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); o = np.zeros_like(u); a = max(map(cv2.contourArea, cs))
    for c in cs:
        if cv2.contourArea(c) > .02 * a: cv2.fillPoly(o, [cv2.approxPolyDP(c, b * .42, True)], 255)
    return o[g:g + h, g:g + w]


def _chave(p, amplia=False): return hashlib.md5(repr((p['t'], p['dur'], p['x'], p['speed'], amplia, p['recorte'], p['apaga'])).encode()).hexdigest()[:12]


def preparar(proj):
    global P; P = proj; E.P = P; P.setdefault('fps', 60); P.setdefault('size', (1080, 1080)); P.setdefault('shutter', 1.5); P.setdefault('nitidez', .10); P['sfps'] = 30; C = P['cenas']; B = P['B']
    for i, c in enumerate(C):
        c['ini'] = max(0, P['t0'] + c['n'] * B); c['i'] = i
        for b in c['bonecos']: b['m0'] = c['ini'] + b['em']
    for i, c in enumerate(C): c['fim'] = C[i + 1]['ini'] if i + 1 < len(C) else P['end']; c['dur'] = c['fim'] - c['ini']
    ps = []; [ps.append(p) for c in C for p in [c['fundo']] + [b['p'] for b in c['bonecos']] + c.get('fotos', []) if isinstance(p, dict) and not any(p is q for q in ps)]; P['pecas'] = ps; k = P['cache'] + '/col_'
    for p in ps:
        x0, x1 = p['x']; x0 = int(x0) // 2 * 2; x1 = x0 + int(x1 - x0) // 2 * 2; tudo, p['ts'] = E.sem_repetidos(E.decode(P['src'], p['t'], p['dur'] * p['speed'][0] + .15, None, 30), 30); p['fr0'] = tudo[:, :, x0:x1].copy(); p['k'] = k + _chave(p, bool(P.get('amplia'))); p['km'] = k + _chave(p); p['lados'] = (x0, x1); p['cheio'] = None if p['recorte'] in (None, 'folha') or os.path.exists(p['km'] + '_m.npy') else tudo; del tudo
        d = [cv2.absdiff(cv2.resize(a, (96, 54)), cv2.resize(b, (96, 54))).mean() for a, b in zip(p['fr0'][:-1], p['fr0'][1:])]
        if max(d) > 38: print(f"AVISO: corte dentro da peca t={p['t']} em {p['t'] + p['ts'][int(np.argmax(d)) + 1]:.2f}s")
    with Pool(P.get('nucleos', 3)) as po:
        jobs = []; dono = []
        for p in ps:                                     # recorte sempre na fonte pequena e no quadro inteiro (o modelo erra no quadro cortado)
            if p['recorte'] in ('anime', 'branco', 'branco4') and not os.path.exists(p['km'] + '_m.npy'):
                if p['recorte'] != 'anime': np.save(p['km'] + '_m.npy', np.stack(po.map(_branco, [(f, p['recorte'][-1] == '4', p['apaga']) for f in p['cheio']]))[:, :, p['lados'][0]:p['lados'][1]])
                else:
                    for i in range(0, len(p['cheio']), 6): jobs.append((P['model'], p['cheio'][i:i + 6])); dono.append(id(p))
        if jobs:
            r = po.map(E._matte, jobs, chunksize=1)
            for p in ps:
                a = sum([x for x, d in zip(r, dono) if d == id(p)], [])
                if a: np.save(p['km'] + '_m.npy', np.stack([_firme(x) for x in a])[:, :, p['lados'][0]:p['lados'][1]])
        for p in ps: del p['cheio']
        if P.get('amplia'):
            import upscale
            for p in ps:
                if not os.path.exists(p['k'] + '_u.npy'):
                    print('ampliando', p['t'], len(p['fr0']), flush=True); np.save(p['k'] + '_u.npy', np.stack(sum(po.map(upscale.lote, [(P['amplia'], p['fr0'][i:i + 3], 1080) for i in range(0, len(p['fr0']), 3)], chunksize=1), [])))
        for p in ps:
            p['frames'] = np.load(p['k'] + '_u.npy', mmap_mode='r') if P.get('amplia') else p['fr0']; f = p['k'] + '_f.npy'
            if not os.path.exists(f):
                fl = po.map(E._flow, zip(p['frames'][:-1], p['frames'][1:])); z = next(x for x in fl if x is not None); np.save(f, np.array([z * 0 if x is None else x for x in fl], np.float16))
            p['flows'] = [x.astype(np.float32) for x in np.load(f)]
            if p['recorte'] == 'folha': p['folha'], p['forma'] = _folha(*p['frames'].shape[1:3], int(p['t'] * 10)) if P.get('amplia') else _folha(1080, int(p['frames'].shape[2] * 1080 / p['frames'].shape[1]), int(p['t'] * 10))
            elif p['recorte']:
                m = np.load(p['km'] + '_m.npy'); m = np.stack([cv2.GaussianBlur(m[max(0, i - 1):i + 2].mean(0).astype(np.float32), (0, 0), .6) for i in range(len(m))]).astype(np.uint8)
                p['mattes'] = m; p['forma'] = _forma(m, p['borda'], 1, 1080 / m.shape[1]).astype(np.float32) / 255
    return P


# ---------- quadro ----------
def _quadro_peca(p, tl, sem_grade=False):
    im = E.src_frame(p, min(max(tl, 0), p['dur'] + .05)); return im if sem_grade else E.grade(im, p['grade'])


def _afim(img, Ms, borda=cv2.BORDER_CONSTANT):
    W, H = P['size']
    if len(Ms) == 1: return cv2.warpAffine(img, Ms[0], (W, H), flags=cv2.INTER_AREA if Ms[0][0, 0] < .6 else 1, borderMode=borda)
    acc = np.zeros((H, W) + img.shape[2:], np.float32)
    for M in Ms: cv2.accumulate(cv2.warpAffine(img, M, (W, H), flags=1, borderMode=borda), acc)
    return (acc / len(Ms)).astype(img.dtype)


def _camera(c, tl):
    x = np.clip(tl / c['dur'], -.3, 1.3); z = (c['cam'][0] + (c['cam'][1] - c['cam'][0]) * x) * (1 + .05 * sum(min(1, (tl - p) / .05) * math.exp(-(tl - p) / .20) for p in c.get('pulsos', []) if tl > p)); g = c['ini'] + tl
    return z, c['anda'][0] * (x - .5) * 1080 + 7 * math.sin(g * 1.9), c['anda'][1] * (x - .5) * 1080 + 6 * math.sin(g * 2.6 + 1), .35 * math.sin(g * 1.6 + .5)


def _trans(tl, c, i=0):
    """zoom extra das transicoes suaves (entrada desta cena, saida para a proxima)"""
    z = 1.
    if c['entra'][:5] == 'suave': u = math.exp(-max(tl + .165, 0) / .11); z *= 1 - .13 * u if c['entra'][5] == 'I' else 1 + .24 * u
    s = P['cenas'][c['i'] + 1]['entra'] if c['i'] + 1 < len(P['cenas']) else ''
    if s[:5] == 'suave': q = np.clip((tl - (c['dur'] - .085) + .26) / .26, 0, 1) ** 2.4; z *= 1 + .27 * q if s[5] == 'I' else 1 - .13 * q
    return z


def _passos(M, tl, lim=5, mx=44):
    """matrizes ao longo do obturador: desfoque de movimento so quando anda"""
    f = P['shutter'] / P['fps']; A, B = M(tl), M(tl - f); k = np.float32([[0, 0, 1], [1080, 0, 1], [0, 1080, 1], [1080, 1080, 1]]).T
    n = int(np.clip(np.abs(A @ k - B @ k).max() / lim, 1, mx)); return [A] if n == 1 else [M(tl - f * i / n) for i in range(n)]


def _fundo(c, tl, fundo_prof=0):
    W, H = P['size']; f = c['fundo']
    if f == 'anterior':                                  # a cena de antes continua viva, desfocada, um pouco mais clara e quente
        a = P['cenas'][c['i'] - 1]; x = macio((tl + .30) / .42); im = cena_img(a, min(a['dur'] + tl, a['dur'] + .6), fundo_prof + 1, sai=False); z = 1 + .10 * x + .04 * max(tl, 0) / c['dur']
        im = cv2.warpAffine(im, np.float32([[z, 0, W / 2 * (1 - z)], [0, z, H / 2 * (1 - z)]]), (W, H), borderMode=cv2.BORDER_REFLECT_101)
        p = cv2.resize(cv2.GaussianBlur(cv2.resize(im, None, fx=.25, fy=.25, interpolation=cv2.INTER_AREA), (0, 0), .3 + 4.2 * x), (W, H), interpolation=cv2.INTER_CUBIC)
        im = p if x > .12 else cv2.addWeighted(im, 1 - x / .12, p, x / .12, 0); return cv2.addWeighted(im, 1 - .26 * x, papel('creme', 2), .26 * x, 0)
    if isinstance(f, dict):
        im = _quadro_peca(f, tl + c.get('pre', .3))
        if f['tinta'] and tl < f['tinta']: im = E.FX['ink'](im, dict(t=max(tl, 0), E=E), dur=f['tinta'])
        folga = 1.05; h, w = im.shape[:2]; cx = c.get('cx', .5) * w
    else: im = fundo_papel(f, c.get('seed', 1 + c['i'] % 5)); folga = 1.; h, w = im.shape[:2]; cx = w / 2
    b = H / h * folga if isinstance(f, dict) else 1.
    def M(t):
        z, dx, dy, r = _camera(c, t); z *= _trans(t, c) * b; a = math.radians(r); q, d = z * math.cos(a), z * math.sin(a); return np.float64([[q, -d, W / 2 + dx - q * cx + d * h / 2], [d, q, H / 2 + dy - d * cx - q * h / 2]])
    return _afim(im, _passos(M, tl), cv2.BORDER_REFLECT_101)


def traco(im, x, seed=1, escuro=.24, folha=(224, 238, 244), nanquim=(58, 46, 48)):
    """desenho a nanquim no papel; de x=0 a 1 a cor escorre para dentro"""
    H, W = im.shape[:2]; g = cv2.GaussianBlur(cv2.cvtColor(im, 6), (0, 0), 1.3).astype(np.float32) / 255
    q = cv2.GaussianBlur(g, (0, 0), .8) - .985 * cv2.GaussianBlur(g, (0, 0), 5); li = np.clip(1 + np.tanh(q * 22), 0, 1)
    l = cv2.GaussianBlur(cv2.morphologyEx(g, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)), (0, 0), 2.2); d = np.clip((escuro - l) / .035 + .5, 0, 1); li = np.minimum(li, 1 - .85 * d)      # massas escuras (cabelo) cheias de tinta, sem area minima: nao pisca
    p = li[..., None] * np.float32(folha) + (1 - li[..., None]) * np.float32(nanquim); m = np.clip((x * 1.5 - .15 - E.FX['ink'].__globals__['ruido'](W, H, 150, seed)) / .25, 0, 1); return E.over(p, im, m)


def poe_boneco(im, c, b, tl):
    """desliza para dentro (0,46 s: chega rapido e freia, sem passar do ponto), sombra e desenho vivo"""
    W, H = P['size']; p = b['p']; a = tl - b['em']; DUR = b.get('leva', .46)
    if a < 0: return im
    src = _quadro_peca(p, a); h, w = src.shape[:2]
    if p['tinta'] and a < p['tinta'] + p['tinta_em']: src = traco(src, max(a - p['tinta_em'], 0) / p['tinta'], int(p['t']))
    m = (p['folha'] * 255 if 'folha' in p else E.src_frame(p, min(a, p['dur']), True)).astype(np.float32) / 255; m = cv2.resize(m, (w, h), interpolation=1) if m.shape != (h, w) else m; fo = p['forma']; fo = cv2.resize(fo, (w, h), interpolation=1) if fo.shape != (h, w) else fo
    k = np.float32((226, 239, 245)); g = E.over(np.broadcast_to(k, src.shape).astype(np.uint8), src, m); v = DIR[b['vem']]
    def M(t):
        q = float(np.clip((t - b['em']) / DUR, 0, 1)); e = (1 - q) ** 2.8; z, dx, dy, r = _camera(c, t); s = 1 + (z * _trans(t, c) - 1) * b['prof']
        al = b['alt'] * H / h * s * (1 + .02 * max(t - b['em'], 0)); an = math.radians(b['rot'] + r * b['prof'] + 11 * e * (v[0] or .5) + 1.1 * math.sin((c['ini'] + t) * 1.7 + b['rot'])); q, d = al * math.cos(an), al * math.sin(an)
        X = W / 2 + (b['x'] - .5) * W * s + dx * b['prof'] + v[0] * e * W * 1.25; Y = H / 2 + (b['y'] - .5) * H * s + dy * b['prof'] + v[1] * e * H * 1.25; cx, cy = w / 2, h / 2
        return np.float64([[q, -d, X - q * cx + d * cy], [d, q, Y - d * cx - q * cy]])
    Ms = _passos(M, tl); fo = _afim(fo, Ms); g = _afim(g, Ms, cv2.BORDER_REPLICATE)
    return cola(im, g, fo, d=(8, 14), s=6, a=.38)


def cena_img(c, tl, nivel=0, sai=True):
    im = _fundo(c, tl, nivel) if not (c['fundo'] == 'anterior' and nivel > 1) else papel('creme', 2).copy()
    for f in c.get('atras', []): im = f(im, c, tl)
    for b in c['bonecos']: im = poe_boneco(im, c, b, tl)
    for f in c.get('frente', []): im = f(im, c, tl)
    return im


def raios(em, cor, n=11, cx=.5, cy=.5, gira=.10, forca=1., seed=4):
    """sol de papel recortado atras do boneco: abre do centro e gira devagar"""
    def f(im, c, tl):
        if tl < em: return im
        W, H = P['size']; gx, gy = E.grid(W, H); z, dx, dy, _ = _camera(c, tl); X, Y = gx - W * cx - dx, gy - H * cy - dy; r = np.hypot(X, Y); a = np.arctan2(Y, X) + gira * tl
        k = (a / (2 * math.pi) * n) % 1; pt = np.abs(k - .5) * 2 * math.pi / n * r; larg = .5 * math.pi / n * r; ab = 1 - (1 - min(1, (tl - em) / .45)) ** 3
        m = np.clip(larg - pt + .5, 0, 1) * np.clip((W * .95 * ab - r) / 3 + .5, 0, 1) * np.clip((r - 30) / 3, 0, 1); return cola(im, papel(cor, seed), m.astype(np.float32) * forca, d=(4, 7), s=3, a=.22)
    return f


def confete(em, cores=('verde', 'creme', 'azul'), n=26, seed=2, cx=.5, cy=.55):
    """pedacos de papel que voam na batida e caem"""
    def f(im, c, tl):
        a = tl - em
        if not 0 <= a < 1.5: return im
        W, H = P['size']; r = np.random.default_rng(seed); im = im.copy()
        for i in range(n):
            q = r.random(8); an = q[0] * 6.28; v = (.55 + q[1]) * W * .9; s = 9 + 17 * q[2]; d = 1 - math.exp(-a * 3.2); X = W * cx + math.cos(an) * v * d / 1.2; Y = H * cy + math.sin(an) * v * d / 1.2 + 260 * a * a
            g = q[3] * 6 + a * (q[4] - .5) * 9; e = abs(math.cos(q[5] * 6 + a * 6)) * .8 + .2; pts = np.array([[-s, -s * .7 * e], [s * .8, -s * e], [s, s * .6 * e], [-s * .7, s * e]]); R = np.array([[math.cos(g), -math.sin(g)], [math.sin(g), math.cos(g)]]); pts = pts @ R.T + (X, Y)
            cv2.fillPoly(im, [(pts * 16 + (48, 80)).astype(np.int32)], tuple(int(x * .55) for x in im[int(np.clip(Y, 0, H - 1)), int(np.clip(X, 0, W - 1))]), cv2.LINE_AA, 4)
            cv2.fillPoly(im, [(pts * 16).astype(np.int32)], tuple(float(x) for x in papel(cores[i % len(cores)], 1)[int(q[6] * 900), int(q[7] * 900)]), cv2.LINE_AA, 4)
        return im
    return f


def rasgo(a, b, x, seed, v='R'):
    """rasgo na tela: a cena nova chega presa numa borda de papel com fibra branca e sombra"""
    W, H = P['size']; gx, gy = E.grid(W, H); s, o, n = (gx, gy, H) if v in 'LR' else (gy, gx, W); s = s if v in 'RD' else (W - s)
    r = rasgado(n, 17, seed); f = rasgado(n, 7, seed + 3); pos = (x * 1.22 - .10) * W; l = (o * .16 - n * .08) + (r[:, None] if v in 'LR' else r[None]); d = pos + l - s
    im = E.mul(a, 1 - .45 * np.clip(1 - np.abs(np.minimum(d, 0)) / 46, 0, 1) * (d <= 0)); fib = np.clip(d + .5, 0, 1); dentro = np.clip(d - 17 - np.abs(f[:, None] if v in 'LR' else f[None]) + .5, 0, 1)
    return E.over(E.over(im, papel('creme', 4), fib), b, dentro)


def quadro(n):
    t = n / P['fps']; C = P['cenas']; W, H = P['size']; i = max([j for j, c in enumerate(C) if t >= c['ini'] - 1e-6], default=0); c = C[i]; im = cena_img(c, min(t, P['end']) - c['ini'])
    if i + 1 < len(C):
        b = C[i + 1]; left = b['ini'] - t; e = b['entra']
        if e[:5] == 'suave' and left < .165: x = macio((.12 - left) / .10); im = cv2.addWeighted(im, 1 - x, cena_img(b, -left), x, 0)
        if e[:5] == 'rasgo' and left < .34: im = rasgo(im, cena_img(b, -left), suave(1 - left / .34), 7 + i, e[5:] or 'R')
        if e == 'boneco' and left < .30: im = cena_img(b, -left)      # a cena nova e a antiga que desfoca, com o boneco ja entrando
        if e == 'mix' and left < .4: im = cv2.addWeighted(im, 1 - macio(1 - left / .4), cena_img(b, -left), macio(1 - left / .4), 0)
    d = min([abs(t - k['ini'] + .07) for k in C if k['entra'][:5] == 'suave'], default=9)      # o zoom passa por um veu de papel: nunca um rosto em cima do outro
    if d < .13: im = cv2.addWeighted(im, 1 - .72 * macio(1 - d / .13), papel('creme', 2), .72 * macio(1 - d / .13), 0)
    for f in P.get('camadas', []): im = f(im, t)
    return im


def _bytes(n): return quadro(n).tobytes()


def render(out, audio=None, crf=15, workers=4):
    W, H = P['size']; cmd = ['ffmpeg', '-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'bgr24', '-s', f'{W}x{H}', '-r', str(P['fps']), '-i', '-'] + (['-i', audio] if audio else []) + ['-c:v', 'libx264', '-preset', 'medium', '-crf', str(crf), '-pix_fmt', 'yuv420p', '-movflags', '+faststart'] + (['-c:a', 'aac', '-b:a', '256k', '-shortest'] if audio else []) + [out]
    ff = subprocess.Popen(cmd, stdin=subprocess.PIPE); cv2.setNumThreads(1)
    with Pool(workers) as po:
        for b in po.imap(_bytes, range(int(P['end'] * P['fps'])), chunksize=4): ff.stdin.write(b)
    ff.stdin.close(); ff.wait()


def folha(ts, out, cols=10, w=190):
    cv2.setNumThreads(1)
    with Pool(4) as po: fr = po.map(quadro, [int(round(t * P['fps'])) for t in ts], chunksize=2)
    r = []
    for t, f in zip(ts, fr): f = cv2.resize(f, (w, w), interpolation=cv2.INTER_AREA); cv2.putText(f, f'{t:.2f}', (4, 16), 0, .5, (0, 0, 0), 3); cv2.putText(f, f'{t:.2f}', (4, 16), 0, .5, (0, 255, 255), 1); r.append(f)
    r += [np.zeros_like(r[0])] * (-len(r) % cols); cv2.imwrite(out, np.vstack([np.hstack(r[i:i + cols]) for i in range(0, len(r), cols)]))
