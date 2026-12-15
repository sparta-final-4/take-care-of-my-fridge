#!/bin/bash
# PostToolUse (Edit, MultiEdit, Write): BE Java 금지 패턴을 감지해 경고한다. 차단하지 않는다.
# 근거: BE CLAUDE.md 1장(롬복·주입·import), 4장(엔티티·DTO), be-test-writing skill(AssertJ만 사용)
#
# 검사 대상: take-care-of-my-fridge-be/ 아래 *.java 중, 아래 두 조건을 모두 만족하는 줄
#   1. git 기준 추가된 줄 (git diff -U0 HEAD, 추적되지 않는 새 파일이면 전체)
#   2. 이번 도구 입력(new_string, edits[].new_string, content)에 들어 있는 줄
# 그래서 이전부터 있던 위반은 다시 알리지 않는다. //, /*, * 로 시작하는 주석 줄은 건너뛴다.
# 필드 @Autowired는 src/main에서만 경고한다(테스트 클래스는 필드 주입을 관례로 씀).
#
# 전달 방식: 위반이 있으면 exit 0 + stdout JSON(additionalContext)으로 Claude에게 알린다.
# 패턴 매칭은 문자열·주석 속 오탐이 있을 수 있어 차단(exit 2)하지 않는다.

source "$(dirname "$0")/lib/common.sh"

input="$(cat)"
path="$(json_get "$input" tool_input.file_path)"
if [ -z "$path" ]; then
  [ -z "$(json_get "$input" tool_name)" ] && hook_log check-java-rules parse-error "입력 JSON을 읽지 못함"
  exit 0
fi

case "$path" in
  *.java) ;;
  *) exit 0 ;;
