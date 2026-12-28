"""Geometria da Serra do Jequitibá: vila, estradas, defensas, cercas, sítios e mata."""
import math

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union

import cidade_especiais
import fundo
import predios
import serra_rede as sr
from camadas import CAMADAS
from cena3d import Cena, grava
from cidade import salvar
from linha import dire
from lotes import fileira
from malha3d import Malha, linear
from piso3d import Piso, chao
from pintura import Pintura
from placas3d import Rua3D

METAL, MOURAO = "#b4babd", "#e0ccaa"


def terreno(m, c, h, rng):
    """Resto do mapa em triângulos grandes, com normal macia; barranco aparece onde é íngreme."""
    g = c.resto
    pts = []
    for p in getattr(g, "geoms", [g]):
        for a in [p.exterior, *p.interiors]:
            pts += [a.interpolate(s).coords[0] for s in np.arange(0, a.length, 4.0)]
    perto = c.pista.buffer(60)
    x0, z0, x1, z1 = sr.LIMITE
    for x in np.arange(x0, x1 + 1, 9.0):
        for z in np.arange(z0, z1 + 1, 9.0):
            longe = int(round((x - x0) / 9)) % 2 or int(round((z - z0) / 9)) % 2
            q = Point(x, z)
            if g.contains(q) and g.boundary.distance(q) > 3 and not (longe and not perto.contains(q)):
                pts.append((float(x), float(z)))
    P = np.unique(np.round(np.array(pts), 2), axis=0)
    tri = shapely.delaunay_triangles(shapely.MultiPoint(P))
    dentro = g.buffer(0.3)
    shapely.prepare(dentro)
    T = [t for t in tri.geoms if t.area > 0.02 and dentro.contains(t.centroid)]
    ix = {tuple(p): k for k, p in enumerate(P)}
    H = np.array([h(*p) for p in P]) - 0.02
    e = 3.0
    N = np.array([[h(x - e, z) - h(x + e, z), 2 * e, h(x, z - e) - h(x, z + e)] for x, z in P])
    N /= np.linalg.norm(N, axis=1)[:, None]
    I = []
    for t in T:
        k = [ix[(round(a, 2), round(b, 2))] for a, b in t.exterior.coords[:3]]
        (ax, az), (bx, bz), (cx, cz) = P[k]
        I.append(k if (bz - az) * (cx - ax) - (bx - ax) * (cz - az) > 0 else k[::-1])
    I = np.array(I)
    ing = N[I][:, :, 1].min(1) < 0.80
    V = np.column_stack([P[:, 0], H, P[:, 1]])
    D = shapely.distance(c.pista, shapely.points(P))       # longe da estrada o mato escurece
    for sel, camada, cor in ((~ing, "grama", "#c9d2a4"), (ing, "barranco", "#d2b69a")):
        J = I[sel]
        if len(J):
            u, inv = np.unique(J, return_inverse=True)
            s = CAMADAS[camada][1]
            k = np.clip((D[u] - 15) / 50, 0, 1)[:, None] if camada == "grama" else np.ones((len(u), 1))
            m.soma(V[u], N[u], V[u][:, [0, 2]] / s, inv.reshape(-1, 3), camada, 1 - k + linear(cor) * k)
    return V, I


def defensas(m, cena, r, h):
    """Defensa metálica onde a encosta cai ao lado da estrada da serra."""
    for e in r.ruas:
        if e.nome != sr.SERRA:
            continue
        for sd in (1, -1):
            meia = (e.perf["hd"] if sd > 0 else e.perf["he"]) + 0.45
            ss = np.arange(e.Ta + 12, e.eixo.L - e.Tb - 12, 4.0)
            cai = []
            for s in ss:
                p, d = e.eixo.em(s)
                y = h(*p)
                cai.append(min(h(*(p + dire(d) * sd * (meia + k))) for k in (12, 22, 32)) < y - 2.2)
            cai = [any(cai[max(0, k - 3):k + 4]) for k in range(len(cai))]
            for k in range(len(ss) - 1):
                if not (cai[k] and cai[k + 1]):
                    continue
                q = []
                for s in (ss[k], ss[k + 1]):
                    p, d = e.eixo.em(s)
                    a = p + dire(d) * sd * meia
                    q.append((np.array([a[0], h(*a), a[1]]), np.array([dire(d)[0] * sd, 0, dire(d)[1] * sd])))
                viga(m, *q)
                (a, na), (b, _) = q
                c, L = (a + b) / 2, float(np.linalg.norm((b - a)[[0, 2]]))
                ang = math.atan2(-(b - a)[2], (b - a)[0])
                cena.caixa(c[0], min(a[1], b[1]) - 0.3, c[2], L + 0.1, 1.05 + abs(a[1] - b[1]), 0.12, ang, "metal")
                m.caixa(a[0] - 0.06, a[1] - 0.3, a[2] - 0.06, a[0] + 0.06, a[1] + 0.68, a[2] + 0.06, "liso", "#8f969a", "nsewu")


def viga(m, A, B):
    """Perfil em W entre dois postes, com as duas faces."""
    (a, na), (b, nb) = A, B
    perfil = [(0.42, 0.0), (0.50, 0.07), (0.57, 0.0), (0.64, 0.07), (0.72, 0.0)]
    for (y0, t0), (y1, t1) in zip(perfil, perfil[1:]):
        f = lambda p, n, y, t: p + np.array([0, y, 0]) - n * (0.07 + t)
        q = [f(a, na, y1, t1), f(a, na, y0, t0), f(b, nb, y0, t0), f(b, nb, y1, t1)]
        m.quad(*q, "liso", METAL, dupla=True)


