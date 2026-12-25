"""Faixa de dança, "Ensaio de Impacto": baile funk a 130 BPM em lá menor, 16
compassos (29,5 s). Tamborzão ("tum, tchá-tchá, tum-tum, tchá"), grave afinado,
flauta de brinquedo e gritinhos sintéticos. Composição própria."""
from band_kit import *
from body import voice

KICK = [0, 8, 10]
TCHA = [3, 6, 12]
TOMS = [(2, 0), (5, 1), (11, 2), (14, 1), (15, 0)]
BASS = ["A1", "A1", "F1", "G1"]
RIFF = [
    [(0, 2, "A5"), (3, 2, "A5"), (6, 2, "C6"), (8, 2, "B5"), (10, 2, "A5"), (12, 3, "E5")],
    [(0, 2, "A5"), (3, 2, "A5"), (6, 2, "C6"), (8, 2, "D6"), (10, 2, "C6"), (12, 3, "B5")],
    [(0, 2, "A5"), (3, 2, "C6"), (6, 2, "F6"), (8, 2, "E6"), (10, 2, "C6"), (12, 3, "A5")],
    [(0, 2, "B5"), (3, 2, "B5"), (6, 2, "D6"), (8, 1, "B5"), (9, 1, "D6"), (10, 2, "B5"), (12, 3, "G5")],
]


def tcha():
    skin = modal([330, 520, 890], [.045, .028, .016], [1, .7, .5], .18, 8)
    return mix((skin, .9), (clap(), .65), (norm(bp(noise(.09), 1200, 7000)) * decay(.09, .018, .0003), .5))


def tom(k):
    f = [168, 226, 287][k]
    return modal([f, f * 1.6, f * 2.4], [.07, .04, .02], [1, .5, .3], .22, 10)


def sub(f, s):
    t = t_(s)
    ph = 2 * np.pi * f * (t + .02 * (1 - np.exp(-t / .02)))
    return drive(np.sin(ph), 2.4) * points(s, [(0, 0), (.004, 1), (s * .6, .8), (s, 0)])


def flute(f, s):
    """Flautinha: triangular com sopro e ataque para cima."""
    t = t_(s)
    fr = f * (1 - .05 * np.exp(-t / .018)) * (1 + .006 * np.sin(2 * np.pi * 6 * t))
    y = tone(fr) - .11 * tone(3 * fr) + .16 * tone(2 * fr) + .04 * tone(5 * fr)
    return (y + norm(bp(rng.normal(size=len(t)), f, min(f * 2.2, 11000), 1)) * .12) * points(s, [(0, 0), (.012, 1), (s * .7, .7), (s, 0)])


def stab(notes, s=.16):
    t = t_(s)
    y = sum(2 * ((hz(n) * d * t) % 1) - 1 for n in notes for d in (.997, 1.004))
    return lp_env(y, 5200 * np.exp(-t / .07) + 500, .1) * decay(s, .06, .002)


def build():
    seed(77)
    tr = Track(130, 16)
    st = tr.step
    hey = [norm(voice([(0, 330), (.05, 390), (.2, 300)], [(0, "e"), (.2, "e")], .3, (6, 0))), norm(voice([(0, 260), (.04, 300), (.16, 250)], [(0, "a"), (.16, "a")], .3, (6, 0)))]
    for bar in range(16):
        part = bar // 4
        last = bar % 4 == 3
        for s in KICK:
            tr.add("kick", kick(50, 1.1), tr.at(bar, s), 1, 0, .001)
        for s in TCHA:
            tr.add("tcha", tcha(), tr.at(bar, s), 1.0 if s == 12 else .82, .05, .001)
        for s, k in TOMS:
            tr.add("tom", tom(k), tr.at(bar, s), .8, [-.4, .1, .45][k], .002)
        for s in range(0, 16, 2 if part == 0 else 1):
            tr.add("shaker", shaker(.045), tr.at(bar, s), 1.0 if s % 4 == 2 else .45, .35)
        root = hz(BASS[bar % 4])
        for s, d in ((0, 2.6), (3, 2), (6, 1.6), (8, 1.7), (10, 3.4)):
            tr.add("sub", sub(root * (2 if s == 6 else 1), d * st), tr.at(bar, s), 1, 0, 0)
        if part >= 1:
            for s, d, n in RIFF[bar % 4]:
                tr.add("flauta", flute(hz(n), d * st), tr.at(bar, s), 1, -.1)
                if part == 3:
                    tr.add("marimba", marimba(hz(n) / 2, .35, .9), tr.at(bar, s), .8, .3)
        if part in (0, 2):
            chord = [["A3", "C4", "E4"], ["A3", "C4", "E4"], ["F3", "A3", "C4"], ["G3", "B3", "D4"]][bar % 4]
            for s in (3, 6, 12):
                tr.add("stab", stab(chord), tr.at(bar, s), 1, -.3)
        if part >= 2 or bar == 3:
            for s, k in (((4, 0), (14, 1)) if not last else ((0, 0), (4, 0), (8, 0), (12, 1), (14, 1))):
                tr.add("voz", hey[k], tr.at(bar, s), 1, .25 * (-1 if k else 1))
        if last:
            for i, s in enumerate(np.arange(12, 16, .5)):
                tr.add("tom", tom(i % 3), tr.at(bar, 0) + s * st, .5 + .06 * i, -.3 + .08 * i, .001)
        if bar in (7, 15):
            up = norm(hp(noise(4 * st * 2), 1800)) * np.linspace(0, 1, n_(4 * st * 2)) ** 2
            tr.add("sobe", up, tr.at(bar, 8), 1)
    y = tr.mixdown(
        dict(kick=.28, tcha=.20, tom=.10, shaker=.045, sub=.18, flauta=.125, marimba=.08, stab=.10, voz=.10, sobe=.04),
        dict(tcha=.25, tom=.35, flauta=.6, marimba=.5, stab=.4, voz=.5), .45, .28, 1.4)
    save_ogg("musica_danca", finish(y, -12.5, loop=True, ceiling=-2.0), 5)
