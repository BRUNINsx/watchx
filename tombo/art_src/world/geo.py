"""Malha acumulada com UV em metros, cor, camada de textura e quina chanfrada.

Eixos do Godot: +X direita, +Y cima, -Z frente. Cores em sRGB 0..1.
"""
import math

import numpy as np

from camadas import CAMADAS, PLACAS, PLACAS2

FACES = {  # letra -> (normal, eixo u, eixo v)
    "u": ((0, 1, 0), (1, 0, 0), (0, 0, 1)), "d": ((0, -1, 0), (1, 0, 0), (0, 0, -1)),
    "s": ((0, 0, 1), (1, 0, 0), (0, -1, 0)), "n": ((0, 0, -1), (-1, 0, 0), (0, -1, 0)),
    "e": ((1, 0, 0), (0, 0, -1), (0, -1, 0)), "w": ((-1, 0, 0), (0, 0, 1), (0, -1, 0)),
}

VIZINHA = {n: f for f, (n, _u, _v) in FACES.items()}


def cor(c):
    """'#rrggbb', cinza 0..1 ou tupla -> vetor sRGB."""
    if isinstance(c, str):
        return np.array([int(c[i:i + 2], 16) / 255.0 for i in (1, 3, 5)], np.float32)
    if np.isscalar(c):
        return np.full(3, c, np.float32)
    return np.asarray(c, np.float32)


def rot(eixo, graus):
    a = math.radians(graus)
    c, s = math.cos(a), math.sin(a)
    m = np.eye(4)
    if eixo == "x":
        m[1:3, 1:3] = [[c, -s], [s, c]]
    elif eixo == "y":
        m[0, 0], m[0, 2], m[2, 0], m[2, 2] = c, s, -s, c
    else:
        m[:2, :2] = [[c, -s], [s, c]]
    return m


def mover(x, y, z):
    m = np.eye(4)
    m[:3, 3] = (x, y, z)
    return m


