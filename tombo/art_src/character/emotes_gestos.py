"""Gestos, poses e reações do TOMBO."""
import math

from emotes_rig import Clipe

BASE = dict(q=(0.0, 0, -0.012), qr=(0, 0, 0), col=(0, 2, 0), cab=(0, 0, 0), bl=(72, -76, 38, -72), br=(72, -76, 38, -72), m="solta",
            pl=(0.03, 0, 0, 12, 0), pr=(0.03, 0, 0, 12, 0), x=(10, 6), o=(0, 0), j=(14, 0))
# Punho na cintura: posição no quadril, cotovelo para fora, dedos para a frente e para dentro.
CINT = lambda s: ((0.225 * s, 0.045, 1.035), (0.75 * s, 0.75, 0.0), (-0.45 * s, -0.86, -0.25), (-0.72 * s, 0.15, -0.68))


def ini(c, *ts):
    for t in ts:
        c.k(t, **BASE)
    return c


# --- Gestos ---------------------------------------------------------------------

def aceno():
    c = ini(Clipe("Gesto_Aceno", 2.6, False), 0, 2.45)
    c.k(0.18, q=(0.01, 0, -0.03), br=(66, -78, 10, -60))
    c.k(0.55, q=(-0.035, 0, -0.012), qr=(0, 0, -3), col=(-4, -1, 7), cab=(-6, -3, -10), br=(76, 12, 80, 58), mr="aberta", xr=(-90, -8)).k(0.55, **{"or": (14, 0)})
    for i, t in enumerate((0.75, 0.95, 1.15, 1.35, 1.55, 1.75)):
        s = 1 if i % 2 == 0 else -1
        c.k(t, br=(76, 14, 92 if s > 0 else -80, 44 if s > 0 else 72), xr=(-90, -8 + 6 * s), col=(-4, -1, 7 + 2 * s), cab=(-6, -3, -10 - 2 * s))
    c.k(1.9, xr=(-90, -8), mr="aberta", q=(-0.03, 0, -0.012), **{"or": (12, 0)})
    c.k(2.1, br=(70, -30, 30, 10), qr=(0, 0, 0))
    return c


def palmas():
    c = ini(Clipe("Gesto_Palmas", 2.8, False, solto=0.3), 0, 2.65)
    ts = [0.45 + 0.27 * i for i in range(7)]
    for i, t in enumerate(ts):
        c.k(t, b=(34, -40, -37, 12), q=(0, 0.01, -0.03), col=(0, 7, 0), cab=(3 * (-1) ** i, 5, 0))
        c.k(t + 0.135, b=(50, -36, -2, 14), q=(0, 0, -0.012), col=(0, 2, 0), cab=(0, -3, 0))
    c.k(0.3, m="plana", x=(4, -6), o=(4, 4)).k(2.3, m="plana", x=(4, -6), o=(4, 4))
    return c


def gesto_vitoria():
    c = ini(Clipe("Gesto_Vitoria", 2.2, False, solto=0.7), 0, 2.05)
    c.k(0.22, q=(0, -0.01, -0.13), qr=(0, 10, 0), col=(0, 18, 0), cab=(0, 8, 0), b=(62, -40, 0, 20), m="punho", o=(-4, 0))
    c.k(0.42, q=(0, 0, 0.03), qr=(0, -3, 0), col=(0, -12, 0), cab=(0, -14, 0), b=(56, 66, 30, 80), p=(0.05, 0, 0, 14, 22), o=(22, 0))
    c.k(0.62, q=(0, 0, -0.05), col=(0, -5, 0), cab=(0, -8, 0), b=(66, 54, 34, 84), p=(0.05, 0, 0, 14, 0))
    for i, t in enumerate((0.85, 1.05, 1.25)):
        c.k(t, b=(62, 62 - 26 * (i % 2 == 0), 30, 84), q=(0, 0, -0.012 - 0.04 * (i % 2 == 0)), col=(0, -4 - 3 * (i % 2), 0))
    c.k(1.45, m="punho", o=(18, 0), p=(0.05, 0, 0, 14, 0), qr=(0, 0, 0), cab=(0, -8, 0), b=(62, 56, 30, 82))
    return c


