"""Caminhões e ônibus. A cabine (ou a carroceria inteira do ônibus) é um campo só, com
cortes; chassi e cargas estão em `carga.py`. A cabine por dentro usa `cabine.carro`."""
import numpy as np

import cabine
import carga
import rodas
from campo import A, Plano, contorno, cresce, giro, juntos
from carro import Carro, _limpadores, _luzes, _puxador, carcaca, marcador_rodas
from saida import Modelo
from solido import barra, bloco, cano, curva3, forma, junta, placa, quads, torno
from specs import S

PI = np.pi


class Pesado(Carro):
    """Casca de cabine ou de carroceria. Reaproveita os cortes de Carro."""

    def __init__(self, nome, ficha, nivel, eixos=None):
        self.nome, self.f, self.nivel, self.s = nome, ficha, nivel, S[nome]
        self.larg, self.alt, self.comp = self.s["size"]
        self.W = ficha.get("W", self.larg / 2)
        self.ax = self.s["axles"] if eixos is None else eixos
        self.zf, self.zt = min(p[0] for p in ficha["lado"]), max(p[0] for p in ficha["lado"])
        lado = Plano(contorno(ficha["lado"], 6))
        q = ficha["planta"]
        planta = Plano(contorno([(x, z, r) for x, z, r in q] + [(-x, z, r) for x, z, r in q[::-1]], 6))
        cx, inc = ficha.get("coroa", 0.05), ficha.get("tomba", 0.03)
        yb = ficha["cinto"]

        def corpo(P):
            x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
            return juntos(lado(z, y + cx * (x / self.W) ** 4), planta(x + inc * np.clip(y - yb, 0, 3), z), ficha.get("quina", 0.09))
        self.corpo_f = self.cab_f = corpo
        self.total = corpo

    def solido(self, d=0.0, mat="paint", grade=None, piso=None, z1=None):
        """O campo afastado `d` para dentro; piso e z1 aparam o vão."""
        f = self.f
        y0, y1 = min(p[1] for p in f["lado"]), max(p[1] for p in f["lado"])
        g = grade or [(10, 14, max(10, int((self.zt - self.zf) * 5))), (6, 8, max(5, int((self.zt - self.zf) * 1.5))), (3, 3, 3)][self.nivel]
        a, b = (self.zf if piso is None else self.zf), self.zt if z1 is None else z1
        lo = y0 if piso is None else piso

        def campo(P):
            v = self.corpo_f(P) + d
            if piso is not None:
                v = juntos(v, np.maximum(piso - P[:, 1], P[:, 2] - b), 0.02)
            return v
        m = 0.36
        return forma(campo, (-self.W + m, self.W - m, lo + m, y1 - m, a + m, b - m), g, mat, alcance=1.4, inclina=4)

    def caixas(self, folga=0.075, mat="void"):
        """Cilindros das caixas de roda que tocam a casca."""
        out = []
        for a in self.ax:
            if a["z"] + a["r"] < self.zf or a["z"] - a["r"] > self.zt + 0.2:
                continue
            r, x0 = a["r"] + folga, a["x"] - a["w"] / 2 - 0.1
            for l in (-1, 1):
                out.append(torno([(0, x0 * l), (r - 0.02, x0 * l), (r, (x0 + 0.03) * l), (r, 1.6 * l), (0, 1.6 * l)], [36, 18, 10][self.nivel], mat).move((0, a["r"], a["z"])))
        return out

    def aneis(self):
        """Frestas das portas e tampas: anéis que entram 12 mm na chapa."""
        dentro = self.solido(0.012, "void")
        out = []
        for eixo, q, a, b in self.f.get("frestas", []):
            q = contorno(q, 8)
            out.append(barra(q, eixo, a, b).menos(barra(cresce(q, -0.007), eixo, a - 0.1, b + 0.1)).menos(dentro))
        return out

    def janelas(self):
        """(polígono, lado) de tudo que é vidro lateral; lado 0 = os dois."""
        f = self.f
        return [(f["janela"], f.get("janela_lado", 0))] + list(f.get("outras", [])) + [(v, 1) for p in f.get("portas", []) for v in folhas(p)]


