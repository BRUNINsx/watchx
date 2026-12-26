"""Segunda leva de camadas desenhadas: gelo e as placas dos mapas novos."""
import math

import numpy as np
from PIL import Image, ImageDraw

from camadas import PLACAS2 as P
from desenhos import (AMARELO, AZUL, BRANCO, LARANJA, ROSA, TINTA, VERDE, VERMELHO,
                      _alvo, _boneco, _letreiro, _normal, _nr, _ruido, _texto)

NEVE, NOITE = (232, 240, 248), (18, 24, 46)


def gelo(s, sn):
    """Gelo de lago: azul fundo, neve soprada e trincas brancas ramificadas."""
    fundo, sopro = _ruido(s, 4, 41), _ruido(s, 16, 42) * 0.6 + _ruido(s, 64, 43) * 0.4
    a = np.array([0.50, 0.68, 0.78]) + (fundo[..., None] - 0.5) * np.array([0.20, 0.17, 0.13])
    neve = np.clip((sopro - 0.60) * 4.0, 0, 0.7)[..., None]
    r = np.random.default_rng(44)
    im = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(im)
    for _ in range(9):
        x, y, ang = r.uniform(0, s), r.uniform(0, s), r.uniform(0, 6.28)
        for k in range(26):
            nx, ny = x + math.cos(ang) * 26, y + math.sin(ang) * 26
            for ox in (-s, 0, s):
                for oy in (-s, 0, s):
                    d.line((x + ox, y + oy, nx + ox, ny + oy), fill=int(225 - k * 5), width=3 if k < 9 else 2)
            if r.random() < 0.2:
                rx, ry, ra = nx, ny, ang + r.choice([-0.9, 0.9])
                for _q in range(5):
                    qx, qy = rx + math.cos(ra) * 18, ry + math.sin(ra) * 18
                    d.line((rx, ry, qx, qy), fill=120, width=2)
                    rx, ry, ra = qx, qy, ra + r.uniform(-0.3, 0.3)
            x, y, ang = nx % s, ny % s, ang + r.uniform(-0.35, 0.35)
    tr = np.asarray(im, np.float32)[..., None] / 255.0
    a = a * (1 - neve) + np.array([0.90, 0.94, 0.98]) * neve
    a = a * (1 - tr * 0.75) + np.array([0.94, 0.98, 1.0]) * tr * 0.75
    alt = np.asarray(Image.fromarray((sopro * 255).astype(np.uint8)).resize((sn, sn)), np.float32) / 255
    b = _nr(sn, 0.14, _normal(alt, 0.8))
    nn = np.asarray(Image.fromarray((neve[..., 0] * 255).astype(np.uint8)).resize((sn, sn)), np.float32) / 255
    b[..., 2] = 0.14 + nn * 0.8
    return a.astype(np.float32), b


def _quadro(d, nome, cor):
    x, y, w, h = P[nome]
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=cor)
    return x, y, w, h


def _losango(d, nome, texto, tam):
    """Placa de advertência brasileira: losango amarelo."""
    x, y, w, h = _quadro(d, nome, (86, 92, 98))
    d.rectangle((x, y, x + w - 1, y + h - 1), fill=AMARELO)
    d.rectangle((x + 5, y + 5, x + w - 6, y + h - 6), outline=TINTA, width=5)
    for i, t in enumerate(texto):
        _texto(d, (x + 8, y + h / 2 - len(texto) * tam / 2 + i * tam, w - 16, tam), t, TINTA, tam)


