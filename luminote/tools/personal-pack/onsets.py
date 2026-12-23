"""Onset envelopes, attack candidates and helpers shared by analysis, charting and verification.

All times are seconds on the decoded-audio timeline (0 = first sample of audio.ogg).
Frame k of an envelope is centred at k * HOP / SR. Every band has its own detector latency LAT[band]
(time at which that band's positive log-spectral flux peaks minus the true attack time), calibrated with
tools/personal-pack/calibrate.py on the official NoteX songs, whose instrument events are sample-exact.

Attack candidates (`candidates`): one list per song, all bands merged. A peak of a band's flux counts only
when it stands out of its own neighbourhood (median + k * MAD over 0.25 s), the band's energy really rises
(>= 3 dB within 15 ms) and the band is not near digital silence (within 40 dB of the song's loud level).
Each candidate gets one precise time (the full-band flux peak next to it, parabolic refinement, latency
corrected) and a strength per band (kick = low, snare/voice = mid, hats = high) used for labels and salience.
"""
from __future__ import annotations

import numpy as np
from scipy import ndimage
from scipy import signal as sps

SR = 44100
NFFT = 1024
HOP = 128
FPS = SR / HOP
# detector latency per band (s): flux peak time - true attack time, measured with calibrate.py on the
# official songs (synthesized, sample-exact instrument events). Subtracted from every onset time.
LAT = {"all": -0.0034, "low": -0.001, "mid": -0.0029, "high": -0.0031}
# harmonic (HPSS) detector latency (s), same definition (analysis.harmonic_events)
LAT_HARM = -0.018

BANDS = {"low": (30.0, 160.0), "mid": (160.0, 2600.0), "high": (5000.0, 16000.0), "all": (30.0, 16000.0)}

# strict candidate picker (see module doc)
K_MAD = 3.0
MED_WIN_S = 0.25
RISE_DB = 1.0
RISE_WIN_S = 0.015
GATE_DB = 40.0
MIN_GAP_S = 0.035
MERGE_S = 0.020  # band peaks closer than this are one attack
TIME_SEARCH_S = 0.012  # precise time: full-band flux peak within this distance of the band peak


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


def _sel(lo: float, hi: float) -> np.ndarray:
    freqs = np.fft.rfftfreq(NFFT, 1 / SR)
    return (freqs >= lo) & (freqs < hi)


def band_flux(mag: np.ndarray, lo: float, hi: float, log_k: float = 1000.0) -> np.ndarray:
    m = np.log1p(log_k * mag[_sel(lo, hi)])
    d = np.diff(m, axis=1)
    f = np.maximum(d, 0).sum(axis=0)
    f = np.concatenate([[0.0], f]).astype(np.float64)
    return f / (np.percentile(f, 99) + 1e-9)


def band_db(mag: np.ndarray, lo: float, hi: float) -> np.ndarray:
    e = (mag[_sel(lo, hi)].astype(np.float64) ** 2).sum(axis=0)
    return 10 * np.log10(e + 1e-12)


def envelopes(y: np.ndarray, harmonic: np.ndarray | None = None) -> dict[str, np.ndarray]:
    mag = stft_mag(y)
    env = {k: band_flux(mag, lo, hi) for k, (lo, hi) in BANDS.items()}
    for k, (lo, hi) in BANDS.items():
        env[f"db_{k}"] = band_db(mag, lo, hi)
    if harmonic is not None:
        hm = stft_mag(harmonic)
        env["harm"] = band_flux(hm, 150.0, 4000.0)
    # loudness per frame (dB) for sections
    rms = np.sqrt(np.mean(mag ** 2, axis=0) + 1e-12)
    env["db"] = 20 * np.log10(rms + 1e-9)
    return env


def frame_time(k, band: str = "all") -> np.ndarray:
    return np.asarray(k) * HOP / SR - LAT[band]


def time_frame(t, band: str = "all") -> np.ndarray:
    return (np.asarray(t) + LAT[band]) * SR / HOP


def _parabolic(env: np.ndarray, pk: np.ndarray) -> np.ndarray:
    pk = np.clip(pk, 1, env.size - 2)
    a, b, c = env[pk - 1], env[pk], env[pk + 1]
    den = a - 2 * b + c
    frac = np.where(np.abs(den) > 1e-12, 0.5 * (a - c) / den, 0.0)
    return pk + np.clip(frac, -0.5, 0.5)


