"""Mirage Boss Rush — chiptune boss battle, 175 BPM, E minor (harmonic) -> F# minor.

Form (bars): intro 0-4 · theme A 4-12 · theme A2 (+harmony) 12-20 · bridge (half-time, relative major) 20-28 ·
             build 28-32 · climax (16th streams) 32-48 · break 48-56 · build 56-60 · final (+2, F# minor) 60-76 ·
             coda 76-82 · final hit 82-84
"""
from lumisynth import instruments as I
from lumisynth import instruments_ext as X
from lumisynth.score import Score, Section
from lumisynth.theory import Ev

from .common import BAR, Prog, arp, auto_filter, bassline, eq_fx, four_floor, pattern_bars, shift, snare_roll, transpose, width_fx
from .wave3 import chip_chords, drum_fill, harmonize, lines, roots

META = {
    "id": "mirage-boss-rush",
    "title": "Mirage Boss Rush",
    "genre": "electronic",
    "scene": "sahara-dusk",
    "palette": {"primary": "#FF8A3C", "secondary": "#FFD166", "accent": "#7A5CFF"},
    "tags": ["chiptune", "boss battle", "8-bit", "175 bpm"],
    "description": "Chiptune de chefão: pulsos de 8 bits, arpejos em semicolcheias sem trégua e bateria pesada. "
                   "Uma batalha final entre as dunas, com virada de tom no último ataque.",
    "preview_bar": 32,
    "ogg_q": 4.0,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 6, "master": 6},
    "chart_style": {"role_w": {"arp": 0.3}},
}

THEME_A = [
    "E5 - . E5 . B4 . E5 - . G5 - F#5 - E5 D5",
    "E5 - - - B4 - - - . . G4 A4 B4 - D5 -",
    "C5 - . C5 . G4 . C5 - . E5 - D5 - C5 B4",
    "A4 - - - D5 - - - F#5 - - - A5 - G5 F#5",
    "E5 - . A4 . C5 . E5 - . A5 - G5 - E5 C5",
    "D#5 - - - F#5 - - - B5 - - - A5 G5 F#5 D#5",
    "E5 - . G5 . B5 . E6 - . D6 - B5 - G5 -",
    "F#5 - - - D#5 - - - C5 - B4 - D#5 - F#5 -",
]
THEME_A2_END = [
    "E5 - . G5 . C6 . E6 - . D6 - C6 - G5 -",
    "F#5 - D#5 - B4 - D#5 - F#5 - A5 - B5 - - -",
]
BRIDGE = [
    "G5 - - - - - - - E5 - - - C5 - D5 -",
    "F#5 - - - - - - - A5 - - - D6 - - -",
    "D6 - - - - - - - B5 - - - F#5 - - -",
    "G5 - - - - - - - - - - - E5 - G5 -",
    "A5 - - - - - - - C6 - - - E6 - - -",
    "D6 - - - C6 - - - B5 - - - A5 - - -",
    "B5 - - - - - - - G5 - - - D5 - G5 -",
    "F#5 - - - - - - - D#5 - - - B4 - - -",
]
CLIMAX = [
    "A5 E5 C5 E5 A5 E5 C5 E5 B5 E5 C5 E5 C6 E5 B5 A5",
    "B5 F#5 D#5 F#5 B5 F#5 D#5 F#5 C6 F#5 D#5 F#5 A5 G5 F#5 D#5",
    "E5 G5 B5 E6 B5 G5 E5 G5 B5 E6 G6 E6 B5 G5 F#5 G5",
    "C6 G5 E5 G5 C6 G5 E5 G5 D6 C6 B5 A5 G5 F#5 E5 D5",
    "C5 E5 A5 C6 E6 C6 A5 E5 C5 E5 A5 C6 B5 A5 G5 A5",
    "D5 F#5 A5 D6 F#6 D6 A5 F#5 D5 F#5 A5 D6 C6 B5 A5 F#5",
    "B4 D#5 F#5 A5 B5 A5 F#5 D#5 C5 D#5 F#5 A5 C6 B5 A5 F#5",
]
CLIMAX_END_1 = "D#6 - - - B5 - - - F#5 - - - D#5 - B4 -"
CLIMAX_END_2 = "E6 - - - B5 - G5 - E5 - . . B4 C5 D#5 F#5"
COUNTER = [
    "A4 - - - - - - - C5 - - - E5 - - -",
    "D#5 - - - - - - - F#5 - - - A5 - - -",
    "G5 - - - - - - - - - - - E5 - - -",
    "E5 - - - G5 - - - C5 - - - - - - -",
    "C5 - - - - - - - E5 - - - A5 - - -",
    "F#5 - - - - - - - A5 - - - D5 - - -",
    "D#5 - - - F#5 - - - A5 - - - B5 - - -",
    "B5 - - - - - - - - - - - - - - -",
]
BREAK = [
    "B4 - - - E5 - - - G5 - - - F#5 - E5 -",
    "E5 - - - - - - - D5 - C5 - B4 - - -",
    "A4 - - - C5 - - - E5 - - - D#5 - E5 -",
    "F#5 - - - - - - - - - - - . . . .",
    "B4 - - - E5 - - - G5 - - - F#5 - E5 -",
    "G5 - - - - - - - F#5 - E5 - D5 - - -",
    "C5 - - - E5 - - - A5 - - - G5 - F#5 -",
    "D#5 - - - - - - - F#5 - - - B5 - - -",
]
CODA = [
    "F#5 - . F#5 . C#5 . F#5 - . A5 - G#5 - F#5 E5",
    "D5 - . D5 . A4 . D5 - . F#5 - E5 - D5 C#5",
    "B4 - - - E5 - - - G#5 - - - B5 - A5 G#5",
    "E#5 - - - G#5 - - - C#6 - - - B5 A5 G#5 E#5",
    "F#5 A5 C#6 F#6 C#6 A5 F#5 A5 C#6 F#6 A6 F#6 C#6 A5 G#5 A5",
    "C#6 - - - G#5 - - - E#5 - - - C#5 - - -",
    "F#5 - - - - - - - - - - - - - - -",
]

