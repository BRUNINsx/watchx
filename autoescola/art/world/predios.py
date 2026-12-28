"""Prédios comuns, um por lote, desenhados no referencial do lote (frente em -Z,
x pela testada, fundo em +Z). Brasileiros: muro, portão, telha cerâmica, platibanda,
marquise, caixa-d'água azul."""
import math

import numpy as np

import tex_fachada
from lotes import GARAGEM, garagem_x, mundo

CASA = ["#e9dcc3", "#d9b48f", "#c8d3c5", "#e6c78f", "#cfd9e0", "#d99a86", "#f0ece2", "#b7c4a2", "#c7a9b5", "#9fb8c2", "#e3d3a4"]
PREDIO = ["#dfd8ca", "#c9b7a0", "#b9c1c4", "#e4dccb", "#a9886f", "#cfcabd", "#8f9ea6", "#d8c5b2"]
LOJA = ["#e8e2d4", "#d6a878", "#b8c8cc", "#e0c08a", "#c98f7a", "#cdd6c2", "#f0ebe0"]
MURO = ["#e2ddd2", "#cdbfa9", "#c3b8b0", "#d8c9a8", "#b9bfb9"]
FERROS = ["#3a4044", "#6b4a35", "#e4e4e0", "#2f4d63", "#7d8488"]


