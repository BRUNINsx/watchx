"""Trote e corrida. No apoio, a bola do pé anda para trás exatamente na velocidade do chão
(o pé não patina); no ar, a perna segue ângulos de quadril e joelho de corredor.
Fase igual à dos clipes de passada do pacote CC0: o pé esquerdo toca o chão em ~0,04 do ciclo."""
import numpy as np
from scipy.interpolate import PchipInterpolator

from emotes_base import E, G_POS, LADO, Z, eixo, un
from emotes_rig import MAOS, Clipe

COXA = np.linalg.norm(G_POS["calf_l"] - G_POS["thigh_l"])
CANELA = np.linalg.norm(G_POS["foot_l"] - G_POS["calf_l"])
TOQUE = 0.04
F = np.array([0, -1.0, 0])


def onda(fase, n, desl):
    return np.cos(2 * np.pi * (n * fase - desl))


class Passada(Clipe):
    """Ciclo de corrida: `d` traz os números do estilo (ângulos em graus, medidas em metros)."""

    def __init__(self, nome, d):
        super().__init__(nome, d["passada"] / d["vel"], True, desliza=True, estab=0.94)
        self.d = d

    def assa(self):
        self._pes = None
        return super().assa()

    # --- Tronco e braços por função da fase ---
    def _desce_quadril(self, v):
        d, n = self.d, len(v["q"])
        fa = np.linspace(0, 1, n)
        meio = TOQUE + d["apoio"] / 2          # meio do apoio esquerdo
        v["q"][:, 2] = d["alt"] - d["bob"] * onda(fa, 2, 2 * (meio + d["atraso_bob"]))
        v["q"][:, 1] = d["frente"]
        v["q"][:, 0] = d["lado"] * onda(fa, 1, meio)            # peso sobre o pé de apoio
        giro = -d["giro"] * onda(fa, 1, TOQUE - 0.02)            # quadril esquerdo à frente no toque esquerdo
        v["qr"][:] = np.stack([giro, d["inclina"] + d["arfa"] * onda(fa, 2, 2 * meio), -d["tomba"] * onda(fa, 1, meio)], 1)
        ombro = d["ombro"] * onda(fa, 1, TOQUE + 0.01)
        v["col"][:] = np.stack([ombro - giro, np.full(n, d["curva"]) + d["arfa"] * onda(fa, 2, 2 * meio + 0.1), d["tomba"] * 1.5 * onda(fa, 1, meio + 0.03)], 1)
        v["cab"][:] = np.stack([-0.10 * ombro, d["cabeca"] - d["arfa"] * onda(fa, 2, 2 * meio + 0.2), 0 * fa], 1)
        for s, c in (("l", 0.5), ("r", 0.0)):                    # braço à frente com a perna oposta
            o = onda(fa, 1, TOQUE - 0.03 + c)
            # Frente mais curta e rápida, trás mais longa: a senoide pura parece pêndulo.
            o = o + 0.10 * onda(fa, 2, 2 * (TOQUE - 0.03 + c)) - 0.10
            phi = np.radians(d["braco_c"] + d["braco"] * o)
            ab = np.radians(d["abre"] - 5 * o)
            ant = 1 / (1 + np.exp(-(o - 0.0) * 3))                # 1 = mão na frente
            eps = np.radians(d["cotovelo_t"] + (d["cotovelo_f"] - d["cotovelo_t"]) * ant)
            den = np.radians(d["dentro"] * ant - 6 * (1 - ant))
            sg = LADO[s]
            u = np.stack([sg * np.sin(ab), -np.sin(phi) * np.cos(ab), -np.cos(phi) * np.cos(ab)], 1)
            a = phi + eps
            f = np.stack([-sg * np.sin(den), -np.sin(a) * np.cos(den), -np.cos(a) * np.cos(den)], 1)
            v["b" + s][:] = np.concatenate([u, f], 1)
            v["o" + s][:] = np.stack([d["ombro_sobe"] + 2 * onda(fa, 2, 2 * meio), 9 * o], 1)
            v["x" + s][:] = np.stack([np.full(n, d["punho_gira"]), 4 + 8 * o], 1)
            v["m" + s][:] = MAOS["solta"] * (1 - d["mao"]) + MAOS["punho"] * d["mao"]
        self._pernas(v, fa)

    # --- Pernas ---
    def _quadril(self, v, i, s):
        P = G_POS["pelvis"] + v["q"][i] * [1, -1, 1]
        return P + E(v["qr"][i]) @ (G_POS["thigh_" + s] - G_POS["pelvis"])

    def _apoio(self, u):
        """u 0..1 no apoio: (frente da bola do pé em relação à raiz, elevação do calcanhar em graus)."""
        d = self.d
        x = d["frente_pe"] - u * d["apoio"] * d["passada"]
        c = np.interp(u, [0, 0.22], [d["calc_toque"], 0]) + d["calc_sai"] * np.clip((u - 0.32) / 0.68, 0, 1) ** 1.7
        return x, c

    def _pernas(self, v, fa):
        d = self.d
        n = len(fa)
        self.alcance = 0.0
        for s, c in (("l", 0.0), ("r", 0.5)):
            sg, x0 = LADO[s], LADO[s] * d["bitola"]
            A, B = G_POS["foot_" + s], G_POS["ball_" + s]
            pes = np.zeros((n, 8))
            # Apoio e as duas pontas dele, já em ângulos, para a curva do balanço nascer com a mesma velocidade.
            w = np.mod(fa - TOQUE - c, 1.0)
            us = np.linspace(-0.12, 1.12, 24)
            K = []
            for u in us:
                x, cal = self._apoio(u)
                bola = np.array([x0, -x, B[2] + 0.35 * d["apoio"] * (max(-u, 0) + max(u - 1, 0))])
                R = eixo([1, 0, 0], cal)
                a = bola + R @ (A - B) * [0, 1, 1]
                h = self._em(v, fa, (TOQUE + c + u * d["apoio"]) % 1.0, s)
                r = a - h
                L = np.hypot(r[1], r[2])
                if 0 <= u <= 1:
                    self.alcance = max(self.alcance, np.linalg.norm(r))
                L = min(L, (COXA + CANELA) * 0.9985)
                k = np.pi - np.arccos((COXA ** 2 + CANELA ** 2 - L * L) / (2 * COXA * CANELA))
                th = np.arctan2(-r[1], -r[2]) + np.arcsin(CANELA * np.sin(k) / L)
                K.append((u * d["apoio"], np.degrees(th), np.degrees(k), cal - np.degrees(k - th)))
            K = np.array(K)
            ar = 1 - d["apoio"]
            S = np.array([(d["apoio"] + u * ar, *q) for u, *q in d["balanco"]])
            T = np.concatenate([K, S])
            T = np.concatenate([T[T[:, 0] > 0.5] - [1, 0, 0, 0], T, T[T[:, 0] < 0.5] + [1, 0, 0, 0]])
            T = T[np.argsort(T[:, 0])]
            ang = PchipInterpolator(T[:, 0], T[:, 1:])
            for i in range(n):
                h = self._quadril(v, i, s)
                if w[i] <= d["apoio"]:
                    x, cal = self._apoio(w[i] / d["apoio"])
                    R = eixo([1, 0, 0], cal)
                    a = np.array([x0, -x, B[2]]) + R @ (A - B) * [0, 1, 1]
                    dedo = 0.0 if cal > 0 else cal
                    x_lat = x0
                else:
                    th, k, al = ang(w[i])
                    t1, t2 = np.radians(th), np.radians(th - k)
                    a = h + COXA * np.array([0, -np.sin(t1), -np.cos(t1)]) + CANELA * np.array([0, -np.sin(t2), -np.cos(t2)])
                    cal = k - th + al
                    z = (w[i] - d["apoio"]) / ar
                    x_lat = x0 + sg * d["abre_pe"] * np.sin(np.pi * z)
                    dedo = cal * (1 - min(1, 4 * z)) * 0.0 + min(1, 5 * z) * (cal - 14 * (1 - z) - 6 * np.sin(np.pi * z)) if z < 0.85 else cal - 4 * (1 - z) / 0.15
                pes[i, :3] = [x_lat, a[1], a[2]]
                pes[i, 3:5] = [cal, dedo]
            v["p" + s] = pes

    def _em(self, v, fa, f, s):
        i = f * (len(fa) - 1)
        a, b = int(np.floor(i)), int(np.ceil(i))
        return self._quadril(v, a, s) * (1 - i + a) + self._quadril(v, b, s) * (i - a)

    def _tornozelo(self, lado, f):
        Y = eixo(Z, LADO[lado] * self.d["ponta"])
        return f[:3], Y @ eixo([1, 0, 0], f[3]), Y @ eixo([1, 0, 0], f[4])


