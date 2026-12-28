"""Cruzamentos: medidas de cada perna, conversões, retenções, travessias,
semáforos e rotatórias."""
import math

import numpy as np

from linha import cruza, dire, ligacao, raio_min, reamostra, suave, unit

ZEBRA = 4.0


class Perna:
    """Ponta de uma rua vista do nó, olhando para fora."""

    def __init__(self, e, ponta):
        self.e, self.ponta = e, ponta
        p = e.perf
        if ponta == "a":
            self.no, self.outro, self.u = e.a, e.b, e.eixo.em(0.0)[1]
            self.hd, self.he, self.sent_sai = p["hd"], p["he"], 1
        else:
            self.no, self.outro, self.u = e.b, e.a, -e.eixo.em(e.eixo.L)[1]
            self.hd, self.he, self.sent_sai = p["he"], p["hd"], -1
        self.ang = math.atan2(self.u[1], self.u[0])
        self.borda = 0.0                                   # do nó ao alinhamento da rua que cruza
        self.zebra = None                                  # centro da travessia, medido do nó
        self.T = 0.0
        self.entram, self.saem, self.grupo = [], [], ""

    def indices(self, sent, kind="drive"):
        return [i for i, f in enumerate(self.e.perf["faixas"]) if f["sent"] == sent and f["kind"] == kind]

    def s(self, m):
        """Distância do nó -> s do eixo da rua."""
        return m if self.ponta == "a" else self.e.eixo.L - m

    def ponto(self, m, lado):
        """lado > 0: metros à direita olhando para fora."""
        return self.no.p + self.u * m + dire(self.u) * lado


def _raio_canto(n, i, j):
    c = n.op.get("cantos", {})
    return c.get((i.outro.id, j.outro.id), c.get((j.outro.id, i.outro.id), n.r))


def medir(rede, n):
    """Onde cada rua para: alinhamento, travessia e retenção."""
    ps = n.pernas = sorted(n.pernas, key=lambda q: q.ang)
    n.cantos = []                                          # (perna i, perna j, ponto do canto, raio)
    if n.controle == "roundabout":
        _medir_rotatoria(rede, n)
        return
    if len(ps) == 2 and n.controle == "none":              # emenda de ruas
        for q in ps:
            q.T = q.borda = n.op.get("emenda", 1.0)
            q.walk = q.T
        _pontas(n)
        return
    for q in ps:
        q.borda, q.rt = 0.0, 0.0
    for k, i in enumerate(ps):
        j = ps[(k + 1) % len(ps)]
        da = (j.ang - i.ang) % (2 * math.pi)
        if len(ps) == 1 or not 0.15 < da < math.radians(165):
            continue
        a, b = n.p + dire(i.u) * i.hd, n.p - dire(j.u) * j.he
        cr = cruza(i.u, j.u)
        t = cruza(b - a, j.u) / cr
        s = cruza(b - a, i.u) / cr
        r = _raio_canto(n, i, j)
        i.borda, j.borda = max(i.borda, t), max(j.borda, s)
        tg = r / math.tan(da / 2)
        i.rt, j.rt = max(i.rt, t + tg), max(j.rt, s + tg)
        n.cantos.append((i, j, a + i.u * t, r))
    sem = n.op.get("sem_zebra", ())
    for q in ps:
        tem = n.op.get("zebra", True) and q.outro.id not in sem
        rq = max([r for i, j, _, r in n.cantos if q in (i, j)], default=n.r)
        # Na esquina bem aberta a travessia vai para onde a guia já está quase reta.
        c0 = max(1.4, 0.42 * n.r, (rq - 3.6) if rq > n.r else 0.0)
        if tem:
            q.zebra = q.borda + c0 + ZEBRA / 2
            q.T = max(q.zebra + ZEBRA / 2 + 1.6, q.rt)
        else:
            q.T = max(q.borda + 2.5, q.rt)
        q.walk = q.zebra or q.T
        # Retenção recuada: abre espaço para a frente do ônibus na conversão.
        q.T += n.op.get("recua", {}).get(q.outro.id, 0.0)
    _pontas(n)


