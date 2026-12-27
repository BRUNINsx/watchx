"""Folhas de fachada: janelas, portas e portões, vitrines, letreiros e avisos.
Nomes de lojas são inventados. Vidro sai com rugosidade baixa: é a máscara que o
material usa para acender a janela de noite."""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from tex_placas import AMARELO, AZUL, BRANCO, PRETO, VERDE, VERMELHO, boneco, carro_tras, fonte, texto

K = 2                                                      # desenha em dobro e reduz


def _vidro(d, r, x0, y0, x1, y1, cortina=None, tom=(52, 66, 78)):
    n = int(y1 - y0)
    for i in range(n):
        t = i / max(n, 1)
        d.line((x0, y0 + i, x1, y0 + i), fill=tuple(int(c * (1.35 - 0.75 * t)) for c in tom))
    if cortina:
        w = (x1 - x0) * r.uniform(0.18, 0.34)
        for lado in (0, 1):
            for i in range(int(w)):
                f = 0.62 + 0.20 * math.sin(i * 0.33 + lado)
                x = x0 + i if lado == 0 else x1 - 1 - i
                d.line((x, y0, x, y1), fill=tuple(int(c * f) for c in cortina))
    # Reflexo de céu na diagonal.
    a, b = x0 + (x1 - x0) * 0.15, x0 + (x1 - x0) * 0.42
    k = (y1 - y0) * 0.45
    d.polygon([(a, y1), (b, y1), (min(b + k, x1), y0), (min(a + k, x1), y0)], fill=tuple(int(c * 1.18 + 8) for c in tom))


class Folha:
    """Grade de células; cada uma desenha cor e, à parte, onde é vidro."""

    def __init__(self, cols, lins, lado=1024, fundo=(200, 200, 198)):
        self.cols, self.lins, self.lado = cols, lins, lado
        self.im = Image.new("RGB", (lado * K, lado * K), fundo)
        self.mk = Image.new("L", (lado * K, lado * K), 0)
        self.d, self.m = ImageDraw.Draw(self.im), ImageDraw.Draw(self.mk)
        self.w, self.h = lado * K / cols, lado * K / lins

    def cel(self, i):
        return i % self.cols * self.w, i // self.cols * self.h

    def pronta(self):
        a = self.im.resize((self.lado, self.lado), Image.LANCZOS)
        m = self.mk.resize((self.lado, self.lado), Image.BOX)
        rug = 0.55 - 0.47 * np.asarray(m, float) / 255
        return np.asarray(a, float) / 255, np.asarray(a.convert("L"), float) / 255 * 0.3, rug, 1.0


