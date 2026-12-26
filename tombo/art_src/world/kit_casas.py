"""Peças de casa: parede com vãos, janela, porta, sacada, telhado e a casa inteira.

Convenção: fachada no plano z=0 virada para +Z, casa de x=0..w, fundo em z=-d.
"""
import numpy as np

from geo import cor

# (parede, moldura, porta/veneziana, barrado)
PALETAS = [
    ("#f3b234", "#fbf3df", "#1f5f8b", "#c97f1c"), ("#e98a9c", "#fdf4ea", "#2f7d62", "#b9566d"),
    ("#4697cc", "#fbf5e6", "#e8b23a", "#2b6896"), ("#5bb6a0", "#fdf6e4", "#b4472f", "#36806f"),
    ("#e8793a", "#fdf1dc", "#2c5f7c", "#ad4f1f"), ("#c9543c", "#f8ead2", "#f0c04a", "#8d3424"),
    ("#a98cc8", "#fbf4ec", "#3d6b57", "#75599a"), ("#f5ecd8", "#3f7fb3", "#3f7fb3", "#3f7fb3"),
    ("#b4c654", "#fcf6e2", "#a24b2c", "#7f9135"), ("#f2d16a", "#ffffff", "#a83c30", "#c99a30"),
    ("#ee9f7a", "#fff6e8", "#37766b", "#bb6847"), ("#7fc3dd", "#fffaf0", "#c4562f", "#4b8fae"),
]


def parede(m, x0, y0, x1, y1, vaos, camada, c, z=0.0, fundo=0.16, c_vao=None, div=2.2):
    """Parede com furos retangulares [(x, y, w, h)] e as faces internas de cada furo."""
    xs = sorted({x0, x1, *(v for a in vaos for v in (a[0], a[0] + a[2]))})
    ys = sorted({y0, y1, *(v for a in vaos for v in (a[1], a[1] + a[3]))})

    def repartir(v):
        out = [v[0]]
        for a, b in zip(v, v[1:]):
            n = max(1, round((b - a) / div))
            out += [a + (b - a) * (k + 1) / n for k in range(n)]
        return out
    xs, ys = repartir(xs), repartir(ys)
    P, I, N = [], [], 0
    for a, b in zip(xs, xs[1:]):
        for e, f in zip(ys, ys[1:]):
            mx, my = (a + b) / 2, (e + f) / 2
            if any(v[0] < mx < v[0] + v[2] and v[1] < my < v[1] + v[3] for v in vaos):
                continue
            P += [(a, f, z), (b, f, z), (b, e, z), (a, e, z)]
            I += [(N, N + 3, N + 1), (N + 1, N + 3, N + 2)]
            N += 4
    P = np.array(P, float)
    m.add(P, np.repeat([[0, 0, 1.0]], len(P), 0), m._uv(P, (1, 0, 0), (0, -1, 0), camada), I, camada, c)
    cv = c if c_vao is None else c_vao
    for x, y, w, h in vaos:
        t = z - fundo
        m.quad((x, y + h, t), (x, y + h, z), (x, y, z), (x, y, t), "liso", cv)
        m.quad((x + w, y + h, z), (x + w, y + h, t), (x + w, y, t), (x + w, y, z), "liso", cv)
        m.quad((x, y + h, z), (x, y + h, t), (x + w, y + h, t), (x + w, y + h, z), "liso", cv)
        m.quad((x, y, t), (x, y, z), (x + w, y, z), (x + w, y, t), "liso", cv)


def _moldura(d, x, y, w, h, c, l=0.12, z0=0.0, z1=0.045, peitoril=True, base=True):
    d.caixa(x - l, y, z0, x, y + h, z1, "liso", c, sem="nud")
    d.caixa(x + w, y, z0, x + w + l, y + h, z1, "liso", c, sem="nud")
    d.caixa(x - l - 0.03, y + h, z0, x + w + l + 0.03, y + h + l * 1.15, z1 + 0.03, "liso", c, sem="n")
    if peitoril:
        d.caixa(x - l - 0.04, y - 0.1, z0, x + w + l + 0.04, y, z1 + 0.07, "liso", c, sem="n")


