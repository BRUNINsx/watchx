"""Peças de pele: cabeça, braços, mãos e pernas."""
import numpy as np

import detalhes as dt
import formas_cabeca as fk
import formas_corpo as fc
import sdf
from assar import detalha
from atlas import REG
from fabrica import CINZA, PRETO, fina, pano
from peca import FIXA, SEL_BOCA, TINTA_A, junta
from pesos import S


def pele_cabeca():
    f = fc.cabeca()
    p = fina("cabeca", f, (-0.18, -0.2, 1.36), (0.18, 0.18, 1.88), 0.0033, 2900, tipo="cabeca", sim=True,
             peso=lambda P: 0.25 + 0.75 * ((P[:, 1] < -0.03) & (P[:, 2] > 1.535) & (P[:, 2] < 1.76) | (np.abs(P[:, 0]) > 0.122)))
    # A pele escurece e esquenta nas dobras; ponta do nariz e orelha brilham um pouco mais.
    brilho = lambda P, n: 1.0 - 0.18 * np.exp(-((P[:, 2] - 1.642) / 0.03) ** 2 - (P[:, 0] / 0.025) ** 2) - 0.10 * (P[:, 2] > 1.74)
    p = detalha(p, "pele_cabeca", f, fc.cabeca_detalhe(), rug=brilho, sim=True, ao=0.38, eps=5e-4)
    p.pinta((1, 1, 1), TINTA_A, 0.0)
    P = p.V
    ax = np.abs(P[:, 0])
    g = lambda x, z, sx, sz: np.exp(-(((ax - x) / sx) ** 2 + ((P[:, 2] - z) / sz) ** 2))
    p.tinge((1.0, 0.80, 0.77), 0.42 * g(0.074, 1.624, 0.027, 0.021) * (P[:, 1] < -0.02))
    p.tinge((1.0, 0.82, 0.78), 0.45 * np.exp(-((P[:, 0] / 0.020) ** 2 + ((P[:, 1] + 0.166) / 0.020) ** 2 + ((P[:, 2] - 1.640) / 0.020) ** 2)))
    p.tinge((1.0, 0.82, 0.78), 0.35 * S(0.128, 0.150, ax))
    p.tinge((0.90, 0.80, 0.80), 0.35 * g(0.048, 1.683, 0.034, 0.034) * (P[:, 1] < -0.06))     # volta do olho
    p.tinge((0.70, 0.63, 0.62), S(0.0, 0.030, -fk.nuca_abaixo(P)) * (ax < 0.134))      # raiz do cabelo raspado
    x0, y0, x1, y1 = REG["boca_0"]
    p.UV[:] = (x0 + 0.03 * (x1 - x0), y0 + 0.04 * (y1 - y0))
    c, n = p.centro_faces(), p.N.mean(1)
    zf = p.V[p.T][:, :, 2]
    frente = (n[:, 1] < -0.1) & (np.abs(p.V[p.T][:, :, 0]).max(1) < 0.0735) & (zf.max(1) < 1.629) & (zf.min(1) > 1.531)
    p.projeta_uv(REG["boca_0"], 0.5 + P[:, 0] / 0.147, (P[:, 2] - 1.531) / 0.098, frente)
    p.uv2[:, 1] = SEL_BOCA
    return p.pesa()


def _tinta_mao(p):
    x = np.abs(p.V[:, 0])
    q = p.V * [1, 1, 1]
    q[:, 0] = x
    nos = np.min([np.linalg.norm(q - np.array(k), axis=1) for k in ((0.853, 0.029, 1.455), (0.858, 0.056, 1.456), (0.854, 0.083, 1.455), (0.844, 0.109, 1.453))], 0)
    p.tinge((1.0, 0.84, 0.80), 0.7 * np.exp(-(nos / 0.014) ** 2))
    p.tinge((1.0, 0.86, 0.82), 0.6 * S(0.925, 0.965, x))
    p.tinge((1.10, 0.96, 0.92), 0.5 * S(0.74, 0.78, x) * S(1.428, 1.420, p.V[:, 2]))           # palma mais clara
    p.uv2[:, 0] = np.where(x > 0.70, 0.35, 0.8)
    return p


