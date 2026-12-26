"""Cabelos, chapéus e acessórios de rosto (campos de distância)."""
import numpy as np
from scipy.interpolate import PchipInterpolator
from sdf import *
from formas_corpo import cranio, OLHO

LINHA = PchipInterpolator([0, 30, 55, 72, 84, 98, 125, 150, 180],
                          [1.795, 1.788, 1.768, 1.712, 1.662, 1.708, 1.655, 1.605, 1.588])


def ruido(P, esc, s=0.0):
    x, y, z = P[:, 0] * esc, P[:, 1] * esc, P[:, 2] * esc
    return (np.sin(x + 1.3 * y + s) + np.sin(1.1 * z - 0.7 * x + 2 * s) + np.sin(0.9 * y + 1.2 * z + 0.5 * s)) / 3


def nuca_abaixo(P, dz=0.0):
    """> 0 onde não nasce cabelo (testa, têmporas, nuca)."""
    a = np.degrees(np.arctan2(np.abs(P[:, 0]), -(P[:, 1] - 0.0)))
    return (LINHA(a) + dz - P[:, 2]) * 0.75


def couro(esp, dz=0.0, k=0.016):
    c = cranio()
    return lambda P: -smin(-(c(P) - esp), -nuca_abaixo(P, dz), k)


def _fios(t, P, n, semente=0.0):
    """Mechas finas: `t` corre atravessado ao fio. Várias larguras somadas, com o fio serpenteando."""
    s = t * n + 0.9 * np.sin(P[:, 2] * 31 + semente) + 0.6 * np.sin(P[:, 1] * 27 + 2 * semente)
    return 0.60 * np.sin(s) + 0.18 * np.sin(s * 1.9 + 1.1 + 0.7 * np.sin(P[:, 2] * 44)) + 0.28 * np.sin(s * 0.47 + 2.2)


# Direção dos fios em cada corte: devolve a mesma ondulação -1..1 para o relevo e para a claridade.
def _redemoinho(P):
    return _fios(np.arctan2(P[:, 0] + 0.02, P[:, 1] - 0.05), P, 24)


FIOS = {
    "curto": _redemoinho,
    "topete": lambda P: np.where(P[:, 2] > 1.835, _fios(P[:, 0] / 0.1, P, 26), _fios((P[:, 2] + 0.45 * P[:, 1]) / 0.1, P, 24, 1.0)),
    "comprido": lambda P: _fios(np.arctan2(P[:, 0], P[:, 1] - 0.02), P, 28),
    "moicano": lambda P: np.where(np.hypot(P[:, 1] - 0.014, P[:, 2] - 1.728) > 0.142, _fios(np.arctan2(P[:, 1] - 0.014, P[:, 2] - 1.72), P, 24), 0.25 * ruido(P, 260)),
}


def cachos(P):
    """Cada bolinha do cacheado é um caracol: fio enrolado em volta de um eixo próprio."""
    from scipy.spatial import cKDTree
    c, eixo = _bolas_cacheado()
    d, i = cKDTree(c).query(P)
    q = P - c[i]
    u = (q * eixo[i]).sum(1)
    return np.sin(u * 2 * np.pi / 0.0105 + 1.5 * np.arctan2(q[:, 0], q[:, 1]))


FIOS["cacheado"] = cachos


