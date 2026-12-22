"""Aurora Bloom — future bass, 140 BPM, Ab major (F minor colour).

Form (bars): intro 0-8 · verse 8-16 · build 16-20 · drop (half-time, wobbling supersaw chords) 20-36 ·
             break 36-44 · build 44-48 · drop 2 48-64 · outro 64-72
"""
from lumisynth import instruments as I
from lumisynth import instruments_ext as X
from lumisynth.score import Score, Section
from lumisynth.theory import Ev, voicing

from .common import (BAR, Prog, arp, auto_filter, bassline, chord_hits, eq_fx, four_floor, pad, pattern_bars, shift,
                     snare_roll, width_fx)
from .wave3 import drum_fill, lines, roots

META = {
    "id": "aurora-bloom",
    "title": "Aurora Bloom",
    "genre": "edm",
    "scene": "aurora-fjord",
    "palette": {"primary": "#5CFFB8", "secondary": "#B46CFF", "accent": "#FF9ED8"},
    "tags": ["future bass", "edm", "vocal chops", "140 bpm"],
    "description": "Future bass: acordes de supersaw que ondulam no ritmo, vocal chops e um drop luminoso, "
                   "como a aurora boreal abrindo sobre um fiorde da Islândia.",
    "preview_bar": 20,
    "ogg_q": 4.0,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 4, "master": 4},
    "chart_style": {"holds_scale": 1.6, "rules": {"master": {"gamma": 1.0, "holds_max": 40}}},
}

DROP = [
    "F5 - - Ab5 - - C6 - Bb5 - Ab5 - F5 - Eb5 -",
    "G5 - - Bb5 - - C6 - Eb6 - - - C6 - Bb5 -",
    "G5 - - Eb5 - - G5 - Bb5 - - Ab5 - G5 Eb5 -",
    "Ab5 - - - - - - - G5 - Ab5 - C6 - - -",
    "F5 - - Ab5 - - C6 - Db6 - C6 - Ab5 - F5 -",
    "Eb6 - - C6 - - Bb5 - G5 - - - Bb5 - C6 -",
    "C6 - - Ab5 - - F5 - Eb5 - F5 - Ab5 - G5 -",
    "F5 - - - - - - - G5 - - - Bb5 - - -",
]
DROP_END = "Ab5 - - - - - - - - - - - . . . ."
VERSE = [
    "C5 - - - - - Eb5 - F5 - - - - - - -",
    "Ab5 - - - G5 - F5 - Eb5 - - - - - - -",
    "C5 - - - Eb5 - - - Ab5 - - - G5 - Eb5 -",
    "G5 - - - - - - - - - - - . . . .",
    "C5 - - - - - Eb5 - F5 - - - Ab5 - - -",
    "C6 - - - Bb5 - Ab5 - F5 - - - - - - -",
    "Eb5 - - - F5 - - - Ab5 - - - Bb5 - - -",
    "Bb5 - - - - - - - - - - - . . . .",
]
VERSE_CH = ["Fm9", "Dbmaj7", "Ab", "Eb/G"] * 2
DROP_CH = ["Dbmaj9", "Eb6", "Cm7", "Fm9", "Dbmaj9", "Eb6", "Fm7", "Bbm7 Eb"]


def future_stabs(prog, bar0, bar1, pattern, center=68, lfo=0.5, rise=0.0):
    out = []
    toks = [c for c in pattern if c not in " |"]
    beat = bar0 * BAR
    i = 0
    table = {"X": 1.0, "x": 0.85, "o": 0.65}
    while beat < bar1 * BAR - 1e-9:
        ch = toks[i % len(toks)]
        i += 1
        if ch == "-" and out:
            out[-1].dur += 0.25
        elif ch in table:
            notes = voicing(prog.at(beat), center, n=5)
            out.append(Ev(beat, 0.25, float(notes[-1]), table[ch], {"notes": notes, "lfo": lfo,
                                                                    "rise": rise if ch == "X" else 0.0}))
        beat += 0.25
    return out