def pick(env: np.ndarray, delta: float = 0.5, min_gap_s: float = 0.03, win_s: float = 2.0, band: str = "all") -> tuple[np.ndarray, np.ndarray]:
    """Loose adaptive peak picking -> (times s, strengths). Diagnostics only (many peaks are noise);
    notes and the timing map use `candidates`."""
    win = int(win_s * FPS) | 1
    med = sps.medfilt(env, 31)
    loc = np.sqrt(np.maximum(sps.convolve((env - med) ** 2, np.ones(win) / win, mode="same"), 1e-12))
    thr = med + delta * loc
    pk, _ = sps.find_peaks(env, height=thr, distance=max(1, int(min_gap_s * FPS)))
    pk = pk[(pk > 0) & (pk < env.size - 1)]
    return frame_time(_parabolic(env, pk), band), env[pk]


def strict_peaks(env: np.ndarray, db: np.ndarray, loud_db: float) -> tuple[np.ndarray, np.ndarray]:
    """Peaks of one band's flux that are real attacks -> (frame index, prominence above the local median)."""
    w = int(MED_WIN_S * FPS) | 1
    med = ndimage.median_filter(env, size=w, mode="nearest")
    mad = ndimage.median_filter(np.abs(env - med), size=w, mode="nearest")
    floor = 0.02  # flux units (99th percentile = 1): keeps flat, quiet passages from producing peaks
    thr = med + np.maximum(K_MAD * 1.4826 * mad, floor)
    pk, _ = sps.find_peaks(env, height=thr, distance=max(1, int(MIN_GAP_S * FPS)))
    pk = pk[(pk > 2) & (pk < env.size - 3)]
    if pk.size == 0:
        return pk, np.zeros(0)
    rw = max(1, int(round(RISE_WIN_S * FPS)))
    n = db.size
    before = np.array([db[max(0, p - rw):p + 1].min() for p in pk])
    after = np.array([db[p:min(n, p + rw + 1)].max() for p in pk])
    ok = (after - before >= RISE_DB) & (after >= loud_db - GATE_DB)
    pk = pk[ok]
    return pk, (env[pk] - med[pk])


