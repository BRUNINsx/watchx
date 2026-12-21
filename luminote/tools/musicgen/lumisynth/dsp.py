"""Low-level DSP: oscillators, envelopes, filters and numba kernels.

Everything here is deterministic and zero-latency (no processing adds delay to
the dry signal), which keeps the song grid sample-exact for the game.
"""
from __future__ import annotations

import math

import numpy as np
from numba import njit
from scipy import signal as sps

SR = 44100
TWO_PI = 2.0 * math.pi


def midi_hz(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=float) - 69.0) / 12.0)


def db(x):
    return 10.0 ** (x / 20.0)


# ---------------------------------------------------------------------------
# Oscillators (PolyBLEP band-limited, vectorised; freq may be scalar or array)
# ---------------------------------------------------------------------------

def phase(freq, n, phase0=0.0):
    if np.isscalar(freq):
        dt = np.full(n, float(freq) / SR)
    else:
        dt = np.asarray(freq, dtype=float)[:n] / SR
    ph = np.cumsum(dt)
    ph -= dt
    ph += phase0
    np.mod(ph, 1.0, out=ph)
    return ph, dt


def _blep(ph, dt):
    out = np.zeros_like(ph)
    m = ph < dt
    if m.any():
        t = ph[m] / dt[m]
        out[m] = t + t - t * t - 1.0
    m = ph > 1.0 - dt
    if m.any():
        t = (ph[m] - 1.0) / dt[m]
        out[m] = t * t + t + t + 1.0
    return out


def saw(freq, n, phase0=0.0):
    ph, dt = phase(freq, n, phase0)
    return 2.0 * ph - 1.0 - _blep(ph, dt)


def square(freq, n, phase0=0.0, pw=0.5):
    ph, dt = phase(freq, n, phase0)
    a = 2.0 * ph - 1.0 - _blep(ph, dt)
    ph2 = np.mod(ph + pw, 1.0)
    b = 2.0 * ph2 - 1.0 - _blep(ph2, dt)
    return a - b


def tri(freq, n, phase0=0.0):
    ph, _ = phase(freq, n, phase0)
    return 1.0 - 4.0 * np.abs(ph - 0.5)


def sine(freq, n, phase0=0.0):
    ph, _ = phase(freq, n, phase0)
    return np.sin(TWO_PI * ph)


def fm_op(carrier_hz, n, ratio, index, phase0=0.0, feedback=0.0):
    """Two-operator phase modulation. `index` may be an array (envelope)."""
    t = np.arange(n) / SR
    if np.isscalar(carrier_hz):
        pc = TWO_PI * carrier_hz * t + phase0
        pm = TWO_PI * carrier_hz * ratio * t
    else:
        ph, _ = phase(carrier_hz, n, 0.0)
        cum = np.cumsum(np.asarray(carrier_hz, dtype=float)[:n]) / SR
        pc = TWO_PI * cum + phase0
        pm = TWO_PI * cum * ratio
    mod = np.sin(pm)
    if feedback:
        mod = np.sin(pm + feedback * mod)
    return np.sin(pc + index * mod)


def detune_ratios(voices, cents):
    if voices == 1:
        return np.array([1.0])
    spread = np.linspace(-1.0, 1.0, voices)
    # slightly non-linear spread (outer voices further), like classic supersaws
    spread = np.sign(spread) * np.abs(spread) ** 1.3
    return 2.0 ** (spread * cents / 1200.0)


# ---------------------------------------------------------------------------
# Envelopes
# ---------------------------------------------------------------------------

def adsr(gate_s, a=0.005, d=0.1, s=0.7, r=0.1, curve=5.0):
    """ADSR envelope; total length = gate + release. Exponential decay/release."""
    ng = max(1, int(round(gate_s * SR)))
    na = max(1, int(round(a * SR)))
    nr = max(1, int(round(r * SR)))
    env = np.empty(ng + nr)
    t = np.arange(ng)
    att = np.minimum(t / na, 1.0)
    dec_t = np.maximum(t - na, 0) / max(1.0, d * SR)
    body = s + (1.0 - s) * np.exp(-curve * dec_t)
    env[:ng] = np.where(t < na, att, body)
    last = env[ng - 1]
    tr = np.arange(nr) / nr
    rel = last * np.exp(-curve * tr) * (1.0 - tr)  # reaches exactly 0
    env[ng:] = rel
    return env


