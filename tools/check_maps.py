"""data/maps/*.gd 레이아웃 검사: 행 길이, 알 수 없는 문자, 표시 문자, 맵 사이 연결.
사용법: python3 tools/check_maps.py
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHARS = re.search(r'const CHARS := "(.*)"', (ROOT / "scenes/field/tiles.gd").read_text()).group(1)
MARKS = re.search(r'const MARKS := "(.*)"', (ROOT / "scenes/field/field.gd").read_text()).group(1)

problems = []
sources = {p.stem: p.read_text() for p in sorted((ROOT / "data/maps").glob("*.gd"))}
marks = {}
for name, src in sources.items():
    body = re.search(r"func layout\(\) -> Array:\s*return \[(.*?)\n\t\]", src, re.S)
    if not body:
        problems.append(f"{name}: layout() 없음")
        continue
    rows = re.findall(r'^\t\t"(.*)",?$', body.group(1), re.M)
    if len({len(r) for r in rows}) != 1:
        problems.append(f"{name}: 행 길이가 다름 {[len(r) for r in rows]}")
    found = marks.setdefault(name, set())
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in MARKS:
                found.add(ch)
            elif ch not in CHARS:
                problems.append(f"{name}: 알 수 없는 문자 '{ch}' ({x}, {y})")

for name, src in sources.items():
    for m in re.findall(r'\b(?:at|all_at)\("(.)"\)', src):
        if m not in marks.get(name, ()):
            problems.append(f"{name}: 레이아웃에 '{m}' 표시가 없음")
    if "place_gate()" in src and not {"%", "+"} <= marks.get(name, set()):
        problems.append(f"{name}: 래더 게이트 맵인데 % 또는 + 표시가 없음")
    for target, mark in re.findall(r'(?:door|exit_to|go)\(.*?"([a-z_0-9]+)", "(.)"', src):
        if target not in sources:
            problems.append(f"{name}: 없는 맵 '{target}'")
        elif mark not in marks.get(target, ()):
            problems.append(f"{name}: '{target}'에 도착 표시 '{mark}'가 없음")

# 상자/줍기 플래그가 겹치면 한쪽을 열 때 다른 쪽도 열린 것으로 처리된다
owner = {}
for name, src in sources.items():
    for f in re.findall(r'(?:chest|pickup|blackbox_chip)\([^,]+\), "([a-z_0-9]+)"', src):
        if f in owner:
            problems.append(f"{name}: 플래그 '{f}'를 {owner[f]}에서도 씀")
        owner.setdefault(f, name)

for p in problems:
    print(p)
print(f"{len(sources)}개 맵, 문제 {len(problems)}개")
sys.exit(1 if problems else 0)
