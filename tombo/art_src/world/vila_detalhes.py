"""Vila Tombo: o que o uso deixa na rua — bueiros, remendos, trincas, folhas, mato e carros parados."""
import numpy as np

from sertao_base import trinca

Y = 0.15
# Trechos de asfalto: (x0, z0, x1, z1), corridos no eixo mais longo.
RUAS = ((-148, 28, 148, 36), (-148, 84.5, 148, 90.8), (-148, 93.3, 148, 99.5), (-24, 38, -17, 83), (68.5, 38, 75.5, 83), (-137.5, 38, -130.5, 83), (68.5, -70, 75.5, 26))
CARROS = ("carro_parado", "carro_parado_b", "carro_parado", "carro_parado_c", "carro_parado_b")


def deitada(c, nome, x, z, w, h, y=0.013, yaw=0.0):
    with c.em(x, y, z, ry=yaw):
        with c.em(rx=-90):
            c.d.placa(nome, 0, 0, 0, w, h)


def asfalto(c, r):
    for x0, z0, x1, z1 in RUAS:
        longo = max(x1 - x0, z1 - z0)
        for i in range(int(longo / 24)):
            s = (i + 0.5) * 24 + r.uniform(-7, 7)
            x, z = (x0 + s, r.uniform(z0 + 1.6, z1 - 1.6)) if x1 - x0 > z1 - z0 else (r.uniform(x0 + 1.4, x1 - 1.4), z0 + s)
            if not (x0 < x < x1 and z0 < z < z1):
                continue
            tipo = i % 3
            if tipo == 0:
                deitada(c, "bueiro", x, z, 0.86, 0.86)
            elif tipo == 1:                                       # remendo de asfalto mais novo
                a, b = r.uniform(0.7, 1.8), r.uniform(0.5, 1.1)
                with c.em(x, 0.008, z, ry=r.uniform(-6, 6)):
                    c.d.quad((-a, 0, -b), (a, 0, -b), (a, 0, b), (-a, 0, b), "asfalto", r.uniform(0.68, 0.8))
            for _ in range(2):
                trinca(c, x + r.uniform(-5, 5), min(max(z + r.uniform(-2, 2), z0), z1), 0.009, r, 1.5)
    # Bocas de lobo na sarjeta.
    for z in (27.78, 36.22):
        for x in (-104, -48, -2, 48, 92, 130):
            deitada(c, "grelha", x, z, 0.9, 0.5)
    for z in (84.28, 99.72):
        for x in (-116, -58, 14, 98):
            deitada(c, "grelha", x, z, 0.9, 0.5)


def folhas(c, r):
    """Folha seca e papel juntam na sarjeta e no pé das árvores."""
    secas = ("#b5842c", "#8d5a24", "#d9a83c", "#6f7a34")
    papel = ("#f2ede0", "#e8d9a8", "#c8d8e8", "#e08a7a")

    def solta(x, y, z, papelao=False):
        a = r.uniform(0.05, 0.10) * (1.5 if papelao else 1.0)
        with c.em(x, y + r.uniform(0.012, 0.03), z, ry=r.uniform(0, 360), rx=r.uniform(-14, 14)):
            c.d.quad((-a, 0, 0), (0, 0, -a * 0.6), (a, 0, 0), (0, 0, a * 0.6), "liso", (papel if papelao else secas)[int(r.integers(4))])

    for tipo in ("mangueira", "ipe", "sibipiruna"):
        for x, y, z, _, e, _ in c.plantas.get(tipo, []):
            if -120 < x < 150 and 20 < z < 101 and y < 0.5:
                for _ in range(9):
                    solta(x + r.normal(0, 1.6 * e), y, z + r.normal(0, 1.6 * e))
    for z, y in ((27.7, 0.0), (36.3, 0.0), (84.2, 0.0), (99.8, 0.0), (38.3, Y), (82.3, Y)):
        for _ in range(60):
            solta(r.uniform(-130, 74), y, z + r.normal(0, 0.12), r.random() < 0.3)


def mato(c, r):
    """Tufos na junta entre a parede e a calçada e na beira do meio-fio."""
    for z, dz in ((38.86, 0.08), (81.66, 0.08), (36.62, 0.05), (83.9, 0.05)):
        for _ in range(26):
            x = r.uniform(-126, 66)
            if -92 < x < -68 or -25 < x < -16:                    # largo e transversal
                continue
            c.planta("capim", x, Y - 0.02, z + r.uniform(-dz, dz), r.uniform(0.35, 0.7), None, float(r.uniform(0.85, 1.1)))


def lixo(c, r):
    """Sacos de lixo esperando o caminhão, junto dos postes."""
    for x, z in ((-119, 26.0), (-43, 82.0), (36, 26.0), (57, 82.0), (-28, 37.6), (12.6, 82.2)):
        for k in range(3):
            q = 0.24 + 0.05 * (k % 2)
            with c.em(x + k * 0.46 - 0.4, Y + q * 0.72, z + 0.1 * (k % 2), ry=40 * k):
                c.b.bola(q, 8, 6, "liso", "#22252c", brilho=0.55)
            with c.em(x + k * 0.46 - 0.4, Y + q * 1.68, z + 0.1 * (k % 2)):
                c.d.cilindro(0.02, 0, 0.12, 5, "liso", "#22252c", r2=0.07)
        c.colisor(x - 0.65, Y, z - 0.25, x + 0.78, Y + 0.42, z + 0.3, "dirt")


def parados(c):
    """Carros estacionados: objetos soltos, que amassam a pilha e explodem com pancada forte."""
    n = 0
    vagas = ((43.5, 180, (3, 4, 8, 13, 18)), (55.1, 0, (7, 15)), (65.5, 180, (4, 12)), (77.1, 0, (1, 6, 7, 11, 17)))
    for z, yaw, quais in vagas:
        for i in quais:
            c.objeto(CARROS[n % 5], 83.3 + i * 3.0, Y + 0.02, z, yaw + (n * 7) % 5 - 2)
            n += 1
    for x, z, yaw in ((-58, 35.3, 90), (-47, 35.3, 90), (-34, 35.3, 90), (12, 35.3, 90), (49, 35.3, 90), (-112, 28.7, -90), (40, 28.7, -90)):
        c.objeto(CARROS[n % 5], x, 0.02, z, yaw)
        n += 1


def montar(c):
    r = np.random.default_rng(77)                                 # sorteio próprio: não muda o resto do mapa
    asfalto(c, r)
    folhas(c, r)
    mato(c, r)
    lixo(c, r)
    parados(c)
