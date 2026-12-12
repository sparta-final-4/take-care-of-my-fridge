#!/bin/bash
# PreToolUse (Bash): 두 가지를 차단한다.
#  1. npm·yarn·npx 실행 → pnpm 명령 안내
#     근거: FE CLAUDE.md 1장 "pnpm만 사용한다(npm·yarn·npx 금지). 설치된 CLI는 pnpm exec."
#  2. cat·head·tail·less·more·grep·sed·awk 등이나 < 리다이렉션으로 env 파일 읽기
#     허용 규칙은 guard-paths와 같다: .env.example, .env.production만 허용.
#
# 명령을 && || ; | & ( ) $( ` 줄바꿈 기준으로 나누고(따옴표 안은 나누지 않음),
# 각 구간의 첫 명령어만 검사한다. 그래서 `grep npm`, `echo "npx"`,
# `pnpm add npm-run-all` 같은 인자 속 단어에는 반응하지 않는다.

source "$(dirname "$0")/lib/common.sh"

input="$(cat)"
cmd="$(json_get "$input" tool_input.command)"
if [ -z "$cmd" ]; then
  [ -z "$(json_get "$input" tool_name)" ] && hook_log guard-commands parse-error "입력 JSON을 읽지 못함"
  exit 0
fi

# 따옴표 밖의 구분자를 줄바꿈으로 바꾼다. 큰따옴표 안의 $( 와 ` 는 명령 치환이므로 구분자로 본다.
segments="$(printf '%s\n' "$cmd" | awk '
  BEGIN { sq = 0; dq = 0 }
  {
    out = ""
    n = length($0)
    for (i = 1; i <= n; i++) {
      c = substr($0, i, 1)
      nx = substr($0, i + 1, 1)
      if (c == "\\" && !sq) { out = out c nx; i++; continue }
      if (c == "\047" && !dq) { sq = !sq; out = out c; continue }
      if (c == "\"" && !sq) { dq = !dq; out = out c; continue }
      if (sq) { out = out c; continue }
      if (c == "$" && nx == "(") { out = out "\n"; i++; continue }
      if (c == "`") { out = out "\n"; continue }
      if (dq) { out = out c; continue }
      if (c == ";" || c == "|" || c == "&" || c == "(" || c == ")" || c == "{" || c == "}") { out = out "\n"; continue }
      out = out c
    }
    print out
  }')"

# 인자 하나가 읽기 금지 env 파일인지 판별한다. guard-paths의 읽기 규칙과 같다.
# 허용: .env.example, .env.production / 차단: .env, .env.*, .env* 글롭
is_secret_env() {
  local t="$1"
  t="${t#<}"               # <.env (입력 리다이렉션)
  t="${t#[\"\']}"
  t="${t%[\"\']}"
  t="${t##*/}"
  case "$t" in
    .env.example | .env.production) return 1 ;;
    .env | .env.*) return 0 ;;
    .env*[*?[]*) return 0 ;; # cat .env* 처럼 .env를 포함할 수 있는 글롭
  esac
  return 1
}

found=""
env_target=""
reader=""
while IFS= read -r seg; do
  set -f
  # shellcheck disable=SC2086
  set -- $seg
  set +f
  # 앞에 붙는 환경변수 할당과 래퍼 명령은 건너뛴다.
  while [ $# -gt 0 ]; do
    case "$1" in
      *=*) case "$1" in -*) break ;; esac; shift ;;
      sudo | env | command | time | exec | nohup | builtin | '!') shift ;;
      *) break ;;
    esac
  done
  [ $# -eq 0 ] && continue
  word="${1##*/}"          # /usr/local/bin/npm → npm
  word="${word#[\"\']}"     # "npm" → npm
  word="${word%[\"\']}"
  case "$word" in
    npm | yarn | npx)
      found="$word"
      sub="$2"
      break
      ;;
    cat | head | tail | less | more | grep | egrep | fgrep | rg | sed | awk | bat | nl | strings | xxd | od | hexdump | cut | sort | diff | source | .)
      reader="$word"
      shift
      for arg in "$@"; do
        if is_secret_env "$arg"; then
          env_target="$arg"
          break
        fi
      done
      [ -n "$env_target" ] && break
      ;;
  esac
  # 어떤 명령이든 입력 리다이렉션(< .env, <.env)으로 읽는 경우
  prev=""
  for arg in "$@"; do
    if { [ "$prev" = "<" ] || [ "${arg#<}" != "$arg" ]; } && [ "$arg" != "<" ] && is_secret_env "$arg"; then
      reader="<"
      env_target="$arg"
      break
    fi
    prev="$arg"
  done
  [ -n "$env_target" ] && break
done <<EOF
$segments
EOF

if [ -n "$env_target" ]; then
  hook_log guard-commands "blocked:env-read:$reader" "$cmd"
  {
    echo "[guard-commands] 차단: 로컬 비밀값이 담긴 env 파일($env_target)은 읽지 않습니다."
    echo "필요한 변수 이름은 .env.example을 참고하고(.env.example, .env.production은 읽기 허용), 실제 값은 사용자에게 요청하세요."
  } >&2
  exit 2
fi

[ -z "$found" ] && exit 0

case "$found" in
  npx)
    hint="'npx <cli>' 대신 설치된 CLI는 'pnpm exec <cli>', 일회성 실행은 'pnpm dlx <pkg>'를 쓰세요." ;;
  *)
    case "$sub" in
      install | i | ci | "")
        hint="'$found ${sub}' 대신 'pnpm install'을 쓰세요. 새 패키지 추가는 사용자 확인 후 'pnpm add <pkg>'." ;;
      add)
        hint="'$found add' 대신 사용자 확인 후 'pnpm add <pkg>'를 쓰세요. 기존 버전은 임의로 올리지 않습니다." ;;
      run)
        hint="'$found run <script>' 대신 'pnpm <script>'(예: pnpm typecheck, pnpm test)를 쓰세요." ;;
      exec | x)
        hint="'$found $sub' 대신 'pnpm exec <cli>'를 쓰세요." ;;
      *)
        hint="'$found $sub' 대신 같은 동작의 pnpm 명령(pnpm $sub 또는 pnpm exec)을 쓰세요." ;;
    esac ;;
esac

hook_log guard-commands "blocked:$found" "$cmd"
{
  echo "[guard-commands] 차단: 이 프로젝트는 pnpm만 사용합니다(FE CLAUDE.md 1장, '$found' 금지)."
  echo "$hint"
} >&2
exit 2
