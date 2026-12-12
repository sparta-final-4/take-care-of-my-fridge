# 냉장고를 부탁해 AI 하네스 도입 계획서

작성일: 2026-12-10 · 작성자: zcookiez

## 개요

문서로만 존재하던 AI 개발 규칙을 Claude Code 하네스(Hooks, Skills, Subagents)로 옮겨, 규칙이 자동으로 적용되고 강제되고 검증되는 구조로 바꾼다.

**배경.** 이 프로젝트는 4주 동안 백엔드 21개, 프론트엔드 19개 도메인을 AI 보조로 개발했다. 그 과정에서 `CLAUDE.md`·`AGENTS.md` 지침 체계와 약 230건의 작업 기록이 쌓였다. 하지만 규칙 준수와 검증은 AI가 문서를 읽고 스스로 따르는 데 전적으로 의존했다.

**목표.**

- 기계적으로 판별할 수 있는 규칙은 사람이나 AI의 기억이 아니라 도구가 지킨다.
- 반복되는 작업 절차는 매번 설명하지 않고 한 번의 호출로 실행한다.
- 구현한 AI가 스스로 완료를 판정하지 않고, 분리된 검토자가 검증한다.

**도입 범위.**

| 구성 | 역할 | 한 줄 요약 |
| --- | --- | --- |
| A. Hooks + settings | 강제 | 금지 규칙 차단, 편집 후 자동 검사, 컴파일 관문 |
| B. Skills | 절차 | 반복 절차를 커맨드로, 상황별 규칙을 필요할 때만 로드 |
| C. Subagents | 검증 | 리뷰·계약 검사·테스트 실행을 독립된 에이전트가 수행 |

**설계 원칙.** 규칙의 원본은 한 곳에만 둔다. 사람은 정책 결정, 계획 승인, 검증 결과 반영처럼 판단이 필요한 지점에만 개입한다.

## AS-IS 진단

지침 문서는 충실하지만, 그 지침을 실행하고 강제하는 장치는 없다. 레포에 `.claude/` 폴더가 없고, 모든 규칙이 "AI가 읽고 따르길 기대하는" 수준에 머물러 있다.

| 영역 | 현재 상태 | 평가 |
| --- | --- | --- |
| 지침 체계 | 루트 `CLAUDE.md` → `AGENTS.md` → BE·FE `CLAUDE.md`. 작업 유형별로 읽을 문서까지 지정 | 강점 |
| 설계 문서 | `docs/` 아래 도메인 설계 19개, API 명세 18개, `guide/`에 작성 예시 | 강점 |
| 작업 기록 | worklog 약 230건, 템플릿에 "AI 활용과 개발자 판단" 항목 존재 | 강점이지만 수동 작성 |
| 하네스 구성 | `.claude/` 없음. settings, hooks, skills, agents 모두 없음 | 부재 |
| 규칙 강제 | `@Setter` 금지, `pnpm`만 사용, `generated/` 수정 금지, 완료 전 테스트 필수가 문서에만 존재 | 기대에 의존 |
| 지침 분량 | BE `CLAUDE.md` 약 15KB, FE 약 22KB를 매 세션 통째로 읽음 | 컨텍스트 낭비, 규칙 누락 위험 |
| 완료 판정 | 구현한 AI가 스스로 "테스트 통과, 완료"를 보고 | 자기 평가 구조 |

**핵심 문제.**

1. **강제력 부재.** 금지 규칙을 어겨도 사람이 리뷰에서 발견하기 전까지 아무도 막지 않는다.
2. **컨텍스트 과적재.** 테스트 규칙이 필요 없는 작업에서도 BE·FE 규칙 전체를 읽는다. 문서가 길수록 개별 규칙의 준수율이 떨어진다.
3. **절차의 수동 반복.** API 정합성 대조, worklog 작성, 페이지 추가처럼 문서에 적힌 절차를 매번 사람이 지시하거나 직접 수행한다.
4. **자기 검증.** 구현과 검증을 같은 AI가 같은 맥락에서 하므로, 자기 작업을 관대하게 평가할 위험이 있다. `AGENTS.md`의 "가상의 테스트 결과를 만들지 않는다"는 원칙도 구조적으로 보장되지 않는다.

## TO-BE 목표 구조

하네스는 지침, 절차, 강제, 검증의 4개 층으로 구성된다. 각 층은 맡는 일이 겹치지 않는다. 지침은 원칙을, skill은 방법을, hook은 기계적 차단을, subagent는 판단이 필요한 검토를 맡는다.

