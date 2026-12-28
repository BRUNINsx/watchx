"""Carros: carroceria e cabine de vidro são dois campos; o resto é corte.
Cada carro é uma ficha de números em `carros.py`."""
import numpy as np

import cabine
import rodas
from campo import A, Plano, contorno, cresce, giro, juntos, soma, suave_curva
from saida import Modelo
from solido import barra, bloco, cano, curva3, forma, junta, placa, quads, torno
from specs import S

MEIO = 0.41                      # x a partir de onde os cortes laterais agem


def _planta(q):
    """Contorno visto de cima, espelhado: pontos (x, z, raio) da frente para trás, só o lado direito."""
    return contorno([(x, z, r) for x, z, r in q] + [(-x, z, r) for x, z, r in q[::-1]], 5)


class Carro:
    def __init__(self, nome, ficha, nivel):
        self.nome, self.f, self.nivel = nome, ficha, nivel
        self.s = S[nome]
        self.larg, self.alt, self.comp = self.s["size"]
        self.eixos = [a["z"] for a in self.s["axles"]]
        self.raio = [a["r"] for a in self.s["axles"]]
        f = ficha
        self.W = self.larg / 2
        lado, planta = Plano(contorno(f["lado"], 5)), Plano(_planta(f["planta"]))
        fl = suave_curva(*zip(*f["flanco"]))
        cx, lab = f.get("coroa", 0.05), f.get("labio", 0.018)
        self.arco = [r + f.get("folga", 0.045) for r in self.raio]

        def corpo(P):
            x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
            cai = cx * (x / self.W) ** 2
            inc = fl(y - cai * 0.4)
            for ze, r in zip(self.eixos, self.arco):
                d = np.hypot(z - ze, y - self.raio[0]) - r
                inc = inc * (1 - 0.75 * np.exp(-(np.maximum(d, 0) / 0.05) ** 2)) - lab * np.exp(-(np.maximum(d, 0) / 0.035) ** 2)
            v = f.get("vinco")
            if v:
                yv = v[0] + v[1] * z
                inc = inc + v[2] * np.exp(-((y - yv + 0.035) / 0.03) ** 2) * np.clip((1.9 - np.abs(z)) / 0.4, 0, 1)
            return juntos(lado(z, y + cai), planta(x + inc, z), f.get("quina", 0.07))
        self.corpo_f = corpo
        teto = Plano(contorno(f["teto"], 5))
        bw, bi = suave_curva(*zip(*f["cab_larg"])), suave_curva(*zip(*f["cab_inc"]))
        bf, bt = f.get("bojo", (0.1, 0.06))
        ct = f.get("coroa_teto", 0.045)

        def cab(P, folga=0.0, quina=None):
            x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
            t = np.clip((z + 0.4) / 1.4, 0, 1)
            zz = z - (bf * (1 - t) - bt * t) * (x / 0.7) ** 2
            return juntos(teto(zz, y + ct * (x / 0.65) ** 2) + folga, (x - bw(z) + bi(y)) * 0.94 + folga, quina or f.get("quina_teto", 0.075))
        self.cab_f = cab
        self.vao_f = None

    # --- utilidades ---------------------------------------------------------------
    def total(self, P):
        return np.minimum(self.corpo_f(P), self.cab_f(P))

    def raio_ate(self, p, d, f=None, alcance=2.0):
        """Primeiro ponto da superfície f = 0 saindo de p na direção d."""
        f = f or self.total
        p, d = A(p, float), A(d, float) / np.linalg.norm(d)
        t = np.linspace(0, alcance, 800)
        v = f(p + d * t[:, None])
        i = np.argmax((v[:-1] <= 0) != (v[1:] <= 0))
        k = v[i] / (v[i] - v[i + 1] + 1e-12)
        return p + d * (t[i] + k * (t[1] - t[0]))

    def lateral(self, poly, lado, mat="void", x0=MEIO):
        """Cortador visto de lado (z, y). lado: 1 direita, -1 esquerda, 0 os dois."""
        q = contorno(poly, 8) if isinstance(poly, list) else poly
        if lado == 0:
            return barra(q, "x", -1.4, 1.4, mat)
        return barra(q, "x", x0 * lado, 1.4 * lado, mat)

    def fura(self, s, corte, parede):
        """(pedaço tirado, resto com a parede do furo pintada)."""
        c = corte.copia().pinta(parede)
        return s.comum(corte.copia().pinta("_tampa")), s.menos(c)

    # --- montagem -----------------------------------------------------------------
    def casco(self):
        """Corpo + cabine, com a caixa de rodas aberta."""
        f, n = self.f, self.nivel
        g = [(12, 10, 46), (8, 6, 24), (4, 3, 8)][n]
        g2 = [(16, 14, 30), (8, 5, 10), (4, 2, 4)][n]
        z0, z1 = -self.comp / 2, self.comp / 2
        c = f.get("nucleo", (0.42, 0.55))
        corpo = forma(self.corpo_f, (-self.W + 0.3, self.W - 0.3, c[0], c[1], z0 + 0.26, z1 - 0.26), g, "paint", inclina=4)
        nc = f["nucleo_teto"]
        cab = forma(self.cab_f, (-0.42, 0.42, *nc), g2, "paint", inclina=4)
        s = corpo.mais(cab)
        if f.get("cacamba"):                                             # caçamba da picape, aberta em cima
            za, zb, x, y = f["cacamba"]
            s = s.menos(barra(contorno([(-x, za, 0.06), (x, za, 0.06), (x, zb, 0.06), (-x, zb, 0.06)], 20), "y", y, 3.0, "plastic"))
        seg = [40, 20, 12][n]
        furos = []
        for i, ze in enumerate(self.eixos):
            r = self.arco[i]
            dentro = self.s["axles"][i]["x"] - self.s["axles"][i]["w"] / 2 - 0.09
            for lado in (-1, 1):
                furos.append(torno([(0, dentro * lado), (r - 0.02, dentro * lado), (r, dentro * lado + 0.05 * lado), (r, 1.2 * lado), (0, 1.2 * lado)], seg, "void").move((0, self.raio[i], ze)))
        if n == 0:
            s = s.menos(*furos)
        elif n == 1:
            s = s.menos(*furos)
        else:
            s = s.menos(*furos)
        return s

    def vazio(self):
        """Volume de ar da cabine, já sem as caixas de roda."""
        f = self.f
        z0, z1, piso = f["vao"]
        esp = f.get("parede", 0.05)

        def ar(P):
            # por dentro o canto da coluna é mais redondo: a malha acompanha sem serrilhar
            fino = esp - 0.014 * np.clip((P[:, 1] - 1.0) / 0.2, 0, 1)
            dentro = np.minimum(self.corpo_f(P) + fino, self.cab_f(P, fino, 0.1))
            cx = np.maximum(np.maximum(z0 - P[:, 2], P[:, 2] - z1), piso - P[:, 1])
            return juntos(dentro, cx, 0.03)
        self.vao_f = ar
        v = forma(ar, (-0.5, 0.5, piso + 0.12, f["cinto"] + 0.12, z0 + 0.25, z1 - 0.35), (12, 18, 26), "liner", inclina=4)
        for i, ze in enumerate(self.eixos):
            r = self.arco[i] + 0.02
            x0 = self.s["axles"][i]["x"] - self.s["axles"][i]["w"] / 2 - 0.12
            for lado in (-1, 1):
                v = v.menos(torno([(0, x0 * lado), (r, x0 * lado), (r, 1.3 * lado), (0, 1.3 * lado)], 24, "carpet").move((0, self.raio[i], ze)))
        g, dono = v._faces_n()
        cen = np.stack([np.bincount(dono, v.v[v.lv][:, k]) / v.conta() for k in range(3)], 1)
        b = f["cinto"]
        for i in range(len(v.m)):
            y = cen[i, 1]
            v.m[i] = "carpet" if y < piso + 0.09 or v.m[i] == "carpet" else ("dash2" if y < b + 0.0 else f.get("forro", "liner"))
        return v

    def sulcos(self, aneis, prof=0.012, larg=0.0055):
        """Frestas entre chapas: anéis finos que só entram `prof` na superfície."""
        dentro = forma(lambda P: self.total(P) + prof, (-self.W + 0.32, self.W - 0.32, 0.42, 0.55, -self.comp / 2 + 0.3, self.comp / 2 - 0.3), (12, 10, 46), "void", inclina=4)
        nc = self.f["nucleo_teto"]
        dentro = dentro.mais(forma(lambda P: self.cab_f(P) + prof, (-0.42, 0.42, *nc), (12, 8, 20), "void", inclina=4))
        out = []
        for eixo, q, a, b in aneis:
            q = contorno(q, 8) if isinstance(q, list) else q
            anel = barra(q, eixo, a, b).menos(barra(cresce(q, -larg), eixo, a - 0.1, b + 0.1))
            out.append(anel.menos(dentro))
        return out

    def desenho(self, sol, eixo, faixa, itens, lado):
        """Recorta peças de luz e acabamento numa superfície.
        itens: (polígono, acabamento, fundo): o primeiro que pega o lugar fica com ele."""
        fora, livres = [], []
        k = {"z": 0, "x": 2}[eixo]
        for poly, mat, fundo in itens:
            q = contorno(poly, 10) if isinstance(poly, list) else poly
            if eixo == "z" and lado < 0:
                q = q * A([-1, 1])
            corte = barra(q, eixo, *faixa)
            p, sol = self.fura(sol, corte, "piano")
            p = p.sem("_tampa")
            if mat[0] == "#":
                lo, hi = q.min(0), q.max(0)
                e = [0, 0, 0]
                e[k] = 1
                ex = (e, lo[0], hi[0])
                if mat == "#sign" and faixa[0] < 0:            # letreiro da frente: lê-se de fora
                    ex = ([-1, 0, 0], -hi[0], -lo[0])
                p.texto(mat[1:], ex, ((0, 1, 0), lo[1], hi[1]))
            else:
                p.pinta(mat)
            livres.append(p.afasta(-fundo) if fundo else p)
        return livres, sol


