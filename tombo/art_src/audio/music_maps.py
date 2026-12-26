"""Uma faixa por mapa novo, composições próprias:
  sertao       "Poeira e Carroceria": baião, 116 BPM, lá mixolídio com quarta aumentada
  arena        "Ferro-Velho F.C.": rock de arquibancada, 140 BPM, mi menor
  serra_gelada "Sorvete na Testa": valsinha-pop de sinos em compasso 4, 92 BPM, ré maior"""
from band_kit import *
from interface import bell


# --- Instrumentos -------------------------------------------------------------

def sanfona(f, s, bright=1.0):
    """Palheta dupla batendo (musette) com fole que incha."""
    t = t_(s)
    y = np.zeros(len(t))
    for det, g in ((-.0035, .8), (0, 1), (.0042, .8)):
        ph = 2 * np.pi * f * (1 + det) * t + rng.uniform(0, 6.28)
        for k in range(1, 15):
            if f * k > 9000:
                break
            y += g * np.sin(k * ph) / k ** (1.15 / bright) * (.55 if k % 2 == 0 else 1)
    a = min(.022, s * .2)
    return norm(y) * points(s, [(0, 0), (a, .85), (s * .5, 1), (max(s - .035, a + .001), .8), (s, 0)])


def zabumba(low):
    if low:
        return mix((sweep(112, 58, .34, .3) * decay(.34, .11, .002), 1), (norm(bp(noise(.05), 150, 1800)) * decay(.05, .009), .3))
    return mix((norm(bp(noise(.07), 700, 5200)) * decay(.07, .012, .0004), .8), (modal([240, 385, 610], [.03, .02, .012], [1, .6, .4], .1, 8), .6))


def triangle(open_):
    f = [2480, 4320, 6150, 8240, 10900]
    tau = .16 if open_ else .022
    return modal(f, [tau, tau * .9, tau * .75, tau * .6, tau * .5], [.5, 1, .8, .5, .35], .42 if open_ else .08)


def pifano(f, s, start=None):
    """Flauta de taboca: seno com sopro e portamento curto."""
    t = t_(s)
    fr = f + ((start or f * .97) - f) * np.exp(-t / .02)
    fr = fr * (1 + .008 * np.sin(2 * np.pi * 5.6 * t) * np.clip(t / .18, 0, 1))
    y = tone(fr) + .30 * tone(2 * fr) + .10 * tone(3 * fr)
    air = norm(bp(noise(s), min(f * 1.2, 6000), min(f * 4, 12000), 1))
    return (y + air * .16) * points(s, [(0, 0), (min(.018, s * .3), 1), (s * .7, .8), (s, 0)])


def guitar(notes, s, mute=False, gain=9.0):
    """Guitarra: cordas somadas, distorção e caixa de som."""
    x = sum(pluck(hz(n) * d, s, .75, .985 if mute else .9985) for n in notes for d in (1.0, 1.003))
    n = len(x)
    y = drive(norm(hp(x, 90)) * (np.exp(-t_(s)[:n] / .06) if mute else 1.0), gain)
    y = lp(peak(hp(y, 110), 1900, 5, .8), 4300, 3)
    return y * points(s, [(0, 0), (.002, 1), (max(s - .03, .004), .85), (s, 0)])[:n]


def snare(g=1.0):
    return mix((modal([188, 292, 410], [.06, .04, .02], [1, .6, .4], .2, 10), .7), (norm(bp(noise(.2), 900, 8500)) * decay(.2, .05, .0004), .8 * g))


def hat(open_=False):
    s = .22 if open_ else .05
    return norm(hp(noise(s), 6500)) * decay(s, .07 if open_ else .012, .0003)


def crash():
    s = 1.4
    return norm(hp(noise(s), 3200) * .8 + plate(410, 26, s, .7, .5, .2, .1)) * decay(s, .35, .001)


