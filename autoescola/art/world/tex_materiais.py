"""Superfícies contínuas, todas calculadas (nenhuma foto): devolvem
(cor sRGB, altura 0..1, rugosidade, força do relevo)."""
import numpy as np

from tecido import borrar, celulas, cor, fractal, grao, mistura, nuvem, suave


def liso(n):
    m = fractal(n, 3, 1)
    a = 0.93 + (m - 0.5) * 0.06 + (grao(n, 2, 1.2) - 0.5) * 0.03
    return np.repeat(a[..., None], 3, 2), grao(n, 3, 2.0), 0.7, 0.4


def asfalto(n):
    brita, tom = celulas(n, 150, 4, 0.15)
    pedra = suave(0.04, 0.3, brita)
    m, fino = fractal(n, 2, 5), grao(n, 6, 0.7)
    claro = (tom > 0.86) * pedra
    a = 0.275 + (tom - 0.5) * 0.07 * pedra + claro * 0.035 + (m - 0.5) * 0.05 + (fino - 0.5) * 0.05
    c = a[..., None] * np.array([1.0, 1.0, 1.02])
    # Remendo de trinca selada, bem discreto.
    t = np.abs(nuvem(n, 3, 9) - 0.5)
    trinca = (1 - suave(0.0, 0.006, t)) * suave(0.62, 0.75, nuvem(n, 2, 10))
    c = c * (1 - 0.35 * trinca[..., None])
    return c, pedra * 0.7 + fino * 0.3 - trinca * 0.4, 0.88 + (m - 0.5) * 0.08, 1.3


def concreto(n):
    m, g = fractal(n, 3, 21, 5), grao(n, 22, 0.8)
    a = 0.66 + (m - 0.5) * 0.12 + (g - 0.5) * 0.05
    poros = grao(n, 23, 1.6) > 0.965
    a = a - poros * 0.10
    y, x = np.mgrid[0:n, 0:n] / n
    junta = np.minimum(np.abs(x - 0.5) * 2 % 1, 1)
    d = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) * 4.0
    j = 1 - suave(0.006, 0.016, d)
    a = a * (1 - 0.35 * j)
    return a[..., None] * cor("#fffaf0"), m * 0.3 - j - poros * 0.5, 0.85, 1.0


def ladrilho(n):
    """Calçada de ladrilho hidráulico: placas de 20 cm com frisos."""
    q = 15
    u = (np.arange(n) + 0.5) / n * q
    x, y = np.meshgrid(u, u)
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x % 1, y % 1
    r = np.random.default_rng(31).random((q, q))[iy, ix]
    borda = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    junta = 1 - suave(0.015, 0.05, borda)
    gira = (ix + iy) % 2 == 0
    k = np.where(gira, fx, fy)
    friso = suave(0.25, 0.75, np.abs((k * 4 % 1) - 0.5) * 2) * (borda > 0.09)
    m, g = fractal(n, 3, 32), grao(n, 33, 0.8)
    a = 0.60 + (r - 0.5) * 0.10 + (m - 0.5) * 0.12 + (g - 0.5) * 0.05 - friso * 0.035
    a = a * (1 - 0.42 * junta)
    c = a[..., None] * mistura("#fff6e8", "#f2f4f6", m)
    return c, (1 - junta) * 0.8 - friso * 0.35 + g * 0.05, 0.9, 1.6


def reboco(n):
    m, g = fractal(n, 2, 41, 5), grao(n, 42, 1.0)
    esc = borrar(grao(n, 43), 1.5)
    a = 0.90 + (m - 0.5) * 0.10 + (g - 0.5) * 0.04
    return np.repeat(a[..., None], 3, 2), esc * 0.6 + g * 0.4, 0.86, 0.9


def bloco(n):
    """Bloco cerâmico de 9 furos com a massa à mostra: o muro sem reboco."""
    lin, col = 8, 4
    u = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(u * col, u * lin)
    iy = y.astype(int)
    x = (x + 0.5 * (iy % 2)) % col
    ix = x.astype(int)
    fx, fy = x % 1, y % 1
    r = np.random.default_rng(51).random((lin, col))[iy, ix]
    m, g = fractal(n, 5, 52), grao(n, 53, 0.9)
    ond = (nuvem(n, 24, 54) - 0.5) * 0.05
    bx, by = np.minimum(fx, 1 - fx) * 2 + ond, np.minimum(fy, 1 - fy) + ond
    peca = suave(0.05, 0.11, bx) * suave(0.05, 0.11, by)
    risco = suave(0.3, 0.7, np.abs((fy * 7 % 1) - 0.5) * 2) * 0.05
    t = cor("#b8603a") * (0.84 + 0.30 * r[..., None]) * (0.86 + 0.26 * m[..., None]) - risco[..., None]
    massa = cor("#a79c8e") * (0.82 + 0.3 * g[..., None])
    return t * peca[..., None] + massa * (1 - peca[..., None]), peca * 0.8 - risco * 2 + g * 0.15, 0.92, 2.2