```text
[지침] CLAUDE.md / AGENTS.md   핵심 원칙만 남겨 항상 읽힘 (BE·FE 합계 약 10KB 목표)
   ↓
[절차] B. Skills               실행형: /feature · /api-sync · /db-change · /new-page · /worklog
                               상황별 규칙 7개는 작업에 맞을 때만 로드
   ↓
[강제] A. Hooks + settings     편집 전 차단: generated/ · openapi/ · .env · npm/yarn/npx
                               편집 후 규칙 검사(경고) · 종료 전 컴파일·typecheck 관문
   ↓
[검증] C. Subagents            be-reviewer · fe-reviewer · api-contract-checker · verifier

사람이 판단하는 지점: 정책 결정(/feature) · 계획 승인 · 리뷰어·verifier 호출 · 지적 반영 여부 판단 · worklog 초안 검토
```

위에서 아래로 갈수록 자동화 강도가 높아진다. 사람은 오른쪽의 다섯 지점에서만 개입하고, 나머지 규칙 적용은 하네스가 처리한다.

## A. Hooks와 settings: 규칙 강제

문서 속 규칙 중 기계적으로 판별할 수 있는 것은 hook으로 옮겨, 어기는 순간 막거나 Claude에게 바로 되돌려 준다. 판단이 필요한 규칙(설계, 트랜잭션 경계 등)은 hook에 넣지 않고 C의 리뷰어가 맡는다.

**Hook 명세.**

| 시점 | 대상 | 동작 | 근거 규칙 |
| --- | --- | --- | --- |
| SessionStart | 세션 전체 | 현재 브랜치, 커밋 전 변경 파일, 최근 worklog 경로를 컨텍스트에 주입 | `AGENTS.md` 시작 전 절차 |
| PreToolUse (Edit/Write) | `fe/src/common/api/generated/**`, `fe/openapi/**`, `.env*` | 편집 차단, `pnpm oag:generate` 안내 | FE `CLAUDE.md` 8.1 |
| PreToolUse (Bash) | `npm`, `yarn`, `npx`, 의존성 버전 변경 | 차단, `pnpm`·`pnpm exec` 안내 | FE `CLAUDE.md` 1장 |
| PostToolUse (Java) | `@Setter`, `@Data`, `@AllArgsConstructor`, 필드 `@Autowired`, 와일드카드 import, `assertEquals` 등 JUnit 단언 | 위반 위치와 대안을 Claude에게 반환 | BE `CLAUDE.md` 1·4·6장 |
| PostToolUse (TS/TSX/SCSS) | 수정한 파일 | prettier, eslint 자동 실행 | FE `CLAUDE.md` 0장 |
| Stop | 변경된 영역만 | BE `compileJava compileTestJava`, FE `pnpm typecheck`. 실패 시 종료 불가 | `AGENTS.md` 완료 조건 |

**settings.json.** 팀 공용 `.claude/settings.json`에 허용·금지 명령을 정의해, 누가 쓰든 같은 권한으로 동작하게 한다. 개인 설정은 `settings.local.json`(커밋 제외)에 둔다.

**의도적으로 hook에 넣지 않는 것.**

- 전체 테스트(`./gradlew test`, Testcontainers): 수 분이 걸려 매 작업마다 돌리면 오히려 하네스를 우회하게 된다. C의 `verifier`가 맡는다.
- 코드 의미 판단(N+1, 트랜잭션 경계, 멱등성): 정규식으로 판별할 수 없다. C의 리뷰어가 맡는다.

**경고와 차단의 구분.** 코드 내용을 패턴으로 감지하는 PostToolUse hook은 차단하지 않고 항상 경고만 보낸다. 패턴 매칭은 주석이나 문자열 속 패턴에도 반응할 수 있어, 차단하면 오탐 하나로 작업이 멈추기 때문이다. Claude는 경고를 받으면 실제 위반일 때 고치고, 오탐이면 그대로 진행한다.

경로·명령 차단(PreToolUse)은 오탐 여지가 거의 없어 처음부터 차단한다. Stop hook은 같은 오류로 3회 연속 실패하면 사람에게 넘기도록 재시도 상한을 둔다.

## B. Skills: 절차 캡슐화와 지침 분리