def janelas():
    f = Folha(4, 4, fundo=(236, 236, 232))
    r = np.random.default_rng(3)
    cort = [(226, 214, 190), (178, 70, 56), (92, 128, 150), (214, 206, 196), (200, 160, 84), (120, 140, 104)]
    for i in range(16):
        x, y = f.cel(i)
        w, h = f.w, f.h
        d = f.d
        alum = [(238, 238, 236), (238, 238, 236), (70, 72, 76), (176, 180, 182)][i % 4]
        e = 16
        d.rectangle((x, y, x + w, y + h), fill=alum)
        ps = []
        if i < 4:                                          # correr, 2 folhas
            ps = [(x + e, y + e, x + w / 2 - 6, y + h - e), (x + w / 2 + 6, y + e, x + w - e, y + h - e)]
        elif i < 6:                                        # veneziana e vidro
            ps = [(x + w * 0.34, y + e, x + w * 0.66, y + h - e)]
            for a, b in ((x + e, x + w * 0.32), (x + w * 0.68, x + w - e)):
                c = [(120, 82, 50), (64, 98, 84)][i - 4]
                d.rectangle((a, y + e, b, y + h - e), fill=c)
                for k in range(16):
                    yy = y + e + 12 + k * (h - 2 * e - 14) / 16
                    d.line((a + 12, yy, b - 12, yy), fill=tuple(int(v * 0.55) for v in c), width=7)
                    d.line((a + 12, yy + 7, b - 12, yy + 7), fill=tuple(int(v * 1.25) for v in c), width=4)
        elif i < 8:                                        # vitrô basculante
            for b in range(3):
                for a in range(4):
                    ps.append((x + e + a * (w - 2 * e) / 4 + 5, y + e + b * (h - 2 * e) / 3 + 5, x + e + (a + 1) * (w - 2 * e) / 4 - 5, y + e + (b + 1) * (h - 2 * e) / 3 - 5))
        elif i < 10:                                       # com grade de ferro
            ps = [(x + e, y + e, x + w / 2 - 6, y + h - e), (x + w / 2 + 6, y + e, x + w - e, y + h - e)]
        elif i < 12:                                       # porta-janela de sacada
            ps = [(x + e + a * (w - 2 * e) / 3 + 4, y + e, x + e + (a + 1) * (w - 2 * e) / 3 - 4, y + h - e) for a in range(3)]
        elif i < 14:                                       # pele de vidro de escritório
            ps = [(x + a * w / 2 + 4, y + b * h / 2 + 4, x + (a + 1) * w / 2 - 4, y + (b + 1) * h / 2 - 4) for a in range(2) for b in range(2)]
        else:                                              # maxim-ar: bandeira em cima
            ps = [(x + e, y + e, x + w - e, y + h * 0.32), (x + e, y + h * 0.32 + 12, x + w / 2 - 6, y + h - e), (x + w / 2 + 6, y + h * 0.32 + 12, x + w - e, y + h - e)]
        c = cort[int(r.integers(6))] if i not in (6, 7, 12, 13) and r.random() < 0.8 else None
        for k, p in enumerate(ps):
            tom = (60, 82, 100) if i in (12, 13) else (50, 62, 72) if i % 3 else (64, 74, 80)
            _vidro(d, r, *p, cortina=c if len(ps) <= 3 else None, tom=tom)
            f.m.rectangle(p, fill=255)
            d.rectangle(p, outline=tuple(int(v * 0.6) for v in alum), width=3)
        if i in (8, 9):
            for k in range(9):
                xx = x + e + k * (w - 2 * e) / 8
                for q, cc in ((d, (34, 36, 40)), (f.m, 0)):
                    q.line((xx, y + 4, xx, y + h - 4), fill=cc, width=9)
            for yy in (y + h * 0.12, y + h * 0.5, y + h * 0.88):
                for q, cc in ((d, (34, 36, 40)), (f.m, 0)):
                    q.line((x + 4, yy, x + w - 4, yy), fill=cc, width=9)
        d.rectangle((x, y, x + w - 1, y + h - 1), outline=tuple(int(v * 0.72) for v in alum), width=5)
    return f.pronta()


PORTAS = ["garagem", "garagem_grade", "enrolar", "enrolar_b", "madeira", "metal_vidro", "vidro_dupla", "social", "galpao", "auto", "cobogo", "grade",
          "bomba", "ar", "medidor", "igreja"]