def _vidraca(m, r, x, y, w, h, z):
    i, j = int(r.integers(4)), int(r.integers(4))
    m.quad((x, y + h, z), (x + w, y + h, z), (x + w, y, z), (x, y, z), "vidro", 1.0, 0.9,
           uv=((i + 0.02) / 4, (j + 0.02) / 4, (i + 0.98) / 4, (j + 0.98) / 4))


def janela(b, d, r, x, y, w, h, c_mold, c_folha, folhas=True, simples=False, z=0.0):
    """Preenche um vão já aberto pela parede()."""
    f = z - 0.13
    _vidraca(b, r, x, y, w, h, f)
    e = 0.055
    for a0, b0, a1, b1 in ((x, y, x + e, y + h), (x + w - e, y, x + w, y + h), (x + e, y, x + w - e, y + e), (x + e, y + h - e, x + w - e, y + h)):
        d.caixa(a0, b0, f, a1, b1, f + 0.05, "liso", c_mold, sem="n")
    d.caixa(x + w / 2 - 0.02, y, f, x + w / 2 + 0.02, y + h, f + 0.04, "liso", c_mold, sem="nud")
    d.caixa(x, y + h * 0.62, f, x + w, y + h * 0.62 + 0.035, f + 0.035, "liso", c_mold, sem="new")
    if not simples:
        _moldura(d, x, y, w, h, c_mold, z0=z, z1=z + 0.045)
    if folhas:
        l = w * 0.5
        for lado in (-1, 1):
            x0 = x - 0.12 - l if lado < 0 else x + w + 0.12
            d.caixa(x0, y, z + 0.01, x0 + l, y + h, z + 0.05, "madeira", c_folha, b=0.008, sem="n", gira=True)
            for k in range(2):
                yy = y + 0.08 + k * (h - 0.08) / 2
                d.caixa(x0 + 0.07, yy, z + 0.05, x0 + l - 0.07, yy + (h - 0.24) / 2, z + 0.062, "madeira", cor(c_folha) * 0.8, sem="nud", gira=True)


def porta_falsa(b, d, x, y, w, h, c_mold, c_folha, z=0.0, bandeira=True):
    """Porta fechada de fachada (sem interior)."""
    f = z - 0.13
    alto = h - 0.42 if bandeira else h
    b.quad((x, y + alto, f), (x + w, y + alto, f), (x + w, y, f), (x, y, f), "madeira", c_folha, gira=True)
    if bandeira:
        b.quad((x, y + h, f), (x + w, y + h, f), (x + w, y + alto, f), (x, y + alto, f), "vidro", 1.0, 0.9, uv=(0.76, 0.01, 0.99, 0.12))
        d.caixa(x, y + alto - 0.03, f, x + w, y + alto + 0.03, f + 0.05, "liso", c_mold, sem="new")
    n = 2 if w > 1.1 else 1
    for k in range(n):
        x0, l = x + k * w / n, w / n
        for y0, y1 in ((0.12, 0.42), (0.48, 0.94)):
            d.caixa(x0 + 0.1, y + alto * y0, f, x0 + l - 0.1, y + alto * y1, f + 0.03, "madeira", cor(c_folha) * 0.85, b=0.01, sem="n", gira=True)
    d.caixa(x + w * 0.5 + 0.05, y + 1.0, f, x + w * 0.5 + 0.11, y + 1.12, f + 0.06, "metal", "#e0b040", sem="n")
    _moldura(d, x, y, w, h, c_mold, z0=z, z1=z + 0.05, peitoril=False)


