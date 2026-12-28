"""Sinalização vertical e semáforos tirados da malha: a placa nasce da regra que
a faixa já tem, então nunca diz outra coisa.

`yaw` da placa = para onde a face olha (de frente para quem chega).
"""
import math

import numpy as np
from shapely.geometry import Point

from linha import dire, yaw

RECUO = 0.7            # do meio-fio ao poste


class Sinais:
    def __init__(self, rede):
        self.r = rede
        self.semaforos = []                                # suportes: {pos, yaw, braco, altura, cabecas}
        self.usado, self.radares = [], []

    # --- colocação ---
    def poe(self, code, e, s, sent, value=None, lado=1, recuo=RECUO, contra=False, centro=False):
        """Placa ao lado da rua `e` em `s`, voltada para quem segue no sentido `sent`.
        lado = 1 à direita do motorista, -1 à esquerda. contra = olha para o outro lado.
        centro = no canteiro central."""
        sd = sent * lado
        recuo += 0.25 if e.perf["folga"] else 0.0
        meia = e.perf["hd"] if sd > 0 else e.perf["he"]
        for _ in range(14):                                # foge de guia rebaixada e de outra placa
            p, d = e.eixo.em(s)
            q = p if centro else p + dire(d) * sd * (meia + recuo)
            livre = all(not (o == sd and abs(s - a) < g / 2 + 0.7) for a, o, g in getattr(e, "guias", []))
            if livre and all(math.hypot(q[0] - x, q[1] - z) > 1.3 for x, z in self.usado):
                break
            s -= sent * 1.4
        self.usado.append((q[0], q[1]))
        s = min(max(s, e.Ta + 0.05), e.eixo.L - e.Tb - 0.05)
        i = e.da_ponta(sent) if any(f["sent"] == sent for f in e.perf["faixas"]) else e.da_ponta(-sent)
        lane, sl = e.faixa_em(i, s)
        olha = d * sent * (1 if contra else -1)
        self.r.signs.append({"code": code, "pos": self.r.p3(q, 0.15 if e.perf["guia"] else 0.0), "yaw": round(yaw(olha), 4), "lane": lane, "s": round(sl, 2), "value": value})

    def avulsa(self, code, x, z, y, lane=-1, value=None, dy=0.15):
        self.r.signs.append({"code": code, "pos": self.r.p3((x, z), dy), "yaw": round(y, 4), "lane": lane, "s": 0.0, "value": value})

    def r19(self, e, s, sent, lim):
        """Limite de velocidade; com 2 ou mais faixas no sentido, dos dois lados da pista
        (Res. CONTRAN 798/2020, art. 11, § 1º): a da esquerda vai no canteiro ou na outra guia."""
        self.poe("R-19", e, s, sent, lim)
        if sum(f["sent"] == sent and f["kind"] == "drive" for f in e.perf["faixas"]) > 1:
            self.poe("R-19", e, s, sent, lim, lado=-1, centro=bool(e.perf["canteiro"]))

    def radar(self, a, b, m):
        """Radar fixo a `m` metros depois de entrar na rua a-b, à direita.
        Res. CONTRAN 798/2020: uma R-19 junto do medidor (art. 10, § 2º), que é posta aqui, e
        outra antes, no intervalo do anexo IV: até 79 km/h, 100 a 300 m em via urbana e 300 a
        1000 m em rural; de 80 km/h em diante, 400 a 500 m e 1000 a 2000 m. Essa, e a que vem
        depois de cada acesso (art. 11, § 2º), são as do começo de cada trecho (`_velocidade`):
        `m` é escolhido para caber, e tests/test_mundo_regras.gd confere."""
        e = self.r.entre(a, b)
        t = 1 if e.a.id == a else -1
        s = e.Ta + m if t > 0 else e.eixo.L - e.Tb - m
        for i, f in enumerate(e.perf["faixas"]):
            if f["sent"] == t and f["kind"] == "drive":
                lane, sl = e.faixa_em(i, s)
                self.r.cameras.append({"lane": lane, "s": round(sl, 1), "limit": e.lim})
        p, d = e.eixo.em(s + t * 4)
        q = p + dire(d) * t * ((e.perf["hd"] if t > 0 else e.perf["he"]) + 1.1)
        self.usado.append((q[0], q[1]))
        self.radares.append((q, yaw(-d * t), 0.15 if e.perf["guia"] else 0.0))
        self.r19(e, s + t * 2, t, e.lim)

    def afasta(self, chao, folga=1.05):
        """Nenhum poste a menos de `folga` da guia: nas esquinas largas a carroceria varre a borda."""
        borda = chao.pista.boundary

        def novo(x, z):
            p = Point(x, z)
            fora = not chao.pista.contains(p)
            d = p.distance(borda) * (1 if fora else -1)
            if d >= folga or chao.elevado.distance(p) < 0.4:
                return np.zeros(2)
            q = borda.interpolate(borda.project(p))
            v = np.array([x - q.x, z - q.y]) * (1 if fora else -1)
            n = np.linalg.norm(v)
            if n < 1e-6:
                return np.zeros(2)
            return v / n * (folga - d)
        for q in self.r.signs:
            v = novo(q["pos"][0], q["pos"][2])
            q["pos"][0], q["pos"][2] = round(q["pos"][0] + v[0], 3), round(q["pos"][2] + v[1], 3)
        for q in self.semaforos:
            v = novo(q["pos"][0], q["pos"][2])
            q["pos"][0], q["pos"][2] = q["pos"][0] + float(v[0]), q["pos"][2] + float(v[1])
            lado = np.array([math.cos(q["yaw"]), -math.sin(q["yaw"])])
            for c, preso in q["cabecas"]:                  # a do braço só acompanha na profundidade
                w = v if preso else v - lado * float(v @ lado)
                c["pos"][0], c["pos"][2] = round(c["pos"][0] + float(w[0]), 3), round(c["pos"][2] + float(w[1]), 3)
            if q["braco"]:
                c = next(c for c, preso in q["cabecas"] if not preso)
                q["braco"] = abs(float((np.array([c["pos"][0], c["pos"][2]]) - np.array([q["pos"][0], q["pos"][2]])) @ lado))

    # --- cruzamentos ---
    def nos(self):
        for n in self.r.nos.values():
            if len(n.pernas) == 2 and n.controle == "none":
                continue
            for q in n.pernas:
                self._perna(n, q)
            if n.controle == "light":
                self._semaforos(n)
            if n.op.get("nomes", True):
                self._nomes(n)

    def _perna(self, n, q):
        e, chega = q.e, -q.sent_sai
        L = e.eixo.L - e.Ta - e.Tb
        antes = lambda m: q.s(q.T + m)
        if q.entram:
            if q.controle == "stop":
                self.poe("R-1", e, antes(0.2), chega)
                if e.perf["unica"]:
                    self.poe("R-1", e, antes(0.2), chega, lado=-1)
                if L > 90:
                    self.poe("A-15", e, antes(38), chega)
            elif q.controle == "yield":
                self.poe("R-2", e, antes(0.2), chega)
                if n.controle == "roundabout":
                    self.poe("R-33", e, antes(12.5), chega)
                    if L > 60:
                        self.poe("A-12", e, antes(34), chega)
            elif q.controle == "light" and e.lim >= 50 and L > 80:
                self.poe("A-14", e, antes(52), chega)
            if q.zebra is not None and q.controle == "none":
                self.poe("A-33b" if n.op.get("escola") else "A-32b", e, antes(1.0), chega)
            self._conversoes(n, q, antes)
        if not q.saem:                                     # mão única que termina aqui: ninguém entra
            for lado in (1, -1):
                self.poe("R-3", e, q.s(q.borda + 1.6), q.sent_sai, lado=lado)
        elif not q.entram:
            for o in n.pernas:                             # seta para quem vem pela transversal
                if o is q or not o.entram or abs(float(o.u @ q.u)) > 0.5:
                    continue
                vira = "right" if float(q.u @ dire(-o.u)) > 0 else "left"
                p = n.p - o.u * (max(q.hd, q.he) + 0.9) + q.u * (max(o.hd, o.he) + 0.9)
                self.avulsa("R-24a", p[0], p[1], yaw(o.u), value=vira)
        if q.e.perf["canteiro"]:
            p = q.ponto(q.T + 1.6, 0.0)                    # nariz do canteiro: passe pela direita
            self.avulsa("R-24b", p[0], p[1], yaw(-q.u), q.saem[0][1])
        for x in q.saem:
            if e.perf["faixas"][x[0]]["kind"] == "bike":
                self.poe("R-34", e, q.s(q.T + 3), q.sent_sai)

    def _conversoes(self, n, q, antes):
        """Placa de proibido virar onde existe a rua mas não existe a conversão."""
        if n.controle == "roundabout":
            return
        faz = {self.r.lanes[l]["turn"] for o, _, l in n.caminhos if o is q}
        for o in n.pernas:
            if o is q:
                continue
            lado = float(o.u @ dire(-q.u))
            if lado > 0.6 and "right" not in faz:
                self.poe("R-4b", q.e, antes(3.2), -q.sent_sai)
            elif lado < -0.6 and "left" not in faz:
                self.poe("R-4a", q.e, antes(5.0), -q.sent_sai)
        if n.controle == "light" and q.e.perf["canteiro"]:
            p = q.ponto(q.T + 5.0, 0.0)
            self.avulsa("R-5a", p[0], p[1], yaw(q.u), q.entram[0][1])

    def _nomes(self, n):
        """Um poste com o nome das duas ruas."""
        cantos = [c for c in n.cantos if c[2] is not None]
        if not cantos:
            return
        i, j, c, r = cantos[0]
        p = c + (dire(i.u) - dire(j.u)) * (r * 0.30 + 0.75)
        for q in (i, j):
            self.avulsa("I-RUA", p[0], p[1], yaw(dire(q.u)), value=q.e.nome)

    # --- semáforos ---
    def _semaforos(self, n):
        cab = self.r.lights[n.luz]["heads"]
        for q in n.pernas:
            if q.entram:
                d = -q.u
                opp = next((o for o in n.pernas if o is not q and float(o.u @ d) > 0.8), None)
                faixas = [q.e.perf["faixas"][x[0]] for x in q.entram if q.e.perf["faixas"][x[0]]["kind"] == "drive"]
                offs = [abs(f["off"]) if not q.e.perf["unica"] else f["off"] * -q.sent_sai for f in faixas]
                meio = sum(offs) / len(offs)
                if opp is not None:                        # poste na esquina de lá, braço sobre a pista
                    lat, m = opp.hd + 0.7, opp.borda + 0.9
                else:
                    cruz = [o for o in n.pernas if o is not q]
                    lat, m = q.he + 0.7, max(o.hd if float(dire(o.u) @ d) > 0 else o.he for o in cruz) + 0.7
                base = n.p + d * m + dire(d) * lat
                braco = lat - meio
                y = yaw(-d)
                topo = n.p + d * (m - 0.3) + dire(d) * meio
                h1 = {"pos": self.r.p3(topo, 5.35), "yaw": round(y, 4), "group": q.grupo, "kind": "car"}
                h2 = {"pos": self.r.p3(base - d * 0.28, 2.75), "yaw": round(y, 4), "group": q.grupo, "kind": "car"}
                self.semaforos.append({"pos": self.r.p3(base, 0.15), "yaw": y, "braco": braco, "altura": 5.9, "cabecas": [(h1, False), (h2, True)]})
                perto = q.ponto(q.T - 0.5, -(q.he + 0.6))
                h3 = {"pos": self.r.p3(perto - d * 0.24, 2.75), "yaw": round(y, 4), "group": q.grupo, "kind": "car"}
                self.semaforos.append({"pos": self.r.p3(perto, 0.15), "yaw": y, "braco": 0.0, "altura": 3.4, "cabecas": [(h3, True)]})
                cab += [h1, h2, h3]
            if q.zebra is not None and getattr(q, "pgrupo", ""):
                # Poste ao lado da rampa; cada foco olha para a calçada do outro lado.
                for sd, meia in ((1, q.hd), (-1, q.he)):
                    b = q.ponto(q.zebra - 2.5, sd * (meia + 0.65))
                    olha = -dire(q.u) * sd
                    ped = {"pos": self.r.p3(b + olha * 0.2, 2.45), "yaw": round(yaw(olha), 4), "group": q.pgrupo, "kind": "ped"}
                    cab.append(ped)
                    self.semaforos.append({"pos": self.r.p3(b, 0.15), "yaw": yaw(olha), "braco": 0.0, "altura": 2.8, "cabecas": [(ped, True)]})

    # --- ao longo da rua ---
    def ruas(self):
        for e in self.r.ruas:
            s0, s1 = e.Ta, e.eixo.L - e.Tb
            L = s1 - s0
            sentidos = (1,) if e.perf["unica"] else (1, -1)
            for t in sentidos:
                em = lambda m: s0 + m if t > 0 else s1 - m  # noqa: B023 (m metros depois de entrar)
                self._velocidade(e, t, em)
                if not e.perf["guia"]:
                    pass
                elif L > 45 and not e.perf["est_d" if t > 0 else "est_e"]:
                    self.poe("R-6c" if e.perf["canteiro"] else "R-6a", e, em(min(24, L * 0.45)), t)
                elif e.perf["est_d" if t > 0 else "est_e"] >= 2.2 and L > 40:
                    self.poe("R-6b", e, em(9), t)
                sob = self.r.altura(*e.eixo.em(em(L * 0.62))[0]) - self.r.altura(*e.eixo.em(em(L * 0.38))[0])
                if abs(sob) / (L * 0.24) > 0.055:
                    self.poe("A-20b" if sob > 0 else "A-20a", e, em(3.5), t)
                    if e.perf["eixo"] == "cont":
                        self.poe("R-7", e, em(16), t)
                for q in e.op.get("travessias", []):
                    esc = q.get("escola")
                    self.poe("A-33b" if esc else "A-32b", e, q["s"] - t * 3.8, t)
                    if L > 70:
                        self.poe("A-33b" if esc else "A-32b", e, q["s"] - t * 30, t)
                for q in e.op.get("lombadas", []):
                    self.poe("A-18", e, q - t * 2.6, t)
                    if (q - s0 if t > 0 else s1 - q) > 32:
                        self.poe("A-18", e, q - t * 27, t)
                if e.lim == 30 and e.op.get("travessias"):
                    self.poe("A-33a", e, em(4), t)
                for q, sd in e.op.get("onibus", []):
                    if sd == t:
                        self.poe("I-BUS", e, q + t * 5.5, t)
                self._curvas(e, t, s0, s1)
                for m, code, val in e.op.get("placas", {}).get(t, []):
                    if code == "R-19":
                        self.r19(e, em(m), t, val)
                    else:
                        self.poe(code, e, em(m), t, val)

    def _velocidade(self, e, t, em):
        ini = e.a if t > 0 else e.b
        antes = [q.e for q in ini.pernas if q.e is not e and q.e.nome == e.nome]
        if not antes or any(o.lim != e.lim for o in antes) or e.lim >= 60 or e.lim == 30:
            self.r19(e, em(9 if e.eixo.L > 60 else 4), t, e.lim)

    def _curvas(self, e, t, s0, s1):
        arcos = [q for q in e.eixo.tr if q[1] == "a" and q[3] > 12]
        if not arcos:
            return
        arcos = arcos if t > 0 else arcos[::-1]
        a = arcos[0]
        dir_ = a[2][3] * t > 0
        ini = a[0] if t > 0 else a[0] + a[3]
        s = max(min(ini - t * 28, s1 - 2), s0 + 2)
        if len(arcos) > 1:
            self.poe("A-5b" if dir_ else "A-5a", e, s, t)
        else:
            self.poe("A-2b" if dir_ else "A-2a", e, s, t)
        if e.perf["eixo"] == "cont":
            self.poe("R-7", e, s - t * 5, t)