def portas():
    f = Folha(4, 4, fundo=(150, 150, 150))
    r = np.random.default_rng(8)
    d, m = f.d, f.m
    for i, nome in enumerate(PORTAS):
        x, y = f.cel(i)
        w, h = f.w, f.h
        R = lambda a, b, c, e, fill, **k: d.rectangle((x + a * w, y + b * h, x + c * w, y + e * h), fill=fill, **k)
        V = lambda a, b, c, e, tom=(50, 62, 72): (_vidro(d, r, x + a * w, y + b * h, x + c * w, y + e * h, tom=tom), m.rectangle((x + a * w, y + b * h, x + c * w, y + e * h), fill=255))
        if nome == "garagem":                              # basculante de lambri; a cor vem do vértice
            R(0, 0, 1, 1, (214, 214, 212))
            for k in range(16):
                R(0.02, k / 16 + 0.05 / 16, 0.98, k / 16 + 0.012, (150, 150, 150))
                R(0.02, k / 16 + 0.012, 0.98, k / 16 + 0.02, (240, 240, 238))
            R(0.485, 0, 0.515, 1, (170, 170, 170))
            R(0.80, 0.50, 0.84, 0.56, (60, 60, 60))
        elif nome in ("garagem_grade", "grade", "social"):
            R(0, 0, 1, 1, (38, 42, 44))
            n = {"garagem_grade": 26, "grade": 30, "social": 9}[nome]
            for k in range(n + 1):
                a = k / n
                R(a - 0.10 / n, 0, a + 0.24 / n, 1, (206, 206, 204))
            for b in (0.0, 0.10, 0.62, 0.95):
                R(0, b, 1, b + 0.045, (220, 220, 218))
        elif nome.startswith("enrolar"):
            R(0, 0, 1, 1, (196, 198, 200))
            for k in range(28):
                R(0, k / 28, 1, k / 28 + 0.010, (128, 130, 134))
                R(0, k / 28 + 0.014, 1, k / 28 + 0.020, (226, 228, 230))
            R(0, 0.965, 1, 1, (110, 112, 116))
            if nome.endswith("b"):                         # pintura de grafite colorida, abstrata
                for q in range(9):
                    cc = [(230, 90, 60), (250, 190, 40), (50, 150, 160), (60, 90, 170), (230, 120, 160)][int(r.integers(5))]
                    a, b, s = x + r.uniform(0.1, 0.9) * w, y + r.uniform(0.3, 0.8) * h, r.uniform(0.06, 0.17) * w
                    d.ellipse((a - s, b - s, a + s, b + s), fill=cc)
                    d.ellipse((a - s * 0.6, b - s * 0.6, a + s * 0.6, b + s * 0.6), fill=tuple(min(255, int(v * 1.25)) for v in cc))
                for k in range(28):
                    R(0, k / 28, 1, k / 28 + 0.008, (90, 90, 96))
        elif nome in ("madeira", "igreja"):
            R(0, 0, 1, 1, (150, 104, 66))
            for k in range(60):
                a = r.random()
                R(a, 0, a + 0.004, 1, (128, 86, 52))
            n = 2
            for a in range(n):
                for b0, b1 in ((0.05, 0.42), (0.48, 0.95)):
                    R(a / n + 0.06, b0, (a + 1) / n - 0.06, b1, (108, 70, 42))
                    R(a / n + 0.08, b0 + 0.02, (a + 1) / n - 0.08, b1 - 0.015, (160, 112, 72))
            R(0.495, 0, 0.505, 1, (60, 38, 24))
            R(0.44, 0.50, 0.47, 0.56, (220, 190, 90))
        elif nome == "metal_vidro":
            R(0, 0, 1, 1, (220, 220, 218))
            V(0.12, 0.06, 0.88, 0.52)
            for k in range(6):
                R(0.12 + k * 0.145, 0.06, 0.135 + k * 0.145, 0.52, (190, 190, 190))
            R(0.12, 0.60, 0.88, 0.94, (190, 190, 188))
            R(0.06, 0.54, 0.11, 0.62, (40, 40, 40))
        elif nome in ("vidro_dupla", "auto"):
            R(0, 0, 1, 1, (150, 154, 158))
            V(0.03, 0.03, 0.485, 0.97, (70, 86, 96))
            V(0.515, 0.03, 0.97, 0.97, (70, 86, 96))
            if nome == "auto":
                R(0.03, 0.46, 0.97, 0.52, (230, 60, 50))
            else:
                R(0.42, 0.42, 0.45, 0.62, (225, 228, 230))
                R(0.55, 0.42, 0.58, 0.62, (225, 228, 230))
        elif nome == "galpao":
            R(0, 0, 1, 1, (190, 194, 198))
            for k in range(20):
                R(k / 20, 0, k / 20 + 0.012, 1, (140, 144, 150))
                R(k / 20 + 0.014, 0, k / 20 + 0.022, 1, (222, 226, 230))
            R(0.49, 0, 0.51, 1, (90, 94, 98))
            for a in (0.0, 0.94):
                for q in range(8):
                    R(a, q / 8, a + 0.06, q / 8 + 1 / 16, (240, 190, 30))
                    R(a, q / 8 + 1 / 16, a + 0.06, (q + 1) / 8, (30, 30, 30))
        elif nome == "cobogo":
            R(0, 0, 1, 1, (206, 196, 180))
            for b in range(6):
                for a in range(6):
                    cx, cy, s = x + (a + 0.5) * w / 6, y + (b + 0.5) * h / 6, w / 6
                    d.ellipse((cx - s * 0.42, cy - s * 0.42, cx + s * 0.42, cy + s * 0.42), fill=(60, 54, 48))
                    d.line((cx - s * 0.42, cy, cx + s * 0.42, cy), fill=(196, 186, 170), width=14)
                    d.line((cx, cy - s * 0.42, cx, cy + s * 0.42), fill=(196, 186, 170), width=14)
        elif nome == "bomba":
            R(0, 0, 1, 1, (240, 240, 238))
            R(0.0, 0.0, 1, 0.14, (250, 190, 20))
            texto(d, x + w * 0.5, y + h * 0.07, "GIRASSOL", 60, (30, 60, 40), 900, w * 0.9)
            R(0.12, 0.18, 0.88, 0.42, (24, 30, 34))
            for k, t in enumerate(("0,00", "0,000", "5,89")):
                texto(d, x + w * 0.62, y + h * (0.225 + k * 0.075), t, 40, (150, 230, 160), 700)
            for k, c in enumerate(((40, 140, 70), (220, 160, 30), (50, 50, 54))):
                R(0.10 + k * 0.28, 0.48, 0.34 + k * 0.28, 0.72, c)
                texto(d, x + w * (0.22 + k * 0.28), y + h * 0.60, ("ETANOL", "GASOLINA", "DIESEL")[k], 26, BRANCO, 700, w * 0.21)
            R(0, 0.80, 1, 1, (90, 94, 98))
        elif nome == "ar":
            R(0, 0, 1, 1, (232, 232, 228))
            d.ellipse((x + w * 0.08, y + h * 0.14, x + w * 0.72, y + h * 0.86), fill=(70, 72, 76))
            for k in range(7):
                q = w * (0.05 + k * 0.045)
                d.ellipse((x + w * 0.40 - q, y + h * 0.5 - q, x + w * 0.40 + q, y + h * 0.5 + q), outline=(200, 200, 198), width=6)
            for k in range(8):
                R(0.78, 0.16 + k * 0.09, 0.95, 0.19 + k * 0.09, (170, 170, 168))
        elif nome == "medidor":
            R(0, 0, 1, 1, (206, 208, 206))
            for b in range(2):
                for a in range(2):
                    R(0.08 + a * 0.46, 0.08 + b * 0.46, 0.46 + a * 0.46, 0.46 + b * 0.46, (170, 174, 174))
                    d.ellipse((x + w * (0.14 + a * 0.46), y + h * (0.12 + b * 0.46), x + w * (0.40 + a * 0.46), y + h * (0.38 + b * 0.46)), fill=(60, 74, 80))
        d.rectangle((x, y, x + w - 1, y + h - 1), outline=(96, 96, 96), width=5)
    return f.pronta()