def folhas(p):
    """Vidros das duas folhas de uma porta de ônibus: (z0, z1, y0, y1)."""
    z0, z1, y0, y1 = p
    m = (z0 + z1) / 2
    return [[(a, y0 + 0.14, 0.05), (b, y0 + 0.14, 0.05), (b, y1 - 0.07, 0.05), (a, y1 - 0.07, 0.05)] for a, b in ((z0 + 0.07, m - 0.045), (m + 0.045, z1 - 0.07))]


def construir(nome, ficha):
    t = S[nome].get("trailer")
    Modelo.rodas = {"wheel": 2, "wheelr": 2 * (len(S[nome]["axles"]) - 1), "hub": 2, "hubr": 2 * (len(S[nome]["axles"]) - 1)}
    out = [(_jogador if n == 0 else _transito)(Pesado(nome, ficha, n)) for n in range(3)]
    if t:
        ft = ficha.get("trailer", {})
        for n in range(3):
            m = Modelo(nome + "_trailer")
            m.rodas = {"wheel": 2 * len(t["axles"]), "hub": 2 * len(t["axles"])}
            if "lado" in ft:
                c = Pesado(nome, ft, n, t["axles"])
                _carroceria(c, m) if n == 0 else _simples(c, m)
            else:
                p = carga.montar(ft["carga"], n, t["axles"], S[nome])
                if n == 0:
                    for k, v in p.items():
                        m.poe(k, v)
                else:
                    m.poe("body", [x for k, v in p.items() if not k.startswith("school") for x in v] + _rodas_simples(t["axles"], n))
                    m.extra["body"] = marcador_rodas(t["axles"])
            if n == 0:
                _rodas(m, t["axles"], nome, True)
            out.append(m)
    return out


def _rodas(mod, eixos, nome, reboque=False):
    s = S[nome]
    a, b = eixos[0], eixos[-1] if not reboque else eixos[0]
    if len(eixos) > 1:
        b = eixos[1]
    for e in s["wheels"]:
        if not reboque:
            mod.poe("wheel_" + e, rodas.roda_pesada(e, a["r"], a["w"], False))
        mod.poe(("wheel_" if reboque else "wheelr_") + e, rodas.roda_pesada(e, b["r"], b["w"], True, True))
    tambor = lambda w: torno([(0, -0.02), (b["r"] * 0.42, -0.02), (b["r"] * 0.42, -w), (0, -w)], 20, "iron")
    mod.poe("hub", tambor(0.16))
    if not reboque:
        mod.poe("hubr", tambor(0.26))


def _rodas_simples(eixos, n):
    return [rodas.roda_simples(a["r"], a["w"], 18 if n == 1 else 8, a["x"] * l, a["z"]) for a in eixos for l in (-1, 1)]


def _corta_vidro(c, casco, q, corte, borda=0.022):
    """(moldura + vidro separados, resto): a borracha fica preta em volta do vidro."""
    b, casco = c.fura(casco, corte(cresce(q, borda)), "liner")
    p, b = c.fura(b.troca(paint="seal", liner="piano"), corte(q), "piano")
    return b.sem("_tampa"), p.so("seal", "paint").pinta("glass"), casco


