# hook 공통 함수. 각 hook 스크립트가 source 한다. (macOS 기본 bash 3.2 호환)

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-$(cd "$HOOK_DIR/../.." && pwd)}"
HOOK_LOG_FILE="${HOOK_LOG_FILE:-$PROJECT_ROOT/.claude/logs/hooks.log}"

# stdin JSON에서 키 경로(예: tool_input.file_path)의 문자열 값을 꺼낸다.
# jq가 있으면 jq, 없으면 macOS 기본 plutil을 쓴다. 값이 없으면 빈 문자열.
# HOOK_JSON_PARSER=plutil 로 plutil 경로를 강제할 수 있다(테스트용).
json_get() {
  local json="$1" key="$2"
  if [ "${HOOK_JSON_PARSER:-}" != "plutil" ] && command -v jq >/dev/null 2>&1; then
    printf '%s' "$json" | jq -r --arg k "$key" 'getpath($k | split(".")) // empty | strings' 2>/dev/null
  else
    printf '%s' "$json" | plutil -extract "$key" raw -o - - 2>/dev/null
  fi
}

# 차단·오류 기록. 형식: 시각<TAB>hook<TAB>결과<TAB>대상
hook_log() {
  local hook="$1" result="$2" target="$3"
  mkdir -p "$(dirname "$HOOK_LOG_FILE")" 2>/dev/null || return 0
  printf '%s\t%s\t%s\t%s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$hook" "$result" \
    "$(printf '%s' "$target" | tr '\n\t' '  ')" >>"$HOOK_LOG_FILE" 2>/dev/null || true
}

# 2단계 hook용 상태 저장 위치(카운터·캐시). .claude/logs/ 아래라 커밋되지 않는다.
HOOK_STATE_DIR="${HOOK_STATE_DIR:-$PROJECT_ROOT/.claude/logs/hook-state}"

# 문자열을 따옴표를 포함한 JSON 문자열로 바꾼다. jq가 없으면 awk로 처리한다.
json_escape() {
  if [ "${HOOK_JSON_PARSER:-}" != "plutil" ] && command -v jq >/dev/null 2>&1; then
    printf '%s' "$1" | jq -Rs .
  else
    printf '%s' "$1" | awk '
      BEGIN { printf "\"" }
      {
        if (NR > 1) printf "\\n"
        gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); gsub(/\t/, "\\t"); gsub(/\r/, "\\r")
        printf "%s", $0
      }
      END { printf "\"\n" }'
  fi
}

# 경고(차단 아님): Claude에게 추가 컨텍스트로 전달한다. 호출한 hook은 exit 0으로 끝낸다.
emit_context() {
  local event="$1" text="$2"
  printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":%s}}\n' \
    "$event" "$(json_escape "$text")"
}

# 사용자 화면에 보이는 메시지. 호출한 hook은 exit 0으로 끝낸다.
emit_system_message() {
  printf '{"systemMessage":%s}\n' "$(json_escape "$1")"
}
