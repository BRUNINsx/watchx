"""Camadas desenhadas aqui (sem foto): liso, calçadão, azulejo, vidro, placas, mural."""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from camadas import PLACAS

FONTES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/fonts")
AMARELO, TINTA, BRANCO, VERMELHO = (255, 200, 30), (22, 24, 30), (245, 241, 230), (214, 52, 40)
VERDE, AZUL, LARANJA, ROSA = (24, 128, 88), (26, 92, 168), (238, 116, 34), (226, 70, 110)


def fonte(tam, italico=False):
    return ImageFont.truetype(os.path.join(FONTES, "barlow-condensed-800i.woff2" if italico else "barlow-condensed-800.woff2"), tam)


def _nr(sn, rough, normal=None):
    b = np.zeros((sn, sn, 3), np.float32)
    b[..., :2] = 0.5 if normal is None else normal
    b[..., 2] = rough
    return b


def _ruido(lado, celulas, seed):
    """Ruído suave que repete nas bordas."""
    r = np.random.default_rng(seed).random((celulas, celulas)).astype(np.float32)
    r = np.pad(r, 2, mode="wrap")
    esc = lado // celulas
    im = Image.fromarray((r * 255).astype(np.uint8)).resize((lado + 4 * esc,) * 2, Image.BICUBIC)
    return np.asarray(im, np.float32)[2 * esc:2 * esc + lado, 2 * esc:2 * esc + lado] / 255.0


def _normal(alt, forca):
    dx = (np.roll(alt, -1, 1) - np.roll(alt, 1, 1)) * forca
    dy = (np.roll(alt, -1, 0) - np.roll(alt, 1, 0)) * forca
    inv = 1.0 / np.sqrt(dx * dx + dy * dy + 1.0)
    return np.dstack([0.5 - 0.5 * dx * inv, 0.5 + 0.5 * dy * inv])


def liso(s, sn):
    n = _ruido(s, 8, 1) * 0.6 + _ruido(s, 64, 2) * 0.4
    a = np.repeat((0.90 + (n - 0.5) * 0.10)[..., None], 3, 2)
    return a, _nr(sn, 0.62)


def _pedrinhas(s, n, seed):
    """Mosaico português: célula de cada pixel, distância à junta e brilho da pedra."""
    rng = np.random.default_rng(seed)
    jit = rng.random((n, n, 2)) * 0.55 + 0.22
    tom = rng.random((n, n)).astype(np.float32)
    g = (np.arange(s) + 0.5) / s * n
    px, py = np.meshgrid(g, g)
    cx, cy = np.floor(px).astype(int), np.floor(py).astype(int)
    d1 = np.full((s, s), 9.0, np.float32)
    d2, idx, ix, iy = d1.copy(), np.zeros((s, s)), px * 0, py * 0
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            i, j = (cx + ox) % n, (cy + oy) % n
            sx, sy = cx + ox + jit[j, i, 0], cy + oy + jit[j, i, 1]
            d = np.maximum(np.abs(px - sx), np.abs(py - sy)) * 0.6 + np.hypot(px - sx, py - sy) * 0.4
            menor = d < d1
            d2 = np.where(menor, d1, np.minimum(d2, d))
            d1 = np.where(menor, d, d1)
            idx = np.where(menor, tom[j, i], idx)
            ix, iy = np.where(menor, sx / n, ix), np.where(menor, sy / n, iy)
    return ix, iy, np.clip((d2 - d1) * 5.0, 0, 1), idx


def calcadao(s, sn):
    ix, iy, junta, tom = _pedrinhas(s, 52, 5)
    onda = iy * 2.0 + 0.27 * np.sin(ix * 2 * math.pi)
    escuro = (onda % 1.0) < 0.5
    base = np.where(escuro[..., None], np.array([0.17, 0.17, 0.19]), np.array([0.80, 0.77, 0.70]))
    a = base * (0.84 + 0.30 * tom)[..., None]
    a = a * (0.62 + 0.38 * junta)[..., None]
    alt = np.asarray(Image.fromarray((junta * 255).astype(np.uint8)).resize((sn, sn), Image.BOX), np.float32) / 255
    return a.astype(np.float32), _nr(sn, 0.6, _normal(alt, 0.8))


