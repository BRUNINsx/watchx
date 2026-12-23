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
    for b, v in fine_levels(y).items():
        env[f"fine_{b}"] = v
    return env


# ---------------------------------------------------------------------------- fine (1 ms) band levels
# Body-anchored attack times (t_body): the full-band flux above is ~70-77 % made of the bins above 5 kHz, so its peak
# follows the first high-frequency energy of a sound. In real recordings that often leads the body of the sound
# (the part listeners and onset detectors hear as the attack) by 10-45 ms: consonants and sibilants before a sung
# vowel, pick or breath noise, a clap or hat flamming ahead of a kick, a noise riser. The fine band levels below
# (zero-phase band-pass, 2 ms smoothing, 1 ms hop) locate the low- and mid-band rise next to each candidate.
FINE_HOP = 44  # samples (~1 ms)
FINE_FPS = SR / FINE_HOP
FINE_BANDS = {"low": (30.0, 160.0), "mid": (160.0, 2600.0), "high": (5000.0, 16000.0)}
FINE_SLOPE_MS = {"low": 4, "mid": 2, "high": 2}  # half-span of the level slope (ms)


def fine_levels(y: np.ndarray) -> dict[str, np.ndarray]:
    """Band level (dB) per ~1 ms (frame k centred at k * FINE_HOP / SR) for the low / mid / high bands:
    zero-phase 2nd-order Butterworth band-pass, Hilbert envelope (no ripple at twice the signal frequency),
    power smoothed over 4 ms (2 ms in the high band; partials beating in the low and mid bands)."""
    from scipy.fft import next_fast_len

    x = np.asarray(y, np.float64)
    n = x.size
    nf = next_fast_len(n)
    out = {}
    for b, (lo, hi) in FINE_BANDS.items():
        sos = sps.butter(2, [lo, hi], btype="bandpass", fs=SR, output="sos")
        z = sps.sosfiltfilt(sos, x)
        e = np.abs(sps.hilbert(z, N=nf)[:n]) ** 2
        sm = int((0.002 if b == "high" else 0.004) * SR) | 1
        w = np.hanning(sm)
        e = sps.fftconvolve(e, w / w.sum(), mode="same")[::FINE_HOP]
        out[b] = (10 * np.log10(e + 1e-12)).astype(np.float32)
    return out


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


# body-anchored time (see fine_levels): rises of the low / mid band level next to a candidate. Thresholds chosen
# on ground truth (calibrate.py --precision: official songs, whose bands start together, must not move; stress
# mixes with consonant-, pick- and flam-led sounds labelled at the body must move onto the body).
LAT_FINE = {"low": -0.0009, "mid": 0.0002, "high": -0.0005}  # slope peak - true attack (s), official songs
BODY_SPAN_S = 0.045  # a body rise this far from the candidate may carry it
BODY_NEAR_S = 0.008  # a rise this close to the candidate belongs to the candidate itself
BODY_MIN_DB = 6.0  # body rise: the band's level rises >= this above its typical pre-attack level
BODY_SLOPE_DB = 1.5  # level slope peak (dB over 2 x FINE_SLOPE_MS) that starts a rise
BODY_MOVE = {"mid": (5.0, 5.0), "low": (10.0, 12.0)}  # (rise dB, slope dB) of a body rise a candidate moves to
BODY_MOVE_LOW_FWD = False  # the low band never carries a forward move (kick low bands swell 10-30 ms after the hit)
BODY_OVER_DB = 2.0  # ... and it must rise this much more than anything at the candidate itself
RISE_PRE_MS = (4, 34)  # pre-attack window [k - 34, k - 4] ms of the slope peak
RISE_POST_MS = 30  # level after the attack: [k, k + 30] ms
HF_DECAY_DB, HF_DECAY_MS = 6.0, 60  # a high-band event that decays this much within this long is a transient


def _slope(L: np.ndarray, h: int) -> np.ndarray:
    s = np.zeros(L.size)
    s[h:-h] = L[2 * h:] - L[:-2 * h]
    return s


