#!/usr/bin/env bash
# tests/run.sh [filtro]   Variáveis: JOBS (paralelo), TEST_TIMEOUT (s), REIMPORT=1
exec python3 -I "$(dirname "$0")/rodar.py" "$@"
