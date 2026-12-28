"""Por dentro: tudo o que o motorista vê a um braço de distância e pode mexer.
Cada comando é uma peça própria com o pivô na articulação (contrato de src/cabin).
As funções servem a carro, caminhão e ônibus; `carro()` monta a cabine dos carros."""
import numpy as np

from campo import A, Plano, caixa, capsula, contorno, elipse, em, giro, juntos, soma
from solido import barra, bloco, cano, curva3, forma, junta, placa, quads, torno

PI = np.pi


def _ret(w, h, r):
    return contorno([(-w / 2, -h / 2, r), (w / 2, -h / 2, r), (w / 2, h / 2, r), (-w / 2, h / 2, r)], 15)


# --- comandos ---------------------------------------------------------------------------

def volante(mod, pos, incl, R=0.184, r=0.0165, raios="3", couro="leather"):
    """Aro grosso com costura, miolo com a buzina e raios. Gira no Z local."""
    M = giro(-incl, 0, 0)
    a = np.linspace(0, 2 * PI, 57)[:-1]
    grosso = r * (1 + 0.16 * np.exp(-((np.abs(((a / PI) % 2) - 1) - np.where(np.sin(a) > -2, 0.8, 0)) / 0.09) ** 2))
    aro = cano(np.stack([R * np.cos(a), R * np.sin(a), 0 * a], 1), grosso, 12, couro, fechado=True, cima=(0, 0, 1))
    pcs = [aro]
    ri = R - r * 0.98
    for k in np.linspace(0, 2 * PI, 61)[:-1]:                                # costura na face interna do aro
        p = A([ri * np.cos(k), ri * np.sin(k), 0.0035])
        d = A([-np.sin(k), np.cos(k), 0.5]) * 0.0036
        pcs.append(cano([p - d, p + d], 0.0009, 3, "stitch", tampas=False))
    miolo = lambda P: juntos(soma(elipse((0, -0.006, -0.02), (0.088, 0.062, 0.04))(P), caixa((0, -0.03, -0.022), (0.05, 0.045, 0.03), 0.025)(P), 0.03), P[:, 2] - 0.016 + (P[:, 0] ** 2 + P[:, 1] ** 2) * 1.2, 0.012)
    pcs.append(forma(miolo, (-0.045, 0.045, -0.045, 0.03, -0.04, -0.01), (14, 12, 5), "dash", alcance=0.2, inclina=3))
    pcs.append(torno([(0.021, 0.0155), (0.0225, 0.0165), (0.024, 0.0155), (0.0225, 0.0135), (0.021, 0.0155)], 28, "satin", "z").move((0, 0.004, 0)))
    pcs.append(cano([(-0.0075, 0.0, 0.0158), (0.0, 0.012, 0.0162), (0.0075, 0.0, 0.0158)], 0.0014, 5, "satin"))
    braco = {"3": (0.0, PI, -PI / 2), "4": (0.06, PI - 0.06, -PI * 0.3, -PI * 0.7), "2": (0.0, PI)}[raios]
    for k in braco:
        d = A([np.cos(k), np.sin(k), 0])
        lado = A([-np.sin(k), np.cos(k), 0])
        larg = 0.026 if abs(d[1]) < 0.5 else 0.017
        c0, c1 = d * 0.055 + A([0, -0.008, -0.022]), d * (R - 0.004) + A([0, -0.004 if abs(d[1]) < 0.5 else 0, -0.004])
        pcs.append(cano([c0, (c0 + c1) / 2 + A([0, 0, -0.004]), c1], [larg * 1.1, larg * 0.8, larg * 0.62], 12, "dash", chato=0.36, cima=(0, 0, 1) if abs(d[1]) < 0.5 else (0, 0, 1)))
        if abs(d[1]) < 0.5:                                                  # botões e friso do raio
            m = d * 0.108 + A([0, 0.0, -0.004])
            pcs.append(bloco(m, (0.056, 0.032, 0.012), 0.005, "piano", 2))
            for i in (-1, 1):
                pcs.append(bloco(m + d * 0.012 * i + A([0, 0, 0.006]), (0.014, 0.014, 0.004), 0.0015, "soft", 1))
                pcs.append(bloco(m + d * 0.012 * i + A([0, 0, 0.0082]), (0.006, 0.0016, 0.0006), 0, "white"))
        else:
            pcs.append(bloco((c0 + c1) / 2 + A([0, -0.018, 0.0045]), (0.014, 0.05, 0.004), 0.0018, "satin", 1))
    mod.poe("wheel", junta(pcs).move(pos, M), pos, M)
    return M


def coluna(mod, pos, M, fundo=0.24, larg=0.1):
    """Capa da coluna de direção, atrás do volante."""
    q = _ret(larg, 0.092, 0.03)
    s = barra(q, "z", -fundo, -0.048, "dash").move(A(pos) + M @ A([0, -0.012, 0]), M)
    mod.poe("cabin", [s, torno([(0.047, -0.03), (0.05, -0.036), (0.05, -0.05), (0.03, -0.05), (0.03, -0.03), (0.047, -0.03)], 24, "piano", "z").move(pos, M)])


def alavancas(mod, pos, M, dx=0.045, comp=0.165):
    """Seta e farol à esquerda, limpador à direita."""
    pos = A(pos, float)
    for nome, s in (("stalk_l", -1), ("stalk_r", 1)):
        piv = pos + M @ A([dx * s, 0.004, -0.074])
        cam = lambda x, y, z: piv + M @ A([x * s, y, z])
        haste = cano([cam(0, 0, 0), cam(0.05, 0.006, 0.004), cam(comp * 0.62, 0.012, 0.012)], [0.0075, 0.007, 0.0085], 10, "plastic", chato=0.8)
        punho = cano([cam(comp * 0.58, 0.0115, 0.011), cam(comp * 0.64, 0.0125, 0.012), cam(comp * 0.97, 0.018, 0.02), cam(comp, 0.0185, 0.0205)], [0.0095, 0.0115, 0.0118, 0.008], 12, "dash", chato=0.8)
        anel = cano([cam(comp * 0.72, 0.0137, 0.014), cam(comp * 0.75, 0.0142, 0.0147)], 0.0128, 12, "satin", chato=0.8)
        ic = placa("icon_lamp_knob" if s < 0 else "icon_defog", cam(comp * 0.87, 0.0162, 0.0277), 0.014, 0.014, M @ giro(-0.1, 0.0, 0))
        mod.poe(nome, [haste, punho, anel, ic], piv, M)


