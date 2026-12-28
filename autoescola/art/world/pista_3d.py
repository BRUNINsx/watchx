"""Geometria da pista: circuito sinalizado, recepção, rampa da ladeira, garagem e doca."""
import numpy as np
from shapely.geometry import Point, box
from shapely.ops import unary_union

import cidade_especiais as esp
import fundo
import pista_rede
import tex_fachada
from cena3d import Cena, grava
from cidade import salvar
from lotes import fileira
from malha3d import Malha
from piso3d import Piso, chao
from pintura import Pintura
from placas3d import Rua3D
from predios import _grade, constroi

AMARELO = "#e8b21c"


def recepcao(o):
    """Térreo envidraçado com marquise, voltado para o circuito."""
    w, d = o.w, o.d
    o.chao(0, 0, w, d, "ladrilho", "#ddd8cc")
    h = o.predio(8, 6, w - 8, 18, 2, "#eee9dc", 13, friso=AMARELO)
    for u in (12.5, w - 12.5):
        o.cola("n", 6, u - 3.8, 0.3, u + 3.8, 2.8, "vitrines", tex_fachada.uv(2, 4, 6), noite=0.9, sai=0.05)
    o.porta("n", 6, w / 2, 2.4, 2.5, "vidro_dupla", noite=0.7)
    o.m.caixa(8, 3.05, 4.2, w - 8, 3.3, 6, "liso", AMARELO, "nsewud")
    o.letreiro("n", 6, w / 2, h - 1.4, 12, 16)
    o.caixa_dagua(w - 12, 14, h)
    for x in (3, w - 3):
        for z in (4, d - 5):
            o.arvore(x, z, "ipe" if x < 9 else "ipe_roxo", 0.9)


def garagem(o):
    """Box de 3,4 m livres por 6,6 m, aberto na frente (norte)."""
    w, d = o.w, o.d
    for x in (0.0, w - 0.2):
        o.bloco(x, 0, x + 0.2, d, 2.9, "reboco", "#e4dccb")
        o.m.caixa(x - 0.01, 0.2, -0.02, x + 0.21, 1.4, 0.3, "liso", AMARELO, "nsew")
    o.bloco(0, d - 0.2, w, d, 2.9, "reboco", "#e4dccb")
    o.m.caixa(-0.3, 2.9, -0.4, w + 0.3, 3.1, d + 0.2, "chapa", "#aab2b6", "nsewud")
    o.cola("n", -0.4, w / 2 - 0.5, 3.1, w / 2 + 0.5, 4.1, "avisos", tex_fachada.uv(4, 4, 12))
    o.cola("s", -0.4, w / 2 - 0.5, 3.1, w / 2 + 0.5, 4.1, "avisos", tex_fachada.uv(4, 4, 9))


def doca(o):
    """Galpão com plataforma de 1,2 m de altura, borda de borracha e portas."""
    w, d = o.w, o.d
    o.bloco(0, 0, w, 3.0, 1.2, "concreto", "#bdb8ac", faces="nsewu")
    o.m.caixa(0, 1.02, -0.02, w, 1.2, 0.0, "liso", AMARELO, "nsew")
    o.bloco(0, 3.0, w, d, 7.5, "chapa", "#8fa3ad")
    for u in _grade(1, w - 1, 4):
        o.porta("n", 3.0, u, 3.2, 3.4, "galpao", y=1.2)
        for s in (-1.2, 1.2):
            o.m.caixa(u + s - 0.15, 0.55, -0.16, u + s + 0.15, 1.05, 0, "liso", "#1d1f20", "nsewud")
    o.cobertura(0, -1.6, w, 3.0, 5.4, "#c8ccce", 0.2, 0)
    o.letreiro("n", 3.0, w / 2, 5.9, 8, 23)
    o.duas_aguas(0, 3, w, d, 7.5, 1.6, "#b9c0c4", "chapa", 0.3, "chapa", "#8fa3ad")