Skill은 두 종류로 나눈다. 사람이 호출하는 실행형 skill은 반복 절차를 한 번의 명령으로 만들고, 상황별 규칙 skill은 비대한 `CLAUDE.md`를 쪼개 필요할 때만 읽히게 한다.

**① 실행형 skill (사람이 호출).**

| Skill | 하는 일 | 근거 문서 |
| --- | --- | --- |
| `/feature` | 기능 개발 진입점. 관련 문서·코드 탐색 → 정책 질문 → 계획 제시 → 승인 대기를 정해진 순서로 진행하고, 승인되면 확정 명세를 worklog에 저장 | `AGENTS.md` 시작 전 절차 |
| `/api-sync` | BE 컨트롤러·DTO, `docs/api`, FE generated 타입을 대조해 불일치와 수정 대상 보고 | `AGENTS.md` API 정합성 |
| `/db-change` | 스키마 변경 시 `database.md`, ERD, 데이터 사전을 함께 갱신 | `docs/conventions/database.md` |
| `/new-page` | 페이지 파일, `ROUTES`, router 등록, lazy 설정, 반응형 체크리스트 | FE `CLAUDE.md` 6장, FE README |
| `/worklog` | 확정 명세가 담긴 worklog에 구현 결과, AI 활용, 검증 표를 채움 | `docs/worklogs/_template.md` |

`/feature`가 필요한 이유: hook은 구현 단계(편집, 종료)를 강제할 수 있지만, "먼저 질문하고 계획을 보여 준다"는 시작 단계는 지침에만 의존한다. 요청이 짧고 명확해 보이면 AI가 곧바로 구현에 들어갈 수 있으므로, 기능 개발은 `/feature`로 시작하는 것을 팀 약속으로 둔다.

**확정 명세.** `/feature`는 계획이 승인되면 합의 내용을 확정 명세로 정리해 `docs/worklogs/WORK-xxx.md`의 "목표와 완료 기준", "근거와 범위", "계획" 절에 저장한다. 논의와 구현이 같은 세션에서 이어지므로 프롬프트를 따로 만들어 붙여넣을 필요는 없다. 대신 이 명세가 합의 내용을 한눈에 확인하는 문서이자, 세션이 끊겼을 때 "이 명세대로 이어서 진행"하는 기준이 된다.

```markdown
## 확정 명세: 소비기한 임박 알림
- 목표: 소비기한 3일 남은 재료를 오전 9시에 알림
- 정책: 같은 재료는 한 번만 알림, 수신 거부 없음
- 변경 범위: notification, fridge, scheduler / FE 알림 목록
- 완료 기준: 중복 발송 없음, 컴파일·테스트 통과
```

다른 채팅창에서 기능을 먼저 논의했다면 그 결론을 `/feature` 뒤에 붙여넣는다. `/feature`는 이미 정해진 내용은 다시 묻지 않고, 비어 있는 정책과 실제 코드와 충돌하는 부분만 질문한다.

**② 상황별 규칙 skill (작업 내용에 따라 자동 로드).**

| 영역 | Skill | 떼어내는 내용 |
| --- | --- | --- |
| BE | `be-test-writing` | AssertJ 전용, `@DisplayName` 한국어 문장, 메서드 이름 규칙, 컨테이너 베이스 클래스 |
| BE | `be-redis-lock` | 비관적 락, `SETNX` + TTL, ShedLock 사용 기준 |
| BE | `be-kafka-event` | 토픽 이름, payload record, 컨슈머 멱등성 |
| BE | `be-querydsl` | Custom/Impl 분리, fetch join, 벌크 연산 |
| FE | `fe-openapi-client` | 생성 클라이언트 연결 4단계, `clients.ts`, `unwrap` |
| FE | `fe-responsive-a11y` | 모바일 우선 SCSS, 브레이크포인트, 접근성 확인 항목 |
| FE | `fe-theme-scss` | 토큰 사용, antd 스타일 변경 순서, 하드코딩 금지 |

**`CLAUDE.md` 경량화.** 위 내용을 skill로 옮기면 `CLAUDE.md`에는 기술 스택, 금지 사항, 구조, 레이어 원칙만 남는다. 목표 분량은 BE 약 15KB에서 4KB 안팎, FE 약 22KB에서 6KB 안팎이다. 규칙은 skill에만 두고 `CLAUDE.md`에는 "테스트 작성 시 `be-test-writing`을 따른다" 같은 연결만 남겨 중복을 막는다.

