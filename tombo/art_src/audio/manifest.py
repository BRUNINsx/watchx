"""Monta data/sounds.json a partir desta tabela e dos arquivos que existem.
Campos: volume (0..1), pitch_var, bus, reach (m audíveis), priority (0..3,
maior rouba voz do menor), gap (s mínimos entre duas iguais), loop, aliases."""
import glob
import json
import os
import re

from dsp import OUT
from engines import SPECS

DATA = os.path.join(OUT, "..", "..", "data", "sounds.json")
# id: (volume, pitch_var, reach, priority, gap, [apelidos])
SFX = {
    "lataria_leve": (.8, .10, 60, 1, .06, ["metal_light", "batida_leve"]),
    "lataria_media": (.95, .08, 110, 2, .08, ["metal_medium", "batida_media"]),
    "lataria_forte": (1, .06, 180, 3, .12, ["metal_heavy", "batida_forte", "crash"]),
    "peca_solta": (.8, .10, 70, 1, .08, ["part_lost"]),
    "vidro_trinca": (.8, .10, 50, 1, .06, ["glass_crack"]),
    "vidro_estilhaca": (.95, .08, 90, 2, .08, ["glass_break", "glass", "glass_shatter"]),
    "madeira_batida": (.8, .12, 45, 0, .05, ["wood_hit"]),
    "madeira_quebra": (.95, .10, 80, 2, .06, ["wood_break"]),
    "concreto_batida": (.8, .10, 50, 0, .05, ["concrete_hit"]),
    "concreto_quebra": (1, .08, 100, 2, .08, ["concrete_break"]),
    "plastico_batida": (.75, .12, 40, 0, .05, ["plastic_hit"]),
    "plastico_quebra": (.85, .10, 55, 1, .06, ["plastic_break"]),
    "barril": (.85, .10, 70, 1, .06, ["barrel"]),
    "borracha": (.75, .12, 45, 0, .05, ["rubber", "rubber_hit"]),
    "terra_batida": (.8, .10, 45, 0, .05, ["dirt_hit"]),
    "explosao": (1, .06, 320, 3, .12, ["explosion"]),
    "explosao_carro": (1, .05, 420, 3, .25, ["car_explosion"]),
    "corpo_leve": (.75, .10, 40, 1, .06, ["body_soft"]),
    "corpo_forte": (1, .08, 70, 3, .08, ["body_hard"]),
    "osso": (.9, .08, 45, 3, .10, ["bone", "crec"]),
    "pulo": (.7, .08, 30, 0, .05, ["jump"]),
    "giro": (.8, .08, 35, 1, .05, ["flip"]),
    "rolamento": (.8, .08, 35, 1, .05, ["roll"]),
    "deslize": (.8, .08, 35, 1, .05, ["slide"]),
    "agarrar": (.8, .08, 35, 1, .05, ["grab"]),
    "escalar": (.7, .10, 30, 0, .05, ["climb"]),
    "arremesso": (.9, .08, 45, 1, .08, ["throw"]),
    "grito_queda": (.9, .06, 80, 3, 1.5, ["scream", "grito"]),
    "ai": (.8, .08, 45, 2, .6, ["oof"]),
    "assobio_queda": (.8, .03, 80, 2, 1.5, ["fall_whistle"]),
    "porta": (.8, .06, 35, 1, .08, ["door"]),
    "porta_abrir": (.8, .06, 35, 1, .08, ["car_door_open"]),
    "porta_fechar": (.9, .06, 45, 1, .08, ["car_door", "car_door_close"]),
    "buzina": (.9, 0, 120, 2, .15, ["horn"]),
    "buzina_esportivo": (.9, 0, 120, 2, .15, []),
    "buzina_caminhao": (1, 0, 160, 2, .15, []),
    "trampolim": (.9, .06, 60, 2, .08, ["trampoline"]),
    "martelo": (.85, .06, 35, 1, .10, ["hammer", "hammer_swing"]),
    "martelo_batida": (1, .06, 90, 3, .10, ["hammer_hit"]),
    "canhao": (1, .05, 220, 3, .10, ["cannon"]),
    "fisica_pegar": (.8, .04, 40, 2, .05, ["gun_grab"]),
    "fisica_soltar": (.75, .04, 40, 1, .05, ["gun_release", "gun_drop"]),
    "fisica_lancar": (.95, .04, 60, 2, .05, ["gun_throw", "gun_launch"]),
    "fisica_congelar": (.8, .04, 40, 2, .05, ["gun_freeze"]),
    "torcida_vibra": (1, .04, 400, 3, 4.0, ["cheer"]),
    "zumbido": (1, 0, 30, 3, 1.5, ["ear_ring"]),
    "solda": (.8, .05, 40, 2, .08, ["weld"]),
    "criar": (.75, .05, 40, 1, .05, ["spawn"]),
    "tiro": (1, .04, 260, 3, .04, ["gunshot"]),
    "apagar": (.75, .05, 40, 1, .05, ["delete", "undo"]),
}
LOOPS = {
    "vento": (.8, 60, ["wind"]), "pneu_cantando": (.8, 90, ["tire_squeal", "skid"]), "rolagem": (.8, 45, ["tire_roll"]),
    "raspando": (.9, 70, ["metal_scrape", "scrape"]), "arrasto_corpo": (.7, 30, []), "fisica_loop": (.7, 40, ["gun_hold", "gun_loop"]),
    "fogo_loop": (.8, 45, ["fire"]),
}
UI = {
    "ui_tap": (.8, .03, ["tap", "click", "ui_click", "toque"]), "ui_confirm": (.9, 0, ["confirm", "ui_ok", "ui_select", "confirmar"]),
    "ui_back": (.85, 0, ["back", "ui_cancel", "ui_close", "voltar"]), "ui_error": (.9, 0, ["error", "ui_denied", "erro"]),
    "ui_buy": (1, 0, ["buy", "ui_purchase", "compra"]), "ui_star": (1, 0, ["star", "estrela"]), "ui_money": (.8, .02, ["money", "ui_coin", "dinheiro"]),
    "ui_win": (1, 0, ["win", "vitoria"]), "ui_lose": (1, 0, ["lose", "derrota"]),
}
MUSIC = {"menu": ("musica_menu", .9, ["music_menu", "tema"]), "danca": ("musica_danca", .9, ["dance", "music_dance"]), "cidade": ("ambiente_cidade", 1, ["city", "ambience"]),
         "vento_neve": ("ambiente_neve", 1, []), "vento_deserto": ("ambiente_deserto", 1, []), "torcida": ("ambiente_torcida", 1, []),
         # Música de jogo fica embaixo da batida: volume menor que a do menu.
         "sertao": ("musica_sertao", .5, []), "arena": ("musica_arena", .45, []), "serra_gelada": ("musica_serra", .55, [])}
