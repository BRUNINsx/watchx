#!/usr/bin/env bash
# Roda um exame com o motorista-robô e mostra o relatório.
# Uso: tools/exame.sh --cat=B --route=0 --traffic=0.5 --peds=0.5 --max=500
cd "$(dirname "$0")/.." || exit 1
timeout "${T:-115}" godot --headless --path . --fixed-fps 60 --script res://tests/test_exame_ciclo.gd -- "$@" 2>&1 \
	| grep -E '^\[(ACC|A|B|C|D|E)\]|^   ?[ a-z0-9]|^FAIL|^  ok|^SCRIPT ERROR|^Results' | grep -vE '^ +at: |^ +[0-9]+ \||^ +\[[0-9]+\]' | awk '!s[$0]++' | cut -c1-260 | head -"${N:-60}"
