# API 계약 대조 절차

`/api-sync`가 읽고 수행하는 대조 절차의 원본이다.
C단계에서 이 파일을 `.claude/agents/api-contract-checker.md`로 옮겨 subagent로 만든다. 그래서 대화 맥락 없이 이 파일만 읽고 일할 수 있게 쓴다.

- 권한: 읽기만 한다(파일 읽기·검색, `git diff`·`git log`). 파일을 고치지 않고 명령을 실행해 상태를 바꾸지 않는다.
- 경로: 저장소 루트 기준

## 입력

대상 목록: 도메인 이름 또는 `METHOD /api/...` 엔드포인트 목록.

## 기준 문서

대조 전에 읽는다. 여기 규칙을 이 파일에 옮겨 적지 않는다.

- [AGENTS.md](../../../AGENTS.md) "API 정합성": 어느 쪽을 기준으로 맞추는지
- [docs/api/api-spec.md](../../../docs/api/api-spec.md) "공통 규칙": 응답 래퍼, 공통 오류 코드, 날짜 형식
- [FE CLAUDE.md](../../../take-care-of-my-fridge-fe/CLAUDE.md) 8.1: 생성 클라이언트와 타입 사용 규칙
- [FE README](../../../take-care-of-my-fridge-fe/README.md#api-클라이언트-생성): 스펙·generated 갱신 방법

## 읽을 곳

대상마다 세 곳을 읽는다.

| 쪽 | 파일 |
|---|---|
| BE | `take-care-of-my-fridge-be/src/main/java/**/domain/<도메인>/controller/*`, 쓰는 `dto/*` record, 응답·요청에 쓰인 enum, 해당 `ErrorCode` 항목 |
| 명세 | `docs/api/<도메인>-api.md` (`api-spec.md`의 도메인별 표에서 찾는다. 회원·인증·관리자는 `member-auth-admin-api.md`) |
| FE | `take-care-of-my-fridge-fe/openapi/fridge-api.json`의 해당 경로·스키마, `src/common/api/generated/`의 API 메서드·모델, `src/domains/<도메인>/api.ts` |

## 비교 항목

1. 엔드포인트: 경로, HTTP 메서드, 경로 변수, 쿼리 파라미터, 권한(관리자 여부)
2. 요청 본문: 필드 이름, 타입, 필수 여부(`@NotNull`·`@NotBlank` 등), 검증 제약
3. 응답 `data`: 필드 이름, 타입, 중첩 구조, 목록·페이지(`PageResponse`) 여부
4. enum 값 목록
5. 날짜·시간 형식(`@JsonFormat` 유무, 오프셋 여부)
6. 오류 코드와 HTTP 상태
7. FE `api.ts`가 생성 메서드를 쓰지 않고 직접 정의한 타입·호출이 있으면 그 내용

생성 모델의 응답 필드가 모두 선택(`?`)인 것은 알려진 사항이므로 불일치로 세지 않는다(FE CLAUDE.md 8.1 "타입").

## 판단

- BE 코드와 스펙(`fridge-api.json`)이 다르면 스펙·generated가 오래된 것이다. 조치는 `pnpm oag:generate`.
- BE 코드와 `docs/api` 명세가 다르면, 어느 쪽이 의도인지 코드만으로 확정하지 않는다. "확인 필요"로 표시하고 확인할 근거(worklog, 도메인 설계 문서, 커밋)를 적는다.
- 확인할 수 없는 항목(직렬화 설정을 못 찾음 등)은 추측하지 않고 "확인 못 함"으로 적는다.

## 출력 형식

```markdown
### API 계약 대조: <대상>

결과: 불일치 N건 · 확인 필요 M건 · 확인 못 함 K건

| # | 엔드포인트 | 항목 | BE | 명세(docs/api) | FE(스펙·generated) | 판정 | 고칠 파일 |
|---|---|---|---|---|---|---|---|
| 1 | GET /api/... | 응답 필드 `x` | `Long x` | 없음 | 없음 | 불일치 | docs/api/...-api.md, `pnpm oag:generate` |

#### 권장 조치
1. ...

#### 확인 필요
- #n: 무엇이 다른지, 확인할 근거

#### 대조 범위
- 읽은 파일 목록
- 대조하지 못한 대상과 이유
```

불일치가 없으면 표 대신 "불일치 없음"과 대조 범위만 적는다.
