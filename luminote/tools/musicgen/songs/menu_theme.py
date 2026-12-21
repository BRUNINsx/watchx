"""Luminote Theme — ambient menu loop, 90 BPM, D major (lydian colour), 32-bar loop.

Seamless loop: the 32-bar cycle is written three times (bars 0-96) and the whole
chain (render, reverbs, delays, sidechain, master) runs on it. The exported file
is the middle cycle (bars 32-64): it already contains the tails that spill over
from the previous cycle, so file end -> file start is sample-continuous.
Per-note randomness is seeded by beat % loop length, so every cycle is identical.

Loop form (bars): A 0-8 pad + glass motif · B 8-16 pulse + arp · C 16-24 melody ·
                  D 24-32 thins out back into A
"""
from lumisynth import instruments as I
from lumisynth.score import Score, Section
from lumisynth.theory import Ev

from .common import BAR, Prog, arp, bassline, chord_hits, eq_fx, mel, pad, pattern_bars, shift, width_fx

LOOP_BARS = 32
CYCLES = 3

META = {
    "id": "menu",
    "title": "Luminote Theme",
    "genre": "electronic",
    "scene": "aurora-peaks",
}

CH = ["Dmaj9", "Bm11", "Gmaj9", "A6"] * 2
CH_C = ["Gmaj7#11", "A6", "F#m7", "Bm9", "Gmaj7#11", "A6", "Dmaj9", "Dmaj9"]
MOTIF = ["A5 - - - F#5 - E5 -", "D5 - - - - - . .", "B5 - - - A5 - F#5 -", "E5 - - - - - . ."]
MELODY = [
    "F#5 - - - A5 - B5 -", "C#6 - - - B5 - A5 -", "A5 - - - F#5 - E5 -", "D5 - - - E5 - F#5 -",
    "B5 - - - A5 - G5 -", "E5 - - - F#5 - A5 -", "F#5 - - - - - - -", "E5 - - - - - . .",
]


def one_cycle(s, P, c0):
    """Write one 32-bar cycle starting at bar c0."""
    T = {t.name: t for t in s.tracks}
    b = c0
    T["pad"].add(pad(P, b, b + LOOP_BARS, center=60, vel=0.75, legato=0.0))
    T["glass"].add([e for i, ln in enumerate(MOTIF * 2) for e in mel(ln, b + i, step=0.5, vel=0.7)])
    T["glass"].add([e for i, ln in enumerate(MOTIF) for e in mel(ln, b + 24 + i, step=0.5, vel=0.6, tr=12)])
    # B/C: soft pulse
    T["kick"].add(pattern_bars("X.......x.......", b + 8, b + 24, vel=0.8))
    T["rim"].add(pattern_bars("....x..x....x...", b + 8, b + 24, vel=0.8))
    T["shaker"].add(pattern_bars("xgogxgogxgogxgog", b + 8, b + 28, vel=0.7))
    T["sub"].add(bassline(P, b + 8, b + 24, "R - - - - - - - R - - - - - - -", low=38, vel=0.8, gate=0.95))
    T["sub"].add(bassline(P, b + 24, b + 28, "R - - - - - - - - - - - - - - -", low=38, vel=0.6, gate=0.95))
    T["arp"].add(arp(P, b + 8, b + 28, center=74, step=0.5, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.65))
    T["ep"].add(chord_hits(P, b + 16, b + 24, "x-----x---x-----", center=64, spread=0.03, vel=0.65))
    T["lead"].add([e for i, ln in enumerate(MELODY) for e in mel(ln, b + 16 + i, step=0.5, vel=0.75)])


def compose() -> Score:
    total = LOOP_BARS * CYCLES
    s = Score(META["id"], META["title"], 90.0, offset_samples=0, bars=total, tail_s=0.5, fade_s=0.0)
    L = LOOP_BARS * BAR
    s.loop = (L, L, 2 * L, 2 * L)
    s.meta["loop_len_beats"] = L
    s.sections = [Section("A", "intro", LOOP_BARS, LOOP_BARS + 8, 0.3)]
    P = Prog()
    for c in range(CYCLES):
        P.add(c * LOOP_BARS, CH + CH + CH_C + CH)
    s.meta["prog"] = P

    s.track("kick", I.Kick(f_start=120, f_end=55, pitch_tau=0.04, decay=0.22, click=0.15, drive=1.2), role="kick",
            group="drums", level=-22.0, fx=[eq_fx(hp_hz=34.0)])
    s.track("rim", I.Rim(f=1500, decay=0.03), role="perc", group="drums", level=-31.0, pan=0.2,
            sends={"dly": 0.3, "hall": 0.2})
    s.track("shaker", I.Shaker(fc=7000, decay=0.04), role="perc", group="drums", level=-33.0, pan=-0.3)
    s.track("sub", I.SubBass(harm=0.3, drive=1.1), role="bass", level=-23.0, sidechain=0.3, sc_release=0.8,
            fx=[eq_fx(hp_hz=38.0)])
    s.track("pad", I.WarmPad(cutoff=1300, a=1.5, r=2.5, detune=16), role="pad", level=-22.0, sidechain=0.2,
            sc_release=1.0, sends={"hall": 0.4}, fx=[width_fx(1.4), eq_fx(hp_hz=120.0)])
    s.track("glass", I.Bell(ratio=3.0, index=1.4, decay=1.8, idx_decay=0.5), role="bell", level=-24.0,
            sends={"hall": 0.45, "dly": 0.3})
    s.track("arp", I.SynthPluck(cutoff=600, env_amt=2400, decay=0.22, wave="square", pw=0.4), role="arp",
            level=-28.0, sends={"dly": 0.35, "hall": 0.2}, fx=[width_fx(1.2)])
    s.track("ep", I.EPiano(decay=2.0, index=1.2, tremolo=0.3, trem_hz=3.0), role="chord", level=-25.0,
            sends={"hall": 0.3})
    s.track("lead", I.Lead(cutoff=1500, env_amt=1500, square_amt=0.2, detune=6, vib_cents=14, vib_rate=4.8, a=0.05,
                           r=0.4), role="lead", level=-22.0, sends={"hall": 0.35, "dly": 0.25})
    for c in range(CYCLES):
        one_cycle(s, P, c * LOOP_BARS)
    for e in s.get("arp").events:
        e.p["pan"] = 0.35 if int(round(e.beat * 2)) % 2 else -0.35

    s.returns = {
        "dly": {"type": "delay", "beats": 1.5, "feedback": 0.45, "lp_hz": 3800.0, "to": {"hall": 0.3}, "level": -29.0},
        "hall": {"type": "reverb", "rt60": 5.0, "predelay": 0.05, "damp": 0.6, "level": -24.0, "seed": 41},
    }
    s.master = {
        "music_glue": {"threshold_rel": -10.0, "ratio": 1.6, "attack": 0.03, "release": 0.3, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.4, "attack": 0.04, "release": 0.4, "knee_db": 8},
        "tilt": {"low": (80.0, -1.0), "high": (5000.0, 4.0), "peaks": ((2800.0, 1.5, 0.8),)},
        "target_lufs": -16.0,
    }
    return s