def aviso(m, cena, x, z, ry, i):
    """Quadro do exercício em dois pés."""
    velho = m.base(x, 0.0, z, ry)
    for s in (-0.8, 0.8):
        m.tubo((s, 0, 0.04), (s, 2.5, 0.04), 0.04, 6, cor="#5a6064")
    m.quad((0.9, 2.6, -0.02), (0.9, 0.9, -0.02), (-0.9, 0.9, -0.02), (-0.9, 2.6, -0.02), "avisos", uv=tex_fachada.uv(4, 4, i))
    m.quad((-0.9, 2.6, 0.0), (-0.9, 0.9, 0.0), (0.9, 0.9, 0.0), (0.9, 2.6, 0.0), "liso", "#8c9194")
    m.t = velho
    cena.caixa(x, 0, z, 1.9 if ry % 180 == 0 else 0.15, 2.6, 0.15 if ry % 180 == 0 else 1.9)


def rampa(piso, m, z=-80.0, meia=3.1, y1=2.4):
    """12%: sobe de x=-20 a -40, patamar até -50, desce até -70. Curvas suaves nas quebras."""
    def h(x):
        t = np.clip(min(-20 - x, x + 70) / 20, 0, 1)
        k = 0.075                                          # concordância de 1,5 m
        f = t * t / (4 * k) if t < 2 * k else (t - k if t < 1 - 2 * k else 1 - k - (1 - t) ** 2 / (4 * k) + 0 * t)
        return y1 * f / (1 - k)
    xs = sorted({-20.0, -70.0, -40.0, -50.0, *np.arange(-70, -19.9, 1.0).tolist()}, reverse=True)
    A, B = z - meia, z + meia
    for a, b in zip(xs, xs[1:]):
        ya, yb = h(a) + 0.004, h(b) + 0.004
        piso.quad((a, ya, A), (b, yb, A), (b, yb, B), (a, ya, B), "concreto", "#a7a49b", col="concrete")
        for s, zz in ((-1, A), (1, B)):                    # mureta e parede lateral
            i, e = zz - s * 0.2, zz
            t = 0.28
            topo = [(a, ya + t, min(i, e)), (b, yb + t, min(i, e)), (b, yb + t, max(i, e)), (a, ya + t, max(i, e))]
            piso.quad(*topo, "liso", AMARELO if int(-a) % 4 < 2 else "#2a2c2e", col="concrete")
            fora = [(a, ya + t, e), (a, 0, e), (b, 0, e), (b, yb + t, e)]
            dentro = [(a, ya + t, i), (b, yb + t, i), (b, yb, i), (a, ya, i)]
            for q in (fora, dentro):
                piso.quad(*(q if s > 0 else q[::-1]), "concreto", "#c2beb3", col="concrete")
    for x, seta in ((-30, True),):                         # linha de parada no meio da subida
        w = 0.2
        piso.quad((x - 3 + w, h(x - 3 + w) + 0.012, A + 0.3), (x - 3 - w, h(x - 3 - w) + 0.012, A + 0.3), (x - 3 - w, h(x - 3 - w) + 0.012, B - 0.3), (x - 3 + w, h(x - 3 + w) + 0.012, B - 0.3), "tinta", "#f2f2ee")