def construir(nome, ficha):
    """Os três níveis do carro."""
    n = [len(S[nome]["axles"]) * 2]
    Modelo.rodas = {"wheel": n[0], "hub": n[0]}
    return [_jogador(Carro(nome, ficha, 0)), _transito(Carro(nome, ficha, 1)), _transito(Carro(nome, ficha, 2))]


def _aberturas(c):
    f = c.f
    vid = {"frente": contorno(f["parabrisa"] + [(-x, y, r) for x, y, r in f["parabrisa"][::-1]], 8)}
    if f.get("vigia"):
        vid["tras"] = contorno(f["vigia"] + [(-x, y, r) for x, y, r in f["vigia"][::-1]], 8)
    return vid


def _luzes(c, corpo, mod):
    """Faróis, lanternas, grade e para-choques, dos dois lados."""
    f = c.f
    zf, zt = getattr(c, "zf", -c.comp / 2), getattr(c, "zt", c.comp / 2)
    pecas = []
    for lado in (-1, 1):
        for chave, faixa in (("frente_d", (zf - 0.2, zf + f.get("prof_farol", 0.5))), ("tras_d", (zt - f.get("prof_lanterna", 0.45), zt + 0.2))):
            itens = [(q, m.replace("lens_turn", "lens_turn_r" if lado > 0 else "lens_turn_l"), d) for q, m, d in f[chave]]
            p, corpo = c.desenho(corpo, "z", faixa, itens, lado)
            pecas += p
    for chave, faixa in (("frente_c", (zf - 0.2, zf + 0.35)), ("tras_c", (zt - 0.3, zt + 0.2))):
        itens = [([(x, y, r) for x, y, r in q] + [(-x, y, r) for x, y, r in q[::-1]], m, d) for q, m, d in f[chave]]
        p, corpo = c.desenho(corpo, "z", faixa, itens, 1)
        pecas += p
    return pecas, corpo