VITRINES = ["padaria", "farmacia", "roupas", "mercado", "restaurante", "papelaria", "escritorio", "oficina"]


def vitrines():
    f = Folha(2, 4, fundo=(70, 72, 76))
    r = np.random.default_rng(12)
    d = f.d
    pal = {"padaria": (232, 206, 160), "farmacia": (226, 238, 240), "roupas": (238, 226, 220), "mercado": (240, 234, 214), "restaurante": (214, 170, 120),
           "papelaria": (232, 236, 226), "escritorio": (206, 214, 222), "oficina": (190, 194, 190)}
    cores = [(214, 62, 50), (240, 180, 40), (60, 140, 90), (50, 100, 180), (230, 120, 60), (240, 240, 236), (120, 80, 150), (90, 60, 40)]
    for i, nome in enumerate(VITRINES):
        x, y = f.cel(i)
        w, h = f.w, f.h
        c = pal[nome]
        for k in range(int(h)):
            t = k / h
            d.line((x, y + k, x + w, y + k), fill=tuple(int(v * (0.80 - 0.42 * t)) for v in c))
        if nome in ("roupas",):
            for k in range(6):
                a = x + w * (0.10 + k * 0.16)
                cc = cores[int(r.integers(8))]
                d.polygon([(a - 40, y + h * 0.30), (a + 40, y + h * 0.30), (a + 34, y + h * 0.62), (a - 34, y + h * 0.62)], fill=cc)
                d.rectangle((a - 30, y + h * 0.62, a - 4, y + h * 0.92), fill=tuple(int(v * 0.5) for v in cc))
                d.rectangle((a + 4, y + h * 0.62, a + 30, y + h * 0.92), fill=tuple(int(v * 0.5) for v in cc))
                d.ellipse((a - 20, y + h * 0.16, a + 20, y + h * 0.28), fill=(226, 206, 186))
        elif nome in ("restaurante", "escritorio"):
            for k in range(4):
                a = x + w * (0.14 + k * 0.24)
                d.rectangle((a - 70, y + h * 0.62, a + 70, y + h * 0.66), fill=(110, 74, 48) if nome == "restaurante" else (226, 226, 222))
                d.rectangle((a - 8, y + h * 0.66, a + 8, y + h * 0.95), fill=(70, 60, 54))
                if nome == "escritorio":
                    d.rectangle((a - 36, y + h * 0.40, a + 36, y + h * 0.60), fill=(34, 38, 44))
                else:
                    d.ellipse((a - 26, y + h * 0.10, a + 26, y + h * 0.24), fill=(255, 226, 150))
                    d.line((a, y, a, y + h * 0.12), fill=(40, 34, 30), width=5)
        else:
            for b in range(4):
                yy = y + h * (0.24 + b * 0.21)
                a = x + w * 0.05
                while a < x + w * 0.93:
                    lw, lh = r.uniform(16, 46), r.uniform(0.07, 0.15) * h
                    d.rectangle((a, yy - lh, a + lw, yy), fill=cores[int(r.integers(8))])
                    a += lw + r.uniform(2, 8)
                d.rectangle((x + w * 0.03, yy, x + w * 0.97, yy + 12), fill=(120, 96, 72) if nome == "padaria" else (150, 152, 154))
        # Caixilho e reflexo.
        lay = Image.new("L", f.im.size, 0)
        ImageDraw.Draw(lay).polygon([(x + w * 0.08, y + h), (x + w * 0.24, y + h), (x + w * 0.44, y), (x + w * 0.28, y)], fill=44)
        f.im.paste((225, 235, 245), (0, 0), lay)
        f.m.rectangle((x, y, x + w, y + h), fill=235)
        for a in (0, 1 / 3, 2 / 3, 1):
            for q, cc in ((d, (196, 200, 204)), (f.m, 0)):
                q.rectangle((x + a * w - 9, y, x + a * w + 9, y + h), fill=cc)
        for b in (0.0, 0.93):
            for q, cc in ((d, (196, 200, 204)), (f.m, 0)):
                q.rectangle((x, y + b * h, x + w, y + b * h + h * (0.03 if b == 0 else 0.07)), fill=cc)
    return f.pronta()


