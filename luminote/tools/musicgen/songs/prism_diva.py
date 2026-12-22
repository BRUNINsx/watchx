"""Prism Diva (プリズムディーヴァ) — Vocaloid-style electro-pop, 150 BPM, E major.

A wordless "virtual singer" (formant synth, no words) carries the melody.
Form (bars): intro 0-4 · verse 4-12 · pre 12-16 · chorus 16-24 · post (chop hook) 24-28 · verse 2 28-36 ·
             pre 36-40 · chorus 40-48 · bridge (half-time) 48-56 · build (rapid syllables) 56-60 ·
             last chorus 60-68 · post 68-72 · outro 72-76
"""
from lumisynth import instruments as I
from lumisynth import instruments_ext as X
from lumisynth.score import Score, Section
from lumisynth.theory import Ev, voicing

from .common import (BAR, Prog, arp, auto_filter, bassline, chord_hits, chorus_fx, eq_fx, four_floor, pad,
                     pattern_bars, shift, snare_roll, stabs, width_fx)
from .wave3 import harmonize, lines, roots, syllables

META = {
    "id": "prism-diva",
    "title": "Prism Diva",
    "titleAlt": "プリズムディーヴァ",
    "genre": "vocaloid",
    "scene": "aegean-coast",
    "palette": {"primary": "#3CE0FF", "secondary": "#FF7AD9", "accent": "#FFF36B"},
    "tags": ["vocaloid style", "electro-pop", "cantora virtual", "150 bpm"],
    "description": "Electro-pop no estilo Vocaloid: uma cantora virtual sem palavras, sílabas rapidíssimas, "
                   "vocal chops e um refrão brilhante sobre o mar Egeu ao entardecer.",
    "preview_bar": 16,
    "ogg_q": 4.0,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 4, "master": 6},
}

VERSE = [
    ". . B4 B4 B4 - G#4 B4 . . B4 C#5 B4 - G#4 E4",
    "F#4 - - - . . F#4 G#4 A4 - G#4 - F#4 - D#4 -",
    ". . C#5 C#5 C#5 - B4 C#5 . . E5 D#5 C#5 - B4 G#4",
    "B4 - - - . . . . G#4 - A4 - B4 - D#5 -",
    "E5 - . E5 . C#5 . E5 F#5 - E5 - C#5 - B4 -",
    "B4 - . B4 . G#4 . B4 C#5 - B4 - G#4 - E4 -",
    "A4 - - A4 G#4 - F#4 - A4 - - C#5 B4 - A4 -",
    "G#4 - - - F#4 - - - D#4 - - - . . . .",
]
PRE = [
    "C#5 - - C#5 B4 - C#5 - E5 - - E5 D#5 - E5 -",
    "F#5 - - F#5 E5 - F#5 - G#5 - - - F#5 - D#5 -",
    "B4 - - B4 C#5 - D#5 - E5 - - - G#5 - - -",
    "F#5 - - - E5 - - - D#5 - - - F#5 - B5 -",
]
CHORUS = [
    "B5 - - - G#5 - E5 - C#6 - - B5 - - G#5 -",
    "A5 - - G#5 - - F#5 - D#5 - E5 - F#5 - - -",
    "G#5 - - - E5 - D#5 - B4 - D#5 - E5 - F#5 -",
    "G#5 - - - - - - - . . C#5 D#5 E5 - G#5 -",
    "A5 - - - G#5 - F#5 - E5 - F#5 - A5 - - -",
    "B5 - - - A5 - G#5 - F#5 - G#5 - B5 - - -",
    "C#6 - - - B5 - A5 - G#5 - - - E5 - F#5 -",
    "F#5 - - - - - - - D#5 - E5 - F#5 - G#5 -",
]
HOOK = [
    "G#5 - E5 G#5 - E5 B5 - G#5 - E5 - C#6 - B5 -",
    "A5 - E5 A5 - E5 C#6 - A5 - E5 - B5 - A5 -",
    "G#5 - E5 G#5 - E5 B5 - G#5 - B5 - E6 - D#6 -",
    "D#6 - - - B5 - - - F#5 - - - D#5 - - -",
]
BRIDGE = [
    "C#5 - - - - - B4 C#5", "E5 - - - - - . .", "A5 - - - G#5 - F#5 -", "G#5 - - - - - - -",
    "C#6 - - - B5 - A5 -", "B5 - - - A5 - G#5 -", "G#5 - - - - - E5 F#5", "F#5 - - - - - - -",
]
BUILD = [
    "E5 E5 E5 E5 E5 E5 C#5 E5 F#5 F#5 F#5 F#5 E5 E5 C#5 B4",
    "D#5 D#5 D#5 D#5 F#5 F#5 F#5 F#5 B5 B5 B5 B5 A5 A5 G#5 F#5",
    "G#5 G#5 G#5 G#5 G#5 G#5 E5 G#5 C#6 C#6 C#6 C#6 B5 B5 G#5 E5",
    "F#5 - - - - - - - - - - - . . . .",
]
OUTRO = ["E5 - - - - - - - G#5 - - - B5 - - -", "E6 - - - - - - - - - - - - - - -"]