def _placas(c):
    f = c.f
    out = []
    for z, y, vira in ((-1, f["placa"][0], np.pi), (1, f["placa"][1], 0.0)):
        p = c.raio_ate((0, y, 0), (0, 0, z), c.corpo_f, 3.0)
        M = giro(0, vira, 0)
        d = 0.012 * z
        out.append(bloco((0, y, p[2] + d * 0.6), (0.415, 0.145, 0.016), 0.004, "plastic", 1))
        out.append(placa(f"plate{c.s['plate']}", (0, y, p[2] + d * 1.35), 0.4, 0.13, M))
    return out


def _jogador(c):
    f = c.f
    mod = Modelo(c.nome)
    ar = c.vazio()
    casco = c.casco()
    aneis = [("y", contorno(f["capo"] + [(-x, z, r) for x, z, r in f["capo"][::-1]], 8), f["cinto"] - 0.42, f["cinto"] + 0.4)]
    aneis += [("z", contorno(f["tampa"] + [(-x, y, r) for x, y, r in f["tampa"][::-1]], 8), f.get("tampa_z", 0.55 * c.comp / 2), c.comp)]
    aneis += [("x", q, a, b) for q, a, b in f.get("frestas", [])] + f.get("aneis", [])
    casco = casco.menos(*c.sulcos(aneis))
    # acabamentos de fora, enquanto o sólido é fechado
    luz, casco = _luzes(c, casco, mod)
    extra = list(luz)
    for q, mat in f.get("faixas", []):
        p, casco = casco.separa(c.lateral(q, 0))
        extra.append(p.troca(paint=mat).sem("_tampa"))
    c.ar = ar
    casco = casco.menos(ar)
    vidros = []
    for chave, q in _aberturas(c).items():
        faixa = (c.s["eye"][2] - 1.5, f["meio_vidro"]) if chave == "frente" else (f["meio_vidro"], 3.0)
        alto = barra([(-1, f["cinto"] - 0.06), (1, f["cinto"] - 0.06), (1, 2), (-1, 2)], "z", *faixa)
        borda, casco = c.fura(casco, barra(cresce(q, 0.022), "z", *faixa).comum(alto), "liner")
        p, borda = c.fura(borda.troca(paint="seal", liner="piano"), barra(q, "z", *faixa), "piano")
        extra.append(borda.sem("_tampa"))
        vidros.append(p.so("seal", "paint"))
    # portas e janelas laterais
    for lado, tag in ((-1, "l"), (1, "r")):
        qp = contorno(f["porta"], 6)
        porta = casco.comum(c.lateral(qp, lado, "seal", x0=0.5))
        casco = casco.menos(c.lateral(cresce(qp, 0.0055), lado, "paint", x0=0.5))
        qj = contorno(f["janela"], 6)
        borda, porta = c.fura(porta, c.lateral(cresce(qj, 0.02), lado), "soft")
        v, borda = c.fura(borda.troca(paint="piano", liner="piano", dash2="piano"), c.lateral(qj, lado), "seal")
        porta = junta([porta, borda.sem("_tampa")])
        zd, yd = min(p[0] for p in f["porta"]), 0.6
        pivo = c.raio_ate((0, yd, zd + 0.03), (lado, 0, 0))
        pivo = A([pivo[0] - 0.03 * lado, 0.6, zd + 0.0])
        mod.poe("door_" + tag, porta.sem("_tampa").enxuga(1.2), pivo)
        mod.poe("window_" + tag, v.so("piano").pinta("glass").enxuga(1.2).afasta(-0.012), (pivo[0], f["cinto"], pivo[2] + 0.4))
        for q in f.get("outras", []):
            q = contorno(q, 6)
            borda, casco = c.fura(casco, c.lateral(cresce(q, 0.02), lado, x0=0.3), "liner")
            v, borda = c.fura(borda.troca(paint="piano", liner="piano"), c.lateral(q, lado, x0=0.3), "seal")
            extra.append(borda.sem("_tampa"))
            vidros.append(v.so("piano").pinta("glass").afasta(-0.005))
        _puxador(c, mod, lado, tag, pivo)
        _espelho(c, mod, lado, tag)
    casco = casco.enxuga(1.2)
    mod.poe("cabin", [casco] + [x.sem("_tampa").enxuga(1.5) for x in extra] + _placas(c))
    mod.poe("glass", [v.sem("_tampa").pinta("glass").enxuga(1.2).afasta(-0.004) for v in vidros])
    _limpadores(c, mod)
    _escola(c, mod, casco)
    _avulsos(c, mod)
    cabine.carro(c, mod)
    ax = c.s["axles"][0]
    for e in c.s["wheels"]:
        mod.poe("wheel_" + e, rodas.roda_carro(e, ax["r"], ax["w"]))
        if c.s["axles"][1]["w"] != ax["w"]:
            mod.poe("wheelr_" + e, rodas.roda_carro(e, c.s["axles"][1]["r"], c.s["axles"][1]["w"]))
    mod.poe("hub", rodas.freio(ax["r"] * 0.66, ax["w"]))
    return mod


