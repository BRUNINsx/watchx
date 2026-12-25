"""Tema do menu, "Laudo Técnico": samba-funk em sol maior, 100 BPM, 16 compassos
(38,4 s). Assobio e marimba levam a melodia; cavaquinho, baixo, surdo, pandeiro,
tamborim, agogô e cuíca acompanham. Composição própria."""
from band_kit import *

CHORDS = ["G6", "E7", "Am7", "D7", "G6", "E7", "Am7/D7", "G6", "C7M", "C#o", "G6", "E7", "Am7", "D7", "G6", "D7"]
VOICES = {   # cavaquinho, região aguda
    "G6": ["D4", "G4", "B4", "E5"], "E7": ["D4", "G#4", "B4", "E5"], "Am7": ["E4", "G4", "C5", "E5"], "D7": ["D4", "F#4", "C5", "E5"],
    "C7M": ["E4", "G4", "B4", "E5"], "C#o": ["E4", "G4", "A#4", "E5"],
}
ROOTS = {"G6": ("G2", "D2"), "E7": ("E2", "B2"), "Am7": ("A2", "E2"), "D7": ("D2", "A2"), "C7M": ("C2", "G2"), "C#o": ("C#2", "G2")}
# (passo, duração, nota) por compasso
TUNE = [
    [(2, 2, "B4"), (4, 2, "D5"), (6, 3, "G5"), (9, 2, "E5"), (11, 3, "D5"), (14, 2, "B4")],
    [(0, 3, "B4"), (3, 3, "G#4"), (6, 2, "B4"), (8, 4, "D5"), (12, 2, "C5"), (14, 2, "B4")],
    [(0, 3, "C5"), (3, 3, "E5"), (6, 4, "A5"), (10, 2, "G5"), (12, 2, "E5"), (14, 2, "C5")],
    [(0, 3, "F#5"), (3, 3, "E5"), (6, 6, "D5"), (14, 2, "A4")],
    [(2, 2, "B4"), (4, 2, "D5"), (6, 3, "G5"), (9, 2, "A5"), (11, 3, "B5"), (14, 2, "G5")],
    [(0, 3, "G#5"), (3, 3, "E5"), (6, 2, "D5"), (8, 4, "B4"), (12, 2, "C5"), (14, 2, "D5")],
    [(0, 3, "E5"), (3, 3, "C5"), (6, 2, "A4"), (8, 3, "F#5"), (11, 3, "E5"), (14, 2, "D5")],
    [(0, 6, "G5"), (8, 1, "D5"), (9, 1, "E5"), (10, 5, "G5")],
    [(0, 4, "E5"), (4, 2, "G5"), (6, 5, "B5"), (12, 2, "A5"), (14, 2, "G5")],
    [(0, 4, "E5"), (4, 2, "G5"), (6, 5, "A#5"), (12, 2, "G5"), (14, 2, "E5")],
    [(0, 4, "D5"), (4, 2, "G5"), (6, 6, "B5"), (12, 2, "A5"), (14, 2, "G5")],
    [(0, 4, "G#5"), (4, 2, "B5"), (6, 5, "D6"), (12, 2, "B5"), (14, 2, "G#5")],
    [(0, 3, "A5"), (3, 3, "C6"), (6, 2, "A5"), (8, 4, "E5"), (12, 2, "G5"), (14, 2, "E5")],
    [(0, 3, "F#5"), (3, 3, "A5"), (6, 2, "F#5"), (8, 4, "D5"), (12, 2, "E5"), (14, 2, "F#5")],
    [(0, 3, "G5"), (3, 3, "D5"), (6, 2, "B4"), (8, 5, "G4")],
    [(8, 2, "D5"), (10, 2, "E5"), (12, 2, "F#5"), (14, 2, "A5")],
]
CAVACO = [0, 3, 6, 8, 11, 14]                      # partido-alto
TELECOTECO = [0, 2, 4, 5, 7, 9, 11, 12, 14]
AGOGO = [(0, 1), (3, 1), (6, 0), (8, 0), (10, 1), (12, 0), (14, 0)]


def chord_at(bar, step):
    parts = CHORDS[bar].split("/")
    return parts[-1] if step >= 8 else parts[0]


