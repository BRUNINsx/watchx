"""Plantas da caatinga e da serra. Mesmas regras de vegetacao.py."""
import math

import numpy as np

from geo import Malha, cor
from vegetacao import UP, _bruto, _folhas, _tronco, arvore


def juazeiro(m):
    """Árvore verde da seca: copa larga e baixa."""
    arvore(m, 21, "#4a6a2c", "#a9b84e", h=5.0, copa=2.7, miolo="#2c4420", folhas=46, tronco="#7a6650")


def galhada(m):
    """Árvore seca, só galhos retorcidos."""
    r = np.random.default_rng(15)

    def galho(p, d, comp, raio, nivel):
        pts, raios = [np.array(p)], [raio]
        for k in range(3):
            d = d + r.normal(size=3) * 0.28 + UP * 0.10
            d /= np.linalg.norm(d)
            pts.append(pts[-1] + d * comp / 3)
            raios.append(raio * (1 - 0.24 * (k + 1)))
        _tronco(m, pts, raios, "#a08c74" if nivel else "#8d7963")
        if nivel < 3:
            for q in range(3 if nivel < 2 else 2):
                a = r.uniform(0, 6.28)
                lado = np.array([math.cos(a), r.uniform(0.1, 0.7), math.sin(a)])
                galho(pts[2 + q % 2], d * 0.45 + lado, comp * r.uniform(0.55, 0.72), raios[2] * 0.72, nivel + 1)
    galho((0, -0.2, 0), np.array([0.08, 1.0, 0.0]), 2.3, 0.17, 0)


def _gomo(m, p, raio, tom, n=7):
    """Gomo de cacto com quinas: normal alternada entre crista e vale."""
    P, N, C, B, I = [], [], [], [], []
    p = [np.array(v, float) for v in p]
    k = 2 * n
    for j, v in enumerate(p):
        f = 1.0 if j < len(p) - 1 else 0.35
        for i in range(k + 1):
            a = math.pi * i / n
            crista = i % 2 == 0
            u = np.array([math.cos(a), 0, math.sin(a)])
            P.append(v + u * raio * f * (1.0 if crista else 0.80))
            N.append(u + UP * (0.15 if j < len(p) - 1 else 0.9))
            C.append(cor(tom) * (1.18 if crista else 0.74))
            B.append(0.0)
    for j in range(len(p) - 1):
        for i in range(k):
            a, b = j * (k + 1) + i, (j + 1) * (k + 1) + i
            I += [(a, b, a + 1), (a + 1, b, b + 1)]
    _bruto(m, P, N, C, B, I)


def xiquexique(m):
    """Touceira baixa de cactos em candelabro."""
    r = np.random.default_rng(6)
    for k in range(8):
        a, d = k * 2.4, r.uniform(0.12, 0.55)
        h = r.uniform(0.6, 1.5)
        x, z = math.cos(a) * d, math.sin(a) * d
        _gomo(m, [(x * 0.5, -0.1, z * 0.5), (x, h * 0.45, z), (x * 1.25, h, z * 1.25), (x * 1.25, h + 0.05, z * 1.25)], 0.10, "#5f8a50", 5)


def mandacaru(m):
    """Cacto alto de braços, para o fundo."""
    _gomo(m, [(0, -0.2, 0), (0.05, 1.5, 0), (0, 3.4, 0), (0, 3.5, 0)], 0.21, "#568a4c")
    for a, y, l, h in ((0.3, 1.2, 0.62, 1.5), (2.5, 1.5, 0.55, 1.6), (4.4, 1.0, 0.7, 1.1)):
        d = np.array([math.cos(a), 0, math.sin(a)])
        o = UP * y
        _gomo(m, [o + d * 0.1, o + d * l * 0.7 + UP * 0.05, o + d * l + UP * 0.3, o + d * l + UP * h, o + d * l + UP * (h + 0.06)], 0.14, "#5f9452")