class Obra:
    def __init__(self, m, cena, piso, l):
        self.m, self.cena, self.l = m, cena, l
        self.r = np.random.default_rng(l["seed"])
        w = l["w"]
        self.w, self.d = w, l["d"]
        pts = [mundo(l, x, 0) for x in (0.0, w / 2, w)]
        self.y = max(piso.h(*p) for p in pts) + 0.15
        f = [mundo(l, x, z) for x in (0.5, w - 0.5) for z in (l["d"] * 0.3, l["d"] * 0.7)]
        self.fundo = min([piso.h(*p) for p in f + pts]) - self.y - 0.4     # até onde vai o alicerce
        m.t = np.eye(4)
        m.base(l["x"], self.y, l["z"], l["ry"])

    def cor(self, lista):
        return lista[int(self.r.integers(len(lista)))]

    def solido(self, x0, z0, x1, z1, h, y0=None):
        p = mundo(self.l, (x0 + x1) / 2, (z0 + z1) / 2)
        y0 = self.fundo if y0 is None else y0
        self.cena.caixa(p[0], self.y + y0, p[1], x1 - x0, h - y0, z1 - z0, math.radians(self.l["ry"]))

    def bloco(self, x0, z0, x1, z1, h, camada, cor, y0=None, faces="nsew", col=True):
        b = self.fundo if y0 is None else y0
        self.m.caixa(x0, b, z0, x1, h, z1, camada, cor, faces, pe=0.35 if y0 is None else 0.0)
        if col:
            self.solido(x0, z0, x1, z1, h, y0)

    # --- recortes na parede. face n = frente (z menor), s, e, w; u = posição ao longo dela ---
    def cola(self, face, pos, u0, y0, u1, y1, camada, uv, cor=1.0, noite=0.0, sai=0.03):
        if face == "n":
            q = [(u1, y1, pos - sai), (u1, y0, pos - sai), (u0, y0, pos - sai), (u0, y1, pos - sai)]
        elif face == "s":
            q = [(u0, y1, pos + sai), (u0, y0, pos + sai), (u1, y0, pos + sai), (u1, y1, pos + sai)]
        elif face == "e":
            q = [(pos + sai, y1, u1), (pos + sai, y0, u1), (pos + sai, y0, u0), (pos + sai, y1, u0)]
        else:
            q = [(pos - sai, y1, u0), (pos - sai, y0, u0), (pos - sai, y0, u1), (pos - sai, y1, u1)]
        self.m.quad(*q, camada, cor, uv=uv, noite=noite)

    def janela(self, face, pos, u, y, w, h, i, moldura=None):
        acesa = float(self.r.uniform(0.5, 1.1)) if self.r.random() < 0.42 else 0.0
        self.cola(face, pos, u - w / 2, y, u + w / 2, y + h, "janelas", tex_fachada.uv(4, 4, i), noite=acesa)
        if moldura and face == "n":                        # peitoril
            self.m.caixa(u - w / 2 - 0.08, y - 0.07, pos - 0.12, u + w / 2 + 0.08, y, pos, "concreto", moldura, "newu")

    def porta(self, face, pos, u, w, h, nome, cor=1.0, y=0.0, noite=0.0):
        self.cola(face, pos, u - w / 2, y, u + w / 2, y + h, "portas", tex_fachada.uv(4, 4, tex_fachada.PORTAS.index(nome)), cor, noite, 0.02)

    def letreiro(self, face, pos, u, y, w, i, sai=0.10, noite=0.9):
        h = w / 7.0
        self.cola(face, pos, u - w / 2, y, u + w / 2, y + h, "letreiros", tex_fachada.uv(tex_fachada.LET_COL, tex_fachada.LET_LIN, i), noite=noite, sai=sai)

    # --- telhados ---
    def duas_aguas(self, x0, z0, x1, z1, y, alto, cor="#ffffff", camada="telha", beiral=0.5, frontao="reboco", cor_f="#e6e0d4", eixo="x"):
        """Cumeeira ao longo de `eixo`."""
        m, b = self.m, beiral
        if eixo == "x":
            zc = (z0 + z1) / 2
            q = alto * b / (zc - z0)
            for s, z in ((-1, z0 - b), (1, z1 + b)):
                a, c = (x1 + b, y + alto, zc), (x0 - b, y + alto, zc)
                e, f = (x1 + b, y - q, z), (x0 - b, y - q, z)
                p = (a, e, f, c) if s < 0 else (c, f, e, a)
                m.quad(*p, camada, cor)
                m.quad(p[1], tuple(np.add(p[1], (0, -0.14, 0))), tuple(np.add(p[2], (0, -0.14, 0))), p[2], "madeira", "#8d6b4e")
                m.quad(p[3], p[2], p[1], p[0], "madeira", "#a58a6d", 0.6)
            m.poligono([(x1, y, z0), (x1, y + alto, zc), (x1, y, z1)], (1, 0, 0), frontao, cor_f, uv=[(z0 / 4, 0), (zc / 4, -alto / 4), (z1 / 4, 0)])
            m.poligono([(x0, y, z1), (x0, y + alto, zc), (x0, y, z0)], (-1, 0, 0), frontao, cor_f, uv=[(z1 / 4, 0), (zc / 4, -alto / 4), (z0 / 4, 0)])
            return
        xc = (x0 + x1) / 2
        q = alto * b / (xc - x0)
        for s, x in ((-1, x0 - b), (1, x1 + b)):
            a, c = (xc, y + alto, z0 - b), (xc, y + alto, z1 + b)
            e, f = (x, y - q, z0 - b), (x, y - q, z1 + b)
            p = (a, e, f, c) if s < 0 else (c, f, e, a)
            m.quad(*p, camada, cor)
            m.quad(p[1], tuple(np.add(p[1], (0, -0.14, 0))), tuple(np.add(p[2], (0, -0.14, 0))), p[2], "madeira", "#8d6b4e")
            m.quad(p[3], p[2], p[1], p[0], "madeira", "#a58a6d", 0.6)
        m.poligono([(x0, y, z0), (xc, y + alto, z0), (x1, y, z0)], (0, 0, -1), frontao, cor_f, uv=[(x0 / 4, 0), (xc / 4, -alto / 4), (x1 / 4, 0)])
        m.poligono([(x1, y, z1), (xc, y + alto, z1), (x0, y, z1)], (0, 0, 1), frontao, cor_f, uv=[(x1 / 4, 0), (xc / 4, -alto / 4), (x0 / 4, 0)])

    def laje(self, x0, z0, x1, z1, y, cor, parapeito=0.5):
        """Cobertura plana com platibanda."""
        t, h = 0.15, y + parapeito
        self.m.quad((x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0), "concreto", "#a9a49a")
        for a, b, c, d in ((x0, z0, x1, z0 + t), (x0, z1 - t, x1, z1), (x0, z0, x0 + t, z1), (x1 - t, z0, x1, z1)):
            self.m.caixa(a, y - 0.05, b, c, h, d, "reboco", cor, "nsewu")

    def caixa_dagua(self, x, z, y):
        m = self.m
        m.tubo((x, y, z), (x, y + 0.9, z), 0.62, 10, cor="#2d6fa8", r1=0.72)
        m.tubo((x, y + 0.9, z), (x, y + 1.12, z), 0.76, 10, cor="#2d6fa8", r1=0.08)

    def muro(self, alto, cor, vaos):
        """Muro na testada com vãos [(centro, largura, portão)]."""
        x = 0.0
        for c, g, nome in sorted(vaos) + [(self.w, 0.0, None)]:
            fim = min(c - g / 2, self.w)
            if fim - x > 0.1:
                self.bloco(x, 0.0, fim, 0.16, alto, "reboco", cor)
                self.m.caixa(x - 0.03, alto, -0.03, fim + 0.03, alto + 0.07, 0.19, "concreto", "#c9c4b8", "nsewu")
            if nome:
                y = alto + 0.1
                cf = self.cor(FERROS)
                self.porta("n", 0.10, c, g, y, nome, cf)
                self.porta("s", 0.10, c, g, y, nome, cf)
                self.solido(c - g / 2, 0.05, c + g / 2, 0.15, y)
            x = max(x, c + g / 2)
        for a in (0.0, self.w - 0.14):
            self.bloco(a, 0.16, a + 0.14, self.d, alto, "bloco" if self.r.random() < 0.3 else "reboco", cor if self.r.random() < 0.7 else 1.0)

    def _vaos(self):
        g = GARAGEM[self.l["tipo"]]
        gx = garagem_x(self.l)
        px = self.w - 1.3 if gx < self.w / 2 else 1.3
        tem = bool(self.l["guias"])
        return gx, g, px, ([(gx, g, "garagem" if self.r.random() < 0.5 else "garagem_grade")] if tem else []) + [(px, 1.0, "grade" if self.r.random() < 0.6 else "social")]


