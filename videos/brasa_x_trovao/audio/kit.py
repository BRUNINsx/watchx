"""Sintetizadores e efeitos procedurais compartilhados pelas histórias (48 kHz, estéreo). Use init(duração) antes de put()."""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, lfilter
SR = 48000; rng = np.random.default_rng(7); M = {}; N = 0
def init(dur, seed=7):
    global N, T, rng
    rng = np.random.default_rng(seed); N = int(round(SR * dur)); T = np.arange(N) / SR; M.clear(); M.update({k: np.zeros((N, 2)) for k in ('amb', 'sfx', 'voz', 'mus', 'susto')}); return T
def tt(d): return np.arange(int(d * SR)) / SR
def no(d): return rng.standard_normal(int(d * SR))
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, min(hi, 23000)], 'band', fs=SR, output='sos'), x, axis=0)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x, axis=0)
def hp(x, f, o=2): return sosfilt(butter(o, f, 'high', fs=SR, output='sos'), x, axis=0)
def env(d, a, r, p=1.0): t = tt(d); return np.clip(t / max(a, 1e-4), 0, 1) ** p * np.clip((d - t) / max(r, 1e-4), 0, 1)
def dec(d, k): return np.exp(-tt(d) * k)
def norm(x): return x / (np.abs(x).max() + 1e-9)
def put(bus, x, t, g=1.0, pan=0.0):
    x = np.asarray(x); i = int(round(t * SR))
    if x.ndim == 1: th = (pan + 1) * np.pi / 4; x = np.stack([x * np.cos(th), x * np.sin(th)], 1) * 1.2
    if i < 0: x = x[-i:]; i = 0
    n = min(len(x), N - i)
    if n > 0: M[bus][i:i + n] += g * x[:n]
def ir(d, k, lo, hi, pre=.0): 
    x = np.stack([no(d), no(d)], 1) * np.exp(-tt(d) * k)[:, None]; x = bp(x, lo, hi); x = np.concatenate([np.zeros((int(pre * SR), 2)), x]); return x / np.sqrt((x ** 2).sum() + 1e-9)
TUN = ir(1.7, 3.2, 180, 4200, .012); ROOM = ir(.35, 16, 200, 6000, .003); HALL = ir(2.6, 2.0, 120, 3500, .02)
def wet(x, I, mix): 
    x = x if x.ndim == 2 else np.stack([x, x], 1) * .85; r = np.stack([fftconvolve(x[:, c], I[:, c]) for c in (0, 1)], 1); r[:len(x)] += x * (1 - mix) / max(mix, 1e-3) * 1.0; return r * mix
def seg(a, b, fi=.02, fo=.02): 
    t = np.arange(N) / SR; return np.clip((t - a) / fi, 0, 1) * np.clip((b - t) / fo, 0, 1)
def zap(d=.10, f=120): t = tt(d); s = np.sign(np.sin(2 * np.pi * f * t)) * (rng.random(len(t)) > .4); return norm(bp(s + .7 * no(d), 900, 9000)) * env(d, .002, d * .7) * (1 + .6 * np.sin(2 * np.pi * 47 * t))
def bump(f0=95, f1=42, d=.5, k=9, drv=2.4): t = tt(d); ph = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t * 28)) / SR; return np.tanh(drv * np.sin(ph) * np.exp(-t * k)) 
def step(w=1.0, hard=1.0, low=1.0):
    d = .22; x = bump(130, 62, d, 26, 1.8) * .55 * low + bp(no(d), 1400, 5200) * dec(d, 90) * .32 * hard + bp(no(d), 500, 1600) * dec(d, 42) * .40; x += bp(no(d), 2200, 8500) * np.clip(tt(d) / .018, 0, 1) * dec(d, 24) * .20 * w; return x
def boom(d=1.6, f=70, k=2.6): return norm(bump(f * 2.2, f * .62, d, k, 3.2) + .55 * bp(no(d), 60, 420) * dec(d, 7) + .30 * bump(f * 5, f * 2.4, d, 9, 2.5))
def breath(d, inn=True, voz=0.0, f=1.0):
    x = no(d); fs = ((620, 1.0), (1500, .75), (2700, .55), (4300, .30)) if not inn else ((850, .8), (1900, 1.0), (3300, .8), (5600, .5)); y = sum(bp(x, c * f * .80, c * f * 1.22) * a for c, a in fs)
    if voz: t = tt(d); p = np.cumsum((235 if inn else 205) * f * (1 + .10 * np.sin(2 * np.pi * 7 * t) - .18 * t / d)) / SR; v_ = np.tanh(3 * np.sin(2 * np.pi * p)) ; y = y + voz * sum(bp(v_, c * .85, c * 1.15) * a for c, a in ((720, 1), (1250, .6), (2600, .3)))
    return norm(y) * np.sin(np.pi * np.clip(tt(d) / d, 0, 1) ** (.62 if inn else .45)) ** 1.3
