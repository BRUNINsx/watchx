"""Yozakura Signal (夜桜シグナル) — J-pop / future funk, 128 BPM, F major -> G major.

Form (bars):  intro 0-4 · verse 4-12 · pre 12-20 · chorus 20-28 · post (chop) 28-36 ·
              break 36-40 · build 40-44 · chorus 44-52 · chorus (+2, G major) 52-60 · outro 60-64
"""
from lumisynth import instruments as I
from lumisynth.score import Score, Section
from lumisynth.theory import Ev, voicing

from .common import (BAR, Prog, arp, auto_filter, auto_gain, bassline, chord_hits, chorus_fx, eq_fx, four_floor, mel, pad,
                     pattern_bars, shift, snare_roll, stabs, transpose, width_fx)

META = {
    "id": "yozakura-signal",
    "title": "Yozakura Signal",
    "titleAlt": "夜桜シグナル",
    "genre": "jpop",
    "scene": "neon-city",
    "palette": {"primary": "#FF4FA3", "secondary": "#3CF2FF", "accent": "#FFC46B"},
    "tags": ["future funk", "j-pop", "city pop", "128 bpm"],
    "description": "Future funk com alma de J-pop: baixo funky, acordes picotados e um refrão luminoso "
                   "que sobe de tom no final. Uma noite de cerejeiras sob o neon.",
    "preview_bar": 44,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 4},
}

CH = ["Bbmaj7", "C7", "Am7", "Dm7", "Gm7", "C7", "Fmaj7", "A7"]

CH_MEL = [
    "A4 - - C5 - - D5 - F5 - - - E5 - D5 -",
    "C5 - - - - - - - . . A4 - C5 - D5 -",
    "E5 - - D5 - - C5 - E5 - - - D5 - C5 -",
    "A4 - - - - - - - . . . . F4 - A4 -",
    "Bb4 - - D5 - - F5 - G5 - - - F5 - D5 -",
    "E5 - - - - - D5 - C5 - - - Bb4 - C5 -",
    "A4 - - - - - - - - - - - . . C5 -",
    "C#5 - - - E5 - - - G5 - - - E5 - C#5 -",
]
PIVOT_MEL = "A4 - - - C5 - - - F#5 - - - D5 - - -"

VERSE_MEL = [
    ". C5 A4 C5 . E5 D5 C5",
    "D5 - . E5 C#5 - A4 -",
    "D5 . F5 E5 D5 - C5 -",
    "Bb4 - . C5 Eb5 - D5 C5",
    "D5 - - - . D5 F5 A5",
    "G5 - E5 - . C5 D5 E5",
    "E5 - C5 A4 . F#5 E5 D5",
    "D5 - Bb4 - C5 - - -",
]

PRE_MEL = [
    "D5 - - C5 D5 - F5 -",
    "E5 - - - . C5 D5 E5",
    "C5 - - - . A4 C5 E5",
    "D5 - - - - - A4 C5",
    "D5 - - C5 D5 - F5 -",
    "G5 - - - . E5 F5 G5",
    "Ab5 - - - F5 - - -",
    "F5 - - - E5 - - -",
]

BREAK_MEL = [
    "Bb4 - - - D5 - A5 -",
    "G5 - - - E5 - C5 -",
    "D5 - - - F5 - A5 -",
    "G5 - - - - - - -",
]

OUTRO_MEL = [
    "B4 - - D5 - - E5 - G5 - - - F#5 - E5 -",
    "D5 - - - - - - - . . B4 - D5 - E5 -",
    "D5 - - - - - - - - - - - - - - -",
]


def chop_riff(prog, bar0, bar1, center=74):
    """Post-chorus vocal-chop riff: a 1-bar syncopated figure on chord tones."""
    figure = [(0, 3, 2, "a"), (3, 2, 2, "o"), (6, 3, 1, "a"), (8, 1, 2, "e"), (11, 2, 2, "a"), (14, 3, 2, "o")]
    out = []
    for bar in range(bar0, bar1):
        for st, idx, ln, vw in figure:
            b = bar * BAR + st * 0.25
            v = voicing(prog.at(b), center, n=4)
            out.append(Ev(b, ln * 0.25, float(v[idx % len(v)]), 0.9 if st in (0, 8) else 0.78, {"vowel": vw}))
    return out


