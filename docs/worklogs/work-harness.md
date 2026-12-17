# WORK-HARNESS: Claude Code 하네스 도입

상태: 완료 (남은 기능 적용은 이 브랜치 범위 밖, "연결과 남은 작업" 참고) · 작성일: 2026-12-16 · 담당: 하네스(harness)

## 목표와 완료 기준
- 사용자 문제: 문서로만 있던 AI 개발 규칙(`@Setter` 금지, `pnpm`만 사용, `generated/` 수정 금지, 완료 전 테스트 필수 등)을 AI가 스스로 읽고 지키는 데 의존하고 있었다. BE·FE `CLAUDE.md`를 매 세션 통째로 읽었고, 구현한 AI가 완료를 스스로 판정했다. 근거: [하네스 도입 계획서](../harness/harness-plan.md) "AS-IS 진단".
- 확인 가능한 완료 조건: 계획서 "도입 범위"의 A(hook·settings), B(실행형 skill 5개, 상황별 규칙 skill 7개, `CLAUDE.md` 경량화), C(검증 subagent 4개)가 `.claude/`에 있고 동작한다. 계획서 "도입 로드맵"의 마지막 단계(남은 기능 1~2건에 적용, 효과 측정 표 기록)는 이 브랜치 범위 밖이다.

## 근거와 범위
- 요구사항·화면 ID·설계 문서: [docs/harness/harness-plan.md](../harness/harness-plan.md), [docs/harness/review-output.md](../harness/review-output.md). 화면 ID는 해당 없음(제품 기능 변경이 아님).
- 변경할 영역: `.claude/`(settings, hooks, skills, agents, tools), `AGENTS.md`, BE·FE `CLAUDE.md`, `docs/conventions/backend.md`·`frontend.md`, `docs/testing/db-test-guide.md`, FE `README.md`, `.gitignore`, BE `gradlew` 실행 권한.
- 다른 도메인 영향·기존 승인 범위: 애플리케이션 코드(BE `src/`, FE `src/`)는 바꾸지 않았다. 승인 범위는 계획서를 기준으로 한다.
- 미정 정책·가정: 효과 측정은 남은 기능을 `/feature`로 개발할 때 기록한다. 대상 기능과 일정은 미정.

## 계획
계획서 "도입 로드맵"을 따랐다. 이 worklog는 계획 승인 시점이 아니라 완료 후 `/worklog`로 만들었다.

| 단계 | 변경 | 검증 |
|---|---|---|
| 1. 가드레일 (A) | settings.json, hook(세션 컨텍스트, 경로·명령 차단, Java 규칙 경고, FE 포맷, 컴파일 관문) | hook 테스트 스크립트, 실제 세션 차단 시험 |
| 2. Skills와 지침 경량화 (B) | 실행형 skill 5개, 상황별 규칙 skill 7개, BE·FE `CLAUDE.md` 정리 | 규칙 보존 대조 스크립트, skill 호출 시험 |
| 3. 검증 subagent (C) | be-reviewer, fe-reviewer, api-contract-checker, verifier, `/api-sync`·`/feature` 연결 | 위반·실패를 넣은 시험, verifier 실제 실행 |
| 4. 남은 기능에 적용 | 범위 밖 (이 브랜치에서 하지 않음) | 해당 없음 |

## AI 활용과 개발자 판단
- AI에 맡긴 작업·핵심 지시: 단계별 계획 작성, hook·skill·subagent 구현, 테스트 스크립트 작성, 규칙 이동과 대조. 각 단계는 계획을 먼저 받고 개발자가 검토·승인한 뒤 구현했다.
- 제안 중 채택한 내용과 이유:
  - 게이트 전체 상한 5회 추가 → 채택. 오류가 매번 달라도 무한 반복을 막는다.
  - 개발자가 정한 것:
    - CI 자동 리뷰 제외: 필요 없는 코드까지 리뷰하는 낭비라 기존 `@claude` 수동 호출을 유지한다.
    - 패턴 검사 hook은 기간 없이 항상 경고만: 주석·문자열 오탐으로 작업이 멈추지 않게 한다.
    - 로드맵 5주 → 약 1주: 혼자 남은 기능 1~2건만 개발하는 상황이다.
    - 규칙 원본은 한 곳에만: skill에 규칙을 복사하지 않는다. `/api-sync` 도메인 목록은 고정하지 않고 일반 규칙으로 둔다. 리뷰 형식은 `review-output.md` 한 곳에 둔다.
    - `.env` 정책: `.env.example`은 편집 허용, `.env.production`은 읽기만, 나머지는 읽기·편집 차단, Bash로 읽는 것도 차단한다.
    - `CLAUDE.md`는 크기보다 규칙 보존을 우선한다.
    - Redisson은 금지가 아니라 권장으로 표현한다.
    - 작업 단위 리뷰: `/feature` 끝에 verifier → 리뷰어 순으로 호출하고, 반영은 개발자가 고른 것만 한다.
