"""Trilha e efeitos procedurais, 48 kHz estéreo, sincronizados com src/film.js. Sem voz falada."""
import numpy as np, sys
from scipy.signal import butter, sosfilt, fftconvolve, lfilter
from scipy.io import wavfile
SR = 48000; DUR = 20.0; N = int(SR * DUR); rng = np.random.default_rng(7)
M = {k: np.zeros((N, 2)) for k in ('amb', 'sfx', 'voz', 'mus', 'susto')}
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
T = np.arange(N) / SR
# ---------- ambientes ----------
r1 = np.stack([no(DUR), no(DUR)], 1); chuva = bp(r1, 900, 9000) * .5 + bp(r1, 250, 900) * .35
gotas = np.zeros((N, 2)); 
for _ in range(1500):
    i = rng.integers(0, N - 900); f = rng.uniform(1800, 5200); d = 500; gotas[i:i + d] += (np.sin(2 * np.pi * f * np.arange(d) / SR) * np.exp(-np.arange(d) / 70))[:, None] * rng.uniform(.02, .16) * np.array([rng.uniform(.3, 1), rng.uniform(.3, 1)])
M['amb'] += (chuva * .13 + gotas * .55) * seg(0, 3.8, .05, .03)[:, None]
g5 = seg(13.98, 15.86, .03, .07); M['amb'] += (lp(chuva, 1300) * .20 + gotas * .16) * g5[:, None]        # chuva abafada pelo vidro
hum = sum(np.sin(2 * np.pi * f * T + p) * a for f, a, p in ((120, .5, 0), (240, .35, 1), (360, .22, 2), (600, .12, .5), (1200, .05, 1.5))) 
fk1 = np.ones(N)
for a, b in ((.42, .50), (1.60, 1.66), (2.37, 2.45), (2.52, 2.59), (2.95, 3.03), (3.40, 3.47)): fk1[(T > a) & (T < b)] = .05
M['amb'] += (hum * .030 * fk1 * seg(0, 3.8, .03, .02))[:, None]
tun = np.stack([lp(no(DUR), 220), lp(no(DUR), 220)], 1); M['amb'] += (tun * .32 + (hum * .022)[:, None]) * seg(3.78, 14.0, .03, .02)[:, None]
frz = lp(no(DUR), 180) * .35 + np.sin(2 * np.pi * 60 * T) * .05 + np.sin(2 * np.pi * 121 * T) * .04 + hum * .012; M['amb'] += (frz * g5 * .8)[:, None]
bus = lp(no(DUR), 140) * .9 + np.tanh(2.2 * (np.sin(2 * np.pi * (43 * T + .5 * np.sin(2 * np.pi * .7 * T))) + .5 * np.sin(2 * np.pi * 86.4 * T) + .4 * np.sin(2 * np.pi * 129.5 * T))) * .10 + bp(no(DUR), 200, 900) * .045
M['amb'] += (np.stack([bus, np.roll(bus, 311)], 1) * .62 + lp(chuva, 1800) * .07) * seg(17.95, 19.72, .05, .004)[:, None]
def zap(d=.10, f=120): t = tt(d); s = np.sign(np.sin(2 * np.pi * f * t)) * (rng.random(len(t)) > .4); return norm(bp(s + .7 * no(d), 900, 9000)) * env(d, .002, d * .7) * (1 + .6 * np.sin(2 * np.pi * 47 * t))
for t, g in ((.42, .10), (.50, .12), (1.60, .10), (2.06, .09), (2.37, .16), (2.45, .18), (2.52, .16), (2.59, .18), (2.95, .13), (3.40, .13)): put('sfx', zap(), t, g, -.4)
# ---------- vocabulário ----------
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
# ---------- 1 · ponto ----------
for t in (.62, .87): 
    for k, f in ((0, 1046), (.075, 784)): put('sfx', np.sin(2 * np.pi * f * tt(.07)) * env(.07, .004, .03) * .5, t + k, .16)
