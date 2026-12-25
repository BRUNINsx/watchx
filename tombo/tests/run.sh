#!/usr/bin/env bash
# Roda os testes headless em paralelo. Uso: tests/run.sh [filtro]
# Falha se um teste falhar OU se o log tiver erro de script.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
LOGS=$(mktemp -d)
[ -d .godot/imported ] && [ -z "$REIMPORT" ] || $GODOT --headless --path . --import >"$LOGS/import.log" 2>&1
run_one() {
	local f=$1 log=$2/$(basename "$1" .gd).log
	timeout "${TEST_TIMEOUT:-170}" "$GODOT" --headless --path . --fixed-fps 60 --script "res://$f" >"$log" 2>&1
	local code=$?
	if [ $code -ne 0 ] || grep -qE '^(SCRIPT ERROR|ERROR: Failed|Parse Error)' "$log" || ! grep -qE '^Results: [1-9][0-9]* passed, 0 failed' "$log"; then
		echo "✗ $f (código $code)"; grep -E 'FAIL|SCRIPT ERROR|^ERROR|Parse Error|at: ' "$log" | head -20
		return 1
	fi
	echo "✓ $f  $(grep -E '^Results' "$log")"
}
export -f run_one; export GODOT TEST_TIMEOUT
ls tests/test_*.gd | grep -v test_base | grep -E "${1:-.}" | xargs -P "${JOBS:-3}" -I{} bash -c 'run_one {} '"$LOGS"
code=$?
echo "logs: $LOGS"
exit $code
