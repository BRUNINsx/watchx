#!/usr/bin/env python3
"""NoteX chart generator.

Reads the note events exported by tools/musicgen/build.py (.build/<id>/events.json
and report.json) and writes, for every song:

    game/public/songs/<id>/<difficulty>.lnchart   (ChartFile JSON, serializeChart layout)
    game/public/songs/<id>/song.json              (SongMeta)
and game/public/songs/index.json                  (CatalogManifest + menu music)

    python3 tools/charts/generate.py              # all songs
    python3 tools/charts/generate.py hyperlane-2099   # only these ids (index.json is always rewritten)

How a chart is made (deterministic, no randomness):
 1. Every chart-enabled track onset becomes a candidate on the 1/16 grid.
    Salience = role weight x velocity + metric bonus (downbeat > beat > 8th > 16th).
    The melody (role "lead") dominates; drums, bass and chords fill in.
 2. Per bar, the K most salient slots are kept, K = scale x section energy x bar
    length; `scale` is solved by bisection so the average notes/s hits the
    difficulty target. A minimum gap per difficulty keeps the rhythm readable.
 3. Lanes follow the melody contour (pitch up -> lane to the right), drums
    alternate hands (kick left, snare/clap right), fast runs alternate thumbs.
    Constraints: max simultaneous notes, no same-lane repeat closer than 1/8
    beat... (see RULES), nothing inside a hold, nothing before 1.5 s.
 4. Types: hold (long melody notes), big (section downbeats / impacts),
    small (16th runs, hard+), alt (off-beats or second instrument), tap.
"""
from __future__ import annotations

import json
import math
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent  # luminote/
MUSICGEN = ROOT / "tools" / "musicgen"
BUILD = MUSICGEN / ".build"
PUBLIC = ROOT / "game" / "public" / "songs"
sys.path.insert(0, str(MUSICGEN))

import songs  # noqa: E402

ARTIST = "NoteX Sound Lab"
LICENSE = {
    "type": "original",
    "holder": "NoteX Sound Lab (projeto NoteX)",
    "terms": "Composição original criada por código para o projeto NoteX. Uso, redistribuição no app, "
             "prévias e divulgação liberados.",
    "verified": True,
    "attribution": "Música: NoteX Sound Lab",
}

# difficulty rules -----------------------------------------------------------
RULES = {
    #          target nps, min gap (beats), max simult, jack gap (beats), level, speed, hold min (beats), chord share
    "easy":   dict(nps=1.25, gap=1.0, simul=1, jack=1.0, level=2, speed=0.9, hold_min=2.0, chord=0.0, holds_max=6, run_sal=9, chord_sal=9, gamma=0.8),
    "normal": dict(nps=2.4, gap=0.5, simul=2, jack=0.5, level=5, speed=1.0, hold_min=1.5, chord=0.05, holds_max=14, run_sal=9, chord_sal=1.3, gamma=1.0),
    "hard":   dict(nps=4.0, gap=0.25, simul=2, jack=0.5, level=8, speed=1.05, hold_min=1.0, chord=0.08, holds_max=24, run_sal=0.15, chord_sal=1.2, gamma=1.3),
    "expert": dict(nps=5.75, gap=0.25, simul=3, jack=0.5, level=11, speed=1.1, hold_min=1.0, chord=0.12, holds_max=30, run_sal=0.12, chord_sal=1.0, gamma=1.5),
    "master": dict(nps=8.0, gap=0.25, simul=3, jack=0.5, level=13, speed=1.15, hold_min=1.0, chord=0.18, holds_max=36, run_sal=0.0, chord_sal=0.85, gamma=1.5),
}
NPS_RANGE = {"easy": (1.0, 1.5), "normal": (2.0, 2.8), "hard": (3.5, 4.5), "expert": (5.0, 6.5), "master": (7.0, 9.0)}
LEVELS = {"easy": (2, 3), "normal": (5, 6), "hard": (8, 9), "expert": (11, 12), "master": (13, 14)}

ROLE_W = {"lead": 1.0, "bell": 0.55, "kick": 0.55, "snare": 0.6, "clap": 0.6, "bass": 0.42, "chord": 0.38,
          "arp": 0.22, "pluck": 0.5, "hat": 0.12, "ohat": 0.18, "perc": 0.16, "pad": 0.08, "crash": 0.45}
