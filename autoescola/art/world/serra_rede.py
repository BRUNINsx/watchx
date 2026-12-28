"""Serra do Jequitibá: rodovia de pista dupla, rodovia simples no vale, estrada da
serra, estrada de terra e uma cidade pequena. O relevo acompanha as estradas."""
import functools

import numpy as np
from shapely.geometry import Point, Polygon, box
from shapely.ops import unary_union

import chao2d
import sinais
from lotes import fileira, guias_dos_lotes, mundo, vagas_de_rua
from percursos import rota
from piso3d import CEL
from rede import Rede, perfil

LIMITE = (-720, -600, 820, 560)
DUPLA = perfil((3.6, 3.6), (3.6, 3.6), canteiro=8.0, folga=2.5, bordo=True, guia=False)
SIMPLES = perfil((3.6,), (3.6,), folga=1.8, eixo="cont", bordo=True, guia=False)
SERRA_P = perfil((3.6,), (3.6,), folga=1.0, eixo="cont", bordo=True, guia=False)
TERRA = perfil((3.1,), (3.1,), folga=0.4, piso="terra", guia=False)
RUA = perfil((3.2,), (3.2,), est_d=2.2, est_e=2.2)
AVEN = perfil((3.6,), (3.6,), folga=0.6)

ROD, VALE, SERRA, RIB = "Rodovia das Araucárias", "Rodovia do Vale", "Estrada da Serra", "Estrada do Ribeirão"
ENTRADA, MATRIZ, FLORES, FONTE, COLEGIO = "Avenida das Palmeiras", "Rua do Comércio", "Rua das Violetas", "Rua dos Jasmins", "Rua das Laranjeiras"
CX, CZ = [-600, -480, -340], [200, 300, 400]
VILA = box(-640, 160, -300, 440)
TOPO = 58.0


def malha(altura=lambda x, z: 0.0):
    r = Rede("serra", altura)
    rot = dict(raio=26.0, larg=6.5, folga=2.0, zebra=False, nomes=False, guia=False, lim=40, abre=50)
    r.no("O", -600, 60, "roundabout", 22, nome="Rotatória Oeste", **rot)
    r.no("L", 700, 60, "roundabout", 22, nome="Rotatória Leste", **rot)
    r.no("A", -440, 60)
    r.no("B", 540, 60)
    r.no("T", 0, -420)                                     # alto da serra
    r.no("V", 330, 300, "stop", 13, pref=VALE, zebra=False, nomes=False, guia=False)
    r.no("U", -210, 300, emenda=1.0)                       # a rodovia vira rua
    for i, x in enumerate(CX):
        for j, z in enumerate(CZ):
            if (i, j) in ((0, 2), (2, 0)):                 # quinas da vila: a rua só faz a curva
                continue
            r.no(f"{i + 1}{j + 1}", x, z, "stop", 9 if (i, j) in ((0, 0), (2, 1)) else 7, pref=(MATRIZ, VALE) if j == 1 else (ENTRADA, FLORES) if i == 0 else FONTE if i == 1 else COLEGIO)
    r.rua(ROD, "O", "A", DUPLA, 60)
    r.rua(ROD, "A", "B", DUPLA, 110, via=[(-330, 60, 700), (-90, 10, 500), (210, 110, 500), (430, 60, 700)], placas={1: [(420, "R-19", 110)], -1: [(420, "R-19", 110)]})
    r.rua(ROD, "B", "L", DUPLA, 60)
    r.rua(SERRA, "L", "T", SERRA_P, 60, via=[(700, -130, 60), (540, -190, 45), (650, -290, 32), (450, -340, 32), (530, -450, 30), (330, -500, 45), (160, -400, 70)],
          cortes=[], ultrapassa=[])
    r.rua(SERRA, "T", "O", SERRA_P, 60, via=[(-150, -438.75, 80), (-330, -400, 45), (-250, -300, 30), (-460, -250, 30), (-390, -150, 28), (-600, -80, 45)], cortes=[25, 130], ultrapassa=[(25, 130, (1, -1))])
    r.rua(VALE, "L", "V", SIMPLES, 80, via=[(700, 300, 90)], cortes=[250, 330, 480], ultrapassa=[(250, 330, (1,)), (330, 480, (1, -1))])
    r.rua(VALE, "V", "U", SIMPLES, 80, cortes=[60, 330, 420, 490], ultrapassa=[(60, 330, (1, -1)), (330, 420, (-1,))])
    r.rua(VALE, "U", "32", SIMPLES, 40)
    r.rua(RIB, "33", "V", TERRA, 40, via=[(-190, 400, 40), (-90, 470, 40), (40, 380, 40), (190, 480, 45), (330, 430, 40)])
    u = lambda nome, nos, perf, lim=40, **op: [r.rua(nome, a, b, perf, lim, **op) for a, b in zip(nos, nos[1:])]
    r.rua(ENTRADA, "O", "11", AVEN, 40)
    u(ENTRADA, ["11", "12"], RUA, vaga_exame=[("vaga_rodovia", 50, -1, 7.2)])
    r.rua(ENTRADA, "12", "23", RUA, 40, via=[(CX[0], CZ[2], 22)])
    u(FONTE, ["21", "22", "23"], RUA)
    u(COLEGIO, ["32", "33"], RUA)
    r.rua(FLORES, "11", "21", RUA, 40, vaga_exame=[("vaga_serra", 70, 1, 7.2)])
    r.rua(FLORES, "21", "32", RUA, 30, via=[(CX[2], CZ[0], 22)], cortes=[108], travessias=[{"s": 70, "escola": True}], lombadas=[45, 95])
    r.rua(MATRIZ, "12", "22", RUA, 40, vaga_exame=[("vaga_rural", 60, -1, 7.2)])
    u(MATRIZ, ["22", "32"], RUA)
    u("Rua Dom Anselmo", ["23", "33"], RUA)
    return r