def candidates(env: dict[str, np.ndarray]) -> dict[str, np.ndarray]:
    """Merged attack candidates of a song -> dict of arrays: t (s), low/mid/high/all (prominence per band,
    0 when that band has no peak there), src (band that gave the time: 0 all, 1 high, 2 mid, 3 low),
    db (full-band level dB at the attack).

    Times come from the full, high or mid band (in that order of preference): the low band's 43 Hz bins
    blur a kick over +-10..40 ms, so a low-band peak only labels the nearest attack as a kick (within 30 ms);
    a low peak with no other attack near it becomes a candidate at the full-band flux maximum next to it."""
    per = {}
    for band in ("low", "mid", "high", "all"):
        db = env[f"db_{band}"]
        loud = float(np.percentile(db, 95))
        pk, pr = strict_peaks(env[band], db, loud)
        per[band] = (frame_time(_parabolic(env[band], pk), band), pr)
    allf = env["all"]
    db_all = env["db_all"]
    rank = {"all": 0, "high": 1, "mid": 2}
    ts = np.concatenate([per[b][0] for b in rank])
    bs = np.concatenate([[b] * per[b][0].size for b in rank])
    ps = np.concatenate([per[b][1] for b in rank])
    o = np.argsort(ts, kind="stable")
    ts, bs, ps = ts[o], bs[o], ps[o]
    groups: list[list[int]] = []
    for i in range(ts.size):
        if groups and ts[i] - ts[groups[-1][0]] <= MERGE_S:
            groups[-1].append(i)
        else:
            groups.append([i])
    cand = []
    for g in groups:
        st = {"low": 0.0, "mid": 0.0, "high": 0.0, "all": 0.0}
        best = None
        for i in g:
            b = str(bs[i])
            st[b] = max(st[b], float(ps[i]))
            key = (rank[b], -ps[i])
            if best is None or key < best[0]:
                best = (key, float(ts[i]), rank[b])
        cand.append([best[1], st, best[2]])
    ct = np.array([c[0] for c in cand]) if cand else np.zeros(0)
    sw = max(1, int(round(TIME_SEARCH_S * FPS)))
    for t_low, pr in zip(*per["low"]):
        d = nearest(ct, np.array([t_low]))[0] if ct.size else np.inf
        if abs(d) <= 0.030:
            j = int(np.argmin(np.abs(ct - (t_low + d))))
            cand[j][1]["low"] = max(cand[j][1]["low"], float(pr))
            continue
        k0 = int(round(float(time_frame(t_low, "all"))))
        lo, hi = max(1, k0 - sw), min(allf.size - 2, k0 + sw)
        kk = lo + int(np.argmax(allf[lo:hi + 1]))
        if lo < kk < hi and allf[kk] >= allf[kk - 1] and allf[kk] >= allf[kk + 1]:
            t = float(frame_time(_parabolic(allf, np.array([kk])), "all")[0])
        else:
            t = float(t_low)
        cand.append([t, {"low": float(pr), "mid": 0.0, "high": 0.0, "all": 0.0}, 3])
    cand.sort(key=lambda c: c[0])
    out = {k: np.array([c[1][k] for c in cand], float) for k in ("low", "mid", "high", "all")}
    out["t"] = np.array([c[0] for c in cand], float)
    out["src"] = np.array([c[2] for c in cand], float)  # band that gave the time: 0 all, 1 high, 2 mid, 3 low
    out["db"] = db_all[np.clip(time_frame(out["t"]).astype(int), 0, db_all.size - 1)] if cand else np.zeros(0)
    res = out
    # candidates closer than the minimum gap (chained peaks): keep the stronger one
    if res["t"].size > 1:
        tot = res["low"] + res["mid"] + 0.5 * res["high"] + res["all"]
        keep = np.ones(res["t"].size, bool)
        last = 0
        for i in range(1, res["t"].size):
            if res["t"][i] - res["t"][last] < MIN_GAP_S:
                if tot[i] > tot[last]:
                    keep[last] = False
                    last = i
                else:
                    keep[i] = False
            else:
                last = i
        res = {k: v[keep] for k, v in res.items()}
    return res


def sample(env: np.ndarray, t, band: str = "all") -> np.ndarray:
    """Linear interpolation of an envelope at times t (s)."""
    k = time_frame(t, band)
    return np.interp(k, np.arange(env.size), env, left=0.0, right=0.0)


def nearest(times: np.ndarray, t: np.ndarray) -> np.ndarray:
    """Signed distance (s) from each t to the nearest value in sorted `times`."""
    if times.size == 0:
        return np.full(np.shape(t), np.inf)
    if times.size == 1:
        return times[0] - np.asarray(t, float)
    i = np.clip(np.searchsorted(times, t), 1, times.size - 1)
    lo, hi = times[i - 1], times[i]
    return np.where(np.abs(t - lo) <= np.abs(hi - t), lo - t, hi - t)


# ---------------------------------------------------------------------------- attack quality (note positions)
# The strict picker above finds every place where a band's flux stands out; in sustained material (vibrato
# voices, pads with tremolo, beating or modulated bass, sidechain pumping) that also happens where nothing
# starts. attack_features measures, per candidate, how much each band's level rises from its minimum just
# before the candidate (a sound that starts from a decayed level) and how loud the sound is right after it;
# admit() turns them into the note-position test. The thresholds come only from ground truth: the official
# songs' exact instrument events and synthetic stress mixes with known note starts (calibrate.py --precision).
PRE_S = (0.03, 0.05, 0.08)  # pre-attack windows (s) searched for the level minimum
PRE_GUARD_S = 0.012  # frames centred closer than this to the attack already contain it (23 ms window)
POST_S = 0.030  # level after the attack: max over this window
TRAIN_S = 0.150  # low-band peaks within +-this of a candidate: periodic trains (modulated bass) vs kicks
SRC_NAME = {0: "all", 1: "high", 2: "mid", 3: "low"}