off = tt(.32); put('sfx', np.sin(2 * np.pi * np.cumsum(660 * np.exp(-off * 7) + 90) / SR) * env(.32, .005, .2), 1.12, .22); put('sfx', boom(.7, 60, 6), 1.13, .22)
put('voz', wet(croak(.72, 21, .5, .8), ROOM, .35), 1.42, .30, .35); put('mus', strings(.62, (185, 196, 277, 294, 392.5), 2.6, .4), 1.42, .24)
put('susto', wet(stab(1.25, (311, 330, 466, 494, 698, 740, 1108), 1), HALL, .4), 2.02, .50); put('susto', boom(1.4, 62, 3), 2.02, .62); put('sfx', crackb(4, .2), 2.03, .30)
put('voz', breath(.30, True, .55, 1.12), 2.12, .52); put('sfx', whoosh(.32, 350, 3000), 2.33, .22)
for i, t in enumerate((2.72, 3.00, 3.26, 3.52)): put('voz', breath(.24, i % 2 == 0, .10 if i % 2 else 0), t, .22)
th = tt(1.6); put('amb', norm(lp(no(1.6), 170) * (np.exp(-th * 2.2) + .7 * np.exp(-((th - .35) / .12) ** 2))), 2.40, .30)
# ---------- 2 · passagem: os passos continuam ----------
def kv(keys):      # mesma curva monótona do JS (engine.js: K)
    T_ = [k[0] for k in keys]; V_ = [k[1] for k in keys]; n = len(keys); s = [(V_[i + 1] - V_[i]) / (T_[i + 1] - T_[i]) for i in range(n - 1)]; m = [0.] * n; m[0] = s[0] * .9; m[-1] = s[-1] * .9
    for i in range(1, n - 1): m[i] = 0 if s[i - 1] * s[i] <= 0 else 3 * (T_[i + 1] - T_[i - 1]) / ((2 * T_[i + 1] - T_[i] - T_[i - 1]) / s[i - 1] + (T_[i + 1] + T_[i] - 2 * T_[i - 1]) / s[i])
    from scipy.interpolate import CubicHermiteSpline; return CubicHermiteSpline(T_, V_, m)