def pad(notes, s):
    """Cordas macias para o frio."""
    t = t_(s)
    y = sum(np.sin(2 * np.pi * hz(n) * d * t + rng.uniform(0, 6)) + .35 * np.sin(4 * np.pi * hz(n) * d * t) for n in notes for d in (.998, 1.0025))
    return norm(y) * points(s, [(0, 0), (s * .25, 1), (s * .75, .9), (s, 0)])


# --- Sertão -------------------------------------------------------------------

BAIAO = [
    [(0, 2, "A4"), (2, 1, "C#5"), (3, 3, "E5"), (6, 2, "G5"), (8, 2, "F#5"), (10, 2, "E5"), (12, 1, "D#5"), (13, 3, "E5")],
    [(0, 2, "E5"), (2, 1, "G5"), (3, 3, "F#5"), (6, 2, "E5"), (8, 1, "D#5"), (9, 1, "C#5"), (10, 2, "B4"), (12, 4, "A4")],
    [(0, 2, "A4"), (2, 1, "C#5"), (3, 3, "E5"), (6, 2, "G5"), (8, 2, "A5"), (10, 2, "G5"), (12, 2, "F#5"), (14, 2, "E5")],
    [(0, 1, "D#5"), (1, 1, "E5"), (2, 1, "D#5"), (3, 3, "C#5"), (6, 2, "B4"), (8, 6, "A4")],
]
BAIAO_B = [
    [(0, 3, "D5"), (3, 3, "F#5"), (6, 2, "A5"), (8, 3, "G5"), (11, 2, "F#5"), (13, 3, "D5")],
    [(0, 3, "C#5"), (3, 3, "E5"), (6, 2, "A5"), (8, 3, "G5"), (11, 2, "E5"), (13, 3, "C#5")],
    [(0, 3, "B4"), (3, 3, "D5"), (6, 2, "G5"), (8, 3, "F#5"), (11, 2, "D5"), (13, 3, "B4")],
    [(0, 2, "A4"), (2, 2, "B4"), (4, 2, "C#5"), (6, 2, "D#5"), (8, 2, "E5"), (10, 2, "F#5"), (12, 4, "G5")],
]
CH_A = [("A2", ["A3", "C#4", "E4", "G4"]), ("A2", ["A3", "C#4", "E4", "G4"]), ("G2", ["G3", "B3", "D4", "F#4"]), ("A2", ["A3", "C#4", "E4", "G4"])]
CH_B = [("D2", ["A3", "D4", "F#4"]), ("A2", ["A3", "C#4", "E4", "G4"]), ("G2", ["G3", "B3", "D4"]), ("A2", ["A3", "C#4", "E4", "G4"])]


def below(f, chord):
    """Segunda voz: a nota do acorde logo abaixo da melodia."""
    return max(hz(n) * o for n in chord for o in (.5, 1, 2, 4) if hz(n) * o < f * .93)


