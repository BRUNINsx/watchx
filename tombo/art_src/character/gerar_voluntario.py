"""Monta o voluntário e todas as peças e grava assets/characters/voluntario.glb.
/opt/blender-venv/bin/python -I gerar_voluntario.py [--so=peca1,peca2]   (as outras vêm do cache)
"""
import os
import pickle
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import comum  # noqa: E402
import peca as pc  # noqa: E402
import sdf  # noqa: E402
import formas_corpo as fc  # noqa: E402
import formas_roupa as fr  # noqa: E402
import formas_cabeca as fk  # noqa: E402
import glb  # noqa: E402
import rosto  # noqa: E402
from atlas import REG  # noqa: E402
from pesos import S  # noqa: E402
from peca import FIXA, TINTA_A, TINTA_B, SEL_BOCA, Peca, abre, junta  # noqa: E402

pc.OSSOS[:] = glb.ossos_da_pele()
BRANCO_C, PRETO, CINZA = (0.96, 0.95, 0.92), (0.085, 0.09, 0.11), (0.55, 0.57, 0.62)
AMARELO, VERMELHO = (1.0, 0.76, 0.10), (0.90, 0.24, 0.19)
tudo = lambda P: np.ones(len(P), bool) if np.ndim(P) > 1 else True


def fina(nome, f, lo, hi, h, tris, cortes=(), tipo="corpo", peso=None, sim=False, **kw):
    """Peça por colapso; com sim=True modela o corpo inteiro e espelha a metade esquerda."""
    ob = comum.de_sdf_fino(nome, f, lo, hi, h, tris, peso=peso)
    if sim:
        comum.simetriza(ob)
    p = abre(ob, f, cortes, tipo=tipo, **kw)
    comum.bpy.data.objects.remove(ob)
    return p


def pano(nome, f, lo, hi, quads, cortes, tipo="pano", h=0.007, sim=True, **kw):
    """Peça por quads regulares: deforma limpo."""
    ob = comum.de_sdf(nome, f, lo, hi, h, quads)
    if sim:
        comum.simetriza(ob)
        comum.projeta(ob, f, 1, 0)
    p = abre(ob, f, cortes, tipo=tipo, **kw)
    comum.bpy.data.objects.remove(ob)
    return p


def frente_costas(p, reg_f, reg_c, larg=0.56, z0=0.90, z1=1.53):
    """Estampa: projeção plana na frente e nas costas do tronco."""
    c, n = p.centro_faces(), p.N.mean(1)
    dentro = (np.abs(p.V[p.T][:, :, 0]).max(1) < larg / 2) & (c[:, 2] > z0) & (c[:, 2] < z1)
    v = (p.V[:, 2] - z0) / (z1 - z0)
    if reg_f:
        p.projeta_uv(REG[reg_f], 0.5 + p.V[:, 0] / larg, v, dentro & (n[:, 1] < -0.15))
    if reg_c:
        p.projeta_uv(REG[reg_c], 0.5 - p.V[:, 0] / larg, v, dentro & (n[:, 1] > 0.15))
    return p


# --- Pele -----------------------------------------------------------------------

def pele_cabeca():
    f = fc.cabeca()
    p = fina("cabeca", f, (-0.18, -0.2, 1.405), (0.18, 0.18, 1.88), 0.0038, 1750, tipo="cabeca", sim=True,
             peso=lambda P: 1.0 * ((P[:, 1] < -0.03) & (P[:, 2] > 1.53) | (np.abs(P[:, 0]) > 0.122)))
    p.pinta((1, 1, 1), TINTA_A, 0.0)
    P = p.V
    ax = np.abs(P[:, 0])
    p.tinge((1.0, 0.74, 0.72), 0.58 * np.exp(-(((ax - 0.080) / 0.026) ** 2 + ((P[:, 2] - 1.622) / 0.020) ** 2)) * (P[:, 1] < -0.02))
    p.tinge((1.0, 0.80, 0.77), 0.8 * np.exp(-((P[:, 0] / 0.022) ** 2 + ((P[:, 1] + 0.170) / 0.022) ** 2 + ((P[:, 2] - 1.638) / 0.022) ** 2)))
    p.tinge((1.0, 0.82, 0.78), 0.4 * S(0.128, 0.150, ax))
    # Boca: faces da frente recebem a célula do atlas; o resto usa o branco da mesma célula.
    x0, y0, x1, y1 = REG["boca_0"]
    p.UV[:] = (x0 + 0.03 * (x1 - x0), y0 + 0.04 * (y1 - y0))
    c, n = p.centro_faces(), p.N.mean(1)
    zf = p.V[p.T][:, :, 2]
    frente = (n[:, 1] < -0.1) & (np.abs(c[:, 0]) < 0.10) & (zf.max(1) < 1.655) & (zf.min(1) > 1.50)
    p.projeta_uv(REG["boca_0"], 0.5 + P[:, 0] / 0.147, (P[:, 2] - 1.531) / 0.098, frente)
    p.uv2[:, 1] = SEL_BOCA
    return p.pesa()


