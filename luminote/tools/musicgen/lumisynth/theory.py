"""Music theory helpers and a tiny tracker-style notation.

Melody strings (one token per grid step):
    "C5"   note on        "C5!"  accent      "C5?"  ghost (soft)
    "~C5"  legato/glide from the previous note
    "-"    tie (extend previous note by one step)
    "."    rest           "|"    bar separator (ignored)

Hit strings (drums), one char per step:  x=1.0  X=accent  o=0.7  g=ghost  .=rest
"""
from __future__ import annotations

import re
from dataclasses import dataclass, field

PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
_NOTE = re.compile(r"^([A-G])(#|b)?(-?\d)$")


def nn(name: str) -> int:
    m = _NOTE.match(name)
    if not m:
        raise ValueError(f"bad note {name!r}")
    p = PC[m.group(1)] + {"#": 1, "b": -1, None: 0}[m.group(2)]
    return p + 12 * (int(m.group(3)) + 1)


@dataclass
class Ev:
    """A musical event in beats. `pitch` is a MIDI number (drums: 0)."""

    beat: float
    dur: float
    pitch: float = 0.0
    vel: float = 0.85
    p: dict = field(default_factory=dict)

    def end(self):
        return self.beat + self.dur


def seq(text: str, start: float = 0.0, step: float = 0.25, vel: float = 0.85, tr: int = 0, **params) -> list[Ev]:
    out: list[Ev] = []
    pos = start
    for tok in text.replace("|", " ").split():
        if tok == ".":
            pos += step
            continue
        if tok == "-":
            if out:
                out[-1].dur += step
            pos += step
            continue
        glide = tok.startswith("~")
        if glide:
            tok = tok[1:]
        v = vel
        if tok.endswith("!"):
            v, tok = min(1.0, vel + 0.15), tok[:-1]
        elif tok.endswith("?"):
            v, tok = vel * 0.55, tok[:-1]
        ev = Ev(pos, step, nn(tok) + tr, v, dict(params))
        if glide:
            ev.p["glide"] = True
        out.append(ev)
        pos += step
    return out


def hits(pattern: str, start: float = 0.0, step: float = 0.25, vel: float = 1.0, pitch: float = 0.0, dur=None, **params) -> list[Ev]:
    out = []
    pos = start
    table = {"x": 0.85, "X": 1.0, "o": 0.65, "g": 0.38}
    for ch in pattern:
        if ch in " |":
            continue
        if ch in table:
            out.append(Ev(pos, dur if dur is not None else step, pitch, table[ch] * vel, dict(params)))
        pos += step
    return out


QUAL = {
    "": [0, 4, 7], "maj": [0, 4, 7], "m": [0, 3, 7], "5": [0, 7], "dim": [0, 3, 6], "aug": [0, 4, 8],
    "7": [0, 4, 7, 10], "maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "m7b5": [0, 3, 6, 10],
    "6": [0, 4, 7, 9], "m6": [0, 3, 7, 9], "69": [0, 4, 7, 9, 14],
    "9": [0, 4, 7, 10, 14], "maj9": [0, 4, 7, 11, 14], "m9": [0, 3, 7, 10, 14], "add9": [0, 4, 7, 14],
    "madd9": [0, 3, 7, 14], "sus2": [0, 2, 7], "sus4": [0, 5, 7], "7sus4": [0, 5, 7, 10],
    "9sus4": [0, 5, 7, 10, 14], "11": [0, 7, 10, 14, 17], "m11": [0, 3, 7, 10, 14, 17],
    "13": [0, 4, 10, 14, 21], "maj7#11": [0, 4, 7, 11, 18], "7b9": [0, 4, 7, 10, 13], "mmaj7": [0, 3, 7, 11],
    "maj13": [0, 4, 7, 11, 14, 21],
}
_CH = re.compile(r"^([A-G])(#|b)?([^/]*)(?:/([A-G])(#|b)?)?$")


@dataclass
class Chord:
    root: int  # pitch class
    ivals: list[int]
    bass: int  # pitch class of bass note
    name: str

    def pcs(self):
        return [(self.root + i) % 12 for i in self.ivals]


def chord(name: str) -> Chord:
    m = _CH.match(name)
    if not m:
        raise ValueError(name)
    root = (PC[m.group(1)] + {"#": 1, "b": -1, None: 0}[m.group(2)]) % 12
    q = m.group(3)
    if q not in QUAL:
        raise ValueError(f"unknown chord quality {q!r} in {name}")
    bass = root
    if m.group(4):
        bass = (PC[m.group(4)] + {"#": 1, "b": -1, None: 0}[m.group(5)]) % 12
    return Chord(root, QUAL[q], bass, name)


def transpose_chord(c: Chord, st: int) -> Chord:
    return Chord((c.root + st) % 12, c.ivals, (c.bass + st) % 12, c.name)


def voicing(c: Chord, center: int = 64, n: int | None = None, spread: int = 12, drop_root=False) -> list[int]:
    """Close voicing of chord tones around `center` (MIDI)."""
    ivals = list(c.ivals)
    if drop_root and len(ivals) >= 4:
        ivals = ivals[1:]
    if n is not None and len(ivals) > n:
        # keep 3rd/7th/extensions over the 5th & root
        pri = sorted(ivals, key=lambda i: {0: 3, 7: 4}.get(i % 12, 0))
        ivals = sorted(pri[:n])
    lo = center - spread // 2
    notes = []
    for i in ivals:
        pc = (c.root + i) % 12
        m = lo + ((pc - lo) % 12)
        notes.append(m)
    return sorted(set(notes))


def bass_note(c: Chord, low: int = 33) -> int:
    """Bass pitch in [low, low+12)."""
    return low + ((c.bass - low) % 12)


def chord_tone_near(c: Chord, target: int, degree_idx: int = 0) -> int:
    pcs = c.pcs()
    best = None
    for pc in pcs:
        for o in range(-2, 3):
            m = target - (target % 12) + pc + 12 * o
            if best is None or abs(m - target) < abs(best - target):
                best = m
    return best


def arp_notes(c: Chord, center: int, count: int = 4, octaves: int = 2) -> list[int]:
    base = voicing(c, center, n=4)
    out = []
    o = 0
    while len(out) < count * octaves:
        for b in base:
            out.append(b + 12 * o)
        o += 1
    return out