def compose() -> Score:
    s = Score(META["id"], META["title"], 128.0, offset_samples=22050, bars=64, tail_s=3.5, fade_s=3.0)
    s.sections = [
        Section("intro", "intro", 0, 4, 0.35),
        Section("verse", "verse", 4, 12, 0.5),
        Section("pre", "pre", 12, 20, 0.65),
        Section("chorus", "chorus", 20, 28, 0.9),
        Section("post", "post", 28, 36, 0.8),
        Section("break", "break", 36, 40, 0.35),
        Section("build", "build", 40, 44, 0.7),
        Section("chorus2", "chorus", 44, 52, 0.95),
        Section("chorus3", "chorus", 52, 60, 1.0),
        Section("outro", "outro", 60, 64, 0.4),
    ]
    P = Prog()
    P.add(0, ["Bbmaj7", "C7", "Am7", "Dm7"])
    P.add(4, ["Fmaj7", "Em7 A7", "Dm7", "Cm7 F7", "Bbmaj7", "C/Bb", "Am7 D7", "Gm7 C7"])
    P.add(12, ["Bbmaj7", "C7", "Am7", "Dm7", "Bbmaj7", "C7", "Dbmaj7", "C7sus4 C7"])
    P.add(20, CH)
    P.add(28, ["Bbmaj7", "C7", "Am7", "Dm7", "Gm7", "C7", "Fmaj7", "A7"])
    P.add(36, ["Gm9", "Am7", "Bbmaj7", "C7sus4"])
    P.add(40, ["Bbmaj7", "C7", "Dbmaj7", "C7"])
    P.add(44, CH[:-1] + ["Am7 D7"])
    P.add(52, CH, tr=2)
    P.add(60, ["Cmaj7", "D7", "Gmaj7", "Gmaj7"])
    s.meta["prog"] = P

    # ---------------- drums ----------------
    kick = s.track("kick", I.Kick(f_start=180, f_end=60, decay=0.15, click=0.65, click_hz=4200, drive=1.8), role="kick",
                   group="drums", level=-17.5, fx=[eq_fx(hp_hz=34.0, peaks=((62.0, -1.5, 1.0),))])
    kick.add(four_floor(2, 4))
    kick.add(pattern_bars("X.......x.x.....", 4, 11, vel=0.8))
    kick.add(pattern_bars("X.......x.x.x.x.", 11, 12, vel=0.8))
    kick.add(four_floor(12, 19))
    kick.add(pattern_bars("X...x...x.......", 19, 20))
    kick.add(four_floor(20, 36))
    kick.add([Ev(36 * BAR, 1, 0, 0.9)])
    kick.add(pattern_bars("X.......x.......", 40, 42))
    kick.add(four_floor(42, 44, skip_last_beat=True))
    kick.add(four_floor(44, 62))
    kick.add([Ev(62 * BAR, 1, 0, 1.0)])

    clap = s.track("clap", I.Clap(), role="clap", group="drums", level=-23.0, sends={"rev": 0.25})
    clap.add(pattern_bars("....x.......x...", 3, 4))
    clap.add(pattern_bars("....o.......o...", 4, 12, vel=0.7))
    for b0, b1 in ((12, 19), (20, 36), (44, 62)):
        clap.add(pattern_bars("....x.......x...", b0, b1))
    snare = s.track("snare", I.Snare(tone_hz=(200, 340), noise_decay=0.13), role="snare", group="drums",
                    level=-27.0, sends={"rev": 0.2})
    for b0, b1 in ((20, 36), (44, 62)):
        snare.add(pattern_bars("....x.......x...", b0, b1))
    roll = s.track("roll", I.Snare(tone_amt=0.4, noise_decay=0.08, length=0.25), role="fx", group="drums",
                   level=-27.0, sends={"rev": 0.2})
    roll.add(snare_roll(18, 2, stop_beats=1.0))
    roll.add(snare_roll(40, 4, 0.25, 1.0, stop_beats=1.0))

    hat = s.track("hat", I.Hat(decay=0.035), role="hat", group="drums", level=-28.0, pan=0.15)
    hat.add(pattern_bars("o.x.o.x.o.x.o.x.", 0, 2, vel=0.6))
    hat.add(pattern_bars("ogxgogxgogxgogxg", 2, 4))
    hat.add(pattern_bars("o.x.o.x.o.x.o.x.", 4, 12, vel=0.6))
    hat.add(pattern_bars("ogxgogxgogxgogxg", 12, 19))
    hat.add(pattern_bars("ogxgogxgogxgogxg", 20, 36))
    hat.add(pattern_bars("x.x.x.x.x.x.x.x.", 36, 40, vel=0.5))
    hat.add(pattern_bars("ogxgogxgogxgogxg", 42, 62))
    ohat = s.track("ohat", I.Hat(open_decay=0.28), role="ohat", group="drums", level=-27.5, pan=-0.15)
    for b0, b1 in ((12, 19), (20, 36), (44, 60)):
        ohat.add(pattern_bars("..x...x...x...x.", b0, b1, open=True))
    shaker = s.track("shaker", I.Shaker(), role="perc", group="drums", level=-32.0, pan=0.3)
    shaker.add(pattern_bars("xgogxgogxgogxgog", 36, 40))

    crash = s.track("crash", I.Crash(), role="crash", group="drums", level=-29.0, sends={"rev": 0.15})
    crash.add([Ev(b * BAR, 4, 0, 0.9) for b in (4, 12, 20, 28, 44, 52, 62)])
    rcrash = s.track("revcrash", I.Crash(reverse=True), role="fx", group="drums", level=-30.0)
    rcrash.add([Ev(b * BAR - 2, 2, 0, 0.8) for b in (20, 44, 52)] + [Ev(4 * BAR - 2, 2, 0, 0.6)])

    riser = s.track("riser", I.Riser(saw=0.25), role="fx", level=-27.0, sends={"rev": 0.3})
    riser.add([Ev(2 * BAR, 2 * BAR, 0, 0.8), Ev(18 * BAR, 2 * BAR - 1, 0, 0.9), Ev(40 * BAR, 4 * BAR - 1, 0, 1.0)])
    impact = s.track("impact", I.Impact(), role="fx", level=-25.0, sends={"rev": 0.2})
    impact.add([Ev(b * BAR, 4, 0, 1.0) for b in (20, 44, 52)])

    # ---------------- bass ----------------
    bass = s.track("bass", I.FunkBass(cutoff=360, env_amt=2600, slap=0.55, sub=0.22), role="bass", level=-20.0,
                   sidechain=0.3, sc_release=0.35,
                   fx=[eq_fx(hp_hz=45.0, low=(90.0, -2.0), peaks=((800.0, 2.0, 1.0),)),
                       auto_gain([(0, 1.0), (4 * BAR - 0.01, 1.0), (4 * BAR, 0.6), (12 * BAR - 0.01, 0.6), (12 * BAR, 0.85),
                                  (20 * BAR - 0.01, 0.85), (20 * BAR, 1.0)])])
    bass.add(bassline(P, 2, 4, "R - - . . . O . R - . . . . 5 ."))
    bass.add(bassline(P, 4, 12, "R - . g . R O . . R . g 5 . O .", vel=0.75))
    bass.add(bassline(P, 12, 18, "R . O . R . O . R . O . R . O ."))
    bass.add(bassline(P, 18, 19, "R . R . R . R . R R R R R R R R"))
    bass.add(bassline(P, 19, 20, "R - - - R - - - R - - - . . . ."))
    for b0, b1 in ((20, 28), (44, 60)):
        bass.add(bassline(P, b0, b1, "R - . R . . O! . R - . R . 5 O! ."))
    bass.add(bassline(P, 28, 36, "R - . R . . O! . . R . R 5 . O! ."))
    bass.add(bassline(P, 36, 40, "R - - - - - - - - - - - - - . ."))
    bass.add(bassline(P, 40, 42, "R . . . R . . . R . . . R . . ."))
    bass.add(bassline(P, 42, 44, "R . R . R . R . R . R . . . . ."))
    bass.add(bassline(P, 60, 62, "R - . R . . O! . R - . R . 5 O! ."))
    bass.add(bassline(P, 62, 63, "R - - - - - - - - - - - - - - ."))

    # ---------------- harmony ----------------
    chops = s.track("chops", I.ChordStab(cutoff=2200, env_amt=3200, epiano=0.45), role="chord", level=-23.0,
                    sidechain=0.45, sends={"rev": 0.12, "dly": 0.06},
                    fx=[auto_filter([(0, 450), (3.5 * BAR, 5500), (4 * BAR, 20000), (40 * BAR, 700), (44 * BAR, 20000),
                                     (60 * BAR, 20000), (63 * BAR, 900)], q=0.9)])
    chops.add(stabs(P, 0, 4, "x..x..x...x.x...", center=67))
    chops.add(stabs(P, 12, 18, "..x...x...x...x.", center=67))
    chops.add(stabs(P, 18, 20, "x.x.x.x.x.x.x.x.", center=67))
    for b0, b1 in ((20, 28), (44, 60)):
        chops.add(stabs(P, b0, b1, "x..x..x...x.x...", center=67))
    chops.add(stabs(P, 28, 36, "x.x..x.x..x.x.x.", center=67))
    chops.add(stabs(P, 40, 44, "x.x.x.x.x.x.x.x.", center=67))
    chops.add(stabs(P, 60, 62, "x..x..x...x.x...", center=69))
    chops.add([Ev(62 * BAR, 4, 0, 0.9, {"notes": voicing(P.at(62 * BAR), 69, n=4), "gate": 1.0})])

    epiano = s.track("epiano", I.EPiano(), role="chord", level=-24.0, sidechain=0.2, sends={"rev": 0.25},
                     fx=[chorus_fx(0.6, 2.0, 9.0, 0.35)])
    epiano.add(chord_hits(P, 4, 12, "x---..x--.x-....", center=62))
    epiano.add(chord_hits(P, 36, 40, "x-------....x---", center=64, spread=0.02))

    padt = s.track("pad", I.WarmPad(cutoff=1600), role="pad", level=-29.0, sidechain=0.55,
                   sends={"hall": 0.25}, fx=[width_fx(1.3), eq_fx(hp_hz=160.0)])
    padt.add(pad(P, 4, 36, center=60))
    padt.add(pad(P, 36, 40, center=62, vel=0.85))
    padt.add(pad(P, 40, 63, center=60))

    lift = s.track("lift", I.SuperSaw(detune=32, cutoff=6500, a=0.02, d=0.5, s=0.85, r=0.45, hp_hz=300), role="pad", level=-24.0,
                   sidechain=0.6, sc_release=0.5, sends={"hall": 0.12}, chart=False)
    lift.add(pad(P, 20, 28, center=72, n=3))
    lift.add(pad(P, 44, 60, center=72, n=3))
    lift.add(pad(P, 60, 62, center=74, n=3))

    # ---------------- melody ----------------
    vlead = s.track("vlead", I.Lead(cutoff=1700, env_amt=1800, square_amt=0.9, detune=5, vib_cents=10, glide_s=0.05),
                    role="lead", level=-22.5, sends={"rev": 0.2, "dly": 0.12})
    for i, ln in enumerate(VERSE_MEL):
        vlead.add(mel(ln, 4 + i, step=0.5))
    for i, ln in enumerate(PRE_MEL):
        vlead.add(mel(ln, 12 + i, step=0.5))

    lead = s.track("lead", I.Lead(cutoff=2600, env_amt=4200, square_amt=0.55, detune=9, vib_cents=14, octave_amt=0.12),
                   role="lead", level=-19.0, sends={"rev": 0.18, "dly": 0.16}, fx=[chorus_fx(0.8, 1.5, 7.0, 0.25)])
    hook = []
    for i, ln in enumerate(CH_MEL):
        hook += mel(ln, i)
    hook_pivot = [e for e in hook if e.beat < 7 * BAR] + mel(PIVOT_MEL, 7)
    lead.add(shift(hook, 20 * BAR))
    lead.add(shift(hook_pivot, 44 * BAR))
    lead.add(shift(transpose(hook, 2), 52 * BAR))
    for i, ln in enumerate(OUTRO_MEL):
        lead.add(mel(ln, 60 + i, vel=0.75))

    bell = s.track("bell", I.Bell(ratio=2.0, index=2.2, decay=0.9), role="bell", level=-27.0,
                   sends={"rev": 0.3, "dly": 0.2})
    bell.add([Ev(e.beat + 44 * BAR, e.dur, e.pitch + 12, e.vel * 0.9, {}) for e in hook_pivot])
    bell.add([Ev(e.beat + 52 * BAR, e.dur, e.pitch + 14, e.vel * 0.9, {}) for e in hook])
    for i, ln in enumerate(BREAK_MEL):
        bell.add(mel(ln, 36 + i, step=0.5, vel=0.8))
    # intro teaser: first hook bar, filtered by the chop sweep feel
    bell.add(mel(CH_MEL[0], 2, vel=0.6) + mel(CH_MEL[1], 3, vel=0.6))

    vox = s.track("vox", I.VoxChop(), role="lead", level=-22.0, sidechain=0.2, sends={"rev": 0.25, "dly": 0.2},
                  fx=[eq_fx(peaks=((3000, 2.0, 1.0),))])
    vox.add(chop_riff(P, 28, 36))

    sparkle = s.track("sparkle", I.Bell(ratio=3.5, index=1.6, decay=0.35, idx_decay=0.1), role="arp", level=-29.0,
                      sidechain=0.25, sends={"dly": 0.3, "rev": 0.15}, fx=[width_fx(1.4)])
    sparkle.add(arp(P, 28, 36, center=84, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.7))
    sparkle.add(arp(P, 52, 60, center=86, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.7))
    for e in sparkle.events:
        e.p["pan"] = 0.35 if int(round(e.beat * 4)) % 2 else -0.35

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.38, "lp_hz": 4500.0, "to": {"rev": 0.25}, "level": -31.0},
        "rev": {"type": "reverb", "rt60": 1.7, "predelay": 0.02, "damp": 0.5, "level": -28.0, "seed": 11},
        "hall": {"type": "reverb", "rt60": 3.4, "predelay": 0.035, "damp": 0.6, "level": -31.0, "seed": 12},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.2, "attack": 0.008, "release": 0.12, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 1.8, "attack": 0.02, "release": 0.2, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.6, "attack": 0.03, "release": 0.25, "knee_db": 8},
        "tilt": {"low": (70.0, -2.0), "high": (7000.0, 2.5), "peaks": ((3200.0, 1.0, 0.8),)},
    }
    return s
