"""Monta as texturas em lista do cenário a partir de fotos CC0 do Poly Haven.

Uso: python3 art_src/world/texturas.py <pasta com *_diff.jpg, *_nor_gl.jpg, *_rough.jpg>
Saída: assets/textures/mundo_cor.webp (cor, 1k por camada) e mundo_nr.webp
(normal XY + rugosidade, 512 por camada), em grade 5x5 lida pelo importador
"Texture2DArray" do Godot.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from camadas import CAMADAS, COLS, ROWS
import desenhos
import desenhos2

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/textures")
S, SN = 1024, 512

# camada -> (foto, brilho médio alvo 0..1, saturação, tinta multiplicada)
FOTOS = {
    "reboco": ("painted_plaster_wall", 0.90, 0.2, (1, 1, 1)),
    "concreto": ("concrete_wall_008", 0.72, 0.45, (1.0, 0.98, 0.95)),
    "asfalto": ("asphalt_04", 0.33, 0.25, (0.97, 0.98, 1.04)),
    "paralelepipedo": ("cobblestone_square", 0.50, 0.9, (1.03, 1.0, 0.95)),
    "calcada": ("concrete_tiles_02", 0.62, 0.4, (1.03, 1.0, 0.96)),
    "telha": ("clay_roof_tiles_02", 0.50, 0.82, (1.0, 0.97, 0.95)),
    "madeira": ("wood_planks", 0.56, 0.75, (1, 1, 1)),
    "metal": ("blue_metal_plate", 0.88, 0.0, (1, 1, 1)),
    "ondulado": ("worn_corrugated_iron", 0.70, 0.6, (1, 1, 1)),
    "tijolo": ("large_red_bricks", 0.56, 0.85, (1, 1, 1)),
    "grama": ("leafy_grass", 0.50, 0.9, (0.86, 1.12, 0.62)),
    "terra": ("dirt_floor", 0.58, 0.85, (1, 0.97, 0.93)),
    "areia": ("coast_sand_01", 0.74, 0.55, (1.10, 1.0, 0.82)),
    "pedra": ("rustic_stone_wall", 0.52, 0.7, (1, 1, 1)),
    "rocha": ("cliff_side", 0.62, 0.62, (1.0, 0.98, 0.96)),
    "neve": ("snow_02", 0.93, 0.3, (0.985, 1.0, 1.02)),
    "seco": ("dry_ground_01", 0.62, 0.9, (1.06, 1.0, 0.92)),
}
# Quanto a normal de cada foto aparece.
FORCA = {"asfalto": 0.8, "grama": 0.7, "areia": 0.6, "metal": 0.5, "telha": 1.3}
# Contraste local em torno da média (abaixo de 1 disfarça a repetição).
CONTRASTE = {"reboco": 1.15, "metal": 0.6, "grama": 0.85, "areia": 0.7, "terra": 0.75, "concreto": 1.1, "neve": 0.45, "seco": 0.8, "rocha": 1.25}


def foto(nome, mapa, lado):
    im = Image.open(os.path.join(SRC, f"{nome}_{mapa}.jpg")).convert("RGB")
    return np.asarray(im.resize((lado, lado), Image.LANCZOS), np.float32) / 255.0


def tratar(a, brilho, sat, tinta, contraste):
    lum = a @ np.array([0.299, 0.587, 0.114], np.float32)
    a = lum[..., None] + (a - lum[..., None]) * sat
    # Tira manchas grandes, que denunciam a repetição de longe.
    baixo = np.asarray(Image.fromarray((lum * 255).astype(np.uint8)).resize((4, 4), Image.BOX)
                       .resize((S, S), Image.BICUBIC), np.float32) / 255.0
    a = a * (0.5 + 0.5 * lum.mean() / np.maximum(baixo, 0.05))[..., None]
    a = a * (brilho / max(float((a @ np.array([0.299, 0.587, 0.114])).mean()), 1e-3))
    a = brilho + (a - brilho) * contraste
    return np.clip(a * np.array(tinta, np.float32), 0, 1)


def main():
    cor = np.zeros((ROWS * S, COLS * S, 3), np.float32)
    nr = np.zeros((ROWS * SN, COLS * SN, 3), np.float32)
    nr[..., :2], nr[..., 2] = 0.5, 0.75
    for nome, (i, _m, _k) in CAMADAS.items():
        y, x = divmod(i, COLS)
        if nome in FOTOS:
            f, brilho, sat, tinta = FOTOS[nome]
            a = tratar(foto(f, "diff", S), brilho, sat, tinta, CONTRASTE.get(nome, 1.0))
            n = foto(f, "nor_gl", SN)
            r = foto(f, "rough", SN)[..., 0]
            b = np.dstack([0.5 + (n[..., :2] - 0.5) * FORCA.get(nome, 1.0), r])
        else:
            a, b = getattr(desenhos if hasattr(desenhos, nome) else desenhos2, nome)(S, SN)
        cor[y * S:(y + 1) * S, x * S:(x + 1) * S] = a
        nr[y * SN:(y + 1) * SN, x * SN:(x + 1) * SN] = b
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(cor, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "mundo_cor.webp"), quality=90)
    Image.fromarray((np.clip(nr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "mundo_nr.webp"), quality=94)


main()
