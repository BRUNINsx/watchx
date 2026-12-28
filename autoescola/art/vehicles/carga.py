"""O que vai atrás da cabine e dentro do salão: chassi, baú, grade, caçamba, semirreboque,
bancos e balaústres do ônibus e a sanfona do articulado."""
import numpy as np

from campo import A, contorno, giro
from solido import barra, bloco, cano, curva3, junta, placa, quads, torno

PI = np.pi


def caixa(x0, x1, y0, y1, z0, z1, mat, r=0.0, n=1):
    return bloco(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), r, mat, n)


def montar(d, n, eixos, s):
    """{nó: [sólidos]} da carga `d` no nível n."""
    out = {}
    tipo = d["tipo"]
    out["cabin"] = chassi(d, n, eixos, s) + {"bau": bau, "grade": grade, "basculante": basculante, "sider": sider, "cavalo": cavalo}[tipo](d, n)
    if n == 0 and d.get("escola"):
        out["school"] = _faixa(d)
    return out


def _faixa(d):
    x, y, z0, z1 = d["escola"]
    out = []
    m = (z0 + z1) / 2
    for l in (-1, 1):
        for a, b, r in ((z0, m - 0.8, "=school"), (m - 0.8, m + 0.8, "band"), (m + 0.8, z1, "=school")):
            out.append(placa(r, (l * (x + 0.0135), y, (a + b) / 2), b - a, 0.2, giro(0, l * PI / 2, 0)))
    zt = d["z"][1]
    for a, b, r in ((-x + 0.02, -0.8, "=school"), (-0.8, 0.8, "band"), (0.8, x - 0.02, "=school")):
        out.append(placa(r, ((a + b) / 2, y, zt + d.get("faixa_fora", 0.03)), b - a, 0.2))
    return out


def lanternas(y, x, z, n, placa_id=None):
    """Conjunto traseiro: ré, freio, posição e seta, com a placa no meio."""
    out = []
    for l, t in ((-1, "l"), (1, "r")):
        if n == 0:
            out.append(bloco((l * x, y, z), (0.44, 0.13, 0.05), 0.01, "plastic", 1))
        for i, (r, w) in enumerate((("lens_turn_" + t, 0.12), ("lens_stop", 0.12), ("lens_tail", 0.1), ("lens_rev", 0.07))):
            if n == 2 and i in (2, 3):
                continue
            cx = x + 0.15 - i * 0.115
            out.append(placa(r, (l * cx, y, z + 0.027), w * 0.92, 0.105))
    if placa_id is not None and n < 2:
        out.append(placa(f"plate{placa_id}", (0.0, y, z + 0.03), 0.4, 0.13))
    return out


