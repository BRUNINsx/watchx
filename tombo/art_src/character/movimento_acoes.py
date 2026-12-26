"""Ações de locomoção: arrancada, freada, meia-volta, pousos, tropeço, levantar e paradas ociosas.
Nenhuma gira nem desloca a raiz: o Actor faz isso por código."""
from functools import lru_cache

from movimento_base import OCIOSO, PARADO, Acao, ciclo, fixa, ocioso
from movimento_corrida import corrida, trote

PARA = fixa(OCIOSO)
PL, PR = PARADO["pl"], PARADO["pr"]
_trote = lru_cache(None)(lambda: trote().assa())
_corrida = lru_cache(None)(lambda: corrida().assa())


def pe(p, frente=0.0, sobe=0.0, calc=0.0, fora=0.0, giro=0.0):
    return (p[0] + fora, p[1] + frente, sobe, p[3] + giro, calc)


# --- Corrida ---------------------------------------------------------------------

def corrida_inicio():
    """Quadril cai para a frente, o pé de trás empurra e o joelho da frente sobe."""
    T = 0.35
    c = Acao("Corrida_Inicio", T, PARA, ciclo(_corrida(), 0.0, T), 0.02, 0.17, solto=0.2)
    ocioso(c, 0)
    c.k(0.09, q=(0.01, 0.05, -0.15), qr=(-6, 18, 0), col=(-8, 24, 0), cab=(6, -12, 0), pl=pe(PL, 0, 0, 16), pr=pe(PR, 0.02, 0, 34, -0.05, -24),
        bl=(60, -40, 10, 10), br=(150, -62, 20, -30), o=(4, 0), m="punho")
    c.k(0.20, q=(0, 0.10, -0.08), qr=(8, 18, 0), col=(-22, 20, 0), cab=(4, -10, 0), pl=pe(PL, 0.10, 0.20, 30, -0.06, 5), pr=pe(PR, -0.10, 0.018, 60, -0.10, -36),
        bl=(150, -36, 60, -50), br=(10, -48, -8, 48), o=(4, 0), m="punho")
    c.k(0.35, q=(0, 0.06, -0.06), qr=(10, 16, 0), pl=(-0.045, 0.30, 0.05, 3, 6), pr=(-0.045, -0.80, 0.24, 3, 95))
    return c


def corrida_freada():
    """Calcanhar crava na frente, quadril senta para trás e os braços abrem para equilibrar."""
    c = Acao("Corrida_Freada", 0.45, ciclo(_corrida(), 0.0, 0.0), PARA, 0.07, 0.20, solto=0.25)
    ocioso(c, 0.45)
    c.k(0, q=(0, 0, -0.08), qr=(0, 6, 0), pl=pe(PL, 0.20, 0.02, -10, -0.05), pr=pe(PR, -0.30, 0.12, 60, -0.08, -30), b=(50, -40, 20, 10))
    c.k(0.09, q=(0.01, -0.10, -0.17), qr=(-14, -20, 0), col=(-6, 14, 3), cab=(8, 6, 0), pl=pe(PL, 0.26, 0, -20, -0.02), pr=pe(PR, 0.02, 0.05, 40, -0.05, -12),
        bl=(62, -12, 30, 12), br=(76, -6, 48, 20), m="aberta", o=(9, 6))
    c.k(0.20, q=(0.01, -0.09, -0.20), qr=(-16, -12, 0), col=(0, 24, -2), cab=(4, 0, 0), pl=pe(PL, 0.12, 0, -4), pr=pe(PR, 0, 0, 14, 0, 0),
        bl=(66, -28, 24, -4), br=(74, -22, 40, 2), m="aberta", o=(5, 6))
    c.k(0.33, q=(0.01, -0.05, -0.02), qr=(-12, 0, 0), col=(0, 14, 0), pl=pe(PL), pr=pe(PR), bl=(70, -62, 26, -46), br=(74, -60, 36, -44), m="solta", o=(1, 0))
    return c