def _puxador(c, mod, lado, tag, pivo):
    z, y = c.f["macaneta"]
    p = c.raio_ate((0, y, z), (lado, 0, 0))
    concha = bloco((p[0] - 0.004 * lado, y, z), (0.012, 0.045, 0.15), 0.006, "piano", 1)
    alca = cano(curva3([(p[0] + 0.0 * lado, y + 0.004, z - 0.095), (p[0] + 0.03 * lado, y + 0.006, z - 0.055), (p[0] + 0.033 * lado, y + 0.006, z + 0.03), (p[0] + 0.004 * lado, y + 0.004, z + 0.09)], 5), 0.013, 8, c.f.get("mat_macaneta", "paint"), chato=0.6)
    mod.poe("door_" + tag, [concha, alca], pivo)


def alvo_espelho(pos, olho, id_):
    """Rotação de fábrica do espelho: a mesma conta de CabinState._neutral."""
    t = {"l": (-0.13, -0.035, 1.0), "r": (0.13, -0.035, 1.0)}.get(id_, (0.0, -0.03, 1.0))
    t = A(t) / np.linalg.norm(t)
    d = A(olho, float) - A(pos, float)
    n = d / np.linalg.norm(d) + t
    n /= np.linalg.norm(n)
    return giro(-np.arcsin(np.clip(n[1], -1, 1)), np.arctan2(n[0], n[2]), 0)


