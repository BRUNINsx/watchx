"""Motores: trem de explosões por cilindro excitando o escapamento.
Cada laço tem um número inteiro de ciclos e tudo é filtrado de forma circular,
então a emenda é exata. Por família: marcha lenta + 3 faixas de giro, cada uma
com acelerador ("on") e sem ("off"). O elétrico é outra receita."""
import numpy as np
from dsp import *

# rpms das faixas; fases de ignição no ciclo de 720° (0..1); ganho por cilindro
SPECS = {
    # 1.0 flex de três cilindros: ordem 1,5, ronco grosso e tremido em marcha lenta.
    "flex": dict(
        rpms=[850, 1900, 3400, 5400], redline=6300, fire=[0, 1 / 3, 2 / 3], amp=[1, .84, .93],
        pipe=[(88, 38, 1.0), (215, 80, 1.0), (390, 130, .8), (700, 240, .7), (1250, 480, .5), (2300, 900, .28)],
        pulse=.0018, sat=1.6, tick=.12, hiss=.10, whine=.05, sub=.55),
    "quatro": dict(
        rpms=[800, 1900, 3400, 5400], redline=6400, fire=[0, .25, .5, .75], amp=[1, .86, .97, .8],
        pipe=[(96, 40, 1.0), (240, 90, .9), (430, 140, .8), (760, 260, .75), (1350, 520, .55), (2400, 900, .3)],
        pulse=.0016, sat=1.5, tick=.08, hiss=.09, whine=.05, sub=.5),
    # Seis em linha, escape livre.
    "esportivo": dict(
        rpms=[900, 2300, 4400, 7000], redline=7600, fire=[k / 6 for k in range(6)], amp=[1, .8, .93, .76, .98, .85],
        pipe=[(84, 34, 1.2), (190, 60, 1.1), (360, 130, 1.0), (680, 220, .9), (1250, 420, .85), (2300, 800, .6), (3800, 1400, .35)],
        pulse=.0011, sat=2.4, tick=.03, hiss=.14, whine=.09, sub=.7),
    "diesel": dict(
        rpms=[760, 1500, 2400, 3500], redline=4200, fire=[0, .25, .5, .75], amp=[1, .8, .95, .84],
        pipe=[(74, 32, 1.4), (150, 55, 1.1), (290, 110, .9), (560, 210, .6), (1080, 430, .45), (2700, 900, .35)],
        pulse=.0021, sat=1.8, tick=.50, hiss=.14, whine=.09, sub=.8),
    # Um cilindro: cada explosão se ouve separada na marcha lenta.
    "moto160": dict(
        rpms=[1400, 3200, 5500, 8000], redline=9500, fire=[0], amp=[1],
        pipe=[(118, 50, 1.0), (270, 90, 1.0), (520, 170, .95), (980, 320, .8), (1850, 650, .5), (3300, 1200, .28)],
        pulse=.0019, sat=1.9, tick=.16, hiss=.12, whine=.06, sub=.5),
    # Dois em linha a 270 graus: compasso manco.
    "bicilindrica": dict(
        rpms=[1200, 2600, 4600, 7200], redline=8600, fire=[0, .375], amp=[1, .88],
        pipe=[(92, 40, 1.2), (205, 70, 1.1), (400, 140, 1.0), (760, 260, .85), (1450, 520, .6), (2700, 1000, .32)],
        pulse=.0017, sat=2.2, tick=.08, hiss=.12, whine=.07, sub=.7),
    "moto4": dict(
        rpms=[1300, 3500, 7000, 11000], redline=13500, fire=[0, .25, .5, .75], amp=[1, .92, .97, .9],
        pipe=[(140, 55, .9), (310, 110, 1.0), (640, 220, 1.0), (1200, 420, .95), (2200, 800, .7), (3900, 1500, .4)],
        pulse=.0009, sat=2.3, tick=.05, hiss=.13, whine=.14, sub=.4),
    # Scooter: abafada, com a correia do CVT cantando.
    "scooter": dict(
        rpms=[1600, 3800, 6000, 8000], redline=8800, fire=[0], amp=[1],
        pipe=[(132, 60, 1.0), (300, 110, .9), (560, 200, .7), (1050, 380, .5), (2000, 700, .3)],
        pulse=.0022, sat=1.3, tick=.10, hiss=.16, whine=.16, sub=.45),
    "caminhao": dict(
        rpms=[620, 1100, 1650, 2250], redline=2600, fire=[k / 6 for k in range(6)], amp=[1, .8, .93, .75, .97, .84],
        pipe=[(62, 30, 1.5), (128, 50, 1.2), (250, 100, .9), (520, 200, .6), (1000, 420, .4), (2600, 900, .35)],
        pulse=.0026, sat=1.9, tick=.50, hiss=.18, whine=.14, sub=1.0),
    # Ônibus: motor lá atrás, tampado; sobra o ronco grave e a turbina.
    "onibus": dict(
        rpms=[600, 1000, 1500, 2100], redline=2500, fire=[k / 6 for k in range(6)], amp=[1, .86, .95, .82, .97, .88],
        pipe=[(56, 28, 1.6), (112, 44, 1.3), (225, 90, 1.0), (430, 180, .6), (840, 360, .3)],
        pulse=.0030, sat=1.5, tick=.22, hiss=.24, whine=.24, sub=1.1),
}
ELECTRIC = dict(rpms=[1200, 3500, 7000, 11000], redline=13000)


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


def electric_loop(rpm, load):
    """Zumbido do inversor e das engrenagens: tons ligados ao giro, sem explosão."""
    n = n_(1.4)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for mult, a in ((4, .5), (8, 1.0), (8.06, .5), (16, .45 + .3 * load), (24, .25 + .3 * load), (37, .10)):
        f = round(rpm / 60 * mult * n / SR) * SR / n
        if f < 9000:
            y += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6))
    beat = 1 + .10 * np.sin(2 * np.pi * 9 * t * round(1.4 * 9) / (1.4 * 9))
    air = norm(circ(noise(1.4, .5), band(300, 2600, 1.0))) * (.16 + .16 * load)
    y = norm(y) * beat * (.7 + .3 * load) + air
    return circ(y, band(110, 6500, 1.4))


def build():
    for s, (name, spec) in enumerate(SPECS.items()):
        for idx, rpm in enumerate(spec["rpms"]):
            for tag, load in ((("on", 1.0), ("off", 0.12)) if idx else (("on", 0.35),)):
                seed(1000 + s * 100 + idx * 10 + (tag == "on"))
                # Mesmo nível em todas: quem faz a dinâmica é o jogo.
                loop(f"motor_{name}_{idx}_{tag}", -17.0 if tag == "on" else -19.0, engine_loop(spec, rpm, load, idx))
    for idx, rpm in enumerate(ELECTRIC["rpms"]):
        for tag, load in ((("on", 1.0), ("off", 0.12)) if idx else (("on", 0.35),)):
            seed(2500 + idx * 10 + (tag == "on"))
            loop(f"motor_eletrico_{idx}_{tag}", -22.0, electric_loop(rpm, load))
