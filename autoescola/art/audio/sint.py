"""Ferramentas de síntese da Autoescola 3D. Só numpy, 32 kHz (basta para alto-falante
de celular e o arquivo sai menor).

Tudo é desenhado no espectro: ruído nasce com a curva pedida, equalização é uma lista
de pontos (Hz, dB) e envelope é uma lista de pontos (s, dB). Como a FFT é circular, o
que nasce assim já fecha em laço."""
import os
import subprocess

import numpy as np

SR = 32000
SAIDA = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio"))
sorte = np.random.default_rng(1)


def semente(texto):
    """Cada som tem a própria sorte: mudar um não muda os outros."""
    global sorte
    sorte = np.random.default_rng([ord(c) for c in texto])


def dado(a, b):
    return float(sorte.uniform(a, b))


def amostras(d):
    return int(round(d * SR))


def relogio(d):
    return np.arange(amostras(d)) / SR


# --- Curvas -----------------------------------------------------------------------

def ganho(curva, f):
    """Pontos (Hz, dB) ligados em escala log; fora das pontas cai 24 dB por oitava."""
    hz = np.log2([p[0] for p in curva])
    x = np.log2(np.maximum(f, 1.0))
    y = np.interp(x, hz, [p[1] for p in curva])
    y -= 24 * np.maximum(hz[0] - x, 0) + 24 * np.maximum(x - hz[-1], 0)
    return 10 ** (y / 20)


def ruido(d, curva):
    """Ruído periódico com o espectro da curva, desvio 1."""
    n = amostras(d)
    f = np.fft.rfftfreq(n, 1 / SR)
    fase = sorte.uniform(0, 2 * np.pi, len(f))
    sopro = np.sqrt(sorte.exponential(1.0, len(f)))
    x = np.fft.irfft(sopro * np.exp(1j * fase) * ganho(curva, f), n)
    return x / np.std(x)


def equaliza(x, curva):
    return np.fft.irfft(np.fft.rfft(x) * ganho(curva, np.fft.rfftfreq(len(x), 1 / SR)), len(x))


def contorno(d, pontos):
    """Envelope por pontos (s, dB) com chegada macia em cada um. -80 é silêncio."""
    t = relogio(d)
    ts = np.array([p[0] for p in pontos], float)
    v = np.array([p[1] for p in pontos], float)
    i = np.clip(np.searchsorted(ts, t, "right") - 1, 0, len(ts) - 2)
    k = np.clip((t - ts[i]) / np.maximum(ts[i + 1] - ts[i], 1e-6), 0, 1)
    k = (1 - np.cos(np.pi * k)) / 2
    y = v[i] + (v[i + 1] - v[i]) * k
    return np.where(y <= -79.5, 0.0, 10 ** (y / 20))


def vaivem(d, rapidez, db):
    """Oscilação lenta e sem ritmo (dB de desvio), periódica: rajada, trânsito, asfalto."""
    return 10 ** (ruido(d, [(rapidez * .1, -3), (rapidez, 0)]) * db / 20)


def nota(d, trilha):
    """Tom puro que segue pontos (s, Hz)."""
    f = np.interp(relogio(d), [p[0] for p in trilha], [p[1] for p in trilha])
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


# --- Objetos batidos ---------------------------------------------------------------

def bate(d, modos, contato):
    """Corpo que recebe uma pancada de `contato` segundos. Cada modo é (Hz, s até cair
    60 dB, peso). Quanto mais mole o contato, menos agudo ele excita, como na vida real."""
    t = relogio(d)
    y = np.zeros(len(t))
    for hz, queda, peso in modos:
        if hz < SR * .46:
            x = hz * contato
            forca = abs(np.cos(np.pi * x) / (1 - (2 * x) ** 2)) if abs(2 * x - 1) > .02 else np.pi / 4
            y += peso * max(forca, .015) * np.exp(-6.9 * t / queda) * np.sin(2 * np.pi * hz * t)
    sobe = max(amostras(contato * .6), 2)
    y[:sobe] *= np.sin(np.linspace(0, np.pi / 2, sobe)) ** 2
    return y


