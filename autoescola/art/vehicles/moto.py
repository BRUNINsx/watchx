"""Motos: quadro de tubos, motor em peças torneadas e carenagens feitas de campos.
Tudo é desenhado no espaço da moto; o que gira com o guidão vai para o nó `fork`, cujo
eixo Y local é a coluna de direção."""
import numpy as np

import rodas
from cabine import placa as _p  # noqa: F401
from campo import A, Plano, caixa, capsula, contorno, elipse, em, giro, juntos, soma
from carro import carcaca, marcador_rodas
from saida import Modelo
from solido import barra, bloco, cano, curva3, forma, junta, placa, quads, torno
from specs import S

PI = np.pi


class Moto:
    def __init__(self, nome, ficha, nivel):
        self.nome, self.f, self.nivel, self.s = nome, ficha, nivel, S[nome]
        a, b = self.s["axles"]
        self.F, self.T = A([0, a["r"], a["z"]]), A([0, b["r"], b["z"]])
        self.rf, self.rt, self.wf, self.wt = a["r"], b["r"], a["w"], b["w"]
        self.inc = np.radians(self.s["rake"])
        self.eixo = A([0, np.cos(self.inc), np.sin(self.inc)])
        self.M = giro(self.inc, 0, 0)
        y = ficha.get("mesa_y", 0.86)                       # altura da mesa inferior no eixo de direção
        self.avanco = ficha.get("avanco", 0.05)
        fr = A([0, -np.sin(self.inc), np.cos(self.inc)])    # para trás, perpendicular à coluna
        t = (y - self.F[1] - fr[1] * self.avanco) / self.eixo[1]
        self.P = self.F + fr * self.avanco + self.eixo * t  # pivô da direção
        self.fr = fr
        self.curso = t

    def coluna(self, t, x=0.0, d=0.0):
        """Ponto a t metros acima da mesa, x para o lado e d para a frente da coluna."""
        return self.P + self.eixo * t + A([x, 0, 0]) - self.fr * d


def construir(nome, ficha):
    Modelo.rodas = {}
    return [_jogador(Moto(nome, ficha, 0)), _transito(Moto(nome, ficha, 1)), _transito(Moto(nome, ficha, 2))]


def _garfo(m, mod):
    f = m.f
    x = f.get("garfo_x", 0.092)
    ro = f.get("garfo_r", 0.0165)
    sup, inf, so = [], [], f.get("suspensao", "tele")
    topo = f.get("garfo_topo", 0.17)
    for s in (-1, 1):
        a, b, e = m.coluna(topo, x * s, m.avanco), m.coluna(-m.curso * 0.42, x * s, m.avanco), m.coluna(-m.curso, x * s, m.avanco)
        if so == "invertida":
            sup.append(cano([a, b], ro * 1.6, 14, f.get("garfo_mat", "gold")))
            inf += [cano([m.coluna(-m.curso * 0.3, x * s, m.avanco), e], ro * 1.05, 12, "chrome"), bloco(e, (0.045, 0.1, 0.06), 0.012, "satin", 1, m.M)]
        else:
            sup.append(cano([a, m.coluna(-m.curso * 0.7, x * s, m.avanco)], ro, 12, "chrome"))
            inf += [cano([b, e], [ro * 1.5, ro * 1.35], 14, f.get("bengala", "satin")), torno([(0, 0.012), (ro * 1.6, 0.01), (ro * 1.7, -0.01), (0, -0.012)], 14, "plastic", "y").move(b, m.M),
                    torno([(0, 0.03), (0.018, 0.03), (0.02, 0.02), (0.02, -0.02), (0.018, -0.03), (0, -0.03)], 12, "satin").move(e)]
            if so == "sanfona":
                p = [(ro * (2.0 if i % 2 else 1.55), t) for i, t in enumerate(np.linspace(-0.16, 0.05, 15))]
                sup.append(torno([(0, -0.16)] + p + [(0, 0.05)], 14, "rubber", "y", suave=10).move(m.coluna(-m.curso * 0.3, x * s, m.avanco), m.M))
    larg = x + ro * 2.2
    for t, h in ((0.0, 0.03), (topo - 0.02, 0.022)):
        q = contorno([(-larg, -m.avanco - 0.035, 0.03), (larg, -m.avanco - 0.035, 0.03), (larg, -m.avanco + 0.03, 0.02), (0.035, 0.035, 0.02), (-0.035, 0.035, 0.02), (-larg, -m.avanco + 0.03, 0.02)], 15)
        sup.append(barra(q, "y", -h / 2, h / 2, f.get("mesa_mat", "satin")).move(m.coluna(t), m.M))
    sup.append(cano([m.coluna(-0.02), m.coluna(topo)], 0.024, 12, "frame"))
    inf.append(cano([m.F - A([x + 0.03, 0, 0]), m.F + A([x + 0.03, 0, 0])], 0.0085, 8, "chrome"))
    # disco com pinça, ou tambor
    if f.get("disco", True):
        inf.append(bloco(m.F + m.M @ A([-(x - 0.03), 0.02, m.rf * 0.42]), (0.045, 0.1, 0.05), 0.01, f.get("pinca", "gold"), 1, m.M))
        inf.append(cano(curva3([m.F + m.M @ A([-(x - 0.02), 0.05, m.rf * 0.42]), m.coluna(-m.curso * 0.5, -x - 0.02, 0.02), m.coluna(0.02, -0.05, 0.0)], 5), 0.004, 5, "rubber"))
    mod.poe("fork", sup, m.P, m.M)
    mod.poe("fork_lower", inf + [_paralama(m, m.F, m.rf, m.wf, f.get("pl_frente", (-62, 62)), f.get("pl_mat", "paint"), f.get("pl_alto", 0.0))], m.P, m.M)


def _paralama(m, c, r, w, faixa, mat, alto=0.0, abas=0.35):
    """Casca em arco sobre a roda; ângulos em graus a partir do alto, negativo para a frente."""
    R = r + 0.028 + alto
    a0, a1 = np.radians(faixa[0]), np.radians(faixa[1])
    u, k = np.linspace(a0, a1, 15), np.linspace(-1, 1, 9)
    h = w / 2 + 0.022

    def casca(d):
        v, n = [], []
        for a in u:
            ponta = np.clip(min(a - a0, a1 - a) / 0.25, 0, 1) ** 0.5
            for q in k:
                x = h * np.sin(q * PI / 2) * (0.6 + 0.4 * ponta)
                rr = R + d - (1 - np.cos(q * PI / 2)) * h * (0.75 + abas)
                v.append(c + A([x, rr * np.cos(a), rr * np.sin(a)]))
                nn = A([np.sin(q * PI / 2), np.cos(q * PI / 2) * np.cos(a), np.cos(q * PI / 2) * np.sin(a)])
                n.append(nn)
        return A(v), A(n)
    q = [[i * 9 + j, i * 9 + j + 1, (i + 1) * 9 + j + 1, (i + 1) * 9 + j] for i in range(14) for j in range(8)]
    v, n = casca(0.0)
    fora = quads(v, q, mat, n)
    g, dono = fora._faces_n()
    if np.sum(fora.n * g[dono]) < 0:
        fora = quads(v, [x[::-1] for x in q], mat, n)
    v2, _ = casca(-0.003)
    dentro = quads(v2, [x[::-1] for x in fora.lv.reshape(-1, 4)], "plastic", -n)
    return junta([fora, dentro])


