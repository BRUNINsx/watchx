"""Hoshizora Orbit (星空オービット) — chill electronic, 100 BPM, A major.

Form (bars): intro 0-4 · verse 4-12 · build 12-16 · chorus 16-24 · break 24-28 · verse2 28-32 ·
             build2 32-36 · chorus2 36-44 · post (vox) 44-48 · outro 48-52
"""
from lumisynth import instruments as I
from lumisynth.score import Score, Section
from lumisynth.theory import Ev

from .common import (BAR, Prog, arp, auto_filter, bassline, chord_hits, eq_fx, mel, pad, pattern_bars,
                     shift, snare_roll, width_fx)

META = {
    "id": "hoshizora-orbit",
    "title": "Hoshizora Orbit",
    "titleAlt": "星空オービット",
    "genre": "electronic",
    "scene": "cosmos",
    "palette": {"primary": "#4B3BFF", "secondary": "#2EE6C8", "accent": "#FFD36B"},
    "tags": ["chill", "eletrônica", "espaço", "100 bpm"],
    "description": "Eletrônica chill em órbita: piano elétrico, sinos de vidro e um refrão que flutua "
                   "entre as estrelas. Para jogar de olhos brilhando.",
    "preview_bar": 36,
    "charts": {"easy": 4, "normal": 4, "hard": 6},
}

CHORUS = ["Dmaj7", "E6", "C#m7", "F#m7", "Dmaj7", "E6", "A/C#", "Bm7 E7sus4"]
VERSE = ["Amaj9", "Dmaj9", "Bm9", "E9sus4"] * 2
BUILD = ["Bm7", "C#m7", "Dmaj7", "E7sus4 E"]
BREAK = ["Dmaj9", "C#m7", "Bm9", "E9sus4"]

HOOK = [
    "F#5 - E5 F#5 A5 - F#5 E5",
    "E5 - - C#5 B4 - C#5 E5",
    "G#5 - - E5 F#5 - E5 C#5",
    "C#5 - - - . . B4 C#5",
    "F#5 - E5 F#5 A5 - B5 A5",
    "G#5 - - E5 F#5 - G#5 B5",
    "A5 - - - C#6 - B5 A5",
    "B5 - - A5 G#5 - - -",
]
COUNTER = [  # bells answering the hook in chorus 2 (offbeat 8ths, octave up)
    ". . . . . . D6 E6", ". . . . . . G#6 B6", ". . . . . . C#7 B6", ". . . . A6 - G#6 -",
    ". . . . . . D6 E6", ". . . . . . B6 C#7", ". . . . . . E7 C#7", ". . . . . . . .",
]
VERSE_MEL = [
    "E5 - - C#5 E5 - B4 -",
    "A4 - - - . F#4 A4 C#5",
    "D5 - - C#5 D5 - F#5 -",
    "E5 - - - . . . .",
    "E5 - - C#5 E5 - A5 -",
    "F#5 - - E5 C#5 - A4 -",
    "B4 - - C#5 D5 - C#5 B4",
    "B4 - - - . . . .",
]
BUILD_MEL = ["B4 - - - D5 - - -", "C#5 - - - E5 - - -", "F#5 - - - A5 - - -", "G#5 - - - B5 - - -"]
BREAK_MEL = ["A5 - - - F#5 - - -", "G#5 - - - E5 - - -", "F#5 - - - D5 - C#5 -", "E5 - - - - - - -"]
OUTRO_MEL = ["F#5 - E5 F#5 A5 - - -", "E5 - - - - - - -", "C#5 - - - - - - -", "A4 - - - - - - -"]


