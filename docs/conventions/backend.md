# 백엔드 개발 규칙

> **백엔드 핵심 원칙의 기준본**: [take-care-of-my-fridge-be/CLAUDE.md](../../take-care-of-my-fridge-be/CLAUDE.md)

백엔드 패키지 구조, 도메인/레이어별 구현 규칙, 트랜잭션 경계, API 응답/예외 표준, 검증 명령어 등 핵심 원칙은 위 기준본 문서에서 관리합니다. Repository·QueryDSL, Redis·잠금, Kafka 이벤트, 테스트 작성 같은 상황별 세부 규칙의 원본은 [.claude/skills/](../../.claude/skills/)의 해당 `be-*` skill이며, 기준본 문서에는 연결만 둡니다. 규칙을 바꾸거나 추가할 때는 그 규칙의 원본 한 곳만 수정합니다. 두 문서가 충돌하면 임의로 하나를 고르지 말고 충돌 내용을 알립니다.

- 함께 적용하는 공통 규칙: [공통 작업 지침](../../AGENTS.md), [데이터베이스 설계 및 규칙](../database/)