def _publico(d, r):
    """Torcida: cabeças e camisas em fileiras, repete na horizontal."""
    x, y, w, h = _quadro(d, "publico", (30, 30, 42))
    peles = [(238, 196, 160), (196, 140, 98), (140, 92, 62), (92, 60, 42)]
    camisas = [AMARELO, VERMELHO, VERDE, AZUL, BRANCO, LARANJA, ROSA, (120, 90, 170)]
    for j in range(4):
        yy = y + 4 + j * 32
        d.rectangle((x, yy + 24, x + w - 1, yy + 31), fill=(66, 68, 80))
        for i in range(21):
            if r.random() < 0.08:
                continue
            cx = x + 10 + i * 24.4 + r.uniform(-3, 3) * (0 < i < 20)
            c = camisas[int(r.integers(8))]
            pele = peles[int(r.integers(4))]
            if r.random() < 0.3:
                for s in (-1, 1):
                    d.line((cx + s * 7, yy + 16, cx + s * 10, yy + 1), fill=pele, width=4)
            d.rounded_rectangle((cx - 9, yy + 13, cx + 9, yy + 29), 5, fill=c)
            d.ellipse((cx - 5, yy + 2, cx + 5, yy + 14), fill=pele)
            d.pieslice((cx - 6, yy, cx + 6, yy + 11), 180, 360, fill=(36, 26, 22) if r.random() < 0.7 else c)


def _vitrine(d, nome, fundo, r, pecas):
    x, y, w, h = _quadro(d, nome, fundo)
    for l in range(h):
        k = 0.55 + 0.45 * l / h
        d.line((x, y + l, x + w - 1, y + l), fill=tuple(int(c * k) for c in fundo))
    d.rectangle((x, y + 4, x + w - 1, y + 10), fill=(255, 244, 210))
    for j in range(3):
        yy = y + 62 + j * 56
        d.rectangle((x + 6, yy, x + w - 7, yy + 5), fill=(96, 74, 54))
        xx = x + 12
        while xx < x + w - 30:
            pw, ph = int(r.integers(12, 28)), int(r.integers(18, 44))
            c = pecas[int(r.integers(len(pecas)))]
            d.rounded_rectangle((xx, yy - ph, xx + pw, yy - 1), 3, fill=c)
            d.rectangle((xx + 2, yy - ph * 0.6, xx + pw - 2, yy - ph * 0.35), fill=(245, 240, 225))
            xx += pw + int(r.integers(3, 9))
    d.polygon([(x + 30, y), (x + 74, y), (x + 14, y + h - 1), (x - 0, y + h - 1), (x, y + 90)], fill=tuple(min(255, int(c * 1.25) + 18) for c in fundo))


