"""Atlas único dos veículos: mostradores, placas, faixa AUTOESCOLA, telas e letreiros.

Dois mapas do mesmo desenho: `atlas.png` (cor) e `surface.png` (R aspereza, G metal,
B luz x 8, A pintura). A coluna da esquerda é a cartela de acabamentos lisos: a face de
um acabamento aponta todos os cantos para o centro da sua amostra. Só PIL, tudo original."""
import math
import os

SIZE = (2048, 1024)
D = 316
CELL = 16                        # px de cada amostra; 4 colunas x 20 linhas
SHRINK = 8                       # surface.png tem 1/8 do tamanho

LAMPS = ["", "low", "high", "drl", "tail", "stop", "rev", "turn_l", "turn_r", "dial", "screen",
         "tell_l", "tell_r", "tell_high", "tell_belt", "tell_brake", "tell_engine", "sign", "tell_battery", "tell_oil", "tell_fuel", "tell_low"]
TINT = {"": 0, "paint": 1, "second": 2, "rim": 3}

# acabamento -> (cor sRGB, aspereza, metal, luz, pintura)
FINISH = {
    "paint": ("#ffffff", 0.32, 0.0, "", "paint"), "second": ("#ffffff", 0.35, 0.0, "", "second"), "rim": ("#ffffff", 0.34, 0.55, "", "rim"),
    "tire": ("#1c1c1e", 0.92, 0.0, "", ""), "plastic": ("#26282b", 0.68, 0.0, "", ""), "piano": ("#0b0b0d", 0.12, 0.0, "", ""),
    "void": ("#101012", 1.0, 0.0, "", ""), "seal": ("#151517", 0.8, 0.0, "", ""), "chrome": ("#d5d7da", 0.1, 1.0, "", ""),
    "satin": ("#a9acb0", 0.38, 0.8, "", ""), "iron": ("#55585c", 0.55, 0.7, "", ""), "disc": ("#9a9ca0", 0.3, 0.9, "", ""),
    "frame": ("#2b2d30", 0.6, 0.3, "", ""), "engine": ("#5b5e63", 0.5, 0.6, "", ""), "exhaust": ("#8c8378", 0.42, 0.8, "", ""),
    "dash": ("#3a3d42", 0.82, 0.0, "", ""), "dash2": ("#565a61", 0.8, 0.0, "", ""), "insert": ("#74777c", 0.45, 0.3, "", ""),
    "liner": ("#c4c1ba", 0.95, 0.0, "", ""), "carpet": ("#2e2f33", 1.0, 0.0, "", ""), "leather": ("#1f1f21", 0.55, 0.0, "", ""),
    "vinyl": ("#3c4048", 0.6, 0.0, "", ""), "belt": ("#2e2f33", 0.9, 0.0, "", ""), "red": ("#b3201c", 0.45, 0.0, "", ""),
    "white": ("#e8e8e4", 0.45, 0.0, "", ""), "amber": ("#d9820f", 0.4, 0.0, "", ""), "school": ("#f7c400", 0.4, 0.0, "", ""),
    "cargo": ("#e4e4e0", 0.55, 0.0, "", ""), "alu": ("#b9bcbf", 0.42, 0.75, "", ""), "wood": ("#6b4a2e", 0.8, 0.0, "", ""),
    "pole": ("#f2b414", 0.4, 0.0, "", ""), "tint_glass": ("#14181c", 0.08, 0.0, "", ""), "mirror": ("#c8ced4", 0.05, 1.0, "", ""),
    "copper": ("#9a5f3c", 0.45, 0.7, "", ""), "spring": ("#c23b2a", 0.5, 0.0, "", ""), "gold": ("#b98a3a", 0.35, 0.7, "", ""),
    "needle": ("#ff4a2a", 0.5, 0.0, "dial", ""), "drl": ("#f2f4f6", 0.15, 0.0, "drl", ""), "reflex": ("#a01512", 0.25, 0.0, "", ""),
    "glass": ("#ffffff", 0.05, 0.0, "", ""), "cloth": ("#474b54", 0.95, 0.0, "", ""), "cloth2": ("#6d7380", 0.95, 0.0, "", ""),
    "stitch": ("#a8a294", 0.8, 0.0, "", ""), "soft": ("#4a4e55", 0.75, 0.0, "", ""), "beige": ("#8f8574", 0.85, 0.0, "", ""), "rubber": ("#17181a", 0.85, 0.0, "", ""),
    "blue": ("#2d5c9e", 0.6, 0.0, "", ""), "gray": ("#8a8d92", 0.6, 0.0, "", ""),
}

