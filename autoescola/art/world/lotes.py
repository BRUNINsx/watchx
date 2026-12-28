"""Divide as quadras em lotes e tira deles as guias rebaixadas e as vagas de rua.

Lote: origem num canto da testada, x corre pela testada, a frente olha para -Z
local (como tudo no jogo) e o terreno vai para +Z até a profundidade `d`.
"""
import math

import numpy as np

from linha import dire, yaw

GIRO = {"n": 0, "s": 180, "e": -90, "w": 90}


def canto(ret, face, a):
    """Ponto da testada `face` do retângulo a `a` metros da origem do primeiro lote."""
    x0, z0, x1, z1 = ret
    return {"n": (x0 + a, z0), "s": (x1 - a, z1), "e": (x1, z0 + a), "w": (x0, z1 - a)}[face]


def testada(ret, face):
    x0, z0, x1, z1 = ret
    return x1 - x0 if face in "ns" else z1 - z0


def fileira(rng, ret, face, tipos, prof, larg=(8, 11), ini=0.0, fim=0.0):
    """Lotes lado a lado de ponta a ponta. tipos = lista sorteada (repita para pesar)."""
    L = testada(ret, face) - ini - fim
    n = max(1, round(L / ((larg[0] + larg[1]) / 2)))
    w = rng.uniform(larg[0], larg[1], n)
    w *= L / w.sum()
    out, a = [], ini
    ant = None
    for k in range(n):
        t = tipos[int(rng.integers(len(tipos)))]
        if t == ant and len(set(tipos)) > 1:
            t = tipos[int(rng.integers(len(tipos)))]
        ant = t
        x, z = canto(ret, face, a)
        out.append({"x": x, "z": z, "ry": GIRO[face], "w": float(w[k]), "d": prof, "tipo": t, "face": face,
                    "ponta": (k == 0) * 1 + (k == n - 1) * 2, "seed": int(rng.integers(1 << 30))})
        a += float(w[k])
    return out


def mundo(l, x, z=0.0):
    """Ponto local (x, z) do lote no plano do mundo."""
    a = math.radians(l["ry"])
    c, s = math.cos(a), math.sin(a)
    return np.array([l["x"] + c * x + s * z, l["z"] - s * x + c * z])


def frente_lote(l):
    a = math.radians(l["ry"])
    return np.array([-math.sin(a), -math.cos(a)])


def rua_da_frente(rede, p, fora):
    """(rua, s, lado) da pista em frente ao ponto p da testada."""
    melhor, md = None, 1e9
    for e in rede.ruas:
        L = e.eixo.L
        for s in np.arange(2.0, L, 2.0):
            q, d = e.eixo.em(s)
            w = p - q
            if abs(float(w @ d)) > 1.1:
                continue
            lat = float(w @ dire(d))
            if float(w @ fora) > 0 or abs(lat) > 30:
                continue
            if abs(lat) < md:
                md, melhor = abs(lat), (e, float(s + w @ d), 1 if lat > 0 else -1)
    return melhor


GARAGEM = {"casa": 3.0, "sobrado": 3.0, "predinho": 3.2, "galpao": 5.5, "oficina": 5.0, "predio": 4.0}


def guias_dos_lotes(rede, lotes):
    """Marca em cada rua onde o meio-fio baixa: e.guias = [(s, lado, largura)]."""
    for e in rede.ruas:
        e.guias = list(e.op.get("guias", []))
    for l in lotes:
        if "guias" not in l:
            g = GARAGEM.get(l["tipo"])
            l["guias"] = [] if g is None or l.get("sem_guia") else [(garagem_x(l), g)]
        for x, g in l["guias"]:
            r = rua_da_frente(rede, mundo(l, x), frente_lote(l))
            if r is None:
                continue
            e, s, sd = r
            if e.Ta + 0.5 < s - g / 2 and s + g / 2 < e.eixo.L - e.Tb - 0.5:
                e.guias.append((round(s, 2), sd, g))
                q, d = e.eixo.em(s)
                meia = e.perf["hd"] if sd > 0 else e.perf["he"]
                c = q + dire(d) * sd * (meia + 0.6)
                ax = abs(d[0]) > abs(d[1])
                w, h = (g + 0.6, 3.0) if ax else (3.0, g + 0.6)
                rede.zones.append({"kind": "driveway", "rect": [round(c[0] - w / 2, 2), round(c[1] - h / 2, 2), round(w, 2), round(h, 2)], "limit": 0})
            else:
                l["guias"] = [q for q in l["guias"] if q[0] != x]


