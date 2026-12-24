"""Trilha original sintetizada (sem direitos de terceiros) + efeitos nos cortes, para TESTES.
Em edit de verdade use a musica que o usuario mandar."""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
SR = 44100; R = np.random.default_rng(7)
T = lambda d: np.arange(int(d * SR)) / SR
hz = lambda m: 440 * 2 ** ((m - 69) / 12)
def flt(x, f, k='low', o=2): return sosfilt(butter(o, f, k, fs=SR, output='sos'), x)
def saw(f, t, det=(0,)): return sum(((t * f * 2 ** (d / 1200) + R.random()) % 1) * 2 - 1 for d in det) / len(det)
class Mix:
    def __init__(s, d): s.x = np.zeros((2, int(d * SR) + SR * 3))
    def add(s, y, t, g=1., pan=0.):
        i = int(t * SR); y = y[:max(0, s.x.shape[1] - i)]
        if i >= 0: s.x[0, i:i + len(y)] += y * g * min(1, 1 - pan); s.x[1, i:i + len(y)] += y * g * min(1, 1 + pan)
def kick(d=.42): t = T(d); return np.tanh(2.6 * np.sin(2 * np.pi * (46 * t + 150 * .032 * (1 - np.exp(-t / .032)))) * np.exp(-t / .16)) + flt(R.standard_normal(len(t)), 3000, 'high') * np.exp(-t / .004) * .3
def b808(m, d): t = T(d); return np.tanh(2.2 * np.sin(2 * np.pi * hz(m) * t + 3 * np.exp(-t / .03)) * np.minimum(1, t / .004) * np.exp(-t / (d * .8)))
def clap(): t = T(.3); n = flt(R.standard_normal(len(t)), [900, 7000], 'band'); return n * (np.exp(-t / .07) + sum(np.exp(-np.abs(t - o) / .003) for o in (.0, .011, .023)))
def hat(d=.05): t = T(d * 4); return flt(R.standard_normal(len(t)), 7500, 'high') * np.exp(-t / d)
def pluck(m, d=.5): t = T(d); f = hz(m); return (np.sin(2 * np.pi * f * t + 2.2 * np.exp(-t / .07) * np.sin(4 * np.pi * f * t)) + .3 * saw(f, t, (-8, 8))) * np.exp(-t / (d * .35)) * np.minimum(1, t / .002)
def pad(ms, d, cut): t = T(d); return flt(sum(saw(hz(m), t, (-14, -5, 4, 13)) for m in ms), cut) * np.minimum(1, t / .05) * np.minimum(1, (d - t) / .05)
def whoosh(d=.34):
    t = T(d); n = R.standard_normal(len(t)); e = np.sin(np.pi * (t / d) ** 1.8) ** 2; return (flt(n, [350, 1600], 'band') + flt(n, [1600, 7000], 'band') * (t / d)) * e
def boom(d=1.6): t = T(d); return np.tanh(3 * np.sin(2 * np.pi * (34 * t + 60 * .09 * (1 - np.exp(-t / .09)))) * np.exp(-t / .5)) + flt(R.standard_normal(len(t)), 900) * np.exp(-t / .18) * .9
def riser(d):
    t = T(d); n = R.standard_normal(len(t)); y = np.zeros(len(t)); k = 24; L = len(t) // k
    for i in range(k): y[i * L:(i + 1) * L] = flt(n, [300 + i * 160, 1500 + i * 420], 'band')[i * L:(i + 1) * L]
    return y * (t / d) ** 2.4 + .25 * np.sin(2 * np.pi * np.cumsum(180 * 2 ** (t / d * 2.2)) / SR) * (t / d) ** 3
def reverb(x, d=2.2, m=.2):
    t = T(d); ir = np.stack([flt(R.standard_normal(len(t)), [250, 6500], 'band') * np.exp(-t / (d * .22)) for _ in 'LR']); ir /= np.sqrt((ir ** 2).sum(1, keepdims=True))
    return x + m * np.stack([fftconvolve(x[c], ir[c])[:x.shape[1]] for c in (0, 1)])

