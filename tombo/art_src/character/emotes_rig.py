"""Rig de animação por script: chaves por batida, curvas suaves com atraso natural entre as
partes do corpo, IK de pernas (pé plantado) e de braços (mão presa a um ponto) e gravação
em rotações locais do esqueleto UAL2.

Eixos (iguais aos do modelo): +X = esquerda do personagem, -Y = frente, +Z = cima.
Ângulos em graus: (giro, inclina, tomba) = + vira à esquerda, + dobra para a frente, + cai para a esquerda.
"""
import json
import os

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation as Rot

FPS = 30
_D = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "rest_ual2.json")))
OSSOS = list(_D)
PAI = {b: _D[b]["parent"] for b in OSSOS}
G_POS, G_ROT = {}, {}
for _b in OSSOS:
    _t, _r = np.array(_D[_b]["t"]), Rot.from_quat(_D[_b]["r"]).as_matrix()
    if not PAI[_b]:
        G_POS[_b], G_ROT[_b] = np.zeros(3), np.eye(3)   # raiz em espaço Z-cima
    else:
        G_ROT[_b] = G_ROT[PAI[_b]] @ _r
        G_POS[_b] = G_POS[PAI[_b]] + G_ROT[PAI[_b]] @ _t
LADO = {"l": 1.0, "r": -1.0}
Z = np.array([0, 0, 1.0])


def E(a):
    g, i, t = np.radians(a)
    return Rot.from_euler("ZXY", [g, i, t]).as_matrix()


def eixo(e, graus):
    n = np.linalg.norm(e)
    return Rot.from_rotvec(np.asarray(e) / n * np.radians(graus)).as_matrix()


def un(a):
    return a / max(np.linalg.norm(a), 1e-9)


def direcao(lado, az, el):
    a, e = np.radians([az, el])
    return np.array([LADO[lado] * np.sin(a) * np.cos(e), -np.cos(a) * np.cos(e), np.sin(e)])


def base(d, h):
    d = un(d)
    h = un(h - d * (h @ d))
    return np.stack([d, h, np.cross(d, h)], 1)


def leva(a, b):
    """Menor rotação que leva a em b."""
    c = np.cross(a, b)
    s, k = np.linalg.norm(c), a @ b
    return np.eye(3) if s < 1e-7 else eixo(c, np.degrees(np.arctan2(s, k)))


def desdobra(M):
    u, _, vt = np.linalg.svd(M)
    return u @ vt


# Mãos: 4 dedos x (falange 1, 2, 3), direção do polegar (mão esquerda), dobra do polegar, abertura.
POL0 = un(np.array([0.793, -0.41, -0.452]))


def _mao(i, m, a, p, pol=None, dp=0, ab=0):
    return np.array([*i, *m, *a, *p, *(un(np.array(pol, float)) if pol else POL0), dp, ab], float)


MAOS = {
    "solta": _mao((14, 20, 12), (20, 24, 14), (25, 28, 16), (28, 30, 18), (0.82, -0.36, -0.44), 14, 0),
    "aberta": _mao((-4, 2, 2), (-3, 2, 2), (-3, 2, 2), (-4, 2, 2), (0.62, -0.76, -0.20), 0, 7),
    "plana": _mao((0, 3, 3), (0, 3, 3), (0, 3, 3), (0, 3, 3), (0.88, -0.42, -0.22), 4, 0),
    "punho": _mao((72, 92, 60), (76, 95, 62), (78, 95, 62), (80, 92, 60), (0.70, 0.18, -0.69), 44, 0),
    "joinha": _mao((74, 94, 62), (78, 96, 62), (80, 96, 62), (82, 94, 60), (0.02, -1.0, 0.10), -8, 0),
    "aponta": _mao((0, 2, 2), (76, 95, 62), (80, 95, 62), (82, 92, 60), (0.72, 0.10, -0.69), 42, 0),
    "paz": _mao((2, 2, 2), (0, 2, 2), (80, 95, 62), (82, 92, 60), (0.66, 0.30, -0.69), 46, 13),
    "garra": _mao((20, 38, 26), (22, 40, 26), (24, 40, 28), (26, 42, 28), (0.60, -0.66, -0.45), 12, 6),
    "chama": _mao((55, 45, 25), (60, 48, 28), (64, 50, 30), (66, 50, 30), (0.80, -0.44, -0.40), 10, 0),
}

