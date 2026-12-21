"""Composition helpers shared by the songs (progressions, grooves, fills)."""
from __future__ import annotations

import bisect

from lumisynth.theory import Ev, bass_note, chord, transpose_chord, voicing

BAR = 4  # beats per bar


class Prog:
    """Chord timeline. Add bars with `add(bar0, ["Fmaj7", "Em7 A7", ...])`:
    one entry per bar; a space splits the bar evenly between chords."""

    def __init__(self):
        self.beats: list[float] = []
        self.chords = []

    def add(self, bar0: int, bars: list[str], tr: int = 0):
        for i, spec in enumerate(bars):
            names = spec.split()
            step = BAR / len(names)
            for j, nm in enumerate(names):
                b = (bar0 + i) * BAR + j * step
                c = chord(nm)
                if tr:
                    c = transpose_chord(c, tr)
                k = bisect.bisect_left(self.beats, b)
                if k < len(self.beats) and abs(self.beats[k] - b) < 1e-9:
                    self.chords[k] = c
                else:
                    self.beats.insert(k, b)
                    self.chords.insert(k, c)
        return self

    def at(self, beat: float):
        k = bisect.bisect_right(self.beats, beat + 1e-9) - 1
        return self.chords[max(0, k)]

    def changes(self, b0: float, b1: float):
        """[(start, end, chord)] for chord spans intersecting [b0, b1)."""
        out = []
        for i, b in enumerate(self.beats):
            e = self.beats[i + 1] if i + 1 < len(self.beats) else float("inf")
            if e <= b0 or b >= b1:
                continue
            out.append((max(b, b0), min(e, b1), self.chords[i]))
        return out


def bars(b0, b1):
    return b0 * BAR, b1 * BAR


# ---------------------------------------------------------------------------
# Pitched parts derived from the progression
# ---------------------------------------------------------------------------

def bassline(prog: Prog, bar0: int, bar1: int, pattern: str, low: int = 33, step: float = 0.25, vel: float = 0.85,
             gate: float = 0.9, **p) -> list[Ev]:
    """Pattern tokens (one per step, repeated per bar):
    R root · O octave · 5 fifth · 3 third · 7 seventh · b flat-7 · g ghost root
    ~X glide into X · ! accent suffix · - tie · . rest"""
    toks = pattern.split()
    out: list[Ev] = []
    beat = bar0 * BAR
    end = bar1 * BAR
    i = 0
    while beat < end - 1e-9:
        t = toks[i % len(toks)]
        i += 1
        if t == ".":
            beat += step
            continue
        if t == "-":
            if out:
                out[-1].dur += step
            beat += step
            continue
        c = prog.at(beat)
        root = bass_note(c, low)
        glide = t.startswith("~")
        t = t.lstrip("~")
        acc = t.endswith("!")
        t = t.rstrip("!")
        v = vel
        third = 3 if 3 in c.ivals else 4
        sev = 10 if 10 in c.ivals else (11 if 11 in c.ivals else 10)
        m = {"R": 0, "O": 12, "5": 7, "3": third, "7": sev, "b": 10, "g": 0, "8": -12, "4": 5, "6": 9, "2": 2}[t]
        if t == "g":
            v = vel * 0.45
        if acc:
            v = min(1.0, vel + 0.15)
        ev = Ev(beat, step, root + m, v, dict(p, gate=gate))
        if glide:
            ev.p["glide"] = True
        if acc:
            ev.p["slap"] = True
        out.append(ev)
        beat += step
    return out


def stabs(prog: Prog, bar0: int, bar1: int, pattern: str, center: int = 66, step: float = 0.25, vel: float = 0.8,
          n: int | None = 4, drop_root=False, **p) -> list[Ev]:
    """Whole-chord events (ev.p['notes']) on a hit pattern (x X o g . -)."""
    out = []
    beat = bar0 * BAR
    end = bar1 * BAR
    toks = [c for c in pattern if c not in " |"]
    i = 0
    table = {"x": 0.85, "X": 1.0, "o": 0.65, "g": 0.4}
    while beat < end - 1e-9:
        ch = toks[i % len(toks)]
        i += 1
        if ch == "-" and out:
            out[-1].dur += step
        elif ch in table:
            c = prog.at(beat)
            notes = voicing(c, center, n=n, drop_root=drop_root)
            out.append(Ev(beat, step, float(notes[-1]), vel * table[ch], dict(p, notes=notes)))
        beat += step
    return out


def chord_hits(prog: Prog, bar0: int, bar1: int, pattern: str, center: int = 62, step: float = 0.25, vel: float = 0.75,
               n: int | None = 4, spread=0.0, **p) -> list[Ev]:
    """Same as stabs() but one event per chord tone (for per-note instruments).
    `spread` strums the notes (beats between voices)."""
    out = []
    for e in stabs(prog, bar0, bar1, pattern, center, step, vel, n, **p):
        for k, m in enumerate(e.p["notes"]):
            q = dict(p)
            out.append(Ev(e.beat + k * spread, e.dur - k * spread, float(m), e.vel, q))
    return out


