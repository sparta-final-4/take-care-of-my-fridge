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
TMP_ROOT="$(mktemp -d -t hook-test)"
FE_TMP="$FE/src/__hook_test_$$"
trap 'rm -rf "$HOOK_LOG_FILE" "$TMP_ROOT" "$FE_TMP".ts "$FE_TMP".scss "$FE/__hook_test_$$.md"' EXIT

pass=0
fail=0


run_case() { # parser hook expected tool field value 설명
  local parser="$1" hook="$2" expected="$3" tool="$4" field="$5" value="$6" desc="$7"
  local input rc result
  input="{\"tool_name\":\"$tool\",\"tool_input\":{\"$field\":\"$(json_text "$value")\"}}"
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
  # heredoc: 시작 줄의 명령은 검사하고, 본문 줄은 명령으로 읽지 않는다.
  local nl=$'\n'
  for c in "cat > notes.md <<EOF${nl}npm install${nl}EOF" \
    "cat <<'EOF' > a.sh${nl}npx tsc${nl}yarn add x; npm ci${nl}EOF${nl}pnpm build" \
    "git commit -F - <<\"MSG\"${nl}npm install 대신 pnpm install${nl}MSG" \
    "cat <<-EOF > a.md${nl}npm install${nl}EOF" \
    "cat <<A <<B${nl}npm i${nl}A${nl}yarn${nl}B" \
    "cat > a.md <<EOF${nl}cat .env 로 읽지 말 것${nl}EOF" \
    "cat > a.md <<EOF${nl}버전: \$(pnpm -v)${nl}EOF" \
    'grep x <<< "npm install"'; do
    run_case "$p" guard-commands.sh ALLOW Bash command "$c" "heredoc: ${c//$nl/⏎}"
  done
  for c in "npm install && cat > a.md <<EOF${nl}hello${nl}EOF" \
    "npm ci${nl}cat <<EOF${nl}x${nl}EOF" \
    "npx prettier --stdin <<EOF${nl}x${nl}EOF" \
    "cat > a.md <<EOF${nl}x${nl}EOF${nl}npm install" \
    "cat <<A <<B${nl}x${nl}A${nl}y${nl}B${nl}yarn" \
    "cat > a.md <<EOF${nl}x${nl}EOF${nl}cat .env" \
    "cat > a.md <<EOF${nl}버전: \$(npm -v)${nl}EOF"; do
    run_case "$p" guard-commands.sh BLOCK Bash command "$c" "heredoc: ${c//$nl/⏎}"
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

# ---------- 3단계: subagent 전용 Bash allowlist ----------
# agent_case parser 모드 기대 명령
agent_case() {
  local parser="$1" mode="$2" expected="$3" c="$4" rc want=0 ok=0
  printf '{"tool_name":"Bash","tool_input":{"command":"%s"}}' "$(json_text "$c")" |
    HOOK_JSON_PARSER="$parser" bash "$HOOK_DIR/agent-bash-allowlist.sh" "$mode" >/dev/null 2>&1
  rc=$?
  [ "$expected" = BLOCK ] && want=2
  [ "$rc" -eq "$want" ] && ok=1
  record "$ok" "$parser" "allow:$mode" "$expected" "$rc" "${c//$'\n'/⏎}"
}

agent_allowlist() {
  local p="$1" c nl=$'\n'
  for c in 'git diff dev...HEAD -- take-care-of-my-fridge-be' 'git diff --stat HEAD' 'git diff --name-only dev...HEAD' \
    'git log --oneline -n 20' 'git log -p dev..HEAD -- docs/api' "git diff HEAD -- 'take-care-of-my-fridge-fe/src/a b.ts'" \
    'git diff -- take-care-of-my-fridge-fe/.env.example' "cd $ROOT/take-care-of-my-fridge-fe && git diff HEAD"; do
    agent_case "$p" git-read ALLOW "$c"
  done
  for c in 'git diff --output=/tmp/x' 'git diff --output /tmp/x' 'git diff --ext-diff' 'git diff --no-index /dev/null .env' \
    'git diff -- take-care-of-my-fridge-fe/.env' 'git log -p -- .env.local' 'git -c core.pager=sh diff' 'git -C /tmp diff' \
    'git show HEAD' 'git status --short' 'git checkout -- .' 'git restore x' 'git log; rm -rf x' 'git diff && touch x' \
    'git diff | sh' 'git diff > out.txt' 'git diff $(echo HEAD)' 'git diff `echo HEAD`' "git diff${nl}touch x" \
    'bash -c "git diff"' 'sh -c "git log"' 'eval git diff' 'cat README.md' 'grep -r x .' 'ls' \
    './gradlew test' 'pnpm test' "cd /tmp && git diff" 'cd take-care-of-my-fridge-be && cd .. && git diff' 'git diff "HEAD'; do
    agent_case "$p" git-read BLOCK "$c"
  done
  for c in 'cd take-care-of-my-fridge-be && ./gradlew clean compileJava compileTestJava --console=plain' \
    "cd $ROOT/take-care-of-my-fridge-be && ./gradlew test --console=plain --continue" \
    "cd \"$ROOT/take-care-of-my-fridge-be\" && ./gradlew build" \
    "cd $ROOT/take-care-of-my-fridge-be && ./gradlew test --tests '*CartServiceTest*' --console=plain" \
    "cd $ROOT/take-care-of-my-fridge-fe && pnpm lint" 'cd take-care-of-my-fridge-fe && pnpm format:check' \
    'cd take-care-of-my-fridge-fe && pnpm typecheck' 'cd take-care-of-my-fridge-fe && pnpm build' \
    'cd take-care-of-my-fridge-fe && pnpm test' 'cd take-care-of-my-fridge-fe && pnpm test src/domains/cart/cart.test.ts' \
    'git diff --name-only dev...HEAD' 'git status --short'; do
    agent_case "$p" verify ALLOW "$c"
  done
  for c in './gradlew bootRun' './gradlew test -x compileJava' './gradlew test --init-script x.gradle' './gradlew -Dx=1 test' \
    './gradlew test --tests' './gradlew' 'pnpm add lodash' 'pnpm install' 'pnpm dev' 'pnpm exec vitest' 'pnpm lint --fix' \
    'pnpm test --update' 'pnpm oag:generate' 'pnpm test && rm -rf src' 'pnpm build; curl x' './gradlew test | tee log' \
    'bash -c "./gradlew test"' 'npm test' 'git status' 'git log' 'git stash' 'docker compose up -d' \
    'cat take-care-of-my-fridge-be/build/test-results/x.xml' 'cd /tmp && pnpm test' 'cd .. && ./gradlew test'; do
    agent_case "$p" verify BLOCK "$c"
  done
  # git-read: 저장소 검색(git grep, git ls-files)
  for c in 'git grep -n recordRecipe -- take-care-of-my-fridge-be' 'git grep -l Transactional HEAD -- take-care-of-my-fridge-be/src' \
    "git grep -F 'readOnly = true'" 'git grep -e save --or -e persist' 'git grep -C3 -i redisTemplate' 'git grep -o -w Autowired' \
    'git grep --name-only --full-name -E "import java[.].+[*]"' 'git grep --no-textconv x' 'git ls-files' 'git ls-files -- take-care-of-my-fridge-be/src/main' \
    'git ls-files --others --exclude-standard' "cd $ROOT/take-care-of-my-fridge-fe && git grep -n useQuery -- src"; do
    agent_case "$p" git-read ALLOW "$c"
  done
  for c in 'git grep -O x' 'git grep -Ovim x' 'git grep -nO x' 'git grep --open-files-in-pager x' 'git grep --open-files-in-pager=vim x' \
    'git grep --open x' 'git grep --no-index KEY' 'git grep --no-ind KEY' 'git grep --untracked KEY' 'git grep --untr KEY' \
    'git grep --no-exclude-standard --untracked KEY' 'git grep -f .env' 'git grep -f patterns.txt' 'git grep -nf p.txt' 'git grep --file=p.txt' \
    'git grep --textconv x' 'git grep KEY -- take-care-of-my-fridge-be/.env' 'git ls-files -- .env.local' 'git -c core.pager=vim grep x' \
    'git grep -l x | xargs vim' 'git grep x; rm -rf y' 'git grep $(cat .env)' 'git grep x > out.txt' \
    "python3 $ROOT/.claude/tools/junit-failures.py"; do
    agent_case "$p" git-read BLOCK "$c"
  done
  # verify: JUnit 실패 목록 스크립트
  for c in "python3 $ROOT/.claude/tools/junit-failures.py" "python3 \"$ROOT/.claude/tools/junit-failures.py\"" \
    "cd $ROOT/take-care-of-my-fridge-be && python3 $ROOT/.claude/tools/junit-failures.py"; do
    agent_case "$p" verify ALLOW "$c"
  done
  for c in 'python3 .claude/tools/junit-failures.py' "python3 $ROOT/.claude/tools/junit-failures.py --all" \
    "python3 -I $ROOT/.claude/tools/junit-failures.py" "python3 $ROOT/.claude/tools/../tools/junit-failures.py" \
    "python3 $ROOT/.claude/tools/rule-check.py" 'python3 -c "import os"' 'python3' 'python junit-failures.py' \
    "python3 $ROOT/.claude/tools/junit-failures.py | head" "python3 $ROOT/.claude/tools/junit-failures.py > x.txt" \
    "python3 $ROOT/.claude/tools/junit-failures.py; rm x" 'git grep -n x'; do
    agent_case "$p" verify BLOCK "$c"
  done
  agent_case "$p" unknown BLOCK 'git diff'
}

# ---------- 2단계: PostToolUse·Stop hook ----------
# 경고 hook은 항상 exit 0이므로 stdout(JSON) 내용으로 판정한다.
#   WARN = exit 0 + additionalContext 출력, NONE = exit 0 + 출력 없음

json_text() { # JSON 문자열 이스케이프(줄바꿈 포함)
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | awk '{ printf "%s%s", (NR > 1 ? "\\n" : ""), $0 }'
}

record() { # ok(1/0) parser hook expected rc desc
  local result=FAIL
  if [ "$1" = 1 ]; then
    result=PASS
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
  fi
  printf '%-4s  %-6s  %-14s  %-5s  exit=%-3s %s\n' "$result" "$2" "$3" "$4" "$5" "$6"
}

# check-java-rules: 위반이 미리 커밋된 임시 저장소에서 편집 결과를 흉내 낸다.
JT="$TMP_ROOT/java"
JBE="$JT/take-care-of-my-fridge-be"
mkdir -p "$JBE/src/main/java/a" "$JBE/src/test/java/a"
printf 'package a;\n\nimport java.util.*;\n\n@Setter\nclass Legacy {\n}\n' >"$JBE/src/main/java/a/Legacy.java"
printf 'package a;\n\nclass LegacyTest {\n    void t() {\n        assertEquals(1, 1);\n    }\n}\n' >"$JBE/src/test/java/a/LegacyTest.java"
git -C "$JT" init -q
git -C "$JT" add -A
git -C "$JT" -c user.name=t -c user.email=t@t commit -qm init

MAIN=take-care-of-my-fridge-be/src/main/java/a/Legacy.java
TEST=take-care-of-my-fridge-be/src/test/java/a/LegacyTest.java

# java_case parser 기대 도구 상대경로 텍스트 설명 [WARN일 때 출력에 있어야 할 문구]
# Edit·MultiEdit는 기존 파일 끝에 텍스트를 덧붙인 결과로, Write는 파일 전체로 본다.
java_case() {
  local parser="$1" expected="$2" tool="$3" rel="$4" text="$5" desc="$6" want="$7"
  local f="$JT/$rel" input out rc ok=0
  mkdir -p "$(dirname "$f")"
  case "$tool" in
    Write)
      printf '%s\n' "$text" >"$f"
      input="{\"tool_name\":\"Write\",\"tool_input\":{\"file_path\":\"$f\",\"content\":\"$(json_text "$text")\"}}" ;;
    MultiEdit) # 텍스트의 각 줄을 edits 항목 하나로 본다
      printf '%s\n' "$text" >>"$f"
      local edits="" line
      while IFS= read -r line; do
        edits="$edits${edits:+,}{\"old_string\":\"x\",\"new_string\":\"$(json_text "$line")\"}"
      done <<EOF