def chave(mod, pos, M, botao=False):
    """Chave na ignição (gira no Z local) ou botão de partida."""
    if botao:
        mod.poe("start_button", [torno([(0, 0.006), (0.0165, 0.006), (0.0185, 0.003), (0.0185, -0.01), (0, -0.01)], 28, "piano", "z").move(pos, M), placa("icon_start", A(pos) + M @ A([0, 0, 0.0064]), 0.033, 0.033, M, disco=24)], pos, M)
        mod.poe("cabin", torno([(0.0195, 0.003), (0.0215, 0.005), (0.024, 0.002), (0.024, -0.012), (0.0195, -0.012), (0.0195, 0.003)], 28, "satin", "z").move(pos, M))
        return
    mod.poe("cabin", torno([(0, -0.002), (0.0125, -0.002), (0.0135, 0.001), (0.0165, 0.002), (0.0185, -0.002), (0.0185, -0.03), (0, -0.03)], 24, "satin", "z").move(pos, M))
    cab = barra(contorno([(-0.013, 0.018, 0.008), (0.013, 0.018, 0.008), (0.0115, 0.05, 0.01), (-0.0115, 0.05, 0.01)], 15), "x", -0.0045, 0.0045, "dash")
    cab = cab.move((0, 0, 0), giro(0, 0, 0))
    # o cabo da chave: lâmina em Z, cabeça chata em pé
    cabeca = barra(contorno([(0.018, -0.013, 0.008), (0.05, -0.0115, 0.011), (0.05, 0.0115, 0.011), (0.018, 0.013, 0.008)], 15), "x", -0.0045, 0.0045, "plastic")
    pcs = [bloco((0, 0, 0.006), (0.002, 0.008, 0.03), 0, "chrome"), cabeca, bloco((0.0046, 0, 0.034), (0.0014, 0.012, 0.014), 0.0005, "satin", 1), bloco((-0.0046, 0, 0.034), (0.0014, 0.012, 0.014), 0.0005, "satin", 1),
           torno([(0.0075, 0.0), (0.0085, 0.0012), (0.0095, 0.0), (0.0085, -0.0012), (0.0075, 0.0)], 14, "chrome", "x").move((0, -0.007, 0.052)),
           cano(curva3([(0, -0.014, 0.053), (0.002, -0.03, 0.05), (0.0, -0.045, 0.047)], 3), 0.0012, 4, "chrome"), bloco((0, -0.062, 0.046), (0.004, 0.036, 0.02), 0.002, "red", 1)]
    mod.poe("key", junta(pcs).move(pos, M), pos, M)


def pedais(mod, x, piso, z, embreagem=True, alto=0.4, larg=1.0):
    """Pedais pendurados: pivô em cima, sapata de borracha estriada."""
    def um(nome, cx, w, h, y0, incl):
        piv = A([cx, piso + alto, z - 0.06])
        s0 = A([cx, piso + y0, z])
        n = giro(incl, 0, 0)
        pcs = [torno([(0, 0.016), (0.012, 0.016), (0.012, -0.016), (0, -0.016)], 10, "iron").move(piv),
               cano(curva3([piv, piv + A([0, -alto * 0.4, 0.02]), s0 + n @ A([0, 0, -0.012])], 5), 0.0095, 8, "iron", chato=0.6),
               bloco(s0, (w, h, 0.012), 0.005, "satin" if nome == "x" else "iron", 1, n), bloco(s0 + n @ A([0, 0, 0.008]), (w - 0.008, h - 0.008, 0.008), 0.003, "rubber", 1, n)]
        for i in np.linspace(-0.36, 0.36, 5):
            pcs.append(bloco(s0 + n @ A([0, h * i, 0.0125]), (w - 0.016, 0.005, 0.003), 0, "plastic", 0, n))
        mod.poe(nome, pcs, piv)
    if embreagem:
        um("pedal_clutch", x - 0.13 * larg, 0.062, 0.062, 0.17, -0.55)
    um("pedal_brake", x - (0.005 if embreagem else 0.03) * larg, 0.07 if embreagem else 0.11, 0.062, 0.175, -0.55)
    um("pedal_throttle", x + 0.115 * larg, 0.048, 0.13, 0.13, -0.5)
    mod.poe("cabin", bloco((x - 0.235 * larg, piso + 0.09, z + 0.0), (0.075, 0.2, 0.02), 0.006, "rubber", 1, giro(-0.6, 0, 0)))


def cambio(mod, piv, alt=0.17, tipo="gear5", estilo="pomo", M=None):
    """Alavanca com coifa pregueada e pomo com o desenho das marchas."""
    piv = A(piv, float)
    pcs = []
    n = 7
    prof = [(0.0, 0.0)]
    for i in range(n):
        t = i / (n - 1)
        rr = 0.052 * (1 - t) ** 0.8 + 0.011
        prof += [(rr + 0.003, alt * 0.08 + alt * 0.42 * t), (rr - 0.002, alt * 0.08 + alt * 0.42 * (t + 0.5 / n))]
    prof = [(0.056, 0.0)] + prof[1:] + [(0, prof[-1][1] + 0.003)]
    pcs.append(torno([(0, 0.0)] + prof, 20, "leather", "y", suave=20))
    pcs.append(cano([(0, alt * 0.4, 0), (0, alt * 0.86, 0)], 0.0055, 10, "chrome"))
    if estilo == "pomo":
        pcs.append(forma(soma3(elipse((0, alt, 0), (0.0245, 0.026, 0.026)), capsula((0, alt - 0.03, 0), (0, alt - 0.005, 0), 0.013, 0.02), 0.012), (-0.01, 0.01, alt - 0.03, alt + 0.01, -0.01, 0.01), (10, 12, 10), "leather", alcance=0.1, inclina=1.5))
        pcs.append(torno([(0, 0.0015), (0.0165, 0.0008), (0.018, -0.002), (0, -0.002)], 22, "satin", "y").move((0, alt + 0.0245, 0.003), giro(0.22, 0, 0)))
        pcs.append(placa(tipo, A([0, alt + 0.0265, 0.0035]), 0.024, 0.024, giro(-PI / 2 + 0.22, 0, 0), inclui=0.98))
    else:                                                                    # automático: punho com botão
        pcs.append(forma(lambda P: soma(caixa((0, alt - 0.01, 0), (0.021, 0.036, 0.026), 0.016)(P), elipse((0, alt + 0.016, 0.004), (0.024, 0.02, 0.034))(P), 0.02), (-0.008, 0.008, alt - 0.03, alt + 0.012, -0.012, 0.012), (10, 12, 10), "leather", alcance=0.1, inclina=1.5))
        pcs.append(bloco((-0.0225, alt + 0.008, -0.006), (0.006, 0.016, 0.02), 0.0025, "satin", 1))
        pcs.append(bloco((0, alt - 0.044, 0), (0.026, 0.012, 0.03), 0.005, "satin", 1))
    mod.poe("shifter", junta(pcs).move(piv, M), piv, M)
    return piv


def soma3(a, b, k):
    return lambda P: soma(a(P), b(P), k)


