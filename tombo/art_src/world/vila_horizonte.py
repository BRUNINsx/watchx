"""Vila Tombo: o que se vê além do limite. Morros com casinhas, prédios a leste,
ilhas no mar. Sem colisão, sem sombra, uma malha só."""
import math

import numpy as np

from geo import Malha, cor
from vila_chao import _ruido, morro

CORES = ["#e8b04a", "#d9694a", "#5fa3b8", "#e9d7b0", "#c97f9b", "#7fb285", "#d98d4a", "#b9c7cc"]


def casinha(m, r, x, y, z, yaw):
    w, d, h = r.uniform(5, 7), r.uniform(5, 7), r.choice([3.0, 5.6, 5.6])
    with m.em(x, y - 1.5, z, ry=yaw):
        cc = cor(CORES[int(r.integers(8))]) if r.random() < 0.7 else cor("#c2805f")
        m.caixa(-w / 2, 0, -d / 2, w / 2, h + 1.5, d / 2, "reboco" if r.random() < 0.7 else "tijolo", cc, sem="dn")
        for q in (-1, 1):
            for n in range(int(h // 2.6)):
                m.quad((q * w / 4 - 0.6, 3.6 + n * 2.6, d / 2 + 0.03), (q * w / 4 + 0.6, 3.6 + n * 2.6, d / 2 + 0.03),
                       (q * w / 4 + 0.6, 2.4 + n * 2.6, d / 2 + 0.03), (q * w / 4 - 0.6, 2.4 + n * 2.6, d / 2 + 0.03), "liso", "#2c3a48", brilho=0.5)


def predio(m, r, x, z, yaw=-90):
    w, d, n = r.uniform(12, 18), r.uniform(12, 16), int(r.integers(4, 13))
    cc = ["#e9dcc4", "#d8c1a5", "#c9d4d6", "#e2c9b9", "#dfe3dc"][int(r.integers(5))]
    with m.em(x, -0.5, z, ry=yaw):
        h = n * 3.0 + 1.5
        m.caixa(-w / 2, 0, -d / 2, w / 2, h, d / 2, "reboco", cc, sem="dn")
        m.caixa(-w / 5, h, -d / 5, w / 5, h + 2.6, d / 5, "reboco", 0.85, sem="d")
        for i in range(n):
            y = 1.6 + i * 3.0
            m.quad((-w / 2 + 1, y + 1.5, d / 2 + 0.04), (w / 2 - 1, y + 1.5, d / 2 + 0.04), (w / 2 - 1, y, d / 2 + 0.04), (-w / 2 + 1, y, d / 2 + 0.04), "liso", "#39485a", brilho=0.6)
            m.caixa(-w / 2 - 0.1, y - 0.5, d / 2, w / 2 + 0.1, y - 0.3, d / 2 + 0.5, "liso", 0.9, sem="dnew")
            for s in (-1, 1):
                x0 = s * (w / 2 + 0.04)
                p = [(x0, y + 1.4, -s * -3.5), (x0, y + 1.4, -s * 3.5), (x0, y, -s * 3.5), (x0, y, -s * -3.5)]
                m.quad(*p, "liso", "#39485a", brilho=0.6)


def serra(m, r0, h, a0, a1, tom, fase, n=70, base=-3.0):
    """Faixa de montanhas em arco; ângulo 0 = leste, 90 = sul."""
    P, C, I = [], [], []
    t0, t1 = cor(tom), cor(tom) * 0.8
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        f = 0.55 + 0.30 * math.sin(a * 5 + fase) + 0.22 * math.sin(a * 11 + fase * 2.1) + 0.08 * math.sin(a * 29)
        borda = min(1.0, 6 * min(i, n - i) / n)
        alt = max(h * f * borda, 0.5)
        for k, (dr, dy) in enumerate(((0, 0), (h * 0.5, 0.45), (h * 1.0, 0.85), (h * 1.25, 1.0))):
            rr = r0 + dr + 5 * math.sin(a * 37 + k)
            P.append((math.cos(a) * rr, base + alt * dy, math.sin(a) * rr))
            C.append(t1 * (1 - dy) + t0 * dy)
        if i:
            for k in range(3):
                p, q = (i - 1) * 4 + k, i * 4 + k
                I += [(p, q, p + 1), (q, q + 1, p + 1)]
    m.crua(P, I, "grama", np.array(C))


def malha():
    m, r = Malha(), np.random.default_rng(31)
    # Morro oeste e norte cobertos de casinhas viradas para a vila.
    for _ in range(150):
        if r.random() < 0.45:
            x, z = r.uniform(-188, -156), r.uniform(-110, 16)
            m_y, yaw = morro(x, z), 90 + r.uniform(-25, 25)
        else:
            x, z = r.uniform(-150, 145), r.uniform(-188, -154)
            m_y, yaw = morro(x, z), r.uniform(-25, 25)
        casinha(m, r, x, m_y, z, yaw)
    # Chão até a serra, para o céu não aparecer por baixo.
    m.quad((-600, -2.2, -600), (600, -2.2, -600), (600, -2.2, 120), (-600, -2.2, 120), "grama", 0.8)
    m.quad((-330, -0.05, 24), (-150, -0.05, 24), (-150, -0.05, 112), (-330, -0.05, 112), "grama", 0.8)
    m.quad((150, -0.05, -190), (330, -0.05, -190), (330, -0.05, 112), (150, -0.05, 112), "grama", 0.8)
    for z in np.arange(-150, 100, 21.0):
        predio(m, r, 172 + r.uniform(-3, 8), z + r.uniform(-2, 2))
        predio(m, r, 205 + r.uniform(-3, 10), z + 10)
    serra(m, 270, 70, -165, 28, "#5f7d4e", 1.0)
    serra(m, 400, 125, -175, 32, "#6f8a72", 2.4)
    serra(m, 300, 60, 150, 200, "#5f7d4e", 0.4, 24)
    for x, z, h, w in ((-120, 330, 62, 42), (-78, 350, 30, 50), (90, 380, 22, 70), (210, 340, 46, 48), (10, 420, 14, 60)):
        with m.em(x, -3, z):                      # ilhas
            prof = [(w * math.sqrt(max(1 - t ** 2.4, 0)) * (1 + 0.09 * math.sin(t * 7 + w)), h * t) for t in np.array([0, 0.25, 0.5, 0.7, 0.85, 0.95, 1.0])]
            m.torno(prof, 16, "grama", "#6d8a5c")
    return m.juntar()
