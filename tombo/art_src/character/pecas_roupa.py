"""Peças de roupa e calçado."""
import numpy as np

import detalhes as dt
import formas_roupa as fr
import sdf
from assar import detalha
from atlas import REG
from fabrica import BRANCO_C, PRETO, fina, pano
from peca import FIXA, TINTA_A, TINTA_B, junta
from pesos import S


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


# --- Parte de cima ----------------------------------------------------------------

def _mangas(x):
    return [((s * x, 0, 0), (s, 0, 0), lambda c, s=s: c[0] * s > x - 0.06) for s in (1, -1)]


def camiseta():
    f = fr.camiseta()
    p = pano("camiseta", f, (-0.44, -0.2, 0.80), (0.44, 0.24, 1.56), 680,
             _mangas(0.375) + [((0, 0, 0.866), (0, 0, -1), lambda c: c[2] < 0.93)])
    p.pinta((1, 1, 1), TINTA_A)
    frente_costas(p, "camiseta_f", "camiseta_c")
    g = fina("gola", fr.gola_camiseta(), (-0.1, -0.08, 1.44), (0.1, 0.12, 1.54), 0.004, 130, tipo="pano").pinta((0.70, 0.70, 0.74), TINTA_A)
    return junta(p.pesa(), g.pesa())


def moletom():
    f = fr.moletom()
    p = pano("moletom", f, (-0.78, -0.24, 0.80), (0.78, 0.26, 1.60), 1080,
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
    p = pano("colete", f, (-0.26, -0.22, 0.84), (0.26, 0.24, 1.56), 610, ar + [((0, 0, 0.900), (0, 0, -1), lambda c: c[2] < 0.95)], esp=0.010, tipo="colete")
    p.pinta((1, 1, 1), TINTA_A)
    frente_costas(p, "colete_f", "colete_c")
    p.pesa()
    fm = fr.manga_de_baixo()
    m = pano("manga", fm, (0.0, -0.05, 1.32), (0.44, 0.2, 1.55), 120, _mangas(0.375)[:1], sim=False)
    m.pinta((0.97, 0.96, 0.94), FIXA).pesa()
    return junta(p, m, m.espelhada())


# --- Parte de baixo ----------------------------------------------------------------

def calca():
    f = fr.calca()
    p = pano("calca", f, (-0.25, -0.2, 0.03), (0.25, 0.22, 0.99), 750, [((0, 0, 0.072), (0, 0, -1), lambda c: c[2] < 0.12)], tipo="calca", fundo=0.02)
    p.pinta((1, 1, 1), TINTA_A)
    p.tinge((0.72, 0.72, 0.78), S(0.098, 0.090, p.V[:, 2]) * 0.6)
    c, n = p.centro_faces(), p.N.mean(1)
    zf = p.V[p.T][:, :, 2]
    p.projeta_uv(REG["jeans"], 0.5 - p.V[:, 0] / 0.36, (p.V[:, 2] - 0.74) / 0.26, (n[:, 1] > 0.12) & (zf.min(1) > 0.74) & (zf.max(1) < 1.0))
    return p.pesa()


def bermuda():
    f = fr.bermuda()
    p = pano("bermuda", f, (-0.26, -0.2, 0.52), (0.26, 0.22, 0.99), 510, [((0, 0, 0.572), (0, 0, -1), lambda c: c[2] < 0.62)], tipo="calca")
    p.pinta((1, 1, 1), TINTA_A)
    p.tinge((0.76, 0.76, 0.8), S(0.604, 0.598, p.V[:, 2]) * 0.8)
    return p.pesa()


# --- Calçados -----------------------------------------------------------------------

def tenis():
    lo, hi = (0.0, -0.27, -0.01), (0.18, 0.14, 0.20)
    sola = fina("sola", fr.tenis_sola(), lo, (0.18, 0.14, 0.06), 0.0045, 130, tipo="calcado").pinta(BRANCO_C, FIXA, 0.2)
    sola.tinge((0.55, 0.55, 0.6), S(0.010, 0.004, sola.V[:, 2]))
    cab = fina("cabedal", fr.tenis_cabedal(), (0.0, -0.27, 0.012), hi, 0.0036, 270, tipo="calcado").pinta((1, 1, 1), TINTA_A, 0.2)
    c, n = cab.centro_faces(), cab.N.mean(1)
    yf = cab.V[cab.T][:, :, 1]
    lat = (np.abs(n[:, 0]) > 0.35) & (yf.min(1) > -0.125) & (yf.max(1) < 0.10)
    cab.projeta_uv(REG["tenis"], (cab.V[:, 1] + 0.125) / 0.225, (cab.V[:, 2] - 0.02) / 0.097, lat)
    meia = fina("meia", fr.meia(), (0.02, -0.05, 0.075), (0.16, 0.12, 0.165), 0.005, 90, tipo="calcado").pinta(BRANCO_C, FIXA, 0.3)
    lac = fina("laco", fr.cadarco(), (0.03, -0.14, 0.05), (0.15, 0.0, 0.15), 0.0026, 80, tipo="calcado").pinta(BRANCO_C, FIXA, 0.2)
    p = junta(*[q.pesa(suave=1) for q in (sola, cab, meia, lac)])
    return junta(p, p.espelhada())


def bota():
    sola = fina("bsola", fr.bota_sola(), (0.0, -0.27, -0.015), (0.18, 0.14, 0.07), 0.0045, 150, tipo="calcado").pinta(PRETO, FIXA, 0.2)
    cab = fina("bcab", fr.bota_cabedal(), (0.0, -0.27, 0.014), (0.18, 0.14, 0.29), 0.0040, 310, tipo="calcado").pinta((1, 1, 1), TINTA_A, 0.2)
    lac = fina("blaco", fr.bota_cadarco(), (0.03, -0.14, 0.05), (0.15, 0.02, 0.26), 0.0028, 90, tipo="calcado").pinta((0.93, 0.78, 0.36), FIXA, 0.2)
    p = junta(*[q.pesa(suave=1) for q in (sola, cab, lac)])
    return junta(p, p.espelhada())