def freio_mao(mod, piv, comp=0.25):
    """Alavanca com punho e botão na ponta: gira no X e sobe quando puxada."""
    piv = A(piv, float)
    d = A([0, np.sin(0.1), -np.cos(0.1)])
    p = lambda t, y=0.0: piv + d * comp * t + A([0, y, 0])
    pcs = [cano([p(0), p(0.45)], [0.016, 0.0125], 10, "plastic", chato=0.7), cano([p(0.38), p(0.42), p(0.7, 0.003), p(0.93), p(0.95)], [0.012, 0.0165, 0.0175, 0.0155, 0.011], 14, "leather"),
           cano([p(0.94), p(1.0)], 0.0075, 12, "satin"), cano([p(0.415), p(0.43)], 0.0172, 14, "satin")]
    for t in np.linspace(0.48, 0.9, 16):
        pcs.append(bloco(p(t) + A([0, -0.0172, 0]), (0.003, 0.001, 0.004), 0, "stitch"))
    mod.poe("handbrake", pcs, piv)
    mod.poe("cabin", [bloco(piv + A([0, -0.02, -0.03]), (0.05, 0.045, 0.13), 0.014, "dash", 2), bloco(piv + A([0, 0.0025, -0.035]), (0.03, 0.004, 0.1), 0.001, "rubber", 1)])


def valvula(mod, pos, M):
    """Freio de estacionamento dos pesados: alavanca curta numa caixa no painel."""
    pos = A(pos, float)
    L = lambda x, y, z: pos + M @ A([x, y, z])
    mod.poe("cabin", [bloco(pos, (0.07, 0.075, 0.03), 0.008, "piano", 1, M), placa("icon_brake", L(0, 0.026, 0.0153), 0.014, 0.014, M)])
    piv = L(0, -0.006, 0.014)
    mod.poe("handbrake", [cano([piv, piv + M @ A([0, 0.004, 0.035])], 0.006, 8, "chrome"), forma(elipse(piv + M @ A([0, 0.006, 0.047]), (0.017, 0.017, 0.02)), (piv[0] - 0.005, piv[0] + 0.005, piv[1] - 0.002, piv[1] + 0.012, piv[2] + 0.042, piv[2] + 0.05), (6, 6, 6), "red", alcance=0.1, inclina=1.5)], piv)


def difusor(centro, w, h, M, laminas=5, peca=None):
    """Saída de ar: moldura, lâminas e a rodinha."""
    c = A(centro, float)
    L = lambda x, y, z: c + M @ A([x, y, z])
    moldura = barra(_ret(w + 0.014, h + 0.014, 0.012), "z", -0.02, 0.005, "insert").menos(barra(_ret(w, h, 0.007), "z", -0.012, 0.1, "piano")).move(c, M)
    pcs = [bloco(L(0, h * (i / laminas - 0.5 + 0.5 / laminas), -0.004), (w - 0.002, 0.0022, 0.016), 0, "plastic", 0, M @ giro(0.35, 0, 0)) for i in range(laminas)]
    pcs += [bloco(L(w * x, 0, -0.0085), (0.002, h - 0.002, 0.006), 0, "plastic", 0, M) for x in (-0.3, -0.1, 0.1, 0.3)]
    pcs.append(bloco(L(0, 0, 0.004), (0.02, 0.011, 0.008), 0.003, "satin", 1, M))
    return moldura, junta(pcs)


def botao(mod, nome, icone, pos, M, w=0.026, h=0.02):
    pos = A(pos, float)
    mod.poe(nome, [bloco(pos, (w, h, 0.009), 0.0028, "red" if icone == "icon_hazard" else "soft", 2, M), placa(icone, pos + M @ A([0, 0, 0.0047]), min(w, h) * 0.84, min(w, h) * 0.84, M)], pos, M)
    mod.poe("cabin", barra(_ret(w + 0.005, h + 0.005, 0.004), "z", -0.012, 0.0005, "piano").move(pos, M))


# --- mostradores ----------------------------------------------------------------------------

def quadro(mod, c, M, dial, giros, vel, w=0.34, h=0.14, lcd="lcd", luzes=True, extra=(), peca="cabin"):
    """Painel de instrumentos: dois mostradores, combustível, hodômetro e luzes-espia."""
    c = A(c, float)
    L = lambda x, y, z=0.0: c + M @ A([x, y, z])
    dx = w * 0.275
    out = [placa("=piano", L(0, 0, -0.001), w, h, M)]
    for nome, x, ag in ((giros, -dx, "needle_rpm"), (vel, dx, "needle_speed")):
        if nome is None:
            continue
        out.append(placa(nome, L(x, 0, 0.0008), dial, dial, M, disco=40, inclui=0.985))
        out.append(torno([(dial / 2 - 0.001, 0.0), (dial / 2, 0.006), (dial / 2 + 0.003, 0.007), (dial / 2 + 0.0045, 0.0), (dial / 2 - 0.001, 0.0)], 44, "satin", "z").move(L(x, 0), M))
        ponta = dial * 0.4
        q = [(-0.012, -0.0018), (0, -0.0022), (ponta, -0.0006), (ponta, 0.0006), (0, 0.0022), (-0.012, 0.0018)]
        ag_m = [barra(q, "z", 0.0035, 0.0052, "needle"), torno([(0, 0.0085), (0.0062, 0.0078), (0.0072, 0.005), (0.0072, 0.002), (0, 0.002)], 18, "piano", "z")]
        mod.poe(ag, junta(ag_m).move(L(x, 0), M), L(x, 0), M)
    if lcd:
        out.append(placa("fuel", L(0, h * 0.1, 0.0008), h * 0.3, h * 0.3, M, disco=24, inclui=0.97))
        out.append(placa(lcd, L(0, -h * 0.16, 0.0008), h * 0.36, h * 0.2, M))
    if luzes:
        k = h * 0.092
        for i, n in enumerate(("left", "high", "low", "right")):
            out.append(placa("icon_" + n, L((i - 1.5) * k * 1.35, h * 0.35, 0.001), k * 1.05, k * 1.05, M))
        for i, n in enumerate(("belt", "brake", "engine", "battery", "oil", "fuel")):
            out.append(placa("icon_" + n, L((i - 2.5) * k * 1.1, -h * 0.36, 0.001), k, k, M))
    mod.poe(peca, out)


# --- bancos e forros ---------------------------------------------------------------------------