def azulejo(s, sn):
    """Ladrilho claro com motivo geométrico; a cor da peça vem do vértice."""
    im = Image.new("L", (s, s), 236)
    d = ImageDraw.Draw(im)
    n, c = 4, s // 4
    for j in range(n):
        for i in range(n):
            x, y = i * c, j * c
            k = (i + 2 * j) % 4
            if k == 0:
                d.pieslice((x - c, y - c, x + c, y + c), 0, 90, fill=120)
                d.pieslice((x - c // 2, y - c // 2, x + c // 2, y + c // 2), 0, 90, fill=236)
            elif k == 1:
                d.polygon([(x + c // 2, y), (x + c, y + c // 2), (x + c // 2, y + c), (x, y + c // 2)], fill=140)
                d.polygon([(x + c // 2, y + c // 4), (x + 3 * c // 4, y + c // 2), (x + c // 2, y + 3 * c // 4), (x + c // 4, y + c // 2)], fill=236)
            elif k == 2:
                d.pieslice((x, y, x + 2 * c, y + 2 * c), 180, 270, fill=120)
                d.pieslice((x + c // 2, y + c // 2, x + 3 * c // 2, y + 3 * c // 2), 180, 270, fill=236)
            else:
                d.polygon([(x, y), (x + c, y), (x, y + c)], fill=150)
    alt = Image.new("L", (s, s), 255)
    e = ImageDraw.Draw(alt)
    for i in range(n + 1):
        for dd, cor in ((d, 175), (e, 0)):
            dd.rectangle((i * c - 4, 0, i * c + 4, s), fill=cor)
            dd.rectangle((0, i * c - 4, s, i * c + 4), fill=cor)
    a = np.asarray(im, np.float32) / 255.0
    a = np.repeat((a * (0.93 + 0.12 * _ruido(s, 16, 3)))[..., None], 3, 2)
    h = np.asarray(alt.resize((sn, sn), Image.BOX), np.float32) / 255
    return a, _nr(sn, 0.22, _normal(h, 0.7))


def vidro(s, sn):
    """16 vidraças diferentes (4x4): fundo escuro, cortina e um reflexo de céu."""
    im = Image.new("RGB", (s, s))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(11)
    c = s // 4
    cortinas = [(214, 196, 160), (196, 92, 74), (120, 156, 168), (226, 214, 196), (208, 160, 70), (120, 140, 96)]
    for k in range(16):
        x, y = (k % 4) * c, (k // 4) * c
        for l in range(c):
            t = l / c
            d.line((x, y + l, x + c, y + l), fill=(int(58 - 34 * t), int(78 - 42 * t), int(98 - 48 * t)))
        if k % 4 != 3:
            cor = cortinas[int(rng.integers(len(cortinas)))]
            larg = int(c * rng.uniform(0.16, 0.36))
            for lado in (0, 1):
                for p in range(larg):
                    f = 0.40 + 0.22 * math.sin(p * 0.42)
                    xx = x + p if lado == 0 else x + c - 1 - p
                    d.line((xx, y, xx, y + c), fill=tuple(int(v * f) for v in cor))
        brilho = Image.new("L", (c, c), 0)
        ImageDraw.Draw(brilho).polygon([(c * 0.1, c), (c * 0.55, 0), (c * 0.85, 0), (c * 0.4, c)], fill=46)
        im.paste(Image.new("RGB", (c, c), (190, 214, 230)), (x, y), brilho.filter(ImageFilter.GaussianBlur(5)))
    return np.asarray(im, np.float32) / 255.0, _nr(sn, 0.10)


def mural(s, sn):
    """4 painéis: formas modernistas em módulos, para muros e empenas."""
    im = Image.new("RGB", (s, s))
    d = ImageDraw.Draw(im)
    paletas = [((26, 92, 168), BRANCO), ((236, 178, 44), (196, 62, 44)), ((22, 120, 104), (240, 214, 160)), ((226, 84, 60), (34, 44, 92))]
    h = s // 2
    for q, (a, b) in enumerate(paletas):
        ox, oy = (q % 2) * h, (q // 2) * h
        rng = np.random.default_rng(20 + q)
        n = 8
        c = h // n
        for j in range(n):
            for i in range(n):
                x, y = ox + i * c, oy + j * c
                cell = Image.new("RGB", (c, c), b)
                dc = ImageDraw.Draw(cell)
                r = int(rng.integers(4))
                dc.pieslice((-c, -c, c - 1, c - 1), 0, 90, fill=a)
                if q in (1, 3):
                    dc.pieslice((-c // 2, -c // 2, c // 2, c // 2), 0, 90, fill=AMARELO if q == 3 else BRANCO)
                im.paste(cell.rotate(90 * r), (x, y))
    a = np.asarray(im, np.float32) / 255.0
    a = a * (0.86 + 0.18 * _ruido(s, 32, 9))[..., None]
    return a, _nr(sn, 0.7)


# --- Placas ---------------------------------------------------------------------

def _texto(d, caixa, texto, cor, tam, italico=False):
    x, y, w, h = caixa
    f = fonte(tam, italico)
    while f.getlength(texto) > w * 0.93:
        tam -= 2
        f = fonte(tam, italico)
    d.text((x + w / 2, y + h / 2 - tam * 0.02), texto, font=f, fill=cor, anchor="mm")


def _letreiro(d, r, fundo, cor, linhas, borda=None):
    x, y, w, h = r
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fundo)
    if borda:
        d.rectangle((x + 4, y + 4, x + w - 5, y + h - 5), outline=borda, width=4)
    total, yy = sum(t for _, t in linhas), y + 8
    for t, tam in linhas:
        alt = (h - 16) * tam / total
        _texto(d, (x + 8, yy, w - 16, alt), t, cor, min(tam, int(alt * 1.02)))
        yy += alt


def _alvo(d, cx, cy, r, fundo=AMARELO):
    """Marca do Instituto: alvo de crash-test em quartos."""
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=TINTA)
    q = r * 0.92
    d.ellipse((cx - q, cy - q, cx + q, cy + q), fill=fundo)
    for a in (0, 180):
        d.pieslice((cx - q, cy - q, cx + q, cy + q), a, a + 90, fill=TINTA)


def _faixa(d, r, a, b, passo=64):
    x, y, w, h = r
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=a)
    for i in range(-2, w // passo + 2):
        p = x + i * passo
        pts = [(p, y + h), (p + h * 0.7, y), (p + h * 0.7 + passo / 2, y), (p + passo / 2, y + h)]
        d.polygon([(min(max(px, x), x + w - 1), py) for px, py in pts], fill=b)


def _cartaz(im, r, fundo, titulo, texto, cor, desenho):
    x, y, w, h = r
    d = ImageDraw.Draw(im)
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=fundo)
    d.rectangle((x + 6, y + 6, x + w - 7, y + h - 7), outline=cor, width=3)
    _texto(d, (x, y + 12, w, 46), titulo, cor, 44)
    desenho(d, x + w / 2, y + 140)
    for i, t in enumerate(texto):
        _texto(d, (x, y + 212 + i * 30, w, 30), t, cor, 28)


def _boneco(d, cx, cy, cor):
    """Boneco em queda livre, só formas grossas."""
    d.ellipse((cx - 58, cy - 56, cx - 18, cy - 16), fill=cor)
    for x0, y0, x1, y1 in ((-26, -24, 24, 14), (24, 14, 62, -14), (24, 14, 46, 52), (-10, -12, 22, -52), (-10, -12, -42, 34)):
        d.line((cx + x0, cy + y0, cx + x1, cy + y1), fill=cor, width=17)
        for px, py in ((x0, y0), (x1, y1)):
            d.ellipse((cx + px - 8, cy + py - 8, cx + px + 8, cy + py + 8), fill=cor)


def placas(s, sn):
    im = Image.new("RGB", (s, s), (120, 120, 120))
    d = ImageDraw.Draw(im)
    P = PLACAS
    x, y, w, h = P["alvo"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=BRANCO)
    _alvo(d, x + w / 2, y + h / 2, w * 0.47)
    x, y, w, h = P["instituto"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=TINTA)
    _alvo(d, x + 66, y + 64, 48)
    _texto(d, (x + 120, y + 6, 510, 80), "INSTITUTO TOMBO", AMARELO, 88)
    _texto(d, (x + 120, y + 84, 510, 36), "CIÊNCIA DA QUEDA DESDE ONTEM", BRANCO, 34)
    _faixa(d, P["faixa"], AMARELO, TINTA)
    _letreiro(d, P["boteco"], (150, 34, 30), (255, 226, 150), [("BOTECO DO", 40), ("CAPOTE", 62)], (255, 226, 150))
    _letreiro(d, P["padaria"], (244, 226, 188), (128, 60, 24), [("PADARIA", 40), ("PÃO DE QUEDA", 54)], (128, 60, 24))
    _letreiro(d, P["farmacia"], (240, 246, 242), VERDE, [("FARMÁCIA", 40), ("SOS OSSO", 60)], VERDE)
    _letreiro(d, P["mercadinho"], (24, 104, 66), (255, 232, 90), [("MERCADINHO", 40), ("ZÉ RAMPA", 60)])
    _letreiro(d, P["borracharia"], (252, 204, 40), TINTA, [("BORRACHARIA", 58), ("FURO, REMENDO E CAPOTAGEM", 28)], TINTA)
    _letreiro(d, P["lanches"], LARANJA, BRANCO, [("LANCHES", 40), ("X-TOMBO", 60)])
    _letreiro(d, P["barbearia"], (28, 44, 92), BRANCO, [("BARBEARIA", 50), ("CORTE RENTE", 36)], (214, 52, 40))
    _letreiro(d, P["acai"], (92, 32, 116), BRANCO, [("AÇAÍ", 70)])
    x, y, w, h = P["pare"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=(190, 30, 34))
    d.regular_polygon((x + 64, y + 64, 62), 8, rotation=22.5, fill=(190, 30, 34), outline=BRANCO)
    _texto(d, (x + 8, y, w - 16, h), "PARE", BRANCO, 58)
    for nome in ("ladeira", "atencao", "seta"):
        x, y, w, h = P[nome]
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=AMARELO)
        d.rectangle((x + 5, y + 5, x + w - 6, y + h - 6), outline=TINTA, width=5)
        if nome == "ladeira":
            d.polygon([(x + 24, y + 92), (x + 104, y + 92), (x + 24, y + 50)], fill=TINTA)
            d.rounded_rectangle((x + 46, y + 34, x + 88, y + 52), 5, fill=TINTA)
        elif nome == "atencao":
            _texto(d, (x, y, w, h), "!", TINTA, 110)
        else:
            d.polygon([(x + 22, y + 54), (x + 66, y + 54), (x + 66, y + 30), (x + 108, y + 64), (x + 66, y + 98), (x + 66, y + 74), (x + 22, y + 74)], fill=TINTA)
    for nome, t in (("boliche", "BOLICHE DE CARROS"), ("martelos", "CORREDOR DOS MARTELOS"), ("demolicao", "PÁTIO DE DEMOLIÇÃO"),
                    ("rampa", "MEGA-RAMPA"), ("estacionamento", "ESTACIONAMENTO"), ("telhados", "TRILHA DOS TELHADOS")):
        x, y, w, h = P[nome]
        d.rectangle((x, y, x + w - 1, y + h - 1), fill=TINTA)
        _alvo(d, x + 34, y + 32, 24)
        _texto(d, (x + 64, y, w - 70, h), t, AMARELO, 50)
    _cartaz(im, P["cartaz_a"], AMARELO, "PROCURA-SE", ("VOLUNTÁRIO", "PRA CAIR")[:2], TINTA, lambda dd, cx, cy: _boneco(dd, cx, cy, TINTA))
    _cartaz(im, P["cartaz_b"], (236, 226, 204), "CAPACETE", ("USE SEMPRE.", "SEMPRE MESMO"), (20, 92, 120),
            lambda dd, cx, cy: (dd.pieslice((cx - 56, cy - 54, cx + 56, cy + 58), 180, 360, fill=(214, 52, 40)),
                                dd.rounded_rectangle((cx - 66, cy - 2, cx + 66, cy + 14), 6, fill=(20, 92, 120))))
    _cartaz(im, P["cartaz_c"], (38, 48, 96), "FESTA DA LAJE", ("SÁBADO, 21H", "TRAGA O TOMBO"), (255, 214, 90),
            lambda dd, cx, cy: [dd.regular_polygon((cx + 52 * math.cos(a), cy + 40 * math.sin(a), 20), 3, rotation=int(a * 60), fill=c)
                                for a, c in zip(np.linspace(0, 5.3, 6), (VERMELHO, AMARELO, VERDE, ROSA, LARANJA, BRANCO))])
    x, y, w, h = P["fragil"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=(196, 150, 98))
    d.rectangle((x + 10, y + 10, x + w - 11, y + h - 11), outline=(130, 40, 30), width=5)
    _texto(d, (x + 20, y, w - 40, h), "FRÁGIL", (130, 40, 30), 50)
    x, y, w, h = P["inflamavel"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=(190, 34, 26))
    d.polygon([(x + 64, y + 8), (x + 120, y + 64), (x + 64, y + 120), (x + 8, y + 64)], fill=AMARELO)
    d.ellipse((x + 42, y + 52, x + 86, y + 98), fill=TINTA)
    d.polygon([(x + 68, y + 24), (x + 85, y + 66), (x + 43, y + 70)], fill=TINTA)
    d.ellipse((x + 54, y + 72, x + 74, y + 96), fill=AMARELO)
    x, y, w, h = P["melancia"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=(62, 128, 52))
    for i in range(8):
        cx = x + (i + 0.5) * w / 8
        pts = [(cx + 3 * math.sin(l * 0.12 + i) + sinal * (5 + 1.8 * math.sin(l * 0.21 + i * 2)), y + l) for sinal, faixa in ((1, range(0, h)), (-1, range(h - 1, -1, -1))) for l in faixa]
        d.polygon(pts, fill=(22, 62, 28))
    x, y, w, h = P["tv"]
    for l in range(h):
        d.line((x, y + l, x + w - 1, y + l), fill=(18 + l // 6, 34 + l // 5, 48 + l // 4))
    d.line((x + 30, y + 140, x + 100, y + 14), fill=(120, 150, 165), width=12)
    x, y, w, h = P["xadrez"]
    for j in range(4):
        for i in range(4):
            d.rectangle((x + i * 40, y + j * 40, x + i * 40 + 39, y + j * 40 + 39), fill=TINTA if (i + j) % 2 else BRANCO)
    x, y, w, h = P["logo"]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=TINTA)
    _alvo(d, x + 64, y + 58, 50)
    _texto(d, (x, y + 110, w, 48), "TOMBO", AMARELO, 48, True)
    a = np.asarray(im, np.float32) / 255.0
    return a * (0.94 + 0.08 * _ruido(s, 32, 4))[..., None], _nr(sn, 0.55)