def _relogio():
    """Relógio de pulso do voluntário, no braço esquerdo, com mostrador do lado de fora da mão."""
    x = 0.6930
    tira = sdf.membro(0, [(x - 0.010, 0.0655, 1.4408, 0.0372), (x + 0.010, 0.0655, 1.4408, 0.0366)])
    f = lambda P: np.maximum(np.maximum(tira(P), np.abs(P[:, 0] - x) - 0.0100), -(tira(P) + 0.0050))
    t = fina("tira", f, (0.665, 0.02, 1.39), (0.722, 0.115, 1.49), 0.0030, 120, tipo="corpo").pinta(PRETO, FIXA, 0.5)
    caixa = sdf.elipsoide((x, 0.0655, 1.4790), (0.0185, 0.0185, 0.0062))
    m = fina("caixa", sdf.uniao(caixa, sdf.cone((x, 0.0655, 1.474), (x, 0.0655, 1.480), 0.0150, 0.0150)), (0.665, 0.04, 1.455), (0.722, 0.092, 1.50), 0.0030, 110, tipo="corpo")
    m.pinta(CINZA, FIXA, 0.5)
    topo = (m.V[:, 2] > 1.4850) & (np.hypot(m.V[:, 0] - x, m.V[:, 1] - 0.0655) < 0.0145)
    m.cor[topo, :3] = (0.62, 0.95, 0.80)
    return junta(t, m).pesa(suave=0)


def pele_bracos():
    f = fc.braco()
    p = fina("bracos", f, (0.20, -0.08, 1.32), (1.02, 0.16, 1.52), 0.0027, 1050, peso=lambda P: np.clip((P[:, 0] - 0.70) / 0.1, 0, 1))
    p = detalha(p, "pele_bracos", f, fc.mao_detalhe(f), lum=fc.mao_claridade, ao=0.6, eps=5e-4)
    p = _tinta_mao(p.pinta((1, 1, 1), TINTA_A, 0.8))
    p.tinge((1.0, 0.86, 0.82), 0.5 * np.exp(-((p.V[:, 0] - 0.466) / 0.03) ** 2) * (p.V[:, 1] > 0.08))
    p.pesa()
    return junta(p, p.espelhada(), _relogio())


def pele_maos():
    f = fc.braco()
    p = fina("maos", f, (0.690, -0.08, 1.32), (1.02, 0.16, 1.52), 0.0027, 820)
    p = detalha(p, "pele_maos", f, fc.mao_detalhe(f), lum=fc.mao_claridade, ao=0.6, eps=5e-4)
    p = _tinta_mao(p.pinta((1, 1, 1), TINTA_A, 0.8)).pesa()
    return junta(p, p.espelhada())


def pele_pernas():
    f = fc.perna()
    p = pano("pernas", f, (0.0, -0.12, 0.06), (0.2, 0.14, 0.72), 300, [], tipo="calca", h=0.006, sim=False)

    dobras = [[(0.089 - l, -0.050, z + 0.006), (0.089, -0.062, z), (0.089 + l, -0.050, z + 0.006)] for z, l in ((0.561, 0.024), (0.508, 0.020))]
    fd = lambda P: f(P) + sum(dt.sulco(dt.poli(P, d)[0], 0.004, 0.0012) for d in dobras)
    p = detalha(p, "pele_pernas", f, fd, ao=0.5)
    p.pinta((1, 1, 1), TINTA_A, 0.8)
    p.tinge((1.0, 0.84, 0.80), 0.3 * np.exp(-(((p.V[:, 2] - 0.532) / 0.035) ** 2)) * (p.V[:, 1] < -0.02))
    p.pesa()
    return junta(p, p.espelhada())
