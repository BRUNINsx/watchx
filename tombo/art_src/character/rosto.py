"""Olhos, pálpebras e sobrancelhas, com os morfos de expressão."""
import numpy as np

import sdf
from atlas import REG
from formas_corpo import OLHO, OLHO_R, cabeca
from peca import FIXA, SEL_OLHO, TINTA_A, TINTA_B, Peca, junta

GIRO = 9.0  # cada olho aponta um pouco para fora, acompanhando a curva do rosto
CIL = (0.17, 0.10, 0.08)

# Borda das pálpebras em graus de elevação no globo; t = -1 (canto interno) .. 1 (externo).
PALPEBRAS = {
    "": (lambda t: 33 - 22 * t * t - 2 * t, lambda t: -40 + 12 * t * t),
    "piscar": (lambda t: -25 + 9 * t * t, lambda t: -27 + 9 * t * t),
    "semi": (lambda t: 5 - 3 * t * t - 3 * t, lambda t: -34 + 6 * t * t),
    "arregalado": (lambda t: 66 - 12 * t * t, lambda t: -64 + 10 * t * t),
    "sorriso": (lambda t: 38 - 12 * t * t, lambda t: -9 - 20 * t * t),
}


def _globo(th, ph, esc):
    r = np.array(OLHO_R) * esc
    c = np.stack([np.sin(th) * np.cos(ph), -np.cos(th) * np.cos(ph), np.sin(ph)], -1)
    n = c / np.array(OLHO_R)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    R = sdf.rot(0, 0, GIRO)
    return np.array(OLHO) + (c * r) @ R.T, n @ R.T


def _grade(nl, nc, inv=False):
    T = []
    for i in range(nl - 1):
        for j in range(nc - 1):
            a, b, c, d = i * nc + j, i * nc + j + 1, (i + 1) * nc + j + 1, (i + 1) * nc + j
            T += [[a, b, c], [a, c, d]]
    T = np.array(T)
    return T[:, ::-1] if inv else T


def _orienta(p):
    a, b, c = (p.V[p.T[:, i]] for i in range(3))
    s = (np.cross(b - a, c - a) * p.N.mean(1)).sum(1) < 0
    p.T[s] = p.T[s][:, ::-1]
    p.N[s] = p.N[s][:, ::-1]
    p.UV[s] = p.UV[s][:, ::-1]
    return p


def globo():
    th = np.radians(np.linspace(-88, 88, 13))
    ph = np.radians(np.linspace(-80, 80, 11))
    TH, PH = np.meshgrid(th, ph)
    V, N = _globo(TH.ravel(), PH.ravel(), 1.0)
    T = _grade(len(ph), len(th))
    p = Peca(V, T, N[T], "rigido")
    loc = np.stack([np.sin(TH.ravel()) * np.cos(PH.ravel()), np.sin(PH.ravel())], 1)
    k = 0.32  # o globo ocupa 64% da célula: sobra para o olhar andar
    p.projeta_uv(REG["olho_0"], 0.5 + loc[:, 0] * k, 0.5 + loc[:, 1] * k * OLHO_R[2] / OLHO_R[0], np.ones(len(T), bool))
    p.pinta((1, 1, 1), FIXA, 0.0)
    # Sombra da pálpebra no branco do olho.
    p.tinge((0.70, 0.68, 0.74), np.clip((loc[:, 1] - 0.18) / 0.5, 0, 1))
    p.uv2[:, 1] = SEL_OLHO
    return _orienta(p)


def palpebra(cima):
    nc = 13
    t = np.linspace(-1, 1, nc)
    th = np.radians(t * 92)

    def monta(nome):
        borda = PALPEBRAS[nome][0 if cima else 1](t)
        base = 86.0 if cima else -86.0
        s = 1 if cima else -1
        linhas = []
        for k in (0.0, 0.38, 0.72):
            linhas.append((base + (borda + s * 3.8 - base) * k, 1.055))
        linhas.append((borda + s * 3.8, 1.060))
        if cima:  # linha dos cílios: faixa escura com aresta própria
            linhas.append((borda + 3.8, 1.062))
            linhas.append((borda, 1.075))
        else:
            linhas.append((borda, 1.050))
        linhas.append((borda - s * 1.0, 0.985))
        Vs, Ns = [], []
        for f, e in linhas:
            a, n = _globo(th, np.radians(f), e)
            Vs.append(a)
            # Pálpebra recebe luz como o rosto em volta, não como uma bola saltada.
            n = n * 0.45 + np.array([0.12, -0.85, 0.25])
            Ns.append(n / np.linalg.norm(n, axis=1, keepdims=True))
        return np.concatenate(Vs), np.concatenate(Ns), len(linhas)
    V, N, nl = monta("")
    T = _grade(nl, nc)
    if cima:  # sem faces entre a última linha de pele e a primeira do cílio (mesma posição)
        fx = T // nc
        T = T[~((fx.min(1) == 3) & (fx.max(1) == 4))]
    p = Peca(V, T, N[T], "rigido")
    p.pinta((0.95, 0.89, 0.87) if cima else (0.98, 0.85, 0.81), TINTA_A, 0.0)
    if cima:
        p.cor[4 * nc:, :3] = CIL
        p.cor[4 * nc:, 3] = FIXA
    for nome in PALPEBRAS:
        if nome:
            p.morfos[nome] = monta(nome)[0] - V
    return _orienta(p)


