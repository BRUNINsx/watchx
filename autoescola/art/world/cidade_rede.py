"""Vila Aurora: nós, ruas e relevo. Coluna 1..7 (oeste-leste), linha 1..7 (norte-sul)."""
import bisect

from rede import Rede, perfil

X = [-330, -220, -120, -20, 90, 205, 330]
Z = [-280, -190, -95, 0, 95, 185, 280]
LIMITE = (-420, -370, 420, 370)

# Altura dos nós do morro (linhas 1..4 x colunas 1..4). O resto da cidade é plano.
MORRO = [[10.0, 10.0, 4.0, 0.0], [10.0, 8.6, 2.2, 0.0], [5.0, 1.6, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0]]
PLANO, ARCO = 8.5, 9.0                                     # patamar no cruzamento; curva vertical


def _rampa(a, b, x):
    """0 em a, 1 em b: patamar, curva vertical, rampa reta, curva, patamar."""
    a, b = a + PLANO, b - PLANO
    if x <= a:
        return 0.0
    if x >= b:
        return 1.0
    L, t = b - a, x - a
    g = 1.0 / (L - ARCO)
    if t < ARCO:
        return g * t * t / (2 * ARCO)
    if t > L - ARCO:
        return 1.0 - g * (L - t) ** 2 / (2 * ARCO)
    return g * (t - ARCO / 2)


def _peso(eixo, v):
    """(i, t): entre a linha i e i+1, com t de 0 a 1."""
    if v <= eixo[0]:
        return 0, 0.0
    if v >= eixo[3]:
        return 2, 1.0
    i = min(bisect.bisect_right(eixo, v) - 1, 2)
    return i, _rampa(eixo[i], eixo[i + 1], v)


def altura(x, z):
    if x >= X[3] - PLANO or z >= Z[3] - PLANO:
        return 0.0
    i, t = _peso(X, x)
    j, u = _peso(Z, z)
    a = MORRO[j][i] * (1 - t) + MORRO[j][i + 1] * t
    b = MORRO[j + 1][i] * (1 - t) + MORRO[j + 1][i + 1] * t
    return a * (1 - u) + b * u


AV = perfil((3.5, 3.5), (3.5, 3.5), canteiro=3.2, folga=0.5, bordo=True)
RES = perfil((3.1,), (3.1,), est_d=2.1, est_e=2.1)
RES_S = perfil((3.1,), (3.1,), est_d=2.7, est_e=2.7, eixo="secc")
RES1 = perfil((3.2,), (3.2,), est_d=2.1)
UNICA = perfil((3.3, 3.3), (), est_d=2.2, est_e=2.2)
COM = perfil((3.3,), (3.3,), est_d=2.2, est_e=2.2)
BICI = perfil((3.4,), (3.4,), bici_d=1.7, bici_e=1.7, folga=0.2)
IND = perfil((3.8,), (3.8,), folga=0.8, bordo=True)
IND_S = perfil((3.8,), (3.8,), folga=0.8, eixo="secc", bordo=True)
IND_E = perfil((3.8,), (3.8,), est_d=4.0, est_e=4.0)          # recuo de carga e descarga
PER = perfil((3.6,), (3.6,), folga=0.5, eixo="secc", bordo=True)

AVENIDA, MIRANTE, ACACIAS, COMERCIO, AGOSTO = "Avenida das Palmeiras", "Rua do Mirante", "Rua das Acácias", "Rua do Comércio", "Rua Quinze de Agosto"
ESTACAO, OPERARIOS, PERIM = "Rua da Estação", "Rua dos Operários", "Avenida Perimetral"
SERRA, ANSELMO, ROSARIO, LARANJ, IPES, CAMPO = "Rua Serra Azul", "Rua Dom Anselmo", "Rua do Rosário", "Rua das Laranjeiras", "Rua dos Ipês", "Rua do Campo"
JASMINS, VIOLETAS = "Rua dos Jasmins", "Rua das Violetas"

