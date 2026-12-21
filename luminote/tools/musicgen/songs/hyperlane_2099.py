"""Hyperlane 2099 — EDM / electro, 150 BPM, F# minor.

Form (bars): intro 0-8 · verse 8-16 · build 16-20 · drop 20-36 · break 36-44 · build 44-48 ·
             drop 48-64 · outro 64-72
"""
from lumisynth import instruments as I
from lumisynth.score import Score, Section
from lumisynth.theory import Ev

from .common import (BAR, Prog, arp, auto_filter, bassline, chord_hits, eq_fx, four_floor, mel, pad, pattern_bars,
                     shift, snare_roll, stabs, width_fx)

META = {
    "id": "hyperlane-2099",
    "title": "Hyperlane 2099",
    "genre": "edm",
    "scene": "cyber-grid",
    "palette": {"primary": "#3CF2FF", "secondary": "#8B5CFF", "accent": "#B6FF3C"},
    "tags": ["edm", "electro", "supersaw", "150 bpm"],
    "description": "Electro de alta velocidade: supersaws com sidechain, arpejos de neon e dois drops "
                   "que atravessam uma rodovia de luz em 2099.",
    "preview_bar": 20,
    "charts": {"normal": 4, "hard": 6, "expert": 6, "master": 6},
}

HOOK = [
    "C#5 - - C#5 - - B4 - C#5 - - E5 - - F#5 -",
    "F#5 - - E5 - - D5 - C#5 - - D5 - - A4 -",
    "C#5 - - C#5 - - B4 - C#5 - - E5 - - A5 -",
    "G#5 - - F#5 - - E5 - B4 - - - . . . .",
]
HOOK_END = [
    "D5 - - D5 - - C#5 - D5 - - F#5 - - B5 -",
    "A5 - - F#5 - - E5 - D5 - - F#5 - - A5 -",
    "G#5 - - E5 - - B4 - E5 - - G#5 - - B5 -",
    "B5 - - - - - - - . . . . . . . .",
]
BREAK_MEL = [
    "C#5 - - - B4 - C#5 - E5 - - - F#5 - - -",
    "F#5 - - - E5 - D5 - C#5 - - - A4 - - -",
    "C#5 - - - B4 - C#5 - E5 - - - A5 - - -",
    "G#5 - - - - - - - - - - - - - - -",
]
DROP_CH = ["F#m", "D", "A", "E"] * 3 + ["Bm", "D", "E", "E"]


def hook16():
    out = []
    for r in range(3):
        for i, ln in enumerate(HOOK):
            out += mel(ln, r * 4 + i)
    for i, ln in enumerate(HOOK_END):
        out += mel(ln, 12 + i)
    return out