- 수정·보류한 제안과 이유:
  - 패턴 hook을 2주 경고 후 차단으로 전환 → 보류. 항상 경고만 둔다.
  - 리뷰 형식을 두 리뷰어 파일에 복사 → 보류. 한 곳(`review-output.md`)에 둔다.
  - `/feature`가 승인 후 명세만 저장하고 멈춤 → 수정. 승인 후 바로 구현하고, "명세만 저장해"는 선택으로 둔다.
  - 추가 skill 후보(`be-api-response`, `fe-tanstack-query`, `fe-auth-session`) → 보류.
- 개발자가 확인한 근거: 각 단계 계획 검토, 실제 세션에서의 차단·경고·자동 호출 시험 결과, 커밋 전 `git diff`.

대화 전체나 내부 추론 대신 실제 요청·결과·검토 판단을 요약합니다.

## 구현 결과
`git diff dev...HEAD --stat` 기준 39개 파일, 2957줄 추가, 87줄 삭제(이 worklog 작성 전 기준). 이 worklog와 함께 `verifier.md`를 고쳤다.

**A. Hooks와 settings**
- `.claude/settings.json`: 팀 공용 권한과 hook 등록.
- `.claude/hooks/session-context.sh`: 세션 시작 시 브랜치, 커밋 전 변경 파일, 최근 worklog를 주입.
- `.claude/hooks/guard-paths.sh`: FE `generated/**`·`openapi/**`와 env 파일 편집·읽기 차단(`.env.example`은 허용, `.env.production`은 읽기만 허용).
- `.claude/hooks/guard-commands.sh`: `npm`·`yarn`·`npx`와 env 파일을 읽는 명령 차단. heredoc 본문을 명령으로 읽던 문제를 `eca643da`에서 고침.
- `.claude/hooks/check-java-rules.sh`: Java 편집 후 금지 어노테이션·필드 `@Autowired`·와일드카드 import·JUnit 단언 경고.
- `.claude/hooks/format-fe.sh`: FE `.ts`·`.tsx`·`.scss` 편집 후 prettier 적용, eslint 결과 알림.
- `.claude/hooks/gate-compile.sh`: 응답 종료 전 바뀐 영역만 BE `compileJava compileTestJava`, FE `pnpm typecheck`. 같은 오류로 3회 연속 실패하거나, 오류와 상관없이 연속 차단이 5회가 되면 사람에게 넘김.
- `.claude/hooks/lib/common.sh`, `.claude/hooks/test-hooks.sh`: 공통 함수와 hook 테스트.
- `.gitignore`: `.claude/settings.local.json`, `.claude/logs/` 제외.
- BE `gradlew`: 실행 권한 추가(`18fb78eb`).

**B. Skills와 지침 경량화**
- 실행형 skill: `feature`, `api-sync`, `db-change`, `new-page`, `worklog`.
- 상황별 규칙 skill: `be-test-writing`, `be-redis-lock`, `be-kafka-event`, `be-querydsl`, `fe-openapi-client`, `fe-responsive-a11y`, `fe-theme-scss`.
- BE·FE `CLAUDE.md`: 상황별 규칙을 skill로 옮기고 연결만 남김. `1ea0ab1a`에서 상시 규칙을 `CLAUDE.md`로 옮기고 규칙 원본 위치를 정리함.
- `AGENTS.md`: "하네스 사용법" 절 추가(skill·subagent·hook 표, 호출 방법, `/feature` 흐름).
- `docs/conventions/backend.md`·`frontend.md`: 기준본을 "핵심 원칙"으로 바꾸고 상황별 규칙의 원본이 skill이라고 명시.
- `docs/testing/db-test-guide.md`: 가리키는 곳을 BE `CLAUDE.md` 6장에서 `be-test-writing` skill로 수정.
- FE `README.md`: 새 페이지 추가 예시를 실제 router 구조(`src/pages/<영역>/`, `RequireAuth`)에 맞춤(`a6c3204a`).
- `.claude/tools/rule-check.py`: 규칙을 옮긴 뒤 누락·중복을 대조하는 스크립트(`a7a97f1d`).

