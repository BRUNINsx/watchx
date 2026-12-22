"""Maré Dourada — Brazilian samba-pop, 128 BPM, A major.

Surdo, tamborim (teleco-teco), agogô, ganzá and caixa under a pop kick/clap; nylon guitar, Rhodes,
brass stabs; flute in the verses, brass + flute melody in the chorus.
Form (bars): intro 0-4 · verse 4-12 · pre 12-16 · chorus 16-24 · batucada break 24-28 · verse 2 28-36 ·
             chorus 36-44 · bridge 44-48 · last chorus + tag 48-60 · outro 60-64
"""
from lumisynth import instruments as I
from lumisynth import instruments_ext as X
from lumisynth.score import Score, Section
from lumisynth.theory import Ev, voicing

from .common import BAR, Prog, bassline, chord_hits, chorus_fx, eq_fx, pad, pattern_bars, shift, width_fx
from .wave3 import drum_fill, lines

META = {
    "id": "mare-dourada",
    "title": "Maré Dourada",
    "genre": "pop-br",
    "scene": "rio-bay",
    "palette": {"primary": "#FFC93C", "secondary": "#21D4A6", "accent": "#FF5E7E"},
    "tags": ["samba-pop", "pop brasileiro", "batucada", "128 bpm"],
    "description": "Samba-pop ensolarado: surdo, tamborim, agogô e ganzá, violão de náilon, Rhodes e metais. "
                   "Uma noite dourada na baía, com batucada no meio da festa.",
    "preview_bar": 16,
    "ogg_q": 4.0,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 4, "master": 4},
    "chart_style": {"role_w": {"perc": 0.3}},
}

VERSE = [
    ". . E5 - C#5 - E5 - . G#5 - - F#5 - E5 -",
    "C#5 - - - - - . . . A4 B4 C#5 - E5 - C#5",
    "D5 - - B4 - - D5 - F#5 - - E5 - D5 - -",
    "B4 - - - - - - - . . G#4 A4 B4 - D5 -",
    "E5 - - C#5 - - E5 - G#5 - - F#5 - E5 - -",
    "A#4 - - - C#5 - - - E5 - - - F#5 - - -",
    "F#5 - - D5 - - B4 - A4 - B4 - D5 - F#5 -",
    "E5 - - - - - - - D5 - - - B4 - - -",
]
PRE = [
    "F#5 - - E5 - - C#5 - A4 - - - C#5 - E5 -",
    "G#5 - - E5 - - C#5 - B4 - - - C#5 - E5 -",
    "F#5 - - D5 - - B4 - A4 - B4 - D5 - F#5 -",
    "G#5 - - - - - - - B5 - - - - - - -",
]
CHORUS = [
    "A5 - - F#5 - - A5 - . C#6 - - B5 - A5 -",
    "G#5 - - - E5 - - - . . B4 C#5 D5 - E5 -",
    "G#5 - - E5 - - G#5 - . B5 - - A5 - G#5 -",
    "A5 - - - F#5 - - - . . C#5 D5 E5 - F#5 -",
    "D6 - - B5 - - F#5 - A5 - - - B5 - D6 -",
    "C#6 - - - B5 - - - G#5 - - - E5 - - -",
    "E5 - - C#5 - - E5 - A5 - - - G#5 - A5 -",
    "G5 - - - - - - - . . E5 F#5 G5 - A5 -",
]
TAG = [
    "F#5 - - D5 - - B4 - D5 - - - F#5 - B5 -",
    "B5 - - - G#5 - - - E5 - - - D5 - - -",
    "C#5 - - - - - - - E5 - - - A5 - - -",
    "A5 - - - - - - - - - - - - - - -",
]
BRIDGE = [
    "F#5 - - - - - - - E5 - - - D5 - - -",
    "F5 - - - - - - - E5 - - - D5 - - -",
    "E5 - - - - - - - G#5 - - - B5 - - -",
    "A#5 - - - - - - - C#6 - - - - - - -",
]

VERSE_CH = ["Amaj7", "F#m7", "Bm7", "E7", "C#m7", "F#7", "Bm7", "E7sus4 E7"]
CHORUS_CH = ["Dmaj7", "E7", "C#m7", "F#m7", "Bm7", "E7", "Amaj7", "A7"]

TELECO = "x.xx.x.x.xx.x.x."  # tamborim, two bars of 2/4 folded into one 4/4 bar
AGOGO = "H.L.HH.L.L.H.L.."