def banco(mod, x, piso, assento, z, movel=False, larg=0.5, alto=0.6, tecido=("cloth", "cloth2"), peca="cabin", reto=0.0, base=True):
    """Assento, encosto e apoio de cabeça, com vivos de costura. (x, z) = quadril."""
    a, b = tecido
    pa, pb = (x, piso, z), (x, assento - 0.03, z + 0.17)
    incl = 0.36 - reto

    def fa(P):
        q = P - A([x, assento - 0.075, z - 0.09])
        meio = caixa((0, 0, 0), (larg / 2 - 0.035, 0.068, 0.27), 0.05)(q + A([0, 1, 0]) * (0.16 * (q[:, 2:3] * 0.45 + 0.0)))
        ab = np.minimum(capsula((-larg / 2 + 0.055, 0.025, -0.2), (-larg / 2 + 0.05, 0.035, 0.2), 0.05)(q), capsula((larg / 2 - 0.055, 0.025, -0.2), (larg / 2 - 0.05, 0.035, 0.2), 0.05)(q))
        return soma(meio, ab, 0.045)
    ass = forma(fa, (x - larg / 2 + 0.08, x + larg / 2 - 0.08, assento - 0.1, assento - 0.065, z - 0.3, z + 0.11), (12, 5, 12), a, alcance=0.4, inclina=3)
    ass.pinta_onde(lambda c, g: (np.abs(c[:, 0] - x) < larg * 0.27) & (g[:, 1] > 0.5) & (c[:, 2] > z - 0.29), b)
    Me = giro(incl, 0, 0)

    def fe(P):
        q = (P - A(pb)) @ Me
        t = np.clip(q[:, 1] / alto, 0, 1)
        w = larg / 2 - 0.03 - 0.05 * t ** 2
        g = q.copy()
        g[:, 0] = q[:, 0] / w * (larg / 2 - 0.03)
        meio = caixa((0, alto / 2, 0.0), (larg / 2 - 0.03, alto / 2, 0.055), 0.045)(g)
        ab = np.minimum(capsula((-larg / 2 + 0.05, 0.1, -0.035), (-larg / 2 + 0.085, alto * 0.72, -0.03), 0.047, 0.036)(q), capsula((larg / 2 - 0.05, 0.1, -0.035), (larg / 2 - 0.085, alto * 0.72, -0.03), 0.047, 0.036)(q))
        lomb = elipse((0, alto * 0.3, -0.045), (larg * 0.3, 0.12, 0.03))(q)
        return soma(soma(meio, ab, 0.04), lomb, 0.04)
    N = 14
    enc = forma(lambda P: fe(P @ Me.T + A(pb)), (-larg / 2 + 0.09, larg / 2 - 0.09, 0.06, alto - 0.06, -0.01, 0.01), (12, N, 5), a, alcance=0.4, inclina=3).move(pb, Me)
    lc = lambda c: (c - A(pb)) @ Me
    enc.pinta_onde(lambda c, g: (np.abs(lc(c)[:, 0]) < larg * 0.25) & ((g @ Me)[:, 2] < -0.5) & (lc(c)[:, 1] < alto * 0.86), b)
    # vivos: costura que segue a superfície
    def vivo(f, ini, dirs, k=10):
        out = []
        for i in range(k):
            o, d = ini(i / (k - 1)), dirs
            t = np.linspace(0, 0.3, 160)
            v = f(o + d * t[:, None])
            j = int(np.argmax(v > 0))
            out.append(o + d * (t[j] - 0.0004))
        return cano(out, 0.0022, 5, "stitch")
    for s in (-1, 1):
        ass = junta([ass, vivo(fa, lambda t: A([x + s * larg * 0.27, assento - 0.08, z - 0.3 + 0.36 * t]), A([0, 1.0, 0]))])
        enc = junta([enc, vivo(fe, lambda t: A(pb) + Me @ A([s * larg * 0.25, 0.08 + (alto - 0.16) * t, 0]), Me @ A([0, 0, -1.0]))])
    cab = forma(soma3(caixa((0, alto + 0.115, -0.015), (0.125, 0.085, 0.045), 0.042), elipse((0, alto + 0.11, -0.035), (0.1, 0.065, 0.04)), 0.02), (-0.07, 0.07, alto + 0.08, alto + 0.15, -0.02, -0.005), (9, 7, 5), a, alcance=0.25, inclina=3)
    pinos = [cano([(s * 0.055, alto - 0.04, 0), (s * 0.055, alto + 0.06, -0.01)], 0.006, 8, "chrome") for s in (-1, 1)]
    enc = junta([enc] + [k.move(pb, Me) for k in [cab] + pinos])
    pe = []
    if base:
        for s in (-1, 1):
            pe.append(bloco((x + s * (larg / 2 - 0.07), piso + 0.02, z - 0.08), (0.04, 0.03, 0.56), 0.004, "iron", 1))
            pe.append(bloco((x + s * (larg / 2 - 0.045), (piso + assento) / 2 - 0.03, z - 0.02), (0.02, max(assento - piso - 0.16, 0.05), 0.4), 0.008, "plastic", 1))
        pe.append(cano([(x - 0.16, piso + 0.07, z - 0.36), (x + 0.16, piso + 0.07, z - 0.36)], 0.008, 6, "iron"))
        pe.append(torno([(0, 0.012), (0.03, 0.012), (0.034, 0.006), (0.034, 0), (0, 0)], 20, "plastic").move((x - np.sign(x + 1e-6) * -(larg / 2 - 0.02), assento - 0.06, z + 0.14)))
    if movel:
        mod.poe("driver_seat", [ass] + pe, pa)
        mod.poe("seat_back", enc, pb)
    else:
        mod.poe(peca, [ass, enc] + pe)


def fecho(mod, p):
    """Haste do fecho do cinto (a caixa vermelha é desenhada pelo jogo)."""
    p = A(p, float)
    mod.poe("cabin", cano([p + A([0, -0.05, 0]), p + A([0.004, -0.16, 0.03])], 0.009, 6, "belt", chato=0.5))


def argola(mod, p, lado):
    """Passador do cinto na coluna, na altura do ombro."""
    p = A(p, float)
    mod.poe("cabin", [bloco(p + A([0.004 * lado, 0.0, 0]), (0.014, 0.12, 0.05), 0.006, "dash2", 1), cano(curva3([p + A([-0.012 * lado, -0.02, -0.03]), p + A([-0.018 * lado, -0.028, 0]), p + A([-0.012 * lado, -0.02, 0.03]), p + A([-0.012 * lado, 0.012, 0])], 4, True), 0.0045, 6, "plastic", fechado=True)])


def quebra_sol(mod, nome, piv, w=0.38, h=0.15, incl=0.12, mat="liner"):
    """Dobrado contra o teto; gira no X para baixo a partir do quadro do para-brisa."""
    piv = A(piv, float)
    M = giro(incl, 0, 0)
    pcs = [bloco(piv + M @ A([0, -0.004, h / 2 + 0.006]), (w, 0.02, h), 0.0095, mat, 2, M), cano([piv + A([-w / 2 + 0.01, 0, 0]), piv + A([w / 2 + 0.03, 0, 0])], 0.0055, 8, "plastic"),
           bloco(piv + M @ A([0, 0.0065, h / 2]), (0.15, 0.002, 0.07), 0.0008, "piano", 1, M)]
    mod.poe(nome, pcs, piv)


# --- cabine do carro -----------------------------------------------------------------------------

