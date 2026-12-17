---
name: be-kafka-event
description: 백엔드에서 Kafka 토픽을 만들거나 이벤트 payload, producer, consumer를 작성·수정할 때 쓴다. 토픽 이름, payload record, 컨슈머 멱등성 규칙.
---

# be-kafka-event

BE CLAUDE.md 4.7(Kafka 이벤트)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

- 토픽 네이밍: 케밥 케이스(-) 및 행위 중심 (order-created, payment-completed).
- Payload: 불변 Java record로 정의하며, 식별자(ID)와 상태 변경 추적에 필요한 최소 필드만 담는다.
- 컨슈머 멱등성(Idempotency): 네트워크 재전송에 대비하여 동일한 메시지가 2회 이상 유입되어도 시스템 상태가 왜곡되지 않도록 중복 처리 검증 로직을 구현한다.
