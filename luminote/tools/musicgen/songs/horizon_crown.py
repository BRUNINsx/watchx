"""Horizon Crown — orchestral / cinematic epic, 140 BPM, D minor -> E minor.

Strings ostinato (spiccato), horns and trumpets, wordless choir, taiko and timpani.
Form (bars): intro 0-4 · theme A 4-12 · theme A2 (tutti) 12-20 · lyrical B 20-28 · build 28-32 ·
             climax 32-48 · break (solo horn) 48-52 · build 52-56 · finale (+2, E minor) 56-68 · coda 68-72
"""
from lumisynth import instruments as I
from lumisynth import instruments_ext as X
from lumisynth.score import Score, Section
from lumisynth.theory import Ev, bass_note, voicing

from .common import BAR, Prog, arp, bassline, eq_fx, pad, pattern_bars, shift, snare_roll, transpose, width_fx
from .wave3 import drum_fill, lines, roots

META = {
    "id": "horizon-crown",
    "title": "Horizon Crown",
    "genre": "orchestral",
    "scene": "savanna-sunset",
    "palette": {"primary": "#FFB13C", "secondary": "#E0523C", "accent": "#7FD1FF"},
    "tags": ["orquestral", "épico", "taiko", "140 bpm"],
    "description": "Épico orquestral: cordas em ostinato, metais heroicos, coro sem palavras e tambores taiko. "
                   "Um sol gigante se pondo na savana enquanto a música sobe de tom no final.",
    "preview_bar": 32,
    "ogg_q": 4.0,
    "charts": {"easy": 4, "normal": 4, "hard": 4, "expert": 4, "master": 6},
    "chart_style": {"holds_scale": 1.5, "role_w": {"arp": 0.3}},
}

A = [
    "D5 - - - - - A4 - D5 - E5 - F5 - - -",
    "F5 - - - E5 - D5 - C5 - - - D5 - - -",
    "C5 - - - - - F4 - A4 - C5 - F5 - - -",
    "E5 - - - - - - - G5 - - - - - - -",
    "A5 - - - - - G5 - F5 - - - E5 - D5 -",
    "D5 - - - F5 - - - Bb5 - - - A5 - G5 -",
    "G5 - - - F5 - - - E5 - D5 - Bb4 - - -",
    "A4 - - - - - - - C#5 - - - E5 - - -",
]
A2_END = ["G5 - - - A5 - - - Bb5 - A5 - G5 - - -", "A5 - - - - - - - - - - - C#5 - E5 -"]
B = [
    "D6 - - - - - - - C6 - - - Bb5 - - -",
    "A5 - - - - - - - - - - - C6 - - -",
    "Bb5 - - - - - - - A5 - - - G5 - - -",
    "F5 - - - - - - - - - - - A5 - - -",
    "G5 - - - - - - - Bb5 - - - Eb6 - - -",
    "D6 - - - - - - - C6 - - - Bb5 - - -",
    "C6 - - - - - - - E5 - - - G5 - - -",
    "A5 - - - - - - - - - - - - - - -",
]
CLIMAX = [
    "D5 - - - F5 - - - A5 - - - D6 - - -",
    "D6 - - - C6 - Bb5 - F5 - - - - - - -",
    "C6 - - - A5 - F5 - C5 - F5 - A5 - C6 -",
    "E6 - - - - - - - D6 - C6 - G5 - - -",
    "D6 - - - Bb5 - G5 - D5 - G5 - Bb5 - D6 -",
    "F6 - - - - - - - E6 - D6 - A5 - - -",
    "G5 - - - Bb5 - - - Eb6 - - - D6 - C6 -",
]
CL_END1 = "C#6 - - - - - - - A5 - - - E5 - - -"
CL_END2 = "A5 - - - C#6 - - - E6 - - - A6 - - -"
BREAK = ["F5 - - - - - - - D5 - - - C5 - - -", "A4 - - - - - - - C5 - - - F5 - - -",
         "Bb4 - - - - - - - D5 - - - G5 - - -", "A4 - - - - - - - - - - - - - - -"]
FIN_END = ["G6 - - - - - - - E6 - - - C6 - - -", "D6 - - - - - - - F#6 - - - A6 - - -",
           "F#6 - - - - - - - D#6 - - - B5 - - -", "B5 - - - - - - - D#6 - - - F#6 - - -"]
