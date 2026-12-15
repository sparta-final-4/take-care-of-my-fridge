#!/usr/bin/env python3
"""규칙 보존 대조 스크립트.

CLAUDE.md나 skill의 규칙을 옮기거나 고친 뒤, 규칙이 빠지거나 겹치지 않았는지 확인한다.

실행 (저장소 어디서든):
    python3 .claude/tools/rule-check.py            # HEAD와 지금 작업 트리를 비교
    python3 .claude/tools/rule-check.py dev        # 기준 리비전을 직접 지정 (예: dev, 커밋 해시)
종료 코드: 문제가 없으면 0, 있으면 1.

검사 대상: BE·FE CLAUDE.md와 상황별 규칙 skill 7개 (FILES).

검사하는 것:
  1. 누락·중복: RULES의 규칙마다 핵심 구절이 대상 파일 전체에서 "규칙 문장"으로 몇 번 나오는지 센다.
     정확히 1회여야 한다 (PER_AREA의 규칙은 BE·FE에 각 1회씩, 2회).
     다른 문서를 가리키기만 하는 연결 문장(POINTER)과 skill 머리의 description 줄은 세지 않는다.
     연결 문장은 문장 단위로 거르므로, 규칙 문장 뒤에 연결 문장이 붙은 줄도 규칙으로 센다.
  2. 대응 없는 삭제: 기준 리비전 대비 지운 줄이 RULES의 어느 규칙에도 대응하지 않으면 알린다.
     규칙을 지웠거나, 새 문구를 RULES가 못 잡는다는 뜻이다.
  출력에는 규칙마다 기준 리비전과 지금의 횟수, 지금 위치(파일:줄)가 나온다.

한계:
  - RULES는 사람이 관리하는 목록이다. 규칙을 새로 쓰거나 문구를 크게 바꾸면 여기에도 추가·수정한다.
  - 핵심 구절의 정규식 일치로 세므로, 같은 뜻을 다른 말로 쓴 중복은 잡지 못한다.
"""
import os
import re
import subprocess
import sys

ROOT = subprocess.run(['git', 'rev-parse', '--show-toplevel'], capture_output=True, text=True, check=True).stdout.strip()
os.chdir(ROOT)
BASE = sys.argv[1] if len(sys.argv) > 1 else 'HEAD'

FILES = ['take-care-of-my-fridge-be/CLAUDE.md', 'take-care-of-my-fridge-fe/CLAUDE.md'] + \
  [f'.claude/skills/{s}/SKILL.md' for s in ['be-querydsl', 'be-redis-lock', 'be-kafka-event', 'be-test-writing',
                                            'fe-openapi-client', 'fe-responsive-a11y', 'fe-theme-scss']]

# 연결 문장(다른 문서를 가리키기만 하는 문장)은 규칙 문장으로 세지 않는다
POINTER = re.compile(r'CLAUDE\.md (7\.1|1장)[^\n]*(있다|따르고)|skill을 따른다\.?$|skill에 있다|원본은 이 파일|^description:|세부 방법이다')