def carcaca(mod, id_, pos, tam, olho, mat, haste, borda=0.012, fundo=0.075, cantos=0.03):
    """Carcaça do espelho sem a face refletora; guarda o bloco `cabin.mirrors`."""
    M = alvo_espelho(pos, olho, id_)
    w, h = tam
    q = contorno([(-w / 2 - borda, -h / 2 - borda, cantos + borda), (w / 2 + borda, -h / 2 - borda, cantos + borda), (w / 2 + borda, h / 2 + borda, cantos + borda), (-w / 2 - borda, h / 2 + borda, cantos + borda)], 15)
    P2 = Plano(q, 0.002, 0.15)

    def f(P):
        z = -P[:, 2]
        k = np.sqrt(np.clip(1 - (z / fundo) ** 2, 0.02, 1)) if fundo > 0.04 else 1.0
        return juntos(P2(P[:, 0] / (0.45 + 0.55 * k), P[:, 1] / (0.45 + 0.55 * k)), np.maximum(-z - 0.006, z - fundo), 0.008 if fundo > 0.02 else 0.004)
    s = forma(f, (-w / 2 + 0.02, w / 2 - 0.02, -h / 2 + 0.02, h / 2 - 0.02, -fundo * 0.6, -0.004), (10, 8, 6), mat, alcance=0.3, inclina=3)
    qi = contorno([(-w / 2, -h / 2, cantos), (w / 2, -h / 2, cantos), (w / 2, h / 2, cantos), (-w / 2, h / 2, cantos)], 15)
    s = s.menos(barra(cresce(qi, 0.001), "z", -0.0025, 0.2, "piano"))
    mod.poe("mirror_" + id_, s, pos, M)
    s2, p, m = mod.pecas["mirror_" + id_]
    mod.pecas["mirror_" + id_] = (s.move(pos, M), p, m)
    if haste is not None:
        mod.poe("mirror_" + id_, haste)
    if not hasattr(mod, "espelhos"):
        mod.espelhos = {}
    mod.espelhos[id_] = {"pos": [round(float(x), 4) for x in pos], "size": [w, h], "yaw": 0.0, "pitch": 0.0, "round": cantos}
    return M


def _espelho(c, mod, lado, tag):
    f = c.f
    olho = c.s["eye"]
    z, y = f["espelho"]
    p = c.raio_ate((0, f["cinto"] + 0.015, z + 0.03), (lado, 0, 0))
    pos = A([p[0] + lado * 0.125, y, z])
    base = A([p[0] - lado * 0.012, f["cinto"] + 0.02, z + 0.02])
    haste = junta([cano([base, base + A([lado * 0.03, 0.004, -0.01]), pos + A([-lado * 0.07, -0.045, -0.035])], [0.026, 0.02, 0.018], 8, "plastic", chato=0.6)])
    carcaca(mod, tag, pos, f.get("espelho_tam", (0.17, 0.112)), olho, f.get("mat_espelho", "paint"), haste)
    # pisca na ponta de fora
    M = alvo_espelho(pos, olho, tag)
    ponta = pos + M @ A([lado * 0.072, 0.0, -0.05])
    mod.poe("mirror_" + tag, bloco(ponta, (0.05, 0.014, 0.03), 0.006, "#lens_turn_" + tag, 1, M @ giro(0, -lado * 0.7, 0)))


def _limpadores(c, mod):
    f = c.f
    z0, yb = f.get("dentro_z", -0.2), f.get("limpador_y", f["cinto"])
    for tag, x, comp in f.get("limpadores", (("l", 0.03, 0.56), ("r", 0.62, 0.5))):
        p = c.raio_ate((x * 0.85, yb + 0.05, z0), (0, 0.0, -1), c.cab_f)
        q = c.raio_ate((x * 0.85, yb + 0.25, z0), (0, 0.0, -1), c.cab_f)
        cima = (q - p) / np.linalg.norm(q - p)
        z = np.cross((1, 0, 0), cima)
        M = np.stack([A([1.0, 0, 0]), cima, z], 1)
        fora = -z
        pivo = p + fora * 0.028 - cima * 0.03
        L = lambda a, b, d=0.0: pivo + M @ A([a, b, -d])
        # A chapa acompanha a curvatura do vidro: segue a superfície a cada trecho.
        def cola(a, b, folga):
            alvo = L(a, b)
            s = c.raio_ate(alvo + z * 0.35, -z, c.cab_f, 0.8)
            return s + fora * folga
        lam = A([cola(-comp * t - 0.02, 0.035, 0.012) for t in np.linspace(0.12, 1, 9)])
        braco = [L(0, 0), L(-0.05, 0.01, 0.006), cola(-comp * 0.35, 0.03, 0.03), cola(-comp * 0.56, 0.035, 0.022)]
        pcs = [torno([(0, 0.018), (0.014, 0.014), (0.017, -0.01), (0, -0.01)], 12, "plastic", "z").move(pivo, M @ giro(np.pi, 0, 0)),
               cano(curva3(braco, 5), [0.008] * 16, 6, "plastic", chato=0.6), cano(lam, 0.0055, 6, "rubber", chato=1.6), cano(lam + fora * 0.007, 0.0045, 6, "plastic")]
        mod.poe("wiper_" + tag, pcs, pivo, M)


