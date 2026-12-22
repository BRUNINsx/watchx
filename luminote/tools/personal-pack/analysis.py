"""Rhythm analysis of one song (decoded audio.ogg) -> analysis.json + events.npz.

1. Beat/downbeat tracking: madmom RNNDownBeatProcessor + DBN (3/4 or 4/4); librosa beat_track fallback.
2. Tempo octave: halve/double until the main BPM is one a player taps (80-190).
3. Beat refinement: for every beat, a local (time, period) pair maximising a 2.9 ms onset envelope over
   the surrounding 13 beats (beats + 8ths), with a confidence; unreliable beats are interpolated.
4. Timing map: if a single straight line fits every refined beat (p95 residual <= 6 ms) the song gets one
   BPM (refined by a global comb search); otherwise the refined beats are split into the fewest linear
   pieces (tolerance 4 ms, breakpoints on bar lines) -> a {beat, bpm} point per piece.
5. Events: band onsets (low/mid/high/all) on the fine envelope, harmonic onsets (HPSS) with a pitch
   estimate and the sustain length (for holds), loudness per bar, preview window.
"""
from __future__ import annotations

import json
import os
import tempfile
from pathlib import Path

import numpy as np
from scipy import ndimage

import audio
import onsets as O

BPM_LO, BPM_HI = 80.0, 190.0


# ---------------------------------------------------------------------------- beat tracking


def track_beats(y: np.ndarray) -> tuple[np.ndarray, np.ndarray, int, str]:
    """-> (beat times s, position-in-bar (1 = downbeat), beats per bar, tracker name)."""
    try:
        from madmom.features.downbeats import DBNDownBeatTrackingProcessor, RNNDownBeatProcessor

        import soundfile as sf

        with tempfile.TemporaryDirectory() as td:
            wav = os.path.join(td, "a.wav")
            sf.write(wav, y, O.SR, subtype="FLOAT")
            act = RNNDownBeatProcessor()(wav)
        res = DBNDownBeatTrackingProcessor(beats_per_bar=[3, 4], fps=100, min_bpm=50, max_bpm=230)(act)
        pos = res[:, 1].astype(int)
        bpb = int(pos.max()) if pos.size else 4
        return res[:, 0], pos, bpb, "madmom"
    except ImportError:
        import librosa

        _, bt = librosa.beat.beat_track(y=y, sr=O.SR, hop_length=512, units="time")
        pos = (np.arange(bt.size) % 4) + 1
        return bt, pos, 4, "librosa"