def agogo(bar0, bar1, hi=86, lo=81, vel=0.8):
    out = []
    for bar in range(bar0, bar1):
        for i, ch in enumerate(AGOGO):
            if ch in "HL":
                out.append(Ev(bar * BAR + i * 0.25, 0.25, float(hi if ch == "H" else lo), vel * (1.0 if i % 4 == 0 else 0.8)))
    return out


def surdo(bar0, bar1, vel=1.0):
    out = []
    for bar in range(bar0, bar1):
        b = bar * BAR
        out += [Ev(b, 1, 0, 0.6 * vel, {"mute": True}), Ev(b + 1, 1, 0, 1.0 * vel),
                Ev(b + 2, 1, 0, 0.6 * vel, {"mute": True}), Ev(b + 3, 1, 0, 1.0 * vel),
                Ev(b + 3.5, 0.5, 0, 0.5 * vel, {"mute": True})]
    return out


def compose() -> Score:
    s = Score(META["id"], META["title"], 128.0, offset_samples=19845, bars=64, tail_s=3.0, fade_s=2.5)
    s.sections = [
        Section("intro", "intro", 0, 4, 0.6), Section("verse", "verse", 4, 12, 0.6),
        Section("pre", "pre", 12, 16, 0.72), Section("chorus", "chorus", 16, 24, 0.95),
        Section("batucada", "drop", 24, 28, 0.9), Section("verse2", "verse", 28, 36, 0.62),
        Section("chorus2", "chorus", 36, 44, 0.95), Section("bridge", "break", 44, 48, 0.5),
        Section("chorus3", "chorus", 48, 60, 1.0), Section("outro", "outro", 60, 64, 0.5),
    ]
    P = Prog()
    P.add(0, ["Amaj7", "F#m7", "Bm7", "E7"])
    P.add(4, VERSE_CH)
    P.add(12, ["Dmaj7", "C#m7", "Bm7", "E7"])
    P.add(16, CHORUS_CH)
    P.add(24, ["Amaj7", "F#m7", "Bm7", "E7"])
    P.add(28, VERSE_CH)
    P.add(36, CHORUS_CH)
    P.add(44, ["Dmaj7", "Dm6", "C#m7", "F#7"])
    P.add(48, CHORUS_CH + ["Bm7", "E7", "Amaj7", "A69"])
    P.add(60, ["Amaj7", "F#m7", "Bm7 E7", "Amaj7"])
    s.meta["prog"] = P
    full = ((4, 44), (48, 62))

    # ---------------- drums & percussion ----------------
    kick = s.track("kick", I.Kick(f_start=170, f_end=52, decay=0.2, click=0.6, click_hz=3500, drive=1.8), role="kick",
                   group="drums", level=-19.5, fx=[eq_fx(hp_hz=35.0)])
    kick.add(pattern_bars("X.......X.......", 2, 4, vel=0.8))
    kick.add(pattern_bars("X..x..x.X.......", 4, 12, vel=0.85))
    kick.add(pattern_bars("X..x..x.X..x..x.", 12, 24))
    kick.add(pattern_bars("X..x..x.X..x..x.", 28, 44))
    kick.add(pattern_bars("X.......X.......", 44, 48, vel=0.7))
    kick.add(pattern_bars("X..x..x.X..x..x.", 48, 60))
    kick.add(pattern_bars("X.......X.......", 60, 62, vel=0.8))
    kick.add([Ev(62 * BAR, 1, 0, 0.9)])
    clap = s.track("clap", I.Clap(fc=1500), role="clap", group="drums", level=-23.0, sends={"rev": 0.2})
    for b0, b1 in ((12, 24), (36, 44), (48, 60)):
        clap.add(pattern_bars("....X.......X...", b0, b1))
    surd = s.track("surdo", X.Surdo(f0=60), role="perc", group="drums", level=-22.0, sends={"rev": 0.1},
                 fx=[eq_fx(hp_hz=40.0)])
    surd.add(surdo(0, 4, 0.85))
    for b0, b1 in full:
        surd.add(surdo(b0, b1))
    tam = s.track("tamborim", X.Tamborim(), role="perc", group="drums", level=-25.0, pan=0.3, sends={"rev": 0.12})
    tam.add(pattern_bars(TELECO, 0, 4, vel=0.8))
    for b0, b1 in ((12, 28), (36, 44), (48, 60)):
        tam.add(pattern_bars(TELECO, b0, b1))
    tam.add(pattern_bars("xxxxXxxxxxxxXxxx", 27, 28))
    ago = s.track("agogo", I.Bell(ratio=1.41, index=1.2, decay=0.22, idx_decay=0.03, second=0.0, click=0.3),
                  role="perc", group="drums", level=-27.0, pan=-0.3, sends={"rev": 0.15})
    ago.add(agogo(0, 4, vel=0.7))
    for b0, b1 in ((4, 12), (28, 36)):
        ago.add(agogo(b0, b1, vel=0.6))
    ago.add(agogo(24, 28))
    ganza = s.track("ganza", I.Shaker(fc=6500, attack=0.008, decay=0.04), role="hat", group="drums", level=-26.5,
                    pan=0.15)
    ganza.add(pattern_bars("xgogxgogxgogxgog", 0, 62))
    caixa = s.track("caixa", I.Snare(tone_hz=(260, 420), noise_decay=0.07, snap=0.5, length=0.25), role="snare",
                    group="drums", level=-27.0, pan=-0.1, sends={"rev": 0.15})
    for b0, b1 in ((16, 24), (36, 44), (48, 60)):
        caixa.add(pattern_bars("g.gxg.gxg.gxg.gX", b0, b1))
    caixa.add(pattern_bars("xgxgXgxgxgxgXgxg", 24, 28))
    for b in (11, 15, 35, 47):
        caixa.add(drum_fill(b, "............xxXX"))
    crash = s.track("crash", I.Crash(decay=1.4), role="crash", group="drums", level=-29.0, sends={"rev": 0.15})
    crash.add([Ev(b * BAR, 4, 0, 0.9) for b in (4, 16, 24, 28, 36, 48, 56, 62)])
    whistle = s.track("apito", X.Flute(breath=0.02, chiff=0.1, vib_cents=4), role="fx", level=-28.0, chart=False,
                      sends={"rev": 0.2})
    whistle.add([Ev(23 * BAR + 2, 0.5, 98.0, 0.8), Ev(23 * BAR + 3, 0.25, 98.0, 0.8), Ev(23 * BAR + 3.5, 0.5, 98.0, 0.9)])

    # ---------------- bass ----------------
    bass = s.track("bass", I.FunkBass(cutoff=480, env_amt=1800, slap=0.25, sub=0.25, drive=1.4), role="bass",
                   level=-19.5, fx=[eq_fx(hp_hz=40.0, low=(90.0, -1.5))])
    bass.add(bassline(P, 2, 4, "R - . . . . R . R - . . . . 5 .", low=33, vel=0.7))
    bass.add(bassline(P, 4, 12, "R - . R . . 5 . R - . R . . 5 .", low=33, vel=0.75))
    bass.add(bassline(P, 12, 28, "R - . R . . 5 . R - . R . 5 O .", low=33))
    bass.add(bassline(P, 28, 36, "R - . R . . 5 . R - . R . . 5 .", low=33, vel=0.75))
    bass.add(bassline(P, 36, 44, "R - . R . . 5 . R - . R . 5 O .", low=33))
    bass.add(bassline(P, 44, 48, "R - - - - - - - 5 - - - - - - -", low=33, vel=0.65))
    bass.add(bassline(P, 48, 60, "R - . R . . 5 . R - . R . 5 O .", low=33))
    bass.add(bassline(P, 60, 62, "R - . . . . 5 . R - . . . . 5 .", low=33, vel=0.7))
    bass.add([Ev(62 * BAR, 4, 45.0, 0.8, {"gate": 1.0})])

    # ---------------- harmony ----------------
    gtr = s.track("violao", I.Pluck(decay=0.993, bright=0.4, exc_lp=4500, body_hz=220, length=0.9), role="chord",
                  level=-22.0, pan=-0.2, sends={"rev": 0.15})
    gtr.add(chord_hits(P, 0, 62, "x..x..x...x..x..", center=60, n=4, spread=0.008))
    gtr.add(chord_hits(P, 62, 63, "x---------------", center=60, n=4, spread=0.03))
    rhodes = s.track("rhodes", I.EPiano(decay=1.5, index=1.5, tremolo=0.25, trem_hz=4.5), role="chord", level=-24.0,
                     pan=0.2, sends={"rev": 0.2}, fx=[chorus_fx(0.5, 2.0, 9.0, 0.3)])
    for b0, b1 in ((12, 24), (36, 48), (48, 60)):
        rhodes.add(chord_hits(P, b0, b1, "x-----x---x-----", center=65, n=4, spread=0.01))
    rhodes.add(chord_hits(P, 44, 48, "x-------x-------", center=65, n=4, spread=0.02))
    brass = s.track("metais", X.Brass(cutoff=700, env_amt=3200, swell=0.04, a=0.01, drive=2.0), role="chord",
                    level=-21.5, sends={"rev": 0.2})

    def brass_stabs(b0, b1, pat, center=70):
        out = []
        toks = [c for c in pat if c not in " |"]
        for bar in range(b0, b1):
            for i, ch in enumerate(toks):
                if ch in "xX":
                    b = bar * BAR + i * 0.25
                    out.append(Ev(b, 0.5, 0.0, 1.0 if ch == "X" else 0.85, {"notes": voicing(P.at(b), center, n=3)}))
        return out
    brass.add(brass_stabs(24, 28, "X..x..x...X..x.."))
    for b0, b1 in ((16, 24), (36, 44), (48, 56)):
        brass.add(brass_stabs(b0, b1, "............X.x."))
    for e in brass.events:
        e.pitch = float(e.p["notes"][-1])
    padt = s.track("pad", I.WarmPad(cutoff=1400), role="pad", level=-31.0, chart=False, sends={"hall": 0.3},
                   fx=[width_fx(1.3), eq_fx(hp_hz=200.0)])
    padt.add(pad(P, 44, 48, center=62))
    padt.add(pad(P, 16, 24, center=64, vel=0.7))
    padt.add(pad(P, 48, 60, center=64, vel=0.7))

    # ---------------- melody ----------------
    flute = s.track("flauta", X.Flute(), role="lead", level=-20.0, sends={"rev": 0.25, "dly": 0.12})
    flute.add(lines(VERSE, 4, vel=0.85))
    flute.add(lines(PRE, 12, vel=0.85))
    flute.add(lines(VERSE, 28, vel=0.85))
    flute.add(lines(BRIDGE, 44, vel=0.8))
    flute.add(lines(TAG, 56, vel=0.85, tr=12))
    lead = s.track("trompete", X.Brass(voices=2, detune=4, cutoff=900, env_amt=3600, swell=0.05, a=0.015,
                                       vib_cents=12, scoop=0.4), role="lead", level=-19.0, sends={"rev": 0.2, "dly": 0.1})
    ch = lines(CHORUS, 0, vel=0.9)
    for b in (16, 36, 48):
        lead.add(shift(ch, b * BAR))
    lead.add(lines(TAG, 56, vel=0.9))
    dbl = s.track("flauta_oct", X.Flute(breath=0.05), role="lead", level=-25.0, chart=False, sends={"rev": 0.3})
    for b in (16, 36, 48):
        dbl.add([Ev(e.beat + b * BAR, e.dur, e.pitch + 12, e.vel * 0.8, {}) for e in ch])
    intro = s.track("intro_flauta", X.Flute(), role="lead", level=-22.0, sends={"rev": 0.3, "dly": 0.2})
    intro.add([Ev(e.beat + 1 * BAR, e.dur, e.pitch, e.vel * 0.8, {}) for e in ch if e.beat < 3 * BAR])
    intro.add([Ev(e.beat + 60 * BAR, e.dur, e.pitch, e.vel * 0.7, {}) for e in ch if e.beat < 2 * BAR])

    s.returns = {
        "dly": {"type": "delay", "beats": 0.75, "feedback": 0.3, "lp_hz": 4500.0, "to": {"rev": 0.2}, "level": -31.0},
        "rev": {"type": "reverb", "rt60": 1.4, "predelay": 0.015, "damp": 0.5, "level": -28.0, "seed": 71},
        "hall": {"type": "reverb", "rt60": 2.8, "predelay": 0.03, "damp": 0.55, "level": -31.0, "seed": 72},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.2, "attack": 0.008, "release": 0.12, "knee_db": 6},
        "music_glue": {"threshold_rel": -10.0, "ratio": 1.8, "attack": 0.02, "release": 0.2, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.6, "attack": 0.03, "release": 0.25, "knee_db": 8},
        "tilt": {"low": (70.0, -2.5), "high": (6500.0, 3.5), "peaks": ((2500.0, 1.2, 0.8),)},
    }
    return s
