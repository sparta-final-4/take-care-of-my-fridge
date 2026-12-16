#!/bin/bash
# PreToolUse (Bash), subagent 전용: 목록에 있는 명령 하나만 허용하고 나머지는 모두 차단한다.
# 각 .claude/agents/*.md의 frontmatter `hooks`에서 모드를 인자로 넘겨 등록한다.
#   git-read : be-reviewer, fe-reviewer, api-contract-checker
#              git diff …, git log …, git grep …, git ls-files … 만 허용
#   verify   : verifier
#              ./gradlew <clean|compileJava|compileTestJava|test|build> …,
#              pnpm <lint|format:check|typecheck|build|test> …, git diff …, git status --short,
#              python3 <저장소 루트>/.claude/tools/junit-failures.py (인자 없음)
#
# subagent frontmatter의 `tools`는 도구 이름만 받아 명령 단위로 제한할 수 없어서 이 hook이 강제한다.
# 차단 기준:
#  - 앞에 `cd [<저장소 절대 경로>/]take-care-of-my-fridge-be && `(fe도 같음) 하나만 허용
#  - 그 밖의 셸 기호(; & | < > $ ` \ ( ) { } 줄바꿈)가 있으면 차단: 연결·리다이렉션·치환·bash -c 우회 방지
#  - 파일을 쓰거나 외부 프로그램을 부를 수 있는 git 옵션, 저장소 밖 비교, env 파일 인자 차단
# 프로젝트 hook(guard-paths, guard-commands)은 subagent에도 그대로 적용된다. 이 hook은 그 위에 더한다.

source "$(dirname "$0")/lib/common.sh"

mode="$1"
input="$(cat)"
cmd="$(json_get "$input" tool_input.command)"

block() {
  hook_log agent-bash-allowlist "blocked:$mode" "$cmd"
  {
    echo "[agent-bash-allowlist] 차단($mode): $1"
    case "$mode" in
      git-read) echo "이 agent는 Bash로 'git diff …', 'git log …', 'git grep …', 'git ls-files …'만 실행할 수 있습니다. 파일은 Read로 읽으세요." ;;
      verify) echo "이 agent는 테스트·빌드 명령만 실행할 수 있습니다: ./gradlew clean|compileJava|compileTestJava|test|build, pnpm lint|format:check|typecheck|build|test, git diff, git status --short, python3 $PROJECT_ROOT/.claude/tools/junit-failures.py." ;;
    esac
    echo "우회하지 말고, 실행하지 못한 것은 결과에 '미실행'이나 '확인 못 함'으로 적으세요."
  } >&2
  exit 2
}

case "$mode" in
  git-read | verify) ;;
  *) block "알 수 없는 모드 '$mode' (agent 정의를 확인하세요)" ;;
esac
[ -z "$cmd" ] && block "명령을 읽지 못함"

# 허용하는 앞부분: 영역 폴더로 이동 한 번. 작업 폴더가 호출 사이에 유지되므로 절대 경로도 받는다.
rest="$cmd"
for area in take-care-of-my-fridge-be take-care-of-my-fridge-fe; do
  for dir in "$area" "$PROJECT_ROOT/$area" "\"$PROJECT_ROOT/$area\""; do
    case "$rest" in
      "cd $dir && "*) rest="${rest#"cd $dir && "}"; break 2 ;;
    esac
  done
done

case "$rest" in
  *$'\n'* | *';'* | *'&'* | *'|'* | *'<'* | *'>'* | *'$'* | *'`'* | *'\'* | *'('* | *')'* | *'{'* | *'}'*)
    block "명령 연결·리다이렉션·치환 기호는 쓸 수 없습니다" ;;
esac

# 위에서 치환·연결 기호를 모두 막았으므로 eval은 따옴표 제거와 단어 나누기만 한다. 글롭은 끈다.
set -f
eval "set -- $rest" 2>/dev/null || block "따옴표가 맞지 않습니다"
set +f
[ $# -eq 0 ] && block "빈 명령"

# 인자가 읽기 금지 env 파일인지. guard-commands와 같은 기준: .env.example, .env.production만 허용
is_secret_env() {
  local t="${1##*/}"
  t="${t#*=}"
  case "$t" in
    .env.example | .env.production) return 1 ;;
    .env | .env.*) return 0 ;;
    .env*[*?[]*) return 0 ;;
  esac
  return 1
}