def fix_octave(t: np.ndarray, pos: np.ndarray, bpb: int) -> tuple[np.ndarray, np.ndarray, int, float]:
    """Halve/double the beat level into BPM_LO..BPM_HI. Returns (times, positions, beats per bar, factor)."""
    factor = 1.0
    while True:
        bpm = 60.0 / np.median(np.diff(t))
        if bpm < BPM_LO:
            mid = (t[:-1] + t[1:]) / 2
            nt = np.empty(t.size * 2 - 1)
            nt[0::2], nt[1::2] = t, mid
            npos = np.empty(nt.size, int)
            npos[0::2] = ((pos - 1) * 2) % (4 if bpb * 2 == 8 else bpb * 2) + 1
            npos[1::2] = ((pos[:-1] - 1) * 2 + 1) % (4 if bpb * 2 == 8 else bpb * 2) + 1
            t, pos, bpb, factor = nt, npos, (4 if bpb * 2 == 8 else bpb * 2), factor * 2
        elif bpm > BPM_HI:
            ph = 0 if np.sum(pos[0::2] == 1) >= np.sum(pos[1::2] == 1) else 1
            t, pos = t[ph::2], (pos[ph::2] - 1) // 2 + 1
            bpb, factor = max(2, bpb // 2), factor / 2
        else:
            return t, pos, bpb, factor


# ---------------------------------------------------------------------------- refinement


def refine(t: np.ndarray, env: np.ndarray, half_w: int = 6) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Local grid fit per beat. Returns (refined time s, local period s, confidence)."""
    smooth = ndimage.gaussian_filter1d(env, 1.2)  # ~3.5 ms
    n = t.size
    ibi = np.diff(t)
    out_t, out_p, conf = np.empty(n), np.empty(n), np.empty(n)
    shifts = np.arange(-0.040, 0.0405, 0.001)
    scales = np.linspace(0.985, 1.015, 31)
    rel = np.arange(-half_w, half_w + 1)
    wts = np.exp(-0.5 * (rel / (half_w * 0.6)) ** 2)
    for i in range(n):
        lo, hi = max(0, i - half_w), min(n - 1, i + half_w)
        p0 = float(np.median(ibi[max(0, lo):max(lo + 1, hi)])) if n > 1 else 0.5
        r = rel[(i + rel >= 0) & (i + rel < n)]
        w = wts[(i + rel >= 0) & (i + rel < n)]
        # candidate grids: t_i + s + k*p  (k in r) and the 8ths in between
        P = p0 * scales[:, None, None]
        S = shifts[None, :, None]
        K = r[None, None, :]
        base = t[i] + S + K * P
        sc = (O.sample(smooth, base) * w).sum(-1) + 0.35 * (O.sample(smooth, base + P / 2) * w).sum(-1)
        # weak prior towards the tracker (keeps it from jumping to an off-beat in sparse parts)
        sc = sc * np.exp(-0.5 * (shifts[None, :] / 0.030) ** 2)
        a, b = np.unravel_index(np.argmax(sc), sc.shape)
        out_t[i] = t[i] + shifts[b]
        out_p[i] = p0 * scales[a]
        # confidence: on-grid energy vs. the same grid shifted by a quarter beat
        on = (O.sample(smooth, t[i] + shifts[b] + r * out_p[i]) * w).sum()
        off = (O.sample(smooth, t[i] + shifts[b] + r * out_p[i] + out_p[i] / 4) * w).sum()
        conf[i] = on / (off + 1e-6)
    return out_t, out_p, conf


def robust_line(x: np.ndarray, y: np.ndarray, w: np.ndarray) -> tuple[float, float]:
    ww = w.copy()
    for _ in range(6):
        A = np.vstack([np.ones_like(x), x]).T * ww[:, None]
        a, b = np.linalg.lstsq(A, y * ww, rcond=None)[0]
        r = y - (a + b * x)
        s = 1.4826 * np.median(np.abs(r[ww > 0])) + 1e-4
        ww = w * np.clip(1 - (r / (4.685 * s)) ** 2, 0, None) ** 2
    return float(a), float(b)


def fit_segments(k: np.ndarray, T: np.ndarray, good: np.ndarray, tol: float = 0.008, min_len: int = 12,
                 patience: int = 16) -> list[tuple[int, int, float, float]]:
    """Fewest straight-tempo pieces through the refined beats T(k).

    A piece grows while a robust line through it keeps >= 85 % of its reliable beats within `tol` and its
    newest reliable beats on the line; short glitches of the tracker (an inserted/missed beat) are
    outliers and are ridden over for up to `patience` beats. Returns (i0, i1, a, b) with t = a + b*k.
    """
    n = k.size
    out = []
    i = 0
    kf = k.astype(float)
    while i < n:
        if n - i < min_len:
            if out:  # tail: extend the previous piece
                i0, _, a, b = out[-1]
                out[-1] = (i0, n - 1, a, b)
            else:
                a, b = robust_line(kf[i:], T[i:], np.where(good[i:], 1.0, 0.05))
                out.append((i, n - 1, a, b))
            break
        best = None
        j = i + min_len - 1
        miss = 0
        while j < n:
            sl = slice(i, j + 1)
            w = np.where(good[sl], 1.0, 0.05)
            a, b = robust_line(kf[sl], T[sl], w)
            r = np.abs(T[sl] - (a + b * kf[sl]))
            g = good[sl]
            rel = r[g] if g.sum() >= 4 else r
            tail = r[-4:][g[-4:]] if g[-4:].any() else r[-4:]
            ok = (rel <= tol).mean() >= 0.85 and np.median(tail) <= tol
            if ok:
                best = (j, a, b)
                miss = 0
            else:
                miss += 1
                if miss > patience:
                    break
            j += 1
        if best is None:
            j = min(n - 1, i + min_len - 1)
            a, b = robust_line(kf[i:j + 1], T[i:j + 1], np.where(good[i:j + 1], 1.0, 0.05))
            best = (j, a, b)
        out.append((i, best[0], best[1], best[2]))
        i = best[0] + 1
    return out


def timing_from_segments(k: np.ndarray, segs: list[tuple[int, int, float, float]]) -> tuple[float, list[dict]]:
    """Continuous timing map that passes through every piece's line; a jump between two pieces is absorbed
    by a one-beat transition. Returns (offset s of chart beat 0, bpm points)."""
    i0, i1, a, b = segs[0]
    offset = a  # line value at chart beat 0 (k is chart beats)
    pts = [{"beat": 0, "bpm": round(60.0 / b, 4)}]
    cur_t = offset + (k[i1]) * 60.0 / pts[-1]["bpm"]  # map time at the last beat of the piece
    for (j0, j1, a2, b2) in segs[1:]:
        kb = int(k[j0])
        target = a2 + b2 * kb  # where the new piece wants beat kb
        prev_k = int(k[j0 - 1])
        # map would put kb at cur_t + (kb - prev_k) * prev_period
        per_prev = 60.0 / pts[-1]["bpm"]
        cur_t_end = cur_t + (kb - prev_k) * per_prev
        if abs(target - cur_t_end) > 0.0005:
            # transition over the beats between the two pieces (at least one)
            span = kb - prev_k
            per_t = (target - cur_t) / span
            if per_t <= 0.25 * b2:
                per_t = 0.25 * b2
            pts.append({"beat": prev_k, "bpm": round(60.0 / per_t, 4)})
            cur_t = cur_t + span * 60.0 / pts[-1]["bpm"]
        else:
            cur_t = cur_t_end
        bpm = round(60.0 / b2, 4)
        if abs(bpm - pts[-1]["bpm"]) > 1e-4:
            pts.append({"beat": kb, "bpm": bpm})
        cur_t = cur_t + (int(k[j1]) - kb) * 60.0 / pts[-1]["bpm"]
    return offset, pts


def nice_bpm(b: float, nbeats: int) -> float:
    """Snap a period to a round BPM when the grid moves < 2 ms over `nbeats` beats."""
    bpm = 60.0 / b
    for cand in (round(bpm), round(bpm * 2) / 2, round(bpm, 1), round(bpm, 2), round(bpm, 3)):
        if nbeats * abs(60.0 / cand - b) < 0.002:
            return float(cand)
    return round(bpm, 4)


# ---------------------------------------------------------------------------- harmonic events


def harmonic_events(y: np.ndarray) -> dict:
    import librosa

    y2 = librosa.resample(y, orig_sr=O.SR, target_sr=22050)
    hop, nfft = 256, 2048
    D = librosa.stft(y2, n_fft=nfft, hop_length=hop)
    H, P = librosa.decompose.hpss(np.abs(D), kernel_size=(17, 17), margin=1.0)
    freqs = librosa.fft_frequencies(sr=22050, n_fft=nfft)
    sel = (freqs >= 150) & (freqs < 4000)
    lh = np.log1p(1000 * H[sel] / (H[sel].max() + 1e-9))
    flux = np.concatenate([[0], np.maximum(np.diff(lh, axis=1), 0).sum(0)])
    flux /= np.percentile(flux, 99) + 1e-9
    fps = 22050 / hop
    from scipy import signal as sps

    med = sps.medfilt(flux, 15)
    win = int(2 * fps) | 1
    loc = np.sqrt(np.maximum(sps.convolve((flux - med) ** 2, np.ones(win) / win, mode="same"), 1e-12))
    pk, _ = sps.find_peaks(flux, height=med + 0.6 * loc, distance=int(0.06 * fps))
    times = pk / fps - O.LAT
    strength = flux[pk]
    # pitch: strongest harmonic bin 100..1500 Hz just after the onset
    psel = (freqs >= 100) & (freqs < 1500)
    pf = freqs[psel]
    Hp = H[psel]
    pitch = np.zeros(pk.size)
    sustain = np.zeros(pk.size)
    energy = H[sel].sum(0)
    bins = np.zeros(pk.size, int)
    for n, f in enumerate(pk):
        a, b = min(H.shape[1] - 1, f + 2), min(H.shape[1], f + 8)
        if b <= a:
            continue
        j = int(np.argmax(Hp[:, a:b].mean(1)))
        bins[n] = j
        pitch[n] = 69 + 12 * np.log2(pf[j] / 440.0)
    for n, f in enumerate(pk):
        a, b = min(H.shape[1] - 1, f + 2), min(H.shape[1], f + 8)
        if b <= a:
            continue
        # sustain: the note's own bins keep >= 40 % of their level; it ends at the next harmonic onset
        # that starts a different pitch (a re-attack of the same note also ends it)
        j = bins[n]
        band = slice(max(0, j - 1), j + 2)
        ref = Hp[band, a:b].mean() + 1e-9
        end_lim = H.shape[1]
        for m in range(n + 1, pk.size):
            if pk[m] > f + int(4.0 * fps):
                break
            if strength[m] > 0.35 * strength[n] and (abs(pitch[m] - pitch[n]) > 1.0 or strength[m] > 0.8 * strength[n]):
                end_lim = pk[m]
                break
        g = a
        while g < min(H.shape[1], end_lim, f + int(4.0 * fps)):
            if Hp[band, g].mean() < 0.4 * ref or energy[g] < 0.2 * energy[a]:
                break
            g += 1
        sustain[n] = (g - f) / fps
    # harmonic level (dB, smoothed 50 ms) for the holds: a hold lasts while the tonal sound sustains
    lvl = 10 * np.log10(sps.convolve(energy, np.ones(5) / 5, mode="same") + 1e-9)
    return {"t": times, "s": strength, "pitch": pitch, "sustain": sustain, "env": lvl.astype(np.float32), "fps": np.float32(fps)}


# ---------------------------------------------------------------------------- main


def sub_medians(t: np.ndarray, a: float, b: float, dur: float, win: float = 20.0, sub: int = 4) -> np.ndarray:
    """Rows (window centre s, median residual s, n) of onsets vs the nearest 1/sub grid point."""
    ph = (t - a) / b
    r = (ph - np.round(ph * sub) / sub) * b
    ok = np.abs(r) < b / sub / 4
    out = []
    for w0 in np.arange(0, dur, win):
        m = ok & (t >= w0) & (t < w0 + win)
        if m.sum() >= 8:
            out.append((w0 + win / 2, float(np.median(r[m])), int(m.sum())))
    return np.array(out).reshape(-1, 3)


def analyze(ogg: Path, wd: Path) -> dict:
    y = audio.decode(ogg, channels=1)[0]
    dur = y.size / O.SR
    env = O.envelopes(y)
    bt, pos, bpb, tracker = track_beats(y)
    bt, pos, bpb, factor = fix_octave(bt, pos, bpb)
    rt, rp, conf = refine(bt, env["all"])
    good = conf >= 1.15
    idx = np.arange(rt.size)
    rt_f = rt.copy()
    if good.sum() >= 8:
        gi = idx[good]
        inside = (idx > gi[0]) & (idx < gi[-1]) & ~good
        rt_f[inside] = np.interp(idx[inside], gi, rt[good])

    # downbeat phase of the tracked beats
    ph = int(np.bincount(idx[pos == 1] % bpb, minlength=bpb).argmax()) if np.any(pos == 1) else 0
    per0 = float(np.median(np.diff(rt_f[: min(rt_f.size, 33)])))
    # chart beat of tracked beat i: k = i + kb, beat 0 = the last bar line at/before the audio start
    kb = bpb * int(np.floor((rt_f[ph] / per0 + 1e-6) / bpb)) - ph
    k = idx + kb

    # ---- straight pieces through the refined beats (one piece = fixed tempo)
    segs = fit_segments(k, rt_f, good)
    beat_env = ndimage.gaussian_filter1d(env["low"] + env["mid"], 2.0)
    # tracker counting glitches (an inserted or missed beat) show up as a jump of ~whole beats between
    # two pieces: renumber the later beats instead of squeezing a beat into the map
    shift = np.zeros(k.size, int)
    sh = 0
    for p in range(1, len(segs)):
        (_, i1p, ap, bp), (j0, j1, a2, b2) = segs[p - 1], segs[p]
        kc0 = k[j0] + sh
        pred = (ap - bp * shift[i1p]) + bp * kc0  # previous piece's line, adjusted labels
        got = (a2 - b2 * sh) + b2 * kc0
        d = (got - pred) / b2
        n = int(round(d))
        if n != 0 and abs(d - n) < 0.2 and kc0 + n > k[i1p] + shift[i1p]:
            sh += n
        elif abs(d - n) >= 0.2:
            # a fractional jump: real (an edit that cuts part of a beat) or the tracker sliding onto an
            # off-beat / a 16th. Keep the piece only if its beats carry more kick/snare energy than the
            # previous line continued through it (with the nearest whole-beat relabelling).
            kk = (k[j0:j1 + 1] + sh).astype(float)
            own = (a2 - b2 * sh) + b2 * kk
            best_m, best_e = None, O.sample(beat_env, own).mean()
            for m in sorted({0, int(np.floor(d)), int(np.ceil(d))}):
                if kc0 + m <= k[i1p] + shift[i1p]:
                    continue
                cont = pred + bp * (kk + m - kc0)
                e = O.sample(beat_env, cont).mean()
                if e > best_e:
                    best_m, best_e = m, e
            if best_m is not None:
                sh += best_m
                segs[p] = (j0, j1, ap - bp * shift[i1p] + bp * sh, bp)  # continue the previous line
        shift[j0:j1 + 1] = sh
    k = k + shift
    segs = [(i0, i1, a - b * shift[i0], b) for (i0, i1, a, b) in segs]  # lines in adjusted labels
    kf = k.astype(float)

    def same_line(i0: int, i1: int):
        sl = slice(i0, i1 + 1)
        a, b = robust_line(kf[sl], rt_f[sl], np.where(good[sl], 1.0, 0.05))
        r = (rt_f[sl] - (a + b * kf[sl]))[good[sl]]
        if r.size < 8:
            return a, b, True
        blocks = [np.median(r[q:q + 16]) for q in range(0, r.size, 16) if r[q:q + 16].size >= 6]
        ok = (np.abs(r) <= 0.012).mean() >= 0.8 and max(abs(x) for x in blocks) <= 0.005
        return a, b, ok

    # merge neighbouring pieces that are really one fixed tempo (until nothing changes)
    changed = True
    while changed and len(segs) > 1:
        changed = False
        for p in range(len(segs) - 1):
            a, b, ok = same_line(segs[p][0], segs[p + 1][1])
            if ok:
                segs[p:p + 2] = [(segs[p][0], segs[p + 1][1], a, b)]
                changed = True
                break
    # whole song one line? (merging pairwise can stall on a short noisy piece in the middle)
    if len(segs) > 1:
        a, b, ok = same_line(0, k.size - 1)
        if ok:
            segs = [(0, k.size - 1, a, b)]
    # per piece: round BPM when the error stays < 2 ms, then re-centre the phase on the beat onsets
    t_all, _ = O.pick(env["all"], delta=0.35)
    fixed = []
    for (i0, i1, a, b) in segs:
        kk = kf[i0:i1 + 1]
        nb = 60.0 / nice_bpm(b, int(kk[-1] - kk[0] + 1))
        kc = kk.mean()
        a = (a + b * kc) - nb * kc
        b = nb
        if kk.size >= 32:
            for _ in range(2):
                dd = O.nearest(t_all, a + b * kk)
                dd = dd[np.abs(dd) <= b / 8]
                if dd.size >= 16:
                    a += float(np.median(dd))
        fixed.append((i0, i1, a, b))
    segs = fixed
    offset, points = timing_from_segments(k, segs)
    # chart beat 0 = a bar line in [0, one bar) of the audio start
    bar = bpb * 60.0 / points[0]["bpm"]
    nbar = int(np.floor(offset / bar))
    if nbar:
        k = k + nbar * bpb
        segs = [(i0, i1, a - nbar * bpb * b, b) for (i0, i1, a, b) in segs]
        offset, points = timing_from_segments(k, segs)
    # ---- model choice: one straight grid (dominant piece's tempo) vs. the piecewise map.
    # Straight wins when the 16th-grid residual of the strong onsets stays flat over the whole song
    # (no drift) and its beats carry at least as much kick/snare energy as the piecewise beats (which
    # catches tracker slips onto off-beats; a real edit that cuts half a beat keeps the piecewise map).
    pw_timing = {"offsetMs": offset * 1000, "bpms": points}
    lo_t, hi_t = float(rt_f[0]), float(rt_f[-1])
    main = max(segs, key=lambda sg: sg[1] - sg[0])
    b_s = 60.0 / nice_bpm(main[3], int(k[-1] - k[0] + 1))
    a_s = main[2] + main[3] * float(k[main[0]:main[1] + 1].mean()) - b_s * float(k[main[0]:main[1] + 1].mean())
    kall = np.arange(int(np.ceil((lo_t - a_s) / b_s)), int(np.floor((hi_t - a_s) / b_s)) + 1).astype(float)
    for _ in range(3):
        dd = O.nearest(t_all, a_s + b_s * kall)
        dd = dd[np.abs(dd) <= b_s / 8]
        if dd.size >= 16:
            a_s += float(np.median(dd))
    t_on, s_on = O.pick(env["all"], delta=0.5)
    t_on = t_on[s_on > np.percentile(s_on, 40)]
    wm = sub_medians(t_on, a_s, b_s, dur)
    dev = np.sort(np.abs(wm[:, 1] - np.median(wm[:, 1]))) * 1000 if wm.size else np.zeros(1)
    flat = bool(dev.size == 0 or (dev[-3] if dev.size > 3 else dev[-1]) <= 6.0 and dev[-1] <= 12.0)
    e_s = O.sample(beat_env, a_s + b_s * kall).mean()
    kp = np.arange(int(k[0]), int(k[-1]) + 1)
    e_p = O.sample(beat_env, beat_times(pw_timing, kp)).mean()
    shift_p95 = float(dev[-1]) if dev.size else 0.0
    # transitions of the piecewise map: tracker noise gives small phase steps (< 1/8 beat) between pieces of
    # the same tempo; edits and tempo changes give big ones
    small = all(abs(60.0 / sg[3] - 60.0 / b_s) / (60.0 / b_s) < 0.015 for sg in segs)
    for p_ in range(1, len(points)):
        span = (points[p_ + 1]["beat"] if p_ + 1 < len(points) else int(k[-1])) - points[p_]["beat"]
        if span <= 2 and abs(60.0 / points[p_]["bpm"] - b_s) * span > b_s / 8:
            small = False
    piece_cmp = []
    for (i0, i1, a, b) in segs:
        kk = k[i0:i1 + 1].astype(float)
        own = O.sample(beat_env, beat_times(pw_timing, kk)).mean()
        st = O.sample(beat_env, a_s + b_s * np.round((rt_f[i0:i1 + 1] - a_s) / b_s)).mean()
        piece_cmp.append((int(kk[0]), int(kk[-1]), round(60 / b, 2), round(float(own), 3), round(float(st), 3)))
    dev_list = [round(float(x), 1) for x in (np.abs(wm[:, 1] - np.median(wm[:, 1])) * 1000)] if wm.size else []
    if len(points) > 1 and flat and (small or e_s >= 0.97 * e_p):
        nb_ = 60.0 / b_s
        g0 = int(np.ceil(-a_s / b_s - 1e-9))
        # keep the bar phase of the piecewise numbering near the main piece
        kmid = float(k[main[0]:main[1] + 1].mean())
        tmid = float(beat_times(pw_timing, [kmid])[0])
        lab_mid = (tmid - a_s) / b_s  # straight index of that beat
        lab_shift = int(round(kmid - lab_mid))  # chart beat = straight index + lab_shift
        off = a_s - lab_shift * b_s  # time of chart beat 0
        bar = bpb * b_s
        off -= np.floor(off / bar) * bar
        offset, points = off, [{"beat": 0, "bpm": float(round(nb_, 4))}]
        k = np.round((rt_f - offset) / b_s).astype(int)
    constant = len(points) == 1
    lens = {}
    for (i0, i1, a, b) in segs:
        key = round(60.0 / b, 2)
        lens[key] = lens.get(key, 0) + (i1 - i0 + 1)
    nice = max(lens, key=lens.get) if not constant else round(points[0]["bpm"], 3)
    kref = k
    offset_ms = round(float(offset) * 1000, 2)
    timing = {"offsetMs": offset_ms, "bpms": points}
    last_beat = int(np.floor(float(np.interp(dur, beat_times(timing, np.arange(0, 20000)), np.arange(0, 20000)))))
    grid = beat_times(timing, np.arange(0, last_beat + 1))
    fit = grid_fit(timing, kref, rt, good)
    fit["windowShiftP95Ms"] = round(shift_p95, 2)
    fit.update({"flat16": flat, "beatEnergyStraight": round(float(e_s), 4), "beatEnergyPiecewise": round(float(e_p), 4),
                "pieces": len(segs), "smallSteps": small, "dev16": dev_list, "pieceCmp": piece_cmp})

    # events -----------------------------------------------------------
    ev = {}
    for band in ("all", "low", "mid", "high"):
        t_on, s_on = O.pick(env[band], delta=0.35 if band == "all" else 0.5)
        ev[f"{band}_t"], ev[f"{band}_s"] = t_on, s_on
    harm = harmonic_events(y)
    for kx, v in harm.items():
        ev[f"harm_{kx}"] = v
    # loudness per beat (dB) -> energy per bar later
    db = env["db"]
    gt = grid[grid < dur]
    fr = O.time_frame(gt).astype(int).clip(0, db.size - 1)
    beat_db = np.array([db[fr[i]:fr[i + 1]].mean() if i + 1 < fr.size and fr[i + 1] > fr[i] else db[fr[i]] for i in range(fr.size)])
    ev["beat_db"] = beat_db
    ev["env_all"] = env["all"].astype(np.float32)
    np.savez_compressed(wd / "events.npz", **ev)

    # preview: 15 s window (starting on a bar) with the most energy, first 85 % of the song
    bar_t = grid[::bpb]
    best, pv = -1e9, 0.0
    lin = 10 ** (db / 20)
    cs = np.concatenate([[0], np.cumsum(lin)])
    for t0 in bar_t:
        if t0 < 5 or t0 + 15 > dur * 0.85:
            continue
        a0, a1 = int(O.time_frame(t0)), int(O.time_frame(t0 + 15))
        v = (cs[a1] - cs[a0]) / max(1, a1 - a0)
        if v > best * 1.03:  # prefer the first chorus/drop over a slightly louder later one
            best, pv = v, t0
    res = {
        "tracker": tracker, "octaveFactor": factor, "beatsPerBar": bpb, "constant": bool(constant),
        "bpm": float(nice), "timing": timing, "durationMs": round(dur * 1000),
        "trackedBeats": int(rt.size), "reliableBeats": int(good.sum()), "lastBeat": last_beat,
        "fit": fit, "previewStartMs": round(pv * 1000),
        "beats": {"k": kref.tolist(), "t": [round(x, 5) for x in rt.tolist()], "conf": [round(x, 3) for x in conf.tolist()]},
    }
    (wd / "analysis.json").write_text(json.dumps(res))
    return res


def beat_times(timing: dict, beats: np.ndarray) -> np.ndarray:
    """Seconds of chart beats (same formula as core/timing-map.ts)."""
    pts = sorted(timing["bpms"], key=lambda p: p["beat"])
    beats = np.asarray(beats, float)
    out = np.empty_like(beats)
    seg_b = np.array([p["beat"] for p in pts], float)
    seg_b[0] = min(seg_b[0], 0)
    seg_mpb = np.array([60000.0 / p["bpm"] for p in pts])
    seg_ms = np.empty(len(pts))
    ms = timing["offsetMs"] + seg_b[0] * seg_mpb[0]
    for i in range(len(pts)):
        if i:
            ms += (seg_b[i] - seg_b[i - 1]) * seg_mpb[i - 1]
        seg_ms[i] = ms
    i = np.clip(np.searchsorted(seg_b, beats, side="right") - 1, 0, len(pts) - 1)
    out = seg_ms[i] + (beats - seg_b[i]) * seg_mpb[i]
    return out / 1000.0


def grid_fit(timing: dict, k: np.ndarray, rt: np.ndarray, good: np.ndarray) -> dict:
    g = beat_times(timing, k)
    r = (rt - g)[good] * 1000 if good.sum() else (rt - g) * 1000
    return {"rmsMs": round(float(np.sqrt(np.mean(np.minimum(r, 50) ** 2))), 2), "p95Ms": round(float(np.percentile(np.abs(r), 95)), 2),
            "medianMs": round(float(np.median(r)), 2)}
