"""O que existe em cada quadra da Vila Aurora. Chave "cl" = coluna e linha do
canto noroeste. O desenho dos prédios está em predios*.py."""
import numpy as np
from shapely.geometry import Polygon

from lotes import fileira, mundo

CASAS = ["casa", "casa", "casa", "sobrado"]
MISTO = ["loja", "loja", "sobrado", "predinho"]
CENTRO = ["loja", "predio", "loja", "predinho", "predio"]


def _r(g):
    x0, z0, x1, z1 = g.bounds
    return x0, z0, x1, z1


# quadra: (frente norte, fundo sul, larguras, laterais)
SIMPLES = {
    "11": (CASAS, CASAS), "21": (CASAS, CASAS), "31": (["predinho", "sobrado", "loja"], MISTO), "41": (["predinho", "sobrado"], MISTO),
    "12": (CASAS, CASAS), "22": (CASAS, ["sobrado", "casa"]), "32": (["loja", "predinho", "sobrado"], CENTRO), "42": (CENTRO, CENTRO),
    "13": (CASAS, MISTO), "23": (MISTO, CENTRO),
    "14": (MISTO, CASAS), "24": (["loja", "predinho"], CASAS), "34": (CENTRO, ["sobrado", "loja", "predinho"]), "44": (CENTRO, MISTO),
    "15": (CASAS, CASAS), "35": (CASAS, CASAS), "45": (["sobrado", "loja", "casa"], CASAS),
    "16": (CASAS, CASAS), "26": (CASAS, CASAS), "36": (CASAS, CASAS), "46": (CASAS, CASAS),
}


def quadras(rede, chao):
    """Devolve (lotes comuns, especiais {nome: retângulo})."""
    from cidade_rede import X, Z
    rng = np.random.default_rng(5)
    lotes, esp = [], {}
    cen = lambda c, l: ((X[c - 1] + X[c]) / 2, (Z[l - 1] + Z[l]) / 2)
    ret = lambda c, l: _r(chao.quadra(*cen(c, l)))
    for k, (n, s) in SIMPLES.items():
        q = ret(int(k[0]), int(k[1]))
        meio = (q[3] - q[1]) / 2
        alto = any(t == "predio" for t in n + s)
        larg = (10, 15) if alto else (8.5, 11.5)
        # Morro: lotes mais estreitos acompanham melhor a ladeira.
        lotes += fileira(rng, q, "n", n, meio - 0.2, larg)
        lotes += fileira(rng, q, "s", s, meio - 0.2, larg)
    esp["praca"] = ret(3, 3)
    esp["escola"] = ret(2, 5)
    esp["hospital"] = ret(5, 1)
    esp["conjunto"] = ret(6, 1)
    q = ret(4, 3)                                          # autoescola ao norte, comércio na avenida
    meio = (q[1] + q[3]) / 2
    esp["autoescola"] = (q[0] + 22, q[1], q[2] - 24, meio)
    lotes += fileira(rng, (q[0], q[1], q[2], q[3]), "s", CENTRO, meio - q[1] - 0.2, (10, 15))
    lotes += fileira(rng, (q[2] - 24, q[1], q[2], q[3]), "n", ["loja", "predinho"], meio - q[1] - 0.2, (11, 13))
    lotes += fileira(rng, (q[0], q[1], q[0] + 22, q[3]), "n", ["loja", "predinho"], meio - q[1] - 0.2, (10, 12))
    q = ret(5, 3)
    esp["mercado"] = q
    q = ret(6, 3)
    esp["patio_carros"] = (q[0], (q[1] + q[3]) / 2, q[2], q[3])
    lotes += fileira(rng, q, "n", ["galpao"], (q[3] - q[1]) / 2 - 0.2, (22, 28))
    q = ret(5, 4)
    esp["posto"] = (q[0], q[1], q[0] + 48, q[3] - 26)
    esp["oficina"] = (q[0] + 48, q[1], q[2], q[3] - 26)
    lotes += fileira(rng, q, "s", ["galpao", "oficina"], 25.5, (18, 24), ini=0, fim=0)
    q = ret(6, 4)
    lotes += fileira(rng, q, "n", ["galpao"], (q[3] - q[1]) / 2 - 0.2, (24, 30))
    lotes += fileira(rng, q, "s", ["galpao"], (q[3] - q[1]) / 2 - 0.2, (24, 30))
    q = ret(5, 5)
    lotes += fileira(rng, q, "n", ["galpao", "oficina"], (q[3] - q[1]) / 2 - 0.2, (18, 24))
    lotes += fileira(rng, q, "s", ["galpao"], (q[3] - q[1]) / 2 - 0.2, (20, 26))
    q = ret(5, 6)
    lotes += fileira(rng, q, "n", ["galpao"], (q[3] - q[1]) / 2 - 0.2, (22, 28))
    lotes += fileira(rng, q, "s", ["galpao"], (q[3] - q[1]) / 2 - 0.2, (22, 28))
    esp["industria"] = ret(6, 5)
    # Do outro lado do contorno a cidade continua.
    x0, z0, x1, z1 = chao.pista.bounds
    b, p = rede.calcada + 0.1, 26.0
    lotes += fileira(rng, (x0 + 40, z0 - b - p, x1 - 60, z0 - b), "s", CASAS + ["predinho"], p, (9, 13))
    lotes += fileira(rng, (x0 + 40, z1 + b, X[4], z1 + b + p), "n", CASAS, p, (9, 13))
    lotes += fileira(rng, (X[4], z1 + b, x1 - 60, z1 + b + 40), "n", ["galpao"], 40, (22, 30))
    lotes += fileira(rng, (x0 - b - p, z0 + 40, x0 - b, z1 - 60), "e", CASAS, p, (9, 13))
    lotes += fileira(rng, (x1 + b, z0 + 60, x1 + b + 40, z1 - 60), "w", ["galpao", "galpao", "oficina"], 40, (22, 30))
    # Fora da quadra (curvas do contorno e da Rua dos Ipês): não há lote.
    def cabe(l):
        p = Polygon([mundo(l, 0), mundo(l, l["w"]), mundo(l, l["w"], l["d"]), mundo(l, 0, l["d"])])
        return any(g.intersection(p).area > 0.975 * p.area for g in chao.quadras)
    lotes = [l for l in lotes if cabe(l)]
    return lotes, esp


