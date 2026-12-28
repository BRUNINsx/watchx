"""Malha viária a partir de nós e ruas: faixas, cruzamentos, semáforos,
travessias, calçadas e vagas. A pintura, as placas e o chão leem daqui.

Uso: r = Rede("cidade", altura); r.no("A", 0, 0, "stop", pref="Rua X");
r.rua("Rua X", "A", "B", perfil(...), lim=40); r.montar(); r.json().
"""
import math

import numpy as np

import cruzamento
from linha import Eixo, dire, unit, yaw

ZEBRA = 4.0


def perfil(f=(3.3,), r=(3.3,), canteiro=0.0, est_d=0.0, est_e=0.0, bici_d=0.0, bici_e=0.0, folga=0.0, eixo="cont", bordo=False, piso="asfalto", guia=True):
    """Seção da rua. f = faixas no sentido em que ela é desenhada, r = no contrário
    (vazio: mão única); sempre do eixo para o meio-fio. folga = pavimento livre entre a
    faixa e a guia, para a traseira de caminhão e ônibus. guia = False: estrada sem meio-fio nem calçada."""
    out, hd, he = [], 0.0, 0.0
    ini = canteiro / 2 if r else -sum(f) / 2
    x = ini
    for i, w in enumerate(f):
        out.append({"kind": "drive", "sent": 1, "i": i, "off": x + w / 2, "w": w})
        x += w
    if bici_d:
        out.append({"kind": "bike", "sent": 1, "i": len(f), "off": x + bici_d / 2, "w": bici_d})
    hd = x + bici_d + est_d + folga
    x = canteiro / 2 if r else sum(f) / 2
    for i, w in enumerate(r):
        out.append({"kind": "drive", "sent": -1, "i": i, "off": -(x + w / 2), "w": w})
        x += w
    if bici_e:
        out.append({"kind": "bike", "sent": -1, "i": len(r), "off": -(x + bici_e / 2), "w": bici_e})
    he = x + bici_e + est_e + folga
    return {"faixas": out, "hd": hd, "he": he, "canteiro": canteiro if r else 0.0, "est_d": est_d, "est_e": est_e,
            "bici_d": bici_d, "bici_e": bici_e, "folga": folga, "eixo": eixo, "bordo": bordo, "unica": not r, "nf": len(f), "nr": len(r), "piso": piso, "guia": guia}


class No:
    def __init__(self, id, x, z, controle, r, op):
        self.id, self.p, self.controle, self.r, self.op = id, np.array([x, z], float), controle, r, op
        self.pernas, self.j = [], -1


class Rua:
    def __init__(self, k, nome, a, b, perf, lim, eixo, op):
        self.k, self.nome, self.a, self.b, self.perf, self.lim, self.eixo, self.op = k, nome, a, b, perf, lim, eixo, op
        self.Ta = self.Tb = 0.0
        self.secoes = []                                   # [(s0, s1, {índice da faixa no perfil: id})]

    def faixa_em(self, i, s):
        """(id, s na faixa) da faixa `i` do perfil no ponto `s` do eixo."""
        for s0, s1, ids in self.secoes:
            if s0 - 2e-3 <= s <= s1 + 2e-3:
                f = self.perf["faixas"][i]
                return ids[i], (s - s0 if f["sent"] > 0 else s1 - s)
        raise ValueError(f"{self.nome}: s={s:.1f} fora de {self.Ta:.1f}..{self.eixo.L - self.Tb:.1f}")

    def da_ponta(self, sent):
        """Índice da faixa de rolamento mais à direita do sentido."""
        c = [i for i, f in enumerate(self.perf["faixas"]) if f["sent"] == sent and f["kind"] == "drive"]
        return c[-1]