MELODIC = {"lead", "bell", "pluck", "bass", "chord", "arp", "pad"}
FIRST_NOTE_MS = 1500.0
EPS = 1e-6


def metric_bonus(beat):
    f = beat % 4
    if abs(f) < EPS:
        return 0.55
    if abs(beat - round(beat)) < EPS:
        return 0.32 if abs(f - 2) < EPS else 0.25
    if abs((beat * 2) - round(beat * 2)) < EPS:
        return 0.08
    return 0.0


class Slot:
    __slots__ = ("beat", "sal", "src", "pitch", "dur", "lead_dur", "roles", "accent", "prange")

    def __init__(self, beat):
        self.beat = beat
        self.sal = 0.0
        self.src = None
        self.pitch = None
        self.dur = 0.0
        self.lead_dur = 0.0
        self.roles = set()
        self.accent = False
        self.prange = None


def collect(ev, role_w=None):
    role_w = role_w or ROLE_W
    slots: dict[float, Slot] = {}
    best: dict[float, float] = {}
    for tr in ev["tracks"]:
        if not tr["chart"] or tr["role"] not in role_w:
            continue
        w = role_w[tr["role"]]
        for e in tr["events"]:
            b = round(e["beat"] * 4) / 4
            if abs(b - e["beat"]) > 0.01:
                continue  # off-grid (strums, 32nd rolls)
            s = slots.get(b)
            if s is None:
                s = slots[b] = Slot(b)
            contrib = w * (0.5 + 0.5 * e["vel"])
            if tr["role"] == "crash":
                s.accent = True
            # salience: strongest source + a little for every extra layer
            s.sal = max(s.sal, contrib) + 0.15 * min(s.sal, contrib)
            s.roles.add(tr["role"])
            if contrib > best.get(b, -1):
                best[b] = contrib
                s.src = tr["role"]
                if tr["role"] in MELODIC and e["pitch"] > 0:
                    s.pitch = e["pitch"]
                    s.dur = e["dur"]
            if tr["role"] == "lead":
                s.lead_dur = max(s.lead_dur, e["dur"])
                if s.pitch is None or s.src == "lead":
                    s.pitch = e["pitch"]
    for s in slots.values():
        s.sal += metric_bonus(s.beat)
    return slots


def section_energy(ev, beat):
    bar = beat / 4
    for s in ev["sections"]:
        if s["bar0"] <= bar < s["bar1"]:
            return s["energy"], s
    return 0.3, None


