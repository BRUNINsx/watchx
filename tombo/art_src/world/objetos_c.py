"""Modelos dos mapas novos: posto, ferro-velho, sertão, arena e neve."""
import math

import numpy as np

AMARELO, TINTA, BRANCO, VERM = "#ffc21a", "#1c1e25", "#f2ede0", "#c23a2c"
FERRUGEM, ACO = "#8a4a2c", "#a9b0b2"


def bomba_gasolina(m):
    m.caixa(-0.55, 0, -0.35, 0.55, 0.12, 0.35, "concreto", 1.0, b=0.02)
    m.caixa(-0.42, 0.12, -0.24, 0.42, 1.55, 0.24, "metal", BRANCO, b=0.04)
    m.caixa(-0.45, 1.55, -0.27, 0.45, 1.92, 0.27, "metal", VERM, b=0.05)
    m.caixa(-0.43, 0.12, -0.25, 0.43, 0.38, 0.25, "metal", VERM, b=0.02)
    for a in (0, 180):
        with m.em(0, 0, 0, ry=a):
            m.placa("bomba", 0, 1.08, 0.245, 0.56, 0.84)
            m.placa("logo", 0, 1.74, 0.275, 0.26, 0.3)
    for s in (-1, 1):
        m.caixa(s * 0.47 - 0.05, 0.85, -0.07, s * 0.47 + 0.05, 1.15, 0.07, "liso", TINTA, b=0.02)
        m.tubo([(s * 0.52, 0.95, 0), (s * 0.60, 0.6, 0.05), (s * 0.58, 0.32, 0.12), (s * 0.5, 0.34, 0.2), (s * 0.47, 0.7, 0.2), (s * 0.44, 1.5, 0.16)], 0.018, 5, "liso", TINTA)


def botijao(m):
    m.torno([(0.13, 0), (0.17, 0.03), (0.185, 0.1), (0.185, 0.32), (0.16, 0.40), (0.07, 0.44), (0, 0.45)], 14, "metal", "#3a6fb0")
    m.torno([(0.115, 0.42), (0.115, 0.56)], 12, "metal", "#2f5c96")
    m.torno([(0.105, 0.56), (0.105, 0.42)], 12, "metal", "#244a7a")
    m.cilindro(0.03, 0.44, 0.52, 6, "metal", "#c9a23a")


def _carro_velho(m, cc, teto, seed):
    """Sucata: sem rodas, sem vidro, capô torto. Comprida em Z, frente em -Z."""
    r = np.random.default_rng(seed)
    perfil = [(-2.0, 0.28), (-1.85, 0.12), (1.85, 0.12), (2.0, 0.30), (1.97, 0.72), (0.95, 0.84), (-1.1, 0.86), (-1.95, 0.70)]
    with m.em(0, 0, 0, ry=90):
        m.prisma(perfil, -0.80, 0.80, "metal", cc)
        for x in (-1.25, 1.25):                      # caixas de roda vazias
            for z, s in ((0.805, 1), (-0.805, -1)):
                a = np.linspace(0, math.pi, 7)
                p = [(x + math.cos(t) * 0.36, 0.13 + math.sin(t) * 0.40, z) for t in a]
                for k in range(1, 6):
                    m.add([p[0], p[k], p[k + 1]], [(0, 0, s)] * 3, np.zeros((3, 2)), [(0, 1, 2) if s > 0 else (0, 2, 1)], "liso", np.array([0.10, 0.09, 0.09]))
    # Cabine: colunas e teto amassado, com o vão das janelas escuro.
    b, t = [(-0.74, -1.0), (0.74, -1.0), (0.74, 1.15), (-0.74, 1.15)], [(-0.58, -0.35), (0.58, -0.35), (0.58, 0.85), (-0.58, 0.85)]
    B, T = [(x, 0.84, z) for x, z in b], [(x, 1.30 + r.uniform(-0.05, 0.02), z) for x, z in t]
    for i in range(4):
        j = (i + 1) % 4
        m.quad(T[j], T[i], B[i], B[j], "liso", (0.13, 0.12, 0.13))
        m.tubo([T[i], B[i]], 0.045, 4, "metal", cc)
        m.tubo([T[i], T[j]], 0.05, 4, "metal", cc)
    m.quad(T[0], T[1], T[2], T[3], "metal", teto)
    with m.em(0, 0.86, -1.05, rx=7):
        m.caixa(-0.70, 0, -0.85, 0.70, 0.035, 0.0, "metal", teto, b=0.01)
    for x in (-0.55, 0.55):
        with m.em(x, 0.56, -1.985, rx=-90):
            m.disco(0.12, 0, 10, "liso", (0.22, 0.2, 0.2))
    m.caixa(-0.78, 0.26, -2.06, 0.78, 0.38, -1.96, "metal", ACO, b=0.02)
    m.caixa(-0.75, 0.24, 1.96, 0.70, 0.36, 2.06, "metal", ACO, b=0.02)
    for _ in range(5):                                # manchas de ferrugem
        z = r.uniform(-1.6, 1.4)
        for s in (-1, 1):
            y0, w, h = r.uniform(0.22, 0.45), r.uniform(0.15, 0.4), r.uniform(0.08, 0.2)
            q = [(s * 0.806, y0 + h, z - w), (s * 0.806, y0 + h * 0.8, z + w), (s * 0.806, y0, z + w * 0.7), (s * 0.806, y0 - 0.04, z - w * 0.8)]
            m.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "ondulado", FERRUGEM)