def curto():
    base = couro(0.011)
    topo = elipsoide((0.006, -0.004, 1.802), (0.112, 0.126, 0.066))
    f = uniao(base, topo, k=0.03)
    mechas = []
    # Mechas varridas para o lado, com tamanhos diferentes.
    for x0, x1, y1, z1, r in ((-0.075, -0.112, -0.118, 1.800, 0.026), (-0.040, -0.078, -0.150, 1.803, 0.030), (0.000, -0.034, -0.166, 1.808, 0.032),
                              (0.040, 0.016, -0.166, 1.812, 0.031), (0.075, 0.066, -0.150, 1.806, 0.027), (0.098, 0.108, -0.112, 1.792, 0.022)):
        mechas.append(tubo([(x0 + 0.03, -0.040, 1.848), ((x0 + x1) / 2 + 0.012, -0.112, 1.846), (x1, y1, z1)], [r, r * 0.95, 0.006], k=0.01))
    # Redemoinho espetado atrás.
    for x, dx, dy in ((-0.016, -0.030, 0.040), (0.016, 0.014, 0.052), (0.040, 0.050, 0.030)):
        mechas.append(cone((x, 0.060, 1.838), (x + dx, 0.060 + dy, 1.880), 0.027, 0.009))
    f = uniao(f, *mechas, k=0.014)
    return onda(f, lambda P: 0.0028 * np.sin(np.arctan2(P[:, 0] + 0.02, P[:, 1] - 0.06) * 17 + P[:, 2] * 20) * np.clip((P[:, 2] - 1.70) / 0.06, 0, 1))


def topete():
    base = couro(0.0055)
    ms = []
    for i, x in enumerate(np.linspace(-0.078, 0.078, 6)):
        a = 1 - (x / 0.11) ** 2
        ms.append(tubo([(x * 0.9, 0.075, 1.822), (x, -0.010, 1.862 + 0.012 * a), (x * 1.06, -0.095, 1.882 + 0.030 * a), (x * 1.08, -0.150, 1.872 + 0.026 * a), (x * 1.02, -0.142, 1.842 + 0.018 * a)],
                       [0.024, 0.030, 0.033, 0.024, 0.008], k=0.012))
    f = uniao(base, *ms, k=0.010)
    return onda(f, lambda P: 0.0016 * np.sin(P[:, 0] * 260 + P[:, 1] * 12) * np.clip((P[:, 2] - 1.84) / 0.02, 0, 1))


def cacheado():
    c = v(0, 0.012, 1.728)
    raio = v(0.146, 0.150, 0.140)
    bolas = []
    rng = np.random.default_rng(7)
    n = 150
    for i in range(n):
        z = 1 - 2 * (i + 0.5) / n
        t = np.pi * (1 + 5 ** 0.5) * i
        d = v(np.sqrt(1 - z * z) * np.cos(t), np.sqrt(1 - z * z) * np.sin(t), z)
        p = c + d * raio
        a = np.degrees(np.arctan2(abs(p[0]), -p[1]))
        if p[2] < LINHA(a) + 0.018:
            continue
        cresce = 1.0 + 0.10 * max(0, d[2])
        r = rng.uniform(0.0235, 0.0315)
        bolas.append(esfera(tuple(c + d * raio * cresce + rng.normal(0, 0.003, 3)), r))
    caido = [esfera((x, -0.140, z), r) for x, z, r in ((-0.050, 1.800, 0.021), (-0.012, 1.808, 0.024), (0.030, 1.802, 0.022), (0.068, 1.790, 0.019))]
    return uniao(couro(0.016), *bolas, *caido, k=0.007)


def _bolas_cacheado():
    c0, n = v(0, 0.012, 1.728), 150
    z = 1 - 2 * (np.arange(n) + 0.5) / n
    t = np.pi * (1 + 5 ** 0.5) * np.arange(n)
    d = np.stack([np.sqrt(1 - z * z) * np.cos(t), np.sqrt(1 - z * z) * np.sin(t), z], 1)
    e = np.random.default_rng(3).normal(size=(n, 3))
    e -= (e * d).sum(1, keepdims=True) * d * 0.7      # eixo quase deitado na cabeça
    return c0 + d * v(0.146, 0.150, 0.140) * (1 + 0.10 * np.maximum(d[:, 2:3], 0)), e / np.linalg.norm(e, axis=1, keepdims=True)