def carro(c, mod):
    f, s = c.f, c.s
    ex, ey, ez = s["eye"]
    k = f.get("cabine", {})
    pesado = k.get("pesado", False)
    X0 = k.get("centro", 0.0)                                                 # eixo do console: nos pesados vem para perto do motorista
    xm = k.get("painel_ate", 9.0)                                             # no ônibus o painel acaba antes da porta
    E = A([ex, ey, ez])
    piso = f["vao"][2]
    vao = lambda p, d: c.raio_ate(p, d, c.vao_f, 2.0)
    V = E + A(k.get("volante", (0, -0.335, -0.47)))
    incl = k.get("incl", 0.42)
    M = volante(mod, V, incl, R=k.get("raio", 0.184), raios=k.get("raios", "3"))
    coluna(mod, V, M)
    alavancas(mod, V, M)
    # --- painel: um campo só, com a capelinha do quadro emendada
    Q = E + A(k.get("quadro", (0, -0.362, -0.72)))
    qt = np.arctan2(-(Q[1] - ey), -(Q[2] - ez)) * 0.8                         # encara o olho
    Mq = giro(-qt, 0, 0)
    topo, borda = f["cinto"] - 0.03, k.get("borda", ez - 0.63)                # altura do tampo e borda perto do motorista
    zv = vao((0, f["cinto"] + 0.02, ez - 0.4), (0, 0, -1))[2]
    perfil = contorno([(zv - 0.25, topo - 0.45), (borda - 0.1, topo - 0.45, 0.03), (borda - 0.045, topo - 0.33, 0.05), (borda - 0.005, topo - 0.15, 0.04), (borda + 0.0, topo - 0.075, 0.025), (borda - 0.05, topo - 0.012, 0.05, 0.004), (zv - 0.25, topo + 0.012)], 8)
    lado = Plano(perfil)
    W = c.W - 0.05
    hood = caixa((0, 0.025, -0.06), (0.196, 0.088, 0.105), 0.05)
    console = caixa((X0, topo - 0.2, borda - 0.05), (0.135, 0.19, 0.085), 0.03)

    def fp(P):
        base = juntos(lado(P[:, 2] + 0.05 * (P[:, 0] / W) ** 2, P[:, 1] + 0.02 * (P[:, 0] / W) ** 2), np.abs(P[:, 0]) - W, 0.03)
        base = juntos(base, P[:, 0] - xm, 0.04) if xm < 9 else base
        base = soma(base, em(hood, Q, Mq)(P), 0.05)
        return soma(base, console(P), 0.03)
    xd = min(W - 0.05, xm - 0.05)
    gx = np.concatenate([np.linspace(-1, (ex - 0.24) / (W - 0.05), 4)[:-1], np.linspace((ex - 0.24) / (W - 0.05), (ex + 0.24) / (W - 0.05), 13)[:-1], np.linspace((ex + 0.24) / (W - 0.05), 1, 12)])
    if xm < 9:
        gx = 20
    corpo = forma(fp, (-W + 0.05, xd, topo - 0.38, topo - 0.09, zv - 0.1, borda - 0.13), (gx, 12, 8), "dash", alcance=0.6, inclina=3)
    corpo.pinta_onde(lambda p, g: (p[:, 1] < topo - 0.09) & (p[:, 1] > topo - 0.45) & (g[:, 2] > 0.3) & (np.abs(p[:, 0] - X0) > 0.15), "soft")
    corpo = corpo.menos(barra(_ret(0.34, 0.142, 0.05), "z", 0.0, 0.5, "piano").move(Q, Mq))
    quadro(mod, Q + Mq @ A([0, 0, 0.002]), Mq, 0.122, k.get("giros", "rpm_car"), k.get("vel", "speed_car"))
    # --- frisos, porta-luvas, difusores e console central
    face = lambda x, y: c.raio_ate((x, y, zv), (0, 0, 1), fp, 0.9)
    yd = topo - 0.105
    Mv = giro(-0.12, 0, 0)
    for x in (-W + 0.105, X0 - 0.068, X0 + 0.068, W - 0.105):
        if x > xm - 0.07 or (abs(x - X0) > 0.1 and abs(abs(x) - abs(ex)) < 0.12):
            continue
        p = face(x, yd)
        w = 0.105 if abs(x - X0) < 0.1 else 0.115
        corpo = corpo.menos(barra(_ret(w + 0.004, 0.056, 0.009), "z", -0.03, 0.2, "void").move(p, Mv))
        mold, lam = difusor(p + A([0, 0, 0.0015]), w, 0.052, Mv)
        mod.poe("vent_c" if x == X0 - 0.068 else "cabin", [mold, lam], p if x == X0 - 0.068 else (0, 0, 0), Mv if x == X0 - 0.068 else None)
    if xm > 1:
        xl = k.get("luvas", 0.42)
        luva = barra(_ret(0.36, 0.17, 0.025), "z", -0.2, 0.2).move((xl, topo - 0.265, borda - 0.05))
        porta_l, corpo = c.fura(corpo, luva, "void")
        porta_l = porta_l.sem("_tampa").so("dash", "soft")
        eixo_l = A([xl, topo - 0.265, 0])
        porta_l.v = (porta_l.v - eixo_l) * A([0.982, 0.965, 1]) + eixo_l
        mod.poe("cabin", [porta_l, bloco(face(xl, topo - 0.2) + A([0, 0, 0.004]), (0.085, 0.018, 0.014), 0.005, "satin", 2)])
    # friso acetinado de ponta a ponta e linha de costura no tampo
    for y, mat, r, chato in ((topo - 0.155, "insert", 0.0055, 0.8),):
        xs = np.linspace(X0 + 0.17, W - 0.06, 12)
        if xm > 1:
            mod.poe("cabin", cano([face(x, y) for x in xs], r, 6, mat, chato=chato))
        if k.get("friso_esq", True):
            mod.poe("cabin", cano([face(x, y) for x in np.linspace(-W + 0.06, ex - 0.2, 5)], r, 6, mat, chato=chato))
    tampo = lambda x, z: c.raio_ate((x, topo - 0.2, z), (0, 1, 0), fp, 0.5)
    mod.poe("cabin", cano([tampo(x, borda - 0.075) for x in np.linspace(max(ex + 0.3, 0.02) if xm > 1 else ex + 0.24, xd, 14)], 0.0016, 4, "stitch"))
    mod.poe("cabin", [bloco(tampo(x, zv + 0.12) + A([0, 0.001, 0]), (0.3, 0.004, 0.035), 0.0015, "piano", 1) for x in ((-0.36, 0.36) if xm > 1 else (ex,))])     # saída do desembaçador
    ar = c.ar.copia()
    mod.poe("cabin", corpo.comum(ar.pinta("_tampa")).sem("_tampa"))
    Mc = giro(-0.1, 0, 0)
    cen = lambda x, y, d=0.0: A([X0 + x, topo - y, face(X0 + x, topo - y)[2] + d])
    tela = k.get("tela", "radio")
    ht = 0.1 if tela == "radio" else 0.125
    mod.poe("cabin", [bloco(cen(0, 0.205, 0.0), (0.225, ht + 0.012, 0.014), 0.006, "piano", 2, Mc), placa(tela, cen(0, 0.205, 0.0) + Mc @ A([0, 0, 0.0076]), 0.21, ht, Mc)])
    y2 = 0.205 + ht / 2 + 0.036
    botao(mod, "hazard", "icon_hazard", cen(0.0, y2 - 0.012, 0.004), Mc, 0.032, 0.022)
    botao(mod, "defog", "icon_defog", cen(0.05, y2 - 0.012, 0.004), Mc)
    mod.poe("cabin", placa("switches", cen(-0.062, y2 - 0.012, 0.004), 0.07, 0.018, Mc))
    yk = y2 + 0.04
    mod.poe("cabin", [bloco(cen(0, yk, 0.0), (0.225, 0.066, 0.012), 0.005, "piano", 2, Mc), placa("climate", cen(0, yk, 0.0) + Mc @ A([0, 0, 0.0065]), 0.21, 0.06, Mc)])
    for i in (-1, 0, 1):
        mod.poe("cabin", [torno([(0, 0.02), (0.0165, 0.0195), (0.0185, 0.016), (0.0195, 0), (0, 0)], 24, "soft", "z").move(cen(i * 0.07, yk - 0.004, 0) + Mc @ A([0, 0, 0.006]), Mc), bloco(cen(i * 0.07, yk - 0.004, 0) + Mc @ A([0, 0.009, 0.0262]), (0.0025, 0.012, 0.001), 0, "white", 0, Mc)])
    # --- console baixo, câmbio e freio de mão
    zs, zh = k.get("cambio_z", ez - 0.33), k.get("freio_z", ez + 0.06)
    yc = k.get("console_y", ey - 0.71)
    tun = contorno([(borda - 0.2, piso - 0.02), (ez + 0.42, piso - 0.02), (ez + 0.42, yc + 0.07, 0.04), (ez + 0.16, yc + 0.07, 0.05), (ez + 0.1, yc - 0.015, 0.04), (zs + 0.1, yc, 0.05), (zs - 0.1, yc + 0.015, 0.06), (borda - 0.12, yc + 0.09, 0.03), (borda - 0.2, yc + 0.1)], 10)
    tl = Plano(tun)
    fc = lambda P: juntos(tl(P[:, 2], P[:, 1]), np.abs(P[:, 0] - X0) - 0.088 + 0.06 * (P[:, 1] - piso), 0.022)
    cons = forma(fc, (X0 - 0.05, X0 + 0.05, piso + 0.03, yc - 0.05, borda - 0.13, ez + 0.36), (6, 6, 26), "dash", alcance=0.5, inclina=3)
    for zc_ in (ez - 0.115, ez - 0.205):                                     # porta-copos
        cons = cons.menos(torno([(0, -0.06), (0.036, -0.06), (0.039, 0.2), (0, 0.2)], 28, "plastic", "y").move((X0, yc - 0.005, zc_)))
    mod.poe("cabin", [cons, bloco((X0, yc + 0.072, ez + 0.29), (0.15, 0.04, 0.25), 0.018, "vinyl", 2)])
    auto = f.get("auto", False)
    mod.poe("cabin", bloco((X0, yc + 0.003, zs), (0.135, 0.012, 0.16), 0.005, "piano" if auto else "satin", 2))
    if auto:
        mod.poe("cabin", [placa("gearauto", (X0 - 0.045, yc + 0.0095, zs), 0.022, 0.1, giro(-PI / 2, 0, 0)), bloco((X0, yc + 0.0095, zs), (0.03, 0.002, 0.12), 0.0008, "void", 1)])
    cambio(mod, (X0, yc + 0.008, zs), k.get("alt_cambio", 0.17), "gear6" if k.get("marchas") == 6 else "gear5", "punho" if auto else "pomo")
    if pesado:
        valvula(mod, cen(-0.075, y2 + 0.105, 0.0), Mc)
    else:
        freio_mao(mod, (X0, yc + 0.03, zh + 0.05), 0.23)
    # chave: no painel, à direita da coluna, fora da sombra do aro
    pk = A([ex + 0.215, topo - 0.185, 0])
    pk[2] = face(pk[0], pk[1])[2] + 0.004
    chave(mod, pk, giro(-0.15, 0, 0), k.get("botao", False))
    mod.poe("cabin", [bloco(face(ex - 0.2, topo - 0.2) + A([0, 0, 0.002]), (0.075, 0.03, 0.008), 0.003, "piano", 1), placa("switches", face(ex - 0.2, topo - 0.2) + A([0, 0, 0.0065]), 0.068, 0.02, giro(0, 0, 0))])
    pedais(mod, ex, piso, k.get("pedal_z", ez - 0.86), not auto, larg=1.25 if pesado else 1.0)
    # --- bancos
    sy, sz = s["seats"][0][1], s["seats"][0][2]
    tec = k.get("tecido", ("cloth", "cloth2"))
    lb = k.get("banco", 0.49)
    banco(mod, ex, piso, sy + 0.02, sz, True, lb, tecido=tec)
    if len(s["seats"]) > 1:
        banco(mod, -ex, piso, sy + 0.02, sz, False, lb, tecido=tec)
    if len(s["seats"]) > 2:
        y2, z2 = s["seats"][2][1], s["seats"][2][2]
        W2 = c.W - 0.2
        inteiro = lambda P: soma(caixa((0, y2 - 0.07, z2 - 0.08), (W2, 0.085, 0.27), 0.06)(P), caixa((0, y2 - 0.11, z2 + 0.0), (W2, 0.06, 0.25), 0.05)(P), 0.03)
        mod.poe("cabin", forma(inteiro, (-W2 + 0.08, W2 - 0.08, y2 - 0.09, y2 - 0.06, z2 - 0.24, z2 + 0.1), (14, 5, 8), tec[0], inclina=3).pinta_onde(lambda p, g: (g[:, 1] > 0.6) & (np.abs(np.abs(p[:, 0]) - 0.34) < 0.17), tec[1]))
        Mr = giro(k.get("encosto_tras", 0.42), 0, 0)
        pr = A([0, y2 - 0.02, z2 + 0.17])
        enc = forma(caixa((0, 0.27, 0), (W2, 0.29, 0.06), 0.05), (-W2 + 0.07, W2 - 0.07, 0.06, 0.48, -0.008, 0.008), (14, 8, 4), tec[0], inclina=3).pinta_onde(lambda p, g: (g[:, 2] < -0.6) & (np.abs(np.abs(p[:, 0]) - 0.34) < 0.17), tec[1])
        cabs = [forma(caixa((x, 0.63, 0.0), (0.12, 0.065, 0.045), 0.04), (x - 0.07, x + 0.07, 0.61, 0.65, -0.005, 0.005), (6, 5, 4), tec[0], alcance=0.2, inclina=3) for x in (-0.38, 0.38)]
        mod.poe("cabin", junta([enc] + cabs).move(pr, Mr))
    # --- tapetes com frisos
    for x in (ex, -ex)[:len(s["seats"])]:
        zt = ez - 0.6
        mod.poe("cabin", [bloco((x, piso + 0.006, zt), (0.4, 0.012, 0.5), 0.004, "rubber", 1)] + [bloco((x, piso + 0.0135, zt + d), (0.33, 0.003, 0.012), 0, "plastic") for d in np.linspace(-0.2, 0.2, 9)])
    # --- teto: espelho interno, quebra-sóis, luz e alças
    from carro import carcaca
    if k.get("espelho", True):                                               # caminhão não tem: atrás só há parede
        pe = E + A(k.get("espelho", (-ex, 0.12, -0.45)))
        teto = vao((pe[0], ey, pe[2] - 0.0), (0, 1, 0))
        vidro = vao((pe[0], pe[1] + 0.03, pe[2]), (0, 0, -1))
        haste = [cano(curva3([vidro + A([0, 0.012, 0.004]), vidro + A([0, 0.004, 0.03]), pe + A([0, 0.012, -0.028])], 4), 0.0085, 8, "plastic"), bloco(vidro + A([0, 0.012, 0.004]), (0.035, 0.05, 0.012), 0.005, "plastic", 1, giro(0.7, 0, 0))]
        mod.poe("cabin", haste)
        carcaca(mod, "c", pe, (0.235, 0.062), E, "plastic", None, borda=0.007, fundo=0.03, cantos=0.024)
    zq = k.get("quebra_z", f["parabrisa_topo"] + 0.05)
    for nome, x in (("sun_visor_l", ex), ("cabin", -ex))[:len(s["seats"])]:
        t = vao((x, ey, zq), (0, 1, 0))
        quebra_sol(mod, nome, t + A([0, -0.024, 0.0]), 0.36, 0.15, k.get("quebra_incl", -0.06))
    t = vao((X0, ey, zq + 0.16), (0, 1, 0))
    mod.poe("cabin", [bloco(t + A([0, -0.008, 0]), (0.13, 0.022, 0.1), 0.008, "liner", 2), bloco(t + A([0, -0.0195, 0]), (0.07, 0.004, 0.04), 0.002, "white", 1)])
    for lado in (-1, 1):
        z = ez + 0.12
        p = vao(((c.W - 0.55) * lado, ey + 0.1, z), (lado, 0.62, 0))
        mod.poe("cabin", cano(curva3([p + A([0, -0.01, -0.1]), p + A([-0.03 * lado, -0.03, -0.075]), p + A([-0.03 * lado, -0.03, 0.075]), p + A([0, -0.01, 0.1])], 4), 0.009, 8, "liner", chato=0.7))
    # --- acabamento das colunas da frente: uma peça contínua entre o vidro e a porta
    pb, jn = f["parabrisa"], sorted(f["janela"], key=lambda p: p[0])[:2]
    if k.get("coluna_a", True):
        jb, jt = sorted(jn, key=lambda p: p[1])
        z0 = f.get("dentro_z", -0.1)

        def cola(P, folga):
            """Leva os pontos à face interna da casca, `folga` para dentro."""
            for _ in range(6):
                g = np.stack([(c.vao_f(P + e) - c.vao_f(P - e)) / 2e-3 for e in np.eye(3) * 1e-3], 1)
                P = P - g * ((c.vao_f(P) + folga) / np.maximum((g * g).sum(1), 0.2))[:, None]
            return P
        filas = []
        for y in np.linspace(f["cinto"] - 0.03, pb[1][1] + 0.05, 18):
            xw = np.interp(y, [pb[0][1], pb[1][1]], [pb[0][0], pb[1][0]]) - 0.012
            zj = np.interp(y, [jb[1], jt[1]], [jb[0], jt[0]]) + 0.012
            if max(c.vao_f(A([[xw, y, z0], [0.2, y, zj]]))) > -0.012:             # já dentro do forro do teto
                break
            a, b = c.raio_ate((xw, y, z0), (0, 0, -1), c.vao_f), c.raio_ate((0.2, y, zj), (1, 0, 0), c.vao_f)
            if filas and np.linalg.norm(a - b) > 2.2 * np.linalg.norm(filas[-1][0] - filas[-1][-1]):
                break
            u = np.linspace(0, 1, 9)[:, None]
            filas.append(cola(a * (1 - u) + b * u, (0.034 if pesado else 0.009) + 0.006 * np.sin(u[:, 0] * PI)))
        filas = A(filas)
        nl, nc = filas.shape[:2]
        q = [[i * nc + j, i * nc + j + 1, (i + 1) * nc + j + 1, (i + 1) * nc + j] for i in range(nl - 1) for j in range(nc - 1)]
        nv = np.cross(np.gradient(filas, axis=1), np.gradient(filas, axis=0)).reshape(-1, 3)
        nv /= np.linalg.norm(nv, axis=1)[:, None]
        nv *= np.sign(((E * A([0, 1, 1]) - filas.reshape(-1, 3)) * nv).sum(1).mean())      # virada para dentro
        for lado in (-1, 1):
            e = A([lado, 1, 1])
            v, n = filas.reshape(-1, 3) * e, nv * e
            fila = q if np.dot(np.cross(v[q[0][1]] - v[q[0][0]], v[q[0][2]] - v[q[0][0]]), n[q[0][0]]) > 0 else [k[::-1] for k in q]
            mod.poe("cabin", [quads(v, fila, "dash", n), quads(v, [k[::-1] for k in fila], "dash", -n)])
    # --- portas por dentro
    for lado, tag in k.get("forros", ((-1, "l"), (1, "r"))):
        _forro_porta(c, mod, lado, tag, vao, E, topo, piso)
    if not k.get("forros", True):
        _comandos_lado(mod, vao, E, topo)
    # --- cinto e medidas para src/cabin
    zb = k.get("coluna_b", ez + 0.3)
    ombro = vao((ex * 0.5, ey - 0.1, zb), (-1, 0, 0)) if not pesado else A([ex - 0.29, ey - 0.12, zb])
    argola(mod, ombro + A([0.004, 0, 0]), -1)
    if len(s["seats"]) > 1:
        argola(mod, ombro * A([-1, 1, 1]) - A([0.004, 0, 0]), 1)
    if pesado:                                                                # poste do cinto atrás do banco
        for x in (-1, 1)[:len(s["seats"])]:
            p = ombro * A([-x, 1, 1]) if x > 0 else ombro
            mod.poe("cabin", cano([p + A([0, 0.09, 0.02]), A([p[0], piso, p[2] + 0.02])], 0.022, 8, "plastic"))
    chao = vao((ex, piso + 0.12, zb - 0.02), (-1, 0, 0)) if not pesado else A([ex - 0.31, piso + 0.12, zb - 0.02])
    fe = A([ex + lb / 2 + 0.012, sy + 0.035, sz + 0.08])
    fecho(mod, fe)
    r3 = lambda v: [round(float(q), 4) for q in v]
    mod.cabine = {"mirrors": mod.espelhos, "belt": {"top": r3(ombro + A([0.024, -0.026, 0])), "anchor": r3(chao + A([0.03, 0, 0])), "buckle": r3(fe)},
                  "hip": r3([ex, sy + 0.02, sz]), "pedals": r3([ex, piso + 0.17, k.get("pedal_z", ez - 0.86)]), "seat_range": [-0.12, 0.12]}


