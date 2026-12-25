"""Danças originais do TOMBO. Chaves em batidas; ver emotes_rig.py."""
from emotes_rig import Clipe


def passinho():
    """Funk carioca: base baixa, pés que cruzam e torcem, ombro solto."""
    c = Clipe("Danca_Passinho", 3.7, True, 8, solto=0.7, estab=0.75, desliza=True)
    aberto, fora = 0.13, 0.05
    for i in range(4):          # abre / cruza a direita na frente / abre / cruza a esquerda
        t = i
        d = i % 2 == 0
        g = 1 if d else -1
        c.k(t, q=(0, 0, -0.115), qr=(0, 6, 0), col=(0, 10, 0), cab=(0, -4, 0),
            pl=(aberto, 0, 0, 30, 0), pr=(aberto, 0, 0, 30, 0))
        c.k(t + 0.25, q=(0.02 * g, 0, -0.055))
        c.k(t + 0.5, q=(0.045 * g, 0.01, -0.10), qr=(16 * g, 6, -7 * g), col=(-24 * g, 9, 9 * g), cab=(8 * g, 2, -8 * g))
        frente, tras = ("pr", "pl") if d else ("pl", "pr")
        c.k(t + 0.25, **{frente: (0.0, 0.10, 0.085, 0, 10), tras: (0.07, -0.02, 0, 8, 18)})
        c.k(t + 0.5, **{frente: (-0.15, 0.13, 0, -14, 0), tras: (fora, -0.05, 0, 34, 24)})
        c.k(t + 0.75, **{frente: (0.02, 0.09, 0.07, 10, 8), tras: (0.09, -0.02, 0, 20, 10)})
        a, b = ("bl", "br") if d else ("br", "bl")
        c.k(t, b=(62, -42, -28, 8))
        c.k(t + 0.5, **{a: (20, -18, -58, 34), b: (118, -38, 40, -22)})
        c.k(t, o=(6, 0))
        c.k(t + 0.5, **{"o" + a[1]: (14, 6), "o" + b[1]: (-4, -6)})
    # Segunda metade: calcanhar e ponta deslizando, joelhos batendo para dentro.
    for i in range(8):
        t = 4 + i * 0.5
        dentro = i % 2 == 1
        g = 1 if (i // 2) % 2 == 0 else -1
        c.k(t, q=(0.075 * g * (0.4 if dentro else 1), 0, -0.135 if dentro else -0.085), qr=(9 * g, 5, 6 * g), col=(-16 * g, 12, -11 * g), cab=(0, -3, 7 * g),
            pl=(0.14, 0, 0, -24 if dentro else 40, 16 if dentro else 0), pr=(0.14, 0, 0, -24 if dentro else 40, 16 if dentro else 0),
            j=(-10 if dentro else 38, 0))
        alto, baixo = ("bl", "br") if g > 0 else ("br", "bl")
        c.k(t, **{alto: (74, 14, -10, 66 if dentro else 42), baixo: (64, -52, 24, -34 if dentro else -14)})
        c.k(t, o=(12 if dentro else 0, 0))
    c.k(0, j=(30, 0)).k(3.75, j=(30, 0))
    c.k(0, m="solta", x=(-20, 12)).k(4.0, x=(-30, 24)).k(4.5, x=(-30, -10)).k(5, x=(-30, 24)).k(5.5, x=(-30, -10)).k(6, x=(-30, 24)).k(6.5, x=(-30, -10)).k(7, x=(-30, 20))
    return c


def forro():
    """Dois pra lá, dois pra cá, com um par imaginário e o quadril marcando."""
    c = Clipe("Danca_Forro", 4.2, True, 8, solto=0.8, estab=0.7)
    larg = 0.24
    # x acumulado do corpo e de cada pé: L abre, R junta, L abre, R toca.
    c.k(0, q=(-0.12, 0, -0.045), qr=(0, 3, -10), col=(4, 3, 12), pl=(-0.10, 0, 0, 14, 0), pr=(0.17, 0, 0, 12, 14))
    c.k(0.5, q=(-0.07, 0, -0.03), pl=(0.05, 0.02, 0.055, 14, 8))
    c.k(1, q=(0.0, 0, -0.055), qr=(6, 3, 12), col=(-8, 3, -15), pl=(0.12, 0.01, 0, 14, 0), pr=(0.17, 0, 0, 12, 20))
    c.k(1.5, q=(0.04, 0, -0.028), pr=(0.06, 0.02, 0.05, 12, 10))
    c.k(2, q=(0.05, 0, -0.05), qr=(-4, 3, -12), col=(7, 3, 15), pr=(-0.03, 0.01, 0, 12, 0), pl=(0.12, 0.01, 0, 14, 18))
    c.k(2.5, q=(0.09, 0, -0.03), pl=(0.22, 0.02, 0.05, 14, 8))
    c.k(3, q=(0.13, 0, -0.06), qr=(7, 3, 13), col=(-9, 3, -16), pl=(0.17 + larg / 4, 0, 0, 14, 0), pr=(-0.03, 0.01, 0, 12, 22))
    c.k(3.5, q=(0.135, 0, -0.03), pr=(-0.13, 0.05, 0.06, 12, 14))
    c.espelha(4)
    # A segunda metade parte de onde a primeira parou; braços do par não espelham.
    for t in (0, 1, 2, 3, 4, 5, 6, 7):
        s = 1 if t % 2 else -1
        c.k(t, bl=(72, 4 + 5 * s, 34, 32 + 5 * s), br=(48, -34 + 4 * s, -42, -8 + 3 * s), cab=(14 if t < 4 else 8, 0, 6 * s))
        c.ch["bl"].pop(round(t + 0.5, 4), None)
    c.k(0, xl=(-10, 10), xr=(-60, 14), ml="chama", mr="plana", j=(20, 0))
    return c


def samba():
    """Samba no pé: três passos por tempo, quadril rápido e braços abertos."""
    c = Clipe("Danca_Samba", 2.4, True, 4, solto=0.6, estab=0.85, desliza=True)
    for i in range(2):
        t = i
        g = 1 if i == 0 else -1
        f, p = ("pl", "pr") if g > 0 else ("pr", "pl")
        c.k(t, **{f: (0.02, 0.10, 0, 16, 0), p: (0.05, -0.05, 0, 26, 34)})
        c.k(t + 0.18, **{f: (0.05, 0.04, 0, 20, 12), p: (0.04, 0.0, 0.045, 24, 24)})
        c.k(t + 0.36, **{f: (0.05, -0.10, 0, 28, 38), p: (0.03, 0.05, 0, 16, 0)})
        c.k(t + 0.62, **{f: (0.04, -0.05, 0, 26, 30), p: (0.03, 0.03, 0, 18, 6)})
        c.k(t + 0.82, **{f: (0.05, 0.0, 0.05, 24, 26), p: (0.03, 0.08, 0.03, 16, 6)})
        c.k(t, q=(0.045 * g, 0.01, -0.050), qr=(12 * g, 4, 12 * g), col=(-14 * g, -2, -15 * g))
        c.k(t + 0.36, q=(-0.035 * g, 0, -0.030), qr=(-10 * g, 4, -11 * g), col=(10 * g, -2, 13 * g))
        c.k(t + 0.66, q=(0.03 * g, 0, -0.045), qr=(8 * g, 4, 9 * g), col=(-9 * g, -2, -11 * g))
        c.k(t, cab=(10 * g, -3, 6 * g))
        a, b = ("bl", "br") if g > 0 else ("br", "bl")
        c.k(t, **{a: (62, -4, 30, 30), b: (98, -34, 72, 0)})
        c.k(t + 0.5, **{a: (74, -14, 48, 16), b: (92, -26, 62, 10)})
    for ch in c.ch.values():
        for t in [x for x in ch if x < 2]:
            ch[round(t + 2, 4)] = ch[t].copy()
    c.k(0, x=(30, -12), m="aberta", o=(4, 0), j=(26, 0))
    return c


def galinha():
    """Engraçada: galinha preocupada, cotovelo batendo, pescoço bicando e joelho mole."""
    c = Clipe("Danca_Galinha", 3.2, True, 8, solto=0.7, estab=0.3)
    for i in range(8):
        t = i
        g = 1 if i % 2 == 0 else -1
        virada = 18 if i < 4 else -18
        c.k(t, q=(0.05 * g, -0.03, -0.17), qr=(virada * 0.5, 24, 6 * g), col=(virada, 16, -7 * g))
        c.k(t + 0.5, q=(0.0, -0.05, -0.10), qr=(virada * 0.5, 20, 0), col=(virada, 10, 0))
        c.k(t, cab=(virada, 16, 0)).k(t + 0.22, cab=(virada * 1.3, -22, 12 * g)).k(t + 0.5, cab=(virada, -6, 0))
        c.k(t, b=(96, -40, 150, -46), o=(-4, -4)).k(t + 0.5, b=(98, 12, 176, -18), o=(16, -8))
        l, p = ("pl", "pr") if g > 0 else ("pr", "pl")
        c.k(t, **{l: (0.07, 0, 0, 34, 0), p: (0.07, 0, 0, 34, 0)})
        c.k(t + 0.5, **{l: (0.07, 0, 0, 34, 0), p: (0.09, 0.05, 0.13, 38, 34)})
    c.k(0, m="punho", x=(-50, 30), j=(42, 0))
    return c


def lavadora():
    """Engraçada: máquina de lavar. O tronco gira em centrifugação cada vez mais forte."""
    c = Clipe("Danca_Lavadora", 4.0, True, 8, solto=1.0, estab=0.35)
    import math
    for i in range(33):
        t = i * 0.25
        f = 0.55 + 0.45 * math.sin(math.pi * min(max((t - 0.5) / 7, 0), 1)) ** 2
        a = 2 * math.pi * t / 2 if t < 4 else 2 * math.pi * (t - 4) * 1.0
        if t >= 4:
            a = -a
        s, k = math.sin(a), math.cos(a)
        c.k(t % 8 if t < 8 else 0, q=(0.075 * s * f, 0.055 * k * f - 0.01, -0.07 - 0.03 * f), qr=(10 * s, 9 * k * f, -9 * s * f), col=(-26 * s * f, 6 + 15 * k * f, 17 * s * f),
            cab=(-14 * s, 10 * k * f, 16 * s * f))
        treme = 6 if i % 2 else -6
        # A força centrífuga abre os braços: começam enrolados no peito e terminam voando.
        abre = max(0.0, math.sin(math.pi * min(max((t - 3.2) / 4.4, 0), 1)))
        for lado, g in (("bl", 1), ("br", -1)):
            c.k(t % 8 if t < 8 else 0, **{lado: (44 + 50 * abre, -18 + g * treme * f + 24 * abre + 20 * abre * s * g, -62 + 150 * abre, -14 - g * treme * f + 26 * abre + 26 * abre * k * g)})
        c.k(t % 8 if t < 8 else 0, pl=(0.13, 0, 0, 22, 8 + 14 * max(s, 0) * f), pr=(0.13, 0, 0, 22, 8 + 14 * max(-s, 0) * f))
    c.k(0, m="plana", x=(-70, 0), j=(24, 0))
    return c


def onda():
    """Moderna: passo de lado com onda que entra por uma mão e sai pela outra."""
    c = Clipe("Danca_Onda", 4.0, True, 8, solto=1.0, estab=0.6)
    n = 9
    for lado, s0 in (("l", 0.0), ("r", 1.1)):
        for i in range(n):
            t = i * 0.5
            import math
            w = math.sin(2 * math.pi * (t / 4 - s0 / 4))
            w2 = math.sin(2 * math.pi * (t / 4 - s0 / 4) - (0.9 if lado == "l" else -0.9))
            c.k(t, **{"b" + lado: (84, 4 + 22 * w, 78, 6 + 38 * w2), "o" + lado: (10 + 10 * w, 0), "x" + lado: (-4, 34 * w2)})
    for i in range(4):
        g = 1 if i % 2 == 0 else -1
        c.k(i, q=(0.085 * g, 0, -0.075), qr=(0, 2, 7 * g), col=(6 * g, 9, -12 * g), cab=(20 * g, -4, 8 * g))
        c.k(i + 0.5, q=(0.02 * g, 0.03, -0.035), qr=(0, -6, 0), col=(0, -9, 0), cab=(4 * g, 9, 0))
        ap, li = ("pl", "pr") if g > 0 else ("pr", "pl")
        c.k(i, **{ap: (0.12, 0, 0, 18, 0), li: (0.09, 0.0, 0, 16, 24)})
        c.k(i + 0.5, **{ap: (0.12, 0, 0, 18, 6), li: (0.12, 0.03, 0.05, 16, 10)})
    for ch in c.ch.values():
        for t in [x for x in ch if x < 4]:
            ch[round(t + 4, 4)] = ch[t].copy()
    c.k(0, m="plana", j=(22, 0))
    return c


def ombro():
    """Moderna: tranco de ombro, pausa seca e deslize."""
    c = Clipe("Danca_Ombro", 4.0, True, 8, solto=0.75, estab=0.7)
    for i in range(4):
        g = 1 if i % 2 == 0 else -1
        a, b = ("l", "r") if g > 0 else ("r", "l")
        c.k(i, segura=0.28, q=(0.06 * g, 0, -0.10), qr=(8 * g, 6, 7 * g), col=(-20 * g, 9, -9 * g), cab=(24 * g, -5, 4 * g))
        c.k(i + 0.55, segura=0.2, q=(0.045 * g, 0, -0.065), qr=(-4 * g, 4, 5 * g), col=(10 * g, 5, -5 * g), cab=(10 * g, 6, 0))
        c.k(i, segura=0.28, **{"o" + a: (22, 10), "o" + b: (-6, -8)})
        c.k(i + 0.55, segura=0.2, **{"o" + a: (-4, -6), "o" + b: (18, 8)})
        c.k(i, segura=0.28, **{"b" + a: (58, -48, -34, 0), "b" + b: (112, -48, 68, -40)})
        c.k(i + 0.55, segura=0.2, **{"b" + a: (84, -36, 10, -26), "b" + b: (72, -46, -12, -18)})
        c.k(i, **{"p" + a: (0.13, 0, 0, 20, 0), "p" + b: (0.13, 0.0, 0, 26, 26)})
        c.k(i + 0.6, **{"p" + a: (0.13, 0, 0, 20, 6), "p" + b: (0.13, 0.02, 0, 12, 8)})
    # Parte B: desce, congela apontando, sobe em contratempo.
    c.k(4, q=(0, 0, -0.06), qr=(0, 4, 0), col=(0, 4, 0), cab=(0, 0, 0), b=(66, -44, -10, 10), pl=(0.15, 0, 0, 24, 0), pr=(0.15, 0, 0, 24, 0), o=(0, 0))
    c.k(4.6, segura=0.5, q=(-0.07, 0.0, -0.17), qr=(-14, 10, -8), col=(-26, 12, -14), cab=(40, -6, 6), bl=(74, 26, 66, 40), br=(86, -36, -42, -4), ol=(12, 0),
        pl=(0.20, 0.03, 0, 26, 0), pr=(0.13, 0, 0, 30, 12), xl=(-20, -6), ml="aponta", mr="punho")
    c.k(5.5, q=(0, 0, -0.05), qr=(0, 2, 0), col=(0, 0, 0), cab=(0, 6, 0), b=(66, -44, -10, 10))
    c.k(6.0, segura=0.5, q=(0.07, 0.0, -0.17), qr=(14, 10, 8), col=(26, 12, 14), cab=(-40, -6, -6), br=(74, 26, 66, 40), bl=(86, -36, -42, -4),
        pr=(0.20, 0.03, 0, 26, 0), pl=(0.13, 0, 0, 30, 12), xr=(-20, -6), mr="aponta", ml="punho")
    c.k(7.0, q=(0, 0, -0.045), qr=(0, -4, 0), col=(0, -8, 0), cab=(0, 8, 0), b=(98, -30, 30, 0), o=(16, 0))
    c.k(7.5, q=(-0.03, 0, -0.08), qr=(0, 6, -3), col=(0, 10, 4), cab=(0, -6, 0), b=(70, -44, -14, -8), o=(0, 0))
    c.k(0, m="punho", x=(-20, 0)).k(3.6, m="punho", x=(-20, 0)).k(7.6, m="punho", x=(-20, 0))
    c.k(0, j=(26, 0))
    return c


def pula():
    """Comemorativa: pulo com soco no ar, alternando os braços."""
    c = Clipe("Danca_Pula", 2.4, True, 4, solto=0.8, estab=0.7)
    for i in range(4):
        g = 1 if i % 2 == 0 else -1
        a, b = ("l", "r") if g > 0 else ("r", "l")
        c.k(i, q=(0, -0.01, -0.17), qr=(6 * g, 13, 0), col=(-8 * g, 16, 0), cab=(0, 6, 0), p=(0.09, 0, 0, 20, 0))      # amassa
        c.k(i + 0.26, q=(0, 0, 0.02), qr=(0, 1, 0), col=(4 * g, -4, 0), p=(0.07, 0, 0, 18, 40))                          # empurra
        c.k(i + 0.52, q=(0.02 * g, 0, 0.17), qr=(-6 * g, -3, 3 * g), col=(12 * g, -13, 5 * g), cab=(0, -12, 0),
            **{"p" + a: (0.09, -0.12, 0.26, 16, 50), "p" + b: (0.10, 0.02, 0.13, 16, 34)})
        c.k(i + 0.80, q=(0, 0, 0.0), qr=(0, 3, 0), col=(0, 0, 0), p=(0.09, 0, 0, 20, 26))
        c.k(i, **{"b" + a: (70, -30, 6, 34), "b" + b: (70, -34, 0, 10)}, o=(-2, 0))
        c.k(i + 0.50, **{"b" + a: (66, 72, 40, 86), "b" + b: (80, -22, 2, 40), "o" + a: (24, 0)})
    c.k(0, m="punho", x=(10, 0), j=(24, 0))
    return c


def gira_camisa():
    """Comemorativa: gira a camisa imaginária por cima da cabeça, no galope de arquibancada."""
    import math
    c = Clipe("Danca_Gira_Camisa", 3.2, True, 8, solto=0.8, estab=0.75)
    for i in range(8):
        g = 1 if i % 2 == 0 else -1
        c.k(i, q=(0.055 * g, 0, -0.085), qr=(5 * g, 4, 6 * g), col=(-8 * g, 4, -7 * g), cab=(8 * g, -8, 5 * g))
        c.k(i + 0.5, q=(0.0, 0, 0.0), qr=(0, 2, 0), col=(0, -4, 0), cab=(0, -10, 0))
        ap, li = ("pl", "pr") if g > 0 else ("pr", "pl")
        c.k(i, **{ap: (0.08, 0, 0, 18, 0), li: (0.08, 0.02, 0.09, 20, 22)})
        c.k(i + 0.5, **{ap: (0.08, 0, 0, 18, 26), li: (0.08, 0, 0.02, 20, 20)})
        c.k(i, bl=(76, -30, -20, 6)).k(i + 0.5, bl=(80, -14, -6, 34))
        for j in range(4):
            a = 2 * math.pi * (i / 1.0 + j / 4)
            c.k(i + j / 4, br=(54 + 9 * math.sin(a), 54 + 7 * math.cos(a), 60 + 58 * math.sin(a), 58 + 18 * math.cos(a)), xr=(8, 24 * math.sin(a + 1)))
    c.k(0, m="punho", xl=(-20, 0))
    c.k(0, j=(24, 0)).k(0, **{"or": (22, 0)})
    return c


DANCAS = [passinho, forro, samba, galinha, lavadora, onda, ombro, pula, gira_camisa]
