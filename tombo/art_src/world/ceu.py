"""Panorama do céu a partir do HDRI wasteland_clouds_puresky (Poly Haven, CC0).
Uso: python3 ceu.py wc.raw saida.webp   (raw = gbrpf32le 4096x2048, via ffmpeg)"""
import sys

import numpy as np
from PIL import Image

L, A = 4096, 2048
g, b, r = np.fromfile(sys.argv[1], np.float32).reshape(3, A, L)
im = np.stack([r, g, b], -1)
im = np.roll(im, 146, 1)                      # brilho do sol no azimute da DirectionalLight
ref = np.percentile(im[: A // 2].mean(-1), 60)
im = im / ref * 0.42
lum = im.mean(-1, keepdims=True)
im = im * (1 + lum / 9.0) / (1 + lum) * 1.25   # comprime o sol sem estourar as nuvens
lum = im.mean(-1, keepdims=True)
im = lum + (im - lum) * (1.35 - 0.95 * np.clip((lum - 0.55) / 0.45, 0, 1))   # mais cor, menos no clarão
v = np.linspace(0, 1, A)[:, None, None]
quente = np.exp(-((v - 0.49) / 0.09) ** 2)
im = im * (1 + quente * np.array([0.22, 0.08, -0.10]))
im = np.maximum(im, 0)
im = im / np.maximum(im.max(-1, keepdims=True), 1.0) * 0.6 + np.clip(im, 0, 1) * 0.4
srgb = np.where(im <= 0.0031308, im * 12.92, 1.055 * np.power(np.maximum(im, 1e-6), 1 / 2.4) - 0.055)
Image.fromarray((np.clip(srgb, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((3072, 1536), Image.LANCZOS).save(sys.argv[2], quality=88)
