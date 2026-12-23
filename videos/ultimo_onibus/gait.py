"""Motor de caminhada por passos (footfalls): pés plantados no chão/degraus, quadril suave."""
import math
import numpy as np
from core import *
from lucas import THIGH, SHIN, ANKLE

HS = THIGH + SHIN + 26.0     # comprimento da perna esticada (quadril -> chão)

def _ease_swing(p):
    # pé acelera no meio do balanço
    return sm(0, 1, p)

class Gait:
    """falls: [(t, s, y)] alternando pé 0 (perto) e pé 1 (longe). s = distância à frente; y = altura do piso (0 = chão, negativo = mais alto).
       init: [(s,y),(s,y)] posições iniciais dos pés. Retorna posições dos pés e do quadril em (s,y) de mundo."""
    def __init__(self, falls, init, swing=0.42, lift=15.0, bob=6.0):
        self.f = [[], []]
        for i, fl in enumerate(falls):
            self.f[i % 2].append(fl)
        self.init = init
        self.swing = swing
        self.lift = lift
        self.falls = falls
        # joelhos/ quadril
        ks, kys = [], []
        ts = []
        first = falls[0][0]
        a = 0.5 * (np.array(init[0]) + np.array(init[1]))
        ks.append((first - 0.45, a[0])); kys.append((first - 0.45, a[1] - 0.975 * HS))
        for n, (t, s, y) in enumerate(falls):
            nxt = falls[n + 2][0] if n + 2 < len(falls) else t + (t - falls[n - 2][0] if n >= 2 else 1.0)
            dt = (nxt - t) / 2.0
            prev_y = falls[n - 1][2] if n >= 1 else init[1 - (n % 2)][1]
            # quadril passa sobre o pé no meio do apoio
            ks.append((t + 0.6 * dt, s + 4.0))
            kys.append((t + 0.6 * dt, y - 0.972 * HS))
            kys.append((t + 0.02 * dt, 0.5 * (y + prev_y) - 0.925 * HS - 0))
        last = falls[-1]; prev = falls[-2] if len(falls) > 1 else (0, init[0][0], init[0][1])
        endt = last[0] + 0.7
        endpos = 0.5 * (last[1] + prev[1])
        # hold final: quadril sobre ponto médio dos pés
        ks.append((endt + 0.2, endpos)); ks.append((endt + 3, endpos))
        ey = 0.5 * (last[2] + prev[2]) - 0.975 * HS
        kys.append((endt + 0.2, ey)); kys.append((endt + 3, ey))
        ks.sort(); kys.sort()
        # remove duplicados de tempo
        def clean(l):
            out = []
            for t, v in l:
                if out and t <= out[-1][0] + 1e-3:
                    continue
                out.append((t, v))
            return out
        self.hx = K(clean(ks)); self.hy = K(clean(kys))
        self.stride = abs(falls[-1][1] - falls[-2][1]) if len(falls) > 1 else 60.0

    def foot(self, k, t):
        fl = self.f[k]
        if not fl or t < fl[0][0]:
            # parado na posição inicial até o primeiro passo; balanço antes do 1º pouso
            if fl:
                tb, sb, yb = fl[0]
                other = self.f[1 - k]
                per = (fl[1][0] - tb) if len(fl) > 1 else 1.0
                sw = self.swing * per
                if t > tb - sw:
                    p = (t - (tb - sw)) / sw
                    s0, y0 = self.init[k]
                    e = _ease_swing(p)
                    return (lerp(s0, sb, e), lerp(y0, yb, e) - self.lift * math.sin(math.pi * p) ** 0.8, self._ang(p, 'swing'))
            return (self.init[k][0], self.init[k][1], 0.0)
        # achar o pouso atual
        idx = max(i for i in range(len(fl)) if fl[i][0] <= t)
        ta, sa, ya = fl[idx]
        if idx + 1 < len(fl):
            tb, sb, yb = fl[idx + 1]
            per = tb - ta
            sw = self.swing * per
            if t >= tb - sw:
                p = (t - (tb - sw)) / sw
                e = _ease_swing(p)
                return (lerp(sa, sb, e), lerp(ya, yb, e) - self.lift * math.sin(math.pi * p) ** 0.8, self._ang(p, 'swing'))
            # apoio
            q = (t - ta) / max(per - sw, 1e-3)
            return (sa, ya, self._ang(q, 'stance'))
        return (sa, ya, 0.0)

    def _ang(self, p, mode):
        if mode == 'swing':
            # dedo para baixo na saída, levanta no meio, calcanhar toca no fim
            return lerp(34, -14, sm(0, 0.85, p)) if p < 0.85 else lerp(-14, -12, (p - 0.85) / 0.15)
        # apoio: pé assenta, calcanhar levanta no final
        return lerp(-12, 0, sm(0, 0.18, p)) + 30 * sm(0.62, 1.0, p)

    def hip(self, t):
        return float(self.hx(t)), float(self.hy(t))

    def pose_feet(self, t):
        fn = self.foot(0, t); ff = self.foot(1, t)
        return fn, ff

    def swing_amount(self, t, hip_s):
        """posição relativa do pé perto vs quadril, normalizada (-1..1) para balançar os braços"""
        fn = self.foot(0, t)
        return clamp((fn[0] - hip_s) / (self.stride * 0.5 + 1e-3), -1.3, 1.3)
