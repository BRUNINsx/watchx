"""Medidas de todos os modelos: fonte única dos geradores e dos JSON que a física lê.

Frente = -Z, origem no chão. Nos rígidos a origem é o centro do comprimento (a baliza e
as faixas medem os cantos por ela), sempre entre os eixos; no conjunto articulado é o
meio dos eixos da unidade da frente, e o reboque tem a origem no pino-rei.
`python specs.py` regrava só os JSON."""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "vehicles"))

CORES = {
    "Branco": "#eef0ef", "Prata": "#b4b8bc", "Grafite": "#4a4e54", "Preto": "#121316", "Vermelho": "#b3151c", "Azul": "#1d4f91",
    "Verde": "#2d5a3d", "Areia": "#c9b99a", "Laranja": "#d8571c", "Amarelo": "#e7b416", "Vinho": "#5b1622", "Turquesa": "#1f8a8c",
}
RODAS = {"aco": "Aço com calota", "liga5": "Liga de 5 raios", "liga10": "Liga de 10 raios", "ferro": "Ferro preto", "off": "Liga robusta",
         "raiada": "Raiada", "liga3": "Liga de 3 raios", "liga6": "Liga de 6 raios", "aluminio": "Alumínio polido", "aerodinamica": "Aerodinâmica"}
ACESS = {"rack": "Rack de teto", "aerofolio": "Aerofólio", "bau": "Baú traseiro", "protetor": "Protetor de motor", "parabrisa": "Para-brisa",
         "defletor": "Defletor de ar", "santo": "Santo-antônio", "engate": "Engate", "calha": "Calhas de chuva"}



def ax(z, r, w, x, steer=False, drive=False, dual=False):
    return {"z": z, "r": r, "w": w, "x": x, "steer": steer, "drive": drive, "dual": dual}


def car(size, wb, r, w, x, eye, seat_z, seat_y, colors, wheels, acc=(), drive="f", rear=None, doors=2, back=None, plate=0, gauges=(220, 8000)):
    """Carro: eixos simétricos em torno do centro."""
    f = ax(-wb / 2, r, w, x, True, drive in "fa")
    b = ax(wb / 2, *(rear or (r, w, x)), False, drive in "ra")
    sx = abs(eye[0])
    seats = [[-sx, seat_y, seat_z], [sx, seat_y, seat_z]]
    if back:
        seats += [[-sx, back[0], back[1]], [sx, back[0], back[1]]]
    return {"kind": "car", "size": size, "axles": [f, b], "eye": eye, "instructor_eye": [sx, eye[1], eye[2]], "seats": seats,
            "doors": ["l", "r"], "colors": colors, "wheels": wheels, "acc": list(acc), "gauges": gauges, "plate": plate, "front": -size[2] / 2}


def moto(size, zf, zr, rf, wf, rr, wr, eye, seat, colors, wheels, acc=(), gauges=(160, 12000), rake=25.0, plate=1):
    """Moto: `rake` = ângulo da coluna de direção em graus."""
    return {"kind": "moto", "size": size, "axles": [ax(zf, rf, wf, 0, True, False), ax(zr, rr, wr, 0, False, True)], "eye": eye,
            "instructor_eye": None, "seats": [seat, [0, seat[1] + 0.05, seat[2] + 0.3]], "doors": [], "colors": colors, "wheels": wheels,
            "acc": list(acc), "gauges": gauges, "plate": plate, "front": -size[2] / 2, "rake": rake}


def heavy(kind, size, axles, eye, seats, colors, wheels, acc=(), front=None, gauges=(140, 3000), hitch=None, trailer=None, doors=("l", "r"), plate=2, rear=None):
    return {"kind": kind, "size": size, "axles": axles, "eye": eye, "instructor_eye": [-eye[0] if kind != "bus" else 0.55, eye[1], eye[2]],
            "seats": seats, "doors": list(doors) if kind != "bus" else ["r"], "colors": colors, "wheels": wheels, "acc": list(acc), "gauges": gauges, "plate": plate,
            "front": -size[2] / 2 if front is None else front, "rear": rear, "hitch": hitch, "trailer": trailer}


