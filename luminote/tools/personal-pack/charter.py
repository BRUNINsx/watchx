"""Chart writer of the personal pack: analysis.json + events.npz -> 5 .lnchart files + song.json.

Notes only go where the audio has a verified attack: an attack candidate (onsets.candidates) of a class
that onsets.admit() accepts (>= 95 % of the class within 10 ms of a true attack on every ground-truth test
set: the official songs and synthetic stress mixes, see calibrate.py --precision) whose sound right after
the attack is not near silence (per-note gate). A note sits on a tick of the song's own grid (the timing
map) only when one is within +-3 ms of its attack (1/1, 1/2, 1/4, 1/3, 1/6, 1/8, 1/12, coarsest first),
else on the attack itself as an exact fractional beat (16th swing, triplet swing, live timing, rubato).
Strong attacks 8..30 ms from their 1/4 tick are counted per 16-beat block (many on one side means the
map is off there, see the report). Bars below the silence gate get no notes.

Per difficulty the most salient slots of each bar are kept; each bar's quota follows its loudness rank
(0.6..1.4 x the chart mean, so density follows loudness) and the amount is solved by bisection so the
density lands just above the official floor. Loud bars that fall short may use every verified attack
(16ths regardless of salience; 1/8-beat runs of verified hats at >= 70 ms on master); chords only on
strong verified attacks (accents, kick + snare together), within the chord caps. Nothing is ever filled.
The difficulties are built from master down, each >= 1.15 x denser than the nearest shipped one above,
and a difficulty ships (is listed in song.json) only when it meets the personal-pack floor of
validate.mjs with verified attacks; the others are written to <work>/<id>/unshipped/ for inspection.
Holds follow the note's own sustained sound.
Lanes follow the melody contour for pitched events and alternate hands for drums; the rules of
tools/charts/validate.mjs (jacks, simultaneous notes, nothing inside a hold, first 1.5 s empty) are
enforced while placing.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np

from analysis import beat_times

DIFFS = ["easy", "normal", "hard", "expert", "master"]
NPS_BAND = {"easy": (1.0, 1.5), "normal": (2.0, 2.8), "hard": (3.5, 4.5), "expert": (5.0, 6.5), "master": (7.0, 9.0)}
# lowest density validate.mjs accepts for the personal pack (charts flagged DENSITY-LIMITED only)
PERSONAL_FLOOR = {"easy": 1.0, "normal": 2.0, "hard": 3.0, "expert": 3.8, "master": 4.5}
LADDER = 1.15  # each difficulty at least this much denser than the one below
LEVELS = {"easy": (2, 3), "normal": (5, 6), "hard": (8, 9), "expert": (11, 12), "master": (13, 14)}
SPEED = {"easy": 0.9, "normal": 1.0, "hard": 1.05, "expert": 1.1, "master": 1.15}
RULES = {
    # gap: min gap (beats / ms); run: finest gap allowed on 16th/triplet positions (beats); run_sal: min salience
    # there (waived in loud bars that fall short: every slot is a verified attack); jack (beats, ms); hold_min
    # (beats); hold_share; chord: chord-note share (first pass / when needed); release: beats between a hold's
    # tail and the next note on the same hand; hat_run: finest gap between two verified hat notes (>= gap_ms)
    "easy": dict(gap=1.0, gap_ms=380, run=1.0, run_sal=9.0, jack=1.0, jack_ms=400, hold_min=2.0, hold_share=0.10,
                 chord=0.0, chord_max=0.0, release=1.0),
    "normal": dict(gap=0.5, gap_ms=210, run=0.5, run_sal=9.0, jack=0.5, jack_ms=250, hold_min=1.5, hold_share=0.09,
                   chord=0.05, chord_max=0.05, release=0.5),
    "hard": dict(gap=0.5, gap_ms=125, run=0.25, run_sal=0.6, jack=0.5, jack_ms=170, hold_min=1.0, hold_share=0.07,
                 chord=0.08, chord_max=0.25, release=0.5),
    "expert": dict(gap=0.25, gap_ms=95, run=0.25, run_sal=0.5, jack=0.5, jack_ms=140, hold_min=1.0, hold_share=0.06,
                   chord=0.12, chord_max=0.35, release=0.5),
    "master": dict(gap=0.25, gap_ms=70, run=1 / 6, run_sal=0.4, jack=0.5, jack_ms=120, hold_min=1.0, hold_share=0.05,
                   chord=0.18, chord_max=0.35, release=0.25, hat_run=0.125),
}
FIRST_MS = 1500.0
SNAP_S = 0.003  # a note goes on a tick only when one is within 3 ms of its attack (the timing resolution), else on the attack
SKIP_S = 0.030  # map check: strong attacks 8..30 ms from their 1/4 tick, counted per 16-beat block
TICKS = (1, 2, 4, 3, 6, 8, 12)  # subdivisions tried, coarsest (most readable) first
CLASS_S = 0.030  # position class (beat / 8th / fine) of an attack: nearest beat or 8th within 30 ms (<= 1/8 beat)
GATE_REL_DB, GATE_ABS_DBFS = 30.0, -50.0  # silent bar: below the song median - 30 dB or below -50 dBFS
NOTE_GATE_DBFS, NOTE_GATE_REL_DB = -45.0, 30.0  # per note: level of the 30 ms after the attack >= -45 dBFS and
# within 30 dB of the song's median loudness (fades, pauses inside a bar, the tail of a song)
QUOTA = (0.6, 1.4)  # per-bar note quota x the chart mean, by the bar's loudness rank (quietest .. loudest)
EPS = 1e-6
AUTHOR = "NoteX (pacote pessoal)"


# ---------------------------------------------------------------------------- consensus confirmation
# Final gate on every note: at least CONFIRM_MIN independent onset methods, other than the builder's own candidate,
# must find an attack within +-CONFIRM_S of the note time. The methods are the three PUBLIC onset detectors of
# tools/personal-pack/audit.py (O1 log-mel superflux, O2 band-energy slope, O3 madmom CNN; imported, not
# copied, with the audit's own bias correction), run on the same decode of audio.ogg. The audit's held-out
# detector is never used here. A note that fails is dropped (never moved); floors and the ladder then decide
# which difficulties ship.
CONFIRM_S = 0.012
CONFIRM_MIN = 2
PUBLIC = ("o1", "o2", "o3")
PUBLIC_VERSION = 1


def public_onsets_of(y: np.ndarray) -> dict:
    """Bias-corrected onset times (s) of the audit's three public detectors on mono float32 audio."""
    import audit as AU

    f = {}
    f.update(AU.o1_superflux(y))
    f.update(AU.o2_energy_slope(y))
    f.update(AU.o3_cnn(y))
    return {m: np.sort(np.asarray(f[f"{m}_t"], float) - AU.BIAS[m.upper()]) for m in PUBLIC}


def public_onsets(wd: Path) -> dict:
    """public_onsets_of the song's audio.ogg decoded exactly as the audit decodes it, cached in the work dir by the
    audio's SHA-1."""
    import audit as AU

    ogg = wd / "audio.ogg"
    key = AU.sha1(ogg)[:20]
    f = wd / f"public-onsets-{key}-v{PUBLIC_VERSION}.npz"
    if f.exists():
        z = np.load(f)
        return {m: z[m] for m in PUBLIC}
    out = public_onsets_of(AU.mono(ogg))
    for old in wd.glob("public-onsets-*.npz"):
        old.unlink()
    np.savez_compressed(f, **out)
    return out


