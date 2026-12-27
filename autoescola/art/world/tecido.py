"""Ferramentas das texturas: ruído que repete sem emenda, relevo, pedras."""
import numpy as np


def nuvem(n, escala, seed, expo=1.6):
    """Ruído contínuo 0..1 que repete nas bordas. `escala` = manchas por lado."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.normal(size=(n, n)))
    k = np.fft.fftfreq(n) * n
    d = np.hypot(k[:, None], k[None, :])
    passa = (d / escala) ** 1.0 * np.exp(-(d / (escala * 1.8)) ** expo)
    a = np.real(np.fft.ifft2(f * passa))
    return equaliza(a)


def fractal(n, escala, seed, oitavas=4, ganho=0.55):
    out, p = np.zeros((n, n)), 1.0
    for i in range(oitavas):
        out += (nuvem(n, min(escala * 2 ** i, n / 4), seed + i * 17) - 0.5) * p
        p *= ganho
    return equaliza(out)


def equaliza(a):
    lo, hi = np.percentile(a, [0.5, 99.5])
    return np.clip((a - lo) / max(hi - lo, 1e-9), 0, 1)


def grao(n, seed, borra=0.0):
    a = np.random.default_rng(seed).normal(size=(n, n))
    if borra:
        k = np.fft.fftfreq(n)
        a = np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-(np.hypot(k[:, None], k[None, :]) * borra * 6.3) ** 2 / 2)))
    return equaliza(a)


def borrar(a, r):
    n = a.shape[0]
    k = np.fft.fftfreq(n)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-(np.hypot(k[:, None], k[None, :]) * r * 6.3) ** 2 / 2)))


def celulas(n, qtd, seed, regular=0.5):
    """Voronoi que repete: (distância à junta, brilho da pedra, id)."""
    r = np.random.default_rng(seed)
    q = (r.random((qtd, qtd, 2)) - 0.5) * (1 - regular) + 0.5
    tom = r.random((qtd, qtd))
    g = (np.arange(n) + 0.5) / n * qtd
    x, y = np.meshgrid(g, g)
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    d1, d2, t = np.full((n, n), 99.0), np.full((n, n), 99.0), np.zeros((n, n))
    for b in range(-2, 3):
        for a in range(-2, 3):
            ii, jj = (i + a) % qtd, (j + b) % qtd
            d = np.hypot(i + a + q[jj, ii, 0] - x, j + b + q[jj, ii, 1] - y)
            perto = d < d1
            d2 = np.where(perto, d1, np.minimum(d2, d))
            t = np.where(perto, tom[jj, ii], t)
            d1 = np.where(perto, d, d1)
    return d2 - d1, t


def suave(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cor(hexa):
    return np.array([int(hexa[i:i + 2], 16) for i in (1, 3, 5)]) / 255.0


def mistura(a, b, t):
    """Mistura duas cores por um mapa."""
    return cor(a) * (1 - t[..., None]) + cor(b) * t[..., None]


def normal(alt, forca):
    """Altura -> canais X e Y do mapa de normais (Y para cima na imagem)."""
    dx = (np.roll(alt, -1, 1) - np.roll(alt, 1, 1)) * forca
    dy = (np.roll(alt, -1, 0) - np.roll(alt, 1, 0)) * forca
    k = 1 / np.sqrt(dx * dx + dy * dy + 1)
    return 0.5 - 0.5 * dx * k, 0.5 + 0.5 * dy * k


def reduz(a, n):
    f = a.shape[0] // n
    return a.reshape(n, f, n, f, *a.shape[2:]).mean((1, 3))
