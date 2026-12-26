"""Paradas ociosas: começam e terminam na pose do Idle_Loop, com os pés no mesmo lugar."""
import numpy as np

from movimento_base import OCIOSO, PARADO, Acao, fixa, ocioso

PARA = fixa(OCIOSO)
Q, QR, COL, CAB = (np.array(PARADO[k]) for k in ("q", "qr", "col", "cab"))
PL, PR = np.array(PARADO["pl"]), np.array(PARADO["pr"])


def _clipe(nome, T):
    c = Acao(nome, T, PARA, PARA, 0.25, 0.35, solto=1.0, respira=0.8)
    return ocioso(c, 0, T - 0.05)


def olhar_em_volta():
    """Passa o peso para a perna da frente, espia a direita, faz viseira com a mão e varre a esquerda."""
    c = _clipe("Ocioso_1", 4.6)
    c.k(0.55, q=Q + [0.05, 0.05, 0.0], qr=QR + [-4, 2, 2], col=COL + [-8, -8, -2], cab=CAB + [-20, -6, 0], pr=PR + [0, 0, 0, 0, 7])
    c.k(0.80, segura=0.55, q=Q + [0.055, 0.055, 0.004], qr=QR + [-6, 3, 3], col=COL + [-12, -8, -3], cab=CAB + [-44, -7, -4], pr=PR + [0, 0, 0, 0, 9])
    c.k(1.08, cab=CAB + [-38, -3, -7])
    c.k(1.45, bl=PARADO["bl"], ml="solta", ol=(0, 0))
    c.k(1.75, q=Q + [-0.01, 0.0, -0.025], qr=QR + [2, 0, 0], col=COL + [4, -6, 1], cab=CAB + [-4, 0, 0], pr=PR, bl=(70, -34, 30, 10), ml="plana")
    c.k(2.15, q=Q + [-0.05, -0.02, -0.01], qr=QR + [10, -2, -3], col=COL + [12, -10, 2], cab=CAB + [22, -4, 3], ml="plana", ol=(8, 6))
    c.k(2.75, q=Q + [-0.055, -0.02, -0.006], qr=QR + [16, -2, -4], col=COL + [18, -8, 3], cab=CAB + [44, 0, 5], ml="plana", ol=(9, 6))
    c.k(3.25, q=Q + [-0.05, -0.02, -0.01], qr=QR + [14, -2, -3], col=COL + [15, -9, 2], cab=CAB + [30, -8, 2], ml="plana", ol=(8, 6))
    c.k(3.85, q=Q + [0.01, 0, -0.03], qr=QR + [2, 2, 0], col=COL + [0, 0, 0], cab=CAB + [2, 4, 0], bl=(72, -60, 26, -40), ml="solta", ol=(0, 0))
    c.k(4.2, q=Q, qr=QR, col=COL, cab=CAB)
    # Mão em viseira: punho ao lado da testa, dedos cruzando para o meio, palma para baixo.
    c.prende("l", "Head", (0.165, -0.115, 1.735), (1.0, -0.25, -0.35), (-0.88, -0.45, 0.10), (-0.05, -0.25, -0.95),
             [(0, 0), (1.62, 0), (2.15, 1), (3.25, 1), (3.75, 0), (4.6, 0)])
    return c


