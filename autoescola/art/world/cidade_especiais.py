"""Quadras com função própria: praça, escola, hospital, autoescola, posto, mercado,
oficina, indústria, conjunto habitacional e pátio de carros."""
import math

import numpy as np
from shapely.geometry import Polygon

import tex_fachada
from lotes import GIRO, canto, mundo
from predios import Obra, _grade


def lote(ret, face, seed=1):
    x, z = canto(ret, face, 0)
    w, d = (ret[2] - ret[0], ret[3] - ret[1])[::1 if face in "ns" else -1]
    return {"x": x, "z": z, "ry": GIRO[face], "w": w, "d": d, "seed": seed, "tipo": "esp", "guias": []}


class Esp(Obra):
    def __init__(self, m, miu, cena, piso, ret, face, seed=1):
        super().__init__(m, cena, piso, lote(ret, face, seed))
        self.miu, self.piso3, self.pisos, self.quadra = miu, piso, [], None
        self.ret = Polygon([(ret[0], ret[1]), (ret[2], ret[1]), (ret[2], ret[3]), (ret[0], ret[3])])

    def chao(self, x0, z0, x1, z1, camada="concreto", cor="#c4bfb4", sup="sidewalk"):
        self.pisos.append((Polygon([mundo(self.l, a, b) for a, b in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]), camada, cor, sup))

    def cabe(self, x0, z0, x1, z1):
        """Dentro da quadra de verdade: as do contorno têm a quina em curva."""
        p = Polygon([mundo(self.l, a, b) for a, b in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))])
        return self.quadra is None or self.quadra.buffer(-0.4).contains(p)

    def arvore(self, x, z, tipo, esc=1.0):
        if not self.cabe(x - 0.5, z - 0.5, x + 0.5, z + 0.5):
            return
        p = mundo(self.l, x, z)
        y = self.piso3.h(*p) + 0.15
        self.cena.d["arvores"].append([round(float(p[0]), 2), round(y, 2), round(float(p[1]), 2), round(float(self.r.uniform(0, 6)), 2), esc, tipo])
        self.cena.caixa(p[0], y, p[1], 0.3, 2.5, 0.3)

    def cerca(self, pts, alto, base=0.5, cor="#3f474c"):
        """Mureta com grade entre pontos alinhados com os eixos."""
        for (a, b), (c, d) in zip(pts, pts[1:]):
            t = 0.08
            x0, x1, z0, z1 = min(a, c) - t, max(a, c) + t, min(b, d) - t, max(b, d) + t
            self.bloco(x0, z0, x1, z1, base, "reboco", "#cfc8ba", faces="nsewu")
            self.solido(x0, z0, x1, z1, alto)
            L = max(x1 - x0, z1 - z0)
            n = max(1, round(L / 2.4))
            deitado = x1 - x0 > z1 - z0
            for k in range(n + 1):                         # montantes
                u = (x0 + (x1 - x0) * k / n, b) if deitado else (a, z0 + (z1 - z0) * k / n)
                self.miu_poste(u, base, alto, cor)
            for y in np.linspace(base + 0.18, alto - 0.03, 5):
                h = 0.025
                (self.m.caixa(x0, y - h, b - 0.02, x1, y + h, b + 0.02, "liso", cor, "nsu") if deitado else
                 self.m.caixa(a - 0.02, y - h, z0, a + 0.02, y + h, z1, "liso", cor, "ewu"))

    def miu_poste(self, u, base, alto, cor):
        self.m.caixa(u[0] - 0.035, base, u[1] - 0.035, u[0] + 0.035, alto + 0.04, u[1] + 0.035, "liso", cor, "nsew")

    def predio(self, x0, z0, x1, z1, andares, cor, i=0, pe=3.2, friso=None, col=2.8):
        h = andares * pe + 0.4
        self.bloco(x0, z0, x1, z1, h, "reboco", cor)
        for a in range(andares):
            y = a * pe + 1.0
            for f, pos, u0, u1 in (("n", z0, x0, x1), ("s", z1, x0, x1), ("e", x1, z0, z1), ("w", x0, z0, z1)):
                for u in _grade(u0 + 0.4, u1 - 0.4, max(1, int((u1 - u0) / col))):
                    self.janela(f, pos, u, y, 1.8, 1.4, i)
            if friso and a:
                self.m.caixa(x0 - 0.05, a * pe + 0.2, z0 - 0.05, x1 + 0.05, a * pe + 0.45, z1 + 0.05, "reboco", friso, "nsew")
        self.laje(x0, z0, x1, z1, h, cor, 0.7)
        return h

    def cobertura(self, x0, z0, x1, z1, y, cor="#e8e6e0", esp=0.5, pilares=4):
        self.m.caixa(x0, y, z0, x1, y + esp, z1, "liso", cor, "nsewud")
        for u in _grade(x0, x1, pilares):
            for z in (z0 + (z1 - z0) * 0.25, z0 + (z1 - z0) * 0.75):
                self.bloco(u - 0.15, z - 0.15, u + 0.15, z + 0.15, y, "liso", "#d5d8da")