def meia_volta():
    """O pé de fora planta, o corpo senta baixo e enrola; ombros e braços puxam o giro para a esquerda."""
    T = 0.42
    c = Acao("Meia_Volta", T, ciclo(_trote(), 0.0, 0.0), ciclo(_trote(), 0.0, T), 0.07, 0.16, solto=0.25)
    c.k(0, q=(0, 0, -0.08), qr=(0, 6, 0), col=(0, 9, 0), pl=pe(PL, 0.05, 0.05, 0, -0.08), pr=pe(PR, -0.2, 0.1, 60, -0.1, -36), b=(40, -40, 10, 20), m="punho")
    c.k(0.11, q=(-0.05, -0.06, -0.24), qr=(-16, 4, 7), col=(34, 20, 6), cab=(38, 0, -4), pl=(0.10, 0.02, 0, 20, 24), pr=(0.16, 0.16, 0, -14, 6),
        bl=(104, -26, 60, 4), br=(12, -26, -56, 0), m="punho", ol=(4, -10), **{"or": (4, 16)})
    c.k(0.23, q=(0.02, 0.02, -0.21), qr=(14, 12, -5), col=(20, 20, -6), cab=(16, -2, 0), pl=(0.05, -0.12, 0, 16, 34), pr=(0.10, -0.06, 0.05, -4, 30),
        bl=(128, -46, 40, -34), br=(24, -44, -40, 16), m="punho", o=(3, 0))
    c.k(T, q=(0, 0, -0.09), qr=(6, 8, 0), pl=(-0.03, 0.30, 0.05, 5, 0), pr=(-0.03, -0.70, 0.22, 5, 90), bl=(150, -46, 60, -40), br=(8, -50, -10, 40))
    return c


# --- Pousos e tropeço ---------------------------------------------------------------

def pouso_leve():
    c = Acao("Pouso_Leve", 0.30, None, PARA, 0.1, 0.13, solto=0.35)
    ocioso(c, 0.30)
    c.k(0, q=(0, 0.02, -0.005), qr=(-6, 2, 0), col=(0, 12, 0), cab=(3, 10, 0), pl=pe(PL, -0.03, 0.0, 26), pr=pe(PR, 0.05, 0, 30, -0.03, -14),
        bl=(80, -18, 50, -4), br=(82, -16, 56, 0), m="aberta", o=(8, 0))
    c.k(0.09, q=(0, 0.01, -0.17), qr=(-9, 14, 0), col=(0, 26, 0), cab=(3, 2, 0), pl=pe(PL), pr=pe(PR, 0, 0, 8), bl=(74, -52, 30, -26), br=(78, -50, 38, -24), m="solta", o=(-3, 4))
    c.k(0.21, q=(0, -0.02, -0.035), qr=(-12, -1, 0), col=(0, 18, 0), pl=pe(PL), pr=pe(PR))
    return c


def pouso_pesado():
    """Afunda até a mão tocar o chão, segura o peso um instante e sobe em duas etapas."""
    c = Acao("Pouso_Pesado", 0.72, None, PARA, 0.1, 0.20, solto=0.5)
    ocioso(c, 0.72)
    c.k(0, q=(0, 0.02, -0.03), qr=(-4, 6, 0), col=(0, 14, 0), cab=(0, 14, 0), pl=pe(PL, -0.02, 0, 16), pr=pe(PR, 0.04, 0, 26, 0, -8),
        bl=(84, 8, 60, 20), br=(86, 10, 64, 24), m="aberta", o=(12, 0))
    c.k(0.12, segura=0.10, q=(0.01, 0.03, -0.47), qr=(-8, 40, 0), col=(-6, 34, 3), cab=(6, 4, 0), pl=pe(PL, 0, 0, 0, 0.02, 8), pr=pe(PR, 0, 0, 34, 0.02, -6),
        bl=(70, -50, 20, -66), br=(50, -62, 12, -76), m="garra", o=(-8, 14))
    c.k(0.16, q=(0.01, 0.035, -0.50), cab=(6, 12, 0))
    c.k(0.38, q=(0.01, 0.02, -0.28), qr=(-10, 26, 0), col=(-4, 30, 2), cab=(4, -6, 0), pl=pe(PL), pr=pe(PR, 0, 0, 12), bl=(66, -66, 20, -50), br=(66, -68, 24, -56), m="solta", o=(-2, 6))
    c.k(0.55, q=(0, -0.02, -0.06), qr=(-13, 2, 0), col=(0, 20, 0), pl=pe(PL), pr=pe(PR), bl=(72, -72, 30, -66), br=(76, -70, 34, -62))
    p, polo, d, pal = (-0.20, -0.42, 0.075), (-1, 0.4, 0.4), (0.2, -0.9, -0.35), (0.0, -0.2, -1)
    c.prende("r", "mundo", p, polo, d, pal, [(0, 0), (0.05, 0), (0.12, 1), (0.24, 1), (0.36, 0), (0.72, 0)])
    return c