def _comandos(m, mod):
    """Guidão, manetes, punhos e botões. Pontos do lado direito, espelhados."""
    f = m.f
    G = [A(p, float) for p in f["guidao"]]                  # do centro à ponta, no espaço da moto
    r = f.get("tubo", 0.0111)
    esp = A([-1, 1, 1])
    linha = [g * esp for g in G[::-1]] + G if G[0][0] > 0.001 else [g * esp for g in G[:0:-1]] + G
    pcs = [cano(curva3(linha, 5), r, 10, f.get("guidao_mat", "plastic"))]
    if f.get("grampo", True):
        for s in (-1, 1):
            c = A([0.035 * s, 0, 0]) + G[0] * A([0, 1, 1])
            pcs += [bloco(c, (0.026, 0.036, 0.036), 0.009, "satin", 1, m.M), cano([c, m.coluna(f.get("garfo_topo", 0.17) - 0.01, 0.035 * s)], 0.013, 8, "satin")]
    d = G[-1] - G[-2]
    d /= np.linalg.norm(d)
    fr = np.cross(d, (0, 1, 0))                              # para a frente da mão direita
    fr = fr / np.linalg.norm(fr)
    fr = fr if fr[2] < 0 else -fr
    up = A([0, 1.0, 0]) - d * d[1]
    pg = G[-1] - d * 0.13
    for s, tag in ((1, "r"), (-1, "l")):
        E = A([s, 1, 1])
        q = lambda v: v * E
        p0, p1 = pg, G[-1]
        punho = [cano([q(p0), q(p0 + d * 0.004), q(p0 + d * 0.008), q(p1 - d * 0.004), q(p1)], [0.019, 0.019, 0.0165, 0.0165, 0.018], 14, "rubber")]
        punho += [cano([q(p0 + d * t), q(p0 + d * (t + 0.004))], 0.0172, 14, "plastic") for t in np.linspace(0.018, 0.112, 9)]
        punho.append(torno([(0, 0.016), (0.014, 0.014), (0.017, 0.0), (0.012, -0.004), (0, -0.004)], 14, "satin").move(q(p1), np.stack([d * E, up, np.cross(d * E, up)], 1) if s > 0 else np.stack([d * E, up, np.cross(d * E, up)], 1)))
        cx = p0 - d * 0.034                                  # caixa de botões
        ang = np.arctan2(-d[2], d[0]) * s
        Mb = giro(0, ang, 0) @ giro(-0.35, 0, 0)
        punho.append(bloco(q(cx), (0.05, 0.046, 0.042), 0.011, "plastic", 2, Mb))
        face = q(cx) + Mb @ A([0, 0.004, 0.0215])
        manete = [bloco(q(p0 - d * 0.075) + fr * E * 0.012, (0.026, 0.03, 0.04), 0.008, "satin", 1, Mb)]
        nome = "lever_clutch" if tag == "l" else "lever_brake"
        piv = q(p0 - d * 0.062 + fr * 0.034)
        if tag == "r" or f.get("manete_e", True):
            pts = [piv, q(p0 - d * 0.02 + fr * 0.054), q(p0 + d * 0.045 + fr * 0.062), q(p0 + d * 0.1 + fr * 0.055), q(p0 + d * 0.122 + fr * 0.05)]
            mod.poe(nome, [cano(curva3(pts, 4), np.interp(np.linspace(0, 1, 17), [0, 0.2, 0.9, 1], [0.009, 0.0065, 0.006, 0.009]), 8, f.get("manete_mat", "satin"), chato=0.62, cima=(0, 1, 0)), torno([(0, 0.008), (0.011, 0.008), (0.011, -0.008), (0, -0.008)], 10, "iron", "y").move(piv)], piv)
        punho += manete
        if tag == "r" and f.get("disco", True):              # reservatório do freio
            res = q(p0 - d * 0.085) + A([0, 0.034, -0.008])
            punho += [torno([(0, 0.016), (0.021, 0.015), (0.023, 0.011), (0.023, -0.014), (0, -0.016)], 18, "plastic", "y").move(res), torno([(0, 0.002), (0.017, 0.0015), (0.018, 0), (0, 0)], 18, "satin", "y").move(res + A([0, 0.016, 0]))]
        if tag == "l":
            mod.poe("stalk_l", [bloco(face + Mb @ A([0, -0.008, 0.004]), (0.02, 0.008, 0.012), 0.0035, "gray", 1, Mb), placa("icon_left", face + Mb @ A([-0.014, -0.008, 0.0007]), 0.007, 0.007, Mb), placa("icon_right", face + Mb @ A([0.015, -0.008, 0.0007]), 0.007, 0.007, Mb)], face + Mb @ A([0, -0.008, 0]), Mb)
            mod.poe("headlight_switch", [bloco(face + Mb @ A([0.0, 0.011, 0.003]), (0.022, 0.009, 0.009), 0.003, "gray", 1, Mb), placa("icon_high", face + Mb @ A([-0.016, 0.011, 0.0007]), 0.008, 0.008, Mb)], face + Mb @ A([0, 0.011, 0]), Mb)
        else:
            mod.poe("start_button", [torno([(0, 0.005), (0.0075, 0.0045), (0.009, 0.002), (0.009, -0.002), (0, -0.002)], 16, "gray", "z").move(face + Mb @ A([0.0, -0.008, 0.0012]), Mb), placa("icon_start", face + Mb @ A([0, -0.008, 0.0064]), 0.012, 0.012, Mb, disco=14)], face + Mb @ A([0, -0.008, 0]), Mb)
            punho.append(bloco(face + Mb @ A([0, 0.01, 0.003]), (0.022, 0.01, 0.008), 0.003, "red", 1, Mb))
        pcs += punho
        pcs.append(cano(curva3([piv + A([-0.012 * s, 0, 0]), q(p0 - d * 0.16 + fr * 0.09), m.coluna(0.08, 0.03 * s, 0.09), m.coluna(-0.05, 0.02 * s, 0.03)], 6), 0.0036, 5, "rubber"))
        # espelho
        if f.get("espelho"):
            pos = A(f["espelho"], float) * E
            base = q(p0 - d * 0.085) + A([0, 0.012, 0]) if not f.get("espelho_base") else A(f["espelho_base"], float) * E
            haste = [cano(curva3([base, base + A([0.004 * s, 0.07, -0.012]), pos + A([-0.03 * s, -0.045, -0.018]), pos + A([-0.012 * s, -0.012, -0.024])], 4), 0.0058, 8, f.get("haste_mat", "plastic")), torno([(0, 0.01), (0.01, 0.008), (0.011, -0.006), (0, -0.006)], 6, "chrome", "y").move(base)]
            tam = f.get("espelho_tam", (0.125, 0.078))
            carcaca(mod, tag, pos, tam, m.s["eye"], f.get("espelho_mat", "plastic"), haste, borda=0.009, fundo=0.045, cantos=f.get("espelho_canto", 0.03))
    mod.poe("fork", pcs)