def provocacao():
    """'Vem': dedos chamando, queixo erguido, peso numa perna."""
    c = ini(Clipe("Gesto_Provocacao", 2.6, False, solto=0.8), 0, 2.45)
    c.k(0.4, segura=1.5, q=(0.05, -0.02, -0.05), qr=(14, -2, 5), col=(16, -4, -6), pr=(0.09, 0.09, 0, 16, 0), pl=(0.06, -0.04, 0, 34, 0),
        bl=(98, -42, 30, -34), ml="punho", ol=(4, -6))
    c.k(0.4, br=(30, -22, 8, 4), xr=(84, 0), mr="aberta", cab=(-22, -8, -5), **{"or": (4, 10)})
    for t in (0.70, 1.10, 1.50):
        c.k(t, mr="chama", xr=(84, 34), br=(30, -20, 2, 22), cab=(-22, -13, -8))
        c.k(t + 0.2, mr="aberta", xr=(84, -4), br=(30, -22, 8, 6), cab=(-22, -6, -4))
    c.k(1.95, mr="aberta", xr=(84, 0), br=(30, -22, 8, 4), cab=(-22, -10, -5), **{"or": (4, 10)})
    return c


def joinha():
    c = ini(Clipe("Gesto_Joinha", 2.0, False, solto=0.7), 0, 1.85)
    c.k(0.2, br=(70, -58, 4, -6), col=(8, 6, 0), q=(0, 0, -0.04), mr="punho")
    c.k(0.48, br=(46, -20, 26, 16), col=(12, -2, -4), cab=(-4, -2, 9), q=(-0.02, 0.02, -0.02), mr="joinha", xr=(0, 0), **{"or": (6, 12)})
    c.k(0.62, br=(48, -26, 28, 10), col=(10, 2, -4), cab=(-4, 5, 9))
    c.k(1.40, br=(48, -24, 28, 12), col=(10, 0, -4), cab=(-4, 0, 10), q=(-0.02, 0.02, -0.018), mr="joinha", xr=(0, 0), **{"or": (6, 12)})
    c.k(0.8, cab=(-4, -3, 10))
    return c


def dar_de_ombros():
    c = ini(Clipe("Gesto_Ombros", 2.2, False, solto=0.6), 0, 2.05)
    c.k(0.2, o=(-6, 0), q=(0, 0, -0.03), cab=(0, 4, 0))
    c.k(0.5, segura=0.55, o=(30, 4), b=(34, -74, 66, 14), x=(78, -22), m="aberta", cab=(8, 4, 15), col=(0, -4, 0), q=(0, -0.01, -0.02), qr=(0, 2, 0))
    c.k(1.35, o=(10, 0), b=(40, -74, 60, 0), cab=(-10, 2, 8), x=(70, -8), m="aberta")
    c.k(1.65, o=(-3, 0), b=(66, -70, 48, -46))
    return c


def aqui_nao():
    """Dedo indicador negando, cabeça junto, outra mão na cintura."""
    c = ini(Clipe("Gesto_Aqui_Nao", 2.6, False, solto=0.6), 0, 2.45)
    c.k(0.42, segura=1.5, q=(0.045, 0, -0.025), qr=(0, 0, 5), col=(0, -3, -7), pr=(0.08, 0.03, 0, 24, 0), mr="aponta", ml="plana", **{"or": (6, 6)})
    p, polo, d, pal = CINT(1)
    c.prende("l", "pelvis", p, polo, d, pal, [(0, 0), (0.15, 0), (0.45, 1), (1.95, 1), (2.35, 0), (2.6, 0)])
    for i, t in enumerate([0.45 + 0.19 * i for i in range(8)]):
        s = 1 if i % 2 == 0 else -1
        c.k(t, br=(40, -28, 12 + 26 * s, 62), xr=(-88, 0), cab=(-14 * s, 0, 2 * s))
    return c


