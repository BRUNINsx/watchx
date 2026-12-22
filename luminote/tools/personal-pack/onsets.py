"""Onset envelopes and onset picking shared by analysis, charting and verification.

All times are seconds on the decoded-audio timeline (0 = first sample of audio.ogg).
Frame k of an envelope is at time (k * HOP) / SR + LAT, where LAT is the detector latency
calibrated on the official NoteX songs (exact note times known): the time at which the positive
spectral flux peaks relative to the true attack.
"""
from __future__ import annotations

import numpy as np
from scipy import signal as sps

SR = 44100
NFFT = 1024
HOP = 128
FPS = SR / HOP
# detector latency (s): flux peak time - true attack time, measured with tools/personal-pack/calibrate.py on the
# official songs (synthesized, sample-exact note times). Subtracted from every onset time.
LAT = -0.003

BANDS = {"low": (30.0, 160.0), "mid": (160.0, 2600.0), "high": (5000.0, 16000.0), "all": (30.0, 16000.0)}


def stft_mag(y: np.ndarray) -> np.ndarray:
    win = sps.get_window("hann", NFFT)
    pad = np.concatenate([np.zeros(NFFT // 2, np.float32), y.astype(np.float32), np.zeros(NFFT, np.float32)])
    n = 1 + (pad.size - NFFT) // HOP
    frames = np.lib.stride_tricks.as_strided(pad, shape=(n, NFFT), strides=(pad.strides[0] * HOP, pad.strides[0]))
    out = np.empty((NFFT // 2 + 1, n), np.float32)
    step = 4096
    for i in range(0, n, step):
        out[:, i:i + step] = np.abs(np.fft.rfft(frames[i:i + step] * win, axis=1)).T
    return out  # frame k centred at k*HOP/SR


def band_flux(mag: np.ndarray, lo: float, hi: float, log_k: float = 1000.0) -> np.ndarray:
    freqs = np.fft.rfftfreq(NFFT, 1 / SR)
    sel = (freqs >= lo) & (freqs < hi)
    m = np.log1p(log_k * mag[sel])
    d = np.diff(m, axis=1)
    f = np.maximum(d, 0).sum(axis=0)
    f = np.concatenate([[0.0], f]).astype(np.float64)
    return f / (np.percentile(f, 99) + 1e-9)


def envelopes(y: np.ndarray, harmonic: np.ndarray | None = None) -> dict[str, np.ndarray]:
    mag = stft_mag(y)
    env = {k: band_flux(mag, lo, hi) for k, (lo, hi) in BANDS.items()}
    if harmonic is not None:
        hm = stft_mag(harmonic)
        env["harm"] = band_flux(hm, 150.0, 4000.0)
    # loudness per frame (dB, smoothed) for sections
    rms = np.sqrt(np.mean(mag ** 2, axis=0) + 1e-12)
    env["db"] = 20 * np.log10(rms + 1e-9)
    return env


def frame_time(k) -> np.ndarray:
    return np.asarray(k) * HOP / SR - LAT


def time_frame(t) -> np.ndarray:
    return (np.asarray(t) + LAT) * SR / HOP


def pick(env: np.ndarray, delta: float = 0.5, min_gap_s: float = 0.03, win_s: float = 2.0) -> tuple[np.ndarray, np.ndarray]:
    """Adaptive peak picking -> (times s, strengths). Peak positions refined by parabolic interpolation."""
    win = int(win_s * FPS) | 1
    med = sps.medfilt(env, 31)
    loc = np.sqrt(np.maximum(sps.convolve((env - med) ** 2, np.ones(win) / win, mode="same"), 1e-12))
    thr = med + delta * loc
    pk, _ = sps.find_peaks(env, height=thr, distance=max(1, int(min_gap_s * FPS)))
    pk = pk[(pk > 0) & (pk < env.size - 1)]
    a, b, c = env[pk - 1], env[pk], env[pk + 1]
    den = a - 2 * b + c
    frac = np.where(np.abs(den) > 1e-12, 0.5 * (a - c) / den, 0.0)
    frac = np.clip(frac, -0.5, 0.5)
    return frame_time(pk + frac), env[pk]


def sample(env: np.ndarray, t) -> np.ndarray:
    """Linear interpolation of an envelope at times t (s)."""
    k = time_frame(t)
    return np.interp(k, np.arange(env.size), env, left=0.0, right=0.0)


def nearest(times: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Signed distance (s) from each t to the nearest value in sorted `times`."""
    if times.size == 0:
        return np.full(np.shape(t), np.inf)
    i = np.clip(np.searchsorted(times, t), 1, times.size - 1)
    lo, hi = times[i - 1], times[i]
    return np.where(np.abs(t - lo) <= np.abs(hi - t), lo - t, hi - t)