def _painel(m, mod):
    """Mostradores da moto: dois relógios de verdade ou relógio e visor digital."""
    f = m.f
    c, ang = A(f["painel"][:3], float), f["painel"][3]
    M = giro(-ang, 0, 0)
    L = lambda x, y, z=0.0: c + M @ A([x, y, z])
    d = f.get("relogio", 0.088)
    tipo = f.get("painel_tipo", "duplo")
    pcs, dx = [], d * 0.56
    rel = [("rpm_moto", -dx, "needle_rpm"), ("speed_moto", dx, "needle_speed")] if tipo == "duplo" else [("speed_moto", 0.0, "needle_speed")]
    if tipo == "duplo":
        q = contorno([(-dx - d * 0.62, -d * 0.62, d * 0.45), (dx + d * 0.62, -d * 0.62, d * 0.45), (dx + d * 0.62, d * 0.6, d * 0.5), (-dx - d * 0.62, d * 0.6, d * 0.5)], 10)
    else:
        q = contorno([(-d * 1.05, -d * 0.62, d * 0.4), (d * 1.05, -d * 0.62, d * 0.4), (d * 0.8, d * 0.62, d * 0.5), (-d * 0.8, d * 0.62, d * 0.5)], 10) if tipo == "largo" else contorno([(-d * 0.6, -d * 0.6, d * 0.55), (d * 0.6, -d * 0.6, d * 0.55), (d * 0.6, d * 0.6, d * 0.55), (-d * 0.6, d * 0.6, d * 0.55)], 10)
    P2 = Plano(q, 0.002, 0.1)
    copo = forma(lambda P: juntos(P2(P[:, 0] * (1 + np.maximum(-P[:, 2], 0) * 3.2), P[:, 1] * (1 + np.maximum(-P[:, 2], 0) * 3.2)), np.abs(P[:, 2] + 0.022) - 0.03, 0.007), (q[:, 0].min() + 0.03, q[:, 0].max() - 0.03, q[:, 1].min() + 0.025, q[:, 1].max() - 0.025, -0.04, 0.0), (16, 10, 4), f.get("copo_mat", "plastic"), alcance=0.2, inclina=3)
    copo = copo.menos(barra(q * 0.93, "z", -0.001, 0.1, "piano"))
    pcs.append(copo.move(c, M))
    for nome, x, ag in rel:
        x0 = x if tipo != "largo" else -d * 0.42
        pcs += [placa(nome, L(x0, 0.0, 0.0), d, d, M, disco=40, inclui=0.985), torno([(d / 2 - 0.001, 0.0), (d / 2, 0.005), (d / 2 + 0.003, 0.0055), (d / 2 + 0.004, 0.0), (d / 2 - 0.001, 0.0)], 40, f.get("aro_relogio", "chrome"), "z").move(L(x0, 0, 0), M)]
        k = d * 0.4
        mod.poe(ag, junta([barra([(-0.01, -0.0015), (0, -0.0018), (k, -0.0005), (k, 0.0005), (0, 0.0018), (-0.01, 0.0015)], "z", 0.0025, 0.004, "needle"), torno([(0, 0.006), (0.005, 0.0055), (0.006, 0.003), (0.006, 0.001), (0, 0.001)], 14, "piano", "z")]).move(L(x0, 0), M), L(x0, 0), M)
    k = 0.0088
    if tipo == "duplo":
        for i, n in enumerate(("left", "low", "right")):
            pcs.append(placa("icon_" + n, L((i - 1) * k * 1.12, d * 0.47, 0.0005), k, k, M))
        for i, n in enumerate(("high", "oil", "fuel")):
            pcs.append(placa("icon_" + n, L((i - 1) * k * 1.12, -d * 0.47, 0.0005), k, k, M))
    else:
        if tipo == "largo":
            pcs.append(placa("lcd_moto", L(d * 0.55, 0.004, 0.0005), d * 0.82, d * 0.56, M))
        for i, n in enumerate(("left", "low", "high", "battery", "oil", "fuel", "right")):
            pcs.append(placa("icon_" + n, L((i - 3) * k * 1.12, -d * 0.5 if tipo == "largo" else -d * 0.27, 0.0008), k, k, M))
    ch = A(f["chave"], float) if f.get("chave") else L(0, -d * 0.62 - 0.03, 0.0)
    from cabine import chave
    chave(mod, ch, M @ giro(-0.25, 0, 0))
    s, p, mm = mod.pecas.pop("cabin")                        # o miolo da ignição acompanha o painel
    if len(s.m) > 0:
        n = s.tris()
        mod._miolo = s
        del n
    mod.poe("fork" if not f.get("painel_fixo") else "cabin", pcs + [s], m.P, m.M) if not f.get("painel_fixo") else mod.poe("cabin", pcs + [s])
    if f.get("suporte", True):
        mod.poe("fork" if not f.get("painel_fixo") else "cabin", bloco(L(0, -d * 0.3, -0.055), (0.05, 0.05, 0.06), 0.012, "frame", 1, M))


def _farol(m, mod, no="fork"):
    f = m.f
    tipo, pos, tam = f["farol"][0], A(f["farol"][1], float), f["farol"][2]
    pcs = []
    if tipo == "redondo":
        r = tam
        pcs.append(torno([(0, 0.11), (r * 0.5, 0.105), (r * 0.85, 0.07), (r, 0.02), (r, 0.0), (r * 1.04, -0.004), (r * 1.04, -0.014), (r * 0.93, -0.014), (r * 0.9, -0.006), (0, -0.006)], 32, f.get("farol_mat", "chrome"), "z").move(pos))
        lente = torno([(0, -0.02), (r * 0.5, -0.017), (r * 0.92, -0.007), (r * 0.92, 0.0), (0, 0.0)], 32, "#lens", "z").move(pos)
        lente.texto("lens", ((1, 0, 0), pos[0] - r, pos[0] + r), ((0, 1, 0), pos[1] - r, pos[1] + r))
        pcs.append(lente)
    else:
        q = contorno([(x + pos[0], y + pos[1], rr) for x, y, rr in tam], 10)
        prof = f.get("farol_prof", 0.05)
        P2 = Plano(q, 0.003, 0.15)
        cap = f.get("farol_mascara", 0.026)
        fm = lambda P: juntos(P2(P[:, 0], P[:, 1]) - cap * np.clip(1 + (P[:, 2] - pos[2]) * 6, 0.2, 1.4), np.maximum(pos[2] - P[:, 2] + 0.9 * P[:, 0] ** 2 * 1.5 - f.get("farol_inclina", 0.35) * (P[:, 1] - pos[1]) * -1, P[:, 2] - pos[2] - 0.12), 0.02)
        cx = (q[:, 0].min() + 0.03, q[:, 0].max() - 0.03, q[:, 1].min() + 0.03, q[:, 1].max() - 0.03, pos[2] + 0.05, pos[2] + 0.09)
        s = forma(fm, cx, (14, 12, 5), f.get("farol_mat", "paint"), alcance=0.35, inclina=3)
        c = barra(q, "z", pos[2] - 0.2, pos[2] + prof)
        p, s = s.comum(c.copia().pinta("_tampa")), s.menos(c.copia().pinta("piano"))
        p = p.sem("_tampa")
        lo, hi = q.min(0), q.max(0)
        ym = lo[1] + (hi[1] - lo[1]) * 0.42
        p.texto("lens", ((1, 0, 0), lo[0], hi[0]), ((0, 1, 0), lo[1], hi[1]))
        cen, _ = p.centros()
        p.m = ["#lens_high" if y > ym and f.get("farol_duplo", True) else "#lens" for y in cen[:, 1]]
        pcs += [s.enxuga(1.5), p.enxuga(2).afasta(-0.005)]
    mod.poe(no, pcs)


