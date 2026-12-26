"""Texturas: cada tecido vira cinza normalizado (a cor vem do jogo) e guarda no alfa quanto a tinta vale."""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import uniform_filter

MEDIA = 0.55   # claridade linear média do que é tingido; o shader divide por ela


def lin(a):
    return np.power(np.clip(a, 0, 1), 2.2)


def srgb(a):
    return np.power(np.clip(a, 0, 1), 1 / 2.2)


def abre(p, lado=None, modo="RGB"):
    im = Image.open(p)
    im = im.convert("RGBA").convert(modo) if im.mode in ("P", "LA") else im.convert(modo)
    if lado:
        im = im.resize((lado, lado) if np.isscalar(lado) else lado, Image.LANCZOS)
    return np.asarray(im).astype(float) / 255


def mapa(p, lado, campo=None):
    """Desenha a peça na UV. Devolve (máscara, campo por pixel); `campo` é por ponto (n, k)."""
    M = np.zeros((lado, lado), bool)
    C = np.zeros((lado, lado, campo.shape[1])) if campo is not None else None
    U = np.stack([p.UV[:, :, 0] * lado, (1 - p.UV[:, :, 1]) * lado], 2)
    for t in range(len(p.T)):
        a, b, c = U[t]
        x0, y0 = np.floor(U[t].min(0)).astype(int) - 1
        x1, y1 = np.ceil(U[t].max(0)).astype(int) + 2
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, lado), min(y1, lado)
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if x1 <= x0 or y1 <= y0 or abs(d) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        u = ((gx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (gy - a[1])) / d
        v = ((b[0] - a[0]) * (gy - a[1]) - (gx - a[0]) * (b[1] - a[1])) / d
        e = 0.6 / max(abs(d) ** 0.5, 1)
        m = (u >= -e) & (v >= -e) & (u + v <= 1 + e)
        M[y0:y1, x0:x1] |= m
        if C is not None:
            f = campo[p.T[t]]
            C[y0:y1, x0:x1][m] = ((1 - u - v)[..., None] * f[0] + u[..., None] * f[1] + v[..., None] * f[2])[m]
    return M, C


def sangra(img, M, passos=5):
    """Espalha a cor para fora da máscara, para o mipmap não puxar o fundo."""
    a = img.copy()
    k = M.copy()
    r = 1
    for _ in range(passos):
        w = _borra(k, r)
        b = np.stack([_borra(a[..., i] * k, r) for i in range(a.shape[2])], 2)
        novo = ~k & (w > 0.004)
        a[novo] = b[novo] / w[novo][:, None]
        k |= novo
        r *= 2
    a[~k] = a[M].mean(0)
    return a


def _borra(x, r):
    return uniform_filter(np.asarray(x, float), 2 * r + 1, mode="nearest")


def tingivel(rgb, M, contraste=1.0, ao=None):
    """RGB sRGB -> cinza sRGB com média MEDIA em linear dentro da máscara."""
    L = lin(rgb) @ [0.30, 0.59, 0.11]
    L = (L / max(L[M].mean(), 1e-4)) ** contraste
    L = L / L[M].mean() * MEDIA
    if ao is not None:
        L = L * ao
    return srgb(np.repeat(L[..., None], 3, 2))


def grava(pasta, nome, cor, alfa, M=None, normal=None, lado_normal=None):
    if M is not None:
        cor = sangra(np.dstack([cor, alfa]), M)
        cor, alfa = cor[..., :3], cor[..., 3]
    a = np.dstack([np.clip(cor, 0, 1), np.clip(alfa, 0, 1)])
    Image.fromarray((a * 255 + 0.5).astype("u1"), "RGBA").save(os.path.join(pasta, nome + "_cor.png"), optimize=True)
    if normal is not None:
        n = Image.fromarray((np.clip(normal, 0, 1) * 255 + 0.5).astype("u1"), "RGB")
        if lado_normal:
            n = n.resize((lado_normal, lado_normal), Image.LANCZOS)
        n.save(os.path.join(pasta, nome + "_normal.png"), optimize=True)


def relevo(altura, M, forca):
    """Mapa normal a partir de um mapa de altura."""
    gy, gx = np.gradient(altura)
    n = np.dstack([-gx * forca, gy * forca, np.ones_like(altura)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    n = n * 0.5 + 0.5
    n[~M] = [0.5, 0.5, 1]
    return n
