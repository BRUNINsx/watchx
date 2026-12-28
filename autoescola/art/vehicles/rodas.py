"""Rodas: pneu e aro torneados, com as janelas do aro furadas por booleana.
Tudo com o eixo em x e a face de fora virada para +x; o visual gira 180° no lado esquerdo."""
import numpy as np

from campo import A, contorno
from solido import barra, bloco, cano, junta, torno


def pneu(r, w, aro, seg, gomos=2, banda=True):
    """Pneu com banda desenhada, ombro e flanco. aro = raio do aro."""
    h, f = w / 2, r - aro
    p = [(aro, h * 0.72, "tire"), (aro + f * 0.18, h * 0.9, "tire"), (aro + f * 0.5, h * 1.0, "tire"), (r - f * 0.16, h * 0.9, "tire"), (r, h * 0.7, "#tread" if banda else "tire")]
    p += [(r, -h * 0.7, "tire"), (r - f * 0.16, -h * 0.9, "tire"), (aro + f * 0.5, -h, "tire"), (aro + f * 0.18, -h * 0.9, "tire"), (aro, -h * 0.72, "tire"), (aro - 0.004, 0, "tire"), (aro, h * 0.72)]
    s = torno(p, seg, "tire", suave=60)
    c = s.conta()
    t = np.zeros((len(s.lv), 2))
    for i, (a, k) in enumerate(zip(s.ini, c)):
        if s.m[i] == "#tread" and k == 4:
            g = (i % seg) % gomos / gomos
            t[a:a + 4] = [[0, g], [0, g + 1 / gomos], [1, g + 1 / gomos], [1, g]] if s.v[s.lv[a]][0] > 0 else [[1, g], [1, g + 1 / gomos], [0, g + 1 / gomos], [0, g]]
    s.t = t
    return s


def _furos(n, forma, x0, x1, mat="rim", fase=0.0):
    """n janelas iguais em volta do eixo; forma = polígono em (ângulo relativo, raio)."""
    out = []
    for i in range(n):
        a = fase + 2 * np.pi * i / n
        q = [(r * np.sin(a + t), r * np.cos(a + t)) for t, r in forma]       # (z, y)
        out.append(barra(contorno(q, 20, 0.008), "x", x0, x1, mat))
    return junta(out)


def _janela(ri, re, lbase, ltopo):
    """Trapézio em (ângulo, raio): largura lbase no raio ri e ltopo no raio re, em metros."""
    return [(-lbase / 2 / ri, ri), (lbase / 2 / ri, ri), (ltopo / 2 / re, re), (0, re * 1.012), (-ltopo / 2 / re, re)]


def aro_carro(estilo, aro, w, seg):
    """Aro de carro com 3 famílias de desenho: aço com calota, raios de liga e robusta."""
    h, R = w / 2, aro
    tambor = [(R + 0.004, h * 0.74), (R + 0.004, h * 0.68), (R - 0.014, h * 0.6), (R - 0.022, h * 0.1), (R - 0.022, -h * 0.6), (R + 0.002, -h * 0.72), (R - 0.028, -h * 0.6), (R - 0.03, h * 0.1), (R - 0.02, h * 0.62), (R - 0.006, h * 0.74), (R + 0.004, h * 0.74)]
    out = [torno(tambor, seg, "rim")]
    fundo = {"aerodinamica": 0.72, "off": 0.42, "aco": 0.62, "ferro": 0.3}.get(estilo, 0.6) * h
    k = {"aco": 0.004, "ferro": 0.02}.get(estilo, 0.016)
    face = [(0, fundo - k), (R * 0.2, fundo - k * 0.9), (R * 0.3, fundo - k * 0.2), (R * 0.6, fundo), (R * 0.9, fundo + 0.004), (R - 0.012, fundo + 0.008), (R - 0.008, fundo - 0.006),
            (R * 0.6, fundo - 0.026), (R * 0.3, fundo - 0.034), (0, fundo - 0.036)]
    disco = torno(face, seg, "rim")
    arco = lambda n, viga, r: 2 * np.pi * r / n - viga
    ri, re = R * 0.36, R * 0.88
    if estilo == "liga5":
        disco = disco.menos(_furos(5, _janela(ri, re, arco(5, 0.05, ri), arco(5, 0.066, re)), -1, 1))
        disco = disco.menos(_furos(5, _janela(R * 0.45, re * 0.98, 0.006, 0.022), -1, 1, "piano", np.pi / 5))
    elif estilo == "liga10":
        disco = disco.menos(_furos(10, _janela(ri, re, arco(10, 0.02, ri), arco(10, 0.03, re)), -1, 1))
    elif estilo == "off":
        disco = disco.menos(_furos(6, _janela(R * 0.5, R * 0.84, arco(6, 0.06, R * 0.5) * 0.8, arco(6, 0.075, re)), -1, 1, "piano"))
        out.append(junta([bloco((fundo + 0.006, np.cos(a) * R * 0.9, np.sin(a) * R * 0.9), (0.01, 0.014, 0.014), 0.004, "iron", 1) for a in np.arange(12) * np.pi / 6]))
    elif estilo == "aerodinamica":
        q = [(-0.02, R * 0.4), (0.12, R * 0.4), (0.42, R * 0.86), (0.22, R * 0.87)]
        disco = disco.menos(_furos(7, q, -1, 1, "piano"))
    elif estilo == "ferro":
        disco = disco.menos(_furos(8, [(t, r) for t, r in _janela(R * 0.62, R * 0.8, R * 0.2, R * 0.24)], -1, 1, "void"))
    else:   # calota
        disco = disco.menos(_furos(9, _janela(R * 0.5, R * 0.86, R * 0.14, R * 0.36), -1, 1, "piano"))
    out.append(disco)
    out.append(torno([(0, fundo + 0.002), (R * 0.13, fundo + 0.001), (R * 0.15, fundo - 0.004), (R * 0.15, fundo - 0.02), (0, fundo - 0.02)], 16, "satin"))
    if estilo != "aco":
        out.append(junta([torno([(0, 0.004), (0.007, 0.004), (0.008, -0.004), (0.008, -0.016), (0, -0.016)], 6, "iron").move((fundo - k * 0.6, np.cos(a) * R * 0.23, np.sin(a) * R * 0.23)) for a in np.arange(5) * 2 * np.pi / 5 + 0.3]))
    return junta(out)