def _pontas(n):
    for q in n.pernas:
        e = q.e
        # Lado +1 = direita do eixo da rua.
        if q.ponta == "a":
            e.Ta, e.walk_a = q.T, {1: q.walk, -1: q.walk}
        else:
            e.Tb, e.walk_b = q.T, {1: e.eixo.L - q.walk, -1: e.eixo.L - q.walk}


def _medir_rotatoria(rede, n):
    o = n.op
    R, w = o.get("raio", 15.0), o.get("larg", 5.0)
    n.R, n.w = R, w
    Ro = R + w / 2 + o.get("folga", 0.0)
    for k, i in enumerate(n.pernas):
        j = n.pernas[(k + 1) % len(n.pernas)]
        n.cantos.append((i, j, None, n.r))
    for q in n.pernas:
        meia = max(q.hd, q.he)
        q.borda = math.sqrt(max((Ro + n.r) ** 2 - (meia + n.r) ** 2, Ro ** 2))
        q.T = q.borda + 1.0
        q.zebra = q.T + 5.5 + ZEBRA / 2 if o.get("zebra", True) else None
        q.walk = q.zebra or q.T
    rede.discos.append((n.p, Ro))
    rede.ilhas.append((n.p, R - w / 2 - o.get("folga", 0.0)))
    _pontas(n)


def _tipo(d0, d1):
    lado, frente = float(d1 @ dire(d0)), float(d1 @ d0)
    if frente < -0.9:
        return "uturn"
    if abs(lado) < 0.42:
        return "straight"
    return "right" if lado > 0 else "left"


def _coleta(n):
    """Faixas que chegam e saem em cada perna: [(índice, id, ponto, direção)]."""
    for q in n.pernas:
        e = q.e
        s = q.s(q.T)
        sec = e.secoes[0] if q.ponta == "a" else e.secoes[-1]
        for lista, sent in ((q.saem, q.sent_sai), (q.entram, -q.sent_sai)):
            for i in q.indices(sent) + q.indices(sent, "bike"):
                p = e.eixo.paralela([s], e.perf["faixas"][i]["off"])[0]
                lista.append((i, sec[2][i], p, q.u if sent == q.sent_sai else -q.u))


def _drive(q, lista):
    return [x for x in lista if q.e.perf["faixas"][x[0]]["kind"] == "drive"]


def _bike(q, lista):
    return [x for x in lista if q.e.perf["faixas"][x[0]]["kind"] == "bike"]


def _dist_guia(q, x, lado_dir):
    f = q.e.perf["faixas"][x[0]]
    return (q.e.perf["hd"] if f["sent"] > 0 else q.e.perf["he"]) - abs(f["off"])


def ligar(rede, n):
    _coleta(n)
    if n.controle == "roundabout":
        rede_rotatoria(rede, n)
        return
    emenda = len(n.pernas) == 2 and n.controle == "none"
    if not emenda:
        n.j = len(rede.junctions)
        rede.junctions.append({"id": n.j, "center": rede.p3(n.p), "radius": round(max(q.T for q in n.pernas) + 1.0, 1), "control": n.controle})
    n.caminhos = []                                        # (perna de origem, de destino, id)
    for q in n.pernas:
        for destino in n.pernas:
            if destino is q:
                continue
            tipo = _tipo(-q.u, destino.u)
            if (q.outro.id, tipo) in n.op.get("proibe", ()) or (q.outro.id, destino.outro.id) in n.op.get("proibe", ()):
                continue
            ent, sai = _drive(q, q.entram), _drive(destino, destino.saem)
            if not ent or not sai:
                continue
            if tipo == "straight" or emenda:
                pares = [(x, sai[min(k, len(sai) - 1)]) for k, x in enumerate(ent)]
            elif tipo == "right":
                pares = [(ent[-1], sai[-1])]
            elif tipo == "left":
                pares = [(ent[0], sai[0])]
            else:
                continue
            for x, y in pares:
                _caminho(rede, n, q, destino, x, y, tipo, "drive")
            for x in _bike(q, q.entram):
                b = _bike(destino, destino.saem)
                if b and tipo == "straight" or b and emenda:
                    _caminho(rede, n, q, destino, x, b[-1], tipo, "bike")
        # Ciclofaixa que acaba: segue pela faixa da direita.
        for x in _bike(q, q.entram):
            if not rede.lanes[x[1]]["next"]:
                for tipo in ("straight", "right", "left"):
                    alvo = [d for d in n.pernas if d is not q and _drive(d, d.saem) and _tipo(-q.u, d.u) == tipo]
                    if alvo:
                        _caminho(rede, n, q, alvo[0], x, _drive(alvo[0], alvo[0].saem)[-1], tipo, "bike")
                        break
        for x in _drive(q, q.entram):
            if not rede.lanes[x[1]]["next"]:
                # Faixa que só existe para uma conversão que não há: usa a saída mais à mão.
                alvo = [d for d in n.pernas if d is not q and _drive(d, d.saem)]
                d = min(alvo, key=lambda d: abs(float(d.u @ dire(-q.u))))
                _caminho(rede, n, q, d, x, _drive(d, d.saem)[-1 if x[0] else 0], _tipo(-q.u, d.u), "drive")
    if not emenda:
        _semaforo(rede, n)
        _retencoes(rede, n)
    _travessias(rede, n)