URB = ["Branco", "Prata", "Grafite", "Preto", "Vermelho", "Azul"]
S = {
    "hatch": car([1.72, 1.49, 3.95], 2.5, 0.298, 0.185, 0.755, [-0.36, 1.2, 0.1], 0.2, 0.5, URB + ["Verde"], ["aco", "liga5", "liga10"], ["rack", "aerofolio"], back=(0.52, 0.98)),
    "sedan": car([1.77, 1.47, 4.5], 2.64, 0.318, 0.205, 0.775, [-0.37, 1.19, 0.03], 0.13, 0.49, URB + ["Vinho"], ["liga10", "liga5", "aco"], ["aerofolio", "calha"], back=(0.5, 0.95), plate=1),
    "compacto": car([1.6, 1.48, 3.6], 2.3, 0.282, 0.17, 0.7, [-0.335, 1.21, 0.06], 0.16, 0.52, ["Amarelo", "Branco", "Vermelho", "Turquesa", "Prata", "Preto"], ["aco", "liga5", "liga10"], ["rack", "aerofolio"], back=(0.54, 0.86), plate=2),
    "suv": car([1.84, 1.67, 4.45], 2.64, 0.355, 0.225, 0.8, [-0.385, 1.38, 0.05], 0.15, 0.68, ["Areia", "Branco", "Grafite", "Preto", "Azul", "Verde"], ["liga5", "off", "liga10"], ["rack", "engate"], back=(0.7, 0.95), plate=3),
    "picape": car([1.86, 1.82, 5.3], 3.1, 0.385, 0.255, 0.8, [-0.39, 1.5, -0.32], -0.22, 0.8, ["Prata", "Branco", "Preto", "Vermelho", "Grafite", "Areia"], ["off", "liga5", "ferro"], ["santo", "engate"], "a", back=(0.82, 0.42), plate=4),
    "perua": car([1.74, 1.5, 4.4], 2.54, 0.305, 0.185, 0.76, [-0.36, 1.2, -0.02], 0.08, 0.5, ["Azul", "Branco", "Prata", "Verde", "Vinho", "Grafite"], ["liga5", "aco", "liga10"], ["rack", "calha"], back=(0.52, 0.88), plate=5),
    "furgao": car([1.99, 2.3, 5.4], 3.3, 0.345, 0.215, 0.86, [-0.46, 1.68, -1.0], -0.9, 0.98, ["Branco", "Prata", "Amarelo", "Grafite"], ["ferro", "aco"], ["rack", "engate"], plate=6),
    "eletrico": car([1.77, 1.57, 4.05], 2.65, 0.33, 0.205, 0.775, [-0.37, 1.27, -0.02], 0.08, 0.57, ["Turquesa", "Branco", "Grafite", "Laranja", "Preto"], ["aerodinamica", "liga10", "liga5"], ["aerofolio"], back=(0.59, 0.86), plate=7, gauges=(180, 100)),
    "esportivo": car([1.83, 1.28, 4.4], 2.6, 0.335, 0.235, 0.785, [-0.37, 1.03, 0.2], 0.32, 0.33, ["Vermelho", "Amarelo", "Preto", "Branco", "Azul", "Laranja"], ["liga10", "liga5"], ["aerofolio"], "r", rear=(0.34, 0.275, 0.775), plate=3),

    "moto_street": moto([0.75, 1.08, 2.02], -0.67, 0.66, 0.298, 0.085, 0.302, 0.105, [0, 1.43, 0.17], [0, 0.79, 0.2], ["Vermelho", "Preto", "Azul", "Branco", "Grafite"], ["liga5", "raiada"], ["bau", "protetor"], rake=25.5),
    "scooter": moto([0.7, 1.15, 1.95], -0.66, 0.66, 0.262, 0.11, 0.255, 0.13, [0, 1.45, 0.24], [0, 0.78, 0.33], ["Branco", "Preto", "Azul", "Vermelho", "Grafite"], ["liga5", "liga3"], ["bau", "parabrisa"], gauges=(160, 10000), rake=26.5, plate=2),
    "motoneta": moto([0.71, 1.08, 1.92], -0.62, 0.63, 0.285, 0.07, 0.29, 0.085, [0, 1.41, 0.19], [0, 0.76, 0.24], ["Vermelho", "Azul", "Preto", "Branco"], ["raiada", "liga5"], ["bau"], gauges=(160, 12000), rake=26.5, plate=3),
    "moto_naked": moto([0.79, 1.1, 2.08], -0.71, 0.7, 0.3, 0.12, 0.315, 0.16, [0, 1.43, 0.13], [0, 0.79, 0.18], ["Azul", "Preto", "Vermelho", "Grafite", "Laranja"], ["liga5", "liga10"], ["bau", "protetor"], gauges=(220, 12000), rake=25.0, plate=4),
    "moto_trail": moto([0.83, 1.21, 2.13], -0.71, 0.72, 0.345, 0.09, 0.325, 0.12, [0, 1.56, 0.17], [0, 0.88, 0.2], ["Laranja", "Branco", "Preto", "Verde"], ["raiada", "liga5"], ["bau", "protetor", "parabrisa"], rake=27.0, plate=5),
    "moto_custom": moto([0.92, 1.12, 2.36], -0.86, 0.75, 0.33, 0.12, 0.32, 0.17, [0, 1.38, 0.3], [0, 0.7, 0.38], ["Preto", "Vinho", "Grafite", "Areia"], ["raiada", "liga10"], ["parabrisa", "protetor"], gauges=(220, 8000), rake=32.0, plate=6),
    "moto_sport": moto([0.7, 1.12, 2.03], -0.69, 0.7, 0.3, 0.12, 0.315, 0.18, [0, 1.36, 0.08], [0, 0.82, 0.24], ["Vermelho", "Verde", "Azul", "Preto", "Branco"], ["liga10", "liga5"], ["parabrisa"], gauges=(220, 12000), rake=24.0, plate=7),
    "ciclomotor": moto([0.68, 1.03, 1.78], -0.6, 0.6, 0.275, 0.062, 0.275, 0.07, [0, 1.38, 0.2], [0, 0.76, 0.26], ["Turquesa", "Vermelho", "Areia", "Preto", "Branco"], ["raiada", "liga3"], ["bau"], gauges=(160, 10000), rake=26.0, plate=0),

    "caminhao_leve": heavy("truck", [2.15, 2.35, 6.8], [ax(-2.28, 0.39, 0.2, 0.86, True), ax(1.52, 0.39, 0.42, 0.77, False, True, True)],
                           [-0.55, 1.88, -2.28], [[-0.55, 1.2, -2.18], [0.55, 1.2, -2.18]], ["Branco", "Azul", "Vermelho", "Prata"], ["ferro", "aluminio"], ["defletor"], plate=3),
    "caminhao_toco": heavy("truck", [2.5, 3.0, 8.6], [ax(-2.92, 0.5, 0.275, 1.03, True), ax(1.78, 0.5, 0.56, 0.93, False, True, True)],
                           [-0.66, 2.3, -3.0], [[-0.66, 1.6, -2.9], [0.66, 1.6, -2.9]], ["Branco", "Azul", "Vermelho", "Verde", "Amarelo"], ["ferro", "aluminio"], ["defletor"], plate=4),
    "caminhao_truck": heavy("truck", [2.55, 3.1, 10.8], [ax(-4.0, 0.51, 0.285, 1.05, True), ax(1.2, 0.51, 0.57, 0.95, False, True, True), ax(2.45, 0.51, 0.57, 0.95, False, False, True)],
                            [-0.68, 2.36, -4.1], [[-0.68, 1.66, -4.0], [0.68, 1.66, -4.0]], ["Vermelho", "Branco", "Azul", "Amarelo", "Grafite"], ["ferro", "aluminio"], ["defletor"], plate=5),
    "micro_onibus": heavy("bus", [2.2, 2.85, 7.9], [ax(-2.35, 0.39, 0.22, 0.89, True), ax(1.95, 0.39, 0.44, 0.8, False, True, True)],
                          [-0.62, 1.88, -2.95], [[-0.62, 1.22, -2.85]], ["Branco", "Azul", "Vermelho", "Verde", "Amarelo"], ["ferro", "aluminio"], plate=6),
    "onibus_urbano": heavy("bus", [2.5, 3.2, 12.0], [ax(-3.35, 0.5, 0.28, 1.04, True), ax(2.6, 0.5, 0.56, 0.94, False, True, True)],
                           [-0.72, 1.95, -5.1], [[-0.72, 1.28, -4.98]], ["Azul", "Verde", "Vermelho", "Amarelo", "Branco"], ["ferro", "aluminio"], plate=0),
    "onibus_rodoviario": heavy("bus", [2.6, 3.7, 13.2], [ax(-3.95, 0.51, 0.29, 1.08, True), ax(2.3, 0.51, 0.58, 0.97, False, True, True), ax(3.6, 0.51, 0.29, 1.08)],
                               [-0.74, 1.95, -5.75], [[-0.74, 1.3, -5.63]], ["Branco", "Prata", "Vermelho", "Azul", "Verde"], ["aluminio", "ferro"], plate=1),
    "onibus_articulado": heavy("bus", [2.55, 3.25, 18.6], [ax(-2.9, 0.5, 0.28, 1.05, True), ax(2.9, 0.5, 0.56, 0.95, False, False, True)],
                               [-0.72, 1.95, -4.65], [[-0.72, 1.28, -4.53]], ["Vermelho", "Azul", "Verde", "Branco"], ["ferro", "aluminio"], plate=2,
                               front=-5.55, rear=4.1, hitch=[0, 0.75, 4.55],
                               trailer={"size": [2.55, 3.25, 8.0], "front": 0.5, "rear": 8.5, "axles": [ax(5.35, 0.5, 0.56, 0.95, False, True, True)], "kingpin": [0, 0.75, 0]}),
    "carreta": heavy("truck", [2.55, 3.9, 17.0], [ax(-1.8, 0.52, 0.3, 1.04, True), ax(1.8, 0.52, 0.58, 0.95, False, True, True)],
                     [-0.68, 2.62, -2.05], [[-0.68, 1.92, -1.95], [0.68, 1.92, -1.95]], ["Vermelho", "Branco", "Azul", "Prata", "Preto", "Verde"], ["aluminio", "ferro"], ["defletor"], plate=7,
                     front=-3.2, rear=2.7, hitch=[0, 1.18, 1.3],
                     trailer={"size": [2.55, 3.9, 13.7], "front": -1.2, "rear": 12.5, "axles": [ax(z, 0.52, 0.58, 0.95, False, False, True) for z in (6.75, 8.0, 9.25)],
                              "kingpin": [0, 1.18, 0]}),
}