# nó: (controle, via preferencial, raio da esquina, opções)
NOS = {
    "21": ("stop", SERRA, 6, {}), "31": ("none", None, 6, {"zebra": False}), "41": ("stop", SERRA, 6, {}), "51": ("stop", SERRA, 8, {}), "61": ("stop", SERRA, 10, {"zebra": False}),
    "12": ("stop", MIRANTE, 6, {"zebra": False}), "22": ("stop", ANSELMO, 6, {}), "32": ("stop", COMERCIO, 6, {}), "42": ("stop", AGOSTO, 6, {}), "52": ("yield", ESTACAO, 6, {}),
    "13": ("stop", MIRANTE, 6, {}), "23": ("stop", ACACIAS, 6, {}), "33": ("light", None, 6, {}), "43": ("light", None, 6, {"offset": 8, "ped_exclusivo": True}),
    "53": ("stop", ESTACAO, 10, {}), "63": ("stop", OPERARIOS, 12, {}), "73": ("stop", PERIM, 11, {}),
    "14": ("stop", MIRANTE, 9, {}), "24": ("light", None, 9, {"verdes": [14, 24]}), "34": ("light", None, 8, {"verdes": [16, 24], "offset": 10}),
    "44": ("light", None, 8, {"verdes": [16, 24], "offset": 20}), "54": ("light", None, 10, {"verdes": [16, 22], "offset": 30}),
    "64": ("light", None, 12, {"cantos": {("65", "74"): 17}, "verdes": [14, 22], "offset": 6}), "74": ("stop", PERIM, 12, {"cantos": {("64", "75"): 17}}),
    "15": ("stop", MIRANTE, 6, {}), "25": ("stop", LARANJ, 6, {"escola": True}), "35": ("stop", LARANJ, 6, {"escola": True}), "45": ("stop", LARANJ, 6, {}),
    "55": ("roundabout", None, 24, {"raio": 17.0, "larg": 5.6, "folga": 1.4, "nome": "Rotatória da Estação"}), "65": ("stop", OPERARIOS, 12, {"cantos": {("66", "75"): 17}}), "75": ("stop", PERIM, 13, {}),
    "16": ("none", None, 6, {"zebra": False}), "26": ("none", None, 6, {"zebra": False}), "36": ("yield", JASMINS, 6, {}), "46": ("none", None, 6, {"zebra": False}),
    "56": ("stop", ESTACAO, 11, {}), "66": ("yield", OPERARIOS, 12, {}),
    "27": ("stop", CAMPO, 6, {}), "37": ("yield", CAMPO, 6, {}), "47": ("none", None, 6, {"zebra": False}), "57": ("stop", CAMPO, 13, {}), "67": ("stop", CAMPO, 13, {"cantos": {("75", "66"): 17}}),
}
# Percursos de ônibus e caminhão, por nós. Onde eles viram, a retenção de quem espera na rua de destino recua.
PESADOS = [q.split() for q in ("56 57 67 66 65 64 54 53 63 64 74 75 65 75", "57 67 66 65 55 54 53 63 64 74 75 65 55 56 66", "57 67 66 65 64 74 75 67 66 65 75")]
DESLOCA = {"16": (0, 30)}


