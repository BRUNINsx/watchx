"""Peças de roupa e calçado."""
import numpy as np

import costuras as ct
import formas_calcado as fk
import formas_roupa as fr
import sdf
from assar import detalha
from atlas import REG
from fabrica import BRANCO_C, fina, pano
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


def _det(p, nome, f, par, ao=0.36, **kw):
    fd, lum = par
    return detalha(p, nome, f, fd, lum=lum, sim=True, ao=ao, **kw)


def camiseta():
    f = fr.camiseta()
    p = pano("camiseta", f, (-0.44, -0.2, 0.80), (0.44, 0.24, 1.56), 960,
             _mangas(0.375) + [((0, 0, 0.866), (0, 0, -1), lambda c: c[2] < 0.93)])
    p = _det(p, "top_camiseta", f, ct.camiseta(f))
    p.pinta((1, 1, 1), TINTA_A)
    frente_costas(p, "camiseta_f", "camiseta_c")
    g = fina("gola", fr.gola_camiseta(), (-0.1, -0.08, 1.44), (0.1, 0.12, 1.54), 0.004, 190, tipo="pano").pinta((0.70, 0.70, 0.74), TINTA_A)
    return junta(p.pesa(), g.pesa())


def moletom():
    f = fr.moletom()
    p = pano("moletom", f, (-0.78, -0.24, 0.80), (0.78, 0.26, 1.60), 1420,
             _mangas(0.735) + [((0, 0, 0.868), (0, 0, -1), lambda c: c[2] < 0.92)])
    p = _det(p, "top_moletom", f, ct.moletom(f))
    p.pinta((1, 1, 1), TINTA_A)
    ax = np.abs(p.V[:, 0])
    p.tinge((0.80, 0.80, 0.84), np.maximum(S(0.692, 0.700, ax), S(0.905, 0.897, p.V[:, 2])))
    frente_costas(p, "moletom_f", None)
    p.pesa()
    # Cordões do capuz.
    cor = sdf.tubo([(0.034, -0.096, 1.468), (0.040, -0.117, 1.425), (0.041, -0.1265, 1.385)], [0.0044, 0.0044, 0.0044])
    cor = sdf.uniao(cor, sdf.cone((0.041, -0.1270, 1.386), (0.041, -0.1285, 1.368), 0.0066, 0.0066))
    c = fina("cordao", cor, (0.02, -0.15, 1.34), (0.06, -0.07, 1.49), 0.0028, 60, tipo="pano").pinta(BRANCO_C, FIXA).pesa(suave=0)
    return junta(p, c, c.espelhada())


def _corpo_sem_manga(nome, f, barra, quads):
    ar = [((s * 0.158, 0, 1.46), (s, 0, 0.26), lambda c, s=s: c[0] * s > 0.09 and c[2] > 1.25) for s in (1, -1)]
    return pano(nome, f, (-0.26, -0.22, 0.84), (0.26, 0.24, 1.56), quads, ar + [((0, 0, barra), (0, 0, -1), lambda c: c[2] < barra + 0.05)], esp=0.010, tipo="colete")


def colete():
    f = fr.colete()
    p = _det(_corpo_sem_manga("colete", f, 0.900, 760), "top_colete", f, ct.colete(f))
    p.pinta((1, 1, 1), TINTA_A)
    frente_costas(p, "colete_f", "colete_c")
    p.pesa()
    fm = fr.manga_de_baixo()
    m = pano("manga", fm, (0.0, -0.05, 1.32), (0.44, 0.2, 1.55), 210, _mangas(0.375)[:1], sim=False)
    m.pinta((0.97, 0.96, 0.94), FIXA).pesa()
    return junta(p, m, m.espelhada())


def camisa():
    f, g = fr.camisa(), fr.gola_camisa()
    p = pano("camisa", f, (-0.48, -0.2, 0.80), (0.48, 0.24, 1.56), 1000,
             _mangas(0.418) + [((0, 0, 0.862), (0, 0, -1), lambda c: c[2] < 0.93)])
    c = fina("gola2", g, (-0.12, -0.13, 1.38), (0.12, 0.14, 1.55), 0.0036, 420, tipo="pano", sim=True)
    tudo = sdf.uniao(f, g)
    p = _det(junta(p, c), "top_camisa", tudo, ct.camisa(tudo))
    return p.pinta((1, 1, 1), TINTA_A).pesa()


def jaqueta():
    f, fm = fr.jaqueta(), fr.manga_jaqueta()
    p = _corpo_sem_manga("jaqueta", f, 0.892, 820).pinta((1, 1, 1), TINTA_A)
    m = pano("jmanga", fm, (0.0, -0.05, 1.32), (0.78, 0.2, 1.55), 520, _mangas(0.735)[:1], sim=False).pinta(BRANCO_C, FIXA)
    ax = m.V[:, 0]
    m.cor[ax > 0.698] = (1, 1, 1, TINTA_A)
    tudo = sdf.uniao(f, sdf.espelha(fm))
    q = _det(junta(p, m, m.espelhada()), "top_jaqueta", tudo, ct.jaqueta(tudo))
    corpo = np.abs(q.V[:, 0]) < 0.19
    q.pesa("pano")
    # O corpo não segue o braço; a manga segue.
    w = q.W.copy()
    q.pesa("colete")
    do_corpo = _ligados(q, corpo, p)
    q.W = np.where(do_corpo[:, None], q.W, w)
    return q


def _ligados(q, corpo, p):
    """Vértices de `q` que vieram da peça `p` (pela posição)."""
    from scipy.spatial import cKDTree
    d, _ = cKDTree(p.V).query(q.V)
    return d < 2e-4