u = np.linspace(0, 2.2, 6000); d = kv([[0, -.80], [.9, .36], [1.72, 1.40], [2.02, 1.62], [2.2, 1.65], [4, 1.655]])(u); ks = np.floor(d / .60); st = u[1:][np.diff(ks) > 0] + 3.8; print('passos', np.round(st, 2))
for i, t in enumerate(st): put('sfx', wet(step(), TUN, .32), t, .62, (-1) ** i * .12); put('sfx', wet(lp(step(1, .4), 1500), TUN, .72), t + .52, .30, 0)
for i, t in enumerate((6.02, 6.46, 6.88)): put('sfx', wet(lp(step(1.6, .5, 1.7), 1900), TUN, .6), t, .62 + .16 * i, .15)   # não são dele
for i, t in enumerate((5.90, 6.04, 6.20, 6.36, 6.86)): put('sfx', wet(norm(bump(210, 88, .3, 16) + bp(no(.3), 700, 3200) * dec(.3, 55)), TUN, .5), t, .22 + .05 * i, .2); put('sfx', zap(.09), t, .10 + .02 * i, .2)
for t in np.arange(6.55, 6.84, .06): put('sfx', zap(.05), t, .11, .3)
put('mus', wet(strings(1.52, (92.5, 98, 139, 147, 207.6), 1.8), HALL, .3), 5.88, .42); put('mus', strings(.95, (1244, 1318, 1865, 1976), 2.2, .5, 9000), 6.45, .13); put('voz', wet(croak(.8, 19, .3, .8), TUN, .6), 6.55, .40, .3); put('sfx', wet(crackb(5, .3), TUN, .45), 6.66, .24, .3)
for i, t in enumerate((4.1, 4.75)): put('voz', breath(.42, i == 0), t, .10)
put('voz', breath(.30, True, .45, 1.1), 7.02, .50)
# ---------- 3 · corrida ----------
sr = [7.4 + (k * 1.12 + 2.2) / 4.7 for k in range(-1, 12)]; sr = [t for t in sr if 7.4 <= t < 10.0]; s4 = kv([[0, 0], [.30, 1.36], [.46, 1.92], [.56, 1.99], [.74, 1.86]]); u = np.linspace(0, .5, 4000); st4 = u[1:][np.diff(np.floor(s4(u) / 1.12)) > 0] + 10.0; sr += list(st4)
for i, t in enumerate(sr): put('sfx', wet(step(1.3, 1.2, 1.3), TUN, .26), t, .82, (-1) ** i * .15)
for i, t in enumerate(np.arange(7.62, 10.35, .345)): put('sfx', wet(lp(step(1.8, .3, 2.4), 1100), TUN, .5), t, .52 + .05 * i, -.45)
for i, t in enumerate(np.arange(7.45, 10.40, .1925)): put('voz', breath(.17, i % 2 == 0, .16 if i % 2 else .05, 1.06), t, .36)
for i, t in enumerate(np.arange(7.4, 10.44, .26)): put('mus', boom(.42, 74 if i % 4 else 60, 10), t, (.34 if i % 4 else .50) + .012 * i)
put('mus', strings(3.05, (146.8, 155.6, 220, 233, 311), 1.5, .8, 4200), 7.4, .34); put('mus', strings(1.5, (932, 988, 1397, 1480), 2.2, .7, 9000), 8.95, .17); put('voz', wet(croak(2.6, 24, .9), TUN, .5), 7.75, .34, -.5); put('sfx', whoosh(.40, 250, 2500), 7.22, .34)
put('sfx', whoosh(.42, 500, 5200, .92), 10.04, .36, -.4)
# ---------- 4 · alça, queda, palma ----------
A = 10.46; put('susto', boom(1.5, 66, 3), A, .85); put('susto', wet(stab(1.15, (370, 392, 554, 587, 831, 880, 1245, 1319)), HALL, .3), A, .60); put('sfx', norm(bp(no(.12), 400, 5000) * dec(.12, 45)), A, .62, -.2); put('voz', breath(.34, True, .9, 1.18), A + .03, .62)
cr = tt(.60); stick = norm(bp(np.sign(np.sin(2 * np.pi * np.cumsum(38 + 62 * cr / .6 + 16 * np.sin(2 * np.pi * 5 * cr)) / SR)) + .2 * no(.60), 500, 3200)) * np.clip(cr / .3, .2, 1) * env(.60, .03, .02); put('sfx', stick, 10.52, .28, -.2); put('voz', wet(croak(.72, 30, .8, 1.3), TUN, .4), 10.50, .60, -.3)
for t, i in ((10.80, False), (10.98, True)): put('voz', breath(.17, i, .5, 1.1), t, .42)
put('sfx', norm(hp(no(.16), 900) * dec(.16, 60) + bump(420, 150, .16, 30)), 11.10, .80); put('sfx', whoosh(.40, 350, 4200, .8), 11.14, .42)
B_ = 11.59; put('susto', glass(1.1, 60, .5), B_, .72, .1); put('susto', boom(1.0, 70, 5), B_, .85); put('sfx', squish(.26), B_ + .005, .75, .1); put('sfx', norm(bump(120, 48, .4, 9, 3) + bp(no(.4), 150, 1300) * dec(.4, 18)), B_ + .12, .72); put('voz', breath(.42, False, 1.1, 1.2), B_ + .08, .60); put('sfx', glass(.7, 16, .7), B_ + .42, .20, .3)
ring = tt(2.35); put('mus', np.sin(2 * np.pi * 3150 * ring + .4 * np.sin(2 * np.pi * 6 * ring)) * np.exp(-ring * 1.3), 11.62, .055)
for i, t in enumerate(np.arange(12.02, 14.0, .47)): put('mus', heart(), t, .62 + .05 * i)
for i, t in enumerate((12.50, 12.90, 13.30, 13.68)): put('voz', breath(.33, i % 2 == 0, .22), t, .27)
for t in (12.42, 12.62, 12.85, 13.05, 13.26, 13.48, 13.70, 13.88): put('sfx', wet(drip(), TUN, .35), t, .20, -.1)
for i, t in enumerate((12.75, 13.19, 13.59)):
    put('sfx', zap(.16), t - .15, .16, .1); put('susto', wet(boom(1.0, 64 - 6 * i, 4.5), TUN, .3), t + .06, .46 + .17 * i); put('mus', wet(stab(.55, tuple(f * 2 ** (i * 2 / 12) for f in (233, 247, 349, 370))), HALL, .35), t + .06, .20 + .10 * i); put('sfx', wet(crackb(3 + 2 * i, .22), TUN, .4), t + .08, .20 + .06 * i)