def sertao():
    seed(3100)
    tr = Track(116, 16, .06)
    st = tr.step
    for bar in range(16):
        part = bar // 4
        b = part == 2
        root, chord = (CH_B if b else CH_A)[bar % 4]
        for s in range(16):
            w = tr.at(bar, s)
            tr.add("triangulo", triangle(s % 4 == 2), w, 1.0 if s % 4 == 2 else (.5 if s % 2 == 0 else .32), .4)
        for s, low, g in ((0, 1, 1), (3, 1, .9), (4, 0, .6), (6, 0, .9), (8, 1, 1), (11, 1, .9), (12, 0, .6), (14, 0, .9)):
            tr.add("zabumba", zabumba(low), tr.at(bar, s), g, -.1)
        for s, d, up in ((0, 2.6, 1), (3, 3.2, 1), (6, 1.6, 1.5), (8, 2.6, 1), (11, 3.2, 1), (14, 1.6, 1.5)):
            tr.add("baixo", bass(hz(root) * up, d * st), tr.at(bar, s), 1 if up == 1 else .8)
        # Fole: contratempo curto; na parte B, acorde comprido.
        for s in ((2, 6, 10, 14) if not b else (0, 8)):
            for n in chord:
                tr.add("fole", sanfona(hz(n), (1.4 if not b else 7.2) * st, .8), tr.at(bar, s), .8, -.35)
        tune = (BAIAO_B if b else BAIAO)[bar % 4]
        prev = None
        for s, d, n in tune:
            f = hz(n)
            if part in (0, 2, 3):
                tr.add("sanfona", sanfona(f, d * st * .94, 1.05), tr.at(bar, s), 1, .12)
            if part in (1, 3):
                tr.add("pifano", pifano(f * 2, d * st * .92, prev), tr.at(bar, s), 1 if part == 1 else .55, -.2)
                if part == 1 and d >= 2:
                    tr.add("pifano", pifano(below(f * 2, chord), d * st * .92), tr.at(bar, s), .5, .3)
            prev = f * 2
        if bar % 4 == 3:
            for i, s in enumerate((12, 13, 14, 15)):
                tr.add("zabumba", zabumba(0), tr.at(bar, s), .5 + .15 * i, -.1)
    y = tr.mixdown(dict(triangulo=.030, zabumba=.25, baixo=.165, fole=.060, sanfona=.115, pifano=.090),
                   dict(triangulo=.3, zabumba=.12, fole=.4, sanfona=.4, pifano=.7), .5, .26, 1.2)
    save_ogg("musica_sertao", finish(y, -14.5, loop=True, ceiling=-1.8), 4)


# --- Arena --------------------------------------------------------------------

RIFF_ROCK = [
    [(0, 1, "E"), (1, 1, "e"), (2, 1, "e"), (3, 2, "G"), (5, 1, "e"), (6, 2, "A"), (8, 1, "E"), (9, 1, "e"), (10, 1, "e"), (11, 2, "A#"), (13, 3, "A")],
    [(0, 1, "E"), (1, 1, "e"), (2, 1, "e"), (3, 2, "G"), (5, 1, "e"), (6, 2, "A"), (8, 3, "G"), (11, 2, "D"), (13, 3, "E")],
]
POWER = {"E": ["E2", "B2", "E3"], "e": ["E2", "B2"], "G": ["G2", "D3", "G3"], "A": ["A2", "E3", "A3"], "A#": ["A#2", "F3", "A#3"], "D": ["D3", "A3", "D4"],
         "C": ["C3", "G3", "C4"], "B": ["B2", "F#3", "B3"]}
LEAD = [
    [(0, 3, "B4"), (3, 3, "E5"), (6, 2, "G5"), (8, 4, "F#5"), (12, 2, "E5"), (14, 2, "D5")],
    [(0, 3, "E5"), (3, 3, "D5"), (6, 2, "B4"), (8, 6, "G4"), (14, 2, "A4")],
    [(0, 3, "B4"), (3, 3, "E5"), (6, 2, "G5"), (8, 4, "A5"), (12, 2, "G5"), (14, 2, "E5")],
    [(0, 2, "F#5"), (2, 2, "G5"), (4, 2, "F#5"), (6, 2, "D#5"), (8, 8, "B4")],
]


