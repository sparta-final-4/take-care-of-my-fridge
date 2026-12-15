---
name: api-sync
description: BE 컨트롤러·DTO, docs/api 명세, FE 스펙·generated 타입을 대조해 불일치와 수정 대상을 보고한다. 파일은 고치지 않는다.
disable-model-invocation: true
argument-hint: "[list | 도메인 | 엔드포인트] (list: 도메인 목록만, 생략: 이번 브랜치 변경분)"
---

# /api-sync

API 계약을 대조한다. 경로는 저장소 루트 기준이다. 근거는 [AGENTS.md](../../../AGENTS.md) "API 정합성"이다.

입력: $ARGUMENTS

## 0. list

입력이 `list` 하나뿐이면 대조하지 않는다. 도메인 목록만 보여 주고 끝낸다. 목록은 이 파일에 적어 두지 않고 호출할 때마다 폴더를 읽어서 만든다.

1. 다음 세 곳의 폴더·파일 이름을 읽는다.
   - BE: `take-care-of-my-fridge-be/src/main/java/**/domain/` 아래 폴더
   - 명세: `docs/api/*-api.md`
   - FE: `take-care-of-my-fridge-fe/src/domains/` 아래 폴더
2. 도메인마다 명세를 [api-contract-checker](../../agents/api-contract-checker.md)의 "명세 문서 짝짓기" 규칙으로 찾는다.
3. 표로 보여 준다. 행은 BE 도메인 이름순이고, BE에 없는 FE 도메인은 그 뒤에 붙인다.

   | 도메인 | API 문서 | FE domains 폴더 |
   |---|---|---|
   | `<도메인>` | `<문서>` (규칙 1/2/3), API 없음, 확인 필요: 후보 … | `<폴더>` 또는 없음 |

   - API 문서 칸에는 짝지을 때 쓴 규칙을 함께 적는다.
   - 규칙 0에 해당하면 "API 없음", 규칙 4에 해당하면 "확인 필요"로 적고 후보를 함께 적는다.
   - FE 폴더가 없으면 "없음"으로 적는다.
4. 어떤 도메인과도 짝지어지지 않은 `docs/api/` 문서가 있으면 표 아래에 적는다.
5. "확인 필요"인 행은 어느 문서와 짝지을지 사용자에게 한 번에 묻는다.

## 1. 대상 정하기

- 입력이 있으면 그 도메인(예: `cart`)이나 엔드포인트(예: `POST /api/cart/items`)가 대상이다.
- 도메인의 명세는 [api-contract-checker](../../agents/api-contract-checker.md)의 "명세 문서 짝짓기" 규칙으로 찾는다. "API 없음"인 도메인은 대조하지 않는다고 알린다. "확인 필요"면 대조를 시작하기 전에 사용자에게 묻는다.
- 없으면 이번 브랜치에서 바뀐 BE 컨트롤러·DTO가 대상이다.
  - `git diff --name-only dev...HEAD -- take-care-of-my-fridge-be/src/main` 와 `git status --short`에서 `controller/`·`dto/` 파일을 고른다.
  - 고를 것이 없으면 대상이 없다고 알리고 도메인을 묻는다.
- 대상 목록(도메인, 엔드포인트, 짝지은 명세 문서)을 한 줄로 보여 준다.

## 2. 대조 실행

`api-contract-checker` subagent를 1단계의 대상 목록으로 호출한다. 절차·입력·출력 형식의 원본은 [api-contract-checker](../../agents/api-contract-checker.md)다.

- 넘기는 것: 대상 목록(도메인 또는 `METHOD /api/...`)과 1단계에서 짝지은 명세 문서
- 받은 결과는 고치거나 줄이지 않고 3단계로 넘긴다.
- subagent를 쓸 수 없는 환경이면 그 파일을 읽고 절차를 직접 수행한다. 이때 보고 첫 줄에 "subagent 없이 직접 대조"라고 적는다.

## 3. 보고

- api-contract-checker의 출력 형식 그대로 보여 준다.
- 파일은 고치지 않는다. 고칠지와 어느 쪽에 맞출지는 사용자가 정한다.
- 사용자가 고치라고 하면, 고칠 파일의 영역 규칙을 따른다. `openapi/`와 `generated/`는 손으로 고치지 않는다([FE README](../../../take-care-of-my-fridge-fe/README.md#api-클라이언트-생성)).
