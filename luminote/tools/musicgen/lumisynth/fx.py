"""Effects: reverb, delay, chorus, sidechain, compression, saturation.

All effects are offline and latency-free (wet signals may be delayed on
purpose, e.g. pre-delay, but the dry path is never shifted).
"""
from __future__ import annotations

import math

import numpy as np
from scipy import signal as sps

from .dsp import SR, _smooth_gr, coef, filt, sos_bp, sos_hp, sos_lp, sos_highshelf, sos_lowshelf, svf

# ---------------------------------------------------------------------------
# Reverb: convolution with a procedurally generated stereo impulse response
# (frequency-dependent exponential decay + early reflections).
# ---------------------------------------------------------------------------

_IR_CACHE: dict = {}


def make_ir(rt60=2.0, predelay=0.015, damp=0.55, low_rt=1.1, size=1.0, er_level=0.35, seed=7, width=1.0):
    key = (rt60, predelay, damp, low_rt, size, er_level, seed, width)
    if key in _IR_CACHE:
        return _IR_CACHE[key]
    rng = np.random.default_rng(seed)
    n = int(SR * (rt60 * 1.15 + predelay + 0.05))
    t = np.arange(n) / SR
    bands = [
        (None, 250.0, rt60 * low_rt),
        (250.0, 1200.0, rt60),
        (1200.0, 4000.0, rt60 * (0.55 + 0.45 * (1 - damp))),
        (4000.0, 9000.0, rt60 * (0.30 + 0.45 * (1 - damp))),
        (9000.0, None, rt60 * (0.15 + 0.35 * (1 - damp))),
    ]
    chans = []
    for c in range(2):
        noise = rng.standard_normal(n)
        ir = np.zeros(n)
        for lo, hi, rt in bands:
            if lo is None:
                b = sps.sosfilt(sps.butter(4, hi, "lowpass", fs=SR, output="sos"), noise)
            elif hi is None:
                b = sps.sosfilt(sps.butter(4, lo, "highpass", fs=SR, output="sos"), noise)
            else:
                b = sps.sosfilt(sps.butter(2, [lo, hi], "bandpass", fs=SR, output="sos"), noise)
            ir += b * np.exp(-6.9078 * t / max(rt, 0.05))
        # diffuse build-up
        nb = int(0.03 * size * SR)
        ir[:nb] *= np.linspace(0, 1, nb) ** 2
        # early reflections
        er = np.zeros(n)
        for k in range(14):
            d = int((0.004 + rng.random() * 0.06 * size) * SR)
            er[d] += (rng.random() * 2 - 1) * (1 - k / 16)
        er = sps.sosfilt(sps.butter(2, 6000, "lowpass", fs=SR, output="sos"), er)
        ir = ir / np.sqrt(np.sum(ir ** 2)) + er_level * er / max(1e-9, np.sqrt(np.sum(er ** 2)))
        pd = int(predelay * SR)
        ir = np.concatenate([np.zeros(pd), ir])[:n]
        chans.append(ir)
    irs = np.stack(chans)
    if width < 1.0:
        m = irs.mean(axis=0)
        irs = m + (irs - m) * width
    irs /= np.sqrt(np.sum(irs ** 2) / 2)
    _IR_CACHE[key] = irs
    return irs


def reverb(x, rt60=2.0, predelay=0.015, damp=0.55, hp_hz=180.0, lp_hz=9000.0, seed=7, low_rt=1.0,
           width=1.0, er_level=0.35, size=1.0):
    """x: stereo (2, n) send signal. Returns wet (2, n+tail)."""
    irs = make_ir(rt60, predelay, damp, low_rt, size, er_level, seed, width)
    src = x.mean(axis=0) if x.ndim == 2 else x
    src = filt(src, sos_hp(hp_hz), sos_lp(lp_hz))
    # keep a little of the input stereo image
    side = (x[0] - x[1]) * 0.5 if x.ndim == 2 else None
    wl = sps.oaconvolve(src, irs[0])
    wr = sps.oaconvolve(src, irs[1])
    wet = np.stack([wl, wr])
    if side is not None:
        s = sps.oaconvolve(filt(side, sos_hp(hp_hz)), (irs[0] + irs[1]) * 0.5)
        wet[0] += s
        wet[1] -= s
    return wet


# ---------------------------------------------------------------------------
# Tempo-synced stereo delay (ping-pong) with damping in the feedback path
# ---------------------------------------------------------------------------

def delay(x, time_s, feedback=0.45, pingpong=True, lp_hz=5000.0, hp_hz=250.0, taps=None, mix_first=1.0):
    n = x.shape[-1]
    d = int(round(time_s * SR))
    if taps is None:
        taps = max(1, int(math.ceil(math.log(0.003) / math.log(max(feedback, 1e-3)))))
    out = np.zeros((2, n + d * taps))
    src = x.mean(axis=0) if x.ndim == 2 else x
    cur = filt(src, sos_hp(hp_hz), sos_lp(lp_hz))
    g = mix_first
    for k in range(1, taps + 1):
        ch = (k - 1) % 2 if pingpong else None
        if ch is None:
            out[0, k * d:k * d + n] += cur * g
            out[1, k * d:k * d + n] += cur * g
        else:
            out[ch, k * d:k * d + n] += cur * g
            out[1 - ch, k * d:k * d + n] += cur * g * 0.25
        cur = filt(cur, sos_lp(lp_hz * 0.9))
        g *= feedback
    return out


