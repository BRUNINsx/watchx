"""Mapa de nuvens do céu (assets/sky/nuvens.webp) a partir de dois HDRI CC0 do
Poly Haven. O jogo pinta as cores por hora e clima; daqui sai só a forma:
  R = cobertura das nuvens soltas, G = luz e sombra delas,
  B = luz do céu encoberto, A = 1 - estrelas (o WebP apaga a cor onde o alfa é zero).
Meio domo de cima (v = 0 zênite, 1 horizonte), 360 graus em u.
Uso: python nuvens.py <pasta com os .hdr 4k> (numpy e opencv)."""
import os
import sys

import cv2
import numpy as np

W, H = 2560, 640
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "sky")
src = sys.argv[1]


def dome(name):
    x = cv2.imread(os.path.join(src, name), cv2.IMREAD_UNCHANGED)
    return x[: x.shape[0] // 2]


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ring(x, u0, u1, blend=0.10):
    """Recorta um setor (longe do sol da foto) e fecha em 360 graus com fusão."""
    w = x.shape[1]
    x = np.roll(x, -int(u0 * w), 1)
    n = int((u1 - u0) * w)
    f = int(n * blend)
    out = x[:, : n - f].copy()
    k = smooth(0, 1, np.linspace(0, 1, f))[None, :, None]
    out[:, :f] = x[:, :f] * k + x[:, n - f:n] * (1 - k)
    return out


def rows(x, q, sigma):
    """Percentil por altura, suavizado: o céu limpo muda do horizonte ao zênite."""
    c = np.percentile(x, q, axis=1)
    k = np.hanning(sigma * 6 + 1)
    return np.convolve(np.pad(c, sigma * 3, "edge"), k / k.sum(), "valid")[:, None]


day = ring(dome("kloofendal_48d_partly_cloudy_puresky.4k.hdr"), .72, 1.45).astype("f4")
b, g, r = [cv2.GaussianBlur(day[..., i], (0, 0), .8) for i in range(3)]
sat = 1 - r / np.maximum(b, 1e-4)
clear = np.maximum(rows(sat, 96, 60), .24)
cover = 1 - smooth(.38, .95, sat / clear)
top = rows(g, 97, 90)
shade = np.clip(g / top, 0, 1.15) ** (1 / 1.7) / 1.08
# Onde não há nuvem a sombra vale a da borda mais próxima: sem halo escuro ao misturar.
weight = cv2.GaussianBlur(cover, (0, 0), 12) + 1e-3
shade = cover * shade + (1 - cover) * (cv2.GaussianBlur(shade * cover, (0, 0), 12) + 8e-4) / weight
grey = dome("overcast_soil_puresky.4k.hdr").astype("f4")[..., 1]
grey = ring(grey[..., None], 0, 1.0, .06)[..., 0]
grey = np.clip(grey / (rows(grey, 50, 120) * 2.0), 0, 1) ** .8


def fit(x):
    return np.clip(cv2.resize(x.astype("f4"), (W, H), interpolation=cv2.INTER_AREA), 0, 1)


rng = np.random.default_rng(5)
stars = np.zeros((H, W), "f4")
for _ in range(1500):
    # Uniforme na esfera: menos estrelas por linha perto do zênite.
    el = np.arcsin(rng.uniform(.03, 1))
    y, x = (1 - el / (np.pi / 2)) * (H - 1), rng.uniform(0, W)
    m = min(rng.pareto(1.6) * .16 + .10, 1)
    stars[int(y), int(x) % W] = max(stars[int(y), int(x) % W], m)
stars = np.clip(cv2.GaussianBlur(stars, (0, 0), .55) * 2.6, 0, 1)
img = np.dstack([fit(grey), fit(shade), fit(cover), 1 - stars * .9])       # opencv grava BGRA
os.makedirs(OUT, exist_ok=True)
out = (img * 255 + .5).astype("u1")
path = os.path.join(OUT, "nuvens.webp")
cv2.imwrite(path, out, [cv2.IMWRITE_WEBP_QUALITY, 88])
print(os.path.getsize(path) // 1024, "KB")
if len(sys.argv) > 2:
    cv2.imwrite(sys.argv[2], cv2.resize(np.vstack([out[..., 2], out[..., 1], out[..., 0], out[..., 3]]), (1280, 1280), interpolation=cv2.INTER_AREA))
