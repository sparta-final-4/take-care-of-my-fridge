#!/bin/bash
# SessionStart: 현재 브랜치, 커밋 전 변경 파일, 최근 worklog 경로를 컨텍스트로 주입한다.
# 근거: AGENTS.md "시작 전" 절차. 어떤 경우에도 세션 시작을 막지 않는다(항상 exit 0).

source "$(dirname "$0")/lib/common.sh"
cat >/dev/null 2>&1 # stdin(JSON) 소비. 내용은 쓰지 않는다.

g() { git -C "$PROJECT_ROOT" "$@" 2>/dev/null; }

if ! g rev-parse --is-inside-work-tree >/dev/null; then
  exit 0
fi

MAX_FILES=30
branch="$(g branch --show-current)"
[ -z "$branch" ] && branch="(detached HEAD $(g rev-parse --short HEAD))"

echo "## 세션 시작 컨텍스트 (session-context hook)"
echo "- 현재 브랜치: $branch"

status="$(g status --porcelain)"
if [ -z "$status" ]; then
  echo "- 커밋 전 변경 파일: 없음"
else
  total="$(printf '%s\n' "$status" | wc -l | tr -d ' ')"
  echo "- 커밋 전 변경 파일 (${total}개, git status --porcelain):"
  printf '%s\n' "$status" | head -n "$MAX_FILES" | sed 's/^/    /'
  if [ "$total" -gt "$MAX_FILES" ]; then
    echo "    ... 외 $((total - MAX_FILES))개"
  fi
fi

pending="$(g status --porcelain -- docs/worklogs | awk '{print $NF}' | grep -v '_template.md$')"
recent="$(g log -n 30 --name-only --format= -- docs/worklogs \
  | awk 'NF && !seen[$0]++' | grep -v '_template.md$' \
  | while IFS= read -r f; do [ -f "$PROJECT_ROOT/$f" ] && echo "$f"; done | head -n 3)"

echo "- 최근 worklog:"
if [ -n "$pending" ]; then
  printf '%s\n' "$pending" | sed 's/^/    (작성 중) /'
fi
if [ -n "$recent" ]; then
  printf '%s\n' "$recent" | sed 's/^/    (최근 커밋) /'
fi
if [ -z "$pending$recent" ]; then
  echo "    없음"
fi

exit 0
