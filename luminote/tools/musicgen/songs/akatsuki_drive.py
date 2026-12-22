"""Akatsuki Drive (暁ドライブ) — anime-opening style J-rock, 180 BPM, D major -> Eb major.

Form (bars): intro riff 0-8 · verse 8-16 · verse 2 16-24 · pre-chorus 24-32 · chorus 32-48 · interlude 48-52 ·
             guitar solo 52-60 · break (piano) 60-64 · build 64-68 · last chorus (+1, Eb) 68-84 · outro 84-88 ·
             final hit 88-90
"""
from lumisynth import instruments as I
from lumisynth import instruments_ext as X
from lumisynth.score import Score, Section
from lumisynth.theory import Ev

from .common import (BAR, Prog, arp, bassline, chord_hits, eq_fx, four_floor, pad, pattern_bars, shift, snare_roll,
                     transpose, width_fx)
from .wave3 import drum_fill, lines, power, toms

META = {
    "id": "akatsuki-drive",
    "title": "Akatsuki Drive",
    "titleAlt": "暁ドライブ",
    "genre": "anime-op",
    "scene": "fuji-dawn",
    "palette": {"primary": "#FF5A4F", "secondary": "#FFB347", "accent": "#5CC8FF"},
    "tags": ["j-rock", "anime op", "guitarras", "180 bpm"],
    "description": "Rock de abertura de anime: guitarras distorcidas, bateria a toda velocidade, solo de guitarra "
                   "e um último refrão que sobe de tom quando o sol nasce atrás do monte Fuji.",
    "preview_bar": 32,
    "ogg_q": 4.0,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 6, "master": 6},
}

RIFF = [
    "F#5 - A5 - D6 - - C#6 - - A5 - B5 - A5 -",
    "E5 - A5 - C#6 - - B5 - - A5 - E5 - C#5 -",
    "D5 - F#5 - B5 - - A5 - - F#5 - G5 - F#5 -",
    "B4 - D5 - G5 - - F#5 - - D5 - E5 - G5 -",
    "E5 - G5 - B5 - - A5 - - G5 - A5 - B5 -",
    "F#5 - A5 - C#6 - - B5 - - A5 - B5 - C#6 -",
    "D6 - - - B5 - - - G5 - - - B5 - D6 -",
    "E6 - - - - - - - C#6 - B5 - A5 - G5 -",
]
VERSE = [
    ". F#4 F#4 A4 B4 - A4 B4",
    "D5 - B4 - . G4 A4 B4",
    "A4 - F#4 - . D4 E4 F#4",
    "E4 - - - . . A4 C#5",
    "D5 - C#5 B4 - B4 C#5 D5",
    "E5 - D5 - B4 - G4 A4",
    "B4 - - G4 A4 - B4 C#5",
    "A4 - - - - - . .",
]
VERSE2_END = ["B4 - - G4 A4 - B4 D5", "C#5 - - - A#4 - . ."]
PRE = [
    ". B4 B4 C#5 D5 - D5 E5",
    "C#5 - - A4 - . A4 B4",
    "C#5 - C#5 D5 E5 - E5 F#5",
    "D5 - - B4 - . B4 C#5",
    "D5 - E5 - F#5 - G5 -",
    "F#5 - E5 - C#5 - A4 -",
    "B4 - - - C#5 - - -",
    "E5 - - - - - . .",
]
CHORUS = [
    "D5 - G5 - F#5 G5 - A5",
    "A5 - - E5 - . E5 F#5",
    "A5 - G5 F#5 - E5 F#5 -",
    "F#5 - - - D5 - E5 F#5",
    "G5 - F#5 G5 - A5 - B5",
    "A5 - - E5 - . C#5 E5",
    "F#5 - - E5 D5 - E5 -",
    "E5 - - - - - D5 E5",
    "F#5 - F#5 E5 F#5 - B5 -",
    "A5 - - F#5 - . E5 F#5",
    "G5 - F#5 G5 - - B5 -",
    "A5 - - F#5 - . D5 E5",
    "G5 - F#5 E5 - E5 F#5 G5",
    "A5 - - B5 - - C#6 -",
    "D6 - - - C#6 - - -",
    "D6 - - - - - - -",
]
SOLO = [
    "B5 - - - F#5 - B5 - D6 - C#6 - B5 - A5 -",
    "B5 - G5 - D5 - G5 - B5 - D6 - E6 - D6 -",
    "F#6 - - - E6 D6 C#6 D6 A5 - F#5 - D5 - E5 F#5",
    "E5 - - - A5 - C#6 - E6 - - - C#6 B5 A5 G5",
    "F#5 G5 A5 B5 C#6 D6 C#6 B5 A5 B5 C#6 D6 E6 F#6 E6 D6",
    "D6 B5 G5 B5 D6 G6 D6 B5 G5 B5 D6 G6 F#6 E6 D6 B5",
    "E6 B5 G5 B5 E6 G6 E6 B5 G5 E5 G5 B5 E6 F#6 G6 A6",
    "A#6 - - - F#6 - - - C#6 - - - A#5 - - -",
]
BREAK = ["B4 - - - - - A4 B4", "C#5 - - - - - . .", "A4 - - - C#5 - - -", "D5 - - - - - - -"]
BUILD = ["B4 - D5 - E5 - F#5 -", "A5 - - - F#5 - E5 -", "D5 - - - E5 - F#5 -", "G5 - - - - - . ."]

