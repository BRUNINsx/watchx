"""Motores: trem de explosões por cilindro excitando o escapamento.
Cada laço tem um número inteiro de ciclos e tudo é filtrado de forma circular,
então a emenda é exata. Por timbre: marcha lenta + faixas de giro, cada uma com
acelerador ("on") e sem ("off")."""
import numpy as np
from dsp import *

RATE = 32000
# giro das faixas; fases de ignição no ciclo de 720° (0..1); ganho por cilindro
SPECS = {
    "compacto": dict(
        rpms=[850, 1900, 3400, 5400], redline=6400, fire=[0, .25, .5, .75], amp=[1, .86, .97, .8],
        pipe=[(96, 40, 1.0), (240, 90, .9), (430, 140, .8), (760, 260, .75), (1350, 520, .55), (2400, 900, .3)],
        pulse=.0016, sat=1.6, tick=.10, hiss=.10, whine=.05, sub=.5),
    "esportivo": dict(
        # V8 de virabrequim cruzado: as bancadas disparam em par, daí o ronco irregular.
        rpms=[900, 2300, 4400, 7000], redline=8000, fire=[0, .125, .25, .375, .5, .625, .75, .875], amp=[1, .55, .95, .8, .5, 1, .62, .9],
        pipe=[(74, 34, 1.3), (165, 60, 1.1), (330, 130, 1.0), (620, 220, .85), (1150, 420, .8), (2100, 800, .6), (3600, 1400, .35)],
        pulse=.0011, sat=2.6, tick=.03, hiss=.14, whine=.10, sub=.8),
    "diesel": dict(
        rpms=[680, 1250, 1950, 2900], redline=3400, fire=[0, 1 / 6, 2 / 6, .5, 4 / 6, 5 / 6], amp=[1, .8, .93, .75, .97, .84],
        pipe=[(62, 30, 1.5), (128, 50, 1.2), (250, 100, .9), (520, 200, .6), (1000, 420, .4), (2600, 900, .35)],
        pulse=.0024, sat=1.9, tick=.55, hiss=.16, whine=.12, sub=1.0),
}


def engine_loop(spec, rpm, load, idx):
    cycle = 120.0 / rpm                    # 2 voltas
    cycles = max(int(np.ceil(1.35 / cycle)), 6)
    n = int(round(cycles * cycle * SR))
    period = n / cycles
    t = np.arange(n) / SR
    pulses = np.zeros(n)
    knocks = np.zeros(n)
    order = len(spec["fire"])
    # Irregularidade: forte em marcha lenta, quase nada em giro alto.
    wobble = [0.10, 0.045, 0.025, 0.015][idx]
    for c in range(cycles):
        for k in range(order):
            pos = (c + spec["fire"][k]) * period + rng.normal(0, wobble * period / order * 0.25)
            a = spec["amp"][k] * (1 + rng.normal(0, wobble))
            i = int(pos) % n
            m = min(int(period / order * 1.6), n)
            tt = np.arange(m) / SR
            tau = spec["pulse"] * (0.7 + 0.6 * load)
            p = (np.exp(-tt / tau) - np.exp(-tt / (tau * 0.18))) - 0.42 * np.exp(-((tt - tau * 5) / (tau * 2.6)) ** 2)
            pulses[(i + np.arange(m)) % n] += p * a
            if spec["tick"] > 0:
                q = min(n_(0.006), n)
                kn = rng.normal(size=q) * np.exp(-np.arange(q) / SR / 0.0011)
                knocks[(i + np.arange(q)) % n] += kn * a * rng.uniform(.6, 1)
    body = circ(pulses, resonances(spec["pipe"], 0.10))
    cut = (1300 + 6000 * load) * (0.55 + 0.45 * idx / 3 + 0.25 * load)
    body = norm(circ(body, band(28, cut, 1.5)))
    # Sopro de admissão/escape: ruído no compasso das explosões.
    gate = norm(circ(np.abs(body), band(0.1, 180, 1.0)))
    hiss = circ(noise(n / SR, 0.6)[:n], band(500, 5200 if load > .5 else 2600, 1.2))
    hiss = norm(hiss) * (0.35 + 0.65 * np.clip(gate, 0, 1))
    tick = norm(circ(knocks, band(1300, 4800, 1.6)))
    # Engrenagens: harmônicos do giro, sempre em múltiplo exato do laço.
    whine = np.zeros(n)
    for mult, a in ((11, 1.0), (17, .6), (23, .35)):
        f = round(rpm / 60 * mult * n / SR) * SR / n
        whine += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6))
    sub_f = round(rpm / 120 * order * n / SR) * SR / n
    sub = np.sin(2 * np.pi * sub_f * t) * spec["sub"] * (0.18 + 0.12 * load)
    y = drive(body * (0.7 + 0.5 * load), spec["sat"] * (0.55 + 0.75 * load)) + sub
    y += hiss * spec["hiss"] * (0.5 + 1.1 * load) * (0.6 + 0.25 * idx)
    y += tick * spec["tick"] * (1.0 if load > .5 else .75) * [1, .8, .6, .5][idx]
    y += whine * spec["whine"] * (0.02 + 0.05 * idx) * (1.2 if load < .5 else 0.8)
    # Alto-falante de celular quase não toca abaixo de 300 Hz: o ronco precisa
    # viver nos harmônicos, com o grave só como corpo.
    tilt = 0.62 + 0.28 * load
    y = np.roll(y, int(period / order * 0.45))   # emenda longe do ataque da explosão
    return circ(y, lambda f: band(45, 13000, 2.0)(f) * (np.clip(f, 90, 2600) / 90) ** tilt)


def build():
    for s, (name, spec) in enumerate(SPECS.items()):
        for idx, rpm in enumerate(spec["rpms"]):
            for tag, load in ((("on", 1.0), ("off", 0.12)) if idx else (("on", 0.35),)):
                seed(1000 + s * 100 + idx * 10 + (tag == "on"))
                y = engine_loop(spec, rpm, load, idx)
                # Mesmo nível em todas: quem faz a dinâmica é o jogo.
                save_wav(f"motor_{name}_{idx}_{tag}", finish(y, -17.0 if tag == "on" else -19.0, loop=True), loop=True, rate=RATE)