def compose() -> Score:
    s = Score(META["id"], META["title"], 100.0, offset_samples=17640, bars=52, tail_s=4.0, fade_s=3.0)  # 400 ms
    s.sections = [
        Section("intro", "intro", 0, 4, 0.3), Section("verse", "verse", 4, 12, 0.45),
        Section("build", "build", 12, 16, 0.65), Section("chorus", "chorus", 16, 24, 0.9),
        Section("break", "break", 24, 28, 0.35), Section("verse2", "verse", 28, 32, 0.5),
        Section("build2", "build", 32, 36, 0.7), Section("chorus2", "chorus", 36, 44, 1.0),
        Section("post", "post", 44, 48, 0.8), Section("outro", "outro", 48, 52, 0.35),
    ]
    P = Prog()
    P.add(0, ["Amaj9", "Dmaj9", "Bm9", "E9sus4"])
    P.add(4, VERSE)
    P.add(12, BUILD)
    P.add(16, CHORUS)
    P.add(24, BREAK)
    P.add(28, VERSE[:4])
    P.add(32, BUILD)
    P.add(36, CHORUS)
    P.add(44, CHORUS[:4])
    P.add(48, ["Dmaj9", "E6", "Amaj9", "Amaj9"])
    s.meta["prog"] = P

    # ---------------- drums ----------------
    kick = s.track("kick", I.Kick(f_start=150, f_end=58, pitch_tau=0.035, decay=0.2, click=0.35, drive=1.4),
                   role="kick", group="drums", level=-18.5, fx=[eq_fx(hp_hz=32.0)])
    kick.add(pattern_bars("X.........x.....", 4, 12, vel=0.65))
    kick.add(pattern_bars("X.........x.....", 28, 32, vel=0.65))
    for b0 in (12, 32):
        kick.add(pattern_bars("X...x...x...x...", b0, b0 + 3))
        kick.add(pattern_bars("X.x.x.x.X.......", b0 + 3, b0 + 4))
    for b0, b1 in ((16, 24), (36, 48)):
        kick.add(pattern_bars("X.....x...x.....", b0, b1))
    kick.add([Ev(48 * BAR, 1, 0, 0.9)])

    clap = s.track("clap", I.Clap(fc=1200, tail=0.2), role="clap", group="drums", level=-23.5, sends={"rev": 0.35})
    for b0, b1 in ((4, 12), (28, 32), (16, 24), (36, 48)):
        clap.add(pattern_bars("....x.......x...", b0, b1, vel=0.6 if b0 in (4, 28) else 1.0))
    rim = s.track("rim", I.Rim(), role="perc", group="drums", level=-29.0, pan=-0.25, sends={"dly": 0.15})
    rim.add(pattern_bars("...x..x....x..x.", 4, 12))
    rim.add(pattern_bars("...x..x....x..x.", 28, 32))
    roll = s.track("roll", I.Snare(tone_amt=0.3, noise_decay=0.07, length=0.22), role="fx", group="drums",
                   level=-27.0, sends={"rev": 0.3})
    roll.add(snare_roll(14, 2, 0.2, 0.9, stop_beats=0.5))
    roll.add(snare_roll(34, 2, 0.2, 0.9, stop_beats=0.5))
    hat = s.track("hat", I.Hat(decay=0.03, base=380), role="hat", group="drums", level=-29.0, pan=0.2)
    hat.add(pattern_bars("..x...x...x...x.", 4, 12, vel=0.7))
    hat.add(pattern_bars("..x...x...x...x.", 28, 32, vel=0.7))
    for b0, b1 in ((12, 16), (32, 36)):
        hat.add(pattern_bars("x.x.x.x.x.x.x.x.", b0, b1, vel=0.75))
    for b0, b1 in ((16, 24), (36, 48)):
        hat.add(pattern_bars("xgxgxgxgxgxgxgxg", b0, b1))
    shaker = s.track("shaker", I.Shaker(fc=8000), role="perc", group="drums", level=-31.0, pan=0.35)
    for b0, b1 in ((0, 4), (16, 28), (36, 48)):
        shaker.add(pattern_bars("xgogxgogxgogxgog", b0, b1, vel=0.8))
    crash = s.track("crash", I.Crash(decay=2.2, hp_hz=4000), role="crash", group="drums", level=-30.0,
                    sends={"hall": 0.2})
    crash.add([Ev(b * BAR, 4, 0, 0.9) for b in (4, 16, 28, 36, 44, 48)])
    rcrash = s.track("revcrash", I.Crash(reverse=True), role="fx", group="drums", level=-30.0)
    rcrash.add([Ev(b * BAR - 2, 2, 0, 0.8) for b in (16, 36)])
    riser = s.track("riser", I.Riser(f0=400, f1=7000, saw=0.15), role="fx", level=-29.0, sends={"hall": 0.3})
    riser.add([Ev(12 * BAR, 4 * BAR - 0.5, 0, 0.9), Ev(32 * BAR, 4 * BAR - 0.5, 0, 1.0)])
    sweep = s.track("sweep", I.Sweep(f0=6000, f1=300), role="fx", level=-31.0, sends={"hall": 0.3})
    sweep.add([Ev(24 * BAR, 2 * BAR, 0, 0.8), Ev(48 * BAR, 2 * BAR, 0, 0.8)])

    # ---------------- bass ----------------
    bass = s.track("bass", I.FunkBass(cutoff=300, env_amt=1400, env_decay=0.12, q=1.1, sub=0.3, slap=0.15, drive=1.2),
                   role="bass", level=-20.5, sidechain=0.35, sc_release=0.5,
                   fx=[eq_fx(hp_hz=40.0, low=(80.0, -1.5))])
    bass.add(bassline(P, 4, 12, "R - - - - - R . . . 5 - - - . .", vel=0.6))
    bass.add(bassline(P, 28, 32, "R - - - - - R . . . 5 - - - . .", vel=0.6))
    for b0 in (12, 32):
        bass.add(bassline(P, b0, b0 + 4, "R - . R - . R - R - . R - . O .", vel=0.8))
    for b0, b1 in ((16, 24), (36, 48)):
        bass.add(bassline(P, b0, b1, "R - - . . . R - . . O - 5 - . ."))
    bass.add(bassline(P, 24, 28, "R - - - - - - - - - - - - - - -", vel=0.6))
    bass.add(bassline(P, 48, 50, "R - - - - - - - - - - - - - - -", vel=0.7))

    # ---------------- harmony ----------------
    ep = s.track("epiano", I.EPiano(decay=1.6, index=1.5, tremolo=0.3, trem_hz=3.3), role="chord", level=-23.0,
                 sidechain=0.2, sends={"rev": 0.25, "dly": 0.08})
    ep.add(chord_hits(P, 0, 4, "x-------....x---", center=62, spread=0.03, vel=0.6))
    ep.add(chord_hits(P, 4, 12, "x-----x---x--x--", center=62, spread=0.015, vel=0.65))
    ep.add(chord_hits(P, 28, 32, "x-----x---x--x--", center=62, spread=0.015, vel=0.65))
    ep.add(chord_hits(P, 24, 28, "x---------------", center=64, spread=0.04, vel=0.7))
    ep.add(chord_hits(P, 48, 52, "x---------------", center=64, spread=0.04, vel=0.6))
    padt = s.track("pad", I.WarmPad(cutoff=1400, a=1.0, r=1.6), role="pad", level=-27.0, sidechain=0.4,
                   sc_release=0.8, sends={"hall": 0.35}, fx=[width_fx(1.35), eq_fx(hp_hz=150.0)])
    padt.add(pad(P, 0, 52, center=60))
    lift = s.track("lift", I.SuperSaw(detune=26, cutoff=4200, a=0.05, d=0.6, s=0.85, r=0.6, hp_hz=280), role="pad",
                   level=-25.0, sidechain=0.55, sc_release=0.6, sends={"hall": 0.2}, chart=False, fx=[width_fx(1.3)])
    lift.add(pad(P, 16, 24, center=69, n=3))
    lift.add(pad(P, 36, 48, center=69, n=3))
    arpt = s.track("arp", I.SynthPluck(cutoff=700, env_amt=3800, decay=0.16, wave="square", pw=0.35), role="arp",
                   level=-27.0, sidechain=0.3, sends={"dly": 0.25, "rev": 0.1},
                   fx=[auto_filter([(0, 500), (12 * BAR, 1500), (16 * BAR, 6000), (24 * BAR, 2500), (32 * BAR, 1500),
                                    (36 * BAR, 6500), (48 * BAR, 5000), (52 * BAR, 600)], q=0.8), width_fx(1.2)])
    arpt.add(arp(P, 0, 4, center=72, step=0.5, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.6))
    arpt.add(arp(P, 12, 24, center=74, order=(0, 2, 1, 3, 2, 4, 3, 5)))
    arpt.add(arp(P, 32, 48, center=74, order=(0, 2, 1, 3, 2, 4, 3, 5)))
    for e in arpt.events:
        e.p["pan"] = 0.3 if int(round(e.beat * 4)) % 2 else -0.3

    # ---------------- melody ----------------
    pl = s.track("pluck", I.Pluck(decay=0.996, bright=0.55, body_hz=1100), role="lead", level=-23.0,
                 sends={"dly": 0.22, "rev": 0.2})
    for i, ln in enumerate(VERSE_MEL):
        pl.add(mel(ln, 4 + i, step=0.5))
    for i, ln in enumerate(VERSE_MEL[:4]):
        pl.add(mel(ln, 28 + i, step=0.5))
    for b0 in (12, 32):
        for i, ln in enumerate(BUILD_MEL):
            pl.add(mel(ln, b0 + i, step=0.5, vel=0.8))
    lead = s.track("lead", I.Lead(cutoff=2000, env_amt=2600, env_decay=0.25, square_amt=0.35, detune=7, vib_cents=16,
                                  vib_rate=5.0, glide_s=0.07, a=0.012, r=0.25), role="lead", level=-19.5,
                   sends={"rev": 0.25, "dly": 0.18}, fx=[eq_fx(peaks=((2500.0, 1.5, 0.9),))])
    hook = []
    for i, ln in enumerate(HOOK):
        hook += mel(ln, i, step=0.5)
    lead.add(shift(hook, 16 * BAR))
    lead.add(shift(hook, 36 * BAR))
    for i, ln in enumerate(OUTRO_MEL):
        lead.add(mel(ln, 48 + i, step=0.5, vel=0.7))
    bell = s.track("bell", I.Bell(ratio=2.0, index=1.8, decay=1.3), role="bell", level=-25.0,
                   sends={"hall": 0.35, "dly": 0.2})
    for i, ln in enumerate(BREAK_MEL):
        bell.add(mel(ln, 24 + i, step=0.5, vel=0.85))
    for i, ln in enumerate(COUNTER):
        bell.add(mel(ln, 36 + i, step=0.5, vel=0.8))
    bell.add([Ev(e.beat + 44 * BAR, e.dur, e.pitch + 12, e.vel * 0.8, {}) for e in hook if e.beat < 4 * BAR])
    vox = s.track("vox", I.VoxChop(vowel="o", vib_cents=14), role="lead", level=-22.0, sidechain=0.2,
                  sends={"hall": 0.25, "dly": 0.2})
    vox_riff = ["F#5 - - E5 . C#5 - -", "E5 - - B4 . C#5 - -", "G#5 - - E5 . C#5 - -", "C#5 - - - A4 - B4 -"]
    for i, ln in enumerate(vox_riff):
        vox.add(mel(ln, 44 + i, step=0.5, vowel="o" if i % 2 == 0 else "a"))

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.42, "lp_hz": 4200.0, "to": {"rev": 0.3}, "level": -30.0},
        "rev": {"type": "reverb", "rt60": 2.0, "predelay": 0.025, "damp": 0.5, "level": -27.5, "seed": 31},
        "hall": {"type": "reverb", "rt60": 4.5, "predelay": 0.04, "damp": 0.55, "level": -29.0, "seed": 32},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.0, "attack": 0.01, "release": 0.15, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 1.7, "attack": 0.025, "release": 0.25, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.5, "attack": 0.03, "release": 0.3, "knee_db": 8},
        "tilt": {"low": (70.0, -1.5), "high": (6500.0, 2.5), "peaks": ((3000.0, 1.0, 0.8),)},
    }
    return s