# 규칙 이름: 그 규칙 문장에만 나오는 핵심 구절(정규식)
RULES = {
 # BE skill
 'JpaRepository 상속': r'JpaRepository<Entity, Long>', 'RepositoryCustom/Impl 분리': r'RepositoryCustom 인터페이스',
 'N+1 fetchJoin': r'fetchJoin', 'Bulk 연산': r'Bulk 연산',
 'Redis 키 네이밍': r'Key 네이밍', 'TTL 필수': r'TTL 필수', 'Redisson 도입 조건': r'Redisson 같은', 'DB 비관적 락': r'PESSIMISTIC_WRITE',
 'SETNX': r'SETNX', 'ShedLock': r'ShedLock\(', 'Kafka 토픽 네이밍': r'토픽 네이밍', 'Payload record': r'Payload:', '컨슈머 멱등성': r'컨슈머 멱등성',
 '컨테이너 베이스': r'컨테이너 베이스 클래스를 상속', 'AssertJ만': r'AssertJ만', 'JUnit 단언 금지': r'assertEquals, assertTrue', 'BusinessException 코드 확인': r'에러 코드까지 확인',
 'Mockito 허용': r'Mockito의 given', 'DisplayName 한국어': r'@DisplayName에 한국어', '메서드 이름 형식': r'\{동사\}\{결과\}_when', '대상_결과 형식': r'\{대상\}_\{결과\}_when',
 # CLAUDE.md 머리말·적용 메모
 '기존 코드 충돌 시 우선': r'충돌하면 이 문서가 우선', 'backend.md 복사 금지': r'규칙을 복사하지 않는다', 'FE 기준 디렉터리': r'기준 디렉터리는 이 폴더',
 'API 시작 전 확인 먼저': r'"시작 전 확인"을 먼저',
 # FE skill과 FE CLAUDE.md 7.1
 'BE와 스펙 대조': r'openapi/fridge-api.json`과 맞는지', 'generator로 생성': r'openapi-generator-cli`로 생성', '일반 함수 export': r'일반 함수로 export', '래퍼 벗기기': r'API 함수 안에서 벗겨',
 'signal 받기': r'signal\?: AbortSignal`을 받아', '인코딩': r'encodeURIComponent`, 쿼리', 'URL 규칙': r'URL 규칙', '생성 클라이언트 순서': r'OpenAPI 생성 클라이언트\*\*',
 '생성 모델 타입': r'생성 모델 타입을 쓰고', '공통 응답 구조': r'\{ success, data, error \}', '추측 필드 금지': r'추측으로 필드를', '! as 우회 금지': r'`!`·`as`로 우회', '런타임 검증 아님': r'런타임 검증이 아니다',
 '반응형 원칙(모든 화면)': r'모든 화면은|모든 화면 필수|관리자 화면도 모바일', '최소 폭 360': r'360px', '브레이크포인트': r'sm 576', '모바일 우선 SCSS': r'모바일 우선', 'useBreakpoint 제한': r'Grid.useBreakpoint',
 '모바일 처리': r'Drawer`, `Table`', '완료 전 점검 항목': r'가로 스크롤 없음', '키보드·포커스': r'키보드로 조작', 'div onClick 금지': r'div onClick', 'alt 필수': r'`alt`',
 '테마 기준 theme.ts': r'기준은 `src/app/theme.ts`', 'cssVar 설명': r'cssVar', 'antd 스타일 변경 순서': r'theme.components', '하드코딩 금지': r'하드코딩하지 않는다', '고정 치수 변수': r'_variables.scss` 변수로',
 '전역 헬퍼 금지': r'전역 헬퍼 클래스', '인라인 style': r'인라인 `style`', '폰트 import': r'pretendardvariable', '기준 파일 목록': r'실제 기준 파일',
}
PER_AREA = {'기존 코드 충돌 시 우선'}  # BE·FE CLAUDE.md에 각 1회가 정상


def load(rev):
    """rev가 None이면 작업 트리, 아니면 그 리비전의 파일 내용을 줄 목록으로 읽는다."""
    out = {}
    for f in FILES:
        if rev:
            txt = subprocess.run(['git', 'show', f'{rev}:{f}'], capture_output=True, text=True).stdout
        else:
            with open(f, encoding='utf-8') as fh:
                txt = fh.read()
        out[f] = txt.splitlines()
    return out


def label(f):
    return f.split('/')[-2] if 'skills' in f else f.split('/')[0].replace('take-care-of-my-fridge-', '') + ' CLAUDE.md'


def count(docs):
    res = {}
    for k, pat in RULES.items():
        res[k] = [(label(f), i + 1)
                  for f, lines in docs.items() for i, l in enumerate(lines)
                  if not l.startswith('description:')
                  and any(re.search(pat, x) and not POINTER.search(x.strip()) for x in re.split(r'(?<=[.다])\s+', l))]
    return res


before, after = count(load(BASE)), count(load(None))
bad = 0
print(f"{'규칙':<22} {BASE:>6} {'지금':>4}  위치(지금)")
for k in RULES:
    b, a = len(before[k]), len(after[k])
    want = 2 if k in PER_AREA else 1
    flag = '' if a == want else ('  <-- 누락' if a < want else '  <-- 중복')
    if a != want:
        bad += 1
    print(f"{k:<22} {b:>6} {a:>4}  {', '.join(f'{f}:{n}' for f, n in after[k])}{flag}")

# 기준 리비전 대비 지운 줄이 모두 어떤 규칙에 대응하는지
diff = subprocess.run(['git', 'diff', '-U0', BASE, '--'] + FILES, capture_output=True, text=True).stdout
unmatched = [l for l in diff.splitlines() if l.startswith('-') and not l.startswith('---') and l[1:].strip()
             and not any(re.search(p, l) for p in RULES.values()) and not POINTER.search(l[1:].strip())]
print('\n지운 줄 중 어느 규칙에도 대응하지 않는 줄:', unmatched or '없음')
print('결과:', '문제 없음' if bad == 0 and not unmatched else f'문제 {bad + len(unmatched)}건')
sys.exit(1 if bad or unmatched else 0)
