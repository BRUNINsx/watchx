"""Rhythm analysis of one song (decoded audio.ogg) -> analysis.json + events.npz.

1. Attack candidates (onsets.candidates): strict band-flux peaks, merged, one latency-corrected time each, and a
   body-anchored time `t_body` (the rise of the sound's low/mid body, not its high-frequency front). The map is
   anchored on `t_body` (fallback `t`); events.npz keeps both (cand_t, cand_t_body, cand_body, cand_body_db,
   cand_lead_ms). Per song `attackShiftMs` (meta.json settings) moves every builder-measured time (candidates
   incl. t_body, refined beats, harmonic onsets) by a constant, for a recording on which they are proven early/late.
2. Beat tracking: madmom RNNDownBeatProcessor (activations cached in madmom.npz) + DBN (3/4 or 4/4);
   librosa beat_track fallback. Tempo octave: halve/double until the BPM is one a player taps (80-190).
3. Beat refinement: a local (time, period) grid fit per tracked beat on the 2.9 ms onset envelope.
4. Tracker observations: per tracked beat, the strong kick/snare attack (top 30 % by prominence) within
   +-1/16 beat of it when there is one, else the refined beat (weak weight; not reliable where the beat
   activation shows no pulse).
5. Labels: integer beat numbers (a beat the tracker skipped advances the count). Phase steps between local
   lines (24 beats per side) are classified:
   - a whole-beat step is a counting glitch (relabel);
   - a ~1/2-beat step: the beat activation decides. The old phase is kept (tracker slip, relabel by 1/2) only
     when the activation at its beats is >= 1.5 x that at the tracker's new beats; otherwise it is an edit;
   - any other step must be confirmed on attacks: measured on the attacks next to each side's own line, it must
     exceed max(1/16 beat, 15 ms, 4 standard errors), else it is not an edit;
   - two edits <= 32 beats apart whose steps cancel are a tracker excursion: both are dropped (with the
     tracker beats between them) unless the attacks (the activation, for half-beat steps) follow the
     displaced phase.
6. Timing map: per piece between edits, a continuous piecewise-linear fit of observation time vs beat (knots
   on bar lines), one straight line unless a 16-beat block's median residual exceeds max(3 ms, 2.5 x its
   standard error) (bars of attacks: max(8 ms, 2.5 x SE)). A knot (tempo point) stays only if the piece
   refitted without it raises the p90 of the attack observations within +-16 beats by >= 1 ms and some block
   or bar then breaks the rule (by >= 2 ms beyond it), and never when its removal would leave a block beyond the
   guard; a song whose map then fails the guard is refitted with the plain rule (no new violation, p90 < 1 ms),
   then with knots every 2 beats around the anchored beats the map misses by > 25 ms (a rubato passage).
   Attack classes are normalized: each class (other attacks, high-only attacks, refined beats) has its song-wide
   median residual against the strong (kick/snare) attacks, from the 16-beat blocks with both, subtracted. Observations, refitted until stable: every precise attack with a
   clear full-band rise within 1/16 beat of a beat or half-beat of the current map (half-beats only when the
   song's off-beat attacks are not swung, and only in 16-beat blocks with < 8 beat attacks whose half-beat
   attacks agree with them); a 16-beat block with >= 4 strong (kick/snare) attacks uses only
   those (other attack classes can sit several ms off: laid-back kicks, flams); the tracker's refined beats
   only in 16-beat blocks with fewer than 8 attack observations. An edit is a one-beat transition. Rubato songs (`rubato` setting): a vertex on every
   beat, a smoothing spline (second-difference penalty) as smooth as the attacks within 1/12 beat of a beat
   allow at p95 <= 12 ms, then vertices on straight stretches (< 2 ms) are removed.
   Phase guard: runs of >= 16 beats where the beat activation sits on the map's half-beats (>= 1.25 x, and
   >= 0.2 on average) get a half-beat edit at each end, kept only when both one-beat transitions of the
   refitted map come out within 0.3 beat of nominal; a run starting <= 2 beats after a half-beat edit
   moves that edit to the run's end instead (the tracker's beats in between become half-beat observations).
   The relabel of the tracker beats in a run is measured (the tracker may already have followed the step); when
   the run has no musical way back (its end transition fails) the open-ended variant (one edit at its start)
   is tried.
   Edit checks: a half-beat edit (a pair, or the last one) is dropped when the strong attacks over its span sit
   on the old phase more often (>= 3) than on the new one; each non-phase edit is placed at the beat of a
   +-16-beat scan where the evidence (beat activation + attacks within 10 ms) of the left and right maps is best,
   moving only on a clear gain (>= 1) or within the top plateau. Excursions (a <= 16-beat stretch whose tempo
   differs > 2 % from both neighbours and adds up to >= 1/8 beat) are replaced by an edit when the edit scores
   better on that evidence and the refit keeps it. All of it is logged in fit.steps / fit.excursions.
   Rubato songs get no edits. The chart format (offsetMs + {beat, bpm} points) represents the map exactly.
   Guard: a 16-beat block with >= 8 attack observations fails when its median breaks the noise-aware rule
   (|median| > max(3 ms, 2.5 SE)) by more than 6 ms or a third of it are outliers; p95 of the tracked beats
   anchored by a strong attack <= 25 ms; every tempo point within 10-1000 BPM; or the song fails. Blocks without enough attacks are reported
   (fit.unanchoredLoose), as are all noise-rule blocks (fit.noiseBlocks) and the tracker-based numbers.
7. Bar phase: once, as the beat phase (mod beats per bar) with the most madmom downbeat activation.
8. Events: candidates with band strengths, harmonic (HPSS) onsets attached to the nearest candidate within
   25 ms (pitch, sustain end), loudness per beat (dBFS), preview window.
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

BLOCK = 16  # beats per residual block of the timing map
KNOT_MS = 3.0  # a 16-beat block whose |median residual| exceeds max(this, NOISE_K x its standard error) gets a knot ...
BAR_MS = 8.0  # ... and so does a bar whose attack observations are this far off (same noise allowance)
NOISE_K = 2.5
PRUNE_P90_MS = 1.0  # a knot is pruned when the piece stays within the rule and its p90 residual rises less than this
GUARD_BLOCK_MS = 6.0  # an anchored block whose significant median exceeds this fails the song
UNANCHORED_BLOCK_MS = 10.0  # 16-beat blocks with < ANCHOR_MIN attack observations: reported beyond this
ANCHOR_MIN = 8  # attack observations a 16-beat block needs to be anchored on attacks
STRONG_MIN = 4  # a 16-beat block with this many strong-attack observations uses only those (attack classes differ by ms)
GUARD_P95_MS = 25.0  # hard limit on the p95 of refined beats anchored by a strong attack
P95_TARGET_MS = 12.0  # reported: songs above it are listed (loose timing / sparse passages)
EDIT_MIN = 1 / 16  # phase step (beats) that is more than tracker noise ...
EDIT_MIN_S = 0.015  # ... and at least this long (s) ...
EDIT_SE_K = 4.0  # ... and this many standard errors of the step measured on attacks
EDIT_WIN, EDIT_SIDE = 24, 12  # beats per side / reliable observations needed per side
EXCURSION_BEATS = 32  # two edits this close whose steps cancel (< EDIT_MIN) are a tracker excursion
SLIP_ACT_RATIO = 1.5  # a half-beat step is a tracker slip only when the old phase has this much more activation
PHASE_RUN, PHASE_RATIO = 16, 1.25  # phase guard: run length (beats) / activation ratio half-beats vs beats ...
PHASE_MIN_ACT = 0.2  # ... and the half-beats' mean activation (below it there is no clear pulse to follow)
TRANSITION_TOL = 0.3  # a phase-guard edit's one-beat transition must come out within this (beats) of nominal
PULSE_MIN_ACT = 0.1  # a tracked beat with less beat activation than this (no pulse: intros, outros) is not reliable
SWING_MS = 2.5  # off-beat attacks this much later/earlier than the on-beat ones (median) are swung: not used
STRONG_PCT = 70  # strong attacks: kick/snare prominence above this percentile of the song's candidates
ANCHOR_PCT = 40  # anchor attacks: full-band prominence above this percentile of the full-band attacks
RUBATO_P95_MS = 12.0  # rubato songs: p95 of the attack-anchored beats the smoothing must reach
SIMPLIFY_MS = 2.0  # rubato songs: vertices the straight line through the kept ones reproduces this well are removed
PRUNE_SPAN = 16  # a knot is kept only if it lowers the p90 of the attack observations within +-this many beats ...
CLASS_MAX_S = 0.020  # largest song-wide offset of an observation class against the strong attacks that is corrected
EXCURSION_LEN, EXCURSION_DEV, EXCURSION_DRIFT = 16, 0.02, 0.125  # short tempo stretch: < beats, deviation from both neighbours, drift (beats)
EDIT_SCAN = 16  # an edit's position is searched this many beats each side (evidence: activation + attacks)
HIT_S = 0.010  # attack-evidence window around a beat
HIT_W = 0.5  # weight of an attack hit against the beat activation (0..1) in the evidence score
EDIT_MOVE_MIN = 1.0  # an edit moves only for this much more evidence (or along a plateau of equal evidence)
_MODE = {"strictPrune": True, "forceKnots": [], "clear": None, "noMods": False}  # set by fit_timing (guard repair)
TRAP_ACT, TRAP_MS, CLEAR_MS = 0.5, 30.0, 15.0  # clear activation; trapped-beat miss; clear-pulse span rule (ms)
PRUNE_KEEP_EXCESS_S = 0.002  # ... unless removing it breaks a block/bar by more than this beyond the rule


# ---------------------------------------------------------------------------- beat tracking


def downbeat_activation(y: np.ndarray, cache: Path | None = None) -> np.ndarray:
    """madmom RNNDownBeatProcessor activations (100 fps, columns beat / downbeat), cached next to the audio
    (keyed by the sample count and a checksum, so a changed audio file is re-analysed)."""
    key = np.array([y.size, float(np.abs(y[:: 997]).sum())])
    if cache is not None and cache.exists():
        z = np.load(cache)
        if "key" in z and np.allclose(z["key"], key):
            return z["act"]
    from madmom.features.downbeats import RNNDownBeatProcessor

    import soundfile as sf

    with tempfile.TemporaryDirectory() as td:
        wav = os.path.join(td, "a.wav")
        sf.write(wav, y, O.SR, subtype="FLOAT")
        act = RNNDownBeatProcessor()(wav)
    if cache is not None:
        np.savez_compressed(cache, act=act, key=key)
    return act


def track_beats(y: np.ndarray, cache: Path | None = None) -> tuple[np.ndarray, np.ndarray, int, str, np.ndarray | None]:
    """-> (beat times s, position-in-bar (1 = downbeat), beats per bar, tracker name, activations)."""
    try:
        from madmom.features.downbeats import DBNDownBeatTrackingProcessor

        act = downbeat_activation(y, cache)
        res = DBNDownBeatTrackingProcessor(beats_per_bar=[3, 4], fps=100, min_bpm=50, max_bpm=230)(act)
        pos = res[:, 1].astype(int)
        bpb = int(pos.max()) if pos.size else 4
        return res[:, 0], pos, bpb, "madmom", act
    except ImportError:
        import librosa

        _, bt = librosa.beat.beat_track(y=y, sr=O.SR, hop_length=512, units="time")
        pos = (np.arange(bt.size) % 4) + 1
        return bt, pos, 4, "librosa", None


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
        s = max(1.4826 * np.median(np.abs(r[ww > 0])) if np.any(ww > 0) else 0.0, 0.0015)
        ww = w * np.clip(1 - (r / (4.685 * s)) ** 2, 0, None) ** 2
    return float(a), float(b)


# ---------------------------------------------------------------------------- timing map


def label_beats(t: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """Integer labels for tracked beats. Beats in stretches where the tracker follows another pulse (local
    interval more than 13 % away from the song's main beat period, e.g. dotted quarters in an intro) are
    dropped; a gap advances the label by the number of periods it spans. -> (kept indices, labels)"""
    ibi = np.diff(t)
    pg = float(np.median(ibi))
    loc = np.array([np.median(ibi[max(0, i - 2):min(ibi.size, i + 2)]) for i in range(t.size)])
    ok = (loc / pg > 0.87) & (loc / pg < 1.15)
    keep, lab = [], []
    for i in np.flatnonzero(ok):
        if not keep:
            keep.append(int(i))
            lab.append(0)
            continue
        r = (t[i] - t[keep[-1]]) / pg
        if r < 0.6:
            continue
        keep.append(int(i))
        lab.append(lab[-1] + max(1, int(round(r))))
    return np.array(keep), np.array(lab, float)




def beat_activation(act: np.ndarray | None) -> np.ndarray | None:
    """madmom beat activation (beat + downbeat columns, 100 fps)."""
    return None if act is None else (act[:, 0] + act[:, 1]).astype(float)


def act_at(a: np.ndarray, times, w: float = 0.020) -> np.ndarray:
    """Maximum of the beat activation within +-w of each time."""
    fr = np.round(np.atleast_1d(np.asarray(times, float)) * 100).astype(int)
    r = int(round(w * 100))
    idx = np.clip(fr[:, None] + np.arange(-r, r + 1)[None, :], 0, a.size - 1)
    v = a[idx].max(axis=1)
    v[(fr < -r) | (fr > a.size - 1 + r)] = 0.0
    return v


def strong_attacks(cand: dict) -> np.ndarray:
    """Times of the strong drum attacks: kick or snare evidence (low or mid band), a broadband transient
    (time from the full or high band: precise), prominence in the top 30 % of such attacks."""
    ks = np.maximum(cand["low"], cand["mid"])
    ok = (ks > 0) & (cand["src"] <= 1) & ((cand["low"] > 0) | (cand["high"] > 0))
    if not ok.any():
        return np.zeros(0)
    tot = ks + cand["all"]
    thr = np.percentile(tot[ok], STRONG_PCT)
    return cand["t"][ok & (tot >= thr)]


def anchor_attacks(cand: dict, strong: np.ndarray) -> np.ndarray:
    """Precise attacks with a clear full-band rise (a full-band flux peak, time from the full or high band,
    full-band prominence above the ANCHOR_PCT percentile of such attacks), plus the strong attacks."""
    ok = (cand["all"] > 0) & (cand["src"] <= 1)
    t = cand["t"][ok & (cand["all"] >= np.percentile(cand["all"][ok], ANCHOR_PCT))] if ok.any() else np.zeros(0)
    return np.unique(np.concatenate([t, strong]))


def observations(rt: np.ndarray, good: np.ndarray, strong: np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Per tracked beat: (time, weight, source 1 = strong attack / 0 = refined beat)."""
    per = np.empty(rt.size)
    d = np.diff(rt)
    for i in range(rt.size):
        per[i] = np.median(d[max(0, i - 4):min(d.size, i + 4)]) if d.size else 0.5
    off = O.nearest(strong, rt) if strong.size else np.full(rt.size, np.inf)
    hit = np.abs(off) <= np.minimum(per / 16, 0.025)
    t = np.where(hit, rt + np.where(hit, off, 0.0), rt)
    w = np.where(hit, 1.0, np.where(good, 0.5, 0.05))
    return t, w, hit.astype(int)


def _local_steps(k, t, w, p, bounds):
    """Phase step at every integer beat between robust lines fitted on the 24 beats each side (windows stop
    at known edits). -> rows (kb, step in beats, two-line residual, one-line residual)."""
    out = []
    rel = w >= 0.5
    lo_k, hi_k = int(np.ceil(k.min())), int(np.floor(k.max()))
    for kb in range(lo_k + 8, hi_k - 7):
        if kb in bounds:
            continue
        left_b = max([b for b in bounds if b <= kb - 1] + [-10 ** 9])
        right_b = min([b for b in bounds if b > kb] + [10 ** 9])
        L = (k >= max(kb - EDIT_WIN, left_b)) & (k < kb)
        R = (k >= kb) & (k < min(kb + EDIT_WIN, right_b))
        if (L & rel).sum() < EDIT_SIDE or (R & rel).sum() < EDIT_SIDE:
            continue
        aL, bL = robust_line(k[L], t[L], w[L])
        aR, bR = robust_line(k[R], t[R], w[R])
        rl = np.abs(t[L & rel] - (aL + bL * k[L & rel]))
        rr = np.abs(t[R & rel] - (aR + bR * k[R & rel]))
        two = float(np.median(np.concatenate([rl, rr])))
        U = L | R
        a1, b1 = robust_line(k[U], t[U], w[U])
        one = float(np.median(np.abs(t[U & rel] - (a1 + b1 * k[U & rel]))))
        out.append((kb, ((aR + bR * kb) - (aL + bL * kb)) / p, two, one))
    return out


def _new_phase_supported(kb, aR, bR, f, p, strong, n_beats) -> bool:
    """Do the strong attacks after kb follow the new phase (a real half-beat edit) rather than the old one?
    (Fallback when there is no beat activation.)"""
    jj = np.arange(kb, kb + n_beats, dtype=float)
    t_new = aR + bR * jj
    t_old = t_new - f * p
    on_new = np.abs(O.nearest(strong, t_new)) <= p / 16
    on_old = np.abs(O.nearest(strong, t_old)) <= p / 16
    tot = int((on_new | on_old).sum())
    return tot >= 8 and on_new.sum() >= 2 / 3 * tot and n_beats >= 16


def _attack_side(att, a, b, lo, hi, kb, p):
    """Robust line through the attacks next to the integer ticks lo..hi-1 of the line a + b*j (the side's own
    tempo). -> (time of the line at kb, its standard error) or None (fewer than 6 attacks)."""
    jj = np.arange(int(np.ceil(lo)), int(np.ceil(hi)), dtype=float)
    if jj.size == 0 or att.size == 0:
        return None
    g = a + b * jj
    d = O.nearest(att, g)
    m = np.abs(d) <= min(p / 16, 0.025)
    if m.sum() < 6:
        return None
    x, y = jj[m], (g + d)[m]
    a2, b2 = robust_line(x, y, np.ones(x.size))
    r = y - (a2 + b2 * x)
    s = max(1.4826 * float(np.median(np.abs(r - np.median(r)))), 0.002)
    sxx = float(((x - x.mean()) ** 2).sum())
    return a2 + b2 * kb, s * np.sqrt(1.0 / x.size + (kb - x.mean()) ** 2 / max(sxx, 1e-9))


def attack_step(kb, lines, bounds, p, atts) -> tuple[float, float, str] | None:
    """Phase step at kb (beats) measured on attacks only (the strong attacks, else all anchor attacks), each
    side at its own local tempo. lines = ((aL, bL), (aR, bR)) of the tracker observations.
    -> (step beats, standard error beats, attack set) or None."""
    (aL, bL), (aR, bR) = lines
    lo, hi = bounds
    for name, att in atts:
        sl = _attack_side(att, aL, bL, max(kb - EDIT_WIN, lo), kb, kb, p)
        sr = _attack_side(att, aR, bR, kb, min(kb + EDIT_WIN, hi), kb, p)
        if sl is not None and sr is not None:
            return (sr[0] - sl[0]) / p, float(np.hypot(sl[1], sr[1])) / p, name
    return None


def resolve_steps(k, t, w, p, strong, anchors, a) -> tuple[np.ndarray, np.ndarray, list[dict], list[dict]]:
    """Relabels counting glitches and tracker slips, finds real edits (see the module doc, step 5).
    -> (labels, indices of the observations kept, edits, log)"""
    k = k.copy()
    t, w = t.copy(), w.copy()
    keep_idx = np.arange(k.size)
    edits: list[dict] = []
    log: list[dict] = []
    rejected: list[int] = []

    def big(row):
        return abs(row[1]) >= EDIT_MIN and abs(row[1]) * p >= EDIT_MIN_S and row[3] > 2.0 * row[2] and row[3] > 0.004

    def persistent(kb, d):
        """The step holds over the 16 beats after kb (first and second half) against the line of the 16
        beats before it."""
        rel = np.flatnonzero(w >= 0.5)
        left = rel[k[rel] < kb][-16:]
        right = rel[k[rel] >= kb][:16]
        if left.size < 8 or right.size < 12 or k[right[-1]] - kb > 48:
            return False
        aL, bL = robust_line(k[left], t[left], w[left])
        for m in (right[:right.size // 2], right[right.size // 2:]):
            st = np.median(t[m] - (aL + bL * k[m])) / p
            if abs(d - round(d)) >= EDIT_MIN and not (np.sign(st - round(d)) == np.sign(d - round(d)) and abs(st - round(d)) >= 0.6 * abs(d - round(d))):
                return False
        return True

    atts = [("strong", strong), ("anchor", anchors)]
    for _ in range(80):
        bounds = [e["beat"] for e in edits]
        rows = _local_steps(k, t, w, p, bounds)
        best = None
        i = 0
        while i < len(rows):  # runs of beats with a clear step; the breakpoint is the run's best two-line fit
            if big(rows[i]):
                j = i
                while j + 1 < len(rows) and rows[j + 1][0] == rows[j][0] + 1 and big(rows[j + 1]):
                    j += 1
                # the run's best two-line fit, skipping breakpoints already rejected (not confirmed on attacks)
                cands = [x for x in sorted(rows[i:j + 1], key=lambda x: x[2]) if not any(abs(x[0] - q) <= 2 for q in rejected)]
                r = next((x for x in cands[:6] if persistent(x[0], x[1])), None)
                if r is None:
                    i = j + 1
                    continue
                score = r[3] / max(r[2], 1e-4)
                if best is None or score > best[1]:
                    best = (r, score)
                i = j + 1
            else:
                i += 1
        if best is None:
            break
        kb, d, two, one = best[0]
        n = int(round(d))
        f = d - n
        nxt = min([b for b in bounds if b > kb] + [10 ** 9])
        prv = max([b for b in bounds if b <= kb - 1] + [-10 ** 9])
        L = (k >= max(kb - EDIT_WIN, prv)) & (k < kb)
        R = (k >= kb) & (k < min(kb + EDIT_WIN, nxt))
        aL, bL = robust_line(k[L], t[L], w[L])
        aR, bR = robust_line(k[R], t[R], w[R])
        entry = {"beat": int(kb), "step": round(float(d), 3)}
        if n < 0:  # the tracker counted |n| beats too many before kb: drop them
            drop = (k >= kb + n) & (k < kb)
            k, t, w = k[~drop], t[~drop], w[~drop]
            keep_idx = keep_idx[~drop]
        if abs(f) < EDIT_MIN or abs(f) * p < EDIT_MIN_S:
            kind = "glitch"
            k[k >= kb] += n
        elif abs(abs(f) - 0.5) < 0.12:
            nb = int(np.clip(nxt - kb, 8, 32))
            if a is not None:
                jj = np.arange(kb, kb + nb, dtype=float)
                t_new = aR + bR * jj
                s_new, s_old = float(act_at(a, t_new).mean()), float(act_at(a, t_new - f * p).mean())
                entry.update({"actNew": round(s_new, 3), "actOld": round(s_old, 3)})
                slip = s_old >= SLIP_ACT_RATIO * s_new
            else:
                slip = not _new_phase_supported(kb, aR, bR, f, p, strong, int(min(EDIT_WIN, nxt - kb)))
            if slip:
                kind = "slip"  # the tracker moved onto the off-beats: its beats are half-beat observations
                k[k >= kb] += n + 0.5 * np.sign(f)
            else:
                kind = "edit"
                k[k >= kb] += n
                edits.append({"beat": int(kb), "stepBeats": round(float(f), 4)})
        else:
            ms = attack_step(kb, ((aL, bL), (aR, bR)), (prv, nxt), p, atts)
            if ms is not None:
                fm = ms[0] - n
                entry.update({"attackStep": round(float(fm), 4), "attackSE": round(float(ms[1]), 4), "attacks": ms[2]})
            if ms is not None and np.sign(fm) == np.sign(f) and abs(fm) >= max(EDIT_MIN, EDIT_MIN_S / p, EDIT_SE_K * ms[1]):
                kind = "edit"
                k[k >= kb] += n
                edits.append({"beat": int(kb), "stepBeats": round(float(fm), 4)})
            else:
                kind = "rejected"  # not confirmed on attacks: no edit (the integer part is a counting glitch)
                k[k >= kb] += n
                rejected.append(int(kb))
        edits.sort(key=lambda e: e["beat"])
        entry["kind"] = kind
        log.append(entry)
    # tracker excursions: two edits close together whose steps cancel
    changed = True
    while changed:
        changed = False
        for e1, e2 in zip(edits[:-1], edits[1:]):
            if e2["beat"] - e1["beat"] > EXCURSION_BEATS or abs(e1["stepBeats"] + e2["stepBeats"]) >= EDIT_MIN:
                continue
            prv = max([e["beat"] for e in edits if e["beat"] < e1["beat"]] + [-10 ** 9])
            L = (k >= max(e1["beat"] - EDIT_WIN, prv)) & (k < e1["beat"])
            if (L & (w >= 0.5)).sum() < 6:
                continue
            aL, bL = robust_line(k[L], t[L], w[L])
            jj = np.arange(e1["beat"], e2["beat"], dtype=float)
            t_orig = aL + bL * jj
            t_disp = t_orig + e1["stepBeats"] * p
            if abs(abs(e1["stepBeats"]) - 0.5) < 0.12 and a is not None:
                follows = float(act_at(a, t_disp).mean()) > float(act_at(a, t_orig).mean())
            else:
                on_d = np.abs(O.nearest(strong, t_disp)) <= p / 16
                on_o = np.abs(O.nearest(strong, t_orig)) <= p / 16
                tot = int((on_d | on_o).sum())
                follows = tot >= 4 and on_d.sum() >= 2 / 3 * tot
            if follows:
                continue
            # drop both edits and the tracker beats of the excursion (attacks near the grid refill it)
            out = (k >= e1["beat"]) & (k < e2["beat"])
            k, t, w, keep_idx = k[~out], t[~out], w[~out], keep_idx[~out]
            edits = [e for e in edits if e is not e1 and e is not e2]
            log.append({"beat": e1["beat"], "kind": "excursion", "toBeat": e2["beat"], "step": e1["stepBeats"]})
            changed = True
            break
    return k, keep_idx, edits, log


def spline_basis(k: np.ndarray, knots: list[float]) -> np.ndarray:
    return np.vstack([np.ones_like(k), k] + [np.maximum(0.0, k - c) for c in knots]).T


def robust_spline(k, t, w, knots, iters: int = 8):
    X = spline_basis(k, knots)
    ww = w.copy()
    for _ in range(iters):
        coef = np.linalg.lstsq(X * ww[:, None], t * ww, rcond=None)[0]
        r = t - X @ coef
        s = max(1.4826 * np.median(np.abs(r[w >= 0.5])) if np.any(w >= 0.5) else 0.0, 0.005)
        ww = w * np.clip(1 - (r / (4.685 * s)) ** 2, 0, None) ** 2
    return coef, r


def block_se(r: np.ndarray) -> float:
    """Standard error of a block's median residual (s): 1.25 x 1.4826 x MAD / sqrt(n)."""
    return 1.25 * 1.4826 * float(np.median(np.abs(r - np.median(r)))) / np.sqrt(max(r.size, 1))


def violations(k, r, w, k0, k1) -> dict[tuple[float, int], float]:
    """Blocks of the map that miss the beats: 16-beat blocks (every 8 beats, >= 6 reliable observations) with
    |median residual| > max(KNOT_MS, NOISE_K x SE), and 4-beat spans (every 2 beats) whose >= 3 attack
    observations have |median| > max(BAR_MS, NOISE_K x SE). -> {(start, size): excess s}"""
    out = {}
    rel = w >= 0.5
    for b0 in np.arange(k0, k1 + 1, BLOCK // 2):  # 16-beat blocks every 8 beats (a local offset is not split)
        m = rel & (k >= b0) & (k < b0 + BLOCK)
        if m.sum() >= 6:
            md, thr = abs(float(np.median(r[m]))), max(KNOT_MS / 1000, NOISE_K * block_se(r[m]))
            if md > thr:
                out[(float(b0), BLOCK)] = md - thr
    prec = w >= 1.0
    for b0 in np.arange(k0, k1 + 1, 2):  # bars every 2 beats
        m = prec & (k >= b0) & (k < b0 + 4)
        if m.sum() >= 3:
            md, thr = abs(float(np.median(r[m]))), max(BAR_MS / 1000, NOISE_K * block_se(r[m]))
            if md > thr:
                out[(float(b0), 4)] = md - thr
    return out


def fit_piece(k, t, w, k0: float, k1: float, bar_ok) -> tuple[list[float], np.ndarray]:
    """Fewest bar-line knots that remove every violation (see `violations`); one straight line when it has none."""
    knots: list[float] = sorted(c for c in _MODE["forceKnots"] if k0 + 4 <= c <= k1 - 4)
    stuck: set[tuple[float, int]] = set()
    rel = w >= 0.5

    def viol(kn):
        coef, r = robust_spline(k, t, w, kn)
        v = violations(k, r, w, k0, k1)
        v.update(clear_violations(k0, k1, lambda x: spline_basis(np.asarray(x, float), list(kn)) @ coef))
        return v

    def score(kn):
        v = viol(kn)
        return sum(x * x for x in v.values()), v

    def p90(kn):
        _, r = robust_spline(k, t, w, kn)
        return float(np.percentile(np.abs(r[rel]), 90)) if rel.any() else 0.0

    cur = viol(knots)
    for _ in range(int((k1 - k0) / 4) + 1):
        bad = [(x, key) for key, x in cur.items() if key not in stuck]
        if not bad:
            break
        worst, (b0, size) = max(bad)
        singles = [c for c in range(int(b0 - max(8, size)), int(b0 + size + max(8, size)) + 1)
                   if bar_ok(c) and k0 + 4 <= c <= k1 - 4 and all(abs(c - q) >= 4 for q in knots)]
        if not singles:
            stuck.add((b0, size))
            continue
        # one knot (a tempo change) or two (a local push/drag that comes back)
        opts = [[c] for c in singles] + [[c, d] for c in singles for d in singles if 4 <= d - c <= 2 * BLOCK]
        scored = [(score(sorted(knots + cs)), cs) for cs in opts]
        (sc, v), best = min(scored, key=lambda x: x[0][0] * (1 + 0.02 * len(x[1])))
        if v.get((b0, size), 0.0) > worst - 0.0005 or sc >= sum(x * x for x in cur.values()):
            stuck.add((b0, size))
            continue
        knots = sorted(knots + best)
        cur = v
    if not _MODE["strictPrune"]:  # fallback (a song whose strict map fails the guard): prune only what the rule allows
        changed = True
        while changed and knots:
            changed = False
            base = p90(knots)
            for q in [x for x in knots if x not in _MODE["forceKnots"]]:
                trial = [x for x in knots if x != q]
                v = viol(trial)
                if all(key in cur and x <= cur[key] + 0.0002 for key, x in v.items()) and p90(trial) - base < PRUNE_P90_MS / 1000:
                    knots, cur = trial, v
                    changed = True
                    break
        coef, _ = robust_spline(k, t, w, knots)
        return knots, coef
    # prune knots (A2): a knot stays only if the piece refitted without it raises the p90 of the attack
    # observations within +-PRUNE_SPAN beats of it by >= PRUNE_P90_MS and without it some block or bar would
    # break the rule (a new or worse violation); a removal that leaves an attack block beyond the guard is never made
    while knots:
        coef, _ = robust_spline(k, t, w, knots)
        verts = piece_verts(k0, k1, knots, coef)
        cur = violations(k, t - map_eval(verts, k), w, k0, k1)
        cur.update(clear_violations(k0, k1, lambda x: map_eval(verts, x)))
        worst = None
        for q in knots:
            trial = [x for x in knots if x != q]
            c2, _ = robust_spline(k, t, w, trial)
            v2 = piece_verts(k0, k1, trial, c2)
            gain = local_gain(k, t, w, verts, v2, q)
            v = violations(k, t - map_eval(v2, k), w, k0, k1)
            v.update(clear_violations(k0, k1, lambda x: map_eval(v2, x)))
            if q in _MODE["forceKnots"]:
                continue
            worse = [x - cur.get(key, 0.0) for key, x in v.items() if key not in cur or x > cur[key] + 0.0002]
            needed = bool(worse)
            if (not needed or (gain < PRUNE_P90_MS / 1000 and max(worse) < PRUNE_KEEP_EXCESS_S)) and not guard_break(k, t - map_eval(v2, k), w, k0, k1, t - map_eval(verts, k)):
                if worst is None or gain < worst[0]:
                    worst = (gain, q)
        if worst is None:
            break
        knots = [x for x in knots if x != worst[1]]
    coef, _ = robust_spline(k, t, w, knots)
    return knots, coef


def piece_verts(k0, k1, knots, coef) -> list[tuple[float, float]]:
    vb = np.array([k0] + list(knots) + [k1], float)
    return list(zip(vb.tolist(), (spline_basis(vb, list(knots)) @ coef).tolist()))


def clear_violations(k0: float, k1: float, map_fn) -> dict[tuple[float, int], float]:
    """Spans the map misses on a clear pulse: 8-beat spans (every 4 beats) with >= 6 tracked beats on a clear beat
    activation (_MODE["clear"]) whose refined beats sit off the map, against the piece's median, by more than
    max(CLEAR_MS, NOISE_K x SE). The attacks there may lie outside the observation window of a map seeded off."""
    cf = _MODE.get("clear")
    if cf is None:
        return {}
    kc, tc = cf()
    m = (kc >= k0) & (kc <= k1)
    if m.sum() < 6:
        return {}
    kc, tc = kc[m], tc[m]
    rc = tc - np.asarray(map_fn(kc), float)
    rc = rc - float(np.median(rc))
    keep = np.abs(rc) < 0.08
    kc, rc = kc[keep], rc[keep]
    out = {}
    for b0 in np.arange(k0, k1 + 1, 4):
        mm = (kc >= b0) & (kc < b0 + 8)
        if mm.sum() >= 6:
            md, thr = abs(float(np.median(rc[mm]))), max(CLEAR_MS / 1000, NOISE_K * block_se(rc[mm]))
            if md > thr:
                out[(float(b0), 8)] = md - thr
    return out


def guard_break(k, r, w, k0, k1, r_before=None) -> bool:
    """Would residuals r break the guard: a 16-beat block (every 8 beats) with >= ANCHOR_MIN attack observations
    (w >= 1, |r| <= 60 ms) whose median is significant (> max(KNOT_MS, NOISE_K SE)) and > 0.9 GUARD_BLOCK_MS
    (and was not already so with r_before)."""
    def bad(rr):
        out = set()
        for b0 in np.arange(k0, k1 + 1, BLOCK // 2):
            m = (w >= 1.0) & (k >= b0) & (k < b0 + BLOCK) & (np.abs(rr) <= 0.06)
            if m.sum() >= ANCHOR_MIN:
                md = abs(float(np.median(rr[m])))
                if md > max(KNOT_MS / 1000, NOISE_K * block_se(rr[m])) and md > 0.9 * GUARD_BLOCK_MS / 1000:
                    out.add(float(b0))
        return out
    return bool(bad(r) - (bad(r_before) if r_before is not None else set()))


def local_gain(k, t, w, verts, verts_without, q, span: float = PRUNE_SPAN) -> float:
    """How much a map vertex at beat q lowers the p90 |residual| (s) of the observations within +-span beats
    (the attack observations, w >= 1, when there are >= 8, else the reliable ones) against the map without it."""
    near = np.abs(k - q) <= span
    m = near & (w >= 1.0)
    if m.sum() < 8:
        m = near & (w >= 0.5)
    if m.sum() < 4:
        return 0.0
    a = np.percentile(np.abs(t[m] - map_eval(verts, k[m])), 90)
    b = np.percentile(np.abs(t[m] - map_eval(verts_without, k[m])), 90)
    return float(b - a)


def prune_vertices(k, t, w, verts: list[tuple[float, float]]) -> list[tuple[float, float]]:
    """Rubato maps (A2): inner vertices are removed, the least useful first, while removing one (the straight
    segment between its neighbours) raises the p90 of the observations within +-PRUNE_SPAN beats by less than
    PRUNE_P90_MS."""
    verts = list(verts)
    while len(verts) > 2:
        best = None
        for i in range(1, len(verts) - 1):
            g = local_gain(k, t, w, verts, verts[:i] + verts[i + 1:], verts[i][0])
            if g < PRUNE_P90_MS / 1000 and (best is None or g < best[0]):
                best = (g, i)
        if best is None:
            break
        verts.pop(best[1])
    return verts


def nice_bpm(b: float, nbeats: int) -> float:
    """Snap a period to a round BPM when the grid moves < 2 ms over `nbeats` beats."""
    bpm = 60.0 / b
    for cand in (round(bpm), round(bpm * 2) / 2, round(bpm, 1), round(bpm, 2), round(bpm, 3)):
        if nbeats * abs(60.0 / cand - b) < 0.002:
            return float(cand)
    return round(bpm, 6)


def rubato_piece(k, t, w, k0: float, k1: float) -> tuple[np.ndarray, np.ndarray]:
    """Rubato map of one piece: a vertex on every beat, fitted as a robust smoothing spline (second-difference
    penalty), as smooth as the attack observations (w >= 1) allow at p95 <= RUBATO_P95_MS. -> (beats, times)"""
    from scipy import sparse
    from scipy.sparse.linalg import spsolve

    J = np.arange(int(np.floor(k0)), int(np.floor(k1)) + 2, dtype=float)
    n = J.size
    x = np.clip(k - J[0], 0.0, n - 1 - 1e-9)
    i = np.floor(x).astype(int)
    fr = x - i
    rows = np.arange(k.size)
    A = sparse.csr_matrix((np.concatenate([1 - fr, fr]), (np.concatenate([rows, rows]), np.concatenate([i, i + 1]))), shape=(k.size, n))
    D = sparse.diags([np.ones(n - 2), -2 * np.ones(n - 2), np.ones(n - 2)], [0, 1, 2], shape=(n - 2, n))
    P = (D.T @ D).tocsc()
    prec = w >= 1.0
    scale = float(w.sum()) / n

    def solve(lam):
        ww = w.copy()
        for _ in range(6):
            M = (A.T @ sparse.diags(ww) @ A).tocsc() + lam * scale * P
            T = spsolve(M, A.T @ (ww * t))
            r = t - A @ T
            s = max(1.4826 * float(np.median(np.abs(r[prec]))) if prec.any() else 0.0, 0.004)
            ww = w * np.clip(1 - (r / (4.685 * s)) ** 2, 0, None) ** 2
        return T, r

    T, r = solve(1e4)
    for lam in np.logspace(4, -3, 29):
        T, r = solve(lam)
        if not prec.any() or np.percentile(np.abs(r[prec]), 95) <= RUBATO_P95_MS / 1000:
            break
    return J, T


def simplify(J: np.ndarray, T: np.ndarray, tol: float = SIMPLIFY_MS / 1000) -> list[int]:
    """Indices of the vertices to keep: Douglas-Peucker on the beat -> time polyline (every removed vertex is
    reproduced within tol by the line through the kept ones)."""
    keep = {0, J.size - 1}
    stack = [(0, J.size - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        line = T[a] + (J[a + 1:b] - J[a]) * (T[b] - T[a]) / (J[b] - J[a])
        e = np.abs(T[a + 1:b] - line)
        m = int(np.argmax(e))
        if e[m] > tol:
            keep.add(a + 1 + m)
            stack += [(a, a + 1 + m), (a + 1 + m, b)]
    return sorted(keep)


def build_map(k, t, w, edits, bpb: int, phase: int, p: float, rubato: bool = False) -> tuple[list[tuple[float, float]], list[dict]]:
    """Vertices (beat label, time s) of the continuous piecewise-linear map + per-piece info."""
    bounds = [float(np.floor(k.min()))] + [float(e["beat"]) for e in edits] + [float(np.floor(k.max())) + 1]
    verts: list[tuple[float, float]] = []
    info = []
    for pi in range(len(bounds) - 1):
        k0, k1 = bounds[pi], bounds[pi + 1] - 1
        m = (k >= k0) & (k <= k1 + 0.999)
        kk, tt, ww = k[m], t[m], w[m]
        if rubato and kk.size >= 8:
            J, T = rubato_piece(kk, tt, ww, k0, k1)
            sel = simplify(J[:-1], T[:-1])
            pv = prune_vertices(kk, tt, ww, [(float(J[s]), float(T[s])) for s in sel])
            verts += pv
            info.append({"fromBeat": int(k0), "toBeat": int(k1), "knots": [int(v[0]) for v in pv[1:-1]], "rubato": True})
            continue
        if np.unique(np.round(kk)).size < 2:  # (a piece without observations) keeps the song's beat period
            coef = np.array([float(np.median(tt - p * kk)) if tt.size else 0.0, p])
            knots = []
        else:
            knots, coef = fit_piece(kk, tt, ww, k0, k1, lambda c: (c - phase) % bpb == 0)
        if not knots and kk.size >= 2:  # one tempo: round BPM when the error stays < 2 ms over the piece and adds no violation
            b = 60.0 / nice_bpm(coef[1], int(k1 - k0 + 1))
            rel = ww >= 0.5
            a = float(np.median((tt - b * kk)[rel])) if rel.sum() >= 4 else coef[0] + (coef[1] - b) * kk.mean()
            before = violations(kk, tt - (coef[0] + coef[1] * kk), ww, k0, k1)
            after = violations(kk, tt - (a + b * kk), ww, k0, k1)
            if all(key in before and x <= before[key] + 0.0002 for key, x in after.items()):
                coef = np.array([a, b])
        ev = lambda x: float((spline_basis(np.array([float(x)]), knots) @ coef)[0])  # noqa: E731
        pts = [int(np.floor(k0))] + [int(c) for c in knots] + [int(np.floor(k1))]
        verts += [(float(x), ev(x)) for x in pts]
        info.append({"fromBeat": int(k0), "toBeat": int(k1), "knots": [int(c) for c in knots]})
    # merge duplicate vertices, keep order
    verts.sort()
    out: list[tuple[float, float]] = []
    for v in verts:
        if out and abs(v[0] - out[-1][0]) < 1e-9:
            continue
        out.append(v)
    return out, info


def map_eval(verts: list[tuple[float, float]], x) -> np.ndarray:
    vb = np.array([v[0] for v in verts])
    vt = np.array([v[1] for v in verts])
    x = np.asarray(x, float)
    i = np.clip(np.searchsorted(vb, x, side="right") - 1, 0, vb.size - 2)
    return vt[i] + (x - vb[i]) * (vt[i + 1] - vt[i]) / (vb[i + 1] - vb[i])


def verts_to_timing(verts, shift: float) -> dict:
    """Chart timing (beat = label - shift) from map vertices: a {beat, bpm} point wherever the slope changes."""
    pts = []
    for i in range(len(verts) - 1):
        (b0, t0), (b1, t1) = verts[i], verts[i + 1]
        bpm = round(60.0 * (b1 - b0) / (t1 - t0), 6)
        beat = max(0.0, b0 - shift)
        if pts and abs(pts[-1]["bpm"] - bpm) < 1e-6:
            continue
        if not pts:
            beat = 0.0
        pts.append({"beat": int(round(beat)) if abs(beat - round(beat)) < 1e-9 else beat, "bpm": bpm})
    off = float(map_eval(verts, [shift])[0]) * 1000
    return {"offsetMs": round(off, 3), "bpms": pts}


def attack_observations(verts, edits, lo, hi, anchors, strong, p, dur, half_ok, rubato):
    """Attacks next to the ticks of the current map: within the tracked span (labels lo..hi) the attacks
    within min(p/16, 25 ms) of a beat (label j) or, when half_ok, a half-beat (j + 0.5; not inside an edit's
    one-beat transition); outside it (intros/outros the tracker missed) only strong attacks on beats. Rubato
    songs: beats only, within p/12. -> (labels, times, kind): kind 3/4 strong attack on a beat/half-beat,
    5/6 other anchor attack on a beat/half-beat."""
    win = p / 12 if rubato else min(p / 16, 0.025)
    j_all = np.arange(int(np.floor(lo)) - 64, int(np.floor(hi)) + 65, dtype=float)
    trans = {float(e["beat"]) - 0.5 for e in edits}
    others = np.setdiff1d(anchors, strong)
    ks, ts, kinds = [], [], []
    for off in (0.0, 0.5):
        if off and (rubato or not half_ok):
            continue
        jj = j_all + off
        jj = jj[np.array([x not in trans for x in jj], bool)]
        g = map_eval(verts, jj)
        inside = (jj >= lo) & (jj <= hi)
        ok = (g > 0.02) & (g < dur - 0.02) & (inside | (off == 0.0))
        jj, g, inside = jj[ok], g[ok], inside[ok]
        for att, sel, kind in ((strong, np.ones(jj.size, bool), 3), (others, inside, 5)):
            if att.size == 0 or not sel.any():
                continue
            d = O.nearest(att, g[sel])
            m = np.abs(d) <= win
            ks.append(jj[sel][m])
            ts.append((g[sel] + d)[m])
            kinds.append(np.full(int(m.sum()), kind + (1 if off else 0)))
    if not ks:
        return np.zeros(0), np.zeros(0), np.zeros(0, int)
    k, t, kd = np.concatenate(ks), np.concatenate(ts), np.concatenate(kinds)
    o = np.lexsort((kd, k))  # per tick: the strong attack first
    k, t, kd = k[o], t[o], kd[o]
    first = np.ones(k.size, bool)
    first[1:] = np.diff(k) > 1e-9  # one attack per tick
    k, t, kd = k[first], t[first], kd[first]
    _, u = np.unique(np.round(t, 6), return_index=True)  # one tick per attack
    u = np.sort(u)
    return k[u], t[u], kd[u]


def swing_offset(verts, k_att, t_att, kind) -> float | None:
    """Median residual of the half-beat attacks minus that of the beat attacks (s); strong attacks when there
    are enough, else all."""
    r = t_att - map_eval(verts, k_att)
    for on_k, half_k in (((3,), (4,)), ((3, 5), (4, 6))):
        on, half = r[np.isin(kind, on_k)], r[np.isin(kind, half_k)]
        if on.size >= 20 and half.size >= 20:
            return float(np.median(half) - np.median(on))
    return None


def class_offsets(verts, ka, ta, kd, hi_only, k0, t0, w0, s0, p) -> dict[int, float]:
    """Song-wide offset (s) of each observation class against the strong (kick/snare) attacks, from the 16-beat
    blocks where both occur (weighted median of the block median differences; song-wide medians when fewer
    than 3 such blocks). Classes: 0 strong attacks (and the tracker's strong-attack observations), 1 other
    anchor attacks with a low/mid peak, 2 high-band-only anchor attacks, 3 refined tracker beats."""
    ca = np.where(np.isin(kd, (3, 4)), 0, np.where(np.isin(np.round(ta, 6), hi_only), 2, 1))
    rel = w0 >= 0.5
    k = np.concatenate([ka, k0[rel]])
    t = np.concatenate([ta, t0[rel]])
    c = np.concatenate([ca, np.where(s0[rel] >= 1, 0, 3)])
    r = t - map_eval(verts, k)
    ok = np.abs(r) <= p / 8
    k, r, c = k[ok], r[ok], c[ok]
    blk = np.floor(k / BLOCK)
    off = {0: 0.0}
    for cl in (1, 2, 3):
        diffs, wts = [], []
        for b in np.unique(blk[c == cl]):
            m0, m1 = (blk == b) & (c == 0), (blk == b) & (c == cl)
            if m0.sum() >= 2 and m1.sum() >= 2:
                diffs.append(float(np.median(r[m1]) - np.median(r[m0])))
                wts.append(float(min(m0.sum(), m1.sum())))
        if len(diffs) >= 3:
            o = np.argsort(diffs)
            cw = np.cumsum(np.array(wts)[o])
            v = float(np.array(diffs)[o][np.searchsorted(cw, cw[-1] / 2)])
        elif (c == 0).sum() >= 20 and (c == cl).sum() >= 20:
            v = float(np.median(r[c == cl]) - np.median(r[c == 0]))
        else:
            v = 0.0
        off[cl] = float(np.clip(v, -CLASS_MAX_S, CLASS_MAX_S))
    return off


def anchor_fit(trk, edits, anchors, strong, p, bpb, phase, dur, rubato, iters: int = 6, hi_only=None):
    """Map from attack observations, refitted until the set of attached attacks is stable. Per 16-beat block:
    half-beat attacks only when it has < ANCHOR_MIN beat attacks and they agree with those (no local swing);
    the strong attacks when it has >= STRONG_MIN of them, else also the other anchor attacks; the tracker's
    strong-attack observations (weight 1) everywhere, its refined beats (trk = labels, times, weights, sources;
    they seed the first map) only when the attacks are still fewer than ANCHOR_MIN. -> (k, t, w, src, verts, pieces, info)"""
    k0, t0, w0, s0 = trk
    verts, pieces = build_map(k0, t0, w0, edits, bpb, phase, p, rubato)
    lo, hi = float(k0.min()), float(k0.max())
    half_ok = not rubato
    swing = None
    prev = None
    res = (k0, t0, w0, s0)
    n_str = n_oth = n_trk = n_anch = 0
    hi_only = np.zeros(0) if hi_only is None else np.round(hi_only, 6)
    offs = {0: 0.0, 1: 0.0, 2: 0.0, 3: 0.0}
    for it in range(iters):
        ka, ta, kd = attack_observations(verts, edits, lo, hi, anchors, strong, p, dur, half_ok, rubato)
        # A1: each observation class is moved by its song-wide offset against the strong attacks, so a switch of
        # classes between blocks cannot bend the map
        offs = class_offsets(verts, ka, ta, kd, hi_only, k0, t0, w0, s0, p)
        ca = np.where(np.isin(kd, (3, 4)), 0, np.where(np.isin(np.round(ta, 6), hi_only), 2, 1))
        ta = ta - np.array([offs[int(x)] for x in ca]) if ta.size else ta
        t0n = t0 - np.where(s0 >= 1, 0.0, offs[3])
        if it == 0 and half_ok:
            swing = swing_offset(verts, ka, ta, kd)
            if swing is None or abs(swing) * 1000 > SWING_MS:
                half_ok = False
                sel = np.isin(kd, (3, 5))
                ka, ta, kd = ka[sel], ta[sel], kd[sel]
        blk = np.floor(ka / BLOCK)
        if half_ok:  # half-beat attacks only where the beats lack attacks, and not where they sit off them
            r = ta - map_eval(verts, ka)
            onb, hb = np.isin(kd, (3, 5)), np.isin(kd, (4, 6))
            drop = np.zeros(ka.size, bool)
            for b in np.unique(blk[hb]):
                mb, mh = onb & (blk == b), hb & (blk == b)
                if mb.sum() >= ANCHOR_MIN:
                    drop |= mh
                elif mb.sum() >= 3 and mh.sum() >= 3:
                    dd = abs(float(np.median(r[mh]) - np.median(r[mb])))
                    if dd > max(SWING_MS / 1000, NOISE_K * float(np.hypot(block_se(r[mh]), block_se(r[mb])))):
                        drop |= mh
            ka, ta, kd, blk = ka[~drop], ta[~drop], kd[~drop], blk[~drop]
        strong_m = np.isin(kd, (3, 4))
        ub, cnt = np.unique(blk[strong_m], return_counts=True)
        strong_blocks = set(ub[cnt >= STRONG_MIN].tolist())
        use_a = strong_m | ~np.isin(blk, list(strong_blocks))
        ka, ta, kd, blk = ka[use_a], ta[use_a], kd[use_a], blk[use_a]
        ub, cnt = np.unique(blk, return_counts=True)
        anchored = set(ub[cnt >= ANCHOR_MIN].tolist())
        # the tracker's strong-attack observations stay everywhere (the attack sits on a tracked beat); its
        # refined beats only in blocks without enough attacks
        use = ~np.isin(np.floor(k0 / BLOCK), list(anchored)) | (w0 >= 1.0)
        # a tracker observation on an attack observation's tick is replaced by it
        use &= ~np.isin(np.round(k0 * 2).astype(int), np.round(ka * 2).astype(int))
        k = np.concatenate([ka, k0[use]])
        t = np.concatenate([ta, t0n[use]])
        w = np.concatenate([np.ones(ka.size), w0[use]])
        s = np.concatenate([kd, s0[use]])
        o = np.argsort(k, kind="stable")
        res = (k[o], t[o], w[o], s[o])
        n_str, n_oth, n_trk, n_anch = int(np.isin(kd, (3, 4)).sum()), int(np.isin(kd, (5, 6)).sum()), int(use.sum()), len(anchored)
        sig = (tuple(np.round(ka * 2).astype(int).tolist()), tuple(np.round(ta * 1e4).astype(int).tolist()))
        verts, pieces = build_map(*res[:3], edits, bpb, phase, p, rubato)
        if sig == prev:
            break
        prev = sig
    info = {"halfBeatAttacks": bool(half_ok), "swingMs": None if swing is None else round(swing * 1000, 2),
            "anchoredBlocks": n_anch, "strongObs": n_str, "otherAttackObs": n_oth, "trackerObs": n_trk,
            "classOffsetsMs": {["strong", "otherAttack", "highOnly", "refinedBeat"][c]: round(v * 1000, 2) for c, v in offs.items()}}
    return (*res, verts, pieces, info)


def evidence(g: np.ndarray, a: np.ndarray | None, att: np.ndarray) -> np.ndarray:
    """Per grid time: beat activation + HIT_W when an attack lies within HIT_S (the local evidence for a beat)."""
    e = act_at(a, g) if a is not None else np.zeros(np.size(g))
    return e + HIT_W * (np.abs(O.nearest(att, np.asarray(g, float))) <= HIT_S)


def side_maps(verts, e: float):
    """The map's vertices left of an edit at beat e (up to e - 1) and right of it (from e); each side extends
    linearly beyond its ends. -> (left, right) or None."""
    L = [v for v in verts if v[0] <= e - 1 + 1e-9]
    R = [v for v in verts if v[0] >= e - 1e-9]
    return (L, R) if len(L) >= 2 and len(R) >= 2 else None


def place_edits(verts, edits, a, att, lo, hi) -> list[dict]:
    """A4: each edit (except the phase guard's) moves to the beat where the evidence (activation + attacks) of
    the map left of it (extended) switches to the map right of it, searched +-EDIT_SCAN beats (between the
    neighbouring edits). On a plateau (no evidence either way, e.g. a pulse-less break) the latest beat is
    taken, so the new phase is measured right where the music resumes. -> log rows"""
    log = []
    for i, ed in enumerate(edits):
        if ed.get("phase"):
            continue
        e = int(ed["beat"])
        sm = side_maps(verts, e)
        if sm is None:
            continue
        prv = int(edits[i - 1]["beat"]) if i else int(np.floor(lo))
        nxt = int(edits[i + 1]["beat"]) if i + 1 < len(edits) else int(np.floor(hi))
        c0, c1 = max(e - EDIT_SCAN, prv + 2), min(e + EDIT_SCAN, nxt - 2)
        if c1 <= c0:
            continue
        J = np.arange(c0 - 8, c1 + 8, dtype=float)
        el, er = evidence(map_eval(sm[0], J), a, att), evidence(map_eval(sm[1], J), a, att)
        cand = np.arange(c0, c1 + 1)
        sc = np.array([el[J < c].sum() + er[J >= c].sum() for c in cand])
        old = float(sc[cand == e][0]) if (cand == e).any() else -np.inf
        best = int(cand[np.flatnonzero(sc >= sc.max() - 0.02)[-1]])
        if sc.max() < old + EDIT_MOVE_MIN and old < sc.max() - 0.02:
            best = e  # not clearly better elsewhere
        log.append({"beat": e, "kind": "placed", "toBeat": best, "score": round(float(sc.max()), 2),
                    "scoreAtOld": round(float(sc[cand == e][0]), 2) if (cand == e).any() else None})
        ed["beat"] = best
    edits.sort(key=lambda x: x["beat"])
    return log


def half_edit_checks(verts, edits, a, strong, p, hi) -> tuple[list[tuple[int, int, float]], list[dict]]:
    """A4: a half-beat edit (and the half-beat edit that undoes it) is dropped when the strong attacks contradict
    the phase it starts: over its span (to the edit that undoes it, else 32 beats) more kick/snare attacks within
    15 ms of the old phase's beats than of the new phase's (>= 3). Only a pair, or the song's last edit, can be
    dropped cleanly; otherwise the evidence is only logged (manual route). -> ([(from, to, relabel)], log)"""
    drops, log = [], []
    i = 0
    while i < len(edits):
        ed = edits[i]
        f = float(ed["stepBeats"])
        if abs(abs(f) - 0.5) >= 0.12:
            i += 1
            continue
        e = int(ed["beat"])
        nx = edits[i + 1] if i + 1 < len(edits) else None
        pair = nx is not None and abs(abs(float(nx["stepBeats"])) - 0.5) < 0.12 and nx["beat"] - e <= 64 \
            and abs(f + float(nx["stepBeats"])) < 0.12
        end = int(nx["beat"]) if nx is not None else int(np.floor(hi)) + 1
        J = np.arange(e, min(end, e + 32) if not pair else end, dtype=float)
        if J.size < 4:
            i += 1
            continue
        g_new = map_eval(verts, J)
        g_old = g_new - f * p
        h_new = int((np.abs(O.nearest(strong, g_new)) <= 0.015).sum())
        h_old = int((np.abs(O.nearest(strong, g_old)) <= 0.015).sum())
        a_new = float(act_at(a, g_new).mean()) if a is not None else 0.0
        a_old = float(act_at(a, g_old).mean()) if a is not None else 0.0
        ev = {"beats": int(J.size), "hitsNew": h_new, "hitsOld": h_old, "actNew": round(a_new, 3), "actOld": round(a_old, 3)}
        ed["evidence"] = ev
        contra = h_old > h_new and h_old >= 3
        row = {"beat": e, "kind": "halfEditCheck", "pair": bool(pair), **ev}
        if contra and (pair or nx is None):
            drops.append((e, end, 0.5 * float(np.sign(f))))
            row["dropped"] = True
            if pair:
                row["droppedWith"] = int(nx["beat"])
                i += 1
        elif contra or h_new == h_old:
            row["manual"] = True  # attacks contradict or cannot tell, and the edit cannot be dropped cleanly
        log.append(row)
        i += 1
    return drops, log


def excursions(verts, edits) -> list[tuple[int, int]]:
    """A3: short tempo stretches of a (non-rubato) map: a segment of < EXCURSION_LEN beats between two vertices
    whose tempo deviates > EXCURSION_DEV from both neighbouring segments, with an accumulated drift against them
    > EXCURSION_DRIFT beat (an edit's one-beat transition is not one). -> [(first beat, end beat)]"""
    out = []
    trans = {int(e["beat"]) - 1 for e in edits}
    for i in range(1, len(verts) - 2):
        (b0, t0), (b1, t1) = verts[i], verts[i + 1]
        if b1 - b0 >= EXCURSION_LEN or int(round(b0)) in trans:
            continue
        per = (t1 - t0) / (b1 - b0)
        pl = (verts[i][1] - verts[i - 1][1]) / (verts[i][0] - verts[i - 1][0])
        pr = (verts[i + 2][1] - verts[i + 1][1]) / (verts[i + 2][0] - verts[i + 1][0])
        if int(round(verts[i - 1][0])) in trans or int(round(b1)) in trans:
            continue
        dev = min(abs(per / pl - 1), abs(per / pr - 1))
        drift = (b1 - b0) * min(abs(per - pl) / pl, abs(per - pr) / pr)
        if dev > EXCURSION_DEV and drift > EXCURSION_DRIFT:
            out.append((int(round(b0)), int(round(b1))))
    return out


def excursion_edit(verts, b0: int, b1: int, a, att, lo, hi, edits) -> tuple[int, float, float] | None:
    """A3: the best one-beat edit that replaces the short stretch b0..b1: the map left of b0 (extended) up to the
    edit, the map right of b1 (extended back) from it, the edit beat searched from b0 - 24 to b1 + 8 by the
    evidence (activation + attacks) over b0 - 24 .. b1 + 24. -> (edit beat, its score, the stretch's score)"""
    L = [v for v in verts if v[0] <= b0 + 1e-9]
    R = [v for v in verts if v[0] >= b1 - 1e-9]
    if len(L) < 2 or len(R) < 2:
        return None
    prv = max([int(e["beat"]) for e in edits if e["beat"] <= b0] + [int(np.floor(lo))])
    nxt = min([int(e["beat"]) for e in edits if e["beat"] > b1] + [int(np.floor(hi))])
    J = np.arange(max(b0 - 24, prv), min(b1 + 24, nxt), dtype=float)
    if J.size < 16:
        return None
    el, er = evidence(map_eval(L, J), a, att), evidence(map_eval(R, J), a, att)
    keep = float(evidence(map_eval(verts, J), a, att).sum())
    cand = np.arange(max(b0 - 24, prv + 2), min(b1 + 8, nxt - 2) + 1)
    if cand.size == 0:
        return None
    sc = np.array([el[J < c].sum() + er[J >= c].sum() for c in cand])
    j = int(np.flatnonzero(sc >= sc.max() - 0.02)[-1])
    return int(cand[j]), float(sc[j]), keep


def half_beat_runs(verts, lo, hi, a, edits, done=()) -> list[tuple[int, int, float]]:
    """Runs of >= PHASE_RUN beats where the beat activation sits on the map's half-beats (mean activation at
    the half-beats >= PHASE_RATIO x that at the beats over the run). Boundaries: the maximum-sum segment of
    (half - beat) activation. -> [(first beat, end beat (exclusive), ratio)]"""
    if a is None:
        return []
    jj = np.arange(int(np.ceil(lo)), int(np.floor(hi)) + 1, dtype=float)
    if jj.size < PHASE_RUN:
        return []
    on = act_at(a, map_eval(verts, jj))
    half = act_at(a, map_eval(verts, jj + 0.5))
    d = half - on
    ok = np.ones(jj.size, bool)
    for e in edits:  # one-beat transitions have no half-beat
        ok &= jj != e["beat"] - 1
    for s, e in done:
        ok &= ~((jj >= s - 8) & (jj < e + 8))
    runs = []
    for _ in range(12):
        best, cur, st = (0.0, -1, -1), 0.0, 0
        for i in range(jj.size):
            if not ok[i]:
                cur, st = 0.0, i + 1
                continue
            if cur <= 0:
                cur, st = 0.0, i
            cur += d[i]
            if cur > best[0]:
                best = (cur, st, i + 1)
        if best[1] < 0:
            break
        s, e = best[1], best[2]
        ratio = float(half[s:e].mean() / max(on[s:e].mean(), 1e-3))
        if e - s >= PHASE_RUN and ratio >= PHASE_RATIO and half[s:e].mean() >= PHASE_MIN_ACT:
            runs.append((int(jj[s]), int(jj[e - 1]) + 1, round(ratio, 2)))
        ok[s:e] = False
    return sorted(runs)


def phase_blocks(timing: dict, a: np.ndarray | None, last_beat: int) -> list[list[float]]:
    """Per 16-beat block of chart beats: [beat, mean activation at the beats, at the half-beats, ratio]."""
    if a is None:
        return []
    out = []
    for b0 in range(0, last_beat + 1, BLOCK):
        jj = np.arange(b0, min(b0 + BLOCK, last_beat + 1), dtype=float)
        if jj.size < 8:
            continue
        on = act_at(a, beat_times(timing, jj)).mean()
        half = act_at(a, beat_times(timing, jj + 0.5)).mean()
        out.append([b0, round(float(on), 3), round(float(half), 3), round(float(on / max(half, 1e-3)), 2)])
    return out


def bar_phase(k, rt, act, bpb: int) -> tuple[int, list[float]]:
    """Beat phase (label mod bpb) whose beats carry the most madmom downbeat activation."""
    integ = np.abs(k - np.round(k)) < 1e-6
    if act is None or not integ.any():
        return 0, []
    fr = np.clip(np.round(rt[integ] * 100).astype(int), 0, act.shape[0] - 1)
    a = act[:, 1]
    loc = np.array([a[max(0, f - 2):f + 3].max() for f in fr])
    kk = np.round(k[integ]).astype(int)
    sc = [float(loc[(kk - ph) % bpb == 0].sum()) for ph in range(bpb)]
    return int(np.argmax(sc)), [round(x, 2) for x in sc]


def fit_timing(cand: dict, rt: np.ndarray, conf: np.ndarray, act: np.ndarray | None, bpb: int, dur: float, settings: dict) -> dict:
    """Timing map (see _fit_timing). The strict knot pruning (A2) is used unless its map fails the guard; then the
    map is refitted with the plain pruning (fit.pruneFallback), then with knots every 2 beats around the anchored
    beats the map misses (fit.guardRepairBeats). A map with trapped beats (fit.trapBeats) is refitted once with
    knots every 2 beats around them, kept when it passes the guard with fewer trapped beats (fit.trapRepairBeats)."""
    def run(strict: bool, forced: list[float]) -> dict:
        _MODE["strictPrune"], _MODE["forceKnots"] = strict, sorted(forced)
        r = _fit_timing(cand, rt, conf, act, bpb, dur, settings)
        r["fit"]["pruneFallback"] = not strict
        return r

    def knots_around(beats: list[float]) -> list[float]:
        out: list[float] = []
        for c in sorted({float(round(kk) + d) for kk in beats for d in (-4, -2, 0, 2, 4)}):
            if not out or c - out[-1] >= 2:
                out.append(c)
        return out

    try:
        res, strict, forced = run(True, []), True, []
        if not res["fit"]["ok"]:
            res2 = run(False, [])
            if res2["fit"]["ok"]:
                res, strict = res2, False
            else:
                # guard repair (a rubato passage the bar-line knots cannot follow), up to 3 rounds
                best, worst_all = res, []
                for _ in range(3):
                    worst_all += [kk for kk, r in best["fit"].get("anchoredWorstK", []) if abs(r) > GUARD_P95_MS]
                    if not worst_all:
                        break
                    res3 = run(True, knots_around(worst_all))
                    res3["fit"]["guardRepairBeats"] = [round(float(x), 1) for x in worst_all]
                    best = res3
                    if res3["fit"]["ok"]:
                        res, forced = res3, knots_around(worst_all)
                        break
        if not res["fit"]["ok"] and any(settings.get(x) for x in ("editOverrides", "dropTempoPointsS", "extendBackFromS")) and not _MODE.get("noMods"):
            _MODE["noMods"] = True
            try:
                res0 = fit_timing(cand, rt, conf, act, bpb, dur, settings)
            finally:
                _MODE["noMods"] = False
            res0["fit"]["mapModsRejected"] = True
            return res0
        trap = res["fit"].get("trapK") or []
        if res["fit"]["ok"] and trap:
            res4 = run(strict, sorted(set(forced) | set(knots_around(trap))))
            if res4["fit"]["ok"] and len(res4["fit"].get("trapK") or []) < len(trap):
                res4["fit"]["trapRepairBeats"] = res["fit"]["trapBeats"]
                res = res4
            else:
                res["fit"]["trapRepairRejected"] = True
        return res
    finally:
        _MODE["strictPrune"], _MODE["forceKnots"], _MODE["clear"] = True, [], None


def _fit_timing(cand: dict, rt: np.ndarray, conf: np.ndarray, act: np.ndarray | None, bpb: int, dur: float, settings: dict) -> dict:
    """Timing map of a song from its attack candidates, refined tracked beats and beat activation (steps 4-7
    of the module doc). -> dict(timing, fit, kc (chart beats of the observations), ot, ow, osrc, shift, p)"""
    a = beat_activation(act)
    tb = cand.get("t_body")
    if tb is not None:  # A1: the map is anchored on the body of each attack (onsets.candidates: t_body, else t)
        o = np.argsort(np.asarray(tb), kind="stable")
        n = len(tb)
        cand = {key: (np.asarray(v)[o] if np.ndim(v) == 1 and len(v) == n else v) for key, v in cand.items()}
        cand["t"] = cand["t_body"]
    strong = strong_attacks(cand)
    anchors = anchor_attacks(cand, strong)
    hi_only = anchors[np.isin(np.round(anchors, 6), np.round(cand["t"][(cand["low"] <= 0) & (cand["mid"] <= 0)], 6))]
    rubato = bool(settings.get("rubato"))
    keep, k = label_beats(rt)
    rt, conf = rt[keep], conf[keep]
    good = conf >= 1.15
    if a is not None:  # no pulse there: the tracker's beat is a guess
        good &= act_at(a, rt) >= PULSE_MIN_ACT
    ot, ow, osrc = observations(rt, good, strong)
    p = float(np.median(np.diff(rt) / np.diff(k)))
    k, kept, edits, steplog = resolve_steps(k, ot, ow, p, strong, anchors, a)
    if rubato and edits:  # rubato: the smooth map follows tempo drift; a phase step there is not an edit
        steplog.append({"beat": int(edits[0]["beat"]), "kind": "rubatoNoEdit", "edits": [[int(e["beat"]), e["stepBeats"]] for e in edits]})
        edits = []
    rt, conf, ot, ow, osrc = rt[kept], conf[kept], ot[kept], ow[kept], osrc[kept]
    k_rt, good = k.copy(), conf >= 1.15
    if a is not None:
        good &= act_at(a, rt) >= PULSE_MIN_ACT
    clear_rt = (act_at(a, rt, 0.02) >= TRAP_ACT) if (a is not None and not rubato) else np.zeros(rt.size, bool)
    _MODE["clear"] = lambda: (k_rt[clear_rt & (np.abs(k_rt - np.round(k_rt)) < 1e-6)], rt[clear_rt & (np.abs(k_rt - np.round(k_rt)) < 1e-6)])
    phase, phase_scores = bar_phase(k, rt, act, bpb)
    if settings.get("barPhase") is not None:
        phase = int(settings["barPhase"]) % bpb
    trk = (k.copy(), ot, ow, osrc)
    if settings.get("forceKnotsS") and not _MODE.get("noMods"):  # per-song knots (reviewed), as tracked-beat labels
        oo = np.argsort(ot, kind="stable")
        _MODE["forceKnots"] = sorted(set(_MODE["forceKnots"]) | {float(round(np.interp(float(ts), ot[oo], k[oo]))) for ts in settings["forceKnotsS"]})
    done: list[tuple[int, int]] = []
    runs_log: list[dict] = []
    k, ot2, ow2, osrc2, verts, pieces, ainfo = anchor_fit(trk, edits, anchors, strong, p, bpb, phase, dur, rubato, hi_only=hi_only)
    for it in range(3):
        runs = half_beat_runs(verts, trk[0].min(), trk[0].max(), a, edits, done)
        if not runs:
            break
        for s, e, ratio in runs:
            done.append((s, e))
            entry = {"fromBeat": s, "toBeat": e, "ratio": ratio}
            kt = trk[0].copy()
            near = [x for x in edits if not x.get("phase") and abs(abs(x["stepBeats"]) - 0.5) < 0.12 and 0 <= s - x["beat"] <= 2]
            if near:
                # the half-beat edit just before the run put the map on the off-beats: it moves to the run's end
                # (the tracker's beats in between become half-beat observations of the continued grid)
                x = near[0]
                f, kb = x["stepBeats"], x["beat"]
                m = (kt >= kb) & (kt < e)
                kt[m] += 0.5 * np.sign(f)
                keepm = np.ones(kt.size, bool)
                ed2 = sorted([y for y in edits if y is not x] + [{"beat": int(e), "stepBeats": f, "phase": True}], key=lambda y: y["beat"])
                checks, krange, kshift = [(e, f)], (kb, e), 0.5 * np.sign(f)
                entry["movedEditFrom"] = int(kb)
            else:
                # relabel the tracker's observations in [s, e) as half-beats, a half-beat edit at each end
                # (by half a beat when the tracker stayed on the map's phase; not at all when it already moved to the
                # half-beats with the activation: the shift is measured on the tracker's observations)
                m = (kt >= s) & (kt < e)
                rr = float(np.median((trk[1][m] - map_eval(verts, kt[m])) / p)) if m.any() else 0.0
                dl = float(np.round(2 * rr) / 2 + 0.5)
                kt[m] += dl
                keepm = ~(m & ((kt >= e) | (kt < s)))
                ed2 = sorted(edits + [{"beat": int(b), "stepBeats": st, "phase": True} for b, st in ((s, -0.5), (e, 0.5))
                                      if not any(y["beat"] == b for y in edits)], key=lambda y: y["beat"])
                checks, krange, kshift = [(s, -0.5), (e, 0.5)], (s, e), dl
                entry["relabel"] = dl
            trk2 = (kt[keepm], trk[1][keepm], trk[2][keepm], trk[3][keepm])
            res2 = anchor_fit(trk2, ed2, anchors, strong, p, bpb, phase, dur, rubato, hi_only=hi_only)
            # kept only when the one-beat transitions of the refitted map come out near their nominal length
            tr = [float(np.diff(map_eval(res2[4], [b - 1.0, float(b)]))[0]) / p - (1 + st) for b, st in checks]
            entry["transitionErrBeats"] = [round(v, 3) for v in tr]
            if max(abs(v) for v in tr) > TRANSITION_TOL and not near and abs(tr[0]) <= TRANSITION_TOL:
                # the start holds but the restore does not: the new phase continues to the next edit (no restore)
                nxt = min([int(y["beat"]) for y in edits if y["beat"] > s] + [int(np.floor(trk[0].max())) + 1])
                kt = trk[0].copy()
                m = (kt >= s) & (kt < nxt)
                kt[m] += dl
                keepm = ~(m & ((kt >= nxt) | (kt < s)))
                ed3 = sorted(edits + ([{"beat": int(s), "stepBeats": -0.5, "phase": True}] if not any(y["beat"] == s for y in edits) else []),
                             key=lambda y: y["beat"])
                trk3 = (kt[keepm], trk[1][keepm], trk[2][keepm], trk[3][keepm])
                res3 = anchor_fit(trk3, ed3, anchors, strong, p, bpb, phase, dur, rubato, hi_only=hi_only)
                tr3 = float(np.diff(map_eval(res3[4], [s - 1.0, float(s)]))[0]) / p - 0.5
                entry["openEndedTransitionErr"] = round(tr3, 3)
                if abs(tr3) <= TRANSITION_TOL:
                    entry["openEnded"] = True
                    trk2, ed2, res2, krange = trk3, ed3, res3, (s, nxt)
                    tr = [tr3]
            if max(abs(v) for v in tr) > TRANSITION_TOL:
                entry["rejected"] = True
            else:
                trk, edits = trk2, ed2
                k_rt[(k_rt >= krange[0]) & (k_rt < krange[1])] += kshift
                k, ot2, ow2, osrc2, verts, pieces, ainfo = res2
            runs_log.append(entry)
    lo_k, hi_k = float(trk[0].min()), float(trk[0].max())
    fitargs = (anchors, strong, p, bpb, phase, dur, rubato)
    # A4: half-beat edits whose phase the strong attacks contradict are dropped (with the edit undoing them)
    drops, hlog = half_edit_checks(verts, edits, a, strong, p, hi_k)
    steplog += hlog
    if drops and not rubato:
        kt = trk[0].copy()
        gone = set()
        for row in hlog:
            if row.get("dropped"):
                gone |= {row["beat"]} | ({row["droppedWith"]} if "droppedWith" in row else set())
        for e0, e1, sh in drops:
            kt[(kt >= e0) & (kt < e1)] += sh
            k_rt[(k_rt >= e0) & (k_rt < e1)] += sh
        edits = [x for x in edits if int(x["beat"]) not in gone]
        trk = (kt, trk[1], trk[2], trk[3])
        k, ot2, ow2, osrc2, verts, pieces, ainfo = anchor_fit(trk, edits, *fitargs, hi_only=hi_only)
    # A4: every edit sits where the evidence switches sides
    if not rubato and edits:
        before = [int(x["beat"]) for x in edits]
        plog = place_edits(verts, edits, a, anchors, lo_k, hi_k)
        steplog += plog
        if [int(x["beat"]) for x in edits] != before:
            k, ot2, ow2, osrc2, verts, pieces, ainfo = anchor_fit(trk, edits, *fitargs, hi_only=hi_only)
    # A3: a short tempo stretch is a confirmed tempo change only if the evidence there beats the one-beat edit
    # that replaces it; otherwise the edit goes in (A2 removes the stretch's knots when they are not needed)
    exlog = []
    tried: set[tuple[int, int]] = set()
    for _ in range(4):
        if rubato:
            break
        ex = [x for x in excursions(verts, edits) if x not in tried]
        if not ex:
            break
        b0, b1 = ex[0]
        tried.add((b0, b1))
        best = excursion_edit(verts, b0, b1, a, anchors, lo_k, hi_k, edits)
        row = {"fromBeat": b0, "toBeat": b1}
        if best is None:
            row["verdict"] = "untestable"
            exlog.append(row)
            continue
        e, sc, keep = best
        row.update({"editBeat": e, "editScore": round(sc, 2), "stretchScore": round(keep, 2)})
        if sc < keep + 1.0:
            row["verdict"] = "kept (tempo change)"
            exlog.append(row)
            continue
        L = [v for v in verts if v[0] <= b0 + 1e-9]
        R = [v for v in verts if v[0] >= b1 - 1e-9]
        f = float((map_eval(R, [e])[0] - map_eval(L, [e])[0]) / p)
        ed2 = sorted(edits + [{"beat": int(e), "stepBeats": round(f, 4), "excursion": True}], key=lambda y: y["beat"])
        res2 = anchor_fit(trk, ed2, *fitargs, hi_only=hi_only)
        J = np.arange(max(b0 - 24, lo_k), min(b1 + 24, hi_k), dtype=float)
        new = float(evidence(map_eval(res2[4], J), a, anchors).sum())
        tr = float(np.diff(map_eval(res2[4], [e - 1.0, float(e)]))[0]) / p
        row.update({"refitScore": round(new, 2), "transitionBeats": round(tr, 3)})
        if new >= keep + 0.5 and 0.2 <= tr <= 1.8:
            row["verdict"] = "edit"
            for x in ed2:
                if x.get("excursion"):
                    x["stepBeats"] = round(tr - 1.0, 4)
            edits = ed2
            k, ot2, ow2, osrc2, verts, pieces, ainfo = res2
        else:
            row["verdict"] = "kept (edit not better)"
        exlog.append(row)
    # per-song edit overrides (meta.json settings.editOverrides, reviewed): {"atS": t, "drop": true} removes the
    # edit nearest t (within 3 beats); {"atS": t, "moveToS": t2} moves it to the tracked beat at t2. The tracker
    # beats between the old and the new state change phase with it (half-beat steps: relabel by 1/2; other steps:
    # no relabel, the map absorbs them as a tempo change)
    ovr = [] if rubato else list(settings.get("editOverrides") or [])
    if ovr and not _MODE.get("noMods"):
        kt = trk[0].copy()
        oo = np.argsort(trk[1], kind="stable")
        k_at = lambda ts: float(np.interp(ts, trk[1][oo], kt[oo]))
        for ov in ovr:
            ke = k_at(float(ov["atS"]))
            near = [x for x in edits if abs(x["beat"] - ke) <= 3]
            row = {"beat": int(round(ke)), "kind": "editOverride", "spec": ov}
            if not near:
                row["result"] = "no edit there"
                steplog.append(row)
                continue
            ed = min(near, key=lambda x: abs(x["beat"] - ke))
            f, e = float(ed["stepBeats"]), int(ed["beat"])
            sh = 0.5 * float(np.sign(f)) if abs(abs(f) - 0.5) < 0.1 else 0.0
            nxt = min([int(x["beat"]) for x in edits if x["beat"] > e], default=10 ** 9)
            row["beat"] = e
            if ov.get("drop"):
                kt[(kt >= e) & (kt < nxt)] += sh
                k_rt[(k_rt >= e) & (k_rt < nxt)] += sh
                edits = [x for x in edits if x is not ed]
                row["result"] = "dropped"
            elif "moveToS" in ov:
                e2 = int(round(k_at(float(ov["moveToS"]))))
                if e2 < e:
                    kt[(kt >= e2) & (kt < e)] -= sh
                    k_rt[(k_rt >= e2) & (k_rt < e)] -= sh
                else:
                    kt[(kt >= e) & (kt < e2)] += sh
                    k_rt[(k_rt >= e) & (k_rt < e2)] += sh
                ed["beat"] = e2
                ed["override"] = True
                row["result"] = f"moved to {e2}"
            steplog.append(row)
        trk = (kt, trk[1], trk[2], trk[3])
        edits = sorted(edits, key=lambda y: y["beat"])
        k, ot2, ow2, osrc2, verts, pieces, ainfo = anchor_fit(trk, edits, *fitargs, hi_only=hi_only)
    # per-song map edits (settings, reviewed): dropTempoPointsS removes the vertices nearest the given times
    # (within 1/2 beat; never an edit's transition or the ends); extendBackFromS drops every vertex (and edit)
    # before the first vertex at/after that time and extends that segment backwards at its own tempo
    mods = []
    ext_t = None  # extendBackFromS: the anchored-beat guard starts at the extended segment (reviewed: undecidable before)
    if rubato and len(verts) > 2:
        # rubato maps: a vertex stays only if it lowers the p90 of the attack observations (w >= 1) within
        # +-PRUNE_SPAN beats by >= PRUNE_P90_MS against the straight segment between its neighbours
        att = ow2 >= 1.0
        ka_, ta_ = k[att], ot2[att]
        n0 = len(verts)
        while len(verts) > 2:
            best = None
            for i in range(1, len(verts) - 1):
                q = verts[i][0]
                near = np.abs(ka_ - q) <= PRUNE_SPAN
                if near.sum() < 4:
                    g = 0.0
                else:
                    v2 = verts[:i] + verts[i + 1:]
                    g = float(np.percentile(np.abs(ta_[near] - map_eval(v2, ka_[near])), 90) - np.percentile(np.abs(ta_[near] - map_eval(verts, ka_[near])), 90))
                if best is None or g < best[0]:
                    best = (g, i)
            if best[0] >= PRUNE_P90_MS / 1000:
                break
            verts = verts[:best[1]] + verts[best[1] + 1:]
        mods.append({"rubatoAttackPrune": n0 - len(verts)})
    if not _MODE.get("noMods"):
        drop_s = list(settings.get("dropTempoPointsS") or [])
        ext = settings.get("extendBackFromS")
        if drop_s or ext is not None:
            fixed = {float(x["beat"]) for x in edits} | {float(x["beat"]) - 1.0 for x in edits}
            vt = np.array([v[1] for v in verts])
            gone = set()
            for ts in drop_s:
                i = int(np.argmin(np.abs(vt - float(ts))))
                ok_i = 0 < i < len(verts) - 1 and abs(vt[i] - float(ts)) <= p / 2 and verts[i][0] not in fixed
                mods.append({"dropS": ts, "vertexBeatK": verts[i][0], "done": bool(ok_i)})
                if ok_i:
                    gone.add(i)
            verts = [v for i, v in enumerate(verts) if i not in gone]
            if ext is not None:
                vt = np.array([v[1] for v in verts])
                i0 = int(np.searchsorted(vt, float(ext) - p / 2))
                if 0 < i0 < len(verts) - 1:
                    (ka_, ta_), (kb_, tb_) = verts[i0], verts[i0 + 1]
                    slope = (tb_ - ta_) / (kb_ - ka_)
                    k_first = verts[0][0]
                    dropped_edits = [int(x["beat"]) for x in edits if x["beat"] <= ka_]
                    verts = [(k_first, ta_ - (ka_ - k_first) * slope)] + verts[i0:]
                    edits = [x for x in edits if x["beat"] > ka_]
                    mods.append({"extendBackFromS": ext, "fromVertexK": ka_, "droppedEditsK": dropped_edits, "done": True})
                    ext_t = ta_
                else:
                    mods.append({"extendBackFromS": ext, "done": False})
    ot, ow, osrc = ot2, ow2, osrc2
    # chart beat 0 = the bar line in [0, one bar) of the audio start (the first segment extends backwards)
    lx = float(np.ceil(k.min()))
    while (lx - phase) % bpb:
        lx += 1
    per0 = (verts[1][1] - verts[0][1]) / (verts[1][0] - verts[0][0])
    t_lx = float(map_eval(verts, [lx])[0])
    m = int(np.floor(t_lx / (bpb * per0) + 1e-9))
    shift = lx - m * bpb
    timing = verts_to_timing(verts, shift)
    kc = k - shift  # chart beats of the observations
    chk = np.abs(beat_times(timing, kc) - map_eval(verts, k)).max() * 1000
    if chk > 0.05:
        raise RuntimeError(f"timing points do not reproduce the fitted map ({chk:.3f} ms)")
    for e in edits:
        e["beat"] = int(e["beat"] - shift)
        e["timeS"] = round(float(beat_times(timing, [e["beat"]])[0]), 3)
        e["stepMs"] = round(e["stepBeats"] * p * 1000, 1)
    for s in steplog:
        s["beat"] = int(s["beat"] - shift)
        if "toBeat" in s:
            s["toBeat"] = int(s["toBeat"] - shift)
    for r in runs_log + exlog:
        r["fromBeat"], r["toBeat"] = int(r["fromBeat"] - shift), int(r["toBeat"] - shift)
        if "editBeat" in r:
            r["editBeat"] = int(r["editBeat"] - shift)
    for pc in pieces:
        pc["fromBeat"], pc["toBeat"] = int(pc["fromBeat"] - shift), int(pc["toBeat"] - shift)
        pc["knots"] = [int(c - shift) for c in pc["knots"]]
    # guard 1 (the reviewer's fit.*): the refined tracked beats against the map; guard 2: the observations
    # (attacks / refined beats) per 16-beat block
    integ = np.abs(k_rt - np.round(k_rt)) < 1e-6
    fit = grid_fit(timing, k_rt[integ] - shift, rt[integ], good[integ], p)
    anch = good & integ & (np.abs(O.nearest(strong, rt)) <= 0.025)
    if ext_t is not None:
        anch &= rt >= ext_t - 0.5 * p
    fit["p95AnchoredMs"] = grid_fit(timing, k_rt[anch] - shift, rt[anch], np.ones(int(anch.sum()), bool), p)["p95Ms"] if anch.sum() >= 8 else None
    ra = (rt[anch] - beat_times(timing, k_rt[anch] - shift)) * 1000
    wi = np.argsort(-np.abs(ra))[:8]
    fit["anchoredWorst"] = [[round(float(k_rt[anch][i] - shift), 1), round(float(ra[i]), 1)] for i in wi]
    fit["anchoredWorstK"] = [[float(k_rt[anch][i]), float(ra[i])] for i in wi]
    if mods:
        fit["mapMods"] = mods
    # trapped beats: tracked beats on a clear beat activation (>= TRAP_ACT within 20 ms of the refined beat) that
    # the map misses by > TRAP_MS (< 1/4 beat), in runs of >= 3 (<= 2 beats apart, same side): the map was seeded
    # off there and its attacks (outside or at the edge of the observation window) never pulled it back
    aa = beat_activation(act)
    trap: list[float] = []
    if aa is not None:
        kr = k_rt[integ]
        rr = rt[integ] - beat_times(timing, kr - shift)
        miss = (act_at(aa, rt[integ], 0.02) >= TRAP_ACT) & (np.abs(rr) > TRAP_MS / 1000) & (np.abs(rr) < p / 4)
        km, sm = kr[miss], np.sign(rr[miss])
        i = 0
        while i < km.size:
            j = i
            while j + 1 < km.size and km[j + 1] - km[j] <= 2 and sm[j + 1] == sm[i]:
                j += 1
            if j - i + 1 >= 3:
                trap += [float(x) for x in km[i:j + 1]]
            i = j + 1
    fit["trapBeats"] = [round(float(x - shift), 1) for x in trap]
    fit["trapK"] = trap
    fit["p95AboveTarget"] = bool(fit["p95Ms"] > P95_TARGET_MS)
    obs = grid_fit(timing, kc, ot, ow >= 0.5, p)
    prec = grid_fit(timing, kc, ot, ow >= 1.0, p)  # attack observations only
    pb = {b[0]: b for b in prec["blocks"]}
    anchored = {b[0] for b in prec["blocks"] if b[3] >= ANCHOR_MIN}
    gblocks = [pb[b[0]] if b[0] in anchored else b for b in obs["blocks"]]
    fit.update({"obsP95Ms": obs["p95Ms"], "obsMedianMs": obs["medianMs"], "outlierShare": obs["outlierShare"], "blocks": obs["blocks"],
                "precP95Ms": prec["p95Ms"], "precBlocks": prec["blocks"], "guardBlocks": gblocks,
                "maxBlockMs": max([abs(b[1]) for b in gblocks] + [0.0]), "maxBlockOutliers": max([b[4] for b in gblocks] + [0.0])})
    # the noise-aware rule on the anchored blocks: |median| <= max(3 ms, 2.5 SE)
    noise = []
    for b in prec["blocks"]:
        if b[3] < ANCHOR_MIN:
            continue
        m = (ow >= 1.0) & (kc >= b[0]) & (kc < b[0] + BLOCK)
        r = (ot[m] - beat_times(timing, kc[m])) * 1000
        r = r[np.abs(r) <= p * 1000 / 8]
        if r.size >= ANCHOR_MIN:
            se = block_se(r / 1000) * 1000
            if abs(float(np.median(r))) > max(KNOT_MS, NOISE_K * se):
                noise.append([b[0], round(float(np.median(r)), 2), round(se, 2), int(r.size)])
    fit.update({"edits": edits, "steps": steplog, "phaseRuns": runs_log, "excursions": exlog, "pieces": pieces, "barPhaseScores": phase_scores,
                "noiseBlocks": noise, "anchorFit": ainfo, "rubato": rubato, "attackShiftMs": float(settings.get("attackShiftMs", 0.0)),
                "strongWindows": strong_windows(timing, strong, dur, p)})
    # the guard (review A4.4): a block with >= ANCHOR_MIN attack observations fails when its median is both
    # significant (the noise rule above) and > GUARD_BLOCK_MS, or a third of it are outliers; blocks without
    # enough attacks are reported (unanchoredLoose), and fail only when half of them are outliers. The
    # tracker-based numbers (medianMs, p95Ms) are reported, not judged: the map follows the attacks.
    sig = {b[0] for b in noise if abs(b[1]) > GUARD_BLOCK_MS}
    fit["unanchoredLoose"] = [b for b in gblocks if b[0] not in anchored and (abs(b[1]) > UNANCHORED_BLOCK_MS or b[4] > 1 / 3)]
    bad = [b for b in gblocks if (b[0] in sig or b[4] > 1 / 3) and b[0] in anchored or b[4] > 0.5]
    fit["guardBad"] = bad
    fit["p95AnchoredLimitMs"] = GUARD_P95_MS
    fit["badTempoPoints"] = [b for b in timing["bpms"] if not 10.0 <= b["bpm"] <= 1000.0]  # the chart format's range
    fit["ok"] = not (bad or fit["badTempoPoints"] or (fit["p95AnchoredMs"] or 0.0) > GUARD_P95_MS or fit["outlierShare"] > 0.10)
    return {"timing": timing, "fit": fit, "kc": kc, "ot": ot, "ow": ow, "osrc": osrc, "shift": shift, "p": p,
            "trackedBeats": int(rt.size), "strong": strong}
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
    times = pk / fps - O.LAT_HARM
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


def analyze(ogg: Path, wd: Path, settings: dict | None = None) -> dict:
    """settings (per song, from the pack's meta.json):
    "barPhase": beat of the bar that is beat 1 (0..bpb-1), overrides the downbeat vote;
    "attackShiftMs": constant added to every builder-measured time (candidates, refined beats, harmonic onsets),
        for a recording on which >= 3 of 4 independent detectors put the builder's attacks early (+) or late (-);
    "rubato": true for a song with beat-to-beat rubato: a vertex on every beat (smoothing spline), then vertices that
        lower the attacks' local p90 by < 1 ms are removed;
    reviewed map corrections (times in s, so they survive a renumbering; a map that then fails the guard is rebuilt
    without them, fit.mapModsRejected):
    "editOverrides": [{"atS": t, "drop": true} | {"atS": t, "moveToS": t2}]: remove / move the edit nearest t;
    "dropTempoPointsS": [t, ...]: remove the map vertex nearest each t (never an edit's transition);
    "extendBackFromS": t: the first vertex at/after t starts the map; its segment extends backwards (earlier
        vertices and edits go; the anchored-beat guard starts there);
    "forceKnotsS": [t, ...]: a knot at the tracked beat nearest each t (kept through pruning)."""
    settings = settings or {}
    shift_s = float(settings.get("attackShiftMs", 0.0)) / 1000
    y = audio.decode(ogg, channels=1)[0]
    dur = y.size / O.SR
    env = O.envelopes(y)
    cand = O.candidates(env)
    cand["t"] = cand["t"] + shift_s
    if "t_body" in cand:
        cand["t_body"] = cand["t_body"] + shift_s
    bt, pos, bpb, tracker, act = track_beats(y, wd / "madmom.npz")
    bt, pos, bpb, factor = fix_octave(bt, pos, bpb)
    rt, rp, conf = refine(bt, env["all"])
    rt = rt + shift_s
    tf = fit_timing(cand, rt, conf, act, bpb, dur, settings)
    timing, fit, kc, ot, ow, osrc, p = (tf[x] for x in ("timing", "fit", "kc", "ot", "ow", "osrc", "p"))
    if not fit["ok"]:
        (wd / "analysis-failed.json").write_text(json.dumps({"fit": fit, "timing": timing}, default=float))
        raise RuntimeError(f"{ogg.parent.name}: timing map guard failed: p95 {fit['p95Ms']} ms (anchored {fit['p95AnchoredMs']}), median {fit['medianMs']} ms, "
                           f"outliers {fit['outlierShare']}, failing blocks: {fit['guardBad'][:6]}, tempo points out of range: {fit['badTempoPoints'][:4]}")
    (wd / "analysis-failed.json").unlink(missing_ok=True)
    pts = timing["bpms"]
    constant = len(pts) == 1
    last_beat = int(np.floor(float(np.interp(dur, beat_times(timing, np.arange(0, 20000)), np.arange(0, 20000)))))
    fit["phaseBlocks"] = phase_blocks(timing, beat_activation(act), last_beat)
    grid = beat_times(timing, np.arange(0, last_beat + 2))
    # dominant tempo (most beats) for display
    lens: dict[float, float] = {}
    for i, pt in enumerate(pts):
        end = pts[i + 1]["beat"] if i + 1 < len(pts) else last_beat
        lens[round(pt["bpm"], 1)] = lens.get(round(pt["bpm"], 1), 0) + max(0, end - pt["beat"])
    nice = round(pts[0]["bpm"], 3) if constant else max(lens, key=lens.get)

    # events -----------------------------------------------------------
    harm = harmonic_events(y)
    harm["t"] = harm["t"] + shift_s
    n = cand["t"].size
    ch, cp, ce = np.zeros(n), np.zeros(n), np.zeros(n)
    if n:
        for ht, hs, hp, hsus in zip(harm["t"], harm["s"], harm["pitch"], harm["sustain"]):
            j = int(np.argmin(np.abs(cand["t"] - ht)))
            if abs(cand["t"][j] - ht) <= 0.025 and hs > ch[j]:
                ch[j], cp[j], ce[j] = hs, hp, ht + hsus
    ev = {f"cand_{x}": cand[x] for x in ("t", "low", "mid", "high", "all", "db", "src", "t_body", "body", "body_db", "lead_ms") if x in cand}
    ev.update({"cand_harm": ch, "cand_pitch": cp, "cand_sus_end": ce, "harm_env": harm["env"], "harm_fps": harm["fps"]})
    db = env["db"]
    gt = grid[grid < dur]
    fr = O.time_frame(gt).astype(int).clip(0, db.size - 1)
    ev["beat_db"] = np.array([db[fr[i]:fr[i + 1]].mean() if i + 1 < fr.size and fr[i + 1] > fr[i] else db[fr[i]] for i in range(fr.size)])
    sm = (gt * O.SR).astype(int)
    ev["beat_dbfs"] = np.array([20 * np.log10(np.sqrt(np.mean(y[sm[i]:sm[i + 1]].astype(np.float64) ** 2)) + 1e-9)
                                if i + 1 < sm.size and sm[i + 1] > sm[i] else -120.0 for i in range(sm.size)])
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
        "trackedBeats": tf["trackedBeats"], "reliableBeats": int((ow >= 0.5).sum()), "strongBeats": int((osrc > 0).sum()), "lastBeat": last_beat,
        "candidatesPerS": round(n / dur, 2), "fit": fit, "previewStartMs": round(pv * 1000),
        "beats": {"k": [round(float(x), 3) for x in kc], "t": [round(float(x), 5) for x in ot], "w": [round(float(x), 2) for x in ow],
                  "src": osrc.astype(int).tolist()},
    }
    (wd / "analysis.json").write_text(json.dumps(res))
    return res




def beat_times(timing: dict, beats: np.ndarray) -> np.ndarray:
    """Seconds of chart beats (same formula as core/timing-map.ts)."""
    pts = sorted(timing["bpms"], key=lambda p: p["beat"])
    beats = np.asarray(beats, float)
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


def grid_fit(timing: dict, k: np.ndarray, t: np.ndarray, rel: np.ndarray, p: float) -> dict:
    """Residuals (observation - grid, ms) of the reliable beat observations, overall and per 16-beat block.
    An observation more than 1/8 beat from the grid is a wrong association (the tracker on another pulse,
    an attack that is not the beat), not a measure of the grid: it is counted as an outlier, and a block
    where outliers exceed a third of the observations fails the guard."""
    r = (t - beat_times(timing, k)) * 1000
    out = np.abs(r) > p * 1000 / 8
    inl = rel & ~out
    rr = r[inl] if inl.sum() else r
    blocks = []
    for b0 in np.arange(np.floor(k.min() / BLOCK) * BLOCK, k.max() + 1, BLOCK):
        m = rel & (k >= b0) & (k < b0 + BLOCK)
        mi = m & ~out
        if m.sum() >= 6:
            blocks.append([int(b0), round(float(np.median(r[mi])) if mi.any() else 99.0, 2),
                           round(float(np.percentile(np.abs(r[mi]), 95)) if mi.any() else 99.0, 2), int(m.sum()),
                           round(float(out[m].mean()), 2) if m.sum() >= 10 else 0.0])
    return {"rmsMs": round(float(np.sqrt(np.mean(rr ** 2))), 2), "p95Ms": round(float(np.percentile(np.abs(rr), 95)), 2),
            "medianMs": round(float(np.median(rr)), 2), "outlierShare": round(float(out[rel].mean()) if rel.any() else 0.0, 3),
            "blocks": blocks, "maxBlockMs": max([abs(b[1]) for b in blocks] + [0.0]),
            "maxBlockOutliers": max([b[4] for b in blocks] + [0.0])}


def strong_windows(timing: dict, strong: np.ndarray, dur: float, p: float) -> list[list[float]]:
    """Per 10 s window: median (strong attack - nearest grid beat) ms over attacks within 1/16 beat of a beat."""
    k = np.arange(0, int(dur / p * 1.2) + 8)
    g = beat_times(timing, k)
    g = g[g <= dur + 1]
    d = O.nearest(g, strong) * -1  # strong - beat
    m = np.abs(d) <= p / 16
    out = []
    for w0 in np.arange(0, dur, 10.0):
        s = m & (strong >= w0) & (strong < w0 + 10)
        if s.sum() >= 6:
            out.append([float(w0), round(float(np.median(d[s])) * 1000, 2), int(s.sum())])
    return out