def perc_env(n, decay_s, a=0.001, curve=1.0):
    t = np.arange(n) / SR
    env = np.exp(-t / max(decay_s, 1e-4))
    na = max(1, int(a * SR))
    env[:na] *= np.linspace(0.0, 1.0, na)
    if curve != 1.0:
        env = env ** curve
    # click-free tail
    nf = min(n, int(0.004 * SR))
    env[n - nf:] *= np.linspace(1.0, 0.0, nf)
    return env


def fade_edges(x, fin=0.0015, fout=0.004):
    n = x.shape[-1]
    a = min(n // 2, int(fin * SR))
    b = min(n // 2, int(fout * SR))
    if a > 0:
        x[..., :a] *= np.linspace(0.0, 1.0, a)
    if b > 0:
        x[..., n - b:] *= np.linspace(1.0, 0.0, b)
    return x


# ---------------------------------------------------------------------------
# Static biquads (RBJ cookbook) applied with scipy sosfilt
# ---------------------------------------------------------------------------

def _norm(b, a):
    b = np.asarray(b, float) / a[0]
    a = np.asarray(a, float) / a[0]
    return np.concatenate([b, a])[None, :]


def sos_lp(fc, q=0.707):
    w = TWO_PI * min(fc, SR * 0.45) / SR
    al = math.sin(w) / (2 * q)
    c = math.cos(w)
    return _norm([(1 - c) / 2, 1 - c, (1 - c) / 2], [1 + al, -2 * c, 1 - al])


def sos_hp(fc, q=0.707):
    w = TWO_PI * min(fc, SR * 0.45) / SR
    al = math.sin(w) / (2 * q)
    c = math.cos(w)
    return _norm([(1 + c) / 2, -(1 + c), (1 + c) / 2], [1 + al, -2 * c, 1 - al])


def sos_bp(fc, q=1.0):
    w = TWO_PI * min(fc, SR * 0.45) / SR
    al = math.sin(w) / (2 * q)
    c = math.cos(w)
    return _norm([al, 0, -al], [1 + al, -2 * c, 1 - al])


def sos_peak(fc, gain_db, q=1.0):
    A = 10 ** (gain_db / 40)
    w = TWO_PI * min(fc, SR * 0.45) / SR
    al = math.sin(w) / (2 * q)
    c = math.cos(w)
    return _norm([1 + al * A, -2 * c, 1 - al * A], [1 + al / A, -2 * c, 1 - al / A])


def sos_lowshelf(fc, gain_db, s=1.0):
    A = 10 ** (gain_db / 40)
    w = TWO_PI * fc / SR
    c = math.cos(w)
    al = math.sin(w) / 2 * math.sqrt((A + 1 / A) * (1 / s - 1) + 2)
    sa = 2 * math.sqrt(A) * al
    return _norm(
        [A * ((A + 1) - (A - 1) * c + sa), 2 * A * ((A - 1) - (A + 1) * c), A * ((A + 1) - (A - 1) * c - sa)],
        [(A + 1) + (A - 1) * c + sa, -2 * ((A - 1) + (A + 1) * c), (A + 1) + (A - 1) * c - sa],
    )


def sos_highshelf(fc, gain_db, s=1.0):
    A = 10 ** (gain_db / 40)
    w = TWO_PI * fc / SR
    c = math.cos(w)
    al = math.sin(w) / 2 * math.sqrt((A + 1 / A) * (1 / s - 1) + 2)
    sa = 2 * math.sqrt(A) * al
    return _norm(
        [A * ((A + 1) + (A - 1) * c + sa), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - sa)],
        [(A + 1) - (A - 1) * c + sa, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - sa],
    )


def filt(x, *sos_list):
    if not sos_list:
        return x
    sos = np.concatenate(sos_list, axis=0)
    return sps.sosfilt(sos, x, axis=-1)


def lp(x, fc, q=0.707):
    return filt(x, sos_lp(fc, q))


def hp(x, fc, q=0.707):
    return filt(x, sos_hp(fc, q))


def bp(x, fc, q=1.0):
    return filt(x, sos_bp(fc, q))


# ---------------------------------------------------------------------------
# Time-varying TPT state-variable filter (Zavalishin), numba
# ---------------------------------------------------------------------------

@njit(cache=True)
def _svf(x, g, k, mode):
    n = x.shape[0]
    y = np.empty(n)
    ic1 = 0.0
    ic2 = 0.0
    for i in range(n):
        gi = g[i]
        a1 = 1.0 / (1.0 + gi * (gi + k))
        a2 = gi * a1
        a3 = gi * a2
        v3 = x[i] - ic2
        v1 = a1 * ic1 + a2 * v3
        v2 = ic2 + a2 * ic1 + a3 * v3
        ic1 = 2.0 * v1 - ic1
        ic2 = 2.0 * v2 - ic2
        if mode == 0:
            y[i] = v2
        elif mode == 1:
            y[i] = v1 * k  # unity-peak band-pass
        else:
            y[i] = x[i] - k * v1 - v2
    return y


_SVF_MODES = {"lp": 0, "bp": 1, "hp": 2}


def svf(x, cutoff, q=0.707, mode="lp"):
    """Filter mono or stereo `x` with a (possibly per-sample) cutoff in Hz."""
    n = x.shape[-1]
    c = np.full(n, float(cutoff)) if np.isscalar(cutoff) else np.asarray(cutoff, float)[:n]
    if c.shape[0] < n:
        c = np.concatenate([c, np.full(n - c.shape[0], c[-1] if c.shape[0] else 1000.0)])
    c = np.clip(c, 15.0, SR * 0.45)
    g = np.tan(np.pi * c / SR)
    k = 1.0 / q
    m = _SVF_MODES[mode]
    if x.ndim == 1:
        return _svf(np.ascontiguousarray(x, dtype=np.float64), g, k, m)
    return np.stack([_svf(np.ascontiguousarray(ch, dtype=np.float64), g, k, m) for ch in x])


# ---------------------------------------------------------------------------
# Karplus-Strong plucked string, numba
# ---------------------------------------------------------------------------

@njit(cache=True)
def _ks(exc, n, period, gain, bright):
    y = np.zeros(n)
    pi = int(period)
    fr = period - pi
    ne = exc.shape[0]
    for i in range(n):
        v = exc[i] if i < ne else 0.0
        j = i - pi
        if j - 1 >= 0:
            a = y[j] * (1.0 - fr) + y[j - 1] * fr
            b = y[j - 1] * (1.0 - fr) + (y[j - 2] if j - 2 >= 0 else 0.0) * fr
            v += gain * (bright * a + (1.0 - bright) * 0.5 * (a + b))
        y[i] = v
    return y


def karplus(freq, n, rng, decay=0.996, bright=0.5, exc_ms=None, exc_lp=6000.0):
    period = SR / freq
    # averaging filter adds ~0.5*(1-bright) samples of delay; compensate tuning
    period_c = period - 0.5 * (1.0 - bright) - 0.5
    ne = int(exc_ms * SR / 1000) if exc_ms else int(period)
    exc = rng.standard_normal(max(ne, 2))
    exc = lp(exc, exc_lp)
    exc -= exc.mean()
    return _ks(exc, n, period_c, decay, bright)


# ---------------------------------------------------------------------------
# Dynamics kernels
# ---------------------------------------------------------------------------

@njit(cache=True)
def _smooth_gr(gr_db, att, rel):
    n = gr_db.shape[0]
    out = np.empty(n)
    s = 0.0
    for i in range(n):
        t = gr_db[i]
        if t > s:
            s = att * s + (1.0 - att) * t
        else:
            s = rel * s + (1.0 - rel) * t
        out[i] = s
    return out


@njit(cache=True)
def _release(g, rel):
    n = g.shape[0]
    out = np.empty(n)
    s = 1.0
    for i in range(n):
        r = s + (1.0 - s) * rel
        if g[i] < r:
            s = g[i]
        else:
            s = r
        out[i] = s
    return out


def coef(time_s):
    return math.exp(-1.0 / max(1.0, time_s * SR))


def pan_gains(pan):
    """Constant-power pan, pan in [-1, 1]."""
    a = (pan + 1.0) * math.pi / 4.0
    return math.cos(a) * math.sqrt(2.0), math.sin(a) * math.sqrt(2.0)


def to_stereo(x, pan=0.0):
    if x.ndim == 2:
        if pan:
            gl, gr = pan_gains(pan)
            x = x * np.array([[gl], [gr]])
        return x
    gl, gr = pan_gains(pan)
    return np.stack([x * gl, x * gr])
