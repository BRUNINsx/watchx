"""Chart writer of the personal pack: analysis.json + events.npz -> 5 .lnchart files + song.json.

Notes only go where the audio has an event: every candidate is a detected onset (kick / snare-voice /
hats / harmonic-vocal) snapped to the song's own grid (the timing map, which may hold several BPM
points), at 1/1..1/4 of a beat, or 1/3 in bars where triplets clearly dominate the off-beats.
Per difficulty the most salient candidates of each bar are kept (salience x section loudness), the
amount solved by bisection so the average density lands in the official band. Lanes follow the melody
contour for pitched events and alternate hands for drums; the rules of tools/charts/validate.mjs
(jacks, simultaneous notes, nothing inside a hold, first 1.5 s empty) are enforced while placing.
"""
from __future__ import annotations

import json
import math
from pathlib import Path

import numpy as np

from analysis import beat_times

DIFFS = ["easy", "normal", "hard", "expert", "master"]
NPS_BAND = {"easy": (1.0, 1.5), "normal": (2.0, 2.8), "hard": (3.5, 4.5), "expert": (5.0, 6.5), "master": (7.0, 9.0)}
LEVELS = {"easy": (2, 3), "normal": (5, 6), "hard": (8, 9), "expert": (11, 12), "master": (13, 14)}
SPEED = {"easy": 0.9, "normal": 1.0, "hard": 1.05, "expert": 1.1, "master": 1.15}
RULES = {
    #          min gap beats / ms, finest run gap (beats), jack (beats, ms), hold min beats, holds share, chord share
    "easy": dict(gap=1.0, gap_ms=380, run=1.0, jack=1.0, jack_ms=400, hold_min=2.0, hold_share=0.10, chord=0.0, run_sal=9.0, gamma=0.8, simul=1),
    "normal": dict(gap=0.5, gap_ms=210, run=0.5, jack=0.5, jack_ms=250, hold_min=1.5, hold_share=0.09, chord=0.05, run_sal=9.0, gamma=1.0, simul=2),
    "hard": dict(gap=0.5, gap_ms=125, run=0.25, jack=0.5, jack_ms=170, hold_min=1.0, hold_share=0.07, chord=0.08, run_sal=0.9, gamma=1.3, simul=2),
    "expert": dict(gap=0.25, gap_ms=95, run=0.25, jack=0.5, jack_ms=140, hold_min=1.0, hold_share=0.06, chord=0.12, run_sal=0.6, gamma=1.5, simul=2),
    "master": dict(gap=0.25, gap_ms=70, run=0.25, jack=0.5, jack_ms=120, hold_min=1.0, hold_share=0.05, chord=0.18, run_sal=0.4, gamma=1.5, simul=2),
}
FIRST_MS = 1500.0
SNAP_S = 0.022  # an onset belongs to a grid slot when it is within 22 ms of it
EPS = 1e-6
AUTHOR = "NoteX (pacote pessoal)"


# ---------------------------------------------------------------------------- candidates


class Slot:
    __slots__ = ("beat", "t", "low", "mid", "high", "harm", "any", "pitch", "sus", "sal", "src", "accent")

    def __init__(self, beat: float, t: float):
        self.beat, self.t = beat, t
        self.low = self.mid = self.high = self.harm = self.any = 0.0
        self.pitch = None
        self.sus = 0.0
        self.sal = 0.0
        self.src = "tap"
        self.accent = False


def metric_bonus(beat: float, bpb: int) -> float:
    f = beat % bpb
    if abs(f) < EPS:
        return 0.45
    if abs(beat - round(beat)) < EPS:
        return 0.25 if (bpb == 4 and abs(f - 2) < EPS) else 0.18
    if abs(beat * 2 - round(beat * 2)) < EPS:
        return 0.06
    return 0.0


