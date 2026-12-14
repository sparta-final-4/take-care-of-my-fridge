#!/bin/bash
# Stop: 종료 전 컴파일 관문. 변경된 영역만 검사한다.
# 근거: AGENTS.md 완료 조건, BE CLAUDE.md 0장, FE CLAUDE.md 0장
#
#   BE: *.java, *.gradle(.kts), gradle/**, gradlew 변경 → sh ./gradlew compileJava compileTestJava
#       (gradlew가 실행 권한 없이 커밋되어 있어 sh로 실행한다. CI는 chmod +x 후 실행)
#   FE: *.ts, *.tsx, tsconfig*.json, package.json, pnpm-lock.yaml 변경 → pnpm typecheck
#   그 밖의 변경(문서 등)만 있거나 변경이 없으면 건너뛴다.
#   마지막으로 성공했을 때와 변경 내용이 같은 영역도 다시 돌리지 않는다.
#
# 전달 방식
#   통과·건너뜀: exit 0, 출력 없음
#   실패: exit 2 + stderr(오류 요약) → 종료가 취소되고 Claude가 받아 고친다
#   사람에게 넘김: exit 0 + stdout JSON systemMessage(사용자 화면) → 종료 허용
#     - 같은 오류 서명으로 3회 연속 실패했을 때
#     - 서명과 상관없이 이 세션에서 연속 차단이 5회가 될 때
#     넘기면 카운터를 초기화한다. 성공하면 카운터를 지운다.
#   도구 없음(gradlew·pnpm·node_modules): 막지 않고 systemMessage로 "미실행"을 알린다.
#
# 테스트용 환경변수: GATE_BE_CMD, GATE_FE_CMD(검사 명령 대체), HOOK_STATE_DIR(상태 위치)

source "$(dirname "$0")/lib/common.sh"

SAME_LIMIT=3
TOTAL_LIMIT=5
BE=take-care-of-my-fridge-be
FE=take-care-of-my-fridge-fe

input="$(cat)"
session="$(json_get "$input" session_id | tr -cd 'A-Za-z0-9_-')"
state_dir="$HOOK_STATE_DIR/gate-compile"
state="$state_dir/session-${session:-default}"

g() { git -C "$PROJECT_ROOT" -c core.quotePath=false "$@" 2>/dev/null; }
g rev-parse --is-inside-work-tree >/dev/null || exit 0

# 변경 파일 목록(rename은 양쪽 경로 모두)
changed="$(g status --porcelain --untracked-files=all | cut -c4- |
  awk '{ n = split($0, p, " -> "); for (i = 1; i <= n; i++) { s = p[i]; gsub(/^"|"$/, "", s); print s } }')"

be_files=""
fe_files=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  case "$f" in
    "$FE"/node_modules/*) ;;
    "$BE"/*.java | "$BE"/*.gradle | "$BE"/*.gradle.kts | "$BE"/gradle/* | "$BE"/gradlew)
      be_files="$be_files$f
" ;;
    "$FE"/*.ts | "$FE"/*.tsx | "$FE"/tsconfig*.json | "$FE"/package.json | "$FE"/pnpm-lock.yaml)
      fe_files="$fe_files$f
" ;;
  esac
done <<EOF
$changed
EOF

# 변경 내용 지문: 경로 + 현재 내용 해시(삭제면 deleted)
fingerprint() {
  printf '%s' "$1" | while IFS= read -r f; do
    [ -z "$f" ] && continue
    if [ -e "$PROJECT_ROOT/$f" ]; then
      echo "$f $(g hash-object -- "$f")"
    else
      echo "$f deleted"
    fi
  done | shasum | cut -c1-40
}

mkdir -p "$state_dir" 2>/dev/null

failed_areas=""
summary=""
sig_src=""
not_run=""
ran_ok=""

check_area() { # area dir files default_cmd override_cmd
  local area="$1" dir="$2" files="$3" default_cmd="$4" override="$5"
  local fp ok_file out rc cmd errs
  [ -z "$files" ] && return 0
  fp="$(fingerprint "$files")"
  ok_file="$state_dir/last-ok-$area"
  [ -f "$ok_file" ] && [ "$(cat "$ok_file")" = "$fp" ] && return 0

  if [ -n "$override" ]; then
    cmd="$override"
  else
    cmd="$default_cmd"
    case "$area" in
      BE) [ -f "$PROJECT_ROOT/$dir/gradlew" ] || { not_run="$not_run- BE: gradlew 없음
"; return 0; } ;;
      FE)
        command -v pnpm >/dev/null 2>&1 || { not_run="$not_run- FE: pnpm 없음
"; return 0; }
        [ -d "$PROJECT_ROOT/$dir/node_modules" ] || { not_run="$not_run- FE: node_modules 없음(pnpm install --frozen-lockfile 필요)
"; return 0; }
        ;;
    esac
  fi

  out="$(cd "$PROJECT_ROOT/$dir" && bash -c "$cmd" 2>&1)"
  rc=$?
  if [ "$rc" -eq 0 ]; then
    printf '%s\n' "$fp" >"$ok_file"
    ran_ok="$ran_ok $area"
    return 0
  fi

  rm -f "$ok_file"
  out="$(printf '%s\n' "$out" | sed "s|$PROJECT_ROOT/||g")"
  # Gradle은 같은 오류를 두 번(들여쓰기만 다르게) 출력하므로 앞 공백을 떼고 중복을 지운다.
  errs="$(printf '%s\n' "$out" | grep -E 'error:|error TS[0-9]+|^e: ' |
    sed 's/^[[:space:]]*//' | awk '!seen[$0]++')"
  [ -z "$errs" ] && errs="$(printf '%s\n' "$out" | sed '/^[[:space:]]*$/d' | tail -n 40)"
  failed_areas="$failed_areas $area"
  sig_src="$sig_src[$area]