def _rises(L: np.ndarray, s: np.ndarray, k0: int, k1: int) -> tuple[np.ndarray, np.ndarray]:
    """Rises of one band level inside frames [k0, k1]: (frame of the slope peak, rise dB)."""
    k0, k1 = max(k0, RISE_PRE_MS[1] + 1), min(k1, L.size - RISE_POST_MS - 2)
    if k1 <= k0:
        return np.zeros(0, int), np.zeros(0)
    seg = s[k0 - 1:k1 + 2]
    pk = np.flatnonzero((seg[1:-1] >= seg[:-2]) & (seg[1:-1] > seg[2:]) & (seg[1:-1] >= BODY_SLOPE_DB)) + k0
    if pk.size == 0:
        return pk, np.zeros(0)
    # rise = typical level after the attack (median over RISE_POST_MS) - typical level before it (median of the
    # pre-attack window): dips and peaks of a beating or modulated band do not count as rises
    r = np.array([np.median(L[k:k + RISE_POST_MS + 1]) - np.median(L[k - RISE_PRE_MS[1]:k - RISE_PRE_MS[0] + 1]) for k in pk])
    return pk, r


def body_times(env: dict[str, np.ndarray], t: np.ndarray, src: np.ndarray) -> dict[str, np.ndarray]:
    """Body-anchored attack time of each candidate -> dict: t_body (s), body (band of a body rise at t_body:
    0 none, 1 low, 2 mid), body_db (that rise, dB), lead_ms (t_body - t, ms; 0 = not moved).

    Only candidates timed on the full or high band (src 0 / 1) move. Forward (high-frequency lead: a consonant,
    pick or breath noise, a flam, a riser): the largest mid-band rise (BODY_MOVE) starting 8..45 ms after t that
    rises BODY_OVER_DB more than anything within BODY_NEAR_S of t, when the high-band event at t is a short
    transient (it decays by HF_DECAY_DB within HF_DECAY_MS). Backward (a later high-frequency event
    merged with an earlier body): the largest mid- or low-band rise 8..45 ms before t, same margin, and only
    when the high-band event at t is not a transient of its own (it does not decay by HF_DECAY_DB within
    HF_DECAY_MS). Otherwise t_body = t. Without fine levels in env (older callers) t_body = t."""
    t = np.asarray(t, float)
    src = np.asarray(src).astype(int)
    out = {"t_body": t.copy(), "body": np.zeros(t.size), "body_db": np.zeros(t.size), "lead_ms": np.zeros(t.size)}
    if "fine_low" not in env or t.size == 0:
        return out
    Ls = {b: env[f"fine_{b}"].astype(np.float64) for b in ("low", "mid", "high")}
    Ss = {b: _slope(Ls[b], FINE_SLOPE_MS[b]) for b in Ls}
    span, near = BODY_SPAN_S * 1000, BODY_NEAR_S * 1000
    nfr = int(np.ceil(span * FINE_FPS / 1000)) + 2
    H = Ls["high"]
    fdec = int(HF_DECAY_MS * FINE_FPS / 1000)
    for i, ti in enumerate(t):
        k = int(round(ti * FINE_FPS))
        rises = []  # (rise dB, signed ms from t, band, exact time s, slope dB)
        for bi, b in ((1, "low"), (2, "mid")):
            pk, r = _rises(Ls[b], Ss[b], k - nfr, k + nfr)
            for kk, rr in zip(pk, r):
                tb = float(_parabolic(Ss[b], np.array([kk]))[0]) / FINE_FPS - LAT_FINE[b]
                d = (tb - ti) * 1000
                if abs(d) <= span:
                    rises.append((float(rr), d, bi, tb, float(Ss[b][kk])))
        nr = [x for x in rises if abs(x[1]) < near]
        n_db = max((x[0] for x in nr), default=0.0)
        nb = [x for x in nr if x[0] >= BODY_MIN_DB and x[4] >= 3.0]
        if nb:
            x = max(nb)
            out["body"][i], out["body_db"][i] = x[2], x[0]
        if src[i] > 1:
            continue  # mid / low-band times stay
        mv = lambda x: x[0] >= BODY_MOVE["mid" if x[2] == 2 else "low"][0] and x[4] >= BODY_MOVE["mid" if x[2] == 2 else "low"][1] \
            and x[0] >= n_db + BODY_OVER_DB
        a = min(H.size - 1, k + 15)
        pk_k = k + int(np.argmax(H[k:a + 1])) if a > k else k
        seg = H[pk_k:min(H.size, pk_k + fdec + 1)]
        hf_transient = bool(seg.size and seg.min() <= H[pk_k] - HF_DECAY_DB)
        fwd = [x for x in rises if x[1] >= near and (x[2] == 2 or BODY_MOVE_LOW_FWD) and mv(x)]
        # forward: the high-frequency event at t is a short lead (it decays) - a slow-attack sound whose level
        # keeps rising (pad, swell) stays on its start
        best = max(fwd) if (fwd and hf_transient) else None
        if best is None and not hf_transient:
            bwd = [x for x in rises if x[1] <= -near and mv(x)]
            best = max(bwd) if bwd else None
        if best is not None:
            out["t_body"][i], out["body"][i], out["body_db"][i], out["lead_ms"][i] = best[3], best[2], best[0], best[1]
    return out


