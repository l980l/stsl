#!/usr/bin/env bash
# 몬스터 난이도 측정: 격리된 임시 프로젝트에서 덱 묶음별로 동시에 전투를 돌리고 표로 집계한다.
# 게임의 실제 저장 폴더(user://)는 건드리지 않는다. 결과: log/monster-difficulty/<실행 이름>/
#
#   bash tools/run_monster_difficulty.sh --full                          평가 문서 5절과 같은 전체 측정
#   bash tools/run_monster_difficulty.sh --only greek.b1.hydra           한 종만 다시
#   bash tools/run_monster_difficulty.sh --kinds boss --compare <이전 실행 이름 또는 폴더>
#
#   --only <id,...>    조우 id 또는 신화.몬스터(greek.snake)     --list  조우 목록만 출력
#   --kinds <normal,variant,elite,boss>   --myths <greek,...>   --decks <덱 id,...>
#   --hp <100,50>      시작 체력% (기본 100)       --seeds <101,202> (기본 101,202)
#   --full             체력 100% 시드 101,202 전부 + 체력 50% 시드 101 엘리트·보스. --hp/--seeds/--kinds 와 함께 쓰지 않는다
#   MON_NO_ESCORT=1    (환경 변수) 엘리트·보스를 호위 없이 잰다. 호위 전후 비교용이고 조우 id 는 같다
#   MON_DIFFICULTY=2   (환경 변수) 게임의 난이도 단계 1~3 으로 잰다
#   --jobs <n>         동시에 띄울 Godot 수 (기본 3)     --name <실행 이름> (기본 날짜-시각)
set -euo pipefail
repo_path="$(cd "$(dirname "$0")/.." && pwd)"
godot_bin="${GODOT_BIN:-/Applications/Godot_mono.app/Contents/MacOS/Godot}"
time_limit="${MON_TIME_LIMIT:-3600}"  # Godot 하나의 제한 시간(초)
runs_dir="$repo_path/log/monster-difficulty"
kinds="" myths="" only="" decks="" hp="" seeds="" jobs=3 name="" compare="" full=0 list=0

