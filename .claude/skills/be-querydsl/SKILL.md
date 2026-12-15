---
name: be-querydsl
description: 백엔드 Repository를 만들거나, QueryDSL 동적 쿼리·조인, N+1을 막는 fetch join, 대량 수정·삭제(Bulk) 쿼리를 작성·수정할 때 쓴다.
---

# be-querydsl

BE CLAUDE.md 4.5(Repository & QueryDSL)에서 옮긴 규칙이다. 이 규칙의 원본은 이 파일이며 CLAUDE.md에는 연결만 있다.

- 기본 CRUD는 JpaRepository<Entity, Long>을 상속한다.
- 동적 쿼리, 복잡한 조인은 {Domain}RepositoryCustom 인터페이스와 {Domain}RepositoryImpl 구현체로 분리하여 JPAQueryFactory로 구현한다.
- 연관 엔티티를 조회하다 N+1이 생기면 join().fetchJoin()으로 해결한다.
- 여러 행을 반복문으로 건별 수정·삭제하게 되면 Bulk 연산(execute() 또는 @Modifying)을 쓰고 영속성 컨텍스트를 초기화한다.
