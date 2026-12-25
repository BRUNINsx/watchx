"""Camadas da textura em lista usada por todo o cenário (um material só).

nome -> (índice, metros por repetição, metálico)
O índice vai no UV2.x do vértice; o UV já sai em "repetições".
"""
CAMADAS = {
    "liso": (0, 2.0, 0.0),
    "reboco": (1, 3.0, 0.0),
    "concreto": (2, 3.5, 0.0),
    "asfalto": (3, 4.0, 0.0),
    "paralelepipedo": (4, 2.2, 0.0),
    "calcada": (5, 3.0, 0.0),
    "calcadao": (6, 4.8, 0.0),
    "telha": (7, 2.6, 0.0),
    "madeira": (8, 1.8, 0.0),
    "metal": (9, 2.0, 0.55),
    "ondulado": (10, 2.0, 0.35),
    "tijolo": (11, 2.0, 0.0),
    "grama": (12, 3.5, 0.0),
    "terra": (13, 3.0, 0.0),
    "areia": (14, 5.0, 0.0),
    "placas": (15, 1.0, 0.0),
    "azulejo": (16, 1.2, 0.0),
    "pedra": (17, 2.6, 0.0),
    "vidro": (18, 1.0, 0.0),
    "mural": (19, 1.0, 0.0),
}
COLS, ROWS = 5, 4

# Recortes da camada "placas" (x, y, largura, altura em pixels de 1024).
PLACAS = {
    "alvo": (0, 0, 384, 384),
    "instituto": (384, 0, 640, 128),
    "faixa": (384, 128, 640, 64),
    "boteco": (384, 192, 320, 96),
    "padaria": (704, 192, 320, 96),
    "farmacia": (384, 288, 320, 96),
    "mercadinho": (704, 288, 320, 96),
    "borracharia": (0, 384, 320, 96),
    "lanches": (320, 384, 320, 96),
    "barbearia": (640, 384, 256, 96),
    "acai": (896, 384, 128, 96),
    "pare": (0, 480, 128, 128),
    "ladeira": (128, 480, 128, 128),
    "atencao": (256, 480, 128, 128),
    "seta": (384, 480, 128, 128),
    "boliche": (512, 480, 512, 64),
    "martelos": (512, 544, 512, 64),
    "demolicao": (0, 608, 512, 64),
    "rampa": (512, 608, 512, 64),
    "estacionamento": (0, 672, 512, 64),
    "telhados": (512, 672, 512, 64),
    "cartaz_a": (0, 736, 192, 288),
    "cartaz_b": (192, 736, 192, 288),
    "cartaz_c": (384, 736, 192, 288),
    "fragil": (576, 736, 128, 128),
    "inflamavel": (704, 736, 128, 128),
    "melancia": (832, 736, 192, 128),
    "tv": (576, 864, 160, 160),
    "xadrez": (736, 864, 160, 160),
    "logo": (896, 864, 128, 160),
}