## C. Subagents: 구현과 검증의 분리

구현한 AI가 스스로 완료를 판정하지 않도록, 검증을 별도 에이전트에 맡긴다. 검토자는 구현 과정의 대화를 보지 않고 결과물(diff, 코드, 테스트)만 보기 때문에, 자기 작업을 관대하게 평가하는 문제가 줄어든다. 모든 subagent는 사람이 필요할 때 호출한다.

| Subagent | 역할 | 도구 권한 | 출력 |
| --- | --- | --- | --- |
| `be-reviewer` | BE 규칙과 설계 원칙(트랜잭션 경계, 잠금, 이벤트 멱등성, N+1) 기준 리뷰 | 읽기, `git diff` | 판정 · 점수 · 심각도별 지적 |
| `fe-reviewer` | FE 규칙, 상태 관리 위치, 반응형, 접근성 기준 리뷰 | 읽기, `git diff` | 판정 · 점수 · 심각도별 지적 |
| `api-contract-checker` | BE DTO·컨트롤러와 FE 타입·`docs/api`의 불일치만 집중 검사 | 읽기 | 불일치 필드와 수정 대상 파일 목록 |
| `verifier` | 전체 테스트와 빌드를 실제로 실행하고 결과만 보고 | 읽기, Gradle, pnpm | 실행한 명령, 통과·실패 수, 실패 테스트 이름 |

**리뷰 출력 형식.** 리뷰어 둘은 같은 형식을 쓴다.

1. 첫 줄: 판정(머지 가능 / 수정 후 머지 / 머지 보류), 점수 1\~5, 한 문장 이유
2. 심각도별 섹션: 필수 수정(버그, 데이터 손실, 보안) / 권장(잠재 버그, 테스트 누락) / 제안(가독성)
3. 각 항목: 파일:라인 → 문제 → 근거 → 제안
4. 코드로 확정할 수 없는 지적은 "확인 필요"를 붙이고 확인 방법을 적는다

**역할 경계.**

- 리뷰어는 코드를 고치지 않는다. 지적을 받은 메인 에이전트가 수정하고, 반영 여부는 사람이 정한다.
- `verifier`는 해석하지 않고 실행 결과만 보고한다. 실행하지 못한 항목은 "미실행"으로 적는다.
- `/api-sync` skill은 내부적으로 `api-contract-checker`를 호출한다. 규칙 원본은 subagent 정의 파일 하나다.

## 기능 개발 흐름: AS-IS vs TO-BE

같은 요청을 두 구조에서 처리하면, TO-BE에서는 기계적 규칙을 하네스가 맡고 사람은 정책·승인·검증 반영에만 개입한다.

**예시 요청.** "소비기한이 3일 남은 재료를 매일 아침 알림으로 보내 주는 기능을 만들고 싶다." 냉장고, 알림, 스케줄러, Kafka, SSE, FE 화면을 모두 건드리는 기능이다.

| 단계 | AS-IS | TO-BE | 사람의 역할 |
| --- | --- | --- | --- |
| 0. 시작 | BE·FE 규칙 전체(약 37KB)를 통째로 읽음 | SessionStart hook이 브랜치·변경 파일 주입, 가벼운 핵심 지침만 읽음 | 없음 |
| 1. 요구사항 | 지침을 따르면 질문하지만, 바로 구현에 들어갈 수도 있음 | `/feature`가 기획서·도메인 설계·기존 코드를 탐색하고 정책 질문(알림 빈도, 시각, 수신 거부) | 정책 결정 |
| 2. 계획 | 자유 형식 | `/feature`가 단계·변경·검증 표를 제시하고 승인 전까지 대기. 승인되면 확정 명세를 worklog에 저장 | 승인 또는 범위 조정 |
| 3. 구현 | `@Setter`·와일드카드 import가 들어가도 리뷰 전까지 발견 안 됨 | `db-change`·`be-redis-lock`·`be-kafka-event`·`be-test-writing`이 필요할 때 로드. 위반은 편집 직후 hook이 알려 즉시 수정 | 없음 |
| 4. 완료 직전 | AI가 "테스트 통과, 완료"를 스스로 보고 | Stop hook이 컴파일·typecheck를 실행. 실패하면 종료 불가 | 없음 |
| 5. 검증 | 사람이 직접 리뷰하고 FE 타입 불일치는 나중에 발견 | `verifier`가 실제 테스트 결과 보고, `be-reviewer`가 독립 리뷰, `/api-sync`가 FE 영향 범위 보고 | 호출, 지적 반영 판단 |
| 6. 기록 | worklog를 수동 작성 | `/worklog`가 확정 명세에 이어 나머지 절을 채움 | 검토와 수정 |