def _casca(c, mod):
    """Chapa com vão, vidros e portas. Devolve o vão (sólido de ar)."""
    f = c.f
    z0, z1, piso = f["vao"]
    esp = f.get("parede", 0.05)
    c.vao_f = lambda P: juntos(c.corpo_f(P) + esp, np.maximum(piso - P[:, 1], np.maximum(P[:, 2] - z1, z0 - P[:, 2])), 0.02)
    ar = c.solido(esp, "liner", None, piso, z1)
    for p in f.get("portas", []):                                          # degrau embaixo de cada porta
        ar = ar.mais(barra([(p[0] + 0.05, p[2] + 0.06), (p[1] - 0.05, p[2] + 0.06), (p[1] - 0.05, piso + 0.3), (p[0] + 0.05, piso + 0.3)], "x", c.W - 0.42, c.W - 0.06, "rubber"))
    for a, b in f.get("abertos", []):                                       # ponta ligada à sanfona
        ar = ar.mais(barra([(-c.W + 0.13, piso), (c.W - 0.13, piso), (c.W - 0.13, f["salao"]["teto"] - 0.04), (-c.W + 0.13, f["salao"]["teto"] - 0.04)], "z", a, b, "rubber"))
    ar = ar.menos(*c.caixas(0.1, "dash"))
    g, dono = ar._faces_n()
    cen = np.stack([np.bincount(dono, ar.v[ar.lv][:, k]) / ar.conta() for k in range(3)], 1)
    ar.m = ["rubber" if y < piso + 0.06 and m != "dash" else m if m != "liner" else ("dash2" if y < f["cinto"] else "liner") for y, m in zip(cen[:, 1], ar.m)]
    casco = c.solido().menos(*c.caixas())
    if f.get("frestas"):
        casco = casco.menos(*c.aneis())
    luz, casco = _luzes(c, casco, mod)
    extra = list(luz)
    for q, mat in f.get("faixas", []):
        p, casco = casco.separa(c.lateral(q, 0))
        extra.append(p.troca(paint=mat).sem("_tampa"))
    for q, x0, mat in f.get("recessos", []):                               # degraus da cabine
        for l in (-1, 1):
            _, casco = c.fura(casco, c.lateral(q, l, x0=x0), mat)
    c.ar = ar
    casco = casco.menos(ar)
    vid = []
    esp2 = lambda q: q + [(-x, y, r) for x, y, r in q[::-1]]
    for nome, a, b in (("parabrisa", c.zf - 0.5, c.zf + 0.7), ("vigia", c.zt - 0.6, c.zt + 0.5)):
        if f.get(nome):
            b_, v, casco = _corta_vidro(c, casco, contorno(esp2(f[nome]), 8), lambda q, a=a, b=b: barra(q, "z", a, b))
            lat = [c.lateral(cresce(contorno(q, 8), 0.012), l, x0=c.W - 0.3) for q, l0 in c.janelas()[(1 if f.get("portas_cab") else 0):len(c.janelas()) - 2 * len(f.get("portas", []))] for l in ((-1, 1) if l0 == 0 else (l0,))]
            lat += [c.lateral(contorno([(p[0], p[2]), (p[1], p[2]), (p[1], p[3]), (p[0], p[3])], 12), 1, x0=c.W - 0.3) for p in f.get("portas", [])]
            lat += [c.lateral(contorno(f["porta"], 6), l, x0=c.W - 0.25) for l, _ in f.get("portas_cab", ())]
            b_ = b_.menos(*lat) if lat else b_                             # a moldura não pode tapar o vidro do lado
            extra.append(b_)
            vid.append(v.menos(*lat).afasta(-0.004) if lat else v.afasta(-0.004))
    for lado, tag in f.get("portas_cab", ()):                                # portas de caminhão
        qp = contorno(f["porta"], 6)
        porta = casco.comum(c.lateral(qp, lado, "seal", x0=c.W - 0.25))
        casco = casco.menos(c.lateral(cresce(qp, 0.0065), lado, "seal", x0=c.W - 0.25))
        b_, v, porta = _corta_vidro(c, porta, contorno(f["janela"], 6), lambda q, l=lado: c.lateral(q, l), 0.024)
        porta = junta([porta, b_])
        zd = min(p[0] for p in f["porta"])
        pv = c.raio_ate((0, f["cinto"] - 0.3, zd + 0.03), (lado, 0, 0))
        pv = A([pv[0] - 0.03 * lado, f["cinto"] - 0.3, zd])
        mod.poe("door_" + tag, porta.sem("_tampa").enxuga(1.2), pv)
        mod.poe("window_" + tag, v.enxuga(1.2).afasta(-0.012), (pv[0], f["cinto"], pv[2] + 0.4))
        _puxador(c, mod, lado, tag, pv)
    jan = [(q, l) for q, l in c.janelas()[(1 if f.get("portas_cab") else 0):]]
    nf = len(f.get("portas", [])) * 2
    lisas = jan[:len(jan) - nf] if nf else jan
    for q, l0 in lisas:
        for l in ((-1, 1) if l0 == 0 else (l0,)):
            b_, v, casco = _corta_vidro(c, casco, contorno(q, 8), lambda q_, l=l: c.lateral(q_, l, x0=c.W - 0.3), 0.012)
            extra.append(b_)
            if q is f["janela"] and f.get("volante", True) and c.ax[0]["steer"]:     # a do motorista desce
                m = v.v[v.lv].mean(0)
                mod.poe("window_l", v.enxuga(1.2).afasta(-0.012), (m[0], f["cinto"], m[2]))
                continue
            vid.append(v.afasta(-0.005))
            zs, ys = [p[0] for p in q], [p[1] for p in q]
            if f.get("basculas", True) and max(zs) - min(zs) > 0.7:         # travessa da janela de correr
                y = max(ys) - 0.3
                pa, pb = (c.raio_ate((0, y, z), (l, 0, 0)) for z in (min(zs), max(zs)))
                extra.append(cano([pa - A([l * 0.012, 0, 0]), pb - A([l * 0.012, 0, 0])], 0.012, 6, "piano", chato=0.7))
    for i, p in enumerate(f.get("portas", [])):                            # portas de ônibus: duas folhas de vidro
        qp = contorno([(p[0], p[2], 0.03), (p[1], p[2], 0.03), (p[1], p[3], 0.05), (p[0], p[3], 0.05)], 12)
        porta = casco.comum(c.lateral(qp, 1, "seal", x0=c.W - 0.12))
        casco = casco.menos(c.lateral(cresce(qp, 0.006), 1, "seal", x0=c.W - 0.12))
        gl = []
        for q in folhas(p):
            b_, v, porta = _corta_vidro(c, porta, contorno(q, 8), lambda q_: c.lateral(q_, 1), 0.02)
            porta = junta([porta, b_])
            gl.append(v.afasta(-0.005))
        m = (p[0] + p[1]) / 2
        x = c.raio_ate((0, (p[2] + p[3]) / 2, m), (1, 0, 0))[0]
        porta = junta([porta.sem("_tampa"), bloco((x + 0.002, (p[2] + p[3]) / 2, m), (0.012, p[3] - p[2] - 0.03, 0.03), 0.003, "rubber", 1)]
                      + [cano([(x - 0.085, y0, m + d), (x - 0.085, y0 + 0.75, m + d)], 0.014, 8, "pole") for d in (-0.13, 0.13) for y0 in (p[2] + 0.75,)])
        if i == 0:
            mod.poe("door_r", porta.enxuga(1.2), (x, p[2], m))
            mod.poe("glass_door", gl, (x, p[2], m))
        else:
            extra.append(porta)
            vid += gl
    mod.poe("cabin", [casco.enxuga(1.2)] + [x.enxuga(1.5) for x in extra if len(x.lv)])
    mod.poe("glass", [v.enxuga(1.2) for v in vid if len(v.lv)])
    return casco


