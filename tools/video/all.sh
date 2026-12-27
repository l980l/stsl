#!/usr/bin/env bash
# 여러 장면을 동시에 돌린다: bash tools/video/all.sh <동시 개수> <결과 폴더> [--fast] 장면…
here="$(cd "$(dirname "$0")" && pwd)"; n="$1"; out="$2"; shift 2
mode=""; if [[ "${1:-}" == "--fast" ]]; then mode="--fast"; shift; fi
printf '%s\n' "$@" | xargs -P "$n" -I{} bash "$here/record.sh" {} "$out" $mode
exit 0