put('voz', wet(croak(.62, 28, 1.6, 1.4), TUN, .35), 13.40, .72); put('mus', strings(.80, (415, 440, 622, 659, 932, 988), 2.0, .6, 8000), 13.2, .42)
# ---------- 5 · lanchonete ----------
put('sfx', norm(bump(170, 70, .35, 12) + bp(no(.35), 300, 2400) * dec(.35, 26)), 14.0, .42)                                     # porta
for k, f in enumerate((2093, 2637, 3136)): put('sfx', np.sin(2 * np.pi * f * tt(1.0)) * dec(1.0, 5) * (1 + .3 * np.sin(2 * np.pi * 9 * tt(1.0))), 14.03 + .06 * k, .045)
for i, t in enumerate(np.arange(14.10, 15.55, .29)): put('voz', wet(breath(.27, i % 2 == 0, .10 if i % 2 else 0), ROOM, .2), t, .34 - .035 * i)
for t in (14.62, 15.05, 15.46): put('sfx', wet(drip(), ROOM, .3), t, .19)
put('sfx', zap(.14, 100), 15.42, .12, .3); put('sfx', zap(.10, 100), 15.62, .12, .3); put('sfx', norm(bump(190, 60, .3, 14)), 15.80, .16, .3)
for m in M.values(): m *= (1 - seg(15.90, 16.615, .025, .001))[:, None]                                                          # silêncio total
S0 = 16.633; d = 1.08; t = tt(d)
def scream(d, b=1.0, seed=0):
    t = tt(d); r = np.random.default_rng(seed); w = np.interp(t, np.linspace(0, d, 26), r.uniform(-1, 1, 26)); f = 760 * b * (1 + .55 * (1 - np.exp(-t * 22)) + .10 * w + .05 * np.sin(2 * np.pi * 31 * t)); p = 2 * np.pi * np.cumsum(f) / SR; md = 2 * np.pi * np.cumsum(f * .503) / SR
    y = np.sin(p + 3.2 * np.sin(md) + 1.2 * np.sin(2.51 * p)) + .7 * np.sin(1.498 * p + 2.4 * np.sin(md * 1.01)) + .5 * np.sin(2.02 * p + 2.0 * np.sin(p * .25)); y = np.tanh(2.4 * y) ; y = sum(bp(y, c * .82, c * 1.2) * a for c, a in ((950, 1), (1700, 1.05), (2900, 1.1), (4200, .8))) + .22 * y; return norm(y * (1 + .5 * np.sign(np.sin(2 * np.pi * 57 * t))))