TROTE = dict(
    vel=5.4, passada=3.60, apoio=0.235, frente_pe=0.36, calc_toque=-7, calc_sai=52,
    alt=-0.078, bob=0.042, atraso_bob=0.0, frente=0.0, lado=0.014, giro=9, inclina=6, arfa=1.6, tomba=3.2, ombro=17, curva=9, cabeca=1,
    braco_c=-12, braco=36, abre=17, cotovelo_t=82, cotovelo_f=106, dentro=24, ombro_sobe=2, punho_gira=62, mao=0.55,
    bitola=0.056, abre_pe=0.022, ponta=5,
    balanco=[(0.26, -10, 78, 12), (0.48, 22, 102, 2), (0.69, 53, 90, -6), (0.86, 47, 44, -8)])

CORRIDA = dict(
    vel=9.0, passada=4.70, apoio=0.172, frente_pe=0.345, calc_toque=7, calc_sai=58,
    alt=-0.082, bob=0.030, atraso_bob=0.0, frente=0.02, lado=0.008, giro=13, inclina=14, arfa=1.4, tomba=3.0, ombro=23, curva=17, cabeca=0,
    braco_c=-10, braco=56, abre=13, cotovelo_t=78, cotovelo_f=100, dentro=20, ombro_sobe=3, punho_gira=66, mao=0.30,
    bitola=0.040, abre_pe=0.026, ponta=3,
    balanco=[(0.23, -12, 102, 14), (0.45, 32, 126, 2), (0.65, 78, 104, -6), (0.82, 70, 56, -8)])


def trote():
    return Passada("Trote_Loop", TROTE)


def corrida():
    return Passada("Corrida_Loop", CORRIDA)


CORRIDAS = [trote, corrida]