def _espelhos(c, mod):
    f, olho = c.f, c.s["eye"]
    for l, tag in ((-1, "l"), (1, "r")):
        pos = A(f["espelho_" + tag] if "espelho_" + tag in f else f["espelho"], float) * A([l, 1, 1])
        base = A(f["espelho_base"], float) * A([l, 1, 1])
        w, h = f.get("espelho_tam", (0.2, 0.36))
        alto = pos + A([0, h / 2 + 0.03, -0.02])
        haste = [cano(curva3([base, (base + alto) / 2 + A([l * 0.03, 0.03, -0.02]), alto, alto - A([0, 0.05, 0.0])], 5), 0.014, 8, "plastic")]
        if f.get("espelho_baixo", True):
            b2 = base - A([0, h + 0.05, 0])
            haste.append(cano(curva3([b2, (b2 + pos) / 2 + A([l * 0.03, -h / 2, -0.02]), pos + A([0, -h / 2 - 0.03, -0.02]), pos + A([0, -h / 2 + 0.02, -0.02])], 5), 0.012, 8, "plastic"))
        carcaca(mod, tag, pos, (w, h), olho, f.get("mat_espelho", "plastic"), haste, borda=0.014, fundo=0.08, cantos=0.035)


def tira(c, lado, z0, z1, y0, texto=False, afasta=0.004):
    """Faixa amarela de 20 cm colada na lateral da casca, com ou sem letreiro."""
    n = max(1, int((z1 - z0) / 0.6))
    zs, ys = np.linspace(z0, z1, n + 1), (y0, y0 + 0.2)
    pts, q, t = [], [], []
    for z in zs:
        for y in ys:
            pts.append(c.raio_ate((0, y, z), (lado, 0, 0)) + A([lado * afasta, 0, 0]))
    for i in range(n):
        k = [2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1]
        k = k if lado < 0 else k[::-1]
        q.append(k)
        for m in k:
            u = (pts[m][2] - z0) / (z1 - z0)
            t.append([u if lado < 0 else 1 - u, float(m % 2)])
    return quads(pts, q, "#band" if texto else "school", None, t)