def _tinta_mao(p):
    x = np.abs(p.V[:, 0])
    ded = np.min([np.linalg.norm((p.V - [0, 0, 0]) * [1, 1, 1] - np.array(q) * np.where(p.V[:, :1] < 0, -1, 1) ** np.array([1, 0, 0]), axis=1) for q in
                  ((0.853, 0.029, 1.455), (0.858, 0.056, 1.456), (0.854, 0.083, 1.455), (0.844, 0.109, 1.453))], 0)
    p.tinge((1.0, 0.84, 0.80), 0.7 * np.exp(-(ded / 0.014) ** 2))
    p.tinge((1.0, 0.86, 0.82), 0.6 * S(0.925, 0.965, x))
    p.uv2[:, 0] = np.where(x > 0.70, 0.35, 0.8)
    return p


def pele_bracos():
    f = fc.braco()
    p = fina("bracos", f, (0.20, -0.08, 1.32), (1.02, 0.16, 1.52), 0.0028, 930, tipo="corpo",
             peso=lambda P: np.clip((P[:, 0] - 0.70) / 0.1, 0, 1), cortes=())
    p = _tinta_mao(p.pinta((1, 1, 1), TINTA_A, 0.8))
    p.tinge((1.0, 0.86, 0.82), 0.5 * np.exp(-((p.V[:, 0] - 0.466) / 0.03) ** 2) * (p.V[:, 1] > 0.08))
    p.pesa()
    return junta(p, p.espelhada())


def pele_maos():
    f = fc.braco()
    p = fina("maos", f, (0.690, -0.08, 1.32), (1.02, 0.16, 1.52), 0.0028, 800, tipo="corpo")
    p = _tinta_mao(p.pinta((1, 1, 1), TINTA_A, 0.8)).pesa()
    return junta(p, p.espelhada())


def pele_pernas():
    f = fc.perna()
    ob = comum.de_sdf("pernas", f, (0.0, -0.12, 0.06), (0.2, 0.14, 0.72), 0.006, 230)
    p = abre(ob, f, [], tipo="calca").pinta((1, 1, 1), TINTA_A, 0.8)
    p.tinge((1.0, 0.84, 0.80), 0.7 * np.exp(-(((p.V[:, 2] - 0.532) / 0.035) ** 2)) * (p.V[:, 1] < -0.02))
    p.pesa()
    return junta(p, p.espelhada())


# --- Parte de cima ----------------------------------------------------------------

def _mangas(x):
    return [((s * x, 0, 0), (s, 0, 0), lambda c, s=s: c[0] * s > x - 0.06) for s in (1, -1)]


def camiseta():
    f = fr.camiseta()
    p = pano("camiseta", f, (-0.44, -0.2, 0.80), (0.44, 0.24, 1.56), 790,
             _mangas(0.375) + [((0, 0, 0.866), (0, 0, -1), lambda c: c[2] < 0.93)])
    p.pinta((1, 1, 1), TINTA_A)
    frente_costas(p, "camiseta_f", "camiseta_c")
    g = fina("gola", fr.gola_camiseta(), (-0.1, -0.08, 1.44), (0.1, 0.12, 1.54), 0.004, 190, tipo="pano").pinta((0.70, 0.70, 0.74), TINTA_A)
    return junta(p.pesa(), g.pesa())