# Canais: valor neutro e atraso (s) em relação ao quadril; atraso dá sobreposição natural.
CANAIS = {
    "q": ((0, 0, 0), 0.0), "qr": ((0, 0, 0), 0.0), "col": ((0, 2, 0), 0.02), "cab": ((0, 0, 0), 0.055),
    "ol": ((0, 0), 0.02), "or": ((0, 0), 0.02),
    "bl": (None, 0.025), "br": (None, 0.025), "xl": ((10, 6), 0.075), "xr": ((10, 6), 0.075),
    "ml": (None, 0.06), "mr": (None, 0.06),
    "pl": ((0.025, 0, 0, 12, 0), 0.0), "pr": ((0.025, 0, 0, 12, 0), 0.0),
    "jl": ((14, 0), 0.0), "jr": ((14, 0), 0.0),
}
RELAX = (72, -76, 38, -72)


def _braco(lado, vv):
    return np.concatenate([direcao(lado, vv[0], vv[1]), direcao(lado, vv[2], vv[3])])


class Clipe:
    def __init__(self, nome, seg, loop, batidas=None, solto=1.0, estab=0.65, respira=0.0):
        """seg = duração; batidas = quantas batidas cabem nela (tempo das chaves)."""
        self.nome, self.seg, self.loop, self.n = nome, seg, loop, batidas or seg
        self.solto, self.estab, self.respira = solto, estab, respira
        self.ch = {c: {} for c in CANAIS}
        self.pinos = []

    def k(self, t, segura=0, **v):
        """Chave no tempo t (batidas). `segura` mantém a pose por esse tempo."""
        for c, x in v.items():
            if c == "b":      # os dois braços iguais
                self.k(t, segura, bl=x, br=x)
                continue
            if c in ("x", "m", "o", "j", "p"):
                self.k(t, segura, **{c + "l": x, c + "r": x})
                continue
            if c in ("bl", "br"):
                x = _braco(c[1], x)
            elif c in ("ml", "mr"):
                x = MAOS[x] if isinstance(x, str) else x
            for q in ([t, t + segura] if segura else [t]):
                self.ch[c][round(q, 4)] = np.array(x, float)
        return self

    def espelha(self, meio):
        """Repete as chaves de [0, meio) espelhadas a partir de `meio`."""
        novo = {c: {} for c in CANAIS}
        for c, ks in self.ch.items():
            for t, x in ks.items():
                if t >= meio:
                    continue
                d = c
                if c[-1] in "lr" and c[0] in "obxmpj" and len(c) == 2:
                    d = c[0] + {"l": "r", "r": "l"}[c[1]]
                y = x.copy()
                if c in ("bl", "br"):
                    y = y * [-1, 1, 1, -1, 1, 1]
                elif c == "q":
                    y = y * [-1, 1, 1]
                elif c in ("qr", "col", "cab"):
                    y = y * [-1, 1, -1]
                novo[d][round(t + meio, 4)] = y
        for c in CANAIS:
            self.ch[c].update(novo[c])
        return self

    def prende(self, lado, osso, pos, polo, dedos=None, palma=None, quando=None):
        """Punho preso a `pos` (coordenadas do descanso) do osso, ou a "mundo". `quando` = [(t, peso)]."""
        self.pinos.append((lado, osso, np.array(pos, float), np.array(polo, float), dedos, palma, quando))
        return self

    def _curva(self, ks, padrao):
        if not ks:
            return lambda t: np.tile(padrao, (len(t), 1))
        ts = np.array(sorted(ks))
        xs = np.array([ks[t] for t in ts])
        ts = ts * self.seg / self.n
        if len(ts) == 1:
            return lambda t: np.tile(xs[0], (len(t), 1))
        if self.loop:
            m = ts < self.seg - 1e-6
            ts, xs = ts[m], xs[m]
            T = np.concatenate([ts - self.seg, ts, ts + self.seg])
            f = PchipInterpolator(T, np.concatenate([xs] * 3))
            return lambda t: f(np.mod(t, self.seg))
        f = PchipInterpolator(ts, xs)
        return lambda t: f(np.clip(t, ts[0], ts[-1]))

    def assa(self):
        n = int(round(self.seg * FPS)) + 1
        t = np.linspace(0, self.seg, n)
        v = {}
        for c, (pad, atraso) in CANAIS.items():
            if c in ("bl", "br"):
                pad = _braco(c[1], RELAX)
            elif c in ("ml", "mr"):
                pad = MAOS["solta"]
            f = self._curva(self.ch[c], np.array(pad, float))
            v[c] = f(t - atraso * self.solto)
            if c in ("bl", "br"):  # antebraço chega depois do braço
                v[c][:, 3:] = f(t - (atraso + 0.035) * self.solto)[:, 3:]
        if self.respira:
            w = np.sin(t / self.seg * 2 * np.pi * max(1, round(self.seg / 3.4)))
            v["col"] = v["col"] + np.outer(w, [0, -1.3, 0]) * self.respira
            v["cab"] = v["cab"] + np.outer(np.roll(w, 4), [0, 0.9, 0]) * self.respira
            for c in ("ol", "or"):
                v[c] = v[c] + np.outer(w, [2.0, 0]) * self.respira
        self._desce_quadril(v)
        quad = {b: [] for b in OSSOS if "leaf" not in b and b != "root"}
        pos = []
        self.avisos = []
        for i in range(n):
            G, p = self._quadro(i, t[i], v)
            pos.append(p)
            for b in quad:
                pai = PAI[b]
                quad[b].append(Rot.from_matrix(desdobra((G[pai] if pai != "root" else np.eye(3)).T @ G[b])).as_quat())
        if self.loop:  # fecha exato
            for b in quad:
                quad[b][-1] = quad[b][0]
            pos[-1] = pos[0]
        for b in quad:
            q = np.array(quad[b])
            for i in range(1, n):
                if q[i] @ q[i - 1] < 0:
                    q[i] = -q[i]
            quad[b] = np.round(q, 5).tolist()
        return {"name": self.nome, "length": self.seg, "loop": self.loop, "rot": quad, "pelvis": np.round(pos, 5).tolist()}

    # --- Pernas ---
    def _tornozelo(self, lado, f):
        dx, fr, dz, giro, calc = f
        s = LADO[lado]
        A, B = G_POS["foot_" + lado], G_POS["ball_" + lado] * [1, 1, 0]
        H = np.array([A[0], 0.095, 0.0])
        Y = eixo(Z, s * giro)
        P = eixo([1, 0, 0], calc)
        nb = B + [s * dx, -fr, dz]
        a = nb + Y @ (P @ (A - B)) if calc >= 0 else nb + Y @ ((H - B) + P @ (A - H))
        chato = np.clip(1 - dz / 0.05, 0, 1) if calc > 0 else 0.0
        return a, Y @ P, Y @ eixo([1, 0, 0], calc * (1 - chato) - 12 * (1 - chato) * (calc > 0))

    def _desce_quadril(self, v):
        """Abaixa o quadril onde a perna não alcança o pé plantado, sem tranco."""
        L = np.linalg.norm(G_POS["calf_l"] - G_POS["thigh_l"]) + np.linalg.norm(G_POS["foot_l"] - G_POS["calf_l"])
        n = len(v["q"])
        falta = np.zeros(n)
        for i in range(n):
            q = v["q"][i]
            P = G_POS["pelvis"] + [q[0], -q[1], q[2]]
            D = E(v["qr"][i])
            for s in "lr":
                h = P + D @ (G_POS["thigh_" + s] - G_POS["pelvis"])
                a, _, _ = self._tornozelo(s, v["p" + s][i])
                hor = np.hypot(*(h - a)[:2])
                lim = a[2] + np.sqrt(max((L * 0.994) ** 2 - hor * hor, 0.01))
                falta[i] = max(falta[i], h[2] - lim)
        if falta.max() > 0:
            alt = np.array([falta[max(0, i - 2):i + 3].max() for i in range(n)])
            v["q"][:, 2] -= np.maximum(gaussian_filter1d(alt, 1.6, mode="wrap" if self.loop else "nearest"), falta)

    def _quadro(self, i, t, v):
        G, D = {}, {}
        q = v["q"][i]
        pp = G_POS["pelvis"] + [q[0], -q[1], q[2]]
        X = {"pelvis": pp}
        D["pelvis"] = E(v["qr"][i])
        terco = E(v["col"][i] / 3)
        D["spine_01"] = D["pelvis"] @ terco
        D["spine_02"] = D["spine_01"] @ terco
        D["spine_03"] = D["spine_02"] @ terco
        ch = D["spine_03"]
        # Cabeça tende a ficar nivelada mesmo com o corpo dançando.
        rv = Rot.from_matrix(ch).as_rotvec()
        alvo = Rot.from_rotvec(rv * (1 - self.estab)).as_matrix() @ E(v["cab"][i])
        meio = Rot.from_matrix(ch.T @ alvo).as_rotvec()
        D["neck_01"] = ch @ Rot.from_rotvec(meio * 0.45).as_matrix()
        D["Head"] = alvo

        def pos(b):
            if b not in X:
                p = PAI[b]
                X[b] = pos(p) + D[p] @ (G_POS[b] - G_POS[p])
            return X[b]
        # Pernas primeiro: há mãos presas ao joelho.
        for s in "lr":
            a, Df, Dd = self._tornozelo(s, v["p" + s][i])
            h = pos("thigh_" + s)
            az, el = v["j" + s][i]
            polo = D["pelvis"] @ direcao(s, az, el)
            tu, tf = self._duas(h, a, "thigh_" + s, "calf_" + s, "foot_" + s, polo)
            hinge = np.cross(polo, un(a - h))
            hinge = un(hinge) if np.linalg.norm(hinge) > 1e-3 else D["pelvis"] @ np.array([1.0, 0, 0])
            for b, d, fim in (("thigh_", tu, "calf_"), ("calf_", tf, "foot_")):
                d0 = un(G_POS[fim + s] - G_POS[b + s])
                D[b + s] = base(d, hinge) @ base(d0, np.array([1.0, 0, 0])).T
            D["foot_" + s], D["ball_" + s] = Df, Dd
        for s in "lr":
            sg = LADO[s]
            sobe, frente = v["o" + s][i]
            D["clavicle_" + s] = ch @ eixo(Z, -sg * frente) @ eixo([0, 1, 0], -sg * sobe)
            u, f = ch @ un(v["b" + s][i][:3]), ch @ un(v["b" + s][i][3:])
            tw, flex = v["x" + s][i]
            Dm = None
            o = pos("upperarm_" + s)
            for (ls, osso, alvo_p, polo, dedos, palma, quando) in self.pinos:
                if ls != s:
                    continue
                w = 1.0
                if quando:
                    qs = np.array(quando, float)
                    w = float(PchipInterpolator(qs[:, 0] * self.seg / self.n, qs[:, 1])(np.clip(t, qs[0, 0] * self.seg / self.n, qs[-1, 0] * self.seg / self.n)))
                if w < 0.002:
                    continue
                R = np.eye(3) if osso == "mundo" else D[osso]
                c = alvo_p if osso == "mundo" else pos(osso) + R @ (alvo_p - G_POS[osso])
                u2, f2 = self._duas(o, c, "upperarm_" + s, "lowerarm_" + s, "hand_" + s, R @ polo)
                u, f = un(u * (1 - w) + u2 * w), un(f * (1 - w) + f2 * w)
                if dedos is not None:
                    d0, p0 = np.array([sg, 0, 0.0]), np.array([0, 0, -1.0])
                    Dm = (R @ base(np.array(dedos, float), np.array(palma, float)) @ base(d0, p0).T, w)
            self._braco_osso(s, u, f, tw, flex, D, ch, Dm)
            self._dedos(s, v["m" + s][i], D)
        for b in OSSOS:
            if "leaf" not in b and b != "root":
                G[b] = D[b] @ G_ROT[b]
        return G, pp

    @staticmethod
    def _duas(o, c, b0, b1, b2, polo):
        a = np.linalg.norm(G_POS[b1] - G_POS[b0])
        b = np.linalg.norm(G_POS[b2] - G_POS[b1])
        d = c - o
        L = np.clip(np.linalg.norm(d), 0.08, (a + b) * 0.999)
        d = un(d)
        p = un(polo - d * (polo @ d))
        k = np.clip((a * a + L * L - b * b) / (2 * a * L), -1, 1)
        u = d * k + p * np.sqrt(1 - k * k)
        return u, un(d * L - u * a)

    @staticmethod
    def _braco_osso(s, u, f, tw, flex, D, ch, Dm):
        sg = LADO[s]
        x = np.array([sg, 0, 0.0])
        h0 = np.array([0, 0, -sg])
        # Eixo do cotovelo: do próprio dobrar; com o braço esticado, o eixo natural do ombro.
        hd = ch @ (leva(x, ch.T @ u) @ h0)
        h = np.cross(u, f)
        h = un(h * 1.0 + hd * 0.16)
        du = un(G_POS["lowerarm_" + s] - G_POS["upperarm_" + s])
        df = un(G_POS["hand_" + s] - G_POS["lowerarm_" + s])
        D["upperarm_" + s] = base(u, h) @ base(du, h0).T
        L0 = base(f, h) @ base(df, h0).T
        if Dm is None or Dm[1] < 1:
            M = eixo(f, -sg * tw) @ L0
            palma = M @ np.array([0, 0, -1.0])
            M = eixo(np.cross(f, palma), flex) @ M
        if Dm is not None:
            M = Dm[0] if Dm[1] >= 1 else Rot.from_matrix(M).as_matrix() @ Rot.from_rotvec(Rot.from_matrix(desdobra(M.T @ Dm[0])).as_rotvec() * Dm[1]).as_matrix()
        # Metade da torção vai no antebraço, para o punho não estrangular.
        rel = L0.T @ M
        ang = _torcao(rel, df)
        D["lowerarm_" + s] = L0 @ eixo(df, ang * 0.55)
        D["hand_" + s] = M

    @staticmethod
    def _dedos(s, m, D):
        sg = LADO[s]
        ax = np.array([0, sg, 0.0])
        H = D["hand_" + s]
        for j, nome in enumerate(("index", "middle", "ring", "pinky")):
            M = H @ eixo([0, 0, 1], sg * m[16] * (j - 1.2))
            for k in range(3):
                M = M @ eixo(ax, m[j * 3 + k])
                D["%s_0%d_%s" % (nome, k + 1, s)] = M
        esp = np.array([sg, 1, 1])
        M = H @ leva(POL0 * esp, un(m[12:15]) * esp)
        cx = un(np.cross(POL0 * esp, np.array([sg * 0.5, 0.75, -0.35])))
        for k, w in enumerate((0.0, 1.0, 0.8)):
            M = M @ eixo(cx, m[15] * w + 1e-6)
            D["thumb_0%d_%s" % (k + 1, s)] = M


def _torcao(R, e):
    q = Rot.from_matrix(desdobra(R)).as_quat()
    a = np.degrees(2 * np.arctan2(q[:3] @ e, q[3]))
    return (a + 180) % 360 - 180