def cercas(m, cena, r, h):
    """Mourões e três fios de arame dos dois lados da estrada de terra."""
    e = next(q for q in r.ruas if q.nome == sr.RIB)
    for sd in (1, -1):
        ant = None
        for s in np.arange(e.Ta + 22, e.eixo.L - e.Tb - 14, 4.0):
            p, d = e.eixo.em(s)
            a = p + dire(d) * sd * (e.perf["hd"] + 2.6)
            y = h(*a)
            m.caixa(a[0] - 0.06, y - 0.2, a[1] - 0.06, a[0] + 0.06, y + 1.25, a[1] + 0.06, "madeira", MOURAO, "nsewu")
            t = np.array([a[0], y, a[1]])
            if ant is not None and float(np.linalg.norm(t - ant)) < 7:
                for k in (0.45, 0.8, 1.15):
                    up = np.array([0, 0.012, 0])
                    v = np.array([0, k, 0])
                    m.quad(ant + v + up, ant + v - up, t + v - up, t + v + up, "liso", "#6d6f70", dupla=True)
                cc, L = (ant + t) / 2, float(np.linalg.norm((t - ant)[[0, 2]]))
                cena.caixa(cc[0], min(t[1], ant[1]), cc[2], L, 1.2, 0.1, math.atan2(-(t - ant)[2], (t - ant)[0]), "wood")
            ant = t


def sitios(pred, cena, piso, c, rng):
    """Casas de sítio e galpões afastados da estrada."""
    lotes = []
    for x, z, f, tipos in ((-120, 330, "n", ["casa"]), (60, 326, "n", ["galpao"]), (210, 326, "n", ["casa"]), (480, 326, "n", ["galpao"]), (120, 236, "s", ["casa"]),
                           (430, 240, "s", ["casa"]), (-60, 420, "s", ["casa"]), (-150, 500, "n", ["galpao"]), (90, 420, "s", ["casa"]), (280, 500, "n", ["casa"])):
        w = 24 if tipos[0] == "galpao" else 12
        q = (x, z, x + w, z + 28)
        if c.pista.distance(box(*q)) > 7:
            lotes += fileira(rng, q, f, tipos, 28, (w - 1, w))
    for l in lotes:
        l.setdefault("guias", [])
        l.setdefault("ponta", 0)
    predios.constroi(pred, cena, piso, lotes)
    return unary_union([Polygon([_m(l, 0, 0), _m(l, l["w"], 0), _m(l, l["w"], l["d"]), _m(l, 0, l["d"])]) for l in lotes])


def _m(l, x, z):
    from lotes import mundo
    return mundo(l, x, z)


def mata(cena, c, h, rng, fora):
    """Mata fechada na serra, árvores soltas no vale."""
    x0, z0, x1, z1 = sr.LIMITE
    livre = c.pista.buffer(7).union(fora.buffer(3)).union(sr.VILA.buffer(14)).union(box(-490, 110, -300, 200)).union(box(-300, 300, -225, 360))
    shapely.prepare(livre)
    n = 0
    while n < 3200:
        x, z = float(rng.uniform(x0, x1)), float(rng.uniform(z0, z1))
        dens = 1.0 if z < -90 else 0.10
        if rng.random() > dens or livre.contains(Point(x, z)):
            continue
        y = h(x, z)
        tipo = str(rng.choice(["sibipiruna", "oiti", "sibipiruna", "ipe", "oiti", "ipe_roxo"], p=[0.32, 0.3, 0.2, 0.05, 0.1, 0.03]))
        cena.d["arvores"].append([round(x, 1), round(y - 0.15, 2), round(z, 1), round(float(rng.uniform(0, 6.28)), 2), round(float(rng.uniform(0.9, 1.7)), 2), tipo])
        if c.pista.distance(Point(x, z)) < 16:
            cena.caixa(x, y - 0.3, z, 0.4, 3.0, 0.4)
        n += 1


def gera():
    r, c, ls, esp, s = sr.montar()
    piso, pred, miu, longe = Piso(r.altura), Malha(), Malha(), Malha()
    rng = np.random.default_rng(12)
    cena = Cena(piso)
    pisos = predios.constroi(pred, cena, piso, ls)
    pisos += cidade_especiais.constroi(pred, miu, cena, piso, esp, c)
    rb = chao(piso, r, c, pisos)
    V, I = terreno(piso.m, c, piso.h, rng)
    for t in V[I]:                                         # colisão do terreno grande
        piso.colide(t, "grass")
    Pintura(r, c).tudo().deita(piso)
    rua = Rua3D(r, c, piso, miu, cena, rb, rng)
    rua.placas()
    rua.semaforos(s.semaforos)
    rua.radares(s.radares)
    fora = (sr.ROD, sr.VALE, sr.SERRA, sr.RIB)
    rua.postes(sem=fora)
    rua.espalha({sr.MATRIZ: ["lixeira", "orelhao", "banco"], sr.FLORES: ["lixeira"]}, rng)
    rua.arvores({n: ["ipe", "oiti", "sibipiruna"] for n in (sr.MATRIZ, sr.FLORES, sr.FONTE, sr.COLEGIO, sr.ENTRADA)}, rng)
    defensas(miu, cena, r, piso.h)
    cercas(miu, cena, r, piso.h)
    area = sitios(pred, cena, piso, c, rng)
    mata(cena, c, piso.h, rng, area)
    fundo.horizonte(longe, cena, piso, sr.LIMITE, rng, 85, 0, 260)
    salvar(r, "serra")
    grava("serra", piso, pred, miu, cena, sr.LIMITE, celula=128.0, fundo=longe)
