#!/usr/bin/env bash
# Estacionamento final de cada percurso, por categoria, em paralelo.
cd "$(dirname "$0")/.." || exit 1
um() { timeout 60 godot --headless --path . --fixed-fps 60 --script res://tests/test_exame_vaga.gd -- --cat="$1" 2>&1 | grep -E "^  ok|^FAIL|res://src/exam"; true; }
export -f um
printf '%s\n' "${@:-ACC A B C D E}" | tr ' ' '\n' | xargs -P4 -I{} bash -c 'um {}'
