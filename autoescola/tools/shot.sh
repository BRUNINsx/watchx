#!/usr/bin/env bash
# tools/shot.sh --session --map=cidade --vehicle=hatch_manual --out=/caminho/base --at=1,2.5 [ver tools/shot.gd]
# RENDER=mobile (padrão, igual ao celular) ou RENDER=gl_compatibility (mais rápido aqui).
cd "$(dirname "$0")/.." || exit 1
timeout "${SHOT_TIMEOUT:-200}" xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method "${RENDER:-mobile}" --audio-driver Dummy --fixed-fps "${FPS:-30}" \
	--script res://tools/shot.gd -- "$@" 2>&1 | grep -vE '^(Godot|OpenGL|Vulkan|$)|XRandR|libdecor'