**보장 수준의 차이.** 3·4단계는 hook이 강제하므로 AI가 어떻게 판단하든 적용된다. 1·2단계는 `/feature`로 시작했을 때만 보장되며, 더 강하게 막으려면 Claude Code의 Plan 모드로 시작해 승인 전 편집을 차단한다.

## 디렉터리 구조: AS-IS vs TO-BE

새로 만드는 것은 루트의 `.claude/` 폴더 하나다. 기존 지침 문서는 그대로 두되, BE·FE `CLAUDE.md`에서 상황별 규칙을 skill로 옮겨 가볍게 만든다.

**AS-IS**

```text
take-care-of-my-fridge/
├── CLAUDE.md                     # 진입점 (AGENTS.md로 연결)
├── AGENTS.md                     # 공통 절차
├── take-care-of-my-fridge-be/
│   └── CLAUDE.md                 # BE 규칙 전체 (약 15KB)
├── take-care-of-my-fridge-fe/
│   └── CLAUDE.md                 # FE 규칙 전체 (약 22KB)
└── docs/                         # 설계·규칙·worklog
```

**TO-BE**

```text
take-care-of-my-fridge/
├── CLAUDE.md                     # 진입점 (변경 없음)
├── AGENTS.md                     # 공통 절차 + 하네스 사용법 한 절 추가
├── .claude/
│   ├── settings.json             # 팀 공용 권한 + hook 등록
│   ├── hooks/
│   │   ├── session-context.sh    # SessionStart: 브랜치·변경 파일 주입
│   │   ├── guard-paths.sh        # PreToolUse: generated/·openapi/·.env 차단
│   │   ├── guard-commands.sh     # PreToolUse: npm·yarn·npx 차단
│   │   ├── check-java-rules.sh   # PostToolUse: 금지 어노테이션·import·단언 감지
│   │   ├── format-fe.sh          # PostToolUse: prettier·eslint
│   │   └── gate-compile.sh       # Stop: 변경 영역 컴파일·typecheck
│   ├── skills/
│   │   ├── feature/              # 기능 개발 진입점
│   │   ├── api-sync/
│   │   ├── db-change/
│   │   ├── new-page/
│   │   ├── worklog/
│   │   ├── be-test-writing/
│   │   ├── be-redis-lock/
│   │   ├── be-kafka-event/
│   │   ├── be-querydsl/
│   │   ├── fe-openapi-client/
│   │   ├── fe-responsive-a11y/
│   │   └── fe-theme-scss/
│   └── agents/
│       ├── be-reviewer.md
│       ├── fe-reviewer.md
│       ├── api-contract-checker.md
│       └── verifier.md
├── take-care-of-my-fridge-be/
│   └── CLAUDE.md                 # 핵심 규칙만 (목표 4KB 안팎)
├── take-care-of-my-fridge-fe/
│   └── CLAUDE.md                 # 핵심 규칙만 (목표 6KB 안팎)
└── docs/                         # 변경 없음
```

`.claude/settings.local.json`은 개인 설정이므로 `.gitignore`에 추가한다.

## 도입 로드맵

약 1주(작업일 4\~5일) 동안 A → B → C 순서로 하네스를 만들고, 남은 기능 1\~2건을 개발하며 실제로 적용해 검증한다. 남은 개발이 적어 로그를 오래 쌓을 필요가 없으므로, 별도의 관찰 기간은 두지 않는다.

| 시점 | 단계 | 작업 |
| --- | --- | --- |
| 1일차 | 가드레일 (A) | settings.json과 hook 6개 작성. 규칙 감지는 경고만, 경로·명령 차단과 컴파일 관문은 즉시 적용 |
| 2~3일차 | Skills와 지침 경량화 (B) | 실행형 skill 5개, 상황별 규칙 skill 7개 작성. BE·FE CLAUDE.md를 핵심 원칙만 남기고 skill 연결로 정리 |
| 4일차 | 검증 subagent (C) | be-reviewer, fe-reviewer, api-contract-checker, verifier 작성. /api-sync와 연결하고 리뷰 출력 형식 통일 |
| 이후 | 남은 기능 1~2건에 적용 | /feature로 시작해 전체 흐름을 실제 기능으로 검증. 결과를 worklog와 효과 측정 표에 기록하고 불편한 규칙 조정 |

