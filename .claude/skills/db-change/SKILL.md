---
name: db-change
description: 스키마 변경 시 DB 규칙을 검사하고 schema.sql·ERD·데이터 사전과 운영 DB용 SQL 초안을 함께 갱신한다.
disable-model-invocation: true
argument-hint: "[변경 내용, 예: fridge에 memo VARCHAR(200) 추가. 생략하면 바뀐 엔티티 기준]"
---

# /db-change

스키마 변경을 DB 문서에 함께 반영한다. 경로는 저장소 루트 기준이다.
실제 테이블은 JPA 엔티티가 만든다(`ddl-auto`). 이 skill은 문서와 SQL 초안만 다루고 DB에 직접 실행하지 않는다.

근거 문서(규칙은 여기서 읽는다):

- [docs/conventions/database.md](../../../docs/conventions/database.md): 이름·PK·FK·타입·공통 칼럼·COMMENT 규칙
- [문서 규칙](../../../docs/conventions/documentation-standard.md) "변경 시점": 함께 갱신할 문서
- [BE CLAUDE.md](../../../take-care-of-my-fridge-be/CLAUDE.md) 4.3: 엔티티 작성 규칙

입력: $ARGUMENTS

## 1. 변경 목록 만들기

- 입력이 있으면 그 내용으로, 없으면 바뀐 엔티티로 만든다.
  - `git diff dev...HEAD -- '*/entity/*.java'`, `git status --short`
- 테이블별로 정리한다: 추가·삭제·변경된 테이블, 칼럼(이름, 타입, NULL 여부, 기본값, COMMENT), FK, 인덱스·유니크 제약.
- 엔티티가 아직 없고 입력만 있으면, 엔티티도 바꿔야 한다고 알린다.

## 2. 규칙 검사

`database.md`의 각 절과 대조해 어긋나는 곳을 보여 준다. 어긋나도 고치지 않고 먼저 묻는다(규칙의 예외일 수 있다).

## 3. 갱신 대상 제시 → 승인 대기

갱신할 파일과 바꿀 내용을 보여 주고 **승인을 기다린다.**

| 파일 | 바꿀 내용 |
|---|---|
| `docs/database/schema.sql` | 해당 `CREATE TABLE`과 상단 "변경 이력" 한 줄(날짜, 변경 요약) |
| `docs/database/erd.md` | 해당 도메인 절(`### 3.x`)의 다이어그램과 설명 |
| `docs/database/data-dictionary.md` | 해당 테이블 절의 칼럼 표 |
| `docs/database/history/<kebab-slug>.sql` | 운영·dev DB에 이미 있는 테이블을 바꿀 때만. 4단계 참고 |

새 도메인이라 문서에 절이 없으면 기존 절 순서에 맞춰 새 절을 만든다고 적는다.

## 4. 갱신

승인되면 위 파일을 고친다.

`history/` 스크립트는 기존 파일(예: `docs/database/history/fridge-product-id.sql`) 형식을 따른다.

- 머리 주석: 무엇을, 왜 바꾸는지와 실행 순서
- dev는 `ddl-auto=validate`라서 새 코드로 앱을 띄우기 전에 실행해야 하는지 적는다.
- 번호를 붙인 단계(칼럼 추가, 값 채우기, 제약 추가). 다시 실행해도 결과가 같은지 적는다.

## 5. 대조 보고

엔티티, `schema.sql`, `erd.md`, `data-dictionary.md`, history 스크립트의 칼럼 정의(이름·타입·NULL·COMMENT)가 서로 같은지 표로 보여 준다.
SQL은 실행하지 않았으므로 "DB 미실행"이라고 적는다.
