#!/bin/bash
# 10분 놀이 여러 판: tests/play.sh <고돗> "방식 씨앗" ...
G=$1; shift
printf '%s\n' "$@" | xargs -P 4 -L1 timeout 280 $G --headless --fixed-fps 10 -s tests/play.gd -- 2>&1 | grep -E "평균|ERROR|SCRIPT|없음"