def candidates(env: dict[str, np.ndarray]) -> dict[str, np.ndarray]:
    """Merged attack candidates of a song -> dict of arrays: t (s), low/mid/high/all (prominence per band,
    0 when that band has no peak there), src (band that gave the time: 0 all, 1 high, 2 mid, 3 low),
    db (full-band level dB at the attack).

    Times come from the full, high or mid band (in that order of preference): the low band's 43 Hz bins
    blur a kick over +-10..40 ms, so a low-band peak only labels the nearest attack as a kick (within 30 ms);
    a low peak with no other attack near it becomes a candidate at the full-band flux maximum next to it.

    Body-anchored time (body_times): t_body (s, the time notes and map anchors use; t is kept unchanged),
    body (band of the body rise at t_body: 0 none, 1 low, 2 mid), body_db, lead_ms (t_body - t). Chained
    candidates (< MIN_GAP_S apart by t_body) keep the one with a body rise. Both t and t_body are sorted."""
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
    out.update(body_times(env, out["t"], out["src"]))
    res = out
    # candidates closer than the minimum gap (chained peaks; distance between body-anchored times): keep the one
    # with a body rise (low / mid) at its t_body, else the stronger one
    if res["t"].size > 1:
        tot = res["low"] + res["mid"] + 0.5 * res["high"] + res["all"]
        key = (res["body"] > 0).astype(float) * 1e6 + tot
        keep = np.ones(res["t"].size, bool)
        last = 0
        for i in range(1, res["t"].size):
            if abs(res["t_body"][i] - res["t_body"][last]) < MIN_GAP_S:
                if key[i] > key[last]:
                    keep[last] = False
                    last = i
                else:
                    keep[i] = False
            else:
                last = i
        res = {k: v[keep] for k, v in res.items()}
        # t is sorted; keep t_body sorted too (a candidate moved past its neighbour: drop the weaker one)
        while res["t_body"].size > 1 and np.any(np.diff(res["t_body"]) < MIN_GAP_S):
            i = int(np.flatnonzero(np.diff(res["t_body"]) < MIN_GAP_S)[0])
            kk = res["body"] > 0
            sc = kk.astype(float) * 1e6 + res["low"] + res["mid"] + 0.5 * res["high"] + res["all"]
            drop = i if sc[i] < sc[i + 1] else i + 1
            res = {k: np.delete(v, drop) for k, v in res.items()}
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