def compose() -> Score:
    s = Score(META["id"], META["title"], 150.0, offset_samples=14112, bars=72, tail_s=3.5, fade_s=3.0)
    s.sections = [
        Section("intro", "intro", 0, 8, 0.45), Section("verse", "verse", 8, 16, 0.55),
        Section("build", "build", 16, 20, 0.75), Section("drop", "drop", 20, 36, 1.0),
        Section("break", "break", 36, 44, 0.4), Section("build2", "build", 44, 48, 0.75),
        Section("drop2", "drop", 48, 64, 1.0), Section("outro", "outro", 64, 72, 0.5),
    ]
    P = Prog()
    P.add(0, ["F#m", "D", "A", "E"] * 2)
    P.add(8, ["Bm", "D", "F#m", "E"] * 2)
    P.add(16, ["Bm", "D", "E", "E"])
    P.add(20, DROP_CH)
    P.add(36, ["D", "E", "C#m", "F#m", "Bm", "D", "E", "E"])
    P.add(44, ["Bm", "D", "E", "E"])
    P.add(48, DROP_CH)
    P.add(64, ["F#m", "D", "A", "E"] * 2)
    s.meta["prog"] = P

    # drums
    kick = s.track("kick", I.Kick(f_start=230, f_end=56, pitch_tau=0.028, hold=0.03, decay=0.22, click=0.7,
                                  click_hz=4000, drive=2.3), role="kick", group="drums", level=-17.0,
                fx=[eq_fx(hp_hz=36.0, peaks=((55.0, -2.0, 1.0), (3500.0, 2.0, 1.0)))])
    kick.add(four_floor(4, 8, vel=0.9))
    kick.add(pattern_bars("X.......x.....x.", 8, 16, vel=0.75))
    kick.add(four_floor(16, 18))
    kick.add(pattern_bars("XxXxXxXxXxXxXxXx".replace("x", "."), 18, 19))
    kick.add(pattern_bars("X.x.X.x.X.x.....", 19, 20))
    kick.add(four_floor(20, 36))
    kick.add([Ev(36 * BAR, 1, 0, 1.0)])
    kick.add(four_floor(44, 47))
    kick.add(pattern_bars("X.x.X.x.X.x.....", 47, 48))
    kick.add(four_floor(48, 70))
    kick.add([Ev(70 * BAR, 1, 0, 1.0)])

    clap = s.track("clap", I.Clap(fc=1500), role="clap", group="drums", level=-22.0, sends={"rev": 0.2})
    clap.add(pattern_bars("........X.......", 8, 16))
    for b0, b1 in ((20, 36), (48, 70)):
        clap.add(pattern_bars("....X.......X...", b0, b1))
    snare = s.track("snare", I.Snare(tone_hz=(210, 360), noise_decay=0.12, snap=0.6), role="snare", group="drums",
                    level=-25.0, sends={"rev": 0.25})
    for b0, b1 in ((20, 36), (48, 64)):
        snare.add(pattern_bars("....X.......X...", b0, b1))
    for b in (27, 35, 55, 63):
        snare.add(pattern_bars("............xxXX", b, b + 1))
    roll = s.track("roll", I.Snare(tone_amt=0.4, noise_decay=0.08, length=0.25), role="fx", group="drums",
                   level=-25.0, sends={"rev": 0.25})
    roll.add(snare_roll(16, 4, 0.25, 1.0, stop_beats=0.5))
    roll.add(snare_roll(44, 4, 0.25, 1.0, stop_beats=0.5))
    hat = s.track("hat", I.Hat(decay=0.03, base=360), role="hat", group="drums", level=-27.0, pan=0.2)
    hat.add(pattern_bars("x.x.x.x.x.x.x.x.", 4, 8, vel=0.7))
    hat.add(pattern_bars("x.x.x.x.x.x.x.x.", 8, 16, vel=0.6))
    for b0, b1 in ((20, 36), (48, 70)):
        hat.add(pattern_bars("xgogxgogxgogxgog", b0, b1))
    ohat = s.track("ohat", I.Hat(open_decay=0.22, base=360), role="ohat", group="drums", level=-26.5, pan=-0.2)
    for b0, b1 in ((4, 8), (20, 36), (48, 70)):
        ohat.add(pattern_bars("..x...x...x...x.", b0, b1, open=True))
    ride = s.track("ride", I.Hat(base=540, open_decay=0.5, hp_hz=5000, bright=8000), role="perc", group="drums",
                   level=-31.0, pan=0.35)
    ride.add(pattern_bars("x.o.x.o.x.o.x.o.", 56, 64, open=True))
    crash = s.track("crash", I.Crash(decay=1.8), role="crash", group="drums", level=-28.0, sends={"rev": 0.15})
    crash.add([Ev(b * BAR, 4, 0, 1.0) for b in (8, 20, 28, 36, 48, 56, 64, 70)])
    rcrash = s.track("revcrash", I.Crash(reverse=True), role="fx", group="drums", level=-28.0)
    rcrash.add([Ev(b * BAR - 2, 2, 0, 0.9) for b in (8, 20, 48)])
    riser = s.track("riser", I.Riser(saw=0.35, saw_from=50, saw_to=86), role="fx", level=-25.0, sends={"rev": 0.3})
    riser.add([Ev(6 * BAR, 2 * BAR, 0, 0.7), Ev(16 * BAR, 4 * BAR - 0.5, 0, 1.0), Ev(44 * BAR, 4 * BAR - 0.5, 0, 1.0)])
    impact = s.track("impact", I.Impact(f0=100, decay=1.0), role="fx", level=-23.0, sends={"rev": 0.2})
    impact.add([Ev(b * BAR, 4, 0, 1.0) for b in (20, 36, 48)])
    sweep = s.track("sweep", I.Sweep(), role="fx", level=-29.0, sends={"rev": 0.3})
    sweep.add([Ev(36 * BAR, 2 * BAR, 0, 0.8)])

    # bass
    sub = s.track("sub", I.SubBass(harm=0.25), role="bass", level=-22.5, sidechain=0.85, sc_release=0.6, chart=False,
                fx=[eq_fx(hp_hz=36.0)])
    sub.add(bassline(P, 4, 16, "R - - - - - - - - - - - - - - -", low=30, gate=1.0, vel=0.55))
    sub.add(bassline(P, 16, 20, "R - R - R - R - R - R - R - R -", low=30))
    for b0, b1 in ((20, 36), (48, 64)):
        sub.add(bassline(P, b0, b1, "R - - - - - - - - - - - - - - -", low=30, gate=1.0))
    sub.add(bassline(P, 64, 70, "R - - - - - - - - - - - - - - -", low=30, gate=1.0))
    mid = s.track("midbass", I.ReeseBass(cutoff=900, drive=2.4), role="bass", level=-21.0, sidechain=0.5,
                  sc_release=0.4)
    mid.add(bassline(P, 4, 8, ". . R . . . R . . . R . . . R .", low=42))
    for b0, b1 in ((20, 36), (48, 64)):
        mid.add(bassline(P, b0, b1, ". . R . . R . R . . R . . R O .", low=42))
    mid.add(bassline(P, 64, 70, ". . R . . . R . . . R . . . R .", low=42))

    # harmony
    saws = s.track("saws", I.SuperSaw(detune=34, cutoff=6500, a=0.005, d=0.4, s=0.85, r=0.3), role="chord",
                   level=-21.0, sidechain=0.75, sc_release=0.55, sends={"hall": 0.12}, fx=[width_fx(1.3)])
    for b0, b1 in ((20, 36), (48, 64)):
        saws.add(stabs(P, b0, b1, "X-----x-----x---", center=66, n=4))
    for e in saws.events:
        e.p["notes"] = e.p["notes"]
    saws.events = [Ev(e.beat, e.dur, m, e.vel) for e in saws.events for m in e.p["notes"]]
    plucks = s.track("plucks", I.SynthPluck(cutoff=600, env_amt=4000, decay=0.18, detune=12), role="chord",
                     level=-25.0, sidechain=0.4, sends={"dly": 0.15, "rev": 0.15})
    plucks.add(chord_hits(P, 8, 16, "..x...x...x..x.x", center=64))
    plucks.add(chord_hits(P, 16, 20, "x.x.x.x.x.x.x.x.", center=64))
    padt = s.track("pad", I.WarmPad(cutoff=1500, a=0.8), role="pad", level=-28.5, sidechain=0.5,
                   sends={"hall": 0.3}, fx=[width_fx(1.3)])
    padt.add(pad(P, 0, 20, center=60))
    padt.add(pad(P, 36, 48, center=62, vel=0.85))
    padt.add(pad(P, 64, 72, center=60))
    piano = s.track("piano", I.EPiano(decay=1.8, index=2.4, tremolo=0.1), role="chord", level=-24.0,
                    sends={"hall": 0.3, "rev": 0.1})
    piano.add(chord_hits(P, 36, 44, "x-----x---x-----", center=62, spread=0.015))

    arpt = s.track("arp", I.SynthPluck(cutoff=900, env_amt=5500, decay=0.12, wave="square", pw=0.3), role="arp",
                   level=-26.0, sidechain=0.35, sends={"dly": 0.2},
                   fx=[auto_filter([(0, 400), (8 * BAR, 6000), (16 * BAR, 3000), (20 * BAR, 9000), (64 * BAR, 9000),
                                    (72 * BAR, 500)], q=0.9), width_fx(1.2)])
    arpt.add(arp(P, 0, 20, center=69, order=(0, 1, 2, 3, 4, 2, 3, 1)))
    arpt.add(arp(P, 20, 36, center=74, order=(0, 2, 1, 3, 2, 4, 3, 5)))
    arpt.add(arp(P, 44, 72, center=74, order=(0, 2, 1, 3, 2, 4, 3, 5)))
    for e in arpt.events:
        e.p["pan"] = 0.3 if int(round(e.beat * 4)) % 2 else -0.3

    # melody
    lead = s.track("lead", I.SuperSaw(voices=5, detune=22, cutoff=5200, env_amt=3000, env_decay=0.15, a=0.003, d=0.2,
                                      s=0.8, r=0.12, center_mix=0.45), role="lead", level=-19.0, sidechain=0.15,
                   sends={"rev": 0.15, "dly": 0.15})
    lead2 = s.track("lead_sq", I.Lead(cutoff=3000, env_amt=4000, square_amt=0.8, detune=6, vib_cents=8), role="lead",
                    level=-23.0, sends={"rev": 0.1}, chart=False)
    h = hook16()
    for t in (lead, lead2):
        t.add(shift(h, 20 * BAR))
        t.add(shift(h, 48 * BAR))
    lead.add([Ev(e.beat + 56 * BAR, e.dur, e.pitch + 12, e.vel * 0.8, dict(e.p)) for e in h if e.beat < 8 * BAR])
    verse = s.track("vpluck", I.Pluck(decay=0.995, bright=0.6), role="lead", level=-23.0,
                    sends={"dly": 0.25, "rev": 0.2})
    for i, ln in enumerate(HOOK):
        verse.add(mel(ln, 8 + i, tr=-12))
        verse.add(mel(ln if i < 3 else HOOK_END[2], 12 + i, tr=-12))
    bell = s.track("bell", I.Bell(ratio=2.0, index=2.0, decay=1.2), role="bell", level=-23.0,
                   sends={"hall": 0.35, "dly": 0.2})
    for r in range(2):
        for i, ln in enumerate(BREAK_MEL):
            bell.add(mel(ln, 36 + r * 4 + i, vel=0.8))

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.4, "lp_hz": 5000.0, "to": {"rev": 0.2}, "level": -30.0},
        "rev": {"type": "reverb", "rt60": 1.5, "predelay": 0.015, "damp": 0.45, "level": -28.0, "seed": 21},
        "hall": {"type": "reverb", "rt60": 3.8, "predelay": 0.03, "damp": 0.55, "level": -29.0, "seed": 22},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.5, "attack": 0.006, "release": 0.1, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 2.0, "attack": 0.015, "release": 0.18, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.7, "attack": 0.025, "release": 0.2, "knee_db": 8},
        "tilt": {"low": (70.0, -2.5), "high": (7000.0, 2.5), "peaks": ((3000.0, 1.0, 0.8),)},
    }
    return s
