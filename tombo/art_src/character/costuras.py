"""Detalhe fino das roupas: costura, pesponto, ribana, bolso, botão, trama. Cada função devolve
(campo detalhado, claridade) para assar.detalha."""
import numpy as np

import detalhes as dt
from detalhes import suave
from formas_roupa import bolso_canguru

FIO = 0.55      # quanto o pesponto clareia


def _tronco(P):
    ax = np.abs(P[:, 0])
    lado = np.where((ax > 0.10) & (ax < 0.20) & (P[:, 2] < 1.31), P[:, 1] - 0.012, 1.0)
    cava = np.where(P[:, 2] > 1.31, ax - 0.196 - 0.10 * np.maximum(1.42 - P[:, 2], 0), 1.0)
    manga = np.where((ax > 0.225) & (P[:, 2] < 1.437), P[:, 1] - 0.067, 1.0)
    return ax, lado, cava, manga


def _ang(P):
    """Volta da manga em metros."""
    return np.arctan2(P[:, 2] - 1.437, P[:, 1] - 0.067) * 0.066


def _pesponto(P, linhas, passo=0.0085, forca=FIO):
    """linhas: (distância com sinal, comprimento). Devolve (relevo, clareia)."""
    r, c = np.zeros(len(P)), np.zeros(len(P))
    for d, s in linhas:
        m = dt.ponto(d, s, 0.0, passo, 0.0014)
        r = r + 0.0006 * np.exp(-(d / 0.0024) ** 2) - 0.0007 * m
        c = c + forca * m - 0.10 * np.exp(-(d / 0.003) ** 2)
    return r, c


def _pano(f, linhas, costuras, extra=None, lum=None, trama=0.00010, passo=0.0060):
    """Monta o par: `linhas(P)` pespontos, `costuras(P)` sulcos, `extra(P)` relevo a mais."""
    def fd(P):
        d = f(P) + _pesponto(P, linhas(P))[0]
        for c in costuras(P):
            d = d + dt.costura(c, 0.0021, 0.0016, 0.0009)
        if extra:
            d = d + extra(P)
        return d + 0.00035 * dt.acaso(P, 95, 1.0) + trama * np.sin(2 * np.pi * (P[:, 0] + P[:, 1] + P[:, 2]) / passo)

    def claridade(P, n):
        c = 1 + _pesponto(P, linhas(P))[1] + 0.03 * dt.acaso(P, 60, 2.0)
        for k in costuras(P):
            c = c - 0.16 * np.exp(-(k / 0.0024) ** 2)
        return c * (lum(P, n) if lum else 1.0)
    return fd, claridade


def camiseta(f):
    def linhas(P):
        ax, lado, cava, _ = _tronco(P)
        v, a = dt.volta(P), _ang(P)
        fora = np.where(ax < 0.2, 0, 1.0)
        return [(P[:, 2] - 0.888 + fora, v), (P[:, 2] - 0.894 + fora, v), (ax - 0.3560, a), (ax - 0.3505, a), (cava + 0.005, a)]

    def costuras(P):
        return _tronco(P)[1:]
    return _pano(f, linhas, costuras)


def moletom(f):
    def rib(P):
        ax = np.abs(P[:, 0])
        barra, punho = suave(0.904, 0.899, P[:, 2]) * (ax < 0.25), suave(0.700, 0.705, ax)
        return 0.0011 * barra * np.cos(dt.volta(P) * 2 * np.pi / 0.0085) + 0.0010 * punho * np.cos(_ang(P) * 2 * np.pi / 0.0085)

    def linhas(P):
        ax, _, cava, _ = _tronco(P)
        b = np.where(P[:, 1] < 0, bolso_canguru(P), 1.0)
        return [(cava + 0.0055, _ang(P)), (cava - 0.0055, _ang(P)), (b + 0.008, P[:, 0] + P[:, 2]), (b + 0.013, P[:, 0] + P[:, 2])]

    def costuras(P):
        ax, lado, cava, manga = _tronco(P)
        return [lado, cava, manga, np.where(ax < 0.25, P[:, 2] - 0.902, 1.0), ax - 0.702]
    return _pano(f, linhas, costuras, rib)