def reverencia():
    c = ini(Clipe("Gesto_Reverencia", 3.0, False, solto=0.8), 0, 2.85)
    c.k(0.35, b=(88, 4, 70, 12), col=(0, -8, 0), cab=(0, -8, 0), o=(8, 0), m="aberta", x=(20, 0), pl=(0.03, 0, 0, 12, 0))
    c.k(0.95, segura=0.75, q=(0, -0.09, -0.10), qr=(0, 34, 0), col=(0, 34, 0), cab=(0, 30, 0), br=(36, -46, -66, -16), bl=(120, 22, 128, 34),
        xr=(-70, 10), xl=(20, -14), pr=(0.05, -0.20, 0, 32, 26), pl=(0.0, 0.05, 0, 14, 0), mr="plana", ml="aberta")
    c.k(2.25, q=(0, 0, -0.02), qr=(0, -2, 0), col=(0, -3, 0), cab=(0, -6, 0), b=(74, -58, 44, -44), pr=(0.03, 0, 0, 12, 0))
    c.k(1.95, pr=(0.04, -0.08, 0.03, 20, 20))
    return c


# --- Poses (laço com respiração; o corpo não congela) ------------------------------

def pose(nome, **v):
    c = Clipe(nome, 3.4, True, respira=v.pop("respira", 1.0), estab=v.pop("estab", 0.6))
    c.k(0, **{**BASE, **v})
    return c


def balanca(c, amp=0.008):
    """Peso passeando de um pé para o outro."""
    q = c.ch["q"][0]
    c.k(0.0, q=(q[0] - amp, q[1], q[2])).k(1.7, q=(q[0] + amp, q[1], q[2] - amp * 0.5))
    return c


def pose_heroi():
    c = pose("Pose_Heroi", q=(0, 0, -0.03), qr=(0, 0, 0), col=(6, -7, 0), cab=(22, -7, 0), p=(0.13, 0, 0, 26, 0), o=(6, -10), m="punho", bl=(96, -40, 60, -40), br=(96, -40, 60, -40))
    for s, l in ((1, "l"), (-1, "r")):
        c.prende(l, "pelvis", (0.225 * s, 0.03, 1.02), (0.95 * s, 0.35, 0), (-0.40 * s, -0.80, -0.35), (-0.75 * s, 0.10, -0.6))
    return balanca(c, 0.004)


def pose_vitoria():
    return balanca(pose("Pose_Vitoria", q=(0, 0, -0.03), col=(0, -11, 0), cab=(0, -12, 0), b=(60, 50, 46, 62), p=(0.12, 0, 0, 22, 0), m="punho", o=(20, 0), x=(-10, 0)), 0.006)


def pose_bracos_cruzados():
    c = pose("Pose_Bracos_Cruzados", q=(0.03, -0.01, -0.02), qr=(8, 0, 4), col=(-6, -4, -5), cab=(-10, -4, 5), pl=(0.05, 0, 0, 14, 0), pr=(0.07, 0.05, 0, 28, 0),
             bl=(34, -56, -62, 2), br=(36, -52, -66, 6), o=(2, 8), m="solta")
    # Antebraço direito por cima; esquerdo passa por baixo e segura o braço.
    c.prende("r", "spine_03", (0.105, -0.205, 1.265), (-0.75, 0.15, -0.75), (0.93, 0.25, 0.25), (0.15, 0.95, -0.25))
    c.prende("l", "spine_03", (-0.060, -0.165, 1.215), (0.75, 0.15, -0.75), (-0.90, 0.32, 0.30), (0.25, 0.92, -0.2))
    return balanca(c, 0.004)


def pose_cintura():
    c = pose("Pose_Maos_Cintura", q=(0.05, 0, -0.03), qr=(0, 0, 7), col=(0, -4, -9), cab=(-8, -2, 6), pl=(0.05, 0, 0, 12, 0), pr=(0.10, 0.05, 0, 30, 0), o=(6, -4), m="plana")
    for s, l in ((1, "l"), (-1, "r")):
        c.prende(l, "pelvis", *CINT(s))
    return balanca(c, 0.006)


def pose_sentado():
    c = pose("Pose_Sentado", q=(0, -0.06, -0.785), qr=(0, -14, 0), col=(0, 14, 0), cab=(0, -4, 0), pl=(0.04, 0.56, 0, 10, 0), pr=(0.08, 0.40, 0, 16, 0), j=(16, 60), m="solta")
    c.prende("l", "calf_l", (0.105, -0.075, 0.545), (0.8, 0.5, -0.4), (-0.35, -0.75, -0.55), (-0.2, 0.55, -0.8))
    c.prende("r", "mundo", (-0.30, 0.25, 0.055), (-0.4, 0.9, 0.2), (-0.35, 0.90, -0.10), (0, -0.1, -1))
    return c