A_CH = ["Em", "Em", "C", "D", "Am", "B7", "Em", "B7"]
A2_CH = ["Em", "Em", "C", "D", "Am", "B7", "C", "B7"]
CL_CH = ["Am", "B7", "Em", "C", "Am", "D", "B7", "B7"]


def compose() -> Score:
    s = Score(META["id"], META["title"], 175.0, offset_samples=15435, bars=84, tail_s=3.0, fade_s=2.5)
    s.sections = [
        Section("intro", "intro", 0, 4, 0.55), Section("themeA", "verse", 4, 12, 0.8),
        Section("themeA2", "chorus", 12, 20, 0.88), Section("bridge", "break", 20, 28, 0.6),
        Section("build", "build", 28, 32, 0.8), Section("climax", "drop", 32, 48, 1.0),
        Section("break", "break", 48, 56, 0.45), Section("build2", "build", 56, 60, 0.8),
        Section("final", "chorus", 60, 68, 0.95), Section("final2", "drop", 68, 76, 1.0),
        Section("coda", "outro", 76, 84, 0.8),
    ]
    P = Prog()
    P.add(0, ["Em", "Em", "C", "B7"])
    P.add(4, A_CH)
    P.add(12, A2_CH)
    P.add(20, ["C", "D", "Bm", "Em", "Am", "D", "G", "B7"])
    P.add(28, ["Am", "B7", "C", "B7"])
    P.add(32, CL_CH * 2)
    P.add(48, ["Em", "C", "Am", "B7"] * 2)
    P.add(56, ["C", "D", "B7", "B7"])
    P.add(60, A2_CH, tr=2)
    P.add(68, CL_CH, tr=2)
    P.add(76, ["F#m", "D", "E", "C#7", "F#m", "C#7", "F#m", "F#m"])
    s.meta["prog"] = P

    # ---------------- drums ----------------
    kick = s.track("kick", I.Kick(f_start=240, f_end=55, pitch_tau=0.025, hold=0.025, decay=0.17, click=0.8,
                                  click_hz=4200, drive=2.6), role="kick", group="drums", level=-17.0,
                   fx=[eq_fx(hp_hz=36.0, peaks=((60.0, -1.5, 1.0), (3800.0, 2.0, 1.0)))])
    kick.add(four_floor(2, 4))
    kick.add(pattern_bars("X.....x.X.x.....", 4, 12))
    kick.add(pattern_bars("X.x...x.X.x...x.", 12, 20))
    kick.add(pattern_bars("X.........x.....", 20, 28, vel=0.9))
    kick.add(four_floor(28, 31))
    kick.add(pattern_bars("X.x.X.x.X.x.X.X.", 31, 32))
    kick.add(pattern_bars("X.x.X.x.X.x.X.x.", 32, 48))
    kick.add([Ev(48 * BAR, 1, 0, 1.0)])
    kick.add(four_floor(56, 59))
    kick.add(pattern_bars("X.x.X.x.X.x.X.X.", 59, 60))
    kick.add(pattern_bars("X.x...x.X.x...x.", 60, 68))
    kick.add(pattern_bars("X.x.X.x.X.x.X.x.", 68, 76))
    kick.add(four_floor(76, 82))
    kick.add([Ev(82 * BAR, 1, 0, 1.0)])

    snare = s.track("snare", I.Snare(tone_hz=(220, 380), noise_decay=0.11, snap=0.8), role="snare", group="drums",
                    level=-21.0, sends={"rev": 0.18})
    for b0, b1 in ((4, 20), (32, 48), (60, 82)):
        snare.add(pattern_bars("....X.......X...", b0, b1))
    snare.add(pattern_bars("........X.......", 20, 28))
    for b in (11, 19, 39, 47, 67, 75):
        snare.add(drum_fill(b, "............xxXX"))
    roll = s.track("roll", I.Snare(tone_amt=0.4, noise_decay=0.07, length=0.22), role="fx", group="drums",
                   level=-24.0, sends={"rev": 0.2})
    roll.add(snare_roll(28, 4, 0.3, 1.0, stop_beats=0.5))
    roll.add(snare_roll(56, 4, 0.3, 1.0, stop_beats=0.5))
    csn = s.track("chipsnare", X.ChipNoise(rate=9000, decay=0.06, hp_hz=600, tone=180), role="perc", group="drums",
                  level=-27.0, chart=False)
    for b0, b1 in ((4, 20), (32, 48), (60, 82)):
        csn.add(pattern_bars("....X.......X...", b0, b1))
    hat = s.track("hat", X.ChipNoise(rate=30000, decay=0.022, hp_hz=6000), role="hat", group="drums", level=-28.0,
                  pan=0.2)
    hat.add(pattern_bars("x.o.x.o.x.o.x.o.", 0, 4, vel=0.7))
    hat.add(pattern_bars("x.o.x.o.x.o.x.o.", 4, 12))
    hat.add(pattern_bars("xgogxgogxgogxgog", 12, 20))
    hat.add(pattern_bars("x.o.x.o.x.o.x.o.", 20, 28, vel=0.6))
    hat.add(pattern_bars("xgogxgogxgogxgog", 28, 48))
    hat.add(pattern_bars("x...x...x...x...", 48, 56, vel=0.5))
    hat.add(pattern_bars("xgogxgogxgogxgog", 56, 82))
    ohat = s.track("ohat", X.ChipNoise(rate=26000, decay=0.12, hp_hz=5000), role="ohat", group="drums",
                   level=-29.0, pan=-0.2)
    for b0, b1 in ((12, 20), (32, 48), (60, 82)):
        ohat.add(pattern_bars("..x...x...x...x.", b0, b1))
    crash = s.track("crash", I.Crash(decay=1.5), role="crash", group="drums", level=-27.0, sends={"rev": 0.15})
    crash.add([Ev(b * BAR, 4, 0, 1.0) for b in (4, 12, 20, 32, 40, 48, 60, 68, 76, 82)])
    impact = s.track("impact", I.Impact(f0=95, decay=0.9), role="fx", level=-24.0, sends={"rev": 0.2})
    impact.add([Ev(b * BAR, 4, 0, 1.0) for b in (32, 60, 82)])
    riser = s.track("riser", I.Riser(saw=0.3, saw_from=52, saw_to=88), role="fx", level=-27.0, sends={"rev": 0.25})
    riser.add([Ev(28 * BAR, 4 * BAR - 0.5, 0, 1.0), Ev(56 * BAR, 4 * BAR - 0.5, 0, 1.0)])

    # ---------------- bass ----------------
    tri = s.track("tribass", X.Chip(wave="tri", a=0.001, d=0.05, s=0.9, r=0.02, lp_hz=9000), role="bass",
                  level=-20.5, fx=[eq_fx(hp_hz=35.0, low=(120.0, -1.5))])
    tri.add(bassline(P, 2, 4, "R . . . R . . . R . . . R . O .", low=40))
    tri.add(bassline(P, 4, 20, "R . O . R . O . R . O . R . O .", low=40))
    tri.add(bassline(P, 20, 28, "R - - - - - - - R - - - O - - -", low=40, gate=0.95))
    tri.add(bassline(P, 28, 32, "R . O . R . O . R . O . R . O .", low=40))
    tri.add(bassline(P, 32, 48, "R R O R R O R O R R O R R O R O", low=40, gate=0.7))
    tri.add(bassline(P, 48, 56, "R - - - - - - - - - - - - - - -", low=40, gate=0.9, vel=0.6))
    tri.add(bassline(P, 56, 60, "R . O . R . O . R . O . R . O .", low=40))
    tri.add(bassline(P, 60, 68, "R . O . R . O . R . O . R . O .", low=40))
    tri.add(bassline(P, 68, 76, "R R O R R O R O R R O R R O R O", low=40, gate=0.7))
    tri.add(bassline(P, 76, 82, "R . O . R . O . R . O . R . O .", low=40))
    tri.add([Ev(82 * BAR, 4, 42.0, 0.9)])
    sub = s.track("sub", I.SubBass(harm=0.1), role="bass", level=-25.5, chart=False, fx=[eq_fx(hp_hz=30.0)])
    for b0, b1 in ((4, 48), (56, 82)):
        sub.add(roots(P, b0, b1, low=28))

    # ---------------- harmony ----------------
    chords = s.track("chipchords", X.Chip(duty=0.125, a=0.004, d=0.3, s=0.6, r=0.05, lp_hz=7000), role="pad",
                     level=-27.5, chart=False, sends={"dly": 0.12}, fx=[width_fx(1.2)])
    for b0, b1 in ((4, 20), (32, 48), (60, 82)):
        chords.add(chip_chords(P, b0, b1, center=64, step=2.0))
    chords.add(chip_chords(P, 48, 56, center=64, step=4.0))
    arpt = s.track("arp", I.SynthPluck(cutoff=1200, env_amt=5000, decay=0.09, wave="square", pw=0.25), role="arp",
                   level=-26.0, sends={"dly": 0.15},
                   fx=[auto_filter([(0, 500), (4 * BAR, 7000), (84 * BAR, 7000)], q=0.8), width_fx(1.25)])
    arpt.add(arp(P, 0, 20, center=71, order=(0, 1, 2, 3, 4, 3, 2, 1)))
    arpt.add(arp(P, 20, 28, center=71, step=0.5, order=(0, 2, 1, 3)))
    arpt.add(arp(P, 28, 32, center=74, order=(0, 1, 2, 3, 4, 5, 6, 7)))
    arpt.add(arp(P, 48, 60, center=71, order=(0, 2, 1, 3, 2, 4, 3, 5), vel=0.6))
    arpt.add(arp(P, 76, 82, center=73, order=(0, 1, 2, 3, 4, 3, 2, 1)))
    for e in arpt.events:
        e.p["pan"] = 0.3 if int(round(e.beat * 4)) % 2 else -0.3
    pad = s.track("pad", I.WarmPad(cutoff=1400, a=0.4), role="pad", level=-30.0, chart=False,
                  sends={"hall": 0.3}, fx=[width_fx(1.3), eq_fx(hp_hz=200.0)])
    from .common import pad as padf
    pad.add(padf(P, 20, 32, center=60))
    pad.add(padf(P, 48, 60, center=60, vel=0.8))

    # ---------------- melody ----------------
    lead = s.track("lead", X.Chip(duty=0.25, a=0.002, d=0.12, s=0.7, r=0.04, vib_cents=18, lp_hz=8500), role="lead",
                   level=-19.0, sends={"dly": 0.12, "rev": 0.1})
    themeA = lines(THEME_A, 0)
    themeA2 = lines(THEME_A[:6] + THEME_A2_END, 0)
    lead.add(shift(themeA, 4 * BAR))
    lead.add(shift(themeA2, 12 * BAR))
    lead.add(lines(BRIDGE, 20, vel=0.8))
    climax1 = lines(CLIMAX + [CLIMAX_END_1], 0)
    climax2 = lines(CLIMAX + [CLIMAX_END_2], 0)
    lead.add(shift(climax1, 32 * BAR))
    lead.add(shift(climax2, 40 * BAR))
    lead.add(shift(transpose(themeA2, 2), 60 * BAR))
    lead.add(shift(transpose(climax1, 2), 68 * BAR))
    lead.add(lines(CODA, 76))
    # teaser in the intro (an octave down, soft)
    lead.add([Ev(e.beat + 2 * BAR, e.dur, e.pitch - 12, e.vel * 0.65, {}) for e in themeA if e.beat < 2 * BAR])

    harm = s.track("harm", X.Chip(duty=0.125, a=0.002, d=0.12, s=0.6, r=0.04, lp_hz=7000), role="lead", level=-24.5,
                   pan=-0.25, chart=False, sends={"dly": 0.15})
    P2 = s.meta["prog"]
    harm.add(harmonize(shift(themeA2, 12 * BAR), P2))
    harm.add(harmonize(shift(transpose(themeA2, 2), 60 * BAR), P2))
    harm.add(harmonize(lines(BRIDGE, 20), P2, vel_mul=0.7))

    counter = s.track("counter", X.Chip(duty=0.5, a=0.004, d=0.3, s=0.75, r=0.06, vib_cents=14, lp_hz=6000),
                      role="bell", level=-22.5, pan=0.2, sends={"rev": 0.15})
    cnt = lines(COUNTER, 0)
    counter.add(shift(cnt, 32 * BAR))
    counter.add(shift(cnt, 40 * BAR))
    counter.add(shift(transpose(cnt, 2), 68 * BAR))

    soft = s.track("breaklead", X.Chip(duty=0.5, a=0.01, d=0.4, s=0.6, r=0.1, vib_cents=16, lp_hz=5000), role="lead",
                   level=-21.0, sends={"dly": 0.35, "rev": 0.25})
    soft.add(lines(BREAK, 48, vel=0.8))

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.35, "lp_hz": 4500.0, "to": {"rev": 0.2}, "level": -30.0},
        "rev": {"type": "reverb", "rt60": 1.3, "predelay": 0.012, "damp": 0.5, "level": -28.0, "seed": 31},
        "hall": {"type": "reverb", "rt60": 3.0, "predelay": 0.03, "damp": 0.55, "level": -30.0, "seed": 32},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.5, "attack": 0.006, "release": 0.1, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 2.0, "attack": 0.012, "release": 0.15, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.7, "attack": 0.025, "release": 0.2, "knee_db": 8},
        "tilt": {"low": (70.0, -2.0), "high": (7000.0, 2.0), "peaks": ((1500.0, 1.0, 0.8),)},
    }
    return s
