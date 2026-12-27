"""Folhas de placas: regulamentação, advertência, serviço e nomes de rua.

Desenho pelo Manual Brasileiro de Sinalização de Trânsito (CONTRAN, vols. I e II),
refeito aqui com formas simples. Cada placa ocupa uma célula de 6 x 6.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

FONTES = os.environ.get("FONTES", "/tmp")
VERMELHO, PRETO, BRANCO, AMARELO, AZUL, VERDE = (188, 20, 28), (18, 18, 20), (246, 246, 244), (250, 190, 20), (16, 74, 150), (0, 104, 66)
G = 6
C = 512                                                    # célula desenhada grande e reduzida depois

REGULAM = ["R-1", "R-2", "R-3", "R-4a", "R-4b", "R-5a", "R-5b", "R-6a", "R-6b", "R-6c", "R-7", "R-9", "R-12", "R-20", "R-24a:right", "R-24a:left",
           "R-24b", "R-25a", "R-25b", "R-25c", "R-25d", "R-26", "R-28", "R-33", "R-34", "R-19:20", "R-19:30", "R-19:40", "R-19:50", "R-19:60",
           "R-19:80", "R-19:90", "R-19:110", "R-5a:u", "ped:verde", "ped:vermelho"]
ADVERT = ["A-1a", "A-1b", "A-2a", "A-2b", "A-5a", "A-5b", "A-12", "A-14", "A-15", "A-18", "A-20a", "A-20b", "A-25", "A-28", "A-32b", "A-33a", "A-33b",
          "A-35", "A-17", "A-27", "I-BUS", "I-HOSP", "I-POSTO", "I-EST", "I-PCD", "I-IDOSO", "delin", "I-ESCOLA", "I-CARGA", "verso"]


def fonte(t, peso=700):
    return ImageFont.truetype(os.path.join(FONTES, f"overpass-{peso}.ttf"), t)


def texto(d, x, y, s, t, c, peso=700, larg=None):
    """Centrado em (x, y); aperta se passar de `larg`."""
    f = fonte(t, peso)
    b = d.textbbox((0, 0), s, font=f)
    while larg and b[2] - b[0] > larg and t > 8:
        t -= 1
        f = fonte(t, peso)
        b = d.textbbox((0, 0), s, font=f)
    d.text((x - (b[0] + b[2]) / 2, y - (b[1] + b[3]) / 2), s, font=f, fill=c)


def seta(d, pts, w, c=PRETO, ponta=2.7):
    """Linha grossa com ponta no fim."""
    (x0, y0), (x1, y1) = pts[-2], pts[-1]
    L = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / L, (y1 - y0) / L
    h = w * ponta * 0.80
    bx, by = x1 - ux * h, y1 - uy * h
    q = pts[:-1] + [(bx + ux * 3, by + uy * 3)]
    d.line(q, fill=c, width=int(w), joint="curve")
    for p in q[:-1]:
        d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=c) if p != q[0] else None
    k = w * ponta / 2
    d.polygon([(x1, y1), (bx - uy * k, by + ux * k), (bx + uy * k, by - ux * k)], fill=c)


def arco(cx, cy, r, a0, a1, n=24):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def boneco(d, x, y, h, c=PRETO, passo=1.0, saia=False, mochila=False):
    """Pessoa andando, pés em y, altura h."""
    u = h / 8
    w = int(u * 1.05)
    d.ellipse((x - u * 0.75, y - h, x + u * 0.75, y - h + u * 1.5), fill=c)
    ombro, quadril = (x, y - h + u * 2.2), (x - u * 0.1, y - u * 3.6)
    d.line([ombro, quadril], fill=c, width=int(u * 1.6))
    for s in (-1, 1):
        j = (x + s * u * 1.0 * passo, y - u * 1.9)
        d.line([quadril, j, (x + s * u * 1.7 * passo - u * 0.2, y - u * 0.1)], fill=c, width=w, joint="curve")
        m = (x + s * u * 1.1 * passo, y - h + u * 3.9)
        d.line([ombro, m, (x + s * u * 1.9 * passo, y - h + u * 4.4)], fill=c, width=int(w * 0.8), joint="curve")
    if saia:
        d.polygon([(x - u * 0.7, y - u * 4.6), (x + u * 0.7, y - u * 4.6), (x + u * 1.5, y - u * 2.4), (x - u * 1.5, y - u * 2.4)], fill=c)
    if mochila:
        d.rectangle((x - u * 1.9, y - h + u * 2.0, x - u * 0.6, y - h + u * 4.0), fill=c)


def carro_tras(d, x, y, w, c=PRETO, dentro=BRANCO):
    h = w * 0.72
    d.rounded_rectangle((x - w / 2, y - h * 0.55, x + w / 2, y - h * 0.10), w * 0.10, fill=c)
    d.polygon([(x - w * 0.40, y - h * 0.52), (x - w * 0.28, y - h), (x + w * 0.28, y - h), (x + w * 0.40, y - h * 0.52)], fill=c)
    d.polygon([(x - w * 0.29, y - h * 0.58), (x - w * 0.22, y - h * 0.90), (x + w * 0.22, y - h * 0.90), (x + w * 0.29, y - h * 0.58)], fill=dentro)
    for s in (-1, 1):
        d.rectangle((x + s * w * 0.36 - w * 0.09, y - h * 0.2, x + s * w * 0.36 + w * 0.09, y), fill=c)
        d.ellipse((x + s * w * 0.33 - w * 0.06, y - h * 0.40, x + s * w * 0.33 + w * 0.06, y - h * 0.26), fill=dentro)


def onibus(d, x, y, w, c, dentro):
    h = w * 0.62
    d.rounded_rectangle((x - w / 2, y - h, x + w / 2, y - h * 0.14), w * 0.05, fill=c)
    for i in range(4):
        a = x - w * 0.43 + i * w * 0.185
        d.rectangle((a, y - h * 0.84, a + w * 0.15, y - h * 0.50), fill=dentro)
    d.rectangle((x + w * 0.32, y - h * 0.84, x + w * 0.44, y - h * 0.22), fill=dentro)
    for s in (-0.27, 0.22):
        d.ellipse((x + s * w - w * 0.09, y - w * 0.18, x + s * w + w * 0.09, y), fill=c, outline=dentro, width=6)


def bicicleta(d, x, y, w, c):
    r, e = w * 0.23, int(w * 0.055)
    for s in (-1, 1):
        d.ellipse((x + s * w * 0.27 - r, y - 2 * r, x + s * w * 0.27 + r, y), outline=c, width=e)
    a, b, p, g = (x - w * 0.27, y - r), (x + w * 0.27, y - r), (x - w * 0.02, y - r), (x + w * 0.17, y - r * 2.5)
    s = (x - w * 0.11, y - r * 2.45)
    d.line([a, s, p, a], fill=c, width=e, joint="curve")
    d.line([p, g, b], fill=c, width=e, joint="curve")
    d.line([s, (x + w * 0.16, y - r * 2.35)], fill=c, width=e)
    d.line([(s[0] - w * 0.06, s[1] - 4), (s[0] + w * 0.07, s[1] - 4)], fill=c, width=int(e * 1.4))
    d.line([(g[0] - w * 0.03, g[1] - w * 0.05), (g[0] + w * 0.09, g[1] - w * 0.03)], fill=c, width=e)


def caminhao(d, x, y, w, c, dentro):
    h = w * 0.55
    d.rectangle((x - w * 0.5, y - h, x + w * 0.16, y - h * 0.22), fill=c)
    d.polygon([(x + w * 0.20, y - h * 0.78), (x + w * 0.38, y - h * 0.78), (x + w * 0.5, y - h * 0.48), (x + w * 0.5, y - h * 0.22), (x + w * 0.20, y - h * 0.22)], fill=c)
    d.polygon([(x + w * 0.26, y - h * 0.70), (x + w * 0.36, y - h * 0.70), (x + w * 0.43, y - h * 0.50), (x + w * 0.26, y - h * 0.50)], fill=dentro)
    for s in (-0.30, 0.34):
        d.ellipse((x + s * w - w * 0.095, y - w * 0.19, x + s * w + w * 0.095, y), fill=c, outline=dentro, width=6)


def _regulam(cod):
    im = Image.new("RGB", (C, C), VERMELHO)
    d = ImageDraw.Draw(im)
    m = C / 2
    if cod == "R-1":
        r = m * 0.985
        ang = [math.radians(22.5 + 45 * k) for k in range(8)]
        d.polygon([(m + r * 1.04 * math.cos(a), m + r * 1.04 * math.sin(a)) for a in ang], outline=BRANCO, width=22)
        texto(d, m, m + 6, "PARE", 178, BRANCO, 700, C * 0.80)
        return im
    if cod == "R-2":
        d.polygon([(74, 66), (C - 74, 66), (m, C - 132)], fill=BRANCO)
        return im
    if cod.startswith("ped:"):
        im.paste((10, 12, 12), (0, 0, C, C))
        cc = (90, 255, 150) if cod.endswith("verde") else (255, 60, 40)
        boneco(d, m, C * 0.88, C * 0.74, cc, 1.0 if cod.endswith("verde") else 0.35)
        return im
    d.ellipse((46, 46, C - 46, C - 46), fill=BRANCO)
    barra = x2 = False
    w = 40
    if cod == "R-3":
        seta(d, [(m, 390), (m, 112)], 46)
        barra = True
    elif cod in ("R-4a", "R-4b", "R-25a", "R-25b"):
        s = 1 if cod[-1] == "b" else -1
        pts = [(m - s * 62, 386), (m - s * 62, 262)] + [(m - s * 62 + s * 60 - s * 60 * math.cos(t / 8 * math.pi / 2), 262 - 60 * math.sin(t / 8 * math.pi / 2)) for t in range(1, 9)] + [(m + s * 122, 202)]
        seta(d, pts, 42)
        barra = cod[2] == "4"
    elif cod in ("R-5a", "R-5b", "R-5a:u"):
        s = -1 if "a" in cod else 1
        pts = [(m - s * 62, 380), (m - s * 62, 230)] + [(m - s * 62 * math.cos(t / 12 * math.pi), 230 - 62 * math.sin(t / 12 * math.pi)) for t in range(1, 13)] + [(m + s * 62, 370)]
        seta(d, pts, 38)
        barra = True
    elif cod in ("R-6a", "R-6b", "R-6c"):
        texto(d, m, m + 8, "E", 330, PRETO, 700)
        barra, x2 = cod != "R-6b", cod == "R-6c"
    elif cod == "R-7":
        carro_tras(d, m - 78, 318, 128, VERMELHO)
        carro_tras(d, m + 78, 318, 128)
        barra = True
    elif cod == "R-9":
        caminhao(d, m, 330, 270, PRETO, BRANCO)
        barra = True
    elif cod in ("R-12", "R-34"):
        bicicleta(d, m, 340, 290, PRETO)
        barra = cod == "R-12"
    elif cod == "R-20":
        d.polygon([(130, 236), (196, 226), (330, 170), (330, 330), (196, 280), (130, 272)], fill=PRETO)
        d.arc((150, 236, 250, 350), 20, 200, fill=PRETO, width=16)
        for k in (0, 1, 2):
            d.arc((300 + k * 26, 190 - k * 10, 360 + k * 26, 310 + k * 10), -55, 55, fill=PRETO, width=12)
        barra = True
    elif cod.startswith("R-24a"):
        s = 1 if cod.endswith("right") else -1
        seta(d, [(m - s * 140, m), (m + s * 146, m)], 50)
    elif cod == "R-24b":
        seta(d, [(m - 96, m - 96), (m + 108, m + 108)], 50)
    elif cod in ("R-25c", "R-25d"):
        s = 1 if cod[-1] == "d" else -1
        seta(d, [(m - s * 40, 396), (m - s * 40, 104)], 40)
        pts = [(m - s * 40, 372), (m - s * 40, 300)] + [(m - s * 40 + s * 46 - s * 46 * math.cos(t / 8 * math.pi / 2), 300 - 46 * math.sin(t / 8 * math.pi / 2)) for t in range(1, 9)] + [(m + s * 128, 254)]
        seta(d, pts, 40)
    elif cod == "R-26":
        seta(d, [(m, 396), (m, 104)], 48)
    elif cod == "R-28":
        seta(d, [(m + 66, 392), (m + 66, 116)], 40)
        seta(d, [(m - 66, 120), (m - 66, 396)], 40)
    elif cod == "R-33":
        for k in range(3):
            a = 100 + 120 * k
            seta(d, arco(m, m, 104, a, a - 92), 36, ponta=2.5)
    elif cod.startswith("R-19"):
        n = cod.split(":")[1]
        texto(d, m, m - 26, n, 236 if len(n) < 3 else 190, PRETO, 700)
        texto(d, m, m + 104, "km/h", 74, PRETO, 700)
    if barra:
        k = 178 * 0.72
        d.line([(m - k, m - k), (m + k, m + k)], fill=VERMELHO, width=w)
        if x2:
            d.line([(m + k, m - k), (m - k, m + k)], fill=VERMELHO, width=w)
        d.ellipse((10, 10, C - 10, C - 10), outline=VERMELHO, width=46)
    return im


def _losango():
    im = Image.new("RGB", (C, C), AMARELO)
    d = ImageDraw.Draw(im)
    m = C / 2
    r = m * 0.93
    d.polygon([(m, m - r), (m + r, m), (m, m + r), (m - r, m)], outline=PRETO, width=11)
    return im, d, m


def _servico(fundo=AZUL):
    im = Image.new("RGB", (C, C), fundo)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((14, 14, C - 14, C - 14), 40, outline=BRANCO, width=10)
    return im, d, C / 2


def _advert(cod):
    m = C / 2
    if cod == "verso":
        return Image.new("RGB", (C, C), (150, 154, 158))
    if cod == "delin":                                     # marcador de alinhamento de curva
        im = Image.new("RGB", (C, C), AMARELO)
        ImageDraw.Draw(im).polygon([(130, 30), (290, 30), (420, m), (290, C - 30), (130, C - 30), (260, m)], fill=PRETO)
        return im
    if cod.startswith("I-"):
        im, d, m = _servico()
        if cod in ("I-BUS", "I-CARGA", "I-POSTO"):
            d.rounded_rectangle((66, 92, C - 66, C - 92), 20, fill=BRANCO)
        if cod == "I-BUS":
            onibus(d, m, 392, 330, PRETO, BRANCO)
        elif cod == "I-CARGA":
            caminhao(d, m, 390, 320, PRETO, BRANCO)
        elif cod == "I-POSTO":
            d.rounded_rectangle((160, 140, 300, 392), 14, fill=PRETO)
            d.rectangle((184, 166, 276, 246), fill=BRANCO)
            d.line([(300, 260), (340, 260), (340, 340), (372, 340), (372, 210), (336, 170)], fill=PRETO, width=18, joint="curve")
        elif cod == "I-EST":
            texto(d, m, m, "E", 380, BRANCO, 900)
        elif cod == "I-HOSP":
            texto(d, m, m, "H", 380, BRANCO, 900)
        elif cod == "I-PCD":
            d.ellipse((222, 76, 282, 136), fill=BRANCO)
            d.line([(250, 150), (256, 270), (346, 270), (384, 384)], fill=BRANCO, width=34, joint="curve")
            d.arc((140, 208, 330, 420), 40, 262, fill=BRANCO, width=26)
            d.line([(252, 200), (334, 200)], fill=BRANCO, width=24)
        elif cod == "I-IDOSO":
            boneco(d, m - 20, 420, 330, BRANCO, 0.7)
            d.line([(356, 420), (356, 262), (322, 248)], fill=BRANCO, width=18, joint="curve")
        elif cod == "I-ESCOLA":
            boneco(d, m - 80, 400, 290, BRANCO, 0.8, mochila=True)
            boneco(d, m + 90, 400, 230, BRANCO, 0.8, saia=True)
        return im
    im, d, m = _losango()
    if cod in ("A-1a", "A-1b", "A-2a", "A-2b"):
        s = 1 if cod[-1] == "b" else -1
        if cod[2] == "1":
            pts = [(m - s * 46, 392), (m - s * 46, 236), (m + s * 104, 236)]
            pts = pts[:2] + [(m - s * 46 + s * 30 - s * 30 * math.cos(t / 6 * math.pi / 2), 236 - 30 * math.sin(t / 6 * math.pi / 2)) for t in range(1, 7)] + [(m + s * 112, 206)]
        else:
            pts = [(m - s * 50, 396), (m - s * 50, 330)] + [(m - s * 50 + s * 190 - s * 190 * math.cos(t / 12 * 0.95), 330 - 190 * math.sin(t / 12 * 0.95)) for t in range(1, 13)]
            pts.append((pts[-1][0] + s * 52, pts[-1][1] - 40))
        seta(d, pts, 42)
    elif cod in ("A-5a", "A-5b"):
        s = 1 if cod[-1] == "b" else -1
        pts = [(m - s * 30 + s * 58 * math.sin((400 - y) / 250 * 2 * math.pi) * 0.9, y) for y in range(400, 150, -8)] + [(m - s * 26, 112)]
        seta(d, pts, 38)
    elif cod == "A-12":
        for k in range(3):
            a = 100 + 120 * k
            seta(d, arco(m, m, 96, a, a - 92), 34, ponta=2.5)
    elif cod == "A-14":
        d.rounded_rectangle((m - 58, 120, m + 58, 392), 30, fill=PRETO)
        for y, c in ((166, (220, 30, 30)), (m, (255, 220, 60)), (346, (30, 170, 80))):
            d.ellipse((m - 36, y - 36, m + 36, y + 36), fill=c)
    elif cod == "A-15":
        a = [math.radians(22.5 + 45 * k) for k in range(8)]
        d.polygon([(m + 130 * math.cos(t), m + 130 * math.sin(t)) for t in a], fill=VERMELHO, outline=BRANCO, width=8)
        texto(d, m, m + 2, "PARE", 80, BRANCO, 700)
    elif cod == "A-18":
        d.pieslice((m - 104, 218, m + 104, 392), 180, 360, fill=PRETO)
        d.rectangle((m - 160, 302, m + 160, 322), fill=PRETO)
    elif cod == "A-17":
        for s in (-1, 1):
            d.pieslice((m + s * 66 - 62, 240, m + s * 66 + 62, 370), 180, 360, fill=PRETO)
        d.rectangle((m - 150, 300, m + 150, 320), fill=PRETO)
    elif cod in ("A-20a", "A-20b"):
        desce = cod[-1] == "a"
        s = 1 if desce else -1
        d.polygon([(m - s * 140, 220), (m - s * 140, 350), (m + s * 140, 350)], fill=PRETO)
        q = Image.new("RGBA", (C, C), (0, 0, 0, 0))
        e = ImageDraw.Draw(q)
        caminhao(e, m, m, 170, PRETO + (255,), AMARELO + (255,))
        q = q.rotate(-s * 24.9, center=(m, m), resample=Image.BICUBIC)
        im.paste(q, (int(s * 14), 12 - 30), q)
    elif cod == "A-25":
        seta(d, [(m + 56, 380), (m + 56, 140)], 36)
        seta(d, [(m - 56, 136), (m - 56, 376)], 36)
    elif cod == "A-28":
        carro_tras(d, m, 262, 130, PRETO, AMARELO)
        for s in (-1, 1):
            pts = [(m + s * 44 + 26 * math.sin((y - 270) / 40 * math.pi), y) for y in range(274, 392, 5)]
            d.line(pts, fill=PRETO, width=15, joint="curve")
    elif cod == "A-32b":
        boneco(d, m, 322, 200)
        for k in range(5):
            x = m - 128 + k * 54
            d.polygon([(x + 10, 338), (x + 36, 338), (x + 30, 372), (x, 372)], fill=PRETO)
    elif cod in ("A-33a", "A-33b"):
        y = 372 if cod[-1] == "a" else 326
        boneco(d, m - 54, y, 200, PRETO, 0.9, mochila=True)
        boneco(d, m + 60, y, 172, PRETO, 0.9, saia=True)
        if cod[-1] == "b":
            for k in range(5):
                x = m - 128 + k * 54
                d.polygon([(x + 10, 340), (x + 36, 340), (x + 30, 372), (x, 372)], fill=PRETO)
    elif cod == "A-35":                                    # boi
        d.rounded_rectangle((m - 110, 212, m + 70, 300), 30, fill=PRETO)
        for x in (-98, -66, 26, 54):
            d.rectangle((m + x, 280, m + x + 18, 368), fill=PRETO)
        d.polygon([(m + 50, 220), (m + 104, 176), (m + 148, 214), (m + 126, 250), (m + 70, 270)], fill=PRETO)
        d.arc((m + 78, 140, m + 128, 190), 20, 200, fill=PRETO, width=10)
        d.line([(m - 106, 224), (m - 128, 300)], fill=PRETO, width=9)
    elif cod == "A-27":
        d.polygon([(m - 130, 366), (m - 130, 170), (m - 40, 230), (m - 10, 300), (m + 20, 366)], fill=PRETO)
        for x, y, r in ((30, 250, 20), (62, 300, 26), (100, 346, 22), (8, 208, 13)):
            d.ellipse((m + x - r, y - r, m + x + r, y + r), fill=PRETO)
    return im


def folha(codigos, desenha, lado=1024):
    out = Image.new("RGB", (G * C, G * C), (120, 124, 128))
    for k, c in enumerate(codigos):
        out.paste(desenha(c), (k % G * C, k // G * C))
    return out.resize((lado, lado), Image.LANCZOS)


def regulam():
    return folha(REGULAM, _regulam)


def advert():
    return folha(ADVERT, _advert)


# --- nomes de rua ---------------------------------------------------------------
NOMES_COL, NOMES_LIN = 3, 16


def nomes(lista, lado=1024):
    k = 3
    w, h = lado * k // NOMES_COL, lado * k // NOMES_LIN
    im = Image.new("RGB", (lado * k, lado * k), AZUL)
    d = ImageDraw.Draw(im)
    for i, t in enumerate(lista):
        x, y = i % NOMES_COL * w, i // NOMES_COL * h
        d.rounded_rectangle((x + 9, y + 9, x + w - 9, y + h - 9), 22, outline=BRANCO, width=6)
        tipo, resto = t.split(" ", 1) if " " in t else ("", t)
        texto(d, x + w * 0.5, y + h * 0.24, tipo.upper(), 40, BRANCO, 500, w * 0.8)
        texto(d, x + w * 0.5, y + h * 0.62, resto, 92, BRANCO, 700, w * 0.88)
    return im.resize((lado, lado), Image.LANCZOS)


def uv(codigos, cod):
    """(u0, v0, u1, v1) da célula na folha."""
    k = codigos.index(cod)
    e = 1.5 / 1024
    return k % G / G + e, k // G / G + e, (k % G + 1) / G - e, (k // G + 1) / G - e


def uv_nome(i):
    e = 1.0 / 1024
    x, y = i % NOMES_COL, i // NOMES_COL
    return x / NOMES_COL + e, y / NOMES_LIN + e, (x + 1) / NOMES_COL - e, (y + 1) / NOMES_LIN - e


if __name__ == "__main__":
    import sys
    a = Image.new("RGB", (2048, 1024))
    a.paste(regulam(), (0, 0))
    a.paste(advert(), (1024, 0))
    a.save(sys.argv[1])
