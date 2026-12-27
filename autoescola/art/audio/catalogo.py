"""Escreve data/sounds.json. Cada linha diz o que o arquivo é e como tocar:
  tipo   motor | laco | fundo | mundo | perto | ui
  db     volume do som no jogo          raio   até onde se ouve (m)
  varia  sorteio de tom (semitons)      peso   quem rouba voz de quem (0..3)
  espera s mínimos entre dois iguais    nomes  apelidos aceitos por Sfx"""
import json
import os
import re

from motores import ELETRICO, FAMILIAS
from sint import SAIDA

DADOS = os.path.normpath(os.path.join(SAIDA, "..", "..", "data", "sounds.json"))
MUNDO = """
batida_fraca -2 60 1.2 1 .07      | batida_media 0 110 1 2 .1       | batida_forte 0 180 .8 3 .15   | vidro_quebra -2 90 1 2 .15
plastico_bate -2 50 1.8 1 .06 cone| muro_bate -1 80 1 2 .1          | pessoa_bate -2 50 1 3 .2      | trovao -2 4000 1.5 2 1
re_bipe -4 45 0 2 .1              | pedestre_toque -5 28 0 0 .05
toque_carro -3 110 .5 2 .1 buzina | toque_moto -4 90 .5 2 .1        | toque_pesado -1 160 .4 2 .1
"""
PERTO = """
partida_carro 0 .4 .3 | partida_moto 0 .5 .3 | partida_pesado 0 .4 .3 | motor_morre 0 .5 .3 | motor_desliga -3 .6 .2
marcha_arranha 0 .8 .2 | marcha_entra -2 .8 .05 | marcha_moto -2 .8 .05 | ar_alivia -1 .8 .3 | limpador_passa -3 .4 0
porta_abre -1 .5 .1 | porta_fecha -1 .5 .1 | cinto_trava -1 .5 .1 | capacete_poe -1 .5 .1 | cavalete_move -1 .5 .1 | freio_mao_puxa -2 .5 .1
seta_liga -2 0 0 | seta_solta -2 0 0 | painel_cinto -4 0 .2 | painel_porta -4 0 .2 | painel_pronto -4 0 .2
cabine_trilho -1 .8 .03 | cabine_espelho -1 1 .05 | cabine_certo -2 0 .2 | cabine_cinto_puxa -1 1 .12 | cabine_cinto_clique -1 .3 .05 | cabine_cinto_solta -1 .3 .05
cabine_chave -1 .4 .05 | cabine_botao -1 .4 .03 | cabine_catraca -1 .8 .03 | cabine_alavanca -1 .5 .04 | cabine_cambio -1 .8 .05 | cabine_viseira -1 .4 .05
guia_sobe -1 1 .12 | lombada_passa -2 1 .12
"""
LACOS = """
piso_asfalto -4 40 | piso_molhado -4 45 | piso_terra -3 40 | piso_grama -4 35 | piso_pedra -2 45 | pneu_chia -3 80 | pneu_arrasta -3 60
metal_raspa -2 80 | vento_carro -4 40 | buzina_carro -3 120 | buzina_moto -4 90 | buzina_pesado -1 170 | sirene -1 320
"""
FUNDOS = "fundo_dia -3 | fundo_passaros -5 | fundo_noite -3 | fundo_avenida -3 | chuva_rua -2 | chuva_teto -1"
UI = """
ui_toque -2 tap toque click | ui_confirma -1 confirm confirma ok | ui_volta -2 back volta | ui_erro -1 error erro | ui_chave -2 toggle chave | ui_pagina -2 page pagina
ui_meta -1 star meta | ui_infracao 0 infracao | ui_aprovado 0 win aprovado | ui_reprovado 0 lose reprovado
"""


def arquivos(nome):
    achados = sorted(a for a in os.listdir(SAIDA) if re.fullmatch(nome + r"(_[a-f])?\.ogg", a))
    if not achados:
        raise SystemExit("falta o som " + nome)
    return ["res://assets/audio/" + a for a in achados]


def linhas(tabela):
    for item in re.split(r"[|\n]", tabela):
        if item.strip():
            yield item.split()


def gera():
    out = []
    for nome, fam in {**FAMILIAS, "eletrico": ELETRICO}.items():
        out.append(dict(id="motor_" + nome, tipo="motor", db=-2, raio=90, giros=fam["giros"],
                        files=[f"res://assets/audio/motor_{nome}_{i}_{t}.ogg" for i in range(3) for t in ("solto", "puxa")]))
    for nome, db, raio in linhas(LACOS):
        out.append(dict(id=nome, tipo="laco", db=float(db), raio=float(raio), files=arquivos(nome)))
    for nome, db in linhas(FUNDOS):
        out.append(dict(id=nome, tipo="fundo", db=float(db), files=arquivos(nome)))
    for nome, db, raio, varia, peso, espera, *nomes in linhas(MUNDO):
        out.append(dict(id=nome, tipo="mundo", db=float(db), raio=float(raio), varia=float(varia), peso=int(peso), espera=float(espera), nomes=nomes, files=arquivos(nome)))
    for nome, db, varia, espera in linhas(PERTO):
        out.append(dict(id=nome, tipo="perto", db=float(db), varia=float(varia), espera=float(espera), files=arquivos(nome)))
    for nome, db, *nomes in linhas(UI):
        out.append(dict(id=nome, tipo="ui", db=float(db), espera=.03, nomes=nomes, files=arquivos(nome)))
    with open(DADOS, "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(x, ensure_ascii=False) for x in out) + "\n]\n")
    usados = {a.rsplit("/", 1)[1] for x in out for a in x["files"]}
    print(len(out), "sons,", len(usados), "arquivos; sobrando:", sorted({a for a in os.listdir(SAIDA) if a.endswith(".ogg")} - usados))