def select(ev, slots, rule, spb, scale):
    """Per-bar top-K selection with minimum gap. Returns sorted beats."""
    by_bar: dict[int, list[Slot]] = {}
    for s in slots.values():
        by_bar.setdefault(int(s.beat // 4 + EPS), []).append(s)
    chosen = []
    gap = rule["gap"]
    for bar in sorted(by_bar):
        energy, _ = section_energy(ev, bar * 4)
        k = scale * (energy ** rule["gamma"]) * 4 * spb
        kk = int(k)
        if (k - kk) > 0.5:
            kk += 1
        cand = sorted(by_bar[bar], key=lambda s: (-s.sal, s.beat))
        picked = []
        for s in cand:
            if len(picked) >= kk:
                break
            if all(abs(s.beat - p.beat) >= gap - EPS for p in picked):
                # 16ths only between strong neighbours (runs): need high salience
                if gap < 0.5 and abs(s.beat * 2 - round(s.beat * 2)) > EPS and s.sal < rule["run_sal"]:
                    continue
                picked.append(s)
        chosen += picked
    chosen.sort(key=lambda s: s.beat)
    # enforce min gap across bar lines
    out = []
    for s in chosen:
        if out and s.beat - out[-1].beat < gap - EPS:
            if s.sal > out[-1].sal:
                out[-1] = s
            continue
        out.append(s)
    return out


class Placer:
    def __init__(self, lanes, rule, spb):
        self.lanes = lanes
        self.rule = rule
        self.spb = spb
        self.half = lanes // 2
        self.last_on_lane = [-1e9] * lanes  # beat of last note start/end per lane
        self.hold_until = [-1e9] * lanes
        self.cursor = (lanes - 1) / 2
        self.prev_pitch = None
        self.prev_lane = None
        self.prev_beat = -1e9
        self.drum_count = 0

    def hand(self, lane):
        return 0 if lane < self.half else 1

    def free(self, lane, beat):
        if self.hold_until[lane] >= beat - EPS:
            return False
        return beat - self.last_on_lane[lane] >= self.rule["jack"] - EPS

    def held_hands(self, beat):
        return {self.hand(l) for l in range(self.lanes) if self.hold_until[l] >= beat - EPS}

    def active_holds(self, beat):
        return sum(1 for l in range(self.lanes) if self.hold_until[l] >= beat - EPS)

    def desired(self, slot):
        n = self.lanes
        if slot.pitch is not None and slot.src in MELODIC:
            if self.prev_pitch is None:
                d = 0.0
            else:
                dp = slot.pitch - self.prev_pitch
                if dp == 0:
                    d = 1.0 if self.cursor < (n - 1) / 2 else -1.0
                else:
                    d = math.copysign(1.0 if abs(dp) <= 4 else 2.0 if abs(dp) <= 9 else 3.0, dp)
                    if n == 4:
                        d = max(-2.0, min(2.0, d))
            t = self.cursor + d
            if slot.prange is not None:
                w = slot.prange  # pitches of the melody around this note (sorted)
                below = sum(1 for p in w if p < slot.pitch) + 0.5 * sum(1 for p in w if p == slot.pitch)
                a = below / len(w) * (n - 1) * 1.3 - 0.15 * (n - 1)  # percentile -> lane, slight overshoot
                t = 0.25 * t + 0.75 * a  # contour (relative) blended with register (absolute)
            if t < 0:
                t = -t
            if t > n - 1:
                t = 2 * (n - 1) - t
            return int(round(max(0, min(n - 1, t))))
        # drums: kick -> left hand, snare/clap -> right hand, others alternate
        self.drum_count += 1
        if slot.src == "kick":
            pool = list(range(0, self.half))
        elif slot.src in ("snare", "clap"):
            pool = list(range(self.half, n))
        else:
            h = 1 - self.hand(self.prev_lane) if self.prev_lane is not None else 0
            pool = list(range(0, self.half)) if h == 0 else list(range(self.half, n))
        # walk across the hand's lanes so edges get used too
        k = (self.drum_count // 2) % (2 * len(pool) - 1) if len(pool) > 1 else 0
        idx = k if k < len(pool) else 2 * len(pool) - 2 - k
        return pool[idx if pool[0] >= self.half else len(pool) - 1 - idx]

    def pick(self, slot, avoid=(), want_hand=None):
        beat = slot.beat
        target = self.desired(slot)
        fast = beat - self.prev_beat < 0.5 - EPS
        held = self.held_hands(beat)
        cands = []
        for l in range(self.lanes):
            if l in avoid or not self.free(l, beat):
                continue
            h = self.hand(l)
            if h in held:
                continue
            cost = abs(l - target)
            if want_hand is not None and h != want_hand:
                cost += 10
            if fast and self.prev_lane is not None and h == self.hand(self.prev_lane):
                cost += 2.5  # alternate thumbs in runs
            if self.prev_lane is not None and l == self.prev_lane:
                cost += 0.6
            cands.append((cost, abs(l - (self.lanes - 1) / 2), l))
        if not cands:
            return None
        return min(cands)[2]

    def commit(self, lane, beat, end=None, slot=None, primary=True):
        self.last_on_lane[lane] = end if end is not None else beat
        if end is not None:
            self.hold_until[lane] = end
        if primary:
            self.cursor = 0.6 * lane + 0.4 * self.cursor
            if slot is not None and slot.pitch is not None and slot.src in MELODIC:
                self.prev_pitch = slot.pitch
            self.prev_lane = lane
            self.prev_beat = beat


def build_chart(ev, diff, lanes, scale_hint=None, rule=None, role_w=None):
    rule = rule or RULES[diff]
    spb = 60.0 / ev["bpm"]
    off = ev["offsetMs"]
    slots = collect(ev, role_w)
    min_beat = (FIRST_NOTE_MS - off) / (spb * 1000)
    slots = {b: s for b, s in slots.items() if b >= min_beat + EPS}
    # crash / section starts are accents
    starts = {sec["bar0"] * 4: sec for sec in ev["sections"]}
    last_beat = max(slots) if slots else 0

    def make(scale):
        sel = select(ev, slots, rule, spb, scale)
        return place(ev, sel, diff, lanes, rule, spb, starts)

    lo, hi = 0.2, 12.0
    best = None
    first_s = None
    for _ in range(40):
        mid = (lo + hi) / 2
        notes = make(mid)
        if not notes:
            lo = mid
            continue
        t0 = min(n["beat"] for n in notes) * spb
        t1 = max(n.get("endBeat", n["beat"]) for n in notes) * spb
        nps = len(notes) / max(1.0, t1 - t0)
        best = (notes, nps, mid)
        if nps < rule["nps"]:
            lo = mid
        else:
            hi = mid
        if abs(nps - rule["nps"]) < 0.03:
            break
    return best


def place(ev, sel, diff, lanes, rule, spb, starts):
    P = Placer(lanes, rule, spb)
    mel = [(s.beat, s.pitch) for s in sel if s.pitch is not None and s.src in MELODIC]
    for s in sel:
        if s.pitch is not None:
            w = [p for b, p in mel if abs(b - s.beat) <= 8 and p > 0]
            if len(w) >= 3:
                s.prange = sorted(w)
    notes = []
    holds = 0
    big_last = -1e9
    n_rows = len(sel)
    chord_budget = rule["chord"]
    chords = 0
    for i, s in enumerate(sel):
        b = s.beat
        nxt = sel[i + 1].beat if i + 1 < n_rows else b + 8
        energy, sec = section_energy(ev, b)
        is_start = abs(b - round(b)) < EPS and int(round(b)) in starts and starts[int(round(b))]["kind"] in (
            "chorus", "drop", "post", "verse")
        accent = (is_start and energy >= 0.8) or (s.accent and energy >= 0.85)
        # ---- hold?
        hold_end = None
        if "lead" in s.roles and s.lead_dur >= rule["hold_min"] - EPS and holds < rule["holds_max"]:
            L = s.lead_dur
            if diff == "easy":
                L = min(L, 2.0)
                # easy: nothing during the hold, and a full beat after it
                L = min(L, nxt - b - 1.0)
            else:
                L = min(L, 4.0)
            if L >= min(rule["hold_min"], 1.0) - EPS:
                hold_end = b + L
        lane = P.pick(s)
        if lane is None:
            continue
        typ = "tap"
        if hold_end is not None and P.active_holds(b) == 0:
            typ = "hold"
            holds += 1
        elif accent and b - big_last >= 16 - EPS and diff != "easy" or (diff == "easy" and accent and b - big_last >= 32):
            typ = "big"
            big_last = b
        elif diff in ("hard", "expert", "master") and abs(b * 2 - round(b * 2)) > EPS:
            typ = "small"
        elif s.src not in ("lead", "bell", "kick", "snare", "clap") or (abs(b - round(b)) > EPS and s.src != "lead"):
            typ = "alt"
        note = {"beat": b, "lane": lane, "type": typ}
        if typ == "hold":
            note["endBeat"] = round(hold_end * 4) / 4 if diff != "easy" else hold_end
            if note["endBeat"] <= b:
                note["type"] = "tap"
                del note["endBeat"]
        notes.append(note)
        P.commit(lane, b, note.get("endBeat"), s)
        # ---- chord (second note on the other hand)
        if rule["simul"] >= 2 and typ != "hold":
            want = (accent or (s.sal > rule["chord_sal"] and abs(b - round(b)) < EPS and energy >= 0.8)) \
                and chords < chord_budget * (i + 1) + 1 and P.active_holds(b) == 0
            if want:
                other = 1 - P.hand(lane)
                l2 = P.pick(s, avoid={lane}, want_hand=other)
                if l2 is not None and P.hand(l2) == other:
                    notes.append({"beat": b, "lane": l2, "type": "big" if typ == "big" else "alt"
                                  if typ != "small" else "small"})
                    P.commit(l2, b, None, s, primary=False)
                    chords += 1
    return notes


# --------------------------------------------------------------------------
# rating (port of game/src/core/rating.ts) and serialization (serializeChart)
# --------------------------------------------------------------------------

def to_ms(chart, beat):
    return chart["timing"]["offsetMs"] + beat * 60000.0 / chart["timing"]["bpms"][0]["bpm"]


def rate(chart):
    ns = sorted(({"t": to_ms(chart, n["beat"]), "e": to_ms(chart, n["endBeat"]) if "endBeat" in n else None,
                  "lane": n["lane"], "hold": n["type"] == "hold"} for n in chart["notes"]),
                key=lambda x: (x["t"], x["lane"]))
    n = len(ns)
    if n == 0:
        return 0.0
    w = [1.5 if x["hold"] else 1.0 for x in ns]
    total = sum(w)
    last = max(x["e"] if x["e"] is not None else x["t"] for x in ns)
    dur = max(last - ns[0]["t"], 1000.0)
    avg = total / (dur / 1000)
    win = min(4000.0, dur)
    peak = 0.0
    acc = 0.0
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
    switch_rate = switches / (rows - 1) if rows > 1 else 0
    chord_rate = chord_notes / n
    hold_rate = sum(1 for x in ns if x["hold"]) / n
    lastl = [-math.inf] * chart["lanes"]
    jacks = 0
    for x in ns:
        if x["t"] - lastl[x["lane"]] < 180:
            jacks += 1
        lastl[x["lane"]] = x["e"] if x["e"] is not None else x["t"]
    density = 0.6 * peak_nps + 0.4 * avg
    pattern = 1 + 0.15 * switch_rate + 0.25 * chord_rate + 0.15 * hold_rate + 0.4 * jacks / n
    lane_f = 1 + 0.08 * (chart["lanes"] - 4)
    # JS Math.round(x*10)/10 (half up)
    return math.floor(0.9 * density * pattern * lane_f * 10 + 0.5) / 10


def jnum(v):
    if isinstance(v, float) and v.is_integer():
        v = int(v)
    return json.dumps(v)


def serialize(c):
    o = ["{", '  "format": "luminote-chart",', '  "version": 1,', f'  "songId": {json.dumps(c["songId"])},',
         f'  "difficulty": {json.dumps(c["difficulty"])},', f'  "level": {jnum(c["level"])},',
         f'  "lanes": {jnum(c["lanes"])},', f'  "author": {json.dumps(c["author"], ensure_ascii=False)},']
    if "speedMultiplier" in c:
        o.append(f'  "speedMultiplier": {jnum(c["speedMultiplier"])},')
    o.append('  "timing": {')
    o.append(f'    "offsetMs": {jnum(c["timing"]["offsetMs"])},')
    o.append('    "bpms": [')
    bp = c["timing"]["bpms"]
    for i, p in enumerate(bp):
        o.append(f'      {{ "beat": {jnum(p["beat"])}, "bpm": {jnum(p["bpm"])} }}{"," if i < len(bp) - 1 else ""}')
    o.append("    ]")
    o.append("  },")
    ns = sorted(c["notes"], key=lambda n: (n["beat"], n["lane"]))
    o.append('  "notes": [')
    for i, n in enumerate(ns):
        s = f'{{ "beat": {jnum(n["beat"])}, "lane": {jnum(n["lane"])}, "type": {json.dumps(n["type"])}'
        if "endBeat" in n:
            s += f', "endBeat": {jnum(n["endBeat"])}'
        o.append(f"    {s} }}{',' if i < len(ns) - 1 else ''}")
    o.append("  ]")
    o.append("}")
    return "\n".join(o) + "\n"


def stats(chart, spb):
    ns = chart["notes"]
    t0 = min(n["beat"] for n in ns) * spb
    t1 = max(n.get("endBeat", n["beat"]) for n in ns) * spb
    types = {}
    for n in ns:
        types[n["type"]] = types.get(n["type"], 0) + 1
    return {"notes": len(ns), "nps": round(len(ns) / (t1 - t0), 2), "types": types}


def style_rules(style, diff):
    """Optional per-song chart style (META["chart_style"]); without one the defaults are used unchanged.
    holds_scale: multiplies holds_max · role_w: role weight overrides · rules: {diff|"all": {rule: value}}."""
    rule = dict(RULES[diff])
    if "holds_scale" in style:
        rule["holds_max"] = int(round(rule["holds_max"] * style["holds_scale"]))
    rule.update(style.get("rules", {}).get("all", {}))
    rule.update(style.get("rules", {}).get(diff, {}))
    role_w = {**ROLE_W, **style["role_w"]} if "role_w" in style else None
    return rule, role_w


def build_song(sid):
    mod = songs.load(sid)
    meta = mod.META
    ev = json.loads((BUILD / sid / "events.json").read_text())
    rep = json.loads((BUILD / sid / "report.json").read_text())
    spb = 60.0 / ev["bpm"]
    out_dir = PUBLIC / sid
    out_dir.mkdir(parents=True, exist_ok=True)
    refs = []
    style = meta.get("chart_style", {})
    for diff, lanes in meta["charts"].items():
        rule, role_w = style_rules(style, diff)
        notes, nps, scale = build_chart(ev, diff, lanes, rule=rule, role_w=role_w)
        chart = {"songId": sid, "difficulty": diff, "level": rule["level"], "lanes": lanes, "author": ARTIST,
                 "speedMultiplier": rule["speed"],
                 "timing": {"offsetMs": clean(rep["offsetMs"]), "bpms": [{"beat": 0, "bpm": clean(ev["bpm"])}]}, "notes": notes}
        st = rate(chart)
        # level: upper value of the band when the chart is dense for its difficulty
        lo, hi = LEVELS[diff]
        mid = sum(NPS_RANGE[diff]) / 2
        chart["level"] = hi if (nps >= mid or (lanes == 6 and diff == "hard")) else lo
        fname = f"{diff}.lnchart"
        (out_dir / fname).write_text(serialize(chart))
        s = stats(chart, spb)
        print(f"  {sid:<16} {diff:<7} lanes {lanes} lvl {chart['level']:>2}  notes {s['notes']:4d}  "
              f"nps {s['nps']:.2f}  stars {st:4.1f}  {s['types']}")
        refs.append({"difficulty": diff, "level": chart["level"], "lanes": lanes, "file": fname,
                     "noteCount": len(notes), "stars": st})
    song = {
        "format": "luminote-song", "version": 1, "id": sid, "title": meta["title"],
        **({"titleAlt": meta["titleAlt"]} if meta.get("titleAlt") else {}),
        "artist": ARTIST, "genre": meta["genre"], "category": "official", "bpm": ev["bpm"],
        "offsetMs": rep["offsetMs"], "durationMs": rep["durationMs"], "audio": "audio.ogg", "cover": "cover.webp",
        "preview": {"startMs": rep["previewStartMs"], "durationMs": 15000}, "scene": meta["scene"],
        "palette": meta["palette"], "license": LICENSE, "charts": refs, "tags": meta.get("tags", []),
        "description": meta["description"],
    }
    (out_dir / "song.json").write_text(json.dumps(clean(song), indent=2, ensure_ascii=False) + "\n")
    return song


def clean(v):
    """Integral floats -> int (so JSON shows 128, not 128.0)."""
    if isinstance(v, float) and v.is_integer():
        return int(v)
    if isinstance(v, dict):
        return {k: clean(x) for k, x in v.items()}
    if isinstance(v, list):
        return [clean(x) for x in v]
    return v


def write_index():
    menu = json.loads((BUILD / "menu" / "report.json").read_text())
    idx = {"format": "luminote-catalog", "version": 1, "songs": list(songs.SONG_IDS),
           "menuMusic": {"file": "menu/theme.ogg", "bpm": menu["bpm"], "offsetMs": menu["offsetMs"],
                         "loopStartMs": menu["loopStartMs"], "loopEndMs": menu["loopEndMs"]}}
    (PUBLIC / "index.json").write_text(json.dumps(clean(idx), indent=2, ensure_ascii=False) + "\n")


def main(argv):
    ids = argv or songs.SONG_IDS
    for sid in ids:
        build_song(sid)
    write_index()


if __name__ == "__main__":
    main(sys.argv[1:])