def rede():
    r = Rede("cidade", altura)
    recua, cantos, alivio = {}, {}, {}
    for via in PESADOS:
        for a, b, c in zip(via, via[1:], via[2:]):
            if (a[0] == b[0]) != (b[0] == c[0]) and NOS[b][0] != "roundabout":
                recua.setdefault(b, {})[c] = 7.0
                u, w = [(int(q[0]) - int(p[0]), int(q[1]) - int(p[1])) for p, q in ((a, b), (b, c))]
                if u[0] * w[1] - u[1] * w[0] > 0:          # à direita: guia mais aberta que a curva da faixa
                    op = NOS[b][3].get("cantos", {})
                    cantos.setdefault(b, {})[a, c] = max(NOS[b][2], op.get((a, c), op.get((c, a), 0))) + 4.0
                    alivio.setdefault(b, {})[a, c] = 4.0
    for k, (ctl, pref, raio, op) in NOS.items():
        dx, dz = DESLOCA.get(k, (0, 0))
        r.no(k, X[int(k[0]) - 1] + dx, Z[int(k[1]) - 1] + dz, ctl, raio, **({"pref": pref} if pref else {}), **{**op, "recua": recua.get(k, {}), "cantos": {**op.get("cantos", {}), **cantos.get(k, {})}, "alivio": alivio.get(k, {})})

    def u(nome, nos, perf, lim=40, **op):
        for a, b in zip(nos, nos[1:]):
            r.rua(nome, a, b, perf, lim, **op)
    # Contorno, com as quinas em curva
    r.rua(SERRA, "21", "12", PER, 40, via=[(X[0], Z[0], 34)])
    u(SERRA, ["61", "51", "41", "31", "21"], PER)
    r.rua(SERRA, "73", "61", PER, 50, via=[(X[6], Z[0], 45)])
    u(MIRANTE, ["12", "13", "14", "15", "16"], PER)
    r.rua(CAMPO, "16", "27", PER, 40, via=[(X[0], Z[6], 30)])
    u(CAMPO, ["27", "37", "47", "57"], PER)
    u(CAMPO, ["57", "67"], IND_S, 50)
    r.rua(PERIM, "67", "75", IND_S, 50, via=[(X[6], Z[6], 45)])
    u(PERIM, ["75", "74", "73"], IND, 50)
    u(AVENIDA, ["14", "24"], AV, 60)
    u(AVENIDA, ["24", "34"], AV, 60, onibus=[(50, 1), (52, -1)])
    u(AVENIDA, ["34", "44"], AV, 60)
    u(AVENIDA, ["44", "54"], AV, 60)
    u(AVENIDA, ["54", "64"], AV, 60, onibus=[(55, 1), (60, -1)])
    u(AVENIDA, ["64", "74"], AV, 60)
    # Rua das Acácias: a ladeira fica ao norte da avenida
    u(ACACIAS, ["21", "22", "23", "24"], RES1)
    u(ACACIAS, ["24", "25"], RES, lombadas=[52])
    u(ACACIAS, ["25", "26"], RES, 30, lombadas=[45])
    u(ACACIAS, ["26", "27"], RES)
    # Par de mão única do centro
    u(COMERCIO, ["31", "32", "33", "34", "35"], UNICA)
    u(AGOSTO, ["45", "44", "43", "42", "41"], UNICA)
    u(JASMINS, ["35", "36", "37"], RES)
    u(VIOLETAS, ["45", "46"], RES, lombadas=[45])
    u(VIOLETAS, ["46", "47"], RES_S)
    # Ciclofaixa ao norte da avenida
    u(ESTACAO, ["51", "52"], BICI)
    u(ESTACAO, ["52", "53"], BICI, travessias=[{"s": 46}])
    u(ESTACAO, ["53", "54"], BICI)
    u(ESTACAO, ["54", "55", "56"], COM)
    u(ESTACAO, ["56", "57"], IND)
    u(OPERARIOS, ["61", "63"], IND, travessias=[{"s": 92}])
    u(OPERARIOS, ["63", "64", "65", "66", "67"], IND)
    u(ANSELMO, ["12", "22", "32"], RES1)
    u(ANSELMO, ["32", "42", "52"], COM)
    u(ROSARIO, ["13", "23"], RES1)
    u(ROSARIO, ["23", "33", "43", "53"], COM)
    u(ROSARIO, ["53", "63", "73"], IND)
    u(LARANJ, ["15", "25"], RES_S)
    u(LARANJ, ["25", "35"], RES, 30, travessias=[{"s": 50, "escola": True}], lombadas=[30, 70])
    u(LARANJ, ["35", "45"], RES_S, vaga_exame=[("vaga_e3", 72, 1, 7.2)])
    u(LARANJ, ["45", "55"], RES_S, onibus=[(45, 1)])
    u(LARANJ, ["55", "65"], IND)
    u(LARANJ, ["65", "75"], IND_E, vaga_exame=[("vaga_p1", 62, 1, 27.0), ("vaga_p2", 62, -1, 21.0)])
    r.rua(IPES, "16", "26", RES1, 40, via=[(-285, 215, 38), (-258, 185, 38)])
    u(IPES, ["26", "36"], RES_S, vaga_exame=[("vaga_e2", 62, 1, 7.2)])
    u(IPES, ["36", "46"], RES)
    u(IPES, ["46", "56"], RES_S, vaga_exame=[("vaga_e1", 50, -1, 7.2), ("vaga_m1", 66, 1, 7.2)])
    u(IPES, ["56", "66"], IND_E, vaga_exame=[("vaga_p3", 56, 1, 24.0)])
    return r


if __name__ == "__main__":
    import sys

    import chao2d
    import confere
    r = rede().montar()
    c = chao2d.Chao(r, LIMITE)
    j = r.json()
    for e in confere.malha(j):
        print(e)
    print(len(j["lanes"]), "faixas")
    confere.desenhar(j, sys.argv[1], 2.2, c)