def colete(f):
    """Fitas refletivas e zíper já vêm desenhados no atlas; aqui ganham espessura."""
    def fitas(P):
        ax, t = np.abs(P[:, 0]), np.abs(P[:, 0]) * (P[:, 1] < 0.03)
        fita = suave(0.0225, 0.0205, np.abs(t - 0.092)) * (P[:, 2] > 0.95) * (P[:, 1] < 0.03)
        dente = suave(0.0070, 0.0055, ax) * (P[:, 1] < 0)
        z = -0.0008 * fita - dente * (0.0010 + 0.0009 * np.sign(np.sin(P[:, 2] * 2 * np.pi / 0.0125)))
        return z + dt.sulco(np.where(P[:, 1] < 0, ax - 0.0115, 1), 0.0018, 0.0016)

    def bolso(P):
        """Bolso de baixo com vivo."""
        ax = np.abs(P[:, 0])
        q = np.maximum(np.abs(ax - 0.098) - 0.038, np.abs(P[:, 2] - 1.058) - 0.0035)
        return np.where(P[:, 1] < 0, q, 1.0)

    def linhas(P):
        gomo = ((P[:, 2] - 0.90) / 0.082 + 0.5) % 1 - 0.5
        return [(gomo * 0.082, dt.volta(P))]

    def costuras(P):
        return [_tronco(P)[1], np.where(P[:, 2] < 0.93, P[:, 2] - 0.912, 1.0)]
    return _pano(f, linhas, costuras, lambda P: fitas(P) + 0.0030 * suave(0.0012, -0.0005, bolso(P)))


def camisa(f):
    casas = np.arange(0.905, 1.42, 0.085)

    def botoes(P):
        z = np.min(np.abs(P[:, 2:3] - casas), 1)
        return np.where(P[:, 1] < -0.02, np.hypot(P[:, 0], z), 1.0)

    def bolso(P):
        q = np.maximum(np.abs(P[:, 0] - 0.078) - 0.036, np.abs(P[:, 2] - 1.275) - 0.042 - 0.25 * np.maximum(0.036 - np.abs(P[:, 0] - 0.078), 0) * (P[:, 2] < 1.275))
        return np.where(P[:, 1] < -0.02, q, 1.0)

    def linhas(P):
        ax, _, cava, _ = _tronco(P)
        fr, s = np.where(P[:, 1] < -0.02, 0, 1.0), P[:, 0] + P[:, 2]
        fora = np.where(ax < 0.2, 0, 1.0)
        return [(ax - 0.0125 + fr, P[:, 2]), (bolso(P) + 0.004, s), (cava + 0.005, _ang(P)), (P[:, 2] - 0.878 + fora, dt.volta(P)),
                (np.where(fr == 0, P[:, 2] - 1.297 + 3 * (np.abs(P[:, 0] - 0.078) > 0.034), 1.0), P[:, 0]), (np.where(ax > 0.3, ax - 0.361, 1.0), _ang(P))]

    def costuras(P):
        ax, lado, cava, manga = _tronco(P)
        ombro = np.where((P[:, 1] > 0.03) & (ax < 0.19), P[:, 2] - 1.385, 1.0)
        return [lado, cava, manga, ombro, bolso(P)]

    def relevo(P):
        b = botoes(P)
        furo = np.where(P[:, 1] < -0.02, np.hypot(np.abs(P[:, 0]) - 0.0018, np.min(np.abs(np.abs(P[:, 2:3] - casas) - 0.0018), 1)), 1)
        return -0.0018 * suave(0.0072, 0.0060, b) + 0.0009 * np.exp(-(furo / 0.0011) ** 2) - 0.0012 * suave(0.0010, -0.0010, bolso(P))

    def xadrez(P, n):
        """Faixas largas cruzadas com fio claro: as faixas seguem a manga e o tronco."""
        ax = np.abs(P[:, 0])
        m = suave(0.20, 0.215, ax)
        u = np.where(m > 0.5, _ang(P), np.where(np.abs(n[:, 1]) > 0.55, P[:, 0], P[:, 1]))
        v = np.where(m > 0.5, ax, P[:, 2])
        faixa = lambda t: suave(-0.05, 0.05, np.cos(2 * np.pi * t / 0.066))
        fio = lambda t: np.exp(-((((t / 0.066 + 0.5) % 1) - 0.5) * 0.066 / 0.0022) ** 2)
        c = 1.28 - 0.40 * faixa(u) - 0.40 * faixa(v) + 0.45 * (fio(u) + fio(v))
        b = botoes(P)
        return np.where(b < 0.0068, 1.9, c - 0.35 * np.exp(-((b - 0.0085) / 0.002) ** 2))
    return _pano(f, linhas, costuras, relevo, xadrez)


