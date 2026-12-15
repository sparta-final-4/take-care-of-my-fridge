# 공통 작업 지침

이 문서는 프로젝트 내 AI 보조 개발의 공통 절차입니다. 사용자 요청과 작업 범위를 먼저 확인합니다.

## 시작 전

1. [기획서](docs/requirements/project-plan.md)에서 목표, 담당 범위, 미결정 사항을 확인합니다.
2. 작업 디렉터리의 AGENTS.md와 연결된 규칙을 읽습니다.
3. 관련 화면·도메인·API·DB 문서와 기존 코드를 확인합니다. 예정 경로가 없으면 구현된 것으로 가정하지 않습니다.
4. 가정, 변경 범위, 구현 순서, 검증 기준을 짧게 제시합니다. 구현 결과를 바꾸는 불명확한 정책은 질문합니다.
5. 기존 작업·변경을 보존하고, 필요한 파일만 수정합니다.

## 적용 범위

- 문서 작성: [문서 규칙](docs/conventions/documentation-standard.md)
- DB 설계: [DB 규칙](docs/conventions/database.md)
- 협업: [Git 규칙](docs/conventions/git.md)
- 하위 가이드는 해당 영역의 세부 구현을 정합니다. 공통 변경 범위·검증 보고 원칙과 충돌하면 임의로 무시하지 말고 충돌을 알립니다.

## 변경 범위

- 현재 작업 도메인 외 코드 수정은 최소화합니다. 필요하면 사유와 범위를 설명하고 사전 승인을 받습니다. 사용자가 이미 승인한 범위는 다시 묻지 않습니다.
- 반대편 영역의 요청하지 않은 리팩터링, 불필요한 파일 이동·의존성 추가를 하지 않습니다.
- 새 라이브러리 도입은 기존 승인 여부를 확인합니다. 기존 버전을 임의로 올리지 않습니다.
- 기존 구현을 검색해 재사용하고, 미래를 위한 추상화·옵션을 추가하지 않습니다.

## 작업별 읽기 경로

| 작업        | 추가로 읽을 자료                                        |
| ----------- | ------------------------------------------------------- |
| 화면 구현   | screens.md의 해당 화면, frontend.md, 해당 API           |
| 도메인 구현 | 해당 도메인 설계, backend.md, 관련 DB·API               |
| API 변경    | api-spec.md, 실제 컨트롤러·DTO·직렬화 설정, 프론트 타입 |
| DB 변경     | database.md, erd.md, data-dictionary.md, 관련 도메인    |
| 오류 수정   | 재현 조건, 기존 테스트, 관련 작업·문제 기록             |

위 파일은 `docs/` 아래에 있습니다: 화면은 `docs/requirements/`, 규칙(frontend·backend·database)은 `docs/conventions/`, API는 `docs/api/`, ERD·데이터 사전은 `docs/database/`, 도메인 설계는 `docs/architecture/domains/`.

## API 정합성

코드가 없는 단계에서는 합의된 API 계약을 기준으로 구현합니다. 구현 후에는 명세·백엔드 DTO·프론트 타입을 대조합니다. 의도한 백엔드 계약이 확인되면 프론트 타입을 맞춥니다. 정책 충돌을 코드 존재만으로 확정하지 않습니다.

## 완료 조건

- 요청된 동작과 예외 흐름을 확인합니다.
- 도구·설정이 없어서 실행하지 못하면 미실행으로 기록합니다. 코드 작업은 검증 대기 상태로 보고합니다.
- 문서만 바꾼 경우 링크·용어·상태·계약 일관성을 검사합니다. 애플리케이션 테스트를 통과했다고 보고하지 않습니다.
- 관련 명세를 갱신하고 의미 있는 작업 단위로 [작업 기록](docs/worklogs/_template.md)을 남깁니다.

## 결과 보고

변경 파일과 이유, 실제 검증 명령·결과, 미검증 항목, 관련 문서 변경, 남은 결정 사항을 보고합니다. 가상의 커밋·PR·테스트 결과·성능 수치를 만들지 않습니다.

## 하네스 사용법

Claude Code 하네스는 `.claude/`에 있습니다. 규칙 원본은 한 곳에만 둡니다. 핵심 원칙은 CLAUDE.md에 두고, 상황별 세부 규칙은 skill에 둡니다.

**실행형 skill (사람이 호출)**

| 명령 | 언제 |
|---|---|
| `/feature <기능 설명>` | 기능 개발을 시작할 때. 탐색 → 정책 질문 → 계획 승인 → worklog에 확정 명세 저장 → 구현 |
| `/api-sync [도메인\|엔드포인트\|list]` | BE·명세·FE 타입이 맞는지 대조할 때. `list`는 도메인과 API 문서 짝만 보여 줌 |
| `/db-change [변경 내용]` | 테이블·칼럼을 바꿀 때. DB 문서와 운영 DB용 SQL 초안 갱신 |
| `/new-page [이름] [경로] …` | FE 페이지를 추가할 때 |
| `/worklog [경로\|작업명]` | 작업 기록을 채울 때 |

**상황별 규칙 skill (작업에 맞으면 Claude가 스스로 로드)**

| 영역 | skill | 로드되는 작업 |
|---|---|---|
| BE | `be-test-writing` | 테스트 코드 작성·수정 |
| BE | `be-redis-lock` | Redis 키·캐시·TTL, 잠금 |
| BE | `be-kafka-event` | Kafka 토픽·이벤트·컨슈머 |
| BE | `be-querydsl` | Repository, QueryDSL, fetch join, 벌크 연산 |
| FE | `fe-openapi-client` | API 연결, `api.ts`·타입·생성 클라이언트 |
| FE | `fe-responsive-a11y` | 화면·컴포넌트 작성, 레이아웃 변경 |
| FE | `fe-theme-scss` | SCSS·antd 테마·스타일 |

**hook (`.claude/settings.json`에 등록, 자동 실행)**

| 시점 | 하는 일 | 방식 |
|---|---|---|
| 세션 시작 | 현재 브랜치, 커밋 전 변경 파일, 최근 worklog를 컨텍스트에 넣음 | 막지 않음 |
| 파일 편집 전 | `take-care-of-my-fridge-fe/src/common/api/generated/**`·`take-care-of-my-fridge-fe/openapi/**` 편집 | 차단 (`pnpm oag:generate`로만 갱신) |
| 파일 읽기·편집 전 | env 파일: `.env.example`은 읽기·편집 가능, `.env.production`은 읽기만 가능, 그 밖의 `.env`·`.env.*`는 읽기·편집 모두 차단 | 차단 |
| 명령 실행 전 | `npm`·`yarn`·`npx` 실행, `cat`·`grep` 등으로 차단 대상 env 파일 읽기 | 차단 (`pnpm`·`pnpm exec` 안내) |
| Java 편집 후 | 새로 넣은 줄의 `@Setter`·`@Data`·`@AllArgsConstructor`·필드 `@Autowired`·와일드카드 import·JUnit 단언 | 경고 (오탐 가능성이 있어 막지 않음) |
| FE 편집 후 | 바꾼 `.ts`·`.tsx`·`.scss`에 prettier 적용, eslint 결과 알림 | 자동 포맷 + 경고 |
| 응답 종료 전 | 바뀐 영역만 BE `compileJava compileTestJava`, FE `pnpm typecheck` | 실패하면 종료 불가. 같은 오류로 3회 실패하면 사람에게 넘김 |

전체 테스트(`./gradlew test`, `pnpm test`)는 hook이 돌리지 않습니다. 영역 CLAUDE.md의 "완료 전" 명령으로 직접 실행합니다.