INTRO_CH = ["D", "A/C#", "Bm", "G", "Em", "F#m", "G", "A"]
VERSE_CH = ["Bm", "G", "D", "A", "Bm", "G", "Em", "A"]
CHORUS_CH = ["G", "A", "F#m", "Bm", "G", "A", "D", "D/C#", "Bm", "F#m", "G", "D/F#", "Em", "F#m", "G A", "D"]


def compose() -> Score:
    s = Score(META["id"], META["title"], 180.0, offset_samples=17640, bars=90, tail_s=3.0, fade_s=2.5)
    s.sections = [
        Section("intro", "intro", 0, 8, 0.8), Section("verse", "verse", 8, 16, 0.55),
        Section("verse2", "verse", 16, 24, 0.62), Section("pre", "pre", 24, 32, 0.72),
        Section("chorus", "chorus", 32, 48, 1.0), Section("interlude", "post", 48, 52, 0.85),
        Section("solo", "drop", 52, 60, 0.92), Section("break", "break", 60, 64, 0.4),
        Section("build", "build", 64, 68, 0.75), Section("chorus2", "chorus", 68, 84, 1.0),
        Section("outro", "outro", 84, 90, 0.8),
    ]
    P = Prog()
    P.add(0, INTRO_CH)
    P.add(8, VERSE_CH)
    P.add(16, VERSE_CH[:6] + ["Em", "F#7"])
    P.add(24, ["G", "A", "F#m", "Bm", "Em", "F#m", "G", "A"])
    P.add(32, CHORUS_CH)
    P.add(48, INTRO_CH[:4])
    P.add(52, ["Bm", "G", "D", "A", "Bm", "G", "Em", "F#"])
    P.add(60, ["G", "A", "F#m", "Bm"])
    P.add(64, ["Em", "F#m", "G", "Bb"])
    P.add(68, CHORUS_CH, tr=1)
    P.add(84, INTRO_CH[:4] + ["D", "D"], tr=1)
    s.meta["prog"] = P

    # ---------------- drums ----------------
    kick = s.track("kick", I.Kick(f_start=160, f_end=55, pitch_tau=0.03, hold=0.02, decay=0.2, click=0.9,
                                  click_hz=3500, drive=1.9), role="kick", group="drums", level=-17.5,
                   fx=[eq_fx(hp_hz=38.0, peaks=((62.0, 1.0, 1.0), (350.0, -3.0, 1.0), (3500.0, 2.5, 1.0)))])
    kick.add(pattern_bars("X.....x.X.x.....", 0, 8))
    kick.add(pattern_bars("X.......X.x.....", 8, 24, vel=0.9))
    kick.add(four_floor(24, 31))
    kick.add(pattern_bars("X.x.X.x.X.......", 31, 32))
    kick.add(pattern_bars("X.x...x.X.x...x.", 32, 48))
    kick.add(pattern_bars("X.....x.X.x.....", 48, 52))
    kick.add(pattern_bars("X.x.X.x.X.x.X.x.", 52, 60))
    kick.add([Ev(60 * BAR, 1, 0, 0.9)])
    kick.add(four_floor(64, 67))
    kick.add(pattern_bars("X.x.X.x.X.x.X...", 67, 68))
    kick.add(pattern_bars("X.x...x.X.x...x.", 68, 84))
    kick.add(pattern_bars("X.....x.X.x.....", 84, 88))
    kick.add([Ev(88 * BAR, 1, 0, 1.0)])

    snare = s.track("snare", I.Snare(tone_hz=(185, 320), tone_decay=0.08, noise_decay=0.17, snap=0.6), role="snare",
                    group="drums", level=-19.5, sends={"rev": 0.3})
    for b0, b1 in ((0, 8), (8, 24), (24, 31), (32, 48), (48, 52), (52, 60), (68, 84), (84, 88)):
        snare.add(pattern_bars("....X.......X...", b0, b1))
    for b in (15, 23, 39, 47, 51, 59, 75, 83):
        snare.add(drum_fill(b, "............xoXX"))
    snare.add(drum_fill(31, "........x.x.XXXX"))
    roll = s.track("roll", I.Snare(tone_amt=0.4, noise_decay=0.08, length=0.25), role="fx", group="drums",
                   level=-23.0, sends={"rev": 0.25})
    roll.add(snare_roll(64, 4, 0.3, 1.0, stop_beats=1.0))
    tom = s.track("toms", I.Tom(decay=0.3), role="perc", group="drums", level=-22.0, sends={"rev": 0.2})
    tom.add(toms(7, "........1122334."))
    tom.add(toms(31, "1.2.3.4........."))
    tom.add(toms(67, "............1234"))
    hat = s.track("hat", I.Hat(decay=0.04, base=330), role="hat", group="drums", level=-27.5, pan=0.25)
    hat.add(pattern_bars("x.o.x.o.x.o.x.o.", 8, 24))
    hat.add(pattern_bars("xgogxgogxgogxgog", 52, 60))
    ride = s.track("ride", I.Hat(base=520, open_decay=0.45, hp_hz=4500, bright=7500), role="ohat", group="drums",
                   level=-28.5, pan=-0.3)
    for b0, b1 in ((0, 8), (24, 32), (32, 48), (48, 52), (68, 88)):
        ride.add(pattern_bars("x.o.x.o.x.o.x.o.", b0, b1, open=True))
    crash = s.track("crash", I.Crash(decay=1.9), role="crash", group="drums", level=-26.0, sends={"rev": 0.15})
    crash.add([Ev(b * BAR, 4, 0, 1.0) for b in (0, 4, 8, 24, 32, 36, 40, 44, 48, 52, 68, 72, 76, 80, 84, 88)])
    rcrash = s.track("revcrash", I.Crash(reverse=True), role="fx", group="drums", level=-28.0)
    rcrash.add([Ev(b * BAR - 2, 2, 0, 0.9) for b in (32, 68)])

    # ---------------- bass ----------------
    bass = s.track("bass", I.FunkBass(cutoff=420, env_amt=1600, env_decay=0.12, q=1.1, sub=0.45, slap=0.0, drive=1.9),
                   role="bass", level=-19.5, fx=[eq_fx(hp_hz=40.0, peaks=((700.0, 2.0, 1.0),))])
    bass.add(bassline(P, 0, 8, "R . R . R . R . R . R . R . O .", low=38))
    bass.add(bassline(P, 8, 24, "R . R . R . R . R . R . R . R .", low=38, vel=0.75))
    bass.add(bassline(P, 24, 32, "R . R . R . R . R . R . R . R .", low=38))
    bass.add(bassline(P, 32, 48, "R . R . R . O . R . R . R . O .", low=38))
    bass.add(bassline(P, 48, 52, "R . R . R . R . R . R . R . O .", low=38))
    bass.add(bassline(P, 52, 60, "R . R . O . R . R . R . O . R .", low=38))
    bass.add(bassline(P, 60, 64, "R - - - - - - - R - - - - - - -", low=38, vel=0.6))
    bass.add(bassline(P, 64, 68, "R . R . R . R . R . R . R . R .", low=38))
    bass.add(bassline(P, 68, 84, "R . R . R . O . R . R . R . O .", low=38))
    bass.add(bassline(P, 84, 88, "R . R . R . R . R . R . R . O .", low=38))
    bass.add([Ev(88 * BAR, 6, 39.0, 0.9, {"gate": 1.0})])

    # ---------------- guitars ----------------
    gtr = s.track("guitars", X.DistGuitar(drive=11.0, cab_lp=5000), role="chord", level=-19.0,
                  fx=[eq_fx(hp_hz=90.0, peaks=((250.0, -1.5, 1.0),))], sends={"rev": 0.06})
    gtr.add(power(P, 0, 8, "X--x--X-x-x-X-x-", low=38))
    gtr.add(power(P, 8, 16, "m.m.m.m.m.m.m.m.", low=38))
    gtr.add(power(P, 16, 20, "m.m.m.m.m.m.m.m.", low=38))
    gtr.add(power(P, 20, 24, "X-------x-------", low=38))
    gtr.add(power(P, 24, 31, "X---x---X---x---", low=38))
    gtr.add(power(P, 31, 32, "X.X.X.X.X.X.XXXX", low=38))
    gtr.add(power(P, 32, 48, "X-x-x-x-X-x-x-x-", low=38))
    gtr.add(power(P, 48, 52, "X--x--X-x-x-X-x-", low=38))
    gtr.add(power(P, 52, 60, "X-x-m.m.X-x-m.m.", low=38))
    gtr.add(power(P, 64, 67, "m.m.m.m.m.m.m.m.", low=38))
    gtr.add(power(P, 67, 68, "X-X-X-X-XXXXXXXX", low=38))
    gtr.add(power(P, 68, 84, "X-x-x-x-X-x-x-x-", low=38))
    gtr.add(power(P, 84, 88, "X--x--X-x-x-X-x-", low=38))
    gtr.add(power(P, 88, 89, "X---------------", low=38))
    gtr.events[-1].dur = 6.0

    strings = s.track("strings", X.Strings(a=0.18, r=0.5, cutoff=4200), role="pad", level=-26.0, chart=False,
                      sends={"hall": 0.25}, fx=[width_fx(1.2), eq_fx(hp_hz=220.0)])
    strings.add(pad(P, 32, 48, center=70, n=3))
    strings.add(pad(P, 60, 64, center=67, n=4, vel=0.8))
    strings.add(pad(P, 68, 84, center=71, n=3))
    piano = s.track("piano", I.EPiano(decay=1.6, index=1.4, tremolo=0.05, tine=0.15), role="chord", level=-23.0,
                    sends={"hall": 0.3})
    piano.add(arp(P, 24, 32, center=66, step=0.5, order=(0, 1, 2, 3, 2, 1, 0, 1), vel=0.7))
    piano.add(chord_hits(P, 60, 64, "x-------x---x---", center=64, spread=0.02))
    piano.add(arp(P, 64, 68, center=66, step=0.5, order=(0, 1, 2, 3, 2, 1, 0, 1), vel=0.7))

    # ---------------- melody ----------------
    riff = s.track("riff", X.GuitarLead(drive=7.0, vib_cents=18), role="lead", level=-19.5, sends={"rev": 0.12, "dly": 0.1})
    rf = lines(RIFF, 0)
    riff.add(rf)
    riff.add(shift([e for e in rf if e.beat < 4 * BAR], 48 * BAR))
    riff.add(lines(SOLO, 52))
    riff.add(shift(transpose([e for e in rf if e.beat < 4 * BAR], 1), 84 * BAR))
    riff.add([Ev(88 * BAR, 6, 75.0, 0.9)])  # Eb5 final

    vox = s.track("vocal", I.Lead(cutoff=2400, env_amt=3000, square_amt=0.6, detune=7, vib_cents=16, vib_delay=0.15,
                                  glide_s=0.05), role="lead", level=-20.0, sends={"rev": 0.2, "dly": 0.12})
    vox.add(lines(VERSE, 8, step=0.5, vel=0.8))
    vox.add(lines(VERSE[:6] + VERSE2_END, 16, step=0.5, vel=0.82))
    vox.add(lines(PRE, 24, step=0.5))
    ch = lines(CHORUS, 0, step=0.5, vel=0.9)
    vox.add(shift(ch, 32 * BAR))
    vox.add(lines(BREAK, 60, step=0.5, vel=0.7))
    vox.add(lines(BUILD, 64, step=0.5, vel=0.8))
    vox.add(shift(transpose(ch, 1), 68 * BAR))
    dbl = s.track("vocal_oct", X.GuitarLead(drive=5.0, vib_cents=14, cab_lp=4200), role="lead", level=-25.0,
                  chart=False, sends={"rev": 0.2})
    dbl.add([Ev(e.beat + 32 * BAR, e.dur, e.pitch - 12, e.vel, {}) for e in ch])
    dbl.add([Ev(e.beat + 68 * BAR, e.dur, e.pitch - 11, e.vel, {}) for e in ch])

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.3, "lp_hz": 4000.0, "to": {"rev": 0.2}, "level": -31.0},
        "rev": {"type": "reverb", "rt60": 1.4, "predelay": 0.015, "damp": 0.5, "level": -27.0, "seed": 41},
        "hall": {"type": "reverb", "rt60": 2.8, "predelay": 0.03, "damp": 0.55, "level": -30.0, "seed": 42},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -10.0, "ratio": 3.0, "attack": 0.005, "release": 0.09, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 2.0, "attack": 0.015, "release": 0.15, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.8, "attack": 0.02, "release": 0.18, "knee_db": 8},
        "tilt": {"low": (80.0, -1.0), "high": (8000.0, 1.0), "peaks": ((3000.0, 0.5, 0.8),)},
    }
    return s
