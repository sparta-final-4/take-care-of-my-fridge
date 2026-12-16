#!/usr/bin/env python3
"""JUnit XML 결과에서 실패·오류 테스트 목록을 뽑는다.

verifier가 테스트 실패를 보고할 때 쓴다. Gradle 출력은 길면 잘리므로 실패 이름은 이 결과를 기준으로 한다.

실행 (저장소 어디서든, 인자 없음):
    python3 <저장소 루트>/.claude/tools/junit-failures.py
읽는 곳: take-care-of-my-fridge-be/build/test-results/test/TEST-*.xml
종료 코드: 실패·오류가 없으면 0, 있으면 1, 결과 파일이 없거나 읽지 못하면 2.

출력:
    결과 파일: <개수>개 (<가장 오래된 수정 시각> ~ <가장 최근 수정 시각>)
    합계: 테스트 N, 실패 N, 오류 N, 건너뜀 N
    FAILURE  <클래스> > <메서드>: <메시지 첫 줄>
    ERROR    <클래스> > <메서드>: <메시지 첫 줄>
메시지는 message 속성의 첫 줄, 없으면 예외 type, 그것도 없으면 본문 첫 줄이다. 해석하거나 묶지 않는다.
"""

import sys
from datetime import datetime
from pathlib import Path
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[2]
RESULTS_DIR = ROOT / "take-care-of-my-fridge-be" / "build" / "test-results" / "test"
MAX_MESSAGE = 300


def first_line(text):
    for line in (text or "").splitlines():
        line = line.strip()
        if line:
            return line[:MAX_MESSAGE]
    return ""


def describe(problem):
    return (
        first_line(problem.get("message"))
        or first_line(problem.get("type"))
        or first_line(problem.text)
        or "(메시지 없음)"
    )


def main():
    if len(sys.argv) > 1:
        print("인자를 받지 않습니다.", file=sys.stderr)
        return 2
    files = sorted(RESULTS_DIR.glob("TEST-*.xml"))
    if not files:
        print(f"결과 파일 없음: {RESULTS_DIR.relative_to(ROOT)}/TEST-*.xml")
        return 2

    totals = {"tests": 0, "failures": 0, "errors": 0, "skipped": 0}
    rows = []
    unreadable = []
    for path in files:
        try:
            suite = ElementTree.parse(path).getroot()
        except ElementTree.ParseError as e:
            unreadable.append(f"{path.name}: {e}")
            continue
        for key in totals:
            totals[key] += int(suite.get(key) or 0)
        for case in suite.iter("testcase"):
            name = f"{case.get('classname', '?')} > {case.get('name', '?')}"
            for kind in ("failure", "error"):
                for problem in case.findall(kind):
                    rows.append(f"{kind.upper():<8} {name}: {describe(problem)}")

    times = [datetime.fromtimestamp(p.stat().st_mtime).strftime("%Y-%m-%d %H:%M:%S") for p in files]
    print(f"결과 파일: {len(files)}개 ({min(times)} ~ {max(times)})")
    print(
        f"합계: 테스트 {totals['tests']}, 실패 {totals['failures']}, "
        f"오류 {totals['errors']}, 건너뜀 {totals['skipped']}"
    )
    for row in rows:
        print(row)
    for item in unreadable:
        print(f"읽지 못한 파일 {item}")

    if unreadable:
        return 2
    return 1 if rows else 0


if __name__ == "__main__":
    sys.exit(main())