esac
case "$path" in
  */take-care-of-my-fridge-be/* | take-care-of-my-fridge-be/*) ;;
  *) exit 0 ;;
esac
case "$path" in
  /*) ;;
  *) path="$PROJECT_ROOT/$path" ;;
esac
[ -f "$path" ] || exit 0

is_test=0
case "$path" in
  */src/test/*) is_test=1 ;;
esac

tmp="$(mktemp -d -t check-java-rules)"
trap 'rm -rf "$tmp"' EXIT

# 이번 도구 입력의 새 텍스트
{
  json_get "$input" tool_input.content
  echo
  json_get "$input" tool_input.new_string
  echo
  if [ "${HOOK_JSON_PARSER:-}" != "plutil" ] && command -v jq >/dev/null 2>&1; then
    printf '%s' "$input" | jq -r '.tool_input.edits[]?.new_string // empty' 2>/dev/null
  else
    i=0
    while [ "$i" -lt 200 ]; do
      t="$(printf '%s' "$input" | plutil -extract "tool_input.edits.$i.new_string" raw -o - - 2>/dev/null)" || break
      printf '%s\n' "$t"
      i=$((i + 1))
    done
  fi
} >"$tmp/new"

# git 기준 추가된 줄 번호. 추적되지 않는 파일이거나 git 밖이면 ALL.
dir="$(dirname "$path")"
if git -C "$dir" ls-files --error-unmatch -- "$path" >/dev/null 2>&1 &&
  git -C "$dir" diff -U0 HEAD -- "$path" >"$tmp/diff" 2>/dev/null; then
  awk '/^@@ / {
    s = $3; sub(/^\+/, "", s)
    n = split(s, p, ",")
    start = p[1]; cnt = (n > 1) ? p[2] : 1
    for (k = 0; k < cnt; k++) print start + k
  }' "$tmp/diff" >"$tmp/added"
else
  echo ALL >"$tmp/added"
fi

display="$path"
case "$path" in
  "$PROJECT_ROOT"/*) display="${path#"$PROJECT_ROOT"/}" ;;
esac

report="$(awk -v disp="$display" -v is_test="$is_test" '
  function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
  function short(s) { return (length(s) > 90) ? substr(s, 1, 87) "..." : s }
  # 줄 전체가 새 텍스트에 있거나, 줄 일부만 고친 편집이면 그 조각(3자 이상)을 포함하는 줄
  function from_tool(s,   k) {
    if (s in newl) return 1
    for (k in newl) if (length(k) >= 3 && index(s, k) > 0) return 1
    return 0
  }
  function out(ln, s, msg) { printf "%s:%d: %s\n    → %s\n", disp, ln, short(s), msg }
  FILENAME == ARGV[1] { if ($0 == "ALL") all = 1; else added[$0] = 1; next }
  FILENAME == ARGV[2] { t = trim($0); if (t != "") newl[t] = 1; next }
  { line[FNR] = $0; total = FNR }
  END {
    B = "([^A-Za-z0-9_]|$)"
    for (i = 1; i <= total; i++) {
      if (!all && !(i in added)) continue
      s = trim(line[i])
      if (s == "" || !from_tool(s)) continue
      if (s ~ /^(\/\/|\/\*|\*)/) continue

      if (s ~ ("@Setter" B))
        out(i, s, "@Setter 금지: 상태 변경은 도메인 메서드로 캡슐화 (BE CLAUDE.md 1장, 4.3)")
      if (s ~ ("@Data" B))
        out(i, s, "@Data 금지: DTO는 record, 엔티티는 @Getter + 도메인 메서드 (BE CLAUDE.md 1장, 4.4)")
      if (s ~ ("@AllArgsConstructor" B))
        out(i, s, "@AllArgsConstructor 금지: private/protected 생성자 위 @Builder, 주입은 @RequiredArgsConstructor (BE CLAUDE.md 1장, 4.3)")
      if (s ~ /^import[ \t]+(static[ \t]+)?[A-Za-z0-9_.]+\.\*[ \t]*;/)
        out(i, s, "와일드카드 import 금지: 쓰는 클래스만 개별 import (BE CLAUDE.md 1장)")
      if (s ~ /org\.junit\.jupiter\.api\.Assertions([^A-Za-z0-9_]|$)/ || s ~ /org\.junit\.Assert([^A-Za-z0-9_]|$)/)
        out(i, s, "JUnit 단언 import 금지: org.assertj.core.api.Assertions 사용 (be-test-writing skill)")
      else if (s ~ /(^|[^A-Za-z0-9_])assert(Equals|NotEquals|True|False|Null|NotNull|Throws|ThrowsExactly|Same|NotSame|All|ArrayEquals|IterableEquals|LinesMatch|DoesNotThrow|Timeout|TimeoutPreemptively|InstanceOf)[ \t]*\(/)
        out(i, s, "JUnit 단언 금지: AssertJ assertThat(...) / assertThatThrownBy(...) 사용 (be-test-writing skill)")

      # 필드 @Autowired: 어노테이션 뒤 첫 선언이 ( 없이 ; 로 끝나면 필드로 본다.
      if (!is_test && s ~ ("@Autowired" B)) {
        d = s
        sub(/.*@Autowired(\([^)]*\))?/, "", d)
        d = trim(d)
        j = i
        while (1) {
          while (d ~ /^@[A-Za-z0-9_.]+/) { # 같은 줄의 다른 어노테이션은 떼어 낸다
            sub(/^@[A-Za-z0-9_.]+(\([^)]*\))?/, "", d)
            d = trim(d)
          }
          if (d != "") break
          j++
          if (j > total) break
          d = trim(line[j])
        }
        if (d != "" && index(d, "(") == 0 && d ~ /;$/)
          out(i, s, "필드 주입(@Autowired) 금지: @RequiredArgsConstructor + private final (BE CLAUDE.md 1장, 4.1)")
      }
    }
  }' "$tmp/added" "$tmp/new" "$path")"

[ -z "$report" ] && exit 0

count="$(printf '%s\n' "$report" | grep -c '→')"
hook_log check-java-rules "warn:$count" "$display"
emit_context PostToolUse "[check-java-rules] 경고(차단 아님): BE 금지 패턴 ${count}건을 감지했습니다.
$report
실제 위반이면 바로 고치세요. 주석·문자열 속 패턴 같은 오탐이면 그대로 진행해도 됩니다."
exit 0