$text
EOF
      input="{\"tool_name\":\"MultiEdit\",\"tool_input\":{\"file_path\":\"$f\",\"edits\":[$edits]}}" ;;
    *)
      printf '%s\n' "$text" >>"$f"
      input="{\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"$f\",\"old_string\":\"x\",\"new_string\":\"$(json_text "$text")\"}}" ;;
  esac
  out="$(printf '%s' "$input" | HOOK_JSON_PARSER="$parser" bash "$HOOK_DIR/check-java-rules.sh" 2>&1)"
  rc=$?
  git -C "$JT" checkout -q -- .
  git -C "$JT" clean -fdq
  if [ "$expected" = WARN ]; then
    [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '"additionalContext"' &&
      { [ -z "$want" ] || printf '%s' "$out" | grep -qF -- "$want"; } && ok=1
  else
    [ "$rc" -eq 0 ] && [ -z "$out" ] && ok=1
  fi
  record "$ok" "$parser" check-java-rules "$expected" "$rc" "$desc"
  [ "$ok" = 1 ] || printf '      출력: %s\n' "$out"
}

java_rules() {
  local p="$1"
  java_case "$p" WARN Edit "$MAIN" $'@Setter\nprivate String name;' "@Setter (8번 줄로 위치 보고)" "Legacy.java:8: @Setter"
  java_case "$p" WARN Edit "$MAIN" '@Data' "@Data" "@Data 금지"
  java_case "$p" WARN Edit "$MAIN" '@AllArgsConstructor' "@AllArgsConstructor" "@AllArgsConstructor 금지"
  java_case "$p" WARN Edit "$MAIN" $'@Autowired\nprivate FooRepository repo;' "필드 @Autowired (다음 줄 필드)" "필드 주입"
  java_case "$p" WARN Edit "$MAIN" '@Autowired private FooRepository repo;' "필드 @Autowired (같은 줄)" "필드 주입"
  java_case "$p" WARN Edit "$MAIN" 'import java.time.*;' "와일드카드 import" "와일드카드"
  java_case "$p" WARN Edit "$MAIN" 'import static org.assertj.core.api.Assertions.*;' "static 와일드카드 import" "와일드카드"
  java_case "$p" WARN Edit "$TEST" 'assertEquals(1, result);' "assertEquals (테스트에도 적용)" "JUnit 단언 금지"
  java_case "$p" WARN Edit "$TEST" 'Assertions.assertThrows(X.class, () -> run());' "Assertions.assertThrows" "JUnit 단언 금지"
  java_case "$p" WARN Edit "$TEST" 'import static org.junit.jupiter.api.Assertions.assertTrue;' "JUnit Assertions import" "JUnit 단언 import"
  java_case "$p" WARN Write take-care-of-my-fridge-be/src/main/java/a/NewDto.java $'package a;\n\n@Data\npublic class NewDto {\n}' "Write 새 파일의 @Data" "NewDto.java:3"
  java_case "$p" WARN MultiEdit "$MAIN" $'@Getter\n@Setter' "MultiEdit edits[]의 @Setter" "@Setter 금지"
  java_case "$p" NONE Edit "$MAIN" $'@Autowired\npublic Legacy(Bar bar) {\n}' "생성자 @Autowired"
  java_case "$p" NONE Edit "$MAIN" $'@Autowired(required = false)\npublic Legacy(Bar bar) {\n}' "생성자 @Autowired(required = false)"
  java_case "$p" NONE Edit "$MAIN" $'@Getter\n@Builder\n@RequiredArgsConstructor' "허용 롬복"
  java_case "$p" NONE Edit "$TEST" '@DataJpaTest' "@DataJpaTest (@Data와 구분)"
  java_case "$p" NONE Edit "$MAIN" '// @Setter는 쓰지 않는다' "주석 속 @Setter"
  java_case "$p" NONE Edit "$TEST" $'@Autowired\nprivate MockMvc mvc;' "테스트의 필드 @Autowired (제외)"
  java_case "$p" NONE Edit "$TEST" 'assertThat(result).isEqualTo(1);' "AssertJ assertThat"
  java_case "$p" NONE Edit "$TEST" 'assertThatThrownBy(() -> run()).isInstanceOf(X.class);' "AssertJ assertThatThrownBy"
  java_case "$p" NONE Edit "$MAIN" 'private int count;' "편집 밖의 기존 위반은 미보고"
  java_case "$p" NONE Write take-care-of-my-fridge-be/README.md '@Setter' ".java 아닌 파일"
  java_case "$p" NONE Write other/A.java '@Setter' "BE 밖의 .java"
}