def gera():
    r, c, s = pista_rede.montar()
    L = pista_rede.LIMITE
    piso, pred, miu, longe = Piso(r.altura), Malha(), Malha(), Malha()
    cena, rng = Cena(piso), np.random.default_rng(5)
    pisos = []
    for ret, face, fn in (((36, 40, 76, 66), "n", recepcao), ((-59.9, 55.4, -56.1, 62.4), "n", garagem), ((-150, -114, -124, -92), "s", doca)):
        o = esp.Esp(pred, miu, cena, piso, ret, face, 3)
        if fn is not recepcao:
            o.y = 0.0
            pred.t = np.eye(4)
            pred.base(o.l["x"], 0.0, o.l["z"], o.l["ry"])
        fn(o)
        pisos += [(p.intersection(o.ret), *q) for p, *q in o.pisos]
    pred.t = np.eye(4)
    pisos.append((box(52, 27.3, 60, 40).intersection(unary_union(c.quadras)), "ladrilho", "#ddd8cc", "sidewalk"))
    # Vizinhança: casas ao sul e a leste, galpões a oeste, atrás do muro do terreno.
    casas = ["casa", "casa", "sobrado", "predinho"]
    x0, z0, x1, z1 = L
    lotes = fileira(rng, (x0 + 6, z1 + 8, x1 - 6, z1 + 34), "n", casas, 26, (9, 13))
    lotes += fileira(rng, (x1 + 8, z0 + 6, x1 + 34, z1 - 6), "w", casas, 26, (9, 13))
    lotes += fileira(rng, (x0 - 48, z0 + 6, x0 - 8, z1 - 6), "e", ["galpao"], 40, (22, 30))
    for l in lotes:
        l.setdefault("guias", [])
        l.setdefault("ponta", 0)
    constroi(pred, cena, piso, lotes)
    m = 50                                                 # quintais atrás do muro: só para ver
    piso.deita(box(x0 - m, z0 - m, x1 + m, z1 + m).difference(box(*L)), "grama", 1.0, 0.1)
    rb = chao(piso, r, c, pisos)
    rampa(piso, miu)
    Pintura(r, c).tudo().deita(piso, c.asfalto.union(c.patios[0][0]))
    rua = Rua3D(r, c, piso, miu, cena, rb, rng)
    rua.placas()
    rua.semaforos(s.semaforos)
    rua.postes(27.0)
    rua.arvores({e.nome: ["oiti", "ipe", "sibipiruna"] for e in r.ruas}, rng, 19.0)
    for x, z, ry, i in ((-1.2, 31, 90, 12), (-13, -85.4, 180, 13), (-10, -39.0, 0, 14), (-125, -88.5, 180, 15)):
        aviso(miu, cena, x, z, ry, i)
    # Muro do terreno.
    for a, b, q, d in ((x0, z0, x1, z0 + 0.2), (x0, z1 - 0.2, x1, z1), (x0, z0, x0 + 0.2, z1), (x1 - 0.2, z0, x1, z1)):
        pred.caixa(a, 0, b, q, 2.4, d, "reboco", "#dcd6c8", "nsewu")
        pred.caixa(a - 0.02, 1.2, b - 0.02, q + 0.02, 1.5, d + 0.02, "liso", AMARELO, "nsew")
    # Refletores do pátio.
    for x, z in ((-1.6, -30), (-1.6, 14), (-77, 63.6), (-153.4, -40), (-153.4, 30), (-77, -93.6), (-120, 63.6), (-30, 63.6)):
        miu.tubo((x, 0, z), (x, 9.0, z), 0.12, 8, cor="#9aa0a3", r1=0.07)
        miu.caixa(x - 0.5, 8.9, z - 0.25, x + 0.5, 9.05, z + 0.25, "liso", "#d5d8da", "nsewud")
        cena.caixa(x, 0, z, 0.25, 9, 0.25)
        cena.d["postes"].append([round(x, 2), 8.8, round(z, 2)])
    r_ = np.random.default_rng(9)
    for _ in range(70):                                    # arvoredo no gramado
        x, z = float(r_.uniform(x0 + 5, x1 - 5)), float(r_.uniform(z0 + 5, z1 - 5))

        if any(g.buffer(-2.5).contains(Point(x, z)) for g in c.quadras) and not (30 < x < 82 and 36 < z < 70) and not (-156 < x < -118 and z < -88) and not (-62 < x < -54 and z > 50):
            cena.d["arvores"].append([round(x, 1), 0.15, round(z, 1), round(float(r_.uniform(0, 6)), 2), round(float(r_.uniform(0.8, 1.2)), 2), str(r_.choice(["oiti", "sibipiruna", "ipe", "ipe_roxo"]))])
            cena.caixa(x, 0, z, 0.3, 2.5, 0.3)
    fundo.horizonte(longe, cena, piso, (x0 - m, z0 - m, x1 + m, z1 + m), rng, 45, 26, 160)
    salvar(r, "pista")
    grava("pista", piso, pred, miu, cena, L, fundo=longe)