def jaqueta(f):
    molas = np.arange(0.985, 1.42, 0.088)

    def rib(P):
        ax = np.abs(P[:, 0])
        barra, punho = suave(0.941, 0.936, P[:, 2]) * (ax < 0.25), suave(0.700, 0.705, ax)
        gola = suave(1.482, 1.490, P[:, 2] - 0.32 * (P[:, 1] - 0.03)) * (ax < 0.12)
        return barra, punho, gola

    def relevo(P):
        barra, punho, gola = rib(P)
        r = 0.0012 * (barra + gola) * np.cos(dt.volta(P) * 2 * np.pi / 0.0085) + 0.0010 * punho * np.cos(_ang(P) * 2 * np.pi / 0.0085)
        z = np.min(np.abs(P[:, 2:3] - molas), 1)
        b = np.where(P[:, 1] < -0.02, np.hypot(P[:, 0] - 0.008, z), 1.0)
        return r - 0.0022 * suave(0.0090, 0.0070, b) + 0.0010 * np.exp(-((b - 0.0045) / 0.001) ** 2) + 0.0035 * suave(0.0012, -0.0008, bolso(P))

    def bolso(P):
        ax = np.abs(P[:, 0])
        d = np.abs((ax - 0.115) * 0.90 + (P[:, 2] - 1.060) * 0.43) - 0.0025
        s = np.abs((ax - 0.115) * -0.43 + (P[:, 2] - 1.060) * 0.90) - 0.050
        return np.where(P[:, 1] < -0.01, np.maximum(d, s), 1.0)

    def linhas(P):
        ax = np.abs(P[:, 0])
        fr = np.where((P[:, 1] < -0.02) & (P[:, 2] > 0.94), 0, 1.0)
        return [(P[:, 0] - 0.024 + fr, P[:, 2]), (bolso(P) - 0.006, P[:, 2])]

    def costuras(P):
        ax, lado, _, manga = _tronco(P)
        return [lado, np.where(manga < 0.9, manga, 1.0), np.where(ax < 0.25, P[:, 2] - 0.940, 1.0), ax - 0.702,
                np.where((P[:, 1] < 0) & (P[:, 2] > 0.90), P[:, 0] + 0.012, 1.0)]

    def lum(P, n):
        """Listras claras na ribana e metal das molas."""
        barra, punho, gola = rib(P)
        t = np.where(barra > 0.5, P[:, 2] - 0.917, np.where(punho > 0.5, np.abs(P[:, 0]) - 0.727, 1.0))
        z = np.min(np.abs(P[:, 2:3] - molas), 1)
        b = np.where(P[:, 1] < -0.02, np.hypot(P[:, 0] - 0.008, z), 1.0)
        c = 1 - 0.28 * np.maximum(barra, gola)
        c = np.where(np.abs(np.abs(t) - 0.0065) < 0.0032, 1.7, c)
        return np.where(b < 0.0082, 1.8, c)
    return _pano(f, linhas, costuras, relevo, lum)


# --- Parte de baixo ----------------------------------------------------------------

def _perna(P):
    a = np.arctan2(P[:, 1] - 0.012, np.abs(P[:, 0]) - 0.091)
    fora = np.where(np.abs(a) < 1.2, P[:, 1] - 0.012, 1.0)
    dentro = np.where((np.abs(a) > 2.0) & (P[:, 2] < 0.80), P[:, 1] - 0.012, 1.0)
    meio = np.where(P[:, 2] > 0.78, P[:, 0], 1.0)
    return a * 0.075, fora, dentro, meio


def _bolso_tras(P):
    ax = np.abs(P[:, 0])
    ponta = 0.35 * np.maximum(0.045 - np.abs(ax - 0.072), 0)
    q = np.maximum(np.abs(ax - 0.072) - 0.045, np.maximum(0.795 - ponta - P[:, 2], P[:, 2] - 0.90))
    return np.where(P[:, 1] > 0.04, q, 1.0)


