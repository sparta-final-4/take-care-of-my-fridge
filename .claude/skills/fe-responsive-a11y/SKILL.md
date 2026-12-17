---
name: fe-responsive-a11y
description: 프론트 화면·컴포넌트를 새로 만들거나 레이아웃·배치를 바꿀 때 쓴다. 모바일 우선 SCSS, 브레이크포인트, 모바일 처리(Drawer·Table·버튼), 완료 전 점검 항목, 키보드·포커스 접근성 규칙.
---

# fe-responsive-a11y

FE CLAUDE.md 7.2(반응형)·7.3(접근성)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

## 반응형

모든 화면이 반응형이어야 한다는 원칙은 FE CLAUDE.md 7.1에 있다. 이 절은 세부 방법이다.

- 기준 최소 폭은 모바일 360px이다.
- 브레이크포인트는 antd와 동일: sm 576 · md 768 · lg 992 · xl 1200 · xxl 1600.
- SCSS는 **모바일 우선**(기본이 모바일, 큰 화면은 `@include from(md)`). `max-width` 미디어쿼리를 섞지 않는다.
- 스타일 변화는 CSS로, 렌더링할 컴포넌트가 바뀔 때만 `Grid.useBreakpoint()`.
- 모바일 처리: 사이드 메뉴는 `lg` 미만에서 `Drawer`, `Table`은 `scroll={{ x: 'max-content' }}`, 주요 버튼은 `block`, 제목+액션은 `Flex wrap`.
- 완료 전 점검 항목: 페이지 가로 스크롤 없음, 텍스트 겹침·잘림 없음(`ellipsis`), 클릭 영역 44px 이상, 모달이 화면 안에 들어옴.

## 접근성

- 키보드로 조작할 수 있어야 하고, 포커스 표시를 없애지 않는다.
- 클릭 요소(`div onClick` 금지)와 이미지 `alt` 규칙은 FE CLAUDE.md 7.1에 있다.