# nome -> (x, y, largura, altura) em px
REGION = {
    "speed_car": (64, 0, D, D), "rpm_car": (64 + D, 0, D, D), "speed_moto": (64 + 2 * D, 0, D, D),
    "rpm_moto": (64 + 3 * D, 0, D, D), "speed_truck": (64 + 4 * D, 0, D, D), "rpm_truck": (64 + 5 * D, 0, D, D),
    "band": (0, 320, 1024, 128), "band_plain": (1040, 336, 64, 64),
    "power_ev": (1200, 320, 256, 256), "fuel": (1460, 320, 160, 160), "temp": (1624, 320, 160, 160),
    "lcd": (1788, 320, 256, 160), "sign": (0, 452, 640, 96), "sign2": (644, 452, 540, 96),
    "nav": (1200, 580, 420, 256), "radio": (1624, 484, 420, 170), "climate": (1624, 658, 420, 120),
    "switches": (1624, 782, 420, 60), "gear5": (0, 552, 128, 128), "gear6": (132, 552, 128, 128), "gearauto": (264, 552, 64, 256),
    "warn": (332, 552, 512, 64), "speed_ev": (848, 552, 256, 256), "lcd_moto": (332, 620, 300, 190),
    "sticker": (640, 620, 200, 190), "stripes": (0, 812, 512, 64), "grille": (520, 812, 512, 64),
    "keys": (1040, 840, 400, 96), "poster": (1444, 846, 300, 90),
}
# Ladrilhos de 60 px: cada face usa o ladrilho inteiro.
TILES = ["tread", "fabric", "fabric2", "lens", "lens_high", "lens_tail", "lens_stop", "lens_rev", "lens_turn_l", "lens_turn_r", "plate_floor", "rubber_floor"]
for _i, _n in enumerate(TILES):
    REGION[_n] = (_i * 64, 878, 60, 60)
# Regiões com luz própria ou acabamento diferente do padrão (aspereza, metal, luz).
SKIN = {"lens": (0.08, 0.0, "low"), "lens_high": (0.08, 0.0, "high"), "lens_tail": (0.1, 0.0, "tail"), "lens_stop": (0.1, 0.0, "stop"),
        "lens_rev": (0.1, 0.0, "rev"), "lens_turn_l": (0.1, 0.0, "turn_l"), "lens_turn_r": (0.1, 0.0, "turn_r"), "tread": (0.95, 0.0, ""),
        "fabric": (0.95, 0.0, ""), "fabric2": (0.95, 0.0, ""), "plate_floor": (0.5, 0.6, ""), "rubber_floor": (0.9, 0.0, ""),
        "nav": (0.12, 0.0, "screen"), "radio": (0.3, 0.0, "dial"), "climate": (0.5, 0.0, "dial"), "switches": (0.5, 0.0, "dial"), "keys": (0.5, 0.0, "dial"),
        "sign": (0.3, 0.0, "sign"), "sign2": (0.3, 0.0, "sign"), "lcd": (0.3, 0.0, "screen"), "lcd_moto": (0.2, 0.0, "screen")}
for _n in ("speed_car", "rpm_car", "speed_moto", "rpm_moto", "speed_truck", "rpm_truck", "power_ev", "speed_ev", "fuel", "temp"):
    SKIN[_n] = (0.35, 0.0, "dial")
for _i in range(8):
    REGION[f"plate{_i}"] = (_i * 256, 940, 256, 84)
for _i, _n in enumerate(("left", "right", "high", "belt", "brake", "engine", "battery", "oil")):
    REGION["icon_" + _n] = (332 + _i * 64, 552, 64, 64)

# Luzes-espia do painel e botões com desenho próprio.
for _i, _n in enumerate(("fuel", "low", "hazard", "defog")):
    REGION["icon_" + _n] = (_i * 64, 688, 60, 60)
for _i, _n in enumerate(("start", "window", "lamp_knob")):
    REGION["icon_" + _n] = (_i * 64, 752, 56, 56)
for _n, _l in {"left": "l", "right": "r", "high": "high", "belt": "belt", "brake": "brake", "engine": "engine", "battery": "battery", "oil": "oil", "fuel": "fuel", "low": "low"}.items():
    SKIN["icon_" + _n] = (0.5, 0.0, "tell_" + _l)