# Entradas de carro das quadras especiais: nome -> [(x, z, para fora x, z, largura)] frações do retângulo.
ENTRADAS = {
    "autoescola": [(0.2, 0.0, 0, -1, 5.0)],
    "hospital": [(0.0, 0.62, -1, 0, 6.0), (1.0, 0.30, 1, 0, 6.0), (0.0, 0.80, -1, 0, 6.0)],
    "escola": [(0.12, 0.0, 0, -1, 5.0)],
    "mercado": [(0.30, 0.0, 0, -1, 6.5), (1.0, 0.45, 1, 0, 6.5)],
    "patio_carros": [(0.5, 1.0, 0, 1, 6.0)],
    "posto": [(0.30, 0.0, 0, -1, 8.0), (0.82, 0.0, 0, -1, 8.0), (0.0, 0.72, -1, 0, 7.0)],
    "oficina": [(0.35, 0.0, 0, -1, 6.0)],
    "industria": [(0.0, 0.22, -1, 0, 9.0), (0.0, 0.70, -1, 0, 9.0), (1.0, 0.30, 1, 0, 9.0)],
    "conjunto": [(0.0, 0.75, -1, 0, 6.0)],
}


def entradas_especiais(esp):
    """Pseudo-lotes só com guia rebaixada, para as quadras especiais."""
    import math
    out = []
    for k, lista in ENTRADAS.items():
        x0, z0, x1, z1 = esp[k]
        for fx, fz, nx, nz, w in lista:
            x, z = x0 + (x1 - x0) * fx, z0 + (z1 - z0) * fz
            out.append({"x": x, "z": z, "ry": math.degrees(math.atan2(-nx, -nz)), "w": w, "d": 0, "tipo": "entrada", "guias": [(0.0, w)], "seed": 0, "esp": k})
    return out