def autoescola(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "concreto", "#b9b5ab")
    x0 = w * 0.36
    h = o.predio(x0, 5, w - 2, 15, 2, "#e9e4d6", 13, friso="#e8b21c")
    o.cola("n", 5, x0 + 1.0, 0.3, x0 + 8, 2.8, "vitrines", tex_fachada.uv(2, 4, 6), noite=0.9, sai=0.05)
    o.porta("n", 5, x0 + 10, 2.0, 2.5, "vidro_dupla", noite=0.6)
    o.m.caixa(x0, 3.05, 3.6, w - 2, 3.3, 5, "liso", "#e8b21c", "nsewud")
    o.letreiro("n", 5, (x0 + w - 2) / 2, h - 1.3, 11.5, 16)
    o.cerca([(0, 0.3), (w * 0.2 - 4, 0.3)], 1.6)
    for x in (x0 + 2, w - 5):
        o.arvore(x, 2.2, "ipe", 0.8)


def escola(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, 20, "ladrilho", "#ddd6c8")
    o.predio(10, 20, w - 10, 31, 2, "#efe6cf", 1, friso="#3f7fae")
    o.predio(10, 31.2, 21, d - 12, 2, "#efe6cf", 1, friso="#3f7fae")
    o.porta("n", 20, w / 2, 3.0, 2.6, "vidro_dupla", noite=0.4)
    o.letreiro("n", 20, w / 2, 3.05, 12, 20)
    o.cola("n", 20, w - 26, 0.6, w - 14, 5.8, "avisos", tex_fachada.uv(4, 4, 4), sai=0.05)
    # Quadra coberta ao fundo.
    qx0, qz0, qx1, qz1 = w - 38, 36, w - 10, d - 10
    o.chao(qx0, qz0, qx1, qz1, "liso", "#4f8a72")
    for x in _grade(qx0, qx1, 5):
        for z in (qz0 + 0.3, qz1 - 0.3):
            o.bloco(x - 0.15, z - 0.15, x + 0.15, z + 0.15, 6, "liso", "#5c6c78")
    o.duas_aguas(qx0, qz0, qx1, qz1, 6, 2.2, "#c9d2d6", "chapa", 0.6, "chapa", "#c9d2d6")
    g = w * 0.12
    o.cerca([(0.2, 0.2), (g - 3, 0.2)], 2.2)
    o.cerca([(g + 3, 0.2), (w / 2 - 2, 0.2)], 2.2)
    o.cerca([(w / 2 + 2, 0.2), (w - 0.2, 0.2), (w - 0.2, d - 0.2), (0.2, d - 0.2), (0.2, 0.2)], 2.2)
    for k in range(6):
        o.arvore(12 + k * (w - 24) / 5, 10 + 4 * (k % 2), ("sibipiruna", "oiti", "ipe")[k % 3])


def hospital(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "asfalto", "#ffffff", "asphalt")
    o.chao(18, 8, w - 18, d - 14, "concreto", "#cfcac0")
    h = o.predio(20, 22, w - 20, 38, 5, "#eef0ee", 12, friso="#5d9fb5")
    o.predio(26, 38.2, w - 26, min(d - 18, 58), 3, "#e4e8e6", 0)
    o.porta("n", 22, w / 2, 4, 2.7, "vidro_dupla", noite=1.0)
    o.cobertura(w / 2 - 9, 9, w / 2 + 9, 22, 3.6, "#c8352f")
    o.letreiro("n", 9, w / 2, 4.2, 9, 19, 0.06)
    o.letreiro("n", 22, w / 2, h - 2.2, 14, 19)
    for x in (4, w - 4):
        for z in (6, d - 6):
            o.arvore(x, z, "oiti")