def calca(f, barra=0.088, desbota=1.0):
    def linhas(P):
        v, fora, dentro, meio = _perna(P)
        return [(P[:, 2] - barra, v), (fora - 0.0055, P[:, 2]), (fora + 0.0055, P[:, 2]), (_bolso_tras(P) + 0.0045, P[:, 0] + P[:, 2]), (_bolso_tras(P) + 0.0100, P[:, 0] + P[:, 2])]

    def costuras(P):
        return list(_perna(P)[1:]) + [_bolso_tras(P), np.where(P[:, 2] < 0.1, P[:, 2] - barra + 0.005, 1.0)]

    def gasto(P, n):
        """Jeans clareia na coxa e no joelho e escurece por dentro."""
        ax = np.abs(P[:, 0]) - 0.092
        fr = suave(0.0, -0.05, P[:, 1])
        c = 0.96 + desbota * (0.26 * fr * np.exp(-(ax / 0.040) ** 2) * (np.exp(-((P[:, 2] - 0.70) / 0.13) ** 2) + 0.7 * np.exp(-((P[:, 2] - 0.52) / 0.05) ** 2)))
        c = c + desbota * 0.16 * suave(0.05, 0.09, P[:, 1]) * np.exp(-((P[:, 2] - 0.80) / 0.08) ** 2)
        return c * (1 + desbota * 0.05 * np.sin(2 * np.pi * (P[:, 0] + P[:, 2] * 1.0 + P[:, 1]) / 0.0065) + desbota * 0.06 * dt.acaso(P * [1, 1, 0.25], 160))
    return _pano(f, linhas, costuras, lambda P: -0.0016 * suave(0.0010, -0.0010, _bolso_tras(P)), gasto, trama=0.00018, passo=0.0065)


def bermuda(f):
    def linhas(P):
        v, fora, _, _ = _perna(P)
        return [(P[:, 2] - 0.596, v), (P[:, 2] - 0.602, v), (fora - 0.0055, P[:, 2]), (_bolso_tras(P) + 0.005, P[:, 0] + P[:, 2])]

    def costuras(P):
        return list(_perna(P)[1:]) + [_bolso_tras(P)]
    return _pano(f, linhas, costuras, lambda P: -0.0016 * suave(0.0010, -0.0010, _bolso_tras(P)))


def cargo(f):
    def aba(P):
        q = np.maximum(np.abs(P[:, 1] - 0.004) - 0.055, np.abs(P[:, 2] - 0.700) - 0.020)
        return np.where(np.abs(P[:, 0]) > 0.150, q, 1.0)

    def lado(P):
        q = np.maximum(np.abs(P[:, 1] - 0.004) - 0.052, np.abs(P[:, 2] - 0.655) - 0.066)
        return np.where(np.abs(P[:, 0]) > 0.150, q, 1.0)

    def relevo(P):
        b = np.where(np.abs(P[:, 0]) > 0.150, np.hypot(P[:, 2] - 0.694, np.abs(P[:, 1] - 0.004) - 0.036), 1.0)
        prega = np.where((np.abs(P[:, 0]) > 0.150) & (P[:, 2] < 0.68) & (P[:, 2] > 0.592), np.abs(P[:, 1] - 0.004) - 0.010, 1.0)
        return -0.0016 * suave(0.0068, 0.0054, b) + 0.0008 * np.exp(-(b / 0.002) ** 2) + dt.sulco(prega, 0.0022, 0.0022)

    def linhas(P):
        v, fora, _, _ = _perna(P)
        s = P[:, 1] + P[:, 2]
        joelho = np.where(P[:, 1] < -0.02, np.abs(P[:, 2] - 0.500) - 0.085, 1.0)
        return [(aba(P) + 0.0045, s), (lado(P) + 0.0045, s), (P[:, 2] - 0.090, v), (joelho, v), (fora - 0.0055, P[:, 2]), (_bolso_tras(P) + 0.005, s)]

    def costuras(P):
        joelho = np.where(P[:, 1] < -0.02, np.abs(P[:, 2] - 0.500) - 0.090, 1.0)
        return list(_perna(P)[1:]) + [_bolso_tras(P), joelho]
    return _pano(f, linhas, costuras, relevo, trama=0.00014)


def calca_moletom(f):
    def rib(P):
        return 0.0011 * suave(0.136, 0.130, P[:, 2]) * np.cos(np.arctan2(P[:, 1] - 0.032, np.abs(P[:, 0]) - 0.0905) * 38)

    def linhas(P):
        v, fora, _, _ = _perna(P)
        return [(P[:, 2] - 0.142, v), (np.where(P[:, 2] < 0.7, fora, 1.0) - 0.021, P[:, 2]), (np.where(P[:, 2] < 0.7, fora, 1.0) + 0.021, P[:, 2])]

    def costuras(P):
        return list(_perna(P)[2:]) + [P[:, 2] - 0.137]

    def listra(P, n):
        """Duas listras claras na lateral."""
        a = np.abs(np.where((np.abs(P[:, 0]) > 0.09) & (P[:, 2] > 0.14), P[:, 1] - 0.012, 1.0))
        return 1 + 0.75 * suave(0.0052, 0.0040, np.abs(a - 0.0105))
    return _pano(f, linhas, costuras, rib, listra)