def garagem_x(l):
    g = GARAGEM[l["tipo"]]
    return l["w"] - g / 2 - 0.5 if l["seed"] % 2 else g / 2 + 0.5


# --- vagas de rua ---------------------------------------------------------------

def vagas_de_rua(rede, ocupa=0.5, comp=5.6):
    """Uma lista de vagas paralelas por lado de rua com estacionamento."""
    rng = np.random.default_rng(21)
    for e in rede.ruas:
        for sd, larg in ((1, e.perf["est_d"]), (-1, e.perf["est_e"])):
            if not larg:
                continue
            meia = e.perf["hd"] if sd > 0 else e.perf["he"]
            bloq = [(s - g / 2 - 0.4, s + g / 2 + 0.4) for s, q, g in e.guias if q == sd]
            bloq += [(t["s"] - 7.5, t["s"] + 7.5) for t in e.op.get("travessias", [])]
            bloq += [(s - 7.2, s + 7.2) for s in travessias_em(rede, e)]      # CTB, art. 181: 5 m livres
            bloq += [(s - 3.0, s + 3.0) for s in e.op.get("lombadas", [])]
            bloq += [(s - 15, s + 12) if sd > 0 else (s - 12, s + 15) for s, q in e.op.get("onibus", []) if q == sd]
            bloq += [(a, b) for a, b, q in e.op.get("sem_vaga", []) if q == sd]
            for vid, m, q, c in e.op.get("vaga_exame", []):
                if q == sd:
                    bloq.append((m - c / 2, m + c / 2))
            s, fim, k = e.Ta + 5.0, e.eixo.L - e.Tb - 5.0, 0
            sent = 1 if sd > 0 or e.perf["unica"] else -1
            i = e.da_ponta(sent) if sd > 0 or not e.perf["unica"] else 0
            while s + comp <= fim:
                b = next((b for a, b in bloq if a < s + comp and b > s), None)
                if b is not None:
                    s = max(b, s + 0.1)
                    continue
                m = s + comp / 2
                p, d = e.eixo.em(m)
                q = p + dire(d) * sd * (meia - larg / 2)
                lane, _ = e.faixa_em(i, m)
                off = e.perf["faixas"][i]["off"]
                res = ""
                if e.perf["est_d"] >= 2.2 and k == 0:
                    res = "idoso" if (e.k + sd) % 2 else "pcd"
                rede.parking.append({"id": f"r{e.k}{'d' if sd > 0 else 'e'}{k}", "pos": rede.p3(q), "yaw": round(yaw(d * sent), 4), "len": comp,
                                     "width": larg, "kind": "parallel", "reserved": res, "lane": lane,
                                     "side": round((sd * (meia - larg / 2) - off) * sent, 2), "curb": "right" if sd * sent > 0 else "left",
                                     "free": bool(rng.random() > ocupa or res)})
                s += comp
                k += 1
    for e in rede.ruas:
        for vid, m, sd, c in e.op.get("vaga_exame", []):
            vaga_exame(rede, e, vid, m, sd, c)


def travessias_em(rede, e):
    """Posição, no eixo da rua, de toda faixa de pedestres que a cruza (as de rotatória também)."""
    out = []
    ss = np.arange(0, e.eixo.L + 0.5, 0.5)
    P = np.array([e.eixo.em(s)[0] for s in ss])
    for c in rede.crosswalks:
        m = np.array([(c["a"][0] + c["b"][0]) / 2, (c["a"][2] + c["b"][2]) / 2])
        d = np.hypot(*(P - m).T)
        if d.min() < 2.0:
            out.append(float(ss[int(d.argmin())]))
    return out


def vaga_exame(rede, e, vid, m, sd, comp):
    """Vaga folgada do estacionamento final do exame (sempre livre)."""
    larg = e.perf["est_d"] if sd > 0 else e.perf["est_e"]
    meia = e.perf["hd"] if sd > 0 else e.perf["he"]
    i = e.da_ponta(sd)
    p, d = e.eixo.em(m)
    c = sd * (meia - larg / 2)
    lane, _ = e.faixa_em(i, m)
    rede.parking.append({"id": vid, "pos": rede.p3(p + dire(d) * c), "yaw": round(yaw(d * sd), 4), "len": comp, "width": larg, "kind": "parallel",
                         "reserved": "", "lane": lane, "side": round((c - e.perf["faixas"][i]["off"]) * sd, 2), "curb": "right", "free": True})
