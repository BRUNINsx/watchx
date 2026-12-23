#!/usr/bin/env python3
"""Independent sync audit of the personal pack (acceptance criteria G1-G6).

Judges the pack as the GAME plays it: note times come from the game's own parseChart (TypeScript, via
audit-helper.mjs), audio is checked as Chromium decodes it. None of the builder's onset detection, beat
refinement or note confirmation is used as evidence (only its file formats and transcode records).

    <venv>/bin/python -I tools/personal-pack/audit.py --out <dir> [--work <builder work dir>] [--src <mp3 dir>]
        [--only id ...] [--skip g6] [--playcheck] [--heldout file.py] [--baseline counts.json] [--jobs 3]
        [--approvals approvals.json] [--ref-pack <previous pack>]   (round-3 rules: review C1-C9)
    <venv>/bin/python -I tools/personal-pack/audit.py --selftest --out <dir>      (detector validation)

Writes <out>/analysis.json (per song / chart / note) and <out>/analysis.md. Expensive per-audio analysis
(onsets, beat trackers, HPSS) is cached by the audio file's SHA-1 in --cache, so re-runs only recompute
what changed.

Sign convention (one for every signed time in the report and analysis.json): grid beat or note time MINUS the time of
the attack it is compared with; + = late (after the attack), - = early.

Criteria (round-2 rules; thresholds below, see the sync-loop protocol):
  G1 same audio   Chromium decodeAudioData(audio.ogg) at 44.1 and 48 kHz vs the ffmpeg decode, and audio.ogg
                  vs the source file after the builder's recorded trim (5 excerpts + the last 10 s): |lag| <= 1 ms,
                  length == recorded trim within 1 ms.
  G2 same clock   TS parseChart note/hold times == an independent Python implementation of the timing map ==
                  the builder's beat_times, |d| <= 0.5 ms; all charts of a song share one timing map.
  G3 beat grid    3 beat trackers (T1 madmom RNN+DBN, T2 librosa DP, T3 librosa PLP) -> consensus beats, refined to
                  a strong onset. a) no run of >= 3 judged beats > 10 ms with one sign, isolated ones <= 2 % (a run
                  inside a G3-b window the reviewer approved as a flam / beat-parity pattern does not fail);
                  b) 10 s window signed median <= 3 ms (<= 5.4 ms if isolated, listed for inspection);
                  c) coverage: where the trackers agree with each other, >= 50 % of grid beats agree with them;
                  d) phase: no window on the off-beat (T2/T3 + kick/snare energy decide, T1 corroborates);
                  e) bars: D2 (harmony/bass) and D3 (timbre) must not agree on another bar phase (madmom D1
                  corroborates); f) tempo map: no 1-beat glitch points without a measured real edit (half-beat
                  steps, 16th-note steps in 16th-note music, steps under 30 ms and points with too few attacks go to
                  the reviewer, approvals "g3edits"), no points a fixed tempo explains, one BPM when one fits; rubato
                  mode (per-point tests) from the builder's own flag, or from the point spacing without one.
  G4 notes        detectors O1 log-mel superflux (1 ms hop), O2 time-domain band-energy slope (1 ms), O3 madmom
                  CNN onsets, and a held-out one loaded from --heldout. a) every note has some detector within
                  30 ms; b) per chart >= 99/99/98/97/97 % of notes have >= 2 detectors within 15 ms; c) median
                  |err| <= 5 ms and |median err| <= 3 ms. (Notes may sit on any fractional beat; ticks are information only.)
  G5 musical      notes over silence / without rhythmic support, density vs loudness per section, difficulty
                  ladder (x1.15 notes/s), note counts and notes/s vs the round-0 baseline, hold tails vs the end
                  of the note's own sound (blocking once the shifted-tail test discriminates).
  G6 game checks  tsc, vitest, validate.mjs, playcheck (optional, slow; cached by pack content hash).
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy import ndimage
from scipy import signal as sps

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
GAME = ROOT / "game"
PACK = GAME / "public" / "songs-personal"
OFFICIAL = GAME / "public" / "songs"
DIFFS = ["easy", "normal", "hard", "expert", "master"]
SR = 44100
HOP1 = 44  # ~1 ms analysis hop (0.9977 ms)
FPS1 = SR / HOP1
FEATURE_VERSION = 7

# ---- thresholds (protocol G1-G5)
G1_TOL_MS = 1.0
G2_TOL_MS = 0.5
G3_BEAT_TOL_MS = 10.0
G3_WIN_MED_MS = 3.0
G3_WIN_S = 10.0
G3_WIN_NOISE_MS = 5.4  # largest 10 s window |median error| measured on the official songs' exact grids (selftest)
G4_TOL_MS = 15.0
G4_MED_MS = 5.0
G4_MISS_MS = 30.0
G4_TICK_MS = 1.0
G5_TAIL_MS = 30.0
G5_DROP = 0.15
# round-2 criteria (sync-loop review of round 1)
G3_ISO_FRAC = 0.02  # isolated judged beats > 10 ms allowed per song (exact official grids: <= 1.8 %)
G3_WIN_MIN_JUDGED = 8  # C5: a 10 s window is judged on its signed median only with >= 8 judged beats
G3_WIN_BIG_MS = 6.0    # C5: such a window fails on |median| > 6 ms alone
G3_WIN_SE_K = 2.0      # C5: otherwise |median| > 3 ms, > 2 x bootstrap SE of the median and >= 2 of 3 public detectors past 3 ms, same side
G3_EDIT_HALF = (0.4, 0.6)  # M4: a map step of 0.4-0.6 beat that no test shows goes to the reviewer (half-beat steps in 8th-note grooves)
G3_EDIT_MIN_STRONG = 10    # M4: ... as does one whose 16 after-beats hold < 10 strong onsets (the attack test cannot reach 10/16)
G3_EDIT_STEP_TOL_MS = 10.0  # a reviewer verdict on an edit point holds only while the map's step there stays within this
# Round-4 review, routing only (no pass criterion changes): edit steps the attack test cannot decide either way also go to the
# reviewer: a 16th-note step (0.25 +- 0.03 beat) in a song whose strong onsets run on 16ths, and any step under 30 ms (less than
# twice the 15 ms tolerance, so "with" and "without" hit the same onsets).
G3_EDIT_16TH = (0.22, 0.28)
G3_EDIT_SMALL_MS = 30.0
# "Strong onsets run on 16ths": the share of the song's strong consensus onsets (charted span) within 15 ms of an odd 16th
# (beat + 1/4, beat + 3/4) is at least this many times the share that onsets at random times would have there (4 x 15 ms per beat).
G3_16TH_OVER_CHANCE = 1.5
G3_WIN_REVIEW_TOL_MS = 2.0  # a reviewer verdict on a G3-b window holds only while the window's median stays within this
# A G3-b window the reviewer approved as a flam / beat-parity pattern (two attacks per beat, or alternating beats, so the
# consensus sits on the other attack, not the beat): G3-a runs that lie inside it do not fail. The approval says so with
# "pattern": "flam" | "parity", or its reason names it (this regex).
G3_PATTERN_RE = r"\bflams?\b|parity|alternat|\bahead of the (kick|snare|beat)"
GLOBAL_OFFSET_MS = 2.5  # a global grid offset is called only when >= 3 of 4 detectors agree on the side beyond this
G3_BAR_MARGIN = 0.3  # D2 and D3 must both prefer the same wrong bar phase by this z-score margin
G4_SIGNED_MS = 3.0
# G4 thresholds calibrated on the official charts (exact by construction): per difficulty, the MEDIAN over the official charts
# of what this audit measures there (--selftest recomputes them as `official_ref` and the report flags any drift).
#  G4-b: % of notes with >= 2 of the 4 detectors each within 15 ms;
#  G4-a: % of notes with none of the public detectors (O1/O2/O3) within 30 ms (max allowed);
#  H15:  % of notes with the held-out detector within 15 ms (reported next to each chart, not a rule).
G4B_MIN = {"easy": 99.665, "normal": 99.66, "hard": 98.53, "expert": 97.23, "master": 93.64}
G4A_MAX_PCT = {"easy": 0.0, "normal": 0.0, "hard": 0.0, "expert": 0.668, "master": 1.78}
H15_OFFICIAL = {"easy": 98.705, "normal": 98.23, "hard": 91.45, "expert": 87.505, "master": 79.38}
OFFICIAL_REF_CHARTS = {"easy": 8, "normal": 9, "hard": 9, "expert": 8, "master": 7}
NPS_PERSONAL = {"easy": (1.0, 1.5), "normal": (2.0, 2.8), "hard": (3.0, 4.5), "expert": (3.8, 6.5), "master": (4.5, 9.0)}
LADDER = 1.15  # each difficulty >= 1.15 x the previous one's notes/s
CAP_GAP_MS = {"easy": 380, "normal": 210, "hard": 125, "expert": 95, "master": 70}
HOLD_DISC_MIN = 0.80  # hold tails moved by +-1/2 beat that the tail check must catch before it may block
XFEAT_VERSION = 1

# ---- detector bias (detected - true attack, s), measured with --selftest on the official songs (synthesized,
# sample-exact note times); subtracted from every detected time. See analysis.md "Detector validation".
BIAS = {"O1": 0.0002, "O2": -0.0004, "O3": 0.0006, "T1": 0.0032, "T2": 0.0171, "T3": 0.0117}
CLUSTER_S = 0.010  # onsets of different methods within 10 ms are the same event


# ============================================================================ audio


def run(cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, **kw)


def decode(path: Path, sr: int | None = SR, channels: int = 2) -> tuple[np.ndarray, int]:
    """ffmpeg decode -> float32 (channels, n). sr=None keeps the file's own rate (no resampler)."""
    if sr is None:
        info = json.loads(run(["ffprobe", "-v", "quiet", "-print_format", "json", "-show_streams", "-select_streams", "a:0", str(path)]).stdout)
        sr = int(info["streams"][0]["sample_rate"])
        cmd = ["ffmpeg", "-nostdin", "-v", "error", "-i", str(path), "-map", "0:a:0", "-f", "f32le", "-ac", str(channels), "-"]
    else:
        cmd = ["ffmpeg", "-nostdin", "-v", "error", "-i", str(path), "-map", "0:a:0", "-f", "f32le", "-ac", str(channels), "-ar", str(sr), "-"]
    x = np.frombuffer(run(cmd).stdout, np.float32).reshape(-1, channels).T.copy()
    return x, sr


def mono(path: Path) -> np.ndarray:
    x, _ = decode(path)
    return x.mean(0).astype(np.float32)