def moletom():
    f = fr.moletom()
    p = pano("moletom", f, (-0.78, -0.24, 0.80), (0.78, 0.26, 1.60), 1180,
             _mangas(0.735) + [((0, 0, 0.868), (0, 0, -1), lambda c: c[2] < 0.92)])
    p.pinta((1, 1, 1), TINTA_A)
    ax = np.abs(p.V[:, 0])
    p.tinge((0.74, 0.74, 0.78), np.maximum(S(0.692, 0.700, ax), S(0.905, 0.897, p.V[:, 2])))
    frente_costas(p, "moletom_f", None)
    p.pesa()
    # Cordões do capuz.
    cor = sdf.tubo([(0.034, -0.096, 1.468), (0.040, -0.117, 1.425), (0.041, -0.1265, 1.385)], [0.0044, 0.0044, 0.0044])
    cor = sdf.uniao(cor, sdf.cone((0.041, -0.1270, 1.386), (0.041, -0.1285, 1.368), 0.0066, 0.0066))
    c = fina("cordao", cor, (0.02, -0.15, 1.34), (0.06, -0.07, 1.49), 0.0028, 60, tipo="pano").pinta(BRANCO_C, FIXA).pesa(suave=0)
    return junta(p, c, c.espelhada())


def colete():
    f = fr.colete()
    ar = [((s * 0.158, 0, 1.46), (s, 0, 0.26), lambda c, s=s: c[0] * s > 0.09 and c[2] > 1.25) for s in (1, -1)]
    p = pano("colete", f, (-0.26, -0.22, 0.84), (0.26, 0.24, 1.56), 640, ar + [((0, 0, 0.900), (0, 0, -1), lambda c: c[2] < 0.95)], esp=0.010, tipo="colete")
    p.pinta((1, 1, 1), TINTA_A)
    frente_costas(p, "colete_f", "colete_c")
    p.pesa()
    fm = fr.manga_de_baixo()
    m = pano("manga", fm, (0.0, -0.05, 1.32), (0.44, 0.2, 1.55), 150, _mangas(0.375)[:1], sim=False)
    m.pinta((0.97, 0.96, 0.94), FIXA).pesa()
    return junta(p, m, m.espelhada())


# --- Parte de baixo ----------------------------------------------------------------

def calca():
    f = fr.calca()
    p = pano("calca", f, (-0.25, -0.2, 0.03), (0.25, 0.22, 0.99), 880, [((0, 0, 0.072), (0, 0, -1), lambda c: c[2] < 0.12)], tipo="calca", fundo=0.02)
    p.pinta((1, 1, 1), TINTA_A)
    p.tinge((0.72, 0.72, 0.78), S(0.098, 0.090, p.V[:, 2]) * 0.6)
    c, n = p.centro_faces(), p.N.mean(1)
    zf = p.V[p.T][:, :, 2]
    p.projeta_uv(REG["jeans"], 0.5 - p.V[:, 0] / 0.36, (p.V[:, 2] - 0.74) / 0.26, (n[:, 1] > 0.12) & (zf.min(1) > 0.74) & (zf.max(1) < 1.0))
    return p.pesa()


def bermuda():
    f = fr.bermuda()
    p = pano("bermuda", f, (-0.26, -0.2, 0.52), (0.26, 0.22, 0.99), 640, [((0, 0, 0.572), (0, 0, -1), lambda c: c[2] < 0.62)], tipo="calca")
    p.pinta((1, 1, 1), TINTA_A)
    p.tinge((0.76, 0.76, 0.8), S(0.604, 0.598, p.V[:, 2]) * 0.8)
    return p.pesa()


# --- Calçados -----------------------------------------------------------------------