for _n in ("hazard", "defog", "start", "window", "lamp_knob"):
    SKIN["icon_" + _n] = (0.45, 0.0, "dial")

PLATES = ["ZED0G13", "ZLA4E26", "YTU7H02", "ZEN3B58", "YPE9K71", "ZIN5C04", "YAR1D37", "ZOV8J60"]
# Varredura dos mostradores: 0 em 225° e o máximo em -45° (sentido horário).
SWEEP0, SWEEP = 225.0, 270.0


def swatch(name):
    """UV do centro da amostra de um acabamento liso."""
    i = list(FINISH).index(name)
    return ((i % 4) + 0.5) * CELL / SIZE[0], ((i // 4) + 0.5) * CELL / SIZE[1]


def atlas_uv(name, u, v):
    """UV do atlas para (u, v) em 0..1 dentro da região, v para cima."""
    x, y, w, h = REGION[name]
    e = 0.75
    return (x + e + u * (w - 2 * e)) / SIZE[0], (y + e + (1 - v) * (h - 2 * e)) / SIZE[1]


def _font(size, bold=True):
    from PIL import ImageFont
    base = "/usr/share/fonts/opentype/inter/"
    return ImageFont.truetype(base + ("Inter-Bold.otf" if bold else "Inter-Medium.otf"), size)


def _dial(vmax, step, label, unit_mul=1, red=None, minor=2, face=(9, 10, 12), ring=(120, 124, 130), size=D, tick=(240, 242, 245)):
    from PIL import Image, ImageDraw
    k = 3
    n = size * k
    im = Image.new("RGB", (n, n), (6, 6, 7))
    d = ImageDraw.Draw(im)
    c = n / 2
    d.ellipse((2, 2, n - 3, n - 3), fill=ring)
    d.ellipse((n * 0.018, n * 0.018, n * 0.982, n * 0.982), fill=(20, 21, 24))
    d.ellipse((n * 0.045, n * 0.045, n * 0.955, n * 0.955), fill=face)
    f = _font(int(n * (0.095 if vmax / step <= 9 else 0.074)))
    marks = int(round(vmax / step)) * minor
    for i in range(marks + 1):
        v = vmax * i / marks
        a = math.radians(SWEEP0 - SWEEP * v / vmax)
        co, si = math.cos(a), -math.sin(a)
        major = i % minor == 0
        color = (255, 60, 40) if red is not None and v >= red - 1e-6 else tick
        r0, r1 = n * (0.375 if major else 0.405), n * 0.44
        w = n * (0.013 if major else 0.006)
        d.line((c + co * r0, c + si * r0, c + co * r1, c + si * r1), fill=color, width=int(w))
        if major:
            t = str(int(round(v / unit_mul)))
            r = n * 0.305
            d.text((c + co * r, c + si * r), t, font=f, fill=color, anchor="mm")
    if red is not None:
        a0, a1 = -(SWEEP0 - SWEEP * red / vmax), -(SWEEP0 - SWEEP)
        d.arc((n * 0.05, n * 0.05, n * 0.95, n * 0.95), a0, a1, fill=(230, 40, 25), width=int(n * 0.018))
    d.text((c, c + n * 0.2), label, font=_font(int(n * 0.058), False), fill=(190, 194, 200), anchor="mm")
    return im.resize((size, size), Image.LANCZOS)


def _small(label0, label1, size, icon):
    from PIL import Image, ImageDraw
    n = size * 3
    im = Image.new("RGB", (n, n), (9, 10, 12))
    d = ImageDraw.Draw(im)
    c = n / 2
    d.ellipse((4, 4, n - 5, n - 5), outline=(90, 93, 98), width=8)
    for i in range(9):
        a = math.radians(200 - 220 * i / 8)
        r0, r1 = n * (0.33 if i % 4 == 0 else 0.38), n * 0.43
        d.line((c + math.cos(a) * r0, c - math.sin(a) * r0, c + math.cos(a) * r1, c - math.sin(a) * r1), fill=(240, 240, 240), width=10)
    d.text((n * 0.2, n * 0.72), label0, font=_font(int(n * 0.13)), fill=(255, 80, 60), anchor="mm")
    d.text((n * 0.8, n * 0.72), label1, font=_font(int(n * 0.13)), fill=(240, 240, 240), anchor="mm")
    d.text((c, n * 0.86), icon, font=_font(int(n * 0.1), False), fill=(180, 180, 185), anchor="mm")
    return im.resize((size, size), Image.LANCZOS)


def _icons(im):
    """Luzes-espia: apagadas são quase pretas; acesas, a luz multiplica a própria cor."""
    from PIL import ImageDraw
    d = ImageDraw.Draw(im)
    x0, y0, w, _ = REGION["warn"]
    d.rectangle((x0, y0, x0 + w, y0 + 63), fill=(12, 12, 13))
    HUES = [(30, 220, 70), (30, 220, 70), (40, 110, 255), (255, 40, 30), (255, 40, 30), (255, 150, 20), (255, 150, 20), (255, 40, 30)]
    c = lambda i: (x0 + 64 * i + 32, y0 + 32)
    x, y = c(0)
    W = HUES[0]
    d.polygon([(x - 24, y), (x - 2, y - 20), (x - 2, y - 8), (x + 22, y - 8), (x + 22, y + 8), (x - 2, y + 8), (x - 2, y + 20)], fill=W)
    x, y = c(1)
    W = HUES[1]
    d.polygon([(x + 24, y), (x + 2, y - 20), (x + 2, y - 8), (x - 22, y - 8), (x - 22, y + 8), (x + 2, y + 8), (x + 2, y + 20)], fill=W)
    x, y = c(2)
    W = HUES[2]
    d.chord((x - 6, y - 18, x + 26, y + 18), -90, 90, fill=W)
    for k in range(4):
        d.line((x - 26, y - 14 + k * 9, x + 4, y - 14 + k * 9), fill=W, width=4)
    x, y = c(3)
    W = HUES[3]
    d.ellipse((x - 7, y - 25, x + 7, y - 11), fill=W)
    d.rounded_rectangle((x - 14, y - 8, x + 14, y + 24), 8, fill=W)
    d.line((x - 16, y - 8, x + 14, y + 22), fill=(0, 0, 0), width=5)
    x, y = c(4)
    W = HUES[4]
    d.ellipse((x - 18, y - 18, x + 18, y + 18), outline=W, width=5)
    d.arc((x - 27, y - 27, x + 27, y + 27), 130, 230, fill=W, width=4)
    d.arc((x - 27, y - 27, x + 27, y + 27), -50, 50, fill=W, width=4)
    d.line((x, y - 10, x, y + 3), fill=W, width=6)
    d.ellipse((x - 3, y + 7, x + 3, y + 13), fill=W)
    x, y = c(5)
    W = HUES[5]
    d.rounded_rectangle((x - 18, y - 10, x + 14, y + 16), 5, outline=W, width=5)
    d.rectangle((x - 8, y - 20, x + 6, y - 14), fill=W)
    d.rectangle((x + 16, y - 4, x + 25, y + 12), fill=W)
    x, y = c(6)
    W = HUES[6]
    d.rounded_rectangle((x - 24, y - 12, x + 24, y + 18), 3, outline=W, width=5)
    d.rectangle((x - 17, y - 20, x - 7, y - 12), fill=W)
    d.rectangle((x + 7, y - 20, x + 17, y - 12), fill=W)
    x, y = c(7)
    W = HUES[7]
    d.polygon([(x - 26, y - 6), (x - 8, y - 6), (x + 10, y - 14), (x + 24, y - 10), (x + 6, y + 14), (x - 20, y + 14)], outline=W, width=5)


    x, y = REGION["icon_fuel"][0], REGION["icon_fuel"][1]
    d.rectangle((x, y, x + 59, y + 59), fill=(12, 12, 13))
    W = (255, 150, 20)
    d.rectangle((x + 14, y + 10, x + 36, y + 48), fill=W)
    d.rectangle((x + 19, y + 15, x + 31, y + 25), fill=(12, 12, 13))
    d.line((x + 36, y + 28, x + 44, y + 30, x + 45, y + 44, x + 50, y + 40, x + 50, y + 20, x + 43, y + 13), fill=W, width=4)
    x = REGION["icon_low"][0]
    d.rectangle((x, y, x + 59, y + 59), fill=(12, 12, 13))
    W = (30, 220, 70)
    d.chord((x + 24, y + 12, x + 54, y + 48), -90, 90, fill=W)
    for k in range(4):
        d.line((x + 6, y + 20 + k * 9, x + 33, y + 12 + k * 9), fill=W, width=4)
    x = REGION["icon_hazard"][0]
    d.rectangle((x, y, x + 59, y + 59), fill=(120, 16, 14))
    d.polygon([(x + 30, y + 9), (x + 53, y + 49), (x + 7, y + 49)], outline=(255, 255, 255), width=5)
    d.polygon([(x + 30, y + 23), (x + 42, y + 43), (x + 18, y + 43)], outline=(255, 255, 255), width=4)
    x = REGION["icon_defog"][0]
    d.rectangle((x, y, x + 59, y + 59), fill=(34, 36, 40))
    d.rounded_rectangle((x + 8, y + 12, x + 52, y + 48), 6, outline=(240, 240, 240), width=4)
    for k in range(3):
        cx = x + 20 + k * 10
        d.line((cx, y + 42, cx - 4, y + 36, cx + 3, y + 29, cx - 3, y + 21), fill=(240, 240, 240), width=3)
    x, y = REGION["icon_start"][0], REGION["icon_start"][1]
    d.ellipse((x, y, x + 55, y + 55), fill=(26, 27, 30), outline=(190, 192, 196), width=3)
    d.text((x + 28, y + 18), "START", font=_font(13), fill=(245, 245, 245), anchor="mm")
    d.text((x + 28, y + 36), "STOP", font=_font(13), fill=(255, 90, 60), anchor="mm")
    x = REGION["icon_window"][0]
    d.rectangle((x, y, x + 55, y + 55), fill=(34, 36, 40))
    d.rectangle((x + 10, y + 12, x + 45, y + 44), outline=(235, 235, 235), width=4)
    d.line((x + 27, y + 18, x + 27, y + 38), fill=(235, 235, 235), width=4)
    d.line((x + 20, y + 31, x + 27, y + 39, x + 34, y + 31), fill=(235, 235, 235), width=4)
    x = REGION["icon_lamp_knob"][0]
    d.rectangle((x, y, x + 55, y + 55), fill=(34, 36, 40))
    d.chord((x + 22, y + 12, x + 48, y + 44), -90, 90, fill=(235, 235, 235))
    for k in range(3):
        d.line((x + 8, y + 19 + k * 9, x + 31, y + 19 + k * 9), fill=(235, 235, 235), width=4)


def _screens(im):
    from PIL import ImageDraw
    d = ImageDraw.Draw(im)
    x, y, w, h = REGION["nav"]
    d.rectangle((x, y, x + w, y + h), fill=(16, 24, 34))
    for a, b in (((0, .3), (1, .55)), ((.25, 0), (.4, 1)), ((.7, 0), (.62, 1)), ((0, .8), (1, .72))):
        d.line((x + a[0] * w, y + a[1] * h, x + b[0] * w, y + b[1] * h), fill=(70, 86, 104), width=9)
    d.line((x + .34 * w, y + h, x + .31 * w, y + .4 * h, x + .66 * w, y + .48 * h, x + .69 * w, y), fill=(54, 150, 255), width=11)
    d.rectangle((x, y, x + w, y + 40), fill=(10, 14, 20))
    d.text((x + 14, y + 20), "13:42", font=_font(22), fill=(235, 240, 245), anchor="lm")
    d.text((x + w - 14, y + 20), "24°C", font=_font(22), fill=(235, 240, 245), anchor="rm")
    d.rounded_rectangle((x + 14, y + h - 62, x + 190, y + h - 12), 10, fill=(24, 110, 70))
    d.text((x + 102, y + h - 37), "150 m", font=_font(26), fill=(255, 255, 255), anchor="mm")
    x, y, w, h = REGION["radio"]
    d.rounded_rectangle((x, y, x + w - 1, y + h - 1), 12, fill=(14, 14, 16), outline=(60, 62, 66), width=3)
    d.rectangle((x + 80, y + 18, x + w - 80, y + 92), fill=(8, 34, 44))
    d.text((x + w / 2, y + 55), "FM 98.7", font=_font(46), fill=(120, 225, 245), anchor="mm")
    for s in (38, w - 38):
        d.ellipse((x + s - 26, y + 30, x + s + 26, y + 82), fill=(40, 41, 44), outline=(150, 152, 156), width=4)
    for i in range(6):
        d.rounded_rectangle((x + 30 + i * 61, y + 108, x + 82 + i * 61, y + 148), 6, fill=(38, 39, 42))
        d.text((x + 56 + i * 61, y + 128), str(i + 1), font=_font(22), fill=(225, 228, 232), anchor="mm")
    x, y, w, h = REGION["climate"]
    d.rectangle((x, y, x + w, y + h), fill=(20, 20, 22))
    for i, t in enumerate(("0-1-2-3-4", "A/C", "FRIO  QUENTE")):
        cx = x + 70 + i * 140
        d.ellipse((cx - 44, y + 6, cx + 44, y + 94), fill=(36, 37, 40), outline=(120, 122, 126), width=3)
        d.line((cx, y + 50, cx + (i - 1) * 22, y + 14), fill=(240, 240, 240), width=6)
        d.text((cx, y + 108), t, font=_font(14), fill=(220, 222, 226), anchor="mm")
    x, y, w, h = REGION["switches"]
    d.rectangle((x, y, x + w, y + h), fill=(16, 16, 18))
    for i in range(7):
        d.rounded_rectangle((x + 6 + i * 59, y + 6, x + 56 + i * 59, y + 53), 6, fill=(40, 41, 44), outline=(74, 76, 80), width=2)
        d.rectangle((x + 20 + i * 59, y + 24, x + 42 + i * 59, y + 30), fill=(230, 60, 40) if i == 3 else (190, 194, 198))
    x, y, w, h = REGION["lcd"]
    d.rectangle((x, y, x + w, y + h), fill=(150, 168, 140))
    d.text((x + w / 2, y + 48), "004.217", font=_font(46), fill=(22, 28, 22), anchor="mm")
    d.text((x + w / 2, y + 112), "km   13:42", font=_font(32), fill=(22, 28, 22), anchor="mm")
    x, y, w, h = REGION["lcd_moto"]
    d.rectangle((x, y, x + w, y + h), fill=(16, 26, 40))
    d.text((x + w / 2, y + 50), "13:42", font=_font(52), fill=(190, 225, 255), anchor="mm")
    d.text((x + w / 2, y + 105), "ODO 04217 km", font=_font(30), fill=(150, 190, 225), anchor="mm")
    for i in range(8):
        d.rectangle((x + 40 + i * 28, y + 140, x + 62 + i * 28, y + 170), fill=(90, 210, 130) if i < 6 else (40, 56, 72))
    x, y, w, h = REGION["keys"]
    d.rectangle((x, y, x + w, y + h), fill=(18, 18, 20))
    for i in range(10):
        d.rounded_rectangle((x + 5 + i * 39, y + 8, x + 39 + i * 39, y + 88), 6, fill=(46, 47, 50))
        d.ellipse((x + 16 + i * 39, y + 20, x + 28 + i * 39, y + 32), fill=(70, 200, 110) if i % 3 == 0 else (120, 122, 126))


def _tiles(im):
    """Ladrilhos: banda do pneu, tecidos, lentes facetadas e pisos."""
    from PIL import ImageDraw
    d = ImageDraw.Draw(im)
    lens = {"lens": (232, 236, 240), "lens_high": (232, 236, 240), "lens_tail": (150, 14, 16), "lens_stop": (170, 14, 16), "lens_rev": (222, 224, 226),
            "lens_turn_l": (226, 122, 14), "lens_turn_r": (226, 122, 14)}
    dim = lambda c, k: tuple(min(255, int(v * k)) for v in c)
    for n in TILES:
        x, y, w, h = REGION[n]
        if n == "tread":
            d.rectangle((x - 2, y - 2, x + w + 1, y + h + 1), fill=(38, 38, 40))
            for k in range(-1, 5):
                for s_ in (0, 1):
                    y0 = y + k * 15
                    a, b = (x, x + 27) if s_ == 0 else (x + 60, x + 33)
                    q = [(a, y0), (b, y0 + 9), (b, y0 + 13), (a, y0 + 4)]
                    d.polygon([(px, max(y, min(y + h, py))) for px, py in q], fill=(12, 12, 13))
            d.rectangle((x + 28, y, x + 31, y + h), fill=(12, 12, 13))
        elif n.startswith("fabric"):
            base = (58, 61, 68) if n == "fabric" else (92, 97, 108)
            for j in range(h):
                for i in range(w):
                    k = 0.86 + 0.14 * ((i // 2 + j // 2) % 2) + 0.1 * (((i + j) // 3) % 2)
                    im.putpixel((x + i, y + j), dim(base, k))
        elif n in lens:
            for j in range(h):
                for i in range(w):
                    u, v = ((i % 15) - 7) / 7.5, ((j % 12) - 5.5) / 6
                    im.putpixel((x + i, y + j), dim(lens[n], 0.72 + 0.34 * max(0.0, 1 - u * u - v * v)))
        elif n == "plate_floor":
            d.rectangle((x, y, x + w, y + h), fill=(120, 123, 127))
            for j in range(6):
                for i in range(6):
                    cx, cy = x + 5 + i * 10, y + 5 + j * 10
                    s_ = 3 if (i + j) % 2 else -3
                    d.line((cx - 3, cy - s_, cx + 3, cy + s_), fill=(168, 171, 175), width=2)
        else:
            d.rectangle((x, y, x + w, y + h), fill=(62, 64, 68))
            for i in range(0, w, 6):
                d.line((x + i, y, x + i, y + h), fill=(44, 46, 49), width=2)


def _surface(path):
    """Acabamento de cada região, em baixa resolução e sem filtro."""
    from PIL import Image, ImageDraw
    im = Image.new("RGBA", (SIZE[0] // SHRINK, SIZE[1] // SHRINK), (int(0.5 * 255), 0, 0, 60))
    d = ImageDraw.Draw(im)
    px = lambda r, m, lamp, tint: (int(r * 255), int(m * 255), LAMPS.index(lamp) * 8, 60 + 60 * TINT[tint])
    for n, (r, m, lamp) in SKIN.items():
        x, y, w, h = (v / SHRINK for v in REGION[n])
        d.rectangle((round(x), round(y), round(x + w) - 1, round(y + h) - 1), fill=px(r, m, lamp, ""))
    k = CELL // SHRINK
    for i, (_, r, m, lamp, tint) in enumerate(FINISH.values()):
        x, y = (i % 4) * k, (i // 4) * k
        d.rectangle((x, y, x + k - 1, y + k - 1), fill=px(r, m, lamp, tint))
    im.save(path)


def _grain(path):
    """Grão fino e repetível do plástico e do tecido: ruído suavizado em três escalas."""
    import numpy as np
    from PIL import Image
    rng = np.random.default_rng(41)
    out = np.zeros((256, 256))
    fx, fy = np.meshgrid(np.fft.fftfreq(256), np.fft.fftfreq(256))
    f = np.hypot(fx, fy)
    for centre, power in ((0.05, 0.5), (0.12, 1.0), (0.24, 0.8)):
        band = np.exp(-((f - centre) / (centre * 0.35)) ** 2)
        n = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((256, 256))) * band))
        out += power * n / n.std()
    out = np.clip(0.5 + out / out.std() * 0.16, 0, 1)
    Image.fromarray((out * 255).astype("uint8"), "L").save(path)


def draw(path):
    from PIL import Image, ImageDraw
    im = Image.new("RGB", SIZE, (128, 128, 128))
    d = ImageDraw.Draw(im)
    for i, spec in enumerate(FINISH.values()):
        x, y = (i % 4) * CELL, (i // 4) * CELL
        d.rectangle((x, y, x + CELL - 1, y + CELL - 1), fill=spec[0])
    put = lambda name, pic: im.paste(pic, REGION[name][:2])
    put("speed_car", _dial(220, 20, "km/h"))
    put("rpm_car", _dial(8000, 1000, "x1000 rpm", 1000, red=6500, minor=2))
    put("speed_moto", _dial(160, 20, "km/h", face=(14, 15, 18)))
    put("rpm_moto", _dial(12000, 2000, "x1000 rpm", 1000, red=10000, minor=2, face=(14, 15, 18)))
    put("speed_truck", _dial(140, 20, "km/h", face=(20, 21, 24)))
    put("rpm_truck", _dial(3000, 500, "x100 rpm", 100, red=2500, minor=2, face=(20, 21, 24)))
    ev = (6, 14, 24)
    put("speed_ev", _dial(180, 20, "km/h", face=ev, ring=(40, 120, 190), size=256, tick=(190, 228, 255)))
    put("power_ev", _dial(100, 20, "% potência", face=ev, ring=(40, 120, 190), size=256, tick=(190, 228, 255)))
    put("fuel", _small("E", "F", 160, "COMB."))
    put("temp", _small("C", "H", 160, "TEMP."))
    # Faixa da Res. Contran 1.020 (art. 128): amarela com AUTOESCOLA em preto.
    yellow = (247, 196, 0)
    x, y, w, h = REGION["band"]
    d.rectangle((x, y, x + w, y + h - 1), fill=yellow)
    d.text((x + w / 2, y + h / 2 + 1), "AUTOESCOLA", font=_font(132), fill=(8, 8, 8), anchor="mm")
    x, y, w, h = REGION["band_plain"]
    d.rectangle((x - 16, y - 16, x + w + 16, y + h + 16), fill=yellow)
    for name, text in (("sign", "AUTOESCOLA"), ("sign2", "GARAGEM 02")):
        x, y, w, h = REGION[name]
        d.rectangle((x, y, x + w, y + h - 1), fill=(9, 9, 10))
        mask = Image.new("L", (w // 5, h // 5), 0)
        ImageDraw.Draw(mask).text((w / 10, h / 10), text, font=_font(16), fill=255, anchor="mm")
        for j in range(h // 5):
            for i in range(w // 5):
                on = mask.getpixel((i, j)) > 110
                d.ellipse((x + i * 5, y + j * 5, x + i * 5 + 3, y + j * 5 + 3), fill=(255, 176, 40) if on else (28, 24, 18))
    for name, rows in (("gear5", ("1 3 5", "2 4 R")), ("gear6", ("1 3 5 R", "2 4 6"))):
        x, y, w, h = REGION[name]
        d.rectangle((x, y, x + w, y + h), fill=(14, 14, 15))
        a, b = rows[0].split(), rows[1].split()
        n = max(len(a), len(b))
        for i in range(n):
            px = x + w * (i + 0.7) / (n + 0.4)
            if i < len(a):
                d.text((px, y + 30), a[i], font=_font(34), fill=(240, 240, 240), anchor="mm")
            if i < len(b):
                d.text((px, y + h - 30), b[i], font=_font(34), fill=(240, 240, 240), anchor="mm")
            d.line((px, y + 50, px, y + h - 50), fill=(240, 240, 240), width=5)
        d.line((x + w * 0.7 / (n + 0.4), y + h / 2, x + w * (n - 0.3) / (n + 0.4), y + h / 2), fill=(240, 240, 240), width=5)
    x, y, w, h = REGION["gearauto"]
    d.rectangle((x, y, x + w, y + h), fill=(14, 14, 15))
    for i, t in enumerate("PRND"):
        d.text((x + w / 2, y + 32 + i * 64), t, font=_font(44), fill=(255, 90, 60) if t == "R" else (240, 240, 240), anchor="mm")
    _screens(im)
    _icons(im)
    _tiles(im)
    x, y, w, h = REGION["sticker"]
    d.rectangle((x, y, x + w, y + h), fill=(240, 240, 238))
    for i, t in enumerate(("CALIBRAGEM", "D 32", "T 32", "lbf/pol²")):
        d.text((x + w / 2, y + 28 + i * 44), t, font=_font(24 if i in (0, 3) else 34), fill=(20, 20, 22), anchor="mm")
    x, y, w, h = REGION["stripes"]
    for i in range(8):
        d.rectangle((x + i * 64, y, x + i * 64 + 63, y + h), fill=(200, 16, 16) if i % 2 else (238, 238, 238))
    x, y, w, h = REGION["grille"]
    d.rectangle((x, y, x + w, y + h), fill=(8, 8, 9))
    for j in range(6):
        for i in range(48):
            px, py = x + i * 11 + (j % 2) * 5, y + 4 + j * 10
            d.polygon([(px, py + 3), (px + 4, py), (px + 8, py + 3), (px + 4, py + 7)], fill=(34, 35, 38))
    x, y, w, h = REGION["poster"]
    d.rectangle((x, y, x + w, y + h), fill=(30, 74, 120))
    d.text((x + w / 2, y + h / 2), "SAÍDA", font=_font(54), fill=(255, 255, 255), anchor="mm")
    from PIL import ImageFont
    pf = ImageFont.truetype("/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf", 54)
    for i, t in enumerate(PLATES):
        x, y, w, h = REGION[f"plate{i}"]
        d.rounded_rectangle((x, y, x + w - 1, y + h - 1), 8, fill=(16, 16, 18))
        d.rounded_rectangle((x + 3, y + 3, x + w - 4, y + h - 4), 6, fill=(240, 241, 240))
        d.rounded_rectangle((x + 3, y + 3, x + w - 4, y + 19), 6, fill=(16, 52, 140))
        d.text((x + w / 2, y + 11), "BRASIL", font=_font(12), fill=(255, 255, 255), anchor="mm")
        d.text((x + w / 2, y + 50), t, font=pf, fill=(14, 14, 16), anchor="mm")
    im.save(path, optimize=True)
    _surface(path.replace("atlas.png", "surface.png"))
    _grain(path.replace("atlas.png", "grain.png"))


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.normpath(os.path.join(here, "..", "..", "assets", "vehicles", "atlas.png"))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    draw(out)
    print(out, os.path.getsize(out) // 1024, "KB")
