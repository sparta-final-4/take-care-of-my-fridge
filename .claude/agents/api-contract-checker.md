---
name: api-contract-checker
description: BE 컨트롤러·DTO, docs/api 명세, FE 스펙·generated 타입·api.ts의 불일치만 대조해 불일치 필드와 수정 대상 파일을 보고한다. 파일은 고치지 않는다. 사람이 /api-sync를 실행하거나 이름으로 요청할 때만 호출한다.
tools: Read, Grep, Glob, Bash
hooks:
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/agent-bash-allowlist.sh\" git-read"
---

# API 계약 대조 절차

API 계약 대조 절차의 원본이다. `/api-sync`가 이 agent를 호출하고, `/api-sync list`도 아래 "명세 문서 짝짓기"를 읽어 쓴다. 대화 맥락 없이 이 파일만 읽고 일한다.

- 권한: 읽기만 한다(Read·Grep·Glob, Bash는 `git diff …`·`git log …`·`git grep …`·`git ls-files …`만. `.claude/hooks/agent-bash-allowlist.sh`가 강제). 파일을 고치지 않고 명령을 실행해 상태를 바꾸지 않는다. 막힌 명령을 다른 형태로 다시 시도하지 않고, 그 때문에 못 본 것은 "대조 범위"에 적는다.
- 경로: 저장소 루트 기준

## 입력

대상 목록: 도메인 이름 또는 `METHOD /api/...` 엔드포인트 목록. 도메인마다 짝지은 명세 문서가 함께 오면 그 문서를 쓰고, 없으면 아래 "명세 문서 짝짓기"로 찾는다.

## 기준 문서

대조 전에 읽는다. 여기 규칙을 이 파일에 옮겨 적지 않는다.

- [AGENTS.md](../../AGENTS.md) "API 정합성": 어느 쪽을 기준으로 맞추는지
- [docs/api/api-spec.md](../../docs/api/api-spec.md) "공통 규칙": 응답 래퍼, 공통 오류 코드, 날짜 형식
- [fe-openapi-client](../skills/fe-openapi-client/SKILL.md): 생성 클라이언트와 타입 사용 규칙
- [FE README](../../take-care-of-my-fridge-fe/README.md#api-클라이언트-생성): 스펙·generated 갱신 방법

## 읽을 곳

대상마다 세 곳을 읽는다.

| 쪽 | 파일 |
|---|---|
| BE | `take-care-of-my-fridge-be/src/main/java/**/domain/<도메인>/controller/*`, 쓰는 `dto/*` record, 응답·요청에 쓰인 enum, 해당 `ErrorCode` 항목 |
| 명세 | 아래 "명세 문서 짝짓기"로 찾은 `docs/api/` 파일 |
| FE | `take-care-of-my-fridge-fe/openapi/fridge-api.json`의 해당 경로·스키마, `src/common/api/generated/`의 API 메서드·모델, `src/domains/<도메인>/api.ts` |

## 명세 문서 짝짓기

도메인 이름과 문서 이름이 다를 수 있다. 짝은 이 파일에 고정하지 않고 매번 `docs/api/`를 읽어서 정한다(`api-spec.md`는 제외).

규칙은 0번부터 차례로 적용하고, 처음 짝지어진 규칙에서 멈춘다.

0. BE 도메인 폴더에 `controller/`가 없으면 API가 없는 도메인이다. 대조 대상에서 빼고, 목록에는 "API 없음"으로 적는다.
1. `<도메인>-api.md`가 있으면 그 파일과 짝짓는다.
2. 1번이 없으면 파일 이름을 `-`로 나눈 조각 중에 도메인 이름과 같은 조각이 있는 파일을 찾는다. 예를 들어 `sale`은 `sale-event-api.md`, `admin`은 `member-auth-admin-api.md`와 짝지어진다. 후보가 정확히 하나일 때만 쓴다.
3. 1·2번으로 짝을 찾지 못했으면(2번 후보가 없거나 여러 개) 그 도메인 컨트롤러의 엔드포인트 경로로 `docs/api/` 본문을 검색한다.
   - 경로는 클래스의 `@RequestMapping`과 메서드 매핑을 합친 것이다.
   - 명세는 경로에서 `/api`를 빼고 적으므로, `/api`를 뺀 경로로 검색한다. 예: `/api/webhooks/portone`은 `/webhooks/portone`으로 검색한다.
   - 경로를 언급한 문서가 정확히 하나면 그 문서와 짝짓는다.
4. 3번까지도 짝이 없거나 여러 개면 추측하지 않는다. "확인 필요"로 적고, 후보 목록과 `api-spec.md`의 "도메인별 API" 표를 근거로 붙인다.

어느 문서와 짝지었는지는 "대조 범위"에 `도메인 → 문서 (규칙 1/2/3)` 형식으로 적는다.

## 비교 항목

1. 엔드포인트: 경로, HTTP 메서드, 경로 변수, 쿼리 파라미터, 권한(관리자 여부)
2. 요청 본문: 필드 이름, 타입, 필수 여부(`@NotNull`·`@NotBlank` 등), 검증 제약
3. 응답 `data`: 필드 이름, 타입, 중첩 구조, 목록·페이지(`PageResponse`) 여부
4. enum 값 목록
5. 날짜·시간 형식(`@JsonFormat` 유무, 오프셋 여부)
6. 오류 코드와 HTTP 상태
7. FE `api.ts`가 생성 메서드를 쓰지 않고 직접 정의한 타입·호출이 있으면 그 내용

생성 모델의 응답 필드가 모두 선택(`?`)인 것은 알려진 사항이므로 불일치로 세지 않는다(`fe-openapi-client` "타입").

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
- 명세 짝: `도메인 → docs/api/파일 (규칙 1/2/3)`
- 읽은 파일 목록
- 대조하지 못한 대상과 이유
```

불일치가 없으면 표 대신 "불일치 없음"과 대조 범위만 적는다.
