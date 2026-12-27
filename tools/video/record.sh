#!/usr/bin/env bash
# 영상 장면 하나를 녹화한다: bash tools/video/record.sh <장면> <결과 폴더> [--fast]
# 게임 저장은 임시 폴더로 격리하고, 창은 화면 구석에 2px 만 걸친다. --fast 는 영상 없이 연출만 확인한다.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../.." && pwd)"
name="$1"; out="$2"; mode="${3:-}"
godot="${GODOT_BIN:-/Applications/Godot_mono.app/Contents/MacOS/Godot}"
mkdir -p "$out"
work="$(mktemp -d /private/tmp/STSL-video-XXXXXX)"
trap 'rm -rf "${work:?}"' EXIT
mkdir -p "$work/home" "$work/project"
awk '
  /^config\/use_custom_user_dir=/ || /^config\/custom_user_dir_name=/ { next }
  { print }
  /^\[autoload\]$/ { print "OffscreenWindow=\"*res://tools/offscreen_window.gd\"" }
  /^\[display\]$/ { print "window/size/no_focus=true"; print "window/size/borderless=true" }
  END { print "[editor]"; print "movie_writer/video_quality=0.95"; print "movie_writer/mix_rate=48000" }
' "$repo/project.godot" > "$work/project/project.godot"
for d in "$repo"/* "$repo"/.godot; do [[ -d "$d" ]] && ln -s "$d" "$work/project/$(basename "$d")"; done
args=(--write-movie "$work/$name.avi" --disable-vsync --fixed-fps 60 --resolution 1920x1080)
if [[ "$mode" == "--fast" ]]; then args=(--headless --audio-driver Dummy --fixed-fps 60); fi
front="$(osascript -e 'id of application (path to frontmost application as text)' 2>/dev/null || true)"
code=0
HOME="$work/home" STSL_RENDER_OFFSCREEN=1 "$godot" "${args[@]}" --path "$work/project" -s "res://tools/video/scenes/$name.gd" > "$out/$name.log" 2>&1 &
pid=$!
if [[ "$mode" != "--fast" && -n "$front" ]]; then
  for _ in $(seq 40); do
    kill -0 $pid 2>/dev/null || break
    [[ "$(osascript -e 'tell application "System Events" to get unix id of first process whose frontmost is true' 2>/dev/null)" == "$pid" ]] && osascript -e "tell application id \"$front\" to activate" >/dev/null 2>&1 || true
    sleep 0.1
  done
fi
wait $pid || code=$?
if [[ -f "$work/$name.avi" ]]; then
  ffmpeg -v error -y -i "$work/$name.avi" -c:v libx264 -preset veryfast -crf 12 -pix_fmt yuv420p -c:a pcm_s16le "$out/$name.mov"
fi
echo "$name rc=$code $(grep -c 'SCRIPT ERROR' "$out/$name.log" || true) 스크립트 오류, $(grep '촬영 끝' "$out/$name.log" || echo '끝까지 못 감')"
grep '^문제' "$out/$name.log" | head -8 || true
exit $code