def compose() -> Score:
    s = Score(META["id"], META["title"], 140.0, offset_samples=17640, bars=72, tail_s=3.5, fade_s=3.0)
    s.sections = [
        Section("intro", "intro", 0, 8, 0.4), Section("verse", "verse", 8, 16, 0.55),
        Section("build", "build", 16, 20, 0.72), Section("drop", "drop", 20, 36, 1.0),
        Section("break", "break", 36, 44, 0.42), Section("build2", "build", 44, 48, 0.75),
        Section("drop2", "drop", 48, 64, 1.0), Section("outro", "outro", 64, 72, 0.45),
    ]
    P = Prog()
    P.add(0, VERSE_CH)
    P.add(8, VERSE_CH)
    P.add(16, ["Dbmaj7", "Eb", "Fm7", "Eb/G"])
    P.add(20, DROP_CH * 2)
    P.add(36, VERSE_CH)
    P.add(44, ["Dbmaj7", "Eb", "Fm7", "Eb/G"])
    P.add(48, DROP_CH * 2)
    P.add(64, VERSE_CH[:4] + ["Dbmaj9", "Dbmaj9", "Abmaj7", "Abmaj7"])
    s.meta["prog"] = P

    # ---------------- drums ----------------
    kick = s.track("kick", I.Kick(f_start=190, f_end=50, decay=0.24, click=0.6, click_hz=3800, drive=2.0, sub=0.3),
                   role="kick", group="drums", level=-17.0, fx=[eq_fx(hp_hz=32.0)])
    kick.add(pattern_bars("X.......X.......", 4, 8, vel=0.75))
    kick.add(pattern_bars("X.........X.....", 8, 16, vel=0.85))
    kick.add(four_floor(16, 19))
    kick.add(pattern_bars("X.x.X.x.X.......", 19, 20))
    for b0, b1 in ((20, 36), (48, 64)):
        kick.add(pattern_bars("X.....x...x.....", b0, b1))
    kick.add([Ev(36 * BAR, 1, 0, 0.9)])
    kick.add(four_floor(44, 47))
    kick.add(pattern_bars("X.x.X.x.X.......", 47, 48))
    kick.add([Ev(64 * BAR, 1, 0, 0.9)])

    snare = s.track("snare", I.Snare(tone_hz=(190, 330), noise_decay=0.18, snap=0.7), role="snare", group="drums",
                    level=-20.0, sends={"rev": 0.3})
    for b0, b1 in ((20, 36), (48, 64)):
        snare.add(pattern_bars("........X.......", b0, b1))
    clap = s.track("clap", I.Clap(fc=1300, tail=0.2), role="clap", group="drums", level=-23.0, sends={"rev": 0.35})
    clap.add(pattern_bars("........x.......", 8, 16, vel=0.8))
    for b0, b1 in ((20, 36), (48, 64)):
        clap.add(pattern_bars("........X.......", b0, b1))
    for b in (27, 35, 55, 63):
        snare.add(drum_fill(b, "..........x.xXxX"))
    roll = s.track("roll", I.Snare(tone_amt=0.4, noise_decay=0.08, length=0.25), role="fx", group="drums",
                   level=-24.0, sends={"rev": 0.25})
    roll.add(snare_roll(16, 4, 0.25, 1.0, stop_beats=1.0))
    roll.add(snare_roll(44, 4, 0.25, 1.0, stop_beats=1.0))
    hat = s.track("hat", I.Hat(decay=0.028, base=380), role="hat", group="drums", level=-28.5, pan=0.2)
    hat.add(pattern_bars("x.x.x.x.x.x.x.x.", 8, 16, vel=0.6))
    for b0, b1 in ((20, 36), (48, 64)):
        hat.add(pattern_bars("x.x.x.x.x.x.xxx.x.x.x.x.x.xgxgxg", b0, b1))
    ohat = s.track("ohat", I.Hat(open_decay=0.25, base=380), role="ohat", group="drums", level=-28.0, pan=-0.2)
    for b0, b1 in ((20, 36), (48, 64)):
        ohat.add(pattern_bars("......x.......x.", b0, b1, open=True))
    crash = s.track("crash", I.Crash(decay=2.2), role="crash", group="drums", level=-28.0, sends={"rev": 0.2})
    crash.add([Ev(b * BAR, 4, 0, 1.0) for b in (8, 20, 28, 36, 48, 56, 64)])
    rcrash = s.track("revcrash", I.Crash(reverse=True), role="fx", group="drums", level=-28.0)
    rcrash.add([Ev(b * BAR - 2, 2, 0, 0.9) for b in (8, 20, 48)])
    riser = s.track("riser", I.Riser(saw=0.3, saw_from=48, saw_to=84), role="fx", level=-25.0, sends={"rev": 0.3})
    riser.add([Ev(16 * BAR, 4 * BAR - 1, 0, 1.0), Ev(44 * BAR, 4 * BAR - 1, 0, 1.0), Ev(6 * BAR, 2 * BAR, 0, 0.6)])
    impact = s.track("impact", I.Impact(f0=85, decay=1.2), role="fx", level=-23.0, sends={"rev": 0.25})
    impact.add([Ev(b * BAR, 4, 0, 1.0) for b in (20, 48)])
    sweep = s.track("sweep", I.Sweep(), role="fx", level=-29.0, sends={"rev": 0.3})
    sweep.add([Ev(36 * BAR, 2 * BAR, 0, 0.8)])

    # sidechain pump on every beat in the drops, on the kick elsewhere
    trig = {e.beat for e in kick.events}
    for b0, b1 in ((20, 36), (48, 64)):
        trig |= {float(b) for b in range(b0 * BAR, b1 * BAR)}
    s.sc_triggers = sorted(trig)

    # ---------------- bass ----------------
    sub = s.track("sub", I.SubBass(harm=0.2), role="bass", level=-22.0, sidechain=0.9, sc_release=0.6, chart=False,
                  fx=[eq_fx(hp_hz=32.0)])
    sub.add(roots(P, 8, 16, low=29, vel=0.7))
    sub.add(roots(P, 16, 20, low=29))
    for b0, b1 in ((20, 36), (48, 64)):
        sub.add(roots(P, b0, b1, low=29))
    growl = s.track("growl", I.ReeseBass(cutoff=700, drive=2.6, detune=18), role="bass", level=-22.5, sidechain=0.6,
                    sc_release=0.45)
    for b0, b1 in ((20, 36), (48, 64)):
        growl.add(bassline(P, b0, b1, "R - - . . . R - . . R - . . . .", low=41))

    # ---------------- harmony ----------------
    fut = s.track("future", X.FutureChord(cutoff=3000, detune=26, wobble_cents=22), role="chord", level=-19.5,
                  sidechain=0.85, sc_release=0.6, sends={"hall": 0.12}, fx=[width_fx(1.35), eq_fx(hp_hz=170.0)])
    for b0, b1 in ((20, 36), (48, 64)):
        fut.add(future_stabs(P, b0, b1, "X-----x-----X-x-X-----x-----x-o-", center=70, lfo=0.5, rise=2.0))
    fut.add(future_stabs(P, 16, 20, "x.x.x.x.x.x.x.x.", center=70, lfo=0.0))
    fut.add(future_stabs(P, 44, 48, "x.x.x.x.x.x.x.x.", center=70, lfo=0.0))
    build_f = auto_filter([(0, 20000), (16 * BAR, 500), (20 * BAR - 0.01, 9000), (20 * BAR, 20000), (44 * BAR, 500),
                           (48 * BAR - 0.01, 9000), (48 * BAR, 20000)], q=0.8)
    fut.fx.insert(0, build_f)
    padt = s.track("pad", I.WarmPad(cutoff=1500, a=1.0), role="pad", level=-27.0, sidechain=0.6, sends={"hall": 0.35},
                   fx=[width_fx(1.4), eq_fx(hp_hz=150.0)])
    padt.add(pad(P, 0, 20, center=62))
    padt.add(pad(P, 36, 48, center=62))
    padt.add(pad(P, 64, 72, center=62))
    piano = s.track("piano", I.EPiano(decay=2.2, index=1.2, tremolo=0.04, tine=0.12), role="chord", level=-22.0,
                    sends={"hall": 0.35, "dly": 0.08})
    piano.add(chord_hits(P, 0, 8, "x-------x-----x-", center=64, spread=0.02))
    piano.add(chord_hits(P, 8, 16, "x-----x---x-----", center=64, spread=0.015))
    piano.add(chord_hits(P, 36, 44, "x-------x-----x-", center=64, spread=0.02))
    piano.add(chord_hits(P, 64, 72, "x-------x-------", center=64, spread=0.025))
    bell = s.track("bell", I.Bell(ratio=3.0, index=1.4, decay=0.6, idx_decay=0.15), role="arp", level=-24.5,
                   sidechain=0.2, sends={"dly": 0.2, "hall": 0.15}, fx=[width_fx(1.4)])
    bell.add(arp(P, 8, 16, center=80, order=(0, 2, 1, 3, 2, 4, 3, 1), vel=0.55))
    bell.add(arp(P, 20, 36, center=84, order=(0, 2, 1, 3, 2, 4, 3, 5), vel=0.55))
    bell.add(arp(P, 48, 64, center=84, order=(0, 2, 1, 3, 2, 4, 3, 5), vel=0.55))
    for e in bell.events:
        e.p["pan"] = 0.35 if int(round(e.beat * 2)) % 2 else -0.35

    shimmer = s.track("shimmer", I.SynthPluck(cutoff=700, env_amt=2500, decay=0.12, wave="square", pw=0.35),
                      role="arp", level=-25.0, sends={"dly": 0.2, "hall": 0.2}, fx=[width_fx(1.4),
                      auto_filter([(0, 1200), (8 * BAR, 4500), (36 * BAR, 1800), (44 * BAR, 4500), (64 * BAR, 3500),
                                   (72 * BAR, 1200)], q=0.8)])
    for b0, b1 in ((0, 8), (36, 44), (64, 72)):
        shimmer.add(arp(P, b0, b1, center=75, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.55))
    for e in shimmer.events:
        e.p["pan"] = 0.3 if int(round(e.beat * 4)) % 2 else -0.3

    # ---------------- melody ----------------
    drop = lines(DROP + DROP[:7] + [DROP_END], 0)
    chops = s.track("chops", I.VoxChop(vib_cents=10), role="lead", level=-19.0, sidechain=0.25,
                    sends={"rev": 0.2, "dly": 0.15}, fx=[eq_fx(peaks=((2800.0, 2.0, 1.0),))])
    for i, e in enumerate(drop):
        e.p["vowel"] = "aoeia"[i % 5]
    chops.add(shift(drop, 20 * BAR))
    chops.add(shift(drop, 48 * BAR))
    teaser = s.track("teaser", I.VoxChop(vib_cents=10), role="lead", level=-23.0, sends={"rev": 0.35, "dly": 0.3},
                     fx=[auto_filter([(0, 600), (8 * BAR, 3500)], q=0.9)])
    teaser.add([Ev(e.beat + 4 * BAR, e.dur, e.pitch, e.vel * 0.8, dict(e.p)) for e in drop if e.beat < 4 * BAR])
    teaser.add([Ev(e.beat + 66 * BAR, e.dur, e.pitch, e.vel * 0.6, dict(e.p)) for e in drop if e.beat < 4 * BAR])
    lift = s.track("droplead", I.SuperSaw(voices=5, detune=18, cutoff=4500, a=0.004, d=0.2, s=0.8, r=0.15,
                                          center_mix=0.5), role="lead", level=-23.5, sidechain=0.3, chart=False,
                   sends={"rev": 0.15})
    lift.add([Ev(e.beat + 20 * BAR, e.dur, e.pitch + 12, e.vel * 0.8, {}) for e in drop])
    lift.add([Ev(e.beat + 48 * BAR, e.dur, e.pitch + 12, e.vel * 0.85, {}) for e in drop])
    lead = s.track("lead", I.Lead(cutoff=1800, env_amt=1500, square_amt=0.35, detune=6, vib_cents=14, a=0.02,
                                  glide_s=0.08), role="lead", level=-21.0, sends={"hall": 0.25, "dly": 0.2})
    vm = lines(VERSE, 0, vel=0.8)
    lead.add(shift(vm, 8 * BAR))
    lead.add(shift(vm, 36 * BAR))

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.4, "lp_hz": 4500.0, "to": {"hall": 0.2}, "level": -30.0},
        "rev": {"type": "reverb", "rt60": 1.8, "predelay": 0.02, "damp": 0.5, "level": -28.0, "seed": 61},
        "hall": {"type": "reverb", "rt60": 4.0, "predelay": 0.04, "damp": 0.55, "level": -28.0, "seed": 62},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.5, "attack": 0.006, "release": 0.12, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 2.0, "attack": 0.02, "release": 0.2, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.7, "attack": 0.025, "release": 0.22, "knee_db": 8},
        "tilt": {"low": (70.0, -2.0), "high": (7000.0, 2.5), "peaks": ((3000.0, 1.0, 0.8),)},
    }
    return s
