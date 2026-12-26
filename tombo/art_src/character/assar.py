"""Assa o detalhe fino (dobra, costura, fio, poro) do campo de distância num atlas próprio.

A malha do jogo é baixa; o campo de distância não tem limite de detalhe. Para cada texel
do desdobramento: posição na malha -> superfície do campo -> normal do campo detalhado,
escrita na base tangente do vértice. Canais: A = normal x, G = normal y, R = claridade
(0,5 = igual), B = rugosidade (0,5 = igual).
"""
import bpy
import numpy as np
from scipy.ndimage import distance_transform_edt

import comum
import sdf

LADO = 2048
NEUTRO = (0.5, 0.5, 0.5, 0.5)
# Retângulos quadrados em pixels: x, y, lado. Peça simétrica assa só a metade esquerda.
CEL = {
    "pele_cabeca": (0, 0, 512), "pele_bracos": (512, 0, 512),
    **{n: (1024 + 256 * (i % 4), 256 * (i // 4), 256) for i, n in enumerate(
        ["pele_pernas", "pele_maos", "hat_bone", "hair_curto", "hair_topete", "hair_cacheado", "hair_comprido", "hair_moicano"])},
    "top_camiseta": (0, 512, 512), "top_moletom": (512, 512, 512), "top_colete": (1024, 512, 512), "top_camisa": (1536, 512, 512),
    "top_jaqueta": (0, 1024, 512), "bottom_calca": (512, 1024, 512), "bottom_bermuda": (1024, 1024, 512), "bottom_cargo": (1536, 1024, 512),
    "bottom_moletom": (0, 1536, 512),
    **{n: (512 + 384 * i, 1536, 384) for i, n in enumerate(["shoes_tenis", "shoes_bota", "shoes_cano_alto", "shoes_chinelo"])},
    **{n: (512 + 128 * i, 1920, 128) for i, n in enumerate(
        ["hair_curto_chapeu", "hair_topete_chapeu", "hair_cacheado_chapeu", "hair_comprido_chapeu", "hair_moicano_chapeu", "hat_capacete", "hat_palha", "hat_cone"])},
    "neutro": (2016, 2016, 32),
}
UV_NEUTRO = ((2016 + 16) / LADO, (2016 + 16) / LADO)


def _desdobra(V, T, margem):
    """Smart UV do Blender: ilhas planas, empacotadas em 0..1."""
    ob = comum.objeto("_uv", V, T)
    comum.ativa(ob)
    ob.data.uv_layers.new(name="u")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=np.radians(72), island_margin=margem, area_weight=0.2, correct_aspect=False, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(T) * 6)
    ob.data.uv_layers[0].data.foreach_get("uv", uv)
    bpy.data.objects.remove(ob)
    uv = uv.reshape(-1, 3, 2)
    lo, hi = uv.reshape(-1, 2).min(0), uv.reshape(-1, 2).max(0)
    return (uv - lo) / (hi - lo).max()


def tangentes(p, faces):
    """Base tangente por canto (média nos cantos que dividem vértice e UV)."""
    P, U = p.V[p.T[faces]], p.DUV[faces]
    e1, e2 = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]
    d1, d2 = U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    s = np.where(det < 0, -1.0, 1.0)
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * s[:, None]   # pesa pela área na textura
    chave = np.column_stack([p.T[faces].reshape(-1), np.round(U.reshape(-1, 2) * 1e5), np.repeat(s, 3)])
    _, inv = np.unique(chave, axis=0, return_inverse=True)
    ac = np.zeros((inv.max() + 1, 3))
    np.add.at(ac, inv.ravel(), np.repeat(t, 3, 0))
    N = p.N[faces].reshape(-1, 3)
    T = ac[inv.ravel()]
    T = T - (T * N).sum(1, keepdims=True) * N
    n = np.linalg.norm(T, axis=1, keepdims=True)
    T = np.where(n > 1e-9, T / np.maximum(n, 1e-9), np.cross(N, [0, 0, 1.0]))
    # v da textura desce: a bitangente que acompanha o v é cross(N, T) * w.
    b = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) * s[:, None]
    w = np.sign((np.cross(N, T) * np.repeat(b, 3, 0)).sum(1))
    w = np.repeat(np.where(w.reshape(-1, 3).sum(1) < 0, -1.0, 1.0), 3)
    p.TG[faces] = np.column_stack([T, w]).reshape(-1, 3, 4)


