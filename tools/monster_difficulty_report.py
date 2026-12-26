#!/usr/bin/env python3
"""몬스터 난이도 측정 결과(JSONL)를 Markdown 표로 집계한다. 표준 라이브러리만 쓴다.

  python3 tools/monster_difficulty_report.py <실행 폴더> [--compare <이전 실행 폴더>]

손실(%) = 이긴 판에서 파티가 잃은 체력 / 300. 진 판과 120턴에서 끊긴 판은 승률에만 들어간다.
--compare 의 차이는 두 실행에 모두 있는 전투(덱·조우·체력·강화·시드가 같은 것)만 놓고 계산한다.
"""
import argparse
import collections
import glob
import json
import os
import sys

PARTY_HP = 300
MYTHS = {"greek": "그리스", "egyptian": "이집트", "norse": "북유럽", "buddhist": "불교", "daoist": "도교", "japanese": "일본"}
KEY = ("deck", "enc", "hp", "grade", "seed")


def load(folder):
    """실행 폴더 하나 → ({전투 키: 기록}, {조우 id: 한국어 이름}, 스크립트 오류 수)"""
    rows, names, repeated = {}, {}, 0
    for path in sorted(glob.glob(os.path.join(folder, "*.jsonl"))):
        with open(path, encoding="utf-8") as f:
            for line in f:
                row = json.loads(line)
                key = tuple(row[k] for k in KEY)
                repeated += key in rows
                rows[key] = row
    for path in glob.glob(os.path.join(folder, "*.names.json")):
        with open(path, encoding="utf-8") as f:
            names.update(json.load(f))
    errors = 0
    for path in glob.glob(os.path.join(folder, "*.log")):
        with open(path, encoding="utf-8", errors="replace") as f:
            errors += sum("SCRIPT ERROR" in line for line in f)
    if not rows:
        sys.exit("결과가 없음: " + folder)
    if repeated:
        print("주의: %s 에 같은 전투가 %d번 겹쳐 뒤 파일의 것을 썼다" % (folder, repeated), file=sys.stderr)
    return rows, names, errors


def stats(rows):
    wins = [r for r in rows if r["outcome"] == "win"]
    return {
        "loss": sum(PARTY_HP * r["hp"] / 100 - r["hp_left"] for r in wins) / PARTY_HP * 100 / len(wins) if wins else None,
        "win": 100 * len(wins) / len(rows),
        "turns": sum(r["turns"] for r in rows) / len(rows),
    }