def freio(aro, w, tambor=False):
    """Disco e pinça: não giram com a roda (o disco liso disfarça)."""
    R = aro * 0.74
    if tambor:
        return torno([(0, 0.02), (R * 0.9, 0.02), (R, 0.005), (R, -0.05), (0, -0.05)], 24, "iron")
    d = torno([(0, 0.022), (R * 0.5, 0.022), (R * 0.52, 0.006), (R, 0.006), (R, -0.012), (0, -0.012)], 28, "disc")
    p = bloco((0.0, 0.03, -R * 0.86), (0.062, R * 0.72, 0.06), 0.012, "iron", 1)
    return junta([d, p, torno([(0, -0.012), (0.05, -0.012), (0.05, -0.09), (0, -0.09)], 10, "iron")])


def roda_carro(estilo, r, w, seg=30):
    aro = r * (0.66 if r < 0.31 else 0.68)
    return junta([pneu(r, w, aro, seg), aro_carro(estilo, aro, w, seg)])


def roda_pesada(estilo, r, w, dupla, tras=False, seg=28):
    """Roda de caminhão: disco fundo na frente e côncavo atrás, com os parafusos e o cubo."""
    aro, um = r * 0.56, (w * 0.46 if dupla else w)
    x0 = (w - um) / 2 if dupla else 0.0
    out = []
    for x in ((x0, -x0) if dupla else (0.0,)):
        dentro = dupla and x < 0                              # o pneu de dentro quase não aparece
        out.append(pneu(r, um, aro, 16 if dentro else seg).move((x, 0, 0)))
        h = um / 2
        if dentro:
            continue
        out.append(torno([(aro + 0.006, h * 0.76), (aro - 0.02, h * 0.64), (aro - 0.026, -h * 0.64), (aro + 0.006, -h * 0.76), (aro - 0.034, -h * 0.6), (aro - 0.034, h * 0.6), (aro + 0.006, h * 0.76)], seg, "rim").move((x, 0, 0)))
    h, m = um / 2, "rim"
    fx = x0 + (-h * 0.55 if tras or dupla else h * 0.62)
    b = 0.018 if tras or dupla else -0.02
    disco = torno([(0, fx + b), (aro * 0.42, fx + b), (aro * 0.62, fx + b * 0.4), (aro * 0.8, fx - b), (aro - 0.02, fx - b * 1.6), (aro - 0.02, fx - b * 1.6 - 0.014), (aro * 0.6, fx - 0.02), (0, fx - 0.02)], seg, m)
    disco = disco.menos(_furos(10, [(a, q) for a, q in contorno([(-0.09, aro * 0.68), (0.09, aro * 0.68), (0.09, aro * 0.84), (-0.09, aro * 0.84)], 30, 0.03)], fx - 0.2, fx + 0.2, "void"))
    out.append(disco)
    porca = torno([(0, 0.03), (0.011, 0.028), (0.015, 0.018), (0.015, -0.01), (0, -0.01)], 6, "chrome" if estilo == "aluminio" else "iron")
    out.append(junta([porca.move((fx + b * 0.9, np.cos(a) * aro * 0.52, np.sin(a) * aro * 0.52)) for a in np.arange(10) * np.pi / 5]))
    c = 0.09 if tras or dupla else 0.05
    out.append(torno([(0, fx + c + 0.012), (aro * 0.2, fx + c), (aro * 0.26, fx + c * 0.8), (aro * 0.28, fx), (0, fx)], 20, "chrome" if estilo == "aluminio" else "iron"))
    return junta(out)