def pose_deitado():
    """Deitado de costas, mãos atrás da cabeça e perna cruzada."""
    c = pose("Pose_Deitado", q=(0, 0, -0.785), qr=(0, -86, 0), col=(0, 10, 0), cab=(0, 14, 0), pl=(0.05, 0.34, 0, 6, 0), pr=(-0.17, 0.25, 0.52, 10, -46), jl=(4, 0), jr=(24, 0), estab=0.0, m="solta")
    c.prende("l", "Head", (0.075, 0.155, 1.655), (0.9, -0.1, 0.45), (-0.85, 0.15, 0.4), (0.1, -1, 0.1))
    c.prende("r", "Head", (-0.075, 0.155, 1.625), (-0.9, -0.1, 0.45), (0.85, 0.15, 0.4), (-0.1, -1, 0.1))
    for i in range(6):
        c.k(i * 0.567, pr=(-0.17, 0.25, 0.52, 10, -46 + (9 if i % 2 else -7)))
    return c


def pose_agachado():
    c = pose("Pose_Agachado", q=(0, -0.12, -0.56), qr=(0, 16, 0), col=(0, 20, 0), cab=(0, -16, 0), p=(0.10, 0, 0, 26, 0), pr=(0.09, -0.07, 0, 24, 38), j=(34, 10), m="solta", estab=0.8,
             b=(24, -34, -6, -30), x=(-20, 34))
    c.prende("l", "calf_l", (0.10, -0.16, 0.565), (0.7, 0.4, -0.3), None, None)
    c.prende("r", "calf_r", (-0.10, -0.17, 0.565), (-0.7, 0.4, -0.3), None, None)
    return balanca(c, 0.004)


def pose_meditacao():
    c = pose("Pose_Meditacao", q=(0, 0.02, -0.795), qr=(0, -4, 0), col=(0, 4, 0), cab=(0, 6, 0), pl=(-0.24, 0.20, 0.045, 82, 30), pr=(-0.20, 0.29, 0.035, 84, 30), j=(72, 12), respira=1.8, m="chama")
    c.prende("l", "calf_l", (0.115, -0.060, 0.560), (0.8, 0.5, -0.2), (0.35, -0.90, -0.2), (0.1, 0.1, 1))
    c.prende("r", "calf_r", (-0.115, -0.060, 0.560), (-0.8, 0.5, -0.2), (-0.35, -0.90, -0.2), (-0.1, 0.1, 1))
    return c


def pose_foto():
    """Selfie: braço esticado com a câmera, a outra mão faz paz."""
    return balanca(pose("Pose_Foto", q=(-0.05, 0, -0.03), qr=(-14, 0, -7), col=(-18, -3, 12), cab=(24, -4, 13), pl=(0.08, 0.04, 0, 26, 14), pr=(0.04, 0, 0, 16, 0),
                        bl=(34, 20, 22, 26), xl=(-60, 10), ml="chama", br=(74, -34, 20, 58), xr=(-86, -6), mr="paz", o=(10, 6)), 0.005)


def pose_equilibrio():
    c = pose("Pose_Equilibrio", q=(0.082, 0, -0.02), qr=(0, 0, 2), col=(0, -2, 0), cab=(0, 0, 0), b=(88, 6, 82, 14), pl=(0.0, 0, 0, 8, 0), pr=(-0.05, 0.03, 0.50, 34, 34), jr=(66, 0), jl=(10, 0), m="aberta", x=(-6, 0), o=(6, 0))
    for i, (t, a) in enumerate(((0, 0), (0.5, 5), (0.95, -6), (1.5, 3), (2.1, -4), (2.7, 6))):
        c.k(t, col=(0, -2, a), qr=(0, 0, 2 - a * 0.4), bl=(88, 6 - a * 2.6, 82, 14 - a * 3), br=(88, 6 + a * 2.6, 82, 14 + a * 3))
    return c


