"""Peças do veículo que se ouvem uma vez: partida, morrer, marcha, freio a ar,
seta, limpador, portas, avisos do painel, buzinada curta, ré."""
import numpy as np
from dsp import *
from engines import SPECS, engine_loop
from loops import horn


def whoosh(s, lo, hi, at=.4, curve=1.6):
    env = points(s, [(0, 0), (s * at, 1), (s, 0)], curve)
    return norm(bp(noise(s, .3), lo, hi, 1)) * env


def latch(f=900, g=1.0):
    return mix((click(.004, 1200, 8000), .8 * g), (modal([f, f * 1.7, f * 2.9], [.014, .01, .006], [1, .7, .5], .06), .8 * g))


def cranking(s, rate, f0, weight):
    """Motor de arranque: engrenagem girando e segurando a cada compressão."""
    n = n_(s)
    t = np.arange(n) / SR
    push = .5 + .5 * np.sin(2 * np.pi * rate * t - np.pi / 2)
    f = f0 * (1 - .16 * push) * points(s, [(0, .55), (.09, 1), (s, 1.05)])
    ph = 2 * np.pi * np.cumsum(f) / SR
    whine = np.sin(ph) + .6 * np.sin(2 * ph + 1) + .4 * np.sin(3 * ph) + .22 * np.sin(5 * ph)
    chug = norm(lp(noise(s, .8), 520)) * push ** 2
    grit = norm(bp(noise(s), 1500, 6000)) * (.25 + .4 * push)
    return norm(whine) * .55 + chug * weight + grit * .22


def start(family, s, rate, f0, weight, after=1.1):
    """Arranque que pega: o laço de marcha lenta entra subindo e assenta."""
    spec = SPECS[family]
    crank = cranking(s, rate, f0, weight) * points(s, [(0, 0), (.02, 1), (s - .06, 1), (s, 0)])
    idle = norm(engine_loop(spec, spec["rpms"][1], .5, 1))
    idle = np.tile(idle, int(np.ceil(n_(after) / len(idle))) + 1)
    # Sobe até ~1900 rpm no estouro e cai para a lenta: reamostra com passo variável.
    low = spec["rpms"][0] / spec["rpms"][1]
    step = points(after, [(0, low * .7), (.14, .95), (.45, low * 1.25), (after, low)])
    pos = np.cumsum(step) % len(idle)
    flare = np.interp(pos, np.arange(len(idle)), idle) * points(after, [(0, 0), (.06, 1), (.4, .75), (after - .45, .55), (after, 0)])
    y = mix((latch(700), .5), (crank, .8, .02), (flare, 1.0, s - .10))
    return room(norm(y), .15, .08)


def stall(i):
    """Morreu: três trancos cada vez mais lentos e o silêncio."""
    y = np.zeros(n_(1.0))
    at = 0.0
    for gap, g in ((.10, 1), (.14, .95), (.19, .8), (0, .45)):
        knock = mix((sweep(110, 42, .16, .5) * decay(.16, .04), 1.2), (norm(bp(noise(.09, .5), 180, 1600)) * decay(.09, .02, .001), .8),
                    (norm(plate(230 * rng.uniform(.9, 1.1), 10, .16, .035, .7, .5)), .35)) * g
        a = n_(at)
        y[a:a + len(knock)] += knock[: len(y) - a]
        at += gap
    return room(drive(norm(y), 1.4), .15, .1)


def spin_down(i):
    """Chave desligada: giro caindo, sem tranco."""
    s = .8
    f = points(s, [(0, 62), (.25, 40), (s, 12)])
    buzz = norm(np.maximum(tone(f), 0) ** 3 - .2)
    air = norm(lp(noise(s, .8), 900))
    return (buzz * .8 + air * .4) * points(s, [(0, 0), (.02, .8), (.3, .6), (s, 0)])


def grind(i):
    """Marcha arranhada: dentes batendo rápido, com o tom caindo."""
    s = rng.uniform(.42, .55)
    f = points(s, [(0, rng.uniform(150, 185)), (s, 95)])
    teeth = np.maximum(tone(f), 0) ** 6
    metal = norm(circ(noise(s) * teeth, resonances([(780, 60, 1), (1430, 90, 1), (2350, 140, .9), (3900, 260, .5)], .10)))
    y = drive(metal * 1.6, 2.0) * points(s, [(0, 0), (.015, 1), (s * .7, .8), (s, 0)])
    return room(mix((norm(y), 1), (latch(420), .6, s - .05)), .12, .1)


def shift(i):
    return room(mix((latch(rng.uniform(380, 460)), .9), (sweep(150, 80, .07) * decay(.07, .018), .9, .01), (latch(620), .45, .055)), .08, .08)


def moto_shift(i):
    return room(mix((modal([610 * rng.uniform(.95, 1.05), 1130, 2300], [.02, .012, .007], [1, .7, .4], .1), 1), (sweep(190, 100, .05) * decay(.05, .013), 1), (click(.003, 1500, 7000), .5)), .08, .08)


def air_brake(i):
    """Alívio do freio a ar: pressão saindo e a válvula fechando."""
    s = rng.uniform(.85, 1.15)
    hiss = norm(bp(noise(s), 1500, 9500, 1)) * points(s, [(0, 0), (.012, 1), (.16, .75), (s, 0)], 1.7)
    low = norm(bp(noise(s, .6), 300, 1200, 1)) * points(s, [(0, 0), (.02, 1), (.2, .3), (s, 0)], 1.8)
    return room(mix((hiss, 1), (low, .4), (latch(520), .5), (latch(700), .35, s - .10)), .2, .1, 8000)


