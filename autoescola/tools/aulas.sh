#!/usr/bin/env bash
# Todas as aulas com o robô, em 25 partes, 4 por vez. Opções vão para tests/test_aulas_todas.gd
cd "$(dirname "$0")/.." || exit 1
parte() { timeout 560 godot --headless --path . --fixed-fps 60 --script res://tests/test_aulas_todas.gd -- --parte="$1/25" $2 2>&1 | grep -E "^  ok|^FAIL|^   [0-9]+s |^SCRIPT ERROR: (Inv|Out|Tr)" | cut -c1-230; true; }
export -f parte
seq ${DE:-1} ${ATE:-25} | xargs -P"${JOBS:-3}" -I{} bash -c "parte {} '$*'"
