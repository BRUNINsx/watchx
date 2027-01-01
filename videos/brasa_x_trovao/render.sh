#!/bin/bash
# render.sh [larg]: 4 partes em paralelo, cortadas em trocas de plano
w=${1:-1080}; c=(0 13.5 25.5 35.5 49); for i in 0 1 2 3; do CRF=15 node src/shot.js build/p$i.mp4 ${c[i]} ${c[i+1]} $w & done; wait
for i in 0 1 2 3; do echo "file p$i.mp4"; done > build/l.txt; ffmpeg -v error -y -f concat -safe 0 -i build/l.txt -c copy build/mudo.mp4 && ffprobe -v error -show_entries stream=nb_frames,duration,width,height -of csv=p=0 build/mudo.mp4
