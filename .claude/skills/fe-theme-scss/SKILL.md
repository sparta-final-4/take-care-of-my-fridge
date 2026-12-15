---
name: fe-theme-scss
description: 프론트 스타일을 작성·수정할 때 쓴다. .module.scss 작성, 색상·간격·radius·폰트 값 사용, antd 컴포넌트 스타일 변경, src/app/theme.ts·src/styles 수정, 폰트 설정.
---

# fe-theme-scss

FE CLAUDE.md 7.4(테마·SCSS)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

- 색상·radius·폰트·간격의 기준은 `src/app/theme.ts`. SCSS에서는 antd가 노출하는 `var(--ant-*)`를 쓴다.
- antd v6는 CSS 변수가 기본으로 켜져 있어 `cssVar` 설정이 필요 없다. 변수는 `:root`가 아니라 ConfigProvider 범위에만 생기므로 `body` 같은 전역 선택자에서는 쓸 수 없다.
- antd 스타일 변경 순서: ① `theme.components` ② props ③ SCSS 모듈 안 `:global`. 전역 오버라이드 금지.
- 하드코딩 금지 원칙은 FE CLAUDE.md 7.1에 있다. 색상·간격·radius·폰트 크기는 위의 `var(--ant-*)`를 쓰고, 고정 치수는 `_variables.scss` 변수로. `1px`·`100%` 같은 값은 그대로 써도 된다.
- 전역 헬퍼 클래스 금지.
- 인라인 `style`은 쓰지 않는다. 런타임에 계산하는 값만 예외다.
- 폰트: `pretendard` 패키지의 `pretendard/dist/web/variable/pretendardvariable-dynamic-subset.css`를 `main.tsx`에서 import한다.
- 실제 기준 파일: `src/app/theme.ts`, `src/styles/_variables.scss`, `src/styles/_mixins.scss`(`from($bp)`), 사용 예는 `src/layout/*.module.scss`.
