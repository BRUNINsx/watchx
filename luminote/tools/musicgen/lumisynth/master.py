"""Mastering: ITU-R BS.1770-4 loudness, true peak, soft clip, look-ahead
true-peak limiter (offline, zero latency) and loudness targeting."""
from __future__ import annotations

import math

import numpy as np
from scipy import signal as sps

from . import fx
from .dsp import SR, _release, coef, db, filt, sos_hp


def _kweight_sos(sr=SR):
    G = 3.999843853973347
    f0 = 1681.974450955533
    Q = 0.7071752369554196
    K = math.tan(math.pi * f0 / sr)
    Vh = 10 ** (G / 20)
    Vb = Vh ** 0.4996667741545416
    a0 = 1 + K / Q + K * K
    b1 = [(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0]
    a1 = [1.0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    f0 = 38.13547087602444
    Q = 0.5003270373238773
    K = math.tan(math.pi * f0 / sr)
    a0 = 1 + K / Q + K * K
    b2 = [1.0, -2.0, 1.0]
    a2 = [1.0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0]
    return np.array([b1 + a1, b2 + a2])


def loudness(x):
    """Integrated loudness (LUFS) of stereo (2, n) float audio."""
    y = sps.sosfilt(_kweight_sos(), x, axis=-1)
    blk = int(0.4 * SR)
    hop = int(0.1 * SR)
    n = y.shape[1]
    if n < blk:
        return -70.0
    p = np.cumsum(np.concatenate([np.zeros((2, 1)), y ** 2], axis=1), axis=1)
    starts = np.arange(0, n - blk + 1, hop)
    z = (p[:, starts + blk] - p[:, starts]) / blk  # (2, nb)
    zs = z.sum(axis=0)
    lk = -0.691 + 10 * np.log10(np.maximum(zs, 1e-12))
    g1 = zs[lk > -70]
    if g1.size == 0:
        return -70.0
    rel = -0.691 + 10 * np.log10(g1.mean()) - 10
    g2 = zs[(lk > -70) & (lk > rel)]
    return float(-0.691 + 10 * np.log10(g2.mean()))


def short_term_max(x):
    y = sps.sosfilt(_kweight_sos(), x, axis=-1)
    blk = int(3.0 * SR)
    hop = int(0.1 * SR)
    p = np.cumsum(np.concatenate([np.zeros((2, 1)), y ** 2], axis=1), axis=1)
    starts = np.arange(0, y.shape[1] - blk + 1, hop)
    z = ((p[:, starts + blk] - p[:, starts]) / blk).sum(axis=0)
    return float(np.max(-0.691 + 10 * np.log10(np.maximum(z, 1e-12))))


def oversampled_peak(x, factor=4):
    """Per-sample true-peak envelope (max |x| of the 4x oversampled signal)."""
    up = sps.resample_poly(x, factor, 1, axis=-1)
    a = np.max(np.abs(up), axis=0)
    a = a[: (a.shape[0] // factor) * factor].reshape(-1, factor).max(axis=1)
    out = np.max(np.abs(x), axis=0)
    out[: a.shape[0]] = np.maximum(out[: a.shape[0]], a)
    return out


def true_peak_db(x):
    return float(20 * np.log10(np.max(oversampled_peak(x)) + 1e-12))


def soft_clip(x, threshold=0.7, ceiling=1.0):
    """Transparent below `threshold`; smoothly saturates towards `ceiling`."""
    a = np.abs(x)
    over = a > threshold
    if not over.any():
        return x
    y = x.copy()
    k = ceiling - threshold
    y[over] = np.sign(x[over]) * (threshold + k * np.tanh((a[over] - threshold) / k))
    return y


def limiter(x, ceiling_db=-1.5, lookahead_s=0.0015, release_s=0.08):
    """Offline look-ahead true-peak limiter with zero latency.

    The required gain is min-filtered over the look-ahead window then
    box-smoothed, which guarantees the gain is already low enough when each
    peak arrives; a one-pole release recovers smoothly."""
    ceil = db(ceiling_db)
    pk = oversampled_peak(x)
    req = np.minimum(1.0, ceil / np.maximum(pk, 1e-9))
    L = max(1, int(lookahead_s * SR))
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    # forward-looking min over [n, n+L]
    m = minimum_filter1d(req, size=L + 1, origin=-((L + 1) // 2))
    # trailing average over [n-L, n]
    g = uniform_filter1d(m, size=L + 1, origin=(L // 2))
    g = np.minimum(g, req)
    g = _release(g, 1.0 - coef(release_s))
    return x * g[None, :], g


def master(mix, target_lufs=-14.0, ceiling_db=-1.5, glue=None, tilt=None, clip_threshold=0.72, max_iter=8, verbose=True):
    x = sps.sosfiltfilt(sos_hp(18.0), mix, axis=-1)  # zero-phase DC / infrasonic removal (keeps the grid exact)
    if tilt:
        x = fx.eq(x, **tilt)
    if glue:
        x = fx.compress_rel(x, glue)
    gain_db = target_lufs - loudness(x)
    ceil = db(ceiling_db)
    y = x
    g = None
    for it in range(max_iter):
        z = x * db(gain_db)
        z = soft_clip(z, clip_threshold * ceil * 1.25, ceil * 1.25)
        y, g = limiter(z, ceiling_db)
        L = loudness(y)
        if verbose:
            print(f"    master iter {it}: gain {gain_db:+.2f} dB -> {L:.2f} LUFS, max GR {-20 * np.log10(g.min()):.1f} dB")
        if abs(L - target_lufs) < 0.05:
            break
        gain_db += (target_lufs - L) * 1.05
    gr = -20 * np.log10(np.maximum(g, 1e-9))
    stats = {"lufs": loudness(y), "tp": true_peak_db(y), "gr_max": float(gr.max()), "gr_mean": float(gr.mean()),
             "gain_db": gain_db}
    return y, stats


def apply_fade(x, start_sample, length_samples):
    n = x.shape[1]
    a = int(start_sample)
    b = min(n, a + int(length_samples))
    if a >= n:
        return x
    t = np.linspace(0, 1, b - a)
    x[:, a:b] *= (np.cos(t * math.pi) * 0.5 + 0.5)[None, :]
    x[:, b:] = 0.0
    return x
