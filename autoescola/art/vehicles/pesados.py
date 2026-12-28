"""Fichas dos caminhões e ônibus, montadas por família a partir de poucas medidas."""
from specs import S

PI = 3.14159265


def cabine_avancada(nome, zt, base, piso, alto, **k):
    """Cabine sobre o motor. zt = parede de trás, base = borda de baixo, alto = teto."""
    s = S[nome]
    zf, W, (ex, ey, ez) = s["front"] + 0.0, k.pop("W", s["size"][0] / 2 - 0.03), s["eye"]
    b = ey - k.pop("queixo", 0.44)                                          # linha do vidro
    dr = k.pop("porta_fim", ez + 0.26)
    pt = alto - 0.2
    arco = s["axles"][0]
    pe = arco["z"] - arco["r"] - 0.1                                        # onde começa a caixa de roda
    pb = max(base + 0.1, arco["r"] * 2 + 0.12)                               # pé da porta, acima da roda
    f = {
        "W": W, "cinto": b, "quina": 0.1, "coroa": 0.06, "tomba": 0.035,
        "lado": [(zf + 0.03, base, 0.1), (zt, base + 0.02, 0.03), (zt, alto, 0.1), (zf + 0.42, alto, 0.35, 0.012), (zf + 0.1, b + 0.05, 0.5), (zf, b - 0.45, 0.4)],
        "planta": [(W - 0.2, zf - 0.02, 0.26), (W, zf + 0.42, 0.7), (W, zt, 0.08)],
        "vao": (zf, zt - 0.05, piso), "dentro_z": ez, "limpador_y": b - 0.03,
        "parabrisa": [(W - 0.1, b - 0.02, 0.07), (W - 0.17, pt - 0.02, 0.1)], "parabrisa_topo": zf + 0.42,
        "porta": [(zf + 0.4, pb, 0.05), (dr, pb, 0.05), (dr, alto - 0.12, 0.08), (zf + 0.56, alto - 0.12, 0.12), (zf + 0.4, b + 0.1, 0.2)],
        "janela": [(zf + 0.47, b + 0.02, 0.04), (dr - 0.07, b + 0.02, 0.04), (dr - 0.07, pt, 0.06), (zf + 0.62, pt, 0.08)],
        "portas_cab": ((-1, "l"), (1, "r")),
        "recessos": [([(zf + 0.46, base + 0.06, 0.03), (pe, base + 0.06, 0.03), (pe, pb - 0.05, 0.03), (zf + 0.46, pb - 0.05, 0.03)], W - 0.24, "plastic")],
        "macaneta": (dr - 0.16, b - 0.12), "mat_macaneta": "piano",
        "faixas": [([(zf - 0.2, 0.0), (zt + 0.2, 0.0), (zt + 0.2, base + 0.3), (zf - 0.2, base + 0.3)], "plastic")],
        "frente_d": [([(W - 0.17, base + 0.13, 0.02), (W - 0.03, base + 0.13, 0.03), (W - 0.03, base + 0.31, 0.03), (W - 0.17, base + 0.31, 0.02)], "#lens_turn", 0.006), ([(W - 0.52, base + 0.12, 0.03), (W - 0.36, base + 0.12, 0.02), (W - 0.36, base + 0.32, 0.02), (W - 0.52, base + 0.32, 0.03)], "#lens_high", 0.01),
                     ([(W - 0.355, base + 0.12, 0.02), (W - 0.175, base + 0.12, 0.02), (W - 0.175, base + 0.32, 0.02), (W - 0.355, base + 0.32, 0.02)], "#lens", 0.01)],
        "frente_c": [([(W - 0.5, b - 0.62, 0.03), (W - 0.42, b - 0.2, 0.05)], "#grille", 0.02), ([(0.5, base + 0.1, 0.03), (0.5, base + 0.3, 0.03)], "void", 0.02)],
        "tras_d": [], "tras_c": [], "prof_farol": 0.4,
        "placas": [("plate", (0, base + 0.2, zf - 0.005), 0.4, 0.13, PI)],
        "espelho": (W + 0.16, ey - 0.12, zf + 0.33), "espelho_base": (W - 0.06, ey + 0.16, zf + 0.42), "espelho_tam": (0.19, 0.36),
        "limpadores": (("l", -0.12, 0.72), ("r", W - 0.22, 0.72)),
        "headlight": [round(W - 0.27, 3), round(base + 0.22, 3), round(zf - 0.02, 3)],
        "canos": [([(W + 0.0, b - 0.35, dr + 0.05), (W + 0.05, b - 0.3, dr + 0.05), (W + 0.05, alto - 0.5, dr + 0.05), (W - 0.02, alto - 0.45, dr + 0.05)], 0.014, "chrome")],
        "defletor": (zf + 0.45, zt - 0.05, alto - 0.05, alto + 0.42, W - 0.12),
        "cabine": {"pesado": True, "centro": ex + 0.6, "raio": 0.215, "incl": 0.62, "raios": "4", "volante": (0, -0.41, -0.44), "quadro": (0, -0.425, -0.72), "giros": "rpm_truck", "vel": "speed_truck", "tela": "radio",
                   "luvas": W - 0.42, "marchas": 6, "alt_cambio": 0.3, "console_y": piso + 0.5, "cambio_z": ez - 0.3, "espelho": (0.5, 0.16, zf + 0.26 - ez), "banco": 0.52, "coluna_b": ez + 0.36, "quebra_incl": -0.04, "pedal_z": ez - 0.82},
    }
    cab = k.pop("cabine", {})
    f.update(k)
    f["cabine"].update(cab)
    return f