def placas2(s, sn):
    im = Image.new("RGB", (s, s), (120, 120, 120))
    d, r = ImageDraw.Draw(im), np.random.default_rng(77)
    # Telão: queda ao vivo, em cores de transmissão.
    x, y, w, h = P["telao"]
    for l in range(h):
        k = l / h
        d.line((x, y + l, x + w - 1, y + l), fill=(int(24 + 60 * k), int(30 + 20 * k), int(86 + 40 * k)))
    for a in range(0, 360, 20):
        d.pieslice((x - 60, y - 220, x + w + 60, y + h + 200), a, a + 9, fill=(58, 48, 128))
    _boneco(d, x + w / 2 - 110, y + 124, AMARELO)
    _texto(d, (x + 230, y + 42, 262, 90), "TOMBO", BRANCO, 104, True)
    _texto(d, (x + 230, y + 126, 262, 60), "DA RODADA", AMARELO, 58, True)
    d.rectangle((x, y + h - 52, x + w - 1, y + h - 1), fill=VERMELHO)
    _texto(d, (x + 8, y + h - 50, w - 16, 46), "AO VIVO  ·  NOTA DO JÚRI: 9,8", BRANCO, 42)
    x, y, w, h = _quadro(d, "posto", VERMELHO)
    d.rectangle((x, y + 100, x + w - 1, y + 114), fill=AMARELO)
    d.ellipse((x + 12, y + 8, x + 100, y + 96), fill=BRANCO)
    _alvo(d, x + 56, y + 52, 38)
    _texto(d, (x + 106, y + 6, w - 112, 90), "POSTO DO TOMBO", BRANCO, 92, True)
    x, y, w, h = _quadro(d, "arena", NOITE)
    _alvo(d, x + 62, y + 64, 50)
    _alvo(d, x + w - 62, y + 64, 50)
    _texto(d, (x + 116, y + 8, w - 232, 112), "ARENA TOMBO", AMARELO, 110, True)
    _letreiro(d, P["ferrovelho"], (92, 58, 34), (255, 216, 120), [("FERRO-VELHO DO TIÃO", 62), ("COMPRO, VENDO E EMPILHO", 26)], (255, 216, 120))
    _letreiro(d, P["estacao"], (96, 40, 30), BRANCO, [("ESTAÇÃO SERRA GELADA", 60), ("ALTITUDE 1.890 m  ·  JUÍZO 0 m", 26)], BRANCO)
    _publico(d, r)
    for n, f, c, t in (("anuncio_a", AMARELO, TINTA, "GESSO FÁCIL — SECA EM 5 MIN"), ("anuncio_b", (20, 96, 72), BRANCO, "PNEUS CARECA: ADERÊNCIA ZERO"),
                       ("anuncio_c", (176, 34, 30), (255, 236, 170), "ÓLEO BATE-FORTE 20W50"), ("anuncio_d", (30, 74, 150), BRANCO, "CAFÉ ATROPELO — ACORDA MESMO")):
        _letreiro(d, P[n], f, c, [(t, 46)])
    _letreiro(d, P["globo"], TINTA, LARANJA, [("GLOBO DA QUEDA", 80)], LARANJA)
    _letreiro(d, P["bar"], (32, 92, 84), (255, 230, 150), [("BAR SECO", 58), ("ÁGUA: SÓ AMANHÃ", 24)], (255, 230, 150))
    _letreiro(d, P["canion"], (26, 104, 66), BRANCO, [("CÂNION DO TOMBO", 38), ("SEM PONTE  ·  300 m", 28)], BRANCO)
    _letreiro(d, P["cafe"], (120, 46, 34), (255, 232, 190), [("CAFÉ QUENTÃO", 50), ("LAREIRA E CURATIVO", 24)], (255, 232, 190))
    _letreiro(d, P["salto"], AZUL, BRANCO, [("SALTO DO JUÍZO", 44), ("VOE COM CUIDADO", 28)], BRANCO)
    _losango(d, "perigo", ["PONTE", "CAÍDA"], 44)
    x, y, w, h = _quadro(d, "br", BRANCO)
    d.polygon([(x + 10, y + 14), (x + 118, y + 14), (x + 118, y + 70), (x + 64, y + 122), (x + 10, y + 70)], fill=TINTA)
    _texto(d, (x + 14, y + 14, 100, 34), "TB", BRANCO, 34)
    _texto(d, (x + 18, y + 44, 92, 48), "088", BRANCO, 50)
    x, y, w, h = _quadro(d, "curva", AMARELO)
    for i in (-1, 0, 1):
        q = x + 40 + i * 42
        d.polygon([(q, y + 8), (q + 24, y + 8), (q + 56, y + 64), (q + 24, y + 120), (q, y + 120), (q + 32, y + 64)], fill=TINTA)
    _losango(d, "gelo_fino", ["GELO", "LISO"], 48)
    for n, c, forma in (("pista_azul", (28, 98, 190), 0), ("pista_preta", (24, 24, 28), 1)):
        x, y, w, h = _quadro(d, n, NEVE)
        if forma:
            d.polygon([(x + 64, y + 8), (x + 120, y + 64), (x + 64, y + 120), (x + 8, y + 64)], fill=c)
        else:
            d.ellipse((x + 10, y + 10, x + 118, y + 118), fill=c)
        mini = Image.new('RGBA', (160, 160), (0, 0, 0, 0))
        _boneco(ImageDraw.Draw(mini), 80, 80, BRANCO)
        mini = mini.resize((84, 84), Image.LANCZOS)
        im.paste(mini, (x + 22, y + 22), mini)
    _bueiros(d)
    _bomba(d)
    _miudos(d)
    _vitrine(d, "vitrine_a", (74, 58, 44), r, [VERMELHO, AMARELO, VERDE, LARANJA, (240, 230, 210), (150, 90, 50)])
    _vitrine(d, "vitrine_b", (44, 66, 78), r, [AZUL, ROSA, BRANCO, (120, 200, 210), VERDE, AMARELO])
    a = np.asarray(im, np.float32) / 255.0
    return a * (0.95 + 0.06 * _ruido(s, 32, 5))[..., None], _nr(sn, 0.55)