def carcaca(m):
    with m.em(0, -0.12, 0):                           # sem rodas: o assoalho toca o chão
        _carro_velho(m, "#6f9a96", "#9a5a38", 3)


def carcaca_b(m):
    with m.em(0, -0.12, 0):
        _carro_velho(m, "#b0523a", "#7d4a34", 8)


def fardo_feno(m):
    with m.em(0, 0.62, 0, rz=90):
        m.cilindro(0.62, -0.6, 0.6, 16, "areia", "#f2c44c", b=0.06)
        for y in (-0.35, 0, 0.35):
            m.torno([(0.627, y - 0.012), (0.627, y + 0.012)], 16, "liso", "#8a5a30")
        for s in (1, -1):
            for q, c in ((0.45, "#c99a34"), (0.28, "#e8c04e"), (0.12, "#c99a34")):
                m.disco(q, s * (0.602 + (0.45 - q) * 0.02), 12, "areia", c, baixo=s < 0)


def bloco_espuma(m):
    m.caixa(-0.45, 0, -0.45, 0.45, 0.9, 0.45, "liso", "#3aa0d8", b=0.09)


def boneco_neve(m):
    for y, q in ((0.42, 0.46), (1.02, 0.33), (1.48, 0.23)):
        with m.em(0, y, 0):
            m.bola(q, 14, 8, "neve", 1.0)
    for y in (0.92, 1.08):
        with m.em(0, y, -0.31):
            m.bola(0.035, 6, 4, "liso", TINTA)
    for x in (-0.08, 0.08):
        with m.em(x, 1.54, -0.205):
            m.bola(0.03, 6, 4, "liso", TINTA)
    with m.em(0, 1.47, -0.21, rx=-90):
        m.cilindro(0.045, 0, 0.26, 6, "liso", "#f07a22", r2=0.004)
    with m.em(0, 1.27, 0):
        m.rosca(0.21, 0.055, 14, 6, "liso", VERM)
    m.caixa(0.08, 0.95, -0.36, 0.19, 1.27, -0.29, "liso", VERM, b=0.02)
    m.cilindro(0.26, 1.66, 1.69, 14, "liso", TINTA)
    m.cilindro(0.17, 1.69, 1.95, 14, "liso", TINTA, b=0.02)
    for s in (-1, 1):
        m.tubo([(s * 0.28, 1.08, 0), (s * 0.56, 1.24, -0.04), (s * 0.78, 1.42, -0.1)], 0.018, 5, "madeira", "#5a4230")