def stutter(d=.18): t = T(d); return np.sign(np.sin(2 * np.pi * 27 * t)) * flt(R.standard_normal(len(t)), [1200, 5200], 'band') * np.exp(-t / .12)

def trilha(bt, t0, beats, end, cortes=(), fala=None, paradas=()):
    """bt=s/batida, t0=drop. cortes=[(t, 'whoosh'|'boom')]. fala=(wav mono 44100, ganho)."""
    mel, dr, bs = Mix(end), Mix(end), Mix(end); CH = [(57, 60, 64), (53, 57, 60), (48, 55, 64), (55, 59, 62)]; LO = [33, 29, 36, 31]
    for i in range(int(round(t0 / bt / 4))):                          # intro: piano + pad abafado
        c = CH[[0, 1][i % 2]]; t = i * 4 * bt; mel.add(pad(c, 4 * bt, 420), t, .10)
        for j, k in enumerate([0, 2, 1, 2]): mel.add(pluck(c[k] + 12, 1.4), t + j * bt, .10, (-.3, .3)[j % 2])
    dr.add(riser(3 * bt), t0 - 3 * bt, .20)
    for q in range(6): dr.add(clap(), t0 - bt + q * bt / 6, .10 + .03 * q)
    LEAD = [76, None, 72, 74, 76, None, 79, 76, 72, None, 69, 72, 74, 72, 71, 69]
    for n in range(beats):
        t = t0 + n * bt; bar = n // 4; c = CH[bar % 4]; last = n >= beats - 2
        if n % 4 == 0: mel.add(pad(c + (c[0] + 12,), 4 * bt, 3400), t, .15); bs.add(b808(LO[bar % 4], bt * 2.4), t, .62)
        if n % 4 == 2: bs.add(b808(LO[bar % 4], bt * 1.4), t + bt / 2, .55)
        if last: continue
        dr.add(kick(), t, .95)
        if n % 2: dr.add(clap(), t, .42)
        for h in range(4 if n % 4 != 3 else 8): dr.add(hat(.03 if h % 2 else .05), t + h * bt / (4 if n % 4 != 3 else 8), .13, .25)
        for h in (0, 1):
            m = LEAD[(n * 2 + h) % 16]
            if m: mel.add(pluck(m, .6), t + h * bt / 2, .26, -.12); mel.add(pluck(m + 12, .5), t + h * bt / 2 + bt * .75, .07, .5)
        for h in range(4): mel.add(pluck(c[h % 3] + 12, .25), t + h * bt / 4, .07, .45)
    N = mel.x.shape[1]; tt = np.arange(N) / SR; ph = (tt - t0) % bt; duck = np.where((tt >= t0) & (tt < t0 + (beats - 2) * bt), 1 - .7 * np.exp(-ph / .11), 1)
    fx = Mix(end)
    for t, k in cortes:
        if k == 'boom': fx.add(boom(), t, .42)
        elif k == 'glitch': fx.add(stutter(), t, .22)
        elif k == 'riser': fx.add(riser(2 * bt), t - 2 * bt, .13)
        else: w = whoosh(); fx.add(w, t - .27, .20, R.uniform(-.4, .4))
    x = reverb(mel.x, m=.30) * duck + bs.x * np.where(tt >= t0, 1 - .5 * np.exp(-ph / .06), 1) * .8 + dr.x * .8 + reverb(fx.x, m=.15)
    for a, b in paradas:                                  # silencio seco antes de um impacto
        i, j = int(a * SR), int(b * SR); f = 200; g = np.ones(N); g[i:j] = .04; g[i - f:i] = np.linspace(1, .04, f); x = x * g
    if fala is not None:
        v = Mix(end); v.add(fala[0], 0, fala[1]); x = x * np.where(tt < t0 - .1, .8, 1) + reverb(v.x, 1.6, .16)
    x = x[:, :int(end * SR)]; x = np.tanh(x * .9); x *= .82 / np.abs(x).max(); f = int(.5 * SR); x[:, -f:] *= np.linspace(1, 0, f)
    return x