def croak(d, f=26, up=0.0, bright=1.0):      # estertor: pulsos irregulares por formantes
    x = np.zeros(int(d * SR)); p = 0.0
    while p < d - .01: x[int(p * SR)] = rng.uniform(.5, 1); p += (1 / (f * (1 + up * p / d))) * rng.uniform(.72, 1.32)
    x = lfilter([1], [1, -.93], x) + .02 * no(d) * (np.abs(lfilter([1], [1, -.998], x)) > .1); y = sum(bp(x, c * .9, c * 1.12) * a for c, a in ((310, 1), (780, .9), (1450, .7 * bright), (2650, .5 * bright), (3900, .25 * bright))); return norm(y) * env(d, .04, .08)
def whoosh(d, lo=300, hi=3200, peak=.75):
    t = tt(d); x = no(d); u = t / d; out = np.zeros(len(t)); 
    for i, c in enumerate(np.geomspace(lo, hi, 7)): out += bp(x, c * .8, c * 1.25) * np.exp(-((u - peak * (.55 + .45 * i / 6)) / .16) ** 2)
    return norm(out) * np.clip((1 - u) / .06, 0, 1)
def glass(d=.8, n=46, sp=.35):
    x = np.zeros(int(d * SR)); 
    for i in range(n):
        s = int(rng.exponential(sp * .28) * SR) if i > 7 else int(rng.uniform(0, .006) * SR)
        if s > len(x) - 200: continue
        f = rng.uniform(2300, 9500); m = min(len(x) - s, int(.22 * SR)); u = np.arange(m) / SR; x[s:s + m] += (np.sin(2 * np.pi * f * u) + .6 * np.sin(2 * np.pi * f * 1.51 * u) + .4 * np.sin(2 * np.pi * f * 2.13 * u)) * np.exp(-u * rng.uniform(16, 70)) * rng.uniform(.15, 1) * np.exp(-s / SR * 3)
    x += hp(no(d), 2500) * dec(d, 48) * 1.3; return norm(x)
def crackb(n=5, d=.35):
    x = np.zeros(int(d * SR))
    for i in range(n): s = int(rng.uniform(0, d - .05) * SR); m = 900; x[s:s + m] += bp(rng.standard_normal(m), 500, 4500) * np.exp(-np.arange(m) / 90) * rng.uniform(.5, 1)
    return norm(x)
def strings(d, fs, swell=1.0, trem=0.0, bright=5000):
    t = tt(d); y = np.zeros((len(t), 2))
    for i, f in enumerate(fs):
        for c in (0, 1):
            p = np.cumsum(f * (1 + .004 * np.sin(2 * np.pi * (5.1 + i * .37) * t + i + c) + rng.uniform(-.004, .004))) / SR; y[:, c] += (2 * (p % 1) - 1) + .6 * (2 * ((p * 1.006) % 1) - 1)
    y = bp(y, 160, bright) ; e = np.clip(t / d, 0, 1) ** swell; 
    if trem: e = e * (1 - .5 * trem + .5 * trem * np.sign(np.sin(2 * np.pi * 15 * t)) * .8)
    return y / np.abs(y).max() * (e * np.clip((d - t) / .012, 0, 1))[:, None]
def heart(g=1.0): a = bump(125, 58, .26, 15, 3.4); b = bump(145, 68, .22, 19, 3.0) * .72; x = np.zeros(int(.52 * SR)); x[:len(a)] += a; s = int(.19 * SR); x[s:s + len(b)] += b; return (x + .5 * bp(x, 150, 420)) * g
def drip(): t = tt(.16); f = 900 + 1500 * np.exp(-t * 55); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 34) * .8 + bp(no(.16), 2500, 7000) * dec(.16, 160) * .4
def stab(d, fs, g=1.0): x = strings(d, fs, .01, 0, 7500); e = np.exp(-tt(d) * 2.6)[:, None]; return np.tanh(1.8 * x * e) * g
def squish(d=.22): t = tt(d); return norm(bp(no(d), 250, 2600) * dec(d, 20) * (1 + .9 * np.sin(2 * np.pi * (38 + 60 * t) * t)) + .4 * bump(180, 70, d, 22))
def kv(keys):      # mesma curva monótona do JS (engine.js: K)
    T_ = [k[0] for k in keys]; V_ = [k[1] for k in keys]; n = len(keys); s = [(V_[i + 1] - V_[i]) / (T_[i + 1] - T_[i]) for i in range(n - 1)]; m = [0.] * n; m[0] = s[0] * .9; m[-1] = s[-1] * .9
    for i in range(1, n - 1): m[i] = 0 if s[i - 1] * s[i] <= 0 else 3 * (T_[i + 1] - T_[i - 1]) / ((2 * T_[i + 1] - T_[i] - T_[i - 1]) / s[i - 1] + (T_[i + 1] + T_[i] - 2 * T_[i - 1]) / s[i])
    from scipy.interpolate import CubicHermiteSpline; return CubicHermiteSpline(T_, V_, m)
