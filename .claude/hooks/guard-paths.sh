#!/bin/bash
# PreToolUse (Read, Edit, MultiEdit, Write, NotebookEdit): 보호 경로 접근을 차단한다.
# 근거: FE CLAUDE.md 8.1 (generated/·openapi/ 수동 수정 금지), 비밀값 보호.
#
# 편집 차단: fe/src/common/api/generated/**, fe/openapi/**, .env·.env.* (단 .env.example 허용)
# 읽기 차단: .env·.env.* (단 git에 커밋된 .env.example·.env.production 허용)
# 차단 시 exit 2 + stderr 메시지를 Claude에게 돌려준다. 그 밖에는 exit 0.

source "$(dirname "$0")/lib/common.sh"

input="$(cat)"
tool="$(json_get "$input" tool_name)"
path="$(json_get "$input" tool_input.file_path)"
[ -z "$path" ] && path="$(json_get "$input" tool_input.notebook_path)"

if [ -z "$path" ]; then
  [ -z "$tool" ] && hook_log guard-paths parse-error "입력 JSON을 읽지 못함"
  exit 0
fi

name="${path##*/}"
FE='take-care-of-my-fridge-fe'

block() {
  hook_log guard-paths "blocked:$tool" "$path"
  echo "[guard-paths] 차단: $path" >&2
  echo "$1" >&2
  exit 2
}

is_env=false
case "$name" in
  .env | .env.*) is_env=true ;;
esac

if [ "$tool" = "Read" ]; then
  if $is_env; then
    case "$name" in
      .env.example | .env.production) ;;
      *) block "로컬 비밀값이 담긴 env 파일은 읽지 않습니다. 필요한 변수 이름은 .env.example을 참고하고, 값은 사용자에게 요청하세요." ;;
    esac
  fi
  exit 0
fi

case "$path" in
  */$FE/src/common/api/generated/* | $FE/src/common/api/generated/*)
    block "generated/는 OpenAPI 생성 결과라 손으로 고치지 않습니다(FE CLAUDE.md 8.1). 백엔드를 실행한 뒤 take-care-of-my-fridge-fe에서 'pnpm oag:generate'로 다시 생성하고, 결과는 openapi/와 함께 커밋합니다. 쓸 API가 없거나 백엔드와 다르면 사용자에게 알리세요." ;;
  */$FE/openapi/* | $FE/openapi/*)
    block "openapi/는 'pnpm oag:generate'가 갱신하는 명세 스냅샷이라 손으로 고치지 않습니다(FE CLAUDE.md 8.1). 백엔드를 실행한 뒤 take-care-of-my-fridge-fe에서 'pnpm oag:generate'를 실행하세요." ;;
esac

if $is_env && [ "$name" != ".env.example" ]; then
  block "env 파일($name)은 편집하지 않습니다. 새 변수는 .env.example에 이름과 설명만 추가하고, 실제 값 변경은 사용자에게 요청하세요."
fi

exit 0
