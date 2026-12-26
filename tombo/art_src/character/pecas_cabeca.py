"""Cabelos, chapéus e acessórios de rosto."""
import numpy as np

import detalhes as dt
import formas_cabeca as fk
import formas_corpo as fc
import rosto
import sdf
from assar import detalha
from atlas import REG
from fabrica import PRETO, VERMELHO, fina
from peca import FIXA, TINTA_A, TINTA_B, Peca, junta
from pesos import S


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
    casco = fina("casco", fk.capacete_casco(), (-0.22, -0.22, 1.66), (0.22, 0.24, 1.95), 0.005, 540, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0)
    c, n = casco.centro_faces(), casco.N.mean(1)
    casco.projeta_uv(REG["capacete"], 0.5 + (casco.V[:, 1] - 0.02) / 0.19, (casco.V[:, 2] - 1.722) / 0.19, (np.abs(n[:, 0]) > 0.35) & (np.abs(c[:, 0]) > 0.09))
    cor = fina("correia", fk.capacete_correia(), (-0.17, -0.13, 1.50), (0.17, 0.03, 1.72), 0.0036, 130, tipo="rigido").pinta(PRETO, FIXA, 0.0)
    return _chapeu(junta(casco, cor))


def palha():
    ch = fina("palha", fk.palha_chapeu(), (-0.26, -0.26, 1.70), (0.26, 0.28, 1.93), 0.0048, 560, tipo="rigido").pinta((1, 1, 1), FIXA, 0.0)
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
    return _chapeu(fina("oculos", fk.oculos(), (-0.16, -0.17, 1.62), (0.16, 0.06, 1.75), 0.0028, 560, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0))


def oculos_escuros():
    return _chapeu(fina("escuros", fk.oculos_escuros(), (-0.16, -0.17, 1.62), (0.16, 0.06, 1.75), 0.0030, 420, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0))


def oculos_protecao():
    ar = fina("protecao", fk.protecao_armacao(), (-0.17, -0.18, 1.61), (0.17, 0.18, 1.76), 0.0032, 520, tipo="rigido").pinta((1, 1, 1), TINTA_A, 0.0)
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


CABELOS = {"curto": (fk.curto, 1150, 710), "topete": (fk.topete, 1250, 710), "cacheado": (fk.cacheado, 1440, 710),
           "comprido": (fk.comprido, 1410, 710), "moicano": (fk.moicano, 1100, 700)}


def cabelo(nome, sob):
    def g():
        f, a, b = CABELOS[nome]
        return _cabelo(fk.sob_chapeu(f()) if sob else f(), b if sob else a)
    return g