fail() { echo "$1" >&2; exit 2; }
usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d;s/^# \{0,1\}//'; }
while [[ $# -gt 0 ]]; do
  case "$1" in
    --full) full=1; shift; continue ;;
    --list) list=1; shift; continue ;;
    -h|--help) usage; exit 0 ;;
    --kinds|--myths|--only|--decks|--hp|--seeds|--jobs|--name|--compare)
      [[ $# -ge 2 && -n "$2" ]] || fail "$1 뒤에 값이 필요함"
      printf -v "${1#--}" '%s' "$2"; shift 2 ;;
    *) usage >&2; fail "모르는 인자: $1" ;;
  esac
done
[[ "$jobs" =~ ^[1-9][0-9]*$ ]] || fail "--jobs 는 1 이상의 정수"
number_list='^[0-9]+(,[0-9]+)*$'
[[ -z "$hp" || "$hp" =~ $number_list ]] || fail "--hp 는 100,50 같은 정수 목록"
[[ -z "$seeds" || "$seeds" =~ $number_list ]] || fail "--seeds 는 101,202 같은 정수 목록"
[[ "$full" == 0 || -z "$hp$seeds$kinds" ]] || fail "--full 은 --hp/--seeds/--kinds 와 함께 쓸 수 없음"
[[ -n "$name" ]] || name="$(date +%Y%m%d-%H%M%S)"
[[ "$name" =~ ^[A-Za-z0-9._-]+$ && "$name" != .* ]] || fail "--name 은 영문·숫자·._- 만"
if [[ -n "$compare" ]]; then
  [[ -d "$compare" ]] || compare="$runs_dir/$compare"
  [[ -d "$compare" ]] || fail "비교할 실행 폴더가 없음: $compare"
fi

# tools/run_live_balance_checks.sh 와 같은 격리: 임시 프로젝트 + 따로 둔 user:// + 작업 폴더 링크.
make_project() {
  local project directory
  project="$(mktemp -d /tmp/STSL-tutorial-validation-mon-XXXXXX)"
  awk -v name="$(basename "$project")" '
    /^config\/use_custom_user_dir=/ || /^config\/custom_user_dir_name=/ { next }
    { print }
    /^\[application\]$/ {
      print "config/use_custom_user_dir=true"
      print "config/custom_user_dir_name=\"" name "\""
    }
  ' "$repo_path/project.godot" > "$project/project.godot"
  for directory in "$repo_path"/* "$repo_path"/.godot; do
    if [[ -d "$directory" ]]; then ln -s "$directory" "$project/$(basename "$directory")"; fi
  done
  echo "$project"
}

# launch <임시 프로젝트> <로그 파일> : MON_* 환경 변수를 물려받는다. exec 라서 $! 가 곧 Godot 이다.
launch() {
  unset STSL_LEGACY_COMBAT
  exec perl -e 'alarm shift; exec @ARGV or die' "$time_limit" "$godot_bin" --headless --audio-driver Dummy \
    --path "$1" -s res://tests/run_monster_difficulty.gd > "$2" 2>&1
}

export MON_MYTHS="$myths" MON_ONLY="$only" MON_DECKS="$decks" MON_LIST="" MON_SHARD=""
if [[ "$list" == 1 ]]; then
  project="$(make_project)"
  rc=0
  (export MON_LIST=1 MON_KINDS="$kinds"; launch "$project" "$project/list.log") || rc=$?
  grep -E $'\t|^ERROR|SCRIPT ERROR' "$project/list.log" || true
  exit "$rc"
fi

out_dir="$runs_dir/$name"
[[ ! -e "$out_dir" ]] || fail "이미 있는 실행 이름: $out_dir"
mkdir -p "$out_dir"
{
  echo "commit $(git -C "$repo_path" rev-parse HEAD)"
  echo "options full=$full kinds=$kinds myths=$myths only=$only decks=$decks hp=$hp seeds=$seeds jobs=$jobs"
  git -C "$repo_path" status --porcelain
} > "$out_dir/run_info.txt"

pids=()
trap 'for pid in ${pids[@]+"${pids[@]}"}; do kill "$pid" 2>/dev/null || true; done' EXIT
trap 'exit 130' INT TERM
projects=()
for ((i = 0; i < jobs; i++)); do projects+=("$(make_project)"); done

# run_phase <파일 앞 이름> <종류> <체력%> <시드>
run_phase() {
  local i rc failed=0
  pids=()
  for ((i = 0; i < jobs; i++)); do
    (export MON_OUT="$out_dir/$1_$i.jsonl" MON_SHARD="$i/$jobs" MON_KINDS="$2" MON_HP="$3" MON_SEEDS="$4"
     launch "${projects[$i]}" "$out_dir/$1_$i.log") &
    pids+=("$!")
  done
  for ((i = 0; i < jobs; i++)); do
    rc=0; wait "${pids[$i]}" || rc=$?
    # 끝까지 돌았다는 줄이 없으면 결과가 잘린 것이다.
    if [[ "$rc" != 0 ]] || ! grep -q '^MON finished' "$out_dir/$1_$i.log"; then
      failed=1
      echo "실패(rc=$rc): $out_dir/$1_$i.log" >&2
      grep -E 'ERROR' "$out_dir/$1_$i.log" | head -5 >&2 || true
    fi
  done
  pids=()
  [[ "$failed" == 0 ]] || exit 1
}

started=$SECONDS
if [[ "$full" == 1 ]]; then
  run_phase hp100 "" 100 101,202
  # --only 가 일반 조우만 가리키면 체력 50% 로 잴 엘리트·보스가 없다.
  if [[ -z "$only" ]] || grep -qE '"kind":"(elite|boss)"' "$out_dir"/hp100_*.jsonl; then
    run_phase hp50 elite,boss 50 101
  fi
else
  run_phase run "$kinds" "${hp:-100}" "${seeds:-101,202}"
fi
report_args=("$out_dir")
if [[ -n "$compare" ]]; then report_args+=(--compare "$compare"); fi
python3 "$repo_path/tools/monster_difficulty_report.py" "${report_args[@]}" | tee "$out_dir/report.md"
echo "측정 $((SECONDS - started))초 · 결과: $out_dir"