def _perfil_altura(e):
    """Altura ao longo do eixo: função de s."""
    L, plano = e.eixo.L, 45.0
    suave = lambda t: t * t * (3 - 2 * t)
    if e.nome == SERRA:
        def f(s):
            s = s if e.b.id == "T" else L - s
            t = min(max((s - plano) / (L - plano - 40), 0), 1)
            k = 0.08                                       # rampa reta com concordância nas pontas
            g = t * t / (2 * k) if t < k else (t - k / 2 if t < 1 - k else 1 - k - (1 - t) ** 2 / (2 * k))
            return TOPO * g / (1 - k)
        return f
    if e.nome == RIB:
        return lambda s: 7.0 * suave(min(1.0, max(0.0, min(s, L - s) - 30) / 90)) * (0.55 - 0.45 * np.cos(s / 38))
    return lambda s: 0.0


@functools.lru_cache(1)
def relevo():
    """Grade de alturas de 3 m: em cima da estrada vale a rampa dela; longe, morro."""
    r = malha()
    P, H = [], []
    for e in r.ruas:
        f = _perfil_altura(e)
        for s in np.arange(0, e.eixo.L + 2, 4.0):
            p, _ = e.eixo.em(min(s, e.eixo.L))
            P.append(p)
            H.append(float(f(min(s, e.eixo.L))))
    for x in np.arange(-640, -299, 20):                    # a vila é plana
        for z in np.arange(160, 441, 20):
            P.append((x, z))
            H.append(0.0)
    P, H = np.array(P, np.float32), np.array(H, np.float32)
    m = 60
    i0, j0 = int((LIMITE[0] - m) // CEL), int((LIMITE[1] - m) // CEL)
    X = (np.arange(i0, int((LIMITE[2] + m) // CEL) + 2) * CEL).astype(np.float32)
    Z = (np.arange(j0, int((LIMITE[3] + m) // CEL) + 2) * CEL).astype(np.float32)
    G = np.zeros((len(X), len(Z)), np.float32)
    onda = lambda a, b, c, d: np.sin(a / c + 1.3 * np.sin(b / d)) * np.cos(b / c * 0.8 + 0.7)
    for i, x in enumerate(X):
        d2 = (x - P[:, 0])[None, :] ** 2 + (Z[:, None] - P[None, :, 1]) ** 2
        w = 1 / (d2 + 1.0) ** 3
        perto = (w @ H) / w.sum(1)
        w = 1 / (d2 + 2500.0) ** 1.5
        geral = (w @ H) / w.sum(1)
        d = np.sqrt(d2.min(1))
        norte = np.clip((-Z - 40) / 300, 0, 1)
        nat = geral + (4 + 12 * norte) * onda(x, Z, 95.0, 160.0) + (1 + 2.5 * norte) * onda(Z, x, 31.0, 50.0) + 3
        nat = np.maximum(nat, -6.0)
        nat += 26 * np.clip((-Z - 480) / 120, 0, 1) ** 1.5
        t = np.clip((d - 13.0) / 55.0, 0, 1)
        G[i] = perto + (nat - perto) * t * t * (3 - 2 * t)
    G[np.abs(G) < 0.004] = 0.0
    return i0, j0, G


def altura(x, z):
    i0, j0, G = relevo()
    u, v = x / CEL - i0, z / CEL - j0
    u, v = min(max(u, 0), G.shape[0] - 1.001), min(max(v, 0), G.shape[1] - 1.001)
    i, j = int(u), int(v)
    u, v = u - i, v - j
    return float((G[i, j] * (1 - u) + G[i + 1, j] * u) * (1 - v) + (G[i, j + 1] * (1 - u) + G[i + 1, j + 1] * u) * v)


def _poli(l):
    return Polygon([mundo(l, 0), mundo(l, l["w"]), mundo(l, l["w"], l["d"]), mundo(l, 0, l["d"])])


def quadras(r, c):
    """Lotes da vila. Devolve (lotes, especiais)."""
    rng = np.random.default_rng(31)
    lotes, esp = [], {}

    def ret(x, z):
        a = c.quadra(x, z).bounds
        return tuple(round(q, 3) for q in a)
    loja, casa = ["loja", "loja", "sobrado"], ["casa", "casa", "casa", "sobrado"]
    mx, mz = [(a + b) / 2 for a, b in zip(CX, CX[1:])], [(a + b) / 2 for a, b in zip(CZ, CZ[1:])]
    esp["praca"] = ret(mx[0], mz[0])
    for q, n, s in ((ret(mx[1], mz[0]), casa, loja), (ret(mx[0], mz[1]), loja, casa), (ret(mx[1], mz[1]), loja, casa)):
        m = (q[3] - q[1]) / 2 - 0.2
        lotes += fileira(rng, q, "n", n, m, (8.5, 11.5)) + fileira(rng, q, "s", s, m, (8.5, 11.5))
    b = RUA["hd"] + r.calcada + 0.1
    x0, x1, z0, z1, p = CX[0] - b, CX[2] + b, CZ[0] - b, CZ[2] + b, 24.0
    lotes += fileira(rng, (CX[0] + 14, z0 - p, CX[1] - 4, z0), "s", loja, p, (9, 12))
    esp["escola"] = (CX[1] + 4, z0 - 62, CX[2] + 4, z0, "s")
    lotes += fileira(rng, (CX[0] - 10, z1, CX[2] + 10, z1 + p), "n", casa, p, (9, 13))
    lotes += fileira(rng, (x0 - p, CZ[0] + 8, x0, CZ[2] - 4), "e", casa, p, (9, 13))
    lotes += fileira(rng, (x1, CZ[0] + 8, x1 + p, CZ[1] - 18), "w", casa, p, (9, 13))
    lotes += fileira(rng, (x1, CZ[1] + 18, x1 + p, CZ[2] - 18), "w", ["loja", "oficina"], p, (11, 15))
    # Quina de rua em curva: ali não há lote.
    cabe = lambda l: any(g.intersection(_poli(l)).area > 0.975 * _poli(l).area for g in c.quadras)
    lotes = [l for l in lotes if cabe(l)]
    esp["posto"] = (-300, 312.5, -240, 350)
    return lotes, esp


def montar():
    r = malha(altura).montar()
    c = chao2d.Chao(r, LIMITE)
    # Quadras só na vila; na estrada, uma faixa de mato junto do pavimento.
    vila = VILA.union(box(-485, 125, -335, 200)).union(box(-300, 311, -238, 352))
    livre = c.limite.difference(c.pista).difference(c.calcada)
    fora = livre.difference(vila.difference(c.semguia))
    c.quadras = chao2d._polis(livre.intersection(vila).difference(c.semguia))
    c.margem = fora.intersection(c.pista.buffer(15).union(vila.buffer(4)))
    c.resto = c.limite.difference(unary_union([c.pista, c.calcada, c.margem, *c.quadras]))
    ls, esp = quadras(r, c)
    guias_dos_lotes(r, ls)
    vagas_de_rua(r, 0.4)
    r.partida("start", "12", "22", 30)
    for nome, a, b, s in (("start_rodovia", "O", "A", 40), ("start_vale", "V", "U", 40), ("start_serra", "L", "T", 60), ("start_rural", "33", "V", 40)):
        r.partida(nome, a, b, s)
    n = str.split
    for id, nome, nos, spot in (("rodovia", "Rodovia e vale", n("O A B L V U 32 22 12 11"), "start_rodovia"), ("serra", "Subida e descida da serra", n("L T O 11 21"), "start_serra"),
                                ("rural", "Estrada de terra", n("33 V U 32 22 12"), "start_rural")):
        rota(r, id, nome, ["B", "A"], nos, spot, "vaga_" + id, 40, exame=False)
        r.routes[-1]["start"] = spot
    s = sinais.Sinais(r)
    s.nos()
    s.ruas()
    _curvas(r, s)
    # Fora da cidade o aviso vem de longe: 300 m a 1 km abaixo de 80 km/h, 1 a 2 km daí para cima.
    s.radar("T", "O", 520)
    s.radar("V", "U", 460)
    s.afasta(c)
    sinais.zonas_de_rua(r)
    return r, c, ls, esp, s


def _curvas(r, s):
    """Marcadores de alinhamento por fora das curvas fechadas da serra."""
    for e in r.ruas:
        if e.nome != SERRA:
            continue
        for s0, tipo, d, La in e.eixo.tr:
            if tipo != "a" or d[2] > 60:
                continue
            for x in np.arange(s0 + 4, s0 + La - 2, 9.0):
                for t in (1, -1):
                    s.poe("delin", e, float(x), t, lado=-1 if d[3] * t > 0 else 1, recuo=0.75 + 0.16 * (t > 0))
