"""Vila Tombo: ruas, quarteirões, praia, morro e limites."""
import math

import numpy as np

import kit_rua as k

X0, X1 = -150.0, 150.0
TOPO = 16.0                      # altura do mirante
LAD_Z0, LAD_Z1 = -70.0, 20.0     # começo e fim da ladeira


def ladeira(z):
    """Altura da ladeira, com as quinas arredondadas para o carro não decolar no começo."""
    s, r = TOPO / (LAD_Z1 - LAD_Z0), 7.0
    y = np.clip((LAD_Z1 - z) * s, 0.0, TOPO)
    d1, d0 = z - (LAD_Z0 - r), (LAD_Z1 + r) - z
    if 0 < d1 < 2 * r:
        y = TOPO - s * d1 * d1 / (4 * r)
    if 0 < d0 < 2 * r:
        y = s * d0 * d0 / (4 * r)
    return float(y)


def praia(z):
    """Areia plana até perto da água e descida suave."""
    t = np.clip((z - 138.0) / 20.0, 0, 1)
    return -0.12 - 1.7 * t * t


def _ruido(x, z):
    return (math.sin(x * 0.11 + z * 0.07) + math.sin(x * 0.053 - z * 0.13 + 1.7) + 0.6 * math.sin(x * 0.23 + 2.0) * math.cos(z * 0.19)) / 2.6


def morro(x, z):
    """Terreno natural a oeste e ao norte."""
    base = ladeira(min(z, 24.0))
    oeste = max(-97.0 - x, 0.0)
    # A encosta oeste morre devagar até a rua principal.
    cai = np.clip((24.0 - z) / 95.0, 0, 1)
    oeste *= 0.12 + 0.88 * cai * cai * (3 - 2 * cai)
    y = base + oeste * 0.42 + _ruido(x, z) * min(oeste * 0.10, 1.6)
    norte = max(-112.0 - z, 0.0)
    if x < -13.0:
        y = max(y, base) + norte * 0.42
    else:
        y = 5.0 + max(-100.0 - z, 0.0) * 0.5 + _ruido(x, z) * 1.2
    sul = np.clip((24.0 - z) / 26.0, 0, 1)
    sul = sul * sul * (3 - 2 * sul)
    return float(0.15 + (y - 0.15) * (sul if x < -13 else 1.0))


def terreno(c, x0, z0, x1, z1, f, camada, sup, passo=5.0, tom=1.0, colide=True, cor2=None):
    """Malha de altura com normais suaves e colisão em triângulos."""
    nx, nz = max(1, round((x1 - x0) / passo)), max(1, round((z1 - z0) / passo))
    xs, zs = np.linspace(x0, x1, nx + 1), np.linspace(z0, z1, nz + 1)
    P, N, C = [], [], []
    for z in zs:
        for x in xs:
            P.append((x, f(x, z), z))
            e = 0.6
            n = np.array([f(x - e, z) - f(x + e, z), 2 * e, f(x, z - e) - f(x, z + e)])
            n /= np.linalg.norm(n)
            N.append(n)
            g = tom * (0.90 + 0.13 * _ruido(x * 2.1, z * 1.7))
            C.append(np.array([g, g, g]) if cor2 is None else np.array([g, g, g]) * (1 - (1 - n[1]) * 0.0))
    I = []
    for j in range(nz):
        for i in range(nx):
            a = j * (nx + 1) + i
            I += [(a, a + nx + 1, a + 1), (a + 1, a + nx + 1, a + nx + 2)]
    P = np.array(P)
    c.b.add(P, N, c.b._uv(P, (1, 0, 0), (0, 0, 1), camada), I, camada, np.array(C))
    if colide:
        c.triangulos(P, I, sup)


def ruas(c):
    c.colisor(X0 - 40, -4, -160, X1 + 40, 0, 108, "asphalt")
    P = k.pista
    # Leste-oeste: rua principal e avenida.
    P(c, X0, 27.5, X1, 36.5)
    P(c, X0, 84, X1, 91.2)
    P(c, X0, 92.8, X1, 100)
    # Transversais.
    for x0, x1 in ((-24.5, -16.5), (68, 76), (-138, -130)):
        P(c, x0, 36.5, x1, 84)
    P(c, 68, -72, 76, 27.5)
    P(c, -14, -100, 150, -72, "asfalto", 1.08)
    # Pintura.
    for a, b in ((-150, -140), (-128, -26), (-15, 66), (78, 150)):
        k.tracejado(c, a, b, 32.0, cc=k.AMARELO)
    for zz in (87.7, 96.3):
        for a, b in ((-150, -140), (-128, -27), (-14, 66), (78, 150)):
            k.tracejado(c, a, b, zz)
    for zz in (84.35, 90.85, 93.15, 99.65):
        for a, b in (((-150, 150),) if zz > 90 else ((-150, -138), (-130, -24.5), (-16.5, 68), (76, 150))):
            k.pintura(c, a, zz - 0.06, b, zz + 0.06)
    for x in (-20.5, 72, -134):
        k.tracejado(c, 41.5, 79, x, "z", cc=k.AMARELO)
    k.tracejado(c, -70, 22, 72, "z", cc=k.AMARELO)
    for x0, x1 in ((-24.2, -16.8), (68.3, 75.7), (-137.7, -130.3)):
        k.zebra(c, x0, 37.4, x1, 40.4)
        k.zebra(c, x0, 80.0, x1, 83.0)
    for x in (-28.5, -12.5, 64.0, 80.0):
        k.zebra(c, x - 1.6, 27.8, x + 1.6, 36.2, "z")
        k.zebra(c, x - 1.6, 84.6, x + 1.6, 91.0, "z")
        k.zebra(c, x - 1.6, 93.0, x + 1.6, 99.4, "z")
    # Canteiro central da avenida.
    for a, b in ((-150, -31), (-10, 61.5), (82.5, 150)):
        c.solido(a, -0.2, 91.2, b, 0.2, 92.8, "concreto", 1.05, "concrete", sem="d", div=6.0)
        P(c, a + 0.2, 91.4, b - 0.2, 92.6, "grama", 1.0, 0.205, 4.0)