AMBIENCE = ("cidade", "vento_neve", "vento_deserto", "torcida")


def files(stem):
    found = [p for p in glob.glob(f"{OUT}/{stem}*") if re.fullmatch(re.escape(stem) + r"(_\d+)?\.(wav|ogg)", os.path.basename(p))]
    if not found:
        raise SystemExit(f"sem arquivo para '{stem}'")
    return ["res://assets/audio/" + os.path.basename(p) for p in sorted(found)]


def build():
    rows = []
    for name, (vol, var, reach, prio, gap, alias) in SFX.items():
        rows.append(dict(id=name, files=files(name), volume=vol, pitch_var=var, bus="SFX", reach=reach, priority=prio, gap=gap, aliases=alias))
    for stem in ("asphalt", "concrete", "dirt", "grass", "sand", "wood", "metal", "tile", "snow", "ice", "water"):
        rows.append(dict(id="passo_" + stem, files=files("passo_" + stem), volume=.7, pitch_var=.08, bus="SFX", reach=28, priority=0, gap=.05,
                         aliases=["step_" + stem, "footstep_" + stem]))
    for name, (vol, reach, alias) in LOOPS.items():
        rows.append(dict(id=name, files=files(name), volume=vol, pitch_var=0, bus="SFX", reach=reach, priority=2, loop=True, aliases=alias))
    for name, spec in SPECS.items():
        # Arquivos na ordem das faixas: marcha lenta; depois "off" e "on" de cada giro.
        order = [f"motor_{name}_0_on"] + [f"motor_{name}_{i}_{tag}" for i in range(1, len(spec["rpms"])) for tag in ("off", "on")]
        rows.append(dict(id="motor_" + name, files=[files(o)[0] for o in order], rpms=spec["rpms"], redline=spec["redline"],
                         volume=.8, pitch_var=0, bus="SFX", reach=140, priority=3, loop=True))
    for name, (vol, var, alias) in UI.items():
        rows.append(dict(id=name, files=files(name), volume=vol, pitch_var=var, bus="UI", priority=3, gap=.03, aliases=alias))
    for name, (stem, vol, alias) in MUSIC.items():
        rows.append(dict(id=name, files=files(stem), volume=vol, pitch_var=0, bus="SFX" if name in AMBIENCE else "Music", loop=True, aliases=alias))
    with open(DATA, "w", encoding="utf-8") as f:
        f.write("[\n" + ",\n".join("\t" + json.dumps(r, ensure_ascii=False) for r in rows) + "\n]\n")
    print(len(rows), "sons,", sum(len(r["files"]) for r in rows), "arquivos")