def chassi(d, n, eixos, s):
    z0, z1 = d["chassi"]
    y = d.get("chassi_y", 0.86)
    out = []
    if n == 2:
        return [caixa(-0.45, 0.45, y - 0.1, y + 0.1, z0, z1, "frame")] + lanternas(d["luz_y"], d.get("luz_x", 0.85), d["z"][1], n)
    for l in (-1, 1):
        out.append(caixa(min(l * 0.38, l * 0.46), max(l * 0.38, l * 0.46), y - 0.12, y + 0.12, z0, z1, "frame"))
    for z in np.arange(z0 + 0.3, z1, 0.9 if n == 0 else 3.0):
        out.append(caixa(-0.38, 0.38, y - 0.06, y + 0.06, z - 0.04, z + 0.04, "frame"))
    out += por_baixo([a for a in eixos if not a["steer"]], z0, z1, n, y)
    # para-choque traseiro, faixa refletiva e lanternas
    zt = d["z"][1]
    px = d.get("meia", 1.15)
    out.append(caixa(-px, px, 0.5, 0.62, zt - 0.14, zt - 0.06, "iron", 0.01))
    if n == 0:
        for i in range(8):
            x = -1.0 + i * 2 / 7
            out.append(caixa(x - 0.12, x + 0.12, 0.535, 0.585, zt - 0.06, zt - 0.056, "red" if i % 2 else "white"))
        for l in (-1, 1):
            out.append(caixa(min(l * 0.5, l * 0.44), max(l * 0.5, l * 0.44), 0.55, y, zt - 0.14, zt - 0.06, "iron"))
    out += lanternas(d["luz_y"], d.get("luz_x", 0.85), zt - 0.05, n, s["plate"])
    # para-lamas e lameiros dos eixos de trás
    for a in eixos:
        if a["steer"]:
            continue
        for l in (-1, 1):
            t = np.linspace(-1.25, 1.35, 13 if n == 0 else 5)
            q = [(a["z"] + np.sin(k) * (a["r"] + 0.08), a["r"] + np.cos(k) * (a["r"] + 0.08)) for k in t]
            q += [(a["z"] + np.sin(k) * (a["r"] + 0.095), a["r"] + np.cos(k) * (a["r"] + 0.095)) for k in t[::-1]]
            x0, x1 = sorted((l * (a["x"] - a["w"] / 2), l * (a["x"] + a["w"] / 2 + 0.02)))
            if n == 0 or l:
                out.append(barra(A(q), "x", x0, x1, "plastic"))
    if n == 0:
        for l in (-1, 1):
            z = max(a["z"] for a in eixos)
            r = eixos[-1]["r"]
            out.append(caixa(l * eixos[-1]["x"] - 0.28, l * eixos[-1]["x"] + 0.28, 0.16, r + 0.15, z + r + 0.13, z + r + 0.142, "rubber"))
    for t in d.get("tanques", []):                                          # (lado, z0, z1, y, raio, material)
        l, a, b, yt, r, mat = t
        x = l * d.get("tanque_x", 0.8)
        out.append(cano([(x, yt, a), (x, yt, a + 0.015), (x, yt, b - 0.015), (x, yt, b)], [r * 0.93, r, r, r * 0.93], 20 if n == 0 else 8, mat))
        if n == 0:
            for z in (a + 0.18, b - 0.18):
                out.append(cano([(x, yt, z - 0.025), (x, yt, z + 0.025)], r + 0.006, 20, "frame"))
            out.append(torno([(0, 0.03), (0.045, 0.028), (0.05, 0), (0, 0)], 14, "piano", "y").move((x + l * r * 0.5, yt + r * 0.85, a + 0.35)))
    for l, a, b, y0, y1, mat in d.get("caixas", []):
        x = sorted((l * 0.55, l * 1.12))
        out.append(caixa(x[0], x[1], y0, y1, a, b, mat, 0.02))
    for a, b in d.get("saias", []):                                         # proteção lateral de ciclista
        for l in (-1, 1):
            for yy in ((0.5, 0.78) if n == 0 else (0.64,)):
                h = 0.05 if n == 0 else 0.18
                x = l * (d.get("meia", 1.15) - 0.01)
                out.append(caixa(x - 0.015, x + 0.015, yy - h, yy + h, a, b, "alu", 0.0))
    return out


def por_baixo(eixos, z0, z1, n, y=0.86):
    """Eixos, diferencial, feixes de mola e cardã."""
    out = []
    for i, a in enumerate(eixos):
        x = a["x"] - a["w"] / 2 - 0.02
        out.append(cano([(-x, a["r"], a["z"]), (x, a["r"], a["z"])], 0.075, 10 if n == 0 else 4, "iron"))
        if n:
            continue
        if a["drive"] or a["dual"]:
            out.append(bloco((0, a["r"], a["z"]), (0.36, 0.38, 0.36), 0.15, "iron", 3))
        for l in (-1, 1):
            for k in range(4):
                c = 0.5 - k * 0.09
                out.append(cano([(l * 0.5, a["r"] + 0.17 - k * 0.016, a["z"] - c), (l * 0.5, a["r"] + 0.1 - k * 0.016, a["z"]), (l * 0.5, a["r"] + 0.17 - k * 0.016, a["z"] + c)], 0.03, 4, "iron", chato=0.24))
    if n == 0 and eixos and any(a["drive"] for a in eixos):
        a = [e for e in eixos if e["drive"]][0]
        out.append(cano([(0, a["r"] + 0.05, a["z"] - 0.1), (0, 0.78, max(z0 + 0.2, a["z"] - 2.6))], 0.05, 10, "iron"))
    return out


