#!/usr/bin/env bash
# Mede o custo do jogo (ver tools/perf.gd). Uso:
#   tools/perf.sh cpu    [--only=dirigindo,ragdolls]        tempo de CPU por quadro, sem tela
#   tools/perf.sh render [--presets=medium] [--only=praca]  draw calls, triângulos, VRAM (xvfb)
# RENDER=gl_compatibility confere o caminho de queda.
cd "$(dirname "$0")/.." || exit 1
mode=${1:-cpu}; shift
if [ "$mode" = cpu ]; then
	timeout "${PERF_TIMEOUT:-100}" godot --headless --path . --fixed-fps 60 --script res://tools/perf.gd -- --mode=cpu "$@" 2>&1
else
	timeout "${PERF_TIMEOUT:-160}" xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method "${RENDER:-mobile}" --audio-driver Dummy --fixed-fps 60 \
		--script res://tools/perf.gd -- --mode=render "$@" 2>&1
fi | grep --line-buffered -vE '^(Godot|OpenGL|Vulkan|$)|XRandR|libdecor'