def _escola(c, mod, casco):
    """Faixa amarela de 20 cm em volta, copiada da própria chapa e afastada 2 mm."""
    f = c.f
    y0 = f["faixa_y"]
    y1 = y0 + 0.2
    cinta = barra([(-1.4, y0), (1.4, y0), (1.4, y1), (-1.4, y1)], "z", -3.5, 3.5)
    zc = f.get("faixa_z", 0.1)
    texto = [(zc - 0.8, zc + 0.8)]

    def veste(sol, nome, pivo):
        s = sol.comum(cinta.copia().pinta("_tampa")).so("paint", "seal", "plastic")
        cen = s.v[s.lv[s.ini]]
        g, _ = s._faces_n()
        s = s.filtra((np.abs(g[:, 1]) < 0.75) & (np.abs(cen[:, 0]) + np.abs(cen[:, 2]) * 0.3 > 0.5))
        for lado in (-1, 1):
            m = s.filtra((np.sign(s.v[s.lv[s.ini]][:, 0]) == lado))
            if not len(m.lv):
                continue
            mod.poe(nome, m.pinta("school").enxuga(2.0).afasta(0.0022), pivo)
    veste(casco, "school", (0, 0, 0))
    for tag in "lr":
        s, p, _ = mod.pecas["door_" + tag]
        veste(s, "school_door_" + tag, p)
    # letreiro: retângulos colados na chapa, um quadro a cada 4 cm para seguir a curva
    for lado in (-1, 1):
        z0, z1 = texto[0]
        corte_z = max(p[0] for p in f["porta"] if p[1] < f["cinto"])
        cortes = [(z0, min(z1, corte_z - 0.004), "school_door_" + ("l" if lado < 0 else "r")), (corte_z + 0.008, z1, "school")]
        for a, b, nome in cortes:
            if b - a < 0.03:
                continue
            nz, ny = max(2, int((b - a) / 0.05)), 5
            zs, ys = np.linspace(a, b, nz + 1), np.linspace(y0, y1, ny + 1)
            pts = A([c.raio_ate((0, y, z), (lado, 0, 0), c.corpo_f) + A([lado * 0.0042, 0, 0]) for z in zs for y in ys])
            q, t = [], []
            for i in range(nz):
                for j in range(ny):
                    k = [i * (ny + 1) + j, (i + 1) * (ny + 1) + j, (i + 1) * (ny + 1) + j + 1, i * (ny + 1) + j + 1]
                    k = k if lado < 0 else k[::-1]
                    q.append(k)
                    for m in k:
                        u = (pts[m][2] - z0) / (z1 - z0)
                        t.append([u if lado < 0 else 1 - u, (pts[m][1] - y0) / (y1 - y0)])
            mod.poe(nome, quads(pts, q, "#band", None, t), mod.pecas["door_" + nome[-1]][1] if "door" in nome else (0, 0, 0))