# --- cargas -------------------------------------------------------------------------------

def _portas_bau(x, y0, y1, zt, n):
    """Duas folhas com varões, trincos e dobradiças."""
    out = []
    if n:
        return out
    for l in (-1, 1):
        a, b = sorted((l * 0.008, l * (x - 0.07)))
        out.append(caixa(a, b, y0 + 0.07, y1 - 0.08, zt - 0.01, zt + 0.012, "cargo", 0.006))
        for vx in (0.22, x - 0.32):
            out.append(cano([(l * vx, y0 + 0.04, zt + 0.03), (l * vx, y1 - 0.05, zt + 0.03)], 0.012, 8, "chrome"))
            for yy in np.linspace(y0 + 0.2, y1 - 0.2, 4):
                out.append(bloco((l * vx, yy, zt + 0.022), (0.05, 0.05, 0.03), 0.006, "satin", 1))
            out.append(bloco((l * (vx + 0.09), y0 + 0.62, zt + 0.035), (0.22, 0.025, 0.012), 0.004, "satin", 1))
        for yy in np.linspace(y0 + 0.25, y1 - 0.25, 4):
            out.append(bloco((l * (x - 0.06), yy, zt + 0.014), (0.12, 0.05, 0.014), 0.004, "satin", 1))
    out.append(caixa(-0.006, 0.006, y0 + 0.07, y1 - 0.08, zt + 0.004, zt + 0.014, "rubber"))
    return out


def bau(d, n):
    (z0, z1), (y0, y1), x = d["z"], d["y"], d["x"]
    out = [caixa(-x, x, y0, y1, z0, z1, "cargo", 0.03 if n < 2 else 0.0, 1)]
    if n == 2:
        return out
    # quadros de alumínio nas quinas
    e = 0.05
    for l in (-1, 1):
        for zz in (z0 + e, z1 - e):
            out.append(caixa(l * x - 0.012, l * x + 0.012, y0, y1, zz - e, zz + e, "alu", 0.0))
        for yy in (y0 + 0.05, y1 - 0.04):
            out.append(caixa(l * x - 0.014, l * x + 0.014, yy - 0.05, yy + 0.05, z0, z1, "alu", 0.0))
    if n == 0:
        for z in np.arange(z0 + 0.6, z1 - 0.3, 0.6):                          # nervuras da chapa
            for l in (-1, 1):
                out.append(caixa(l * x - 0.007, l * x + 0.007, y0 + 0.1, y1 - 0.09, z - 0.02, z + 0.02, "cargo"))
        out += [caixa(-x, x, y0, y0 + 0.07, z1 - 0.02, z1 + 0.012, "alu"), caixa(-x, x, y1 - 0.08, y1, z1 - 0.02, z1 + 0.012, "alu")]
        for l in (-1, 1):
            out.append(caixa(l * (x - 0.035) - 0.035, l * (x - 0.035) + 0.035, y0, y1, z1 - 0.02, z1 + 0.012, "alu"))
            for z in np.arange(z0 + 0.5, z1, 1.6):
                out.append(caixa(l * x - 0.018, l * x + 0.018, y0 + 0.12, y0 + 0.17, z - 0.15, z + 0.15, "reflex"))
            for xx in (0.7, 1.0):
                out.append(placa("lens_tail", (l * xx * x, y1 - 0.04, z1 + 0.0135), 0.09, 0.03))
    return out + _portas_bau(x, y0, y1, z1, n)


