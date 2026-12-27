#!/bin/bash
# Roda os testes em paralelo. Uso: GODOT=/caminho/godot tests/rodar.sh
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d)
timeout 90 $G --headless --path . --import >/dev/null 2>&1
for p in base hab0 hab1 hab2 hab3 cena0 cena1 cena2 cena3 modos gestos; do timeout 170 $G --headless --path . res://tests/teste.tscn -- $p >$T/$p.log 2>&1 & done
# os toques precisam de uma janela de verdade
LIBGL_ALWAYS_SOFTWARE=1 timeout 100 xvfb-run -a -s '-screen 0 1280x720x24' $G --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 res://tests/teste.tscn -- toque >$T/toque.log 2>&1 &
wait
for p in base hab0 hab1 hab2 hab3 cena0 cena1 cena2 cena3 modos gestos toque; do echo "== $p: $(grep -c 'SCRIPT ERROR' $T/$p.log) erros de script"; grep -v "GDScript::reload\|^Godot\|^$" $T/$p.log | awk '!s[$0]++' | cut -c1-260 | head -${N:-12}; done