def casa(o):
    w, d, r = o.w, o.d, o.r
    cor = o.cor(CASA)
    gx, g, px, vaos = o._vaos()
    o.muro(float(r.uniform(1.9, 2.4)), o.cor(MURO), vaos)
    rec = float(r.uniform(4.2, 5.6))
    f = min(rec + r.uniform(9, 12), d - 2)
    x0, x1, h = 0.14 if r.random() < 0.5 else 1.0, w - 0.14, 3.0
    o.bloco(x0, rec, x1, f, h, "reboco", cor)
    o.m.caixa(x0 - 0.02, o.fundo, rec - 0.02, x1 + 0.02, 0.35, rec, "reboco", "#a08f7c", "n")
    esc = r.random() < 0.45
    o.duas_aguas(x0, rec, x1, f, h, 1.5 if not esc else w * 0.17, cor_f=cor, eixo="z" if esc else "x")
    larg = x1 - x0
    j = int(r.choice([0, 1, 4, 5, 8, 9, 14]))
    pu = x0 + larg * (0.5 if larg > 8 else 0.42)
    o.porta("n", rec, pu, 0.95, 2.15, str(r.choice(["madeira", "metal_vidro"])))
    for u in (x0 + larg * 0.2, x0 + larg * 0.8):
        o.janela("n", rec, u, 0.95, 1.5, 1.2, j, "#d9d4c8")
    for z in (rec + 2.5, f - 2.5):
        o.janela("e", x1, z, 1.1, 1.2, 1.0, 6)
        o.janela("w", x0, z, 1.1, 1.2, 1.0, 6)
    o.janela("s", f, (x0 + x1) / 2, 1.0, 1.4, 1.1, j)
    if r.random() < 0.55:                                  # varanda com pilar
        a, b = (x0, x0 + larg * 0.55) if gx > w / 2 else (x1 - larg * 0.55, x1)
        o.m.quad((b, h - 0.1, rec), (b, h - 0.75, rec - 2.2), (a, h - 0.75, rec - 2.2), (a, h - 0.1, rec), "telha", dupla=True)
        for u in (a + 0.15, b - 0.15):
            o.m.caixa(u - 0.09, o.fundo, rec - 2.05, u + 0.09, h - 0.72, rec - 1.87, "reboco", "#f0ece2", "nsew")
    if r.random() < 0.5:
        o.caixa_dagua(x0 + 1.5, f - 1.5, h + 0.9)
    o.piso_frente = (rec, "concreto" if r.random() < 0.5 else "grama")