def scream(d, b=1.0, seed=0):
    t = tt(d); r = np.random.default_rng(seed); w = np.interp(t, np.linspace(0, d, 26), r.uniform(-1, 1, 26)); f = 760 * b * (1 + .55 * (1 - np.exp(-t * 22)) + .10 * w + .05 * np.sin(2 * np.pi * 31 * t)); p = 2 * np.pi * np.cumsum(f) / SR; md = 2 * np.pi * np.cumsum(f * .503) / SR
    y = np.sin(p + 3.2 * np.sin(md) + 1.2 * np.sin(2.51 * p)) + .7 * np.sin(1.498 * p + 2.4 * np.sin(md * 1.01)) + .5 * np.sin(2.02 * p + 2.0 * np.sin(p * .25)); y = np.tanh(2.4 * y) ; y = sum(bp(y, c * .82, c * 1.2) * a for c, a in ((950, 1), (1700, 1.05), (2900, 1.1), (4200, .8))) + .22 * y; return norm(y * (1 + .5 * np.sign(np.sin(2 * np.pi * 57 * t))))

def ding(f=1318.5, d=1.6, k=3.2, det=0.0):
    t = tt(d); return sum(a * np.sin(2 * np.pi * f * r * (1 + det * np.sin(2 * np.pi * 3.1 * t)) * t) * np.exp(-t * k * q) for r, a, q in ((1, 1, 1), (2.0, .35, 1.6), (2.76, .28, 2.2), (5.4, .12, 4.5))) * np.clip(t / .002, 0, 1) + .25 * bp(no(d), 2500, 7000) * np.exp(-t * 160)
def clang(d=1.5, f=190, k=3.0, seed=1):      # grade de metal: parciais inarmônicos + pancada
    t = tt(d); r = np.random.default_rng(seed); x = np.zeros(len(t))
    for i in range(22): x += np.sin(2 * np.pi * f * (1 + i * r.uniform(.62, .98)) * t + r.uniform(0, 6)) * np.exp(-t * k * (1 + i * .16)) * r.uniform(.3, 1) / (1 + i * .12)
    return norm(norm(x) * .8 + norm(bp(no(d), 300, 5200)) * np.exp(-t * 34) * .9 + bump(120, 52, d, 8, 2.6) * .8)
def rattle(d=.5, f=30): t = tt(d); return norm(bp(no(d), 1500, 7500) * (np.sin(2 * np.pi * f * t) > .2) * np.exp(-t * 6))
def slide(d, lo=180, hi=1500, sq=0.0):       # porta deslizando
    t = tt(d); u = t / d; x = bp(no(d), lo, hi) * (.7 + .3 * np.sin(2 * np.pi * 21 * t)) + .5 * lp(no(d), 160)
    if sq: x = x / np.abs(x).max() + sq * np.sin(2 * np.pi * np.cumsum(900 + 500 * u + 60 * np.sin(2 * np.pi * 9 * t)) / SR) * np.exp(-((u - .55) / .2) ** 2)
    return norm(x) * np.clip(u / .08, 0, 1) * np.clip((1 - u) / .12, 0, 1)
def drag(d=.75): t = tt(d); u = t / d; return norm(bp(no(d), 350, 2600) * (.5 + .5 * np.abs(np.sin(2 * np.pi * 17 * t + 2 * np.sin(9 * t)))) + .5 * lp(no(d), 220)) * np.sin(np.pi * u ** .6) ** 1.2
def pad(d, fs, a=1.0, r=1.0, bright=1800):
    t = tt(d); y = np.zeros((len(t), 2))
    for i, f in enumerate(fs):
        for c in (0, 1): y[:, c] += sum(np.sin(2 * np.pi * f * h * (1 + .0016 * (c * 2 - 1)) * t + i + .4 * np.sin(2 * np.pi * (.23 + .05 * i) * t)) / h ** 1.7 for h in (1, 2, 3, 4))
    return lp(y / np.abs(y).max(), bright) * (np.clip(t / a, 0, 1) ** 1.5 * np.clip((d - t) / r, 0, 1))[:, None]
def crossings(fn, a, b, step, off=0.0):      # instantes em que fn(t)+off cruza múltiplos de step (pisadas)
    u = np.linspace(a, b, 20000); v = np.floor((fn(u) + off) / step); return u[1:][np.diff(v) > 0]
