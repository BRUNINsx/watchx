"""Vila Tombo: quarteirões de casas, largo do fim da ladeira, estacionamento e postes."""
import kit_casas as kc
import kit_rua as k
from vila_morro import laje_viva

Y = 0.15


def fileira(c, x0, x1, z, sentido, seed_pal, lojas=(), fundo=9.5, tipos=None):
    """Casas geminadas ao longo de X. sentido 1 = fachada para +Z, -1 = para -Z."""
    r = c.r
    tipos = tipos or [("platibanda", 1), ("telhado", 2), ("platibanda", 2), ("laje", 2), ("telhado", 1), ("platibanda", 2), ("laje", 3)]
    x, i = x0, 0
    while x1 - x > 4.5:
        w = float(r.uniform(5.6, 7.4))
        if x1 - x - w < 4.6:
            w = x1 - x if x1 - x < 8.2 else (x1 - x) / 2
        topo, n = tipos[(i + seed_pal) % len(tipos)]
        esc = c.em(x, Y, z) if sentido > 0 else c.em(x + w, Y, z, ry=180)
        with esc:
            H = kc.casa(c, w - 0.02, fundo, n, (seed_pal + i * 5) % 12, topo, 0.3, tijolo=topo == "laje", loja=lojas[i] if i < len(lojas) else None,
                        vista=("w" if i == 0 else "") + ("e" if x + w > x1 - 0.1 else "") if sentido > 0 else ("e" if i == 0 else "") + ("w" if x + w > x1 - 0.1 else ""))
            laje_viva(c, w - 0.02, fundo, H, topo, i)
        x += w
        i += 1


def quintal(c, x0, z0, x1, z1, n):
    """Miolo de quarteirão: muros baixos, árvores e galpãozinho."""
    r = c.r
    c.suja(Y)
    for q in range(1, n):
        x = x0 + (x1 - x0) * q / n
        c.solido(x - 0.08, Y, z0, x + 0.08, Y + 1.9, z1, "tijolo" if q % 2 else "reboco", 0.98, "concrete", sem="d", div=3.0)
    c.suja(None)
    for q in range(n * 2):
        c.planta(["mangueira", "sibipiruna", "ipe", "arbusto"][int(r.integers(4))], r.uniform(x0 + 2, x1 - 2), Y, r.uniform(z0 + 2, z1 - 2), r.uniform(0.7, 1.05))
    c.objeto("sofa", (x0 + x1) / 2 + 2, Y, z0 + 3, 20)
    c.objeto("pneu", (x0 + x1) / 2 - 3, Y, z0 + 4)