def _faixa_escola(c, mod):
    f = c.f
    y = f["faixa_y"]
    for lado, trechos in ((-1, f["faixa_l"]), (1, f["faixa_r"])):
        for z0, z1, txt in trechos:
            mod.poe("school", tira(c, lado, z0, z1, y, txt))
    for chave, d in (("faixa_tras", 1), ("faixa_frente", -1)):
        if not f.get(chave):
            continue
        x, yt = f[chave]
        m = min(x, 0.8)
        for a, b, r in ((-x, -m, "=school"), (-m, m, "band"), (m, x, "=school")):
            if b - a > 0.01:
                fora = max((c.raio_ate((0, yy, d * -0.4 + (c.zt if d > 0 else c.zf)), (0, 0, d)) * d)[2] for yy in (yt - 0.1, yt, yt + 0.1))
                mod.poe("school", placa(r, ((a + b) / 2, yt, d * (fora + 0.006)), b - a, 0.2, giro(0, 0 if d > 0 else PI, 0)))


def _carroceria(c, mod):
    """Casca de ônibus com o salão: serve à parte da frente e à de trás do articulado."""
    casco = _casca(c, mod)
    mod.poe("cabin", carga.salao(c))
    if c.f.get("faixa_y"):
        _faixa_escola(c, mod)
    if c.f.get("baixo"):
        mod.poe("cabin", carga.por_baixo(c.ax, c.zf, c.zt, 0))
    for r, p, w, h, giro_y in c.f.get("placas", []):
        from campo import giro
        mod.poe("cabin", placa(r.replace("plate", f"plate{c.s['plate']}"), p, w, h, giro(0, giro_y, 0)))
    if c.f.get("sanfona"):
        carga.sanfona(c, mod, 0)
    return casco


def _jogador(c):
    f = c.f
    mod = Modelo(c.nome)
    _carroceria(c, mod) if c.s["kind"] == "bus" else _casca(c, mod)
    if f.get("carga"):
        for k, v in carga.montar(f["carga"], 0, c.ax, c.s).items():
            mod.poe(k, v)
    if c.s["kind"] != "bus":
        if f.get("faixa_y"):
            _faixa_escola(c, mod)
        from campo import giro
        for r, p, w, h, gy in f.get("placas", []):
            mod.poe("cabin", placa(r.replace("plate", f"plate{c.s['plate']}"), p, w, h, giro(0, gy, 0)))
    for p, t, r, m in f.get("pecas", []):
        for l in ((-1, 1) if abs(p[0]) > 0.001 else (1,)):
            mod.poe("cabin", bloco((p[0] * l, p[1], p[2]), t, r, m, 1))
    for pts, r, m in f.get("canos", []):
        for l in (-1, 1):
            mod.poe("cabin", cano(curva3(A(pts, float) * A([l, 1, 1]), 4), r, 8, m))
    _limpadores(c, mod)
    _espelhos(c, mod)
    cabine.carro(c, mod)
    if "defletor" in c.s["acc"]:
        mod.poe("acc_defletor", carga.defletor(c, f["defletor"]))
    mod.solta |= {"cabin"} & set()
    _rodas(mod, c.ax, c.nome)
    mod.medidas = {k: f[k] for k in ("sliding", "fixed", "headlight", "wiper_sweep") if k in f}
    return mod


