---
name: be-test-writing
description: 백엔드 테스트 코드(take-care-of-my-fridge-be/src/test/**의 *Test.java)를 새로 쓰거나 고칠 때 쓴다. AssertJ 단언, @DisplayName 한국어 문장, 테스트 메서드 이름 형식, MySQL·Redis·Kafka 컨테이너 베이스 클래스 규칙.
---

# be-test-writing

BE CLAUDE.md 6장(테스트 작성)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

- 실제 MySQL·Redis·Kafka가 필요한 테스트는 support의 컨테이너 베이스 클래스를 상속한다: [DB 테스트 작성 지침](../../../docs/testing/db-test-guide.md)
- 검증은 AssertJ만 쓴다.
    - 값: assertThat(...).isEqualTo(...) / containsExactly(...) / isEmpty() 등
    - 예외: assertThatThrownBy(...).isInstanceOf(...) 또는 assertThatExceptionOfType(...)
    - BusinessException은 에러 코드까지 확인한다: .extracting("errorCode").isEqualTo(ErrorCode.XXX)
    - JUnit의 assertEquals, assertTrue, assertThrows 등은 쓰지 않는다.
    - Mockito의 given, verify 등 목 설정과 호출 확인은 그대로 쓴다.
- 테스트 설명은 @DisplayName에 한국어 한 문장으로, 무엇을 하면 어떻게 되는지 쓴다.
    - 예: @DisplayName("DB에 같은 이름이 없고 끝부분이 같은 후보가 있으면 그 재료로 매칭한다")
- 테스트 메서드 이름은 영어 동사로 시작하는 카멜 표기로 쓴다. 결과를 먼저 쓰고 조건은 _when 뒤에 쓴다.
    - 형식: {동사}{결과}_when{조건} (조건이 없으면 _when을 생략)
    - 예: returnsCustomIngredient_whenNoCandidate, throwsNotFound_whenSessionIsOthers, decreasesQuantityInExpiryOrder
    - 대상 메서드 이름 뒤에 결과 끝말(_throw·_throws·_return·_returns·_success 등)을 붙여도 된다: {대상}_{결과}_when{조건}
    - 예: delete_throwException_whenAlreadyDeleted, cancelPayment_returnCancellationId, confirmPayment_success
