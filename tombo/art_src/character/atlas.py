"""Atlas único do personagem (2048²). RGB = desenho, A = quanto a cor trocável pinta ali.
Uso: python -I atlas.py  -> assets/characters/voluntario_atlas.png"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJETO = os.path.dirname(os.path.dirname(AQUI))
LADO = 2048
TINTA = (20, 22, 27)
PAPEL = (244, 241, 232)
AMARELO = (255, 194, 26)
VERMELHO = (230, 60, 48)

# Retângulos em pixels: x, y, largura, altura.
PX = {
    "branco": (2000, 8, 40, 40),
    **{"boca_%d" % i: (8 + (i % 5) * 392, 8 + (i // 5) * 264, 384, 256) for i in range(10)},
    **{"olho_%d" % i: (8 + i * 328, 544, 320, 320) for i in range(4)},
    "camiseta_f": (8, 880, 512, 576), "moletom_f": (528, 880, 512, 576), "colete_f": (1048, 880, 512, 576),
    "camiseta_c": (8, 1464, 512, 576), "colete_c": (528, 1464, 512, 576), "moletom_c": (1048, 1464, 512, 576),
    "capacete": (1328, 544, 320, 320), "bone": (1656, 544, 384, 320),
    "palha": (1576, 880, 464, 232), "jeans": (1576, 1120, 464, 336),
    "tenis": (1576, 1464, 464, 200), "cone": (1576, 1672, 464, 368),
}
REG = {k: (x / LADO, y / LADO, (x + w) / LADO, (y + h) / LADO) for k, (x, y, w, h) in PX.items()}
BRANCO = ((PX["branco"][0] + 20) / LADO, (PX["branco"][1] + 20) / LADO)
BOCAS = ["neutro", "feliz", "susto", "dor", "tonto", "riso", "confiante", "o", "triste", "bravo"]
OLHOS = ["normal", "susto", "tonto", "fechado"]
PASSO_BOCA = (392 / LADO, 264 / LADO)
PASSO_OLHO = 328 / LADO
E = 4  # superamostragem


def fonte(t):
    return ImageFont.truetype(os.path.join(PROJETO, "assets/fonts/barlow-condensed-800i.woff2"), t)


def tela(w, h):
    return Image.new("RGBA", (w * E, h * E), (255, 255, 255, 255))


def cor(c):
    return (*c, 0)


def curva(p0, p1, p2, n=40):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]) for t in [i / n for i in range(n + 1)]]


def traco(d, pts, larg, c):
    pts = [(x * E, y * E) for x, y in pts]
    r = larg * E / 2
    d.line(pts, fill=c, width=int(larg * E), joint="curve")
    for x, y in (pts[0], pts[-1]):
        d.ellipse((x - r, y - r, x + r, y + r), fill=c)


def boca(nome):
    """Lábios e boca. O contorno usa tinta multiplicada pela pele (alfa alto): serve em todo tom."""
    w, h = PX["boca_0"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    L, LAB, LAB2 = (112, 52, 48, 255), (222, 138, 128, 255), (232, 156, 144, 255)
    IN, LING, DENTE = cor((96, 20, 32)), cor((226, 96, 98)), cor((250, 247, 240))
    cx, cy = w / 2, h / 2 - 3

    def pinta(pts, c, borra=5):
        """Mancha de lábio com borda macia."""
        m = Image.new("L", im.size, 0)
        ImageDraw.Draw(m).polygon([(x * E, y * E) for x, y in pts], fill=255)
        im.paste(Image.new("RGBA", im.size, c), (0, 0), m.filter(ImageFilter.GaussianBlur(borra * E / 2)))

    def labios(larg, canto, meio):
        """Boca fechada: a linha passa pelos cantos (subida `canto`) e pelo meio (descida `meio`)."""
        linha = curva((cx - larg, cy - canto), (cx, cy + 2 * meio + canto), (cx + larg, cy - canto))
        y = lambda x: linha[int(np.clip((x - cx + larg) / (2 * larg), 0, 1) * 40)][1]
        t = [i / 24 * 2 - 1 for i in range(25)]
        arco = [(cx + larg * k, y(cx + larg * k) - 27 * (1 - abs(k) ** 2.4) * (1 - 0.22 * math.exp(-(k / 0.13) ** 2))) for k in t]
        base = [(cx + larg * 0.94 * k, y(cx + larg * k) + 39 * (1 - abs(k) ** 2.2)) for k in t]
        pinta(arco + linha[::-1], LAB)
        pinta(linha + base[::-1], LAB2)
        pinta([(cx - 26, y(cx) + 13), (cx + 26, y(cx) + 13), (cx + 18, y(cx) + 23), (cx - 18, y(cx) + 23)], (255, 205, 196, 255), 9)
        for i in range(40):
            k = abs(i / 20 - 1)
            traco(ImageDraw.Draw(im), linha[i:i + 2], 7 - 3.2 * k, L)

    def aberta(contorno, lingua=None, dentes=None, labio=15):
        """Cavidade recortada, com lábio em volta."""
        gx = [(cx + (x - cx) * (1 + labio / 110), cy + (y - cy) * (1 + labio / 62)) for x, y in contorno]
        pinta(gx, LAB)
        m = Image.new("L", im.size, 0)
        ImageDraw.Draw(m).polygon([(x * E, y * E) for x, y in contorno], fill=255)
        c = Image.new("RGBA", im.size, IN)
        cd = ImageDraw.Draw(c)
        if lingua:
            cd.ellipse([v * E for v in lingua], fill=LING)
            traco(cd, [((lingua[0] + lingua[2]) / 2, lingua[1] + 10), ((lingua[0] + lingua[2]) / 2, lingua[3])], 4, cor((196, 72, 78)))
        if dentes:
            cd.rounded_rectangle([v * E for v in dentes], radius=14 * E, fill=DENTE)
            for k in range(1, 6):
                x = dentes[0] + (dentes[2] - dentes[0]) * k / 6
                traco(cd, [(x, dentes[1]), (x, dentes[3] - 5)], 2, cor((214, 206, 200)))
        im.paste(c, (0, 0), m)
        traco(ImageDraw.Draw(im), contorno + contorno[:2], 5, L)
    if nome == "neutro":
        labios(100, 18, 8)
    elif nome == "confiante":
        labios(98, 14, 6)
        im = im.transform(im.size, Image.AFFINE, (1, 0, 0, 0.16, 1, -0.16 * cx * E), Image.BICUBIC, fillcolor=(255, 255, 255, 255))
        traco(ImageDraw.Draw(im), curva((cx + 80, cy - 34), (cx + 95, cy - 26), (cx + 92, cy - 6)), 5, (150, 84, 76, 255))
    elif nome == "triste":
        labios(86, -14, -12)
    elif nome in ("feliz", "riso"):
        a = 1.10 if nome == "feliz" else 1.18
        top = curva((cx - 94 * a, cy - 34), (cx, cy - 14), (cx + 94 * a, cy - 34))
        fd = 56 if nome == "feliz" else 82
        bot = curva((cx + 94 * a, cy - 34), (cx + 88, cy + fd), (cx, cy + fd)) + curva((cx, cy + fd), (cx - 88, cy + fd), (cx - 94 * a, cy - 34))
        aberta(top + bot, (cx - 46, cy + 18, cx + 46, cy + 118), (cx - 92, cy - 60, cx + 92, cy - 1), 11)
        for s in (-1, 1):
            traco(ImageDraw.Draw(im), curva((cx + s * 94 * a + s * 6, cy - 50), (cx + s * (94 * a + 17), cy - 38), (cx + s * (94 * a + 12), cy - 18)), 5, (150, 84, 76, 255))
    elif nome == "susto":
        el = [(cx + 46 * math.cos(t) * (1 + 0.12 * math.sin(t)), cy + 6 + 74 * math.sin(t)) for t in [i * math.tau / 60 for i in range(61)]]
        aberta(el, (cx - 34, cy + 34, cx + 34, cy + 126), (cx - 30, cy - 90, cx + 30, cy - 50), 13)
    elif nome in ("dor", "bravo"):
        k = 0.96 if nome == "dor" else 0.8
        el = []
        for i in range(61):
            t = i * math.tau / 60
            c, s = math.cos(t), math.sin(t)
            el.append((cx + 90 * k * math.copysign(abs(c) ** 0.45, c), cy + 4 + 34 * k * math.copysign(abs(s) ** 0.5, s) + 7 * math.sin(c * 5)))
        aberta(el, None, (cx - 110, cy - 60, cx + 110, cy + 60), 13)
        d = ImageDraw.Draw(im)
        for x in range(-3, 4):
            traco(d, [(cx + x * 26 * k, cy - 26 * k), (cx + x * 25 * k, cy + 32 * k)], 3, cor((196, 180, 176)))
        traco(d, [(cx + 82 * k * (i / 10 - 1), cy + 5 + 6 * math.sin((i / 10 - 1) * 5)) for i in range(21)], 4, cor((120, 70, 66)))
        traco(d, el + el[:2], 5, L)
    elif nome == "tonto":
        pinta([(cx - 90 + i * 4.5, cy - 20 + 12 * math.sin(i * 0.47)) for i in range(41)] + [(cx + 90 - i * 4.5, cy + 26 + 12 * math.sin((40 - i) * 0.47)) for i in range(41)], LAB, 7)
        d = ImageDraw.Draw(im)
        ling = curva((cx + 12, cy + 6), (cx + 10, cy + 80), (cx + 42, cy + 78)) + curva((cx + 42, cy + 78), (cx + 74, cy + 72), (cx + 62, cy + 2))
        d.polygon([(x * E, y * E) for x, y in ling], fill=LING)
        traco(d, ling, 5, L)
        traco(d, [(cx + 38, cy + 20), (cx + 40, cy + 54)], 4, cor((190, 66, 70)))
        traco(d, [(cx - 90 + i * 4.5, cy + 12 * math.sin(i * 0.47)) for i in range(41)], 8, L)
    elif nome == "o":
        aberta([(cx + 26 * math.cos(t), cy + 4 + 30 * math.sin(t)) for t in [i * math.tau / 50 for i in range(51)]], None, None, 15)
    return im


def olho(nome):
    w, h = PX["olho_0"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, *im.size), fill=cor((250, 249, 246)))
    cx, cy = w / 2 * E, h / 2 * E

    def disco(r, c, dx=0, dy=0):
        d.ellipse((cx + (dx - r) * E, cy + (dy - r) * E, cx + (dx + r) * E, cy + (dy + r) * E), fill=cor(c))
    if nome == "tonto":
        for k in range(2):
            pts = []
            for i in range(200):
                t = i / 199 * math.tau * 2.4
                r = 5 + 52 * i / 199
                pts.append((w / 2 + r * math.cos(t + k * math.pi), h / 2 + r * math.sin(t + k * math.pi)))
            traco(d, pts, 9, cor((60, 34, 26)))
        return im
    r = 56 if nome == "normal" else 34
    disco(r, (44, 24, 18))
    disco(r - 6, (122, 70, 38))
    # Luz na parte de baixo da íris, como lente.
    brilho = Image.new("L", im.size, 0)
    bd = ImageDraw.Draw(brilho)
    bd.ellipse((cx - (r - 9) * E, cy - (r - 20) * E, cx + (r - 9) * E, cy + (r - 8) * E), fill=150)
    brilho = brilho.filter(ImageFilter.GaussianBlur(9 * E))
    lim = Image.new("L", im.size, 0)
    ImageDraw.Draw(lim).ellipse((cx - (r - 6) * E, cy - (r - 6) * E, cx + (r - 6) * E, cy + (r - 6) * E), fill=255)
    im.paste(Image.new("RGBA", im.size, cor((196, 126, 64))), (0, 0), Image.composite(brilho, Image.new("L", im.size, 0), lim))
    d = ImageDraw.Draw(im)
    disco(r * 0.54, (16, 12, 14))
    disco(r * 0.27, (255, 255, 255), -r * 0.34, -r * 0.40)
    disco(r * 0.13, (255, 255, 255), r * 0.36, r * 0.34)
    return im


def alvo(d, cx, cy, r, claro=PAPEL, escuro=TINTA, borda=None):
    b = [(cx - r) * E, (cy - r) * E, (cx + r) * E, (cy + r) * E]
    d.ellipse(b, fill=cor(borda or escuro))
    q = r * 0.86
    b = [(cx - q) * E, (cy - q) * E, (cx + q) * E, (cy + q) * E]
    d.pieslice(b, 0, 360, fill=cor(claro))
    d.pieslice(b, 180, 270, fill=cor(escuro))
    d.pieslice(b, 0, 90, fill=cor(escuro))


def texto(im, t, cx, cy, tam, c, larg=None):
    f = fonte(tam * E)
    bb = f.getbbox(t)
    m = Image.new("L", (bb[2] + 8, bb[3] + 8), 0)
    ImageDraw.Draw(m).text((0, 0), t, font=f, fill=255)
    m = m.crop(m.getbbox())
    if larg:
        m = m.resize((int(larg * E), int(m.height * larg * E / m.width)))
    im.paste(Image.new("RGBA", m.size, cor(c)), (int(cx * E - m.width / 2), int(cy * E - m.height / 2)), m)


def faixa_alerta(im, x0, y0, x1, y1, passo=44, c1=AMARELO, c2=TINTA):
    reg = Image.new("RGBA", (int((x1 - x0) * E), int((y1 - y0) * E)), cor(c1))
    d = ImageDraw.Draw(reg)
    h = y1 - y0
    for x in range(int(-h - passo), int(x1 - x0 + passo), passo):
        d.polygon([(x * E, h * E), ((x + passo / 2) * E, h * E), ((x + passo / 2 + h) * E, 0), ((x + h) * E, 0)], fill=cor(c2))
    im.paste(reg, (int(x0 * E), int(y0 * E)))


def roupa(nome):
    w, h = PX[nome][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    if nome == "camiseta_f":
        texto(im, "TOMBO", w / 2, 210, 120, PAPEL, 226)
        alvo(d, w / 2, 300, 34)
        d.rounded_rectangle([140 * E, 296 * E, 212 * E, 304 * E], 4 * E, fill=cor(PAPEL))
        d.rounded_rectangle([300 * E, 296 * E, 372 * E, 304 * E], 4 * E, fill=cor(PAPEL))
    elif nome == "camiseta_c":
        texto(im, "VOLUNTÁRIO", w / 2, 170, 60, PAPEL, 200)
        texto(im, "07", w / 2, 270, 150, PAPEL, 120)
    elif nome == "moletom_f":
        texto(im, "INSTITUTO", w / 2, 196, 44, PAPEL, 140)
        texto(im, "TOMBO", w / 2, 242, 100, PAPEL, 190)
        # Bolso canguru: costura e boca escura, tingidas com o tecido.
        cx, s1, s2 = w / 2, (120, 120, 128, 255), (172, 172, 180, 255)
        for k in (-1, 1):
            traco(d, curva((cx + k * 74, 424), (cx + k * 82, 476), (cx + k * 112, 508)), 7, s1)
            traco(d, curva((cx + k * 66, 426), (cx + k * 73, 480), (cx + k * 104, 516)), 3, s2)
            traco(d, [(cx + k * 112, 508), (cx + k * 112, 546)], 4, s2)
        traco(d, [(cx - 74, 424), (cx + 74, 424)], 4, s1)
        traco(d, [(cx - 72, 431), (cx + 72, 431)], 2, s2)
    elif nome == "moletom_c":
        pass
    elif nome == "colete_f":
        for x0, x1 in ((0, 238), (274, 512)):
            faixa_alerta(im, x0, 430, x1, 474, 40)
        for x in (166, 346):
            d.rectangle([(x - 17) * E, 0, (x + 17) * E, 430 * E], fill=cor((228, 232, 226)))
            d.rectangle([(x - 17) * E, 0, (x - 13) * E, 430 * E], fill=cor(TINTA))
            d.rectangle([(x + 13) * E, 0, (x + 17) * E, 430 * E], fill=cor(TINTA))
        d.rectangle([(w / 2 - 6) * E, 0, (w / 2 + 6) * E, h * E], fill=cor(TINTA))
        for y in range(0, h, 9):
            d.rectangle([(w / 2 - 3) * E, y * E, (w / 2 + 3) * E, (y + 4) * E], fill=cor((170, 172, 178)))
        d.rounded_rectangle([186 * E, 236 * E, 244 * E, 280 * E], 6 * E, fill=cor(PAPEL))
        texto(im, "TOMBO", 215, 251, 22, TINTA, 48)
        texto(im, "Nº 07", 215, 269, 14, VERMELHO, 30)
    elif nome == "colete_c":
        faixa_alerta(im, 0, 430, w, 474, 40)
        alvo(d, w / 2, 286, 104)
        texto(im, "INSTITUTO TOMBO", w / 2, 152, 40, TINTA, 200)
    return im


def capacete():
    w, h = PX["capacete"][2:]
    im = tela(w, h)
    alvo(ImageDraw.Draw(im), w / 2, h / 2, 118)
    return im


def bone():
    w, h = PX["bone"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    alvo(d, w / 2, 128, 60, PAPEL, TINTA, AMARELO)
    texto(im, "TOMBO", w / 2, 226, 60, PAPEL, 160)
    return im


def palha():
    w, h = PX["palha"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, *im.size), fill=cor((226, 186, 106)))
    for j in range(0, h // 13 + 1):
        for i in range(0, w // 26 + 2):
            x, y = i * 26 - (13 if j % 2 else 0), j * 13
            c = (240, 206, 132) if (i + j) % 3 else (214, 170, 90)
            d.rounded_rectangle([(x + 1) * E, (y + 1) * E, (x + 24) * E, (y + 11) * E], 5 * E, fill=cor(c))
    return im


def jeans():
    """Bolsos traseiros e costuras, tingidos junto com o tecido (A alto)."""
    w, h = PX["jeans"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    linha = (214, 150, 70, 60)
    esc = (196, 196, 204, 255)
    for cx in (w * 0.27, w * 0.73):
        q = [(cx - 56, 90), (cx + 56, 90), (cx + 52, 196), (cx, 224), (cx - 52, 196)]
        d.polygon([(x * E, y * E) for x, y in q], fill=(236, 236, 242, 255))
        for k, c in ((0, esc), (5, linha)):
            z = [(cx + (x - cx) * (1 - k / 56), 155 + (y - 155) * (1 - k / 60)) for x, y in q]
            traco(d, z + z[:1], 3, c)
        traco(d, curva((cx - 48, 120), (cx, 150), (cx + 48, 120)), 3, linha)
    return im


def tenis():
    w, h = PX["tenis"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    for k in (0, 1):
        x = 150 + k * 52
        d.polygon([(p * E, q * E) for p, q in ((x, 150), (x + 30, 150), (x + 78, 50), (x + 48, 50))], fill=cor(PAPEL))
    return im


def cone():
    w, h = PX["cone"][2:]
    im = tela(w, h)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, *im.size), fill=cor((255, 104, 32)))
    for y0, y1 in ((96, 156), (214, 276)):
        d.rectangle([0, y0 * E, w * E, y1 * E], fill=cor((250, 248, 240)))
    return im


def gera(saida):
    a = Image.new("RGBA", (LADO, LADO), (255, 255, 255, 255))

    def poe(reg, im):
        x, y, w, h = PX[reg]
        # Alfa aqui é máscara de tinta, não transparência: reduz separado para não premultiplicar.
        a.paste(Image.merge("RGBA", [b.resize((w, h), Image.LANCZOS) for b in im.split()]), (x, y))
    for i, n in enumerate(BOCAS):
        poe("boca_%d" % i, boca(n))
    for i, n in enumerate(OLHOS):
        poe("olho_%d" % i, olho(n))
    for n in ("camiseta_f", "camiseta_c", "moletom_f", "moletom_c", "colete_f", "colete_c"):
        poe(n, roupa(n))
    poe("capacete", capacete())
    poe("bone", bone())
    poe("palha", palha())
    poe("jeans", jeans())
    poe("tenis", tenis())
    poe("cone", cone())
    a.save(saida, optimize=True)
    return a


if __name__ == "__main__":
    os.makedirs(os.path.join(PROJETO, "assets/characters"), exist_ok=True)
    gera(os.path.join(PROJETO, "assets/characters/voluntario_atlas.png"))