def _setas(m, mod, no, centro, dx, tag_z, haste=0.05):
    for s, t in ((-1, "l"), (1, "r")):
        c = A(centro, float) + A([dx * s, 0, 0])
        mod.poe(no, [cano([c - A([haste * s, 0, 0]), c], 0.007, 8, "rubber"), forma(elipse(c + A([0.022 * s, 0, 0]), (0.036, 0.02, 0.024)), (c[0] + 0.012 * s - 0.008, c[0] + 0.012 * s + 0.008, c[1] - 0.004, c[1] + 0.004, c[2] - 0.004, c[2] + 0.004), (6, 4, 4), "plastic", alcance=0.1, inclina=1.5),
                     _lente_seta(c + A([0.022 * s, 0, 0.012 * tag_z]), t, tag_z)])


def _lente_seta(c, t, z):
    s = forma(elipse(c, (0.032, 0.0165, 0.0165)), (c[0] - 0.008, c[0] + 0.008, c[1] - 0.004, c[1] + 0.004, c[2] - 0.004, c[2] + 0.004), (6, 4, 4), "amber", alcance=0.1, inclina=1.5)
    return s.texto("lens_turn_" + t, ((1, 0, 0), c[0] - 0.034, c[0] + 0.034), ((0, 1, 0), c[1] - 0.018, c[1] + 0.018))


# --- motor e chassi ---------------------------------------------------------------------------

def _motor(m, mod):
    f = m.f
    t = f.get("motor", "mono")
    c = A(f.get("motor_pos", (0, 0.36, -0.02)), float)
    pcs = []
    lateral = lambda r, x, z, y, mat="engine", b=0.014: torno([(0, b), (r * 0.72, b), (r * 0.92, b * 0.6), (r, -0.004), (r, -0.03), (0, -0.03)], 24, mat).move((x, y, z))
    if t in ("mono", "duplo", "deitado"):
        w = {"mono": 0.115, "duplo": 0.17, "deitado": 0.11}[t]
        carter = lambda P: soma(caixa(c, (w, 0.095, 0.17), 0.05)(P), capsula(c + A([-w * 0.8, 0.01, 0.11]), c + A([w * 0.8, 0.01, 0.11]), 0.085)(P), 0.05)
        pcs.append(forma(carter, (-w + 0.05, w - 0.05, c[1] - 0.05, c[1] + 0.05, c[2] - 0.12, c[2] + 0.12), (8, 8, 12), "engine", alcance=0.4, inclina=3))
        for s in (-1, 1):
            tampa = lateral(0.088, 0, 0, 0)
            tampa = tampa if s > 0 else tampa.espelha()
            pcs += [tampa.move(c + A([(w + 0.012) * s, 0.0, -0.075])), (lateral(0.07, 0, 0, 0, "satin", 0.01) if s > 0 else lateral(0.07, 0, 0, 0, "satin", 0.01).espelha()).move(c + A([(w + 0.01) * s, 0.02, 0.09]))]
            for a in np.arange(6) * PI / 3:
                pcs.append(torno([(0, 0.004), (0.0055, 0.004), (0.0055, -0.004), (0, -0.004)], 6, "chrome").move(c + A([(w + 0.012) * s, np.cos(a) * 0.079, -0.075 + np.sin(a) * 0.079])))
        inc = f.get("cilindro", 0.35 if t != "deitado" else 1.35)                    # inclinação para a frente
        d = A([0, np.cos(inc), -np.sin(inc)])
        Mc = giro(-inc, 0, 0)
        b = c + A([0, 0.07, -0.05]) + d * 0.02
        lw, ld = (w * 1.05, 0.075)
        n = f.get("aletas", 7)
        for i in range(n):
            k = 1.0 - 0.12 * (i / n) ** 2
            pcs.append(bloco(b + d * (0.02 + i * 0.0165), (lw * 2 * k * 0.9, 0.0062, ld * 2 * k), 0.003, "iron", 0, Mc))
        pcs.append(bloco(b + d * 0.075, (lw * 1.45, 0.15, ld * 1.45), 0.02, "engine", 1, Mc))
        cab = b + d * (0.025 + n * 0.0165 + 0.03)
        pcs.append(bloco(cab, (lw * 1.7, 0.07, ld * 1.75), 0.022, "engine", 2, Mc))
        pcs.append(cano([cab + A([lw * 0.85, 0.01, 0]), cab + A([lw * 0.85, 0.01, 0]) + A([0.03, 0.05, 0.05]), cab + A([0.03, 0.13, 0.09])], 0.0045, 5, "red"))
        m.saida = [cab - Mc @ A([0, 0, ld * 0.8]) + A([x, 0, 0]) for x in ((0,) if t != "duplo" else (-0.06, 0.06))]
        if t != "deitado":
            pcs.append(cano([cab + Mc @ A([0, 0.0, ld * 0.8]), cab + A([0, 0.05, 0.12]), cab + A([0, 0.05, 0.19])], 0.026, 12, "rubber"))
            pcs.append(bloco(cab + A([0, 0.05, 0.2]), (0.07, 0.08, 0.08), 0.02, "satin", 1))
    elif t == "v2":
        pcs.append(forma(soma3(caixa(c, (0.12, 0.09, 0.2), 0.06), capsula(c + A([-0.12, 0, -0.03]), c + A([0.12, 0, -0.03]), 0.1), 0.05), (-0.07, 0.07, c[1] - 0.04, c[1] + 0.04, c[2] - 0.13, c[2] + 0.13), (8, 8, 12), "satin", alcance=0.4, inclina=3))
        m.saida = []
        for inc in (0.42, -0.42):
            d, Mc = A([0, np.cos(inc), -np.sin(inc)]), giro(-inc, 0, 0)
            b = c + A([0, 0.06, -0.03])
            for i in range(9):
                pcs.append(torno([(0, 0.003), (0.082, 0.003), (0.084, 0), (0.082, -0.003), (0, -0.003)], 22, "satin" if i % 9 else "engine", "y").move(b + d * (0.05 + i * 0.0145), Mc))
            pcs += [torno([(0, 0.1), (0.062, 0.1), (0.062, -0.1), (0, -0.1)], 18, "engine", "y").move(b + d * 0.11, Mc), bloco(b + d * 0.205, (0.15, 0.055, 0.15), 0.02, "chrome", 2, Mc)]
            m.saida.append(b + d * 0.18 + A([0.075, 0, -0.03]))
        pcs.append(torno([(0, 0.03), (0.085, 0.028), (0.1, 0.01), (0.1, -0.03), (0, -0.03)], 28, "chrome").move(c + A([0.16, 0.22, 0.0])))
        for s in (-1, 1):
            tp = lateral(0.1, 0, 0, 0, "chrome", 0.02)
            pcs.append((tp if s > 0 else tp.espelha()).move(c + A([0.135 * s, 0.0, -0.05])))
    elif t == "tetra":
        pcs.append(forma(soma3(caixa(c, (0.19, 0.1, 0.17), 0.04), caixa(c + A([0, 0.02, 0.12]), (0.13, 0.1, 0.12), 0.05), 0.05), (-0.13, 0.13, c[1] - 0.05, c[1] + 0.05, c[2] - 0.12, c[2] + 0.16), (8, 8, 12), "frame", alcance=0.4, inclina=3))
        Mc, d = giro(-0.42, 0, 0), A([0, np.cos(0.42), -np.sin(0.42)])
        pcs += [bloco(c + d * 0.17 + A([0, 0, -0.04]), (0.37, 0.17, 0.15), 0.015, "frame", 1, Mc), bloco(c + d * 0.275 + A([0, 0, -0.04]), (0.39, 0.06, 0.18), 0.02, "engine", 2, Mc)]
        for s in (-1, 1):
            tp = lateral(0.085, 0, 0, 0, "engine")
            pcs.append((tp if s > 0 else tp.espelha()).move(c + A([0.2 * s, 0, -0.05])))
        pcs += [bloco(c + A([0, 0.23, -0.25]), (0.34, 0.24, 0.03), 0.008, "void", 1, giro(-0.18, 0, 0))] + [bloco(c + A([0, 0.135 + i * 0.0165, -0.268 - i * 0.003 + 0.017]), (0.33, 0.003, 0.004), 0, "iron", 0) for i in range(12)]
        m.saida = [c + d * 0.27 + A([x, 0, -0.13]) for x in (-0.13, -0.045, 0.045, 0.13)]
    elif t == "cvt":                                                     # motor e transmissão andam com a balança
        e = m.T
        bal = lambda P: soma(capsula(e + A([-0.095, 0.02, 0]), e + A([-0.095, 0.03, -0.42]), 0.082, 0.09)(P), caixa(e + A([-0.095, 0.03, -0.2]), (0.05, 0.07, 0.26), 0.03)(P), 0.03)
        corpo = forma(lambda P: juntos(bal(P), np.abs(P[:, 0] + 0.105) - 0.045, 0.02), (-0.125, -0.085, e[1] - 0.01, e[1] + 0.05, e[2] - 0.4, e[2] - 0.02), (4, 8, 16), "plastic", alcance=0.3, inclina=3)
        pcs2 = [corpo, bloco(e + A([0.0, 0.04, -0.4]), (0.2, 0.17, 0.2), 0.05, "engine", 2)]
        pcs2 += [cano([e + A([-0.153, 0.02 + i * 0.012, -0.3]), e + A([-0.153, 0.02 + i * 0.012, -0.1])], 0.0025, 4, "satin") for i in range(4)]
        for i in range(6):
            pcs2.append(bloco(e + A([0.02, 0.03, -0.5 - i * 0.016]), (0.16, 0.13, 0.006), 0.003, "iron", 0))
        mod.poe("swing", pcs2, m.T + A([0, 0.08, -0.45]))
        m.saida = [e + A([0.04, -0.03, -0.55])]
    if t == "nenhum":
        m.saida = [c + A([0, 0, -0.1])]
    if t != "cvt":
        mod.poe("cabin", pcs)