def conjunto(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, 8, "ladrilho", "#d8d2c6")
    cores = ["#e3cfa8", "#c9d6cf", "#dba98c", "#c6cfdd"]
    k = 0
    for z in np.arange(10, d - 18, 26):
        for x in np.arange(8, w - 26, 34):
            if not o.cabe(x - 1, z - 1, x + 25, z + 12):
                continue
            h = o.predio(x, z, x + 24, z + 11, 4, cores[k % 4], 0, 2.9, "#f4f0e6")
            o.porta("n", z, x + 12, 1.6, 2.2, "vidro_dupla", noite=0.4)
            o.caixa_dagua(x + 12, z + 5, h)
            o.arvore(x + 28, z + 5, ("ipe", "ipe_roxo", "sibipiruna")[k % 3])
            o.arvore(x + 6, z + 17, "oiti")
            k += 1
    o.cerca([(0.2, 0.2), (w - 0.2, 0.2)], 1.8)


def mercado(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "asfalto", "#ffffff", "asphalt")
    z0 = d * 0.52
    o.bloco(4, z0, w - 4, d - 3, 7.5, "reboco", "#e8e6df")
    o.m.caixa(3.9, 5.2, z0 - 0.25, w - 3.9, 7.9, z0, "liso", "#1c5bb0", "nsewud")
    o.letreiro("n", z0 - 0.25, w / 2, 5.45, 15, 21, 0.05, 1.2)
    for u in _grade(8, w - 8, 5):
        o.cola("n", z0, u - 3.6, 0.3, u + 3.6, 3.8, "vitrines", tex_fachada.uv(2, 4, 3), noite=0.9)
    o.porta("n", z0, w / 2, 3.6, 3.0, "auto", noite=0.8)
    o.laje(4, z0, w - 4, d - 3, 7.5, "#e8e6df", 0.5)
    o.cobertura(w / 2 - 8, z0 - 4, w / 2 + 8, z0 - 0.3, 4.2, "#d8dcde", 0.3, 2)
    for k in range(7):
        o.arvore(6 + k * (w - 12) / 6, z0 * 0.45, "oiti", 0.8)


def posto(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "concreto", "#b5b1a7", "asphalt")
    cx = w * 0.56
    o.cobertura(cx - 13, 8, cx + 13, 21, 5.0, "#1f7a45", 0.9, 3)
    o.letreiro("n", 8, cx, 5.05, 5.6, 17, 0.04, 1.2)
    o.m.caixa(cx - 13.05, 5.0, 7.95, cx + 13.05, 5.12, 21.05, "liso", "#f5c61e", "nsew")
    for u in _grade(cx - 13, cx + 13, 3):
        for z in (11.25, 17.75):
            o.bloco(u - 1.6, z - 0.5, u + 1.6, z + 0.5, 0.16, "concreto", "#d8d4ca", faces="nsewu")
            for s in (-0.95, 0.95):
                o.bloco(u + s - 0.4, z - 0.25, u + s + 0.4, z + 0.25, 1.9, "liso", "#f0f0ec", 0.16, "ewu")
                uv = tex_fachada.uv(4, 4, 12)
                o.cola("n", z - 0.25, u + s - 0.4, 0.16, u + s + 0.4, 1.9, "portas", uv, sai=0, noite=0.0)
                o.cola("s", z + 0.25, u + s - 0.4, 0.16, u + s + 0.4, 1.9, "portas", uv, sai=0, noite=0.0)
    o.bloco(cx - 8, d - 10, cx + 10, d - 1, 4, "reboco", "#ecebe5")
    o.cola("n", d - 10, cx - 7, 0.4, cx + 3, 2.9, "vitrines", tex_fachada.uv(2, 4, 3), noite=1.0)
    o.porta("n", d - 10, cx + 5, 2, 2.6, "vidro_dupla", noite=0.6)
    o.letreiro("n", d - 10, cx, 3.0, 6, 11)
    o.laje(cx - 8, d - 10, cx + 10, d - 1, 4, "#1f7a45", 0.4)
    o.bloco(1.0, 1.2, 1.35, 3.4, 6.0, "liso", "#1f7a45", faces="nsewu")      # totem de preços
    for f, x in (("e", 1.35), ("w", 1.0)):
        o.cola(f, x, 1.25, 3.3, 3.35, 5.4, "avisos", tex_fachada.uv(4, 4, 0), noite=1.0)
    p = mundo(o.l, cx, 14.5)
    o.cena.d["postes"] += [[round(float(p[0] + s), 1), o.y + 5, round(float(p[1]), 1)] for s in (-8, 0, 8)]