# format-fe: 실제 FE 폴더에 임시 파일을 만들어 prettier·eslint를 돌린다(끝나면 삭제).
fe_case() { # 기대(WARN/NONE) 파일 내용 설명 [출력에 있어야 할 문구] [출력에 없어야 할 문구] [기대 파일 내용]
  local expected="$1" f="$2" content="$3" desc="$4" want="$5" unwanted="$6" after="$7"
  local out rc ok=0
  printf '%s\n' "$content" >"$f"
  out="$(printf '{"tool_name":"Write","tool_input":{"file_path":"%s"}}' "$(json_text "$f")" |
    bash "$HOOK_DIR/format-fe.sh" 2>&1)"
  rc=$?
  if [ "$rc" -eq 0 ]; then
    if [ "$expected" = WARN ]; then
      printf '%s' "$out" | grep -q '"additionalContext"' && ok=1
    else
      [ -z "$out" ] && ok=1
    fi
    [ -n "$want" ] && ! printf '%s' "$out" | grep -qF -- "$want" && ok=0
    [ -n "$unwanted" ] && printf '%s' "$out" | grep -qF -- "$unwanted" && ok=0
    [ -n "$after" ] && [ "$(cat "$f")" != "$after" ] && ok=0
  fi
  rm -f "$f"
  record "$ok" - format-fe "$expected" "$rc" "$desc"
  [ "$ok" = 1 ] || printf '      출력: %s\n' "$out"
}