def soma3(a, b, k):
    return lambda P: soma(a(P), b(P), k)


def _escape(m, mod):
    f = m.f
    e = f.get("escape")
    if not e:
        return
    pcs = []
    fim = [A(p, float) for p in e["tubo"]]
    for s0 in m.saida:
        pcs.append(cano(curva3([s0, s0 + A([0, -0.05, -0.05])] + fim, 6), e.get("r", 0.019), 12, e.get("mat_tubo", "exhaust")))
    for lado in e.get("lados", (1,)):
        a, b = (A(p, float) * A([lado, 1, 1]) for p in e["silencioso"])
        d = b - a
        L, r = np.linalg.norm(d), e.get("rs", 0.048)
        ch = e.get("chato", 1.0)
        eix = d / L
        pts = [a, a + eix * 0.05, a + eix * 0.1, b - eix * 0.05, b - eix * 0.012, b]
        pcs.append(cano(pts, [r * 0.45, r * 0.85, r, r, r * 0.92, r * 0.7], 20, e.get("mat", "satin"), chato=ch))
        pcs.append(cano([b - eix * 0.02, b + eix * 0.022], r * 0.42, 14, "void"))
        pcs.append(cano([a + eix * 0.11, b - eix * 0.09], r * 1.04, 20, e.get("mat_capa", e.get("mat", "satin")), chato=ch, tampas=True))
        pcs.append(cano([(a + b) / 2, (a + b) / 2 + A([-0.05 * lado, 0.09, -0.02])], 0.009, 6, "frame"))
        if lado != 1 or len(e.get("lados", (1,))) > 1:
            pcs.append(cano(curva3([fim[-1] * A([0.5, 1, 1]), (fim[-1] * A([0.5, 1, 1]) + a) / 2, a], 4), e.get("r", 0.019), 10, "exhaust"))
    mod.poe(e.get("no", "cabin"), pcs)


def _balanca(m, mod):
    f = m.f
    if f.get("motor") == "cvt":
        x = -0.02
        a, b = m.T + A([-0.13, 0.05, -0.02]), A(f.get("amortecedor", (-0.12, 0.62, m.T[2] - 0.06)), float)
        mod.poe("cabin", _mola(a, b))
        del x
        return
    P = A(f.get("pivo_balanca", (0, 0.36, 0.2)), float)
    x = m.wt / 2 + 0.035
    pcs = []
    for s in (-1, 1):
        a, b = P + A([(x + 0.005) * s, 0, 0]), m.T + A([x * s, 0, 0.03])
        pcs.append(cano([a, (a + b) / 2 + A([0, 0.006, 0]), b], [0.026, 0.024, 0.021], 8, f.get("balanca_mat", "frame"), chato=0.6, cima=(1, 0, 0)))
        pcs.append(torno([(0, 0.012), (0.013, 0.01), (0.014, 0), (0, 0)], 6, "chrome").move(m.T + A([(x + 0.012) * s, 0, 0])) if s > 0 else torno([(0, -0.012), (0.013, -0.01), (0.014, 0), (0, 0)], 6, "chrome").move(m.T + A([(x + 0.012) * s, 0, 0])))
    pcs.append(cano([P + A([-x, 0, 0]), P + A([x, 0, 0])], 0.024, 10, "frame"))
    # corrente (ou capa) do lado esquerdo
    xc = -(m.wt / 2 + 0.018)
    if f.get("capa_corrente"):
        q = contorno([(P[2] - 0.04, P[1] - 0.05, 0.04), (m.T[2] + 0.05, m.T[1] - 0.075, 0.07), (m.T[2] + 0.05, m.T[1] + 0.075, 0.07), (P[2] - 0.04, P[1] + 0.06, 0.05)], 12)
        pcs.append(barra(q, "x", xc - 0.024, xc + 0.004, f.get("capa_mat", "paint")))
    else:
        for y0, y1 in ((0.035, 0.066), (-0.035, -0.066)):
            pcs.append(cano([A([xc, P[1] + y0, P[2] - 0.06]), A([xc, m.T[1] + y1, m.T[2]])], 0.006, 5, "iron", chato=1.4))
        q = contorno([(P[2] + 0.02, P[1] + 0.045, 0.01), (m.T[2] + 0.02, m.T[1] + 0.07, 0.03), (m.T[2] + 0.02, m.T[1] + 0.09, 0.02), (P[2] + 0.02, P[1] + 0.068, 0.01)], 12)
        pcs.append(barra(q, "x", xc - 0.018, xc + 0.012, "plastic"))
    mod.poe("swing", pcs, P)
    am = f.get("amortecedor")
    if am:
        for s in (-1, 1):
            mod.poe("cabin", _mola(m.T + A([(x + 0.022) * s, 0.02, 0.0]), A(am, float) * A([s, 1, 1])))
    else:
        mod.poe("cabin", _mola(P + A([0, -0.02, 0.14]), P + A([0, 0.24, 0.02]), 0.034))
    mod.poe("cabin", cano([P + A([-x - 0.02, 0, 0]), P + A([x + 0.02, 0, 0])], 0.012, 8, "chrome"))