def wheel_list(axles, names=("f", "r", "t", "q")):
    out = []
    for i, a in enumerate(axles):
        sides = ((-1, "l"), (1, "r")) if a["x"] else ((0, ""),)
        for s, tag in sides:
            out.append({"name": names[i] + tag, "pos": [round(a["x"] * s, 4), a["r"], a["z"]], "radius": a["r"], "width": a["w"],
                        "steer": a["steer"], "drive": a["drive"], "dual": a["dual"], "axle": i})
    return out


def meta(model):
    """JSON de medidas do contrato (docs/ARQUITETURA.md)."""
    s = S[model]
    w, h, l = s["size"]
    front = s["front"]
    rear = s.get("rear") or front + l
    unit = rear - front
    m = {"model": model, "size": [w, h, l], "front": round(front, 3), "rear": round(rear, 3),
         "wheels": wheel_list(s["axles"]), "eye": s["eye"], "instructor_eye": s["instructor_eye"], "seats": s["seats"],
         "cg_hint": [0, round({"car": 0.36, "moto": 0.5, "truck": 0.34, "bus": 0.34}[s["kind"]] * h, 3), round(front + unit * (0.47 if s["kind"] != "moto" else 0.5), 3)],
         "doors": s["doors"], "gauges": {"speed": s["gauges"][0], "rpm": s["gauges"][1]},
         "look_options": {"colors": [{"name": c, "value": CORES[c]} for c in s["colors"]],
                          "wheels": [{"id": x, "name": RODAS[x]} for x in s["wheels"]],
                          "accessories": [{"id": x, "name": ACESS[x]} for x in s["acc"]]}}
    # Farol do jogador (um refletor de cada lado; x = 0 na moto) e curso dos limpadores.
    m["headlight"] = s.get("headlight") or {"car": [w * 0.36, h * 0.47, front + 0.08], "moto": [0, h * 0.78, front + 0.3]}.get(s["kind"], [w * 0.38, 0.78, front - 0.02])
    m["headlight"] = [round(x, 3) for x in m["headlight"]]
    if s["kind"] != "moto":
        m["wiper_sweep"] = s.get("wiper_sweep", -1.45)
    if s.get("rake"):
        m["rake"] = s["rake"]
    if s.get("hitch"):
        t = s["trailer"]
        m["hitch"] = s["hitch"]
        m["trailer"] = {"size": t["size"], "front": t["front"], "rear": t["rear"], "wheels": wheel_list(t["axles"], ("a", "b", "c")), "kingpin": t["kingpin"],
                        "cg_hint": [0, round(t["size"][1] * 0.42, 3), round((t["front"] + t["rear"]) * 0.5, 3)]}
    return m


def write_meta(model, extra=None):
    """Regrava o JSON mantendo o que os geradores já mediram (triângulos)."""
    path = os.path.join(OUT, model + ".json")
    m = meta(model)
    old = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            old = json.load(f)
    m["tris"] = old.get("tris", {})
    m.update(extra or {})
    os.makedirs(OUT, exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(m, f, ensure_ascii=False, separators=(",", ":"))
        f.write("\n")


if __name__ == "__main__":
    for name in S:
        write_meta(name)
    print(len(S), "modelos")
