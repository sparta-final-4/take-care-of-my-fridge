---
name: new-page
description: FE 새 페이지 추가. ROUTES 경로, 페이지 파일, router lazy 등록, 반응형 확인 항목까지.
disable-model-invocation: true
argument-hint: "[페이지 이름] [경로] [레이아웃] [로그인 필요 여부] [화면 ID]"
---

# /new-page

FE에 페이지를 추가한다. 경로는 저장소 루트 기준, FE 파일은 `take-care-of-my-fridge-fe/` 아래다.

근거 문서(규칙은 여기서 읽는다):

- [FE README](../../../take-care-of-my-fridge-fe/README.md#새-페이지-추가) "새 페이지 추가": 세 단계 절차와 예시
- [FE CLAUDE.md](../../../take-care-of-my-fridge-fe/CLAUDE.md) 2장(구조·import), 4장(네이밍·default export), 6장(라우팅), 7장(UI·반응형·접근성), 0장(완료 명령)

입력: $ARGUMENTS

## 1. 입력 확인

필요한 값: 페이지 이름(`XxxPage`), 경로, 레이아웃(헤더 있는 `MainLayout` / 마이페이지 / 레이아웃 없음 / 관리자), 로그인 필요 여부, 화면 ID(선택).

- 빠진 값은 한 번에 모아 묻는다.
- 화면 ID가 있으면 [docs/requirements/screens.md](../../../docs/requirements/screens.md)의 해당 화면을 읽는다.
- 같은 이름의 페이지나 같은 경로가 이미 있는지 검색한다. 있으면 멈추고 알린다.

## 2. 기존 구조 읽기

README 예시보다 실제 코드가 우선이다. 아래를 읽고 같은 레이아웃·권한의 기존 페이지 배치를 따른다.

- `src/app/paths.ts`: `ROUTES` 이름 짓는 방식과 순서
- `src/app/router.tsx`: `page(...)` 사용법, 레이아웃별 `children` 위치, `RequireAuth` 위치, `'*'`가 마지막인지
- 같은 폴더(`src/pages/<영역>/`)의 비슷한 페이지 하나

README의 "RequireAuth는 아직 없음" 문장은 지금 코드와 다르다. `router.tsx`의 실제 `RequireAuth` 배치를 따른다.

## 3. 추가

README "새 페이지 추가"의 세 단계를 따른다.

1. `paths.ts`에 경로 추가
2. 페이지 파일 만들기(`default export`). 스타일이 필요할 때만 같은 이름의 `.module.scss`를 둔다. 페이지는 섹션을 배치만 하고, 기능 컴포넌트는 `src/domains/<도메인>/components/`에 둔다.
3. `router.tsx`에 lazy로 등록. 로그인이 필요하면 `RequireAuth` 아래에 둔다.

이번 요청에 없는 기능 섹션은 만들지 않는다. 화면 내용이 정해지지 않았으면 제목만 둔다.

## 4. 검증과 보고

1. FE CLAUDE.md 0장의 "완료 전" 명령을 `take-care-of-my-fridge-fe/`에서 실행하고 결과를 그대로 보고한다.
2. `fe-responsive-a11y` skill의 반응형 확인 항목과 접근성 항목을 체크리스트로 보여 준다.
   - 브라우저 도구로 375 / 768 / 1440px에서 실제로 확인했을 때만 체크한다. 확인하지 못했으면 "미확인"으로 둔다.
3. 변경 파일, 추가한 `ROUTES` 키, 등록 위치(레이아웃·권한)를 보고한다.