# (nome grande, linha pequena, fundo, letra)
LETREIROS = [
    ("PÃO DA VILA", "padaria e confeitaria", (120, 60, 30), (255, 226, 170)), ("BOA HORA", "farmácia", (240, 244, 244), (190, 24, 34)),
    ("MERCADO AURORA", "todo dia tem oferta", (200, 30, 36), (255, 236, 90)), ("CANTINA DA NAIR", "comida caseira", (30, 84, 60), (255, 240, 210)),
    ("NAVALHA FINA", "barbearia", (28, 30, 36), (236, 236, 230)), ("PASSO LARGO", "calçados", (240, 120, 40), (255, 255, 255)),
    ("ENXERGA BEM", "ótica", (24, 90, 150), (255, 255, 255)), ("CADERNETA", "papelaria e presentes", (250, 200, 40), (40, 60, 120)),
    ("BOI MANSO", "açougue", (150, 24, 28), (255, 255, 255)), ("SACOLÃO DA DORA", "frutas e verduras", (60, 140, 60), (255, 250, 210)),
    ("LAR DOCE LAR", "móveis e colchões", (50, 60, 100), (255, 220, 120)), ("CAFÉ DA ESQUINA", "salgados · sucos", (92, 58, 40), (255, 240, 220)),
    ("FOCINHO FELIZ", "pet shop e banho", (0, 140, 150), (255, 255, 255)), ("FRIO BOM", "sorveteria", (236, 90, 140), (255, 255, 255)),
    ("FAÍSCA", "materiais elétricos", (30, 34, 40), (255, 206, 40)), ("LINHA E AGULHA", "armarinho", (150, 90, 150), (255, 246, 230)),
    ("AUTOESCOLA PRIMEIRA MARCHA", "A · B · C · D · E · ACC", (250, 190, 20), (20, 24, 30)), ("AUTO POSTO GIRASSOL", "24 horas", (30, 110, 60), (255, 214, 50)),
    ("OFICINA DOIS IRMÃOS", "mecânica · freio · suspensão", (34, 38, 46), (250, 150, 30)), ("HOSPITAL MUNICIPAL VILA AURORA", "pronto-socorro", (240, 244, 246), (16, 74, 150)),
    ("E. M. PROFESSORA DALVA REIS", "ensino fundamental", (244, 238, 220), (30, 80, 140)), ("SUPERMERCADO CONTA CERTA", "economia de verdade", (16, 84, 170), (255, 255, 255)),
    ("ROTA SUL", "transportes e logística", (240, 240, 238), (200, 40, 30)), ("FERRO BOM", "metalúrgica", (70, 76, 84), (255, 255, 255)),
    ("RODA BOA", "veículos seminovos", (200, 30, 36), (255, 255, 255)), ("TECELAGEM ALVORADA", "fios e malhas", (230, 226, 214), (110, 40, 60)),
    ("SÃO CRISTÓVÃO", "igreja matriz", (236, 226, 204), (90, 60, 40)), ("ESTACIONAMENTO", "entrada", (24, 90, 150), (255, 255, 255)),
]
LET_COL, LET_LIN = 2, 14