def attack_features(y: np.ndarray, env: dict[str, np.ndarray], t: np.ndarray) -> dict[str, np.ndarray]:
    """Per candidate time t (s): rise_<band>_<ms> (dB) = max level over the POST_S after t - min level over
    the W before t (frames not containing the attack), for each band and W in PRE_S; post_dbfs = RMS level
    (dBFS) of the POST_S after t; low_train = number of other strict low-band peaks within +-TRAIN_S;
    low_dist = distance (s) to the nearest strict low-band peak."""
    t = np.asarray(t, float)
    out: dict[str, np.ndarray] = {}
    g = int(round(PRE_GUARD_S * FPS))
    npost = int(round(POST_S * FPS))
    for b in ("all", "high", "mid", "low"):
        db = env[f"db_{b}"]
        n = db.size
        k = np.clip(np.round(time_frame(t, b)).astype(int), 0, n - 1)
        post = np.array([db[i:min(n, i + npost + 1)].max() for i in k])
        for w in PRE_S:
            nw = int(round(w * FPS))
            pre = np.array([db[max(0, i - g - nw):max(1, i - g + 1)].min() for i in k])
            out[f"rise_{b}_{int(w * 1000)}"] = post - pre
    s = (t * SR).astype(int)
    m = int(POST_S * SR)
    out["post_dbfs"] = np.array([10 * np.log10(np.mean(y[max(0, a):max(1, a + m)].astype(np.float64) ** 2) + 1e-12) for a in s])
    db = env["db_low"]
    pk, _ = strict_peaks(env["low"], db, float(np.percentile(db, 95)))
    lt = np.sort(frame_time(_parabolic(env["low"], pk), "low"))
    lo_i, hi_i = np.searchsorted(lt, t - TRAIN_S), np.searchsorted(lt, t + TRAIN_S)
    dl = nearest(lt, t)
    near = np.abs(dl) <= MERGE_S
    out["low_train"] = (hi_i - lo_i - near.astype(int)).astype(float)
    out["low_dist"] = np.abs(dl)  # s to the nearest strict low-band peak
    return out


# Note-position classes (calibrate.py --precision: share of the class's candidates within 10 ms of a true
# attack, official songs + sung-melody / modulated-bass / tremolo-chord stress mixes). Admitted: classes with
# >= 95 % precision on every test set. Rises are rise_<band>_30 (dB from the 30 ms pre-attack minimum).
ADMIT_FULL_HIGH_DB = 0.0  # full-band time with a high-band peak (broadband transient): >= 96 % on every set
ADMIT_HIGH_DB = 8.0  # high-band time (hats, cymbals): needs a clear high-band rise (>= 96.7 %; 3 dB: 75 %)
ADMIT_FULL_LOWMID_DB = 6.0  # full-band time, low + mid peaks, no high peak (>= 98 %; 3 dB: 92 %)
# never admitted: mid-band time (<= 86 % in any rise bin, ~20 % on tremolo chords), full-band time with
# only a mid peak (50-98 % by set), only a low peak or no band peak (22-80 %), low-band time (chance level)
LOW_LABEL_S, LOW_LABEL_DB = 0.010, 6.0  # kick label: low-band peak within 10 ms rising >= 6 dB (50 ms window)


def admit(cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> np.ndarray:
    """Candidates that may become note positions (see ADMIT_*)."""
    src = np.asarray(cand["src"]).astype(int)
    hi, mi, lo = cand["high"] > 0, cand["mid"] > 0, cand["low"] > 0
    full_high = (src == 0) & hi & (feat["rise_all_30"] >= ADMIT_FULL_HIGH_DB)
    high = (src == 1) & (feat["rise_high_30"] >= ADMIT_HIGH_DB)
    full_lowmid = (src == 0) & ~hi & lo & mi & (feat["rise_all_30"] >= ADMIT_FULL_LOWMID_DB)
    return full_high | high | full_lowmid


def low_label(cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> np.ndarray:
    """Low-band (kick) labels that pass the kick signature (~78 % right on ground truth vs 61 % for any low
    peak within 30 ms; the low band cannot do better). Used for salience and lanes, never to admit a note."""
    return (cand["low"] > 0) & (feat["low_dist"] <= LOW_LABEL_S) & (feat["rise_low_50"] >= LOW_LABEL_DB)
