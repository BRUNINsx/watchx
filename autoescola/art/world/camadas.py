"""Camadas da textura em lista do cenário. nome -> (índice, metros por repetição).

Camadas de recorte (placas, janelas...) usam UV 0..1 da folha inteira.
"""
COLUNAS, LINHAS = 6, 4
LADO = 1024

CAMADAS = {
    "liso": (0, 3.0), "asfalto": (1, 4.0), "concreto": (2, 4.0), "ladrilho": (3, 3.0), "reboco": (4, 4.0), "bloco": (5, 1.6),
    "telha": (6, 2.4), "grama": (7, 5.0), "terra": (8, 6.0), "chapa": (9, 2.4), "madeira": (10, 2.0), "janelas": (11, 1.0),
    "portas": (12, 1.0), "regulam": (13, 1.0), "advert": (14, 1.0), "nomes": (15, 1.0), "letreiros": (16, 1.0), "vitrines": (17, 1.0),
    "mosaico": (18, 4.0), "barranco": (19, 8.0), "pedras": (20, 2.5), "tinta": (21, 3.0), "sombra": (22, 1.0), "avisos": (23, 1.0),
}