def wiper(i):
    """Uma passada: motorzinho, borracha e a batida na ponta."""
    s = .62
    motor = tone(np.full(n_(s), 118.0)) * .3 + tone(np.full(n_(s), 236.0)) * .2
    rub = norm(bp(noise(s, .4), 500, 3600)) * (1 + .5 * np.sin(2 * np.pi * 38 * t_(s)))
    env = points(s, [(0, 0), (.08, 1), (s - .1, .9), (s, 0)])
    thud = sweep(160, 85, .07) * decay(.07, .018)
    return room(mix(((motor + rub * .55) * env, .7), (thud, .9, s - .09)), .1, .08)


def door_close(i):
    y = mix((sweep(170, 62, .2, .5) * decay(.2, .045), 1.2), (norm(plate(210, 14, .35, .06, .7, .5, bend=6)), .6),
            (norm(bp(noise(.08), 250, 4200)) * decay(.08, .014, .0004), .8), (latch(760), .6, .028))
    return room(norm(y), .18, .14)


def door_open(i):
    return room(mix((latch(980), 1), (latch(700), .7, .045), (whoosh(.25, 300, 1800, .4), .30, .05)), .12, .1)


def belt(i):
    slide = whoosh(.34, 900, 5000, .6, 1.2) * (1 + .5 * np.sign(np.sin(2 * np.pi * 70 * t_(.34))))
    return room(mix((slide, .25), (latch(1250), 1, .33), (latch(1700), .5, .345)), .08, .06)


def helmet(i):
    return room(mix((whoosh(.3, 250, 1800, .5), .7), (latch(880), .9, .34), (latch(1100), .7, .43)), .08, .06)


def stand(i):
    spring = modal([430, 905, 1580, 2600], [.10, .07, .05, .03], [1, .8, .6, .4], .4, 5)
    return room(mix((latch(560), .8), (norm(spring), .6, .04), (sweep(210, 110, .06) * decay(.06, .015), .7, .04)), .1, .08)


def handbrake(i):
    """Alavanca do freio de mão: cinco dentes da catraca."""
    return room(mix(*[(latch(820 + 40 * k), .55 + .1 * k, .045 * k + rng.uniform(0, .006)) for k in range(5)]), .08, .08)


def relay(f, g):
    return mix((click(.003, 1300, 7000), .7 * g), (modal([f, f * 2.3], [.007, .004], [1, .5], .04), .9 * g), (sweep(300, 180, .02) * decay(.02, .005), .4))


def ding(f, s=.9, tau=.26):
    return modal([f, f * 2.0, f * 3.01], [tau, tau * .5, tau * .3], [1, .30, .12], s)


def reverse_beep(i):
    s = .42
    y = sum(np.sin(2 * np.pi * 1180 * k * t_(s)) / k for k in (1, 3, 5))
    return room(y * points(s, [(0, 0), (.008, 1), (s - .012, 1), (s, 0)]), .3, .12)


def ped_beep(i):
    """Semáforo sonoro: toque curto de madeira, fácil de localizar."""
    return modal([980, 1960, 2950], [.030, .016, .010], [1, .35, .2], .14)


def toot(freqs, s, bright, rough):
    y = horn(freqs, bright, rough)[:n_(s)] * points(s, [(0, 0), (.012, 1), (s - .05, .95), (s, 0)])
    return room(y, .3, .16)


def build():
    jobs = [
        ("partida_carro", lambda i: start("flex", .75 + .2 * i, 9.5, 205, .9), 2, -17, .35), ("partida_moto", lambda i: start("moto160", .45 + .12 * i, 13, 330, .5), 2, -18, .3),
        ("partida_pesado", lambda i: start("caminhao", 1.0, 6.5, 140, 1.2, 1.4), 1, -15.5, .5), ("motor_morre", stall, 2, -16, .6), ("motor_desliga", spin_down, 1, -21, .5),
        ("arranhar", grind, 3, -15, 0), ("engate", shift, 3, -21, .3), ("engate_moto", moto_shift, 3, -19, .2), ("freio_ar", air_brake, 3, -18, 0),
        ("limpador", wiper, 2, -25, .3), ("porta_abre", door_open, 1, -20, 0), ("porta_fecha", door_close, 2, -16.5, .45), ("cinto", belt, 1, -20, 0),
        ("capacete", helmet, 1, -20, 0), ("cavalete", stand, 1, -19, 0), ("freio_mao", handbrake, 1, -21, 0),
        ("seta_tique", lambda i: relay(1450, 1), 1, -25, 0), ("seta_taque", lambda i: relay(1050, .9), 1, -26, 0),
        ("aviso_cinto", lambda i: ding(1046), 1, -23, 0), ("aviso_porta", lambda i: mix((ding(784, .7), 1), (ding(659, .8), .9, .17)), 1, -23, 0),
        ("bipe_re", reverse_beep, 1, -19, 0), ("semaforo_pedestre", ped_beep, 1, -22, 0),
        ("buzinada_carro", lambda i: toot([415, 523], .34 + .2 * i, .55, .10), 2, -15, 0), ("buzinada_moto", lambda i: toot([466], .28, .35, .16), 1, -17, 0),
        ("buzinada_pesado", lambda i: toot([185, 233, 277], .75, .35, .06), 1, -13.5, .3),
    ]
    for k, (name, make, count, level, tilt) in enumerate(jobs):
        seed(900 + k)
        takes(name, count, level, (lambda i: phone(make(i), tilt)) if tilt else make)