sc = np.stack([scream(d, 1, 1) + .8 * scream(d, 1.335, 2) + .55 * scream(d, .667, 5), scream(d, 1.012, 3) + .8 * scream(d, 1.32, 4) + .55 * scream(d, .67, 6)], 1); sc = np.tanh(1.5 * sc / np.abs(sc).max()) * (np.clip(t / .003, 0, 1) * (.80 + .20 * np.exp(-t * 3)) * np.clip((d - t) / .004, 0, 1))[:, None]
sc = sc + .55 * bp(sc, 1500, 5200); sc = np.tanh(1.6 * sc / np.abs(sc).max()) / np.tanh(1.6); put('susto', sc, S0, 1.12); put('susto', np.stack([hp(no(d), 1200), hp(no(d), 1200)], 1) * (np.exp(-t * 6) * .16 + .025)[:, None] * np.clip((d - t) / .004, 0, 1)[:, None], S0, 1.0); put('susto', boom(1.06, 58, 2.0) * np.clip((1.06 - tt(1.06)) / .01, 0, 1), S0, .62); put('susto', croak(1.05, 34, .8, 1.5) * np.clip((1.05 - tt(1.05)) / .004, 0, 1), S0, .55)
for t0, g in ((S0, .75), (S0 + .44, .62), (S0 + .78, .70)): k = min(.6, 17.70 - t0); x = glass(.6, 34, .35)[:int(k * SR)]; put('susto', x * np.clip(np.arange(len(x))[::-1] / 200, 0, 1), t0, g, -.4); y = boom(.6, 82, 8)[:int(k * SR)]; put('susto', y * np.clip(np.arange(len(y))[::-1] / 200, 0, 1), t0, g * .55)
for k in M: M[k] *= (1 - seg(17.702, 17.945, .0015, .004))[:, None]                                                              # corte seco
# ---------- 6 · ônibus ----------
for i, t in enumerate((18.00, 18.24, 18.50, 18.76)): put('voz', wet(breath(.23, i % 2 == 0, .12 if i % 2 else 0), ROOM, .2), t, .32)
for i, t in enumerate((18.05, 18.47, 18.86, 19.22, 19.53)): put('mus', heart(), t, .44 + .07 * i)
for t in (18.10, 18.60, 19.35): put('sfx', norm(bp(no(.05), 700, 3500) * dec(.05, 90)), t, .10, .5)
put('sfx', drip(), 18.42, .16); put('sfx', drip(), 19.02, .16)
put('voz', croak(1.17, 17, .9, .9), 18.55, .46, .45); put('mus', strings(1.27, (98, 103.8, 147, 155.6, 220, 233), 1.7), 18.45, .42); put('mus', strings(1.02, (1109, 1175, 1661, 1760, 2349), 2.4, .5, 10000), 18.70, .26); put('voz', breath(.28, True, .7, 1.15), 18.99, .56); put('sfx', crackb(6, .35), 19.10, .22, .4)
put('susto', croak(.27, 40, 1.2, 1.6), 19.45, .72, .3)
for k in M: M[k] *= (1 - seg(19.722, 21, .002, .01))[:, None]
fim = boom(.28, 50, 7) * np.clip((.28 - tt(.28)) / .12, 0, 1); put('susto', fim, 19.72, .62)
# ---------- mix ----------
G = dict(amb=.95, sfx=.92, voz=.80, mus=.72, susto=.86); X = sum(M[k] * G[k] for k in M); X = hp(X, 28)
duck = 1 - .0 * T; X = X * duck[:, None]
g = float(sys.argv[2]) if len(sys.argv) > 2 else 1.0; X = X * g; soft = lambda x, k=.72: np.where(np.abs(x) > k, np.sign(x) * (k + (1 - k) * np.tanh((np.abs(x) - k) / (1 - k))), x); X = soft(X) * .665
X *= (np.clip((DUR - T) / .02, 0, 1))[:, None]; wavfile.write(sys.argv[1], SR, (np.clip(X, -1, 1) * 32767).astype(np.int16)); print('pico', 20 * np.log10(np.abs(X).max()))
def rms(a, b): x = X[int(a * SR):int(b * SR)]; return 20 * np.log10(np.sqrt((x ** 2).mean()) + 1e-9)
for n, a, b in (('ponto', 0, 2.0), ('susto1', 2.02, 2.4), ('ponto2', 2.6, 3.8), ('passagem', 3.8, 5.9), ('luzes', 5.9, 7.4), ('corrida', 7.4, 10), ('alca', 10.46, 11.1), ('queda', 11.55, 12), ('palma', 12.3, 13.9), ('lanch', 14.1, 15.7), ('silencio', 15.93, 16.6), ('SUSTO', 16.62, 17.7), ('mudo', 17.71, 17.94), ('onibus', 17.95, 19), ('final', 19, 19.72)): print(f'{n:9s} {rms(a, b):6.1f}')