def arena():
    seed(3200)
    tr = Track(140, 16)
    st = tr.step
    for bar in range(16):
        part = bar // 4
        chorus = part in (1, 3)
        last = bar % 4 == 3
        kicks = (0, 3, 8, 10) if not chorus else (0, 6, 8, 11)
        for s in kicks:
            tr.add("kick", kick(54, 1.2), tr.at(bar, s), 1, 0, .001)
        for s in (4, 12):
            tr.add("caixa", snare(), tr.at(bar, s), 1, .05, .001)
        for s in range(0, 16, 2):
            tr.add("hat", hat(s == 14 and not last), tr.at(bar, s), 1 if s % 4 == 0 else .6, .4)
        if bar % 4 == 0:
            tr.add("prato", crash(), tr.at(bar, 0), 1, -.4)
        if part >= 2 and not chorus or bar >= 14:
            # Bateria de escola respondendo por cima.
            for s in (0, 2, 3, 5, 6, 8, 10, 11, 13, 14):
                tr.add("tamborim", tamborim(), tr.at(bar, s), .9 if s in (0, 6, 11) else .6, -.5)
        if last:
            for i, s in enumerate((10, 11, 12, 13, 14, 15)):
                tr.add("caixa", snare(.6), tr.at(bar, s), .45 + .1 * i, -.1 + .06 * i, .001)
        if chorus:
            seq = [("E", 0, 8), ("G", 8, 8)] if bar % 4 == 0 else [("D", 0, 8), ("A", 8, 8)] if bar % 4 == 1 else [("C", 0, 8), ("G", 8, 8)] if bar % 4 == 2 else [("B", 0, 10), ("B", 10, 6)]
            for name, s, d in seq:
                x = guitar(POWER[name], d * st)
                tr.add("guitarra", x, tr.at(bar, s), 1, -.55)
                tr.add("guitarra", x, tr.at(bar, s) + .013, .9, .55)
                for k in range(0, d, 2):
                    tr.add("baixo", bass(hz(POWER[name][0]) / (1 if hz(POWER[name][0]) < 105 else 2), 1.8 * st, .9), tr.at(bar, s + k), 1)
            prev = None
            for s, d, n in LEAD[bar % 4]:
                f = hz(n)
                tr.add("assobio", whistle(prev or f * .95, f, d * st * .95, prev is not None), tr.at(bar, s), 1, .1)
                tr.add("assobio", whistle(prev or f * .95, f / 2, d * st * .95, False), tr.at(bar, s), .5, -.2)
                prev = f
        else:
            for s, d, name in RIFF_ROCK[bar % 2]:
                mute = name == "e"
                x = guitar(POWER[name], d * st * (1 if mute else 1.05), mute)
                tr.add("guitarra", x, tr.at(bar, s), .72 if mute else 1, -.5, .001)
                if part >= 2 or bar % 4 >= 2:
                    tr.add("guitarra", x, tr.at(bar, s) + .011, .7 if mute else .95, .5, .001)
                r = hz(POWER[name][0])
                tr.add("baixo", bass(r if r < 125 else r / 2, d * st * .95, .9), tr.at(bar, s), 1, 0, .001)
            if bar % 4 == 3:
                for s in (0, 2):
                    tr.add("apito", norm(tone(np.full(n_(.11), 2850.0) * (1 + .05 * np.sin(2 * np.pi * 42 * t_(.11))))) * points(.11, [(0, 0), (.01, 1), (.1, .8), (.11, 0)]), tr.at(bar, s), 1, .3)
    y = tr.mixdown(dict(kick=.29, caixa=.215, hat=.035, prato=.045, tamborim=.055, guitarra=.092, baixo=.15, assobio=.11, apito=.03),
                   dict(caixa=.25, prato=.3, guitarra=.16, assobio=.8, tamborim=.5, apito=.8), .5, .26, 1.35)
    save_ogg("musica_arena", finish(y, -14.0, loop=True, ceiling=-1.8), 4)


# --- Serra gelada --------------------------------------------------------------

SNOW_CH = [("D3", ["F#4", "A4", "D5"]), ("B2", ["F#4", "B4", "D5"]), ("G2", ["G4", "B4", "D5"]), ("A2", ["E4", "A4", "C#5"]),
           ("D3", ["F#4", "A4", "D5"]), ("F#2", ["F#4", "A#4", "C#5"]), ("G2", ["G4", "B4", "D5"]), ("A2", ["G4", "A4", "C#5"])]