def comprido():
    base = couro(0.017, -0.004)
    ms = []
    # Cortina nas costas e atrás das orelhas, com ondas leves.
    for i, g in enumerate(np.linspace(-108, 108, 13)):
        a = np.radians(g)
        s, c = np.sin(a), np.cos(a)
        w = 0.008 * np.sin(i * 2.1)
        fim = 1.395 + 0.030 * abs(np.sin(i * 1.7)) + 0.05 * (abs(g) / 108) ** 2
        ms.append(tubo([(0.112 * s, 0.014 + 0.118 * c, 1.790), (0.147 * s, 0.018 + 0.140 * c, 1.70), (0.149 * s + w, 0.024 + 0.138 * c, 1.60),
                        (0.138 * s - w, 0.040 + 0.132 * c, 1.50), (0.122 * s + w, 0.048 + 0.130 * c, fim)], [0.026, 0.028, 0.028, 0.025, 0.007], k=0.01))
    # Risca de lado e duas mechas que emolduram o rosto.
    for s, l in ((1, 1.0), (-1, 1.0)):
        ms.append(tubo([(0.020 * s + 0.022, -0.070, 1.850), (0.070 * s + 0.006, -0.124, 1.822), (0.112 * s, -0.100, 1.762), (0.138 * s, -0.052, 1.690),
                        (0.142 * s, -0.030, 1.600), (0.132 * s, -0.040, 1.505)], [0.022, 0.024, 0.023, 0.021, 0.019, 0.005], k=0.012))
        ms.append(tubo([(0.022 + 0.010 * s, 0.010, 1.862), (0.070 * s + 0.010, -0.050, 1.846), (0.120 * s, -0.040, 1.775), (0.142 * s, 0.000, 1.690)], [0.022, 0.027, 0.025, 0.018], k=0.012))
    f = uniao(base, *ms, k=0.012)
    return onda(f, lambda P: 0.0014 * np.sin(np.arctan2(P[:, 0], P[:, 1]) * 34))


def moicano():
    base = couro(0.0025, 0.004)
    ms = []
    for i, g in enumerate(np.linspace(-66, 122, 10)):
        a = np.radians(g)
        d = v(0, np.sin(a), np.cos(a))
        p = v(0, 0.014, 1.728) + d * v(0, 0.126, 0.112)
        alt = 0.118 * (0.55 + 0.45 * np.cos(np.radians(g - 8)))
        ponta = p + d * alt + v(0, 0.034, 0.002)
        x = 0.005 * (-1) ** i
        ms.append(tubo([tuple(p), tuple(p + d * alt * 0.55 + v(x, 0.006, 0)), tuple(ponta + v(x, 0, 0))], [0.034, 0.029, 0.004], k=0.012))
    f = uniao(base, uniao(*ms, k=0.016), k=0.012)
    return onda(f, lambda P: 0.0016 * np.sin(np.arctan2(P[:, 1] - 0.014, P[:, 2] - 1.72) * 60) * np.clip((np.hypot(P[:, 1] - 0.014, P[:, 2] - 1.728) - 0.14) / 0.02, 0, 1))


def sob_chapeu(f):
    """Versão do cabelo achatada dentro do chapéu (acima da linha da aba)."""
    c = cranio()

    def g(P):
        # Atrás a aba do capacete desce mais, então o cabelo só solta abaixo dela.
        solta = 1.712 - 0.052 * np.clip((P[:, 1] + 0.05) / 0.08, 0, 1)
        lim = 0.0075 + 0.12 * np.clip((solta - P[:, 2]) / 0.085, 0, 1) ** 1.2
        return np.maximum(f(P), c(P) - lim)
    return g


# --- Chapéus --------------------------------------------------------------------

def _aba_plano(z0, incl):
    """> 0 abaixo da borda do chapéu; `incl` sobe atrás."""
    return lambda P: z0 + incl * (P[:, 1] + 0.12) - P[:, 2]


