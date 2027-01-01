#!/bin/bash
# folha.sh saida.jpg "t1,t2,..." [larg] [colunas]: 4 processos em paralelo
o=$1; IFS=, read -ra T <<< "$2"; w=${3:-360}; c=${4:-6}; d=$(mktemp -d); n=${#T[@]}
for k in 0 1 2 3; do ( for ((i=k;i<n;i+=4)); do l+="${l:+,}${T[i]}"; done; [ -n "$l" ] && KEEP=$d IDX=$k node src/shot.js $d/x$k.jpg "$l" $w ) & done; wait
in=(); for ((i=0;i<n;i++)); do in+=(-i $(printf "$d/%03d.jpg" $i)); done
ffmpeg -v error -y "${in[@]}" -filter_complex "concat=n=$n:v=1,tile=${c}x$(((n+c-1)/c))" -frames:v 1 $o; rm -rf $d
