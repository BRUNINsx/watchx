"""Ícone do app: volante branco sobre placa verde de sinalização, com faixa de aprendiz."""
import math, pathlib, sys
from PIL import Image, ImageDraw

SAIDA = pathlib.Path(__file__).resolve().parents[2] / "assets/app"
N = 432 * 4
VERDE, BRANCO, AMARELO, PRETO = (0, 107, 77), (255, 255, 255), (255, 193, 14), (20, 24, 27)


def volante(d, cx, cy, r):
    e = r * 0.19
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=BRANCO, width=int(e))
    # Marca do volante reto, no topo.
    d.pieslice([cx - r, cy - r, cx + r, cy + r], 264, 276, fill=AMARELO)
    i = r - e
    d.pieslice([cx - i, cy - i, cx + i, cy + i], 262, 278, fill=VERDE)
    m = r * 0.30
    d.rounded_rectangle([cx - r * 0.92, cy - r * 0.10, cx + r * 0.92, cy + r * 0.12], r * 0.08, fill=BRANCO)
    d.polygon([(cx - r * 0.13, cy), (cx + r * 0.13, cy), (cx + r * 0.09, cy + r * 0.92), (cx - r * 0.09, cy + r * 0.92)], fill=BRANCO)
    d.ellipse([cx - m, cy - m, cx + m, cy + m], fill=BRANCO)
    k = m * 0.55
    d.ellipse([cx - k, cy - k, cx + k, cy + k], fill=VERDE)

def camada(fundo, escala):
    im = Image.new("RGBA", (N, N), fundo)
    d = ImageDraw.Draw(im)
    volante(d, N / 2, N / 2, N * escala)
    return im


def salva(im, nome, lado):
    im.resize((lado, lado), Image.LANCZOS).save(SAIDA / nome, optimize=True)


SAIDA.mkdir(parents=True, exist_ok=True)
salva(Image.new("RGBA", (N, N), VERDE + (255,)), "fundo.png", 432)
salva(camada((0, 0, 0, 0), 0.25), "frente.png", 432)
cheio = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(cheio)
d.rounded_rectangle([0, 0, N - 1, N - 1], N * 0.2, fill=VERDE)
d.rounded_rectangle([N * 0.045, N * 0.045, N * 0.955, N * 0.955], N * 0.165, outline=BRANCO, width=int(N * 0.022))
volante(d, N / 2, N / 2, N * 0.33)
salva(cheio, "icone.png", 192)
salva(cheio, "icone_512.png", 512)
# Uma cor só, para o tema do Android 13.
a = camada((0, 0, 0, 0), 0.25).getchannel("A")
mono = Image.new("RGBA", (N, N), (255, 255, 255, 0)); mono.putalpha(a)
salva(mono, "mono.png", 432)
