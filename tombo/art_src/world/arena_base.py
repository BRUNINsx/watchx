"""Arena: campo de terra, mureta, arquibancadas em anel, túneis e cobertura."""
import math

import numpy as np

import kit_rua as k
from geo import cor

A, B, EXP = 80.0, 50.0, 3.2          # meia largura, meia profundidade e cantos do campo
MURO = 1.5
FILAS, PASSO, SOBE = 9, 1.15, 0.72   # fileiras, fundo e altura de cada degrau
FUNDO_ARQ = FILAS * PASSO + 1.6
TOPO = MURO + FILAS * SOBE
TUNEL = 7.0                          # meia largura dos portões (leste e oeste)
TERRA = (0.98, 0.74, 0.56)
NOITE, ROXO = "#1a2036", "#3a3566"
N = 64


def contorno(d=0.0, n=N):
    """Pontos do anel afastado d metros para fora, com normal e comprimento."""
    t = np.linspace(0, 2 * math.pi, 1441)
    f = lambda v, e: np.sign(v) * np.abs(v) ** (2 / e)
    P = np.stack([A * f(np.cos(t), EXP), B * f(np.sin(t), EXP)], 1)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    s = np.linspace(0, L[-1], n + 1)
    Q = np.stack([np.interp(s, L, P[:, i]) for i in (0, 1)], 1)
    T = np.roll(Q[:-1], -1, 0) - np.roll(Q[:-1], 1, 0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    M = np.stack([T[:, 1], -T[:, 0]], 1)
    M = np.vstack([M, M[:1]])
    return Q + M * d, M, s


def _aberto(p, q):
    """Trecho sobre o túnel: sem mureta nem assento baixo."""
    return abs(p[1] + q[1]) / 2 < TUNEL and abs(p[0]) > A * 0.8


def _anel(c, d0, y0, d1, y1, camada, cc, sup=None, det=False, brilho=0.0, uv=None, pula=True, dentro=True):
    """Faixa contínua entre dois afastamentos. uv=(v0, v1, metros) fixa recorte horizontal."""
    P0, _, s = contorno(d0)
    P1, _, _ = contorno(d1)
    m = c.d if det else c.b
    T = []
    for i in range(N):
        if pula and _aberto(P0[i], P0[i + 1]):
            continue
        a, b = (P0[i][0], y0, P0[i][1]), (P0[i + 1][0], y0, P0[i + 1][1])
        e, f = (P1[i + 1][0], y1, P1[i + 1][1]), (P1[i][0], y1, P1[i][1])
        q = [f, e, b, a] if dentro else [e, f, a, b]
        if uv:
            (nome, v0, v1, metros) = uv
            from camadas import PLACAS2
            px, py, pw, ph = PLACAS2[nome]
            x0 = (i * 0.37 + d0) % 0.5
            x1 = min(x0 + (s[i + 1] - s[i]) / metros, 1.0)
            r = ((px + pw * x0) / 1024, (py + ph * v0 + 1) / 1024, (px + pw * x1) / 1024, (py + ph * v1 - 1) / 1024)
            m.quad(*q, "placas2", cc, brilho, uv=r)
        else:
            m.quad(*q, camada, cc, brilho)
        T += [q[0], q[2], q[1], q[0], q[3], q[2]]
    if sup:
        c.triangulos(T, [(j, j + 1, j + 2) for j in range(0, len(T), 3)], sup)


def campo(c):
    c.colisor(-A - 40, -4, -B - 40, A + 40, 0, B + 40, "dirt")
    c.b.quad((-A - 16, 0, -B - 14), (A + 16, 0, -B - 14), (A + 16, 0, B + 14), (-A - 16, 0, B + 14), "terra", TERRA, div=9.0)
    # Marcas de pneu em oito e manchas de óleo.
    r = np.random.default_rng(6)
    for j, (ax, az, fx, fz) in enumerate(((58, 33, 1, 1), (50, 28, 1, 2), (64, 38, 1, 1))):
        t = np.linspace(0, 2 * math.pi, 90)
        P = np.stack([np.cos(t * fx + j) * ax, np.sin(t * fz + j * 0.7) * az], 1)
        for w in (-0.8, 0.8):
            for i in range(89):
                if (i // 9 + j) % 3 == 0:
                    continue
                d = P[i + 1] - P[i]
                n = np.array([-d[1], d[0]]) / max(np.linalg.norm(d), 1e-6)
                a, b = P[i] + n * w, P[i + 1] + n * w
                h = n * 0.14
                q = [(a[0] - h[0], 0.008, a[1] - h[1]), (b[0] - h[0], 0.008, b[1] - h[1]), (b[0] + h[0], 0.008, b[1] + h[1]), (a[0] + h[0], 0.008, a[1] + h[1])]
                c.d.quad(*q, "terra", (0.62, 0.45, 0.34))
    for _ in range(14):
        with c.em(r.uniform(-60, 60), 0.012, r.uniform(-36, 36)):
            c.d.disco(r.uniform(0.4, 1.3), 0, 11, "liso", (0.24, 0.20, 0.18), brilho=0.5)


def arquibancada(c):
    # Mureta com propaganda e pneus no pé.
    _anel(c, 0, 0, 0, MURO, "concreto", (0.80, 0.80, 0.86), "concrete")
    _anel(c, 0, MURO, 0.7, MURO, "concreto", (0.9, 0.9, 0.95), "concrete")
    P, M, s = contorno(-0.03)
    for i in range(N):
        if _aberto(P[i], P[i + 1]):
            continue
        m = (P[i] + P[i + 1]) / 2
        with c.em(m[0], 0.78, m[1], ry=math.degrees(math.atan2(-M[i][0] - M[i + 1][0], -M[i][1] - M[i + 1][1]))):
            L = s[i + 1] - s[i]
            c.d.placa("anuncio_" + "abcd"[(i // 2) % 4] if i % 2 == 0 else "faixa", 0, 0, 0.02, L * 0.99, 0.98 if i % 2 == 0 else 0.6, brilho=1.10 if i % 2 == 0 else 0.0)
    # Guarda-corpo sobre a mureta.
    for y in (0.5, 1.0):
        P, _, _ = contorno(0.35)
        for i in range(N):
            if not _aberto(P[i], P[i + 1]):
                c.d.tubo([(P[i][0], MURO + y, P[i][1]), (P[i + 1][0], MURO + y, P[i + 1][1])], 0.03, 4, "metal", "#c9ced2")
    cores = ["#3f4a86", "#8f3140", "#3f4a86", "#a07a2a"]
    for f in range(FILAS):
        d, y = 0.7 + f * PASSO, MURO + f * SOBE
        _anel(c, d, y, d, y + SOBE, "concreto", cor(cores[f % 4]) * 1.0, "concrete")
        _anel(c, d, y + SOBE, d + PASSO, y + SOBE, "concreto", (0.62, 0.62, 0.72), "concrete")
        # A torcida: uma fileira do recorte "publico" de pé em cada degrau.
        j = f % 4
        _anel(c, d + 0.62, y + SOBE, d + 0.62, y + SOBE + 0.92, "", 1.0, None, False, 1.22, ("publico", j / 4, (j + 1) / 4, 14.0))
    # Parede do fundo, com faixa de luz.
    d = 0.7 + FILAS * PASSO
    _anel(c, d, TOPO, d, TOPO + 3.2, "concreto", cor(ROXO), "concrete", pula=False)
    _anel(c, d - 0.03, TOPO + 2.7, d - 0.03, TOPO + 2.95, "liso", "#ffd27a", None, True, 1.9, pula=False)
    _anel(c, d, TOPO + 3.2, d + 0.8, TOPO + 3.2, "concreto", 0.8, "concrete", pula=False)
    _anel(c, d + 0.8, 0, d + 0.8, TOPO + 3.2, "concreto", cor(ROXO) * 0.8, None, pula=False, dentro=False)


def tuneis(c):
    """Portões leste e oeste por onde entram os carros."""
    for s in (-1, 1):
        with c.em(s * A, 0, 0, ry=-90 * s):              # local: +Z para dentro do campo, X ao longo do muro
            w, h, f = TUNEL, 6.2, FUNDO_ARQ
            for x in (-1, 1):
                x0, x1 = sorted((x * (w + 0.2), x * (w + 1.6)))
                c.solido(x0, 0, -f, x1, TOPO, 0.4, "concreto", cor(ROXO) * 1.15, "concrete", sem="d", div=3.0)
                for y in np.arange(0.4, 5.2, 0.9):
                    c.d.caixa(x * (w + 0.18) - 0.03, y, 0.0, x * (w + 0.18) + 0.03, y + 0.45, 0.42, "liso", "#ffc21a", brilho=1.5, sem="")
            c.solido(-w - 0.3, h, -f, w + 0.3, TOPO, 0.4, "concreto", cor(ROXO) * 1.15, "concrete", div=3.0)
            c.solido(-w - 0.3, 0, -f - 0.6, w + 0.3, h, -f, "ondulado", "#4a4f63", "metal", gira=True)
            c.d.placa("arena", 0, (h + TOPO) / 2 + 0.05, 0.42, 7.0, 1.6, brilho=1.7)
            for z in (-3, -7):
                c.d.caixa(-w + 0.6, h - 0.1, z - 0.15, w - 0.6, h - 0.01, z + 0.15, "liso", "#cfe4ff", brilho=2.6, sem="u")
            with c.em(0, 0.02, -1.0, rx=-90):
                c.d.placa("faixa", 0, 0, 0, 2 * w, 1.0)


def cobertura(c):
    """Marquises dos lados longos com treliça e fileira de refletores."""
    d = 0.7 + FILAS * PASSO
    for s in (-1, 1):
        z0, z1 = s * (B + d + 0.4), s * (B + d - 8.5)
        Y0, Y1 = TOPO + 5.4, TOPO + 7.2
        q = [(-56, Y0, z0), (56, Y0, z0), (56, Y1, z1), (-56, Y1, z1)]
        q = q if s < 0 else q[::-1]
        c.b.quad(*q, "ondulado", "#8f96b8", div=8.0, dupla=True, gira=True)
        c.convexo([(x, y + e, z) for x in (-56, 56) for y, z in ((Y0, z0), (Y1, z1)) for e in (0, 0.15)], "metal")
        for x in np.arange(-54, 55, 18.0):
            c.solido(x - 0.25, TOPO + 3.2, s * (B + d + 0.45) - 0.25, x + 0.25, Y0, s * (B + d + 0.45) + 0.25, "metal", "#5a6168", "metal", sem="ud")
            for a, b in (((Y0 - 1.6, z0), (Y1 - 0.5, z1)), ((Y0, z0), (Y1 - 0.5, z1))):
                c.b.tubo([(x, *a), (x, *b)], 0.08, 5, "metal", "#7a82a0")
        zf = z1 - s * 0.05
        c.b.caixa(-56, Y1 - 0.85, min(zf, zf + s * 0.35), 56, Y1 + 0.1, max(zf, zf + s * 0.35), "metal", "#5a6168")
        with c.em(0, Y1 - 0.4, zf - s * 0.04, ry=180 if s > 0 else 0):
            for x in np.arange(-52, 53, 5.2):
                c.d.caixa(x - 1.1, -0.30, 0.0, x + 1.1, 0.30, 0.12, "liso", "#f4f8ff", brilho=4.0, sem="n")


def torres(c):
    """Quatro torres de refletor nos cantos: o que se vê da arena de longe."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z, h = sx * (A + 13), sz * (B + 9), 27.0
            with c.em(x, 0, z, ry=math.degrees(math.atan2(-x, -z))):
                for a, b in ((-0.9, -0.9), (0.9, -0.9), (0.9, 0.9), (-0.9, 0.9)):
                    c.b.tubo([(a, 0, b), (a * 0.5, h, b * 0.5)], 0.10, 5, "metal", "#8d94ac")
                for q in range(9):
                    y0, y1 = q * h / 9, (q + 1) * h / 9
                    w0, w1 = 0.9 - 0.4 * y0 / h, 0.9 - 0.4 * y1 / h
                    for f in range(4):
                        with c.em(0, 0, 0, ry=f * 90):
                            c.d.tubo([(-w0, y0, w0), (w1, y1, w1)], 0.035, 3, "metal", "#8d94ac")
                c.colisor(-0.8, 0, -0.8, 0.8, h, 0.8, "metal")
                with c.em(0, h + 1.6, 0.4, rx=22):
                    c.b.caixa(-3.6, -2.0, -0.25, 3.6, 2.0, 0, "metal", "#5a6168", b=0.05)
                    for i in range(5):
                        for j in range(3):
                            with c.em(-2.8 + i * 1.4, -1.25 + j * 1.25, 0.02, rx=90):
                                c.b.disco(0.52, 0, 10, "liso", "#f6f9ff", brilho=5.0)


def telao(c):
    """Telão do leste, em pórtico sobre o túnel; passarela atrás dele."""
    with c.em(A + 5.0, 0, 0, ry=-90):
        y0, w, h = TOPO + 1.2, 11.0, 12.4
        for x in (-w - 0.6, w + 0.6):
            c.solido(x - 0.4, TOPO - 0.2, -0.6, x + 0.4, y0 + h + 1.4, 0.2, "metal", "#5a6168", "metal", b=0.05, sem="d")
        c.solido(-w - 0.4, y0 - 0.4, -0.7, w + 0.4, y0 + h + 0.4, 0.0, "metal", "#22252f", "metal", b=0.08)
        c.b.placa("telao", 0, y0 + h / 2, 0.03, 2 * w - 0.4, h - 0.2, brilho=1.95)
        c.d.placa("arena", 0, y0 + h + 1.25, 0.1, 6.6, 1.65, brilho=1.7)


def limites(c):
    x, z = A + 12.5, B + 12.5
    for a in ((x, -2, -z - 4, x + 4, 60, z + 4), (-x - 4, -2, -z - 4, -x, 60, z + 4), (-x, -2, z, x, 60, z + 4), (-x, -2, -z - 4, x, 60, -z)):
        c.colisor(*a, "limite")


def montar(c):
    campo(c)
    arquibancada(c)
    tuneis(c)
    cobertura(c)
    torres(c)
    telao(c)
    limites(c)