def _comandos_lado(mod, vao, E, topo):
    """Ônibus: caixa sob a janela com o botão do vidro e a alavanca da porta de embarque."""
    z, y = E[2] - 0.34, topo - 0.1
    p = vao((E[0] * 0.8, y, z), (-1, 0, 0))
    mod.poe("cabin", [bloco(p + A([0.06, -0.03, 0]), (0.13, 0.07, 0.4), 0.015, "dash", 2), bloco(p + A([0.062, 0.006, 0]), (0.085, 0.004, 0.34), 0.0015, "piano", 1)])
    Mw = giro(-PI / 2, 0, 0)
    sw = p + A([0.062, 0.012, 0.1])
    mod.poe("window_switch", [bloco(sw, (0.026, 0.012, 0.04), 0.003, "soft", 2), placa("icon_window", sw + A([0, 0.0063, 0]), 0.018, 0.018, Mw)], sw)
    a = p + A([0.062, 0.008, -0.08])
    mod.poe("door_handle_in", [torno([(0, 0.012), (0.02, 0.01), (0.024, 0), (0, 0)], 18, "satin", "y").move(a), cano([a, a + A([0, 0.05, 0.012])], 0.006, 8, "chrome"), bloco(a + A([0, 0.062, 0.014]), (0.028, 0.034, 0.028), 0.012, "red", 3)], a)


