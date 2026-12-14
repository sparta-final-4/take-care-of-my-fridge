#!/bin/bash
# PostToolUse (Edit, MultiEdit, Write): 수정한 FE 파일에 prettier를 적용하고 eslint 결과를 알린다.
# 근거: FE CLAUDE.md 0장(완료 전 lint·format:check 통과)
#
# 대상: take-care-of-my-fridge-fe/ 아래 .ts, .tsx, .scss (node_modules 제외)
#   - prettier --write: .prettierignore에 있는 파일은 건드리지 않는다.
#   - eslint: .ts, .tsx만. 자동 수정(--fix)은 하지 않고 결과만 알린다.
# 매 편집마다 돌기 때문에 pnpm exec를 거치지 않고 node_modules/.bin을 직접 실행한다.
#
# 전달 방식: 알릴 내용이 있으면 exit 0 + stdout JSON(additionalContext). 차단하지 않는다.

source "$(dirname "$0")/lib/common.sh"

input="$(cat)"
path="$(json_get "$input" tool_input.file_path)"
if [ -z "$path" ]; then
  [ -z "$(json_get "$input" tool_name)" ] && hook_log format-fe parse-error "입력 JSON을 읽지 못함"
  exit 0
fi

FE_DIR="$PROJECT_ROOT/take-care-of-my-fridge-fe"
case "$path" in
  /*) ;;
  *) path="$PROJECT_ROOT/$path" ;;
esac
case "$path" in
  "$FE_DIR"/node_modules/*) exit 0 ;;
  "$FE_DIR"/*) ;;
  *) exit 0 ;;
esac
case "$path" in
  *.ts | *.tsx | *.scss) ;;
  *) exit 0 ;;
esac
[ -f "$path" ] || exit 0

display="${path#"$PROJECT_ROOT"/}"
bin="$FE_DIR/node_modules/.bin"

if [ ! -x "$bin/prettier" ] || [ ! -x "$bin/eslint" ]; then
  # 같은 세션에서는 한 번만 알린다.
  session="$(json_get "$input" session_id | tr -cd 'A-Za-z0-9_-')"
  flag="$HOOK_STATE_DIR/format-fe-missing-${session:-default}"
  [ -f "$flag" ] && exit 0
  mkdir -p "$HOOK_STATE_DIR" 2>/dev/null && touch "$flag" 2>/dev/null
  hook_log format-fe not-run "node_modules 없음"
  emit_context PostToolUse "[format-fe] 미실행: take-care-of-my-fridge-fe/node_modules가 없어 prettier·eslint를 돌리지 못했습니다. 'cd take-care-of-my-fridge-fe && pnpm install --frozen-lockfile' 후 다시 확인하세요."
  exit 0
fi

msg=""
before="$(shasum "$path" 2>/dev/null)"
p_out="$(cd "$FE_DIR" && "$bin/prettier" --write --ignore-unknown --log-level warn "$path" 2>&1)"
p_rc=$?
if [ "$p_rc" -ne 0 ]; then
  hook_log format-fe prettier-error "$display"
  msg="- prettier 실패(문법 오류일 수 있음):
$(printf '%s\n' "$p_out" | head -n 20)"
elif [ "$before" != "$(shasum "$path" 2>/dev/null)" ]; then
  hook_log format-fe formatted "$display"
  msg="- prettier가 $display 의 포맷을 고쳤습니다. 이 파일을 다시 편집하기 전에 다시 읽으세요."
fi

case "$path" in
  *.ts | *.tsx)
    e_out="$(cd "$FE_DIR" && "$bin/eslint" --no-warn-ignored "$path" 2>&1)"
    e_rc=$?
    if [ "$e_rc" -ne 0 ] || [ -n "$(printf '%s' "$e_out" | tr -d '[:space:]')" ]; then
      hook_log format-fe "eslint:rc=$e_rc" "$display"
      e_out="$(printf '%s\n' "$e_out" | sed "s|$FE_DIR/||" | sed '/^[[:space:]]*$/d')"
      msg="${msg:+$msg
}- eslint 결과(자동 수정 안 함, 해당하면 직접 고치세요):
$(printf '%s\n' "$e_out" | head -n 30)"
    fi
    ;;
esac

[ -z "$msg" ] && exit 0
emit_context PostToolUse "[format-fe] (차단 아님)
$msg"
exit 0
