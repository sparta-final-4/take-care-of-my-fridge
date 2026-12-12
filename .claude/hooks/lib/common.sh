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