format_fe() {
  if [ ! -x "$FE/node_modules/.bin/prettier" ]; then
    echo "SKIP  -       format-fe        -      node_modules 없음: format-fe 테스트를 건너뜀"
    return
  fi
  fe_case WARN "$FE_TMP.ts" 'export const a   =  1' "포맷이 틀린 .ts → prettier 적용" "prettier가" "eslint" "export const a = 1;"
  fe_case WARN "$FE_TMP.ts" 'export const b: any = 1;' "eslint 오류 전달(자동 수정 안 함)" "no-explicit-any" "prettier가" "export const b: any = 1;"
  fe_case NONE "$FE_TMP.ts" 'export const c = 1;' "포맷·lint 문제 없는 .ts"
  fe_case WARN "$FE_TMP.scss" '.a{color:red}' "포맷이 틀린 .scss → prettier만" "prettier가" "eslint"
  fe_case NONE "$FE/__hook_test_$$.md" '#  제목' "FE 안의 .md는 무시" "" "" "#  제목"
  fe_case NONE "$TMP_ROOT/outside.ts" 'export const d   =  1' "FE 밖의 .ts는 무시" "" "" "export const d   =  1"
}

# gate-compile: 임시 저장소에서 검사 명령을 가짜로 바꿔 판정·카운터만 확인한다.
GT="$TMP_ROOT/gate"
mkdir -p "$GT/take-care-of-my-fridge-be/src/main/java/a" "$GT/take-care-of-my-fridge-fe/src" "$GT/docs"
echo 'class A {}' >"$GT/take-care-of-my-fridge-be/src/main/java/a/A.java"
echo 'export const x = 1;' >"$GT/take-care-of-my-fridge-fe/src/x.ts"
echo '# doc' >"$GT/docs/a.md"
echo '# be' >"$GT/take-care-of-my-fridge-be/README.md"
git -C "$GT" init -q
git -C "$GT" add -A
git -C "$GT" -c user.name=t -c user.email=t@t commit -qm init
MARK="$TMP_ROOT/gate-mark"
CNT="$TMP_ROOT/gate-count"
ERRF="$TMP_ROOT/gate-err"
GATE_OK="echo run >>'$MARK'"
GATE_FAIL="echo run >>'$MARK'; echo 'src/main/java/a/A.java:1: error: cannot find symbol' >&2; exit 1"
GATE_FAIL_VARY="echo run >>'$MARK'; n=\$(cat '$CNT' 2>/dev/null || echo 0); n=\$((n + 1)); echo \$n >'$CNT'; echo \"A.java:\$n: error: e\$n\" >&2; exit 1"
GATE_FAIL_FILE="echo run >>'$MARK'; cat '$ERRF' >&2; exit 1"
GATE_FE_FAIL="echo run >>'$MARK'; echo 'src/x.ts(1,1): error TS2322: bad' >&2; exit 1"

