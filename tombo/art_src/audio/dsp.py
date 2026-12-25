"""Ferramentas de síntese do TOMBO: ruído, filtros, modos, grãos, sala, laço e
gravação. Tudo mono float64 em SR, salvo indicação. Determinístico por semente."""
import os
import struct
import subprocess
import tempfile

import numpy as np
from scipy import signal

SR = 44100
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio"))
rng = np.random.default_rng(7)


def seed(value):
    global rng
    rng = np.random.default_rng(value)


def n_(seconds):
    return int(round(seconds * SR))


def t_(seconds):
    return np.arange(n_(seconds)) / SR


def db(x):
    return 10.0 ** (x / 20.0)


# --- Fontes -------------------------------------------------------------------

def noise(seconds, color=0.0):
    """color: 0 branco, 1 rosa, 2 marrom (inclinação em amplitude 1/f^(c/2)).
    Gerado no domínio da frequência: já nasce periódico, serve para laço."""
    n = n_(seconds)
    spec = rng.normal(size=n // 2 + 1) + 1j * rng.normal(size=n // 2 + 1)
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    spec *= (np.maximum(f, 20.0) / 1000.0) ** (-color / 2.0)
    spec[0] = 0
    x = np.fft.irfft(spec, n)
    return x / (np.std(x) + 1e-12)


def sweep(f0, f1, seconds, curve=1.0):
    """Seno deslizando de f0 a f1 (exponencial). curve<1 cai mais rápido no começo."""
    t = np.linspace(0, 1, n_(seconds), endpoint=False) ** curve
    f = f0 * (f1 / f0) ** t
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def tone(freq_env, phase=0.0):
    return np.sin(2 * np.pi * np.cumsum(freq_env) / SR + phase)


# --- Envelopes ----------------------------------------------------------------

def tail(n, share=0.2):
    """Leva o fim a zero: camada cortada no meio da queda vira clique."""
    w = np.ones(n)
    k = max(int(n * share), 1)
    w[-k:] = np.cos(np.linspace(0, np.pi / 2, k)) ** 2
    return w


def decay(seconds, tau, attack=0.001):
    t = t_(seconds)
    e = np.exp(-t / tau)
    a = max(n_(attack), 1)
    e[:a] *= np.linspace(0, 1, a)
    return e * tail(len(e))


def points(seconds, pts, curve=1.0):
    """Envelope por pontos [(t, v)...] com t em segundos."""
    t = t_(seconds)
    e = np.interp(t, [p[0] for p in pts], [p[1] for p in pts])
    return e ** curve


# --- Filtros ------------------------------------------------------------------

def _sos(kind, freq, order):
    nyq = SR / 2
    f = np.clip(np.atleast_1d(freq).astype(float), 15.0, nyq * 0.97)
    return signal.butter(order, f if len(f) > 1 else f[0], kind, fs=SR, output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("lowpass", f, order), x)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("highpass", f, order), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos("bandpass", [lo, hi], order), x)


def peak(x, f, gain_db, q=1.0):
    """Sino de equalização (biquad RBJ)."""
    a = db(gain_db / 2)
    w = 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = [1 + al * a, -2 * np.cos(w), 1 - al * a]
    c = [1 + al / a, -2 * np.cos(w), 1 - al / a]
    return signal.lfilter(np.array(b) / c[0], np.array(c) / c[0], x)


def lp_env(x, cutoff, res=0.0, block=64):
    """Passa-baixa de 2 polos com corte variável (blocos de `block` amostras)."""
    y = np.zeros_like(x)
    zi = np.zeros((1, 2))
    for i in range(0, len(x), block):
        f = float(np.clip(cutoff[min(i, len(cutoff) - 1)], 30, SR * 0.45))
        w = 2 * np.pi * f / SR
        q = 0.707 + res * 8
        al = np.sin(w) / (2 * q)
        c = np.cos(w)
        sos = np.array([[(1 - c) / 2, 1 - c, (1 - c) / 2, 1 + al, -2 * c, 1 - al]]) / (1 + al)
        sos[0, 3] = 1.0
        y[i:i + block], zi = signal.sosfilt(sos, x[i:i + block], zi=zi)
    return y