def _avulsos(c, mod):
    """Peças soltas: escape, antena, chão, amortecedores e acessórios da garagem."""
    f = c.f
    zf, zt = -c.comp / 2, c.comp / 2
    y = f.get("escape_y", 0.24)
    out = []
    if f.get("escape", True):
        for x in f.get("escapes", (0.5,)):
            out.append(cano([(x, y, zt - 0.6), (x, y, zt - 0.03)], 0.028, 14, "exhaust", tampas=False))
            out.append(cano([(x, y, zt - 0.6), (x, y, zt - 0.035)], 0.024, 14, "void", tampas=False).avesso())
            out.append(torno([(0, 0), (0.026, 0), (0.026, 0.002), (0, 0.002)], 14, "void", "z").move((x, y, zt - 0.3)))
        out.append(bloco((f.get("escapes", (0.5,))[0] * 0.5, y + 0.03, zt - 0.62), (0.6, 0.12, 0.22), 0.05, "exhaust", 2))
    for i, ze in enumerate(c.eixos):
        x = c.s["axles"][i]["x"] - 0.15
        for lado in (-1, 1):
            out.append(cano([(x * lado, c.raio[i], ze), (x * 0.86 * lado, c.raio[i] + 0.3, ze)], 0.03, 8, "frame"))
            out.append(cano([(x * lado, c.raio[i] - 0.03, ze), (0.2 * lado, c.raio[i] - 0.05, ze)], 0.022, 6, "frame"))
    if f.get("antena"):
        z = f["antena"]
        p = c.raio_ate((0, 1.0, z), (0, 1, 0), c.cab_f)
        out.append(cano([p, p + A([0, 0.02, 0.015])], [0.018, 0.009], 8, "plastic"))
        out.append(cano([p + A([0, 0.02, 0.015]), p + A([0, 0.16, 0.15])], 0.003, 5, "plastic"))
    mod.poe("cabin", out)
    acc = c.s["acc"]
    topo = lambda x, z: c.raio_ate((x, f["cinto"] + 0.1, z), (0, 1, 0), c.cab_f)
    if "rack" in acc:
        za, zb = f["rack"]
        x = f.get("rack_x", 0.5)
        for lado in (-1, 1):
            pts = [topo(x * lado, z) for z in np.linspace(za, zb, 7)]
            trilho = [pts[0] + A([0, 0.0, 0])] + [p + A([0, 0.045, 0]) for p in pts[1:-1]] + [pts[-1]]
            mod.poe("acc_rack", cano(curva3(trilho, 4), 0.012, 8, "satin"))
            for p in (pts[2], pts[4]):
                mod.poe("acc_rack", bloco(p + A([0, 0.02, 0]), (0.03, 0.05, 0.09), 0.01, "plastic", 1))
        for z in (za + 0.3 * (zb - za), za + 0.72 * (zb - za)):
            a, b = topo(-x, z), topo(x, z)
            mod.poe("acc_rack", cano([a + A([-0.05, 0.065, 0]), b + A([0.05, 0.065, 0])], 0.017, 8, "plastic", chato=0.6))
    if "aerofolio" in acc:
        z, y, larg = f["aero"]
        q = contorno([(z - 0.16, y, 0.005), (z, y - 0.012, 0.008), (z + 0.07, y + 0.004, 0.004), (z + 0.07, y + 0.012, 0.004), (z - 0.05, y + 0.03, 0.03)], 12)
        mod.poe("acc_aerofolio", barra(q, "x", -larg, larg, "paint"))
        for lado in (-1, 1):
            if f.get("aero_pe"):
                mod.poe("acc_aerofolio", bloco((larg * 0.7 * lado, y - f["aero_pe"] / 2, z), (0.03, f["aero_pe"] + 0.02, 0.1), 0.008, "paint", 1))
            else:
                mod.poe("acc_aerofolio", bloco((larg * lado, y + 0.002, z - 0.03), (0.014, 0.05, 0.19), 0.006, "paint", 1))
    if "calha" in acc:
        for lado in (-1, 1):
            q = [p for p in f["janela"]]
            alto = sorted([p for p in q if p[1] > f["cinto"] + 0.2], key=lambda p: p[0])
            z0, z1, y = alto[0][0], alto[-1][0], alto[0][1]
            pts = [c.raio_ate((0, y - 0.01, z), (lado, 0, 0)) + A([lado * 0.014, 0, 0]) for z in np.linspace(z0 - 0.02, z1 + 0.02, 6)]
            mod.poe("acc_calha", cano(pts, 0.03, 6, "piano", chato=0.25, cima=(0, 0, 1)))
    if "engate" in acc:
        mod.poe("acc_engate", [cano([(0, 0.36, zt - 0.4), (0, 0.36, zt + 0.02), (0, 0.38, zt + 0.07), (0, 0.42, zt + 0.08)], 0.016, 8, "iron"), torno([(0, 0.025), (0.018, 0.018), (0.025, 0), (0.018, -0.018), (0, -0.025)], 12, "chrome", "y").move((0, 0.44, zt + 0.08))])
    if "santo" in acc:
        za, zb, yb, yt, xb = f["santo"]
        arco = curva3([(-xb, yb, za), (-xb * 0.96, yt - 0.1, za), (-xb * 0.8, yt, za), (xb * 0.8, yt, za), (xb * 0.96, yt - 0.1, za), (xb, yb, za)], 6)
        mod.poe("acc_santo", [cano(arco, 0.03, 10, "plastic"), cano([(-xb * 0.93, yt - 0.14, za), (-xb, yb, zb)], 0.026, 8, "plastic"), cano([(xb * 0.93, yt - 0.14, za), (xb, yb, zb)], 0.026, 8, "plastic")])