def _simples(c, mod):
    """Níveis 1 e 2: casca lisa, vidro escuro, luzes e rodas numa malha só."""
    f, n = c.f, c.nivel
    s = c.solido().menos(*c.caixas())
    out = []
    for nome, a, b in (("parabrisa", c.zf - 0.5, c.zf + 0.7), ("vigia", c.zt - 0.6, c.zt + 0.5)):
        if f.get(nome):
            q = [(x, y, r if n == 1 else 0) for x, y, r in f[nome]]
            p, s = s.separa(barra(contorno(q + [(-x, y, r) for x, y, r in q[::-1]], 20), "z", a, b))
            out.append(p.sem("_tampa").pinta("tint_glass"))
    jan = c.janelas()
    if n == 2:                                                             # de longe a fileira de janelas é uma faixa só
        jan = [(q, l) for q, l in f.get("longe", [(f["janela"], f.get("janela_lado", 0))])]
    for q, l in jan:
        q = contorno(q, 20) if n == 1 else A([p[:2] for p in q])
        p, s = s.separa(c.lateral(q, l, x0=c.W - 0.3) if l else barra(q, "x", -1.6, 1.6))
        out.append(p.sem("_tampa").pinta("tint_glass"))
    if n == 1:
        luz, s = _luzes(c, s, mod)
        out += luz
        for q, mat in f.get("faixas", []):
            p, s = s.separa(c.lateral(q, 0))
            out.append(p.troca(paint=mat).sem("_tampa"))
    else:
        for chave, d in (("frente_d", -1), ("tras_d", 1)):
            for l in (-1, 1):
                for q, m, _ in f[chave][:3]:
                    if m[0] != "#":
                        continue
                    xs, ys = [p[0] for p in q], [p[1] for p in q]
                    p = c.raio_ate(((min(xs) + max(xs)) / 2 * l, (min(ys) + max(ys)) / 2, 0.5 * (c.zf + c.zt)), (0, 0, d), alcance=9.0)
                    from campo import giro
                    out.append(placa(m[1:].replace("lens_turn", "lens_turn_r" if l > 0 else "lens_turn_l"), p + A([0, 0, 0.012 * d]), max(xs) - min(xs), max(ys) - min(ys), giro(0, 0 if d > 0 else PI, 0)))
    s = junta([s] + out).sem("_tampa").enxuga(3.5 if n == 1 else 12.0, 1e-4 if n == 1 else 0.01)
    pecas = [s] + _rodas_simples(c.ax, n)
    if f.get("carga"):
        pecas += [x for k, v in carga.montar(f["carga"], n, c.ax, c.s).items() if not k.startswith("school") for x in v]
    if n == 1 and "espelho" in f:
        for l in (-1, 1):
            w, h = f.get("espelho_tam", (0.2, 0.36))
            pecas.append(bloco(A(f["espelho"]) * A([l, 1, 1]), (w + 0.03, h + 0.03, 0.07), 0.02, "plastic", 1))
    if f.get("sanfona"):
        pecas.append(carga.sanfona(c, mod, n))
    mod.poe("body", pecas)
    base = marcador_rodas(c.ax)
    zs = f.get("sanfona")
    if zs:
        def marca(v):
            o = base(v)
            k = (v[:, 2] > zs[0] + 1e-4) & (o[:, 3] == 0)
            o[k] = np.stack([np.clip((v[k, 2] - zs[0]) / (zs[1] - zs[0]), 0, 1), 0 * v[k, 2], 0 * v[k, 2] + zs[2], 0 * v[k, 2] + 3], 1)
            return o
        mod.extra["body"] = marca
    else:
        mod.extra["body"] = base


def _transito(c):
    mod = Modelo(c.nome)
    _simples(c, mod)
    return mod
