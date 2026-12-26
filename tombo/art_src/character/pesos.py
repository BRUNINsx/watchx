"""Pesos de pele por posição. Corpo e roupa usam a mesma conta: no mesmo lugar, os dois
deformam igual e o corpo não vaza pela roupa."""
import numpy as np
import sdf


def S(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# Dedos: (nome, início, fim do eixo como modelado, x das juntas 01/02/03)
DEDOS = [
    ("index", (0.842, 0.0285, 1.44), (0.967, 0.0205, 1.4365), (0.8588, 0.8995, 0.9343)),
    ("middle", (0.846, 0.0560, 1.44), (0.978, 0.0545, 1.4365), (0.8605, 0.9028, 0.9367)),
    ("ring", (0.842, 0.0835, 1.44), (0.966, 0.0885, 1.4365), (0.8580, 0.8973, 0.9282)),
    ("pinky", (0.832, 0.1090, 1.44), (0.942, 0.1205, 1.4365), (0.8466, 0.8868, 0.9144)),
]
POLEGAR = [(0.7662, 0.0318, 1.4180), (0.8004, 0.0141, 1.3988), (0.8394, -0.0061, 1.3769), (0.8719, -0.0229, 1.3587)]


def pesos(P, tipo="corpo"):
    """tipo: corpo | pano | calca (não segue o pé) | colete (não segue o braço) | calcado | cabeca | rigido."""
    n = len(P)
    if tipo == "rigido":
        return {"Head": np.ones(n)}
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    esq = P[:, 0] >= 0
    W = {}

    def add(nome, w):
        W[nome] = W.get(nome, 0) + w

    def lado(nome, w):
        add(nome + "_l", np.where(esq, w, 0))
        add(nome + "_r", np.where(esq, 0, w))

    # Braço: o plano do ombro passa pela junta; a lateral do tronco não acompanha o braço.
    braco = S(0.130, 0.245, x) * np.maximum(S(1.27, 1.38, z), S(0.215, 0.275, x))
    if tipo == "colete":
        braco = braco * 0.10
    if tipo == "cabeca":   # orelha e nuca ficam acima do ombro: nada de braço nem clavícula nelas
        braco = np.zeros(n)
    resto = 1 - braco
    ante = S(0.4663 - 0.045, 0.4663 + 0.045, x)
    mao = S(0.7389 - 0.030, 0.7389 + 0.018, x)
    lado("upperarm", braco * (1 - ante))
    lado("lowerarm", braco * ante * (1 - mao))
    _mao(P, lado, braco * ante * mao)
    clav = S(0.045, 0.140, x) * S(1.34, 1.46, z) * 0.75 * resto * (tipo != "cabeca")
    lado("clavicle", clav)
    resto = resto - clav

    # Perna: plano inclinado (virilha para dentro, crista do quadril para fora).
    t = ((0.9321 - z) + 0.45 * (x - 0.089)) / 1.0966 - 0.30 * np.maximum(y - 0.02, 0)
    coxa = S(-0.055, 0.075, t)
    meio = S(-0.022, 0.022, P[:, 0])
    canela = S(-0.055, 0.050, 0.5318 - z - 0.25 * np.maximum(y, 0))
    if tipo == "calcado":
        pe = S(-0.030, 0.030, 0.1037 - z)
    elif tipo in ("calca", "pano", "colete"):
        pe = np.zeros(n)
    else:
        pe = S(-0.028, 0.022, 0.1037 - z)
    dedo = S(-0.018, 0.022, -y - 0.1132) * pe
    perna = resto * coxa
    for s, m in (("_l", meio), ("_r", 1 - meio)):
        w = perna * m
        add("thigh" + s, w * (1 - canela))
        add("calf" + s, w * canela * (1 - pe))
        add("foot" + s, w * canela * (pe - dedo))
        add("ball" + s, w * canela * dedo)
    resto = resto - perna

    # Coluna de baixo para cima.
    s1 = S(1.0505 - 0.055, 1.0505 + 0.055, z)
    s2 = S(1.1736 - 0.060, 1.1736 + 0.060, z)
    s3 = S(1.3148 - 0.065, 1.3148 + 0.065, z)
    perto = S(0.125, 0.085, np.hypot(x, y - 0.03))
    pesc = S(1.468, 1.545, z) * perto
    if tipo in ("pano", "calca", "colete"):
        pesc = pesc * 0.35
    cab = np.zeros(n)
    if tipo == "cabeca":
        cab = np.maximum(S(1.555, 1.605, z - 0.9 * y), S(1.580, 1.625, z))
        pesc = np.maximum(pesc, cab)
    add("pelvis", resto * (1 - s1))
    add("spine_01", resto * s1 * (1 - s2))
    add("spine_02", resto * s2 * (1 - s3))
    add("spine_03", resto * s3 * (1 - pesc))
    add("neck_01", resto * s3 * (pesc - np.minimum(cab, pesc)))
    add("Head", resto * s3 * np.minimum(cab, pesc))
    return W


def _mao(P, lado, w):
    if not np.any(w > 0):
        return
    Q = P.copy()
    Q[:, 0] = np.abs(Q[:, 0])
    livre = np.ones(len(P))
    # Polegar primeiro: eixo próprio, saindo da base da palma.
    pol = np.array(POLEGAR)
    eixo = (pol[3] - pol[0]) / np.linalg.norm(pol[3] - pol[0])
    comp = (Q - pol[0]) @ eixo
    d_pol = sdf.cone(pol[0] + eixo * 0.012, pol[3], 0.022, 0.015)(Q)
    d_ded = np.stack([sdf.cone(a, b, 0.0145, 0.0125)(Q) for _, a, b, _ in DEDOS], 1)
    palma = sdf.caixa((0.8020, 0.0690, 1.44), (0.060, 0.0505, 0.0205), 0.0195)(Q)
    fora = np.minimum(d_ded.min(1), palma)
    e_pol = S(0.010, -0.008, d_pol - np.minimum(fora, 0.02)) * S(-0.004, 0.030, comp)
    j2 = np.linalg.norm(pol[1] - pol[0])
    j3 = np.linalg.norm(pol[2] - pol[0])
    p2, p3 = S(j2 - 0.011, j2 + 0.011, comp), S(j3 - 0.010, j3 + 0.010, comp)
    lado("thumb_01", w * e_pol * (1 - p2))
    lado("thumb_02", w * e_pol * p2 * (1 - p3))
    lado("thumb_03", w * e_pol * p3)
    livre -= e_pol
    # Demais dedos: o mais próximo leva; perto da palma volta para a mão.
    k = np.exp(-(d_ded - d_ded.min(1, keepdims=True)) / 0.0022)
    k /= k.sum(1, keepdims=True)
    usado = np.zeros(len(P))
    for i, (nome, a, b, js) in enumerate(DEDOS):
        q = livre * k[:, i]
        b1 = S(js[0] - 0.014, js[0] + 0.008, Q[:, 0])
        b2 = S(js[1] - 0.009, js[1] + 0.009, Q[:, 0])
        b3 = S(js[2] - 0.008, js[2] + 0.008, Q[:, 0])
        lado(nome + "_01", w * q * b1 * (1 - b2))
        lado(nome + "_02", w * q * b1 * b2 * (1 - b3))
        lado(nome + "_03", w * q * b1 * b2 * b3)
        usado += q * b1
    lado("hand", w * (livre - usado))


def matriz(W, ossos):
    M = np.zeros((len(next(iter(W.values()))), len(ossos)))
    for nome, w in W.items():
        M[:, ossos.index(nome)] += w
    M = np.maximum(M, 0)
    return M / M.sum(1, keepdims=True)


def quatro(M):
    """Fica com as 4 maiores influências."""
    j = np.argsort(-M, axis=1)[:, :4]
    w = np.take_along_axis(M, j, 1)
    w[w < 0.004] = 0
    return j, w / w.sum(1, keepdims=True)