def roda_moto(estilo, r, w, cubo=0.05, seg=40):
    """Moto: aro estreito com raios de liga (3, 5, 6, 10) ou raiada de aço."""
    aro = r - w * 0.78
    h = w / 2
    perfil = [(aro, h * 0.62, "tire"), (aro + (r - aro) * 0.4, h * 0.98, "tire"), (r - w * 0.2, h * 0.82, "#tread"), (r - w * 0.02, h * 0.3, "#tread"), (r - w * 0.02, -h * 0.3, "#tread"), (r - w * 0.2, -h * 0.82, "tire"),
              (aro + (r - aro) * 0.4, -h * 0.98, "tire"), (aro, -h * 0.62, "tire"), (aro - 0.004, 0, "tire"), (aro, h * 0.62)]
    p = torno(perfil, seg, "tire", suave=70)
    t = np.zeros((len(p.lv), 2))
    for i, a in enumerate(p.ini):
        if p.m[i] == "#tread":
            j = i // seg - 2
            g = (i % seg % 2) / 2
            t[a:a + 4] = [[j / 3, g], [j / 3, g + 0.5], [(j + 1) / 3, g + 0.5], [(j + 1) / 3, g]]
    p.t = t
    R = aro
    canal = torno([(R + 0.008, h * 0.66), (R - 0.008, h * 0.62), (R - 0.02, h * 0.3), (R - 0.02, -h * 0.3), (R - 0.008, -h * 0.62), (R + 0.008, -h * 0.66), (R, 0), (R + 0.008, h * 0.66)], seg, "rim" if estilo != "raiada" else "chrome")
    out = [p, canal, torno([(0, cubo + 0.012), (0.022, cubo + 0.012), (0.026, cubo), (0.036, cubo - 0.006), (0.03, 0), (0.036, 0.006 - cubo), (0.026, -cubo), (0.022, -cubo - 0.012), (0, -cubo - 0.012)], 18, "satin" if estilo == "raiada" else "rim")]
    if estilo == "raiada":
        for i in range(32):
            a = 2 * np.pi * i / 32
            d = 0.42 if i % 4 < 2 else -0.42
            x = (cubo - 0.008) * (1 if i % 2 else -1)
            b = a + d
            out.append(cano([(x, 0.034 * np.cos(a), 0.034 * np.sin(a)), (0, (R - 0.018) * np.cos(b), (R - 0.018) * np.sin(b))], 0.0022, 4, "chrome", tampas=False))
        return junta(out)
    n = int(estilo.replace("liga", ""))
    for i in range(n):
        a = 2 * np.pi * i / n
        giro_ = 0.16 if n == 5 else 0.0
        pts = [(0, r_ * np.cos(a + giro_ * k), r_ * np.sin(a + giro_ * k)) for k, r_ in ((0, 0.026), (0.4, R * 0.45), (1, R - 0.014))]
        if n in (5, 10):
            for s in (-1, 1) if n == 5 else (0,):
                e = s * 0.011
                q = [(0, y - e * np.sin(a) * (1 + j), z + e * np.cos(a) * (1 + j)) for j, (_, y, z) in enumerate(pts)]
                out.append(cano(q, [0.013, 0.01, 0.0115] if n == 5 else [0.011, 0.008, 0.01], 6, "rim", tampas=False, cima=(1, 0, 0), chato=0.62))
        else:
            out.append(cano(pts, [0.026, 0.016, 0.022], 8, "rim", tampas=False, cima=(1, 0, 0), chato=0.6))
    return junta(out)


def disco_moto(R, x, furos=True):
    """Disco de freio da moto, perfurado, com a aranha."""
    d = torno([(R * 0.62, x + 0.002), (R, x + 0.002), (R, x - 0.002), (R * 0.62, x - 0.002), (R * 0.62, x + 0.002)], 40, "disc")
    if furos:
        f = junta([torno([(0, 0.02), (0.0042, 0.02), (0.0042, -0.02), (0, -0.02)], 6, "void").move((x, np.cos(a) * R * k, np.sin(a) * R * k)) for i, a in enumerate(np.arange(20) * np.pi / 10) for k in ((0.72 if i % 2 else 0.88),)])
        d = d.menos(f)
    pes = junta([cano([(x, 0.03 * np.cos(a), 0.03 * np.sin(a)), (x, R * 0.66 * np.cos(a + 0.2), R * 0.66 * np.sin(a + 0.2))], 0.006, 5, "iron", chato=0.4, cima=(1, 0, 0)) for a in np.arange(5) * 2 * np.pi / 5])
    return junta([d, pes])


def roda_simples(r, w, seg, x=0.0, z=0.0, mat="rim", dupla=False):
    """Roda dos níveis 1 e 2: pneu e disco numa volta só."""
    h = w / 2
    a = r * (0.56 if r > 0.38 else 0.66)
    q = [(0, h * 0.5, mat), (a, h * 0.7, "tire"), (r, h * 0.8, "tire"), (r, -h * 0.8, "tire"), (a, -h * 0.8, "void"), (0, -h * 0.5)]
    if seg <= 10:
        q = [(0, h * 0.7, mat), (a, h * 0.8, "tire"), (r, h * 0.8, "tire"), (r, -h * 0.8)]
    s = torno(q, seg, "tire")
    return (s.espelha() if x < 0 else s).move((x, r, z))
