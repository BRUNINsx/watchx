"""Laços contínuos: vento, pneu, rolamento por piso, água, buzinas, sirene.
Tudo é periódico por construção (ruído no domínio da frequência, filtro circular)."""
import numpy as np
from dsp import *


def slow(seconds, hz, depth):
    """Modulação aleatória lenta e periódica, centrada em 0."""
    m = circ(noise(seconds, 0.0), band(0.05, hz, 2))
    return m / (np.std(m) + 1e-9) * depth


def wind():
    s = 7.0
    base = circ(noise(s, 1.2), band(90, 900, 1.0))
    whistle = circ(noise(s, 0.0), resonances([(620, 60, 1), (930, 70, .7), (1420, 110, .5)], 0.0))
    air = circ(noise(s, 0.4), band(1500, 7000, 1.0))
    g1, g2 = np.exp(slow(s, 1.6, .28)), np.exp(slow(s, 1.1, .5))
    return norm(base) * g1 + norm(whistle) * .12 * g2 + norm(air) * .16 * g1 * g2


def squeal():
    """Borracha: gruda-solta por volta de 900 Hz, três sulcos quase afinados,
    aspereza de 40-70 Hz e chiado por cima."""
    s = 3.0
    n = n_(s)
    y = np.zeros(n)
    drift = slow(s, 5.0, 0.010) + slow(s, 24.0, 0.006)
    drift -= np.mean(drift)
    for f0, a in ((742, 1.0), (903, .8), (1118, .45)):
        cyc = round(f0 * s)
        phase = 2 * np.pi * cyc * np.arange(n) / n + np.cumsum(drift) * 2 * np.pi * f0 / SR
        am = 1 + slow(s, 60.0, .30)
        y += a * am * (np.sin(phase) + .55 * np.sin(2 * phase + .4) + .30 * np.sin(3 * phase + 1.1) + .12 * np.sin(5 * phase))
    hiss = circ(noise(s, 0.0), band(1400, 6500, 1.5))
    y = norm(y) * (0.8 + slow(s, 7.0, .10)) + norm(hiss) * .28
    return circ(drive(y, 1.3), band(350, 9000, 1.5))


def roll_asphalt():
    s = 4.0
    rumble = circ(noise(s, 1.0), band(70, 420, 1.5)) * (1 + slow(s, 14, .22))
    grit = circ(noise(s, 0.0), band(700, 3600, 1.0)) * np.abs(1 + slow(s, 90, .55))
    hum = circ(noise(s, 0.0), resonances([(178, 24, 1), (356, 40, .5)], 0.0))
    return norm(rumble) + norm(grit) * .30 + norm(hum) * .35


def roll_wet():
    """Água saindo do sulco: chiado aberto, sem o zumbido do asfalto seco."""
    s = 4.0
    spray = circ(noise(s, 0.2), band(1300, 8500, 1.0)) * (1 + slow(s, 22, .20))
    body = circ(noise(s, .8), band(250, 1400, 1.1)) * (1 + slow(s, 9, .16))
    return norm(spray) + norm(body) * .45


def stones(s, rate, f, tau):
    """Pedrinhas batendo, espalhadas em círculo no laço."""
    n = n_(s)
    y = np.zeros(n)
    for _ in range(int(rate * s)):
        g = click(rng.uniform(.002, tau), *f) * rng.pareto(2.2)
        y[(rng.integers(0, n) + np.arange(len(g))) % n] += np.clip(g, -3, 3)
    return y


def roll_dirt():
    s = 4.0
    rumble = circ(noise(s, 1.3), band(60, 380, 1.4)) * (1 + slow(s, 11, .34))
    return norm(rumble) + norm(stones(s, 170, (900, 6000), .006)) * .7 + norm(circ(noise(s, .4), band(500, 3200))) * .20


def roll_grass():
    s = 4.0
    brush = circ(noise(s, .3), band(900, 6500, 1.0)) * np.abs(1 + slow(s, 38, .45))
    return norm(circ(noise(s, 1.2), band(60, 330, 1.4)) * (1 + slow(s, 10, .3))) + norm(brush) * .45


def roll_cobble():
    """Paralelepípedo: batidas quase regulares de pedra em pedra."""
    s = 4.0
    n = n_(s)
    y = np.zeros(n)
    count = 80
    for k in range(count):
        at = int((k + rng.normal(0, .12)) * n / count) % n
        g = mix((sweep(150, 70, .045, .5) * decay(.045, .013), 1), (norm(bp(noise(.03), 300, 2200)) * decay(.03, .006), .5)) * rng.uniform(.6, 1.1)
        y[(at + np.arange(len(g))) % n] += g
    return norm(y) + norm(circ(noise(s, 1.0), band(70, 500, 1.3))) * .35