SYL_VERSE = "ra i ku na e ri a su to ki o na ha ru i ne ka sa ri ru e no a ki"
SYL_CHORUS = "a ri a ka na e ru ri o i ta su ha ne ku a ra i e o"
SYL_BRIDGE = "a o i e u a o e"
SYL_BUILD = "ta ta ka ta ri ra ri ra na ni nu ne ta ka ta ka"

VERSE_CH = ["E", "B/D#", "C#m", "G#m", "A", "E/G#", "F#m", "B"]
CHORUS_CH = ["A", "B", "G#m", "C#m", "F#m7", "G#m7", "A", "B"]
POST_CH = ["C#m", "A", "E", "B"]


def chop_riff(prog, bar0, bar1, center=76):
    fig = [(0, 2, 2, "a"), (3, 1, 2, "i"), (6, 2, 1, "o"), (8, 0, 2, "a"), (10, 1, 1, "e"), (12, 2, 2, "a"),
           (14, 3, 2, "i")]
    out = []
    for bar in range(bar0, bar1):
        for st, idx, ln, vw in fig:
            b = bar * BAR + st * 0.25
            v = voicing(prog.at(b), center, n=4)
            out.append(Ev(b, ln * 0.25, float(v[idx % len(v)]), 0.9 if st in (0, 8) else 0.75, {"vowel": vw}))
    return out