def quadras(c):
    Q = k.quadra
    Q(c, -130, 36.5, -92, 84, miolo="grama", tom=0.95)
    Q(c, -68, 36.5, -24.5, 84, miolo="grama", tom=0.95)
    Q(c, -92, 62, -68, 84, miolo="concreto")
    Q(c, -16.5, 36.5, 68, 84, miolo="concreto", tom=0.86)
    Q(c, 76, 36.5, 150, 84, miolo=None)
    Q(c, -150, 36.5, -138, 84, miolo="grama")
    Q(c, -150, 24, -87, 27.5, miolo=None)
    Q(c, -73, 13, -62, 27.5, miolo=None)
    Q(c, 76, 25, 150, 27.5, miolo=None)
    # Largo do Tombo: paralelepípedo no nível da rua, onde a ladeira termina.
    k.pista(c, -92, 36.5, -68, 62, "paralelepipedo", 1.0, 0.0, 3.0)


def beira_mar(c):
    # Calçadão de ondas e areia.
    c.b.caixa(X0, -1.6, 100, X1, 0.15, 100.2, "concreto", 1.05, sem="d", div=6.0)
    k.pista(c, X0, 100.2, X1, 107.6, "calcadao", 1.0, 0.15, 3.0)
    c.b.caixa(X0, -1.6, 107.6, X1, 0.15, 108, "concreto", 1.08, sem="dn", div=6.0)
    c.colisor(X0, -2, 100, X1, 0.15, 108, "concrete")
    terreno(c, X0 - 30, 108, X1 + 30, 176, lambda x, z: praia(z) + 0.05 * _ruido(x * 3, z * 3) * (1 if z > 110 else 0), "areia", "sand", 6.0)
    # Rampas do calçadão para a areia (carro também desce).
    for x in (-112, 6, 92):
        P = [(x - 4, 0.15, 107.6), (x + 4, 0.15, 107.6), (x + 4, -0.14, 111), (x - 4, -0.14, 111)]
        c.b.quad(*P, "concreto", 1.0)
        c.convexo(P + [(x - 4, -1, 107.6), (x + 4, -1, 107.6), (x + 4, -1, 111), (x - 4, -1, 111)], "concrete")


def encosta(c):
    terreno(c, -150, -112, -97, 24, morro, "grama", "grass", 5.0)
    terreno(c, -290, -112, -150, 24, morro, "grama", "grass", 12.0, colide=False)
    terreno(c, -150, -150, -14, -112, morro, "grama", "grass", 6.0)
    terreno(c, -290, -250, -150, -112, morro, "grama", "grass", 14.0, colide=False)
    terreno(c, -150, -250, -14, -150, morro, "grama", "grass", 12.0, colide=False)
    terreno(c, -14, -150, 150, -100, morro, "grama", "grass", 6.0)
    terreno(c, -14, -250, 190, -150, morro, "grama", "grass", 12.0, colide=False)
    # Arrimo ao norte do boliche.
    c.solido(-14, -0.5, -100.6, 150, 5.4, -100, "pedra", 1.0, "concrete", sem="dn", div=3.0)
    c.b.caixa(-14, 5.4, -100.75, 150, 5.62, -99.85, "concreto", 1.0, sem="d", div=6.0)
    # Fundo plano sob a encosta que cruza a rua principal a oeste.
    c.solido(-190, -0.5, 23.4, -87, 0.9, 24.0, "pedra", 1.0, "concrete", sem="dn", div=3.0)


def limites(c):
    """Muro leste, paredes invisíveis altas e a zona que devolve quem cair."""
    for i in range(33):
        z = -100 + i * 6.2
        if z > 100:
            break
        c.b.caixa(148.0, -0.2, z, 148.25, 4.2, z + 5.9, "concreto", 0.95 if i % 2 else 1.02, sem="de", div=3.0)
        c.b.caixa(147.85, -0.2, z + 5.9, 148.35, 4.45, z + 6.2, "concreto", 0.85, sem="de")
        if i % 5 == 2:
            with c.em(147.98, 2.1, z + 2.95, ry=-90):
                c.d.placa("faixa", 0, -1.2, 0, 5.6, 0.56)
    for a in ((148, -4, -160, 152, 60, 160), (-153, -4, -160, -150, 80, 160), (-160, -4, -154, 160, 80, -150), (-160, -4, 159, 160, 60, 163)):
        c.colisor(*a, "limite")
    # Paredes nas pontas das ruas: túnel fechado por barreiras de obra.
    for x, s in ((-149.2, 1), (147.4, -1)):
        for z0, z1 in ((27.5, 36.5), (84, 100)):
            n = int((z1 - z0) / 2.05)
            for q in range(n):
                with c.em(x, 0, z0 + (q + 0.5) * (z1 - z0) / n, ry=90 * s):
                    c.b.caixa(-1.0, 0, -0.3, 1.0, 0.3, 0.3, "concreto", 1.0, sem="d")
                    c.b.caixa(-1.0, 0.3, -0.12, 1.0, 1.0, 0.12, "concreto", 1.0, sem="d")
                    c.d.placa("faixa", 0, 0.66, 0.125, 1.9, 0.3)
            c.colisor(x - 0.3, 0, z0, x + 0.3, 1.0, z1, "concrete")


def montar(c):
    ruas(c)
    quadras(c)
    beira_mar(c)
    encosta(c)
    limites(c)