SNOW_TUNE = [
    [(0, 3, "A5"), (3, 1, "B5"), (4, 4, "D6"), (8, 3, "C#6"), (11, 1, "B5"), (12, 4, "A5")],
    [(0, 3, "F#5"), (3, 1, "A5"), (4, 6, "B5"), (12, 2, "A5"), (14, 2, "F#5")],
    [(0, 3, "G5"), (3, 1, "A5"), (4, 4, "B5"), (8, 3, "A5"), (11, 1, "G5"), (12, 4, "D5")],
    [(0, 6, "E5"), (8, 2, "F#5"), (10, 2, "G5"), (12, 4, "A5")],
    [(0, 3, "A5"), (3, 1, "B5"), (4, 4, "D6"), (8, 3, "F#6"), (11, 1, "E6"), (12, 4, "D6")],
    [(0, 3, "C#6"), (3, 1, "D6"), (4, 6, "C#6"), (12, 2, "A#5"), (14, 2, "F#5")],
    [(0, 3, "B5"), (3, 1, "A5"), (4, 4, "G5"), (8, 3, "B5"), (11, 1, "C#6"), (12, 4, "D6")],
    [(0, 4, "C#6"), (4, 4, "A5"), (8, 6, "D6")],
]


def serra():
    seed(3300)
    tr = Track(92, 16, .10)
    st = tr.step
    for bar in range(16):
        second = bar >= 8
        root, chord = SNOW_CH[bar % 8]
        tr.add("cordas", pad([n[:-1] + str(int(n[-1]) - 1) for n in chord], 15.5 * st), tr.at(bar, 0), 1, 0)
        for s, d, g in ((0, 5, 1), (6, 2, .7), (8, 5, .9), (14, 2, .7)):
            tr.add("baixo", bass(hz(root) * (1.5 if s == 14 else 1), d * st, .25), tr.at(bar, s), g)
        # Guizo de trenó no tempo, com resposta fraca.
        for s in range(0, 16, 2):
            tr.add("guizo", jingles(.12), tr.at(bar, s), 1 if s % 4 == 0 else .45, .35)
        for k, s in enumerate((0, 2, 3, 6, 8, 10, 11, 14)):
            n = chord[(0, 1, 2, 1, 0, 2, 1, 2)[k]]
            tr.add("dedilhado", pluck(hz(n), 3.2 * st, .45, .9955, ((330, .4), (760, .3))), tr.at(bar, s), .9 if s % 8 == 0 else .65, -.4)
        if bar >= 4:
            tr.add("kick", kick(50, .5), tr.at(bar, 0), 1)
            tr.add("kick", kick(50, .4), tr.at(bar, 10), .7)
            for s in (4, 12):
                tr.add("vassoura", norm(bp(noise(.16), 1500, 8000)) * points(.16, [(0, 0), (.02, 1), (.16, 0)], 1.5), tr.at(bar, s), 1, .15)
        prev = None
        for s, d, n in SNOW_TUNE[bar % 8]:
            f = hz(n)
            tr.add("sino", bell(f, max(d * st * 1.6, .5)), tr.at(bar, s), .8 if second else 1, .25)
            if second:
                tr.add("assobio", whistle(prev or f / 2 * .96, f / 2, d * st * .97, prev is not None), tr.at(bar, s), 1, -.15)
            else:
                tr.add("marimba", marimba(f / 2, .5, .3), tr.at(bar, s), .8, -.1)
            prev = f / 2
        if bar % 4 == 3:
            for i in range(6):
                tr.add("sino", bell(hz(chord[i % 3]) * (2 if i < 3 else 4), .6), tr.at(bar, 13) + i * st * .33, .25, -.3 + .12 * i)
    y = tr.mixdown(dict(cordas=.055, baixo=.13, guizo=.028, dedilhado=.10, kick=.10, vassoura=.026, sino=.105, marimba=.08, assobio=.075),
                   dict(cordas=.5, dedilhado=.4, sino=.9, marimba=.6, assobio=.9, guizo=.4, vassoura=.3), .8, .34, 1.1)
    save_ogg("musica_serra", finish(y, -15.5, loop=True, ceiling=-1.8), 4)


def build():
    sertao()
    arena()
    serra()