def superficie(x, z, f):
    """y da frente do rosto em (x, z)."""
    a, b = np.full_like(x, -0.20), np.full_like(x, -0.02)
    for _ in range(28):
        m = (a + b) / 2
        d = f(np.stack([x, m, z], 1))
        a, b = np.where(d > 0, m, a), np.where(d > 0, b, m)
    return (a + b) / 2


SOBR = {
    "": lambda t: 0.013 * np.sin(np.pi * (0.18 + 0.70 * t)) - 0.004 * t,
    "sobr_alta": lambda t: 0.017 + 0.017 * np.sin(np.pi * (0.15 + 0.75 * t)) - 0.004 * t,
    "sobr_brava": lambda t: -0.013 + 0.027 * t - 0.010 * t * t,
    "sobr_triste": lambda t: 0.020 - 0.030 * t + 0.006 * np.sin(np.pi * t),
}


def sobrancelha(fcab):
    nt, nr = 9, 6
    t = np.linspace(0, 1, nt)

    def monta(nome):
        dz = SOBR[nome](t)
        x = 0.0185 + 0.0690 * t - (0.004 if nome == "sobr_brava" else 0)
        z = 1.7365 + dz
        y = superficie(x, z, fcab)
        meia = 0.0100 * (1 - 0.62 * t ** 1.6) * np.where(t == 0, 0.72, 1)
        gros = 0.0068 * (1 - 0.4 * t)
        V, N = [], []
        for i in range(nt):
            j0, j1 = max(i - 1, 0), min(i + 1, nt - 1)
            tg = np.array([x[j1] - x[j0], y[j1] - y[j0], z[j1] - z[j0]])
            tg /= np.linalg.norm(tg)
            fora = sdf.gradiente(fcab, np.array([[x[i], y[i], z[i]]]))[0]
            up = np.cross(tg, fora)
            up *= np.sign(up[2])
            for k in range(nr):
                a = 2 * np.pi * k / nr
                d = up * np.cos(a) * meia[i] + fora * np.sin(a) * gros[i]
                V.append(np.array([x[i], y[i], z[i]]) + fora * 0.0015 + d)
                N.append(up * np.cos(a) / meia[i] + fora * np.sin(a) / gros[i])
        V, N = np.array(V), np.array(N)
        # Pontas fechadas num vértice.
        V = np.vstack([V, V[:nr].mean(0) - [0.004, 0, 0], V[-nr:].mean(0) + [0.004, 0, 0]])
        N = np.vstack([N, [-1, 0, 0], [1, 0, 0]])
        return V, N / np.linalg.norm(N, axis=1, keepdims=True)
    V, N = monta("")
    T = []
    for i in range(nt - 1):
        for k in range(nr):
            a, b = i * nr + k, i * nr + (k + 1) % nr
            T += [[a, b, b + nr], [a, b + nr, a + nr]]
    for k in range(nr):
        T += [[nt * nr, k, (k + 1) % nr], [nt * nr + 1, (nt - 1) * nr + k, (nt - 1) * nr + (k + 1) % nr]]
    T = np.array(T)
    p = Peca(V, T, N[T], "rigido").pinta((1, 1, 1), TINTA_B, 0.0)
    for nome in SOBR:
        if nome:
            p.morfos[nome] = monta(nome)[0] - V
    return _orienta(p)


def monta_rosto():
    f = cabeca()
    esq = [globo(), palpebra(True), palpebra(False)]
    so = sobrancelha(f)
    lados = []
    for p in esq:
        lados += [p, p.espelhada()]
    # Sobrancelha torta: só a do lado esquerdo sobe, a outra desce.
    d = so.espelhada()
    so.morfos["sobr_torta"] = so.morfos["sobr_alta"] * 1.0
    d.morfos["sobr_torta"] = d.morfos["sobr_brava"] * 0.55
    # O espelho troca o olho inteiro, mas a íris (brilho) deve ficar do mesmo lado.
    g = lados[1]
    x0, _, x1, _ = REG["olho_0"]
    g.UV[..., 0] = x0 + x1 - g.UV[..., 0]
    return junta(*lados, so, d).pesa("rigido", suave=0)
