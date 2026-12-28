#!/usr/bin/env bash
# tools/perf.sh --map=cidade [ver tools/perf.gd]   Conta o que cada quadro desenha e o que cada sistema gasta.
# RENDER=mobile (padrão) usa Vulkan por software: valem as contagens, não o FPS. CPU=1 roda sem tela.
cd "$(dirname "$0")/.." || exit 1
if [ -n "$CPU" ]; then
	exec timeout "${SHOT_TIMEOUT:-170}" godot --headless --path . --fixed-fps 60 --script res://tools/perf.gd -- --cpu --hud "$@"
fi
export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}" GALLIVM_PERF=nopt,no_aos_sampling LP_PERF=no_tex,no_mipmaps,no_blend
timeout "${SHOT_TIMEOUT:-170}" xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method "${RENDER:-mobile}" --audio-driver Dummy --fixed-fps 60 \
	--script res://tools/perf.gd -- "$@" 2>&1 | grep --line-buffered -vE '^(Godot|OpenGL|Vulkan|$)|XRandR|libdecor'