def compose() -> Score:
    s = Score(META["id"], META["title"], 150.0, offset_samples=13230, bars=76, tail_s=3.0, fade_s=2.5)
    s.sections = [
        Section("intro", "intro", 0, 4, 0.5), Section("verse", "verse", 4, 12, 0.6),
        Section("pre", "pre", 12, 16, 0.72), Section("chorus", "chorus", 16, 24, 0.95),
        Section("post", "post", 24, 28, 0.85), Section("verse2", "verse", 28, 36, 0.62),
        Section("pre2", "pre", 36, 40, 0.72), Section("chorus2", "chorus", 40, 48, 0.95),
        Section("bridge", "break", 48, 56, 0.5), Section("build", "build", 56, 60, 0.82),
        Section("chorus3", "chorus", 60, 68, 1.0), Section("post2", "post", 68, 72, 0.9),
        Section("outro", "outro", 72, 76, 0.45),
    ]
    P = Prog()
    P.add(0, ["A", "B", "G#m", "C#m"])
    P.add(4, VERSE_CH)
    P.add(12, ["A", "B", "G#m C#m", "F#m7 B"])
    P.add(16, CHORUS_CH)
    P.add(24, POST_CH)
    P.add(28, VERSE_CH)
    P.add(36, ["A", "B", "G#m C#m", "F#m7 B"])
    P.add(40, CHORUS_CH)
    P.add(48, ["A", "E/G#", "F#m", "E", "A", "B", "C#m", "B"])
    P.add(56, ["A", "B", "C#m", "Bsus4 B"])
    P.add(60, CHORUS_CH)
    P.add(68, POST_CH)
    P.add(72, ["A", "B", "E", "E"])
    s.meta["prog"] = P

    # ---------------- drums ----------------
    kick = s.track("kick", I.Kick(f_start=200, f_end=54, decay=0.18, click=0.7, click_hz=4000, drive=2.0), role="kick",
                   group="drums", level=-17.0, fx=[eq_fx(hp_hz=35.0, peaks=((58.0, -1.0, 1.0),))])
    kick.add(four_floor(2, 4))
    kick.add(pattern_bars("X.......X.x.....", 4, 12, vel=0.85))
    kick.add(four_floor(12, 15))
    kick.add(pattern_bars("X...X...X.X.X.X.", 15, 16))
    kick.add(four_floor(16, 28))
    kick.add(pattern_bars("X.......X.x.....", 28, 36, vel=0.85))
    kick.add(four_floor(36, 39))
    kick.add(pattern_bars("X...X...X.X.X.X.", 39, 40))
    kick.add(four_floor(40, 48))
    kick.add(pattern_bars("X.........X.....", 48, 56, vel=0.8))
    kick.add(four_floor(56, 59))
    kick.add(pattern_bars("X.X.X.X.XXXX....", 59, 60))
    kick.add(four_floor(60, 72))
    kick.add([Ev(72 * BAR, 1, 0, 0.9)])

    clap = s.track("clap", I.Clap(fc=1400), role="clap", group="drums", level=-21.5, sends={"rev": 0.22})
    for b0, b1 in ((4, 15), (16, 28), (28, 39), (40, 48), (60, 72)):
        clap.add(pattern_bars("....X.......X...", b0, b1))
    clap.add(pattern_bars("........X.......", 48, 56))
    snare = s.track("snare", I.Snare(tone_hz=(210, 350), noise_decay=0.12), role="snare", group="drums",
                    level=-25.0, sends={"rev": 0.2})
    for b0, b1 in ((16, 28), (40, 48), (60, 72)):
        snare.add(pattern_bars("....X.......X...", b0, b1))
    roll = s.track("roll", I.Snare(tone_amt=0.4, noise_decay=0.07, length=0.22), role="fx", group="drums",
                   level=-25.0, sends={"rev": 0.2})
    roll.add(snare_roll(14, 2, 0.3, 0.9, stop_beats=0.5))
    roll.add(snare_roll(38, 2, 0.3, 0.9, stop_beats=0.5))
    hat = s.track("hat", I.Hat(decay=0.03, base=350), role="hat", group="drums", level=-28.0, pan=0.2)
    hat.add(pattern_bars("x.x.x.x.x.x.x.x.", 0, 4, vel=0.6))
    hat.add(pattern_bars("xgxgxgxgxgxgxgxg", 4, 12, vel=0.75))
    hat.add(pattern_bars("xgogxgogxgogxgog", 12, 48))
    hat.add(pattern_bars("x...x...x...x...", 48, 56, vel=0.5))
    hat.add(pattern_bars("xgogxgogxgogxgog", 56, 72))
    ohat = s.track("ohat", I.Hat(open_decay=0.2, base=350), role="ohat", group="drums", level=-27.5, pan=-0.2)
    for b0, b1 in ((16, 28), (40, 48), (60, 72)):
        ohat.add(pattern_bars("..x...x...x...x.", b0, b1, open=True))
    crash = s.track("crash", I.Crash(), role="crash", group="drums", level=-28.0, sends={"rev": 0.15})
    crash.add([Ev(b * BAR, 4, 0, 1.0) for b in (4, 16, 24, 28, 40, 48, 60, 68, 72)])
    rcrash = s.track("revcrash", I.Crash(reverse=True), role="fx", group="drums", level=-29.0)
    rcrash.add([Ev(b * BAR - 2, 2, 0, 0.85) for b in (16, 40, 60)])
    riser = s.track("riser", I.Riser(saw=0.25), role="fx", level=-27.0, sends={"rev": 0.3})
    riser.add([Ev(56 * BAR, 4 * BAR - 0.5, 0, 1.0), Ev(14 * BAR, 2 * BAR - 0.5, 0, 0.8), Ev(38 * BAR, 2 * BAR - 0.5, 0, 0.8)])
    impact = s.track("impact", I.Impact(), role="fx", level=-25.0, sends={"rev": 0.2})
    impact.add([Ev(b * BAR, 4, 0, 1.0) for b in (16, 40, 60)])

    # ---------------- bass ----------------
    bass = s.track("bass", I.SynthPluck(cutoff=300, env_amt=1800, decay=0.15, q=1.2, detune=8), role="bass",
                   level=-20.5, sidechain=0.45, sc_release=0.4, fx=[eq_fx(hp_hz=45.0)])
    bass.add(bassline(P, 4, 12, "R . . R . . R . . R . . R . R .", low=40, vel=0.75))
    for b0, b1 in ((12, 28), (36, 48), (56, 72)):
        bass.add(bassline(P, b0, b1, ". . O . . . O . . . O . . . O .", low=40))
    bass.add(bassline(P, 28, 36, "R . . R . . R . . R . . R . R .", low=40, vel=0.75))
    sub = s.track("sub", I.SubBass(harm=0.2), role="bass", level=-23.0, sidechain=0.8, sc_release=0.5, chart=False,
                  fx=[eq_fx(hp_hz=32.0)])
    for b0, b1 in ((4, 48), (56, 72)):
        sub.add(roots(P, b0, b1, low=28))
    sub.add(roots(P, 48, 56, low=28, vel=0.6))

    # ---------------- harmony ----------------
    saws = s.track("saws", I.SuperSaw(detune=30, cutoff=6000, a=0.005, d=0.35, s=0.8, r=0.25), role="chord",
                   level=-22.5, sidechain=0.7, sc_release=0.5, sends={"hall": 0.12}, fx=[width_fx(1.3)])
    for b0, b1 in ((16, 24), (40, 48), (60, 68)):
        saws.add(chord_hits(P, b0, b1, "X-----x-----x---", center=66))
    stab = s.track("stabs", I.ChordStab(cutoff=2000, env_amt=3500, epiano=0.3), role="chord", level=-24.0,
                   sidechain=0.4, sends={"dly": 0.1, "rev": 0.1})
    for b0, b1 in ((4, 16), (28, 40)):
        stab.add(stabs(P, b0, b1, "..x...x...x..x.x", center=67))
    for b0, b1 in ((24, 28), (68, 72)):
        stab.add(stabs(P, b0, b1, "x..x..x...x.x...", center=67))
    padt = s.track("pad", I.WarmPad(cutoff=1700), role="pad", level=-29.0, sidechain=0.5, sends={"hall": 0.3},
                   fx=[width_fx(1.3), eq_fx(hp_hz=180.0)])
    padt.add(pad(P, 0, 16, center=62))
    padt.add(pad(P, 28, 40, center=62))
    padt.add(pad(P, 48, 60, center=62, vel=0.85))
    padt.add(pad(P, 72, 76, center=62))
    piano = s.track("piano", I.EPiano(decay=1.8, index=1.6, tremolo=0.08), role="chord", level=-23.0,
                    sends={"hall": 0.3})
    piano.add(chord_hits(P, 48, 56, "x-------x---x---", center=64, spread=0.015))
    sparkle = s.track("sparkle", I.Bell(ratio=3.5, index=1.5, decay=0.3, idx_decay=0.1), role="arp", level=-28.5,
                      sidechain=0.25, sends={"dly": 0.25}, fx=[width_fx(1.4),
                      auto_filter([(0, 1500), (4 * BAR, 9000), (76 * BAR, 9000)], q=0.7)])
    sparkle.add(arp(P, 0, 4, center=83, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.6))
    sparkle.add(arp(P, 16, 28, center=85, order=(0, 2, 1, 3, 2, 4, 3, 5), vel=0.65))
    sparkle.add(arp(P, 60, 72, center=85, order=(0, 2, 1, 3, 2, 4, 3, 5), vel=0.65))
    for e in sparkle.events:
        e.p["pan"] = 0.35 if int(round(e.beat * 4)) % 2 else -0.35

    # ---------------- melody ----------------
    diva = s.track("diva", X.VocalSynth(vib_cents=26, bright=0.25), role="lead", level=-18.5,
                   sends={"rev": 0.2, "dly": 0.12}, fx=[chorus_fx(0.7, 1.2, 8.0, 0.2)])
    verse = syllables(lines(VERSE, 0, vel=0.82), SYL_VERSE)
    pre = syllables(lines(PRE, 0, vel=0.85), SYL_VERSE)
    ch = syllables(lines(CHORUS, 0, vel=0.92), SYL_CHORUS)
    diva.add(shift(verse, 4 * BAR))
    diva.add(shift(pre, 12 * BAR))
    diva.add(shift(ch, 16 * BAR))
    diva.add(shift(syllables(lines(VERSE, 0, vel=0.82), SYL_CHORUS), 28 * BAR))
    diva.add(shift(pre, 36 * BAR))
    diva.add(shift(ch, 40 * BAR))
    diva.add(syllables(lines(BRIDGE, 48, step=0.5, vel=0.78), SYL_BRIDGE))
    diva.add(syllables(lines(BUILD, 56, vel=0.85), SYL_BUILD))
    diva.add(shift(ch, 60 * BAR))
    diva.add(syllables(lines(OUTRO, 72, vel=0.7), "a o"))
    harmony = s.track("diva_harm", X.VocalSynth(vib_cents=20, formant_shift=1.06, bright=0.15), role="lead",
                      level=-24.0, pan=0.25, chart=False, sends={"rev": 0.3})
    harmony.add(harmonize(shift(ch, 60 * BAR), P, vel_mul=0.85))
    harmony.add(harmonize(shift(ch, 40 * BAR), P, vel_mul=0.75))

    hook = s.track("hook", I.Lead(cutoff=3000, env_amt=4000, square_amt=0.9, detune=6, vib_cents=8), role="lead",
                   level=-20.5, sends={"dly": 0.2, "rev": 0.12})
    hk = lines(HOOK, 0)
    hook.add(shift(hk, 24 * BAR))
    hook.add(shift(hk, 68 * BAR))
    intro = s.track("intro_pluck", I.SynthPluck(cutoff=900, env_amt=4500, decay=0.14, wave="square", pw=0.3),
                    role="lead", level=-22.0, sends={"dly": 0.3},
                    fx=[auto_filter([(0, 500), (4 * BAR, 6000)], q=0.9)])
    intro.add([Ev(e.beat + 0 * BAR, e.dur, e.pitch, e.vel * 0.85, {}) for e in hk])
    chops = s.track("chops", I.VoxChop(), role="lead", level=-23.0, sidechain=0.2, chart=False,
                    sends={"rev": 0.2, "dly": 0.2}, fx=[eq_fx(peaks=((3000, 2.0, 1.0),))])
    chops.add(chop_riff(P, 24, 28))
    chops.add(chop_riff(P, 68, 72))

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.36, "lp_hz": 4800.0, "to": {"rev": 0.2}, "level": -30.0},
        "rev": {"type": "reverb", "rt60": 1.6, "predelay": 0.02, "damp": 0.5, "level": -28.0, "seed": 51},
        "hall": {"type": "reverb", "rt60": 3.2, "predelay": 0.03, "damp": 0.55, "level": -30.0, "seed": 52},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.4, "attack": 0.007, "release": 0.1, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 1.9, "attack": 0.015, "release": 0.18, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.6, "attack": 0.025, "release": 0.22, "knee_db": 8},
        "tilt": {"low": (70.0, -2.0), "high": (7500.0, 2.0), "peaks": ((3000.0, 0.8, 0.8),)},
    }
    return s