class Malha:
    pe = None                                  # altura local do chão ao pé das paredes, ou None

    def __init__(self):
        self.partes = []          # (pos, nrm, uv, cam, brilho, cor, idx)
        self.pilha = [np.eye(4)]
        self.uv_desloca = np.zeros(2)
        self.uv_escala = 1.0         # >1 estica a textura em rochas e paredões grandes

    # --- transformação ---
    @property
    def m(self):
        return self.pilha[-1]

    def em(self, x=0.0, y=0.0, z=0.0, ry=0.0, rx=0.0, rz=0.0, s=None):
        t = self.m @ mover(x, y, z)
        if ry:
            t = t @ rot("y", ry)
        if rx:
            t = t @ rot("x", rx)
        if rz:
            t = t @ rot("z", rz)
        if s is not None:
            t = t @ np.diag([*(s if hasattr(s, "__len__") else (s, s, s)), 1.0])
        return _Escopo(self, t)

    # --- entrada crua ---
    def add(self, pos, nrm, uv, idx, camada, c, brilho=0.0):
        pos, nrm = np.asarray(pos, np.float64), np.asarray(nrm, np.float64)
        m3 = self.m[:3, :3]
        p = pos @ m3.T + self.m[:3, 3]
        n = nrm @ np.linalg.inv(m3)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        idx = np.asarray(idx, np.int64).reshape(-1, 3)
        if np.linalg.det(m3) < 0:
            idx = idx[:, ::-1]
        k = len(p)
        c = cor(c)
        cc = np.broadcast_to(c, (k, 3)) if c.ndim == 1 else c
        if self.pe is not None and camada in ("reboco", "tijolo") and np.ndim(brilho) == 0 and brilho == 0:
            # Parede de rua: o shader suja o pé e escorre umidade pela altura.
            brilho = -np.clip(pos[:, 1] - self.pe + 0.08, 0.06, 60.0)
        self.partes.append((p.astype(np.float32), n.astype(np.float32), np.asarray(uv, np.float32),
                            np.full(k, CAMADAS[camada][0], np.float32), np.full(k, brilho, np.float32),
                            cc.astype(np.float32), idx))

    def _uv(self, pos, u, v, camada):
        t = CAMADAS[camada][1]
        return np.stack([pos @ np.asarray(u, float), pos @ np.asarray(v, float)], 1) / t + self.uv_desloca

    # --- primitivas ---
    def caixa(self, x0, y0, z0, x1, y1, z1, camada="liso", c=1.0, b=0.0, sem="", brilho=0.0, div=None, gira=False):
        """Caixa por cantos. b = chanfro com normal suavizada (24 vértices).
        sem = faces omitidas ("udnsew"). div = subdivide faces grandes (para a oclusão)."""
        lo, hi = np.array([x0, y0, z0], float), np.array([x1, y1, z1], float)
        b = 0.0 if div else min(b, float((hi - lo).min()) * 0.45)
        cen, meia = (lo + hi) / 2, (hi - lo) / 2
        cantos = {}
        P, N, U, I, base = [], [], [], [], 0
        for f, (n, u, v) in FACES.items():
            if f in sem:
                continue
            n, u, v = (np.array(a, float) for a in (n, u, v))
            hu, hv = abs(u) @ meia, abs(v) @ meia
            nu = nv = 1
            if div:
                nu, nv = max(1, round(2 * hu / div)), max(1, round(2 * hv / div))
            # Face vizinha omitida não tem chanfro: a borda vai até o fim.
            rec = [b if VIZINHA[tuple(e.astype(int))] not in sem else 0.0 for e in (-u, u, -v, v)]
            su = np.linspace(-hu + rec[0], hu - rec[1], nu + 1)
            sv = np.linspace(-hv + rec[2], hv - rec[3], nv + 1)
            gu, gv = np.meshgrid(su, sv)
            p = cen + n * (abs(n) @ meia) + gu.reshape(-1, 1) * u + gv.reshape(-1, 1) * v
            uu, vv = (v, u) if gira else (u, v)
            P.append(p)
            N.append(np.repeat(n[None], len(p), 0))
            U.append(self._uv(p, uu, vv, camada))
            for j in range(nv):
                for i in range(nu):
                    a = base + j * (nu + 1) + i
                    I += [(a, a + nu + 1, a + 1), (a + 1, a + nu + 1, a + nu + 2)]
            if b > 0:
                for i, j, k in ((0, 0, 0), (nu, 0, 1), (0, nv, 2), (nu, nv, 3)):
                    s = np.sign(p[j * (nu + 1) + i] - cen)
                    cantos.setdefault(tuple(s.astype(int)), {})[f] = base + j * (nu + 1) + i
            base += len(p)
        if b > 0 and not div:
            I += self._chanfro(cantos, np.concatenate(P), np.concatenate(N))
        if P:
            self.add(np.concatenate(P), np.concatenate(N), np.concatenate(U), I, camada, c, brilho)

    @staticmethod
    def _chanfro(cantos, P, N):
        I = []

        def tri(a, b, c):
            nf = np.cross(P[b] - P[a], P[c] - P[a])
            I.append((a, b, c) if nf @ (N[a] + N[b] + N[c]) > 0 else (a, c, b))
        chaves = list(cantos)
        for s in chaves:
            v = list(cantos[s].values())
            if len(v) == 3:
                tri(*v)
        for s in chaves:
            for eixo in range(3):
                if s[eixo] != -1:
                    continue
                t = tuple(1 if i == eixo else s[i] for i in range(3))
                if t not in cantos:
                    continue
                com = [f for f in cantos[s] if f in cantos[t]]
                if len(com) == 2:
                    a, b = cantos[s][com[0]], cantos[s][com[1]]
                    c, d = cantos[t][com[0]], cantos[t][com[1]]
                    tri(a, b, c)
                    tri(b, d, c)
        return I

    def quad(self, p0, p1, p2, p3, camada="liso", c=1.0, brilho=0.0, div=None, uv=None, gira=False, dupla=False):
        """Quadrilátero p0→p1 (u) p0→p3 (v), visto de frente no sentido horário da imagem
        (p0 alto-esq, p1 alto-dir, p2 baixo-dir, p3 baixo-esq). uv=(u0,v0,u1,v1) fixa o recorte."""
        p = [np.asarray(q, float) for q in (p0, p1, p2, p3)]
        lu, lv = np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[3] - p[0])
        nu, nv = (max(1, round(lu / div)), max(1, round(lv / div))) if div else (1, 1)
        s, t = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
        s, t = s.reshape(-1, 1), t.reshape(-1, 1)
        P = (1 - t) * ((1 - s) * p[0] + s * p[1]) + t * ((1 - s) * p[3] + s * p[2])
        n = np.cross(p[3] - p[0], p[1] - p[0])
        if np.linalg.norm(n) < 1e-9:
            n = np.cross(p[2] - p[0], p[1] - p[0])
        if uv is not None:
            U = np.hstack([uv[0] + s * (uv[2] - uv[0]), uv[1] + t * (uv[3] - uv[1])])
        else:
            k = CAMADAS[camada][1]
            U = np.hstack([s * lu, t * lv]) / k
            if gira:
                U = U[:, ::-1]
            U = U + self.uv_desloca
        I = []
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i
                I += [(a, a + nu + 1, a + 1), (a + 1, a + nu + 1, a + nu + 2)]
        N = np.repeat((n / max(np.linalg.norm(n), 1e-9))[None], len(P), 0)
        self.add(P, N, U, I, camada, c, brilho)
        if dupla:
            self.add(P, -N, U, np.array(I)[:, ::-1], camada, c, brilho)

    def placa(self, nome, x, y, z, w, h, dupla=False, brilho=0.0, c=1.0):
        """Recorte da camada de placas virado para +Z, centro em (x, y, z)."""
        camada = "placas" if nome in PLACAS else "placas2"
        px, py, pw, ph = (PLACAS if nome in PLACAS else PLACAS2)[nome]
        r = ((px + 1.5) / 1024, (py + 1.5) / 1024, (px + pw - 1.5) / 1024, (py + ph - 1.5) / 1024)
        a = [(x - w / 2, y + h / 2, z), (x + w / 2, y + h / 2, z), (x + w / 2, y - h / 2, z), (x - w / 2, y - h / 2, z)]
        self.quad(*a, camada, c, brilho, uv=r)
        if dupla:
            self.quad(*(a[i] for i in (1, 0, 3, 2)), camada, c, brilho, uv=r)

    def torno(self, perfil, seg=12, camada="liso", c=1.0, brilho=0.0, suave=True, uv=None):
        """Sólido de revolução em Y. perfil = [(raio, y)...] de baixo para cima."""
        perfil = [(float(r), float(y)) for r, y in perfil]
        trechos = [perfil] if suave else [perfil[i:i + 2] for i in range(len(perfil) - 1)]
        for tr in trechos:
            r, y = np.array([q[0] for q in tr]), np.array([q[1] for q in tr])
            dr, dy = np.gradient(r) if len(r) > 1 else r * 0, np.gradient(y)
            ang = np.linspace(0, 2 * math.pi, seg + 1)
            ca, sa = np.cos(ang), np.sin(ang)
            P = np.stack([np.outer(r, ca), np.repeat(y[:, None], seg + 1, 1), np.outer(r, sa)], -1).reshape(-1, 3)
            nl = np.maximum(np.hypot(dr, dy), 1e-9)
            N = np.stack([np.outer(dy / nl, ca), np.repeat((-dr / nl)[:, None], seg + 1, 1), np.outer(dy / nl, sa)], -1).reshape(-1, 3)
            comp = np.concatenate([[0], np.cumsum(np.hypot(np.diff(r), np.diff(y)))])
            t = CAMADAS[camada][1]
            volta = max(1, round(2 * math.pi * max(r.max(), 0.05) / t)) if uv is None else 1
            U = np.stack([np.repeat((ang / (2 * math.pi))[None], len(r), 0).reshape(-1) * volta,
                          -np.repeat(comp[:, None], seg + 1, 1).reshape(-1) / t], 1)
            if uv is not None:
                U = np.stack([uv[0] + np.repeat((ang / (2 * math.pi))[None], len(r), 0).reshape(-1) * (uv[2] - uv[0]),
                              uv[3] + (np.repeat(comp[:, None], seg + 1, 1).reshape(-1) / max(comp[-1], 1e-6)) * (uv[1] - uv[3])], 1)
            I = []
            for j in range(len(r) - 1):
                for i in range(seg):
                    a, b2 = j * (seg + 1) + i, (j + 1) * (seg + 1) + i
                    if r[j] > 1e-6:
                        I.append((a, b2, a + 1))
                    if r[j + 1] > 1e-6:
                        I.append((a + 1, b2, b2 + 1))
            self.add(P, N, U, I, camada, c, brilho)

    def cilindro(self, r, y0, y1, seg=12, camada="liso", c=1.0, r2=None, tampa="ud", brilho=0.0, b=0.0):
        r2 = r if r2 is None else r2
        if b > 0:
            self.torno([(r - b, y0), (r, y0 + b), (r2, y1 - b), (r2 - b, y1)], seg, camada, c, brilho, suave=True)
            r, r2 = r - b, r2 - b
        else:
            self.torno([(r, y0), (r2, y1)], seg, camada, c, brilho)
        for f, y, raio in (("d", y0, r), ("u", y1, r2)):
            if f in tampa and raio > 1e-6:
                self.disco(raio, y, seg, camada, c, baixo=f == "d", brilho=brilho)

    def disco(self, r, y, seg=12, camada="liso", c=1.0, baixo=False, brilho=0.0, recorte=None):
        a = np.arange(seg) / seg * 2 * math.pi
        P = np.stack([np.cos(a) * r, np.full(seg, y), np.sin(a) * r], 1)
        n = (0, -1, 0) if baixo else (0, 1, 0)
        I = [(0, i, i + 1) if baixo else (0, i + 1, i) for i in range(1, seg - 1)]
        if recorte:
            px, py, pw, ph = (v / 1024 for v in PLACAS[recorte])
            U = np.stack([px + pw * (0.5 + np.cos(a) * 0.48), py + ph * (0.5 + np.sin(a) * 0.48)], 1)
        else:
            U = self._uv(P, (1, 0, 0), (0, 0, 1), camada)
        self.add(P, np.repeat(np.array([n], float), seg, 0), U, I, camada, c, brilho)

    def bola(self, r, seg=12, aneis=8, camada="liso", c=1.0, brilho=0.0, uv=None):
        t = np.linspace(-math.pi / 2, math.pi / 2, aneis + 1)
        self.torno([(max(math.cos(a) * r, 0.0), math.sin(a) * r) for a in t], seg, camada, c, brilho, uv=uv)

    def rosca(self, R, r, seg=16, sec=8, camada="liso", c=1.0, brilho=0.0):
        """Anel em torno de Y, centrado na origem."""
        a, s = np.linspace(0, 2 * math.pi, seg + 1), np.linspace(0, 2 * math.pi, sec + 1)
        A, B = np.meshgrid(a, s)
        A, B = A.reshape(-1), B.reshape(-1)
        N = np.stack([np.cos(A) * np.cos(B), np.sin(B), np.sin(A) * np.cos(B)], 1)
        P = N * r + np.stack([np.cos(A) * R, A * 0, np.sin(A) * R], 1)
        t = CAMADAS[camada][1]
        U = np.stack([A * R, B * r], 1) / t
        I = []
        for j in range(sec):
            for i in range(seg):
                p, q = j * (seg + 1) + i, (j + 1) * (seg + 1) + i
                I += [(p, q, p + 1), (p + 1, q, q + 1)]
        self.add(P, N, U, I, camada, c, brilho)

    def tubo(self, pontos, r, seg=6, camada="liso", c=1.0, brilho=0.0, tampa=False):
        """Tubo que segue uma linha quebrada (canos, corrimãos, fios)."""
        p = np.asarray(pontos, float)
        d = np.gradient(p, axis=0)
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        cima = np.array([0.0, 1, 0]) if abs(d[0][1]) < 0.95 else np.array([1.0, 0, 0])
        P, N, U = [], [], []
        comp = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        t = CAMADAS[camada][1]
        for i in range(len(p)):
            lado = np.cross(d[i], cima)
            lado /= max(np.linalg.norm(lado), 1e-9)
            cima = np.cross(lado, d[i])
            for k in range(seg + 1):
                a = 2 * math.pi * k / seg
                n = lado * math.cos(a) + cima * math.sin(a)
                N.append(n)
                P.append(p[i] + n * r)
                U.append((comp[i] / t, k / seg * 2 * math.pi * r / t))
        I = []
        for i in range(len(p) - 1):
            for k in range(seg):
                a, b = i * (seg + 1) + k, (i + 1) * (seg + 1) + k
                I += [(a, b, a + 1), (a + 1, b, b + 1)]
        self.add(P, N, U, I, camada, c, brilho)
        if tampa:
            for i, s in ((0, -1), (-1, 1)):
                an = (seg + 1) * (0 if i == 0 else len(p) - 1)
                pts = np.array(P[an:an + seg])
                tri = [(0, k, k + 1) if s < 0 else (0, k + 1, k) for k in range(1, seg - 1)]
                self.add(pts, np.repeat((d[i] * s)[None], seg, 0), np.zeros((seg, 2)), tri, camada, c, brilho)

    def prisma(self, poli, z0, z1, camada="liso", c=1.0, tampas=True, brilho=0.0, lados=True, camada_lado=None, c_lado=None):
        """Extruda um polígono convexo (x, y), anti-horário, ao longo de Z."""
        q = np.asarray(poli, float)
        k = len(q)
        if tampas:
            for z, s in ((z1, 1), (z0, -1)):
                P = np.column_stack([q, np.full(k, z)])
                I = [(0, i, i + 1) if s > 0 else (0, i + 1, i) for i in range(1, k - 1)]
                self.add(P, np.repeat([[0, 0, s]], k, 0), self._uv(P, (s, 0, 0), (0, -1, 0), camada), I, camada, c, brilho)
        if lados:
            for i in range(k):
                a, b = q[i], q[(i + 1) % k]
                self.quad((*a, z1), (*b, z1), (*b, z0), (*a, z0), camada_lado or camada, c if c_lado is None else c_lado, brilho)

    def crua(self, P, I, camada="liso", c=1.0, brilho=0.0, suave=True):
        """Triângulos soltos (vindos do bmesh); UV por projeção no eixo dominante."""
        P, I = np.asarray(P, float), np.asarray(I, int).reshape(-1, 3)
        nf = np.cross(P[I[:, 1]] - P[I[:, 0]], P[I[:, 2]] - P[I[:, 0]])
        nv = np.zeros_like(P)
        for k in range(3):
            np.add.at(nv, I[:, k], nf)
        nv /= np.maximum(np.linalg.norm(nv, axis=1, keepdims=True), 1e-9)
        nu = nf / np.maximum(np.linalg.norm(nf, axis=1, keepdims=True), 1e-9)
        eixo = np.abs(nu).argmax(1)
        Q = P[I].reshape(-1, 3)
        E = np.repeat(eixo, 3)
        t = CAMADAS[camada][1] * self.uv_escala
        U = np.where((E == 1)[:, None], Q[:, [0, 2]], np.where((E == 0)[:, None], Q[:, [2, 1]], Q[:, [0, 1]])) / t
        U[:, 1] = np.where(E == 1, U[:, 1], -U[:, 1])
        N = nv[I].reshape(-1, 3) if suave else np.repeat(nu, 3, 0)
        cc = cor(c)
        if cc.ndim == 2:
            cc = cc[I].reshape(-1, 3)
        self.add(Q, N, U, np.arange(len(Q)).reshape(-1, 3), camada, cc, brilho)

    # --- saída ---
    def juntar(self, quais=None):
        ps = self.partes if quais is None else [self.partes[i] for i in quais]
        if not ps:
            return None
        base = np.cumsum([0] + [len(p[0]) for p in ps[:-1]])
        d = {k: np.concatenate([p[i] for p in ps]) for i, k in enumerate(("pos", "nrm", "uv", "cam", "brilho", "cor"))}
        d["idx"] = np.concatenate([p[6] + b for p, b in zip(ps, base)]).astype(np.uint32)
        return d


class _Escopo:
    def __init__(self, malha, t):
        self.malha, self.t = malha, t

    def __enter__(self):
        self.malha.pilha.append(self.t)
        return self.malha

    def __exit__(self, *_):
        self.malha.pilha.pop()
