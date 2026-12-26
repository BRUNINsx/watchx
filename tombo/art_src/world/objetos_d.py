"""Carros parados na rua: casco inteiro, vidros, rodas e faróis. Frente em -Z."""
import math

import numpy as np

PNEU, ARO, TINTA = "#1d1e22", "#b9bfc4", "#23262c"


def _roda(m, x, z, r):
    for s in (1, -1):
        if (x > 0) != (s > 0):
            continue
        with m.em(x, r, z, rz=-90 * s):
            m.cilindro(r, -0.10, 0.10, 14, "liso", PNEU, b=0.03)
            m.cilindro(r * 0.62, 0.09, 0.115, 12, "metal", ARO, b=0.01, tampa="u")
            m.cilindro(r * 0.2, 0.11, 0.13, 8, "metal", "#6d747c", tampa="u")


def _carro(m, cc, perfil, base, topo, larg, L, r_roda, eixos, friso, placa_y=0.42):
    """perfil = lateral da lataria [(z, y)]; base/topo = (z frente, z trás, y, meia largura) da cabine."""
    W = larg / 2
    with m.em(0, 0, 0, ry=90):                                   # x local = -z do carro
        m.prisma([(-z, y) for z, y in perfil][::-1], -W, W, "liso", cc, brilho=0.75)
        for z in eixos:                                          # para-lamas
            for s in (1, -1):
                a = np.linspace(0, math.pi, 9)
                q = r_roda + 0.06
                p = [(-z + math.cos(t) * q, r_roda + math.sin(t) * q, s * (W + 0.004)) for t in a]
                p += [(p[-1][0], 0.17, p[-1][2]), (p[0][0], 0.17, p[0][2])]
                for k in range(1, len(p) - 1):
                    m.add([p[0], p[k], p[k + 1]], [(0, 0, s)] * 3, np.zeros((3, 2)), [(0, 1, 2) if s > 0 else (0, 2, 1)], "liso", np.array([0.10, 0.10, 0.11]))
    # Cabine: vidro escuro com colunas da cor do carro.
    (f0, t0, y0, w0), (f1, t1, y1, w1) = base, topo
    B = [(-w0, y0, f0), (w0, y0, f0), (w0, y0, t0), (-w0, y0, t0)]
    T = [(-w1, y1, f1), (w1, y1, f1), (w1, y1, t1), (-w1, y1, t1)]
    for i in range(4):
        j = (i + 1) % 4
        m.quad(T[j], T[i], B[i], B[j], "liso", (0.30, 0.36, 0.42), brilho=0.92)
        m.tubo([T[i], B[i]], 0.045, 5, "liso", cc, brilho=0.6)
    for s in (-1, 1):                                            # coluna do meio
        zf, zt = (f0 + t0) / 2 - 0.05, (f1 + t1) / 2 - 0.05
        m.tubo([(s * (w0 + 0.005), y0, zf), (s * (w1 + 0.005), y1, zt)], 0.035, 4, "liso", cc, brilho=0.6)
    m.caixa(-w1 - 0.04, y1 - 0.03, f1 - 0.04, w1 + 0.04, y1 + 0.05, t1 + 0.04, "liso", cc, b=0.035, brilho=0.75)
    # Para-choques, faróis, lanternas, placas, retrovisores e maçanetas.
    for s, z in ((-1, -L / 2), (1, L / 2)):
        m.caixa(-W + 0.02, 0.24, z - 0.06, W - 0.02, 0.46, z + 0.06, "liso", friso, b=0.04, brilho=0.3)
        m.caixa(-0.20, placa_y - 0.07, z + s * 0.062 - 0.008, 0.20, placa_y + 0.07, z + s * 0.062 + 0.008, "liso", "#e9ebee", b=0.0)
        for x in (-W + 0.20, W - 0.20):
            m.caixa(x - 0.14, 0.53, z - 0.03, x + 0.14, 0.68, z + 0.03, "liso", "#f6f2dc" if s < 0 else "#c01f1f", b=0.02, brilho=0.8)
    m.caixa(-0.36, 0.52, -L / 2 - 0.02, 0.36, 0.66, -L / 2 + 0.03, "liso", TINTA, b=0.01)
    for s in (-1, 1):
        m.caixa(min(s * W, s * (W + 0.16)), y0 + 0.02, f0 + 0.20, max(s * W, s * (W + 0.16)), y0 + 0.16, f0 + 0.30, "liso", cc, b=0.03, brilho=0.6)
        for z in (-0.02, 0.86):
            m.caixa(s * W - 0.012, y0 - 0.16, z, s * W + 0.012, y0 - 0.12, z + 0.15, "metal", ARO)
        for z in ((f0 + t0) / 2 - 0.9, (f0 + t0) / 2 - 0.05, (f0 + t0) / 2 + 0.8):   # vinco das portas
            m.caixa(s * W - 0.004, 0.30, z, s * W + 0.004, y0 - 0.02, z + 0.012, "liso", (0.12, 0.12, 0.13))
    for x in (-W, W):
        for z in eixos:
            _roda(m, x - math.copysign(0.09, x), z, r_roda)


def carro_parado(m):
    """Hatch popular."""
    _carro(m, "#5b93a6", [(-1.86, 0.22), (1.84, 0.22), (1.88, 0.55), (1.82, 0.90), (-0.72, 0.92), (-1.70, 0.76), (-1.88, 0.55)],
           (-0.86, 1.66, 0.88, 0.76), (-0.20, 1.30, 1.42, 0.60), 1.62, 3.76, 0.29, (-1.18, 1.20), "#2b2d33")


def carro_parado_b(m):
    """Sedã vermelho, mais comprido."""
    _carro(m, "#b8322a", [(-2.04, 0.22), (2.04, 0.22), (2.08, 0.55), (2.02, 0.90), (1.10, 0.95), (-0.80, 0.95), (-1.92, 0.78), (-2.08, 0.55)],
           (-0.95, 1.40, 0.90, 0.78), (-0.30, 0.86, 1.43, 0.62), 1.68, 4.18, 0.30, (-1.28, 1.26), "#b9bfc4")


def carro_parado_c(m):
    """Furgão de entregas."""
    _carro(m, "#e9b83a", [(-1.95, 0.24), (2.05, 0.24), (2.08, 0.60), (2.06, 1.02), (-1.30, 1.04), (-1.90, 0.88), (-1.98, 0.58)],
           (-1.42, 0.0, 1.00, 0.80), (-0.85, 0.0, 1.76, 0.72), 1.74, 4.10, 0.31, (-1.25, 1.30), "#2b2d33")
    m.caixa(-0.84, 0.98, -0.12, 0.84, 1.86, 2.05, "liso", "#e9b83a", b=0.06, brilho=0.7)
    for s in (-1, 1):
        with m.em(s * 0.843, 1.42, 1.0, ry=90 * s):
            m.placa("lanches", 0, 0, 0, 1.7, 0.51)
