"""Prepara a malha para o ajuste de porte (o shader engorda cada vértice pela normal).

Na barra das roupas a normal de luz não serve: a borda olha para fora da abertura e o
forro olha para dentro, e a barra se soltava do pano. Aqui a borda passa a ter a normal do
pano e o forro ganha uma marca em UV2.y para o shader inverter a dele. (A tangente serviria
para a borda, mas no vertex() do GL Compatibility ela chega errada em malha com pele.)"""
import numpy as np

PANO, FORRO = 0.0, 0.125


def _unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def barras(p):
    p.direcao = np.full(p.T.shape, PANO)
    tipo = p.face_tipo
    if not tipo.any():
        return
    fora = np.zeros_like(p.V)
    for t, s in ((0, 1.0), (2, -1.0)):
        m = tipo == t
        for k in range(3):
            np.add.at(fora, p.T[m][:, k], p.N[m][:, k] * s)
    fora = _unit(fora)
    m = (tipo == 1) | (tipo == 3)
    p.N[m] = fora[p.T[m]]
    p.direcao[tipo == 2] = FORRO


def tornozelo(nome, p):
    """Perto do pé a perna e a calça engordam menos: o sapato quase não muda."""
    if nome == "pele_pernas" or nome.startswith("bottom_"):
        baixo = 0.2 if nome == "pele_pernas" else 0.45
        t = np.clip((p.V[:, 2] - 0.23) / 0.14, 0, 1)
        p.uv2[:, 0] = baixo + (p.uv2[:, 0] - baixo) * t * t * (3 - 2 * t)
