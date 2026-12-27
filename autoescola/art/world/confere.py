"""Confere a malha no Python (rápido) e desenha um mapa em PNG para olhar."""
import math

import numpy as np

from linha import raio_min


def _d(l, ponta):
    p = np.array(l["pts"])
    a = p[1] - p[0] if ponta == 0 else p[-1] - p[-2]
    return a / max(np.linalg.norm(a), 1e-9)


def malha(j, raio=4.8):
    erros, L = [], j["lanes"]
    ant = {l["id"]: 0 for l in L}
    for l in L:
        if len(l["pts"]) < 2:
            erros.append(f"faixa {l['id']} sem comprimento")
        if not l["next"]:
            erros.append(f"faixa {l['id']} ({l['road']}) sem saída")
        for n in l["next"]:
            ant[n] += 1
            g = np.linalg.norm(np.array(l["pts"][-1]) - np.array(L[n]["pts"][0]))
            if g > 0.05:
                erros.append(f"{l['id']}->{n}: vão de {g:.2f} m")
            if _d(l, 1) @ _d(L[n], 0) < 0.96:
                erros.append(f"{l['id']}->{n}: quina ({l['road']} {l['turn']} -> {L[n]['road']} {L[n]['turn']})")
        if l["junction"] >= 0:
            r = raio_min(np.array(l["pts"])[:, [0, 2]])
            if r < raio:
                erros.append(f"faixa {l['id']} {l['road']} {l['turn']}: raio {r:.1f} m em {l['pts'][0]}")
        for k in ("left", "right", "opposite"):
            if l[k] >= 0:
                o = L[l[k]]
                volta = {"left": "right", "right": "left", "opposite": "opposite"}[k]
                if o[volta] != l["id"]:
                    erros.append(f"{l['id']}.{k}={l[k]} não é recíproco")
    for i, n in ant.items():
        if n == 0 and L[i]["kind"] == "drive":
            erros.append(f"faixa {i} ({L[i]['road']}) sem entrada {L[i]['pts'][0]}")
    for s in j["stops"]:
        c = np.linalg.norm(np.diff(np.array(L[s["lane"]]["pts"]), axis=0), axis=1).sum()
        if not 0 <= s["s"] <= c + 0.01:
            erros.append(f"retenção fora da faixa {s}")
    for k, c in enumerate(j["crosswalks"]):
        if not c["lanes"]:
            erros.append(f"travessia {k} sem faixas")
    return erros


def desenhar(j, arq, esc=3.0, chao=None, extra=()):
    from PIL import Image, ImageDraw
    P = np.array([p for l in j["lanes"] for p in l["pts"]] + [q["pos"] for q in j["parking"]])
    x0, z0 = P[:, 0].min() - 15, P[:, 2].min() - 15
    w, h = P[:, 0].max() + 15 - x0, P[:, 2].max() + 15 - z0
    im = Image.new("RGB", (int(w * esc), int(h * esc)), (226, 230, 220))
    d = ImageDraw.Draw(im)
    t = lambda p: ((p[0] - x0) * esc, (p[-1] - z0) * esc)
    if chao:
        import chao2d
        for g, c in ((chao.calcada, (200, 196, 188)), (chao.asfalto, (120, 122, 128)), *((p, (130, 132, 138)) for p, _ in chao.patios)):
            for q in chao2d._polis(g):
                d.polygon([t(p) for p in q.exterior.coords], fill=c)
                for r in q.interiors:
                    d.polygon([t(p) for p in r.coords], fill=(226, 230, 220))
    for pol, c in extra:
        d.polygon([t(p) for p in pol], outline=c)
    cores = {"straight": (240, 240, 240), "left": (90, 170, 255), "right": (255, 170, 60), "uturn": (255, 0, 255)}
    for l in j["lanes"]:
        c = (220, 60, 60) if l["kind"] == "bike" else (cores[l["turn"]] if l["junction"] >= 0 else (250, 240, 120) if l["overtake"] else (255, 255, 255))
        d.line([t(p) for p in l["pts"]], fill=c, width=1)
    for c in j["crosswalks"]:
        d.line([t(c["a"]), t(c["b"])], fill=(20, 20, 20), width=2)
    for a, b, *k in j["walk"]["edges"]:
        d.line([t(j["walk"]["nodes"][a]), t(j["walk"]["nodes"][b])], fill=(30, 140, 60))
    for v in j["parking"]:
        f = np.array([-math.sin(v["yaw"]), -math.cos(v["yaw"])])
        r = np.array([-f[1], f[0]])
        c = np.array([v["pos"][0], v["pos"][2]])
        q = [c + f * v["len"] / 2 * a + r * v["width"] / 2 * b for a, b in ((1, 1), (1, -1), (-1, -1), (-1, 1))]
        d.polygon([t(p) for p in q], outline=(30, 90, 200) if v["free"] else (120, 0, 0))
        d.line([t(c), t(c + f * v["len"] / 2)], fill=(30, 90, 200))
    for k, s in j["spots"].items():
        x, y = t(s["pos"])
        d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(255, 0, 120))
        d.text((x + 5, y - 5), k, fill=(180, 0, 80))
    im.save(arq)