**C. 검증 subagent**
- `.claude/agents/be-reviewer.md`, `fe-reviewer.md`, `api-contract-checker.md`, `verifier.md`.
- `.claude/hooks/agent-bash-allowlist.sh`: agent별 허용 명령 강제(리뷰어·checker는 `git diff`·`git log`만, verifier는 테스트·빌드 명령만).
- `.claude/tools/junit-failures.py`: verifier가 JUnit 결과 파일에서 테스트 수와 실패 목록을 집계. 실패 목록 잘림(`93131fee`), 통과 시 테스트 수 미보고(`49444e3c`)를 고침.
- `docs/harness/review-output.md`: 리뷰 출력 형식 원본.
- `/feature`에 verifier → 리뷰어 → 반영 선택 → `/worklog` 흐름 연결(`0fd9604c`).
- `verifier.md`(이번 수정, `71d7b1dd`): 영역 `CLAUDE.md`는 Read로 읽는다고 명시. 이 세션의 BE 검증에서 verifier가 `grep … | head`로 "완료 전" 절을 읽으려다 allowlist에 막혔기 때문.

**계획과 달라진 점**
- 계획서 디렉터리 구조에 없던 파일을 추가: `agent-bash-allowlist.sh`, `test-hooks.sh`, `lib/common.sh`, `.claude/tools/rule-check.py`, `.claude/tools/junit-failures.py`, `docs/harness/review-output.md`.
- `CLAUDE.md` 분량: BE 14,733B → 12,145B, FE 22,035B → 18,331B(합계 약 36.8KB → 30.5KB, `wc -c` 기준). 계획서 목표(BE 4KB, FE 6KB 안팎, 합계 10KB 안팎)에 못 미친다. 4단계 계획 때 이미 계획서의 skill 7개 범위로는 목표에 닿지 않는다고 계산됐고(예상 BE 11.5KB, FE 16.5KB), 크기보다 규칙 보존을 우선하기로 정했다. 이후 상시 규칙 이동·머리말 정리·링크 추가로 조금 늘어났다.
- 계획서는 확정 명세를 `docs/worklogs/WORK-xxx.md`에 저장한다고 했지만, 실제 worklog 파일명은 `work-<slug>.md` 형식이다(이 파일 포함).
- 로드맵을 5주에서 약 1주로 줄였다(위 "개발자가 정한 것").

**API·DB 변경**: 없음.

## 검증
| 명령·시나리오 | 실행 환경·조건 | 통과/실패/미실행 | 근거 |
|---|---|---|---|
| `./gradlew clean compileJava compileTestJava --console=plain` (verifier) | 로컬, BE, `chore/harness` 작업 트리 clean | 통과 | `BUILD SUCCESSFUL in 8s`. deprecated API Note 2건(`ErrorCode.java`, `ApiResponseTest.java`), unchecked Note 1건 |
| `./gradlew test --console=plain --continue` (verifier) | 로컬, BE, Testcontainers | 통과 | `BUILD SUCCESSFUL in 1m 48s`. 결과 파일 355개, 테스트 2472, 실패 0, 오류 0, 건너뜀 4 |
| `bash .claude/hooks/test-hooks.sh` | 로컬, 이 세션, `verifier.md` 수정 전 | 통과 | 종료 코드 0, `합계: PASS 508 / FAIL 0` |
| `python3 .claude/tools/rule-check.py` | 로컬, 이 세션, `verifier.md` 수정 전 | 통과 | 종료 코드 0, `지운 줄 중 어느 규칙에도 대응하지 않는 줄: 없음`, `결과: 문제 없음` |
| FE 완료 전 명령(FE `CLAUDE.md`) | 이 세션에서 실행하지 않음. FE 변경은 `CLAUDE.md`·`README.md` 문서뿐 | 미실행 | 없음 |
| be-reviewer 리뷰 | `dev...HEAD` | 해당 없음 | 해당 없음: 애플리케이션 코드 변경 없음 |
| fe-reviewer 리뷰 | `dev...HEAD` | 해당 없음 | 해당 없음: 애플리케이션 코드 변경 없음 |