$errs
"
  summary="$summary
### $area 실패: cd $dir && $default_cmd
$(printf '%s\n' "$errs" | head -n 40)"
  local n
  n="$(printf '%s\n' "$errs" | wc -l | tr -d ' ')"
  [ "$n" -gt 40 ] && summary="$summary
... 외 $((n - 40))줄"
  return 1
}

check_area BE "$BE" "$be_files" "sh ./gradlew compileJava compileTestJava -q --console=plain" "${GATE_BE_CMD:-}"
check_area FE "$FE" "$fe_files" "pnpm typecheck" "${GATE_FE_CMD:-}"

if [ -z "$failed_areas" ]; then
  rm -f "$state"
  [ -n "$ran_ok" ] && hook_log gate-compile "pass:${ran_ok# }" "${session:-default}"
  if [ -n "$not_run" ]; then
    hook_log gate-compile not-run "$(printf '%s' "$not_run" | tr '\n' ' ')"
    emit_system_message "[gate-compile] 컴파일 관문 미실행 (종료는 허용):
${not_run}실행 환경을 갖춘 뒤 직접 확인해 주세요."
  fi
  exit 0
fi

sig="$(printf '%s' "$sig_src" | shasum | cut -c1-40)"
prev_sig=""
same=0
total=0
if [ -f "$state" ]; then
  prev_sig="$(sed -n 's/^sig=//p' "$state")"
  same="$(sed -n 's/^same=//p' "$state")"
  total="$(sed -n 's/^total=//p' "$state")"
fi
if [ "$sig" = "$prev_sig" ]; then same=$((${same:-0} + 1)); else same=1; fi
total=$((${total:-0} + 1))

areas="${failed_areas# }"
if [ "$same" -ge "$SAME_LIMIT" ] || [ "$total" -ge "$TOTAL_LIMIT" ]; then
  rm -f "$state"
  if [ "$same" -ge "$SAME_LIMIT" ]; then
    reason="같은 컴파일 오류가 ${SAME_LIMIT}회 연속 반복"
  else
    reason="컴파일 관문 연속 차단이 ${TOTAL_LIMIT}회"
  fi
  hook_log gate-compile "handoff:$areas:same=$same:total=$total" "${session:-default}"
  emit_system_message "[gate-compile] ${reason}되어 자동 재시도를 멈추고 사람에게 넘깁니다. ($areas 컴파일 실패, 종료는 허용)
$(printf '%s\n' "$summary" | sed '/^$/d' | head -n 20)"
  exit 0
fi

printf 'sig=%s\nsame=%s\ntotal=%s\n' "$sig" "$same" "$total" >"$state"
hook_log gate-compile "blocked:$areas:same=$same:total=$total" "${session:-default}"
{
  echo "[gate-compile] 차단: 컴파일이 실패해 아직 종료할 수 없습니다. 오류를 고친 뒤 마무리하세요."
  echo "(같은 오류 ${same}/${SAME_LIMIT}회, 연속 차단 ${total}/${TOTAL_LIMIT}회. 한도에 닿으면 사람에게 넘깁니다.)"
  [ -n "$not_run" ] && printf '미실행:\n%s' "$not_run"
  printf '%s\n' "$summary"
} >&2
exit 2