def pose_boneco():
    """Engraçada: boneco de crash-test desligado, duro e pendendo para o lado."""
    c = pose("Pose_Boneco_Teste", respira=0.0, estab=0.0, q=(0.02, 0, -0.012), qr=(0, -4, 6), col=(0, 14, 10), cab=(0, 24, 26), b=(88, 2, 60, -84), x=(0, 26), p=(0.10, 0, 0, -16, 0), j=(0, 0), m="solta", o=(16, 0))
    for t, a in ((0, 0), (0.85, 1), (1.7, 0.1), (2.55, -0.8)):
        c.k(t, br=(88, 2, 60 + 22 * a, -80), bl=(88, 2, 60 - 26 * a, -80), cab=(4 * a, 24, 26 - 3 * a))
    return c


def pose_encostado():
    """Engraçada: encostado com muito estilo numa parede que não existe."""
    c = pose("Pose_Encostado", q=(0.17, 0, -0.045), qr=(0, 0, 9), col=(0, -2, 6), cab=(-16, -2, -16), pl=(-0.03, 0, 0, 14, 0), pr=(-0.22, 0.11, 0, 10, 44), jr=(-6, 0),
             bl=(92, 12, 60, 70), xl=(-60, -34), ml="aberta", ol=(16, 0))
    c.prende("r", "pelvis", *CINT(-1))
    return balanca(c, 0.005)


# --- Reações ---------------------------------------------------------------------

def susto():
    c = ini(Clipe("Reacao_Susto", 1.9, False, solto=0.5, estab=0.4), 0, 1.75)
    c.k(0.10, q=(0, 0.0, -0.05), col=(0, 6, 0))
    c.k(0.24, q=(0, -0.10, 0.07), qr=(0, -9, 0), col=(0, -17, 0), cab=(0, -13, 0), b=(66, 6, 10, 62), o=(30, 0), m="aberta", x=(-60, -26), p=(0.10, -0.05, 0.09, 22, 24))
    c.k(0.42, q=(0, -0.14, -0.13), qr=(0, 4, 0), col=(0, -4, 0), cab=(0, 0, 0), b=(56, -8, 0, 58), p=(0.13, -0.08, 0, 26, 0), o=(24, 0), j=(8, 0))
    for i in range(6):   # tremedeira
        c.k(0.52 + i * 0.09, q=(0.012 * (-1) ** i, -0.14, -0.13), cab=(5 * (-1) ** i, 0, 0), b=(54, -10 + 4 * (-1) ** i, 0, 56))
    c.k(1.1, m="aberta", x=(-60, -20), o=(20, 0), p=(0.13, -0.08, 0, 26, 0), qr=(0, 4, 0), col=(0, -2, 0))
    c.k(1.4, o=(4, 0), q=(0, -0.07, -0.05), pl=(0.08, -0.04, 0.03, 18, 10), b=(66, -50, 24, -20))
    c.k(1.6, o=(-6, 0), col=(0, 7, 0))
    return c


def comemoracao():
    c = ini(Clipe("Reacao_Comemoracao", 2.4, False, solto=0.6), 0, 2.25)
    c.k(0.22, q=(0, -0.02, -0.20), qr=(0, 14, 0), col=(0, 18, 0), cab=(0, 0, 0), b=(110, -52, 96, -40), m="punho", p=(0.08, 0, 0, 18, 0))
    c.k(0.38, q=(0, 0, 0.04), col=(0, -6, 0), p=(0.08, 0, 0, 18, 44))
    c.k(0.58, q=(0, 0, 0.24), qr=(0, -5, 0), col=(0, -16, 0), cab=(0, -14, 0), b=(48, 66, 26, 84), o=(24, 0), pl=(0.08, -0.16, 0.36, 14, 56), pr=(0.08, -0.06, 0.25, 14, 44))
    c.k(0.80, q=(0, 0, 0.01), p=(0.10, 0, 0, 20, 30))
    c.k(0.95, q=(0, -0.02, -0.17), qr=(0, 9, 0), col=(0, 8, 0), cab=(0, -8, 0), b=(66, 44, 24, 70), p=(0.12, 0, 0, 24, 0))
    c.k(1.20, q=(0, 0, -0.02), qr=(0, 0, 0), col=(10, -4, 0), br=(64, -18, 0, 58), bl=(64, 48, 30, 74))
    c.k(1.38, q=(0, 0, -0.09), qr=(0, 6, 0), col=(-12, 12, 0), br=(70, -66, 0, 14), cab=(0, 6, 0))   # puxa o "isso!"
    c.k(1.75, q=(0, 0, -0.08), col=(-12, 10, 0), br=(70, -64, 0, 16), bl=(70, -40, 10, 0), m="punho", cab=(0, 4, 0), p=(0.12, 0, 0, 24, 0), o=(4, 0))
    return c