def telha(n):
    """Telha cerâmica capa e canal: colunas de meia-cana e fiadas sobrepostas."""
    col, fia = 10, 6
    u = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(u * col, u * fia)
    ix, iy = x.astype(int), y.astype(int)
    fx, fy = x % 1, y % 1
    r = np.random.default_rng(61).random((fia, col))[iy, ix]
    capa = np.sqrt(np.clip(1 - ((fx - 0.5) / 0.36) ** 2, 0, 1))
    canal = (np.abs(fx - 0.5) > 0.36) * np.clip((np.abs(fx - 0.5) - 0.36) / 0.14, 0, 1) * -0.35
    h = capa * 0.8 + canal + fy * 0.25
    m, g = fractal(n, 4, 62), grao(n, 63, 0.9)
    c = mistura("#a05a3c", "#cc8559", r) * (0.80 + 0.30 * m[..., None]) * (0.95 + 0.1 * g[..., None])
    limo = suave(0.62, 0.85, fractal(n, 9, 64)) * 0.30
    c = c * (1 - limo[..., None]) + cor("#5d5646") * limo[..., None]
    sombra = (0.60 + 0.40 * suave(-0.25, 0.6, capa + canal)) * (0.62 + 0.38 * suave(0.0, 0.10, fy))
    return c * sombra[..., None], h, 0.88, 5.0


def grama(n):
    r = np.random.default_rng(71)
    a = np.full((n, n), 0.0)
    # Fios curtos: traços claros e escuros em várias direções.
    from PIL import Image, ImageDraw
    im = Image.new("L", (n, n), 118)
    d = ImageDraw.Draw(im)
    for _ in range(26000):
        x, y, t, L = r.uniform(0, n), r.uniform(0, n), r.uniform(0, 6.28), r.uniform(5, 15)
        v = int(np.clip(r.normal(126, 40), 25, 235))
        x1, y1 = x + np.cos(t) * L, y + np.sin(t) * L
        for ox in (0, -n, n):
            for oy in (0, -n, n):
                if -20 < x + ox < n + 20 and -20 < y + oy < n + 20:
                    d.line((x + ox, y + oy, x1 + ox, y1 + oy), fill=v, width=1 if L < 11 else 2)
    a = np.asarray(im, float) / 255
    m = fractal(n, 3, 72)
    c = mistura("#2b3f1c", "#6f7f42", np.clip(a * 0.9 + (m - 0.5) * 0.25, 0, 1))
    seco = suave(0.60, 0.95, fractal(n, 4, 73)) * 0.4
    c = c * (1 - seco[..., None]) + (cor("#a59658") * (0.6 + 0.6 * a[..., None])) * seco[..., None]
    return c, a, 0.95, 1.6


def terra(n):
    m, g = fractal(n, 3, 81, 5), grao(n, 82, 1.0)
    d, t = celulas(n, 60, 83, 0.1)
    seixo = (t > 0.88) * suave(0.10, 0.4, d)
    c = mistura("#8a5a38", "#bd8556", m) * (0.9 + 0.2 * g[..., None])
    c = c * (1 - 0.6 * seixo[..., None]) + cor("#b9a48c") * 0.6 * seixo[..., None]
    return c, m * 0.4 + g * 0.25 + seixo * 0.8, 0.95, 1.8


def chapa(n):
    """Telha metálica trapezoidal."""
    u = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(u * 10, u)
    f = np.abs((x % 1) - 0.5) * 2
    h = suave(0.35, 0.62, f)
    m = fractal(n, 3, 91)
    esc = suave(0.55, 0.9, fractal(n, 3, 92)) * 0.10
    a = 0.80 + (h - 0.5) * 0.10 + (m - 0.5) * 0.07 - esc
    a = a * (1 - 0.18 * (1 - suave(0.0, 0.05, np.abs(f - 0.48))))
    par = ((x % 5) - 2.5) ** 2 + (((y * 4) % 1 - 0.5) * 2.4) ** 2 < 0.012
    a = np.where(par, a * 0.6, a)
    return np.repeat(a[..., None], 3, 2), h, 0.45 + m * 0.15, 3.2