def grade(d, x0, x1, y, z, h=0.95, passo=0.17, c="#23262c", lados=0.0):
    """Guarda-corpo de ferro em x (e nas laterais se lados > 0, voltando para -Z)."""
    trechos = [((x0, z), (x1, z))]
    if lados > 0:
        trechos += [((x0, z - lados), (x0, z)), ((x1, z - lados), (x1, z))]
    for (ax, az), (bx, bz) in trechos:
        L = abs(bx - ax) + abs(bz - az)
        n = max(1, round(L / passo))
        dx, dz = (0.012, 0) if abs(bx - ax) < 1e-6 else (0, 0.012)
        for yy, e in ((y + h, 0.028), (y + 0.10, 0.014), (y + h * 0.72, 0.012)):
            d.caixa(min(ax, bx) - dx * 2, yy - e, min(az, bz) - dz * 2, max(ax, bx) + dx * 2, yy + e, max(az, bz) + dz * 2, "metal", c)
        for k in range(n + 1):
            px, pz = ax + (bx - ax) * k / n, az + (bz - az) * k / n
            g = 0.024 if k in (0, n) else 0.009
            d.caixa(px - g, y, pz - g, px + g, y + h, pz + g, "metal", c, sem="ud")


def sacada(c, x0, x1, y, prof, c_laje, ferro="#23262c"):
    c.solido(x0, y - 0.14, 0, x1, y, prof, "reboco", c_laje, "concrete", b=0.02, sem="n")
    grade(c.d, x0 + 0.05, x1 - 0.05, y, prof - 0.05, lados=prof - 0.05, c=ferro)
    c.colisor(x0, y, prof - 0.09, x1, y + 0.95, prof - 0.02, "metal")
    for x in (x0 + 0.05, x1 - 0.05):
        c.colisor(x - 0.03, y, 0, x + 0.03, y + 0.95, prof - 0.09, "metal")


def telhado(c, w, d, y, alt, beiral=0.45, tom=1.0, sup="tile"):
    """Duas águas, cumeeira paralela à rua, com beiral e espigão."""
    b = c.b
    zc = -d / 2
    t = np.array([1.0, 1.0, 1.0]) * tom
    incl = alt / (d / 2)
    yb = y - incl * beiral
    f, a = beiral, -d - beiral
    x0, x1 = -0.06, w + 0.06
    e = 0.13
    b.quad((x0, y + alt + e, zc), (x1, y + alt + e, zc), (x1, yb + e, f), (x0, yb + e, f), "telha", t, div=3.0)
    b.quad((x1, y + alt + e, zc), (x0, y + alt + e, zc), (x0, yb + e, a), (x1, yb + e, a), "telha", t, div=3.0)
    b.quad((x0, yb + e, f), (x1, yb + e, f), (x1, yb, f), (x0, yb, f), "telha", t * 0.7)
    b.quad((x1, yb + e, a), (x0, yb + e, a), (x0, yb, a), (x1, yb, a), "telha", t * 0.7)
    b.quad((x0, yb, f), (x1, yb, f), (x1, y, 0), (x0, y, 0), "madeira", "#8a6a4a")
    b.quad((x1, yb, a), (x0, yb, a), (x0, y, -d), (x1, y, -d), "madeira", "#8a6a4a")
    for x, s in ((x0, 1), (x1, -1)):
        p = [(x, y + alt + e, zc), (x, yb + e, f), (x, yb, f), (x, y + alt, zc)]
        q = [(x, yb + e, a), (x, y + alt + e, zc), (x, y + alt, zc), (x, yb, a)]
        for k in (p, q):
            k = k if s > 0 else [k[1], k[0], k[3], k[2]]
            b.quad(*k, "telha", t * 0.75)
    c.d.tubo([(x0, y + alt + e + 0.02, zc), (x1, y + alt + e + 0.02, zc)], 0.13, 6, "liso", cor("#b9502b") * tom)
    # Beirada de telhas capa: pontas arredondadas que quebram a linha reta.
    n = int((x1 - x0) / 0.26)
    for k in range(n):
        xx = x0 + (k + 0.5) * (x1 - x0) / n
        c.d.tubo([(xx, yb + e + 0.01, f + 0.05), (xx, yb + e + 0.01 + incl * 0.5, f - 0.45)], 0.075, 5, "liso", cor("#c4562f") * tom * c.r.uniform(0.75, 1.08), tampa=True)
    c.convexo([(x0, yb, f), (x1, yb, f), (x0, yb, a), (x1, yb, a), (x0, y + alt + e, zc), (x1, y + alt + e, zc)], sup)