def oficina(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "concreto", "#a9a59b")
    o.bloco(2, 12, w - 2, d - 2, 6, "reboco", "#d2cdc0")
    n = max(2, int((w - 10) // 7))
    for k, u in enumerate(_grade(3, w - 9, n)):
        o.porta("n", 12, u, 5.0, 4.2, "enrolar" if k % 2 else "galpao")
    o.porta("n", 12, w - 5.5, 1.1, 2.2, "metal_vidro")
    o.letreiro("n", 12, w / 2, 4.6, 9, 18)
    o.duas_aguas(2, 12, w - 2, d - 2, 6, 1.8, "#b9c0c4", "chapa", 0.3, "chapa", "#d2cdc0")
    u = w * 0.35
    o.cerca([(0.2, 0.2), (u - 3.2, 0.2)], 1.8)
    o.cerca([(u + 3.2, 0.2), (w - 0.2, 0.2)], 1.8)


def patio_carros(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "concreto", "#bdb9af")
    o.bloco(w - 16, d - 12, w - 3, d - 3, 4, "reboco", "#e9e6de")
    o.cola("n", d - 12, w - 15, 0.4, w - 7, 2.9, "vitrines", tex_fachada.uv(2, 4, 6), noite=0.8)
    o.porta("n", d - 12, w - 5, 1.8, 2.5, "vidro_dupla")
    o.letreiro("n", d - 12, w - 9.5, 2.95, 7, 24)
    o.laje(w - 16, d - 12, w - 3, d - 3, 4, "#c03a34", 0.4)
    o.cobertura(6, d - 13, w - 22, d - 5, 3.4, "#c8ccce", 0.2, 5)
    m = w / 2
    o.cerca([(0.2, 0.2), (m - 3.2, 0.2)], 1.5)
    o.cerca([(m + 3.2, 0.2), (w - 0.2, 0.2)], 1.5)


def industria(o):
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "concreto", "#a8a49a")
    for k in range(3):                                     # telhado em dente de serra
        z0, z1 = 16 + k * 16, 32 + k * 16
        if z1 > d - 4 or not o.cabe(11, z0, w - 13, z1):
            break
        o.bloco(12, z0, w - 14, z1, 8, "bloco" if k == 1 else "reboco", 1.0 if k == 1 else "#c9b79c")
        a, b = 11.8, w - 13.8
        o.m.quad((a, 11.0, z0), (a, 8.0, z1), (b, 8.0, z1), (b, 11.0, z0), "chapa", "#aab2b6")
        for u in _grade(12, w - 14, 7):
            o.janela("n", z0, u, 8.5, (w - 27) / 7 - 0.4, 2.1, 7)
        o.m.quad((b, 11, z0), (b, 8, z0), (a, 8, z0), (a, 11, z0), "chapa", "#8e979c")
        o.m.poligono([(a, 8, z0), (a, 11, z0), (a, 8, z1)][::-1], (-1, 0, 0), "chapa", "#aab2b6", uv=[(0, 0), (0, 1), (6, 0)])
        o.m.poligono([(b, 8, z1), (b, 11, z0), (b, 8, z0)], (1, 0, 0), "chapa", "#aab2b6", uv=[(0, 0), (6, 1), (6, 0)])
    for u in _grade(14, w - 16, 3):
        o.porta("n", 16, u, 5, 5, "galpao")
    o.letreiro("n", 16, w / 2, 6.4, 10, 23)
    for x in (w - 9, 3):                                   # chaminé
        if o.cabe(x - 1, d - 13, x + 4, d - 8):
            o.bloco(x, d - 12, x + 3, d - 9, 24, "bloco", 1.0)
            break
    for x, z in ((6, d - 14), (w - 7, d - 24), (6, 10), (w - 7, 10)):      # caixa-d'água em tubo
        if o.cabe(x - 3, z - 3, x + 3, z + 3):
            o.m.tubo((x, 0, z), (x, 11, z), 2.4, 14, "liso", "#d9dbd9")
            o.m.tubo((x, 11, z), (x, 12, z), 2.4, 14, "liso", "#d9dbd9", r1=0.1)
            o.solido(x - 2.2, z - 2.2, x + 2.2, z + 2.2, 11)
            break


def praca(o):
    w, d = o.w, o.d
    cx, cz = w / 2, d / 2
    for q in ((0, 0, w, 5), (0, d - 5, w, d), (0, 5, 5, d - 5), (w - 5, 5, w, d - 5), (5, cz - 3, w - 5, cz + 3), (cx - 3, 5, cx + 3, cz - 3), (cx - 3, cz + 3, cx + 3, d - 5)):
        o.chao(*q, "mosaico", "#f2eee6")
    # Igreja: nave, frontão e torre sineira.
    x0, z0 = cx + 8, 12
    o.bloco(x0, z0, x0 + 12, z0 + 24, 8, "reboco", "#f2ead6")
    o.duas_aguas(x0, z0, x0 + 12, z0 + 24, 8, 4, cor_f="#f2ead6", eixo="z")
    o.porta("n", z0, x0 + 6, 2.6, 3.8, "igreja")
    o.letreiro("n", z0, x0 + 6, 4.2, 3.4, 26, 0.05, 0.3)
    for z in _grade(z0 + 2, z0 + 22, 4):
        o.janela("e", x0 + 12, z, 3, 1.1, 2.8, 14)
        o.janela("w", x0, z, 3, 1.1, 2.8, 14)
    tx = x0 - 4.5
    o.bloco(tx, z0, tx + 4.4, z0 + 4.4, 15, "reboco", "#eadfc6")
    for f, p, u in (("n", z0, tx + 2.2), ("s", z0 + 4.4, tx + 2.2), ("w", tx, z0 + 2.2), ("e", tx + 4.4, z0 + 2.2)):
        o.janela(f, p, u, 11.5, 1.6, 2.4, 14)
    c = np.array([tx + 2.2, 20.0, z0 + 2.2])
    q = [np.array(p, float) for p in ((tx - 0.3, 15, z0 - 0.3), (tx + 4.7, 15, z0 - 0.3), (tx + 4.7, 15, z0 + 4.7), (tx - 0.3, 15, z0 + 4.7))]
    for a, b in zip(q, q[1:] + q[:1]):
        n = np.cross(a - c, b - c)
        n = n / np.linalg.norm(n)
        o.m.poligono([c, b, a] if n[1] < 0 else [c, a, b], n if n[1] > 0 else -n, "telha", 1.0, uv=[(0.5, 0), (0, 2), (1, 2)])
    o.m.caixa(c[0] - 0.07, 19.9, c[2] - 0.07, c[0] + 0.07, 22, c[2] + 0.07, "liso", "#5a5148")
    o.m.caixa(c[0] - 0.55, 21.1, c[2] - 0.07, c[0] + 0.55, 21.3, c[2] + 0.07, "liso", "#5a5148")
    # Coreto.
    gx, gz = cx * 0.45, cz * 0.5
    o.m.tubo((gx, 0, gz), (gx, 0.7, gz), 4.0, 8, "concreto", "#d9d2c2")
    P = [(gx + 4 * math.cos(t), 0.7, gz + 4 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)[:-1]]
    o.m.poligono(P[::-1], (0, 1, 0), "ladrilho", "#d8cdb8", uv=[(p[0] / 3, p[2] / 3) for p in P[::-1]])
    for p in P:
        o.m.tubo((p[0] * 0.95 + gx * 0.05, 0.7, p[2] * 0.95 + gz * 0.05), (p[0] * 0.95 + gx * 0.05, 3.5, p[2] * 0.95 + gz * 0.05), 0.08, 6, cor="#f4f0e4")
    o.m.tubo((gx, 3.5, gz), (gx, 5.3, gz), 4.5, 8, "telha", 1.0, r1=0.1)
    o.solido(gx - 3.6, gz - 3.6, gx + 3.6, gz + 3.6, 0.7)
    r = np.random.default_rng(3)
    for x in np.arange(10, w - 6, 11):
        for z in np.arange(10, d - 6, 11):
            if abs(x - cx) < 5 or abs(z - cz) < 5 or math.hypot(x - gx, z - gz) < 7.5 or tx - 4 < x < x0 + 16 and z < z0 + 28:
                continue
            o.arvore(x + r.uniform(-1.5, 1.5), z + r.uniform(-1.5, 1.5), str(r.choice(["sibipiruna", "ipe", "ipe_roxo", "oiti", "palmeira"])))


FACES = {"praca": "s", "escola": "n", "hospital": "w", "conjunto": "w", "autoescola": "n", "mercado": "n", "patio_carros": "s", "posto": "n", "oficina": "n", "industria": "w"}


def constroi(m, miu, cena, piso, esp, chao):
    out = []
    for nome, ret in esp.items():
        face = ret[4] if len(ret) > 4 else FACES[nome]     # 5º valor: frente diferente da cidade
        o = Esp(m, miu, cena, piso, ret[:4], face, len(nome))
        o.quadra = chao.quadra((ret[0] + ret[2]) / 2, (ret[1] + ret[3]) / 2)
        globals()[nome](o)
        usado = Polygon()
        for p, *q in o.pisos[::-1]:                        # o último por cima
            g = p.intersection(o.ret).intersection(o.quadra).difference(usado)
            usado = usado.union(p)
            out.append((g, *q))
    m.t = np.eye(4)
    return out