class Rede:
    def __init__(self, nome, altura=lambda x, z: 0.0, calcada=3.0):
        self.nome, self.altura, self.calcada = nome, altura, calcada
        self.nos, self.ruas = {}, []
        self.lanes, self.stops, self.junctions, self.lights, self.crosswalks = [], [], [], [], []
        self.walk_n, self.walk_e, self._walk_ix = [], [], {}
        self.parking, self.zones, self.signs, self.spots = [], [], [], {}
        self.routes, self.cameras, self.courses = [], [], []
        self.ilhas, self.discos = [], []                  # rotatórias: (centro, raio)
        self.retencoes = []                               # pintura: (p, d, largura esquerda, direita, tipo)

    # --- descrição ---
    def no(self, id, x, z, controle="none", r=6.0, **op):
        self.nos[id] = No(id, x, z, controle, r, op)

    def rua(self, nome, a, b, perf, lim=40, via=(), **op):
        """via = [(x, z, raio)] pontos intermediários com curva arredondada."""
        pts = [self.nos[a].p] + [np.array(q[:2], float) for q in via] + [self.nos[b].p]
        e = Rua(len(self.ruas), nome, self.nos[a], self.nos[b], perf, lim, Eixo(pts, [q[2] for q in via]), op)
        self.ruas.append(e)
        return e

    def entre(self, a, b):
        """Rua que liga os nós a e b (em qualquer ordem)."""
        for e in self.ruas:
            if {e.a.id, e.b.id} == {a, b}:
                return e
        raise KeyError((a, b))

    def faixa(self, a, b, i=0, onde=0.5):
        """Id da faixa i (0 = junto ao eixo; -1 = da direita) de quem vai do nó a ao nó b."""
        e = self.entre(a, b)
        sent = 1 if e.a.id == a else -1
        c = [k for k, f in enumerate(e.perf["faixas"]) if f["sent"] == sent and f["kind"] == "drive"]
        s = e.Ta + (e.eixo.L - e.Ta - e.Tb) * (onde if sent > 0 else 1 - onde)
        return e.faixa_em(c[i], s)[0]

    # --- montagem ---
    def p3(self, q, dy=0.0):
        return [round(float(q[0]), 3), round(float(self.altura(q[0], q[1])) + dy, 3), round(float(q[1]), 3)]

    def nova_faixa(self, pts, **k):
        d = {"id": len(self.lanes), "road": "", "pts": [self.p3(q) for q in pts], "width": 3.3, "limit": 40, "kind": "drive",
             "left": -1, "right": -1, "opposite": -1, "change_left": False, "change_right": False, "next": [],
             "junction": -1, "turn": "straight", "one_way": False, "overtake": False}
        d.update(k)
        self.lanes.append(d)
        return d["id"]

    def montar(self):
        for e in self.ruas:
            e.a.pernas.append(cruzamento.Perna(e, "a"))
            e.b.pernas.append(cruzamento.Perna(e, "b"))
        for n in self.nos.values():
            cruzamento.medir(self, n)
        for e in self.ruas:
            self._faixas(e)
        for n in self.nos.values():
            cruzamento.ligar(self, n)
        for e in self.ruas:
            self._calcadas(e)
            for t in e.op.get("travessias", []):
                self._travessia(e, t)
        return self

    def _faixas(self, e):
        """Corta a rua em seções: perto dos cruzamentos a linha é contínua."""
        s0, s1 = e.Ta, e.eixo.L - e.Tb
        L, p = s1 - s0, e.perf
        multi = max(p["nf"], p["nr"]) > 1
        if L < 6:
            raise ValueError(f"{e.nome} {e.a.id}-{e.b.id}: rua curta demais ({L:.1f} m)")
        # Rua sem cruzamento na ponta (só emenda) não precisa do trecho contínuo ali.
        ca = 20.0 if len(e.a.pernas) > 2 else 0.0
        cb = 20.0 if len(e.b.pernas) > 2 else 0.0
        cortes = [s0, s1]
        if (multi and L > 48) or (p["eixo"] == "secc" and L > 70):
            cortes = [s0] + ([s0 + ca] if ca else []) + ([s1 - cb] if cb else []) + [s1]
        for x in e.op.get("cortes", []):                   # trechos com regra própria (ultrapassagem)
            cortes.append(x)
        cortes = sorted(set(round(c, 3) for c in cortes))
        n = len(cortes) - 1
        for k in range(n):
            a, b = cortes[k], cortes[k + 1]
            livre = n == 1 or (a >= s0 + ca - 0.01 and b <= s1 - cb + 0.01)
            if n == 1 and L <= 70:
                livre = False
            passo = 6.0 if self._plana(e) else 3.0
            ss = e.eixo.amostras(a, b, passo)
            ids, base = {}, len(self.lanes)
            for i, f in enumerate(p["faixas"]):
                ids[i] = base + i
            passa = e.op.get("ultrapassa")
            for i, f in enumerate(p["faixas"]):
                pts = e.eixo.paralela(ss, f["off"])
                viz = [q for q, g in enumerate(p["faixas"]) if g["sent"] == f["sent"]]
                pos = viz.index(i)
                esq = viz[pos - 1] if pos > 0 else -1
                dir_ = viz[pos + 1] if pos + 1 < len(viz) else -1
                opp = -1
                if f["i"] == 0 and not p["unica"] and not p["canteiro"]:
                    opp = next(q for q, g in enumerate(p["faixas"]) if g["sent"] != f["sent"] and g["i"] == 0)
                # Linha branca entre faixas: contínua só na chegada ao cruzamento do próprio sentido.
                chega = (b >= s1 - 0.01 and cb) if f["sent"] > 0 else (a <= s0 + 0.01 and ca)
                troca = f["kind"] == "drive" and not chega
                if passa is not None:
                    ult = any(x0 - 0.01 <= a and b <= x1 + 0.01 and f["sent"] in sent for x0, x1, sent in passa)
                else:
                    ult = p["eixo"] == "secc" and livre
                self.nova_faixa(pts if f["sent"] > 0 else pts[::-1], road=e.nome, width=f["w"], limit=e.lim, kind=f["kind"],
                                left=ids.get(esq, -1), right=ids.get(dir_, -1), opposite=ids.get(opp, -1),
                                change_left=bool(troca and esq >= 0),
                                change_right=bool(troca and dir_ >= 0 and p["faixas"][dir_]["kind"] == "drive"),
                                one_way=p["unica"], overtake=bool(ult and opp >= 0))
            e.secoes.append((a, b, ids))
        for (_, _, u), (_, _, w) in zip(e.secoes, e.secoes[1:]):
            for i, f in enumerate(p["faixas"]):
                x, y = (u[i], w[i]) if f["sent"] > 0 else (w[i], u[i])
                self.lanes[x]["next"].append(y)

    def _plana(self, e):
        h = [self.altura(*e.eixo.em(s)[0]) for s in np.linspace(0, e.eixo.L, 24)]
        return max(h) - min(h) < 0.05

    # --- calçada ---
    def no_calcada(self, q):
        k = (round(float(q[0]), 1), round(float(q[1]), 1))
        if k not in self._walk_ix:
            self._walk_ix[k] = len(self.walk_n)
            self.walk_n.append(self.p3(q, 0.15))
        return self._walk_ix[k]

    def liga_calcada(self, a, b, tipo="side", cw=None):
        if a != b:
            self.walk_e.append([a, b, tipo] if cw is None else [a, b, tipo, cw])

    def _calcadas(self, e):
        if not e.perf["guia"]:
            return
        for lado in (1, -1):
            meia = e.perf["hd"] if lado > 0 else e.perf["he"]
            off = lado * (meia + self.calcada * 0.5)
            m0, m1 = e.walk_a[lado], e.walk_b[lado]
            extra = [t["s"] for t in e.op.get("travessias", [])]
            ss = sorted(e.eixo.amostras(m0, m1, 25.0, 4.0) + extra)
            ant = None
            for s in ss:
                q = self.no_calcada(e.eixo.paralela([s], off)[0])
                if ant is not None:
                    self.liga_calcada(ant, q)
                ant = q

    def _travessia(self, e, t):
        """Faixa de pedestres no meio da quadra. t = {s, grupo?, escola?}."""
        s, p = t["s"], e.perf
        a = e.eixo.paralela([s], -(p["he"] + 0.6))[0]
        b = e.eixo.paralela([s], p["hd"] + 0.6)[0]
        ls = []
        meio = ZEBRA / 2 + 1.6
        for i, f in enumerate(p["faixas"]):
            lid, q = e.faixa_em(i, s)
            ls.append([lid, round(q, 2)])
            if f["kind"] == "drive":
                ini, q0 = e.faixa_em(i, s - f["sent"] * meio)
                self.stops.append({"lane": ini, "s": round(q0, 2), "control": "light" if t.get("grupo") else "none",
                                   "group": t.get("grupo", ""), "junction": -1})
        cw = self.crosswalk(a, b, ls, "P" + t["grupo"] if t.get("grupo") else "", t.get("escola", False))
        t["cw"] = cw
        ca, cb = p["he"] + self.calcada * 0.5, p["hd"] + self.calcada * 0.5
        self.liga_calcada(self.no_calcada(e.eixo.paralela([s], -ca)[0]), self.no_calcada(e.eixo.paralela([s], cb)[0]), "cross", cw)
        c, d = e.eixo.em(s)
        for sn in (1, -1):
            self.retencoes.append((e, s - sn * meio, sn, "stop"))

    def crosswalk(self, a, b, lanes, group="", school=False):
        self.crosswalks.append({"a": self.p3(a), "b": self.p3(b), "width": ZEBRA, "lanes": lanes, "group": group, "school": bool(school)})
        return len(self.crosswalks) - 1

    # --- pontos avulsos ---
    def spot(self, nome, x, z, dir_yaw):
        self.spots[nome] = {"pos": self.p3((x, z)), "yaw": round(dir_yaw, 4)}

    def partida(self, nome, a, b, s, i=-1, folga=0.0):
        """Ponto de partida de quem vai de a para b, a `s` metros do começo: encostado na
        guia se a rua tem estacionamento (tira as vagas dali), senão na própria faixa."""
        e = self.entre(a, b)
        sent = 1 if e.a.id == a else -1
        c = [k for k, f in enumerate(e.perf["faixas"]) if f["sent"] == sent and f["kind"] == "drive"]
        se = e.Ta + s if sent > 0 else e.eixo.L - e.Tb - s
        p, d = e.eixo.em(se)
        off = e.perf["faixas"][c[i]]["off"]
        est, meia = (e.perf["est_d"], e.perf["hd"]) if sent > 0 else (e.perf["est_e"], e.perf["he"])
        if est:
            off = sent * (meia - est / 2 - 0.1)
        q = p + dire(d) * off
        self.spot(nome, q[0], q[1], yaw(d * sent))
        self.parking = [v for v in self.parking if v["id"].startswith("vaga") or np.hypot(v["pos"][0] - q[0], v["pos"][2] - q[1]) > 7.0 + folga]
        return e.faixa_em(c[i], se)[0]

    def json(self):
        return {"lanes": self.lanes, "stops": self.stops, "junctions": self.junctions, "lights": self.lights,
                "crosswalks": self.crosswalks, "walk": {"nodes": self.walk_n, "edges": self.walk_e}, "parking": self.parking,
                "zones": self.zones, "signs": self.signs, "spots": self.spots, "routes": self.routes, "cameras": self.cameras,
                "courses": self.courses}