def grade(d, n):
    """Carroceria de madeira com tampas baixas e malhal atrás da cabine."""
    (z0, z1), (y0, y1), x = d["z"], d["y"], d["x"]
    out = [caixa(-x, x, y0, y0 + 0.1, z0, z1, "wood")]
    if n == 2:
        out += [caixa(l * x - 0.02, l * x + 0.02, y0 + 0.1, y1, z0, z1, "wood") for l in (-1, 1)]
        return out + [caixa(-x, x, y0 + 0.1, y1, zz - 0.02, zz + 0.02, "wood") for zz in (z0, z1 - 0.02)]
    tab = 4 if n == 0 else 1
    h = (y1 - y0 - 0.1) / tab
    for i in range(tab):
        a, b = y0 + 0.1 + i * h + (0.012 if n == 0 else 0), y0 + 0.1 + (i + 1) * h - (0.012 if n == 0 else 0)
        for l in (-1, 1):
            out.append(caixa(l * x - 0.018, l * x + 0.018, a, b, z0, z1, "paint" if i == tab - 1 or n else "wood"))
        out.append(caixa(-x, x, a, b, z1 - 0.03, z1 + 0.006, "paint" if i == tab - 1 or n else "wood"))
        out.append(caixa(-x, x, a, b, z0, z0 + 0.036, "wood"))
    k = int((z1 - z0) / 0.8)
    for z in np.linspace(z0 + 0.05, z1 - 0.05, k + 1 if n == 0 else 3):
        for l in (-1, 1):
            out.append(caixa(l * (x + 0.03) - 0.02, l * (x + 0.03) + 0.02, y0 - 0.02, y1 + 0.03, z - 0.035, z + 0.035, "frame"))
    if n == 0:
        for xx in np.linspace(-x + 0.05, x - 0.05, 9):
            out.append(caixa(xx - 0.1, xx + 0.1, y0 + 0.1, y0 + 0.104, z0, z1, "wood"))
            if abs(xx) > 0.3:
                out.append(caixa(xx - 0.03, xx + 0.03, y0, y1 + 0.02, z1 + 0.006, z1 + 0.03, "frame"))
        yt = d.get("malhal", y1 + 0.75)
        for xx in np.linspace(-x + 0.03, x - 0.03, 7):
            out.append(cano([(xx, y0, z0 + 0.05), (xx, yt, z0 + 0.05)], 0.022, 6, "frame"))
        for yy in (y1 + 0.2, yt):
            out.append(cano([(-x + 0.03, yy, z0 + 0.05), (x - 0.03, yy, z0 + 0.05)], 0.022, 6, "frame"))
    return out


def basculante(d, n):
    """Caçamba com costelas, tampa traseira inclinada e pala sobre a cabine."""
    (z0, z1), (y0, y1), x = d["z"], d["y"], d["x"]
    q = [(z0, y0, 0.0), (z1 - 0.12, y0, 0.0), (z1, y1, 0.0), (z0 - 0.02, y1, 0.0)]
    fora = barra(contorno(q, 20), "x", -x, x, "paint")
    if n < 2:
        fora = fora.menos(barra(contorno([(z0 + 0.06, y0 + 0.08), (z1 - 0.17, y0 + 0.08), (z1 - 0.04, y1 + 0.2), (z0 + 0.04, y1 + 0.2)], 20), "x", -x + 0.06, x - 0.06, "iron"))
    out = [fora]
    if n < 2:
        for l in (-1, 1):
            for z in np.linspace(z0 + 0.12, z1 - 0.25, 9 if n == 0 else 5):
                out.append(caixa(l * (x + 0.03) - 0.035, l * (x + 0.03) + 0.035, y0 + 0.02, y1 - 0.06, z - 0.045, z + 0.045, "paint"))
            out.append(caixa(l * (x + 0.02) - 0.05, l * (x + 0.02) + 0.05, y1 - 0.1, y1 + 0.01, z0 - 0.02, z1 - 0.02, "paint"))
        zc = d["pala"]
        out.append(barra(contorno([(zc, y1 + 0.0, 0.02), (z0 + 0.05, y1 - 0.08, 0.02), (z0 + 0.05, y1 - 0.02, 0.0), (zc, y1 + 0.05, 0.02)], 20), "x", -x + 0.12, x - 0.12, "paint"))
    if n == 0:
        out.append(cano([(0, 0.95, z0 + 0.35), (0, y1 - 0.6, z0 - 0.09), (0, y1 - 0.3, z0 - 0.12)], [0.11, 0.09, 0.07], 14, "satin"))
        for l in (-1, 1):
            out.append(torno([(0, 0.06), (0.05, 0.06), (0.05, -0.06), (0, -0.06)], 12, "iron").move((l * (x - 0.1), y1 + 0.0, z1 - 0.01)))
            out.append(caixa(l * 0.55 - 0.03, l * 0.55 + 0.03, y0 + 0.12, y1 - 0.12, z1 - 0.09, z1 - 0.01, "paint"))
        for yy in (y0 + 0.4, y0 + 0.8):
            z = z1 - 0.12 + 0.12 * (yy - y0) / (y1 - y0)
            out.append(caixa(-x + 0.03, x - 0.03, yy - 0.04, yy + 0.04, z - 0.02, z + 0.04, "paint"))
    return out