def bone_copa():
    c = cranio()
    alto = elipsoide((0, -0.030, 1.812), (0.118, 0.106, 0.072))
    f = uniao(lambda P: c(P) - 0.0185, alto, k=0.03)
    f = inter(f, _aba_plano(1.760, -0.10), k=0.006)
    # Costura dos gomos.
    f = onda(f, lambda P: 0.0018 * np.exp(-(np.sin(np.arctan2(P[:, 0], P[:, 1] - 0.01) * 3) / 0.10) ** 2))
    return uniao(f, elipsoide((0, 0.004, 1.876), (0.013, 0.013, 0.008)), k=0.004)


def bone_aba():
    def f(P):
        # Aba curva: arqueada de lado e levemente caída na frente.
        zc = 1.763 - 2.6 * P[:, 0] ** 2 - 0.22 * (-P[:, 1] - 0.13)
        esp = np.abs(P[:, 2] - zc) - 0.0035
        r = np.hypot(P[:, 0] / 0.108, (P[:, 1] + 0.118) / 0.128) - 1
        d2 = np.maximum(r * 0.105, P[:, 1] + 0.085)
        return (np.hypot(np.maximum(esp, 0), np.maximum(d2, 0)) + np.minimum(np.maximum(esp, d2), 0) - 0.003) * 0.8
    return f


def capacete_casco():
    c = cranio()
    f = uniao(lambda P: c(P) - 0.034, elipsoide((0, 0.012, 1.765), (0.166, 0.178, 0.142)), k=0.03)
    # Abertura do rosto, laterais descem até cobrir metade da orelha.
    borda = lambda P: 1.766 - 0.075 * np.clip((P[:, 1] + 0.105) / 0.075, 0, 1) ** 1.3 - 0.018 * np.clip((P[:, 1] - 0.05) / 0.08, 0, 1) - P[:, 2]
    f = inter(f, borda, k=0.010)
    # Três nervuras do casco.
    f = onda(f, lambda P: -0.0065 * sum(np.exp(-((P[:, 0] - x) / 0.0075) ** 2) for x in (-0.058, 0.0, 0.058)) * np.clip((P[:, 2] - 1.80) / 0.03, 0, 1))
    # Friso grosso na borda.
    friso = lambda P: np.hypot(np.maximum(np.abs(borda(P)) * 0.9, 0), c(P) - 0.036) - 0.0075
    return uniao(f, friso, k=0.006)


def capacete_correia():
    m = tubo([(0.146, 0.006, 1.700), (0.134, -0.018, 1.620), (0.098, -0.046, 1.560), (0.050, -0.078, 1.531), (0, -0.090, 1.524)], [0.0072] * 5, k=0.004)
    fecho = caixa((0, -0.092, 1.5235), (0.020, 0.010, 0.0085), 0.004)
    return espelha(uniao(m, fecho, k=0.002))


def palha_chapeu():
    c = cranio()
    copa = uniao(lambda P: c(P) - 0.018, elipsoide((0, 0.008, 1.822), (0.118, 0.124, 0.080)), k=0.03)
    copa = inter(copa, lambda P: 1.768 - P[:, 2], k=0.01)

    def aba(P):
        a = np.arctan2(P[:, 0], -P[:, 1])
        r = np.hypot(P[:, 0], (P[:, 1] - 0.010) / 1.04)
        zc = 1.774 - 0.30 * np.maximum(r - 0.13, 0) + 0.010 * np.sin(a * 3 + 0.8) * np.clip((r - 0.14) / 0.09, 0, 1) + 0.030 * np.clip((r - 0.16) / 0.08, 0, 1) ** 2 * np.sin(a) ** 2
        esp = np.abs(P[:, 2] - zc) - 0.0035
        d2 = r - (0.224 + 0.004 * np.sin(a * 11))
        return (np.hypot(np.maximum(esp, 0), np.maximum(d2, 0)) + np.minimum(np.maximum(esp, d2), 0) - 0.004) * 0.85
    return uniao(copa, aba, k=0.016)