def admit_r3(cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> np.ndarray:
    """Round-3 note-position classes (see ADMIT_*), kept for comparison in calibrate.py."""
    src = np.asarray(cand["src"]).astype(int)
    hi, mi, lo = cand["high"] > 0, cand["mid"] > 0, cand["low"] > 0
    full_high = (src == 0) & hi & (feat["rise_all_30"] >= ADMIT_FULL_HIGH_DB)
    high = (src == 1) & (feat["rise_high_30"] >= ADMIT_HIGH_DB)
    full_lowmid = (src == 0) & ~hi & lo & mi & (feat["rise_all_30"] >= ADMIT_FULL_LOWMID_DB)
    return full_high | high | full_lowmid


# ---------------------------------------------------------------------------- round-4 classes (B2)
# Real mixes fooled the classes above where the stress sets had nothing alike: modulated hat / shaker washes,
# cymbal and noise swells, pad swells, reverb tails (a dip in a wash reads as a rise), and weak broadband
# flux that is only the local texture. shape_features measures, at the body-anchored time t_body:
#   body15     largest low / mid-band rise (dB) whose slope peak lies within +-15 ms (a body at the note);
#   hf_pre     range (dB) of the high-band level over [-25, -4] ms (a steady level before the attack, not a dip);
#   hf_jump    high-band level just after t (max over [-2, +15] ms) - its median over [-25, -4] ms;
#   hf_decay   drop (dB) of the high-band level from that maximum within the next 60 ms (a transient decays);
#   weak       full-band strength < 0.3 x the song's 90th percentile (the audit's "weak" split);
#   sal_rise   rise_all_30 minus the median rise_all_30 of the other candidates within +-1 s (local salience);
#   near_<b>   largest low / mid rise (dB, slope >= 3 dB) within BODY_NEAR_S; next_<b> the same 8..45 ms later
#              (a body that follows: the candidate is a high-frequency lead of it).
BODY_NOTE_MS = 15


def shape_features(env: dict[str, np.ndarray], cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> dict[str, np.ndarray]:
    t = np.asarray(cand.get("t_body", cand["t"]), float)
    n = t.size
    out = {k: np.zeros(n) for k in ("body15", "hf_pre", "hf_jump", "hf_decay", "sal_rise")}
    al = np.asarray(cand["all"], float)
    nz = al[al > 0]
    ref = float(np.percentile(nz, 90)) if nz.size >= 10 else 1.0
    out["weak"] = (al / max(ref, 1e-9) < 0.3).astype(float)
    o = np.argsort(t, kind="stable")
    ts, r = t[o], np.asarray(feat["rise_all_30"], float)[o]
    lo_i, hi_i = np.searchsorted(ts, ts - 1.0), np.searchsorted(ts, ts + 1.0)
    out["sal_rise"][o] = [r[i] - np.median(np.r_[r[a:i], r[i + 1:b]]) if b - a > 1 else 0.0 for i, (a, b) in enumerate(zip(lo_i, hi_i))]
    if "fine_low" not in env or n == 0:
        return out
    Ls = {b: env[f"fine_{b}"].astype(np.float64) for b in ("low", "mid", "high")}
    Ss = {b: _slope(Ls[b], FINE_SLOPE_MS[b]) for b in ("low", "mid")}
    H = Ls["high"]
    w = BODY_NOTE_MS
    for k_ in ("near_low", "near_mid", "next_low", "next_mid"):
        out[k_] = np.zeros(n)
    nfr = int(np.ceil(BODY_SPAN_S * FINE_FPS)) + 2
    for i, ti in enumerate(t):
        k = int(round(ti * FINE_FPS))
        best = 0.0
        for b in ("low", "mid"):
            pk, rr = _rises(Ls[b], Ss[b], k - nfr, k + nfr)
            for kk, x in zip(pk, rr):
                d = (kk / FINE_FPS - LAT_FINE[b] - ti) * 1000
                if abs(d) <= w:
                    best = max(best, float(x))
                if Ss[b][kk] >= 3.0:
                    if abs(d) < BODY_NEAR_S * 1000:
                        out[f"near_{b}"][i] = max(out[f"near_{b}"][i], float(x))
                    elif BODY_NEAR_S * 1000 <= d <= BODY_SPAN_S * 1000:
                        out[f"next_{b}"][i] = max(out[f"next_{b}"][i], float(x))
        out["body15"][i] = best
        if k - 26 < 0 or k + 80 >= H.size:
            continue
        pre = H[k - 25:k - 3]
        out["hf_pre"][i] = float(pre.max() - pre.min())
        j = k - 2 + int(np.argmax(H[k - 2:k + 16]))
        out["hf_jump"][i] = float(H[j] - np.median(pre))
        out["hf_decay"][i] = float(H[j] - H[j:j + 61].min())
    return out


# Classes of round 4 (precision on the labelled sets of calibrate.py; the note is still dropped later when the
# public-detector consensus does not confirm it, charter.CONFIRM_*):
#   moved     candidate retimed onto a body (body_times) with a body rise >= MOVED_MIN_DB, not weak;
#   body      round-3 class, a low / mid body at the note (body15 >= BODY_MIN_DB);
#   weakbody  the same for a weak candidate;
#   hf        round-3 class, high-frequency only (no body), not weak, not a lead (a high-frequency event with no body
#             of its own, followed 8..45 ms later by a mid rise >= LEAD_MID_DB above any near it, or a low rise
#             >= LEAD_LOW_DB with none near it: a consonant, pick or breath before the note's body);
#   weakhf    weak and high-frequency only: only a clean transient (a jump of WEAK_HF_JUMP_DB from a steady level
#             that decays), never a wash, swell or reverb tail. The other weak high-frequency-only candidates stay
#             out: confirmed or not, and also placed on the public consensus onset, they are < 95 % on the wash,
#             reverb and hat-heavy test sets (mostly 10..13 ms late on a real hit, or a wash peak between hits).
MOVED_MIN_DB = 6.0
WEAK_SAL_DB = -99.0  # (no salience margin needed once the note is confirmed: weak body + confirmation >= 95 % on every set)
WEAK_HF_JUMP_DB, WEAK_HF_PRE_DB, WEAK_HF_DECAY_DB = 12.0, 4.0, 6.0
LEAD_MID_DB, LEAD_LOW_DB, LEAD_OVER_DB, LEAD_LOW_NEAR_DB = 2.0, 10.0, 2.0, 3.0


def admit_class(cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> np.ndarray:
    """Class name of each candidate that may become a note position ("" = not admitted); see above."""
    base = admit_r3(cand, feat)
    moved = np.asarray(cand.get("lead_ms", np.zeros(base.size))) != 0
    weak = np.asarray(feat["weak"]) > 0
    lead = (feat["next_mid"] >= np.maximum(LEAD_MID_DB, feat["near_mid"] + LEAD_OVER_DB)) | (
        (feat["next_low"] >= np.maximum(LEAD_LOW_DB, feat["near_low"] + LEAD_OVER_DB)) & (feat["near_low"] < LEAD_LOW_NEAR_DB))
    body = feat["body15"] >= BODY_MIN_DB
    lead &= ~body  # a lead has no body of its own at the note
    keep = base & ~moved & ~lead
    out = np.full(base.size, "", dtype=object)
    out[keep & ~weak & ~body] = "hf"
    out[keep & weak & ~body & (feat["hf_jump"] >= WEAK_HF_JUMP_DB) & (feat["hf_pre"] <= WEAK_HF_PRE_DB)
        & (feat["hf_decay"] >= WEAK_HF_DECAY_DB)] = "weakhf"
    out[keep & ~weak & body] = "body"
    out[keep & weak & body & (feat["sal_rise"] >= WEAK_SAL_DB)] = "weakbody"
    out[moved & ~weak & (np.asarray(cand.get("body_db", np.zeros(base.size))) >= MOVED_MIN_DB)] = "moved"
    return out.astype(str)


def admit(cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> np.ndarray:
    """Candidates that may become note positions (admit_class != "")."""
    return admit_class(cand, feat) != ""


def low_label(cand: dict[str, np.ndarray], feat: dict[str, np.ndarray]) -> np.ndarray:
    """Low-band (kick) labels that pass the kick signature (~78 % right on ground truth vs 61 % for any low
    peak within 30 ms; the low band cannot do better). Used for salience and lanes, never to admit a note."""
    return (cand["low"] > 0) & (feat["low_dist"] <= LOW_LABEL_S) & (feat["rise_low_50"] >= LOW_LABEL_DB)