def alongar():
    """Braços lá em cima na ponta dos pés, tomba para cada lado, solta o ar e sacode os braços."""
    c = _clipe("Ocioso_2", 4.8)
    c.k(0.35, q=Q + [0, 0, -0.05], qr=QR + [4, 4, 0], col=COL + [0, 8, 0], cab=CAB + [0, 8, 0], b=(30, -50, -30, -20), m="solta", o=(-3, 4))
    c.k(0.85, q=Q + [0, 0.02, 0.0], qr=QR + [8, 0, 0], col=COL + [0, -16, 0], cab=CAB + [0, -14, 0], b=(40, 40, -20, 62), m="aberta", x=(-40, -20), o=(14, 0))
    c.k(1.25, segura=0.30, q=Q + [0, 0.03, 0.045], qr=QR + [10, 4, 0], col=COL + [0, -34, 0], cab=CAB + [0, -22, 0], b=(60, 80, -30, 82), m="aberta", x=(-60, -34), o=(24, 0),
        pl=PL + [0, 0, 0, 0, 20], pr=PR + [0, 0, 0, 0, 24])
    c.k(2.05, q=Q + [-0.05, 0.0, -0.01], qr=QR + [10, 2, -5], col=COL + [0, -20, 24], cab=CAB + [0, -4, 12], b=(60, 78, -30, 82), x=(-60, -30), m="aberta", o=(20, 0), pl=PL, pr=PR)
    c.k(2.75, q=Q + [0.06, 0.02, -0.01], qr=QR + [6, 2, 5], col=COL + [0, -20, -26], cab=CAB + [0, -4, -12], b=(60, 78, -30, 82), x=(-60, -30), m="aberta", o=(20, 0))
    c.k(3.15, q=Q + [0.0, 0, -0.01], qr=QR + [2, 0, 0], col=COL + [0, -12, 0], cab=CAB + [0, -2, 0], b=(84, 40, 60, 40), m="aberta", x=(0, 0), o=(10, 0))
    c.k(3.50, q=Q + [0, 0, -0.06], qr=QR + [0, 6, 0], col=COL + [0, 12, 0], cab=CAB + [0, 14, 0], b=(76, -66, 50, -76), m="solta", o=(-6, 2))
    for i, t in enumerate((3.70, 3.84, 3.98, 4.12)):
        s = 1 if i % 2 else -1
        c.k(t, bl=(76, -72, 56 + 16 * s, -72), br=(76, -72, 56 - 16 * s, -72), col=COL + [5 * s, 4 - 2 * i, 0], cab=CAB + [0, 6 - 2 * i, 0], x=(10 + 26 * s, 6))
    c.k(4.4, q=Q, qr=QR, col=COL, cab=CAB)
    return c


def cocar_cabeca():
    """Mão na nuca, coça rápido, olha para cima procurando a resposta e desiste com um suspiro."""
    c = _clipe("Ocioso_3", 4.0)
    c.k(0.30, q=Q + [0.01, 0, -0.02], col=COL + [2, 4, 0], cab=CAB + [0, 6, 4], br=(70, -40, 20, 10), mr="garra")
    c.k(0.70, q=Q + [0.045, 0.02, -0.008], qr=QR + [4, 0, 4], col=COL + [4, -8, -5], cab=CAB + [8, -4, 13], mr="garra", pr=PR + [0, 0, 0, 0, 6], **{"or": (13, -2)})
    for i in range(9):
        s = 1 if i % 2 else -1
        c.k(0.85 + 0.11 * i, xr=(0, 10 + 15 * s), cab=CAB + [8, -5 + 1.5 * s, 13 + 1.2 * s], **{"or": (13 + 1.5 * s, -2)})
    c.k(2.05, segura=0.45, q=Q + [0.045, 0.01, -0.01], qr=QR + [4, 0, 4], col=COL + [6, -10, -4], cab=CAB + [-16, -20, 9], mr="garra", pr=PR + [0, 0, 0, 0, 6], **{"or": (12, -2)})
    c.k(2.90, q=Q + [0.01, 0, 0.004], qr=QR + [1, 0, 0], col=COL + [0, -6, 0], cab=CAB + [0, -6, 0], br=(64, -20, 24, 20), mr="solta", o=(8, 0), pr=PR)
    c.k(3.25, q=Q + [0, 0, -0.035], qr=QR, col=COL + [0, 7, 0], cab=CAB + [0, 11, -3], br=(76, -72, 40, -66), o=(-5, 0))
    c.k(3.65, q=Q, qr=QR, col=COL, cab=CAB, o=(0, 0))
    c.prende("r", "Head", (-0.150, 0.135, 1.735), (-1.0, 0.20, 0.10), (0.75, 0.10, 0.62), (0.55, -0.80, -0.10),
             [(0, 0), (0.18, 0), (0.70, 1), (2.45, 1), (2.90, 0), (4.0, 0)])
    return c


OCIOSOS = [olhar_em_volta, alongar, cocar_cabeca]