def empena(b, w, d, y, alt, camada, cp):
    """Triângulos laterais entre a parede e o telhado."""
    for x, s in ((0, -1), (w, 1)):
        P = [(x, y, 0), (x, y + alt, -d / 2), (x, y, -d)]
        I = [(0, 1, 2)] if s < 0 else [(0, 2, 1)]
        b.add(P, [(s, 0, 0)] * 3, [(-p[2] / 3, -p[1] / 3) for p in P], I, camada, cp)


def platibanda(c, w, d, y, alt, c_par, c_mold, r):
    """Testeira alta na frente, com desenho, e laje rebaixada atrás."""
    b, dd = c.b, c.d
    t = int(r.integers(3))
    if t == 0:
        pts = [(0, alt * 0.6), (w * 0.28, alt * 0.6), (w * 0.28, alt), (w * 0.72, alt), (w * 0.72, alt * 0.6), (w, alt * 0.6)]
    elif t == 1:
        k = np.linspace(0, np.pi, 9)
        pts = [(0, alt * 0.55)] + [(w / 2 - np.cos(a) * w * 0.3, alt * 0.55 + np.sin(a) * alt * 0.5) for a in k] + [(w, alt * 0.55)]
    else:
        pts = [(0, alt * 0.8), (w, alt * 0.8)]
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        if abs(bx - ax) < 1e-6:
            b.quad((ax, y + max(ay, by), 0.0 if by > ay else -0.2), (ax, y + max(ay, by), -0.2 if by > ay else 0.0),
                   (ax, y + min(ay, by), -0.2 if by > ay else 0.0), (ax, y + min(ay, by), 0.0 if by > ay else -0.2), "reboco", c_par)
            continue
        b.quad((ax, y + ay, 0), (bx, y + by, 0), (bx, y, 0), (ax, y, 0), "reboco", c_par)
        b.quad((bx, y + by, -0.2), (ax, y + ay, -0.2), (ax, y, -0.2), (bx, y, -0.2), "reboco", c_par)
        b.quad((ax, y + ay, -0.2), (bx, y + by, -0.2), (bx, y + by, 0), (ax, y + ay, 0), "liso", c_mold)
        dd.quad((ax, y + ay, 0.07), (bx, y + by, 0.07), (bx, y + by - 0.12, 0.07), (ax, y + ay - 0.12, 0.07), "liso", c_mold)
        dd.quad((ax, y + ay, 0), (bx, y + by, 0), (bx, y + by, 0.07), (ax, y + ay, 0.07), "liso", c_mold)
        dd.quad((ax, y + ay - 0.12, 0.07), (bx, y + by - 0.12, 0.07), (bx, y + by - 0.12, 0), (ax, y + ay - 0.12, 0), "liso", c_mold)
        c.colisor(ax, y, -0.2, bx, y + min(ay, by), 0, "concrete")
    b.caixa(0, y, -d, 0.18, y + alt * 0.5, -0.2, "reboco", c_par, sem="d")
    b.caixa(w - 0.18, y, -d, w, y + alt * 0.5, -0.2, "reboco", c_par, sem="d")
    b.caixa(0.18, y, -d, w - 0.18, y + alt * 0.5, -d + 0.18, "reboco", c_par, sem="dew")
    for x0, z0, x1, z1 in ((0, -d, 0.18, -0.2), (w - 0.18, -d, w, -0.2), (0.18, -d, w - 0.18, -d + 0.18)):
        c.colisor(x0, y, z0, x1, y + alt * 0.5, z1, "concrete")