def sha1(path: Path) -> str:
    h = hashlib.sha1()
    with open(path, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def frames(y: np.ndarray, nfft: int, hop: int):
    pad = np.concatenate([np.zeros(nfft // 2, np.float32), y.astype(np.float32), np.zeros(nfft, np.float32)])
    n = 1 + (pad.size - nfft) // hop
    return np.lib.stride_tricks.as_strided(pad, shape=(n, nfft), strides=(pad.strides[0] * hop, pad.strides[0])), n


def parabolic(x: np.ndarray, pk: np.ndarray) -> np.ndarray:
    pk = np.asarray(pk, int)
    ok = (pk > 0) & (pk < x.size - 1)
    frac = np.zeros(pk.size)
    a, b, c = x[pk[ok] - 1], x[pk[ok]], x[pk[ok] + 1]
    den = a - 2 * b + c
    frac[ok] = np.clip(np.where(np.abs(den) > 1e-12, 0.5 * (a - c) / np.where(np.abs(den) > 1e-12, den, 1), 0.0), -0.5, 0.5)
    return pk + frac


def nearest(times: np.ndarray, t) -> tuple[np.ndarray, np.ndarray]:
    """(signed distance times[j]-t, index j) of the nearest element of sorted `times` to each t."""
    t = np.asarray(t, float)
    if times.size == 0:
        return np.full(t.shape, np.inf), np.zeros(t.shape, int)
    i = np.clip(np.searchsorted(times, t), 1, max(1, times.size - 1))
    if times.size == 1:
        return times[0] - t, np.zeros(t.shape, int)
    lo, hi = times[i - 1], times[i]
    use_lo = np.abs(t - lo) <= np.abs(hi - t)
    j = np.where(use_lo, i - 1, i)
    return times[j] - t, j


# ============================================================================ onset detectors (public ensemble)


def adaptive_peaks(x: np.ndarray, min_gap: int, med_w: int, k: float, floor: float) -> np.ndarray:
    """Local maxima of x above (moving median + k * moving mean-abs-deviation + floor), >= min_gap apart."""
    med = ndimage.median_filter(x, size=med_w | 1, mode="nearest")
    dev = ndimage.uniform_filter1d(np.abs(x - med), size=(med_w * 3) | 1, mode="nearest")
    pk, _ = sps.find_peaks(x, height=med + k * dev + floor, distance=max(1, min_gap))
    return pk


def o1_superflux(y: np.ndarray) -> dict:
    """O1: log-mel spectral flux with a frequency max-filter on the reference frame (SuperFlux style),
    1024-sample window, ~1 ms hop, lag 5 frames; peak = onset."""
    import librosa

    nfft, lag = 1024, 5
    fr, n = frames(y, nfft, HOP1)
    win = sps.get_window("hann", nfft).astype(np.float32)
    M = librosa.filters.mel(sr=SR, n_fft=nfft, n_mels=96, fmin=30.0, fmax=16000.0).astype(np.float32)
    L = np.empty((n, M.shape[0]), np.float32)
    for i in range(0, n, 8192):
        mag = np.abs(np.fft.rfft(fr[i:i + 8192] * win, axis=1)).astype(np.float32)
        L[i:i + 8192] = np.log1p(10.0 * (mag @ M.T))
    ref = ndimage.maximum_filter1d(L, 3, axis=1)
    sf = np.zeros(n, np.float32)
    sf[lag:] = np.maximum(L[lag:] - ref[:-lag], 0).sum(1)
    del L, ref
    sf = sf / (np.percentile(sf, 99.5) + 1e-9)
    sf = ndimage.gaussian_filter1d(sf, 1.0)
    pk = adaptive_peaks(sf, min_gap=int(0.020 * FPS1), med_w=int(0.25 * FPS1), k=1.2, floor=0.04)
    t = parabolic(sf, pk) / FPS1
    return {"o1_t": t, "o1_s": sf[pk].astype(np.float32), "o1_env": sf.astype(np.float16)}


O2_FB = [(40, 100), (100, 200), (200, 400), (400, 800), (800, 1600), (1600, 3200), (3200, 6400), (6400, 16000)]
O2_GROUPS = {"low": (0, 1), "mid": (2, 3, 4, 5), "high": (7,)}  # kick / snare-voice / hats


def o2_energy_slope(y: np.ndarray) -> dict:
    """O2: time-domain filterbank (8 zero-phase band-passes), Hilbert envelope per band, ~1 ms log energy;
    detection function = sum of the positive 4 ms log-energy slopes of all bands; onset = its peak.
    Group curves (low/mid/high log energy) are kept for the band labels and the beat-energy checks."""
    from scipy.fft import next_fast_len

    n = y.size
    nf = next_fast_len(n)
    Y = np.fft.rfft(y.astype(np.float64), nf)
    fq = np.fft.rfftfreq(nf, 1 / SR)
    idx = np.arange(0, n, HOP1)
    odf = np.zeros(idx.size)
    Lb = []
    for bi, (lo, hi) in enumerate(O2_FB):
        # zero-phase band-pass: |H|^2 of a 2nd-order Butterworth applied in the frequency domain, then the analytic
        # signal (positive frequencies only) -> Hilbert envelope
        b, a = sps.butter(2, [lo, hi], btype="bandpass", fs=SR)
        _, h = sps.freqz(b, a, worN=fq, fs=SR)
        X = Y * (np.abs(h) ** 2)
        Z = np.zeros(nf, np.complex128)
        Z[: X.size] = X * 2
        Z[0] = X[0]
        env = np.abs(np.fft.ifft(Z))[:n]
        sm = int(0.002 * SR) | 1
        e = sps.fftconvolve(env * env, np.hanning(sm) / np.hanning(sm).sum(), mode="same")[idx]
        L = 10 * np.log10(np.maximum(e, 0) / (np.percentile(e, 99) + 1e-12) + 1e-7)
        Lb.append(L)
        hh = 4 if lo < 200 else 2
        d = np.zeros_like(L)
        d[hh:-hh] = L[2 * hh:] - L[:-2 * hh]
        # a rise only counts when the band ends up within 40 dB of its loud level
        d[L < -40] = 0
        odf += np.maximum(d, 0) / len(O2_FB)
    del Y, Z, X
    odf = ndimage.gaussian_filter1d(odf, 1.0)
    pk = adaptive_peaks(odf, min_gap=int(0.020 * FPS1), med_w=int(0.25 * FPS1), k=2.0, floor=0.8)
    t = parabolic(odf, pk) / FPS1
    out = {"o2_t": t, "o2_s": odf[pk].astype(np.float32), "o2_env": odf.astype(np.float16)}
    for g, members in O2_GROUPS.items():
        e = sum(10 ** (Lb[i] / 10) for i in members)
        out[f"o2{g}_L"] = (10 * np.log10(e / len(members) + 1e-7)).astype(np.float16)
        # group onsets (for the rhythmic-support check): peaks of the group's own positive slope
        gd = sum(np.maximum(np.r_[np.zeros(4), Lb[i][8:] - Lb[i][:-8], np.zeros(4)], 0) * (Lb[i] > -40) for i in members) / len(members)
        gd = ndimage.gaussian_filter1d(gd, 1.0)
        gp = adaptive_peaks(gd, min_gap=int(0.030 * FPS1), med_w=int(0.3 * FPS1), k=2.0, floor=1.5)
        out[f"o2{g}_t"] = parabolic(gd, gp) / FPS1
    return out


def madmom_signal(y: np.ndarray):
    from madmom.audio.signal import Signal

    return Signal(y.astype(np.float32), sample_rate=SR, num_channels=1)


def o3_cnn(y: np.ndarray) -> dict:
    """O3: madmom CNN onset activation (100 fps), peaks refined by parabolic interpolation."""
    from madmom.features.onsets import CNNOnsetProcessor

    act = CNNOnsetProcessor()(madmom_signal(y)).astype(np.float64)
    pk, _ = sps.find_peaks(act, height=0.25, distance=3)
    t = parabolic(act, pk) / 100.0
    return {"o3_t": t, "o3_s": act[pk].astype(np.float32), "o3_act": act.astype(np.float32)}


# ============================================================================ beat trackers


def beat_trackers(y: np.ndarray) -> dict:
    """T1 madmom RNN beats + DBN, T2 librosa DP beat_track, T3 librosa PLP peaks; D1 madmom downbeats."""
    import librosa
    from madmom.features.beats import DBNBeatTrackingProcessor, RNNBeatProcessor
    from madmom.features.downbeats import DBNDownBeatTrackingProcessor, RNNDownBeatProcessor

    sig = madmom_signal(y)
    act = RNNBeatProcessor()(sig).astype(np.float64)
    b1 = DBNBeatTrackingProcessor(fps=100, min_bpm=55, max_bpm=215)(act)
    f1 = np.round(b1 * 100).astype(int)
    t1 = parabolic(act, np.clip(f1, 0, act.size - 1)) / 100.0
    hop = 256
    oenv = librosa.onset.onset_strength(y=y, sr=SR, hop_length=hop)
    _, f2 = librosa.beat.beat_track(onset_envelope=oenv, sr=SR, hop_length=hop, trim=False, units="frames")
    t2 = parabolic(oenv.astype(np.float64), f2) * hop / SR
    pulse = librosa.beat.plp(onset_envelope=oenv, sr=SR, hop_length=hop, tempo_min=50, tempo_max=220)
    f3 = np.flatnonzero(librosa.util.localmax(pulse) & (pulse > 0.2 * ndimage.maximum_filter1d(pulse, int(4 * SR / hop))))
    t3 = parabolic(pulse.astype(np.float64), f3) * hop / SR
    dact = RNNDownBeatProcessor()(sig)
    db = DBNDownBeatTrackingProcessor(beats_per_bar=[3, 4], fps=100)(dact)
    return {"t1": t1, "t1_act": act.astype(np.float32), "t2": t2, "t3": t3, "d1_t": db[:, 0], "d1_pos": db[:, 1].astype(np.int8)}


# ============================================================================ harmonic / loudness / chroma


def harmonic_features(y: np.ndarray) -> dict:
    """HPSS harmonic level (150-4000 Hz, dB, 5.8 ms frames), chroma of the harmonic part (23 ms), loudness (10 ms)."""
    import librosa

    y2 = librosa.resample(y, orig_sr=SR, target_sr=22050, res_type="soxr_hq")
    D = np.abs(librosa.stft(y2, n_fft=1024, hop_length=128))
    H, P = librosa.decompose.hpss(D, kernel_size=(31, 31))
    fq = librosa.fft_frequencies(sr=22050, n_fft=1024)
    sel = (fq >= 150) & (fq <= 4000)
    h_db = 10 * np.log10((H[sel] ** 2).sum(0) + 1e-10)
    p_db = 10 * np.log10((P ** 2).sum(0) + 1e-10)
    chroma = librosa.feature.chroma_stft(S=H[:, ::4] ** 2, sr=22050, n_fft=1024, hop_length=512)
    lowsel = fq <= 160
    bass = librosa.feature.chroma_stft(S=(H[:, ::4] * lowsel[:, None]) ** 2, sr=22050, n_fft=1024, hop_length=512)
    fr, n = frames(y, 882, 441)
    rms = np.sqrt(np.mean(fr.astype(np.float64) ** 2, axis=1) + 1e-12)
    return {"h_db": h_db.astype(np.float32), "p_db": p_db.astype(np.float32), "h_fps": np.float64(22050 / 128),
            "chroma": chroma.astype(np.float32), "bass": bass.astype(np.float32), "c_fps": np.float64(22050 / 512),
            "loud_db": (20 * np.log10(rms)).astype(np.float32), "loud_fps": np.float64(100.0)}


# ============================================================================ feature cache


def load_heldout(path: str | None):
    if not path or not Path(path).exists():
        return None
    spec = importlib.util.spec_from_file_location("audit_heldout", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def features(audio: Path, cache: Path, heldout_path: str | None = None, y: np.ndarray | None = None) -> dict:
    cache.mkdir(parents=True, exist_ok=True)
    key = sha1(audio)[:20]
    fpath = cache / f"feat-{key}-v{FEATURE_VERSION}.npz"
    if fpath.exists():
        out = dict(np.load(fpath))
    else:
        y = mono(audio) if y is None else y
        out = {"duration": np.float64(y.size / SR)}
        out.update(o1_superflux(y))
        out.update(o2_energy_slope(y))
        out.update(o3_cnn(y))
        out.update(beat_trackers(y))
        out.update(harmonic_features(y))
        tmp = fpath.with_suffix(".tmp.npz")
        np.savez_compressed(tmp, **out)
        os.replace(tmp, fpath)
    ho = load_heldout(heldout_path)
    if ho is not None:
        hpath = cache / f"held-{key}-{ho.NAME}{ho.VERSION}.npz"
        if hpath.exists():
            h = dict(np.load(hpath))
        else:
            y = mono(audio) if y is None else y
            ht, hs = ho.detect(y)
            h = {"h_t": np.asarray(ht, float), "h_s": np.asarray(hs, np.float32)}
            np.savez_compressed(hpath, **h)
        out.update(h)
        out["h_t"] = out["h_t"] - float(getattr(ho, "BIAS_S", 0.0))
    # detector bias correction at load time (the cache keeps raw detector times)
    for key, b in (("o1_t", "O1"), ("o2_t", "O2"), ("o2low_t", "O2"), ("o2mid_t", "O2"), ("o2high_t", "O2"), ("o3_t", "O3"),
                   ("t1", "T1"), ("t2", "T2"), ("t3", "T3")):
        if key in out:
            out[key] = out[key] - BIAS[b]
    return out


def extra_features(audio: Path, cache: Path) -> dict:
    """Round-2 features, cached apart from the detector cache: beat-level timbre (MFCC, 23 ms) for the D3 downbeat
    estimator, and the HPSS-harmonic level in 2-semitone bands 100 Hz-5 kHz (dB, 5.8 ms) for hold-tail sound ends."""
    key = sha1(audio)[:20]
    fpath = cache / f"xfeat-{key}-v{XFEAT_VERSION}.npz"
    if fpath.exists():
        return dict(np.load(fpath))
    import librosa

    y2 = librosa.resample(mono(audio), orig_sr=SR, target_sr=22050, res_type="soxr_hq")
    mf = librosa.feature.mfcc(y=y2, sr=22050, n_mfcc=20, n_fft=2048, hop_length=512)
    D = np.abs(librosa.stft(y2, n_fft=1024, hop_length=128))
    H, _ = librosa.decompose.hpss(D, kernel_size=(31, 31))
    fq = librosa.fft_frequencies(sr=22050, n_fft=1024)
    edges = 100.0 * 2 ** (np.arange(0, 69, 2) / 12)
    P = H.astype(np.float64) ** 2
    bands = []
    for lo, hi in zip(edges[:-1], edges[1:]):
        sel = (fq >= lo) & (fq < hi)
        if not sel.any():
            sel = np.zeros(fq.size, bool)
            sel[int(np.argmin(np.abs(fq - np.sqrt(lo * hi))))] = True
        bands.append(P[sel].sum(0))
    out = {"mfcc": mf.astype(np.float32), "x_fps": np.float64(22050 / 512),
           "pb": (10 * np.log10(np.array(bands) + 1e-10)).astype(np.float16), "pb_fps": np.float64(22050 / 128), "pb_edges": edges}
    tmp = fpath.with_suffix(".tmp.npz")
    np.savez_compressed(tmp, **out)
    os.replace(tmp, fpath)
    return out


def _xfeatures_job(args):
    audio, cache = args
    t0 = time.time()
    extra_features(Path(audio), Path(cache))
    return audio, time.time() - t0


def _features_job(args):
    audio, cache, heldout = args
    t0 = time.time()
    features(Path(audio), Path(cache), heldout)
    return audio, time.time() - t0


# ============================================================================ ensemble


def ensemble(F: dict) -> dict:
    """Consensus onsets: events where >= 2 of O1/O2/O3 have an onset within CLUSTER_S. Time = median of the
    1 ms methods (O1, O2) present, else O3. Strength = mean percentile rank of the members."""
    lists = []
    for m, key in enumerate(("o1", "o2", "o3")):
        t, s = F[f"{key}_t"], F[f"{key}_s"].astype(float)
        r = np.argsort(np.argsort(s)) / max(1, s.size - 1) if s.size else s
        lists.append((t, r, np.full(t.size, m)))
    t = np.concatenate([a[0] for a in lists])
    r = np.concatenate([a[1] for a in lists])
    m = np.concatenate([a[2] for a in lists])
    o = np.argsort(t, kind="stable")
    t, r, m = t[o], r[o], m[o]
    ct, cs, cn, cm = [], [], [], []
    i = 0
    n = t.size
    while i < n:
        j = i + 1
        while j < n and t[j] - t[i] <= CLUSTER_S:
            j += 1
        mem = slice(i, j)
        mm = m[mem]
        if len(set(mm.tolist())) >= 2:
            tt, rr = t[mem], r[mem]
            # one onset per method: the strongest
            pick_t, pick_r, pick_m = [], [], []
            for q in sorted(set(mm.tolist())):
                k = np.flatnonzero(mm == q)
                b = k[np.argmax(rr[k])]
                pick_t.append(tt[b]); pick_r.append(rr[b]); pick_m.append(q)
            pick_t, pick_m = np.array(pick_t), np.array(pick_m)
            prec = pick_t[pick_m < 2]
            ct.append(float(np.median(prec)) if prec.size else float(pick_t[0]))
            cs.append(float(np.mean(pick_r)))
            cn.append(len(pick_m))
            cm.append(int(sum(1 << int(q) for q in pick_m)))
            i = j
        else:
            i += 1
    return {"t": np.array(ct), "s": np.array(cs), "n": np.array(cn, int), "mask": np.array(cm, int)}


# ============================================================================ chart times (G2)


def py_beat_ms(timing: dict, beats) -> np.ndarray:
    """Independent implementation of the timing map (docs/CHART_FORMAT.md): beat 0 is at offsetMs, each BPM
    point starts a segment of 60000/bpm ms per beat; the first segment extends backwards, the last forwards."""
    pts = {}
    for p in timing["bpms"]:
        pts[float(p["beat"])] = float(p["bpm"])  # a repeated beat: the later entry wins
    B = np.array(sorted(pts))
    M = np.array([60000.0 / pts[b] for b in B])
    B[0] = min(B[0], 0.0)
    T = np.empty(B.size)
    T[0] = float(timing["offsetMs"]) + B[0] * M[0]
    for i in range(1, B.size):
        T[i] = T[i - 1] + (B[i] - B[i - 1]) * M[i - 1]
    b = np.atleast_1d(np.asarray(beats, float))
    i = np.clip(np.searchsorted(B, b, side="right") - 1, 0, B.size - 1)
    return T[i] + (b - B[i]) * M[i]


def g2_clock(notes_json: dict, sid: str) -> dict:
    song = notes_json["songs"][sid]
    res = {"charts": {}, "pass": True, "problems": []}
    sys.path.insert(0, str(HERE))
    try:
        from analysis import beat_times as builder_beat_times  # the builder's clock (what it charted with)
    except Exception as e:  # pragma: no cover
        builder_beat_times = None
        res["problems"].append(f"builder beat_times not importable: {e}")
    timings = []
    for d, c in song["charts"].items():
        if "error" in c:
            res["pass"] = False
            res["problems"].append(f"{d}: parseChart error {c['error'][:200]}")
            continue
        N = np.array([[n[3], n[4], n[5] if n[5] is not None else np.nan, n[6] if n[6] is not None else np.nan] for n in c["notes"]], float)
        ts_t, beat = N[:, 1], N[:, 0]
        py_t = py_beat_ms(c["timing"], beat)
        hm = ~np.isnan(N[:, 2])
        py_e = py_beat_ms(c["timing"], N[hm, 2]) if hm.any() else np.zeros(0)
        dmax = float(max(np.max(np.abs(py_t - ts_t)), np.max(np.abs(py_e - N[hm, 3])) if hm.any() else 0.0))
        bmax = None
        if builder_beat_times is not None:
            bt = builder_beat_times(c["timing"], beat) * 1000
            be = builder_beat_times(c["timing"], N[hm, 2]) * 1000 if hm.any() else np.zeros(0)
            bmax = float(max(np.max(np.abs(bt - ts_t)), np.max(np.abs(be - N[hm, 3])) if hm.any() else 0.0))
        g12 = np.asarray(c.get("grid12") or [], float)
        gmax = float(np.max(np.abs(py_beat_ms(c["timing"], np.arange(g12.size) / 12) - g12))) if g12.size else None
        ok = dmax <= G2_TOL_MS and (bmax is None or bmax <= G2_TOL_MS) and (gmax is None or gmax <= G2_TOL_MS) and not c.get("crossErrors")
        res["charts"][d] = {"maxAbsPyMs": dmax, "maxAbsBuilderMs": bmax, "gridMaxAbsMs": gmax, "crossErrors": c.get("crossErrors", []), "pass": ok}
        res["pass"] &= ok
        timings.append(json.dumps(c["timing"], sort_keys=True))
    if len(set(timings)) > 1:
        res["pass"] = False
        res["problems"].append("charts of the song do not share one timing map")
    if song.get("metaErrors"):
        res["pass"] = False
        res["problems"].append("song.json: " + "; ".join(song["metaErrors"][:5]))
    return res


# ============================================================================ G1


def xcorr_lag(a: np.ndarray, ref: np.ndarray, start: int, maxlag: int) -> tuple[float, float, float]:
    """Lag (samples, sub-sample) of excerpt `a` (taken at `start` of its own timeline) inside `ref`:
    a[i] ~ ref[start + i + lag]. Returns (lag, normalized peak correlation, residual dB after alignment)."""
    n = a.size
    pad = np.concatenate([np.zeros(maxlag), ref, np.zeros(maxlag + n)])
    seg = pad[start: start + n + 2 * maxlag]
    if seg.size < n + 2 * maxlag or np.sqrt(np.mean(a.astype(float) ** 2)) < 1e-5:
        return float("nan"), 0.0, float("nan")
    c = sps.correlate(seg.astype(np.float64), a.astype(np.float64), mode="valid")
    k = int(np.argmax(c))
    lag = float(parabolic(c, np.array([k]))[0]) - maxlag
    b = seg[k:k + n]
    norm = float(c[k] / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-12))
    res = 20 * np.log10(np.linalg.norm(a - b) / (np.linalg.norm(b) + 1e-12) + 1e-12)
    return lag, norm, float(res)


def g1_audio(sid: str, ogg: Path, chrome: dict, transcode: dict | None, src: Path | None) -> dict:
    import base64

    import soxr

    x, _ = decode(ogg)  # ffmpeg, 44.1 kHz
    ref44 = x.mean(0).astype(np.float64)
    res = {"pass": True, "problems": [], "chromium": {}, "source": {}}
    for rate, d in chrome.items():
        rate = int(rate)
        ref = ref44 if rate == SR else soxr.resample(ref44, SR, rate, quality="VHQ")
        lags = []
        for ex in d["excerpts"]:
            a = np.frombuffer(base64.b64decode(ex["data"]), np.float32)
            lag, corr, resid = xcorr_lag(a, ref, ex["start"], int(0.05 * rate))
            lags.append({"startS": round(ex["start"] / rate, 3), "lagMs": round(lag / rate * 1000, 4) if lag == lag else None,
                         "corr": round(corr, 6), "residDb": round(resid, 1) if resid == resid else None})
        len_ms = d["length"] / rate * 1000
        ref_ms = ref44.size / SR * 1000
        ok = all(lg["lagMs"] is None or abs(lg["lagMs"]) <= G1_TOL_MS for lg in lags) and abs(len_ms - ref_ms) <= G1_TOL_MS + 1000 / rate
        ok &= any(lg["lagMs"] is not None for lg in lags)
        # block RMS over the whole file: no dropouts / gaps (Chromium vs ffmpeg, 100 ms blocks)
        blk = rate // 10
        rr = np.array(d["rms100ms"])
        fr = np.sqrt(np.array([np.mean(ref[i:i + blk] ** 2) for i in range(0, ref.size, blk)]) + 1e-20)
        m = min(rr.size, fr.size)
        loud = fr[:m] > 1e-3
        rms_dev = float(np.max(np.abs(20 * np.log10((rr[:m][loud] + 1e-12) / fr[:m][loud])))) if loud.any() else 0.0
        ok &= rms_dev < 1.0
        res["chromium"][str(rate)] = {"excerpts": lags, "lengthMs": round(len_ms, 3), "ffmpegLengthMs": round(ref_ms, 3),
                                      "maxBlockRmsDevDb": round(rms_dev, 3), "pass": bool(ok)}
        if not ok:
            res["pass"] = False
            res["problems"].append(f"Chromium@{rate}: lag/length/RMS mismatch")
    # ---- audio.ogg vs source after the recorded trim
    if src is not None and transcode is not None and src.exists():
        xs, sr0 = decode(src, sr=None)
        s = xs.mean(0).astype(np.float64)
        s44 = s if sr0 == SR else soxr.resample(s, sr0, SR, quality="VHQ")
        st = int(round(transcode["trimStartS"] * SR))
        exp_end = transcode["trimEndS"]
        refsrc = s44[st:]
        lags = []
        n = int(4 * SR)
        for frac in (0.02, 0.25, 0.5, 0.75, 0.98):
            p = int(frac * (ref44.size - n))
            lag, corr, resid = xcorr_lag(ref44[p:p + n], refsrc, p, int(0.1 * SR))
            lags.append({"atS": round(p / SR, 2), "lagMs": round(lag / SR * 1000, 4) if lag == lag else None, "corr": round(corr, 4)})
        n10 = int(10 * SR)
        if ref44.size > n10:
            p = ref44.size - n10
            lag, corr, resid = xcorr_lag(ref44[p:], refsrc, p, int(0.1 * SR))
            lags.append({"atS": round(p / SR, 2), "lastSeconds": 10, "lagMs": round(lag / SR * 1000, 4) if lag == lag else None, "corr": round(corr, 4)})
        ogg_s = ref44.size / SR
        want_s = exp_end - transcode["trimStartS"]
        src_s = s44.size / SR
        ok = all(lg["lagMs"] is None or abs(lg["lagMs"]) <= G1_TOL_MS for lg in lags)
        missing = want_s - ogg_s
        res["source"] = {"file": src.name, "sourceRate": sr0, "sourceS": round(src_s, 3), "recordedTrim": [transcode["trimStartS"], round(exp_end, 3)],
                         "oggS": round(ogg_s, 3), "expectedOggS": round(want_s, 3), "missingTailS": round(missing, 3), "excerpts": lags}
        if not ok:
            res["pass"] = False
            res["problems"].append("audio.ogg is shifted against the source after the recorded trim")
        if abs(missing) * 1000 > G1_TOL_MS:
            res["pass"] = False
            res["problems"].append(f"audio.ogg length differs from the recorded trim by {missing * 1000:.1f} ms (source {sr0} Hz)"
                                   + (": the end of the song is cut" if missing > 0.05 else ""))
        res["source"]["pass"] = bool(ok and abs(missing) * 1000 <= G1_TOL_MS)
    else:
        res["source"] = {"skipped": "no source/transcode record"}
    return res


# ============================================================================ G3


def _segments(timing: dict) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    pts = {}
    for p in timing["bpms"]:
        pts[float(p["beat"])] = float(p["bpm"])
    B = np.array(sorted(pts))
    M = np.array([60000.0 / pts[b] for b in B])
    B[0] = min(B[0], 0.0)
    T = np.empty(B.size)
    T[0] = float(timing["offsetMs"]) + B[0] * M[0]
    for i in range(1, B.size):
        T[i] = T[i - 1] + (B[i] - B[i - 1]) * M[i - 1]
    return B, M, T


def grid_ms(c: dict, beats) -> np.ndarray:
    """Song time (ms) of arbitrary, fractional beats: the timing map evaluated exactly (same formula as py_beat_ms; G2
    checks it against the game's TimingMap on every 1/12 tick and on every note). No snapping anywhere."""
    r = py_beat_ms(c["timing"], beats)
    return float(r[0]) if np.ndim(beats) == 0 else r.reshape(np.shape(beats))


def ms_to_beat(c: dict, ms) -> np.ndarray:
    """Exact inverse of grid_ms (fractional beats)."""
    B, M, T = _segments(c["timing"])
    x = np.atleast_1d(np.asarray(ms, float))
    i = np.clip(np.searchsorted(T, x, side="right") - 1, 0, B.size - 1)
    r = B[i] + (x - T[i]) / M[i]
    return float(r[0]) if np.ndim(ms) == 0 else r.reshape(np.shape(ms))


def robust_line(x, y):
    w = np.ones_like(x)
    a = b = 0.0
    for _ in range(8):
        A = np.vstack([np.ones_like(x), x]).T * w[:, None]
        a, b = np.linalg.lstsq(A, y * w, rcond=None)[0]
        r = y - (a + b * x)
        s = 1.4826 * np.median(np.abs(r)) + 1e-6
        w = np.clip(1 - (r / (4.685 * s)) ** 2, 0, None) ** 2
    return a, b


def comb_fit(t_ms: np.ndarray, p0: float, span: float = 0.03) -> tuple[float, float, np.ndarray]:
    """Single fixed tempo through beat times WITHOUT using any beat numbering: the period P (around p0) and phase
    that maximise the phase coherence of the times modulo P. Returns (P ms, phase ms, wrapped residuals ms)."""
    def coh(P):
        z = np.exp(2j * np.pi * t_ms[None, :] / P[:, None]).mean(1)
        return np.abs(z), z
    P = p0 * np.linspace(1 - span, 1 + span, 1201)
    r, _ = coh(P)
    b = P[int(np.argmax(r))]
    P2 = b * np.linspace(1 - span / 300, 1 + span / 300, 401)
    r2, z2 = coh(P2)
    k = int(np.argmax(r2))
    Pb = float(P2[k])
    ph = float(np.angle(z2[k]) / (2 * np.pi) * Pb)
    res = (t_ms - ph + Pb / 2) % Pb - Pb / 2
    return Pb, ph, res


def tracker_clusters(F: dict) -> np.ndarray:
    """Beat times (ms) where >= 2 of the 3 trackers put a beat within 25 ms of each other. Independent of any chart grid."""
    allb = sorted((float(t) * 1000, k) for k, name in enumerate(("t1", "t2", "t3")) for t in F[name])
    out = []
    i = 0
    while i < len(allb):
        j = i
        while j + 1 < len(allb) and allb[j + 1][0] - allb[i][0] <= 25:
            j += 1
        grp = allb[i:j + 1]
        if len({k for _, k in grp}) >= 2:
            out.append(float(np.median([t for t, _ in grp])))
            i = j + 1
        else:
            i += 1
    return np.array(out)


def phase_step(C: np.ndarray, t0: float, per: float) -> dict | None:
    """Real-edit test at t0 (ms) on grid-independent tracker-consensus beats C: a fixed tempo fitted separately on the
    ~16 beats before and the ~16 beats after t0; step = difference of their beat phases at t0 (beats, in [-0.5, 0.5))."""
    bef = C[(C < t0) & (C >= t0 - 16.5 * per)]
    aft = C[(C >= t0) & (C < t0 + 16.5 * per)]
    if bef.size < 10 or aft.size < 10:
        return None
    Pb, phb, rb = comb_fit(bef, per, span=0.06)
    Pa, pha, ra = comb_fit(aft, per, span=0.06)
    xb = ((t0 - phb) / Pb) % 1.0
    xa = ((t0 - pha) / Pa) % 1.0
    step = (xa - xb + 0.5) % 1.0 - 0.5
    p90b, p90a = float(np.percentile(np.abs(rb), 90)), float(np.percentile(np.abs(ra), 90))
    return {"stepBeats": round(float(step), 3), "bpmBefore": round(60000 / Pb, 2), "bpmAfter": round(60000 / Pa, 2),
            "p90BeforeMs": round(p90b, 1), "p90AfterMs": round(p90a, 1),
            "edit": bool(abs(step) >= 0.125 and p90b <= 15 and p90a <= 15)}


def beat_sync(M: np.ndarray, fps: float, g: np.ndarray, per: np.ndarray) -> np.ndarray:
    """Mean of feature matrix M (dims x frames) over each beat [g_i, g_i + per_i) -> beats x dims."""
    out = np.zeros((g.size, M.shape[0]))
    for i in range(g.size):
        a = int(max(0, g[i] / 1000 * fps))
        b = int(max(a + 1, (g[i] + per[i]) / 1000 * fps))
        out[i] = M[:, a:b].mean(1) if b <= M.shape[1] else M[:, -1]
    return out


def edit_evidence(F: dict, E: dict, c: dict, x: dict, rise_on, rise_half, chg_on, chg_half, kb) -> tuple[dict, dict]:
    """M4: beat-parity evidence on each side of a map edit point x (the 16 beats before / after it, map as built) for the
    reviewer, and the data for its plot. Per side: tracker beats (T1/T2/T3), strong consensus onsets (top 50 %, as the attack
    test), kick (O2 low) and snare (O2 mid) onsets on the grid's beats vs its half-beats (trackers within beat/6, onsets within
    15 ms), and the kick/snare rise and chord change on the beat minus on the half-beat (> 0 favours the beats). If the map is
    right on both sides, both sides favour the beats; a wrong half-beat edit flips the after side to the half-beats."""
    B = float(x["beat"])
    et = E["t"] * 1000
    stq = et[E["s"] >= np.percentile(E["s"], 50)]
    lists = {"T1": F["t1"] * 1000, "T2": F["t2"] * 1000, "T3": F["t3"] * 1000, "strong": stq,
             "kick": F["o2low_t"] * 1000, "snare": F["o2mid_t"] * 1000}
    ev = {}
    for side, kbs in (("before", np.arange(B - 16, B)), ("after", np.arange(B + 1, B + 17))):
        kbs = kbs[kbs >= 0]
        if kbs.size < 4:
            continue
        g = grid_ms(c, kbs)
        h = grid_ms(c, kbs + 0.5)
        per = float(np.median(np.diff(grid_ms(c, np.r_[kbs, kbs[-1] + 1]))))
        a_, b_ = g[0] - per / 2, g[-1] + per / 2
        row = {}
        for name, L_ in lists.items():
            L_ = L_[(L_ >= a_) & (L_ < b_)]
            tol = per / 6 if name.startswith("T") else G4_TOL_MS
            if L_.size:
                row[name] = [int((np.abs(nearest(g, L_)[0]) <= tol).sum()), int((np.abs(nearest(h, L_)[0]) <= tol).sum()), int(L_.size)]
        sel = np.isin(kb, kbs)
        if sel.any():
            row["riseOnMinusHalf"] = round(float(rise_on[sel].mean() - rise_half[sel].mean()), 2)
            row["chromaOnMinusHalf"] = round(float(chg_on[sel].mean() - chg_half[sel].mean()), 3)
        ev[side] = row
    k0, k1 = B - 16, B + 17
    gb = np.arange(max(0.0, np.ceil(k0)), np.floor(k1) + 1)
    gm = grid_ms(c, gb)
    step = (x.get("attackTest") or {}).get("stepMs") or 0.0
    t0_, t1_ = float(gm[0]) - 300, float(gm[-1]) + 300
    plot = {"t0Ms": round(t0_, 1), "t1Ms": round(t1_, 1), "pointMs": x["ms"], "stepMs": step,
            "grid": [[float(b), round(float(m), 1)] for b, m in zip(gb, gm)],
            "noStep": [[float(b), round(float(m - step), 1)] for b, m in zip(gb, gm) if b > B]}
    for name, L_ in lists.items():
        plot[name] = [round(float(v), 1) for v in L_[(L_ >= t0_) & (L_ < t1_)]]
    return ev, plot


def g3_grid(F: dict, E: dict, c: dict, notes_first_ms: float, notes_last_ms: float, X: dict | None = None,
            others: list[dict] | None = None, g3_reviews: list[dict] | None = None, edit_reviews: list[dict] | None = None,
            rubato: bool | None = None) -> dict:
    """Beat grid vs tracker consensus and onsets. Only the charted span (first..last note +- 2 beats) counts.
    `rubato`: the builder's own flag for the song (work/<id>/analysis.json fit.rubato); None (no builder file, e.g. the official
    songs) = decide the G3-f map mode from the point spacing.
    Round-2 rules: G3-a runs / isolated beats, G3-b window signed medians, G3-c coverage, G3-d phase (decided by the
    trackers that do not share the builder's model, T2/T3, plus kick/snare energy; T1 corroborates only), G3-e bars
    (D2 harmony/bass + D3 timbre; the madmom downbeat D1 corroborates only), G3-f tempo map (glitch points need a
    measured real edit; no unneeded points; one BPM when one fits)."""
    dur = float(F["duration"]) * 1000
    lastb = int(np.floor(ms_to_beat(c, min(dur, notes_last_ms + 2000))))
    firstb = max(0, int(np.ceil(ms_to_beat(c, max(0.0, notes_first_ms - 2000)))))
    kb = np.arange(firstb, lastb + 1)
    g = grid_ms(c, kb)
    per = np.diff(grid_ms(c, np.r_[kb, kb[-1] + 1]))  # ms per beat at each grid beat
    trk = {}
    for name in ("t1", "t2", "t3"):
        bt = np.sort(F[name]) * 1000
        if bt.size < 8:
            continue
        bb = ms_to_beat(c, bt)
        lev = float(np.median(np.diff(bb)))
        d, _ = nearest(bt, g)
        on = np.abs(d) <= np.minimum(per / 6, 70)
        off = np.abs(np.abs(d) - per / 2) <= np.minimum(per / 6, 70)
        trk[name] = {"level": lev, "d": d, "on": on, "off": off}
    names = list(trk)
    cons = np.full(kb.size, np.nan)
    n_on = np.zeros(kb.size, int)
    for i in range(kb.size):
        ds = [trk[n]["d"][i] for n in names if trk[n]["on"][i]]
        n_on[i] = len(ds)
        if len(ds) >= 2:
            ds = np.sort(ds)
            best = None
            for a in range(len(ds)):
                for b in range(a + 1, len(ds)):
                    if ds[b] - ds[a] <= 25 and (best is None or ds[b] - ds[a] < best[1] - best[0]):
                        best = (ds[a], ds[b])
            if best is not None:
                grp = [x for x in ds if best[0] - 1e-9 <= x <= best[0] + 25]
                cons[i] = float(np.median(grp))
    agreed = ~np.isnan(cons)
    # phase votes. Independent trackers = T2 (librosa DP) and T3 (PLP) when they run at the chart's beat level.
    indep = [n for n in ("t2", "t3") if n in trk and 0.75 <= trk[n]["level"] <= 1.5]
    off_ind = np.zeros(kb.size, bool)
    if indep:
        off_ind = np.all([trk[n]["off"] for n in indep], axis=0) & ~np.any([trk[n]["on"] for n in indep], axis=0)
    t1_off = trk["t1"]["off"] & ~trk["t1"]["on"] if "t1" in trk and 0.75 <= trk["t1"]["level"] <= 1.5 else np.zeros(kb.size, bool)
    # onset-refined beat: exactly one strong ensemble onset (rank >= 0.25) within 30 ms of the tracker consensus position
    et = E["t"] * 1000
    ets = et[E["s"] >= 0.25]
    refined = np.full(kb.size, np.nan)
    ambiguous = np.zeros(kb.size, bool)
    for i in np.flatnonzero(agreed):
        pos = g[i] + cons[i]
        a_, b_ = np.searchsorted(ets, pos - 30), np.searchsorted(ets, pos + 30)
        if b_ - a_ == 1:
            refined[i] = ets[a_]
        elif b_ - a_ > 1:
            ambiguous[i] = True
    err = g - refined  # + = grid late
    has = ~np.isnan(err)
    Llow = F["o2low_L"].astype(float)
    Lmid = F["o2mid_L"].astype(float)

    def lev_at(ms):
        k = np.clip(np.round(np.asarray(ms) / 1000 * FPS1).astype(int), 0, Llow.size - 1)
        k2 = np.clip(k + int(0.03 * FPS1), 0, Llow.size - 1)
        return np.maximum(Llow[k2] - Llow[k], 0) + np.maximum(Lmid[k2] - Lmid[k], 0)

    rise_on = lev_at(g - 5)
    rise_half = lev_at(g + per / 2 - 5)
    chroma_ = F["chroma"]
    cfps = float(F["c_fps"])

    def chroma_change(pos, half):
        out = np.zeros(pos.size)
        for i, (p_, h_) in enumerate(zip(pos, half)):
            a, b, e = int((p_ - h_) / 1000 * cfps), int(p_ / 1000 * cfps), int((p_ + h_) / 1000 * cfps)
            if a < 0 or e >= chroma_.shape[1] or b <= a or e <= b:
                continue
            u, v = chroma_[:, b:e].mean(1) + 1e-6, chroma_[:, a:b].mean(1) + 1e-6
            out[i] = 1 - u @ v / np.linalg.norm(u) / np.linalg.norm(v)
        return out
    chg_on = chroma_change(g, per / 2)
    chg_half = chroma_change(g + per / 2, per / 2)
    C = tracker_clusters(F)
    pts_ms = grid_ms(c, [p_["beat"] for p_ in c["timing"]["bpms"][1:]]) if len(c["timing"]["bpms"]) > 1 else np.zeros(0)
    per_med = float(np.median(per))

    def map_changes_near(a_ms, b_ms):
        """A local phase error needs the grid to move against the music: a tempo point within 16 beats of the window, or a
        measured real edit (phase step >= 1/8 beat in the trackers' consensus beats) at one of its edges."""
        if pts_ms.size and np.any((pts_ms >= a_ms - 16 * per_med) & (pts_ms <= b_ms + 16 * per_med)):
            return True
        for edge in (a_ms, b_ms):
            st_ = phase_step(C, edge, per_med)
            if st_ and st_["edit"]:
                return True
        return False
    # ---- 10 s windows
    wins = []
    t0s = np.arange(np.floor(g[0] / 1000 / G3_WIN_S) * G3_WIN_S, g[-1] / 1000 + 1e-9, G3_WIN_S)
    for t0 in t0s:
        m = (g >= t0 * 1000) & (g < (t0 + G3_WIN_S) * 1000)
        mm = m & has
        nb = int(m.sum())
        cm_ = (C >= max(t0 * 1000, g[0] - per[0] / 2)) & (C < min((t0 + G3_WIN_S) * 1000, g[-1] + per[-1] / 2))
        cw = C[cm_]
        off_ms, off_b, on_grid, R1 = None, None, 0, 0.0
        if cw.size:
            d_, _ = nearest(g, cw)  # grid - tracker-consensus beat (+ = grid late)
            pb_ = np.interp(cw, g, per)
            zc = np.mean(np.exp(2j * np.pi * (d_ / pb_)))  # circular mean of the grid's phase vs the trackers' beats (+ = grid late)
            R1 = float(np.abs(zc))
            off_b = round(float(np.angle(zc) / (2 * np.pi)), 3)
            off_ms = round(float(off_b * np.median(pb_)), 1)
            on_grid = int((np.abs(d_) <= np.minimum(pb_ / 6, 70)).sum())
        e_w = err[mm]
        if e_w.size >= 4:
            rs = np.random.default_rng(int(t0 * 10) + 7)
            bs = np.median(rs.choice(e_w, size=(400, e_w.size), replace=True), axis=1)
            se_w = float(np.std(bs))
        else:
            se_w = None
        det_w, det_b = {}, {}
        for mname in ("o1", "o2", "o3"):
            dr = -nearest(F[f"{mname}_t"] * 1000, refined[mm])[0] if mm.any() else np.zeros(0)  # refined beat - detector onset
            dd = (g[mm] - refined[mm]) + dr if mm.any() else dr                                # = grid - detector onset
            ok_ = np.abs(dr) <= 10  # the detector sees the same attack as the consensus (whatever the grid's error)
            det_w[mname] = round(float(np.median(dd[ok_])), 2) if ok_.sum() >= 4 else None
            det_b[mname] = [round(float(x), 2) if o else None for x, o in zip(dd, ok_)]
        beats_w = [[round(float(gm), 1), round(float(em), 2)] + [det_b[mn][q] for mn in ("o1", "o2", "o3")]
                   for q, (gm, em) in enumerate(zip(g[mm], err[mm]))]
        w = {"t0": float(t0), "beats": nb, "agreed": int((m & agreed).sum()), "refined": int(mm.sum()), "trackerClusters": int(cw.size),
             "seMs": round(se_w, 2) if se_w is not None else None, "detMedMs": det_w, "_beats": beats_w,
             "medAbsErr": round(float(np.median(np.abs(err[mm]))), 2) if mm.sum() >= 4 else None,
             "medErr": round(float(np.median(err[mm])), 2) if mm.sum() >= 4 else None,
             "trackerMed": round(float(np.median(-cons[m & agreed])), 2) if (m & agreed).sum() >= 4 else None,
             "gridVsTrackersMs": off_ms, "gridVsTrackersBeats": off_b, "consPhaseR": round(R1, 2), "trackerOnGrid": on_grid,
             "offBeatIndep": int((m & off_ind).sum()), "offBeatT1": int((m & t1_off).sum()),
             "riseOnVsHalf": round(float(rise_on[m].mean() - rise_half[m].mean()), 2) if m.any() else None,
             "chromaOnVsHalf": round(float(chg_on[m].mean() - chg_half[m].mean()), 3) if m.any() else None}
        # G3-c: candidate = the trackers agree with each other here (consensus beats >= 50 % of the grid beats), on ONE beat
        # phase (circular concentration R >= 0.5) >= 0.1 beat away from the grid's, and fewer than half of their beats fall on
        # a grid beat (counting on the trackers' side keeps half-tempo windows out). The onsets then decide:
        #  - arbitrary offset: the strong onsets sit on the grid's 1/4 and 1/3 ticks (+-15 ms) no more often than chance + 10 pt
        #    (>= 20 strong onsets) -> FAIL;
        #  - half-beat offset (|phase| >= 0.4) with the half-beats carrying more kick/snare rise AND more chord change -> FAIL;
        #  - otherwise SUSPECT (e.g. trackers following a syncopated intro while the onsets stay on the grid's ticks).
        sm = (et >= t0 * 1000) & (et < (t0 + G3_WIN_S) * 1000) & (E["s"] >= 0.5)
        ot, r0 = None, None
        if sm.sum() >= 20:
            bq = ms_to_beat(c, et[sm])
            res_ = np.minimum(np.abs(grid_ms(c, bq) - grid_ms(c, np.round(bq * 4) / 4)), np.abs(grid_ms(c, bq) - grid_ms(c, np.round(bq * 3) / 3)))
            ot = float(np.mean(res_ <= G4_TOL_MS))
            pm = float(np.median(per[m])) if m.any() else float(np.median(per))
            r0 = float(sum(min(gp * pm, 2 * G4_TOL_MS) for gp in (1 / 4, 1 / 12, 1 / 6, 1 / 6, 1 / 12, 1 / 4)) / pm)
        # C6 pulse test: share of the strong onsets within 15 ms of a grid beat, and of a half-beat, vs chance (30 ms / beat)
        ob, oh, bch = None, None, None
        if sm.sum() >= 20:
            ob = float(np.mean(np.abs(grid_ms(c, bq) - grid_ms(c, np.round(bq))) <= G4_TOL_MS))
            oh = float(np.mean(np.abs(grid_ms(c, bq) - grid_ms(c, np.round(bq - 0.5) + 0.5)) <= G4_TOL_MS))
            bch = float(min(1.0, 2 * G4_TOL_MS / pm))
        w["onTickShare"] = round(ot, 3) if ot is not None else None
        w["onTickChance"] = round(r0, 3) if r0 is not None else None
        w["onBeatShare"] = round(ob, 3) if ob is not None else None
        w["onHalfShare"] = round(oh, 3) if oh is not None else None
        w["beatChance"] = round(bch, 3) if bch is not None else None
        n8 = 0
        for cc in [c] + list(others or []):  # beat- or 8th-class notes in ANY listed chart
            nb_ = np.array([n[3] for n in cc.get("notes", []) if t0 * 1000 <= n[4] < (t0 + G3_WIN_S) * 1000], float)
            if nb_.size:
                n8 += int(np.sum(np.abs(grid_ms(cc, nb_) - grid_ms(cc, np.round(nb_ * 2) / 2)) <= G4_TOL_MS))
        w["eighthNotes"] = n8
        cand = bool(nb >= 6 and cw.size >= 0.5 * nb and on_grid < 0.5 * cw.size and R1 >= 0.5 and abs(off_b or 0) >= 0.1)
        arbitrary = bool(ot is not None and ot <= r0 + 0.10)
        half = bool(abs(off_b or 0) >= 0.4 and (w["riseOnVsHalf"] or 0) < 0 and (w["chromaOnVsHalf"] or 0) < 0
                    and map_changes_near(t0 * 1000, (t0 + G3_WIN_S) * 1000))
        # C6: no pulse = the trackers disagree (weak phase concentration), the strong onsets sit on the grid's ticks at chance level
        # for the on-beat AND the half-beat phase, and the chart has no beat/8th-class notes there -> information only.
        disagree = bool(cw.size < 0.5 * max(1, nb) or R1 < 0.5)
        no_pulse = bool(disagree and ot is not None and ot <= r0 + 0.10 and ob <= bch + 0.10 and oh <= bch + 0.10 and w["eighthNotes"] == 0)
        w["noPulse"] = no_pulse
        w["coverFail"] = bool(cand and (arbitrary or half) and not no_pulse)
        w["coverSuspect"] = bool(cand and not w["coverFail"])
        wins.append(w)
    # ---- G3-a beats beyond 10 ms: runs of >= 3 consecutive judged beats with the same sign fail; isolated ones <= 2 %
    hi_ = np.flatnonzero(has)
    over = np.abs(err[hi_]) > G3_BEAT_TOL_MS
    sgn = np.sign(err[hi_])
    conf = np.zeros(hi_.size, bool)
    runs_ = []  # (first, last) positions in hi_ of each run
    q = 0
    while q < hi_.size:
        r = q
        while r + 1 < hi_.size and over[r + 1] and over[q] and sgn[r + 1] == sgn[q] and kb[hi_[r + 1]] - kb[hi_[r]] <= 4:
            r += 1
        if over[q] and r - q + 1 >= 3:
            conf[q:r + 1] = True
            runs_.append((q, r))
        q = r + 1
    bad_beats = [{"beat": int(kb[i]), "ms": round(float(g[i]), 2), "errMs": round(float(err[i]), 2), "inRun": bool(cf)}
                 for i, ov, cf in zip(hi_, over, conf) if ov]
    n_run = int(conf.sum())
    n_iso = len(bad_beats) - n_run
    iso_frac = n_iso / max(1, int(has.sum()))
    g3a = bool(n_run == 0)  # C4: runs fail; isolated beats (human jitter on live recordings) are information
    # ---- G3-b systematic offset per 10 s window (>= 6 judged beats)
    # C5 + orchestrator decision (round 3). Windows with >= 8 judged beats and |median| > 3 ms:
    #  - AUTO FAIL: |median| > 6 ms, >= 2 of the 3 public detectors beyond 3 ms on the window's side, and not two-peaked;
    #  - MANUAL CHECK (to the reviewer with a plot, not an automatic fail): a C5 failure with |median| in 3-6 ms (slow-attack band;
    #    the official false-failure floor is 1/9 songs there), or with the detectors disagreeing on the side, or a two-peaked window
    #    (>= 40 % of its judged beats within 5 ms of the grid AND >= 30 % beyond 6 ms on the median's side);
    #  - otherwise (|median| 3-6 ms, not significant or < 2 detectors on its side): not significant, listed for information.
    #  A manual window that the reviewer judges bad is entered in the approvals file as {"song", "t0", "verdict": "fail"} -> fails b.
    wq = [i for i, w in enumerate(wins) if w["refined"] >= G3_WIN_MIN_JUDGED and w["medErr"] is not None]
    win_fail, win_manual, win_inspect = [], [], []
    for i in wq:
        w = wins[i]
        if abs(w["medErr"]) <= G3_WIN_MED_MS:
            continue
        sg = np.sign(w["medErr"])
        dside = sum(1 for v in w["detMedMs"].values() if v is not None and abs(v) > G3_WIN_MED_MS and np.sign(v) == sg)
        w["detSameSide"] = dside
        signif = w["seMs"] is not None and abs(w["medErr"]) > G3_WIN_SE_K * w["seMs"]
        e_ = np.array([b_[1] for b_ in w["_beats"]], float)
        near0 = float(np.mean(np.abs(e_) <= 5.0)) if e_.size else 0.0
        far = float(np.mean(sg * e_ > G3_WIN_BIG_MS)) if e_.size else 0.0
        two_peaked = bool(near0 >= 0.40 and far >= 0.30)  # a cluster on the grid AND a cluster beyond 6 ms on the median's side
        w["nearGridShare"] = round(near0, 3)
        w["twoPeaked"] = two_peaked
        c5_fail = abs(w["medErr"]) > G3_WIN_BIG_MS or (signif and dside >= 2)
        if abs(w["medErr"]) > G3_WIN_BIG_MS and dside >= 2 and not two_peaked:
            w["c5"] = "fail"
            win_fail.append(w)
        elif c5_fail:
            w["c5"] = "manual: " + ("3-6 ms band" if abs(w["medErr"]) <= G3_WIN_BIG_MS else
                                    ("two-peaked" if two_peaked else "detectors disagree on the side"))
            win_manual.append(w)
        else:
            w["c5"] = "not significant"
            win_inspect.append(w)
    rv_ = {float(x["t0"]): x for x in (g3_reviews or [])}

    def review_of(w):  # the reviewer's entry for a window, if it still holds (median within G3_WIN_REVIEW_TOL_MS of the judged one)
        x = rv_.get(float(w["t0"]))
        if x is None:
            return None, False
        if x.get("medErr") is None:  # older entries without the median: matched on t0 alone
            return x, False
        if w.get("medErr") is None or abs(float(x["medErr"]) - float(w["medErr"])) > G3_WIN_REVIEW_TOL_MS:
            return None, True
        return x, False
    for w in win_manual:
        x, stale = review_of(w)
        w["reviewVerdict"] = x.get("verdict") if x else None
        w["reviewStale"] = stale
    win_pending = [w for w in win_manual if w["reviewVerdict"] is None]
    g3b = not win_fail and not any(w["reviewVerdict"] == "fail" for w in win_manual)
    # G3-a exemption (round-4 review): a run that lies inside a window the reviewer approved as a flam / beat-parity pattern
    pat_wins = []
    for w in wins:
        x, _ = review_of(w)
        if x and x.get("verdict") == "ok" and (str(x.get("pattern", "")).lower() in ("flam", "parity")
                                               or re.search(G3_PATTERN_RE, str(x.get("reason", "")), re.I)):
            pat_wins.append(w["t0"])
    runs_info = []
    for q, r in runs_:
        t_a, t_b = float(g[hi_[q]]), float(g[hi_[r]])
        inside = next((t0 for t0 in pat_wins if t0 * 1000 <= t_a and t_b < (t0 + G3_WIN_S) * 1000), None)
        runs_info.append({"fromBeat": int(kb[hi_[q]]), "toBeat": int(kb[hi_[r]]), "fromMs": round(t_a, 1), "toMs": round(t_b, 1),
                          "beats": int(r - q + 1), "medErrMs": round(float(np.median(err[hi_[q:r + 1]])), 2), "exemptPatternWindow": inside})
        if inside is not None:
            conf[q:r + 1] = False
    for b_ in bad_beats:
        b_["exemptPattern"] = bool(b_["inRun"] and any(ri["exemptPatternWindow"] is not None and ri["fromBeat"] <= b_["beat"] <= ri["toBeat"]
                                                      for ri in runs_info))
    n_run_exempt = n_run - int(conf.sum())
    n_run = int(conf.sum())
    g3a = bool(n_run == 0)
    # ---- G3-c coverage
    cover_fail = [w for w in wins if w["coverFail"]]
    low_judged = [{k: w[k] for k in ("t0", "beats", "agreed", "refined", "trackerClusters", "trackerOnGrid", "gridVsTrackersMs", "gridVsTrackersBeats", "consPhaseR", "onTickShare", "onTickChance", "onBeatShare", "onHalfShare", "beatChance", "eighthNotes", "noPulse", "coverFail", "coverSuspect")}
                  for w in wins if w["beats"] >= 6 and w["refined"] < 0.5 * w["beats"]]
    g3c = not cover_fail
    # ---- G3-d phase: >= 50 % of a window's beats have the independent trackers on the half-beat (none on the beat), the
    #      half-beats carry more kick/snare rise AND more harmonic (chroma) change. T1 (same model family as the builder) only
    #      corroborates. (Kick/snare energy alone is not enough: official grids have sections with off-beat kicks.) On a straight
    #      stretch of the map the grid cannot flip phase locally, so a window only fails where the map changes nearby or the
    #      music has a measured edit; elsewhere it is a suspect.
    # C7: a phase FAIL needs BOTH independent trackers (T2 and T3 at a usable tempo level) on the half-beats, plus kick/snare
    # energy OR chord-change evidence, where the map changes nearby; with one tracker it is a suspect.
    both = len(indep) >= 2
    phase_wins = [w for w in wins if w["beats"] >= 8 and both and w["offBeatIndep"] >= 0.5 * w["beats"]
                  and ((w["riseOnVsHalf"] or 0) < 0 or (w["chromaOnVsHalf"] or 0) < 0)
                  and map_changes_near(w["t0"] * 1000, (w["t0"] + G3_WIN_S) * 1000)]
    phase_suspect = [w for w in wins if w["beats"] >= 8 and w not in phase_wins and
                     (w["offBeatIndep"] >= 0.5 * w["beats"] or w["offBeatT1"] >= 0.5 * w["beats"])]
    g3d = not phase_wins
    # ---- G3-e bars. D1 madmom downbeats (corroboration), D2 harmony + bass change + low rise, D3 timbre (MFCC, without
    #      loudness) change between the bar before and the bar after each beat + beat-to-beat timbre change. Decided by D2 and
    #      D3 together.
    d1t = F["d1_t"] * 1000
    d1p = F["d1_pos"]
    downs = d1t[d1p == 1]
    dn, _ = nearest(downs, g) if downs.size else (np.full(g.size, np.inf), None)
    is_d1 = np.abs(dn) <= np.minimum(per / 4, 60)
    bars_d1 = np.bincount(np.clip(d1p.astype(int), 0, 4), minlength=5)
    bpb = 3 if (d1p.size and d1p.max() == 3) or (bars_d1[4] < 0.2 * max(1, bars_d1[3])) else 4
    z = lambda a: (a - a.mean()) / (a.std() + 1e-9)
    chB = beat_sync(F["chroma"], float(F["c_fps"]), g, per)
    baB = beat_sync(F["bass"], float(F["c_fps"]), g, per)

    def cosd(A_, i):
        u, v = A_[i] + 1e-6, A_[i - 1] + 1e-6
        return 1 - u @ v / np.linalg.norm(u) / np.linalg.norm(v)

    chg = np.array([0.0] + [cosd(chB, i) + cosd(baB, i) for i in range(1, kb.size)])
    s2 = z(chg) + 0.5 * z(lev_at(g - 5))
    s3 = None
    if X is not None and "mfcc" in X:
        mfB = beat_sync(X["mfcc"], float(X["x_fps"]), g, per)
        tim = mfB[:, 1:]
        nov = np.zeros(kb.size)
        for i in range(bpb, kb.size - bpb):
            nov[i] = np.linalg.norm(tim[i:i + bpb].mean(0) - tim[i - bpb:i].mean(0))
        # beat-to-beat timbre change (loudness c0 left out: the backbeat snare would pull it to beats 2 and 4)
        d1_ = np.r_[0.0, np.linalg.norm(np.diff(tim, axis=0), axis=1)]
        s3 = z(nov) + 0.5 * z(d1_)
    blocks = []
    for b0 in range(0, kb.size - 4 * bpb + 1, 4 * bpb):
        sl = slice(b0, b0 + 4 * bpb)
        ph = (kb[sl] % bpb)
        v2 = np.array([s2[sl][ph == p].mean() for p in range(bpb)])
        p2 = int(np.argmax(v2))
        m2 = float(np.sort(v2)[-1] - np.sort(v2)[-2])
        blk = {"beat": int(kb[b0]), "ms": round(float(g[b0]), 1), "d2Phase": p2, "d2Margin": round(m2, 2)}
        if s3 is not None:
            v3 = np.array([s3[sl][ph == p].mean() for p in range(bpb)])
            blk["d3Phase"] = int(np.argmax(v3))
            blk["d3Margin"] = round(float(np.sort(v3)[-1] - np.sort(v3)[-2]), 2)
        d1c = np.array([is_d1[sl][ph == p].sum() for p in range(bpb)])
        blk["d1Phase"] = int(np.argmax(d1c)) if d1c.max() >= 2 else -1
        blocks.append(blk)
    # a block disagrees when D2 and D3 both prefer the same other phase by >= G3_BAR_MARGIN; a bar-phase error persists, so only
    # runs of >= 2 consecutive disagreeing blocks with the same phase fail (single blocks occur on the exact official grids)
    bar_fail = []
    if s3 is not None:
        dis = [b["d2Phase"] != 0 and b["d2Phase"] == b["d3Phase"] and b["d2Margin"] >= G3_BAR_MARGIN and b["d3Margin"] >= G3_BAR_MARGIN for b in blocks]
        for i, b in enumerate(blocks):
            if dis[i] and ((i > 0 and dis[i - 1] and blocks[i - 1]["d2Phase"] == b["d2Phase"]) or
                           (i + 1 < len(blocks) and dis[i + 1] and blocks[i + 1]["d2Phase"] == b["d2Phase"])):
                bar_fail.append(b)
    bar_suspect = [b for b in blocks if b not in bar_fail and (b["d1Phase"] not in (0, -1) or (b["d2Phase"] != 0 and b["d2Margin"] >= 0.6)
                                                                 or (b.get("d3Phase", 0) != 0 and b.get("d3Margin", 0) >= 0.6))]
    # global bar phase per estimator (most frequent block phase), for the hand check of meter changes
    def mode_phase(key):
        v = [b[key] for b in blocks if b.get(key, -1) >= 0]
        return int(np.bincount(v).argmax()) if v else None
    g3e = bool(s3 is not None and not bar_fail)
    # ---- G3-f tempo map
    pts = sorted(c["timing"]["bpms"], key=lambda p: p["beat"])
    kr, tr = kb[has].astype(float), refined[has]
    one = {}
    unneeded = []
    if kr.size >= 16:
        P, ph, r = comb_fit(tr, float(np.median(per)))
        wmed = []
        for t0 in t0s:
            m = (tr >= t0 * 1000) & (tr < (t0 + G3_WIN_S) * 1000)
            if m.sum() >= 4:
                wmed.append(float(np.median(np.abs(r[m]))))
        one = {"bpm": round(60000.0 / P, 4), "p95AbsMs": round(float(np.percentile(np.abs(r), 95)), 2),
               "medAbsMs": round(float(np.median(np.abs(r))), 2), "maxWinMedAbsMs": round(max(wmed), 2) if wmed else None,
               "gridP95AbsMs": round(float(np.percentile(np.abs(err[has]), 95)), 2), "gridMedAbsMs": round(float(np.median(np.abs(err[has]))), 2)}
        for i in range(1, len(pts)):
            b0 = pts[i]["beat"]
            m = (kr >= b0 - 16) & (kr <= b0 + 16)
            if m.sum() < 12 or (kr[m] < b0).sum() < 5 or (kr[m] >= b0).sum() < 5:
                continue
            P_, _, r_ = comb_fit(tr[m], float(np.median(per)))
            loc_grid = np.abs(err[has][m])
            if np.percentile(np.abs(r_), 90) <= max(10.0, np.percentile(loc_grid, 90)) and np.median(np.abs(r_)) <= max(3.0, np.median(loc_grid)):
                unneeded.append({"beat": b0, "bpm": pts[i]["bpm"], "fixedBpm": round(60000.0 / P_, 3),
                                 "fixedP90Ms": round(float(np.percentile(np.abs(r_), 90)), 2), "mapP90Ms": round(float(np.percentile(loc_grid, 90)), 2)})
    # dense (rubato) maps, median point spacing <= 2 beats: the test is per point instead -- merge the two segments around a
    # point into one straight segment between its neighbours (later beats keep their times); the point is unneeded when that
    # does not raise the p90 |err| of the judged beats in the span by >= 0.5 ms
    # Round-4 review: the mode comes from the builder's own rubato flag when there is one (a thinned rubato map is no longer
    # dense by spacing; a non-rubato map can have a few close points); the spacing rule only when the builder has no flag.
    pb_ = np.array([p_["beat"] for p_ in pts], float)
    dense_by_spacing = bool(len(pts) >= 8 and np.median(np.diff(pb_)) <= 2.0)
    dense_map = bool(rubato) if rubato is not None else dense_by_spacing
    dense_source = "builder rubato flag" if rubato is not None else "point spacing"
    if dense_map:
        unneeded = []
        gh, kh, rh = g[has], kb[has].astype(float), refined[has]
        for i in range(1, len(pts) - 1):
            b0, b1 = pb_[i - 1], pb_[i + 1]
            m = (kh >= b0) & (kh <= b1)
            if m.sum() < 4:
                continue
            t0_, t1_ = float(grid_ms(c, b0)), float(grid_ms(c, b1))
            g_new = t0_ + (kh[m] - b0) / (b1 - b0) * (t1_ - t0_)
            p_old = float(np.percentile(np.abs(gh[m] - rh[m]), 90))
            p_new = float(np.percentile(np.abs(g_new - rh[m]), 90))
            if p_new - p_old < 0.5:
                unneeded.append({"beat": pts[i]["beat"], "bpm": pts[i]["bpm"], "mergedP90Ms": round(p_new, 2), "mapP90Ms": round(p_old, 2), "perPoint": True})
    # strong consensus onsets on the odd 16ths (charted span) vs the share random times would have: "the song runs on 16ths"
    st_all = et[E["s"] >= np.percentile(E["s"], 50)]
    st_all = st_all[(st_all >= notes_first_ms) & (st_all <= notes_last_ms)]
    six = None
    if st_all.size >= 50:
        q16 = ms_to_beat(c, st_all) * 4
        r16 = np.round(q16)
        b_ms = np.interp(st_all, g, per)
        on16 = np.abs(q16 - r16) * b_ms / 4 <= G4_TOL_MS
        odd_share = float(np.mean(on16 & (r16.astype(int) % 2 == 1)))
        chance = float(np.mean(np.minimum(1.0, 2 * 2 * G4_TOL_MS / b_ms)))
        six = {"oddSixteenthShare": round(odd_share, 3), "chanceShare": round(chance, 3),
               "runsOnSixteenths": bool(odd_share >= G3_16TH_OVER_CHANCE * chance), "strongOnsets": int(st_all.size)}
    glitches = []
    for i in range(1, len(pts)):
        span = (pts[i + 1]["beat"] if i + 1 < len(pts) else 1e9) - pts[i]["beat"]
        prev_bpm = pts[i - 1]["bpm"]
        nxt_bpm = pts[i + 1]["bpm"] if i + 1 < len(pts) else prev_bpm
        jump = 0.02
        if dense_map:  # smooth rubato maps change tempo every beat: only a one-beat spike (> 8 %, same side of both neighbours) counts
            jump = 0.08
            if np.sign(pts[i]["bpm"] - prev_bpm) != np.sign(pts[i]["bpm"] - nxt_bpm):
                continue
        if span <= 2 and abs(pts[i]["bpm"] / prev_bpm - 1) > jump and abs(pts[i]["bpm"] / nxt_bpm - 1) > jump:
            t_g = float(grid_ms(c, [pts[i]["beat"]])[0])
            st_ = phase_step(C, t_g, 60000.0 / prev_bpm)
            # attack test (independent of the trackers): strong consensus onsets within 15 ms of the 16 grid beats after the point,
            # with the map as built vs with the point's step removed (after-side grid moved back by the step). A real edit: >= 10/16
            # hit with the step and at most a third of that without it. (Half-beat steps in 8th-note grooves cannot be told apart
            # this way; those are judged by the G3-c/d windows around them and by hand.)
            at_ = None
            if i + 1 < len(pts):
                step_ms = 60000.0 / pts[i]["bpm"] - 60000.0 / pts[i + 1]["bpm"]
                per_a = 60000.0 / pts[i + 1]["bpm"]
                kb_a = np.arange(pts[i]["beat"] + 1, pts[i]["beat"] + 17)
                ga = grid_ms(c, kb_a)
                stq = et[E["s"] >= np.percentile(E["s"], 50)]
                h_map = int((np.abs(nearest(stq, ga)[0]) <= G4_TOL_MS).sum())
                h_no = int((np.abs(nearest(stq, ga - step_ms)[0]) <= G4_TOL_MS).sum())
                n_st = int(((stq >= ga[0] - per_a / 2) & (stq < ga[-1] + per_a / 2)).sum())
                at_ = {"stepMs": round(step_ms, 1), "stepBeats": round(step_ms / per_a, 3), "hitsWithStep": h_map, "hitsWithoutStep": h_no,
                       "strongOnsets": n_st, "testable": bool(n_st >= G3_EDIT_MIN_STRONG), "edit": bool(h_map >= 10 and h_no <= h_map / 3),
                       "againstStep": bool(h_no >= 10 and h_map <= h_no / 3)}  # the attacks show the map WITHOUT the step
            glitches.append({"beat": pts[i]["beat"], "ms": round(t_g, 1), "bpm": pts[i]["bpm"], "span": span, "edit": st_, "attackTest": at_})
    # M4 (round-3 review): a point that neither test shows as a real edit fails automatically, unless its step is a half-beat
    # (0.4-0.6 beat: in 8th-note grooves the attack test cannot tell the two phases apart) or its 16 after-beats hold too few
    # strong onsets for the attack test; those go to the reviewer with the parity evidence and a plot, like the G3-b manual
    # windows: approvals "g3edits": [{"song", "beat", "verdict": "ok"|"fail", "reason"}]; "fail" fails G3-f, pending does not.
    # A point whose attack test shows the map WITHOUT the step (>= 10/16 without, at most a third of that with) is decided by
    # the attacks: it fails automatically, half-beat or not.
    # Round-4 review: two more kinds the hit count cannot decide go the same route: a 16th-note step (0.25 +- 0.03 beat) in a song
    # whose strong onsets run on 16ths (both grids hit 16th-note attacks), and a step under 30 ms (both within the tolerance).
    shown = lambda x: bool((x["edit"] and x["edit"]["edit"]) or (x.get("attackTest") and x["attackTest"]["edit"]))
    ev = {round(float(x["beat"]), 3): x for x in (edit_reviews or [])}
    for x in glitches:
        at_ = x.get("attackTest")
        x["manual"] = None
        if not shown(x) and at_ is not None and not at_["againstStep"]:
            if G3_EDIT_HALF[0] <= abs(at_["stepBeats"]) <= G3_EDIT_HALF[1]:
                x["manual"] = "half-beat step"
            elif G3_EDIT_16TH[0] <= abs(at_["stepBeats"]) <= G3_EDIT_16TH[1] and six and six["runsOnSixteenths"]:
                x["manual"] = "16th-note step in 16th-note music"
            elif abs(at_["stepMs"]) < G3_EDIT_SMALL_MS:
                x["manual"] = "step under 30 ms"
            elif not at_["testable"]:
                x["manual"] = "too few attacks"
        x["reviewVerdict"] = None
        r_ = ev.get(round(float(x["beat"]), 3)) if x["manual"] else None
        if r_ is not None:  # a verdict holds only for the step it was given on (a rebuilt map needs a new check)
            same = r_.get("stepMs") is None or abs(float(r_["stepMs"]) - at_["stepMs"]) <= G3_EDIT_STEP_TOL_MS
            x["reviewVerdict"] = r_.get("verdict") if same else None
            x["reviewStale"] = not same
    glitch_bad = [x for x in glitches if not shown(x) and not x["manual"]]
    edit_manual = [x for x in glitches if x["manual"]]
    for x in edit_manual:
        x["evidence"], x["plot"] = edit_evidence(F, E, c, x, rise_on, rise_half, chg_on, chg_half, kb)
    single_fits = bool(one and one["p95AbsMs"] <= G3_BEAT_TOL_MS and (one["maxWinMedAbsMs"] or 0) <= G3_WIN_NOISE_MS)
    oversplit = bool(len(pts) > 1 and (single_fits or len(unneeded) > 0))
    g3f = bool(not glitch_bad and not any(x["reviewVerdict"] == "fail" for x in edit_manual) and not unneeded and not (len(pts) > 1 and single_fits))
    gspan = g[(g >= notes_first_ms - 1) & (g <= notes_last_ms + 1)]
    goff = {}
    for m in ("o1", "o2", "o3", "h"):
        if f"{m}_t" not in F:
            continue
        dd = -nearest(F[f"{m}_t"] * 1000, gspan)[0]  # grid - onset (+ = grid late)
        goff[m] = round(float(np.median(dd[np.abs(dd) <= 20])), 2) if np.any(np.abs(dd) <= 20) else None
    vals = [v for v in goff.values() if v is not None]
    late = sum(1 for v in vals if v > GLOBAL_OFFSET_MS)
    early = sum(1 for v in vals if v < -GLOBAL_OFFSET_MS)
    goff_call = {"called": bool(early >= 3 or late >= 3), "side": "grid early" if early >= 3 else ("grid late" if late >= 3 else None),
                 "agreeEarly": early, "agreeLate": late, "detectors": len(vals)}
    # C5/M6: each window's per-detector median minus that detector's song-wide offset (same sign: + = grid late locally)
    for w in win_fail + win_manual + win_inspect:
        w["localDetMedMs"] = {m: (round(v - goff[m], 2) if v is not None and goff.get(m) is not None else None) for m, v in w["detMedMs"].items()}
    p = {"_gridLateHeldoutMs": goff.get("h"),
         "beats": int(kb.size), "agreed": int(agreed.sum()), "refined": int(has.sum()), "ambiguous": int(ambiguous.sum()), "beatsPerBar": bpb,
         "trackerLevels": {n: round(trk[n]["level"], 3) for n in names}, "independentPhaseTrackers": indep,
         "medAbsErrMs": round(float(np.median(np.abs(err[has]))), 2) if has.any() else None,
         "medErrMs": round(float(np.median(err[has])), 2) if has.any() else None,
         # systematic offset of the grid seen by each detector separately (median of grid - onset over the grid beats with an
         # onset of that detector within 20 ms; + = grid late, as every signed time here). The spread between detectors = how
         # well the absolute attack time is known on this recording (detector definitions of "the attack" differ on real
         # instruments). (Before round 4 this was "gridOffsetByDetectorMs" = onset - grid, the opposite sign.)
         "gridLateByDetectorMs": {m: v for m, v in goff.items() if m != "h"},
         # held-out detector: its sign only (the value stays in the private file)
         "gridLateHeldoutSign": (None if goff.get("h") is None else int(np.sign(goff["h"]))),
         # a global grid offset is called only when >= 3 of the 4 detectors agree on the side beyond GLOBAL_OFFSET_MS
         "globalOffset": goff_call,
         "p95AbsErrMs": round(float(np.percentile(np.abs(err[has]), 95)), 2) if has.any() else None,
         # G3-a
         "beatsOver10ms": len(bad_beats), "beatsInRuns": n_run, "isolatedOver10ms": n_iso, "isolatedFrac": round(iso_frac, 4),
         # runs of >= 3 beats (each with the approved flam/parity window it lies in, if any; those do not fail G3-a)
         "runs": runs_info, "beatsInRunsExemptPattern": n_run_exempt, "patternWindows": pat_wins,
         # G3-b
         "windowsFail": [{k: w.get(k) for k in ("t0", "refined", "medErr", "medAbsErr", "seMs", "detMedMs", "localDetMedMs", "detSameSide", "nearGridShare", "twoPeaked", "c5")} for w in win_fail],
         # manual check: per judged beat [grid ms, grid - onset ms, grid - O1, grid - O2, grid - O3] (public detectors) for the plot
         "windowsManual": [dict({k: w.get(k) for k in ("t0", "refined", "medErr", "medAbsErr", "seMs", "detMedMs", "localDetMedMs", "detSameSide", "nearGridShare", "twoPeaked",
                                                    "c5", "reviewVerdict", "reviewStale")}, beats=w["_beats"]) for w in win_manual],
         "windowsManualPending": len(win_pending),
         "windowsToInspect": [{k: w.get(k) for k in ("t0", "refined", "medErr", "medAbsErr", "seMs", "detMedMs", "localDetMedMs", "detSameSide", "c5")} for w in win_inspect],
         # G3-c
         "coverFailWindows": [{k: w[k] for k in ("t0", "beats", "agreed", "refined", "trackerClusters", "trackerOnGrid", "gridVsTrackersMs", "gridVsTrackersBeats", "consPhaseR",
                                                 "onTickShare", "onTickChance", "onBeatShare", "onHalfShare", "beatChance", "eighthNotes")} for w in cover_fail],
         "coverSuspectWindows": [{k: w[k] for k in ("t0", "beats", "trackerClusters", "trackerOnGrid", "gridVsTrackersMs", "gridVsTrackersBeats", "consPhaseR",
                                                    "onTickShare", "onTickChance", "onBeatShare", "onHalfShare", "beatChance", "riseOnVsHalf", "chromaOnVsHalf", "noPulse")} for w in wins if w["coverSuspect"]],
         # C6: windows without a pulse (information only; their notes are still judged by G4)
         "noPulseWindows": [{k: w[k] for k in ("t0", "beats", "consPhaseR", "onTickShare", "onTickChance", "onBeatShare", "onHalfShare", "beatChance", "eighthNotes")} for w in wins if w.get("noPulse")],
         "lowJudgedWindows": low_judged,
         # G3-d
         "phaseErrorWindows": [{k: w[k] for k in ("t0", "beats", "offBeatIndep", "offBeatT1", "riseOnVsHalf", "chromaOnVsHalf")} for w in phase_wins],
         "phaseSuspectWindows": [{k: w[k] for k in ("t0", "beats", "offBeatIndep", "offBeatT1", "riseOnVsHalf", "chromaOnVsHalf")} for w in phase_suspect],
         # G3-e
         "barBlocks": len(blocks), "barFail": bar_fail, "barSuspect": bar_suspect, "barD3": s3 is not None,
         "barModePhase": {"d1": mode_phase("d1Phase"), "d2": mode_phase("d2Phase"), "d3": mode_phase("d3Phase")}, "blocks": blocks,
         # G3-f
         "tempoPoints": len(pts), "denseMap": dense_map, "denseMapSource": dense_source, "denseBySpacing": dense_by_spacing, "sixteenths": six, "glitchPoints": [{k: v for k, v in x.items() if k not in ("evidence", "plot")} for x in glitches],
         "glitchNoEdit": len(glitch_bad), "editsManual": [x for x in glitches if x["manual"]],
         "editsManualPending": sum(1 for x in glitches if x["manual"] and x["reviewVerdict"] is None), "unneededPoints": unneeded, "singleTempoFits": single_fits,
         "oneLine": one, "overSplit": oversplit,
         "rules": {"a": g3a, "b": g3b, "c": g3c, "d": g3d, "e": g3e, "f": g3f},
         "windows": wins, "badBeats": bad_beats[:400]}
    p["pass"] = bool(g3a and g3b and g3c and g3d and g3e and g3f)
    # round-1 columns kept as secondary information
    p["passRound1Strict"] = bool(not bad_beats and not [w for w in wins if w["medAbsErr"] is not None and w["medAbsErr"] > G3_WIN_MED_MS]
                                 and not phase_wins and not bar_fail and not oversplit)
    return p


# ============================================================================ G4 / G5


TYPE_IDX = {"tap": 0, "alt": 1, "small": 2, "big": 3, "hold": 4}


def band_of(F: dict, t_ms: np.ndarray) -> list[str]:
    """Which band rises most at the note (O2 log-energy rise over 25 ms): kick / snare-voice / hats; the
    harmonic level rise adds 'tonal' (vocal / melody)."""
    out = []
    k = np.clip(np.round(t_ms / 1000 * FPS1).astype(int), 0, F["o2low_L"].size - 1)
    rises = {}
    for b in ("low", "mid", "high"):
        L = F[f"o2{b}_L"].astype(float)
        k0 = np.clip(k - int(0.008 * FPS1), 0, L.size - 1)
        k1 = np.clip(k + int(0.025 * FPS1), 0, L.size - 1)
        rises[b] = L[k1] - L[k0]
    hf = float(F["h_fps"])
    hd = F["h_db"].astype(float)
    hk0 = np.clip(((t_ms - 10) / 1000 * hf).astype(int), 0, hd.size - 1)
    hk1 = np.clip(((t_ms + 40) / 1000 * hf).astype(int), 0, hd.size - 1)
    tonal = hd[hk1] - hd[hk0]
    names = {"low": "kick", "mid": "snare/voice", "high": "hats"}
    for i in range(t_ms.size):
        r = {b: rises[b][i] for b in rises}
        b = max(r, key=r.get)
        lab = names[b] if r[b] >= 3 else "none"
        if tonal[i] >= 3 and (lab in ("none", "snare/voice")):
            lab = "tonal"
        out.append(lab)
    return out


def note_classes(c: dict, work_song: Path | None, ref_c: dict | None) -> dict:
    """Per-note classes for stratifying G4 (information, never evidence):
    pos   - "tick" when the note's beat is an exact 1/1..1/12 tick, else "attack" (placed on the attack itself);
    candBand  - the builder's time band of the nearest attack candidate within 10 ms (all/high/mid/low; "none" if no candidate);
    candLabel - the candidate's strongest normalised feature (low/mid/high/harm), read from the builder's events.npz;
    candFull  - the candidate's full-band strength, normalised by the song's 90th percentile, split at 0.3 ("strong"/"weak");
    kept  - "kept" when the reference pack's chart of the same difficulty has a note within 10 ms, else "added"."""
    N = c["notes"]
    t = np.array([n[4] for n in N], float)
    beat = np.array([n[3] for n in N], float)
    on_tick = np.zeros(t.size, bool)
    for d in (1, 2, 3, 4, 6, 8, 12):
        on_tick |= np.abs(beat * d - np.round(beat * d)) <= 1e-4
    out = {"pos": np.where(on_tick, "tick", "attack")}
    ev = work_song / "events.npz" if work_song else None
    if ev is not None and ev.exists() and t.size:
        z = np.load(ev)
        ct = np.asarray(z["cand_t"], float) * 1000
        if ct.size:
            def nrm(v):
                nz = v[v > 0]
                return v / max(float(np.percentile(nz, 90)) if nz.size >= 10 else 1.0, 1e-9)
            feats = {k: nrm(np.asarray(z[f"cand_{k}"], float)) for k in ("low", "mid", "high", "harm", "all")}
            d_, j_ = nearest(ct, t)
            near = np.abs(d_) <= 10
            src = np.asarray(z["cand_src"], float).astype(int)
            names = {0: "all", 1: "high", 2: "mid", 3: "low"}
            out["candBand"] = np.array([names.get(int(src[j]), "?") if ok else "none" for j, ok in zip(j_, near)])
            lab = np.vstack([feats[k] for k in ("low", "mid", "high", "harm")]).argmax(0)
            labn = np.array(["low", "mid", "high", "harm"])[lab]
            out["candLabel"] = np.where(near, labn[j_], "none")
            out["candFull"] = np.where(near, np.where(feats["all"][j_] >= 0.3, "strong", "weak"), "none")
    if ref_c is not None and t.size:
        rt = np.array([n[4] for n in ref_c.get("notes", [])], float)
        if rt.size:
            out["kept"] = np.where(np.abs(nearest(rt, t)[0]) <= 10, "kept", "added")
    return out


def g4_notes(F: dict, E: dict, c: dict, diff: str, r0: dict | None = None, approved: set | None = None,
             classes: dict | None = None) -> dict:
    """Round-2 G4: (a) share of notes with no public detector (O1, O2, O3) within 30 ms <= G4A_MAX_PCT[diff], every such note
    listed; (b) per chart, share of notes with >= 2 of the 4 detectors each within 15 ms >= G4B_MIN[diff] (both thresholds =
    the official charts' median); (c) median |err| <= 5 ms and |median err| <= 3 ms, err = ensemble
    error when it matches within 15 ms, else the median of the detectors within 15 ms. Notes may sit on any fractional
    beat; the distance to the nearest 1/4 or 1/3 tick (offTick, tickResMs) is information, not a rule.
    Anything that uses the held-out detector is reported per chart only; per-note lists are public-only (`_private` keeps
    the per-note held-out verdicts for the analyzer)."""
    N = c["notes"]
    t = np.array([n[4] for n in N], float)
    beat = np.array([n[3] for n in N], float)
    lane = [n[1] for n in N]
    typ = [n[2] for n in N]
    et = E["t"] * 1000
    d, j = nearest(et, t)
    err = -d  # note - onset (+ = note late)
    ht = F["h_t"] * 1000 if "h_t" in F else None
    herr = -nearest(ht, t)[0] if ht is not None else None
    per_m = {m: -nearest(F[f"{m}_t"] * 1000, t)[0] for m in ("o1", "o2", "o3")}
    dets = dict(per_m)
    if herr is not None:
        dets["h"] = herr
    D_ = np.vstack(list(dets.values()))
    A_ = np.abs(D_)

    def tick_res(sub):
        bt = np.round(beat * sub) / sub
        return np.abs(grid_ms(c, beat) - grid_ms(c, bt))
    tick = np.minimum(tick_res(4), tick_res(3))
    fine = np.minimum(tick_res(8), tick_res(6))
    a = np.abs(err)
    ok_note = a <= G4_TOL_MS
    # G4-a / G4-b
    n15 = (A_ <= G4_TOL_MS).sum(0)
    two = n15 >= 2
    any30 = (A_ <= G4_MISS_MS).any(0)
    pub = np.abs(np.vstack([per_m[m] for m in ("o1", "o2", "o3")]))
    pub15 = (pub <= G4_TOL_MS).sum(0)
    pub30 = (pub <= G4_MISS_MS).any(0)
    # G4-c error
    e4 = err.copy()
    for i in np.flatnonzero(~ok_note):
        w_ = D_[:, i][A_[:, i] <= G4_TOL_MS]
        if w_.size:
            e4[i] = float(np.median(w_))
    det_lists = [F[f"{m}_t"] * 1000 for m in ("o1", "o2", "o3")] + ([ht] if ht is not None else [])

    def share_2of(shift):
        Ash = np.abs(np.vstack([nearest(L_, t + shift)[0] for L_ in det_lists]))
        return float(np.mean((Ash <= G4_TOL_MS).sum(0) >= 2))
    null2 = float(np.mean([share_2of(sh) for sh in (-40.0, 40.0)]))
    null = float(np.mean([np.mean(np.abs(nearest(et, t + sh)[0]) <= G4_TOL_MS) for sh in (-40.0, 40.0)]))
    es = E["s"]
    span = (et >= t.min() - 1) & (et <= t.max() + 1) if t.size else np.zeros(et.size, bool)
    matched_s = es[j[ok_note]] if ok_note.any() else np.zeros(0)
    best_any = A_.min(0)
    res = {"detectors": [m.upper() for m in dets], "notes": int(t.size),
           # round-2 criteria
           "rule2Pct": round(float(two.mean() * 100), 2), "rule2Min": G4B_MIN[diff], "rule2Fails": int((~two).sum()),
           "rule2NullPct": round(null2 * 100, 1), "g4aMissing": int((~any30).sum()),
           "g4aPublic": int((~pub30).sum()), "g4aPct": round(float((~pub30).mean() * 100), 3) if t.size else 0.0, "g4aMaxPct": G4A_MAX_PCT[diff],
           "medAbsMs": round(float(np.median(np.abs(e4))), 2), "medMs": round(float(np.median(e4)), 2),
           "offTick": int((tick > G4_TICK_MS).sum()), "fineTick": int(((tick > G4_TICK_MS) & (fine <= G4_TICK_MS)).sum()),
           "publicRule2Pct": round(float((pub15 >= 2).mean() * 100), 2), "publicNone30": int((~pub30).sum()),
           # round-1 columns (secondary)
           "within15": round(float(ok_note.mean() * 100), 2), "within10": round(float((a <= 10).mean() * 100), 2),
           "ensMedAbsMs": round(float(np.median(a)), 2), "ensMedMs": round(float(np.median(err)), 2), "p95AbsMs": round(float(np.percentile(a, 95)), 2),
           "over15": int((~ok_note).sum()), "over30": int((a > G4_MISS_MS).sum()), "nullWithin15": round(null * 100, 1),
           "over15Confirmed": int((best_any > G4_TOL_MS).sum()), "over30Confirmed": int((best_any > G4_MISS_MS).sum()),
           "salience": round(float(matched_s.mean()), 3) if matched_s.size else None, "spanSalience": round(float(es[span].mean()), 3) if span.any() else None,
           "perMethodWithin15": {m: round(float(np.mean(np.abs(v) <= G4_TOL_MS) * 100), 2) for m, v in per_m.items()}}
    if herr is not None:
        ha = np.abs(herr)
        res["heldout"] = {"within15": round(float((ha <= G4_TOL_MS).mean() * 100), 2), "medAbsMs": round(float(np.median(ha)), 2),
                          "medMs": round(float(np.median(herr)), 2), "over15": int((ha > G4_TOL_MS).sum()), "over30": int((ha > G4_MISS_MS).sum()),
                          "officialMedianWithin15": H15_OFFICIAL[diff]}
    # Notes may sit on any fractional beat (swing, triplets, live playing): what counts is a-c (note on a real attack);
    # offTick (notes off the 1/4 and 1/3 ticks) is reported for information only.
    # C1: per chart, G4-b threshold = min(official median, R0(song) - 2 pt); the official median stays as information.
    thr = g4b_threshold(diff, r0)
    res["rule2Min"] = thr
    res["rule2MinOfficial"] = G4B_MIN[diff]
    res["r0"] = r0.get("r0") if r0 else None
    res["passOfficialMedian"] = bool(res["rule2Pct"] >= G4B_MIN[diff] - 1e-9)
    res["discriminationPt"] = round(res["rule2Pct"] - res["rule2NullPct"], 2)  # P - null
    # C3: the signed median fails only when >= 2 of the 3 public detectors put it beyond +-3 ms on the same side
    sm = {}
    for m in ("o1", "o2", "o3"):
        v = per_m[m][np.abs(per_m[m]) <= G4_TOL_MS]
        sm[m] = round(float(np.median(v)), 2) if v.size >= 5 else None
    res["signedMedByDetector"] = sm
    late = sum(1 for v in sm.values() if v is not None and v > G4_SIGNED_MS)
    early = sum(1 for v in sm.values() if v is not None and v < -G4_SIGNED_MS)
    res["signedFail"] = bool(late >= 2 or early >= 2)
    # C2: every G4-a note (no public detector within 30 ms) is either removed/moved by the fixer or approved one by one after a
    # manual check (listening A/B + spectrogram); approvals live in a file outside the repo (--approvals). No blanket share.
    appr = approved or set()
    g4a_ids = np.flatnonzero(~pub30)
    unappr = [i for i in g4a_ids if (round(float(t[i])), int(lane[i])) not in appr and (round(float(t[i])), -1) not in appr]
    res["g4aApproved"] = int(g4a_ids.size - len(unappr))
    res["g4aUnapproved"] = len(unappr)
    res["g4aWithinOfficialMax"] = bool(res["g4aPct"] <= G4A_MAX_PCT[diff] + 1e-9)  # information (round-2 rule)
    res["rules"] = {"a": len(unappr) == 0, "b": res["rule2Pct"] >= thr - 1e-9,
                    "c": res["medAbsMs"] <= G4_MED_MS and not res["signedFail"]}
    res["pass"] = bool(all(res["rules"].values()))
    res["passRound1Strict"] = bool(res["over15"] == 0 and res["ensMedAbsMs"] <= G4_MED_MS and res["over30"] == 0 and res["offTick"] == 0)
    # per-note list, public detectors only: ensemble > 15 ms, < 2 public detectors within 15 ms, or none within 30 ms
    bad = np.flatnonzero((~ok_note) | (pub15 < 2) | (~pub30))
    bands = band_of(F, t[bad]) if bad.size else []
    res["fails"] = [{"id": int(N[i][0]), "beat": float(beat[i]), "ms": round(float(t[i]), 2), "lane": int(lane[i]), "type": typ[i],
                     "errMs": round(float(err[i]), 2), "o1": round(float(per_m["o1"][i]), 1), "o2": round(float(per_m["o2"][i]), 1),
                     "o3": round(float(per_m["o3"][i]), 1), "public15": int(pub15[i]), "noPublic30": bool(~pub30[i]),
                     "tickResMs": round(float(tick[i]), 3), "band": bands[q]} for q, i in enumerate(bad)]
    g4a_i = np.flatnonzero(~pub30)
    g4a_b = band_of(F, t[g4a_i]) if g4a_i.size else []
    res["g4aNotes"] = [{"id": int(N[i][0]), "ms": round(float(t[i]), 2), "beat": float(beat[i]), "lane": int(lane[i]), "type": typ[i],
                        "o1": round(float(per_m["o1"][i]), 1), "o2": round(float(per_m["o2"][i]), 1), "o3": round(float(per_m["o3"][i]), 1),
                        "band": g4a_b[q], "approved": bool(i not in unappr)} for q, i in enumerate(g4a_i)]
    # stratified figures (public detectors only; the held-out detector per stratum stays in the private file)
    strat = {}
    if classes:
        for key, arr in classes.items():
            if len(arr) != t.size:
                continue
            for lab in sorted(set(arr.tolist())):
                m = arr == lab
                strat.setdefault(key, {})[lab] = {"n": int(m.sum()), "public2of3Pct": round(float((pub15[m] >= 2).mean() * 100), 1),
                                                  "rule2Pct": round(float(two[m].mean() * 100), 1),
                                                  "none30Pct": round(float((~pub30[m]).mean() * 100), 2),
                                                  "medAbsMs": round(float(np.median(np.abs(e4[m]))), 2)}
        for k_ in ("pos", "candBand", "candLabel", "candFull", "kept"):
            if k_ in classes and len(classes[k_]) == t.size:
                for q, i in enumerate(bad):
                    res["fails"][q][k_] = str(classes[k_][i])
                for q, i in enumerate(g4a_i):
                    res["g4aNotes"][q][k_] = str(classes[k_][i])
    res["strata"] = strat
    allb = band_of(F, t)
    bb = {}
    for lab in set(allb):
        m = np.array([x == lab for x in allb])
        bb[lab] = {"n": int(m.sum()), "within15": round(float(ok_note[m].mean() * 100), 1), "rule2Pct": round(float(two[m].mean() * 100), 1),
                   "medAbsMs": round(float(np.median(a[m])), 2)}
    res["bands"] = bb
    res["_err"] = err
    res["_private"] = {"g4a": [{"id": int(N[i][0]), "beat": float(beat[i]), "ms": round(float(t[i]), 2), "lane": int(lane[i]),
                                "nearestMs": {k: round(float(dets[k][i]), 1) for k in dets}} for i in np.flatnonzero(~any30)],
                       "rule2Fails": [int(N[i][0]) for i in np.flatnonzero(~two)]}
    if herr is not None and classes:
        hs = {}
        for key, arr in classes.items():
            if len(arr) == t.size:
                for lab in sorted(set(arr.tolist())):
                    m = arr == lab
                    hs.setdefault(key, {})[lab] = round(float((np.abs(herr[m]) <= G4_TOL_MS).mean() * 100), 1)
        res["_private"]["heldoutByStratum"] = hs
    return res


def nps_of(c: dict) -> float:
    """Average notes/s as tools/charts/validate.mjs computes it (first note to the last note or hold end)."""
    N = c["notes"]
    if not N:
        return 0.0
    first = min(n[4] for n in N)
    last = max((n[6] if n[6] is not None else n[4]) for n in N)
    return len(N) / max((last - first) / 1000, 1e-3)


def chord_share(c: dict) -> float:
    t = np.round(np.array([n[4] for n in c["notes"]]), 1)
    if not t.size:
        return 0.0
    _, inv, cnt = np.unique(t, return_inverse=True, return_counts=True)
    return float(np.mean(cnt[inv] >= 2))


def capacity(E: dict, c: dict, diff: str) -> float:
    """Distinct real-attack times per second in the chart's span: consensus onsets, strongest first, at least
    CAP_GAP_MS[diff] apart (an upper bound for a filler-free chart; lanes and jacks ignored)."""
    t = np.array([n[4] for n in c["notes"]])
    if t.size < 2:
        return 0.0
    a, b = t.min(), t.max()
    et, es = E["t"] * 1000, E["s"]
    m = (et >= a) & (et <= b)
    et, es = et[m], es[m]
    keep = []
    import bisect
    for i in np.argsort(-es):
        k = bisect.bisect_left(keep, et[i])
        if (k > 0 and et[i] - keep[k - 1] < CAP_GAP_MS[diff]) or (k < len(keep) and keep[k] - et[i] < CAP_GAP_MS[diff]):
            continue
        keep.insert(k, float(et[i]))
    return len(keep) / ((b - a) / 1000)


def sound_end(X: dict, h_ms: float) -> dict | None:
    """End of the note's OWN sustained sound: the 2-semitone harmonic bands that rise at the head (up to 3, loudest after the
    head); the sound ends when their level stays 10 dB under its post-head peak for 30 ms, or at a re-attack in those bands
    (+5 dB within 30 ms). None when the head is outside the audio."""
    pb = X["pb"]
    f = float(X["pb_fps"])
    k = lambda ms: int(round(ms / 1000 * f))
    a0, a1, b0, b1 = k(h_ms - 80), k(h_ms - 20), k(h_ms + 30), k(h_ms + 120)
    if a0 < 0 or b1 + k(150) >= pb.shape[1]:
        return None
    pre = pb[:, a0:a1].astype(float).mean(1)
    post = pb[:, b0:b1].astype(float).mean(1)
    rise = post - pre
    cand = np.flatnonzero(rise >= 3)
    own = bool(cand.size)
    if not own:
        cand = np.arange(pb.shape[0])
    sel = cand[np.argsort(-post[cand])[:3]]
    kh = k(h_ms)
    kend = min(pb.shape[1], kh + k(8000))
    Lc = 10 * np.log10(np.mean(10 ** (pb[sel, kh:kend].astype(float) / 10), 0) + 1e-12)
    Lc = ndimage.uniform_filter1d(Lc, 5)
    peak = float(Lc[k(30):k(150)].max())
    s80 = k(80)
    hold = k(30)
    end = None
    below = Lc < peak - 10
    for q in range(s80, Lc.size - hold):
        if below[q:q + hold].all():
            end = q
            break
    re = None
    w5 = k(30)
    for q in range(max(s80, w5), Lc.size):
        if Lc[q] - Lc[q - w5] >= 5:
            re = q - w5 // 2
            break
    cands = [x for x in (end, re) if x is not None]
    e = min(cands) if cands else None
    return {"own": own, "endMs": h_ms + e / f * 1000 if e is not None else None, "decayEndMs": h_ms + end / f * 1000 if end is not None else None,
            "reattackMs": h_ms + re / f * 1000 if re is not None else None}


def hold_ok(tail: float, se: dict | None, next_same: float | None, per: float) -> bool:
    """Tail within 30 ms of the end of the note's own sound (or a re-attack in its band); or, when the sound still rings
    at the next note on the same hand, a release at most 1/2 beat before that note."""
    if se is None or se["endMs"] is None or not se["own"]:
        return False
    if abs(tail - se["endMs"]) <= G5_TAIL_MS:
        return True
    return bool(next_same is not None and se["endMs"] >= next_same - G5_TAIL_MS and 0 <= next_same - tail <= 0.5 * per + 1)


def g5_music(F: dict, E: dict, c: dict, diff: str, X: dict | None = None) -> dict:
    N = c["notes"]
    t = np.array([n[4] for n in N], float)
    lf = float(F["loud_fps"])
    loud = F["loud_db"].astype(float)
    med_loud = float(np.median(loud[loud > -90])) if (loud > -90).any() else -30.0
    k0 = np.clip(((t - 5) / 1000 * lf).astype(int), 0, loud.size - 1)
    k1 = np.clip(((t + 60) / 1000 * lf).astype(int) + 1, 0, loud.size)
    lvl = np.array([loud[a:max(a + 1, b)].max() for a, b in zip(k0, k1)])
    silent = np.flatnonzero((lvl < -50) | (lvl < med_loud - 30))
    act = F["t1_act"].astype(float)
    amax = ndimage.maximum_filter1d(act, 301)
    a_at = amax[np.clip((t / 10).astype(int), 0, act.size - 1)]
    perc = np.sort(np.concatenate([F["o2low_t"], F["o2high_t"]])) * 1000
    dp = np.abs(nearest(perc, t)[0])
    norhythm = np.flatnonzero((a_at < 0.15) & (dp > 1000))
    gb = ms_to_beat(c, t)
    sec = (gb // 16).astype(int)
    nsec = int(sec.max()) + 1 if sec.size else 0
    dens, lv = [], []
    for s_ in range(nsec):
        a_ms, b_ms = grid_ms(c, [s_ * 16, s_ * 16 + 16])
        if b_ms > float(F["duration"]) * 1000:
            break
        a_, b_ = int(a_ms / 1000 * lf), int(b_ms / 1000 * lf)
        lv.append(float(np.mean(10 ** (loud[a_:b_] / 10))) if b_ > a_ else 0.0)
        dens.append(int((sec == s_).sum()))
    dens, lv = np.array(dens, float), 10 * np.log10(np.array(lv) + 1e-12)
    active = dens > 0
    rho = None
    inv = False
    if active.sum() >= 8:
        from scipy.stats import spearmanr

        rho = float(spearmanr(lv[active], dens[active]).correlation)
        q1, q3 = np.percentile(lv[active], [25, 75])
        lo_d, hi_d = dens[active][lv[active] <= q1].mean(), dens[active][lv[active] >= q3].mean()
        quart_inv = bool(hi_d < lo_d)  # information
        inv = bool(rho < 0)  # C8: density follows loudness when Spearman rho >= 0
    # hold tails vs the note's own sound; discrimination: the same tails moved by +-1/2 beat
    lanes = int(c.get("lanes") or 4)
    hand = lambda ln: 0 if ln < lanes / 2 else 1
    tails, shifted = [], []
    for idx, n in enumerate(N):
        if n[2] != "hold" or X is None:
            continue
        h, e = float(n[4]), float(n[6])
        perb = float(np.diff(grid_ms(c, [n[5], n[5] + 1]))[0])
        nxt = [m[4] for m in N[idx + 1:] if m[4] > h + 1 and hand(m[1]) == hand(n[1])]
        nxt_same = float(min(nxt)) if nxt else None
        se = sound_end(X, h)
        ok = hold_ok(e, se, nxt_same, perb)
        for sh in (-0.5, 0.5):
            e2 = e + sh * perb
            if e2 > h + 0.25 * perb:
                shifted.append(hold_ok(e2, se, nxt_same, perb))
        tails.append({"id": int(n[0]), "beat": n[3], "ms": round(h, 1), "endMs": round(e, 1), "lane": n[1],
                      "ownSound": bool(se and se["own"]), "soundEndMs": round(se["endMs"], 1) if se and se["endMs"] else None,
                      "tailMinusSoundEndMs": round(e - se["endMs"], 1) if se and se["endMs"] else None,
                      "nextSameHandMs": round(nxt_same, 1) if nxt_same else None, "ok": bool(ok)})
    nps = nps_of(c)
    res = {"silentNotes": [{"id": int(N[i][0]), "beat": N[i][3], "ms": round(t[i], 1), "lane": N[i][1], "levelDb": round(float(lvl[i]), 1)} for i in silent],
           "noRhythmNotes": [{"id": int(N[i][0]), "beat": N[i][3], "ms": round(t[i], 1), "lane": N[i][1]} for i in norhythm],
           "sections": int(active.sum()), "densityLoudnessRho": round(rho, 3) if rho is not None else None, "densityInverted": inv,
           "quartileInverted": quart_inv if rho is not None else None,
           "holds": len(tails), "holdsOk": sum(1 for x in tails if x["ok"]), "holdFails": [x for x in tails if not x["ok"]],
           "_shiftedTailsOk": shifted,
           "nps": round(nps, 3), "chordShare": round(chord_share(c), 3), "capacityNps": round(capacity(E, c, diff), 2),
           "npsBand": list(NPS_PERSONAL[diff])}
    return res


def g5_finish(S: dict, base: dict, hold_blocking: bool, appr: dict | None = None) -> None:
    """Per-song G5 verdicts that need all listed charts (C8): density >= the personal floor (or an approved end-state entry),
    ladder >= 1.15 x the previous LISTED difficulty, density follows loudness (rho >= 0, or the chart is listed with a musical
    reason), 0 notes over silence. Songs may list fewer than 5 charts (only the difficulties whose floor is met with verified
    attacks ship): missing ones are reported, not failed. The round-0 count/nps comparison is information only."""
    G5 = S["G5"]
    appr = appr or {}
    prev = None
    for d in DIFFS:
        g = G5.get(d)
        if not g:
            continue
        b = base.get(d) or {}
        g["baseline"] = b.get("count")
        g["baselineNps"] = b.get("nps")
        g["dropCount"] = round(1 - g["noteCount"] / b["count"], 4) if b.get("count") else 0.0
        g["dropNps"] = round(1 - g["nps"] / b["nps"], 4) if b.get("nps") else 0.0
        g["ladder"] = round(g["nps"] / prev, 3) if prev else None
        g["ladderOk"] = bool(prev is None or g["nps"] >= LADDER * prev)
        prev = g["nps"]
        lo, hi = g["npsBand"]
        g["inBand"] = bool(lo <= g["nps"] <= hi)
        fl = appr.get("floors", {}).get(d)
        g["floorApproved"] = fl
        g["floorOk"] = bool(g["nps"] >= lo or (fl is not None and g["nps"] >= float(fl.get("nps", 1e9)) - 1e-9))
        inv_reason = appr.get("densityInverse", {}).get(d)
        g["densityInverseReason"] = inv_reason
        g["holdsBlocking"] = hold_blocking
        rules = {"silence": not g["silentNotes"], "floor": g["floorOk"], "ladder": g["ladderOk"],
                 "density": (not g["densityInverted"]) or bool(inv_reason),
                 "holds": (g["holdsOk"] == g["holds"]) or not hold_blocking}
        g["rules"] = rules
        g["info"] = {"rhythm": not g["noRhythmNotes"], "countVsRound0": max(g["dropCount"], g["dropNps"]) <= G5_DROP}
        g["pass"] = bool(all(rules.values()))
    S["listedCharts"] = [d for d in DIFFS if d in G5]
    S["missingCharts"] = [d for d in DIFFS if d not in G5]


# ============================================================================ G6


def pack_hash(pack: Path) -> str:
    h = hashlib.sha1()
    for p in sorted(pack.rglob("*")):
        if p.is_file() and p.suffix in (".lnchart", ".json", ".ogg"):
            h.update(p.relative_to(pack).as_posix().encode())
            h.update(sha1(p).encode() if p.suffix == ".ogg" else p.read_bytes())
    return h.hexdigest()


def g6_checks(cache: Path, playcheck: bool, par: int = 4, pack: Path | None = None) -> dict:
    """tsc, vitest (game code) and validate.mjs on the official songs and on the ANALYSED pack: when that is not the live
    pack dir (a frozen snapshot), validate.mjs gets it through a link named songs-personal so it applies the personal rules.
    The playcheck plays the live pack in the real game, so it only runs when the analysed pack is the live one."""
    out = {}
    pack = Path(pack) if pack else PACK
    live = pack.resolve() == PACK.resolve()
    cmds = {"tsc": ["npx", "tsc", "--noEmit"], "vitest": ["npx", "vitest", "run"]}
    if live:
        cmds["validate"] = ["node", "../tools/charts/validate.mjs"]
    else:
        link_dir = cache / "g6-pack"
        link_dir.mkdir(parents=True, exist_ok=True)
        link = link_dir / "songs-personal"
        if link.is_symlink() or link.exists():
            link.unlink()
        link.symlink_to(pack.resolve(), target_is_directory=True)
        cmds["validate_official"] = ["node", "../tools/charts/validate.mjs", str(GAME / "public" / "songs")]
        cmds["validate"] = ["node", "../tools/charts/validate.mjs", str(link)]
    for k, cmd in cmds.items():
        t0 = time.time()
        p = subprocess.run(cmd, cwd=GAME, capture_output=True, text=True)
        tail = (p.stdout + p.stderr).strip().splitlines()[-6:]
        out[k] = {"ok": p.returncode == 0, "seconds": round(time.time() - t0, 1), "tail": tail}
    out["validatedPackHash"] = pack_hash(pack)[:12]
    ph = pack_hash(PACK)
    same = ph[:12] == out["validatedPackHash"]  # a snapshot with the live pack's exact content: the playcheck of the live pack counts
    out["livePackHash"] = ph[:12]
    if not live and not same:
        playcheck = False
    pc_file = cache / f"playcheck-{ph[:16]}.json"
    if pc_file.exists():
        out["playcheck"] = json.loads(pc_file.read_text())
        out["playcheck"]["cached"] = True
    elif playcheck:
        # songs may ship fewer than 5 charts: each song is played on its hardest LISTED difficulty (one playcheck run per
        # difficulty with --only); playcheck.mjs also loads every listed chart of every song through the app's library
        t0 = time.time()
        idx = json.loads((PACK / "index.json").read_text())["songs"]
        top = {}
        for sid in idx:
            meta = json.loads((PACK / sid / "song.json").read_text())
            ds = [c_["difficulty"] for c_ in meta.get("charts", [])]
            ds = [d for d in DIFFS if d in ds]
            if ds:
                top.setdefault(ds[-1], []).append(sid)
        runs, ok, tails, reports = {}, True, [], []
        for d, sids in top.items():
            rep = cache / f"playcheck-raw-{ph[:16]}-{d}.json"
            p = subprocess.run(["node", "../tools/personal-pack/playcheck.mjs", f"--diff={d}", f"--only={','.join(sids)}", f"--par={par}", f"--out={rep}"],
                               cwd=GAME, capture_output=True, text=True)
            data = json.loads(rep.read_text()) if rep.exists() else None
            runs[d] = {"songs": sids, "ok": p.returncode == 0}
            ok = ok and p.returncode == 0
            tails += [f"[{d}] " + x for x in (p.stdout + p.stderr).strip().splitlines() if x.startswith(("OK", "FALHA", "pack:")) or "OK" in x[:8]][-30:]
            reports += data or []
        res = {"ok": bool(ok and len(top) > 0), "seconds": round(time.time() - t0, 1), "playedOn": {d: len(v) for d, v in top.items()}, "runs": runs,
               "tail": tails, "report": reports}
        pc_file.write_text(json.dumps(res))
        out["playcheck"] = res
    else:
        out["playcheck"] = {"ok": None, "skipped": "run with --playcheck (slow); cached per pack content hash"
                            + ("" if (live or same) else f"; it plays the live pack ({ph[:12]}), whose content differs from this snapshot")}
    if not live and pc_file.exists() and ph[:12] != out["validatedPackHash"]:
        out["playcheck"] = {"ok": None, "skipped": f"the cached playcheck is for the live pack {ph[:12]}, not the analysed snapshot"}
    out["pass"] = all(v.get("ok") for k, v in out.items() if isinstance(v, dict) and v.get("ok") is not None) and out["playcheck"].get("ok") is True
    out["apkReady"] = bool(out["pass"])  # C9: tsc, vitest, validate.mjs AND the playcheck of this exact pack content
    return out


# ============================================================================ main


def chromium_decodes(oggs: list[Path], cache: Path) -> dict:
    """{path: {rate: decode result}} with a cache keyed by audio SHA-1."""
    res = {str(p): {} for p in oggs}
    for rate in (44100, 48000):
        todo = []
        for p in oggs:
            f = cache / f"chrome-{sha1(p)[:20]}-{rate}.json"
            if f.exists():
                res[str(p)][str(rate)] = json.loads(f.read_text())
            else:
                todo.append(p)
        if todo:
            tmp = cache / f"chrome-batch-{rate}.json"
            run(["node", str(HERE / "audit-helper.mjs"), "decode", str(tmp), str(rate), *map(str, todo)])
            d = json.loads(tmp.read_text())
            for p in todo:
                r = d[str(p.resolve())]
                (cache / f"chrome-{sha1(p)[:20]}-{rate}.json").write_text(json.dumps(r))
                res[str(p)][str(rate)] = r
            tmp.unlink()
    return res


def strip(o):
    if isinstance(o, dict):
        return {k: strip(v) for k, v in o.items() if not k.startswith("_")}
    if isinstance(o, list):
        return [strip(v) for v in o]
    if isinstance(o, (np.floating,)):
        return float(o)
    if isinstance(o, (np.integer,)):
        return int(o)
    if isinstance(o, np.bool_):
        return bool(o)
    return o


def builder_diag(wdir: Path | None) -> dict | None:
    """The builder's own timing-fit diagnostics (work/<id>/analysis.json): fit scalars, and per-block / edit lists if present."""
    f = wdir / "analysis.json" if wdir else None
    if not f or not f.exists():
        return None
    d = json.loads(f.read_text())
    fit = d.get("fit") or {}
    out = {k: v for k, v in fit.items() if isinstance(v, (int, float, bool, str))}
    out["points"] = len((d.get("timing") or {}).get("bpms", []))
    for key in ("edits", "blocks", "blockStats", "fitBlocks"):
        for src in (d, fit):
            if isinstance(src.get(key), list):
                out[key] = src[key][:200]
    return out


def builder_density(wdir: Path | None) -> dict | None:
    """Density-limited flags the builder may record (any work/<id>/*.json key named like density*limited)."""
    if not wdir or not wdir.exists():
        return None
    found = {}

    def walk(o, path):
        if isinstance(o, dict):
            for k, v in o.items():
                if re.search(r"density.?limited", str(k), re.I):
                    found[f"{path}/{k}"] = v
                walk(v, f"{path}/{k}")
        elif isinstance(o, list):
            for i, v in enumerate(o[:50]):
                walk(v, f"{path}[{i}]")

    for f in sorted(wdir.glob("*.json")):
        try:
            walk(json.loads(f.read_text()), f.name)
        except Exception:
            pass
    return found


def audit(a) -> dict:
    cache = Path(a.cache)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    pack = Path(a.pack)
    index = json.loads((pack / "index.json").read_text())
    ids = [s for s in index["songs"] if not a.only or s in a.only]
    t0 = time.time()
    notes_file = cache / "notes.json"
    run(["node", str(HERE / "audit-helper.mjs"), "notes", str(pack), str(notes_file), str(cache)])
    NJ = json.loads(notes_file.read_text())
    oggs = [pack / s / "audio.ogg" for s in ids]
    # features (parallel, cached)
    todo = [(str(p), str(cache), a.heldout) for p in oggs]
    with ProcessPoolExecutor(max_workers=a.jobs) as ex:
        for p, dt in ex.map(_features_job, todo):
            if dt > 2:
                print(f"[features] {Path(p).parent.name:<28} {dt:6.1f} s", flush=True)
    with ProcessPoolExecutor(max_workers=a.jobs) as ex:
        for p, dt in ex.map(_xfeatures_job, [(str(p), str(cache)) for p in oggs]):
            if dt > 2:
                print(f"[xfeatures] {Path(p).parent.name:<27} {dt:6.1f} s", flush=True)
    skip = set(a.skip or [])
    chrome = chromium_decodes(oggs, cache) if "g1" not in skip else {}
    entries = {}
    work = Path(a.work) if a.work else None
    if work and (work / "entries.json").exists():
        entries = {e["id"]: e for e in json.loads((work / "entries.json").read_text())}
    baseline_path = Path(a.baseline) if a.baseline else out.parent / "baseline-round0.json"
    counts = {s: {d: len(NJ["songs"][s]["charts"][d].get("notes", [])) for d in NJ["songs"][s]["charts"]} for s in ids}
    npss = {s: {d: round(nps_of(NJ["songs"][s]["charts"][d]), 4) for d in NJ["songs"][s]["charts"] if "notes" in NJ["songs"][s]["charts"][d]} for s in ids}
    if not baseline_path.exists():
        baseline_path.write_text(json.dumps({"note": "round-0 note counts and notes/s (written by the first audit run)", "counts": counts, "nps": npss}, indent=1))
    BL = json.loads(baseline_path.read_text())
    baseline = {s: {d: {"count": BL["counts"].get(s, {}).get(d), "nps": BL.get("nps", {}).get(s, {}).get(d)} for d in DIFFS} for s in BL["counts"]}
    R = {"generated": time.strftime("%Y-%m-%d %H:%M:%S"), "packHash": pack_hash(pack), "heldout": bool(a.heldout and Path(a.heldout).exists()),
         "signConvention": SIGN_CONVENTION,
         "thresholds": {"G1": G1_TOL_MS, "G2": G2_TOL_MS, "G3beat": G3_BEAT_TOL_MS, "G3win": G3_WIN_MED_MS, "G4tol": G4_TOL_MS, "G4med": G4_MED_MS,
                        "G4miss": G4_MISS_MS, "G4tick": G4_TICK_MS, "G5tail": G5_TAIL_MS, "G5drop": G5_DROP},
         "bias": BIAS, "songs": {}}
    private = {}
    # C1: R0(song), measured once per audio file (cached by content hash)
    r0s = {}
    with ProcessPoolExecutor(max_workers=a.jobs) as ex:
        for (au, r), sid in zip(ex.map(_r0_job, [(str(p), str(cache), a.heldout) for p in oggs]), ids):
            r0s[sid] = r
    APPR = load_approvals(a.approvals)
    R["approvals"] = {"file": a.approvals, "entries": APPR["count"]}
    # reference pack (e.g. the previous round's pack): its G4 summary per chart, and kept vs added notes
    REF = None
    if a.ref_pack:
        ref_notes = cache / "notes-ref.json"
        run(["node", str(HERE / "audit-helper.mjs"), "notes", str(Path(a.ref_pack)), str(ref_notes), str(cache)])
        REF = json.loads(ref_notes.read_text())
        R["refPack"] = {"path": a.ref_pack, "hash": pack_hash(Path(a.ref_pack))[:12]}
    for sid in ids:
        ogg = pack / sid / "audio.ogg"
        F = features(ogg, cache, a.heldout)
        E = ensemble(F)
        X = extra_features(ogg, cache)
        S = {"onsets": {"O1": int(F["o1_t"].size), "O2": int(F["o2_t"].size), "O3": int(F["o3_t"].size), "ensemble": int(E["t"].size),
                        "H": int(F["h_t"].size) if "h_t" in F else None}}
        # G1
        if "g1" not in skip:
            tr = None
            src = None
            if work and (work / sid / "transcode.json").exists():
                tr = json.loads((work / sid / "transcode.json").read_text())
            if sid in entries:
                src = Path(entries[sid]["src"])
                if a.src:
                    src = Path(a.src) / src.name
            S["G1"] = g1_audio(sid, ogg, chrome[str(ogg)], tr, src)
        # G2
        S["G2"] = g2_clock(NJ, sid)
        charts = NJ["songs"][sid]["charts"]
        listed = [d for d in DIFFS if d in charts and charts[d].get("notes")]
        allt = [n[4] for d in listed for n in charts[d]["notes"]]
        S["listedCharts"] = listed
        S["missingCharts"] = [d for d in DIFFS if d not in listed]
        S["R0"] = r0s.get(sid)
        ref_charts, ref_same_audio = None, None
        if REF is not None and sid in REF.get("songs", {}):
            ref_charts = REF["songs"][sid]["charts"]
            rog = Path(a.ref_pack) / sid / "audio.ogg"
            ref_same_audio = bool(rog.exists() and sha1(rog) == sha1(ogg))
            S["refSameAudio"] = ref_same_audio
        if listed:  # the grid is judged with the densest listed chart (all charts share the song's timing map)
            top = charts[listed[-1]]
            bd = builder_diag(work / sid if work else None)
            rub = bd.get("rubato") if bd and isinstance(bd.get("rubato"), bool) else None
            S["G3"] = g3_grid(F, E, top, min(allt), max(allt), X, others=[charts[d] for d in listed[:-1]], g3_reviews=APPR["g3"].get(sid),
                             edit_reviews=APPR["g3edits"].get(sid), rubato=rub)
            S["G3"]["chart"] = listed[-1]
            S["G3"]["builder"] = bd
            private.setdefault(sid, {})["gridLateHeldoutMs"] = S["G3"].get("_gridLateHeldoutMs")
        S["G4"], S["G5"] = {}, {}
        S["G4ref"] = {}
        for d in listed:
            rc = ref_charts.get(d) if (ref_charts and ref_same_audio) else None
            cls = note_classes(charts[d], work / sid if work else None, rc)
            S["G4"][d] = g4_notes(F, E, charts[d], d, r0=r0s.get(sid), approved=APPR["g4a"].get((sid, d)), classes=cls)
            private.setdefault(sid, {})[d] = S["G4"][d].pop("_private")
            if rc and rc.get("notes"):
                g_ref = g4_notes(F, E, rc, d, r0=r0s.get(sid))
                S["G4ref"][d] = {k: g_ref[k] for k in ("notes", "rule2Pct", "publicRule2Pct", "rule2NullPct", "g4aPublic", "g4aPct", "medAbsMs", "medMs")}
            g5 = g5_music(F, E, charts[d], d, X)
            g5["noteCount"] = len(charts[d]["notes"])
            S["G5"][d] = g5
        S["G5builder"] = builder_density(work / sid if work else None)
        R["songs"][sid] = S
        m4 = S["G4"].get("master", {})
        print(f"[audit] {sid:<28} G2 {'ok' if S['G2']['pass'] else 'FAIL'}  G3 {''.join(k for k, v in S.get('G3', {}).get('rules', {}).items() if not v) or 'ok'}  "
              f"G4 m 2of{len(m4.get('detectors', []))} {m4.get('rule2Pct')}% med {m4.get('medAbsMs')}/{m4.get('medMs')} ms  G4a {m4.get('g4aPublic')} ({m4.get('g4aPct')}%)", flush=True)
    # Hold tails block only once the check discriminates on the official charts (tails written from the synth's own note
    # lengths): >= 80 % of the real tails pass AND >= 80 % of the tails moved by +-1/2 beat are caught; and the moved tails
    # are caught >= 80 % on this pack too. Without a self-test result it stays advisory.
    sh = [x for S in R["songs"].values() for g in S["G5"].values() for x in g.pop("_shiftedTailsOk", [])]
    disc = float(1 - np.mean(sh)) if sh else None
    stp = Path(a.selftest_json) if a.selftest_json else out / "selftest.json"
    st = json.loads(stp.read_text()) if stp.exists() else {}
    ho = st.get("holds_official", {})
    disc_off = ho.get("shiftedCaught")
    real_off = round(ho["ok"] / ho["holds"], 3) if ho.get("holds") else None
    blocking = bool(disc is not None and disc >= HOLD_DISC_MIN and disc_off is not None and disc_off >= HOLD_DISC_MIN
                    and real_off is not None and real_off >= HOLD_DISC_MIN)
    R["holdTailDiscrimination"] = {"packShiftedCaught": round(disc, 3) if disc is not None else None, "packShifted": len(sh),
                                   "officialShiftedCaught": disc_off, "officialRealPass": real_off, "blocking": blocking}
    for sid, S in R["songs"].items():
        g5_finish(S, baseline.get(sid, {}), blocking, APPR["song"].get(sid))
    if "g6" not in skip:
        R["G6"] = g6_checks(cache, a.playcheck, a.par, Path(a.pack))
    R["seconds"] = round(time.time() - t0, 1)
    if st:
        R["_selftest"] = st
    ref = st.get("official_ref") or {}
    drift = {d: {k: (v.get(k), cur) for k, cur in (("rule2Pct", G4B_MIN[d]), ("g4aPct", G4A_MAX_PCT[d]), ("h15", H15_OFFICIAL[d]))
                 if v.get(k) is not None and abs(v[k] - cur) > 0.01} for d, v in ref.items()}
    R["officialRef"] = {"thresholds": {d: {"rule2Pct": G4B_MIN[d], "g4aPct": G4A_MAX_PCT[d], "h15": H15_OFFICIAL[d], "charts": OFFICIAL_REF_CHARTS[d]} for d in DIFFS},
                        "selftest": ref or None, "drift": {d: v for d, v in drift.items() if v} or None}
    (out / "analysis.json").write_text(json.dumps(strip(R), indent=1))
    with open(out / "g4a-notes.csv", "w") as fh:
        fh.write("song,diff,id,ms,beat,lane,type,o1_ms,o2_ms,o3_ms,band,approved,pos,cand_band,cand_label,cand_full,kept\n")
        for sid, S in R["songs"].items():
            for d in DIFFS:
                for x in S["G4"].get(d, {}).get("g4aNotes", []):
                    fh.write(f"{sid},{d},{x['id']},{x['ms']},{x['beat']},{x['lane']},{x['type']},{x['o1']},{x['o2']},{x['o3']},{x['band']},"
                             f"{int(x['approved'])},{x.get('pos', '')},{x.get('candBand', '')},{x.get('candLabel', '')},{x.get('candFull', '')},{x.get('kept', '')}\n")
    if a.heldout and Path(a.heldout).exists():  # per-note verdicts that involve the held-out detector stay next to it
        (Path(a.heldout).parent / f"private-{out.name}.json").write_text(json.dumps(strip(private)))
    md = report_md(R, NJ)
    if a.notes and Path(a.notes).exists():  # analyst's hand-written notes (manual inspection, caveats), inserted after the summary
        cut = md.index("## G1 — same audio")
        md = md[:cut] + Path(a.notes).read_text().rstrip() + "\n\n" + md[cut:]
    (out / "analysis.md").write_text(md)
    return R


# ============================================================================ report


SIGN_CONVENTION = ("every signed time = time of the grid beat or note MINUS time of the attack it is compared with (detector onset, consensus "
                   "onset, or the trackers' beat): + = the grid/note is LATE (after the attack), - = EARLY (before it). Not early/late values: "
                   "G3-f map steps (+ = the beats after the point move later) and the tracker phase step (after-side phase - before-side phase).")
SIGN_CONVENTION_MD = ("**Sign convention (the only one used in this report and in analysis.json):** every signed time = time of the grid beat or note "
                      "**minus** time of the attack it is compared with (detector onset, consensus onset, or the trackers' beat). "
                      "**+ = the grid/note is LATE (after the attack); − = EARLY (before it).** Example: a G3-b window at −7 ms has its grid beats "
                      "7 ms *before* the music's attacks (grid early); a note at +20 ms sounds 20 ms after its attack (note late). Not early/late "
                      "values: G3-f map steps (+ = the beats after the point move later) and the tracker phase step (after-side − before-side phase).")


def yn(v) -> str:
    return "—" if v is None else ("PASS" if v else "FAIL")


def report_md(R: dict, NJ: dict) -> str:
    pf = lambda v: "—" if v is None else ("P" if v else "F")
    L = ["# Sync audit — personal pack", "",
         f"Generated {R['generated']} by `tools/personal-pack/audit.py` (pack hash `{R['packHash'][:12]}`, {R['seconds']} s). "
         f"Times = game parseChart times (TS) in ms of audio.ogg. Held-out detector: {'on' if R['heldout'] else 'OFF (G4 uses 2 of the 3 public detectors)'}. "
         "Criteria = round-3 rules (review C1–C9; see the module docstring); older columns are kept as information.", "",
         SIGN_CONVENTION_MD, "",
         "## Pass/fail per criterion", "",
         "Only the charts each song.json lists are judged; missing difficulties are reported, not failed (user decision: a song ships "
         "only the difficulties whose density floor is met with verified attacks). "
         "G3 lists the failing rules (a runs, b windows (C5), c coverage (C6), d phase (C7), e bars, f tempo map). "
         "G4 per listed chart: a every note with no public detector within 30 ms fixed or approved one by one (C2), b 2-of-N share ≥ min(official median, R0(song) − 2 pt) (C1), "
         "c median |err| ≤ 5 ms and no signed median beyond ±3 ms on the same side for ≥ 2 of 3 public detectors (C3). "
         "G5 per listed chart (C8): 0 silent notes, notes/s ≥ floor, ladder ≥ ×1.15, density follows loudness (ρ ≥ 0 or listed with a reason); holds blocking only if validated.", "",
         "| Song | listed (missing) | G1 audio | G2 clock | G3 grid | G4 notes per listed chart | G4 failing rules (top chart) | G5 music per listed chart | G5 failing rules (all charts) |",
         "|---|---|---|---|---|---|---|---|---|"]
    cnt = {"G1": 0, "G2": 0, "G3": 0, "G4": 0, "G5": 0, "all": 0}
    for sid, S in R["songs"].items():
        g4 = [S["G4"][d]["pass"] for d in DIFFS if d in S["G4"]]
        g5 = [S["G5"][d]["pass"] for d in DIFFS if d in S["G5"]]
        g1 = S.get("G1", {}).get("pass")
        G3 = S.get("G3", {})
        g3 = G3.get("pass")
        g3f = "".join(k for k, v in G3.get("rules", {}).items() if not v)
        lst = S.get("listedCharts") or [d for d in DIFFS if d in S["G4"]]
        m4 = S["G4"].get(lst[-1], {}) if lst else {}
        g4f = "".join(k for k, v in m4.get("rules", {}).items() if not v)
        g5f = sorted({k for g in S["G5"].values() for k, v in g.get("rules", {}).items() if not v})
        ab = lambda d: d[0].upper() if d != "master" else "M"
        lab = "".join(ab(d) for d in lst) + (f" (−{''.join(ab(d) for d in S.get('missingCharts', []))})" if S.get("missingCharts") else "")
        pend = G3.get("windowsManualPending", 0)
        pe = G3.get("editsManualPending", 0)
        todo = ([f"{pend} b-window{'s' if pend > 1 else ''}"] if pend else []) + ([f"{pe} f-edit{'s' if pe > 1 else ''}"] if pe else [])
        g3s = ('PASS' if g3 else 'FAIL ' + g3f) + (f" ({', '.join(todo)} to check)" if todo else "")
        L.append(f"| {sid} | {lab} | {yn(g1)} | {yn(S['G2']['pass'])} | {g3s} | {'/'.join(ab(d) + pf(S['G4'][d]['pass']) for d in lst if d in S['G4'])} | {g4f or '—'} | "
                 f"{'/'.join(ab(d) + pf(S['G5'][d]['pass']) for d in lst if d in S['G5'])} | {', '.join(g5f) or '—'} |")
        cnt["G1"] += bool(g1); cnt["G2"] += bool(S["G2"]["pass"]); cnt["G3"] += bool(g3); cnt["G4"] += all(g4); cnt["G5"] += all(g5)
        cnt["all"] += bool(g1 and S["G2"]["pass"] and g3 and all(g4) and all(g5))
    n = len(R["songs"])
    nch = sum(len(S["G4"]) for S in R["songs"].values())
    ch4 = sum(1 for S in R["songs"].values() for g in S["G4"].values() if g["pass"])
    ch5 = sum(1 for S in R["songs"].values() for g in S["G5"].values() if g["pass"])
    g6 = R.get("G6", {})
    HT = R.get("holdTailDiscrimination", {})
    OR = R.get("officialRef", {})
    L += ["", "**G4 thresholds = medians over the official charts (exact by construction), per difficulty** "
          "(G4-b min 2-of-4 ≤15 ms % · G4-a max % of notes with no public detector within 30 ms · held-out ≤15 ms % for reference · official charts):", "",
          "| diff | G4-b min % | G4-a max % | held-out ≤15 ms % (official median) | official charts |", "|---|---|---|---|---|"]
    for d in DIFFS:
        L.append(f"| {d} | {G4B_MIN[d]} | {G4A_MAX_PCT[d]} | {H15_OFFICIAL[d]} | {OFFICIAL_REF_CHARTS[d]} |")
    if OR.get("drift"):
        L += ["", f"**WARNING: the self-test's official medians differ from these thresholds:** {OR['drift']} — re-calibrate before trusting G4."]
    elif OR.get("selftest"):
        L += ["", "The self-test in use reproduces these medians (within 0.01 pt)."]
    L += ["", "C1: each chart's G4-b threshold = min(official median above, R0(song) − 2 pt). R0(song) = share of loud (0 dB vs the song's drums) "
          f"known-time hits ({R0_HITS} per song, five kinds, irregular spacing ≥ 250 ms) mixed into that song that ≥ 2 of the 4 detectors recover within 15 ms; "
          "2 pt ≈ the 95 % CI half-width at n ≈ 450. A chart cannot score above what the detectors recover for perfectly placed loud hits in the same song.", "",
          "| Song | R0 % [95 % CI] | n | kick/snare/hat/tonal/soft % | threshold e/n/h/x/m |", "|---|---|---|---|---|"]
    for sid, S in R["songs"].items():
        r = S.get("R0") or {}
        bk = r.get("byKind", {})
        L.append(f"| {sid} | {r.get('r0')} [{', '.join(str(x) for x in r.get('r0Ci', []))}] | {r.get('n')} | "
                 + "/".join(str(bk.get(k, '—')) for k in ("kick", "snare", "hat", "tonal", "softtonal"))
                 + " | " + "/".join(f"{g4b_threshold(d, r):g}" for d in DIFFS) + " |")
    L += ["", "C3: G4-c fails on median |err| > 5 ms, or when ≥ 2 of the 3 public detectors put the chart's signed median beyond ±3 ms on the same side. "
          "C2: G4-a uses the public detectors only so every counted note can be listed; each one must be fixed or approved individually after a "
          "manual check (approvals file: " + str((R.get("approvals") or {}).get("file")) + f", {(R.get('approvals') or {}).get('entries', 0)} entries). "
          "The held-out detector is reported per chart only."]
    L += ["", f"Songs passing: G1 {cnt['G1']}/{n} · G2 {cnt['G2']}/{n} · G3 {cnt['G3']}/{n} · G4 {cnt['G4']}/{n} (charts {ch4}/{nch}) · "
              f"G5 {cnt['G5']}/{n} (charts {ch5}/{nch}) · all G1-G5 {cnt['all']}/{n} · G6 {yn(g6.get('pass')) if g6 else '—'}", "",
          f"Hold-tail check: tails moved by ±1/2 beat caught {HT.get('packShiftedCaught')} on this pack ({HT.get('packShifted')} moved tails), "
          f"{HT.get('officialShiftedCaught')} on the official charts, where {HT.get('officialRealPass')} of the real tails pass → "
          f"{'BLOCKING' if HT.get('blocking') else 'advisory (not blocking)'} (needs ≥ {HOLD_DISC_MIN:.0%} on all three).", ""]
    # G1
    L += ["## G1 — same audio", "", "| Song | Chromium 44.1k max lag ms | 48k max lag ms | length Δ ms (44.1k) | src rate | vs source max lag ms | last 10 s lag ms | OGG − recorded trim ms |", "|---|---|---|---|---|---|---|---|"]
    for sid, S in R["songs"].items():
        g = S.get("G1")
        if not g:
            continue
        def mx(ex):
            v = [abs(e["lagMs"]) for e in ex if e.get("lagMs") is not None]
            return f"{max(v):.3f}" if v else "—"
        c44, c48 = g["chromium"].get("44100", {}), g["chromium"].get("48000", {})
        src = g.get("source", {})
        last = [e for e in src.get("excerpts", []) if e.get("lastSeconds")]
        miss = f"{-src['missingTailS'] * 1000:.1f}" if "missingTailS" in src else "—"
        L.append(f"| {sid} | {mx(c44.get('excerpts', []))} | {mx(c48.get('excerpts', []))} | {c44.get('lengthMs', 0) - c44.get('ffmpegLengthMs', 0):.3f} | "
                 f"{src.get('sourceRate', '—')} | {mx(src.get('excerpts', []))} | {mx(last)} | {miss} |")
    # G2
    L += ["", "## G2 — same clock", ""]
    worst = max((c["maxAbsPyMs"] for S in R["songs"].values() for c in S["G2"]["charts"].values()), default=0)
    worstb = max((c["maxAbsBuilderMs"] or 0 for S in R["songs"].values() for c in S["G2"]["charts"].values()), default=0)
    L.append(f"Max |TS − independent Python| = {worst:.2e} ms; max |TS − builder beat_times| = {worstb:.2e} ms over every note and hold tail. "
             + "Problems: " + ("; ".join(f"{s}: {p}" for s, S in R["songs"].items() for p in S["G2"]["problems"]) or "none") + ".")
    # G3
    L += ["", "## G3 — beat grid (master timing map; charted span)", "",
          "Judged beat = >= 2 trackers agree within 25 ms and exactly one strong consensus onset lies within 30 ms (err = grid − onset, + = grid late). "
          "a = beats in runs of ≥ 3 (must be 0; isolated share is information, C4); b = failing / to-inspect 10 s windows (C5: ≥ 8 judged beats and |median| > 6 ms, "
          "or |median| > 3 ms and > 2 × bootstrap SE and ≥ 2 of 3 public detectors beyond 3 ms on the same side; only > 6 ms with ≥ 2 detectors on the side "
          "and not two-peaked fails automatically, the other C5 failures (3–6 ms band, detectors disagreeing, two-peaked) go to the reviewer as manual checks); c = coverage failures (windows without a pulse are information, C6); "
          "d = phase windows (C7: both T2 and T3 on the half-beats + energy or chord evidence, map change near; one tracker = suspect); "
          "e = bar fails by D2+D3 / suspects, and the most frequent bar phase per estimator D1/D2/D3; "
          "a = beats in failing runs (runs inside a reviewer-approved flam/parity window do not fail; listed below) / isolated %. "
          "f = glitch points: auto-failing (no test shows an edit, not routed) / manual (M4: half-beat step, 16th-note step in 16th-note music, step under 30 ms, or too few attacks; pending) / all, unneeded points, one BPM fits. Builder = its own fit median / p95 ms and number of points.", "",
          "| Song | pts | lvl t1/t2/t3 | agreed/judged/beats | med\\|err\\| / median ms | a runs / iso % | b fail / manual (pending) / n.s. | c cover fail / suspect | d phase (T1) | e bars fail/susp · mode d1/d2/d3 | f glitch fail / manual (pending) / all · unneeded · 1-BPM fits | builder med/p95/pts | song-wide grid − onset by O1/O2/O3 ms (+ = grid late), H sign | global offset (≥ 3 of 4 beyond 2.5 ms) | result |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if not g:
            continue
        lv = "/".join(f"{g['trackerLevels'].get(k, 0):.2g}" for k in ("t1", "t2", "t3"))
        mp = g["barModePhase"]
        b = g.get("builder") or {}
        L.append(f"| {sid} | {g['tempoPoints']} | {lv} | {g['agreed']}/{g['refined']}/{g['beats']} | {g['medAbsErrMs']} / {g['medErrMs']} | "
                 f"{g['beatsInRuns']} / {g['isolatedFrac'] * 100:.1f} | {len(g['windowsFail'])} / {len(g.get('windowsManual', []))} ({g.get('windowsManualPending', 0)} pending) / {len(g['windowsToInspect'])} | {len(g['coverFailWindows'])} / {len(g['coverSuspectWindows'])} | "
                 f"{len(g['phaseErrorWindows'])} ({len(g['phaseSuspectWindows'])} susp.) | {len(g['barFail'])}/{len(g['barSuspect'])} · {mp['d1']}/{mp['d2']}/{mp['d3']} | "
                 f"{g['glitchNoEdit']} / {len(g.get('editsManual', []))} ({g.get('editsManualPending', 0)}) / {len(g['glitchPoints'])} · {len(g['unneededPoints'])} · {'yes' if g['singleTempoFits'] else 'no'} | "
                 f"{b.get('medianMs', '—')}/{b.get('p95Ms', '—')}/{b.get('points', '—')} | "
                 + "/".join(f"{v:+.1f}" if v is not None else "—" for v in (g.get("gridLateByDetectorMs") or {}).values())
                 + f", H {({1: '+', -1: '−', 0: '0'}).get(g.get('gridLateHeldoutSign'), '—')} | "
                 + (f"**{g['globalOffset']['side']}**" if (g.get("globalOffset") or {}).get("called") else "no")
                 + f" | {'PASS' if g['pass'] else 'FAIL ' + ''.join(k for k, v in g['rules'].items() if not v)} |")
    L += ["", "### G3-c coverage and windows with < 50 % judged beats (phase of the grid vs the trackers' consensus beats, grid − trackers, + = grid late)", ""]
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if not g or not g["lowJudgedWindows"]:
            continue
        L.append(f"- **{sid}**: " + ", ".join(
            (f"{int(w['t0'])} s {w['refined']}/{w['beats']} judged, {w['trackerOnGrid']}/{w['trackerClusters']} tracker beats on the grid, grid − trackers {w['gridVsTrackersBeats']:+.3f} beat ≈ {w['gridVsTrackersMs']:+.1f} ms (R {w['consPhaseR']}), onsets on ticks {w['onTickShare']} (chance {w['onTickChance']})"
             if w['gridVsTrackersBeats'] is not None else f"{int(w['t0'])} s {w['refined']}/{w['beats']} judged, no tracker consensus")
            + (f", on beat/half {w['onBeatShare']}/{w['onHalfShare']} (chance {w['beatChance']}), beat/8th notes {w['eighthNotes']}" if w.get("onBeatShare") is not None else "")
            + (" **COVER FAIL**" if w["coverFail"] else (" suspect" if w["coverSuspect"] else "")) + (" no pulse (C6, info)" if w.get("noPulse") else "")
            for w in g["lowJudgedWindows"]))
    L += ["", "### G3-b windows (automatic fails, manual checks with the reason and the reviewer's verdict, and > 3 ms windows that are not significant: "
          "grid − onset median ms ± bootstrap SE (+ = grid late), [O1/O2/O3 window medians], local = the same minus each detector's song-wide "
          "grid − onset (the G3 table's column); per-beat data of manual windows in analysis.json → windowsManual)", ""]
    fw = lambda w: (f"{int(w['t0'])} s {w['medErr']:+.1f}±{w['seMs'] if w.get('seMs') is not None else '—'} ms [" +
                    "/".join(f"{v:+.1f}" if v is not None else "—" for v in (w.get("detMedMs") or {}).values()) + "] local [" +
                    "/".join(f"{v:+.1f}" if v is not None else "—" for v in (w.get("localDetMedMs") or {}).values()) + "]")
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if g and (g["windowsFail"] or g["windowsToInspect"] or g.get("windowsManual")):
            L.append(f"- **{sid}**: fail " + (", ".join(fw(w) for w in g["windowsFail"]) or "none")
                     + " · manual " + (", ".join(fw(w) + f" ({w['c5'][8:]}; {w.get('reviewVerdict') or 'pending'}"
                                                 + (", old verdict for another median" if w.get("reviewStale") else "") + ")" for w in g.get("windowsManual", [])) or "none")
                     + " · not significant " + (", ".join(fw(w) for w in g["windowsToInspect"]) or "none"))
    L += ["", "### G3-a runs (>= 3 consecutive judged beats beyond 10 ms, same side; grid − onset median, + = grid late)", ""]
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if g and g.get("runs"):
            L.append(f"- **{sid}**: " + ", ".join(
                f"b{r_['fromBeat']}–{r_['toBeat']} ({r_['fromMs'] / 1000:.1f}–{r_['toMs'] / 1000:.1f} s, {r_['beats']} beats, {r_['medErrMs']:+.1f} ms)"
                + (f" exempt: inside the approved flam/parity window {r_['exemptPatternWindow']:g} s" if r_.get("exemptPatternWindow") is not None else "")
                for r_ in g["runs"]))
    L += ["", "### G3-f glitch points (1-beat segments, > 2 % jump; rubato maps: one-beat spikes > 8 %) with the real-edit test", "",
          "Map mode per song: rubato from the builder's own flag when the work dir has one, else from the point spacing (median <= 2 beats). "
          "16th = share of strong onsets on the odd 16ths vs the share random times would have (\"on 16ths\" at >= 1.5 x).", ""]
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if g and (g["glitchPoints"] or g.get("denseMap") or g.get("denseBySpacing")):
            six = g.get("sixteenths") or {}
            L.append(f"- {sid}: mode **{'rubato' if g.get('denseMap') else 'straight'}** ({g.get('denseMapSource', 'point spacing')}"
                     + (f"; spacing alone would say {'rubato' if g.get('denseBySpacing') else 'straight'}" if g.get("denseBySpacing") is not None and g.get("denseBySpacing") != g.get("denseMap") else "")
                     + ")" + (f"; 16th {six['oddSixteenthShare']} vs chance {six['chanceShare']}{' (on 16ths)' if six.get('runsOnSixteenths') else ''}" if six else ""))
    L.append("")
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if g and g["glitchPoints"]:
            L.append(f"- **{sid}**: " + ", ".join(
                f"beat {x['beat']} ({x['ms'] / 1000:.1f} s, {x['bpm']} BPM): " + (f"tracker step {x['edit']['stepBeats']:+.3f} beat, {'EDIT' if x['edit']['edit'] else 'no edit'}" if x["edit"] else "tracker step untestable")
                + (f"; attack test step {x['attackTest']['stepMs']:+.0f} ms ({x['attackTest'].get('stepBeats', 0):+.2f} beat), hits {x['attackTest']['hitsWithStep']}/16 with vs "
                   f"{x['attackTest']['hitsWithoutStep']}/16 without → {'EDIT' if x['attackTest']['edit'] else ('the attacks favour NO step' if x['attackTest'].get('againstStep') else 'not shown')}" if x.get("attackTest") else "")
                + (f" → **manual** ({x['manual']}; {x.get('reviewVerdict') or 'pending'})" if x.get("manual") else "")
                for x in g["glitchPoints"]))
    L += ["", "### G3-f edit points for the reviewer (M4: half-beat steps, 16th-note steps in 16th-note music, steps under 30 ms, or too few attacks; approvals key g3edits)", "",
          "Parity evidence per side of the point (16 beats, map as built): on the grid's beats / on its half-beats / all in the span, for the trackers "
          "(within beat/6) and for strong consensus onsets, kick (O2 low) and snare (O2 mid) onsets (within 15 ms); rise and chord = on-beat minus "
          "half-beat kick/snare rise and chord change (> 0 favours the beats). A right map favours the beats on both sides; a wrong half-beat edit "
          "flips the after side. Plots: `edits/<song>-b<beat>.png` next to this file (grid as built, grid without the step, onsets, trackers, band levels).", "",
          "| Song | beat (s) | step ms (beat) | why manual | hits with / without step (strong onsets) | side | T1 | T2 | T3 | strong | kick | snare | rise | chord | verdict |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    if not any((S.get("G3") or {}).get("editsManual") for S in R["songs"].values()):
        L.append("| none | | | | | | | | | | | | | | |")
    for sid, S in R["songs"].items():
        g = S.get("G3")
        for x in (g or {}).get("editsManual", []):
            at_ = x["attackTest"]
            for k_, side in enumerate(("before", "after")):
                e_ = (x.get("evidence") or {}).get(side, {})
                cell = lambda n_: "/".join(str(v) for v in e_[n_]) if n_ in e_ else "—"
                head = (f"| {sid} | {x['beat']:g} ({x['ms'] / 1000:.1f}) | {at_['stepMs']:+.0f} ({at_['stepBeats']:+.2f}) | {x['manual']} | "
                        f"{at_['hitsWithStep']}/16 vs {at_['hitsWithoutStep']}/16 ({at_['strongOnsets']}) | ") if k_ == 0 else "| | | | | | "
                L.append(head + f"{side} | {cell('T1')} | {cell('T2')} | {cell('T3')} | {cell('strong')} | {cell('kick')} | {cell('snare')} | "
                         f"{e_.get('riseOnMinusHalf', '—')} | {e_.get('chromaOnMinusHalf', '—')} | "
                         + ((x.get("reviewVerdict") or "pending") + (" (old verdict for another step)" if x.get("reviewStale") else "") if k_ == 0 else "") + " |")
    L += ["", "### G3-e bar fails (D2 and D3 agree on another phase)", ""]
    for sid, S in R["songs"].items():
        g = S.get("G3")
        if g and g["barFail"]:
            L.append(f"- **{sid}**: " + ", ".join(f"beat {b['beat']} ({b['ms'] / 1000:.0f} s) phase {b['d2Phase']} (D1 {b['d1Phase']})" for b in g["barFail"]))
    # G4
    L += ["", "## G4 — every note on a real sound", "",
          "2-of-N = % of notes with >= 2 detectors (O1, O2, O3, H) each within ±15 ms (official median = minimum, in brackets); null = the same for the "
          "chart shifted ±40 ms (discrimination); G4-a = notes with no public detector within 30 ms, count and % (official median = maximum, in brackets); "
          "all-4 = notes with none of the 4 within 30 ms; H ≤15 = held-out detector within 15 ms, % (official median); med = median |err| / signed median (ms); "
          "public = 2 of O1/O2/O3; ens ≤15 / >30 = round-1 ensemble columns (secondary). thr = C1 threshold (official median in brackets, and whether the chart "
          "would pass at it); P − null = discrimination; signed O1/O2/O3 = per-detector signed medians (C3); G4-a unappr. = listed notes not yet approved (C2); "
          "ref = the same chart in the reference pack (2-of-N % / public 2-of-3 % / G4-a %).", "",
          "| Song | diff | notes | 2-of-N % | thr (official, pass at it) | null % | P − null | G4-a n / % (official max) / unappr. | all-4 | H ≤15 % (official) | med \\|err\\| / signed | signed O1/O2/O3 | public 2-of-3 % | ref | result |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for sid, S in R["songs"].items():
        for d in DIFFS:
            g = S["G4"].get(d)
            if not g:
                continue
            hd = g.get("heldout") or {}
            rf = S.get("G4ref", {}).get(d)
            rfs = f"{rf['rule2Pct']} / {rf['publicRule2Pct']} / {rf['g4aPct']:.2f} ({rf['notes']})" if rf else "—"
            sm = "/".join(f"{v:+.1f}" if v is not None else "—" for v in (g.get("signedMedByDetector") or {}).values())
            L.append(f"| {sid} | {d} | {g['notes']} | {g['rule2Pct']} | {g['rule2Min']:g} ({g['rule2MinOfficial']:g}, {'P' if g['passOfficialMedian'] else 'F'}) | {g['rule2NullPct']} | "
                     f"{g['discriminationPt']} | {g['g4aPublic']} / {g['g4aPct']:.2f} ({g['g4aMaxPct']:g}) / {g['g4aUnapproved']} | "
                     f"{g['g4aMissing']} | {hd.get('within15', '—')} ({hd.get('officialMedianWithin15', '—')}) | {g['medAbsMs']} / {g['medMs']:+.2f} | {sm} | "
                     f"{g['publicRule2Pct']} | {rfs} | {'PASS' if g['pass'] else 'FAIL ' + ''.join(k for k, v in g['rules'].items() if not v)} |")
    # stratified figures, pooled over the songs per difficulty
    pool = {}
    for S in R["songs"].values():
        for d, g in S["G4"].items():
            for key, labs in (g.get("strata") or {}).items():
                for lab, v in labs.items():
                    P = pool.setdefault(key, {}).setdefault(lab, {}).setdefault(d, {"n": 0, "p2": 0.0, "r2": 0.0, "n30": 0.0})
                    P["n"] += v["n"]; P["p2"] += v["public2of3Pct"] * v["n"]; P["r2"] += v["rule2Pct"] * v["n"]; P["n30"] += v["none30Pct"] * v["n"]
    if pool:
        L += ["", "### G4 by note class (pooled over songs; per cell: notes · public 2-of-3 % · 2-of-N % · none within 30 ms %)", "",
              "Classes: pos = exact tick vs placed on the attack; candBand / candLabel / candFull = the builder's nearest candidate (events.npz) time band, strongest "
              "feature and full-band strength (split at 0.3, diagnostic only); kept / added = vs the reference pack's chart. Information for the fixer, never evidence.", "",
              "| class | value | " + " | ".join(DIFFS) + " |", "|---|---|" + "---|" * len(DIFFS)]
        for key, labs in pool.items():
            for lab, per in sorted(labs.items()):
                cells = []
                for d in DIFFS:
                    P = per.get(d)
                    cells.append(f"{P['n']} · {P['p2'] / P['n']:.1f} · {P['r2'] / P['n']:.1f} · {P['n30'] / P['n']:.2f}" if P and P["n"] else "—")
                L.append(f"| {key} | {lab} | " + " | ".join(cells) + " |")
    L += ["", "### G4-a notes (every note with no public detector within 30 ms: ms @ beat / lane; O1/O2/O3 nearest onset in the CSV)", "",
          "Full list with nearest onsets per detector and band: `g4a-notes.csv` next to this file.", ""]
    for sid, S in R["songs"].items():
        for d in DIFFS:
            g = S["G4"].get(d)
            if not g or not g.get("g4aNotes"):
                continue
            L += [f"<details><summary>{sid} {d}: {g['g4aPublic']} notes ({g['g4aPct']:.2f} %, official max {g['g4aMaxPct']:g} %), {g['g4aUnapproved']} not approved</summary>", "",
                  ", ".join(f"{x['ms']:.0f}@{x['beat']:g}/L{x['lane']}" + (" ✓" if x.get("approved") else "") for x in g["g4aNotes"]), "", "</details>", ""]
    allf = []
    for sid, S in R["songs"].items():
        for d in DIFFS:
            for f in S["G4"].get(d, {}).get("fails", []):
                allf.append((f["noPublic30"], -f["public15"], abs(f["errMs"]), sid, d, f))
    allf.sort(key=lambda x: (-x[0], x[1], -x[2]))
    L += ["", "### Worst notes (public detectors only: none within 30 ms first, then fewest public detectors within 15 ms)", "",
          "| Song | diff | beat | ms | lane | type | ens err ms | O1/O2/O3 ms | public ≤15 | band |", "|---|---|---|---|---|---|---|---|---|---|"]
    for *_, sid, d, f in allf[:80]:
        L.append(f"| {sid} | {d} | {f['beat']:g} | {f['ms']:.1f} | {f['lane']} | {f['type']} | {f['errMs']:+.1f} | "
                 f"{f['o1']:+.0f}/{f['o2']:+.0f}/{f['o3']:+.0f} | {f['public15']} | {f['band']} |")
    L += ["", "### Where the top chart's failures are (public list: notes per 10 s window, top 6)", ""]
    for sid, S in R["songs"].items():
        lst = S.get("listedCharts") or []
        f = S["G4"].get(lst[-1], {}).get("fails", []) if lst else []
        if not f:
            continue
        w = {}
        for x in f:
            k = int(x["ms"] // 10000) * 10
            w[k] = w.get(k, 0) + 1
        top = sorted(w.items(), key=lambda kv: -kv[1])[:6]
        bands = {}
        for x in f:
            bands[x["band"]] = bands.get(x["band"], 0) + 1
        L.append(f"- **{sid}**: " + ", ".join(f"{k}s {v}" for k, v in top) + " · bands: "
                 + ", ".join(f"{b} {n_}" for b, n_ in sorted(bands.items(), key=lambda kv: -kv[1])))
    # G5
    L += ["", "## G5 — musical sense", "",
          "nps = notes/s as validate.mjs counts it; drop = vs round 0 (count / notes/s, %; information since C8); ladder = nps ÷ previous LISTED difficulty (min ×1.15); "
          "band = personal-pack density band (its lower end is the floor; an approved end-state entry can replace it); capacity = distinct real-attack times/s "
          "(consensus onsets, min gap per difficulty) — an upper bound for a filler-free chart. ρ < 0 fails unless the chart is listed with a musical reason.", "",
          "| Song | diff | notes (r0) | nps (r0) | drop cnt/nps % | ladder | band | capacity | chords | silent | no-rhythm | ρ dens~loud | holds ok/all | result |",
          "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
    for sid, S in R["songs"].items():
        for d in DIFFS:
            g = S["G5"].get(d)
            if not g:
                continue
            band = g["npsBand"]
            L.append(f"| {sid} | {d} | {g['noteCount']} ({g.get('baseline')}) | {g['nps']:.2f} ({g.get('baselineNps') or 0:.2f}) | "
                     f"{g['dropCount'] * 100:.0f}/{g['dropNps'] * 100:.0f}{' pre-approved' if g.get('dropPreApproved') else ''} | "
                     f"{('×%.2f' % g['ladder']) if g.get('ladder') else '—'}{'' if g['ladderOk'] else ' LOW'} | {band[0]}–{band[1]}{'' if g.get('floorOk') else ' BELOW FLOOR'}{' (approved end-state)' if g.get('floorApproved') else ''}{'' if g['nps'] <= band[1] else ' above band'} | "
                     f"{g['capacityNps']} | {g['chordShare']:.2f} | {len(g['silentNotes'])} | {len(g['noRhythmNotes'])} | {g['densityLoudnessRho']}{' INV' if g['densityInverted'] else ''} | "
                     f"{g['holdsOk']}/{g['holds']} | {'PASS' if g['pass'] else 'FAIL ' + ','.join(k for k, v in g['rules'].items() if not v)} |")
    miss = {sid: S.get("missingCharts") for sid, S in R["songs"].items() if S.get("missingCharts")}
    L += ["", "Missing difficulties (not listed in song.json; reported, not failed): "
          + ("; ".join(f"{sid}: {', '.join(v)}" for sid, v in miss.items()) or "none")]
    bd = {sid: S.get("G5builder") for sid, S in R["songs"].items() if S.get("G5builder")}
    if bd:
        L += ["", "Builder density-limited flags: " + "; ".join(f"{sid}: {v}" for sid, v in bd.items())]
    st = R.get("_selftest")
    if st:
        L += selftest_md(st)
    if g6:
        L += ["", "## G6 — game checks", "", f"validate.mjs ran on the analysed pack (hash `{g6.get('validatedPackHash')}`; live pack `{g6.get('livePackHash')}`) and on the official songs. "
              f"APK-ready (C9: tsc, vitest, validate.mjs and the playcheck of this exact content): **{'YES' if g6.get('apkReady') else 'NO'}**.", ""]
        for k, v in g6.items():
            if k == "pass" or not isinstance(v, dict):
                continue
            L.append(f"- **{k}**: {yn(v.get('ok'))} {v.get('skipped', '')} {('(cached)' if v.get('cached') else '')} — " + " / ".join(str(x) for x in (v.get("tail") or [])[-3:]))
    return "\n".join(L) + "\n"


def selftest_md(st: dict) -> list[str]:
    L = ["", "## Detector validation (--selftest)", "",
         "Bias = median(detected − true) ms after the bias correction in use; MAD/p95 = spread of matched detections (±30 ms); recall = % of true events with a detection within 30 ms.", "",
         "| Test | detector | recall % | ≤15 ms % | bias ms | MAD ms | p95 ms |", "|---|---|---|---|---|---|---|"]
    for test in ("clicks_silence", "clicks_in_song"):
        for k, v in st.get(test, {}).items():
            L.append(f"| {test} | {k} | {v['recall30']} | {v['within15']} | {v['biasMs']} | {v['madMs']} | {v['p95AbsMs']} |")
    for k, v in st.get("official_agg", {}).items():
        L.append(f"| official songs (median of 9) | {k} | {v['recall30Mean']} | {v['within15Mean']} | {v['biasMsMedianOfSongs']} | {v['madMsMedian']} | {v['p95AbsMsMedian']} |")
    for k, v in st.get("trackers_official", {}).items():
        L.append(f"| official songs, beat tracker | {k} | — | — | {v['biasMs']} | {v['madMs']} | {v['p95AbsMs']} |")
    ck = st.get("clicks_dense")
    if ck and not all("two15Null" in r for r in ck.get("rows", [])):
        L += ["", "Extended click test: **omitted** — the selftest.json in use predates the round-4 fix (its mixes were stale cache files "
              "of other hosts, so its labels did not match the audio and its recall was at chance level). Re-run `--selftest-dense`."]
    elif ck:
        bad = [r for r in ck["rows"] if r["two15"] <= r["two15Null"] + 10]
        L += ["", "Extended click test: known-time hits (kick, snare, hat, tonal, soft tonal) mixed into dense pack songs at 0 / −6 / −12 dB "
              "relative to the host's drums; recall of each G4 rule with a 95 % Wilson interval; null = the 2-of-N rule with the labels moved "
              "±40 ms (chance level in that host; a recall near it means the labels do not match the audio). 'Reachable' = the 2-of-N recall "
              "at −6 dB is ≥ the G4-b threshold + 0.5 pt. Hits at −6 dB under the host's drums are harder than chart notes on the song's own "
              "attacks, so this is a pessimistic bound; the thresholds themselves come from the official charts.", "",
              "| host | level dB | clicks | ensemble ≤15 % | 2-of-N ≤15 % [CI] | null % | any ≤15 % | any ≤30 % | 2-of-N by kind |", "|---|---|---|---|---|---|---|---|---|"]
        for r in ck["rows"]:
            L.append(f"| {r['host']} | {r['levelDb']} | {r['n']} | {r['ens15']} | {r['two15']} [{r['two15Ci'][0]}–{r['two15Ci'][1]}] | {r['two15Null']} | {r['any15']} | {r['any30']} | "
                     + ", ".join(f"{k} {v}" for k, v in r["two15ByKind"].items()) + " |")
        L.append("")
        if bad:
            L.append("**Labels do not match the audio** (recall within 10 pt of the null) for " + ", ".join(f"{r['host']} {r['levelDb']} dB" for r in bad)
                     + ": the test is invalid; no reachability is claimed.")
        else:
            L.append(f"Pooled at −6 dB: 2-of-N {ck['pooled'].get('-6', {}).get('two15')} % [{ck['pooled'].get('-6', {}).get('two15Ci')}] "
                     f"(null {ck['pooled'].get('-6', {}).get('two15Null')} %) → "
                     + ", ".join(f"{d} {'reachable' if v else 'NOT reachable'}" for d, v in ck.get("reachable", {}).items()))
    ho = st.get("holds_official")
    if ho:
        L += ["", f"Hold tails on the official charts: {ho['ok']}/{ho['holds']} real tails pass; tails moved ±1/2 beat caught {ho['shiftedCaught']} ({ho['shifted']} moved)."]
    bars = st.get("bars_official")
    if bars:
        L += ["", "Bar phase on the official songs (charts start bars at beat 0): " + "; ".join(f"{k} fails {v['fail']}, mode D2/D3 {v['d2']}/{v['d3']}" for k, v in bars.items())]
    pipe = st.get("official_pipeline", {})
    if pipe:
        L += ["", "Whole pipeline on the official (known-good, exact-grid) charts — the false-failure floor of this audit (round-3 rules C1–C8; "
              "G4-a counts every note with no public detector within 30 ms as unapproved, since nobody approves official notes):", "",
              "| Official song | R0 % | G3 result | G3 med\\|err\\| / p95 ms | G4 2-of-N % / thr per chart | G4 failing rules | pass at the official median (old b) | G5 holds ok/all |",
              "|---|---|---|---|---|---|---|---|"]
        for sid, r in pipe.items():
            g4 = r["G4"]
            ds = [d for d in DIFFS if d in g4]
            L.append(f"| {sid} | {(r.get('R0') or {}).get('r0', '—')} | {'PASS' if r['G3']['pass'] else 'FAIL ' + r['G3'].get('failing', '')} | {r['G3']['medAbsErrMs']} / {r['G3']['p95AbsErrMs']} | "
                     + " ".join(f"{g4[d]['rule2Pct']}/{g4[d].get('rule2Min', '—')}" for d in ds) + " | " + " ".join(f"{d[0]}:{g4[d]['failing'] or '-'}" for d in ds) + " | "
                     + "".join(('P' if g4[d].get('passOfficialMedian') else 'F') for d in ds) + " | "
                     + " ".join(f"{r['G5'][d]['holds']}" for d in ds) + " |")
        nb = sum(1 for r in pipe.values() for g in r["G4"].values() if g.get("rules", {}).get("b"))
        nc = sum(1 for r in pipe.values() for g in r["G4"].values() if g.get("rules", {}).get("c"))
        na = sum(1 for r in pipe.values() for g in r["G4"].values() if g.get("rules", {}).get("a"))
        nt = sum(len(r["G4"]) for r in pipe.values())
        n3 = sum(1 for r in pipe.values() if r["G3"]["pass"])
        L += ["", f"Official totals: G3 {n3}/{len(pipe)} songs; G4-a {na}/{nt}, G4-b (C1) {nb}/{nt}, G4-c (C3) {nc}/{nt} charts."]
        ref = official_rule2_ref(st)
        L += ["", "Official charts (synced by construction) per difficulty, 2-of-N ≤15 ms share — median / min (charts): "
              + "; ".join(f"{d} {v['median']} / {v['min']} ({v['n']}) vs threshold {G4B_MIN[d]}" for d, v in ref.items())]
    return L


def official_ref_of(pipe: dict) -> dict:
    """Per difficulty, the medians over the official charts that the G4 thresholds are set to."""
    out = {}
    for d in DIFFS:
        rows = [r["G4"][d] for r in pipe.values() if d in r["G4"]]
        if not rows:
            continue
        out[d] = {"charts": len(rows),
                  "rule2Pct": round(float(np.median([x["rule2Pct"] for x in rows])), 3),
                  "g4aPct": round(float(np.median([x["g4aPct"] for x in rows if x.get("g4aPct") is not None])), 3) if any(x.get("g4aPct") is not None for x in rows) else None,
                  "h15": round(float(np.median([x["H"]["within15"] for x in rows if x.get("H")])), 3) if any(x.get("H") for x in rows) else None}
    return out


def official_rule2_ref(st: dict) -> dict:
    """Per difficulty, the 2-of-N share the audit measures on the official (exactly synced) charts: the audit's own floor."""
    out = {}
    for d in DIFFS:
        v = [r["G4"][d]["rule2Pct"] for r in st.get("official_pipeline", {}).values() if d in r["G4"] and r["G4"][d].get("rule2Pct") is not None]
        if v:
            out[d] = {"median": round(float(np.median(v)), 2), "min": round(float(np.min(v)), 2), "n": len(v)}
    return out


# ============================================================================ selftest


def synth_hits(times: np.ndarray, kinds: list[str], n: int, seed: int = 1, soft: bool = False) -> np.ndarray:
    """Synthetic hits starting exactly at `times` (s). soft=True gives tonal hits a slow (12 ms) attack and varied pitch."""
    rng = np.random.default_rng(seed)
    y = np.zeros(n, np.float64)
    for t0, k in zip(times, kinds):
        i = int(round(t0 * SR))
        L = int(0.25 * SR)
        tt = np.arange(L) / SR
        if k == "kick":
            f = 50 + 70 * np.exp(-tt / 0.03)
            x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.12)
        elif k == "snare":
            x = (0.6 * rng.standard_normal(L) + 0.5 * np.sin(2 * np.pi * 190 * tt)) * np.exp(-tt / 0.06)
        elif k == "hat":
            x = sps.sosfilt(sps.butter(4, 7000, "highpass", fs=SR, output="sos"), rng.standard_normal(L)) * np.exp(-tt / 0.015)
        else:  # tonal (soft piano-like)
            f0 = float(rng.choice([220, 262, 330, 392, 440, 523])) if soft else 330.0
            x = sum(np.sin(2 * np.pi * f0 * h * tt) / h for h in (1, 2, 3)) * (1 - np.exp(-tt / (0.012 if soft else 0.004))) * np.exp(-tt / 0.4)
        x = x[: max(0, min(L, n - i))]
        y[i:i + x.size] += 0.5 * x
    return y.astype(np.float32)


def eval_detect(F: dict, E: dict, truth: np.ndarray) -> dict:
    out = {}
    for name, t in (("O1", F["o1_t"]), ("O2", F["o2_t"]), ("O3", F["o3_t"]), ("ENS", E["t"])) + ((("H", F["h_t"]),) if "h_t" in F else ()):
        d = nearest(t, truth)[0] * 1000
        m = np.abs(d) <= 30
        dm = d[m]
        out[name] = {"recall30": round(float(m.mean() * 100), 1), "within15": round(float((np.abs(d) <= 15).mean() * 100), 1),
                     "biasMs": round(float(np.median(dm)), 2) if dm.size else None, "madMs": round(float(np.median(np.abs(dm - np.median(dm)))), 2) if dm.size else None,
                     "p95AbsMs": round(float(np.percentile(np.abs(dm - np.median(dm)), 95)), 2) if dm.size else None, "n": int(truth.size), "detected": int(t.size)}
    return out


def onset_features(audio: Path, cache: Path, heldout_path: str | None = None) -> dict:
    """Only the onset detectors (O1, O2, O3, held-out), cached by content; for the click tests."""
    key = sha1(audio)[:20]
    fpath = cache / f"onf-{key}-v{FEATURE_VERSION}.npz"
    y = None
    if fpath.exists():
        out = dict(np.load(fpath))
    else:
        y = mono(audio)
        out = {"duration": np.float64(y.size / SR)}
        out.update(o1_superflux(y))
        out.update(o2_energy_slope(y))
        out.update(o3_cnn(y))
        tmp = fpath.with_suffix(".tmp.npz")
        np.savez_compressed(tmp, **out)
        os.replace(tmp, fpath)
    ho = load_heldout(heldout_path)
    if ho is not None:
        hpath = cache / f"held-{key}-{ho.NAME}{ho.VERSION}.npz"
        if hpath.exists():
            h = dict(np.load(hpath))
        else:
            y = mono(audio) if y is None else y
            ht, hs = ho.detect(y)
            h = {"h_t": np.asarray(ht, float), "h_s": np.asarray(hs, np.float32)}
            np.savez_compressed(hpath, **h)
        out.update(h)
        out["h_t"] = out["h_t"] - float(getattr(ho, "BIAS_S", 0.0))
    for k, b in (("o1_t", "O1"), ("o2_t", "O2"), ("o3_t", "O3")):
        out[k] = out[k] - BIAS[b]
    return out


def _onset_job(args):
    audio, cache, heldout = args
    onset_features(Path(audio), Path(cache), heldout)
    return audio


def wilson(k: int, n: int, z: float = 1.96) -> list[float]:
    if n == 0:
        return [0.0, 0.0]
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * np.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return [round(100 * (c - h), 2), round(100 * (c + h), 2)]


def click_rules(F: dict, E: dict, truth_s: np.ndarray) -> dict:
    t = truth_s * 1000
    lists = [F[f"{m}_t"] * 1000 for m in ("o1", "o2", "o3")] + ([F["h_t"] * 1000] if "h_t" in F else [])
    A_ = np.abs(np.vstack([nearest(L_, t)[0] for L_ in lists]))
    ens = np.abs(nearest(E["t"] * 1000, t)[0])
    return {"ens15": ens <= G4_TOL_MS, "two15": (A_ <= G4_TOL_MS).sum(0) >= 2, "any15": (A_ <= G4_TOL_MS).any(0), "any30": (A_ <= G4_MISS_MS).any(0)}


DENSE_VERSION = 2  # 2: mixes cached by host content + hit times (round 4)


def dense_click_test(a, cache: Path) -> dict:
    """Known-time hits (kick, snare, hat, tonal, soft tonal) mixed into the densest pack songs at 0 / -6 / -12 dB relative to
    the host's drums (peak level at its strongest low/mid attacks), >= 400 hits per host, irregular spacing >= 250 ms."""
    import soundfile as sf

    pack = Path(a.pack)
    songs = json.loads((pack / "index.json").read_text())["songs"]
    if a.hosts:
        hosts = a.hosts
    else:  # the 3 densest songs (consensus onsets per second)
        dens = []
        for sid in songs:
            F = features(pack / sid / "audio.ogg", Path(a.cache), None)
            dens.append((ensemble(F)["t"].size / float(F["duration"]), sid))
        hosts = [sid for _, sid in sorted(dens, reverse=True)[:3]]
    kinds_all = ["kick", "snare", "hat", "tonal", "softtonal"]
    jobs, meta = [], []
    for hi_, sid in enumerate(hosts):
        ogg = pack / sid / "audio.ogg"
        y = mono(ogg).astype(np.float64)
        F = features(ogg, Path(a.cache), None)
        E = ensemble(F)
        # drum level: median peak |y| within 40 ms after the strongest 20 % consensus onsets whose low/mid band rises
        bands = band_of(F, E["t"] * 1000)
        strong = [t for t, s, b in zip(E["t"], E["s"], bands) if s >= np.percentile(E["s"], 80) and b in ("kick", "snare/voice")]
        pk = np.array([np.abs(y[int(t * SR): int(t * SR) + int(0.04 * SR)]).max() for t in strong if int(t * SR) + int(0.04 * SR) < y.size])
        drum = float(np.median(pk)) if pk.size else float(np.percentile(np.abs(y), 99.9))
        rng = np.random.default_rng(100 + hi_)
        dur = y.size / SR
        t = np.cumsum(rng.uniform(0.25, 2 * (dur - 4) / 450 - 0.25, 470)) + 2.0
        t = t[t < dur - 2][:450]
        t = np.round(t * SR) / SR
        kinds = [kinds_all[i % 5] for i in range(t.size)]
        unit = np.zeros(y.size)
        for k in kinds_all:  # each kind normalised to peak 1 separately
            sel = np.array(kinds) == k
            yk = synth_hits(t[sel], ["tonal" if k == "softtonal" else k] * int(sel.sum()), y.size, seed=hi_ + 11, soft=(k == "softtonal")).astype(np.float64)
            pkk = np.max(np.abs(yk)) if np.any(yk) else 1.0
            unit += yk / pkk
        # the cached mix is keyed by the host's audio content, the hit times and the level: a mix written for another host or
        # another hit list must never be reused (round-3 bug: names keyed only on host index + level reused mixes of an older
        # pack's hosts, so the labels did not match the audio and the recall was at chance level, ~35 %, at every level)
        mkey = hashlib.sha1(sha1(ogg).encode() + np.round(t * SR).astype(np.int64).tobytes() + str(DENSE_VERSION).encode()).hexdigest()[:16]
        for db in (0, -6, -12):
            mix = y + unit * drum * 10 ** (db / 20)
            mix *= min(1.0, 0.98 / np.max(np.abs(mix)))
            wav = cache / f"dense-{mkey}-{-db}.wav"
            if not wav.exists():
                tmp = wav.with_suffix(".tmp.wav")
                sf.write(tmp, mix.astype(np.float32), SR, subtype="FLOAT")
                os.replace(tmp, wav)
            jobs.append((str(wav), str(cache), a.heldout))
            meta.append((sid, db, t, kinds))
    with ProcessPoolExecutor(max_workers=a.jobs) as ex:
        list(ex.map(_onset_job, jobs))
    rows = []
    pooled = {}
    for (wav, _, _), (sid, db, t, kinds) in zip(jobs, meta):
        F = onset_features(Path(wav), cache, a.heldout)
        E = ensemble(F)
        r = click_rules(F, E, t)
        kinds = np.array(kinds)
        row = {"host": sid, "levelDb": db, "n": int(t.size), "detectors": 4 if "h_t" in F else 3}
        for k, v in r.items():
            row[k] = round(float(v.mean() * 100), 2)
        # alignment guard: the same rule with the labels shifted by +-40 ms (chance level in this host); recall near it means
        # the labels do not match the audio
        row["two15Null"] = round(float(np.mean([click_rules(F, E, t + sh)["two15"].mean() for sh in (-0.04, 0.04)]) * 100), 2)
        row["two15Ci"] = wilson(int(r["two15"].sum()), int(t.size))
        row["ens15Ci"] = wilson(int(r["ens15"].sum()), int(t.size))
        row["two15ByKind"] = {k: round(float(r["two15"][kinds == k].mean() * 100), 1) for k in kinds_all}
        rows.append(row)
        P = pooled.setdefault(str(db), {"n": 0, "two": 0, "ens": 0, "any15": 0, "any30": 0, "null": 0.0})
        P["n"] += int(t.size); P["two"] += int(r["two15"].sum()); P["ens"] += int(r["ens15"].sum()); P["null"] += row["two15Null"] * t.size / 100
        P["any15"] += int(r["any15"].sum()); P["any30"] += int(r["any30"].sum())
    pooled = {db: {"n": P["n"], "two15": round(100 * P["two"] / P["n"], 2), "two15Ci": wilson(P["two"], P["n"]),
                   "ens15": round(100 * P["ens"] / P["n"], 2), "any15": round(100 * P["any15"] / P["n"], 2), "any30": round(100 * P["any30"] / P["n"], 2),
                   "two15Null": round(100 * P["null"] / P["n"], 2)}
              for db, P in pooled.items()}
    m6 = pooled.get("-6", {}).get("two15", 0)
    reach = {d: bool(m6 >= G4B_MIN[d] + 0.5) for d in DIFFS}
    return {"hosts": hosts, "rows": rows, "pooled": pooled, "reachable": reach}


R0_VERSION = 1
R0_HITS = 450
R0_MARGIN_PT = 2.0  # C1: G4-b threshold per chart = min(official median, R0(song) - 2 pt); 2 pt ~ the 95 % CI half-width at n ~ 450


def _hit_track(y: np.ndarray, F: dict, E: dict, seed: int, n_hits: int = R0_HITS) -> tuple[np.ndarray, list[str], np.ndarray, float]:
    """Known-time hits for a host: times (s, on samples), kinds, the unit-level hit track, and the host's drum level."""
    kinds_all = ["kick", "snare", "hat", "tonal", "softtonal"]
    bands = band_of(F, E["t"] * 1000)
    strong = [t for t, s, b in zip(E["t"], E["s"], bands) if s >= np.percentile(E["s"], 80) and b in ("kick", "snare/voice")]
    pk = np.array([np.abs(y[int(t * SR): int(t * SR) + int(0.04 * SR)]).max() for t in strong if int(t * SR) + int(0.04 * SR) < y.size])
    drum = float(np.median(pk)) if pk.size else float(np.percentile(np.abs(y), 99.9))
    rng = np.random.default_rng(seed)
    dur = y.size / SR
    t = np.cumsum(rng.uniform(0.25, max(0.3, 2 * (dur - 4) / n_hits - 0.25), n_hits + 20)) + 2.0
    t = t[t < dur - 2][:n_hits]
    t = np.round(t * SR) / SR
    kinds = [kinds_all[i % 5] for i in range(t.size)]
    unit = np.zeros(y.size)
    for k in kinds_all:
        sel = np.array(kinds) == k
        if not sel.any():
            continue
        yk = synth_hits(t[sel], ["tonal" if k == "softtonal" else k] * int(sel.sum()), y.size, seed=seed % 1000 + 11, soft=(k == "softtonal")).astype(np.float64)
        pkk = np.max(np.abs(yk)) if np.any(yk) else 1.0
        unit += yk / pkk
    return t, kinds, unit, drum


def song_r0(audio: Path, cache: Path, heldout: str | None) -> dict:
    """C1: R0(song) = share of known-time hits mixed into THIS song at 0 dB (relative to its drums; R0_HITS hits of five kinds,
    irregular spacing >= 250 ms) that >= 2 of the detectors (O1, O2, O3, held-out) recover within 15 ms. Cached by the audio's
    content hash, so it is measured once per audio file."""
    import soundfile as sf

    key = sha1(audio)[:20]
    jpath = cache / f"r0-{key}-v{R0_VERSION}.json"
    if jpath.exists():
        return json.loads(jpath.read_text())
    y = mono(audio).astype(np.float64)
    F = features(audio, cache, None)
    E = ensemble(F)
    t, kinds, unit, drum = _hit_track(y, F, E, seed=int(key[:8], 16))
    mix = y + unit * drum
    mix *= min(1.0, 0.98 / np.max(np.abs(mix)))
    wav = cache / f"r0mix-{key}.wav"
    sf.write(wav, mix.astype(np.float32), SR, subtype="FLOAT")
    try:
        Fm = onset_features(wav, cache, heldout)
    finally:
        mkey = sha1(wav)[:20]
        wav.unlink(missing_ok=True)
    r = click_rules(Fm, ensemble(Fm), t)
    kinds = np.array(kinds)
    res = {"version": R0_VERSION, "n": int(t.size), "detectors": 4 if "h_t" in Fm else 3, "levelDb": 0,
           "r0": round(float(r["two15"].mean() * 100), 2), "r0Ci": wilson(int(r["two15"].sum()), int(t.size)),
           "ens15": round(float(r["ens15"].mean() * 100), 2), "any15": round(float(r["any15"].mean() * 100), 2),
           "byKind": {k: round(float(r["two15"][kinds == k].mean() * 100), 1) for k in sorted(set(kinds))}, "mixKey": mkey}
    jpath.write_text(json.dumps(res))
    return res


def _r0_job(args):
    audio, cache, heldout = args
    return audio, song_r0(Path(audio), Path(cache), heldout)


def load_approvals(path: str | None) -> dict:
    """Individual approvals written by the analyzer after a manual check (kept outside the repository):
    {"g4a": [{"song", "diff", "ms", "lane" (or -1 for any lane), "reason", "check"}],
     "floors": [{"song", "diff", "nps", "reason"}], "densityInverse": [{"song", "diff", "reason"}],
     "g3windows": [{"song", "t0", "verdict": "ok"|"fail", "reason", "medErr" (optional), "pattern": "flam"|"parity" (optional)}]
     (reviewer's verdict on a G3-b manual-check window; with medErr it holds only while the window's median stays within
     G3_WIN_REVIEW_TOL_MS; an "ok" with a flam/parity pattern, or a reason matching G3_PATTERN_RE, also exempts the G3-a runs
     inside the window),
     "g3edits": [{"song", "beat", "verdict": "ok"|"fail", "reason", "stepMs" (optional)}]  (reviewer's verdict on a G3-f edit point
     routed to manual review; with stepMs it holds only while the map's step there stays within G3_EDIT_STEP_TOL_MS)}.
    A G4-a approval matches a note at the same rounded ms and lane, so a moved note needs a new check."""
    out = {"g4a": {}, "song": {}, "g3": {}, "g3edits": {}, "count": 0}
    if not path or not Path(path).exists():
        return out
    d = json.loads(Path(path).read_text())
    for x in d.get("g4a", []):
        out["g4a"].setdefault((x["song"], x["diff"]), set()).add((round(float(x["ms"])), int(x.get("lane", -1))))
        out["count"] += 1
    for x in d.get("g3windows", []):
        out["g3"].setdefault(x["song"], []).append(x)
        out["count"] += 1
    for x in d.get("g3edits", []) + d.get("g3glitches", []):  # "g3glitches" = the reviewer's name for the same list (round-3 review M4)
        out["g3edits"].setdefault(x["song"], []).append(x)
        out["count"] += 1
    for key in ("floors", "densityInverse"):
        for x in d.get(key, []):
            out["song"].setdefault(x["song"], {}).setdefault(key, {})[x["diff"]] = x
            out["count"] += 1
    return out


def g4b_threshold(diff: str, r0: dict | None) -> float:
    """C1: per chart, min(official median for the difficulty, R0(song) - 2 pt); the official median alone when R0 is unknown."""
    if not r0 or r0.get("r0") is None:
        return G4B_MIN[diff]
    return round(min(G4B_MIN[diff], r0["r0"] - R0_MARGIN_PT), 3)


def selftest(a) -> dict:
    cache = Path(a.cache) / "selftest"
    cache.mkdir(parents=True, exist_ok=True)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(7)
    res = {}
    # 1) clicks over silence: irregular spacing 120-480 ms, four kinds, sample-exact times (some at fractional samples)
    n = int(60 * SR)
    t = np.cumsum(rng.uniform(0.12, 0.48, 200)) + 1.0
    t = t[t < 58]
    kinds = [["kick", "snare", "hat", "tonal"][i % 4] for i in range(t.size)]
    y = synth_hits(t, kinds, n)
    import soundfile as sf

    wav = cache / "clicks.wav"
    sf.write(wav, y, SR, subtype="FLOAT")
    F = features(wav, cache, a.heldout)
    E = ensemble(F)
    res["clicks_silence"] = eval_detect(F, E, np.round(t * SR) / SR)
    res["clicks_silence_by_kind"] = {k: eval_detect(F, E, np.round(t[np.array(kinds) == k] * SR) / SR) for k in ("kick", "snare", "hat", "tonal")}
    # 2) the same clicks mixed into a real song (from the pack) at a level comparable to the drums
    songs = json.loads((Path(a.pack) / "index.json").read_text())["songs"]
    host = Path(a.pack) / songs[min(len(songs) - 1, 3)] / "audio.ogg"
    ys = mono(host)[: n]
    ymix = (0.7 * ys + 0.8 * y[: ys.size]).astype(np.float32)
    wav2 = cache / "clicks_song.wav"
    sf.write(wav2, ymix, SR, subtype="FLOAT")
    F2 = features(wav2, cache, a.heldout)
    E2 = ensemble(F2)
    res["clicks_in_song"] = eval_detect(F2, E2, np.round(t * SR) / SR)
    res["clicks_in_song_by_kind"] = {k: eval_detect(F2, E2, np.round(t[np.array(kinds) == k] * SR) / SR) for k in ("kick", "snare", "hat", "tonal")}
    # 3) official songs (synthesized; note and beat times sample-exact): detector bias / precision, G4 metric on known-good charts,
    #    beat tracker bias
    off = []
    trk = {k: [] for k in ("t1", "t2", "t3")}
    for sid in json.loads((OFFICIAL / "index.json").read_text())["songs"]:
        meta = json.loads((OFFICIAL / sid / "song.json").read_text())
        F3 = features(OFFICIAL / sid / meta["audio"], cache, a.heldout)
        E3 = ensemble(F3)
        c = json.loads((OFFICIAL / sid / meta["charts"][-1]["file"]).read_text())
        nt = np.unique(py_beat_ms(c["timing"], [x["beat"] for x in c["notes"]])) / 1000
        ev = eval_detect(F3, E3, nt)
        d = -nearest(E3["t"], nt)[0] * 1000
        nulls = [float(np.mean(np.abs(nearest(E3["t"] * 1000, nt * 1000 + sh)[0]) <= 15) * 100) for sh in (-40, 40)]
        ev["G4_metric"] = {"within15": round(float((np.abs(d) <= 15).mean() * 100), 2), "medAbsMs": round(float(np.median(np.abs(d))), 2),
                           "over30": int((np.abs(d) > 30).sum()), "notes": int(nt.size), "null": round(float(np.mean(nulls)), 1)}
        lastb = int(max(x["beat"] for x in c["notes"]))
        gb = py_beat_ms(c["timing"], np.arange(0, lastb + 1)) / 1000
        for k in trk:
            dd = nearest(F3[k], gb)[0] * 1000
            trk[k].append(dd[np.abs(dd) <= 40])
        off.append((sid, ev))
    res["official"] = {sid: ev for sid, ev in off}
    agg = {}
    for name in ("O1", "O2", "O3", "ENS", "H"):
        v = [ev[name] for _, ev in off if name in ev]
        if v:
            agg[name] = {"biasMsMedianOfSongs": round(float(np.median([x["biasMs"] for x in v if x["biasMs"] is not None])), 2),
                         "madMsMedian": round(float(np.median([x["madMs"] for x in v if x["madMs"] is not None])), 2),
                         "p95AbsMsMedian": round(float(np.median([x["p95AbsMs"] for x in v if x["p95AbsMs"] is not None])), 2),
                         "recall30Mean": round(float(np.mean([x["recall30"] for x in v])), 1), "within15Mean": round(float(np.mean([x["within15"] for x in v])), 1)}
    res["official_agg"] = agg
    res["trackers_official"] = {k: {"biasMs": round(float(np.median(np.concatenate(v))), 2), "madMs": round(float(np.median(np.abs(np.concatenate(v) - np.median(np.concatenate(v))))), 2),
                                    "p95AbsMs": round(float(np.percentile(np.abs(np.concatenate(v) - np.median(np.concatenate(v))), 95)), 2),
                                    "beatsMatched": int(np.concatenate(v).size)} for k, v in trk.items()}
    # 4) the whole G3/G4/G5 pipeline on the official charts (known-good: synthesized audio, exact grid)
    nfile = cache / "notes-official.json"
    run(["node", str(HERE / "audit-helper.mjs"), "notes", str(OFFICIAL), str(nfile), str(cache)])
    NJo = json.loads(nfile.read_text())
    pipe = {}
    bars_off = {}
    hold_n, hold_ok, shifted = 0, 0, []
    for sid, song in NJo["songs"].items():
        meta = json.loads((OFFICIAL / sid / "song.json").read_text())
        F3 = features(OFFICIAL / sid / meta["audio"], cache, a.heldout)
        E3 = ensemble(F3)
        diffs = [d for d in DIFFS if d in song["charts"] and "notes" in song["charts"][d]]
        top = song["charts"][diffs[-1]]
        allt = [n[4] for d in diffs for n in song["charts"][d]["notes"]]
        X3 = extra_features(OFFICIAL / sid / meta["audio"], cache)
        g3 = g3_grid(F3, E3, top, min(allt), max(allt), X3, others=[song["charts"][d] for d in diffs[:-1]])
        r0 = song_r0(OFFICIAL / sid / meta["audio"], cache, a.heldout)
        row = {"R0": r0, "G3": {k: g3[k] for k in ("pass", "rules", "medAbsErrMs", "p95AbsErrMs", "beatsInRuns", "isolatedFrac", "agreed", "beats", "refined", "overSplit",
                                         "windowsFail", "windowsManualPending", "windowsToInspect", "barModePhase", "noPulseWindows", "gridLateByDetectorMs", "gridLateHeldoutSign", "globalOffset")},
               "G3phase": len(g3["phaseErrorWindows"]), "G3bar": [len(g3["barFail"]), len(g3["barSuspect"])], "G4": {}, "G5": {}}
        row["G3"]["failing"] = "".join(k for k, v in g3["rules"].items() if not v)
        bars_off[sid] = {"fail": len(g3["barFail"]), "d2": g3["barModePhase"]["d2"], "d3": g3["barModePhase"]["d3"], "d1": g3["barModePhase"]["d1"]}
        for d in diffs:
            g4 = g4_notes(F3, E3, song["charts"][d], d, r0=r0)
            g4.pop("_private", None)
            row["G4"][d] = {k: g4.get(k) for k in ("notes", "rule2Pct", "rule2NullPct", "g4aMissing", "g4aPublic", "g4aPct", "medAbsMs", "medMs", "offTick", "publicRule2Pct",
                                                   "within15", "over30", "nullWithin15", "pass", "rules", "rule2Min", "rule2MinOfficial", "passOfficialMedian",
                                                   "discriminationPt", "signedMedByDetector", "signedFail", "g4aUnapproved", "g4aWithinOfficialMax")}
            row["G4"][d]["failing"] = "".join(k for k, v in g4["rules"].items() if not v)
            row["G4"][d]["H"] = g4.get("heldout")
            g5 = g5_music(F3, E3, song["charts"][d], d, X3)
            sh = g5.pop("_shiftedTailsOk")
            hold_n += g5["holds"]; hold_ok += g5["holdsOk"]; shifted += sh
            row["G5"][d] = {"silent": len(g5["silentNotes"]), "noRhythm": len(g5["noRhythmNotes"]), "rho": g5["densityLoudnessRho"],
                            "holds": f"{g5['holdsOk']}/{g5['holds']}", "nps": g5["nps"]}
        pipe[sid] = row
    res["official_pipeline"] = pipe
    res["official_ref"] = official_ref_of(pipe)
    res["holds_official"] = {"holds": hold_n, "ok": hold_ok, "shifted": len(shifted),
                             "shiftedCaught": round(float(1 - np.mean(shifted)), 3) if shifted else None}
    res["bars_official"] = bars_off
    # 5) known-time hits in dense pack songs, three levels (G4-b reachability)
    res["clicks_dense"] = dense_click_test(a, cache)
    res["bias_in_use"] = BIAS
    (out / "selftest.json").write_text(json.dumps(strip(res), indent=1))
    return res


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pack", default=str(PACK))
    ap.add_argument("--out", required=True)
    ap.add_argument("--cache", default=os.environ.get("NOTEX_AUDIT_CACHE", str(Path(os.environ.get("TMPDIR", "/tmp")) / "notex-audit")))
    ap.add_argument("--work", help="builder work dir (entries.json, <id>/transcode.json) for the source comparison")
    ap.add_argument("--src", help="folder of the source audio files (default: the paths in entries.json)")
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--skip", nargs="*", help="g1 and/or g6")
    ap.add_argument("--playcheck", action="store_true", help="run the slow real-game autoplay check (cached per pack hash)")
    ap.add_argument("--par", type=int, default=4)
    ap.add_argument("--heldout", default=os.environ.get("NOTEX_AUDIT_HELDOUT"))
    ap.add_argument("--baseline")
    ap.add_argument("--notes", help="markdown file with the analyst's notes, inserted into analysis.md after the summary")
    ap.add_argument("--jobs", type=int, default=3)
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--hosts", nargs="*", help="pack songs for the dense click test (default: the 3 densest)")
    ap.add_argument("--approvals", help="JSON file of individual approvals after manual checks (G4-a notes, floors, density)")
    ap.add_argument("--ref-pack", help="reference pack (e.g. the previous round): G4 column per chart and kept/added note classes")
    ap.add_argument("--selftest-json", help="selftest.json to summarise in the report (default <out>/selftest.json)")
    ap.add_argument("--selftest-dense", action="store_true",
                    help="run only the extended click test (dense hosts, --hosts) and write <out>/selftest.json = --selftest-json with clicks_dense replaced")
    a = ap.parse_args(argv)
    if a.selftest_dense:
        cache = Path(a.cache) / "selftest"
        cache.mkdir(parents=True, exist_ok=True)
        out = Path(a.out)
        out.mkdir(parents=True, exist_ok=True)
        base = json.loads(Path(a.selftest_json).read_text()) if a.selftest_json else {}
        base["clicks_dense"] = strip(dense_click_test(a, cache))
        (out / "selftest.json").write_text(json.dumps(strip(base), indent=1))
        for r in base["clicks_dense"]["rows"]:
            print(f"{r['host']:<28} {r['levelDb']:>4} dB  n {r['n']}  2-of-N {r['two15']} % {r['two15Ci']}  null {r['two15Null']} %  ens {r['ens15']}  by kind {r['two15ByKind']}")
        print(json.dumps(base["clicks_dense"]["pooled"]), json.dumps(base["clicks_dense"]["reachable"]))
        return 0
    if a.selftest:
        r = selftest(a)
        print(json.dumps(strip({k: r[k] for k in ("clicks_silence", "clicks_in_song", "official_agg", "trackers_official", "holds_official", "bars_official")}), indent=1))
        print(json.dumps(strip(r["clicks_dense"]["pooled"]), indent=1), json.dumps(r["clicks_dense"]["reachable"]))
        return 0
    audit(a)
    return 0


if __name__ == "__main__":
    sys.exit(main())
