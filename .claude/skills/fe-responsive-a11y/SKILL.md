---
name: fe-responsive-a11y
description: 프론트 화면·컴포넌트를 새로 만들거나 레이아웃·배치를 바꿀 때 쓴다. 모바일 우선 SCSS, 브레이크포인트, 모바일 처리(Drawer·Table·버튼), 화면 확인 항목, 키보드·포커스·alt 접근성 규칙.
---

# fe-responsive-a11y

FE CLAUDE.md 7.2(반응형)·7.3(접근성)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

## 반응형 (모든 화면 필수)

- 모바일(360px~)부터 데스크톱까지. 관리자 화면도 모바일에서 깨지지 않아야 한다.
- 브레이크포인트는 antd와 동일: sm 576 · md 768 · lg 992 · xl 1200 · xxl 1600.
- SCSS는 **모바일 우선**(기본이 모바일, 큰 화면은 `@include from(md)`). `max-width` 미디어쿼리를 섞지 않는다.
- 스타일 변화는 CSS로, 렌더링할 컴포넌트가 바뀔 때만 `Grid.useBreakpoint()`.
- 모바일 처리: 사이드 메뉴는 `lg` 미만에서 `Drawer`, `Table`은 `scroll={{ x: 'max-content' }}`, 주요 버튼은 `block`, 제목+액션은 `Flex wrap`.
- 확인 항목: 페이지 가로 스크롤 없음, 텍스트 겹침·잘림 없음(`ellipsis`), 클릭 영역 44px 이상, 모달이 화면 안에 들어옴.

## 접근성

- 키보드로 조작 가능, 포커스 표시 유지. 클릭 요소는 `button`/`a` 또는 antd(`div onClick` 금지). 이미지에는 `alt`.