def tenis():
    lo, hi = (0.0, -0.27, -0.01), (0.18, 0.14, 0.20)
    sola = fina("sola", fr.tenis_sola(), lo, (0.18, 0.14, 0.06), 0.0045, 130, tipo="calcado").pinta(BRANCO_C, FIXA, 0.2)
    sola.tinge((0.55, 0.55, 0.6), S(0.010, 0.004, sola.V[:, 2]))
    cab = fina("cabedal", fr.tenis_cabedal(), (0.0, -0.27, 0.012), hi, 0.0036, 330, tipo="calcado").pinta((1, 1, 1), TINTA_A, 0.2)
    c, n = cab.centro_faces(), cab.N.mean(1)
    yf = cab.V[cab.T][:, :, 1]
    lat = (np.abs(n[:, 0]) > 0.35) & (yf.min(1) > -0.125) & (yf.max(1) < 0.10)
    cab.projeta_uv(REG["tenis"], (cab.V[:, 1] + 0.125) / 0.225, (cab.V[:, 2] - 0.02) / 0.097, lat)
    meia = fina("meia", fr.meia(), (0.02, -0.05, 0.075), (0.16, 0.12, 0.165), 0.005, 90, tipo="calcado").pinta(BRANCO_C, FIXA, 0.3)
    lac = fina("laco", fr.cadarco(), (0.03, -0.14, 0.05), (0.15, 0.0, 0.15), 0.0026, 100, tipo="calcado").pinta(BRANCO_C, FIXA, 0.2)
    p = junta(*[q.pesa(suave=1) for q in (sola, cab, meia, lac)])
    return junta(p, p.espelhada())


def bota():
    sola = fina("bsola", fr.bota_sola(), (0.0, -0.27, -0.015), (0.18, 0.14, 0.07), 0.0045, 150, tipo="calcado").pinta(PRETO, FIXA, 0.2)
    cab = fina("bcab", fr.bota_cabedal(), (0.0, -0.27, 0.014), (0.18, 0.14, 0.29), 0.0040, 430, tipo="calcado").pinta((1, 1, 1), TINTA_A, 0.2)
    lac = fina("blaco", fr.bota_cadarco(), (0.03, -0.14, 0.05), (0.15, 0.02, 0.26), 0.0028, 110, tipo="calcado").pinta((0.93, 0.78, 0.36), FIXA, 0.2)
    p = junta(*[q.pesa(suave=1) for q in (sola, cab, lac)])
    return junta(p, p.espelhada())


# --- Cabeça ---------------------------------------------------------------------------

def _cabelo(f, tris, lo=(-0.24, -0.24, 1.36), hi=(0.24, 0.26, 2.02), h=0.0045, canal=TINTA_A):
    p = fina("cabelo", f, lo, hi, h, tris, tipo="rigido")
    p.pinta((1, 1, 1), canal, 0.0)
    # Raiz mais escura e ponta mais clara dão volume com uma cor só.
    d = fc.cranio()(p.V)
    p.cor[:, :3] *= (0.70 + 0.30 * S(0.004, 0.045, d))[:, None]
    q = 1 - S(1.40, 1.60, p.V[:, 2])
    p.pesa(W={"Head": 1 - q, "neck_01": q * 0.45, "spine_03": q * 0.55}, suave=1)
    return p


def _chapeu(p):
    return p.pesa("rigido", suave=0)


def bone():
    copa = fina("copa", fk.bone_copa(), (-0.2, -0.2, 1.70), (0.2, 0.22, 1.92), 0.005, 420, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0)
    c, n = copa.centro_faces(), copa.N.mean(1)
    copa.projeta_uv(REG["bone"], 0.5 + copa.V[:, 0] / 0.235, (copa.V[:, 2] - 1.735) / 0.17, (n[:, 1] < -0.2) & (c[:, 1] < -0.03) & (np.abs(c[:, 0]) < 0.115))
    aba = fina("aba", fk.bone_aba(), (-0.13, -0.27, 1.69), (0.13, -0.06, 1.80), 0.0030, 170, tipo="rigido").pinta((1, 1, 1), TINTA_B, 0.0)
    return _chapeu(junta(copa, aba))