def _mola(a, b, r=0.026):
    a, b = A(a, float), A(b, float)
    d = b - a
    L = np.linalg.norm(d)
    d /= L
    u = np.cross(d, (1, 0, 0.001))
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    n = 7
    t = np.linspace(0, 1, n * 10 + 1)
    hel = [a + d * L * (0.25 + 0.62 * q) + (u * np.cos(q * n * 2 * PI) + w * np.sin(q * n * 2 * PI)) * r for q in t]
    return junta([cano(hel, 0.0042, 5, "spring"), cano([a, a + d * L * 0.6], 0.014, 10, "satin"), cano([a + d * L * 0.4, b], 0.007, 8, "chrome"), cano([a + d * L * 0.2, a + d * L * 0.25], r * 1.12, 14, "iron"), cano([a + d * L * 0.87, b], r * 0.9, 14, "plastic")])


def _campo_corpo(m, bl):
    """Bloco de carenagem: elipses, cápsulas e caixas somadas com mistura macia."""
    if "campo" in bl:                                       # campo próprio, no referencial do bloco
        return em(bl["campo"], bl.get("pos", (0, 0, 0)), giro(*bl.get("giro", (0, 0, 0))))
    fs = []
    for t, *p in bl.get("partes", []):
        fs.append({"elipse": elipse, "caixa": caixa, "capsula": capsula}[t](*p))
    k = bl.get("k", 0.05)

    def f(P):
        Q = P.copy()
        Q[:, 0] = np.abs(Q[:, 0]) if bl.get("espelha", True) else Q[:, 0]
        v = None
        for g in fs:
            v = g(Q) if v is None else soma(v, g(Q), k)
        for t, *p in bl.get("tira", []):
            g = {"elipse": elipse, "caixa": caixa, "capsula": capsula}[t](*p)
            v = -soma(-v, g(Q), bl.get("kt", 0.03))
        if "lado" in bl:
            pl = bl.setdefault("_pl", Plano(contorno(bl["lado"], 6)))
            esp = bl["larg"] if callable(bl["larg"]) else (lambda y, z: bl["larg"])
            v2 = juntos(pl(Q[:, 2], Q[:, 1]), Q[:, 0] - esp(Q[:, 1], Q[:, 2]), bl.get("r", 0.03))
            v = v2 if v is None else soma(v, v2, k)
        return v
    return f


def bloco_corpo(m, bl):
    n = bl.get("grade", (14, 10, 20))
    if m.nivel == 1:
        n = tuple(max(3, int(x * 0.5)) for x in n)
    elif m.nivel == 2:
        n = tuple(max(2, int(x * 0.22)) for x in n)
    f = _campo_corpo(m, bl)
    if "campo" in bl:
        f = bl["campo"]
    s = forma(f, bl["nucleo"], n, bl.get("mat", "paint"), alcance=bl.get("alcance", 0.6), inclina=bl.get("inclina", 3))
    if "campo" in bl:
        s = s.move(bl.get("pos", (0, 0, 0)), giro(*bl.get("giro", (0, 0, 0))))
        f = _campo_corpo(m, bl)
    for q, mat in bl.get("faixas", []):
        if m.nivel == 2:
            break
        p, s = s.separa(barra(contorno(q, 10), "x", -0.6, 0.6))
        s = junta([p.sem("_tampa").pinta(mat), s])
        s = s if len(bl["faixas"]) < 2 else s
        break
    for regra, mat in bl.get("cores", []):
        s.pinta_onde(regra, mat)
    if m.nivel == 0 and bl.get("costura"):
        for x0, z0, z1, y0 in bl["costura"]:
            for lado in (-1, 1):
                pts = []
                for z in np.linspace(z0, z1, 14):
                    t = np.linspace(0, 0.3, 200)
                    v = f(A([x0 * lado, y0, z]) + A([0, 1.0, 0]) * t[:, None])
                    pts.append((x0 * lado, y0 + t[int(np.argmax(v > 0))], z))
                s = junta([s, cano(pts, 0.0016, 4, "stitch")])
    return s


def _estribos(m, mod):
    f = m.f
    P = A(f.get("pedaleira", (0.13, 0.3, 0.13)), float)
    pcs = []
    if f.get("pedaleiras", True):
        for s in (-1, 1):
            a = P * A([s, 1, 1])
            pcs += [cano([A([0.06 * s, P[1] + 0.02, P[2]]), a], 0.012, 8, "frame"), cano([a, a + A([0.1 * s, 0.004, 0])], 0.013, 10, "rubber"), cano([a + A([0.098 * s, 0.004, 0]), a + A([0.104 * s, 0.004, 0])], 0.016, 10, "satin")]
            b = A(f.get("garupa", (0.14, 0.42, 0.42)), float) * A([s, 1, 1])
            pcs += [cano([A([0.07 * s, b[1] + 0.14, b[2] - 0.04]), b], 0.009, 6, "frame"), cano([b, b + A([0.085 * s, 0.002, 0])], 0.011, 8, "rubber")]
        gp = P * A([-1, 1, 1]) + A([0.01, 0.01, -0.03])
        if f.get("pedal_cambio", True):
            mod.poe("pedal_gear", [cano(curva3([gp + A([0, 0, 0.0]), gp + A([-0.035, -0.012, -0.07]), gp + A([-0.055, 0.004, -0.13])], 4), 0.0075, 8, "satin"), cano([gp + A([-0.055, 0.004, -0.13]), gp + A([-0.1, 0.006, -0.132])], 0.0105, 8, "rubber")], gp)
        bp = P + A([-0.01, 0.0, -0.02])
        if f.get("pedal_freio", True):
            mod.poe("pedal_brake", [cano(curva3([bp, bp + A([0.04, -0.015, -0.08]), bp + A([0.06, 0.0, -0.13])], 4), 0.0085, 8, "satin"), bloco(bp + A([0.075, 0.004, -0.14]), (0.05, 0.012, 0.032), 0.004, "rubber", 1)], bp)
    # cavalete lateral: desenhado abaixado; o Z local é o eixo lateral, então recolhe para trás
    sp = A(f.get("cavalete", (-0.13, 0.27, 0.12)), float)
    Ms = np.stack([A([0, 0, -1.0]), A([0, 1.0, 0]), A([1.0, 0, 0])], 1)
    pe = A([sp[0] - 0.13, 0.012, sp[2] - 0.05])
    mod.poe("stand", [cano([sp, (sp + pe) / 2 + A([0.01, 0, 0]), pe], [0.011, 0.0095, 0.009], 8, "frame"), bloco(pe + A([-0.012, -0.004, 0]), (0.06, 0.008, 0.045), 0.003, "iron", 1), torno([(0, 0.016), (0.016, 0.016), (0.016, -0.016), (0, -0.016)], 12, "iron").move(sp)], sp, Ms)
    mod.poe("cabin", pcs)


