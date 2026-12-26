"""Vila Tombo: quarteirão dos telhados, a trilha de parkour.

Medidas pensadas para o personagem: vãos de 3 a 4,5 m, subidas de 1 a 3 m,
bordas de salto lisas (sem mureta) e sempre um caminho mais fácil ao lado.
"""
import math

import numpy as np

import kit_casas as kc
import kit_rua as k
from geo import cor

Y = 0.15
# nome: (x0, z0, x1, z1, altura do topo em relação à calçada, paleta, andares, lojas)
PREDIOS = {
    "t1": (-14.0, 39.0, -2.5, 57.0, 4.0, 4, 1, {"n": ["lanches", "mercadinho"]}),
    "t2": (0.5, 39.0, 12.5, 57.0, 5.0, 2, 1, {"n": ["padaria", "farmacia"]}),
    "t3": (16.0, 39.0, 27.0, 57.0, 6.5, 1, 2, {"n": ["boteco"]}),
    "t4": (27.0, 39.0, 40.0, 57.0, 9.5, 9, 3, {"n": ["barbearia", "acai"]}),
    "t5": (44.5, 39.0, 54.0, 57.0, 8.5, 3, 2, {"n": ["mercadinho"]}),
    "t6": (54.0, 39.0, 65.5, 57.0, 11.5, 6, 3, {"n": ["farmacia", "lanches"]}),
    "t7": (52.0, 61.0, 65.5, 81.5, 10.5, 5, 3, {"s": ["boteco", "acai"]}),
    "t8": (37.0, 61.0, 48.0, 81.5, 10.5, 10, 3, {"s": ["padaria"]}),
    "t9": (26.5, 61.0, 34.0, 81.5, 8.0, 0, 2, {"s": ["lanches"]}),
    "t9b": (19.5, 61.0, 26.5, 81.5, 4.0, 7, 1, {"s": ["borracharia"]}),
    "t10": (4.0, 61.0, 19.5, 81.5, 8.0, 11, 2, {"s": ["mercadinho", "farmacia"]}),
    "t11": (-14.0, 61.0, 0.0, 81.5, 6.0, 8, 2, {"s": ["barbearia", "padaria"]}),
}


def predio(c, x0, z0, x1, z1, H, pal, andares, lojas):
    r, b, d = c.r, c.b, c.d
    cp, cm, cf, cb = kc.PALETAS[pal]
    pe = H / andares
    c.suja(0.0)
    lados = {"s": (x0, z1, 0, x1 - x0), "n": (x1, z0, 180, x1 - x0), "e": (x1, z1, 90, z1 - z0), "w": (x0, z0, -90, z1 - z0)}
    for f, (ox, oz, ang, w) in lados.items():
        rua = f in lojas
        with c.em(ox, Y, oz, ry=ang):
            for n in range(andares):
                y0, y1 = n * pe, (n + 1) * pe
                vaos, tipos = [], []
                nomes = lojas.get(f, []) if n == 0 else []
                if nomes:
                    m = len(nomes)
                    for q, nome in enumerate(nomes):
                        lw = min(3.4, w / m - 1.4)
                        cx = w * (q + 0.5) / m
                        vaos.append((cx - lw / 2, 0.0, lw, min(2.6, pe - 0.9)))
                        tipos.append(nome)
                else:
                    m = max(1, int(w / (2.7 if rua else 4.6)))
                    for q in range(m):
                        cx = w * (q + 0.5) / m
                        if n == 0 and q == m // 2:
                            vaos.append((cx - 0.5, 0.0, 1.0, 2.2))
                            tipos.append("porta")
                        elif rua and n == 1 and pe > 2.9 and andares > 1 and q % 2 == 0:
                            vaos.append((cx - 0.55, y0 + 0.06, 1.1, 2.15))
                            tipos.append("alta")
                        else:
                            vaos.append((cx - 0.5, y0 + 0.95, 1.0, min(1.3, pe - 1.5)))
                            tipos.append("janela")
                kc.parede(b, 0, y0 - (0.3 if n == 0 else 0), w, y1, vaos, "reboco", cp, c_vao=cm, div=2.6)
                for v, t in zip(vaos, tipos):
                    if t == "janela":
                        kc.janela(b, d, r, *v, cm, cf, folhas=rua and r.random() < 0.4, simples=not rua)
                    elif t == "porta":
                        kc.porta_falsa(b, d, *v, cm, cf, bandeira=False)
                    elif t == "alta":
                        kc.janela(b, d, r, *v, cm, cf, folhas=False)
                        kc.sacada(c, v[0] - 0.55, v[0] + v[2] + 0.55, v[1], 0.8, cm)
                    else:
                        kc._loja(c, v[0], v[2], v[3], t, kc.PALETAS[pal])
                if n:
                    d.caixa(-0.01, y0 - 0.1, 0, w + 0.01, y0 + 0.06, 0.06, "liso", cm, sem="n")
            d.caixa(0, H - 0.22, 0, w, H, 0.05, "liso", cm, sem="n")
            if not nomes and not rua:
                d.caixa(0, 0, 0, w, 0.5, 0.02, "reboco", cb, sem="nd")
            if not rua and m > 1:
                for q in range(1, m):                       # cartazes colados entre as janelas
                    if (int(x0) + q + ord(f)) % 3:
                        with c.em(w * q / m, 1.35, 0.012, rz=((q * 37 + int(z0)) % 9) - 4):
                            d.placa(("cartaz_d", "cartaz_e")[(q + int(x1)) % 2], 0, 0, 0, 0.74, 1.10)
            if not rua and r.random() < 0.8:
                # Descida de água e ar-condicionado na lateral.
                xx = w * r.uniform(0.12, 0.3)
                d.tubo([(xx, 0.1, 0.09), (xx, H - 0.1, 0.09)], 0.055, 6, "metal", "#cfd4d6")
                if andares > 1:
                    k.ar_condicionado(c, w * 0.5 + 1.4, pe + 0.4, 0.2)
    c.suja(None)
    b.quad((x0, Y + H, z0), (x1, Y + H, z0), (x1, Y + H, z1), (x0, Y + H, z1), "concreto", 0.98, div=3.2)
    c.colisor(x0, -0.2, z0, x1, Y + H, z1, "concrete")