# ---------------------------------------------------------------------------
# Chorus / ensemble (modulated fractional delay, vectorised interpolation)
# ---------------------------------------------------------------------------

def chorus(x, rate_hz=0.4, depth_ms=3.0, base_ms=12.0, mix=0.5, phase=0.0, t0=0.0):
    """Stereo chorus. LFO phase is computed from absolute time t0 so that
    loop-synced rates (cycles per loop) stay seamless."""
    n = x.shape[-1]
    idx = np.arange(n, dtype=float)
    t = t0 + idx / SR
    out = np.empty((2, n))
    src = x if x.ndim == 2 else np.stack([x, x])
    for c in range(2):
        lfo = np.sin(2 * math.pi * rate_hz * t + phase + c * math.pi / 2)
        dly = (base_ms + depth_ms * lfo) * SR / 1000.0
        pos = idx - dly
        wet = np.interp(pos, idx, src[c], left=0.0)
        out[c] = src[c] * (1 - mix) + wet * mix
    return out


# ---------------------------------------------------------------------------
# Sidechain "volume shaper" driven by trigger times (exact, no detection lag)
# ---------------------------------------------------------------------------

def sidechain_curve(n, trig_samples, depth=0.7, release_s=0.18, attack_s=0.004, shape=2.0):
    g = np.ones(n)
    nr = int(release_s * SR)
    na = max(1, int(attack_s * SR))
    tpl_len = na + nr
    tt = np.arange(nr) / nr
    rel = 1.0 - depth * (1.0 - tt) ** shape
    att = np.linspace(1.0, 1.0 - depth, na, endpoint=False)
    tpl = np.concatenate([att, rel])
    for s in trig_samples:
        s = int(s) - na  # reach full duck exactly at the trigger
        a = max(0, s)
        b = min(n, s + tpl_len)
        if b <= a:
            continue
        seg = tpl[a - s:b - s]
        np.minimum(g[a:b], seg, out=g[a:b])
    return g


# ---------------------------------------------------------------------------
# Compressor (feed-forward, soft knee, stereo-linked)
# ---------------------------------------------------------------------------

def compress(x, threshold_db=-18.0, ratio=3.0, attack=0.01, release=0.15, knee_db=6.0, makeup_db=0.0, sc=None):
    det = np.max(np.abs(x if sc is None else sc), axis=0) if x.ndim == 2 else np.abs(x if sc is None else sc)
    lvl = 20 * np.log10(np.maximum(det, 1e-9))
    over = lvl - threshold_db
    gr = np.where(
        over <= -knee_db / 2,
        0.0,
        np.where(over >= knee_db / 2, over * (1 - 1 / ratio), (1 - 1 / ratio) * (over + knee_db / 2) ** 2 / (2 * knee_db)),
    )
    gr_s = _smooth_gr(gr, coef(attack), coef(release))
    g = 10 ** ((makeup_db - gr_s) / 20)
    return x * g


def compress_rel(x, cfg):
    """compress() accepting `threshold_rel`: threshold relative to the
    99.5th-percentile peak level of the signal (robust gain staging)."""
    c = dict(cfg)
    if "threshold_rel" in c:
        det = np.max(np.abs(x), axis=0) if x.ndim == 2 else np.abs(x)
        live = det[det > 1e-6]
        lv = 20 * np.log10(np.percentile(live, 99.5) + 1e-12) if live.size else -60.0
        c["threshold_db"] = lv + c.pop("threshold_rel")
    return compress(x, **c)


def saturate(x, drive=1.5, mix=1.0):
    y = np.tanh(drive * x) / np.tanh(drive)
    return x * (1 - mix) + y * mix


def eq(x, low=None, high=None, peaks=(), hp_hz=None, lp_hz=None):
    sos = []
    if hp_hz:
        sos.append(sos_hp(hp_hz))
    if lp_hz:
        sos.append(sos_lp(lp_hz))
    if low:
        sos.append(sos_lowshelf(*low))
    if high:
        sos.append(sos_highshelf(*high))
    from .dsp import sos_peak
    for p in peaks:
        sos.append(sos_peak(*p))
    return filt(x, *sos) if sos else x


def stereo_width(x, width=1.2):
    m = (x[0] + x[1]) * 0.5
    s = (x[0] - x[1]) * 0.5 * width
    return np.stack([m + s, m - s])


def haas_widen(x, ms=9.0, amount=0.5):
    """Mono -> wide stereo using a short delayed, filtered copy on one side (mono-compatible-ish)."""
    if x.ndim == 2:
        x = x.mean(axis=0)
    d = int(ms * SR / 1000)
    y = np.concatenate([np.zeros(d), x])[:x.shape[0]]
    side = filt(y - x, sos_hp(300.0)) * amount * 0.5
    return np.stack([x + side, x - side])


def auto_filter(x, cutoffs, q=0.8, mode="lp"):
    return svf(x, cutoffs, q, mode)


__all__ = [
    "reverb", "delay", "chorus", "sidechain_curve", "compress", "saturate", "eq", "stereo_width",
    "haas_widen", "auto_filter", "make_ir", "sos_bp",
]