def sobrado(o):
    w, d, r = o.w, o.d, o.r
    cor, cor2 = o.cor(CASA), o.cor(["#f0ece2", "#8c6f5a", "#5f6e74", "#c7b59a"])
    gx, g, px, vaos = o._vaos()
    o.muro(float(r.uniform(2.0, 2.5)), o.cor(MURO), vaos)
    rec, h = float(r.uniform(4.0, 5.2)), 5.9
    f = min(rec + r.uniform(9, 12), d - 2)
    x0, x1 = 0.14, w - 0.14
    o.bloco(x0, rec, x1, f, h, "reboco", cor)
    meio = w / 2
    lado = (x0, meio) if gx > meio else (meio, x1)
    o.m.caixa(lado[0], 2.75, rec - 1.2, lado[1], 2.95, rec, "reboco", cor2, "nsewud")
    o.cola("n", rec - 1.2, lado[0], 2.95, lado[1], 3.95, "portas", tex_fachada.uv(4, 4, 11), "#4a5054", sai=0.0)
    u = sum(lado) / 2
    o.janela("n", rec, u, 2.97, 1.8, 2.1, int(r.choice([10, 11])))
    o.porta("n", rec, u, 1.0, 2.15, "madeira")
    ou = (meio + x1) / 2 if lado[0] == x0 else (x0 + meio) / 2
    o.janela("n", rec, ou, 3.8, 1.5, 1.2, int(r.choice([0, 1, 2, 14])), "#d9d4c8")
    o.porta("n", rec, ou, 2.5, 2.3, "garagem", o.cor(FERROS))
    for z in (rec + 2.5, f - 2.5):
        for y in (1.1, 4.0):
            o.janela("e", x1, z, y, 1.2, 1.0, 6)
            o.janela("w", x0, z, y, 1.2, 1.0, 6)
    if r.random() < 0.6:
        o.duas_aguas(x0, rec, x1, f, h, 1.5, cor_f=cor)
    else:
        o.laje(x0, rec, x1, f, h, cor2, 0.7)
        o.caixa_dagua(x0 + 1.4, f - 1.4, h)
    o.piso_frente = (rec, "ladrilho")