def sider(d, n):
    """Semirreboque de lonas laterais: teto e quadros de alumínio, lona pregueada, pés e estepe."""
    (z0, z1), (y0, y1), x = d["z"], d["y"], d["x"]
    out = [caixa(-x, x, y0, y0 + 0.16, z0, z1, "alu"), caixa(-x, x, y1 - 0.14, y1, z0, z1, "alu")]
    if n == 2:
        return out + [caixa(-x + 0.02, x - 0.02, y0 + 0.16, y1 - 0.14, z0, z1, "second")]
    for l in (-1, 1):                                                      # lona: ondas verticais rasas
        k = int((z1 - z0) / (0.22 if n == 0 else 3.0))
        zs = np.linspace(z0 + 0.06, z1 - 0.06, k * 2 + 1)
        v, q = [], []
        for i, z in enumerate(zs):
            xx = l * (x - (0.028 if i % 2 else 0.012))
            v += [(xx, y0 + 0.14, z), (xx, y1 - 0.12, z)]
        for i in range(len(zs) - 1):
            f = [2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1]
            q.append(f if l < 0 else f[::-1])
        out.append(quads(v, q, "second"))
        for z in (z0 + 0.03, z1 - 0.03):
            out.append(caixa(l * (x - 0.04) - 0.04, l * (x - 0.04) + 0.04, y0, y1, z - 0.05, z + 0.05, "alu"))
        if n == 0:
            for z in np.arange(z0 + 0.35, z1 - 0.2, 0.65):                    # fivelas
                out.append(caixa(l * (x + 0.002) - 0.006, l * (x + 0.002) + 0.006, y0 + 0.02, y0 + 0.34, z - 0.022, z + 0.022, "belt"))
                out.append(bloco((l * (x + 0.012), y0 + 0.12, z), (0.012, 0.09, 0.05), 0.004, "satin", 1))
            for z in np.arange(z0 + 0.8, z1, 2.2):
                out.append(caixa(l * x - 0.004, l * x + 0.004, y0 + 0.03, y0 + 0.08, z - 0.15, z + 0.15, "reflex"))
    out.append(caixa(-x + 0.03, x - 0.03, y0 + 0.1, y1 - 0.1, z0, z0 + 0.05, "cargo"))
    out.append(caixa(-x + 0.03, x - 0.03, y0 + 0.1, y1 - 0.1, z1 - 0.05, z1 - 0.004, "cargo"))
    out += _portas_bau(x, y0, y1, z1, n)
    zp = d["pes"]
    for l in (-1, 1):
        out.append(caixa(l * 0.7 - 0.06, l * 0.7 + 0.06, 0.42, y0, zp - 0.06, zp + 0.06, "frame"))
        if n == 0:
            out.append(caixa(l * 0.7 - 0.045, l * 0.7 + 0.045, 0.34, 0.5, zp - 0.045, zp + 0.045, "satin"))
            out.append(bloco((l * 0.7, 0.33, zp), (0.26, 0.025, 0.22), 0.006, "iron", 1))
            for xx in (0.7, 1.0):
                out.append(placa("lens_tail", (l * xx * x, y1 - 0.05, z1 + 0.0135), 0.09, 0.03))
    if n == 0:
        out.append(cano([(-0.7, 0.95, zp), (0.7, 0.95, zp)], 0.025, 8, "iron"))
        out.append(torno([(0, 0.0), (0.045, 0.0), (0.045, 0.05), (0.036, 0.06), (0.036, 0.1), (0, 0.1)], 16, "iron", "y").move((0, y0 - 0.12, 0)))
        out.append(caixa(-0.6, 0.6, y0 - 0.02, y0, -0.7, 0.9, "iron"))
    return out