# git diff / git log 인자 검사 (두 모드 공통)
check_git_args() {
  local a
  for a in "$@"; do
    case "$a" in
      # 파일 쓰기, 외부 diff 프로그램 실행, 저장소 밖 파일 비교(.env 내용 노출 가능)
      --output | --output=* | --ext-diff | --no-index | --textconv)
        block "git 옵션 '$a'는 쓸 수 없습니다" ;;
    esac
    is_secret_env "$a" && block "env 파일($a)은 다루지 않습니다"
  done
  return 0
}

# git grep 인자 검사. git grep은 긴 옵션을 앞부분만 써도 받으므로(--open → --open-files-in-pager) 앞부분 일치로 막는다.
#  - 다른 프로그램 실행: -O, --open-files-in-pager
#  - 추적하지 않는 파일 검색(.env 내용 노출 가능): --no-index, --untracked, --no-exclude-standard
#  - 파일에서 패턴 읽기(.env를 패턴으로 읽기 가능): -f, --file
#  - 외부 변환 프로그램 실행: --textconv
check_grep_args() {
  local a name long
  for a in "$@"; do
    case "$a" in
      --) ;;
      --*)
        name="${a%%=*}"
        for long in --open-files-in-pager --no-index --untracked --no-exclude-standard --file --textconv; do
          case "$long" in
            "$name"*) block "git grep 옵션 '$a'는 쓸 수 없습니다" ;;
          esac
        done ;;
      -*O* | -*f*)
        # 짧은 옵션 묶음(-nO, -if) 포함
        block "git grep 옵션 '$a'는 쓸 수 없습니다(-O, -f 금지)" ;;
    esac
    is_secret_env "$a" && block "env 파일($a)은 다루지 않습니다"
  done
  return 0
}

JUNIT_FAILURES="$PROJECT_ROOT/.claude/tools/junit-failures.py"

word="$1"
shift
case "$mode:$word" in
  *:git)
    sub="$1"
    shift
    case "$mode:$sub" in
      *:diff | git-read:log | git-read:ls-files) check_git_args "$@" ;;
      git-read:grep) check_grep_args "$@" ;;
      verify:status)
        [ $# -eq 1 ] && { [ "$1" = --short ] || [ "$1" = -s ]; } || block "git status는 --short만 허용합니다" ;;
      *) block "git $sub 는 허용 목록에 없습니다" ;;
    esac
    ;;
  verify:./gradlew)
    [ $# -eq 0 ] && block "gradle 작업을 지정하세요"
    while [ $# -gt 0 ]; do
      case "$1" in
        clean | compileJava | compileTestJava | test | build | --console=plain | --continue) ;;
        --tests)
          [ $# -ge 2 ] || block "--tests 뒤에 패턴이 필요합니다"
          case "$2" in -*) block "--tests 패턴이 옵션처럼 시작합니다" ;; esac
          shift ;;
        *) block "gradle 인자 '$1'는 허용 목록에 없습니다" ;;
      esac
      shift
    done
    ;;
  verify:python3)
    [ $# -eq 1 ] && [ "$1" = "$JUNIT_FAILURES" ] ||
      block "python3는 '$JUNIT_FAILURES'를 인자 없이 실행할 때만 허용합니다"
    ;;
  verify:pnpm)
    script="$1"
    shift
    case "$script" in
      lint | format:check | typecheck | build)
        [ $# -eq 0 ] || block "pnpm $script 에는 인자를 붙일 수 없습니다" ;;
      test)
        for a in "$@"; do
          case "$a" in -*) block "pnpm test 에는 테스트 파일 필터만 붙일 수 있습니다('$a')" ;; esac
        done ;;
      *) block "pnpm $script 는 허용 목록에 없습니다" ;;
    esac
    ;;
  *) block "'$word' 명령은 허용 목록에 없습니다" ;;
esac

exit 0
