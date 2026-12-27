"""Sons de interface. Paleta única: marimba de madeira + apito de laboratório,
tudo em sol maior."""
import numpy as np
from dsp import *

NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def hz(name):
    return 440.0 * 2 ** ((NOTE[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


def marimba(f, s=.4, hard=.5):
    y = modal([f, f * 3.93, f * 9.2], [.16 * (440 / f) ** .5, .045, .015], [1, .28 * (1 + hard), .12 * hard], s)
    return y + np.pad(click(.003, 900, 6000) * .18 * hard, (0, n_(s) - n_(.007)))


def bell(f, s=.7):
    return modal([f, f * 2.0, f * 2.76, f * 5.4], [.28, .18, .10, .04], [1, .35, .3, .15], s)


def tap(i):
    return mix((marimba(hz("G5") * [1, 1.06, .94][i % 3], .10, .8), .6), (click(.003, 1200, 5000), .5), (sweep(420, 240, .03) * decay(.03, .008), .4))


def seq(notes, voice, gap, s=.45):
    return mix(*[(voice(hz(n), s), g, k * gap) for k, (n, g) in enumerate(notes)])


def star(i):
    """Meta cumprida: três alturas."""
    n = [["D6", "G6"], ["G6", "B6"], ["B6", "D7"]][i % 3]
    spark = grains(.5, 70, .14, lambda a: modal([rng.uniform(5000, 9500)], [.02], [1], .08) * a)
    return mix((bell(hz(n[0])), .6), (bell(hz(n[1]), .9), .9, .07), (spark, .25, .07), (sweep(300, 900, .07) * decay(.07, .03, .01), .25))


def win(i):
    y = seq([("G4", .8), ("B4", .8), ("D5", .8), ("G5", 1)], lambda f, s: marimba(f, s, .9), .095, .6)
    chord = mix(*[(bell(hz(n), 1.3), .5) for n in ("G5", "B5", "D6")])
    hit = mix((sweep(150, 70, .2) * decay(.2, .05), .9), (norm(hp(noise(.5), 5000)) * decay(.5, .11), .16))
    return mix((y, .9), (chord, .55, .38), (hit, 1, .38), (seq([("B5", .6), ("D6", .7), ("G6", .9)], marimba, .07, .5), .6, .50))


def lose(i):
    """Quatro notas murchando, a última escorrega."""
    s = .7
    slide = tone(points(s, [(0, hz("D4")), (.12, hz("D4")), (s, hz("A3"))]) * (1 + .02 * np.sin(2 * np.pi * 6 * t_(s))))
    slide = (slide + .4 * tone(points(s, [(0, hz("D5")), (.12, hz("D5")), (s, hz("A4"))]))) * points(s, [(0, 0), (.02, 1), (s, 0)])
    return mix((seq([("G4", 1), ("F#4", .95), ("F4", .9)], marimba, .17, .4), 1), (slide, .55, .51))


def pen(i):
    """Infração anotada: dois riscos de caneta e um toque seco, sem susto."""
    scratch = lambda s: norm(bp(noise(s, .2), 1400, 6500, 1)) * points(s, [(0, 0), (s * .3, 1), (s, 0)], 1.2)
    return mix((scratch(.09), .55), (scratch(.12), .6, .12), (marimba(hz("E4"), .45, .8), .8, .25), (marimba(hz("D#4"), .45, .8), .55, .25))


def page(i):
    return norm(bp(noise(.22, .3), 700, 6000, 1)) * points(.22, [(0, 0), (.06, .5), (.12, 1), (.22, 0)], 1.6)


def build():
    jobs = [
        ("ui_toque", tap, 3, -23), ("ui_confirma", lambda i: seq([("G5", .8), ("D6", 1)], marimba, .06, .35), 1, -20),
        ("ui_volta", lambda i: seq([("D5", .9), ("G4", .8)], marimba, .06, .3), 1, -22),
        ("ui_erro", lambda i: seq([("C#5", 1), ("C5", 1)], lambda f, s: drive(marimba(f, s, 1) + .3 * tone(np.full(n_(s), f * 1.5)) * decay(s, .05), 1.6), .09, .25), 1, -19),
        ("ui_chave", lambda i: marimba(hz("B5"), .12, .9), 1, -23), ("ui_pagina", page, 2, -25),
        ("ui_meta", star, 3, -19), ("ui_infracao", pen, 1, -18), ("ui_aprovado", win, 1, -16.5), ("ui_reprovado", lose, 1, -18.5),
    ]
    for k, (name, make, count, level) in enumerate(jobs):
        seed(1100 + k)
        takes(name, count, level, lambda i: room(make(i), .16, .07, 7000))