**이전 세션에서 확인한 시험.** 아래는 개발자가 이전 세션에서 확인한 결과이며, 이 세션에서 다시 실행하지 않았다.
- hook 차단: 실제 세션에서 `generated/` 편집, `npm install`, `cat .env`가 모두 차단됨. SessionStart 주입 확인.
- 상황별 skill 자동 호출 3건: `be-test-writing`, `fe-openapi-client`, `fe-theme-scss`+`fe-responsive-a11y`가 모두 이름을 말하지 않아도 불림.
- `/feature` 시험: "장바구니 수 배지"가 이미 구현돼 있음을 코드·명세·기존 worklog 근거로 찾아내고 구현하지 않음.
- `/api-sync cart`: 실제 불일치 2건 발견(POST 201 응답이 스펙에 없음, FE `cart/api.ts`가 생성 클라이언트 대신 타입 직접 정의). 범위 밖이라 보류.
- `/db-change` 시험: 승인 전 멈춤, COMMENT 필수 규칙과 history SQL 필요성 지적.
- be-reviewer 시험: 넣은 위반 3건을 모두 필수 수정으로 잡음. 패턴 hook이 못 잡는 트랜잭션 누락(읽기 전용 트랜잭션에서 INSERT 실패)까지 잡음.
- 리뷰어 첫 리뷰: `CLAUDE.md` "기준본" 문구와 skill "원본" 문구 충돌을 찾아냄 → `1ea0ab1a`에서 수정.
- 컴파일 관문: 시험 중 테스트 컴파일이 깨지자 Stop hook이 종료를 막음.
- verifier 시험: 일부러 넣은 실패(`PageResponseTest` expected 4 but was 3)를 정확히 보고. Docker가 꺼져 있을 때 84건 실패를 해석 없이 보고.

## 연결과 남은 작업
- 실제 커밋·PR: 커밋 `87ceb6a4`, `4cc2f94a`, `18fb78eb`, `f8561c13`, `029bce91`, `0456ca6c`, `f70fe07c`, `a6c3204a`, `eca643da`, `0fd9604c`, `1ea0ab1a`, `a7a97f1d`, `93131fee`, `49444e3c`, `71d7b1dd`(`chore/harness`). `71d7b1dd`는 이 worklog와 `verifier.md` 수정. PR 없음.
- 테스트·화면 증거: 위 "검증" 표와 "이전 세션에서 확인한 시험". 화면 증거는 해당 없음.
- 관련 결정(도메인 문서 변경 이력)·문제 기록: [하네스 도입 계획서](../harness/harness-plan.md). 문제 기록 없음.
- 운영 메모: hook(`settings.json`)은 세션 중간에 고쳐도 대부분 바로 반영되지만, subagent 정의(`.claude/agents/`)는 새 세션부터 반영된다. 이번 `verifier.md` 수정도 새 세션부터 적용된다.
- 미검증·결정 대기 항목:
  - 결정됨: `CLAUDE.md` 분량은 이대로 받아들이고, 계획서 목표는 나중에 실제 결과로 고친다.
  - 결정됨: 효과 측정은 남은 기능을 `/feature`로 개발할 때 기록한다.
  - 결정·반영됨: verifier의 파이프 명령 문제는 `verifier.md`에 "`CLAUDE.md`는 Read로 읽는다"를 추가해 고쳤다. 새 세션에서 verifier를 다시 불러 확인하지는 않았다.
  - 남은 작업(범위 밖): 남은 기능 1~2건에 하네스 적용, 계획서 분량 목표 수정.
  - 보류: `/api-sync cart`에서 찾은 불일치 2건.