def onibus(nome, piso, alto, frisos, portas, **k):
    """Carroceria de ônibus: frisos = divisões das janelas em z (pares), portas = (z0, z1, y0, y1)."""
    s = S[nome]
    zf, W, (ex, ey, ez) = s["front"], s["size"][0] / 2, s["eye"]
    zt = s["rear"] or zf + s["size"][2]
    b = ey - 0.45
    base = k.pop("base", 0.32)
    jb, jt = k.pop("vidros", (1.42, alto - 0.62))
    pb, pt = k.pop("para", (b - 0.32, alto - 0.5))
    mot = [(zf + 0.2, jb - 0.02, 0.06), (ez + 0.42, jb - 0.02, 0.06), (ez + 0.42, jt, 0.06), (zf + 0.3, jt, 0.1)]
    out = [([(a, jb, 0.05), (c, jb, 0.05), (c, jt, 0.05), (a, jt, 0.05)], l) for a, c, l in frisos]
    f = {
        "W": W, "cinto": b, "quina": 0.12, "coroa": 0.05, "tomba": 0.02, "parede": 0.05,
        "lado": [(zf + 0.04, base, 0.12), (zt - 0.02, base + 0.03, 0.12), (zt, alto, 0.25), (zf + 0.3, alto, 0.4, 0.0), (zf + 0.06, b + 0.3, 0.8), (zf, b - 0.4, 0.4)],
        "planta": [(W - 0.24, zf - 0.02, 0.3), (W, zf + 0.42, 0.9), (W, zt - 0.02, 0.14)],
        "vao": (zf, zt - 0.06, piso), "dentro_z": ez, "limpador_y": pb, "basculas": True,
        "parabrisa": [(W - 0.06, pb, 0.1), (W - 0.1, pt, 0.12)], "parabrisa_topo": zf + 0.3, "vigia": [(W - 0.35, jb + 0.12, 0.1), (W - 0.38, jt - 0.02, 0.12)],
        "janela": mot, "janela_lado": -1, "outras": out, "portas": portas,
        "longe": [([(zf + 0.35, jb), (zt - 0.4, jb), (zt - 0.4, jt), (zf + 0.4, jt)], 0)],
        "faixas": [([(zf - 0.3, 0.0), (zt + 0.3, 0.0), (zt + 0.3, base + 0.14), (zf - 0.3, base + 0.14)], "plastic")],
        "frente_d": [([(W - 0.16, 0.62, 0.02), (W - 0.02, 0.62, 0.03), (W - 0.02, 0.84, 0.03), (W - 0.16, 0.84, 0.02)], "#lens_turn", 0.006), ([(W - 0.56, 0.62, 0.05), (W - 0.37, 0.62, 0.02), (W - 0.37, 0.84, 0.02), (W - 0.52, 0.84, 0.05)], "#lens_high", 0.01),
                     ([(W - 0.365, 0.62, 0.02), (W - 0.165, 0.62, 0.02), (W - 0.165, 0.84, 0.02), (W - 0.365, 0.84, 0.02)], "#lens", 0.01)],
        "frente_c": [([(0.55, 0.62, 0.04), (0.52, 0.8, 0.04)], "#grille", 0.02), ([(0.95, pt + 0.08, 0.03), (0.92, pt + 0.32, 0.03)], "#sign", 0.012)],
        "tras_d": [([(W - 0.24, 1.18, 0.02), (W - 0.06, 1.18, 0.02), (W - 0.06, 1.42, 0.02), (W - 0.24, 1.42, 0.02)], "#lens_stop", 0.006), ([(W - 0.24, 0.99, 0.02), (W - 0.06, 0.99, 0.02), (W - 0.06, 1.17, 0.02), (W - 0.24, 1.17, 0.02)], "#lens_turn", 0.006),
                   ([(W - 0.24, 0.85, 0.02), (W - 0.06, 0.85, 0.02), (W - 0.06, 0.98, 0.02), (W - 0.24, 0.98, 0.02)], "#lens_rev", 0.006)],
        "tras_c": [([(0.62, 0.66, 0.03), (0.62, 1.1, 0.03)], "#grille", 0.015)], "prof_farol": 0.45, "prof_lanterna": 0.3,
        "placas": [("plate", (0, 0.5, zf + 0.012), 0.4, 0.13, PI), ("plate", (0, 0.56, zt + 0.01), 0.4, 0.13, 0)], "baixo": True,
        "espelho": (W + 0.14, ey + 0.02, zf - 0.12), "espelho_base": (W - 0.14, pt + 0.06, zf + 0.2), "espelho_tam": (0.2, 0.34), "espelho_baixo": False, "mat_espelho": "plastic",
        "limpadores": (("l", -0.05, 0.85), ("r", W - 0.15, 0.85)), "headlight": [round(W - 0.27, 3), 0.73, round(zf - 0.02, 3)],
        "sliding": {"r": [0.09, 0, portas[0][1] - portas[0][0] - 0.05]} if portas else {}, "fixed": ["mirror_l", "mirror_r"],
        "faixa_y": 1.12, "faixa_l": [(zf + 0.5, -0.8, False), (-0.8, 0.8, True), (0.8, zt - 0.2, False)], "faixa_tras": None,
        "salao": {"teto": alto - 0.06, "fileiras": k.pop("fileiras"), "postes": k.pop("postes", []), "corrimao": k.pop("corrimao"), "divisoria": (ez + 0.62, -W + 0.06, ex + 0.34, ey - 0.15)},
        "cabine": {"pesado": True, "centro": ex + 0.47, "painel_ate": ex + 0.64, "raio": 0.225, "incl": 0.75, "raios": "4", "volante": (0, -0.42, -0.4), "quadro": (0, -0.4, -0.6), "borda": ez - 0.54, "giros": "rpm_truck", "vel": "speed_truck",
                   "forros": (), "alt_cambio": 0.12, "console_y": piso + 0.62, "cambio_z": ez - 0.22, "espelho": (0.55, 0.36, zf + 0.26 - ez), "coluna_a": False, "banco": 0.5, "coluna_b": ez + 0.36, "pedal_z": ez - 0.66, "tecido": ("cloth", "blue"), "friso_esq": False},
    }
    ps = sorted((p[0] - 0.03, p[1] + 0.03) for p in portas)
    z, dir_ = zf + 0.5, []
    for a, c in ps + [(zt - 0.2, zt)]:
        if a - z > 0.3:
            if a - z > 2.2:
                m = (a + z) / 2
                dir_ += [(z, m - 0.8, False), (m - 0.8, m + 0.8, True), (m + 0.8, a, False)]
            else:
                dir_.append((z, a, False))
        z = c
    f["faixa_r"] = dir_
    sal, cab = k.pop("salao", {}), k.pop("cabine", {})
    f.update(k)
    f["salao"].update(sal)
    f["cabine"].update(cab)
    if s["trailer"] is None:
        f["faixa_tras"] = (W - 0.1, 1.55) if False else None
    return f