def build_slots(an: dict, ev: dict) -> tuple[list[Slot], np.ndarray]:
    timing = an["timing"]
    last = an["lastBeat"]
    dur = an["durationMs"] / 1000
    bpb = an["beatsPerBar"]
    beats16 = np.arange(0, (last + 1) * 4) / 4.0
    t16 = beat_times(timing, beats16)
    trip = np.array([b + f for b in range(last + 1) for f in (1 / 3, 2 / 3)])
    ttrip = beat_times(timing, trip)

    def snap(times, grid_t):
        i = np.clip(np.searchsorted(grid_t, times), 1, grid_t.size - 1)
        j = np.where(np.abs(grid_t[i - 1] - times) <= np.abs(grid_t[i] - times), i - 1, i)
        return j, np.abs(grid_t[j] - times)

    # triplet bars: strong onsets near 1/3, 2/3 of a beat (and not near a 16th) outnumber those on the
    # 16th off-beats (1/4, 3/4)
    t_all, s_all = ev["all_t"], ev["all_s"]
    strong = s_all > np.percentile(s_all, 50) if s_all.size else np.zeros(0, bool)
    ts = t_all[strong]
    j16, d16 = snap(ts, t16)
    jt, dt = snap(ts, ttrip)
    nbars = (last + 1) // bpb + 1
    trip_hits = np.zeros(nbars)
    off16_hits = np.zeros(nbars)
    for x in range(ts.size):
        if dt[x] <= SNAP_S and d16[x] > 0.030:
            trip_hits[int(trip[jt[x]] // bpb)] += 1
        if d16[x] <= SNAP_S and (beats16[j16[x]] * 4) % 2 == 1:
            off16_hits[int(beats16[j16[x]] // bpb)] += 1
    trip_bar = (trip_hits >= 3) & (trip_hits > 1.5 * off16_hits)

    slots: dict[float, Slot] = {}

    def add(band: str, times: np.ndarray, strength: np.ndarray, extra=None):
        if times.size == 0:
            return
        j, d = snap(times, t16)
        jt_, dt_ = snap(times, ttrip)
        for x in range(times.size):
            b16 = float(beats16[j[x]])
            use_trip = trip_bar[int(trip[jt_[x]] // bpb)] and dt_[x] < d[x]
            if use_trip and dt_[x] <= SNAP_S:
                b, t = round(float(trip[jt_[x]]), 6), float(ttrip[jt_[x]])
            elif d[x] <= SNAP_S and not (trip_bar[int(b16 // bpb)] and (b16 * 4) % 2 == 1):
                b, t = b16, float(t16[j[x]])
            else:
                continue
            if t * 1000 < FIRST_MS or t > dur - 0.3:
                continue
            s = slots.get(b)
            if s is None:
                s = slots[b] = Slot(b, t)
            v = float(strength[x])
            if v > getattr(s, band):
                setattr(s, band, v)
                if extra is not None:
                    p, sus = extra[0][x], extra[1][x]
                    s.pitch, s.sus = float(p), float(sus)

    add("low", ev["low_t"], ev["low_s"])
    add("mid", ev["mid_t"], ev["mid_s"])
    add("high", ev["high_t"], ev["high_s"])
    add("harm", ev["harm_t"], ev["harm_s"], (ev["harm_pitch"], ev["harm_sustain"]))
    add("any", ev["all_t"], ev["all_s"])  # every full-band onset (weaker events for the dense charts)
    out = sorted(slots.values(), key=lambda s: s.beat)
    # keep only slots that a full-band onset confirms (within 24 ms): every note lands on an audible attack
    if t_all.size:
        st = np.array([s.t for s in out])
        i = np.clip(np.searchsorted(t_all, st), 1, t_all.size - 1)
        dmin = np.minimum(np.abs(t_all[i - 1] - st), np.abs(t_all[i] - st))
        out = [s for s, d in zip(out, dmin) if d <= 0.024]
    for s in out:
        lo, mi, hi, ha = min(s.low, 2.0), min(s.mid, 2.0), min(s.high, 2.0), min(s.harm, 2.0)
        s.sal = 1.0 * lo + 0.85 * mi + 0.3 * hi + 0.95 * ha + 0.25 * max(lo, mi, ha) + 0.3 * min(s.any, 2.0) + metric_bonus(s.beat, bpb)
        top = max((lo, "kick"), (mi * 0.95, "snare"), (hi * 0.5, "hat"), (ha * 1.05, "melody"))
        s.src = top[1]
        if s.src != "melody" and s.pitch is None:
            s.sus = 0.0
    # bar energy 0.15..1 from the loudness per beat
    db = np.asarray(ev["beat_db"], float)
    lo_db, hi_db = np.percentile(db, 10), np.percentile(db, 95)
    e_beat = 0.15 + 0.85 * np.clip((db - lo_db) / max(1e-6, hi_db - lo_db), 0, 1)
    nb = int(math.ceil(e_beat.size / bpb))
    e_bar = np.array([e_beat[i * bpb:(i + 1) * bpb].mean() for i in range(nb)])
    # accents: first beat of a bar whose energy jumps up (section starts) with a strong low/mid hit
    for s in out:
        if abs(s.beat - round(s.beat)) < EPS and int(round(s.beat)) % bpb == 0:
            bi = int(round(s.beat)) // bpb
            if 1 <= bi < nb and e_bar[bi] >= 0.7 and e_bar[bi] - e_bar[max(0, bi - 2):bi].mean() > 0.12 and max(s.low, s.mid) > 0.6:
                s.accent = True
    return out, e_bar


# ---------------------------------------------------------------------------- selection + placement


def select(slots: list[Slot], e_bar: np.ndarray, bpb: int, rule: dict, scale: float) -> list[Slot]:
    by_bar: dict[int, list[Slot]] = {}
    for s in slots:
        by_bar.setdefault(int(s.beat // bpb + EPS), []).append(s)
    chosen: list[Slot] = []
    for bar in sorted(by_bar):
        e = e_bar[min(bar, e_bar.size - 1)]
        k = scale * (e ** rule["gamma"]) * bpb
        kk = int(k) + (1 if k - int(k) > 0.5 else 0)
        picked: list[Slot] = []
        for s in sorted(by_bar[bar], key=lambda s: (-s.sal, s.beat)):
            if len(picked) >= kk:
                break
            frac = s.beat - math.floor(s.beat + EPS)
            fine = not (abs(frac * 2 - round(frac * 2)) < EPS)  # 16th or triplet position
            if fine and (rule["run"] > 0.25 + EPS or s.sal < rule["run_sal"]):
                continue
            if rule["gap"] >= 1 and abs(frac) > EPS and abs(frac - 1) > EPS:
                if not (abs(frac - 0.5) < EPS and s.sal > 2.2):  # easy: on-beat (+ very strong 8ths)
                    continue
            if all(abs(s.beat - p.beat) >= min(rule["gap"], rule["run"] if fine else rule["gap"]) - EPS and
                   abs(s.t - p.t) * 1000 >= rule["gap_ms"] for p in picked):
                picked.append(s)
        chosen += picked
    chosen.sort(key=lambda s: s.beat)
    out: list[Slot] = []
    for s in chosen:  # gaps across bar lines
        if out and ((s.t - out[-1].t) * 1000 < rule["gap_ms"] or s.beat - out[-1].beat < min(rule["gap"], rule["run"]) - EPS):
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


def place(sel: list[Slot], diff: str, lanes: int, rule: dict, timing: dict, bpm0: float, dur_ms: float, max_simul: int,
          harm=None) -> list[dict]:
    jack_ms = max(rule["jack_ms"], 0.5 * 60000.0 / bpm0 + 1.0)
    P = Placer(lanes, rule, jack_ms)
    mel = [(s.beat, s.pitch) for s in sel if s.src == "melody" and s.pitch]
    notes: list[dict] = []
    holds = 0
    big_last = -1e9
    chords = 0
    hold_quant = 0.5 if diff == "easy" else 0.25
    harm_med = float(np.median(harm[0])) if harm is not None else 0.0
    for i, s in enumerate(sel):
        nxt = sel[i + 1] if i + 1 < len(sel) else None
        prange = [p for b, p in mel if abs(b - s.beat) <= 8] if s.pitch else None
        # ---- hold: the gap to the next note is long and the tonal sound keeps ringing through it
        hold_end_b = None
        if harm is not None and nxt is not None and holds < rule["hold_share"] * len(sel) + 2:
            release = 1.0 if diff == "easy" else (0.25 if diff == "master" else 0.5)
            L = math.floor((nxt.beat - s.beat - release) / hold_quant + EPS) * hold_quant
            L = min(L, 4.0)
            if L >= rule["hold_min"] - EPS:
                env, fps = harm
                end_t = float(beat_times(timing, [s.beat + L])[0])
                a, b, c = int((s.t - 0.02) * fps), int((s.t + 0.12) * fps), int(end_t * fps)
                if 0 <= a < b < c <= env.size:
                    start = float(env[a:b].max())
                    body = float(np.percentile(env[b:c], 20))
                    if start >= harm_med and body >= start - 7.0:
                        hold_end_b = s.beat + L
        lane = P.pick(s, prange)
        if lane is None:
            continue
        typ = "tap"
        t_ms = s.t * 1000
        if hold_end_b is not None and P.n_held(t_ms) == 0:
            end_t = float(beat_times(timing, [hold_end_b])[0] * 1000)
            if end_t <= dur_ms - 50:
                typ = "hold"
        if typ != "hold":
            if s.accent and s.beat - big_last >= (32 if diff == "easy" else 16) - EPS:
                typ = "big"
                big_last = s.beat
            elif diff in ("hard", "expert", "master") and abs(s.beat * 2 - round(s.beat * 2)) > EPS:
                typ = "small"
            elif s.src in ("hat", "snare") or abs(s.beat - round(s.beat)) > EPS:
                typ = "alt"
        note = {"beat": round(s.beat, 6), "lane": lane, "type": typ}
        if typ == "hold":
            note["endBeat"] = round(hold_end_b, 6)
            holds += 1
            P.commit(lane, s, end_t=float(beat_times(timing, [hold_end_b])[0] * 1000), end_b=hold_end_b)
        else:
            P.commit(lane, s)
        notes.append(note)
        # ---- chord: a second note on the other hand for accents / strong on-beat hits
        if rule["simul"] >= 2 and typ != "hold" and P.n_held(t_ms) == 0:
            strong_on_beat = abs(s.beat - round(s.beat)) < EPS and (max(s.low, s.mid) > 1.0 and s.low > 0.3 and s.mid > 0.3
                                                                     or rule.get("relax") and max(s.low, s.mid, s.harm) > 0.4)
            if rule.get("relax") and max(s.low, s.mid, s.harm) > (0.3 if abs(s.beat * 2 - round(s.beat * 2)) < EPS else 0.8):
                strong_on_beat = True
            if (s.accent or strong_on_beat) and chords < rule["chord"] * (i + 1) + 1:
                other = 1 - P.hand(lane)
                l2 = P.pick(s, prange, avoid={lane}, want_hand=other)
                if l2 is not None and P.hand(l2) == other:
                    notes.append({"beat": round(s.beat, 6), "lane": l2, "type": "big" if typ == "big" else ("small" if typ == "small" else "alt")})
                    P.commit(l2, s, primary=False)
                    chords += 1
                    # 6-lane master: a third note on the biggest accents
                    if max_simul >= 3 and typ == "big":
                        l3 = P.pick(s, prange, avoid={lane, l2})
                        if l3 is not None:
                            notes.append({"beat": round(s.beat, 6), "lane": l3, "type": "big"})
                            P.commit(l3, s, primary=False)
    return notes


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
    """Strong candidates per second (decides 6-lane masters)."""
    dur = an["durationMs"] / 1000
    return sum(1 for s in slots if s.sal > 1.0) / max(1.0, dur)


def build_chart(slots, e_bar, an, diff, lanes, song_id, harm=None):
    rule = dict(RULES[diff])
    bpb = an["beatsPerBar"]
    timing = an["timing"]
    bpm0 = timing["bpms"][0]["bpm"]
    dur_ms = an["durationMs"]
    max_simul = 3 if (diff == "master" and lanes == 6) else (1 if diff == "easy" else 2)
    lo_b, hi_b = NPS_BAND[diff]
    target = (lo_b + hi_b) / 2

    def make(scale):
        sel = select(slots, e_bar, bpb, rule, scale)
        notes = place(sel, diff, lanes, rule, timing, bpm0, dur_ms, max_simul, harm)
        if not notes:
            return None, 0.0
        c = {"songId": song_id, "difficulty": diff, "level": LEVELS[diff][0], "lanes": lanes, "author": AUTHOR,
             "speedMultiplier": SPEED[diff], "timing": timing, "notes": notes}
        return c, nps_of(c)

    for attempt in range(8):
        c, nps = solve(make, target)
        if nps >= lo_b or diff == "easy":
            break
        # sparse audio (slow songs, few hits): more two-note chords on the beats
        rule["chord"] += 0.08
        rule["relax"] = True
        rule["run_sal"] = 0.0
        rule["gamma"] = max(0.6, rule["gamma"] - 0.2)
    c["level"] = LEVELS[diff][1] if nps >= target else LEVELS[diff][0]
    return c, nps


def solve(make, target):
    lo, hi = 0.05, 12.0
    best = None
    for _ in range(36):
        mid = (lo + hi) / 2
        c, nps = make(mid)
        if c is None:
            lo = mid
            continue
        if best is None or abs(nps - target) < abs(best[1] - target):
            best = (c, nps)
        if nps < target:
            lo = mid
        else:
            hi = mid
        if abs(nps - target) < 0.03:
            break
    return best


def build_song(e: dict, work: Path, out: Path) -> dict:
    wd = work / e["id"]
    an = json.loads((wd / "analysis.json").read_text())
    ev = dict(np.load(wd / "events.npz"))
    slots, e_bar = build_slots(an, ev)
    harm = (ev["harm_env"], float(ev["harm_fps"])) if "harm_env" in ev else None
    sid = e["id"]
    sd = out / sid
    sd.mkdir(parents=True, exist_ok=True)
    m6 = e.get("master6")
    if m6 is None:
        m6 = candidate_rate(slots, an) >= 2.2 and an["bpm"] >= 95
    refs = []
    stats = {}
    for diff in DIFFS:
        lanes = 6 if (diff == "master" and m6) else 4
        c, nps = build_chart(slots, e_bar, an, diff, lanes, sid, harm)
        if diff == "master" and lanes == 4 and nps < NPS_BAND["master"][0]:
            lanes = 6  # sparse audio: the 6-lane layout allows the extra chords the density band needs
            c, nps = build_chart(slots, e_bar, an, diff, lanes, sid, harm)
        stars = rate(c)
        (sd / f"{diff}.lnchart").write_text(serialize(c))
        refs.append({"difficulty": diff, "level": c["level"], "lanes": lanes, "file": f"{diff}.lnchart", "noteCount": len(c["notes"]), "stars": stars})
        types = {}
        for n in c["notes"]:
            types[n["type"]] = types.get(n["type"], 0) + 1
        stats[diff] = {"nps": round(nps, 2), "types": types}
    # copy audio
    import shutil

    shutil.copyfile(wd / "audio.ogg", sd / "audio.ogg")
    timing = an["timing"]
    bpms = [p["bpm"] for p in timing["bpms"]]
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
    (wd / "chart-stats.json").write_text(json.dumps(stats))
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