def madeira(n):
    q = 8
    u = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(u, u * q)
    iy = y.astype(int)
    r = np.random.default_rng(101)
    tom, des = r.random(q)[iy], r.random(q)[iy]
    veio = nuvem(n, 5, 102)
    fino = np.asarray(borrar(np.repeat(r.normal(size=(n, 1)), n, 1), 0.7))
    fino = (fino - fino.min()) / np.ptp(fino)
    w = np.sin((y % 1 + des * 7 + veio * 1.2) * 26) * 0.5 + 0.5
    c = mistura("#8a6644", "#c39a6b", np.clip(tom * 0.5 + w * 0.22 + fino * 0.3, 0, 1))
    junta = 1 - suave(0.02, 0.06, np.minimum(y % 1, 1 - y % 1))
    return c * (1 - 0.6 * junta[..., None]), (1 - junta) + fino * 0.25, 0.75, 1.4


def mosaico(n):
    """Pedra portuguesa da praça: losangos claros e escuros."""
    d, t = celulas(n, 64, 111, 0.55)
    u = (np.arange(n) + 0.5) / n * 4
    x, y = np.meshgrid(u, u)
    ond = (nuvem(n, 40, 112) - 0.5) * 0.05
    los = np.abs(x % 1 - 0.5) + np.abs(y % 1 - 0.5) + ond
    escuro = ((los < 0.22) | ((los > 0.40) & (los < 0.47))).astype(float)
    c = mistura("#cfc8ba", "#4a4a4e", escuro) * (0.82 + 0.30 * t[..., None])
    j = 1 - suave(0.03, 0.14, d)
    return c * (1 - 0.40 * j[..., None]), 1 - j + t * 0.2, 0.75, 1.6


def barranco(n):
    m, f = fractal(n, 2, 121, 6), fractal(n, 9, 122, 5)
    y = np.mgrid[0:n, 0:n][0] / n
    faixa = nuvem(n, 3, 123) * 0.4 + np.abs(((y * 5 + m * 0.8) % 1) - 0.5)
    c = mistura("#6e4a35", "#b98a62", np.clip(f * 0.7 + faixa * 0.4, 0, 1))
    cinza = suave(0.55, 0.75, m)
    c = c * (1 - 0.5 * cinza[..., None]) + mistura("#6d6a64", "#a5a097", f) * 0.5 * cinza[..., None]
    return c, f * 0.7 + faixa * 0.4, 0.95, 4.0


def pedras(n):
    """Paralelepípedo."""
    lin, col = 20, 12
    u = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(u * col, u * lin)
    ond = nuvem(n, 10, 131) - 0.5
    y = (y + ond * 0.30) % lin
    iy = y.astype(int)
    x = (x + 0.5 * (iy % 2) + (nuvem(n, 12, 132) - 0.5) * 0.25) % col
    ix = x.astype(int)
    r = np.random.default_rng(133).random((lin, col))[iy, ix]
    fx, fy = x % 1, y % 1
    b = np.minimum(np.minimum(fx, 1 - fx) * 1.6, np.minimum(fy, 1 - fy))
    p = suave(0.03, 0.22, b)
    g, m = grao(n, 134, 0.9), fractal(n, 3, 135)
    c = mistura("#7d7770", "#a39a8d", r) * (0.86 + 0.2 * g[..., None]) * (0.85 + 0.3 * m[..., None])
    return c * p[..., None] + cor("#5b5145") * (1 - p[..., None]), p + g * 0.12, 0.85, 3.0


def tinta(n):
    """Tinta de demarcação gasta: a brita aparece nos pontos altos."""
    d, t = celulas(n, 150, 141, 0.15)
    gasto = suave(0.66, 0.92, fractal(n, 5, 142)) * suave(0.35, 0.8, t)
    fino = suave(0.93, 0.99, grao(n, 143, 0.8))
    a = 0.95 + (fractal(n, 3, 144) - 0.5) * 0.07
    a = a * (1 - 0.55 * gasto) * (1 - 0.35 * fino)
    return np.repeat(a[..., None], 3, 2), suave(0.04, 0.3, d) * 0.5, 0.7, 0.8


def sombra(n):
    """Mancha do ambiente: quebra a repetição de longe (lida no espaço do mundo)."""
    a = 0.5 + (fractal(n, 3, 151, 6) - 0.5) * 0.55
    return np.repeat(a[..., None], 3, 2), a, 1.0, 0.0


TODOS = (liso, asfalto, concreto, ladrilho, reboco, bloco, telha, grama, terra, chapa, madeira, mosaico, barranco, pedras, tinta, sombra)