def palha_fita():
    c = cranio()
    copa = uniao(lambda P: c(P) - 0.018, elipsoide((0, 0.008, 1.822), (0.118, 0.124, 0.080)), k=0.03)
    return lambda P: np.maximum(copa(P) - 0.0055, np.abs(P[:, 2] - 1.800) - 0.017)


def cone_transito():
    # Baixo de propósito: um cone de altura real atravessa o teto dos carros.
    corpo = lambda P: (np.hypot(P[:, 0], P[:, 1] - 0.012) - (0.150 - 0.54 * (P[:, 2] - 1.765))) * 0.85
    f = lambda P: np.maximum(np.maximum(corpo(P), 1.765 - P[:, 2]), P[:, 2] - 1.990)
    base = caixa((0, 0.012, 1.763), (0.196, 0.196, 0.011), 0.006)
    return uniao(f, base, k=0.010)


# --- Rosto ----------------------------------------------------------------------

def _aro(raio, r, esc=(1, 1, 1)):
    return toro((OLHO[0] + 0.001, -0.1445, OLHO[2] - 0.001), raio, r, rot(90, 0, 0) @ rot(0, -9, 0) if False else rot(90, 0, 9), esc)


def _hastes(z=1.692, r=0.0042):
    return tubo([(0.0945, -0.1330, z), (0.1190, -0.110, z + 0.001), (0.1385, -0.045, z + 0.002), (0.1430, 0.020, z + 0.002), (0.138, 0.045, z - 0.012)], [r, r, r, r, r], k=0.002)


def oculos():
    aro = _aro(0.0435, 0.0048, (1.02, 1.0, 1))
    ponte = tubo([(0.0, -0.1520, 1.6930), (0.0075, -0.1500, 1.690)], [0.0042, 0.0042])
    return espelha(uniao(aro, ponte, _hastes(), k=0.004))


def oculos_escuros():
    R = rot(0, 0, 9)
    lente = caixa((OLHO[0] + 0.004, -0.1450, OLHO[2] - 0.001), (0.0455, 0.0060, 0.0330), 0.0055, R @ rot(0, 5, 0))
    corte = elipsoide((OLHO[0] + 0.004, -0.1450, OLHO[2] + 0.010), (0.052, 0.03, 0.047))
    lente = inter(lente, corte, k=0.010)
    ponte = cone((0.0, -0.1500, 1.6990), (0.018, -0.1480, 1.700), 0.0055, 0.0055)
    return espelha(uniao(lente, ponte, _hastes(1.700, 0.0055), k=0.004))


def _mascara(P, mx, mz):
    """Retângulo arredondado visto de frente, com recorte do nariz. < 0 dentro."""
    x, z = np.abs(P[:, 0]), P[:, 2] - 1.6860
    qx, qz = x - (mx - 0.022), np.abs(z) - (mz - 0.022)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - 0.022
    nariz = 0.030 - np.hypot(x * 1.15, z + mz + 0.008)
    return -smin(-d, -nariz, 0.012)


def _frente(P):
    return -0.1660 + 2.7 * P[:, 0] ** 2


def protecao_armacao():
    c = cranio()

    def f(P):
        fora = np.maximum(_mascara(P, 0.112, 0.0530), _frente(P) - P[:, 1])
        fora = np.maximum(fora, P[:, 1] + 0.055)
        dentro = _mascara(P, 0.098, 0.0400)
        aro = -smin(-fora, dentro, 0.006)
        tira = np.maximum(np.abs(c(P) - 0.0195) - 0.004, np.abs(P[:, 2] - 1.690 - 0.05 * P[:, 1]) - 0.0145)
        tira = np.maximum(tira, -(P[:, 1] + 0.075))
        return smin(aro * 0.85, tira, 0.006)
    return f
