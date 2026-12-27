"""Monta data/sounds.json a partir desta tabela e dos arquivos que existem.
Campos: volume (0..1), pitch_var, bus, reach (m audíveis), priority (0..3, maior
rouba voz do menor), gap (s mínimos entre duas iguais), loop, aliases."""
import glob
import json
import os
import re

from dsp import OUT
from engines import ELECTRIC, SPECS

DATA = os.path.join(OUT, "..", "..", "data", "sounds.json")
# id: (volume, pitch_var, alcance, prioridade, intervalo, [apelidos])
SFX = {
    "lataria_leve": (.8, .10, 60, 1, .06, ["batida_leve"]), "lataria_media": (.95, .08, 110, 2, .08, ["batida_media"]),
    "lataria_forte": (1, .06, 180, 3, .12, ["batida_forte"]), "peca_solta": (.8, .10, 70, 1, .08, []), "vidro": (.9, .08, 90, 2, .1, []),
    "plastico": (.8, .12, 50, 1, .05, ["cone"]), "concreto": (.9, .08, 70, 1, .08, ["poste"]), "corpo": (.8, .08, 50, 3, .15, ["atropelo"]),
    "guia": (.8, .08, 50, 1, .12, ["meio_fio"]), "suspensao": (.6, .08, 40, 0, .12, ["lombada"]),
    "partida_carro": (.8, .03, 45, 2, .3, []), "partida_moto": (.8, .04, 45, 2, .3, []), "partida_pesado": (.9, .03, 60, 2, .3, []),
    "motor_morre": (.85, .04, 45, 3, .3, []), "motor_desliga": (.6, .05, 30, 1, .2, []), "arranhar": (.8, .06, 45, 3, .2, ["marcha_arranha"]),
    "engate": (.6, .06, 20, 1, .05, ["marcha"]), "engate_moto": (.6, .06, 25, 1, .05, []), "freio_ar": (.75, .06, 60, 2, .3, []),
    "limpador": (.5, .03, 12, 0, .05, []), "porta_abre": (.7, .05, 25, 1, .1, []), "porta_fecha": (.8, .05, 35, 1, .1, []), "cinto": (.7, .04, 12, 1, .1, []),
    "capacete": (.7, .04, 12, 1, .1, []), "cavalete": (.7, .04, 20, 1, .1, []), "freio_mao": (.6, .04, 14, 1, .1, []),
    "seta_tique": (.5, 0, 10, 2, 0, []), "seta_taque": (.5, 0, 10, 2, 0, []), "aviso_cinto": (.45, 0, 12, 2, .2, []), "aviso_porta": (.45, 0, 12, 2, .2, []),
    "bipe_re": (.55, 0, 45, 2, .1, []), "semaforo_pedestre": (.5, 0, 28, 0, .05, []),
    "buzinada_carro": (.75, .04, 110, 2, .1, ["buzina_curta"]), "buzinada_moto": (.65, .05, 90, 2, .1, []), "buzinada_pesado": (.85, .03, 160, 2, .1, []),
    "trovao": (.8, .10, 4000, 2, 1, []),
}
LOOPS = {
    "vento": (.6, 40), "pneu_cantando": (.7, 80), "pneu_solto": (.7, 60), "rolagem_asfalto": (.55, 40), "rolagem_molhada": (.6, 45),
    "rolagem_terra": (.65, 40), "rolagem_grama": (.6, 35), "rolagem_pedra": (.7, 45), "raspando": (.8, 80),
    "buzina_carro": (.75, 120), "buzina_moto": (.65, 90), "buzina_pesado": (.85, 170), "sirene": (.9, 320),
}
AMBIENT = {"amb_dia": .7, "amb_passaros": .55, "amb_noite": .7, "amb_transito": .7, "chuva_fora": .8, "chuva_dentro": .85}
UI = {
    "ui_toque": (.7, .03, ["ui_tap", "tap", "toque", "click"]), "ui_confirma": (.8, 0, ["ui_confirm", "confirm", "confirma", "ok"]),
    "ui_volta": (.75, 0, ["ui_back", "back", "volta"]), "ui_erro": (.8, 0, ["ui_error", "error", "erro"]), "ui_chave": (.7, .02, ["ui_toggle", "toggle", "chave"]),
    "ui_pagina": (.7, .05, ["ui_page", "page", "pagina"]), "ui_meta": (.8, 0, ["ui_star", "star", "meta"]), "ui_infracao": (.9, 0, ["infracao", "penalty"]),
    "ui_aprovado": (.95, 0, ["ui_win", "win", "aprovado"]), "ui_reprovado": (.9, 0, ["ui_lose", "lose", "reprovado"]),
}


def files(stem):
    found = [p for p in glob.glob(OUT + "/*.ogg") if re.fullmatch(re.escape(stem) + r"(_\d+)?", os.path.basename(p)[:-4])]
    if not found:
        raise SystemExit(f"falta o som {stem}")
    return ["res://assets/audio/" + os.path.basename(p) for p in sorted(found)]


def build():
    rows = []
    for name, spec in {**SPECS, "eletrico": ELECTRIC}.items():
        tags = ["0_on"] + [f"{i}_{t}" for i in (1, 2, 3) for t in ("off", "on")]
        rows.append(dict(id="motor_" + name, files=[files(f"motor_{name}_{t}")[0] for t in tags], volume=.8, bus="SFX", reach=90, priority=3, loop=True,
                         rpms=spec["rpms"], redline=spec["redline"]))
    for name, (vol, reach) in LOOPS.items():
        rows.append(dict(id=name, files=files(name), volume=vol, bus="SFX", reach=reach, priority=2, loop=True))
    for name, vol in AMBIENT.items():
        rows.append(dict(id=name, files=files(name), volume=vol, bus="Ambiente", loop=True))
    for name, (vol, var, reach, prio, gap, alias) in SFX.items():
        rows.append(dict(id=name, files=files(name), volume=vol, pitch_var=var, bus="SFX", reach=reach, priority=prio, gap=gap, aliases=alias))
    for name, (vol, var, alias) in UI.items():
        rows.append(dict(id=name, files=files(name), volume=vol, pitch_var=var, bus="UI", gap=.03, aliases=alias))
    with open(DATA, "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n]\n")
    used = {os.path.basename(p) for r in rows for p in r["files"]}
    extra = {os.path.basename(p) for p in glob.glob(OUT + "/*.ogg")} - used
    print(len(rows), "sons,", len(used), "arquivos; sem uso:", sorted(extra))