def pares(z0, z1, n, lado, vao=0.09):
    """n janelas iguais entre z0 e z1."""
    p = (z1 - z0) / n
    return [(z0 + i * p + vao / 2, z0 + (i + 1) * p - vao / 2, lado) for i in range(n)]


FICHAS = {
    "caminhao_toco": cabine_avancada("caminhao_toco", -2.3, 0.42, 1.15, 2.86,
        carga={"tipo": "bau", "chassi": (-3.2, 4.2), "z": (-2.15, 4.27), "y": (1.12, 3.0), "x": 1.25, "luz_y": 0.92, "tanques": [(-1, -1.75, -0.65, 0.66, 0.25, "alu")], "caixas": [(1, -1.7, -0.9, 0.48, 0.92, "frame")], "saias": [(-0.5, 1.0)], "escola": (1.25, 1.75, -2.05, 4.2)}),
    "carreta": cabine_avancada("carreta", -0.95, 0.42, 1.42, 3.45, queixo=0.46,
        cabine={"marchas": 6}, outras=[], defletor=(-2.6, -1.0, 3.38, 3.86, 1.1),
        carga={"tipo": "cavalo", "chassi": (-2.2, 2.62), "chassi_y": 0.9, "z": (0, 2.7), "luz_y": 0.72, "luz_x": 0.75, "quinta": (1.3, 1.17), "passarela": (-0.8, 0.45), "tanques": [(-1, -0.95, 0.75, 0.66, 0.3, "alu"), (1, -0.95, 0.55, 0.66, 0.3, "alu")], "tanque_x": 0.86},
        trailer={"carga": {"tipo": "sider", "chassi": (-0.9, 12.4), "chassi_y": 1.05, "z": (-1.2, 12.47), "y": (1.2, 3.9), "x": 1.275, "luz_y": 0.95, "pes": 2.3, "saias": [(2.8, 5.9)], "caixas": [(-1, 10.0, 11.2, 0.6, 1.0, "frame")], "escola": (1.275, 2.3, -1.1, 12.4)}}),
    "onibus_urbano": onibus("onibus_urbano", 0.86, 3.14, pares(-4.6, 5.55, 8, -1) + pares(-4.35, -1.0, 3, 1) + pares(0.35, 4.25, 3, 1), [(-5.72, -4.45, 0.38, 2.62), (-0.9, 0.3, 0.38, 2.62), (4.35, 5.5, 0.38, 2.62)],
        fileiras=[-3.6, -2.75, -1.9, 1.1, 1.95, 2.8, 3.65, 5.3], postes=[-4.1, -2.3, -1.1, 0.5, 2.4, 4.2], corrimao=(-4.0, 5.6)),
}