def _transito(c):
    """Níveis 1 e 2: uma malha só, vidro escuro, rodas girando no shader."""
    f, n = c.f, c.nivel
    mod = Modelo(c.nome)
    s = c.casco()
    out, s = _pinta_vidros(c, s, n)
    itens = [("frente_d", -1), ("tras_d", 1)]
    if n == 1:
        luz, s = _luzes(c, s, mod)
        out += luz
        for q, mat in f.get("faixas", []):
            p, s = s.separa(c.lateral(q, 0))
            out.append(p.troca(paint=mat).sem("_tampa"))
        out += [x for x in _placas(c) if x.tris() < 4]
        for lado in (-1, 1):
            z, y = f["espelho"]
            p = c.raio_ate((0, f["cinto"] + 0.015, z + 0.03), (lado, 0, 0))
            out.append(bloco((p[0] + lado * 0.1, y, z - 0.03), (0.2, 0.13, 0.09), 0.03, "paint", 1))
    else:
        for chave, d in itens:
            for lado in (-1, 1):
                for q, m, _ in f[chave][:f.get("longe", 2)]:
                    if m[0] != "#":
                        continue
                    m = m.replace("lens_turn", "lens_turn_r" if lado > 0 else "lens_turn_l")
                    xs, ys = [p[0] for p in q], [p[1] for p in q]
                    x0, x1, y0, y1 = min(xs), min(max(xs), c.W - 0.05), min(ys), max(ys)
                    pts = [c.raio_ate((x * lado, y, 0), (0, 0, d), c.corpo_f, 3) + A([0, 0, 0.02 * d]) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
                    ordem = [0, 1, 2, 3] if d * lado > 0 else [3, 2, 1, 0]
                    t = A([[0, 0], [1, 0], [1, 1], [0, 1]], float)[ordem]
                    out.append(quads(pts, [ordem], m, None, t))
    s = junta([s] + out).sem("_tampa").enxuga(3.5 if n == 1 else 12.0, 1e-4 if n == 1 else 0.01)
    out = []
    for i, a in enumerate(c.s["axles"]):
        for lado in (-1, 1):
            out.append(rodas.roda_simples(a["r"], a["w"], 22 if n == 1 else 10, a["x"] * lado, a["z"]))
    mod.poe("body", [s] + out)
    mod.extra["body"] = marcador_rodas(c.s["axles"])
    return mod


def _pinta_vidros(c, s, n):
    """Troca a chapa pelo vidro escuro onde há janela. Devolve (vidros, resto)."""
    f, tirado = c.f, []
    for chave in ("parabrisa", "vigia"):
        if not f.get(chave):
            continue
        faixa = (c.s["eye"][2] - 1.5, f["meio_vidro"]) if chave == "parabrisa" else (f["meio_vidro"], 3.0)
        q = [(x, y, r if n == 1 else 0) for x, y, r in f[chave]]
        q = contorno(q + [(-x, y, r) for x, y, r in q[::-1]], 20)
        q = np.stack([q[:, 0], np.maximum(q[:, 1], f["cinto"] - 0.03)], 1)
        p, s = s.separa(barra(q, "z", *faixa))
        tirado.append(p)
    for q in [f["janela"]] + f.get("outras", []):
        q = contorno(q, 14) if n == 1 else A([p[:2] for p in q])
        p, s = s.separa(barra(q, "x", -1.4, 1.4))
        tirado.append(p)
    return [p.sem("_tampa").pinta("tint_glass") for p in tirado], s


def marcador_rodas(eixos, sanfona=None):
    """CUSTOM0 por vértice: centro da roda e papel (1 gira, 2 gira e esterça)."""
    def f(v):
        o = np.zeros((len(v), 4))
        for a in eixos:
            for lado in ((-1, 1) if a["x"] else (0,)):
                d = np.hypot(v[:, 1] - a["r"], v[:, 2] - a["z"]) < a["r"] * 1.002
                k = d & (np.abs(v[:, 0] - a["x"] * lado) <= a["w"] / 2 + 0.002)
                o[k] = [a["x"] * lado, a["r"], a["z"], 2 if a["steer"] else 1]
        if sanfona:
            sanfona(v, o)
        return o
    return f