def tropeco():
    """A ponta do pé prende, o tronco despenca, os braços giram e dois passos largos salvam a queda."""
    T = 0.62
    c = Acao("Tropeco", T, ciclo(_trote(), 0.0, 0.0), ciclo(_trote(), 0.0, T), 0.09, 0.20, solto=0.45)
    c.k(0, q=(0, 0, -0.09), qr=(0, 6, 0), col=(0, 10, 0), pl=(-0.03, 0.30, 0.05, 5, 0), pr=(-0.03, -0.70, 0.22, 5, 90), b=(60, -40, 20, 10), m="solta")
    c.k(0.10, q=(0.02, 0.10, -0.12), qr=(4, 26, 0), col=(6, 26, 0), cab=(0, 2, 0), pl=(-0.02, -0.12, 0, 5, 30), pr=(-0.02, -0.62, 0.0, 5, 62),
        bl=(30, 0, 10, 30), br=(140, -10, 100, 10), m="aberta", o=(8, 6))
    c.k(0.22, q=(0, 0.12, -0.24), qr=(10, 38, -4), col=(10, 28, -4), cab=(-8, -12, 6), pl=(0.0, -0.62, 0.12, 5, 85), pr=(0.02, 0.34, 0.0, 8, 4),
        bl=(80, 34, 60, 60), br=(76, -4, 30, -6), m="aberta", o=(14, 4))
    c.k(0.34, q=(-0.02, 0.06, -0.23), qr=(-8, 28, 5), col=(-10, 26, 5), cab=(6, -8, -4), pl=(0.0, 0.05, 0.20, 5, 30), pr=(0.02, -0.28, 0.0, 8, 34),
        bl=(98, 0, 70, -10), br=(78, 30, 60, 60), m="aberta", o=(12, 2))
    c.k(0.44, q=(0, 0.03, -0.16), qr=(6, 18, 0), col=(-6, 18, 0), pl=(-0.01, 0.16, 0.0, 5, 0), pr=(0.0, -0.74, 0.14, 5, 88), bl=(120, -40, 60, -30), br=(20, -40, 0, 30), m="solta", o=(4, 0))
    c.k(T, q=(0, 0, -0.09), qr=(0, 8, 0), pl=(-0.03, 0.30, 0.05, 5, 0), pr=(-0.03, -0.70, 0.22, 5, 90))
    return c


# --- Levantar -------------------------------------------------------------------------

def levantar_frente():
    """De bruços: empurra o chão, puxa um joelho, planta o pé esquerdo, apoia a mão no joelho e sobe."""
    c = Acao("Levantar_Frente", 1.40, None, PARA, 0.1, 0.28, solto=0.6, estab=0.65)
    ocioso(c, 1.40)
    frente = 0.0501
    c.k(0, q=(0, frente, -0.755), qr=(0, 88, 0), col=(0, 2, 0), cab=(24, 34, 0), pl=(0.04, -1.10, 0.045, 14, 148), pr=(0.06, -1.10, 0.045, 18, 148), m="plana", o=(4, 4))
    c.k(0.10, q=(0, frente, -0.75), col=(0, 6, 0), cab=(10, 40, 0), o=(10, 0))
    c.k(0.32, q=(0, 0.02, -0.60), qr=(0, 70, 0), col=(0, -28, 0), cab=(0, 6, 0), pl=(0.05, -1.04, 0.05, 14, 128), pr=(0.07, -1.0, 0.03, 14, 100), m="plana", o=(-4, 4))
    c.k(0.22, q=(0, 0.04, -0.70))
    c.k(0.42, q=(-0.01, -0.04, -0.49))
    c.k(0.56, q=(-0.03, -0.12, -0.40), qr=(4, 70, 5), col=(0, -4, 4), cab=(0, 0, 0), pl=(0.10, -0.42, 0.16, 6, 70), pr=(0.07, -0.72, 0.008, 14, 82), m="plana", o=(-4, 4), jl=(26, 0))
    c.k(0.78, q=(0.0, -0.04, -0.37), qr=(-4, 46, 0), col=(-4, 18, 0), cab=(4, -6, 0), pl=pe(PL, 0.0, 0.0, 0, -0.01), pr=pe(PR, -0.16, 0, 66, -0.06, -26), m="plana", jl=(18, 0),
        bl=(40, -50, 10, -30), br=(60, -64, 20, -70))
    c.k(1.02, q=(0.02, 0.0, -0.20), qr=(-10, 24, 0), col=(-2, 26, 0), cab=(4, -4, 0), pl=pe(PL), pr=pe(PR, 0.0, 0.0, 24, -0.03, -12), bl=(46, -56, 6, -40), br=(76, -66, 40, -62), m="solta")
    c.k(1.22, q=(0.01, -0.03, -0.045), qr=(-13, -4, 0), col=(0, 16, 0), cab=(3, 2, 0), pl=pe(PL), pr=pe(PR), bl=(70, -70, 30, -66), br=(76, -72, 36, -66), m="solta")
    for s in (1, -1):
        c.prende("l" if s > 0 else "r", "mundo", (0.25 * s, -0.40, 0.045), (s * 0.8, 0.5, 0.6), (-0.12 * s, -1, 0), (0, 0, -1),
                 [(0, 1), (0.52 if s < 0 else 0.60, 1), (0.78, 0), (1.4, 0)])
    c.prende("l", "thigh_l", (0.105, -0.085, 0.60), (1.0, 0.2, 0.2), (-0.2, -0.25, -0.95), (-0.1, 0.95, -0.2), [(0, 0), (0.62, 0), (0.80, 1), (1.02, 1), (1.20, 0), (1.4, 0)])
    return c


