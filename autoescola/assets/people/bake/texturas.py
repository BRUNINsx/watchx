"""Junta as texturas do voluntário (projeto TOMBO) em duas folhas 4x5, uma
camada por peça, para o Texture2DArray de src/people/pessoa.gdshader.
Uso: python3 texturas.py <tombo>/assets/characters/tex <autoescola>/assets/people"""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

src, out = sys.argv[1], sys.argv[2]
N, COLS, ROWS = 512, 4, 5
LAYERS = ["pele_rosto", "detalhe", "pele_corpo", "traje_camiseta", "traje_sueter", "traje_jaqueta", "traje_camisa",
          "traje_cargo", "traje_moletom", "sapato_tenis", "sapato_bota", "sapato_cano", "cabelo_curto", "cabelo_afro",
          "cabelo_comprido", "palha", "liso"]
FIO = {"cabelo_curto", "cabelo_afro", "cabelo_comprido"}


def load(name, mode):
    return np.asarray(Image.open(f"{src}/{name}.png").convert(mode)).astype(np.float32)


def shrink(a):
    chans = [np.asarray(Image.fromarray(a[..., c]).resize((N, N), Image.LANCZOS)) for c in range(a.shape[2])]
    return np.clip(np.stack(chans, -1), 0, 255)


def no_logo(rgb):
    """Apaga a estampa do outro projeto: pano liso vindo de logo abaixo dela."""
    for x0, x1 in ((330, 432), (690, 800)) if rgb.shape[0] == 900 else ((110, 262), (478, 625)):
        rgb[118:252, x0:x1] = rgb[262:396, x0:x1] * 0 + ndimage.uniform_filter(rgb[262:396, x0:x1], (31, 31, 0))
    return rgb


cor = np.zeros((ROWS * N, COLS * N, 4), np.uint8)
nor = np.zeros((ROWS * N, COLS * N, 3), np.uint8)
nor[:] = (128, 128, 255)
for k, name in enumerate(LAYERS):
    a = load(name + "_cor", "RGBA") if name != "liso" else np.full((N, N, 4), 255, np.float32) * np.array([.762, .762, .762, 1], np.float32)
    if name == "traje_camiseta":
        a[..., :3] = no_logo(a[..., :3])
        a[118:252, 100:640, 3] = 255
    if name == "detalhe":
        eye = a[:512, :512, :3]            # íris castanho-escura no lugar do vermelho
        red = np.clip((eye[..., 0] - eye[..., 1] - 45) / 60, 0, 1)[..., None]
        lum = eye.mean(-1, keepdims=True)
        a[:512, :512, :3] = eye * (1 - red) + lum * np.array([1.05, .72, .48]) * red
    if name in FIO or name == "detalhe":
        solid = a[..., 3] > 100            # sem halo preto na borda do fio
        idx = ndimage.distance_transform_edt(~solid, return_distances=False, return_indices=True)
        a[..., :3] = a[..., :3][tuple(idx)]
    y, x = k // COLS * N, k % COLS * N
    cor[y:y + N, x:x + N] = shrink(a).round()
    try:
        n = load(name + "_normal", "RGB")
        if name == "traje_camiseta":
            n[118:252, 100:640] = (128, 128, 255)
        nor[y:y + N, x:x + N] = shrink(n).round()
    except FileNotFoundError:
        pass
Image.fromarray(cor).save(f"{out}/pessoas_cor.webp", quality=92, alpha_quality=95, method=6, exact=True)
Image.fromarray(nor).save(f"{out}/pessoas_normal.webp", quality=88, method=6)