def cerca_madeira(m):
    for x in (-1.0, 0.0, 1.0):
        m.caixa(x - 0.06, 0, -0.06, x + 0.06, 1.15, 0.06, "madeira", "#a57a4e", b=0.015, gira=True)
    for i, y in enumerate((0.28, 0.62, 0.95)):
        with m.em(0, y, 0.075, rz=(-1.5, 1.0, -0.6)[i]):
            m.caixa(-1.22, -0.07, -0.02, 1.22, 0.07, 0.02, "madeira", ("#c4966a", "#b58658", "#d0a478")[i], b=0.01)


def tora(m):
    with m.em(0, 0.28, 0, rz=90):
        m.cilindro(0.28, -1.5, 1.5, 12, "madeira", "#7a5a40", tampa="", r2=0.26)
        for y, q, s in ((1.5, 0.26, 1), (-1.5, 0.28, -1)):
            m.disco(q, y, 12, "madeira", "#e0b984", baixo=s < 0)
            m.disco(q * 0.6, y + 0.003 * s, 10, "madeira", "#c99a68", baixo=s < 0)


def cacto(m):
    """Mandacaru de gomos, com flor."""
    def gomo(p, raio):
        m.tubo(p, raio, 8, "liso", "#4f8a48", tampa=True)
        for t in np.linspace(0, 2 * math.pi, 7)[:-1]:      # quinas claras
            q = [np.array(v) + np.array([math.cos(t), 0, math.sin(t)]) * raio * 0.98 for v in p]
            m.tubo(q, raio * 0.13, 3, "liso", "#8fbf6a")
    gomo([(0, 0, 0), (0.02, 1.0, 0), (0, 2.0, 0), (0, 2.6, 0)], 0.19)
    gomo([(0.15, 0.9, 0), (0.48, 1.0, 0), (0.56, 1.25, 0), (0.56, 2.0, 0)], 0.13)
    gomo([(-0.15, 1.2, 0), (-0.42, 1.3, 0.05), (-0.48, 1.5, 0.05), (-0.48, 2.2, 0.05)], 0.12)
    for p, q in (((0, 2.62, 0), 0.12), ((0.56, 2.02, 0), 0.08), ((-0.48, 2.22, 0.05), 0.08)):
        with m.em(*p):
            m.bola(q, 8, 4, "liso", "#e8508a")


def teleferico__cabine(m):
    """Cabine do teleférico; origem no piso, haste até o cabo."""
    m.caixa(-1.0, 0, -1.3, 1.0, 0.14, 1.3, "metal", "#5a6168", b=0.03)
    for s in (-1, 1):
        m.caixa(s * 0.96 - 0.04, 0.14, -1.3, s * 0.96 + 0.04, 1.1, 1.3, "liso", VERM, b=0.03)
        for z in (-1.24, 0, 1.24):
            m.caixa(s * 0.95 - 0.04, 1.1, z - 0.04, s * 0.95 + 0.04, 2.3, z + 0.04, "metal", "#e8ecef", sem="ud")
        m.caixa(s * 0.6 - 0.24, 0.14, -0.9, s * 0.6 + 0.24, 0.52, 0.9, "madeira", "#a9713f", b=0.02)
    m.caixa(-1.05, 2.3, -1.38, 1.05, 2.42, 1.38, "liso", VERM, b=0.03)
    m.caixa(-1.0, 2.42, -1.3, 1.0, 2.52, 1.3, "neve", (0.98, 0.99, 1.0), b=0.04)
    m.tubo([(0, 2.45, 0), (0, 4.4, 0), (0.3, 5.0, 0), (0.3, 6.2, 0), (0, 6.75, 0)], 0.06, 6, "metal", "#2a2c34")
    m.caixa(-0.12, 6.7, -0.5, 0.12, 6.95, 0.5, "metal", "#2a2c34", b=0.02)