# gate_case parser 세션 BE명령 FE명령 기대종료코드 설명 [출력에 있어야 할 문구] [run|norun: 검사 명령 실행 여부]
gate_case() {
  local parser="$1" sid="$2" be_cmd="$3" fe_cmd="$4" want_rc="$5" desc="$6" want="$7" ran="$8"
  local out rc ok=0
  rm -f "$MARK"
  out="$(printf '{"hook_event_name":"Stop","session_id":"%s","stop_hook_active":false}' "$sid" |
    CLAUDE_PROJECT_DIR="$GT" HOOK_STATE_DIR="$GATE_STATE" HOOK_JSON_PARSER="$parser" \
      GATE_BE_CMD="$be_cmd" GATE_FE_CMD="$fe_cmd" bash "$HOOK_DIR/gate-compile.sh" 2>&1)"
  rc=$?
  [ "$rc" -eq "$want_rc" ] && ok=1
  [ -n "$want" ] && ! printf '%s' "$out" | grep -qF -- "$want" && ok=0
  [ "$ran" = run ] && [ ! -f "$MARK" ] && ok=0
  [ "$ran" = norun ] && [ -f "$MARK" ] && ok=0
  local exp=ALLOW
  [ "$want_rc" -eq 2 ] && exp=BLOCK
  record "$ok" "$parser" gate-compile "$exp" "$rc" "$desc"
  [ "$ok" = 1 ] || printf '      출력: %s\n' "$out"
}

