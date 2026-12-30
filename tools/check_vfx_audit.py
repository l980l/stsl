#!/usr/bin/env python3
"""run_vfx_audit.sh 의 결과를 판정한다: python3 tools/check_vfx_audit.py <결과 폴더>

- 상태가 바뀐 캐릭터에게는 그 순간(±0.1초)에 터지는 이펙트가 있어야 한다. 이펙트가 따로 없는 베기는 무기가 닿는 순간이어야 한다.
- 몸에 거는 이펙트는 적에게 달려가 있는 몸을 따라가야 한다.
- 투사체는 고른 대상의 몸에 닿아야 한다.
"""
import glob, json, math, os, sys

SLACK = 0.1
# 상태만 바뀌고 이펙트가 따로 없는 것: 쓴 자원, 남은 차례 수, 보이지 않는 장부
SILENT = {"sacrifice_bank", "charge_remaining", "_charge_block_advance", "poison_dur", "duel_lock_owner", "taunt_source",
          "counter_pending", "sig_state", "next_attack_first_hit_bonus"}
SHOTS = {"bullet_shot", "arrow_shot"}
# 병사의 총탄은 화면이 도착할 때 숫자를 띄운다(run_soldiers 가 따로 본다). 쓰러짐·소환은 제 이펙트가 있다.


def nearest(p, at):
    if not p:
        return None, 0
    k = min(at, key=lambda u: math.dist(at[u], p))
    return k, math.dist(at[k], p)


def number(v):
    try:
        return float(v)
    except ValueError:
        return None


def check(row):
    at, log = row["at"], row["log"]
    fx = [x for x in log if x["k"] == "fx"]
    lands = [(x["imp"], nearest(x.get("to"), at)[0], x) for x in fx if "imp" in x]
    summon = [x["imp"] for x in fx if x["name"] in ("summon_burst", "summon_circle") and "imp" in x]
    slash = "slash" in str(row.get("fx", "")) or row.get("look") == "slash"
    out = []
    for x in log:
        if x["k"] != "set" or x["who"] == "powers" or x["what"] in SILENT or x["who"] not in at:
            continue
        a, b = number(x["was"]) or 0, number(x["now"]) or 0
        if x["what"] in ("morale", "tokens", "counter_pool", "charm") and b < a:
            continue  # 쓴 자원
        if x["what"] == "block" and b < a:
            continue
        near = [abs(t - x["t"]) for t, who, _ in lands if who == x["who"]]
        if x["what"] == "tokens":
            near = [abs(t - x["t"]) for t in summon]
        if near and min(near) <= SLACK:
            continue
        foe = x["who"].startswith("enemy_")
        if slash and foe != ("foe" in row) and row["hit"] >= 0 and abs(row["hit"] - x["t"]) <= SLACK:
            continue
        if "event" in row and any(abs(f["t"] - x["t"]) <= SLACK and (not f.get("to") or nearest(f["to"], at)[0] == x["who"]) for f in fx):
            continue  # 저절로 나오는 이펙트는 상태가 바뀌는 순간에 시작한다
        if any(f["name"] in SHOTS and who == x["who"] and t > x["t"] for t, who, f in lands):
            continue  # 병사의 사격
        out.append("%s %s %s→%s %.2f초, 이펙트 %s" % (x["who"], x["what"], x["was"][:12], x["now"][:12], x["t"], [round(t, 2) for t, who, _ in lands if who == x["who"]]))
    for x in fx:
        if x.get("gap", 0) > 6:
            out.append("%s: 몸에서 %d픽셀 떨어져 터진다" % (x["name"], x["gap"]))
        if x.get("to") and x["name"] not in ("summon_burst", "summon_circle") and nearest(x["to"], at)[1] > 45:
            out.append("%s: 대상에서 %d픽셀 떨어져 있다" % (x["name"], nearest(x["to"], at)[1]))
    if row.get("wrong"):
        out.append("있어야 할 효과나 이펙트가 빠졌다")
    if row["done"] < 0:
        out.append("행동이 끝나지 않았다")
    return out


rows = [r for f in sorted(glob.glob(sys.argv[1] + "/*.json")) for r in json.load(open(f))]
bad = 0
for f in sorted(glob.glob(sys.argv[1] + "/*.log")):  # 죽거나 오류가 난 조각은 통과가 아니다
    text = open(f, errors="replace").read()
    if "SCRIPT ERROR" in text or not os.path.exists(f[:-4] + ".json"):
        bad += 1
        print("%s: 오류가 났거나 결과가 없다" % f)
for r in rows:
    found = check(r)
    if found:
        bad += 1
        print(r.get("card") or r.get("event") or "%s %s/%s/%s/%s" % (r["foe"], r["act"], r["status"], r["look"], r["target"]))
        for line in found[:4]:
            print("    " + line)
print("이펙트 점검: %d줄 가운데 문제 %d줄" % (len(rows), bad))
sys.exit(1 if bad or not rows else 0)