# --- Parte de baixo ----------------------------------------------------------------

def _baixo(nome, f, par, barra, quads, z0, **kw):
    p = pano(nome, f, (-0.26, -0.2, z0), (0.26, 0.22, 0.99), quads, [((0, 0, barra), (0, 0, -1), lambda c: c[2] < barra + 0.05)], tipo="calca", **kw)
    return _det(p, "bottom_" + nome, f, par).pinta((1, 1, 1), TINTA_A)


def calca():
    f = fr.calca()
    return _baixo("calca", f, ct.calca(f), 0.072, 950, 0.03, fundo=0.02).pesa()


def bermuda():
    f = fr.bermuda()
    return _baixo("bermuda", f, ct.bermuda(f), 0.572, 640, 0.52).pesa()


def cargo():
    f = fr.cargo()
    return _baixo("cargo", f, ct.cargo(f), 0.072, 1250, 0.03, fundo=0.02, h=0.006).pesa()


def calca_moletom():
    f = fr.calca_moletom()
    p = _baixo("moletom", f, ct.calca_moletom(f), 0.098, 950, 0.05, fundo=0.02)
    p.tinge((0.80, 0.80, 0.84), S(0.140, 0.134, p.V[:, 2]))
    return p.pesa()


# --- Calçados -----------------------------------------------------------------------

def _par(nome, partes, campo, par, ao=0.7):
    """Junta as partes do pé esquerdo, assa numa célula só e espelha para o direito."""
    p = detalha(junta(*partes), nome, campo, par[0], lum=par[1], ao=ao, eps=4e-4)
    p.pesa(suave=1)
    return junta(p, p.espelhada())


def _parte(f, lo, hi, h, tris, cor, canal=FIXA):
    return fina("parte", f, lo, hi, h, tris, tipo="calcado").pinta(cor, canal, 0.2)


def tenis():
    sola, cab, meia, lac = fk.tenis_sola(), fk.tenis_cabedal(), fk.meia(), fk.tenis_cadarco()
    s = _parte(sola, (0.0, -0.27, -0.01), (0.18, 0.14, 0.07), 0.0042, 230, BRANCO_C)
    c = _parte(cab, (0.0, -0.27, 0.014), (0.18, 0.14, 0.20), 0.0032, 480, (1, 1, 1), TINTA_A)
    n = c.centro_faces(), c.N.mean(1)
    yf = c.V[c.T][:, :, 1]
    lat = (np.abs(n[1][:, 0]) > 0.35) & (yf.min(1) > -0.125) & (yf.max(1) < 0.10)
    c.projeta_uv(REG["tenis"], (c.V[:, 1] + 0.125) / 0.225, (c.V[:, 2] - 0.02) / 0.097, lat)
    m = _parte(meia, (0.02, -0.05, 0.085), (0.16, 0.12, 0.22), 0.0045, 110, BRANCO_C)
    l = _parte(lac, (0.03, -0.16, 0.05), (0.15, 0.0, 0.16), 0.0022, 330, BRANCO_C)
    resto = sdf.uniao(meia, lac)
    return _par("shoes_tenis", (s, c, m, l), sdf.uniao(sola, cab, resto), fk.tenis_detalhe(cab, sola, resto))


def cano_alto():
    sola, cab, lac = fk.alto_sola(), fk.alto_cabedal(), fk.alto_cadarco()
    s = _parte(sola, (0.0, -0.27, -0.01), (0.18, 0.14, 0.08), 0.0042, 260, BRANCO_C)
    c = _parte(cab, (0.0, -0.27, 0.014), (0.18, 0.14, 0.26), 0.0034, 460, (1, 1, 1), TINTA_A)
    l = _parte(lac, (0.03, -0.16, 0.05), (0.15, 0.0, 0.24), 0.0022, 420, BRANCO_C)
    return _par("shoes_cano_alto", (s, c, l), sdf.uniao(sola, cab, lac), fk.alto_detalhe(cab, sola, lac))


def bota():
    sola, cab, lac = fk.bota_sola(), fk.bota_cabedal(), fk.bota_cadarco()
    s = _parte(sola, (0.0, -0.27, -0.015), (0.18, 0.14, 0.07), 0.0042, 300, (0.13, 0.12, 0.12))
    c = _parte(cab, (0.0, -0.27, 0.014), (0.18, 0.14, 0.31), 0.0036, 500, (1, 1, 1), TINTA_A)
    l = _parte(lac, (0.03, -0.16, 0.05), (0.15, 0.02, 0.27), 0.0024, 400, (0.90, 0.72, 0.30))
    return _par("shoes_bota", (s, c, l), sdf.uniao(sola, cab, lac), fk.bota_detalhe(cab, sola, lac))


def chinelo():
    sola, pe, tira = fk.chinelo_sola(), fk.pe(), fk.tira()
    s = _parte(sola, (0.0, -0.27, -0.01), (0.18, 0.14, 0.05), 0.0040, 200, (0.80, 0.80, 0.84), TINTA_A)
    p = _parte(pe, (0.0, -0.27, 0.0), (0.18, 0.14, 0.19), 0.0028, 620, (1, 1, 1), TINTA_B)
    p.tinge((1.0, 0.84, 0.80), 0.6 * S(-0.165, -0.190, p.V[:, 1]))
    t = _parte(tira, (0.03, -0.20, 0.0), (0.16, 0.0, 0.12), 0.0026, 170, (1, 1, 1), TINTA_A)
    return _par("shoes_chinelo", (s, p, t), sdf.uniao(sola, pe, tira), fk.chinelo_detalhe(pe, sola, tira))
