---
name: api-sync
description: BE 컨트롤러·DTO, docs/api 명세, FE 스펙·generated 타입을 대조해 불일치와 수정 대상을 보고한다. 파일은 고치지 않는다.
disable-model-invocation: true
argument-hint: "[도메인 또는 엔드포인트, 생략하면 이번 브랜치 변경분]"
---

# /api-sync

API 계약을 대조한다. 경로는 저장소 루트 기준이다. 근거는 [AGENTS.md](../../../AGENTS.md) "API 정합성"이다.

입력: $ARGUMENTS

## 1. 대상 정하기

- 입력이 있으면 그 도메인(예: `cart`)이나 엔드포인트(예: `POST /api/cart/items`)가 대상이다.
- 없으면 이번 브랜치에서 바뀐 BE 컨트롤러·DTO가 대상이다.
  - `git diff --name-only dev...HEAD -- take-care-of-my-fridge-be/src/main` 와 `git status --short`에서 `controller/`·`dto/` 파일을 고른다.
  - 고를 것이 없으면 대상이 없다고 알리고 도메인을 묻는다.
- 대상 목록(도메인, 엔드포인트)을 한 줄로 보여 준다.

## 2. 대조 실행

<!-- C단계: 이 절을 "api-contract-checker subagent를 대상 목록으로 호출한다"로 바꾼다. 입력·출력 형식은 같다. -->

[contract-check.md](contract-check.md)를 읽고, 그 절차를 1단계의 대상 목록으로 직접 수행한다.

## 3. 보고

- contract-check.md의 출력 형식 그대로 보여 준다.
- 파일은 고치지 않는다. 고칠지와 어느 쪽에 맞출지는 사용자가 정한다.
- 사용자가 고치라고 하면, 고칠 파일의 영역 규칙을 따른다. `openapi/`와 `generated/`는 손으로 고치지 않는다([FE README](../../../take-care-of-my-fridge-fe/README.md#api-클라이언트-생성)).