def _jogador(m):
    f = m.f
    mod = Modelo(m.nome)
    mod.poe("cabin", bloco((0, 0.34, 0.02), (0.02, 0.02, 0.02), 0, "frame"))
    _garfo(m, mod)
    _motor(m, mod)
    _escape(m, mod)
    _balanca(m, mod)
    for pts, r in f.get("tubos", []):
        for s in ((-1, 1) if abs(A(pts)[:, 0]).max() > 0.001 else (1,)):
            mod.poe("cabin", cano(curva3(A(pts, float) * A([s, 1, 1]), 5), r, 8, f.get("quadro_mat", "frame")))
    for pts, r, mat in f.get("tubos_garfo", []):
        mod.poe("fork", cano(curva3(A(pts, float), 4), r, 10, mat), m.P, m.M)
    for no, bl in f["blocos"]:
        s = bloco_corpo(m, bl)
        mod.poe(no, s.enxuga(0.8), m.P if no == "fork" else (0, 0, 0), m.M if no == "fork" else None)
    _comandos(m, mod)
    _painel(m, mod)
    _farol(m, mod, f.get("farol_no", "fork"))
    if f.get("setas_f"):
        c, dx = f["setas_f"]
        _setas(m, mod, f.get("farol_no", "fork"), c, dx, -1)
    if f.get("setas_t"):
        c, dx = f["setas_t"]
        _setas(m, mod, "cabin", c, dx, 1)
    _estribos(m, mod)
    # lanterna, placa e para-lama traseiro
    c, (w, h) = A(f["lanterna"][0], float), f["lanterna"][1]
    luz = forma(caixa(c, (w / 2, h / 2, 0.024), 0.014), (c[0] - w / 2 + 0.02, c[0] + w / 2 - 0.02, c[1] - h / 2 + 0.014, c[1] + h / 2 - 0.014, c[2] - 0.008, c[2] + 0.008), (8, 5, 4), "red", alcance=0.1, inclina=3)
    cen, _ = luz.centros()
    luz.texto("lens_tail", ((1, 0, 0), c[0] - w / 2, c[0] + w / 2), ((0, 1, 0), c[1] - h / 2, c[1] + h / 2))
    luz.m = ["#lens_stop" if abs(x - c[0]) < w * 0.28 else "#lens_tail" for x in cen[:, 0]]
    mod.poe("cabin", luz)
    pp = A(f["placa"], float)
    Mp = giro(-0.25, 0, 0)
    mod.poe("cabin", [placa(f"plate{m.s['plate']}", pp + Mp @ A([0, 0, 0.004]), 0.19, 0.075, Mp), bloco(pp, (0.2, 0.085, 0.006), 0.002, "plastic", 1, Mp), cano([pp + A([0, 0.03, -0.01]), A(f.get("placa_topo", pp + A([0, 0.1, -0.06])), float)], 0.012, 6, "plastic", chato=2.0)])
    if f.get("pl_tras"):
        mod.poe(f.get("pl_tras_no", "cabin"), _paralama(m, m.T, m.rt, m.wt, f["pl_tras"], f.get("pl_tras_mat", "plastic"), f.get("pl_tras_alto", 0.03)))
    # rodas
    for e in m.s["wheels"]:
        mod.poe("wheel_" + e, rodas.roda_moto(e, m.rf, m.wf))
        mod.poe("wheelr_" + e, rodas.roda_moto(e, m.rt, m.wt, 0.055))
    dianteiro = [rodas.disco_moto(m.rf * 0.46, -0.052)] if f.get("disco", True) else [torno([(0, -0.03), (0.07, -0.03), (0.075, -0.04), (0.075, -0.06), (0, -0.064)], 24, "satin")]
    if f.get("disco_duplo"):
        dianteiro.append(rodas.disco_moto(m.rf * 0.46, 0.052))
    mod.poe("hub", dianteiro)
    traseiro = [rodas.disco_moto(m.rt * 0.36, 0.058)] if f.get("disco_t") else [torno([(0, 0.03), (0.062, 0.03), (0.068, 0.045), (0.066, 0.066), (0, 0.07)], 24, "satin")]
    if f.get("motor") != "cvt":
        traseiro.append(torno([(0.02, -0.062), (0.068, -0.062), (0.07, -0.066), (0.02, -0.066), (0.02, -0.062)], 30, "iron"))
    mod.poe("hubr", traseiro)
    _acessorios(m, mod)
    _escola(m, mod)
    # vidro: para-brisa de fábrica (esportiva, trail)
    if f.get("bolha"):
        mod.poe("glass", _bolha(m, f["bolha"]).pinta("glass"))
    mod.cabine = {"mirrors": mod.espelhos, "belt": {}, "hip": [0, m.s["seats"][0][1], m.s["seats"][0][2]], "pedals": [f.get("pedaleira", (0.13, 0.3, 0.13))[k] * (0 if k == 0 else 1) for k in range(3)], "seat_range": [-0.12, 0.12]}
    mod.medidas = {"headlight": [0, round(float(f["farol"][1][1]), 3), round(float(f["farol"][1][2]) - 0.03, 3)]}
    if f.get("fixos"):
        mod.medidas["fixed"] = f["fixos"]                   # peças presas à carenagem, não ao guidão
    return mod


def _bolha(m, b):
    """Para-brisa curvo: grade entre a base e o topo, abaulada para a frente. b = (larg base, larg topo, base (y, z), topo (y, z), curva)."""
    wb, wt, (yb, zb), (yt, zt), cur = b
    v, U, V = [], np.linspace(-1, 1, 11), np.linspace(0, 1, 7)
    for t in V:
        w = wb + (wt - wb) * t
        for u in U:
            x = w * np.sin(u * 1.25) / np.sin(1.25)
            v.append((x, yb + (yt - yb) * (t - 0.12 * t * u ** 4), zb + (zt - zb) * t + cur * (1 - np.cos(u * 1.25)) - 0.03 * np.sin(t * PI)))
    q = [[i * 11 + j, i * 11 + j + 1, (i + 1) * 11 + j + 1, (i + 1) * 11 + j] for i in range(6) for j in range(10)]
    v = A(v)
    s = quads(v, [x[::-1] for x in q], "glass")
    acc = np.zeros_like(v)
    np.add.at(acc, s.lv, s.n)
    s.n = (acc / np.linalg.norm(acc, axis=1)[:, None])[s.lv]
    return s


def _acessorios(m, mod):
    f, acc = m.f, m.s["acc"]
    if "bau" in acc:
        c = A(f["bau"], float)
        mod.poe("acc_bau", [forma(caixa(c, (0.19, 0.145, 0.18), 0.05), (-0.13, 0.13, c[1] - 0.09, c[1] + 0.09, c[2] - 0.12, c[2] + 0.12), (8, 8, 8), "plastic", alcance=0.3), cano([c + A([x, 0.02, z]) for x, z in ((-0.191, -0.13), (-0.191, 0.12), (-0.13, 0.181), (0.13, 0.181), (0.191, 0.12), (0.191, -0.13))], 0.006, 6, "satin"),
                            bloco(c + A([0, 0.02, 0.181]), (0.2, 0.05, 0.008), 0.003, "reflex", 1), bloco(c + A([0, -0.16, -0.02]), (0.2, 0.02, 0.26), 0.008, "frame", 1), cano([c + A([-0.09, -0.16, -0.1]), c + A([-0.1, -0.24, -0.2])], 0.009, 6, "frame"), cano([c + A([0.09, -0.16, -0.1]), c + A([0.1, -0.24, -0.2])], 0.009, 6, "frame")])
    if "protetor" in acc:
        for s in (-1, 1):
            pts = A(f.get("protetor", [(0.05, 0.62, -0.24), (0.2, 0.6, -0.27), (0.27, 0.48, -0.24), (0.2, 0.3, -0.18), (0.06, 0.24, -0.12)]), float) * A([s, 1, 1])
            mod.poe("acc_protetor", cano(curva3(pts, 5), 0.0125, 10, "chrome" if f.get("motor") == "v2" else "plastic"))
    if "parabrisa" in acc:
        b = f["parabrisa"]
        mod.poe("acc_parabrisa", [_bolha(m, b).pinta("tint_glass" if f.get("bolha") else "glass"), _bolha(m, b).avesso().pinta("tint_glass" if f.get("bolha") else "glass")] if False else [_moldura(m, b)])
        mod.poe("glass_acc_parabrisa", _bolha(m, b).pinta("glass"))
    if not acc:
        return