단계별 기간은 혼자 작업한다는 가정의 예상치다. 단계 사이 의존성은 하나뿐이다. `/api-sync`가 `api-contract-checker`를 호출하므로, 이 skill은 3단계에서 완성한다.

## 효과 측정 기준

별도의 기준선 측정 기간은 두지 않는다. AS-IS는 이미 있는 PR 리뷰 코멘트와 worklog 약 230건에서 집계하고, TO-BE는 남은 기능 1\~2건을 하네스로 개발하며 기록한다. hook은 실행할 때마다 로그(`.claude/logs/`, 커밋 제외)를 남겨 사례 근거로 쓴다.

| 지표 | 측정 방법 | 목표 |
| --- | --- | --- |
| 리뷰 지적 중 기계적 규칙 위반 건수 | PR 리뷰 코멘트에서 금지 어노테이션·import·패키지 매니저 관련 지적 집계 | 0건에 가깝게 (hook이 먼저 잡음) |
| "완료" 보고 후 컴파일 실패 | 완료 보고 직후 로컬 또는 CI의 컴파일 결과 | 0건 (Stop hook 관문) |
| hook 경고·차단 횟수 | hook 로그 집계 | 기능별 건수와 대표 사례 기록 |
| hook 오탐률 | 경고 중 실제 위반이 아닌 비율 | 오탐이 잦은 패턴은 감지 조건 수정 |
| BE·FE 계약 불일치 발견 시점 | 불일치가 처음 드러난 단계 기록 | PR 이후 → 구현 직후 (`/api-sync`) |
| 항상 읽히는 지침 분량 | BE·FE `CLAUDE.md` 파일 크기 | 약 37KB → 10KB 안팎 |
| worklog 작성 비용 | 작성자 체감 시간, 필수 항목 누락 여부 | 초안 검토만으로 작성 완료 |

기능 개발이 끝나면 짧은 회고를 worklog에 남긴다. 불편했던 hook은 감지 조건이나 규칙을 조정한다.

## 리스크와 대응

가장 큰 리스크는 하네스가 개발 속도를 떨어뜨려 팀이 우회하는 것이다. 그래서 오탐 가능성이 있는 감지는 경고에 머물고, 확실한 규칙만 차단한다.

| 리스크 | 영향 | 대응 |
| --- | --- | --- |
| hook 오탐 (주석·문자열 속 패턴에 반응) | 불필요한 수정, 하네스 불신 | 차단하지 않고 경고만 보냄, 감지 대상을 변경된 줄로 한정, 오탐이 잦은 패턴은 조건 수정 |
| Stop hook 무한 반복 | 같은 오류를 고치지 못해 세션이 끝나지 않음 | 동일 오류 3회 연속 시 사람에게 넘김 |
| 컴파일 대기 시간 | 작업마다 수십 초 지연 | 변경된 영역(BE/FE)만 검사, Gradle daemon 재사용 |
| 규칙이 여러 곳에 흩어짐 | 문서·skill·hook·agent가 서로 어긋남 | 규칙마다 원본 위치를 하나로 정하고 나머지는 링크만 둠 (아래 표) |
| `/feature`를 건너뛰고 바로 구현 | 정책 질문·계획 승인 단계 누락 | 팀 약속으로 명시, 큰 기능은 Plan 모드로 시작 |
| 다른 AI 도구 사용자 | hook·skill·subagent는 Claude Code 기능이라 다른 도구에는 적용되지 않음 | `AGENTS.md`는 도구 중립 공통 절차로 유지 |

**규칙별 원본 위치.**

| 규칙 종류 | 원본 | 다른 곳에서는 |
| --- | --- | --- |
| 공통 작업 절차 | `AGENTS.md` | `/feature`가 참조 |
| 영역별 핵심 원칙 | BE·FE `CLAUDE.md` | 리뷰어가 참조 |
| 상황별 세부 규칙 | `.claude/skills/*` | `CLAUDE.md`에는 연결만 |
| 기계적 금지 규칙 | `.claude/hooks/*` | `CLAUDE.md`에는 "hook이 강제"라고만 표기 |
| 리뷰 기준과 형식 | `.claude/agents/*-reviewer.md` | 없음 |