def confirmations(pub: dict, t) -> np.ndarray:
    """Number of public methods with an onset within CONFIRM_S of each time t (s)."""
    from onsets import nearest

    t = np.atleast_1d(np.asarray(t, float))
    return sum((np.abs(nearest(pub[m], t)) <= CONFIRM_S).astype(int) for m in PUBLIC)


# ---------------------------------------------------------------------------- candidates


class Slot:
    __slots__ = ("beat", "t", "ct", "low", "mid", "high", "harm", "all", "pitch", "sus_end", "sal", "src", "accent", "band", "cls", "div")

    def __init__(self, beat: float, t: float):
        self.beat, self.t = beat, t
        self.ct = t
        self.low = self.mid = self.high = self.harm = self.all = 0.0
        self.pitch = None
        self.sus_end = 0.0
        self.sal = -1.0
        self.src = "tap"
        self.accent = False
        self.band = 0
        self.cls = "fine"  # "beat", "8th" or "fine" (16ths, triplets, swing, anything in between)
        self.div = 0  # tick subdivision the note sits on (1, 2, 4, 3, 6, 8, 12), 0 = exact attack time


def metric_bonus(s: "Slot", bpb: int) -> float:
    if s.cls == "beat":
        k = int(round(s.beat))
        return 0.45 if k % bpb == 0 else (0.25 if (bpb == 4 and k % bpb == 2) else 0.18)
    return 0.06 if s.cls == "8th" else 0.0


def beat_of(timing: dict, t: np.ndarray) -> np.ndarray:
    """Exact inverse of beat_times (seconds -> beats) on the piecewise-linear timing map."""
    pts = sorted(timing["bpms"], key=lambda p: p["beat"])
    pb = np.array([p["beat"] for p in pts], float)
    pt = beat_times(timing, pb)
    t = np.asarray(t, float)
    i = np.clip(np.searchsorted(pt, t, side="right") - 1, 0, pb.size - 1)
    bpm = np.array([p["bpm"] for p in pts])[i]
    return pb[i] + (t - pt[i]) * bpm / 60.0


def _norm(v: np.ndarray) -> np.ndarray:
    nz = v[v > 0]
    ref = float(np.percentile(nz, 90)) if nz.size >= 10 else 1.0
    return np.clip(v / max(ref, 1e-9), 0.0, 2.0)


def salience(lo, mi, hi, ha, al, band) -> float:
    s = 1.0 * lo + 0.85 * mi + 0.3 * hi + 0.95 * ha + 0.25 * max(lo, mi, ha)
    if s <= 0:
        s = 0.3 * al  # a broadband attack with no band label: real, but the weakest kind
    if band == 3:
        s *= 0.8  # time from the low band only (no broadband transient): bass notes, soft kicks
    return s


def _snap(times, grid_t):
    i = np.clip(np.searchsorted(grid_t, times), 1, grid_t.size - 1)
    j = np.where(np.abs(grid_t[i - 1] - times) <= np.abs(grid_t[i] - times), i - 1, i)
    return j, grid_t[j] - times


def attack_info(wd: Path, ev: dict, confirm: bool = True) -> dict:
    """Attack quality of the song's candidates on the decoded audio.ogg: body-anchored times (events.npz cand_t_body,
    else onsets.body_times), admitted note positions (onsets.admit, features at t_body), kick labels that pass the
    kick signature, post-attack level, and the public onsets for the consensus confirmation."""
    import audio
    import onsets as O

    y = audio.decode(wd / "audio.ogg", channels=1)[0]
    env = O.envelopes(y)
    cand = {k: np.asarray(ev[f"cand_{k}"], float) for k in ("t", "low", "mid", "high", "all", "src")}
    if "cand_t_body" in ev:
        for k in ("t_body", "body", "body_db", "lead_ms"):
            cand[k] = np.asarray(ev[f"cand_{k}"], float)
    else:
        cand.update(O.body_times(env, cand["t"], cand["src"]))
    f = O.attack_features(y, env, cand["t_body"])
    f.update(O.shape_features(env, cand, f))
    cls = O.admit_class(cand, f)
    pub = public_onsets(wd) if confirm else None
    # note positions: the round-3 classes (onsets.admit_r3) at the body-anchored time, each note then confirmed by the
    # public consensus (build_slots); the round-4 class split (onsets.admit_class) is reported, not used as a gate
    out = {"t": cand["t_body"], "admit": O.admit_r3(cand, f), "cls": np.where(cls != "", cls, "r3only"), "low_label": O.low_label(cand, f),
           "post_dbfs": f["post_dbfs"], "moved": cand["lead_ms"] != 0, "pub": pub}
    return out


