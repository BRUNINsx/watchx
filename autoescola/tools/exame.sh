#!/usr/bin/env bash
# Roda um exame com o motorista-robô e mostra o relatório.
# Uso: tools/exame.sh --cat=B --route=0 --traffic=0.5 --peds=0.5 --max=500
cd "$(dirname "$0")/.." || exit 1
timeout "${T:-115}" godot --headless --path . --fixed-fps 60 --script res://tests/test_exame_ciclo.gd -- "$@" 2>&1 | grep -vE 'GDScript backtrace|^ +at: (push_|load)' | awk '!s[$0]++' | head -"${N:-60}"