def casa(c, w, d=9.0, andares=1, paleta=None, topo="telhado", baixo=0.4, tijolo=False, sacadas=True, fundos=True, lados="ew", pe=3.0, loja=None, vista=""):
    """Casa geminada completa. baixo = quanto a fundação desce (ladeira)."""
    r, b, dd = c.r, c.b, c.d
    pal = PALETAS[int(r.integers(len(PALETAS)))] if paleta is None else (PALETAS[paleta] if isinstance(paleta, int) else paleta)
    cp, cm, cf, cb = pal
    H = andares * pe + 0.15
    c.suja(0.0)
    portas = []
    for n in range(andares):
        y = n * pe + (0.0 if n == 0 else 0.15)
        y1 = (n + 1) * pe + 0.15
        cam, cc = ("tijolo", 1.0) if tijolo and n == andares - 1 and andares > 1 else ("reboco", cp)
        vaos, tipo = [], []
        cheio = w - 1.0
        if n == 0 and loja:
            lv = min(w - 1.2, 3.4)
            vaos.append((0.6, 0.0, lv, 2.6))
            tipo.append("loja")
            if w - lv > 2.4:
                vaos.append((w - 1.5, 0.0, 0.95, 2.4))
                tipo.append("porta")
        elif n == 0:
            esq = bool(r.integers(2))
            px = 0.7 if esq else w - 1.75
            vaos.append((px, 0.0, 1.05, 2.45))
            tipo.append("porta")
            livre0, livre1 = (2.35, w - 0.55) if esq else (0.55, w - 2.35)
            nj = 2 if livre1 - livre0 > 3.6 else 1
            for k in range(nj):
                cx = livre0 + (livre1 - livre0) * (k + 0.5) / nj
                vaos.append((cx - 0.5, 0.95, 1.0, 1.35))
                tipo.append("janela")
        else:
            nj = 2 if w < 6.6 else 3
            alta = r.random() < 0.6 and sacadas and not (tijolo and n == andares - 1) and not (loja and n == 1)
            for k in range(nj):
                cx = 0.4 + cheio * (k + 0.5) / nj + 0.1
                vaos.append((cx - 0.5, y + (0.02 if alta else 0.85), 1.0, 2.25 if alta else 1.35))
                tipo.append("alta" if alta else "janela")
            if alta:
                sacada(c, 0.35, w - 0.35, y + 0.02, 0.85, cm)
        parede(b, 0, -baixo if n == 0 else y, w, y1, vaos, cam, cc, c_vao=cm)
        portas += [(v[0] - 0.12, v[2] + 0.24) for v in vaos if v[1] < 0.5 and n == 0]
        for (x, yy, ww, hh), t in zip(vaos, tipo):
            if t == "porta":
                porta_falsa(b, dd, x, yy, ww, hh, cm, cf)
                dd.caixa(x + ww + 0.16, 1.72, 0, x + ww + 0.40, 1.88, 0.02, "liso", "#2b4f94", sem="n")      # número da casa
                dd.caixa(x + ww + 0.21, 1.76, 0.02, x + ww + 0.35, 1.84, 0.024, "liso", "#f4f1e6", sem="n")
                dd.caixa(x + ww + 0.17, 1.15, 0, x + ww + 0.39, 1.42, 0.07, "metal", "#6d747c", b=0.01, sem="n")   # relógio de luz
            elif t == "janela":
                janela(b, dd, r, x, yy, ww, hh, cm, cf, folhas=r.random() < 0.55 and w / max(len(vaos), 1) > 2.3)
                conta = int(w * 100) + n * 7 + int(x * 10)          # sorteio próprio: não mexe no da cena
                if n == 0 and conta % 3:
                    ferro(dd, x, yy, ww, hh)
                elif n and conta % 4 == 0 and not (loja and n == 1):
                    import kit_rua
                    kit_rua.ar_condicionado(c, x + ww / 2, yy - 0.62, 0.0)
            elif t == "alta":
                janela(b, dd, r, x, yy, ww, hh, cm, cf, folhas=False)
            else:
                _loja(c, x, ww, hh, loja, pal)
        if n > 0:
            dd.caixa(-0.01, y - 0.09, 0, w + 0.01, y + 0.07, 0.07, "liso", cm, sem="n")
    # Barrado: faixa de outra cor no pé da parede, interrompida nas portas.
    xs = 0.0
    for x, larg in sorted(portas) + [(w, 0.0)]:
        if x - xs > 0.05:
            dd.caixa(xs, 0.0, 0, x, 0.62, 0.025, "reboco", cb, sem="nd")
        xs = x + larg
    dd.caixa(0, -baixo, 0, w, 0.0, 0.025, "reboco", cb, sem="nud")
    if topo == "telhado":
        alt = d * 0.5 * 0.42
        empena(b, w, d, H, alt, "reboco", cp)
        telhado(c, w, d, H, alt, tom=r.uniform(0.86, 1.08))
    else:
        b.quad((0, H, -d), (w, H, -d), (w, H, 0), (0, H, 0), "concreto", 0.92, div=3.0)
        if topo == "platibanda":
            platibanda(c, w, d, H, 1.1, cp if not tijolo else "#cfc6b6", cm, r)
    # laterais e fundos
    cl = cor(cp) * 0.94
    for f, (ox, oz, ang) in {"e": (w, 0, 90), "w": (0, -d, -90)}.items():
        if f in vista:                                       # ponta de fileira: a lateral aparece da rua
            with c.em(ox, 0, oz, ry=ang):
                vl = [(d * q - 0.45, n * pe + 1.05, 0.9, 1.15) for n in range(andares) for q in (0.28, 0.72)]
                parede(b, 0, -baixo, d, H, vl, "reboco", cl, c_vao=cm)
                for v in vl:
                    janela(b, dd, r, *v, cm, cf, folhas=False, simples=True)
                    if v[1] < pe:
                        ferro(dd, *v)
                dd.caixa(0, 0, 0, d, 0.62, 0.02, "reboco", cb, sem="nd")
                for n in range(1, andares):
                    dd.caixa(0, n * pe + 0.06, 0, d, n * pe + 0.20, 0.05, "liso", cm, sem="n")
                dd.tubo([(d * 0.5, 0.1, 0.08), (d * 0.5, H - 0.1, 0.08)], 0.05, 6, "metal", "#cfd4d6")
                dd.placa(("cartaz_d", "cartaz_e")[andares % 2], d * 0.5 + 0.75, 1.5, 0.012, 0.74, 1.1)
    lados = "".join(f for f in lados if f not in vista)
    if "e" in lados:
        b.quad((w, H, 0), (w, H, -d), (w, -baixo, -d), (w, -baixo, 0), "reboco", cl, div=3.0)
    if "w" in lados:
        b.quad((0, H, -d), (0, H, 0), (0, -baixo, 0), (0, -baixo, -d), "reboco", cl, div=3.0)
    if fundos:
        with c.em(w, 0, -d, ry=180):
            vf = [(w * 0.3 - 0.5, n * pe + 1.1, 1.0, 1.1) for n in range(andares)] + [(w * 0.72 - 0.4, n * pe + 1.4, 0.7, 0.7) for n in range(andares)]
            parede(b, 0, -baixo, w, H, vf, "reboco", cl, c_vao=cm)
            for x, y, ww, hh in vf:
                janela(b, dd, r, x, y, ww, hh, cm, cf, folhas=False, simples=True)
    c.suja(None)
    c.colisor(0, -baixo, -d, w, H, 0, "concrete")
    c.ultimas_portas = [p for p in portas if p[1] < 1.6]
    return H


