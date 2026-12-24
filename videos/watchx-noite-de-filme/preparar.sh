#!/usr/bin/env bash
# Recria o que fica fora do git: a trilha e os quadros dos três filmes abertos (Blender Foundation, CC BY 3.0).
set -euo pipefail
cd "$(dirname "$0")"; mkdir -p assets/filme; F=assets/filme
python3 musica.py &
ffmpeg -v error -y -ss 22 -t 20 -i https://download.blender.org/durian/trailer/sintel_trailer-1080p.mp4 -vf "crop=1920:816:0:132,scale=1536:652,fps=24" -q:v 4 $F/s%04d.jpg &
# Os dois abaixo vêm de HLS, onde o salto direto não é exato: baixa um pedaço e corta no arquivo local.
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
( ffmpeg -v error -y -ss 90 -i https://test-streams.mux.dev/x36xhzz/url_8/193039199_mp4_h264_aac_fhd_7.m3u8 -t 30 -c copy "$TMP/bbb.mp4"
  ffmpeg -v error -y -ss 4 -t 10 -i "$TMP/bbb.mp4" -vf "scale=960:540,fps=24" -q:v 4 $F/b%04d.jpg ) &
( ffmpeg -v error -y -ss 60 -i "https://demo.unified-streaming.com/k8s/features/stable/video/tears-of-steel/tears-of-steel.ism/tears-of-steel-audio_eng=128002-video_eng=2200000.m3u8" -t 60 -c copy "$TMP/tos.mp4"
  ffmpeg -v error -y -ss 45 -t 5 -i "$TMP/tos.mp4" -vf "crop=1500:640:90:80,scale=960:410,fps=24" -q:v 4 $F/t%04d.jpg ) &
wait
echo "Pronto. Agora: node render.mjs"
