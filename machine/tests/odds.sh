#!/bin/bash
# 배치 여러 개를 한 번에 잰다: tests/odds.sh <고돗> <동전 수> <씨앗> 배치...
G=$1; N=$2; S=$3; shift 3
printf '%s\n' "$@" | xargs -P 4 -I{} timeout 170 $G --headless --fixed-fps 10 -s tests/odds.gd -- {} $S $N 2>&1 | grep -E "평균|ERROR|SCRIPT|not"
