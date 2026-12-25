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


main()