def chapa(grave, quantos, queda, aspera=.05):
    """Modos de uma placa fina: afastam-se devagar e os de cima morrem antes."""
    k = np.arange(quantos)
    hz = grave * (1 + .62 * k + .035 * k ** 2) * (1 + sorte.normal(0, aspera, quantos))
    return [(h, queda * (grave / h) ** .6, sorte.uniform(.4, 1) / (1 + .09 * i)) for i, h in enumerate(np.abs(hz))]


def soma(d, *camadas):
    """Camadas (som, dB, atraso s) numa faixa de `d` segundos."""
    y = np.zeros(amostras(d))
    for x, db, quando in camadas:
        i = amostras(quando)
        x = x[: max(len(y) - i, 0)]
        y[i:i + len(x)] += x / (np.max(np.abs(x)) + 1e-12) * 10 ** (db / 20) if len(x) else 0
    return y


def espalha(d, eventos):
    """Coloca (instante, som, ganho) numa faixa circular."""
    y = np.zeros(amostras(d))
    for quando, x, g in eventos:
        np.add.at(y, (amostras(quando) + np.arange(len(x))) % len(y), x * g)
    return y


def rua(x, tamanho=.25, parte_db=-16, escuro=3000):
    """Reflexos em volta: cauda de ruído que escurece enquanto some."""
    n = len(x) + amostras(tamanho)
    cauda = ruido(tamanho, [(200, 0), (escuro, 0), (escuro * 3, -18)]) * np.exp(-6 * relogio(tamanho) / tamanho)
    cauda[: amostras(.006)] = 0
    molhado = np.fft.irfft(np.fft.rfft(x, 2 * n) * np.fft.rfft(cauda, 2 * n), 2 * n)[:n]
    y = molhado / (np.sqrt(np.mean(molhado ** 2)) + 1e-12) * np.sqrt(np.mean(x ** 2) * len(x) / n) * 10 ** (parte_db / 20)
    y[: len(x)] += x
    return y


def satura(x, forca):
    x = x / np.max(np.abs(x))
    return x * (1 + forca) / (1 + forca * np.abs(x))


# --- Nível e arquivo ---------------------------------------------------------------

## Sensibilidade do ouvido junto com o alto-falante pequeno do celular.
OUVIDO = [(80, -22), (200, -9), (500, -1), (1000, 0), (3000, 3), (6000, 0), (12000, -8)]


def nivel(x):
    """dB do trecho de 0,2 s mais alto, já com a curva do ouvido."""
    canais = x if x.ndim == 2 else x[:, None]
    total = 0.0
    for c in canais.T:
        p = equaliza(c, OUVIDO) ** 2
        w = min(amostras(.2), len(p))
        soma_ = np.cumsum(np.concatenate([[0], p]))
        total = max(total, float(np.max(soma_[w:] - soma_[:-w]) / w))
    return 10 * np.log10(total + 1e-12)


def grava(nome, x, alvo, laco=False, qualidade=3):
    x = np.asarray(x, float)
    x = x - x.mean(axis=0)
    # Abaixo de 100 Hz o celular não toca nada: só gastaria volume.
    cone = [(60, -14), (130, 0), (15000, 0)]
    if laco:
        x = equaliza(x, cone) if x.ndim == 1 else np.stack([equaliza(c, cone) for c in x.T], 1)
    else:
        x = equaliza(np.pad(x, (0, amostras(.1))), cone)
        forte = np.nonzero(np.abs(x) > np.max(np.abs(x)) * .002)[0]
        x = x[: forte[-1] + 1]
        k = min(amostras(.03), len(x) // 3)
        x[-k:] *= np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    x = x * 10 ** ((alvo - nivel(x)) / 20)
    # Só dobra o que passa de -6 dBFS; o Vorbis ainda sobe um pouco o pico.
    a = np.abs(x)
    x = np.where(a > .5, np.sign(x) * (.5 + .22 * np.tanh((a - .5) / .22)), x)
    os.makedirs(SAIDA, exist_ok=True)
    canais = 1 if x.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(canais), "-i", "pipe:0", "-map_metadata", "-1",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", str(qualidade), os.path.join(SAIDA, nome + ".ogg")],
                   input=x.astype("<f4").tobytes(), check=True)


def tomadas(nome, quantas, alvo, receita):
    """Variações do mesmo som: nome_a, nome_b..."""
    for i in range(quantas):
        semente(f"{nome}{i}")
        grava(nome if quantas == 1 else f"{nome}_{'abcdef'[i]}", receita(), alvo)
