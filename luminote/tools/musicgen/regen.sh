#!/usr/bin/env bash
# Regenera tudo: áudio (3 músicas + tema do menu), charts, song.json, index.json e valida.
#   bash luminote/tools/musicgen/regen.sh            # tudo
#   bash luminote/tools/musicgen/regen.sh menu       # só alguns ids (charts são refeitos para todas)
set -euo pipefail
cd "$(dirname "$0")"
python3 -m pip install -q -r requirements.txt >/dev/null 2>&1 || true
python3 build.py "$@"
python3 ../charts/generate.py
node ../charts/validate.mjs