def capacete():
    casco = fina("casco", fk.capacete_casco(), (-0.22, -0.22, 1.66), (0.22, 0.24, 1.95), 0.005, 620, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0)
    c, n = casco.centro_faces(), casco.N.mean(1)
    casco.projeta_uv(REG["capacete"], 0.5 + (casco.V[:, 1] - 0.02) / 0.19, (casco.V[:, 2] - 1.722) / 0.19, (np.abs(n[:, 0]) > 0.35) & (np.abs(c[:, 0]) > 0.09))
    cor = fina("correia", fk.capacete_correia(), (-0.17, -0.13, 1.50), (0.17, 0.03, 1.72), 0.0036, 130, tipo="rigido").pinta(PRETO, FIXA, 0.0)
    return _chapeu(junta(casco, cor))


def palha():
    ch = fina("palha", fk.palha_chapeu(), (-0.26, -0.26, 1.70), (0.26, 0.28, 1.93), 0.0048, 640, tipo="rigido").pinta((1, 1, 1), FIXA, 0.0)
    P = ch.V
    a = np.arctan2(P[:, 0], -P[:, 1])
    r = np.hypot(P[:, 0], P[:, 1] - 0.01)
    # Trama: ângulo por raio na aba, ângulo por altura na copa; face que cruza as costas fica sem emenda.
    v = np.where(P[:, 2] > 1.80, (P[:, 2] - 1.80) / 0.12, np.clip((0.25 - r) / 0.12, 0, 1))
    u = np.abs(a) / np.pi
    x0, y0, x1, y1 = REG["palha"]
    ch.UV[:] = np.stack([x0 + (0.02 + 0.96 * u) * (x1 - x0), y0 + (0.03 + 0.94 * np.clip(v, 0, 1)) * (y1 - y0)], 1)[ch.T]
    fita = fina("fita", fk.palha_fita(), (-0.2, -0.2, 1.77), (0.2, 0.22, 1.83), 0.005, 130, tipo="rigido").pinta(VERMELHO, FIXA, 0.0)
    return _chapeu(junta(ch, fita))


def cone():
    p = fina("cone", fk.cone_transito(), (-0.21, -0.2, 1.74), (0.21, 0.22, 2.12), 0.0055, 330, tipo="rigido").pinta((1, 1, 1), FIXA, 0.0)
    x0, y0, x1, y1 = REG["cone"]
    v = np.clip((p.V[:, 2] - 1.775) / 0.335, 0.01, 0.99)
    p.UV[:] = np.stack([np.full(len(v), (x0 + x1) / 2), y1 - v * (y1 - y0)], 1)[p.T]
    return _chapeu(p)


def oculos():
    return _chapeu(fina("oculos", fk.oculos(), (-0.16, -0.17, 1.62), (0.16, 0.06, 1.75), 0.0028, 640, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0))


def oculos_escuros():
    return _chapeu(fina("escuros", fk.oculos_escuros(), (-0.16, -0.17, 1.62), (0.16, 0.06, 1.75), 0.0030, 420, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0))


def oculos_protecao():
    ar = fina("protecao", fk.protecao_armacao(), (-0.17, -0.18, 1.61), (0.17, 0.18, 1.76), 0.0032, 720, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0)
    tira = (ar.V[:, 1] > -0.052)
    ar.cor[tira] = (*PRETO, FIXA)
    # Lente: folha curva única, material transparente.
    xs, zs = np.linspace(-0.100, 0.100, 15), np.linspace(1.643, 1.729, 5)
    X, Z = np.meshgrid(xs, zs)
    V = np.stack([X.ravel(), -0.1585 + 2.7 * X.ravel() ** 2, Z.ravel()], 1)
    T = rosto._grade(5, 15)
    m = fk._mascara(V[T].mean(1), 0.106, 0.047) < 0
    N = np.stack([5.4 * V[:, 0], np.full(len(V), -1.0), np.zeros(len(V))], 1)
    N /= np.linalg.norm(N, axis=1, keepdims=True)
    le = Peca(V, T[m], N[T[m]], "rigido").pinta((1, 1, 1), FIXA, 0.0)
    rosto._orienta(le)
    le.sup[:] = 1
    return _chapeu(junta(ar, le))


CABELOS = {"curto": (fk.curto, 1150, 850), "topete": (fk.topete, 1250, 800), "cacheado": (fk.cacheado, 1700, 1000),
           "comprido": (fk.comprido, 1600, 1200), "moicano": (fk.moicano, 1100, 700)}