def macambira(m):
    """Bromélia de folhas espinhentas, puxando para o vermelho."""
    r = np.random.default_rng(3)
    P, N, C, B, I = [], [], [], [], []
    for k in range(20):
        a = k * 2.39996
        d = np.array([math.cos(a), 0, math.sin(a)])
        s = np.array([-d[2], 0, d[0]]) * 0.045
        l, sobe = r.uniform(0.45, 0.75), r.uniform(0.25, 0.75)
        meio, ponta = d * l * 0.5 + UP * sobe * 0.55, d * l + UP * (sobe * 0.62)
        q = len(P)
        P += [d * 0.05 - s, d * 0.05 + s, meio + s, meio - s, ponta]
        N += [UP + d * 0.3] * 5
        c = cor("#8a9a4e") * (1 - k % 3 * 0.12)
        C += [c * 0.6, c * 0.6, c, c, cor("#c2683e")]
        B += [0, 0, 0.2, 0.2, 0.4]
        I += [(q, q + 1, q + 2), (q, q + 2, q + 3), (q + 3, q + 2, q + 4)]
    _bruto(m, P, N, C, B, I)


def capim_seco(m):
    r = np.random.default_rng(12)
    P, N, C, B, I = [], [], [], [], []
    for k in range(22):
        a, d = r.uniform(0, 6.28), r.uniform(0, 0.30)
        base = np.array([math.cos(a) * d, 0, math.sin(a) * d])
        s = np.array([-math.sin(a), 0, math.cos(a)]) * 0.024
        h = r.uniform(0.3, 0.75)
        ponta = base + np.array([math.cos(a), 0, math.sin(a)]) * h * 0.5 + UP * h
        q = len(P)
        P += [base - s, base + s, ponta]
        N += [UP] * 3
        c = cor("#c9a85c") * r.uniform(0.8, 1.15)
        C += [c * 0.6, c * 0.6, c * 1.15]
        B += [0, 0, 1]
        I.append((q, q + 1, q + 2))
    _bruto(m, P, N, C, B, I)


def _pinheiro(m, seed, h, larg, neve):
    r = np.random.default_rng(seed)
    _tronco(m, [(0, -0.3, 0), (0, h * 0.45, 0), (0, h * 0.8, 0)], [0.20, 0.13, 0.05], "#5d4636")
    n = 7
    verde, claro, branco = cor("#1f4434"), cor("#3f7050"), cor("#f4f8ff")
    for k in range(n):
        t = k / (n - 1)
        y, ra = h * (0.16 + 0.70 * t), larg * (1 - t) ** 0.85 + 0.28
        P, N, C, B, I = [np.array([0, y + h * 0.17, 0])], [UP], [verde * 1.2 * (1 - neve) + branco * neve], [0.1], []
        q = 11
        for i in range(2 * q):
            a = math.pi * i / q + k * 0.7
            fora = i % 2 == 0
            rr = ra * (r.uniform(0.85, 1.12) if fora else 0.60)
            d = np.array([math.cos(a), 0, math.sin(a)])
            P.append(d * rr + UP * (y - (0.16 * ra if fora else 0.0) + r.uniform(-0.05, 0.05)))
            N.append(d * 0.75 + UP * 0.65)
            f = neve * (r.uniform(0.55, 1.0) if fora else 0.25)
            C.append((claro if fora else verde) * (1 - f) + branco * f)
            B.append(0.35 if fora else 0.15)
        for i in range(2 * q):
            I.append((0, 1 + (i + 1) % (2 * q), 1 + i))
        _bruto(m, P, N, C, B, I)


def pinheiro(m):
    _pinheiro(m, 4, 7.6, 1.9, 0.75)


def pinheiro_alto(m):
    _pinheiro(m, 9, 11.0, 2.4, 0.55)


def moita_neve(m):
    r = np.random.default_rng(28)
    for p, ra in (((0, 0.25, 0), 0.5), ((0.45, 0.2, 0.1), 0.34), ((-0.38, 0.2, 0.18), 0.36)):
        a = Malha()
        a.bola(ra * 0.9, 8, 5)
        q = a.partes[0]
        k = np.clip(q[1][:, 1:2] * 1.5 + 0.2, 0, 1)
        _bruto(m, q[0] * np.array([1, 0.75, 1]) + np.array(p), q[1], cor("#2c4a36") * (1 - k) + cor("#f4f8ff") * k, [0.05] * len(q[0]), q[6])
        _folhas(m, np.array(p), ra * 0.95, 12, 0.24, cor("#2f5640"), cor("#dfeaf2"), r, 0.8)


NOVAS = {f.__name__: f for f in (juazeiro, galhada, xiquexique, mandacaru, macambira, capim_seco, pinheiro, pinheiro_alto, moita_neve)}