def skid_loose():
    """Pneu travado em terra ou grama: arrasto com pedrisco, sem canto."""
    s = 2.6
    y = circ(noise(s, .5), band(260, 3600, 1.0)) * np.abs(1 + slow(s, 46, .45))
    return norm(y) + norm(stones(s, 260, (700, 5000), .007)) * .5


def scrape():
    """Chapa arrastando (moto caída, lataria na mureta)."""
    s = 2.6
    grit = noise(s, 0.0) * np.maximum(0, 1 + slow(s, 140, .9)) ** 2
    peaks = [(f * rng.uniform(.96, 1.04), f * .035, a) for f, a in
             ((310, .8), (523, 1), (817, .9), (1240, 1), (1730, .8), (2480, .9), (3390, .6), (4700, .5))]
    y = circ(grit, resonances(peaks, 0.05))
    return drive((norm(y) * (1 + slow(s, 9, .30)) + norm(circ(noise(s, 1.0), band(90, 300))) * .3) * .8, 1.4)


def horn(freqs, bright, rough=0.0):
    """Buzina segurada: dois ou três diafragmas em frequência inteira (laço de 1 s)."""
    t = t_(1.0)
    y = np.zeros(len(t))
    for f in freqs:
        w = sum(np.sin(2 * np.pi * f * k * t + k * .3) / k ** bright for k in range(1, 14) if k * f < 9000)
        y += w * (1 + rough * np.sin(2 * np.pi * 31 * t))
    return circ(drive(norm(y), 1.8), resonances([(850, 700, 1), (2100, 1200, .8)], .35))


def siren():
    """Ambulância: dois uivos longos e uma série de uivos curtos."""
    s = 9.0
    n = n_(s)
    t = np.arange(n) / SR
    slow_wail = .5 - .5 * np.cos(2 * np.pi * t / 3.0)
    yelp = .5 - .5 * np.cos(2 * np.pi * (t - 6.0) / .375)
    f = 620 * (1480 / 620) ** np.where(t < 6.0, slow_wail, yelp)
    cyc = np.sum(f) / SR
    ph = 2 * np.pi * np.cumsum(f) / SR * round(cyc) / cyc      # fecha em ciclo inteiro
    y = np.sin(ph) + .5 * np.sin(2 * ph + .3) + .33 * np.sin(3 * ph + 1) + .15 * np.sin(5 * ph)
    y = circ(drive(norm(y), 2.2), resonances([(1100, 900, 1), (2600, 1400, .7)], .25))
    # Eco de rua, também em círculo.
    return norm(y) + sum(np.roll(norm(circ(y, band(300, 2200))), n_(d)) * g for d, g in ((.11, .16), (.23, .10), (.37, .06)))


def rain(s, top, bottom, drops, drop_f):
    """Chuva em dois canais: cortina de ruído e gotas soltas perto do ouvido."""
    n = n_(s)
    out = np.zeros((n, 2))
    swell = np.exp(slow(s, .5, .10))
    for ch in range(2):
        out[:, ch] = norm(circ(noise(s, .35), band(bottom, top, 1.0))) * swell
        for _ in range(int(drops * s)):
            f = rng.uniform(*drop_f)
            g = modal([f, f * 1.6], [.006, .003], [1, .5], .03) * rng.pareto(2.6) * .10
            out[(rng.integers(0, n) + np.arange(len(g))) % n, ch] += np.clip(g, -.8, .8)
    return out


def build():
    for k, (name, make, level) in enumerate((
            ("vento", wind, -21.0), ("pneu_cantando", squeal, -18.0), ("pneu_solto", skid_loose, -19.0),
            ("rolagem_asfalto", roll_asphalt, -21.0), ("rolagem_molhada", roll_wet, -21.0), ("rolagem_terra", lambda: phone_loop(roll_dirt(), .3), -20.0),
            ("rolagem_grama", roll_grass, -21.0), ("rolagem_pedra", lambda: phone_loop(roll_cobble(), .45), -19.0), ("raspando", scrape, -17.0),
            ("buzina_carro", lambda: horn([415, 523], .55, .10), -15.0), ("buzina_moto", lambda: horn([466], .35, .16), -17.0),
            ("buzina_pesado", lambda: phone_loop(horn([185, 233, 277], .35, .06)), -13.5), ("sirene", siren, -15.0),
            # Fora: aberta e brilhante. Dentro: teto de lata, mais grave e com pancadinhas.
            ("chuva_fora", lambda: rain(9.0, 9500, 700, 90, (1800, 5200)), -23.0),
            ("chuva_dentro", lambda: rain(9.0, 2600, 180, 150, (380, 1500)), -24.0))):
        seed(300 + k)
        loop(name, level, make())


def phone_loop(x, tilt=.3):
    return circ(x, lambda f: (np.clip(f, 90, 2500) / 90) ** tilt)