def _bueiros(d):
    x, y, w, h = _quadro(d, "bueiro", (74, 76, 80))
    d.ellipse((x + 2, y + 2, x + 125, y + 125), fill=(40, 41, 45))
    d.ellipse((x + 8, y + 8, x + 119, y + 119), fill=(98, 98, 100))
    for i in range(-5, 6):
        for j in range(-5, 6):
            if i * i + j * j < 26:
                q = 5 if (i + j) % 2 else 3
                d.rectangle((x + 64 + i * 10 - q, y + 64 + j * 10 - 2, x + 64 + i * 10 + q, y + 64 + j * 10 + 2), fill=(58, 58, 62))
    d.rectangle((x + 34, y + 54, x + 94, y + 74), fill=(98, 98, 100))
    _texto(d, (x + 30, y + 52, 68, 24), "ESGOTO", (44, 44, 48), 24)
    x, y, w, h = _quadro(d, "grelha", (92, 92, 94))
    for i in range(8):
        d.rounded_rectangle((x + 9 + i * 14.4, y + 10, x + 17 + i * 14.4, y + 118), 4, fill=(16, 16, 20))


def _bomba(d):
    x, y, w, h = _quadro(d, "bomba", (236, 232, 220))
    d.rectangle((x, y, x + w - 1, y + 30), fill=VERMELHO)
    _texto(d, (x, y + 1, w, 28), "TOMBO", BRANCO, 30, True)
    for i, (t, c) in enumerate((("88,88", (190, 230, 120)), ("5,99", (190, 230, 120)))):
        d.rectangle((x + 14, y + 40 + i * 40, x + w - 15, y + 74 + i * 40), fill=(30, 40, 32))
        _texto(d, (x + 14, y + 40 + i * 40, w - 29, 34), t, c, 34)
    for i, c in enumerate((VERDE, AMARELO, (60, 60, 66))):
        d.rounded_rectangle((x + 14 + i * 36, y + 128, x + 42 + i * 36, y + 166), 5, fill=c)
    x, y, w, h = _quadro(d, "precos", TINTA)
    _texto(d, (x, y + 6, w, 30), "HOJE", AMARELO, 32, True)
    for i, (t, v) in enumerate((("COMUM", "5,99"), ("ETANOL", "4,19"), ("DIESEL", "6,06"), ("TOMBO", "0,00"))):
        d.line((x + 8, y + 40 + i * 38, x + w - 9, y + 40 + i * 38), fill=(80, 84, 96), width=2)
        _texto(d, (x + 4, y + 44 + i * 38, 64, 32), t, BRANCO, 24)
        _texto(d, (x + 66, y + 42 + i * 38, 58, 34), v, (255, 120, 60), 34)


def _miudos(d):
    """Lambe-lambes estreitos."""
    x, y, w, h = _quadro(d, "cartaz_d", (242, 196, 40))
    _boneco(d, x + 64, y + 70, TINTA)
    _texto(d, (x, y + 118, w, 34), "PROCURA-SE", TINTA, 32)
    _texto(d, (x, y + 150, w, 30), "DUBLÊ INTEIRO", VERMELHO, 28)
    x, y, w, h = _quadro(d, "cartaz_e", (226, 70, 110))
    _texto(d, (x, y + 10, w, 40), "FORRÓ", BRANCO, 46, True)
    _texto(d, (x, y + 52, w, 30), "NO GESSO", AMARELO, 34, True)
    for i in range(3):
        d.ellipse((x + 16 + i * 34, y + 94, x + 44 + i * 34, y + 122), fill=[AMARELO, BRANCO, (90, 210, 200)][i])
    _texto(d, (x, y + 140, w, 36), "SÁB 22H", BRANCO, 38)
