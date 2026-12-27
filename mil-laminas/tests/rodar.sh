#!/bin/bash
# Roda os testes em paralelo. Uso: GODOT=/caminho/godot tests/rodar.sh
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d)
timeout 90 $G --headless --path . --import >/dev/null 2>&1
for p in base hab0 hab1 hab2 hab3 modos; do timeout 170 $G --headless --path . res://tests/teste.tscn -- $p >$T/$p.log 2>&1 & done; wait
for p in base hab0 hab1 hab2 hab3 modos; do echo "== $p: $(grep -c 'SCRIPT ERROR' $T/$p.log) erros de script"; grep -v "GDScript::reload\|^Godot\|^$" $T/$p.log | awk '!s[$0]++' | cut -c1-260 | head -${N:-12}; done