def letreiros():
    f = Folha(LET_COL, LET_LIN)
    d = f.d
    for i, (a, b, fundo, cor) in enumerate(LETREIROS):
        x, y = f.cel(i)
        w, h = f.w, f.h
        d.rectangle((x, y, x + w, y + h), fill=fundo)
        d.rectangle((x + 6, y + 6, x + w - 7, y + h - 7), outline=tuple(int(v * 0.75) for v in fundo) if sum(fundo) > 200 else (90, 90, 90), width=4)
        texto(d, x + w / 2, y + h * 0.37, a, 82, cor, 900, w * 0.92)
        texto(d, x + w / 2, y + h * 0.82, b, 32, cor, 500, w * 0.8)
    return f.pronta()


AVISOS = ["precos", "cartaz_a", "cartaz_b", "cartaz_c", "mural", "saida", "bandeira", "carga", "tapume_a", "tapume_b", "outdoor_a", "outdoor_b", "baliza", "ladeira", "motos", "pesados"]


def avisos():
    """4 x 4 células quadradas."""
    f = Folha(4, 4, fundo=(230, 228, 220))
    d = f.d
    for i, n in enumerate(AVISOS):
        x, y = f.cel(i)
        w, h = f.w, f.h
        T = lambda px, py, s, t, c, p=700, lg=0.9: texto(d, x + px * w, y + py * h, s, t, c, p, w * lg)
        R = lambda a, b, c, e, cc: d.rectangle((x + a * w, y + b * h, x + c * w, y + e * h), fill=cc)
        if n == "precos":
            R(0, 0, 1, 1, (30, 110, 60))
            T(0.5, 0.12, "GIRASSOL", 90, (255, 214, 50), 900)
            for k, (a, b) in enumerate((("GASOLINA", "5,89"), ("ETANOL", "3,99"), ("DIESEL S10", "6,09"))):
                R(0.06, 0.25 + k * 0.24, 0.94, 0.45 + k * 0.24, (20, 24, 26))
                T(0.29, 0.35 + k * 0.24, a, 44, BRANCO, 700, 0.42)
                T(0.74, 0.355 + k * 0.24, b, 92, (255, 120, 60), 700, 0.40)
        elif n.startswith("cartaz"):
            fundo, a, b, c = {"cartaz_a": ((244, 190, 40), "FESTA NA PRAÇA", "sábado, 19 h", (120, 30, 60)), "cartaz_b": ((30, 100, 130), "FEIRA LIVRE", "domingo de manhã", (255, 240, 200)),
                              "cartaz_c": ((230, 230, 224), "DOE SANGUE", "hospital municipal", (190, 24, 34))}[n]
            R(0, 0, 1, 1, fundo)
            d.ellipse((x + w * 0.28, y + h * 0.10, x + w * 0.72, y + h * 0.54), fill=c)
            d.ellipse((x + w * 0.38, y + h * 0.20, x + w * 0.62, y + h * 0.44), fill=fundo)
            T(0.5, 0.68, a, 84, c, 900)
            T(0.5, 0.84, b, 52, c)
        elif n == "mural":
            cores = [(240, 180, 50), (230, 100, 70), (60, 140, 150), (70, 110, 180), (120, 170, 90), (245, 235, 210)]
            for b in range(4):
                for a in range(4):
                    c, e = cores[(a + b * 3) % 6], cores[(a * 2 + b + 2) % 6]
                    R(a / 4, b / 4, (a + 1) / 4, (b + 1) / 4, c)
                    q = (x + a / 4 * w, y + b / 4 * h, x + (a + 1) / 4 * w, y + (b + 1) / 4 * h)
                    if (a + b) % 3 == 0:
                        d.pieslice(q, 90, 270, fill=e)
                    elif (a + b) % 3 == 1:
                        d.polygon([(q[0], q[3]), (q[2], q[3]), ((q[0] + q[2]) / 2, q[1])], fill=e)
                    else:
                        d.ellipse((q[0] + 40, q[1] + 40, q[2] - 40, q[3] - 40), fill=e)
        elif n == "saida":
            R(0, 0, 1, 1, VERDE)
            T(0.5, 0.5, "SAÍDA", 150, BRANCO, 900)
        elif n == "bandeira":                              # listras de obstáculo
            R(0, 0, 1, 1, (250, 190, 20))
            faixa = Image.new("RGB", (int(w), int(h)), (250, 190, 20))
            q = ImageDraw.Draw(faixa)
            for k in range(-4, 5):
                a = k * w / 4
                q.polygon([(a, h), (a + w / 8, h), (a + w / 8 + h, 0), (a + h, 0)], fill=PRETO)
            f.im.paste(faixa, (int(x), int(y)))
        elif n == "carga":
            R(0, 0, 1, 1, (240, 240, 236))
            T(0.5, 0.36, "CARGA E", 120, PRETO, 900)
            T(0.5, 0.62, "DESCARGA", 120, PRETO, 900)
        elif n.startswith("tapume"):
            c = (56, 120, 160) if n.endswith("a") else (210, 90, 60)
            R(0, 0, 1, 1, c)
            T(0.5, 0.4, "OBRA" if n.endswith("a") else "VENDE-SE", 170, BRANCO, 900)
            T(0.5, 0.68, "desculpe o transtorno" if n.endswith("a") else "terreno 10 x 38", 56, BRANCO)
        elif n.startswith("outdoor"):
            if n.endswith("a"):
                R(0, 0, 1, 1, (24, 60, 110))
                T(0.5, 0.26, "CINTO", 190, AMARELO, 900)
                T(0.5, 0.54, "em todos os bancos", 78, BRANCO)
                T(0.5, 0.82, "Vila Aurora no trânsito", 50, (180, 210, 240), 500)
            else:
                R(0, 0, 1, 1, (244, 240, 230))
                T(0.5, 0.26, "SE BEBER", 150, VERMELHO, 900)
                T(0.5, 0.52, "não dirija", 120, PRETO)
                T(0.5, 0.82, "campanha municipal", 50, (90, 90, 90), 500)
        else:
            t = {"baliza": "BALIZA", "ladeira": "LADEIRA 12%", "motos": "MOTOS", "pesados": "PESADOS"}[n]
            R(0, 0, 1, 1, (250, 190, 20))
            R(0.03, 0.03, 0.97, 0.97, (24, 28, 34))
            T(0.5, 0.5, t, 190, (250, 190, 20), 900, 0.86)
    return f.pronta()


def uv(cols, lins, i, m=1.5):
    e = m / 1024
    x, y = i % cols, i // cols
    return x / cols + e, y / lins + e, (x + 1) / cols - e, (y + 1) / lins - e


if __name__ == "__main__":
    import sys
    g = np.hstack([np.hstack([t()[0]]) for t in (janelas, portas)])
    g2 = np.hstack([t()[0] for t in (vitrines, letreiros)])
    g3 = np.hstack([avisos()[0], np.zeros((1024, 1024, 3))])
    Image.fromarray((np.clip(np.vstack([g, g2, g3]), 0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