class Report:
    def __init__(self, rows, names, old):
        self.rows, self.names, self.old = rows, names, old
        hps = sorted({r["hp"] for r in rows.values()}, reverse=True)
        self.hp = 100 if 100 in hps else hps[0]
        self.other_hps = [hp for hp in hps if hp != self.hp]

    def pick(self, match, hp):
        return {k: r for k, r in self.rows.items() if r["hp"] == hp and match(r)}

    def cell(self, match, metric, hp=None, digits=1):
        """값 하나. 비교할 실행이 있으면 겹치는 전투만의 차이를 괄호로 붙인다."""
        chosen = self.pick(match, hp or self.hp)
        if not chosen:
            return ""
        value = stats(list(chosen.values()))[metric]
        text = "-" if value is None else "%.*f" % (digits, value)
        if self.old is None:
            return text
        shared = [k for k in chosen if k in self.old]
        if not shared:
            return text + " (이전 없음)"
        now = stats([chosen[k] for k in shared])[metric]
        before = stats([self.old[k] for k in shared])[metric]
        if now is None or before is None:
            return text + " (비교 불가)"
        delta = round(now - before, digits)
        return text + (" (=)" if delta == 0 else " (%+.*f)" % (digits, delta))

    def normals(self):
        normal = [r for r in self.rows.values() if r["kind"] == "normal"]
        if not normal:
            return
        steps = sorted({r["step"] for r in normal})
        myths = self.myths("normal")
        table("일반 조우 단계별 파티 체력 손실(%%) - 시작 체력 %d%%" % self.hp, ["신화"] + [str(s) for s in steps], [
            [title] + [self.cell(lambda r, s=s, group=group: r["kind"] == "normal" and r["step"] == s and r["myth"] in group, "loss") for s in steps]
            for title, group in [(MYTHS.get(m, m), [m]) for m in myths]
            + ([("불교 제외 평균", [m for m in myths if m != "buddhist"])] if len(myths) > 2 and "buddhist" in myths else [])
        ])
        failed = sorted({r["enc"] for r in normal if r["outcome"] != "win"})
        if failed:
            print("이기지 못한 판이 있는 일반 조우: " + ", ".join("%s(%s)" % (self.names.get(e, e), e) for e in failed) + "\n")

    def singles(self, kind, title, unit="막"):
        encounters = {r["enc"]: r for r in self.rows.values() if r["kind"] == kind}
        if not encounters:
            return
        order = self.myths(kind)
        lines = []
        for enc, row in sorted(encounters.items(), key=lambda kv: (order.index(kv[1]["myth"]), kv[1]["step"], kv[0])):
            same = lambda r, enc=enc: r["enc"] == enc
            lines.append([MYTHS.get(row["myth"], row["myth"]), "%d%s" % (row["step"], unit), "%s `%s`" % (self.names.get(enc, row["label"]), enc),
                          self.cell(same, "loss"), self.cell(same, "win", digits=0), self.cell(same, "turns")]
                         + [self.cell(same, "win", hp, 0) for hp in self.other_hps])
        table("%s 한 종씩 - 시작 체력 %d%%" % (title, self.hp),
              ["신화", unit, "몬스터", "손실%", "승률%", "턴"] + ["체력 %d%% 승률%%" % hp for hp in self.other_hps], lines)

    def myths(self, kind):
        found = {r["myth"] for r in self.rows.values() if r["kind"] == kind}
        return [m for m in MYTHS if m in found] + sorted(found - set(MYTHS))


def table(title, head, lines):
    print("**%s**\n" % title)
    print("| " + " | ".join(head) + " |")
    print("|" + "---|" * len(head))
    for line in lines:
        print("| " + " | ".join(line) + " |")
    print()


def main():
    parser = argparse.ArgumentParser(description="몬스터 난이도 측정 결과를 Markdown 표로 집계")
    parser.add_argument("folder")
    parser.add_argument("--compare", help="이전 실행 폴더")
    args = parser.parse_args()
    rows, names, errors = load(args.folder)
    old = load(args.compare)[0] if args.compare else None
    values = list(rows.values())
    outcomes = collections.Counter(r["outcome"] for r in values)
    print("# 몬스터 난이도 측정: %s\n" % os.path.basename(os.path.normpath(args.folder)))
    print("전투 %d판 · 덱 %d개 · 시드 %s · 시작 체력 %s · 승 %d / 패 %d / 미완 %d · 스크립트 오류 %d건" % (
        len(values), len({r["deck"] for r in values}), ",".join(str(s) for s in sorted({r["seed"] for r in values})),
        ",".join("%d%%" % h for h in sorted({r["hp"] for r in values}, reverse=True)),
        outcomes["win"], outcomes["loss"], len(values) - outcomes["win"] - outcomes["loss"], errors))
    print("손실은 이긴 판만의 평균(파티 체력 300 기준)이다.")
    if old is not None:
        shared = [k for k in rows if k in old]
        changed = sum(any(rows[k][f] != old[k][f] for f in ("outcome", "turns", "hp_left", "alive")) for k in shared)
        print("괄호는 `%s` 와의 차이(손실·승률은 %%p, 턴은 턴 수). 겹치는 전투 %d판 중 %d판의 결과가 달라졌다." % (args.compare, len(shared), changed))
        relabeled = sorted({rows[k]["enc"] + ": " + old[k]["label"] + " → " + rows[k]["label"] for k in shared if rows[k]["label"] != old[k]["label"]})
        if relabeled:
            print("구성이 바뀐 조우: " + " · ".join(relabeled))
    print()
    report = Report(rows, names, old)
    report.normals()
    report.singles("variant", "조우 변형", "단계")
    report.singles("elite", "엘리트")
    report.singles("boss", "보스")


if __name__ == "__main__":
    main()