def cavalo(d, n):
    """Traseira do cavalo mecânico: quinta roda, passarela e mangueiras espirais."""
    y = d.get("chassi_y", 0.9)
    zq, yq = d["quinta"]
    out = [caixa(-0.46, 0.46, y + 0.1, yq - 0.05, zq - 0.3, zq + 0.3, "frame")]
    if n == 2:
        return out
    q = contorno([(-0.42, zq - 0.36, 0.2), (0.42, zq - 0.36, 0.2), (0.46, zq + 0.2, 0.1), (0.3, zq + 0.5, 0.05), (0.09, zq + 0.42, 0.02), (0.05, zq + 0.02, 0.05), (-0.05, zq + 0.02, 0.05), (-0.09, zq + 0.42, 0.02), (-0.3, zq + 0.5, 0.05), (-0.46, zq + 0.2, 0.1)], 15 if n == 0 else 45)
    out.append(barra(q, "y", yq - 0.06, yq - 0.005, "iron"))
    if n:
        return out
    z0 = d["chassi"][0]
    out.append(caixa(-0.45, 0.45, y + 0.12, y + 0.14, d["passarela"][0], d["passarela"][1], "alu"))
    for i in range(3):
        x0 = -0.18 + i * 0.18
        t = np.linspace(0, 1, 90)
        a = t * 2 * PI * 11
        zz = d["passarela"][0] + 0.12
        pts = np.stack([x0 + 0.035 * np.cos(a), 1.75 - 0.55 * np.sin(t * PI) - 0.1 * t + 0.0 * a, zz + t * 0.55 + 0.035 * np.sin(a)], 1)
        out.append(cano(pts, 0.007, 4, ("red", "blue", "plastic")[i]))
    del z0
    return out


def defletor(c, d):
    """Defletor de teto curvo sobre a cabine."""
    z0, z1, y0, y1, x = d
    q = contorno([(z0, y0, 0.02), (z1, y0, 0.02), (z1, y1, 0.04), (z1 - 0.12, y1, 0.3, 0.02), (z0 + (z1 - z0) * 0.35, y0 + (y1 - y0) * 0.55, 0.6)], 8)
    s = barra(q, "x", -x, x, "paint")
    for l in (-1, 1):                                                      # afina para a frente
        s = s.menos(barra([(l * x, z0 - 0.1), (l * (x + 0.3), z0 - 0.1), (l * (x + 0.3), z1 + 0.1), (l * (x + 0.001), z1 + 0.1), (l * (x - 0.22), z0)], "y", y0 - 1, y1 + 1, "paint"))
    return s


# --- salão do ônibus ---------------------------------------------------------------------------

def _poltrona(x, y, z, tec, alto=False):
    h = 0.78 if alto else 0.5
    m = giro(0.2 if alto else 0.12, 0, 0)
    out = [bloco((x, y + 0.42, z), (0.44, 0.09, 0.43), 0.035, tec[0], 1), bloco(A([x, y + 0.42, z + 0.2]) + m @ A([0, h / 2, 0]), (0.43, h, 0.08), 0.035, tec[1], 1, m)]
    out.append(caixa(x - 0.19, x + 0.19, y, y + 0.38, z - 0.03, z + 0.03, "frame"))
    if not alto:
        out.append(cano([A([x - 0.17, y + 0.42, z + 0.24]) + m @ A([0, h - 0.02, 0]), A([x - 0.17, y + 0.42, z + 0.24]) + m @ A([0, h + 0.05, 0.01]), A([x + 0.17, y + 0.42, z + 0.24]) + m @ A([0, h + 0.05, 0.01]), A([x + 0.17, y + 0.42, z + 0.24]) + m @ A([0, h - 0.02, 0])], 0.013, 6, "pole"))
    return out