CODA = ["E6 - - - - - - - - - - - B5 - - -", "E6 - - - - - - - - - - - - - - -"]

A_CH = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A"]
A2_CH = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A7"]
CL_CH = ["Dm", "Bb", "F", "C", "Gm", "Dm", "Eb", "A"]


def compose() -> Score:
    s = Score(META["id"], META["title"], 140.0, offset_samples=17640, bars=72, tail_s=4.0, fade_s=3.0)
    s.sections = [
        Section("intro", "intro", 0, 4, 0.5), Section("themeA", "verse", 4, 12, 0.65),
        Section("themeA2", "chorus", 12, 20, 0.82), Section("lyrical", "break", 20, 28, 0.5),
        Section("build", "build", 28, 32, 0.75), Section("climax", "chorus", 32, 48, 1.0),
        Section("break", "break", 48, 52, 0.35), Section("build2", "build", 52, 56, 0.75),
        Section("finale", "chorus", 56, 68, 1.0), Section("coda", "outro", 68, 72, 0.7),
    ]
    P = Prog()
    P.add(0, ["Dm", "Dm", "Bb", "A"])
    P.add(4, A_CH)
    P.add(12, A2_CH)
    P.add(20, ["Bb", "F/A", "Gm", "Dm/F", "Eb", "Bb/D", "C", "A"])
    P.add(28, ["Gm", "A", "Bb", "A"])
    P.add(32, CL_CH * 2)
    P.add(48, ["Bb", "F", "Gm", "A"])
    P.add(52, ["Gm", "A", "C", "B7"])
    P.add(56, CL_CH, tr=2)
    P.add(64, ["C", "D", "B7", "B7"])
    P.add(68, ["Em", "C", "Em", "Em"])
    s.meta["prog"] = P

    # ---------------- percussion ----------------
    taiko = s.track("taiko", X.Taiko(), role="kick", group="drums", level=-18.0, sends={"hall": 0.15},
                    fx=[eq_fx(hp_hz=32.0)])
    taiko.add(pattern_bars("X.......X.......", 0, 4, vel=0.8))
    taiko.add(pattern_bars("X.......X...x...", 4, 12, vel=0.85))
    taiko.add(pattern_bars("X.....x.X...x.x.", 12, 20))
    taiko.add(pattern_bars("X...............", 20, 28, vel=0.6))
    taiko.add(pattern_bars("X...X...X...X...", 28, 31))
    taiko.add(pattern_bars("X.x.X.x.XxxxXxXx", 31, 32))
    taiko.add(pattern_bars("X.....x.X...x.x.", 32, 48))
    taiko.add([Ev(48 * BAR, 1, 0, 0.9)])
    taiko.add(pattern_bars("X...X...X...X...", 52, 55))
    taiko.add(pattern_bars("X.x.X.x.XxxxXxXx", 55, 56))
    taiko.add(pattern_bars("X.....x.X...x.x.", 56, 68))
    taiko.add(pattern_bars("X.......X.......", 68, 70))
    taiko.add([Ev(70 * BAR, 1, 0, 1.0)])
    hi = s.track("taiko_hi", X.Taiko(f0=150, f_hit=230, tau=0.02, decay=0.18, slap=0.8, slap_hz=1200, length=0.6,
                                     seed=99), role="snare", group="drums", level=-22.5, pan=0.25, sends={"hall": 0.2})
    hi.add(pattern_bars("....x.......x...", 12, 20))
    for b0, b1 in ((32, 48), (56, 68)):
        hi.add(pattern_bars("....X..x....X.x.", b0, b1))
    for b in (19, 39, 47, 63, 67):
        hi.add(drum_fill(b, "........x.x.xxXX"))
    snare = s.track("snare", I.Snare(tone_hz=(230, 400), noise_decay=0.09, snap=0.4, tone_amt=0.4), role="fx",
                    group="drums", level=-25.0, sends={"hall": 0.25})
    snare.add(snare_roll(28, 4, 0.2, 1.0, stop_beats=0.5))
    snare.add(snare_roll(52, 4, 0.2, 1.0, stop_beats=0.5))
    timp = s.track("timpani", X.Timpani(), role="perc", group="drums", level=-21.0, sends={"hall": 0.2})
    for b0, b1 in ((4, 20), (32, 48), (56, 70)):
        for b, e, c in P.changes(b0 * BAR, b1 * BAR):
            timp.add([Ev(b, 1, float(bass_note(c, 36)), 0.9)])
    timp.add([Ev(70 * BAR, 2, 40.0, 1.0)])
    cym = s.track("cymbal", I.Crash(decay=2.6, hp_hz=2500), role="crash", group="drums", level=-29.0,
                  sends={"hall": 0.3})
    cym.add([Ev(b * BAR, 4, 0, 0.9) for b in (12, 32, 40, 56, 70)])
    rc = s.track("revcym", I.Crash(reverse=True), role="fx", group="drums", level=-29.0)
    rc.add([Ev(b * BAR - 2, 2, 0, 0.8) for b in (32, 56)])

    # ---------------- strings ----------------
    spic = X.Strings(voices=4, detune=9, cutoff=5500, a=0.006, d=0.1, s=0.35, r=0.07, vib_cents=4, cut_env=0.5,
                     bow=0.08)
    ost = s.track("ostinato", spic, role="arp", level=-21.0, sends={"hall": 0.15}, fx=[width_fx(1.2)])
    ost.add(arp(P, 0, 20, center=57, step=0.25, order=(0, 0, 1, 0, 2, 0, 1, 0), n=3, octave_span=1, gate=0.6))
    ost.add(arp(P, 28, 48, center=57, step=0.25, order=(0, 0, 1, 0, 2, 0, 1, 0), n=3, octave_span=1, gate=0.6))
    ost.add(arp(P, 52, 70, center=57, step=0.25, order=(0, 0, 1, 0, 2, 0, 1, 0), n=3, octave_span=1, gate=0.6))
    low = s.track("basses", X.Strings(voices=4, detune=7, cutoff=1600, a=0.03, d=0.2, s=0.8, r=0.2, vib_cents=5,
                                      hp_hz=35.0), role="bass", level=-21.5, sends={"hall": 0.1},
                fx=[eq_fx(low=(120.0, -2.0))])
    low.add(bassline(P, 0, 20, "R - . R R - . R R - . R R - R -", low=38, gate=0.8))
    low.add(roots(P, 20, 28, low=38, vel=0.7))
    low.add(bassline(P, 28, 48, "R - . R R - . R R - . R R - R -", low=38, gate=0.8))
    low.add(roots(P, 48, 52, low=38, vel=0.6))
    low.add(bassline(P, 52, 70, "R - . R R - . R R - . R R - R -", low=38, gate=0.8))
    low.add([Ev(70 * BAR, 6, 40.0, 1.0)])
    legato = s.track("strings", X.Strings(a=0.25, r=0.6, cutoff=6500), role="pad", level=-23.5, chart=False,
                     sends={"hall": 0.3}, fx=[width_fx(1.3), eq_fx(hp_hz=180.0)])
    legato.add(pad(P, 12, 20, center=67, n=3))
    legato.add(pad(P, 32, 48, center=69, n=3))
    legato.add(pad(P, 56, 72, center=69, n=3))
    melo = s.track("violins", X.Strings(voices=6, detune=8, a=0.09, r=0.45, cutoff=7500, vib_cents=14), role="lead",
                   level=-19.5, sends={"hall": 0.35})
    melo.add(lines(B, 20, vel=0.85))
    harp = s.track("harp", I.Pluck(decay=0.996, bright=0.5, body_hz=600), role="arp", level=-25.0, sends={"hall": 0.3},
                   fx=[width_fx(1.3)])
    harp.add(arp(P, 20, 28, center=67, step=0.5, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.7))
    harp.add(arp(P, 48, 52, center=67, step=0.5, order=(0, 1, 2, 3, 4, 3, 2, 1), vel=0.6))

    # ---------------- brass & choir ----------------
    horns = s.track("horns", X.Brass(voices=3, cutoff=400, env_amt=1800, swell=0.12, a=0.05, vib_cents=7, drive=1.4),
                    role="lead", level=-19.5, sends={"hall": 0.3})
    a1 = lines(A, 0, vel=0.85)
    a2 = lines(A[:6] + A2_END, 0, vel=0.9)
    horns.add([Ev(e.beat + 4 * BAR, e.dur, e.pitch - 12, e.vel, {}) for e in a1])
    horns.add([Ev(e.beat + 12 * BAR, e.dur, e.pitch - 12, e.vel, {}) for e in a2])
    horns.add(lines(BREAK, 48, vel=0.75, tr=-12))
    trp = s.track("trumpets", X.Brass(voices=3, cutoff=1000, env_amt=5200, swell=0.06, a=0.02, vib_cents=10, drive=2.0),
                  role="lead", level=-18.5, sends={"hall": 0.25})
    trp.add(shift(a2, 12 * BAR))
    cl1 = lines(CLIMAX + [CL_END1], 0, vel=0.92)
    cl2 = lines(CLIMAX + [CL_END2], 0, vel=0.95)
    trp.add(shift(cl1, 32 * BAR))
    trp.add(shift(cl2, 40 * BAR))
    trp.add(shift(transpose(cl1, 2), 56 * BAR))
    trp.add(lines(FIN_END, 64, vel=0.95))
    trp.add(lines(CODA, 68, vel=0.9))
    lowbr = s.track("trombones", X.Brass(voices=3, cutoff=350, env_amt=1500, swell=0.08, drive=1.6), role="chord",
                    level=-21.5, sends={"hall": 0.2})

    def brass_chords(b0, b1, pat, center=55):
        out = []
        toks = [c for c in pat if c not in " |"]
        for bar in range(b0, b1):
            i = 0
            while i < len(toks):
                ch = toks[i]
                if ch in "xX":
                    ln = 1
                    while i + ln < len(toks) and toks[i + ln] == "-":
                        ln += 1
                    b = bar * BAR + i * 0.25
                    notes = voicing(P.at(b), center, n=3)
                    out.append(Ev(b, ln * 0.25, float(notes[-1]), 1.0 if ch == "X" else 0.85, {"notes": notes}))
                    i += ln
                else:
                    i += 1
        return out
    for b0, b1 in ((32, 48), (56, 68)):
        lowbr.add(brass_chords(b0, b1, "X-----x-X-------"))
    lowbr.add(brass_chords(70, 71, "X---------------"))
    lowbr.events[-1].dur = 6.0
    glock = s.track("glock", I.Bell(ratio=3.5, index=1.2, decay=0.7, idx_decay=0.08), role="bell", level=-26.0,
                    sends={"hall": 0.3})
    glock.add([Ev(e.beat + 32 * BAR, e.dur, e.pitch + 12, e.vel * 0.8, {}) for e in cl1])
    glock.add([Ev(e.beat + 40 * BAR, e.dur, e.pitch + 12, e.vel * 0.8, {}) for e in cl2])
    glock.add([Ev(e.beat + 56 * BAR, e.dur, e.pitch + 14, e.vel * 0.8, {}) for e in cl1])
    shk = s.track("tambourine", I.Shaker(fc=8000, attack=0.004, decay=0.05), role="hat", group="drums", level=-29.0,
                  pan=0.3, sends={"hall": 0.15})
    for b0, b1 in ((12, 20), (32, 48), (56, 68)):
        shk.add(pattern_bars("x.o.x.o.x.o.x.o.", b0, b1))
    choir = s.track("choir", X.Choir(vowel="a"), role="pad", level=-23.5, chart=False, sends={"hall": 0.4},
                    fx=[width_fx(1.2)])
    choir.add(pad(P, 12, 20, center=64, n=4, vowel="o"))
    choir.add(pad(P, 32, 48, center=65, n=4))
    choir.add(pad(P, 56, 72, center=66, n=4))

    s.returns = {
        "rev": {"type": "reverb", "rt60": 1.6, "predelay": 0.02, "damp": 0.5, "level": -28.0, "seed": 81},
        "hall": {"type": "reverb", "rt60": 3.6, "predelay": 0.035, "damp": 0.6, "level": -23.0, "seed": 82},
    }
    s.master = {
        "drum_glue": {"threshold_rel": -9.0, "ratio": 2.0, "attack": 0.01, "release": 0.15, "knee_db": 6},
        "music_glue": {"threshold_rel": -11.0, "ratio": 1.8, "attack": 0.03, "release": 0.25, "knee_db": 8},
        "glue": {"threshold_rel": -8.0, "ratio": 1.6, "attack": 0.03, "release": 0.25, "knee_db": 8},
        "tilt": {"low": (80.0, -2.0), "high": (6000.0, 4.0), "peaks": ((2800.0, 2.0, 0.8),)},
    }
    return s