def cabelo(nome, sob):
    def g():
        f, a, b = CABELOS[nome]
        return _cabelo(fk.sob_chapeu(f()) if sob else f(), b if sob else a)
    return g


PECAS = {
    "pele_cabeca": pele_cabeca, "pele_bracos": pele_bracos, "pele_maos": pele_maos, "pele_pernas": pele_pernas,
    "rosto": rosto.monta_rosto,
    "top_camiseta": camiseta, "top_moletom": moletom, "top_colete": colete,
    "bottom_calca": calca, "bottom_bermuda": bermuda, "shoes_tenis": tenis, "shoes_bota": bota,
    **{"hair_" + n: cabelo(n, False) for n in CABELOS}, **{"hair_" + n + "_chapeu": cabelo(n, True) for n in CABELOS},
    "hat_bone": bone, "hat_capacete": capacete, "hat_palha": palha, "hat_cone": cone,
    "face_oculos": oculos, "face_escuros": oculos_escuros, "face_protecao": oculos_protecao,
}
# Quem faz sombra de contato em quem (além de si mesma).
SOMBRA = {
    "pele_cabeca": ["hair_curto"], "pele_bracos": ["top_camiseta"], "pele_maos": ["top_moletom"], "pele_pernas": ["bottom_bermuda", "shoes_tenis"],
    "top_camiseta": ["pele_cabeca"], "top_moletom": ["pele_cabeca"], "top_colete": ["pele_cabeca"], "bottom_calca": ["top_camiseta"],
    "bottom_bermuda": ["top_camiseta"], "shoes_tenis": ["bottom_bermuda"], "shoes_bota": ["bottom_bermuda"],
}


def aumenta_cabeca(p, esc=1.07, pivo=(0.0, 0.0, 1.535)):
    """Cabeça maior que o natural: cresce em volta da base do crânio, na medida do peso do osso Head."""
    w = p.W[:, pc.OSSOS.index("Head")][:, None]
    p.V = p.V + w * (esc - 1) * (p.V - np.array(pivo))
    p.morfos = {k: d * (1 + w * (esc - 1)) for k, d in p.morfos.items()}


def main():
    so = next((a[5:].split(",") for a in sys.argv if a.startswith("--so=")), None)
    cache = os.environ.get("CACHE", os.path.join(tempfile.gettempdir(), "tombo_personagem"))
    os.makedirs(cache, exist_ok=True)
    comum.limpa_cena()
    prontas, novas = {}, []
    for nome, fn in PECAS.items():
        arq = os.path.join(cache, nome + ".pkl")
        if os.path.exists(arq) and (so is None or not any(nome.startswith(s) for s in so)) and "--tudo" not in sys.argv:
            prontas[nome] = pickle.load(open(arq, "rb"))
            continue
        t = time.time()
        prontas[nome] = fn()
        novas.append((nome, arq))
        print("%-26s %5d tri  %.1fs" % (nome, len(prontas[nome].T), time.time() - t), flush=True)
    for nome, arq in novas:
        if nome != "rosto" and not nome.startswith("face"):
            forca = 0.42 if nome.startswith("pele") else 0.60
            prontas[nome].oclusao([prontas[nome]] + [prontas[s] for s in SOMBRA.get(nome, [])], forca, 0.10)
        pickle.dump(prontas[nome], open(arq, "wb"))
    for p in prontas.values():
        aumenta_cabeca(p)
    dest = os.path.join(comum.PROJETO, "assets/characters/voluntario.glb")
    n = glb.exporta(prontas, dest)
    print("GLB", n, "tri no total,", os.path.getsize(dest) // 1024, "KB")
    veste = lambda *k: sum(len(prontas[x].T) for x in k)
    print("vestido (pior caso):", veste("pele_cabeca", "rosto", "pele_maos", "top_moletom", "bottom_calca", "shoes_bota", "hair_comprido_chapeu", "hat_capacete", "face_protecao"),
          "| básico:", veste("pele_cabeca", "rosto", "pele_bracos", "top_camiseta", "bottom_calca", "shoes_tenis", "hair_curto"))


main()