def zonas_de_rua(rede):
    """Proibido parar/estacionar ao longo do meio-fio e pontos de ônibus."""
    for e in rede.ruas:
        for sd, larg in ((1, e.perf["est_d"]), (-1, e.perf["est_e"])):
            meia = e.perf["hd"] if sd > 0 else e.perf["he"]
            if not larg:
                k = "no_stopping" if e.perf["canteiro"] else "no_parking"
                a, b = e.Ta, e.eixo.L - e.Tb
                n = max(1, int((b - a) / 45)) if len(e.eixo.tr) == 1 else max(1, int((b - a) / 6))
                for i in range(n):
                    _ret(rede, e, a + (b - a) * i / n, a + (b - a) * (i + 1) / n, sd * (meia - 2.6), sd * (meia + 0.3), k)
        for s, sd in e.op.get("onibus", []):
            meia = e.perf["hd"] if sd > 0 else e.perf["he"]
            a, b = (s - 14, s + 8) if sd > 0 else (s - 8, s + 14)
            _ret(rede, e, a, b, sd * (meia - 3.4), sd * (meia + 0.3), "bus_stop")


def _ret(rede, e, a, b, o0, o1, kind, limit=0):
    q = np.vstack([e.eixo.paralela([a, b], o0), e.eixo.paralela([a, b], o1)])
    lo, hi = q.min(0), q.max(0)
    rede.zones.append({"kind": kind, "rect": [round(float(v), 2) for v in (*lo, *(hi - lo))], "limit": limit})