def build_slots(an: dict, ev: dict, att: dict) -> tuple[list[Slot], np.ndarray, dict]:
    timing = an["timing"]
    last = an["lastBeat"]
    dur = an["durationMs"] / 1000
    bpb = an["beatsPerBar"]
    beats16 = np.arange(0, (last + 1) * 4) / 4.0
    t16 = beat_times(timing, beats16)

    ct = np.asarray(att["t"], float)  # body-anchored attack times (onsets.body_times)
    raw_low = np.where(att["low_label"], np.asarray(ev["cand_low"], float), 0.0)  # kick label only with the kick signature
    lo = _norm(raw_low)
    mi, hi, al = (_norm(np.asarray(ev[f"cand_{x}"], float)) for x in ("mid", "high", "all"))
    ha = _norm(np.asarray(ev["cand_harm"], float))
    band = np.asarray(ev["cand_src"], float).astype(int)
    pitch, sus_end = np.asarray(ev["cand_pitch"], float), np.asarray(ev["cand_sus_end"], float)
    sal = np.array([salience(lo[i], mi[i], hi[i], ha[i], al[i], band[i]) for i in range(ct.size)])

    j16, o16 = _snap(ct, t16)  # o = tick time - candidate time
    # note positions: admitted classes only (onsets.admit: full-band time with a broadband transient, clear
    # high-band rises, strong low+mid hits; never mid-band times, low-only or label-less peaks), and only
    # where the sound after the attack is not near silence (per-note gate)
    dbfs_beats = np.asarray(ev["beat_dbfs"], float)
    loud_ref = float(np.median(dbfs_beats[dbfs_beats > -90])) if np.any(dbfs_beats > -90) else -20.0
    note_gate = max(NOTE_GATE_DBFS, loud_ref - NOTE_GATE_REL_DB)
    admitted = np.asarray(att["admit"], bool) & (band <= 2)
    loud_ok = np.asarray(att["post_dbfs"], float) >= note_gate
    precise = admitted & loud_ok
    strong = precise & (sal >= np.percentile(sal[precise], 50)) if precise.any() else np.zeros(ct.size, bool)
    spb = 60.0 / np.interp(ct, beat_times(timing, np.array([p["beat"] for p in timing["bpms"]], float)),
                           np.array([p["bpm"] for p in timing["bpms"]], float))  # local seconds per beat (approx.)
    bx = beat_of(timing, ct)

    slots: dict[float, Slot] = {}
    off = np.where(np.abs(o16) <= SKIP_S, -o16, np.nan)  # candidate - nearest 1/4 tick (map check)
    skipped = np.abs(off) > SNAP_S  # (no longer skipped: kept for the map check statistics)
    n_tick = 0
    pub = att.get("pub")
    unconfirmed: dict[float, int] = {}  # note positions the consensus confirmation drops (beat -> candidate)
    n_unconf = 0
    for x in np.flatnonzero(precise):
        if ct[x] * 1000 < FIRST_MS + 1 or ct[x] > dur - 0.3:
            continue
        opts = []  # note positions for this attack: the coarsest clean tick within SNAP_S, then the attack itself
        for d in TICKS:
            tb = round(bx[x] * d) / d
            tt = float(beat_times(timing, [tb])[0])
            if abs(tt - ct[x]) <= SNAP_S:
                opts.append((round(tb, 6), tt, d))
                break
        eb = round(float(bx[x]), 4)  # no tick there: the note goes on the attack itself (swing, live timing, rubato)
        opts.append((eb, float(beat_times(timing, [eb])[0]), 0))
        if pub is not None:  # consensus confirmation of the note time itself (CONFIRM_MIN public methods within CONFIRM_S)
            ok = [o for o in opts if confirmations(pub, o[1])[0] >= CONFIRM_MIN]
            if not ok:
                n_unconf += 1
                unconfirmed.setdefault(opts[0][0], x)
                continue
            opts = ok
        beat, t, div = opts[0]
        if div:
            n_tick += 1
        if t * 1000 < FIRST_MS or t > dur - 0.3:
            continue
        s = slots.get(beat)
        if s is None:
            s = slots[beat] = Slot(beat, t)
            s.div = div
            tol = min(CLASS_S / spb[x], 0.125)
            fb = bx[x]
            s.cls = "beat" if abs(fb - round(fb)) <= tol else ("8th" if abs(fb * 2 - round(fb * 2)) / 2 <= tol else "fine")
        if sal[x] > s.sal:  # the strongest candidate of the slot gives its time, sustain and pitch
            s.sal, s.ct, s.band = sal[x], float(ct[x]), int(band[x])
            s.pitch = float(pitch[x]) if ha[x] > 0 else None
            s.sus_end = float(sus_end[x]) if ha[x] > 0 else 0.0
        s.low, s.mid, s.high, s.harm, s.all = max(s.low, lo[x]), max(s.mid, mi[x]), max(s.high, hi[x]), max(s.harm, ha[x]), max(s.all, al[x])
    out = sorted(slots.values(), key=lambda s: s.beat)
    if out:  # nothing after the last attack that passes the gates (fade-outs)
        last_ok = max(s.ct for s in out)
        out = [s for s in out if s.ct <= last_ok]
    for s in out:
        s.sal = salience(s.low, s.mid, s.high, s.harm, s.all, s.band) + 0.1 * metric_bonus(s, bpb)  # bonus: tie-breaker
        top = max((s.low, "kick"), (s.mid * 0.95, "snare"), (s.high * 0.5, "hat"), (s.harm * 1.05, "melody"))
        s.src = top[1] if top[0] > 0 else "hat"
    # bar energy 0.15..1 from the loudness per beat; 0 (no notes) in silent bars
    db = np.asarray(ev["beat_db"], float)
    dbfs = np.asarray(ev["beat_dbfs"], float)
    lo_db, hi_db = np.percentile(db, 10), np.percentile(db, 95)
    med_db = float(np.median(db))
    e_beat = 0.15 + 0.85 * np.clip((db - lo_db) / max(1e-6, hi_db - lo_db), 0, 1)
    nb = int(math.ceil(e_beat.size / bpb))
    e_bar = np.array([e_beat[i * bpb:(i + 1) * bpb].mean() for i in range(nb)])
    gated = []
    for i in range(nb):
        bdb, bfs = db[i * bpb:(i + 1) * bpb], dbfs[i * bpb:(i + 1) * bpb]
        if bdb.mean() < med_db - GATE_REL_DB or 10 * np.log10(np.mean(10 ** (bfs / 10))) < GATE_ABS_DBFS:
            e_bar[i] = 0.0
            gated.append(i)
    # per-bar quota factor from the bar's loudness rank among the non-silent bars (density follows loudness)
    q_bar = np.zeros(nb)
    live = np.flatnonzero(e_bar > 0)
    if live.size:
        order = np.argsort(np.argsort(e_bar[live], kind="stable"), kind="stable")
        rank = order / max(1, live.size - 1)
        q_bar[live] = QUOTA[0] + (QUOTA[1] - QUOTA[0]) * rank
    # accents: first beat of a bar whose energy jumps up (section starts) with a strong low/mid hit
    for s in out:
        if s.cls == "beat" and int(round(s.beat)) % bpb == 0:
            bi = int(round(s.beat)) // bpb
            if 1 <= bi < nb and e_bar[bi] >= 0.7 and e_bar[bi] - e_bar[max(0, bi - 2):bi].mean() > 0.12 and max(s.low, s.mid) > 0.6:
                s.accent = True
    # map check: 16-beat blocks where >= 50 % of the strong candidates sit 8..30 ms off their tick on the same side
    kb = np.full(ct.size, -1)
    kb[~np.isnan(off)] = (np.interp(ct[~np.isnan(off)], t16, beats16) // 16).astype(int)
    offset_blocks = []
    for blk in np.unique(kb[kb >= 0]):
        m = (kb == blk) & strong
        if m.sum() < 6:
            continue
        late, early = np.sum(skipped & m & (off > 0)), np.sum(skipped & m & (off < 0))
        if max(late, early) >= 0.5 * m.sum():
            offset_blocks.append({"beat": int(blk * 16), "strong": int(m.sum()), "late": int(late), "early": int(early),
                                  "medianOffMs": round(float(np.median(off[m])) * 1000, 1)})
    within = ~np.isnan(off)
    body = (ct * 1000 >= FIRST_MS) & (ct <= dur - 0.3)
    stats = {"candidates": int(ct.size), "candidatesPerS": round(ct.size / dur, 2),
             "preciseCandidatesPerS": round(int(((band <= 2) & body).sum()) / dur, 2),
             "admittedPerS": round(int((admitted & body).sum()) / dur, 2),
             "verifiedPerS": round(int((precise & body).sum()) / dur, 2),
             "noteGateDbfs": round(note_gate, 1), "gatedQuietAttacks": int((admitted & ~loud_ok & body).sum()),
             "nearTick30": int(within.sum()),
             "slots": len(out), "slotsPerS": round(len(out) / dur, 2),
             "strongOff8to30Share": round(float((skipped & strong & within).sum() / max(1, (within & strong).sum())), 3),
             "tickedSlots": n_tick, "gatedBars": gated, "offsetBlocks": offset_blocks,
             "slotOffMs": {"p50": round(float(np.median(np.abs([s.ct - s.t for s in out]))) * 1000, 2) if out else None,
                           "max": round(float(np.max(np.abs([s.ct - s.t for s in out]))) * 1000, 2) if out else None}}
    stats["verifiedSlotsPerS"] = round(len(out) / dur, 2)
    cls = np.asarray(att.get("cls", np.full(ct.size, "")))
    used = precise & body
    stats["classMix"] = {str(k): int(np.sum(used & (cls == k))) for k in sorted(set(cls[used].tolist()))}
    stats["movedAdmitted"] = int(np.sum(used & np.asarray(att.get("moved", np.zeros(ct.size, bool)))))
    stats["unconfirmedAttacks"] = n_unconf
    stats["unconfirmedPerS"] = round(n_unconf / dur, 2)
    # verified slots per bar by loudness tercile of the non-silent bars (quiet / middle / loud)
    per_bar = np.zeros(nb)
    for s in out:
        b = int(s.beat // bpb + EPS)
        if b < nb:
            per_bar[b] += 1
    if live.size >= 3:
        tq = [live[(q_bar[live] >= QUOTA[0] + (QUOTA[1] - QUOTA[0]) * lo) & (q_bar[live] <= QUOTA[0] + (QUOTA[1] - QUOTA[0]) * hi + EPS)]
              for lo, hi in ((0, 1 / 3), (1 / 3 + EPS, 2 / 3), (2 / 3 + EPS, 1))]
        stats["verifiedPerBarByLoudness"] = [round(float(per_bar[x].mean()), 2) if x.size else None for x in tq]
    return out, q_bar, stats


# ---------------------------------------------------------------------------- selection + placement


def _min_gap_ok(s: Slot, p: Slot, rule: dict) -> bool:
    """Spacing between two chosen slots: gap_ms always; in beats the difficulty's gap, its run on 16th /
    triplet positions, and (master) hat_run between two verified hat notes."""
    if abs(s.t - p.t) * 1000 < rule["gap_ms"]:
        return False
    g = rule["gap"]
    if s.cls == "fine" or p.cls == "fine":
        g = min(g, rule["run"])
    if rule.get("hat_run") and s.src == "hat" and p.src == "hat":
        g = min(g, rule["hat_run"])
    return abs(s.beat - p.beat) >= g - EPS


def select(slots: list[Slot], q_bar: np.ndarray, bpb: int, rule: dict, scale: float, relax_all: bool = False) -> list[Slot]:
    """Per bar the most salient slots up to the bar's quota (scale x loudness-rank factor x beats per bar).
    16th / triplet positions need the difficulty's run and run salience (easy: beats and strong 8ths); a
    loud bar (upper half of the loudness ranks) that falls short of its quota may also take the weaker
    verified attacks (any 8th on easy), every bar with relax_all (used only when a chart misses its floor)."""
    by_bar: dict[int, list[Slot]] = {}
    for s in slots:
        by_bar.setdefault(int(s.beat // bpb + EPS), []).append(s)
    chosen: list[Slot] = []
    for bar in sorted(by_bar):
        q = q_bar[min(bar, q_bar.size - 1)]
        if q <= 0:
            continue  # silent bar
        k = scale * q * bpb
        kk = int(k) + (1 if k - int(k) > 0.5 else 0)
        picked: list[Slot] = []
        cands = sorted(by_bar[bar], key=lambda s: (-s.sal, s.beat))
        for relaxed in ((False, True) if (q >= 1.0 or relax_all) else (False,)):
            for s in cands:
                if len(picked) >= kk:
                    break
                if s in picked:
                    continue
                fine = s.cls == "fine"  # 16th, triplet, swing or in-between position
                if fine and rule["run"] > 0.25 + EPS and not (relax_all and relaxed):
                    continue  # easy / normal: no 16th positions (unless the chart misses its floor)
                if fine and rule["run"] <= 0.25 + EPS and s.sal < rule["run_sal"] and not relaxed:
                    continue
                if rule["gap"] >= 1 and s.cls == "8th" and not (s.sal > 2.2 or relaxed):
                    continue  # easy: on-beat (+ strong 8ths)
                if all(_min_gap_ok(s, p, rule) for p in picked):
                    picked.append(s)
        chosen += picked
    chosen.sort(key=lambda s: s.beat)
    out: list[Slot] = []
    for s in chosen:  # gaps across bar lines
        if out and not _min_gap_ok(s, out[-1], rule):
            if s.sal > out[-1].sal:
                out[-1] = s
            continue
        out.append(s)
    return out


class Placer:
    def __init__(self, lanes: int, rule: dict, jack_ms: float):
        self.n = lanes
        self.half = lanes // 2
        self.rule = rule
        self.jack_ms = jack_ms
        self.last_t = [-1e9] * lanes  # ms of last note start/end per lane
        self.last_b = [-1e9] * lanes
        self.hold_until = [-1e9] * lanes  # ms
        self.cursor = (lanes - 1) / 2
        self.prev_pitch = None
        self.prev_lane = None
        self.prev_t = -1e9
        self.drum = 0

    def hand(self, lane: int) -> int:
        return 0 if lane < self.half else 1

    def free(self, lane: int, s: Slot) -> bool:
        t = s.t * 1000
        if self.hold_until[lane] >= t - 1:
            return False
        return t - self.last_t[lane] >= self.jack_ms and s.beat - self.last_b[lane] >= self.rule["jack"] - EPS

    def held(self, t_ms: float) -> set[int]:
        return {self.hand(l) for l in range(self.n) if self.hold_until[l] >= t_ms - 2}

    def n_held(self, t_ms: float) -> int:
        return sum(1 for l in range(self.n) if self.hold_until[l] >= t_ms - 2)

    def desired(self, s: Slot, prange) -> int:
        n = self.n
        if s.src == "melody" and s.pitch:
            if self.prev_pitch is None:
                d = 0.0
            else:
                dp = s.pitch - self.prev_pitch
                if abs(dp) < 0.5:
                    d = 1.0 if self.cursor < (n - 1) / 2 else -1.0
                else:
                    d = math.copysign(1.0 if abs(dp) <= 4 else 2.0 if abs(dp) <= 9 else 3.0, dp)
                    if n == 4:
                        d = max(-2.0, min(2.0, d))
            t = self.cursor + d
            if prange is not None and len(prange) >= 3:
                below = sum(1 for p in prange if p < s.pitch) + 0.5 * sum(1 for p in prange if p == s.pitch)
                a = below / len(prange) * (n - 1) * 1.3 - 0.15 * (n - 1)
                t = 0.3 * t + 0.7 * a
            if t < 0:
                t = -t
            if t > n - 1:
                t = 2 * (n - 1) - t
            return int(round(max(0, min(n - 1, t))))
        self.drum += 1
        if s.src == "kick":
            pool = list(range(0, self.half))
        elif s.src == "snare":
            pool = list(range(self.half, n))
        else:
            h = 1 - self.hand(self.prev_lane) if self.prev_lane is not None else 0
            pool = list(range(0, self.half)) if h == 0 else list(range(self.half, n))
        k = (self.drum // 2) % (2 * len(pool) - 1) if len(pool) > 1 else 0
        idx = k if k < len(pool) else 2 * len(pool) - 2 - k
        return pool[idx if pool[0] >= self.half else len(pool) - 1 - idx]

    def pick(self, s: Slot, prange=None, avoid=(), want_hand=None):
        t = s.t * 1000
        target = self.desired(s, prange)
        fast = t - self.prev_t < 260
        held = self.held(t)
        best = None
        for l in range(self.n):
            if l in avoid or not self.free(l, s):
                continue
            h = self.hand(l)
            if h in held:
                continue
            cost = abs(l - target)
            if want_hand is not None and h != want_hand:
                cost += 10
            if fast and self.prev_lane is not None and h == self.hand(self.prev_lane):
                cost += 2.5
            if self.prev_lane is not None and l == self.prev_lane:
                cost += 0.8
            c = (cost, abs(l - (self.n - 1) / 2), l)
            if best is None or c < best:
                best = c
        return None if best is None else best[2]

    def commit(self, lane: int, s: Slot, end_t=None, end_b=None, primary=True):
        self.last_t[lane] = end_t if end_t is not None else s.t * 1000
        self.last_b[lane] = end_b if end_b is not None else s.beat
        if end_t is not None:
            self.hold_until[lane] = end_t
        if primary:
            self.cursor = 0.6 * lane + 0.4 * self.cursor
            if s.src == "melody" and s.pitch:
                self.prev_pitch = s.pitch
            self.prev_lane = lane
            self.prev_t = s.t * 1000


def chord_worthy(s: Slot) -> bool:
    """Strong real attacks only: a section-start accent, kick + snare together, or a very strong hit on a
    beat."""
    on_beat = s.cls == "beat"
    on_8th = s.cls in ("beat", "8th")
    return s.accent or (on_8th and s.low >= 0.6 and s.mid >= 0.6) or (on_beat and max(s.low, s.mid) >= 1.4)


def place(sel: list[Slot], diff: str, lanes: int, rule: dict, timing: dict, bpm0: float, dur_ms: float, max_simul: int,
          chord_share: float, harm=None, beat_of=None) -> tuple[list[dict], dict]:
    jack_ms = max(rule["jack_ms"], 0.5 * 60000.0 / bpm0 + 1.0)
    P = Placer(lanes, rule, jack_ms)
    mel = [(s.beat, s.pitch) for s in sel if s.src == "melody" and s.pitch]
    notes: list[dict] = []
    big_last = -1e9
    chord_notes = 0
    for i, s in enumerate(sel):
        prange = [p for b, p in mel if abs(b - s.beat) <= 8] if s.pitch else None
        lane = P.pick(s, prange)
        if lane is None:
            continue
        typ = "tap"
        if s.accent and s.beat - big_last >= (32 if diff == "easy" else 16) - EPS:
            typ = "big"
            big_last = s.beat
        elif diff in ("hard", "expert", "master") and s.cls == "fine":
            typ = "small"
        elif s.src in ("hat", "snare") or s.cls != "beat":
            typ = "alt"
        notes.append({"beat": round(s.beat, 6), "lane": lane, "type": typ, "_slot": s, "_t": s.t * 1000})
        P.commit(lane, s)
        # chord: a second note on the other hand, strong real attacks only, within the chord-note share
        if max_simul >= 2 and chord_share > 0 and chord_worthy(s) and chord_notes + 2 <= chord_share * (len(notes) + 1) + 2:
            other = 1 - P.hand(lane)
            l2 = P.pick(s, prange, avoid={lane}, want_hand=other)
            if l2 is not None and P.hand(l2) == other:
                notes.append({"beat": round(s.beat, 6), "lane": l2, "type": "big" if typ == "big" else ("small" if typ == "small" else "alt"),
                              "_slot": s, "_t": s.t * 1000})
                P.commit(l2, s, primary=False)
                chord_notes += 2
                # 6-lane master: a third note on the biggest accents
                if max_simul >= 3 and typ == "big":
                    l3 = P.pick(s, prange, avoid={lane, l2})
                    if l3 is not None:
                        notes.append({"beat": round(s.beat, 6), "lane": l3, "type": "big", "_slot": s, "_t": s.t * 1000})
                        P.commit(l3, s, primary=False)
                        chord_notes += 1
    hstats = make_holds(notes, diff, lanes, rule, timing, jack_ms, dur_ms, harm, beat_of)
    hstats["onTick"] = sum(1 for n in notes if n["_slot"].div)
    hstats["exactAttack"] = sum(1 for n in notes if not n["_slot"].div)
    for n in notes:
        n.pop("_slot", None)
        n.pop("_t", None)
    return notes, {"chordNotes": chord_notes, **hstats}


def make_holds(notes: list[dict], diff: str, lanes: int, rule: dict, timing: dict, jack_ms: float, dur_ms: float, harm, beat_of) -> dict:
    """Turn single notes into holds where the note's own sustained sound (harmonic onset -> its end) lasts
    >= hold_min beats. Tail = sustain end snapped to 1/4 beat (1/2 on easy), capped at the next note's onset
    when that note is on the other hand (normal and up), else at the next note - release; also never a jack
    from the tail. The harmonic level must hold within 7 dB of the attack through the body."""
    if harm is None or beat_of is None or not notes:
        return {"holds": 0, "holdTailErrMs": []}
    env, fps = harm
    harm_med = float(np.median(env))
    q = 0.5 if diff == "easy" else 0.25
    half = lanes // 2
    hand = lambda l: 0 if l < half else 1
    idx = sorted(range(len(notes)), key=lambda i: (notes[i]["_t"], notes[i]["lane"]))
    order = [notes[i] for i in idx]
    starts = np.array([n["_t"] for n in order])
    max_holds = int(rule["hold_share"] * len(notes)) + 2
    holds, errs = 0, []
    for a, n in enumerate(order):
        if holds >= max_holds:
            break
        s = n["_slot"]
        if s.sus_end <= s.ct or n["type"] == "big":
            continue
        same = np.flatnonzero(np.abs(starts - n["_t"]) <= 2)
        if same.size > 1:
            continue  # part of a chord
        later = [m for m in order[a + 1:] if m["_t"] > n["_t"] + 2]
        if not later:
            continue
        nx = later[0]
        nx_chord = sum(1 for m in later if abs(m["_t"] - nx["_t"]) <= 2) > 1
        sus_b = float(beat_of(s.sus_end))
        tail = round(sus_b / q) * q
        if diff != "easy" and hand(nx["lane"]) != hand(n["lane"]) and not nx_chord:
            cap = nx["beat"]
        else:
            cap = nx["beat"] - rule["release"]
        cap = math.floor(cap / q + EPS) * q
        capped = tail > min(cap, n["beat"] + 4.0) + EPS
        tail = min(tail, cap, n["beat"] + 4.0)
        # no jack from the tail: next note on the same lane >= jack after it
        nl = next((m for m in later if m["lane"] == n["lane"]), None)
        if nl is not None:
            lim_t = nl["_t"] - jack_ms
            while tail > n["beat"] and float(beat_times(timing, [tail])[0] * 1000) > lim_t:
                tail -= q
                capped = True
        if tail - n["beat"] < rule["hold_min"] - EPS:
            continue
        end_t = float(beat_times(timing, [tail])[0])
        if end_t * 1000 > dur_ms - 50:
            continue
        a0, b0, c0 = int((s.ct - 0.02) * fps), int((s.ct + 0.12) * fps), int(end_t * fps)
        if not (0 <= a0 < b0 < c0 <= env.size):
            continue
        start = float(env[a0:b0].max())
        body = float(np.percentile(env[b0:c0], 20))
        if start < harm_med or body < start - 7.0:
            continue
        n["type"] = "hold"
        n["endBeat"] = round(tail, 6)
        holds += 1
        if not capped:
            errs.append(round((end_t - s.sus_end) * 1000, 1))
    return {"holds": holds, "holdTailErrMs": errs}


# ---------------------------------------------------------------------------- rating / stats / json


def note_times(chart: dict) -> list[dict]:
    tm = chart["timing"]
    b = np.array([n["beat"] for n in chart["notes"]], float)
    t = beat_times(tm, b) * 1000
    e = [float(beat_times(tm, [n["endBeat"]])[0] * 1000) if "endBeat" in n else None for n in chart["notes"]]
    ns = [{"t": float(t[i]), "e": e[i], "lane": n["lane"], "hold": n["type"] == "hold", "type": n["type"]} for i, n in enumerate(chart["notes"])]
    ns.sort(key=lambda x: (x["t"], x["lane"]))
    return ns


def rate(chart: dict) -> float:
    """Port of game/src/core/rating.ts (stars)."""
    ns = note_times(chart)
    n = len(ns)
    if n == 0:
        return 0.0
    w = [1.5 if x["hold"] else 1.0 for x in ns]
    total = sum(w)
    last = max(x["e"] if x["e"] is not None else x["t"] for x in ns)
    dur = max(last - ns[0]["t"], 1000.0)
    avg = total / (dur / 1000)
    win = min(4000.0, dur)
    peak = acc = 0.0
    j = 0
    for i in range(n):
        while j < n and ns[j]["t"] < ns[i]["t"] + win:
            acc += w[j]
            j += 1
        peak = max(peak, acc)
        acc -= w[i]
    peak_nps = peak / (win / 1000)
    rows = switches = chord_notes = 0
    prev = -1
    i = 0
    while i < n:
        k = i
        mask = 0
        while k < n and ns[k]["t"] - ns[i]["t"] <= 2:
            mask |= 1 << ns[k]["lane"]
            k += 1
        if k - i > 1:
            chord_notes += k - i
        if prev >= 0 and mask != prev:
            switches += 1
        prev = mask
        rows += 1
        i = k
    sw = switches / (rows - 1) if rows > 1 else 0
    hold_rate = sum(1 for x in ns if x["hold"]) / n
    lastl = [-math.inf] * chart["lanes"]
    jacks = 0
    for x in ns:
        if x["t"] - lastl[x["lane"]] < 180:
            jacks += 1
        lastl[x["lane"]] = x["e"] if x["e"] is not None else x["t"]
    density = 0.6 * peak_nps + 0.4 * avg
    pattern = 1 + 0.15 * sw + 0.25 * chord_notes / n + 0.15 * hold_rate + 0.4 * jacks / n
    lane_f = 1 + 0.08 * (chart["lanes"] - 4)
    return math.floor(0.9 * density * pattern * lane_f * 10 + 0.5) / 10


def nps_of(chart: dict) -> float:
    ns = note_times(chart)
    last = max(x["e"] if x["e"] is not None else x["t"] for x in ns)
    return len(ns) / max(1.0, (last - ns[0]["t"]) / 1000)


def jnum(v):
    if isinstance(v, float) and v.is_integer():
        v = int(v)
    return json.dumps(v)


def serialize(c: dict) -> str:
    """Same layout as core/chart.ts serializeChart (one note per line)."""
    o = ["{", '  "format": "luminote-chart",', '  "version": 1,', f'  "songId": {json.dumps(c["songId"])},',
         f'  "difficulty": {json.dumps(c["difficulty"])},', f'  "level": {jnum(c["level"])},',
         f'  "lanes": {jnum(c["lanes"])},', f'  "author": {json.dumps(c["author"], ensure_ascii=False)},',
         f'  "speedMultiplier": {jnum(c["speedMultiplier"])},', '  "timing": {',
         f'    "offsetMs": {jnum(c["timing"]["offsetMs"])},', '    "bpms": [']
    bp = c["timing"]["bpms"]
    for i, p in enumerate(bp):
        o.append(f'      {{ "beat": {jnum(p["beat"])}, "bpm": {jnum(p["bpm"])} }}{"," if i < len(bp) - 1 else ""}')
    o += ["    ]", "  },", '  "notes": [']
    ns = sorted(c["notes"], key=lambda n: (n["beat"], n["lane"]))
    for i, n in enumerate(ns):
        s = f'{{ "beat": {jnum(n["beat"])}, "lane": {jnum(n["lane"])}, "type": {json.dumps(n["type"])}'
        if "endBeat" in n:
            s += f', "endBeat": {jnum(n["endBeat"])}'
        o.append(f"    {s} }}{',' if i < len(ns) - 1 else ''}")
    o += ["  ]", "}"]
    return "\n".join(o) + "\n"


def clean(v):
    if isinstance(v, float) and v.is_integer():
        return int(v)
    if isinstance(v, dict):
        return {k: clean(x) for k, x in v.items()}
    if isinstance(v, list):
        return [clean(x) for x in v]
    return v


# ---------------------------------------------------------------------------- per song


def candidate_rate(slots: list[Slot], an: dict) -> float:
    """Strong slots per second (decides 6-lane masters)."""
    dur = an["durationMs"] / 1000
    return sum(1 for s in slots if s.sal > 1.0) / max(1.0, dur)


def loud_rho(notes: list[dict], q_bar: np.ndarray, bpb: int) -> dict:
    """Density vs loudness: Spearman rho of notes per bar vs the bar's loudness rank (non-silent bars), and
    over 8-bar windows."""
    from scipy.stats import spearmanr

    n_bar = np.zeros(q_bar.size)
    for n in notes:
        b = int(n["beat"] // bpb + EPS)
        if b < q_bar.size:
            n_bar[b] += 1
    live = q_bar > 0
    out = {"rhoBar": None, "rho8": None}
    if live.sum() >= 8:
        out["rhoBar"] = round(float(spearmanr(n_bar[live], q_bar[live])[0]), 3)
    w = [(n_bar[i:i + 8][live[i:i + 8]].mean(), q_bar[i:i + 8][live[i:i + 8]].mean()) for i in range(0, q_bar.size, 8) if live[i:i + 8].sum() >= 4]
    if len(w) >= 6:
        a, b = zip(*w)
        out["rho8"] = round(float(spearmanr(a, b)[0]), 3)
    return out


SECTION_BEATS = 16  # density vs loudness is judged per 16-beat section (as the audit's G5)
RHO_MIN = -0.15  # a chart ships when its section rho >= this after the fixes (or when listed in densityInverseOk)


def section_loudness(ev: dict, n_sec: int) -> np.ndarray:
    """Mean power (dB) of the per-beat RMS level over each 16-beat section."""
    dbfs = np.asarray(ev["beat_dbfs"], float)
    out = np.full(n_sec, -120.0)
    for i in range(n_sec):
        seg = dbfs[i * SECTION_BEATS:(i + 1) * SECTION_BEATS]
        if seg.size:
            out[i] = 10 * np.log10(np.mean(10 ** (seg / 10)) + 1e-12)
    return out


def section_rho(beats, sec_db: np.ndarray, active: np.ndarray | None = None) -> float | None:
    """Spearman rho of events per 16-beat section vs the section's loudness, over the sections with >= 1 event
    (or the given active mask); None with fewer than 8 sections."""
    from scipy.stats import spearmanr

    sec = (np.asarray(beats, float) // SECTION_BEATS).astype(int)
    cnt = np.bincount(sec[(sec >= 0) & (sec < sec_db.size)], minlength=sec_db.size).astype(float)
    act = (cnt > 0) if active is None else active
    if act.sum() < 8 or np.ptp(cnt[act]) == 0:
        return None
    return float(spearmanr(sec_db[act], cnt[act]).correlation)


def build_chart(slots, q_bar, an, diff, lanes, song_id, harm=None, beat_of=None, cap_nps=None, relax_all=False, dens=None):
    """-> (chart, notes/s, info). Aims at the official floor + 0.1 (or cap_nps, the ladder limit from the
    difficulty above); chords up to chord_max only when the real attacks run out; below the floor the chart
    keeps its natural density and is flagged densityLimited."""
    rule = RULES[diff]
    if relax_all:  # below its floor: one grid step finer in beats; the ms gaps (easy 380, normal 210, hard 125) stay
        rule = {**rule, **{"easy": dict(gap=0.5, run=0.5), "normal": dict(gap=0.25, run=0.25), "hard": dict(gap=0.25)}.get(diff, {})}
    bpb = an["beatsPerBar"]
    timing = an["timing"]
    bpm0 = timing["bpms"][0]["bpm"]
    dur_ms = an["durationMs"]
    max_simul = 3 if (diff == "master" and lanes == 6) else (1 if diff == "easy" else 2)
    lo_b, hi_b = NPS_BAND[diff]
    target = lo_b + 0.1
    if cap_nps is not None:
        target = min(target, cap_nps)

    def make(scale, share):
        return make_q(scale, share, q_bar)

    def make_q(scale, share, qb):
        sel = select(slots, qb, bpb, rule, scale, relax_all)
        notes, pst = place(sel, diff, lanes, rule, timing, bpm0, dur_ms, max_simul, share, harm, beat_of)
        if not notes:
            return None, 0.0, None
        c = {"songId": song_id, "difficulty": diff, "level": LEVELS[diff][0], "lanes": lanes, "author": AUTHOR,
             "speedMultiplier": SPEED[diff], "timing": timing, "notes": notes}
        return c, nps_of(c), pst

    share = rule["chord"]
    best = solve(lambda sc: make(sc, share), target)
    if best[1] < target - 0.05 and rule["chord_max"] > rule["chord"]:
        b2 = solve(lambda sc: make(sc, rule["chord_max"]), target)
        if abs(b2[1] - target) < abs(best[1] - target):
            best, share = b2, rule["chord_max"]
    # density follows loudness (Spearman rho of notes per 16-beat section vs the section's loudness >= 0, as the
    # audit judges it): if not, first a stronger loudness contrast of the bar quotas at the same density, then
    # lower quotas in the quiet sections (at or above the personal floor), then thinning toward the floor
    sec_db, raw_rho = (dens["sec_db"], dens["raw_rho"]) if dens else (None, None)

    def rho_of(res):
        if not res[0]:
            return None
        if sec_db is None:
            return loud_rho(res[0]["notes"], q_bar, bpb)["rhoBar"]
        return section_rho([n["beat"] for n in res[0]["notes"]], sec_db)

    floor_p = PERSONAL_FLOOR[diff] + 0.1
    r0 = rho_of(best)
    if r0 is not None and r0 < 0:  # 1) re-weight the selection toward the loud bars, same verified attacks, same density
        for m in (1.75, 2.5, 4.0):
            q2 = np.where(q_bar > 0, np.maximum(0.1, 1 + (q_bar - 1) * m), 0.0)
            alt = solve(lambda sc: make_q(sc, share, q2), min(target, best[1]))
            ra = rho_of(alt)
            if alt[0] is not None and ra is not None and ra > r0 and alt[1] >= best[1] - 0.02:
                best, r0 = alt, ra
            if r0 >= 0:
                break
    if r0 is not None and r0 < RHO_MIN and sec_db is not None:
        # 2) lower quotas in the quiet sections (below the median loudness of the sections with notes), floor kept
        sec_bar = (np.arange(q_bar.size) * bpb) // SECTION_BEATS
        live = sec_db[np.clip(sec_bar, 0, sec_db.size - 1)]
        med = float(np.median(live[q_bar > 0])) if np.any(q_bar > 0) else 0.0
        quiet = (q_bar > 0) & (live < med)
        for f_ in (0.75, 0.55, 0.4, 0.25):
            q2 = np.where(quiet, q_bar * f_, q_bar)
            alt = solve(lambda sc: make_q(sc, share, q2), target)
            ra = rho_of(alt)
            if alt[0] is not None and ra is not None and ra > r0 and alt[1] >= PERSONAL_FLOOR[diff] - EPS:
                best, r0 = alt, ra
            if r0 >= RHO_MIN:
                break
    if r0 is not None and r0 < RHO_MIN and best[1] > floor_p:  # 3) thinning toward the personal floor
        for k in range(1, 7):
            tg = best[1] - (best[1] - floor_p) * k / 6
            cand = solve(lambda sc: make(sc, share), tg)
            if cand[0] is None or cand[1] < floor_p - 0.05:
                break
            if (rho_of(cand) or -1.0) >= RHO_MIN:
                best = cand
                break
    c, nps, pst = best
    c["level"] = LEVELS[diff][1] if nps >= (lo_b + hi_b) / 2 else LEVELS[diff][0]
    n = len(c["notes"])
    info = {"nps": round(nps, 3), "notes": n, "floor": lo_b, "target": round(target, 3), "ladderCap": None if cap_nps is None else round(cap_nps, 3),
            "densityLimited": bool(nps < lo_b - EPS),
            "limitReason": None if nps >= lo_b - EPS else ("ladder" if cap_nps is not None and cap_nps < lo_b else "attacks"),
            "belowPersonalFloor": bool(nps < PERSONAL_FLOOR[diff] - EPS),
            "chordShareCap": share, "chordShare": round(pst["chordNotes"] / max(1, n), 3), "holds": pst["holds"],
            "holdTailErrMs": pst["holdTailErrMs"], "distinctTimes": len({x["beat"] for x in c["notes"]}),
            "onTick": pst["onTick"], "exactAttack": pst["exactAttack"], "relaxed": relax_all, **loud_rho(c["notes"], q_bar, bpb),
            "rhoSection": None if sec_db is None else section_rho([n["beat"] for n in c["notes"]], sec_db), "rawRhoSection": raw_rho,
            "slotRhoSection": dens.get("slot_rho") if dens else None}
    if info["rhoSection"] is not None:
        info["rhoSection"] = round(info["rhoSection"], 3)
    return c, nps, info


def solve(make, target):
    lo, hi = 0.05, 12.0
    best = None
    for _ in range(36):
        mid = (lo + hi) / 2
        c, nps, pst = make(mid)
        if c is None:
            lo = mid
            continue
        if best is None or abs(nps - target) < abs(best[1] - target):
            best = (c, nps, pst)
        if nps < target:
            lo = mid
        else:
            hi = mid
        if abs(nps - target) < 0.03:
            break
    # the densest chart the real attacks allow, if the target is out of reach
    c, nps, pst = make(12.0)
    if c is not None and nps < target and (best is None or nps > best[1]):
        best = (c, nps, pst)
    return best


def build_song(e: dict, work: Path, out: Path, confirm: bool = True) -> dict:
    wd = work / e["id"]
    an = json.loads((wd / "analysis.json").read_text())
    ev = dict(np.load(wd / "events.npz"))
    att = attack_info(wd, ev, confirm)
    slots, q_bar, slot_stats = build_slots(an, ev, att)
    pub = att["pub"]
    if pub is not None:  # the same slots without the consensus confirmation: what the filter drops per chart
        slots_raw, _, raw_stats = build_slots(an, ev, {**att, "pub": None})
        slot_stats["slotsBeforeConfirmPerS"] = raw_stats["slotsPerS"]
    harm = (ev["harm_env"], float(ev["harm_fps"])) if "harm_env" in ev else None
    b_of = lambda t: float(beat_of(an["timing"], np.atleast_1d(t))[0])
    sid = e["id"]
    sd = out / sid
    # density vs loudness per 16-beat section; the song's own raw candidates (all of them) per section
    n_sec = int(math.ceil((an["lastBeat"] + 1) / SECTION_BEATS))
    sec_db = section_loudness(ev, n_sec)
    raw_beats = beat_of(an["timing"], np.asarray(ev["cand_t"], float))
    raw_rho = section_rho(raw_beats[(raw_beats >= 0)], sec_db)
    slot_rho = section_rho([sl.beat for sl in slots.values()] if isinstance(slots, dict) else [sl.beat for sl in slots], sec_db)
    dens = {"sec_db": sec_db, "raw_rho": None if raw_rho is None else round(raw_rho, 3), "slot_rho": None if slot_rho is None else round(slot_rho, 3)}
    slot_stats["rawCandidateRhoSection"] = dens["raw_rho"]
    slot_stats["verifiedSlotRhoSection"] = dens["slot_rho"]
    m6 = e.get("master6")
    if m6 is None:
        m6 = candidate_rate(slots, an) >= 2.2 and an["bpm"] >= 95
    built = {}
    upper = None  # density of the nearest shipped difficulty above
    for diff in reversed(DIFFS):  # master first: each lower difficulty stays >= LADDER x below the shipped one above
        lanes = 6 if (diff == "master" and m6) else 4
        cap = upper / LADDER - 0.03 if upper else None
        c, nps, info = build_chart(slots, q_bar, an, diff, lanes, sid, harm, b_of, cap, dens=dens)
        relax = False
        if diff == "master" and lanes == 4 and info["densityLimited"]:
            c6, nps6, info6 = build_chart(slots, q_bar, an, diff, 6, sid, harm, b_of, cap, dens=dens)
            if nps6 > nps + 0.1:  # the 6-lane layout allows 3-note chords on the biggest accents
                c, nps, info, lanes = c6, nps6, info6, 6
        floor = PERSONAL_FLOOR[diff]
        if nps < floor - EPS:  # below the floor: waive the salience filters in every bar (still verified attacks only)
            r = build_chart(slots, q_bar, an, diff, lanes, sid, harm, b_of, cap, relax_all=True, dens=dens)
            if r[1] > nps + EPS:
                c, nps, info = r
                relax = True
        # density against loudness (rho < RHO_MIN after the fixes in build_chart) ships only when the song's settings
        # list that difficulty in densityInverseOk (a musical reason reviewed for that song); otherwise it does not ship
        inverse = info.get("rhoSection") is not None and info["rhoSection"] < RHO_MIN
        if inverse and diff in ((e.get("settings") or {}).get("densityInverseOk") or []):
            info["densityInverseReason"] = "settings.densityInverseOk"
            inverse = False
        info["ship"] = bool(nps >= floor - EPS) and not inverse
        if not info["ship"]:  # what limits it: too few verified attacks, the spacing / chord rules, or density vs loudness
            info["limitReason"] = ("density vs loudness" if nps >= floor - EPS else
                                   "verified attacks" if slot_stats["verifiedSlotsPerS"] < floor else "spacing rules")
        if pub is not None:  # the same chart built without the confirmation: notes the filter drops
            sh = build_chart(slots_raw, q_bar, an, diff, lanes, sid, harm, b_of, cap, relax_all=relax, dens=dens)
            if sh[0] is not None:
                ts = np.unique([x["t"] / 1000 for x in note_times(sh[0])])
                info["unfilteredNotes"] = len(sh[0]["notes"])
                info["unfilteredNps"] = round(sh[1], 3)
                info["filterDropsTimes"] = int(np.sum(confirmations(pub, ts) < CONFIRM_MIN))
                info["filterDropsNotes"] = int(sum(1 for x in note_times(sh[0]) if confirmations(pub, x["t"] / 1000)[0] < CONFIRM_MIN))
        built[diff] = (c, nps, info, lanes)
        if info["ship"]:
            upper = nps
    if not built["easy"][2]["ship"]:
        # every song ships at least easy: when its floor is not met (or its density runs against loudness), easy ships
        # at its real density from the same verified, consensus-confirmed attacks (never filler), flagged belowFloor
        shipped_up = [d for d in DIFFS[1:] if built[d][2]["ship"]]
        cap = built[shipped_up[0]][1] / LADDER - 0.03 if shipped_up else None
        best_e = built["easy"]
        r = build_chart(slots, q_bar, an, "easy", 4, sid, harm, b_of, cap, relax_all=True, dens=dens)
        if r[0] is not None and r[1] > best_e[1] + EPS:
            best_e = (r[0], r[1], {**r[2], "relaxed": True}, 4)
        c, nps, info, lanes = best_e
        if c is not None and c["notes"]:
            info["ship"] = True
            info["easyFallback"] = True
            info["belowFloor"] = bool(nps < PERSONAL_FLOOR["easy"] - EPS)
            info.pop("limitReason", None)
            built["easy"] = (c, nps, info, lanes)
    import shutil

    refs = []
    stats = {"slots": slot_stats, "m6": bool(m6), "charts": {}, "shipped": [d for d in DIFFS if built[d][2]["ship"]]}
    un = wd / "unshipped"
    shutil.rmtree(un, ignore_errors=True)
    if stats["shipped"]:
        sd.mkdir(parents=True, exist_ok=True)
    for diff in DIFFS:
        c, nps, info, lanes = built[diff]
        stars = rate(c)
        types = {}
        for n in c["notes"]:
            types[n["type"]] = types.get(n["type"], 0) + 1
        stats["charts"][diff] = {**info, "lanes": lanes, "stars": stars, "types": types}
        if info["ship"]:
            (sd / f"{diff}.lnchart").write_text(serialize(c))
            refs.append({"difficulty": diff, "level": c["level"], "lanes": lanes, "file": f"{diff}.lnchart", "noteCount": len(c["notes"]), "stars": stars})
        else:  # not listed in song.json; kept in the work dir for inspection
            un.mkdir(exist_ok=True)
            (un / f"{diff}.lnchart").write_text(serialize(c))
            if (sd / f"{diff}.lnchart").exists():
                (sd / f"{diff}.lnchart").unlink()
    (wd / "chart-stats.json").write_text(json.dumps(stats, indent=1))
    if not refs:  # not even easy meets its floor: the song is left out of the pack
        if (sd / "song.json").exists():
            (sd / "song.json").unlink()
        return {"id": sid, "charts": []}
    shutil.copyfile(wd / "audio.ogg", sd / "audio.ogg")
    timing = an["timing"]
    meta = {
        "format": "luminote-song", "version": 1, "id": sid, "title": e["title"], "artist": e["artist"], "genre": e["genre"],
        "category": "personal", "bpm": an["bpm"],
        **({"bpmDisplay": bpm_display(timing, an["lastBeat"])} if bpm_display(timing, an["lastBeat"]) else {}),
        "offsetMs": timing["offsetMs"], "durationMs": an["durationMs"], "audio": "audio.ogg", "cover": "cover.webp",
        "preview": {"startMs": an["previewStartMs"], "durationMs": 15000}, "scene": e["scene"], "palette": palette(e["scene"]),
        "license": {"type": "personal", "verified": True, "holder": "Arquivo pessoal do usuário",
                    "terms": "Uso pessoal neste aparelho; não é exportado nem redistribuído."},
        "charts": refs, "tags": e.get("tags") or [],
        "description": e.get("description") or "Do seu arquivo pessoal: charts sincronizados pelo construtor do pacote pessoal.",
    }
    (sd / "song.json").write_text(json.dumps(clean(meta), indent=2, ensure_ascii=False) + "\n")
    return meta


def bpm_display(timing: dict, last_beat: int) -> str | None:
    """"87-112" when the song really changes tempo (pieces of >= 16 beats), None otherwise."""
    pts = sorted(timing["bpms"], key=lambda p: p["beat"])
    ends = [p["beat"] for p in pts[1:]] + [last_beat]
    long_ = [round(p["bpm"]) for p, e in zip(pts, ends) if e - p["beat"] >= 16]
    if long_ and max(long_) - min(long_) >= 4:
        return f"{min(long_)}-{max(long_)}"
    return None


def palette(scene: str) -> dict:
    from build import SCENE_PALETTE

    p, s, a = SCENE_PALETTE.get(scene, SCENE_PALETTE["neon-city"])
    return {"primary": p, "secondary": s, "accent": a}


def write_index(out: Path, entries: list[dict]) -> None:
    ids = [e["id"] for e in entries if (out / e["id"] / "song.json").exists()]
    idx = {"format": "luminote-catalog", "version": 1, "songs": ids}
    (out / "index.json").write_text(json.dumps(idx, indent=2, ensure_ascii=False) + "\n")