def build():
    seed(2024)
    tr = Track(100, 16, swing=.12)
    st = tr.step
    for bar in range(16):
        section_b = 8 <= bar < 14
        stop = bar == 14                             # breque: a banda para, sobra o baixo
        fill = bar == 15
        # Percussão
        for beat in range(4):
            strong = beat % 2 == 1
            if not (stop and beat > 1):
                tr.add("surdo", surdo(64 if strong else 82, .5 if strong else .22, .19 if strong else .06), tr.at(bar, beat * 4), 1.0 if strong else .5)
            if bar >= 4 and not stop and beat in (0, 2):
                tr.add("kick", kick(56, .8), tr.at(bar, beat * 4), .8)
        for s in range(16):
            if stop and s > 5:
                break
            w = tr.at(bar, s)
            if s % 8 in (0, 3):
                tr.add("pandeiro", pandeiro_thumb(), w, .9, -.25)
            elif s % 4 == 2 and s % 8 != 2:
                tr.add("pandeiro", pandeiro_slap(), w, .75, -.25)
            else:
                tr.add("pandeiro", jingles(.07), w, .34 if s % 2 else .5, -.25)
            tr.add("shaker", shaker(.055), w, 1.0 if s % 4 == 2 else .55, .45)
        if bar >= 2 and not stop:
            for s in TELECOTECO:
                tr.add("tamborim", tamborim(), tr.at(bar, s), .95 if s in (0, 5, 9, 12) else .6, .35)
        if section_b:
            for s, high in AGOGO:
                tr.add("agogo", agogo(high), tr.at(bar, s), .8, -.55)
        if fill:
            for s in range(8, 16):
                tr.add("tamborim", tamborim(), tr.at(bar, s), .5 + .06 * (s - 8), .35)
            for s, a, b, d in ((0, 420, 900, .16), (2, 900, 520, .14), (4, 420, 1050, .24), (8, 600, 1000, .13), (10, 600, 1180, .13), (12, 1200, 420, .34)):
                tr.add("cuica", cuica(a, b, d), tr.at(bar, s), 1, .2)
        if bar in (3, 7, 11):
            for s, a, b, d in ((8, 430, 820, .15), (11, 860, 480, .20)):
                tr.add("cuica", cuica(a, b, d), tr.at(bar, s), .75, .2)
        # Baixo: tônica e quinta com antecipação
        for s, dur, which in ((0, 3, 0), (3, 4.4, 1), (8, 3, 0), (11, 4.2, 1)):
            if fill and s >= 8:
                continue
            root = ROOTS[chord_at(bar, s)][which]
            tr.add("baixo", bass(hz(root), dur * st), tr.at(bar, s), 1.0 if which == 0 else .82)
        if fill:
            for s, note in ((8, "D2"), (10, "E2"), (12, "F#2"), (14, "A2")):
                tr.add("baixo", bass(hz(note), 1.8 * st), tr.at(bar, s), 1)
        # Cavaquinho
        for k, s in enumerate(CAVACO):
            if stop and s > 3:
                break
            down = k % 2 == 0
            notes = VOICES[chord_at(bar, s)]
            long = s in (3, 11)
            for j, note in enumerate(notes if down else notes[::-1]):
                x = pluck(hz(note), (.42 if long else .16), .62, .9935 if long else .982, ((420, .5), (900, .4)))
                tr.add("cavaco", x, tr.at(bar, s) + j * .008, .85 if down else .65, -.35, .001)
        # Melodia: assobio na parte A, marimba reforça; na B invertem
        prev = None
        for s, dur, note in TUNE[bar]:
            f = hz(note)
            tr.add("assobio", whistle(prev or f * .94, f * 1.0, dur * st * .96, prev is not None), tr.at(bar, s), .55 if section_b else 1.0, .08)
            tr.add("marimba", marimba(f, .5, .7), tr.at(bar, s), 1.0 if section_b else .45, .25)
            if section_b and dur >= 4:
                # Segunda voz uma terça ou quarta abaixo, dentro do acorde.
                low = max((hz(n) for n in VOICES[chord_at(bar, s)] if hz(n) < f * .93), default=f / 2)
                tr.add("marimba", marimba(low, .5, .6), tr.at(bar, s), .6, .4)
            prev = f
    y = tr.mixdown(
        dict(surdo=.21, kick=.09, pandeiro=.10, shaker=.040, tamborim=.10, agogo=.055, cuica=.075, baixo=.165, cavaco=.12, assobio=.088, marimba=.10),
        dict(tamborim=.5, agogo=.7, cuica=.7, cavaco=.35, assobio=.8, marimba=.6, pandeiro=.2, surdo=.08))
    save_ogg("musica_menu", finish(y, -13.5, loop=True, ceiling=-1.6), 5)