def ferro(d, x, y, w, h):
    """Grade de janela, afastada da parede."""
    for k in range(6):
        a = x + 0.05 + (w - 0.1) * k / 5
        d.caixa(a - 0.011, y + 0.02, 0.07, a + 0.011, y + h - 0.02, 0.09, "liso", "#23262c", sem="n")
    for yy in (y + 0.06, y + h * 0.5, y + h - 0.08):
        d.caixa(x - 0.03, yy, 0.0, x + w + 0.03, yy + 0.025, 0.085, "liso", "#23262c", sem="n")


VITRINES = {"farmacia": "vitrine_a", "barbearia": "vitrine_b", "padaria": "vitrine_a", "acai": "vitrine_b"}


def _loja(c, x, w, h, placa, pal):
    """Térreo comercial: porta de enrolar meio aberta, balcão, toldo e letreiro."""
    b, d, r = c.b, c.d, c.r
    f = -0.16
    fechada = r.random() < 0.5
    if fechada and placa in VITRINES:
        b.placa(VITRINES[placa], x + w / 2, h / 2 + 0.22, f, w, h - 0.44, brilho=1.12)
        d.caixa(x, 0.0, f, x + w, 0.44, f + 0.06, "azulejo", 1.0, sem="n")
        for a in (x, x + w / 2 - 0.025, x + w - 0.05):
            d.caixa(a, 0.44, f, a + 0.05, h, f + 0.06, "metal", "#c9ced2", sem="n")
        d.caixa(x, h - 0.06, f, x + w, h, f + 0.06, "metal", "#c9ced2", sem="n")
    elif fechada:
        b.quad((x, h, f), (x + w, h, f), (x + w, 0, f), (x, 0, f), "ondulado", cor(pal[2]) * 1.05, gira=True)
        d.caixa(x, 0.0, f, x + w, 0.08, f + 0.05, "metal", "#6d747c", sem="n")
    else:
        b.quad((x, h, f - 0.5), (x + w, h, f - 0.5), (x + w, 0, f - 0.5), (x, 0, f - 0.5), "vidro", 0.9, 0.85, uv=(0.01, 0.26, 0.74, 0.49))
        for a, t in ((x, 1), (x + w, -1)):
            p = [(a, h, f - 0.5), (a, h, f), (a, 0, f), (a, 0, f - 0.5)]
            b.quad(*(p if t > 0 else [p[1], p[0], p[3], p[2]]), "reboco", 0.7)
        d.caixa(x, h - 0.35, f - 0.05, x + w, h, f, "ondulado", cor(pal[2]), sem="n")
        d.caixa(x + 0.1, 0, f - 0.45, x + w * 0.55, 1.0, f - 0.05, "madeira", "#c89a63", sem="nd")
        for k in range(3):
            d.caixa(x + w * 0.6, 0.7 + k * 0.55, f - 0.48, x + w - 0.1, 0.74 + k * 0.55, f - 0.15, "madeira", "#b98f62", sem="n")
            for q in range(4):
                xx = x + w * 0.63 + q * w * 0.085
                d.caixa(xx, 0.74 + k * 0.55, f - 0.42, xx + w * 0.055, 0.74 + k * 0.55 + r.uniform(0.15, 0.32), f - 0.25, "liso", PALETAS[int(r.integers(12))][0], sem="nd")
    toldo(c, x - 0.15, x + w + 0.15, h + 0.05, 1.25, pal[2])
    if placa:
        lw = min(w + 0.3, 3.0)
        d.caixa(x + w / 2 - lw / 2 - 0.05, h + 0.50, 0, x + w / 2 + lw / 2 + 0.05, h + 0.50 + lw * 0.3 + 0.1, 0.09, "liso", "#2a2c33", sem="n")
        d.placa(placa, x + w / 2, h + 0.55 + lw * 0.15, 0.095, lw, lw * 0.3)


def toldo(c, x0, x1, y, prof, c1, c2="#f6efe0"):
    """Toldo listrado inclinado, com barra."""
    n = max(2, round((x1 - x0) / 0.36))
    q = y - prof * 0.38
    for k in range(n):
        a, b = x0 + (x1 - x0) * k / n, x0 + (x1 - x0) * (k + 1) / n
        cc = c1 if k % 2 == 0 else c2
        c.b.quad((a, y + 0.35, 0.0), (b, y + 0.35, 0.0), (b, q + 0.35, prof), (a, q + 0.35, prof), "liso", cc, dupla=True)
        c.d.quad((a, q + 0.35, prof), (b, q + 0.35, prof), (b, q + 0.17, prof), (a, q + 0.17, prof), "liso", cc, dupla=True)
    c.d.tubo([(x0, q + 0.34, prof), (x1, q + 0.34, prof)], 0.02, 5, "metal", "#8d969c")
    c.convexo([(x0, y + 0.33, 0), (x1, y + 0.33, 0), (x0, q + 0.33, prof), (x1, q + 0.33, prof), (x0, y + 0.26, 0), (x1, y + 0.26, 0), (x0, q + 0.26, prof), (x1, q + 0.26, prof)], "metal")