def predinho(o):
    w, d, r = o.w, o.d, o.r
    cor, cor2 = o.cor(PREDIO), o.cor(["#8a5a44", "#4f6470", "#f0ece2", "#a8543c"])
    n = int(r.integers(3, 5))
    rec, h = 3.6, 3.2 + 2.9 * (n - 1)
    f = min(d - 2.5, rec + 15)
    gx, g, px, vaos = o._vaos()
    o.muro(1.1, cor, vaos)
    x0, x1 = 0.9, w - 0.9
    o.bloco(x0, rec, x1, f, h, "reboco", cor)
    o.m.caixa(w / 2 - 0.9, o.fundo, rec - 0.12, w / 2 + 0.9, h + 0.7, rec, "reboco", cor2, "newu")
    o.porta("n", rec - 0.12, w / 2, 1.5, 2.3, "vidro_dupla", noite=0.6)
    i, k = int(r.choice([0, 1, 2, 3, 14])), max(1, int((x1 - x0) / 2 // 2.4))
    for a in range(n):
        y = 1.0 + a * 2.9 + (0.3 if a else 0)
        for u in _grade(x0 + 0.3, w / 2 - 1.0, k) + _grade(w / 2 + 1.0, x1 - 0.3, k):
            if a or not (gx - g / 2 < u < gx + g / 2 and o.l["guias"]):
                o.janela("n", rec, u, y, 1.4, 1.25, i, "#d0cabd")
        for z in _grade(rec + 1, f - 1, 3):
            o.janela("e", x1, z, y, 1.3, 1.1, i)
            o.janela("w", x0, z, y, 1.3, 1.1, i)
        o.janela("s", f, w / 2, y, 1.4, 1.1, i)
    o.laje(x0, rec, x1, f, h, cor, 0.7)
    o.caixa_dagua(w / 2, f - 2, h)
    o.piso_frente = (rec, "ladrilho")


def _grade(a, b, n):
    return [a + (b - a) * (k + 0.5) / n for k in range(n)]


def predio(o):
    w, d, r = o.w, o.d, o.r
    cor, cor2 = o.cor(PREDIO), o.cor(PREDIO)
    n = int(r.integers(6, 13))
    vidro = r.random() < 0.3
    base, h = 4.2, 4.2 + 2.95 * n
    f = min(d - 3, 19.0)
    o.bloco(0, 0.0, w, f, base, "reboco", "#cfc9bd")
    _terreo(o, 0.0, base)
    _lado(o, f, base, False)
    x0, x1, z0, z1 = 0.9, w - 0.9, 1.6, f - 0.6
    o.laje(0, 0.0, w, f, base, "#cfc9bd", 0.4)
    o.bloco(x0, z0, x1, z1, h, "reboco", cor, base, col=False)
    o.solido(x0, z0, x1, z1, h, base)
    i = int(r.choice([12, 13])) if vidro else int(r.choice([0, 1, 2, 3, 14, 15]))
    larg, alt = (1.9, 2.0) if vidro else (1.6, 1.35)
    k, q = max(2, int((x1 - x0) // (2.0 if vidro else 2.7))), max(3, int((z1 - z0) // 3.4))
    for a in range(n):
        y = base + 0.7 + a * 2.95
        for u in _grade(x0, x1, k):
            o.janela("n", z0, u, y, larg, alt, i)
            o.janela("s", z1, u, y, larg, alt, i)
        for z in _grade(z0, z1, q):
            o.janela("e", x1, z, y, larg, alt, i)
            o.janela("w", x0, z, y, larg, alt, i)
        if not vidro and a and a % 2 == 0:                 # friso entre andares
            o.m.caixa(x0 - 0.06, y - 0.72, z0 - 0.06, x1 + 0.06, y - 0.58, z1 + 0.06, "reboco", cor2, "nsew")
    if not vidro and r.random() < 0.6:                     # prumada de sacadas
        u = _grade(x0, x1, k)[0]
        for a in range(n):
            y = base + 0.05 + a * 2.95
            o.m.caixa(u - 1.2, y, z0 - 1.1, u + 1.2, y + 0.14, z0, "concreto", "#d8d3c7", "nsewud")
            o.cola("n", z0 - 1.1, u - 1.2, y + 0.14, u + 1.2, y + 1.1, "portas", tex_fachada.uv(4, 4, 11), "#4a5054", sai=0.0)
    o.laje(x0, z0, x1, z1, h, cor, 0.9)
    o.bloco((x0 + x1) / 2 - 1.8, z1 - 5, (x0 + x1) / 2 + 1.8, z1 - 1.2, h + 3.0, "reboco", cor2, h, "nsewu", False)
    o.piso_frente = (0.0, "concreto")


def _terreo(o, z, h):
    """Uma ou duas lojas na testada: vitrine, porta e letreiro."""
    r = o.r
    n = 2 if o.w > 12.5 else 1
    for k in range(n):
        a, b = o.w * k / n + 0.35, o.w * (k + 1) / n - 0.35
        i = int(r.integers(16))
        larg = b - a
        fechada = r.random() < 0.18
        if fechada:
            o.porta("n", z, (a + b) / 2, larg * 0.92, 2.7, "enrolar" if r.random() < 0.6 else "enrolar_b", o.cor(["#ffffff", "#c9d2d6", "#a9c0a6"]))
        else:
            pd = 1.7
            dirr = r.random() < 0.5
            v0, v1 = (a, b - pd - 0.2) if dirr else (a + pd + 0.2, b)
            v = {0: 0, 1: 1, 2: 3, 3: 4, 4: 6, 5: 2, 6: 6, 7: 5, 8: 3, 9: 3, 10: 6, 11: 4, 12: 3, 13: 4, 14: 7, 15: 2}[i]
            o.cola("n", z, v0, 0.35, v1, 2.65, "vitrines", tex_fachada.uv(2, 4, v), noite=0.8)
            o.porta("n", z, (b - pd / 2) if dirr else (a + pd / 2), pd, 2.55, "vidro_dupla", noite=0.3)
        wl = min(larg, 6.3)
        o.letreiro("n", z, (a + b) / 2, h - 0.35 - wl / 7, wl, i)
        if r.random() < 0.55:                              # toldo ou marquise
            c = o.cor(["#a83a32", "#2f5d4a", "#c98a2e", "#2b4a73"])
            y = 2.78
            o.m.quad((b, y + 0.25, z), (b, y - 0.10, z - 1.15), (a, y - 0.10, z - 1.15), (a, y + 0.25, z), "liso", c, dupla=True)
            o.m.quad((b, y - 0.10, z - 1.15), (b, y - 0.30, z - 1.15), (a, y - 0.30, z - 1.15), (a, y - 0.10, z - 1.15), "liso", "#f0ece0", dupla=True)


def _lado(o, f, h, dois):
    """Parede lateral: de esquina ganha vitrine e porta; no meio da quadra, só vitrôs."""
    for face, pos, esquina in (("w", 0.0, o.l["ponta"] & 1), ("e", o.w, o.l["ponta"] & 2)):
        if not esquina:
            continue
        o.cola(face, pos, 1.0, 0.35, 6.0, 2.65, "vitrines", tex_fachada.uv(2, 4, int(o.r.integers(7))), noite=0.8)
        o.porta(face, pos, f - 3.0, 2.6, 2.7, "enrolar_b" if o.r.random() < 0.5 else "enrolar")
        o.letreiro(face, pos, 3.5, 2.95, 4.9, int(o.r.integers(16)))
        for z in _grade(0.8, f - 0.8, max(2, int(f // 3.4))) if dois else ():
            o.janela(face, pos, z, 4.7, 1.5, 1.35, 0)


def loja(o):
    w, d, r = o.w, o.d, o.r
    cor = o.cor(LOJA)
    dois = r.random() < 0.6
    h = 7.0 if dois else 4.2
    f = min(d - 1.5, 17.0)
    o.bloco(0, 0.0, w, f, h, "reboco", cor)
    _terreo(o, 0.0, 4.0)
    if dois:
        i = int(r.choice([0, 1, 4, 5, 14]))
        for u in _grade(0.4, w - 0.4, max(2, int(w // 3.2))):
            o.janela("n", 0.0, u, 4.7, 1.5, 1.35, i, "#d9d4c8")
        o.m.caixa(-0.04, 4.15, -0.10, w + 0.04, 4.32, 0, "concreto", "#d5cfc2", "nsewud")
    o.janela("s", f, w / 2, 1.2, 1.4, 1.1, 7)
    _lado(o, f, h, dois)
    o.laje(0, 0.0, w, f, h, cor, float(r.uniform(0.5, 1.1)))
    if r.random() < 0.4:
        o.caixa_dagua(1.6, f - 1.6, h)
    o.piso_frente = (0.0, "concreto")


def galpao(o):
    w, d, r = o.w, o.d, o.r
    cor = o.cor(["#c8ccca", "#b3bdc2", "#d3c7ae", "#9fb0b8", "#c7b8a6"])
    rec, h = 7.5, float(r.uniform(6.0, 7.5))
    f = d - 1.5
    x0, x1 = 1.0, w - 1.0
    o.bloco(x0, rec, x1, f, 2.4, "bloco" if r.random() < 0.4 else "reboco", 1.0 if r.random() < 0.4 else cor)
    o.m.caixa(x0, 2.4, rec, x1, h, f, "chapa", cor, "nsew")
    o.solido(x0, rec, x1, f, h)
    o.duas_aguas(x0, rec, x1, f, h, w * 0.09, "#c9ced1", "chapa", 0.3, "chapa", cor, "z")
    gx = garagem_x(o.l)
    o.porta("n", rec, gx, 4.8, 4.6, "galpao")
    ou = w - gx
    o.porta("n", rec, ou, 1.1, 2.2, "metal_vidro")
    o.janela("n", rec, ou + (2.0 if ou < w / 2 else -2.0), 1.1, 1.8, 1.2, 7)
    o.letreiro("n", rec, w / 2, h - 1.2, min(w - 4, 7.7), int(r.choice([14, 18, 22, 23, 25])))
    for z in _grade(rec + 2, f - 2, 4):
        o.janela("e", x1, z, h - 1.5, 2.4, 0.9, 7)
        o.janela("w", x0, z, h - 1.5, 2.4, 0.9, 7)
    alto = 1.0
    for a, b in ((0.0, gx - 3.0), (gx + 3.0, w)):          # mureta com o pátio aberto na entrada
        if b - a > 0.5:
            o.bloco(a, 0, b, 0.18, alto, "reboco", "#bdb9b0")
            o.m.caixa(a, alto, 0, b, alto + 0.06, 0.18, "concreto", 1.0, "u")
    o.piso_frente = (rec, "concreto")


def oficina(o):
    w, d, r = o.w, o.d, o.r
    rec, h = 5.5, 5.2
    f = min(d - 1.5, 22)
    cor = o.cor(LOJA)
    o.bloco(0.2, rec, w - 0.2, f, h, "reboco", cor)
    n = max(2, int(w // 5.2))
    for k, u in enumerate(_grade(0.6, w - 0.6, n)):
        if k == n - 1:
            o.porta("n", rec, u, 1.0, 2.2, "metal_vidro")
            o.janela("n", rec, u + 1.4, 1.0, 1.4, 1.2, 8)
        else:
            o.porta("n", rec, u, 3.9, 3.5, "enrolar" if k % 2 else "galpao", 1.0)
    o.letreiro("n", rec, w / 2, h - 1.15, min(w - 2, 7.0), 18)
    o.laje(0.2, rec, w - 0.2, f, h, cor, 0.6)
    o.piso_frente = (rec, "concreto")


TIPOS = {"casa": casa, "sobrado": sobrado, "predinho": predinho, "predio": predio, "loja": loja, "galpao": galpao, "oficina": oficina}


def constroi(m, cena, piso, lotes):
    """Levanta todos e devolve o piso de cada lote para o chão."""
    from shapely.geometry import Polygon
    pisos = []
    for l in lotes:
        o = Obra(m, cena, piso, l)
        TIPOS[l["tipo"]](o)
        rec, mat = o.piso_frente
        q = lambda z0, z1, x0=0.0, x1=None: Polygon([mundo(l, a, b) for a, b in ((x0, z0), (x1 or l["w"], z0), (x1 or l["w"], z1), (x0, z1))])
        duro = "sidewalk" if mat != "grama" else "grass"
        if l["tipo"] in ("casa", "sobrado", "predinho"):
            if rec > 0:
                if mat == "grama" and l["guias"]:          # trilha de concreto até a garagem
                    gx, g = l["guias"][0]
                    pisos.append((q(0, rec, max(gx - g / 2, 0), min(gx + g / 2, l["w"])), "concreto", "#cfc9bd", "sidewalk"))
                elif mat != "grama":
                    pisos.append((q(0, rec), mat, "#d8d2c6", duro))
        else:
            pisos.append((q(0, l["d"]), "concreto", "#bdb8ad", duro))
    m.t = np.eye(4)
    return pisos