def levantar_costas():
    """De costas: embala as pernas, senta apoiado na mão de trás, agacha e sobe."""
    c = Acao("Levantar_Costas", 1.45, None, PARA, 0.1, 0.28, solto=0.6, estab=0.65)
    ocioso(c, 1.45)
    c.k(0, q=(0, 0.0501, -0.835), qr=(0, -88, 0), col=(0, 2, 0), cab=(6, -54, 0), pl=(0.05, 0.88, 0.0, 16, -72), pr=(0.07, 0.88, 0.0, 20, -72),
        bl=(100, -52, 80, -56), br=(100, -50, 82, -52), m="solta")
    c.k(0.20, q=(0, 0.05, -0.83), qr=(0, -76, 0), col=(0, 34, 0), cab=(0, -8, 0), pl=(0.05, 0.62, 0.16, 12, -30), pr=(0.07, 0.56, 0.20, 16, -26),
        bl=(30, -40, 10, -20), br=(60, -50, 30, -30), m="aberta", o=(4, 12))
    c.k(0.46, q=(0, 0.05, -0.80), qr=(-6, -30, 0), col=(-10, 40, 3), cab=(6, 6, 0), pl=(0.09, 0.42, 0, 8, 0), pr=(0.09, 0.32, 0, 20, 0),
        bl=(34, -20, 12, -4), br=(150, -40, 150, -60), m="aberta", o=(2, 6))
    c.k(0.70, q=(0.02, 0.10, -0.62), qr=(-6, 14, 3), col=(-8, 38, 2), cab=(4, 2, 0), pl=(0.09, 0.22, 0, 2, 0), pr=(0.12, 0.14, 0, 26, 8),
        bl=(30, -24, 6, -10), br=(130, -50, 120, -60), m="aberta", o=(2, 6))
    c.k(0.90, q=(0.03, 0.09, -0.42), qr=(-8, 34, 0), col=(-4, 28, 0), cab=(4, -8, 0), pl=pe(PL), pr=pe(PR, 0.20, 0.06, 26, -0.04, -14), bl=(36, -52, 10, -30), br=(60, -56, 20, -36), m="solta")
    c.k(1.06, q=(0.02, 0.02, -0.22), qr=(-10, 22, 0), col=(-2, 28, 0), cab=(4, -4, 0), pl=pe(PL), pr=pe(PR, 0, 0, 16), bl=(50, -66, 16, -56), br=(70, -66, 30, -56), m="solta")
    c.k(1.27, q=(0.01, -0.03, -0.045), qr=(-13, -4, 0), col=(0, 16, 0), cab=(3, 2, 0), pl=pe(PL), pr=pe(PR), bl=(70, -70, 30, -66), br=(76, -72, 36, -66), m="solta")
    c.prende("r", "mundo", (-0.26, 0.30, 0.05), (-0.6, 0.6, 0.4), (-0.35, 0.9, 0), (0, 0, -1), [(0, 0), (0.24, 0), (0.44, 1), (0.66, 1), (0.88, 0), (1.45, 0)])
    return c


from movimento_ocioso import OCIOSOS  # noqa: E402

ACOES = [corrida_inicio, corrida_freada, meia_volta, *OCIOSOS, pouso_leve, pouso_pesado, tropeco, levantar_frente, levantar_costas]
