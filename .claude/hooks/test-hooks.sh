#!/bin/bash
# hook 단위 테스트. Claude 없이 hook에 JSON을 직접 넣어 종료 코드를 확인한다.
#   exit 2 = 차단(BLOCK), exit 0 = 통과(ALLOW)
# 실행: bash .claude/hooks/test-hooks.sh
# 모든 케이스를 jq 경로와 plutil 경로(jq 없는 환경)로 각각 한 번씩 돌린다.
# 테스트 중 차단 로그는 임시 파일에 쓰고, 실제 .claude/logs/hooks.log는 건드리지 않는다.

HOOK_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HOOK_DIR/../.." && pwd)"
FE="$ROOT/take-care-of-my-fridge-fe"
BE="$ROOT/take-care-of-my-fridge-be"
export CLAUDE_PROJECT_DIR="$ROOT"
export HOOK_LOG_FILE="$(mktemp -t hook-test-log)"
trap 'rm -f "$HOOK_LOG_FILE"' EXIT

pass=0
fail=0

json_str() { # JSON 문자열 이스케이프
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

run_case() { # parser hook expected tool field value 설명
  local parser="$1" hook="$2" expected="$3" tool="$4" field="$5" value="$6" desc="$7"
  local input rc result
  input="{\"tool_name\":\"$tool\",\"tool_input\":{\"$field\":\"$(json_str "$value")\"}}"
  printf '%s' "$input" | HOOK_JSON_PARSER="$parser" bash "$HOOK_DIR/$hook" >/dev/null 2>&1
  rc=$?
  local want=0
  [ "$expected" = BLOCK ] && want=2
  if [ "$rc" -eq "$want" ]; then
    result=PASS
    pass=$((pass + 1))
  else
    result=FAIL
    fail=$((fail + 1))
  fi
  printf '%-4s  %-6s  %-14s  %-5s  exit=%-3s %s\n' "$result" "$parser" "${hook%.sh}" "$expected" "$rc" "$desc"
}

paths() {
  local p="$1"
  run_case "$p" guard-paths.sh BLOCK Edit         file_path     "$FE/src/common/api/generated/apis/X.ts" "Edit generated/apis/X.ts"
  run_case "$p" guard-paths.sh BLOCK Write        file_path     "$FE/src/common/api/generated/models/Y.ts" "Write generated/models/Y.ts"
  run_case "$p" guard-paths.sh BLOCK MultiEdit    file_path     "$FE/openapi/api-docs.json" "MultiEdit openapi/api-docs.json"
  run_case "$p" guard-paths.sh BLOCK Edit         file_path     "$FE/.env.production" "Edit .env.production"
  run_case "$p" guard-paths.sh BLOCK Write        file_path     "$FE/.env" "Write fe/.env"
  run_case "$p" guard-paths.sh BLOCK Edit         file_path     "$BE/.env.local" "Edit be/.env.local"
  run_case "$p" guard-paths.sh BLOCK NotebookEdit notebook_path "$ROOT/forecast_model/.env" "NotebookEdit forecast_model/.env"
  run_case "$p" guard-paths.sh ALLOW Edit         file_path     "$FE/.env.example" "Edit .env.example"
  run_case "$p" guard-paths.sh ALLOW Edit         file_path     "$FE/src/common/api/clients.ts" "Edit clients.ts"
  run_case "$p" guard-paths.sh ALLOW Write        file_path     "$FE/src/common/api/generatedHelper.ts" "Write generatedHelper.ts (비슷한 이름)"
  run_case "$p" guard-paths.sh ALLOW Edit         file_path     "$ROOT/docs/openapi-notes.md" "Edit docs/openapi-notes.md"
  run_case "$p" guard-paths.sh ALLOW Edit         file_path     "$BE/src/main/resources/application-env.yml" "Edit application-env.yml"
  run_case "$p" guard-paths.sh BLOCK Read         file_path     "$FE/.env" "Read fe/.env"
  run_case "$p" guard-paths.sh BLOCK Read         file_path     "$FE/.env.local" "Read .env.local"
  run_case "$p" guard-paths.sh BLOCK Read         file_path     "$FE/.env.production.local" "Read .env.production.local"
  run_case "$p" guard-paths.sh BLOCK Read         file_path     "$BE/.env.development" "Read .env.development"
  run_case "$p" guard-paths.sh ALLOW Read         file_path     "$FE/.env.example" "Read .env.example"
  run_case "$p" guard-paths.sh ALLOW Read         file_path     "$FE/.env.production" "Read .env.production"
  run_case "$p" guard-paths.sh ALLOW Read         file_path     "$FE/src/common/api/generated/apis/X.ts" "Read generated/ (읽기는 허용)"
}

commands() {
  local p="$1" c
  for c in 'npm install' 'npm i -D vite' 'npm run dev' 'yarn add lodash' 'npx tsc --noEmit' \
    'cd take-care-of-my-fridge-fe && npx eslint .' 'FOO=1 yarn add x' 'git status; npm run dev' \
    'sudo npm i -g pnpm' '/usr/local/bin/npm ci' 'ls | npx prettier --check' 'echo "$(npm -v)"' \
    '(cd fe && yarn)' 'pnpm build || npm run build'; do
    run_case "$p" guard-commands.sh BLOCK Bash command "$c" "$c"
  done
  for c in 'pnpm install' 'pnpm add npm-run-all' 'pnpm exec tsc' 'pnpm dlx create-vite' \
    'grep -r npm src' 'echo "npx"' "echo 'npm i; yarn'" 'git commit -m "npm 대신 pnpm 사용"' \
    'cat package.json | grep yarn' 'ls node_modules/.bin/npx-thing' './gradlew compileJava'; do
    run_case "$p" guard-commands.sh ALLOW Bash command "$c" "$c"
  done
  # env 파일 읽기 (허용: .env.example, .env.production)
  for c in 'cat take-care-of-my-fridge-fe/.env' 'grep KEY .env.local' 'head -n 3 take-care-of-my-fridge-be/.env' \
    'tail .env.development' 'less .env' 'more .env.local' 'sed -n 1p .env.test' 'awk 1 .env.production.local' \
    'cd take-care-of-my-fridge-fe && cat .env' 'grep "^KEY" ".env.local"' 'cat .env*' \
    'while read l; do :; done < .env' 'git status; grep -n API .env | head -1'; do
    run_case "$p" guard-commands.sh BLOCK Bash command "$c" "$c"
  done
  for c in 'cat take-care-of-my-fridge-fe/.env.example' 'grep VITE take-care-of-my-fridge-fe/.env.production' \
    'head .env.example' 'grep -rn "\.env" src' 'ls -a .env' 'git diff .env.example' 'echo ".env 파일 확인"'; do
    run_case "$p" guard-commands.sh ALLOW Bash command "$c" "$c"
  done
}

printf '%-4s  %-6s  %-14s  %-5s  %-8s %s\n' 결과 파서 hook 기대 종료코드 케이스
for parser in jq plutil; do
  if [ "$parser" = jq ] && ! command -v jq >/dev/null 2>&1; then
    echo "SKIP  jq 없음: jq 경로 테스트를 건너뜀"
    continue
  fi
  paths "$parser"
  commands "$parser"
done

# SessionStart: 항상 exit 0, 브랜치 정보 출력
out="$(printf '{"hook_event_name":"SessionStart","source":"startup"}' | bash "$HOOK_DIR/session-context.sh" 2>&1)"
rc=$?
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '현재 브랜치'; then
  printf 'PASS  -       session-context  -      exit=%-3s 브랜치·변경 파일·worklog 출력\n' "$rc"
  pass=$((pass + 1))
else
  printf 'FAIL  -       session-context  -      exit=%-3s 출력: %s\n' "$rc" "$out"
  fail=$((fail + 1))
fi

# 차단 로그가 남는지
if grep -q 'guard-paths' "$HOOK_LOG_FILE" && grep -q 'guard-commands' "$HOOK_LOG_FILE"; then
  echo "PASS  -       hook log         -      차단 기록이 로그에 남음"
  pass=$((pass + 1))
else
  echo "FAIL  -       hook log         -      차단 기록이 로그에 없음"
  fail=$((fail + 1))
fi

echo
echo "합계: PASS $pass / FAIL $fail"
[ "$fail" -eq 0 ]
