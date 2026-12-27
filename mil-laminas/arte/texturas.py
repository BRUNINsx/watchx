"""Pinta as texturas do cenário. Uso: python3 -I arte/texturas.py assets/tex"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
out = sys.argv[1]; rng = np.random.default_rng(3)
def ruido(n, oit, sem=0):
    y = np.zeros((n, n)); r = np.random.default_rng(sem)
    for o in oit:
        g = r.random((o, o)); g = np.pad(g, ((0, 1), (0, 1)), 'wrap'); u = np.linspace(0, o, n, endpoint=False); i = u.astype(int); f = u - i; f = f * f * (3 - 2 * f)
        a = g[i][:, i] * (1 - f) + g[i][:, i + 1] * f; b = g[i + 1][:, i] * (1 - f) + g[i + 1][:, i + 1] * f
        y += (a * (1 - f[:, None]) + b * f[:, None]) / o ** .8
    return (y - y.min()) / (y.max() - y.min())
# areia da arena: 124 unidades de lado, desenhada como jardim zen gasto por lutas
N = 1024; S = 2; M = N * S
yy, xx = np.mgrid[0:M, 0:M]; X = (xx / M - .5) * 124; Y = (yy / M - .5) * 124; R = np.hypot(X, Y); A = np.arctan2(Y, X)
base = np.array([226, 194, 142.]); n = ruido(M, (4, 8, 16, 32, 64), 1)
c = base[None, None] * (0.93 + .12 * n[..., None])
anel = lambda r, w: np.clip(1 - np.abs(R - r) / w, 0, 1)
sulco = (np.sin(R * 3.3 + 1.2 * n) > .55) & (R > 24) & (R < 43) & (n < .66)
c[sulco] *= .925
for r, w, k in ((60.4, 1.0, .72), (57.6, .28, .8), (45, .35, .8), (22, .45, .74), (20.6, .16, .78)): c *= (1 - (1 - k) * np.clip(anel(r, w) * 2, 0, 1))[..., None]
im = Image.fromarray(np.clip(c, 0, 255).astype('uint8')); d = ImageDraw.Draw(im, 'RGBA'); C = M / 2; U = M / 124
verm = (168, 52, 44, 215)
for i in range(24):  # marcas do aro
    a = i * np.pi / 12; r0, r1 = (46.3, 49.6 if i % 2 else 53.5); q = .012 if i % 2 else .022
    d.polygon([(C + np.cos(a - q) * r0 * U, C + np.sin(a - q) * r0 * U), (C + np.cos(a - q * .8) * r1 * U, C + np.sin(a - q * .8) * r1 * U), (C + np.cos(a + q * .8) * r1 * U, C + np.sin(a + q * .8) * r1 * U), (C + np.cos(a + q) * r0 * U, C + np.sin(a + q) * r0 * U)], fill=(120, 78, 50, 150))
for k in range(8):  # emblema: oito lâminas em flor
    a = k * np.pi / 4 + np.pi / 8; ca, sa = np.cos(a), np.sin(a); P = lambda r, s: (C + (ca * r - sa * s) * U, C + (sa * r + ca * s) * U)
    d.polygon([P(5.2, -.95), P(13.5, -1.35), P(18.6, .7), P(14, .75), P(5.2, .6)], fill=verm); d.line([P(5.6, .1), P(16.6, .25)], fill=(240, 214, 168, 200), width=int(.28 * U)); d.polygon([P(4.1, -1.7), P(5, -1.8), P(5, 1.7), P(4.1, 1.6)], fill=(120, 40, 36, 220))
d.ellipse([C - 3.3 * U, C - 3.3 * U, C + 3.3 * U, C + 3.3 * U], fill=verm); d.ellipse([C - 2.1 * U, C - 2.1 * U, C + 2.1 * U, C + 2.1 * U], fill=(236, 206, 156, 255))
for _ in range(70):  # riscos de golpes
    a = rng.uniform(0, 6.28); r = rng.uniform(6, 54); x, y = np.cos(a) * r, np.sin(a) * r; b = rng.uniform(0, 6.28); l = rng.uniform(1.5, 5); w = rng.uniform(.08, .26)
    d.polygon([(C + (x + np.cos(b) * l) * U, C + (y + np.sin(b) * l) * U), (C + (x - np.sin(b) * w) * U, C + (y + np.cos(b) * w) * U), (C + (x - np.cos(b) * l) * U, C + (y - np.sin(b) * l) * U), (C + (x + np.sin(b) * w) * U, C + (y - np.cos(b) * w) * U)], fill=(140, 96, 60, 120))
im = im.resize((N, N), Image.LANCZOS); a = np.asarray(im).astype(float); des = np.asarray(Image.fromarray((ruido(N, (24, 48, 96, 160), 5) * 255).astype('uint8'))) / 255
a *= (0.95 + .1 * des)[..., None]; Image.fromarray(np.clip(a, 0, 255).astype('uint8')).save(f'{out}/areia.webp', quality=88)
# grão que se repete (areia, pedra e grama de perto)
g = ruido(256, (8, 16, 32, 64, 128), 9); g = .5 + (g - g.mean()) * .8; Image.fromarray(np.clip(g * 255, 0, 255).astype('uint8')).save(f'{out}/grao.png')
# pedras do pátio, que se repetem
n = 512; im = Image.new('RGB', (n, n), (104, 98, 104)); d = ImageDraw.Draw(im); y = 0; k = 0
while y < n:
    h = 64; x = -(k % 2) * 48
    while x < n:
        w = int(rng.integers(72, 128)); 
        if n - (x + w) < 50: w = n - x + (-(k % 2) * 48 + 48 if False else 0)
        t = rng.uniform(.88, 1.08); cor = tuple(int(v * t) for v in (188, 178, 170)); d.rounded_rectangle([x + 3, y + 3, x + w - 3, y + h - 3], 9, fill=tuple(int(v * .8) for v in cor)); d.rounded_rectangle([x + 3, y + 3, x + w - 5, y + h - 7], 9, fill=cor); x += w
    y += h; k += 1
im.filter(ImageFilter.SMOOTH).save(f'{out}/pedra.webp', quality=88)
