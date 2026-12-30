#!/usr/bin/env bash
# 모든 카드(4조각)와 몬스터 행동(4조각), 저절로 나오는 이펙트의 이펙트 자리·시각을 잰다. 창 없이 정해진 빠르기로 돈다.
#   bash tools/run_vfx_audit.sh <결과 폴더> [동시에 돌릴 수] [조각 이름]   → 끝나면 check_vfx_audit.py 가 판정한다
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$(mkdir -p "$1" && cd "$1" && pwd)"
jobs="${2:-4}"
godot="${GODOT_BIN:-/Applications/Godot_mono.app/Contents/MacOS/Godot}"
one() {
  local mode="$1" part="$2" name project
  name="$mode-${part%/*}"
  project="$(mktemp -d /tmp/STSL-vfx-audit-XXXXXX)"
  awk -v name="$(basename "$project")" '
    /^config\/use_custom_user_dir=/ || /^config\/custom_user_dir_name=/ { next }
    { print }
    /^\[application\]$/ { print "config/use_custom_user_dir=true"; print "config/custom_user_dir_name=\"" name "\"" }
  ' "$repo/project.godot" > "$project/project.godot"
  for d in "$repo"/* "$repo"/.godot; do [[ -d "$d" ]] && ln -s "$d" "$project/$(basename "$d")"; done
  rm -f "${out:?}/${name:?}.json"  # 지난 결과로 판정하지 않는다
  STSL_VFX_MODE="$mode" STSL_VFX_PART="$part" STSL_VFX_OUT="$out/$name.json" \
    "$godot" --headless --audio-driver Dummy --fixed-fps 60 --path "$project" -s res://tests/run_vfx_audit.gd > "$out/$name.log" 2>&1 || true
  echo "$name: $(grep -c 'SCRIPT ERROR' "$out/$name.log" || true) errors, $(grep 'VFX audit rows' "$out/$name.log" || echo 'no result')"
}
export -f one; export repo out godot
printf '%s\n' "cards 0/4" "cards 1/4" "cards 2/4" "cards 3/4" "foes 0/4" "foes 1/4" "foes 2/4" "foes 3/4" "events 0/1" | grep -E "${3:-.}" | xargs -P "$jobs" -L 1 bash -c 'one "$0" "$1"'
python3 "$repo/tools/check_vfx_audit.py" "$out"