def _caminho(rede, n, q, d, x, y, tipo, kind):
    rmax = 1e9
    if tipo == "right":
        rmax = _raio_canto(n, q, d) - n.op.get("alivio", {}).get((q.outro.id, d.outro.id), 0.0) + min(_dist_guia(q, x, 1), _dist_guia(d, y, 1))
    rec = n.op.get("recua", {}).get(d.outro.id, 0.0)
    if tipo == "left" and rec:                             # a curva acaba antes da retenção recuada
        rmax = max(9.0, abs(float((y[2] - x[2]) @ y[3])) - rec)
    pts = ligacao(x[2], x[3], y[2], y[3], rmax)
    lid = rede.nova_faixa(pts, road=q.e.nome, width=min(rede.lanes[x[1]]["width"], rede.lanes[y[1]]["width"]), kind=kind,
                          limit=min(q.e.lim, d.e.lim), junction=n.j, turn=tipo if n.j >= 0 else "straight", next=[y[1]], one_way=True)
    rede.lanes[x[1]]["next"].append(lid)
    n.caminhos.append((q, d, lid))
    q.raio_min = min(getattr(q, "raio_min", 1e9), raio_min(pts)) if tipo in ("left", "right") else getattr(q, "raio_min", 1e9)


def _semaforo(rede, n):
    if n.controle != "light":
        return
    fases = n.op.get("fases")
    if fases is None:                                      # pernas opostas abrem juntas
        fases, usado = [], set()
        for q in n.pernas:
            if q.outro.id in usado:
                continue
            g = [q.outro.id] + [d.outro.id for d in n.pernas if d is not q and float(d.u @ q.u) < -0.8]
            usado.update(g)
            fases.append(g)
        chega = lambda g: any(q.entram for q in n.pernas if q.outro.id in g)
        fases = [g for g in fases if chega(g)]
    verdes = n.op.get("verdes", [20, 16])
    out = []
    for k, g in enumerate(fases):
        nome = f"J{n.j}{chr(65 + k)}"
        for q in n.pernas:
            if q.outro.id in g and q.entram:
                q.grupo = nome
        out.append({"groups": [nome], "green": verdes[k % len(verdes)], "yellow": 4 if max(q.e.lim for q in n.pernas) >= 60 else 3, "all_red": 2})
    for q in n.pernas:
        if q.zebra is None:
            continue
        q.pgrupo = f"P{n.j}{n.pernas.index(q)}"
        for k, g in enumerate(fases):                      # pedestre passa com a perna no vermelho
            if q.outro.id not in g or not q.entram:
                out[k]["groups"].append(q.pgrupo)
    if n.op.get("ped_exclusivo"):
        out.append({"groups": [q.pgrupo for q in n.pernas if q.zebra], "green": 12, "yellow": 3, "all_red": 2})
        for f in out[:-1]:
            f["groups"] = [g for g in f["groups"] if not g.startswith("P")]
    rede.lights.append({"junction": n.j, "offset": n.op.get("offset", 0), "phases": out, "heads": []})
    n.luz = len(rede.lights) - 1