def salao(c):
    """Bancos, balaústres, luminárias e a parede atrás do motorista."""
    f = c.f
    d = f["salao"]
    y, W, teto = d.get("piso", f["vao"][2]), c.W, d["teto"]
    out = []
    if y > f["vao"][2]:                                                    # piso alto do rodoviário
        out.append(caixa(-W + 0.05, W - 0.05, f["vao"][2], y, d["alto_z"][0], d["alto_z"][1], "carpet"))
    tec = d.get("tecido", ("blue", "blue"))
    for z in d["fileiras"]:
        for x in d.get("colunas", (-1.0, -0.55, 0.55, 1.0)):
            if x > 0 and any(p[0] - 0.4 < z < p[1] + 0.4 for p in f.get("portas", [])):
                continue
            out += _poltrona(x, y, z, tec, d.get("alto", False))
    for z in d.get("postes", []):
        for x in (-0.33, 0.33):
            out.append(cano([(x, y, z), (x, teto, z)], 0.016, 8, "pole"))
    a, b = d["corrimao"]
    for x in (-0.33, 0.33):
        out.append(cano([(x, teto - 0.18, a), (x, teto - 0.18, b)], 0.016, 8, "pole" if not d.get("alto") else "satin"))
        if d.get("alto"):                                                   # bagageiro
            s = np.sign(x)
            out.append(caixa(min(s * 0.62, s * (W - 0.12)), max(s * 0.62, s * (W - 0.12)), teto - 0.42, teto - 0.36, a, b, "liner", 0.02))
    for z in np.arange(a + 0.4, b - 0.4, 1.5):
        out.append(caixa(-0.12, 0.12, teto - 0.03, teto + 0.03, z - 0.5, z + 0.5, "white", 0.01))
    if d.get("divisoria"):                                                  # vidro e chapa atrás do motorista
        z, x0, x1, h = d["divisoria"]
        out.append(caixa(x0, x1, f["vao"][2], h, z - 0.015, z + 0.015, "dash2", 0.008))
        out.append(cano([(x1, f["vao"][2], z), (x1, teto, z)], 0.018, 8, "pole"))
    return out


def sanfona(c, mod, n):
    """Fole entre as duas partes. (z0, z1, z do pino): cada ponto leva a fração do ângulo."""
    z0, z1, zp = c.f["sanfona"]
    W, y0, y1 = c.W - 0.05, 0.42, c.f["salao"]["teto"] + 0.03
    k = [18, 6, 1][n]
    q0 = contorno([(-W, y0, 0.12), (W, y0, 0.12), (W, y1, 0.2), (-W, y1, 0.2)], 18 if n == 0 else 40)
    if n == 2:
        q0 = A([(-W, y0), (W, y0), (W, y1), (-W, y1)])
    m = len(q0)
    cen = A([0, (y0 + y1) / 2])
    v, q = [], []
    for i in range(k + 1):
        e = 1.0 if i % 2 == 0 or n == 2 else 0.945
        for p in q0:
            r = cen + (p - cen) * e
            v.append((r[0], r[1], z0 + (z1 - z0) * i / k))
    for i in range(k):
        for j in range(m):
            b = (j + 1) % m
            q.append([i * m + j, i * m + b, (i + 1) * m + b, (i + 1) * m + j])
    s = quads(v, q, "rubber")
    g, dono = s._faces_n()
    if np.sum((s.v[s.lv][:, :2] - cen) * g[dono][:, :2]) < 0:
        s = s.vira()
    if n:
        return s
    dentro = quads(A(v) * A([0.985, 1, 1]), [x[::-1] for x in q], "dash2")
    if np.sum((dentro.v[dentro.lv][:, :2] - cen) * dentro._faces_n()[0][dentro._faces_n()[1]][:, :2]) > 0:
        dentro = dentro.vira()
    prato = torno([(0, 0.02), (0.9, 0.02), (0.9, 0.0), (0, 0.0)], 32, "rubber", "y").move((0, c.f["vao"][2] - 0.01, zp))
    mod.poe("bellows", [s, dentro], (0, 0, zp))
    mod.extra["bellows"] = lambda p: np.stack([np.clip((p[:, 2] - z0) / (z1 - z0), 1e-4, 1), 0 * p[:, 0]], 1)
    mod.poe("cabin", prato)
    return s