def _forro_porta(c, mod, lado, tag, vao, E, topo, piso):
    """Forro com braço, puxador, maçaneta interna, botão do vidro, porta-trecos e alto-falante."""
    f = c.f
    ez = E[2]
    nome = "door_" + tag
    piv = mod.pecas[nome][1]
    par = lambda y, z: vao((0, y, z), (lado, 0, 0))
    yb = topo - 0.21
    zs = np.linspace(ez - 0.62, ez + 0.12, 8)
    # braço: um tubo achatado que segue a chapa, com a almofada por cima
    eixo = [par(yb, z) + A([-lado * (0.028 if 0 < i < 7 else 0.008), 0.0 + 0.02 * (1 - i / 7), 0]) for i, z in enumerate(zs)]
    pcs = [cano(curva3(eixo, 3), [0.018] + [0.036] * (3 * 7 - 1) + [0.018], 10, "dash", chato=1.0, cima=(1, 0, 0)),
           cano(curva3([p + A([-lado * 0.012, 0.021, 0]) for p in eixo[2:]], 3), 0.027, 8, "vinyl", chato=0.6, cima=(1, 0, 0))]
    if tag == "l":
        pw = eixo[2] + A([-lado * 0.018, 0.0385, 0.005])
        Mw = giro(-PI / 2, 0, 0)
        pcs.append(bloco(pw + A([0, -0.004, 0.0]), (0.044, 0.008, 0.12), 0.003, "piano", 1))
        for dz in (-0.032, 0.032):
            for dx in (-0.01, 0.01):
                if dz < 0 and dx < 0:
                    continue
                pcs.append(bloco(pw + A([dx, 0.002, dz]), (0.015, 0.007, 0.026), 0.0025, "soft", 1))
        sw = pw + A([-0.01, 0.003, -0.032])
        mod.poe("window_switch", [bloco(sw, (0.0165, 0.01, 0.03), 0.003, "soft", 2), placa("icon_window", sw + A([0, 0.0053, 0]), 0.012, 0.012, Mw)], sw)
    # maçaneta interna numa concha
    ph = par(topo - 0.095, ez - 0.36)
    concha = bloco(ph + A([lado * 0.004, 0, 0]), (0.022, 0.05, 0.13), 0.01, "piano", 2)
    pcs.append(concha)
    p = ph + A([-lado * 0.008, 0, -0.045])
    alav = [cano(curva3([p, p + A([-lado * 0.01, 0.0, 0.02]), p + A([-lado * 0.012, 0.0, 0.08])], 4), [0.007] * 4 + [0.011] * 5, 8, "chrome", chato=0.45, cima=(1, 0, 0))]
    mod.poe("door_handle_in" if tag == "l" else nome, alav, p if tag == "l" else piv)
    # porta-trecos, alto-falante, friso e pino da trava
    pt = [par(piso + 0.12, z) + A([-lado * 0.045, 0, 0]) for z in np.linspace(ez - 0.55, ez + 0.1, 5)]
    for i in range(4):
        m = (pt[i] + pt[i + 1]) / 2
        ang = np.arctan2(pt[i + 1][0] - pt[i][0], pt[i + 1][2] - pt[i][2])
        pcs.append(bloco(m, (0.012, 0.12, np.linalg.norm(pt[i + 1] - pt[i]) + 0.012), 0.005, "dash", 1, giro(0, ang, 0)))
    pcs.append(cano([par(topo - 0.045, z) for z in np.linspace(ez - 0.62, ez + 0.2, 8)], 0.0048, 6, "insert"))
    pa = par(piso + 0.3, ez - 0.55)
    al = [torno([(0, 0.006), (0.062, 0.006), (0.07, 0.002), (0.07, -0.02), (0, -0.02)], 28, "plastic").move((0, 0, 0))]
    al += [torno([(r, 0.006), (r + 0.004, 0.0085), (r + 0.008, 0.006)], 20, "dash").move((0, 0, 0)) for r in (0.014, 0.034, 0.054)]
    al = junta(al)
    pcs.append((al.espelha() if lado > 0 else al).move(pa))
    pcs.append(cano([par(topo + 0.02, ez + 0.16) + A([-lado * 0.012, -0.03, 0]), par(topo + 0.02, ez + 0.16) + A([-lado * 0.012, 0.014, 0])], [0.004, 0.005], 8, "plastic"))
    q = contorno(f["janela"], 10)
    q = q + (q - q.mean(0)) / np.linalg.norm(q - q.mean(0), axis=1)[:, None] * 0.02
    volta = [vao((E[0] * 0.3 if lado < 0 else 0.0, yy, zz), (lado, 0, 0)) for zz, yy in np.vstack([q, q[:1]])]
    pcs.append(cano(volta, 0.011, 6, "seal"))                                 # guarnição: fecha a borda do vão
    q = contorno(f["janela"], 6)
    fora = [c.raio_ate((0.3 * lado, yy, zz), (lado, 0, 0), c.cab_f) - A([lado * 0.005, 0, 0]) for zz, yy in np.vstack([q, q[:1]])]
    pcs.append(cano(fora, 0.0095, 6, "seal"))                                 # e a borracha de fora, que segue a curva exata
    mod.poe(nome, pcs, piv)
