"""Céu dos mapas novos a partir do JPG já tonemapeado do Poly Haven (CC0).

Uso: python3 ceu_foto.py foto.jpg saida.webp sol_x sol_z [ganho_r ganho_g ganho_b] [saturacao]
Gira o panorama para o clarão ficar no azimute da DirectionalLight do mapa."""
import math
import sys

import numpy as np
from PIL import Image, ImageFilter

Image.MAX_IMAGE_PIXELS = None
L, A = 2048, 1024
foto = Image.open(sys.argv[1]).convert("RGB").resize((L, A), Image.LANCZOS)
sx, sz = float(sys.argv[3]), float(sys.argv[4])
ganho = np.array([float(v) for v in sys.argv[5:8]] or [1.0, 1.0, 1.0], np.float32)
sat = float(sys.argv[8]) if len(sys.argv) > 8 else 1.15

luz = np.asarray(foto.convert("L").resize((512, 256)).filter(ImageFilter.GaussianBlur(5)), np.float32)[:122]
y0, x0 = np.unravel_index(luz.argmax(), luz.shape)
u = (math.atan2(sx, -sz) / (2 * math.pi)) % 1.0
im = np.asarray(foto, np.float32) / 255.0
im = np.roll(im, int((u - x0 / 512) * L), 1)
lum = im.mean(-1, keepdims=True)
im = np.clip((lum + (im - lum) * sat) * ganho, 0, 1)
Image.fromarray((im * 255 + 0.5).astype(np.uint8)).save(sys.argv[2], quality=86)
print("elevacao do sol na foto: %.0f graus" % (90 - y0 / 256 * 180))
