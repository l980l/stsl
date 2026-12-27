#!/usr/bin/env bash
# 녹화가 얼어붙은 곳을 찾는다: bash tools/video/freeze.sh <폴더>
# 전투는 늘 움직이므로 0.7초 넘게 멈추면 다시 찍는다(제목 카드 약 3초는 정상). 메뉴는 원래 멈춰 있을 수 있어 두 번 찍어 비교한다.
cd "$1"
for f in *.mov; do echo "$f"; done | xargs -P 4 -I{} sh -c 'printf "%s %s\n" {} "$(ffmpeg -hide_banner -nostats -i {} -vf "scale=480:-1,freezedetect=n=0.0001:d=0.7" -an -f null - 2>&1 | sed -n "s/.*freeze_start: \([0-9.]*\)/\1/p;s/.*freeze_duration: \([0-9.]*\)/+\1/p" | tr "\n" " ")"' | sort
