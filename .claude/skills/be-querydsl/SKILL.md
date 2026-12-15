---
name: be-querydsl
description: 백엔드 Repository를 만들거나, QueryDSL 동적 쿼리·조인, N+1을 막는 fetch join, 대량 수정·삭제(Bulk) 쿼리를 작성·수정할 때 쓴다.
---

# be-querydsl

BE CLAUDE.md 4.5(Repository & QueryDSL)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

- 기본 CRUD는 JpaRepository<Entity, Long>을 상속한다.
- 동적 쿼리, 복잡한 조인은 {Domain}RepositoryCustom 인터페이스와 {Domain}RepositoryImpl 구현체로 분리하여 JPAQueryFactory로 구현한다.
- N+1 문제 방지를 위해 연관 엔티티 조회 시 join().fetchJoin()을 적극 사용한다.
- 대량 배치 수정/삭제는 건당 쿼리 방지를 위해 Bulk 연산(execute() 또는 @Modifying)을 적용하고 영속성 컨텍스트 초기화를 처리한다.