def _pref(n, q):
    """A via da perna tem preferência?"""
    p = n.op.get("pref", ())
    p = (p,) if isinstance(p, str) else p
    return q.e.nome in p or q.outro.id in p


def _retencoes(rede, n):
    for q in n.pernas:
        if n.controle == "light":
            c = "light"
        elif n.controle in ("stop", "yield"):
            c = "none" if _pref(n, q) else n.op.get("controle_de", {}).get(q.outro.id, n.controle)
        else:
            c = "none"
        q.controle = c
        for x in q.entram:
            L = _len(rede.lanes[x[1]]["pts"])
            rede.stops.append({"lane": x[1], "s": round(L - 0.3, 2), "control": c, "group": q.grupo, "junction": n.j})
        if q.entram and (c != "none" or q.zebra is not None):
            rede.retencoes.append((q.e, q.s(q.T), -q.sent_sai, "yield" if c == "yield" else "stop"))


def _len(pts):
    return float(np.linalg.norm(np.diff(np.array(pts), axis=0), axis=1).sum())


def cruza_em(lane, a, b):
    """s em que a faixa cruza o segmento a-b, ou None."""
    p = np.array(lane["pts"])
    s = 0.0
    r = np.array([b[0] - a[0], b[1] - a[1]])
    for u, w in zip(p, p[1:]):
        d = np.array([w[0] - u[0], w[2] - u[2]])
        L = float(np.linalg.norm(w - u))
        den = cruza(d, r)
        if abs(den) > 1e-9:
            t = cruza(np.array([a[0] - u[0], a[1] - u[2]]), r) / den
            k = cruza(np.array([a[0] - u[0], a[1] - u[2]]), d) / den
            if -1e-6 <= t <= 1 + 1e-6 and 0 <= k <= 1:
                return round(s + t * L, 2)
        s += L
    return None


def _travessias(rede, n):
    c = rede.calcada * 0.5
    for q in n.pernas:
        if q.zebra is None:
            continue
        a, b = q.ponto(q.zebra, -(q.he + 0.6)), q.ponto(q.zebra, q.hd + 0.6)
        ids = [l for _, _, l in n.caminhos] + [x[1] for x in q.entram + q.saem]
        ls = []
        for l in ids:
            s = cruza_em(rede.lanes[l], a, b)
            if s is not None:
                ls.append([l, s])
        q.cw = rede.crosswalk(a, b, ls, getattr(q, "pgrupo", ""), n.op.get("escola", False))
        rede.liga_calcada(rede.no_calcada(q.ponto(q.zebra, -(q.he + c))), rede.no_calcada(q.ponto(q.zebra, q.hd + c)), "cross", q.cw)
    # Calçada dando a volta em cada esquina.
    ps = n.pernas
    for k, i in enumerate(ps):
        j = ps[(k + 1) % len(ps)]
        if i is j or not (i.e.perf["guia"] and j.e.perf["guia"]):
            continue
        a, b = i.ponto(i.walk, i.hd + c), j.ponto(j.walk, -(j.he + c))
        na, nb = rede.no_calcada(a), rede.no_calcada(b)
        if n.controle == "roundabout":
            pts = _arco_calcada(n, i, j, c)
        else:
            canto = next((q[2] for q in n.cantos if q[0] is i and q[1] is j), None)
            pts = [] if canto is None else [canto + unit(dire(i.u) - dire(j.u)) * c * 1.25]
        for q in pts:
            m = rede.no_calcada(q)
            rede.liga_calcada(na, m)
            na = m
        rede.liga_calcada(na, nb)