def largo(c):
    """Fim da ladeira: a pilha do Primeiro Tombo e a parede do alvo."""
    x = -80.0
    # A mureta para o carro no ato; o motorista segue voando por cima até o alvo.
    # Sem ela o carro atravessa as caixas e o corpo só sai colado no muro.
    for q in range(3):
        c.objeto("barreira_concreto", x - 2 + q * 2, 0, 45.0)
    # Pilha em pirâmide de caixas, com barris e melancias.
    for camada, n in enumerate((5, 4, 3, 2)):
        for a in range(n):
            for b in range(3 if camada < 2 else 2):
                c.objeto("caixote", x + (a - (n - 1) / 2) * 0.94, camada * 0.905, 46.0 + b * 0.94, 0, ("pilha_ladeira",))
    for q in range(4):
        c.objeto("caixa_papelao", x - 4.2 + q * 0.66, 0, 44.2, 5 * q, ("pilha_ladeira",))
        c.objeto("melancia", x + 2.4 + (q % 2) * 0.5, 0, 44.0 + (q // 2) * 0.5, 40 * q)
        c.objeto("barril", x - 3.2 + q * 2.1, 0, 50.6, 0, ("pilha_ladeira",))
    # Muro do fundo com o alvo enorme.
    c.suja(0.0)
    c.solido(-92, 0, 61.4, -68, 5.2, 62, "reboco", "#f4efe2", "concrete", b=0.0, sem="d", div=2.2)
    c.suja(None)
    c.b.caixa(-92.1, 5.2, 61.3, -67.9, 5.4, 62.1, "concreto", 1.0, sem="d")
    with c.em(x, 2.75, 61.38, ry=180):
        c.d.placa("alvo", 0, 0, 0, 4.9, 4.9)
        for s in (-1, 1):
            c.d.placa("faixa", s * 7.2, -2.3, 0.004, 9.0, 0.6)
            c.d.placa("atencao", s * 4.4, 0.6, 0.004, 1.5, 1.5)
    for sx in (-91, -69):
        c.planta("ipe", sx, 0.0, 58.5, 1.0)
        c.planta("arbusto", sx, 0.0, 56.5, 0.9)
        c.objeto("banco", sx + (1.6 if sx < -80 else -1.6), 0, 52, -90 if sx < -80 else 90)
    for sx in (-88.5, -71.5):
        for z in (39.5, 42.5):
            c.objeto("barreira_concreto", sx, 0, z, 90)
        c.objeto("cone", sx + (1.2 if sx < -80 else -1.2), 0, 38.4)
    # Oficina ao sul, de frente para a avenida.
    fileira(c, -91.8, -68.2, 81.5, 1, 9, ("borracharia", None, "acai"), 9.0, [("platibanda", 1), ("telhado", 2), ("laje", 2)])


def estacionamento(c):
    x0, x1, z0, z1 = 78.8, 146.5, 39.5, 81
    k.pista(c, 76.2, 36.7, 149.8, 83.8, "asfalto", 1.12, Y + 0.004, 4.0)
    for z, s in ((41, 1), (57.6, -1), (63.0, 1), (79.6, -1)):
        n = 21
        for i in range(n + 1):
            x = x0 + 3 + i * 3.0
            k.pintura(c, x - 0.06, min(z, z + s * 5), x + 0.06, max(z, z + s * 5), y=Y + 0.016)
        k.pintura(c, x0 + 3, z - 0.06, x0 + 3 + n * 3.0, z + 0.06, y=Y + 0.016)
    c.solido(82, Y - 0.05, 59.0, 144, Y + 0.18, 61.6, "concreto", 1.05, "concrete", sem="d", div=4.0)
    for x in range(86, 144, 9):
        c.planta(["ipe", "sibipiruna"][x % 2], x, Y + 0.15, 60.3, c.r.uniform(0.75, 0.95))
    for x in (90, 108, 126, 142):
        with c.em(x, Y + 0.15, 60.3):
            c.b.cilindro(0.10, 0, 7.5, 8, "metal", "#5a6168", r2=0.07)
            c.colisor(-0.1, 0, -0.1, 0.1, 7.5, 0.1, "metal")
            for s in (-1, 1):
                c.b.caixa(min(0, s * 1.3), 7.35, -0.05, max(0, s * 1.3), 7.45, 0.05, "metal", "#5a6168")
                c.d.caixa(s * 1.3 - 0.35, 7.28, -0.16, s * 1.3 + 0.35, 7.36, 0.16, "liso", "#fff2cc", brilho=0.8)
    k.outdoor(c, "estacionamento", 88, Y, 38.6, 8.0, 1.0, 180, 2.8)
    # Muro com mural nos fundos.
    c.suja(Y)
    c.solido(147.0, Y, 38, 147.4, Y + 3.0, 83, "reboco", "#f4efe2", "concrete", sem="d", div=2.6)
    c.suja(None)
    for i in range(6):
        with c.em(146.98, Y + 1.5, 42 + i * 7.2, ry=-90):
            u, v = (i % 2) * 0.5, ((i // 2) % 2) * 0.5
            c.d.quad((-2.6, 1.3, 0), (2.6, 1.3, 0), (2.6, -1.3, 0), (-2.6, -1.3, 0), "mural", uv=(u + 0.002, v + 0.002, u + 0.498, v + 0.25))
    # Carrinho de obstáculos para treinar.
    for i in range(7):
        c.objeto("cone", 96 + i * 5.0, Y + 0.01, 71.4 + (1.2 if i % 2 else -1.2))
    for i in range(3):
        c.objeto("barreira_plastica", 134 + i * 1.4, Y + 0.01, 50.0, 0)
    c.marca("spawn_vehicle", 84.5, Y + 0.05, 60.3 - 8.0, 180)
    c.marca("spawn_vehicle", 90.5, Y + 0.05, 52.3, 180)


def postes(c):
    """Rede elétrica da rua principal e da avenida."""
    s2 = [k.poste_fio(c, x, 26.6, Y, 8.4, 180, trafo=i % 4 == 1) for i, x in enumerate((-146, -120, -94, -67, -15.2, 11, 37, 63, 80, 106, 132, 146))]
    k.rede(c, s2[:4])
    k.rede(c, s2[4:])
    # Vão da praça: sem poste no meio, só os fios.
    for p, q in zip(s2[3], s2[4]):
        k.fio(c, p, q, 0.03)
    av = [k.poste_fio(c, x, 82.4, Y, 8.4, 0, trafo=i % 5 == 2) for i, x in enumerate((-146, -124, -100, -66, -44, -27, -14, 10, 34, 56, 80, 104, 128, 146))]
    k.rede(c, av)
    for x, z, yaw in ((-26, 82.6, 0), (66.5, 82.6, 0), (-15, 38.0, 180), (77.6, 38.0, 180), (-91, 26, 180)):
        k.placa_rua(c, "pare", x, z, yaw)


def montar(c):
    fileira(c, -127.5, -94.5, 39, -1, 0, ("mercadinho", None, "boteco"))
    fileira(c, -127.5, -94.5, 81.5, 1, 3, (None, "lanches"))
    quintal(c, -127, 49, -95, 71.5, 4)
    fileira(c, -65.5, -27, 39, -1, 6, ("farmacia", None, "padaria", None, "barbearia"))
    fileira(c, -65.5, -27, 81.5, 1, 2, ("boteco", None, "mercadinho"))
    quintal(c, -65, 49, -27.5, 71.5, 5)
    # Esquinas da ladeira com a rua principal.
    fileira(c, -72.6, -62.4, 24.6, 1, 4, ("padaria",), 9.4, [("platibanda", 2), ("telhado", 1)])
    largo(c)
    estacionamento(c)
    postes(c)
    # Trânsito parado para o engavetamento e a partida dele.
    for i, (x, z) in enumerate(((-24, 94.9), (-12, 98.0), (0, 94.9), (12, 98.0), (24, 94.9), (31, 98.0), (45, 94.9), (52, 98.0))):
        c.marca("spawn_transito", x, 0.08, z, -90)
    c.marca("spawn_avenida", -136, 0.08, 96.3, -90)
    for x in (-110, -52, 26, 100):
        c.planta("coqueiro", x, 0.2, 92, 0.95)
        c.planta("coqueiro", x + 13, 0.2, 92, 1.05)
    for x in (-140, -84, -36, 20, 60, 110):
        c.objeto("lixeira", x, Y, 101.4)