def alvo_chao(c, x, y, z, r=1.1):
    """Marca pintada na laje: mostra por onde a trilha passa."""
    with c.em(x, y + 0.012, z):
        c.d.disco(r, 0, 20, "placas", recorte="alvo")


def seta(c, x, y, z, yaw, s=1.1):
    """Seta pintada no chão. yaw 0 aponta para -Z."""
    with c.em(x, y + 0.012, z, ry=yaw + 90, rx=-90):
        c.d.placa("seta", 0, 0, 0, s, s)


def montar(c):
    T = {n: Y + p[4] for n, p in PREDIOS.items()}
    for p in PREDIOS.values():
        predio(c, *p)
    m = lambda x0, z0, x1, z1, y, h=0.5: k.mureta(c, x0, z0, x1, z1, y, h)
    # --- t1: partida
    y = T["t1"]
    m(-14, 39, -13.84, 57, y)
    m(-13.84, 39, -2.5, 39.16, y)
    k.casinha(c, -13.4, 53.2, -10.6, 56.4, y, 2.4, "#fbf3df")
    k.varal(c, -9.4, -4.2, y, 55.4, 6)
    k.caixa_dagua(c, -12.4, y, 41, 0.6)
    c.marca("spawn_telhados", -10.5, y + 0.05, 48.5, -90)
    c.objeto("cadeira", -8.6, y, 41.3, 200)
    c.objeto("mesa", -7.2, y, 41.2, 0)
    c.objeto("cadeira", -5.8, y, 41.2, 160)
    c.objeto("vaso", -3.4, y, 40.0)
    with c.em(-14, Y, 46, ry=-90):
        c.escada_mao(0, 0, 0, 4.0)
    seta(c, -5, y, 48.5, -90)
    # --- t2: plataforma de impulso na beira leste
    y = T["t2"]
    m(0.5, 39, 12.5, 39.16, y)
    c.solido(9.4, y, 45.5, 12.5, y + 0.9, 51.5, "tijolo", 1.0, "concrete", sem="d")
    k.painel_solar(c, 2.2, y, 42.2, 4)
    k.ar_condicionado(c, 3.0, y, 55.6)
    k.antena(c, 1.4, y, 40.2, 20)
    alvo_chao(c, 5.5, y, 48.5)
    c.zona("telhados_1", 5.5, y + 1.75, 48.5, 5, 3.5, 7)
    seta(c, 10.9, y + 0.9, 48.5, -90)
    for z in (46, 47):
        c.solido(8.2, y, z - 0.35, 9.4, y + 0.45, z + 0.35, "madeira", "#d8b584", "wood", b=0.02)
    # --- t3 -> t4: parede de 3 m, com caixas de apoio e escada de mão
    y = T["t3"]
    m(16, 39, 27, 39.16, y)
    m(16, 56.84, 27, 57, y)
    k.cano(c, [(17.5, y + 0.35, 56.2), (25.8, y + 0.35, 56.2)], 0.11)
    k.caixa_dagua(c, 18.4, y, 42, 0.5)
    c.solido(24.4, y, 43.0, 27, y + 1.35, 45.4, "reboco", "#4a7f8c", "concrete", sem="de")
    c.escada_mao(27 - 0.02 - 0.0, y, 54.0, 3.0, yaw=-90)
    seta(c, 22, y, 48.5, -90)
    # --- t4: topo com tábua e casinha
    y = T["t4"]
    m(27, 39, 40, 39.16, y)
    m(27, 56.84, 40, 57, y)
    k.casinha(c, 29, 40.2, 32.4, 43.6, y, 2.5, "#f2d16a")
    k.vergalhao(c, 27.5, y, 39.6)
    k.vergalhao(c, 39.5, y, 39.6)
    k.varal(c, 28.5, 34, y, 55.6, 6)
    alvo_chao(c, 34, y, 48.5)
    c.zona("telhados_2", 34, y + 1.75, 48.5, 6, 3.5, 8)
    k.cano(c, [(39.2, y - 0.6, 43.6), (45.0, y - 0.6, 43.6)], 0.09, "#ffc21a")
    seta(c, 38, y, 48.5, -90)
    # --- t5 -> t6: caixa-d'água vira degrau
    y = T["t5"]
    m(44.5, 39, 54, 39.16, y)
    m(44.5, 56.84, 54, 57, y)
    c.solido(51.6, y, 45.8, 54, y + 1.2, 49.2, "tijolo", 1.0, "concrete", sem="de")
    k.ar_condicionado(c, 45.6, y, 55.4, 90)                # fora da linha da corrida
    k.antena(c, 45.4, y, 40, 60, True)
    k.painel_solar(c, 46, y, 42, 3)
    alvo_chao(c, 48.2, y, 48.5)
    c.zona("telhados_3", 48.2, y + 1.75, 48.5, 5, 3.5, 8)
    c.escada_mao(54 - 0.02, y, 53.6, 3.0, yaw=-90)
    # --- t6: o topo
    y = T["t6"]
    m(65.34, 39, 65.5, 57, y)
    m(54, 39, 65.34, 39.16, y)
    k.caixa_dagua(c, 63.6, y, 41, 1.2)
    k.casinha(c, 55.2, 40.0, 58.6, 43.4, y, 2.6, "#e98a9c")
    k.antena(c, 60.5, y, 40.2, 10)
    alvo_chao(c, 59.5, y, 50)
    c.zona("telhados_4", 59.5, y + 1.75, 50, 7, 3.5, 8)
    seta(c, 58.5, y, 55.2, 180)
    # --- t7 -> t8: vão com tábua
    y = T["t7"]
    m(65.34, 61, 65.5, 81.5, y)
    m(52, 81.34, 65.34, 81.5, y)
    k.varal(c, 58.5, 64, y, 77.5, 6)
    k.ar_condicionado(c, 64.2, y, 66, 90)
    c.objeto("sofa", 60.4, y, 74, 90)
    c.objeto("caixa_papelao", 63.6, y, 63.2, 12)
    k.tabua(c, 47.4, 65.2, 52.6, 65.2, y - 0.02, larg=0.42)
    seta(c, 55, y, 70, 90)
    y = T["t8"]
    m(37, 81.34, 48, 81.5, y)
    m(37, 61, 48, 61.16, y)
    k.painel_solar(c, 40, y, 64, 4)
    k.casinha(c, 43.6, 76.8, 47, 80.4, y, 2.4, "#7fc3dd")
    alvo_chao(c, 42.5, y, 70.5)
    c.zona("telhados_5", 42.5, y + 1.75, 70.5, 6, 3.5, 8)
    seta(c, 38.6, y, 70.5, 90)
    # --- t9: poço com o corredor de corrida na parede
    y = T["t9"]
    m(26.5, 81.34, 34, 81.5, y)
    m(26.5, 61, 34, 61.16, y)
    seta(c, 29, y, 70.5, 90)
    low = T["t9b"]
    for z, s in ((68.6, -1), (72.4, 1)):
        a, b = (z - 0.3, z) if s < 0 else (z, z + 0.3)
        c.solido(19.5, low, a, 26.5, y + 3.2, b, "reboco", "#f07d2a", "concrete", sem="d", div=2.4)
        with c.em(23, y + 1.35, b + 0.006 if s < 0 else a - 0.006, ry=0 if s < 0 else 180):
            c.d.placa("faixa", 0, 0, 0, 6.6, 0.55)
    c.escada_mao(26.5 - 0.02, low, 70.5, 4.0, yaw=-90)
    # Quem cair no poço sai pelo degrau: 1,4 m e depois 2,6 m.
    c.solido(19.5, low, 69.2, 21.0, low + 1.4, 71.8, "tijolo", 1.0, "concrete", sem="dw")
    k.caixa_dagua(c, 21.4, low, 65, 0.4)
    c.objeto("caixa_papelao", 22.6, low, 70.1, 10)
    c.objeto("caixa_papelao", 23.4, low, 70.9, 40)
    c.objeto("caixa_papelao", 23.0, low, 71.7, 70)
    # --- t10
    y = T["t10"]
    m(4, 81.34, 19.5, 81.5, y)
    m(4, 61, 19.5, 61.16, y)
    k.casinha(c, 14.6, 62, 18.4, 65.6, y, 2.6, "#b4c654")
    k.cano(c, [(7, y + 0.3, 76.5), (16.5, y + 0.3, 76.5)], 0.1)
    k.cano(c, [(7, y + 0.3, 77.3), (16.5, y + 0.3, 77.3)], 0.1, "#e8793a")
    k.varal(c, 6, 11.5, y, 64, 6)
    alvo_chao(c, 14.5, y, 70.5)
    c.zona("telhados_6", 14.5, y + 1.75, 70.5, 7, 3.5, 8)
    seta(c, 6.2, y, 70.5, 90)
    c.objeto("vaso", 12.6, y, 79.6)
    c.objeto("cadeira", 9.2, y, 79.2, 20)
    # --- t11: chegada com arco
    y = T["t11"]
    m(-14, 61, -13.84, 81.5, y)
    m(-13.84, 81.34, 0, 81.5, y)
    m(-13.84, 61, 0, 61.16, y)
    alvo_chao(c, -8.5, y, 70.5, 1.8)
    for z in (67.6, 73.4):
        c.solido(-8.7, y, z - 0.15, -8.3, y + 3.2, z + 0.15, "metal", "#ffc21a", "metal", b=0.02)
    c.b.caixa(-8.65, y + 3.0, 67.4, -8.35, y + 3.9, 73.6, "liso", "#1c1e25", b=0.02)
    with c.em(-8.34, y + 3.45, 70.5, ry=90):
        c.d.placa("telhados", 0, 0, 0, 5.6, 0.7)
    c.zona("telhados_fim", -8.5, y + 1.75, 70.5, 5, 3.5, 7)
    k.caixa_dagua(c, -12.2, y, 63, 0.6)
    c.objeto("melancia", -11.6, y, 74.5)
    c.objeto("mesa", -11.4, y, 76.6)
    c.objeto("cadeira", -12.8, y, 76.6, -90)
    c.objeto("cadeira", -10.0, y, 76.6, 90)
    for z0, z1 in ((63, 78),):
        k.bandeirinhas(c, (-13.8, y + 2.9, z0), (0, y + 2.4, z0 + 2), 0.05)
        k.bandeirinhas(c, (-13.8, y + 2.9, z1), (0, y + 2.4, z1 - 2), 0.05)
    # --- viela entre as fileiras: varais, murais e tralha
    for x, w, h, nome in ((22, 5.5, 3.8, 0), (-8, 6.0, 3.0, 2), (60, 6.5, 4.5, 1)):
        with c.em(x, Y + 0.4 + h / 2, 61 - 0.012, ry=180):
            u, v = (nome % 2) * 0.5, (nome // 2) * 0.5
            c.d.quad((-w / 2, h / 2, 0), (w / 2, h / 2, 0), (w / 2, -h / 2, 0), (-w / 2, -h / 2, 0), "mural", uv=(u + 0.002, v + 0.002, u + 0.498, v + 0.498))
    for x in (-6, 8, 21, 33, 47, 59):
        k.fio(c, (x, Y + 4.0, 57), (x + 1.5, Y + 3.8, 61), 0.04, 0.012, 5)
    for x, id in ((-3, "caixa_papelao"), (6, "lixeira"), (20, "caixote"), (21.2, "caixote"), (31, "lixeira"), (39, "pneu"), (50, "caixote_g"), (55, "lixeira"), (62, "barril")):
        c.objeto(id, x, Y, 58.0 if c.r.random() < 0.5 else 60.0, c.r.uniform(0, 90))
    with c.em(54.0, Y, 57.02):
        c.escada_mao(-5, 0, 0, 8.5)
    c.escada_mao(-7, Y, 61 - 0.02, 6.0, yaw=180)