gate() {
  local p="$1"
  local java="$GT/take-care-of-my-fridge-be/src/main/java/a/A.java"
  GATE_STATE="$TMP_ROOT/gate-state-$p"
  rm -rf "$GATE_STATE" "$CNT"
  git -C "$GT" checkout -q -- .
  git -C "$GT" clean -fdq

  gate_case "$p" s1 "$GATE_FAIL" "$GATE_FE_FAIL" 0 "변경 없음 → 건너뜀" "" norun
  echo '추가' >>"$GT/docs/a.md"
  echo '추가' >>"$GT/take-care-of-my-fridge-be/README.md"
  gate_case "$p" s1 "$GATE_FAIL" "$GATE_FE_FAIL" 0 "문서만 변경 → 건너뜀" "" norun

  echo '// 1' >>"$java"
  gate_case "$p" s1 "$GATE_FAIL" "" 2 "BE 실패 1회 → 차단" "같은 오류 1/3회" run
  gate_case "$p" s1 "$GATE_FAIL" "" 2 "같은 오류 2회 → 차단" "같은 오류 2/3회" run
  gate_case "$p" s1 "$GATE_FAIL" "" 0 "같은 오류 3회 → 사람에게 넘김" "같은 컴파일 오류가 3회" run
  gate_case "$p" s1 "$GATE_FAIL" "" 2 "넘긴 뒤 카운터 초기화 → 다시 1회째 차단" "같은 오류 1/3회" run
  gate_case "$p" s1 "$GATE_OK" "" 0 "성공 → 통과" "" run
  gate_case "$p" s1 "$GATE_FAIL" "" 0 "성공 후 변경 없음 → 다시 돌리지 않음" "" norun

  echo '// 2' >>"$java"
  gate_case "$p" s2 "$GATE_FAIL_VARY" "" 2 "서명이 바뀌는 실패 1회 → 차단" "연속 차단 1/5회" run
  gate_case "$p" s2 "$GATE_FAIL_VARY" "" 2 "서명이 바뀌는 실패 2회 → 차단" "같은 오류 1/3회" run
  gate_case "$p" s2 "$GATE_FAIL_VARY" "" 2 "서명이 바뀌는 실패 3회 → 차단" "연속 차단 3/5회" run
  gate_case "$p" s2 "$GATE_FAIL_VARY" "" 2 "서명이 바뀌는 실패 4회 → 차단" "연속 차단 4/5회" run
  gate_case "$p" s2 "$GATE_FAIL_VARY" "" 0 "서명이 계속 바뀌어도 5회째 → 사람에게 넘김" "연속 차단이 5회" run

  echo 'A.java:1: error: a' >"$ERRF"
  gate_case "$p" s3 "$GATE_FAIL_FILE" "" 2 "오류 A 1회 → 차단" "같은 오류 1/3회" run
  gate_case "$p" s3 "$GATE_FAIL_FILE" "" 2 "오류 A 2회 → 차단" "같은 오류 2/3회" run
  echo 'A.java:2: error: b' >"$ERRF"
  gate_case "$p" s3 "$GATE_FAIL_FILE" "" 2 "오류 B로 바뀜 → 같은 오류 카운터 초기화" "같은 오류 1/3회" run

  git -C "$GT" checkout -q -- "$java"
  echo 'export const y = 2;' >>"$GT/take-care-of-my-fridge-fe/src/x.ts"
  gate_case "$p" s4 "$GATE_FAIL" "$GATE_FE_FAIL" 2 "FE만 변경 → typecheck 실패 차단(BE 미실행)" "error TS2322" run
  gate_case "$p" s4 "$GATE_FAIL" "$GATE_OK" 0 "FE typecheck 성공 → 통과" "" run

  echo '// 3' >>"$java"
  gate_case "$p" s5 "" "$GATE_OK" 0 "gradlew 없음 → 막지 않고 미실행 알림" "미실행" ""
}

printf '%-4s  %-6s  %-14s  %-5s  %-8s %s\n' 결과 파서 hook 기대 종료코드 케이스
for parser in jq plutil; do
  if [ "$parser" = jq ] && ! command -v jq >/dev/null 2>&1; then
    echo "SKIP  jq 없음: jq 경로 테스트를 건너뜀"
    continue
  fi
  paths "$parser"
  commands "$parser"
  java_rules "$parser"
  gate "$parser"
  agent_allowlist "$parser"
done
format_fe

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

# 2·3단계 hook의 경고·차단·넘김이 로그에 남는지
for k in 'check-java-rules	warn:' 'gate-compile	blocked:' 'gate-compile	handoff:' 'agent-bash-allowlist	blocked:'; do
  if grep -qF "$k" "$HOOK_LOG_FILE"; then
    echo "PASS  -       hook log         -      로그 기록: $k"
    pass=$((pass + 1))
  else
    echo "FAIL  -       hook log         -      로그 없음: $k"
    fail=$((fail + 1))
  fi
done

echo
echo "합계: PASS $pass / FAIL $fail"
[ "$fail" -eq 0 ]
