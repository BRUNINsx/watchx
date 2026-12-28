"""Árvores: folhas.webp (tufos com recorte) e arvores.glb (copa perto e longe).
Uso: python arvores.py"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from cena3d import _glb as grava_glb
from malha3d import Malha

RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/world")
N, K = 512, 2                                              # célula final e sobredesenho; folha 2 x 3 células
CEL = {"oiti": (0, 0), "fina": (1, 0), "ipe": (0, 1), "roxo": (1, 1), "palma": (0, 2), "casca": (1, 2)}
TONS = {"oiti": [(74, 112, 46), (98, 140, 58), (126, 164, 74), (56, 90, 38)], "fina": [(98, 134, 54), (124, 158, 68), (152, 178, 86), (78, 112, 48)],
        "ipe": [(236, 186, 28), (250, 210, 60), (212, 152, 18), (120, 120, 40)], "roxo": [(190, 96, 160), (214, 130, 184), (160, 70, 134), (104, 92, 70)]}


def _tufo(nome, seed):
    r = np.random.default_rng(seed)
    s = N * K
    tons = TONS[nome]
    im = Image.new("RGBA", (s, s), tons[0] + (0,))
    d = ImageDraw.Draw(im)
    for _ in range(9):                                     # galhos por baixo
        a = r.uniform(0, 6.28)
        d.line((s / 2, s * 0.6, s / 2 + math.cos(a) * s * 0.4, s / 2 + math.sin(a) * s * 0.4), fill=(74, 58, 44, 255), width=7)
    q = 1700 if nome == "fina" else 900
    for k in range(q):
        a, t = r.uniform(0, 6.28), math.sqrt(r.random()) * 0.46
        t *= 0.80 + 0.20 * math.sin(a * 5 + seed) * math.cos(a * 3)
        x, y = s / 2 + math.cos(a) * t * s, s / 2 + math.sin(a) * t * s
        L, w = (r.uniform(16, 26), r.uniform(5, 8)) if nome == "fina" else (r.uniform(34, 52), r.uniform(13, 20)) if nome == "oiti" else (r.uniform(24, 36), r.uniform(18, 26))
        g = r.uniform(0, 6.28)
        luz = 0.62 + 0.55 * k / q
        c = tuple(int(min(255, v * luz * r.uniform(0.88, 1.12))) for v in tons[int(r.choice(4, p=[0.34, 0.33, 0.22, 0.11]))])
        ux, uy = math.cos(g), math.sin(g)
        d.polygon([(x - ux * L, y - uy * L), (x - uy * w, y + ux * w), (x + ux * L, y + uy * L), (x + uy * w, y - ux * w)], fill=c + (255,))
    return im


def _palma():
    s = N * K
    r = np.random.default_rng(9)
    im = Image.new("RGBA", (s, s), (62, 92, 38, 0))
    d = ImageDraw.Draw(im)
    for k in range(120):                                   # folíolos dos dois lados da nervura; base embaixo
        t = k / 120
        y = s * (0.98 - 0.94 * t)
        L = s * 0.44 * math.sin(math.pi * (0.12 + 0.86 * t)) ** 0.6
        for sd in (-1, 1):
            c = tuple(int(v * r.uniform(0.75, 1.2)) for v in (74, 108, 44))
            x1, y1 = s / 2 + sd * L, y - L * 0.55 + r.uniform(-8, 8)
            d.polygon([(s / 2, y - 6), (s / 2, y + 6), (x1, y1)], fill=c + (255,))
    d.line((s / 2, s, s / 2, s * 0.05), fill=(118, 128, 66, 255), width=12)
    return im


def _casca():
    from tecido import fractal, nuvem
    s = N * K
    y = np.mgrid[0:s, 0:s][0] / s
    f = fractal(s, 6, 3, 5)
    v = np.repeat(nuvem(s, 40, 5)[:1], s, 0)
    a = np.clip(0.45 * f + 0.55 * v, 0, 1)[..., None]
    c = np.array([92, 78, 64]) * (0.6 + 0.8 * a)
    return Image.fromarray(np.dstack([np.clip(c, 0, 255), np.full((s, s), 255)]).astype(np.uint8), "RGBA")


def textura():
    out = Image.new("RGBA", (2 * N, 3 * N))
    for k, (nome, (i, j)) in enumerate(CEL.items()):
        im = _palma() if nome == "palma" else _casca() if nome == "casca" else _tufo(nome, k + 2)
        a = im.getchannel("A").resize((N, N), Image.LANCZOS)
        # Cor espalhada para fora do recorte: sem borda clara nas mipmaps.
        rgb, al = im, im.getchannel("A")
        base = Image.new("RGB", im.size)
        base.paste(im.convert("RGB"), (0, 0), al)
        for raio in (24, 8, 3):
            w = np.asarray(al.filter(ImageFilter.GaussianBlur(raio)), float)[..., None] / 255
            b = np.asarray(Image.composite(im.convert("RGB"), Image.new("RGB", im.size), al).filter(ImageFilter.GaussianBlur(raio)), float)
            cheio = np.where(w > 0.02, b / np.maximum(w, 0.02), np.array(im.getpixel((0, 0))[:3]))
            base = Image.composite(im.convert("RGB"), Image.fromarray(np.clip(cheio if raio == 24 else np.where(w > 0.3, cheio, np.asarray(base)), 0, 255).astype(np.uint8)), al)
        rgb = base.resize((N, N), Image.LANCZOS).convert("RGBA")
        rgb.putalpha(a)
        out.paste(rgb, (i * N, j * N))
    out.save(os.path.join(RAIZ, "folhas.webp"), quality=88, exact=True)


def _uv(nome, m=0.004):
    i, j = CEL[nome]
    return i / 2 + m, j / 3 + m, (i + 1) / 2 - m, (j + 1) / 3 - m


def _galho(m, a, b, r0, r1, lados):
    a, b = np.array(a, float), np.array(b, float)
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross(d, (1.0, 0, 0.13))
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    t = np.linspace(0, 2 * math.pi, lados + 1)
    n = np.cos(t)[:, None] * u + np.sin(t)[:, None] * w
    U = _uv("casca")
    uu = U[0] + (U[2] - U[0]) * t / (2 * math.pi)
    k = lados + 1
    I = [q for i in range(lados) for q in ((i, i + 1, k + i), (i + 1, k + i + 1, k + i))]
    m.soma(np.vstack([a + n * r0, b + n * r1]), np.vstack([n, n]), np.vstack([np.column_stack([uu, np.full(k, U[3])]), np.column_stack([uu, np.full(k, U[1])])]), I, "liso", 1.0, 0.0)


def _folha(m, c, x, y, cel, tom, cen, bal):
    """Tufo: quadrado c ± x ± y; a normal aponta para fora da copa."""
    P = np.array([c - x + y, c - x - y, c + x - y, c + x + y])
    n = P - cen
    n = n / np.linalg.norm(n, axis=1)[:, None] + (0, 0.35, 0)
    n /= np.linalg.norm(n, axis=1)[:, None]
    u = _uv(cel)
    m.soma(P, n, [(u[0], u[1]), (u[0], u[3]), (u[2], u[3]), (u[2], u[1])], [(0, 1, 2), (0, 2, 3)], "liso", tom, bal)


def copa(m, r, cen, raio, alto, n, tam, cel, tom):
    cen = np.array(cen, float)
    for k in range(n):                                     # pontos bem distribuídos na casca
        y = 1 - 1.75 * (k + 0.5) / n
        a = k * 2.399963 + r.uniform(-0.3, 0.3)
        q = math.sqrt(max(1 - y * y, 0))
        f = np.array([math.cos(a) * q, y, math.sin(a) * q])
        c = cen + f * (raio, alto, raio) * r.uniform(0.66, 0.92)
        v = f + r.normal(0, 0.45, 3)
        v /= np.linalg.norm(v)
        x = np.cross(v, (0, 1.0, 0.01))
        x /= np.linalg.norm(x)
        yy = np.cross(x, v)
        g = r.uniform(0, 6.28)
        t = tam * r.uniform(0.85, 1.2) / 2
        luz = 0.62 + 0.38 * (y + 0.75) / 1.75              # por dentro e embaixo é mais escuro
        _folha(m, c, (x * math.cos(g) + yy * math.sin(g)) * t, (yy * math.cos(g) - x * math.sin(g)) * t, cel, tom * luz, cen - (0, alto * 0.5, 0), 1.0)


# nome: (altura do tronco, raio, meia altura, tufos, tamanho, célula, tom)
ESPECIES = {"oiti": (2.7, 2.5, 1.9, 46, 1.9, "oiti", 0.95), "sibipiruna": (4.0, 4.0, 1.7, 54, 2.5, "fina", 1.0),
            "ipe": (3.3, 2.6, 1.6, 40, 1.9, "ipe", 1.0), "ipe_roxo": (3.3, 2.7, 1.7, 40, 1.9, "roxo", 1.0)}


def _tom(v):
    return ((v + 0.055) / 1.055) ** 2.4 if v > 0.04 else v / 12.92


def arvore(nome, longe):
    h, raio, alto, n, tam, cel, tom = ESPECIES[nome]
    m, r = Malha(), np.random.default_rng(len(nome))
    cy = h + alto * 0.8
    if longe:
        _galho(m, (0, -0.3, 0), (0, h + 0.6, 0), 0.16, 0.10, 4)
        copa(m, r, (0, cy, 0), raio, alto, 13, tam * 1.75, cel, tom)
        return m.junta()
    _galho(m, (0, -0.3, 0), (0.05, h * 0.62, 0.03), 0.19, 0.14, 7)
    for k in range(5):
        a = k * 1.26 + 0.4
        _galho(m, (0.05, h * 0.58, 0.03), (math.cos(a) * raio * 0.55, h + alto * r.uniform(0.35, 0.8), math.sin(a) * raio * 0.55), 0.10, 0.035, 4)
    copa(m, r, (0, cy, 0), raio, alto, n, tam, cel, tom)
    return m.junta()


def palmeira(longe):
    m, r = Malha(), np.random.default_rng(4)
    H = 8.5
    _galho(m, (0, -0.3, 0), (0, 1.6, 0), 0.24, 0.17, 5 if longe else 8)
    _galho(m, (0, 1.6, 0), (0.08, H - 1.0, 0), 0.17, 0.12, 4 if longe else 7)
    _galho(m, (0.08, H - 1.0, 0), (0.08, H, 0), 0.13, 0.07, 4 if longe else 6)
    n, seg = (9, 2) if longe else (15, 4)
    u = _uv("palma")
    for k in range(n):
        a, sobe = k * 2.4, r.uniform(0.15, 1.1)
        d = np.array([math.cos(a), 0, math.sin(a)])
        lado = np.array([-d[2], 0, d[0]]) * 0.62
        L, pts = 2.9, [np.array([0.08, H - 0.05, 0])]
        for s in range(seg):
            ang = sobe - (s + 0.6) / seg * 1.75
            pts.append(pts[-1] + (d * math.cos(ang) + np.array([0, math.sin(ang), 0])) * L / seg)
        for s in range(seg):
            t0, t1 = s / seg, (s + 1) / seg
            v0, v1 = u[3] - (u[3] - u[1]) * t0, u[3] - (u[3] - u[1]) * t1
            m.soma([pts[s] - lado, pts[s] + lado, pts[s + 1] + lado, pts[s + 1] - lado], d * 0.25 + np.array([0, 0.97, 0]),
                   [(u[0], v0), (u[2], v0), (u[2], v1), (u[0], v1)], [(0, 1, 2), (0, 2, 3)], "liso", 0.95, 0.4 + t1)
    return m.junta()


if __name__ == "__main__":
    textura()
    nos = [(q + s, arvore(q, bool(s)), "folhagem") for q in ESPECIES for s in ("", "_longe")] + [("palmeira", palmeira(False), "folhagem"), ("palmeira_longe", palmeira(True), "folhagem")]
    grava_glb(os.path.join(RAIZ, "arvores.glb"), nos)
    print({n: len(m["i"]) for n, m, _ in nos})