def _arco_calcada(n, i, j, c):
    Ro = n.R + n.w / 2 + n.op.get("folga", 0.0) + c
    da = (j.ang - i.ang) % (2 * math.pi)
    m0, m1 = math.asin(min((i.hd + n.r) / (Ro + n.r), 0.99)), math.asin(min((j.he + n.r) / (Ro + n.r), 0.99))
    k = max(2, int((da - m0 - m1) * Ro / 5))
    return [n.p + np.array([math.cos(t), math.sin(t)]) * Ro for t in np.linspace(i.ang + m0, i.ang + da - m1, k)] if da > m0 + m1 else []


def rede_rotatoria(rede, n):
    """Anel de uma faixa, sentido anti-horário visto de cima. Entrar é dar a preferência."""
    n.j = len(rede.junctions)
    rede.junctions.append({"id": n.j, "center": rede.p3(n.p), "radius": round(max(q.T for q in n.pernas) + 1.0, 1), "control": "roundabout"})
    n.caminhos = []
    R, ps = n.R, n.pernas
    at = lambda t: n.p + np.array([math.cos(t), math.sin(t)]) * R
    tan = lambda t: np.array([math.sin(t), -math.cos(t)])
    D = math.radians(n.op.get("abre", 36))
    ent, sai = {}, {}
    for q in ps:                                           # um pouco antes sai, um pouco depois entra
        sai[q], ent[q] = q.ang + D, q.ang - D

    def arco(t0, t1):
        k = max(2, math.ceil((t0 - t1) * R / 1.3))
        return [at(t) for t in np.linspace(t0, t1, k + 1)]
    kw = {"junction": n.j, "one_way": True, "width": n.w, "limit": n.op.get("lim", 30), "road": n.op.get("nome", "Rotatória")}
    sob, entre = {}, {}
    for q in ps:
        sob[q] = rede.nova_faixa(arco(sai[q], ent[q]), **kw)
    for k, q in enumerate(ps):                             # segue para a perna anterior (ângulo menor)
        d = ps[k - 1]
        t1 = sai[d]
        while t1 > ent[q] - 1e-6:
            t1 -= 2 * math.pi
        if ent[q] - t1 > math.radians(1.5):
            entre[q] = rede.nova_faixa(arco(ent[q], t1), **kw)
            rede.lanes[sob[q]]["next"].append(entre[q])
        else:
            entre[q] = sob[q]
        rede.lanes[entre[q]]["next"].append(sob[d])
        n.caminhos += [(None, None, sob[q]), (None, None, entre[q])]
    for k, q in enumerate(ps):
        w = min(3.6, n.w)
        for x in _drive(q, q.saem):
            origem = entre[ps[(k + 1) % len(ps)]]
            pts = suave(at(sai[q]), tan(sai[q]), x[2], x[3])
            l = rede.nova_faixa(pts, **{**kw, "width": w, "turn": "right", "next": [x[1]]})
            rede.lanes[origem]["next"].append(l)
            n.caminhos.append((None, q, l))
            q.raio_sai = raio_min(pts)
        for x in q.entram:
            pts = suave(x[2], x[3], at(ent[q]), tan(ent[q]))
            bike = q.e.perf["faixas"][x[0]]["kind"] == "bike"
            l = rede.nova_faixa(pts, **{**kw, "width": w, "turn": "right", "next": [entre[q]], "road": q.e.nome, "kind": "bike" if bike else "drive"})
            rede.lanes[x[1]]["next"].append(l)
            n.caminhos.append((q, None, l))
            q.raio_ent = raio_min(pts)
            L = _len(rede.lanes[x[1]]["pts"])
            rede.stops.append({"lane": x[1], "s": round(L - 0.3, 2), "control": "yield", "group": "", "junction": n.j})
            if q.zebra is not None:
                rede.stops.append({"lane": x[1], "s": round(L - (q.zebra + 3.6 - q.T), 2), "control": "none", "group": "", "junction": -1})
        q.controle = "yield"
        rede.retencoes.append((q.e, q.s(q.T), -q.sent_sai, "yield"))
        if q.zebra is not None:
            rede.retencoes.append((q.e, q.s(q.zebra + 3.6), -q.sent_sai, "stop"))
    _travessias(rede, n)