def tontura():
    c = Clipe("Reacao_Tontura", 3.6, True, solto=1.4, estab=0.15)
    for i in range(12):
        a = 2 * math.pi * i / 12 * 1.0
        t = i * 0.3
        s, k = math.sin(a), math.cos(a)
        c.k(t, q=(0.075 * s, 0.05 * k, -0.075 - 0.02 * abs(s)), qr=(4 * s, 5 * k, 5 * s), col=(8 * k, 7 + 10 * k, 11 * s), cab=(10 * math.sin(2 * a), 10 + 14 * k, 20 * s))
        c.k(t, bl=(70, -46 + 16 * s, 40, -40 + 24 * s), br=(70, -46 - 16 * s, 40, -40 - 24 * s))
    c.k(0, pl=(0.12, 0, 0, 20, 0), pr=(0.10, 0.03, 0, 22, 6)).k(0.9, pl=(0.12, 0, 0, 20, 0), pr=(0.10, 0.03, 0.0, 22, 26)).k(1.2, pr=(0.16, -0.03, 0.05, 26, 10)).k(1.5, pr=(0.17, -0.07, 0, 28, 0))
    c.k(2.6, pr=(0.17, -0.07, 0, 28, 10)).k(2.9, pr=(0.13, -0.01, 0.05, 24, 10)).k(3.2, pr=(0.10, 0.03, 0, 22, 0)).k(2.1, pl=(0.12, 0, 0, 20, 0))
    c.k(0, m="solta", x=(0, 20), j=(14, 0))
    return c


def risada():
    c = Clipe("Reacao_Risada", 2.8, True, 14, solto=0.6, estab=0.3)
    for i in range(14):
        alto = i % 2 == 0
        fase = math.sin(2 * math.pi * i / 14)
        c.k(i, q=(0.012 * fase, -0.04, -0.075 - (0.018 if alto else 0)), qr=(0, 11 - 7 * fase, 0), col=(6 * fase, 17 - 22 * fase + (5 if alto else -5), 0),
            cab=(8 * fase, 2 - 20 * fase + (6 if alto else -4), 5 * fase), o=(12 if alto else 2, 0))
        c.k(i, br=(104, -44 + (4 if alto else -4), 40, -56))
    c.k(0, p=(0.08, 0, 0, 20, 0), m="solta", j=(18, 0), bl=(44, -46, -60, -14))
    c.prende("l", "spine_01", (0.075, -0.215, 1.090), (0.85, 0.2, -0.3), (-0.95, -0.02, 0.0), (0.05, 1.0, 0.1))
    # Quando dobra para a frente, a mão direita bate na coxa junto com a gargalhada.
    c.prende("r", "thigh_r", (-0.125, -0.085, 0.66), (-0.8, 0.6, 0.2), (0.30, -0.45, -0.85), (0.1, 0.9, -0.45),
             [(0, 0), (6.4, 0), (8, 1), (8.5, 0.6), (9, 1), (9.5, 0.6), (10, 1), (10.5, 0.6), (11, 1), (12.6, 0), (14, 0)])
    return c


GESTOS = [aceno, palmas, gesto_vitoria, provocacao, joinha, dar_de_ombros, aqui_nao, reverencia]
POSES = [pose_heroi, pose_vitoria, pose_bracos_cruzados, pose_cintura, pose_sentado, pose_deitado, pose_agachado, pose_meditacao, pose_foto, pose_equilibrio, pose_boneco, pose_encostado]
REACOES = [susto, comemoracao, tontura, risada]
