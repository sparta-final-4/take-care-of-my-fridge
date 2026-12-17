---
name: fe-openapi-client
description: 프론트에서 백엔드 API를 연결하거나 바꿀 때 쓴다. src/domains/<domain>/api.ts 함수 작성, 요청·응답 타입, src/common/api/clients.ts 인스턴스, unwrap, OpenAPI 생성 클라이언트(generated/) 사용과 재생성(pnpm oag:generate).
---

# fe-openapi-client

FE CLAUDE.md 적용 메모·0장 시작 전 2번·8.1(API 호출)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

## 시작 전 확인

- API를 다루는 작업이면 먼저 `../take-care-of-my-fridge-be`의 컨트롤러·DTO·`global/response/ApiResponse.java`를 읽고 `openapi/fridge-api.json`과 맞는지 확인한다. 다르면 스펙을 손으로 고치지 않고 사용자에게 알린다(백엔드를 띄워 `pnpm oag:generate`로 갱신해야 한다).
- API 클라이언트는 `openapi-generator-cli`로 생성한다(8.1). 생성 결과는 스펙과 함께 커밋하며, 생성·협업 절차는 [README](../../../take-care-of-my-fridge-fe/README.md#api-클라이언트-생성)를 따른다.

## API 함수

- API 함수는 일반 함수로 export한다(`getPages`, `updatePage`). 서비스 클래스 등 추가 레이어 금지.
- 응답 래퍼(`ApiResponse<T>`)는 API 함수 안에서 벗겨 실제 데이터를 반환한다.
- 조회 함수는 `signal?: AbortSignal`을 받아 요청 옵션으로 넘긴다.
- 경로 변수는 `encodeURIComponent`, 쿼리스트링은 `params`로.
- **URL 규칙**: `VITE_API_BASE_URL`은 로컬·운영 모두 빈 값이다. 로컬은 Vite `server.proxy`, 운영은 CloudFront `/api/*` behavior가 `/api` 요청을 백엔드로 넘긴다. `/api` prefix는 백엔드 컨트롤러 경로에 포함돼 있으므로 경로에 그대로 쓴다(`'/api/pages'`).
- **OpenAPI 생성 클라이언트** — API를 연결할 때 이 순서를 따른다.
  1. 쓸 API가 `src/common/api/generated/apis/`에 있는지 확인한다. 없거나 백엔드와 다르면 직접 만들지 않고 사용자에게 알린다(백엔드 실행 → `pnpm oag:generate`, 결과는 `openapi/`와 함께 커밋).
  2. 인스턴스가 `src/common/api/clients.ts`에 없으면 사용자·관리자 그룹 안에 이름순으로 추가한다(`new XxxControllerApi(undefined, basePath, axiosInstance)`, basePath를 빼면 `http://localhost`로 요청된다).
  3. `api.ts`의 일반 함수가 생성 메서드를 호출하고 `unwrap()`으로 래퍼를 벗겨 반환한다. 파라미터가 있으면 첫 인자는 요청 객체, 옵션(`{ signal }`)은 그다음이다. 경로·쿼리 인코딩은 생성 코드가 한다.
  4. CSRF 헤더는 넘기지 않는다(`axiosInstance`가 처리). 화면·쿼리에서는 생성 클래스를 직접 쓰지 않는다.

**타입**

- 요청·응답 타입은 `@/common/api/clients`에서 가져오는 생성 모델 타입을 쓰고 직접 정의하지 않는다. 아직 generated로 전환하지 않은 도메인의 직접 정의 타입은 전환할 때 지운다. 공통 타입은 `src/common/api/types.ts`에 둔다.
- 백엔드 공통 응답은 `ApiResponse.java` 기준 `{ success, data, error }`이다. 오류는 `error: { code, message }`로 전달된다. 필드별 오류 구조는 없다.
- 백엔드 컨트롤러·DTO·직렬화 설정을 확인해 맞춘다. **추측으로 필드를 만들지 않고**, 확인할 수 없으면 묻는다.
- 날짜는 `string`, enum은 문자열 리터럴 유니온. 현재 생성 타입은 응답 필드도 `?`로 나오므로(백엔드에 required·nullable 정보 없음) `!`·`as`로 우회하지 않고 `??`·조건문으로 처리한다.
- 타입은 런타임 검증이 아니다. 새 API는 실제 응답을 한 번 확인하고, 못 했으면 보고한다.

```ts
// src/domains/member/api.ts
import { memberApi, type MyInfoResponse } from '@/common/api/clients';
import { unwrap } from '@/common/api/unwrap';

export async function getMyInfo(signal?: AbortSignal): Promise<MyInfoResponse> {
  return unwrap(memberApi.getMyInfo({ signal }));
}
```