def _moldura(m, b):
    s = _bolha(m, b)
    v = s.v
    pts = [v[j] for j in range(11)] + [v[i * 11 + 10] for i in range(1, 7)] + [v[6 * 11 + j] for j in range(9, -1, -1)] + [v[i * 11] for i in range(5, 0, -1)]
    return cano(pts, 0.004, 6, "plastic", fechado=True)


def _escola(m, mod):
    """Moto de escola: placa amarela AUTOESCOLA dos dois lados do tanque ou da carenagem."""
    f = m.f
    y, z, larg, no = f["escola"]
    fc = _campo_corpo(m, f["blocos"][no][1])
    h = larg / 8 * 1.25
    for s in (-1, 1):
        v, t, q = [], [], []
        zs, ys = np.linspace(z - larg / 2, z + larg / 2, 11), np.linspace(y - h / 2, y + h / 2, 4)
        for a in zs:
            for b in ys:
                d = np.linspace(0, 0.5, 400)
                k = fc(A([0, b, a]) + A([s, 0, 0]) * d[:, None])
                v.append((s * (d[int(np.argmax(k > 0))] + 0.0025), b, a))
                u = (a - zs[0]) / larg
                t.append((u if s < 0 else 1 - u, (b - ys[0]) / h))
        for i in range(10):
            for j in range(3):
                k = [i * 4 + j, (i + 1) * 4 + j, (i + 1) * 4 + j + 1, i * 4 + j + 1]
                q.append(k if s < 0 else k[::-1])
        mod.poe("school" if f["blocos"][no][0] != "fork" else "school_fork", quads(v, q, "#band", None, A([t[k] for x in q for k in x])), (0, 0, 0))


def _transito(m):
    f, n = m.f, m.nivel
    mod = Modelo(m.nome)
    seg = 24 if n == 1 else 10
    out = [rodas.torno([(m.rf * 0.72, m.wf * 0.3, "rim"), (m.rf * 0.8, m.wf * 0.45, "tire"), (m.rf, m.wf * 0.2), (m.rf, -m.wf * 0.2), (m.rf * 0.8, -m.wf * 0.45, "rim"), (m.rf * 0.72, -m.wf * 0.3, "rim"), (m.rf * 0.72, m.wf * 0.3)], seg, "tire").move(m.F),
           rodas.torno([(m.rt * 0.7, m.wt * 0.3, "rim"), (m.rt * 0.8, m.wt * 0.45, "tire"), (m.rt, m.wt * 0.2), (m.rt, -m.wt * 0.2), (m.rt * 0.8, -m.wt * 0.45, "rim"), (m.rt * 0.7, -m.wt * 0.3, "rim"), (m.rt * 0.7, m.wt * 0.3)], seg, "tire").move(m.T)]
    for c, r in ((m.F, m.rf), (m.T, m.rt)):
        for i in range(5 if n == 1 else 3):
            a = 2 * PI * i / (5 if n == 1 else 3)
            out.append(cano([c + A([0, 0.02 * np.cos(a), 0.02 * np.sin(a)]), c + A([0, r * 0.74 * np.cos(a), r * 0.74 * np.sin(a)])], 0.014, 5 if n == 1 else 3, "rim", tampas=False))
    k = 6 if n == 1 else 3
    for no, bl in f["blocos"]:
        b = dict(bl)
        s = bloco_corpo(m, b)
        out.append(s.enxuga(3 if n == 1 else 10))
    x = f.get("garfo_x", 0.092)
    for s in (-1, 1):
        out.append(cano([m.coluna(0.12, x * s, m.avanco), m.coluna(-m.curso, x * s, m.avanco)], 0.02, k, "satin", tampas=False))
        G = [A(p, float) * A([s, 1, 1]) for p in f["guidao"]]
        out.append(cano(G if n == 1 else [G[0], G[-1]], 0.013, k if n == 1 else 3, "plastic"))
        if n == 1:
            out.append(bloco(A(f["espelho"]) * A([s, 1, 1]), (0.13, 0.085, 0.03), 0.01, "plastic", 1))
    c = A(f.get("motor_pos", (0, 0.36, -0.02)), float)
    if f.get("motor") not in ("cvt", "nenhum"):
        out.append(bloco(c + A([0, 0.05, 0]), (0.24, 0.3, 0.36), 0.05 if n == 1 else 0, "engine", 1))
    out.append(cano([A(f.get("pivo_balanca", (0, 0.36, 0.2)), float) + A([0.06, 0, 0]), m.T + A([0.07, 0, 0])], 0.03, k, "frame"))
    if f.get("escape"):
        a, b = (A(p, float) for p in f["escape"]["silencioso"])
        out.append(cano([a, b], f["escape"].get("rs", 0.048), 8 if n == 1 else 5, f["escape"].get("mat", "satin")))
    P = A(f["farol"][1], float)
    t = f["farol"][2]
    w, h = (t * 2, t * 2) if not isinstance(t, list) else (max(abs(p[0]) for p in t) * 2, max(p[1] for p in t) - min(p[1] for p in t))
    out.append(placa("lens", P + A([0, 0, -0.03]), w, h, giro(0, PI, 0)))
    if n == 1:
        out.append(bloco(P + A([0, 0, 0.03]), (w + 0.03, h + 0.03, 0.1), 0.03, f.get("farol_mat", "paint"), 1))
        for q, no in ((f.get("setas_f"), -1), (f.get("setas_t"), 1)):
            if q:
                for s, tag in ((-1, "l"), (1, "r")):
                    out.append(placa("lens_turn_" + tag, A(q[0]) + A([(q[1] + 0.022) * s, 0, 0.03 * no]), 0.065, 0.035, giro(0, PI if no < 0 else 0, 0)))
    lc, (lw, lh) = A(f["lanterna"][0], float), f["lanterna"][1]
    out.append(placa("lens_stop", lc + A([0, 0, 0.026]), lw, lh))
    if n == 1:
        out.append(placa(f"plate{m.s['plate']}", A(f["placa"], float) + A([0, 0, 0.01]), 0.19, 0.075, giro(-0.25, 0, 0)))
    for bl in (f.get("pl_frente", (-62, 62)),):
        if n == 1:
            out.append(_paralama(m, m.F, m.rf, m.wf, bl, f.get("pl_mat", "paint"), f.get("pl_alto", 0.0)).enxuga(6))
    mod.poe("body", out)
    mod.extra["body"] = marcador_rodas(m.s["axles"])
    return mod