def _texels(U, lado):
    """Pixels cobertos por cada triângulo: (linha, coluna, triângulo, baricêntricas)."""
    L, C, F, B = [], [], [], []
    for i, t in enumerate(U * lado - 0.5):
        a, b, c = t
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        x0, y0 = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(t.max(0)).astype(int) + 1, lado - 1)
        X, Y = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        u = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
        v = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
        tol = 0.02
        m = (u >= -tol) & (v >= -tol) & (u + v <= 1 + tol)
        n = int(m.sum())
        L.append(Y[m]); C.append(X[m]); F.append(np.full(n, i)); B.append(np.stack([1 - u[m] - v[m], u[m], v[m]], 1))
    return np.concatenate(L), np.concatenate(C), np.concatenate(F), np.concatenate(B)


def detalha(p, nome, f, fd=None, lum=None, rug=None, sim=False, ao=0.75, eps=6e-4, escala_ao=1.0, ss=None):
    """Desdobra, cria tangentes e assa. Com sim=True trabalha na metade esquerda e espelha."""
    from peca import junta, solda, so_faces
    if sim:
        p = so_faces(p, (p.V[p.T][:, :, 0] > -1e-4).all(1))
    fd = fd or f
    fora = p.face_tipo == 0
    x, y, lado = CEL[nome]
    borda = 3.0 / lado
    U = _desdobra(p.V, p.T[fora], borda * 1.5) * (1 - 2 * borda) + borda
    p.DUV[fora] = np.stack([(x + U[..., 0] * lado) / LADO, (y + U[..., 1] * lado) / LADO], -1)
    tangentes(p, np.nonzero(fora)[0])
    ss = ss or (2 if lado < 512 else 1)      # peça pequena: amostra 2x e reduz, para o fio não serrilhar
    li, co, tr, B = _texels(U, lado * ss)
    idx = np.nonzero(fora)[0][tr]
    mix = lambda A: (A[idx] * B[:, :, None]).sum(1)
    un = lambda A: A / np.maximum(np.linalg.norm(A, axis=1, keepdims=True), 1e-9)
    P, N = mix(p.V[p.T]), un(mix(p.N))
    T = mix(p.TG[..., :3])
    T = un(T - (T * N).sum(1, keepdims=True) * N)
    Bt = np.cross(N, T) * p.TG[idx, 0, 3][:, None]
    for _ in range(3):
        d = np.clip(f(P), -0.012, 0.012)
        P = P - N * d[:, None]
    n = sdf.gradiente(fd, P, eps)
    k = np.stack([(n * T).sum(1), (n * Bt).sum(1), np.maximum((n * N).sum(1), 0.15)], 1)
    k = un(k)
    # Oclusão fina pelo próprio campo: distância que falta para o ar livre.
    base = fd(P)
    oc = np.zeros(len(P))
    for h, w in ((0.003, 0.34), (0.008, 0.33), (0.018, 0.33)):
        h *= escala_ao
        oc += w * np.clip((h - (fd(P + N * h) - base)) / h, 0, 1)
    c = 1 - ao * oc
    if lum is not None:
        c = c * lum(P, n)
    r = np.full(len(P), 0.5) if rug is None else 0.5 * rug(P, n)
    im = np.zeros((lado * ss, lado * ss, 4), np.float32)
    cheio = np.zeros((lado * ss, lado * ss), bool)
    im[li, co] = np.stack([np.clip(c * 0.5, 0, 1), k[:, 1] * 0.5 + 0.5, np.clip(r, 0, 1), k[:, 0] * 0.5 + 0.5], 1)
    cheio[li, co] = True
    i, j = distance_transform_edt(~cheio, return_distances=False, return_indices=True)
    im = im[i, j].reshape(lado, ss, lado, ss, 4).mean((1, 3))
    p.det[nome] = np.round(im * 255).astype(np.uint8)
    p.cobertura = cheio.mean()
    return solda(junta(p, p.espelhada())) if sim else p


def compoe(pecas, saida):
    from PIL import Image
    a = np.zeros((LADO, LADO, 4), np.uint8)
    a[:] = np.round(np.array(NEUTRO) * 255)
    for p in pecas:
        for nome, im in p.det.items():
            x, y, lado = CEL[nome]
            a[y:y + lado, x:x + lado] = im
    Image.fromarray(a, "RGBA").save(saida, optimize=True)