def circ(x, response):
    """Filtro circular: `response(f)` -> ganho. Mantém o laço perfeito."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) * response(f), len(x))


def band(lo, hi, slope=2.0):
    """Resposta passa-banda suave para `circ`."""
    def r(f):
        f = np.maximum(f, 1e-3)
        return 1 / np.sqrt(1 + (lo / f) ** (2 * slope)) / np.sqrt(1 + (f / hi) ** (2 * slope))
    return r


def resonances(peaks, floor=0.15):
    """Resposta com picos [(freq, largura, ganho)] sobre um piso."""
    def r(f):
        g = np.full_like(f, floor)
        for fc, bw, a in peaks:
            g = g + a / np.sqrt(1 + ((f - fc) / (bw / 2)) ** 2)
        return g
    return r


# --- Corpos ressonantes -------------------------------------------------------

def modal(freqs, taus, amps, seconds, bend=0.0):
    """Soma de senos amortecidos: o som de um corpo batido. `bend` (%) desafina
    a pancada para cima no começo: chapa e plástico tensionam no golpe."""
    t = t_(seconds)
    y = np.zeros(len(t))
    warp = t + bend / 100 * 0.02 * (1 - np.exp(-t / 0.02))
    for f, tau, a in zip(freqs, taus, amps):
        if f < SR * 0.45:
            y += a * np.exp(-t / tau) * np.sin(2 * np.pi * f * warp + rng.uniform(0, 2 * np.pi))
    y[:n_(0.0006)] *= np.linspace(0, 1, n_(0.0006))
    return y * tail(len(y))


def plate(base, count, seconds, tau=0.2, spread=1.0, tilt=0.6, jitter=0.04, bend=0.0):
    """Modos de chapa: f ~ base*(k^1.35), agudos morrem antes."""
    k = np.arange(1, count + 1)
    freqs = base * k ** (1.0 + 0.35 * spread) * (1 + rng.normal(0, jitter, count))
    taus = tau * (base / freqs) ** 0.55
    amps = k ** -tilt * rng.uniform(0.5, 1.0, count)
    return modal(freqs, taus, amps, seconds, bend)


def grains(seconds, rate, tau, make, power=1.6):
    """Chuva de grãos: `rate` por segundo no início, caindo com `tau`.
    `make(amp)` devolve um grão. Base de amassado, estilhaço e cascalho."""
    y = np.zeros(n_(seconds))
    t = 0.0
    while True:
        r = rate * np.exp(-t / tau)
        if r < 1.0:
            break
        t += rng.exponential(1 / r)
        i = n_(t)
        if i >= len(y):
            break
        amp = rng.pareto(power) * 0.25
        g = make(min(amp, 1.0)) * np.exp(-t / (tau * 1.6))
        m = min(len(g), len(y) - i)
        y[i:i + m] += g[:m]
    return y


def click(seconds=0.004, lo=1500, hi=9000):
    return bp(rng.normal(size=n_(seconds + 0.004)), lo, hi) * decay(seconds + 0.004, seconds * 0.35, 0.0002)


# --- Mistura ------------------------------------------------------------------

def mix(*layers):
    """Cada camada: vetor, (vetor, ganho) ou (vetor, ganho, atraso s)."""
    rows = [(l, 1.0, 0.0) if isinstance(l, np.ndarray) else (tuple(l) + (0.0,))[:3] for l in layers]
    n = max(len(x) + n_(d) for x, _, d in rows)
    y = np.zeros(n)
    for x, g, d in rows:
        i = n_(d)
        y[i:i + len(x)] += x * g
    return y


def norm(x, level=1.0):
    return x * (level / (np.max(np.abs(x)) + 1e-12))


def phone(x, tilt=0.4):
    """Alto-falante de celular quase não toca abaixo de 300 Hz. Inclina o som
    para o médio (tilt*6 dB por oitava, 90 a 2500 Hz) sem tirar o corpo."""
    pad = np.concatenate([x, np.zeros(n_(0.05))])
    return circ(pad, lambda f: band(42, 16000, 2.0)(f) * (np.clip(f, 90, 2500) / 90) ** tilt)


def drive(x, amount):
    return np.tanh(x * amount) / np.tanh(amount)


_ROOMS = {}


def room(x, seconds=0.25, wet=0.18, bright=4500):
    """Ambiente curto: rajada de ruído com queda exponencial e primeiras reflexões."""
    key = (seconds, bright)
    if key not in _ROOMS:
        r = np.random.default_rng(99)
        n = n_(seconds)
        ir = r.normal(size=n) * np.exp(-np.arange(n) / SR / (seconds / 5.5))
        ir = signal.sosfilt(_sos("bandpass", [180, bright], 1), ir)
        ir[: n_(0.004)] = 0
        for d, g in ((0.007, 2.5), (0.013, -1.8), (0.021, 1.4)):
            ir[n_(d)] += g * np.std(ir) * 6
        _ROOMS[key] = ir / np.sqrt(np.sum(ir ** 2))
    tail = signal.fftconvolve(x, _ROOMS[key])
    y = np.zeros(len(tail))
    y[: len(x)] = x
    return y + tail * wet


def loopify(x, fade):
    """Costura o fim no começo com cruzamento de energia igual."""
    f = n_(fade)
    n = len(x) - f
    y = x[:n].copy()
    w = np.linspace(0, np.pi / 2, f)
    y[:f] = x[:f] * np.sin(w) + x[n:] * np.cos(w)
    return y


# --- Níveis e gravação --------------------------------------------------------

def loudness(x):
    """Maior nível de janela de 100 ms, com peso K aproximado, em dB."""
    if x.ndim > 1:
        return max(loudness(x[:, 0]), loudness(x[:, 1]))
    y = hp(x, 60, 2)
    y = y + hp(x, 1800, 1) * 0.55
    w = min(n_(0.1), len(y))
    p = np.convolve(y ** 2, np.ones(w) / w, "valid")
    return 10 * np.log10(np.max(p) + 1e-12)


def finish(x, level, trim_db=-54.0, loop=False, ceiling=-1.2):
    """Nível igual por ouvido (não por pico), limite suave e pontas limpas."""
    x = x - np.mean(x, axis=0)
    if not loop:
        mono = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
        alive = np.nonzero(mono > np.max(mono) * db(trim_db))[0]
        x = x[: min(alive[-1] + n_(0.01), len(x))]
        out = min(n_(0.02), len(x) // 4)
        w = np.linspace(1, 0, out) ** 2
        x[-out:] = (x[-out:].T * w).T
        ramp = np.linspace(0, 1, n_(0.0004))
        x[: len(ramp)] = (x[: len(ramp)].T * ramp).T
    top = db(ceiling)
    for _ in range(4):
        x = x * db(level - loudness(x))
        over = np.max(np.abs(x))
        if over <= top:
            break
        # Joelho suave só acima de 70% do teto.
        k = top * 0.7
        s = np.abs(x)
        x = np.where(s > k, np.sign(x) * (k + (top - k) * np.tanh((s - k) / (top - k))), x)
    x = x * min(1.0, top / np.max(np.abs(x)))
    return x


def save_wav(name, x, loop=False, rate=SR):
    if rate != SR:
        # Reamostra no domínio da frequência: continua periódico para laço.
        x = signal.resample(x, int(round(len(x) * rate / SR)))
        x = x * min(1.0, db(-1.0) / np.max(np.abs(x)))
    d = rng.uniform(-0.5, 0.5, len(x)) + rng.uniform(-0.5, 0.5, len(x))
    pcm = np.clip(np.round(x * 32767 + d * 0.5), -32768, 32767).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, rate, rate * 2, 2, 16)
    if loop:
        # Bloco smpl: o importador do Godot lê e já marca o laço.
        chunks += b"smpl" + struct.pack("<I9I", 36 + 24, 0, 0, int(1e9 / rate), 60, 0, 0, 0, 1, 0)
        chunks += struct.pack("<6I", 0, 0, 0, len(x) - 1, 0, 0)
    chunks += b"data" + struct.pack("<I", len(pcm)) + pcm
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)


def save_ogg(name, x, quality=4):
    ch = 1 if x.ndim == 1 else x.shape[1]
    os.makedirs(OUT, exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".f32") as raw:
        raw.write(x.astype("<f4").tobytes())
        raw.flush()
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(ch), "-i", raw.name,
                        "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        "-c:a", "libvorbis", "-q:a", str(quality), os.path.join(OUT, name + ".ogg")], check=True)


def takes(name, count, level, make, ogg=False, rate=SR):
    """Grava `count` variações de `make(i)`: nome_1, nome_2... Som comprido vira
    .ogg (arquivo pequeno); curto fica .wav (o Godot comprime e toca sem custo)."""
    for i in range(count):
        x = np.asarray(make(i), dtype=float)
        path = f"{name}_{i + 1}" if count > 1 else name
        for ext in (".wav", ".ogg"):
            if os.path.exists(os.path.join(OUT, path + ext)):
                os.remove(os.path.join(OUT, path + ext))
        if ogg or len(finish(x, level)) > n_(0.6):
            # O Vorbis passa um pouco do pico original: mais folga.
            save_ogg(path, finish(x, level, ceiling=-2.6))
        else:
            save_wav(path, finish(x, level), rate=rate)
