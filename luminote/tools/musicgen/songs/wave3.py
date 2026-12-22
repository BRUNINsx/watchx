"""Composition helpers added for the wave-3 songs (the original three songs do not use them)."""
from __future__ import annotations

from lumisynth.theory import Ev, bass_note, voicing

from .common import BAR, mel


def lines(rows, bar0, step=0.25, vel=0.85, tr=0, **p):
    """One melody string per bar (a row may span several bars) starting at bar0."""
    out = []
    bar = bar0
    for r in rows:
        evs = mel(r, 0, step=step, vel=vel, tr=tr, **p)
        out += [Ev(e.beat + bar * BAR, e.dur, e.pitch, e.vel, dict(e.p)) for e in evs]
        n_steps = len([t for t in r.replace("|", " ").split()])
        bar += max(1, round(n_steps * step / BAR))
    return out


def harmonize(evs, prog, lo=3, hi=9, vel_mul=0.8, **p):
    """Second voice under a melody: the nearest chord tone 3..9 semitones below."""
    out = []
    for e in evs:
        c = prog.at(e.beat)
        pcs = set(c.pcs())
        cand = [e.pitch - d for d in range(lo, hi + 1) if int(e.pitch - d) % 12 in pcs]
        m = cand[0] if cand else e.pitch - lo
        q = dict(e.p)
        q.update(p)
        out.append(Ev(e.beat, e.dur, m, e.vel * vel_mul, q))
    return out


def power(prog, bar0, bar1, pattern, low=40, step=0.25, vel=0.9, octave=True, fifth=True):
    """Power-chord guitar hits. Pattern chars per step: X accent, x open, m palm-muted,
    - tie (extend previous), . rest. Root = chord bass note in [low, low+12)."""
    toks = [c for c in pattern if c not in " |"]
    out = []
    beat = bar0 * BAR
    i = 0
    while beat < bar1 * BAR - 1e-9:
        ch = toks[i % len(toks)]
        i += 1
        if ch == "-" and out:
            out[-1].dur += step
        elif ch in "Xxm":
            c = prog.at(beat)
            r = bass_note(c, low)
            notes = [r] + ([r + 7] if fifth else []) + ([r + 12] if octave else [])
            v = vel * (1.0 if ch == "X" else 0.85 if ch == "x" else 0.7)
            out.append(Ev(beat, step, float(r + 12), v, {"notes": notes, "mute": ch == "m"}))
        beat += step
    return out


def chip_chords(prog, bar0, bar1, center=64, step=None):
    """Tracker-style chord: one sustained note per chord with a fast arpeggio (ev.p['arp'])."""
    out = []
    for b, e, c in prog.changes(bar0 * BAR, bar1 * BAR):
        v = voicing(c, center, n=3)
        root = v[0]
        offs = [m - root for m in v] + [12]
        s = b
        while s < e - 1e-9:
            d = min(step or (e - b), e - s)
            out.append(Ev(s, d, float(root), 0.8, {"arp": offs}))
            s += d
    return out


def roots(prog, bar0, bar1, low=28, vel=0.8, gate=1.0):
    out = []
    for b, e, c in prog.changes(bar0 * BAR, bar1 * BAR):
        out.append(Ev(b, e - b, float(bass_note(c, low)), vel, {"gate": gate}))
    return out


def drum_fill(bar, pattern, step=0.25, vel=1.0, **p):
    """One bar of hits (x X o g .) at `bar`."""
    table = {"x": 0.85, "X": 1.0, "o": 0.65, "g": 0.38}
    out = []
    for i, ch in enumerate(c for c in pattern if c not in " |"):
        if ch in table:
            out.append(Ev(bar * BAR + i * step, step, 0.0, table[ch] * vel, dict(p)))
    return out


def toms(bar, pattern, pitches=(50, 45, 41, 38), step=0.25, vel=0.9):
    """Tom fill: digits 1-4 pick the tom (high -> floor), . rest."""
    out = []
    for i, ch in enumerate(c for c in pattern if c not in " |"):
        if ch.isdigit():
            out.append(Ev(bar * BAR + i * step, step, float(pitches[int(ch) - 1]), vel))
    return out


def syllables(evs, text):
    """Give each note a wordless syllable (consonant + vowel) for VocalSynth, cycling
    through `text` ("ra i ku na e..."). Consonants: k t s n r h (none = vowel only)."""
    syl = text.split()
    for i, e in enumerate(sorted(evs, key=lambda e: e.beat)):
        sy = syl[i % len(syl)]
        v = sy[-1]
        c = sy[:-1]
        e.p["vowel"] = v
        if c and not e.p.get("glide"):
            e.p["cons"] = c[0]
    return evs