def pad(prog: Prog, bar0: int, bar1: int, center: int = 60, vel: float = 0.7, n: int | None = 4, legato=0.0, **p):
    out = []
    for b, e, c in prog.changes(bar0 * BAR, bar1 * BAR):
        for m in voicing(c, center, n=n):
            out.append(Ev(b, e - b + legato, float(m), vel, dict(p)))
    return out


def arp(prog: Prog, bar0: int, bar1: int, center: int = 72, step: float = 0.25, order=(0, 1, 2, 3, 2, 1),
        vel: float = 0.7, accent_every: int = 4, n: int = 4, octave_span: int = 2, gate: float = 0.9, **p):
    out = []
    beat = bar0 * BAR
    end = bar1 * BAR
    i = 0
    while beat < end - 1e-9:
        c = prog.at(beat)
        v = voicing(c, center, n=n)
        pool = [m + 12 * o for o in range(octave_span) for m in v]
        idx = order[i % len(order)] % len(pool)
        vv = vel * (1.0 if i % accent_every == 0 else 0.78)
        out.append(Ev(beat, step * gate, float(pool[idx]), vv, dict(p)))
        beat += step
        i += 1
    return out


# ---------------------------------------------------------------------------
# Drums
# ---------------------------------------------------------------------------

def pattern_bars(pattern: str, bar0: int, bar1: int, step: float = 0.25, vel: float = 1.0, **p) -> list[Ev]:
    """Repeat a hit pattern (x X o g .) from bar0 to bar1."""
    toks = [c for c in pattern if c not in " |"]
    table = {"x": 0.85, "X": 1.0, "o": 0.65, "g": 0.38}
    out = []
    beat = bar0 * BAR
    i = 0
    while beat < bar1 * BAR - 1e-9:
        ch = toks[i % len(toks)]
        if ch in table:
            out.append(Ev(beat, step, 0.0, table[ch] * vel, dict(p)))
        beat += step
        i += 1
    return out


def four_floor(bar0, bar1, vel=1.0, skip_last_beat=False):
    out = pattern_bars("X...x...x...x...", bar0, bar1, vel=vel)
    if skip_last_beat:
        out = [e for e in out if e.beat < bar1 * BAR - 1]
    return out


def snare_roll(bar0: int, nbars: int, v0=0.35, v1=1.0, stop_beats: float = 0.0):
    """Classic build: quarters -> 8ths -> 16ths (-> 32nds in last half bar)."""
    out = []
    total = nbars * BAR - stop_beats
    b = 0.0
    while b < total - 1e-9:
        frac = b / (nbars * BAR)
        if frac < 0.25:
            st = 1.0
        elif frac < 0.5:
            st = 0.5
        elif frac < 0.875:
            st = 0.25
        else:
            st = 0.125
        out.append(Ev(bar0 * BAR + b, st, 0.0, v0 + (v1 - v0) * frac ** 1.4))
        b += st
    return out


def mel(text: str, bar0: int, step: float = 0.25, vel: float = 0.85, tr: int = 0, **p):
    from lumisynth.theory import seq
    return seq(text, bar0 * BAR, step, vel, tr, **p)


def transpose(evs, st):
    out = []
    for e in evs:
        q = dict(e.p)
        if "notes" in q:
            q["notes"] = [m + st for m in q["notes"]]
        out.append(Ev(e.beat, e.dur, e.pitch + st if e.pitch else e.pitch, e.vel, q))
    return out


def shift(evs, beats):
    return [Ev(e.beat + beats, e.dur, e.pitch, e.vel, dict(e.p)) for e in evs]


# ---------------------------------------------------------------------------
# Automation (track fx callables)
# ---------------------------------------------------------------------------

def _curve(points, ctx, log=True):
    import numpy as np
    sc = ctx["score"]
    n = ctx["n"]
    xs = np.array([sc.beat_to_sample(b) for b, _ in points])
    ys = np.array([v for _, v in points], dtype=float)
    idx = np.arange(n)
    if log:
        return np.exp(np.interp(idx, xs, np.log(ys)))
    return np.interp(idx, xs, ys)


def auto_filter(points, q=0.8, mode="lp"):
    """points: [(beat, cutoff_hz), ...] (log-interpolated)."""
    def f(buf, ctx):
        from lumisynth.dsp import svf
        return svf(buf, _curve(points, ctx), q, mode)
    return f


def auto_gain(points):
    """points: [(beat, gain_linear), ...] (linear interpolation)."""
    def f(buf, ctx):
        return buf * _curve(points, ctx, log=False)[None, :]
    return f


def eq_fx(**kw):
    def f(buf, ctx):
        from lumisynth import fx
        return fx.eq(buf, **kw)
    return f


def chorus_fx(rate_hz=0.5, depth_ms=2.5, base_ms=10.0, mix=0.4):
    def f(buf, ctx):
        from lumisynth import fx
        sc = ctx["score"]
        return fx.chorus(buf, rate_hz, depth_ms, base_ms, mix, t0=-sc.offset_samples / 44100.0)
    return f


def width_fx(w=1.3):
    def f(buf, ctx):
        from lumisynth import fx
        return fx.stereo_width(buf, w)
    return f


def sat_fx(drive=1.5, mix=1.0):
    def f(buf, ctx):
        from lumisynth import fx
        return fx.saturate(buf, drive, mix)
    return f
