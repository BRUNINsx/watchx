"""Texturas das partículas: tufos de fumaça (2x2), faísca, estrela e chama.
Rodar: /opt/blender-venv/bin/python -I art_src/fx/texturas.py"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fx")
rng = np.random.default_rng(7)


def grid(n):
    y, x = np.mgrid[0:n, 0:n]
    return (x + .5) / n * 2 - 1, (y + .5) / n * 2 - 1


def save(name, rgb, alpha):
    a = np.clip(np.dstack([rgb, rgb, rgb, alpha]), 0, 1)
    Image.fromarray((a * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))


def puff(n):
    """Tufo desenhado: bolas somadas, luz de cima, borda macia."""
    x, y = grid(n)
    height = np.zeros((n, n))
    for k in range(9):
        ang, r = rng.uniform(0, 2 * np.pi), (0 if k == 0 else rng.uniform(.25, .45))
        cx, cy, size = np.cos(ang) * r, np.sin(ang) * r, rng.uniform(.28, .42) if k else .5
        height = np.maximum(height, np.sqrt(np.clip(size ** 2 - (x - cx) ** 2 - (y - cy) ** 2, 0, None)))
    gy = np.gradient(height, 2 / n, axis=0)
    light = .80 + .20 * np.tanh(gy * 1.1)
    # A borda some antes do limite do quadro: nada de recorte reto.
    alpha = np.clip(height * 4.2, 0, 1) ** 1.4 * np.clip((1 - np.hypot(x, y)) * 5, 0, 1)
    return light, alpha


def main():
    os.makedirs(OUT, exist_ok=True)
    cells = [puff(64) for _ in range(4)]
    save("fumaca", *[np.vstack([np.hstack([cells[0][i], cells[1][i]]), np.hstack([cells[2][i], cells[3][i]])]) for i in (0, 1)])
    x, y = grid(32)
    save("faisca", np.ones((32, 32)), np.exp(-(x * 3.2) ** 2) * np.clip(1 - np.abs(y), 0, 1) ** .7)
    x, y = grid(64)
    ang, r = np.arctan2(x, -y), np.hypot(x, y)
    sector = np.abs((ang + np.pi / 5) % (2 * np.pi / 5) - np.pi / 5)
    edge = .92 * np.cos(np.pi / 5) * .52 / (np.sin(sector) * (1 - .52 * np.cos(np.pi / 5)) / np.sin(np.pi / 5) + .52 * np.cos(sector) * np.cos(np.pi / 5))
    save("estrela", np.where(r < edge * .78, 1, .55), np.clip((edge - r) * 24, 0, 1))
    y2 = y * .5 + .5
    width = .75 * np.sqrt(np.clip(y2, 0, 1)) * np.clip((1 - y2) * 3.2, 0, 1) ** .5
    save("chama", np.ones((64, 64)), np.clip((width - np.abs(x)) * 4, 0, 1))


def blur(a, r):
    """Borrão circular por FFT."""
    n = a.shape[0]
    f = np.fft.fftfreq(n) * n
    k = np.exp(-(f[:, None] ** 2 + f[None, :] ** 2) * (r * np.pi / n) ** 2 * 2)
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def billow(n, octaves=5):
    """Ruído de couve-flor: soma de |ruído|, com dobras escuras entre bolhas."""
    out, amp = np.zeros((n, n)), 1.0
    for o in range(octaves):
        layer = blur(rng.standard_normal((n, n)), n / (5 * 2 ** o))
        out += amp * (1 - np.abs(layer / layer.std()) * .62)
        amp *= .52
    return out


def cloud(n):
    """Bolota de explosão. R,G = direção da superfície; B = densidade (quem
    some primeiro é a borda e as dobras: o shader corta por um limiar)."""
    x, y = grid(n)
    noise = billow(n)
    noise = (noise - noise.mean()) / noise.std()
    r = np.hypot(x, y)
    # Várias bolas de tamanhos diferentes: silhueta de nuvem, não de moeda.
    height = np.zeros((n, n))
    for k in range(15):
        ang, far = rng.uniform(0, 2 * np.pi), (0 if k == 0 else rng.uniform(.3, .66))
        size = .62 if k == 0 else rng.uniform(.18, .36)
        d = size ** 2 - (x - np.cos(ang) * far) ** 2 - (y - np.sin(ang) * far) ** 2
        height = np.maximum(height, np.sqrt(np.clip(d, 0, None)) * 1.25)
    height = blur(height, 2.2) + noise * .10
    dens = np.clip((height - .10) / .78, 0, 1) * np.clip((1 - r) * 5, 0, 1)
    soft = blur(height, 1.6)
    gy, gx = np.gradient(soft, 2 / n)
    k = 1 / np.sqrt(1 + (gx * .55) ** 2 + (gy * .55) ** 2)
    return np.dstack([-gx * .55 * k * .5 + .5, -gy * .55 * k * .5 + .5, dens])


def burnt(n):
    """Marca de queimado: centro preto, raios de fuligem, borda falhada."""
    x, y = grid(n)
    r, ang = np.hypot(x, y), np.arctan2(y, x)
    rays = np.zeros(720)
    for _ in range(26):
        c, w, h = rng.integers(0, 720), rng.uniform(7, 26), rng.uniform(.05, .28)
        d = np.minimum(np.abs(np.arange(720) - c), 720 - np.abs(np.arange(720) - c))
        rays = np.maximum(rays, h * np.exp(-(d / w) ** 2))
    reach = .56 + rays[((ang + np.pi) / (2 * np.pi) * 719).astype(int)]
    noise = billow(n, 6)
    noise = (noise - noise.mean()) / noise.std()
    a = np.clip((reach - r) / .32 + noise * .13, 0, 1)
    return np.clip(a, 0, 1) * (.72 + .28 * np.clip(1 - r * 1.3, 0, 1)) * np.clip((1 - r) * 12, 0, 1)


def explosion_maps():
    c = [cloud(192) for _ in range(4)]
    atlas = np.vstack([np.hstack(c[:2]), np.hstack(c[2:])])
    Image.fromarray((np.clip(atlas, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "bola.png"))
    b = burnt(256)
    Image.fromarray((b * 255).astype(np.uint8)).save(os.path.join(OUT, "queimado.png"))
    x, y = grid(64)
    r = np.hypot(x, y)
    save("clarao", np.ones((64, 64)), np.clip(np.exp(-(r * 3.0) ** 2) + .55 * np.exp(-(r * 1.7) ** 2), 0, 1) * np.clip((1 - r) * 4, 0, 1))


main()
explosion_maps()
