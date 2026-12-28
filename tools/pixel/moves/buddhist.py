"""불교 적. 갑옷과 옷자락을 겹겹이 두른 정면 그림이라 팔·무기·소매·광배를 따로 떼어 저마다의 물건으로 연기한다.

한 동작은 25칸 안팎, 그림 14장쯤이다. 늘어지는 것(소매, 밧줄, 염주)은 cloth 뼈이고, `ready` 가 팔이 어디로 가든 아래로 늘어지게 값을 채운다.
광배는 보이지 않는 팔(armH)이 받친 tool 이라 각도 O 로 돌고, 커진 복사본(haloBig)을 갈아 끼워 번쩍인다.
"""
import copy
import math
import numpy as np
from choreo import CTRL, EASE, ZERO, key, mix, letter_arms, arm_weapons
from flex import Flex, ik
from skeleton import ang, near


# ── 뼈대 도구 ──
def fat(poly, d=1.2):
    """다각형을 바깥으로 d 만큼 넓힌다: 무기를 떼어 낸 자리에 테두리가 남지 않게 한다"""
    n = len(poly)
    turn = 1 if sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(n)) > 0 else -1
    out = []
    for i, (x, y) in enumerate(poly):
        (px, py), (qx, qy) = poly[i - 1], poly[(i + 1) % n]
        dx, dy = qx - px, qy - py
        L = math.hypot(dx, dy) or 1
        out.append((x + turn * dy / L * d, y - turn * dx / L * d))
    return out


def outside(poly):
    return [(-5, -5), (900, -5), (900, 900), (-5, 900), (-5, -5), *poly, poly[0], (-5, -5)]


def bone(s, name):
    return next(b for b in s["bones"] if b["name"] == name)


def drop(s, *names):
    s["bones"] = [b for b in s["bones"] if b["name"] not in names]


def limb(s, side, poly, shoulder, elbow, grip, z, r=12):
    """팔을 새로 만든다: poly 안쪽만 팔이고 어깨·팔꿈치·쥔 손의 자리를 준다"""
    drop(s, "arm" + side, "fore" + side)
    s["bones"] += [dict(name="arm" + side, role="arm", a=shoulder, b=elbow, r=r, z=z, cut=[poly], keep=[outside(poly)]),
                   dict(name="fore" + side, role="fore", a=elbow, b=grip, r=r, z=z + .1, up="arm" + side, keep=[outside(poly)])]


def spare(s, art, shoulder, elbow, wrist, shift, z, robe=None, palm=None):
    """접힌 채 그려져 가늘어 보이는 팔 B 가 뻗을 때 갈아 끼울 팔 D: 다른 팔의 그림 art 를 shift 만큼 옮겨 쓴다. 자세는 저절로 B 를 따른다"""
    go = lambda p: (p[0] + shift[0], p[1] + shift[1])
    gone = dict(hidden=True, reach=.1, keep=[EVERY])
    s["bones"] += [dict(name="armD", role="arm", a=go(shoulder), b=go(elbow), r=1, z=z, twin="B", clone=[(art, shift)], **gone),
                   dict(name="foreD", role="fore", a=go(elbow), b=go(wrist), r=12, z=z + .1, up="armD", **gone)]
    if robe:
        a, b, poly = robe
        s["bones"].append(dict(name="sleeveD", role="wing", up="foreD", a=go(a), b=go(b), r=1, z=z - .1, clone=[(poly, shift)], **gone))
    if palm:
        s["bones"].append({**bone(s, palm), "name": palm + "D", "hand": "D", "up": "foreD", "copy": palm, "hidden": True, "cut": []})


LONG = {"armB": True, "armD": False, "sleeveB": True, "sleeveD": False, "palm": True, "palmD": False}  # 팔 B 를 긴 팔 D 로 갈아 끼운다


def tool(name, key, hand, a, b, z, *polys, **o):
    return dict(name=name, key=key, role="tool", hand=hand, up="fore" + hand, a=a, b=b, r=1, z=z, cut=[fat(p) for p in polys], **o)


def borrow(name, key, hand, a, b, z, poly, **o):
    """그림의 다른 곳에서 빌려 온 물건 (원래 자리는 그대로 둔다): 손에 커진 불꽃을 얹을 때 쓴다"""
    return dict(name=name, key=key, role="tool", hand=hand, up="fore" + hand, a=a, b=b, r=1, z=z, hidden=True, reach=.1, keep=[EVERY], clone=[(poly, (0, 0))], **o)


def cloth(name, up, a, b, z, *polys, **o):
    return dict(name=name, role="cloth", a=a, b=b, r=4, z=z, up=up, cut=list(polys), **o)


def sleeve(name, up, a, b, z, *polys, **o):
    """넓은 소매: 천보다 덜 말리고 손목에서 곧게 늘어진다"""
    return {**cloth(name, up, a, b, z, *polys, **o), "role": "wing"}


def mend(s, **polys):
    for b in s["bones"]:
        if b["name"] in polys:
            b["mend"] = polys[b["name"]]


def ghost_arm(s, name, at, grip, far=None):
    """그림이 없는 팔: 몸에 붙은 자리 at 에서 grip 에 있는 것(광배, 새, 연꽃)을 받친다. far 까지 뻗을 수 있다"""
    d = np.subtract(grip, at)
    D = np.hypot(*d)
    mid = np.add(at, d * .5) + np.array([-d[1], d[0]]) / D * math.sqrt(max((far or D * 1.35) ** 2 - D * D, 1)) / 2
    every = [(-5, -5), (900, -5), (900, 900), (-5, 900)]
    s["bones"] += [dict(name="arm" + name, role="arm", a=tuple(at), b=tuple(mid), r=1, z=-3, hidden=True, reach=.1, keep=[every]),
                   dict(name="fore" + name, role="fore", a=tuple(mid), b=tuple(grip), r=1, z=-3, up="arm" + name, hidden=True, reach=.1, keep=[every])]


def leg(s, name, poly, hip, knee, ankle, toe, z, r=(24, 20, 13), bend=1):
    """다리 한 짝: 넓적다리·정강이·발이 한 장으로 휜다. bend=-1 이면 무릎이 뒤로 나온다 (정면으로 벌려 선 뒷다리)"""
    top = min(y for _, y in poly)
    xs = [x for x, y in poly if y < top + 14]
    robe = [([(min(xs), top - 110), (max(xs), top - 110), (max(xs), top + 8), (min(xs), top + 8)], (0, 0))] if top > hip[1] + 60 else []  # 옷에 가려 없는 넓적다리는 그 자리의 옷감으로 잇는다
    s["bones"] += [dict(name="thigh" + name, role="thigh", a=hip, b=knee, r=r[0], z=z, knee=bend, cut=[poly], keep=[outside(poly)], clone=robe),
                   dict(name="shin" + name, role="shin", a=knee, b=ankle, r=r[1], z=z + .1, up="thigh" + name, keep=[EVERY]),
                   dict(name="foot" + name, role="foot", a=ankle, b=toe, r=r[2], z=z + .2, up="shin" + name, keep=[EVERY])]


def cloud(s, y, at, core, *feet):
    """발밑의 구름: 두 발을 따라다니는 단단한 조각. core 는 구름 안을 지나는 선, feet 는 발에 가려 있던 자리와 그곳 구름의 윗선"""
    p = [(-5, y), (900, y), (900, 900), (-5, 900)]
    s["bones"].append(dict(name="cloud", role="skirt", a=(at, y), b=(at, y + 1), r=4, z=-1.9, reach=.1, cut=[p], hold=[(*core, 14)], keep=[outside(p)], mend=[[(x, max(q, top)) for x, q in f] for f, top in feet]))


def halo(s, at, center, top, *polys, z=-2, big=1.12, **o):
    """광배: O 로 돌리고 hide=FLARE 로 커진다"""
    ghost_arm(s, "H", at, center)
    for part, d in (("keep", 4), ("mend", 5)):  # 머리 둘레의 머리카락 테두리까지 비워야 광배에 얼룩이 남지 않는다
        if part in o:
            o[part] = [fat(p, d) for p in o[part]]
    s["bones"] += [tool("halo", "O", "H", center, top, z, *polys, **o), dict(tool("haloBig", "Q", "H", center, top, z), copy="halo", size=big, hidden=True)]


FLARE = {"halo": True, "haloBig": False}


def split(s, line, z=-1):
    """긴 옷을 가운데 줄에서 앞뒤 자락으로 나눠 저마다의 발을 따라가게 한다"""
    k = bone(s, "skirt")
    drop(s, "skirt")
    lo, hi = [(-5, line[0][1] - 40), *[(-5, 900)]], [(900, 900), (900, line[0][1] - 40)]
    s["bones"] += [{**k, "name": "skirtK", "leg": "K", "z": z}, {**k, "name": "skirtM", "z": z - .05, "copy": "skirtK"},
                   {**k, "name": "skirtF", "leg": "F", "z": z + .1, "cut": [[*line, (line[-1][0], 900), *hi, (line[0][0], line[0][1] - 40)]]}]


def angle(v):
    return v[0] if isinstance(v, tuple) else v


def turned(v, off):
    return (v[0] + off, *v[1:]) if isinstance(v, tuple) else v + off


def ready(rig, table, hang=(), wrist=()):
    """rig 을 부른 뒤 동작표를 마무리한다. 자세에 그 이름의 값을 적으면 적은 값을 쓴다.
    hang = [(천 뼈, 팔 또는 무기 각도)] (셋째에 True 를 적으면 위팔; 자세의 '이름_' 값은 늘어진 데서 더 흔드는 각도): 그것이 돌아간 만큼 되돌려 아래로 늘어뜨린다. both=f 를 적은 자세에서는 팔 A 도 B 의 무기 자루를 쥔다. wrist = [(무기 각도, 팔)]: 따로 떼어 낸 손·물건이 아래팔을 따라 돈다"""
    table, done = copy.deepcopy(table), []

    def go(s):
        rig(s)
        s["bones"].sort(key=lambda b: {"skirt": 0, "thigh": 0, "shin": 0, "foot": 0, "wing": 1, "cloth": 1, "tail": 1, "tool": 3}.get(b["role"], 2) - 9 * (b["name"] == "halo"))  # 나중에 떼는 것이 이긴다: 옷 → 팔·머리 → 무기
        letter_arms(s)
        arm_weapons(s)
        by = {b["name"]: b for b in s["bones"]}
        home = {k: v for k, v in ZERO.items()}
        arms, twins = {}, []
        for n, b in by.items():
            f = by.get("fore" + n[-1])
            if b["role"] == "arm" and f:
                L = sum(np.hypot(*np.subtract(o["b"], o["a"])) for o in (b, f))
                out = np.subtract(f["b"], b["a"])
                lead = np.dot(np.subtract(b["b"], b["a"]), (out[1], -out[0])) <= 0  # 원래 그림에서 팔꿈치가 뒤·아래로 나와 있다
                if not lead:
                    b["bow"] = -1
                home[n[-1]] = (ang(b["a"], f["b"]), float(np.hypot(*np.subtract(f["b"], b["a"])) / L))
                arms[n[-1]] = (b, f)
            if b["role"] == "tool":
                home[b["key"]] = b.get("rest", ang(b["a"], b["b"]))
        for n, b in by.items():
            if b.get("twin"):
                home[n[-1]] = home[b["twin"]]
                b["bow"] = by["arm" + b["twin"]].get("bow", 1)
                twins.append((n[-1], b["twin"]))
        home.update({n: 0 for n, *_ in hang})

        def swing(side, v, upper=False):
            """아래팔(upper 면 위팔)이 처음 그림에서 돌아간 각도"""
            u, f = arms[side]
            A, E, H = (np.array(p, float) for p in (u["a"], f["a"], f["b"]))
            l1, l2 = np.hypot(*(E - A)), np.hypot(*(H - E))
            g, d = v[side]
            G = d * (l1 + l2) * np.array([math.sin(math.radians(g)), math.cos(math.radians(g))])
            E2, G = ik(np.zeros(2), G, l1, l2, -v["bow"][0 if side == "A" else 1] * u.get("bow", 1))
            r1 = ang(A, E) - ang((0, 0), E2)
            if upper:
                return near(r1)
            return r1 + near(ang(E, H) - ang(E2, G) - r1)

        def grasp(v, f):
            """팔 A 가 B 의 무기 자루(손에서 길이의 f 배)를 쥐는 자세"""
            o = Flex.__new__(Flex)
            neck, hip, o.R = (np.array(p, float) for p in s["trunk"])
            o.hip, o.L = hip, np.hypot(*(neck - hip))
            o.d = (neck - hip) / o.L
            o.n = np.array([-o.d[1], o.d[0]])
            sp = o.spine(v)
            S = {c: o.trunk(arms[c][0]["a"], sp, v, 1.25)[0][0] for c in "AB"}
            L = {c: sum(np.hypot(*np.subtract(q["b"], q["a"])) for q in arms[c]) for c in "AB"}
            w = next(b for b in by.values() if b["role"] == "tool" and b["hand"] == "B" and not b.get("hidden"))
            way = lambda g: np.array([math.sin(math.radians(g)), math.cos(math.radians(g))])
            G = S["B"] + min(v["B"][1], .998) * L["B"] * way(v["B"][0]) + f * np.hypot(*np.subtract(w["b"], w["a"])) * way(v[w["key"]])
            d = G - S["A"]
            g = math.degrees(math.atan2(d[0], d[1]))
            return v["A"][0] + near(g - v["A"][0]), min(np.hypot(*d) / L["A"], .99)
        def droop(v, n, side, upper):
            r = swing(side, v, upper) if side in arms else home[side] - v[side]
            return (360 * round(r / 360) - r) * (.62 if by[n]["role"] == "cloth" else .95)

        def finer(keys, autos):
            """자세 사이의 그림에서도 소매가 늘어지고 두 손이 자루를 놓지 않게, 그릴 그림마다 자세를 하나씩 적는다. 그림 수와 때는 그대로다"""
            out, now, was = [], {**{b: 0 for b in by}, **home}, {}
            for k, auto in zip(keys, autos):
                to = {**now, **{a: v for a, v in k.items() if a not in CTRL}}
                n, ease = k["tick"], EASE[k["ease"]]
                if k.get("arc"):  # 칼빛은 한 자세 안에서 지나온 길로 그린다
                    out.append({**now, **k} if not out else k)
                    now, was = to, auto
                    continue
                step, i = 2 if n > 3 else 1, 0
                while i < n:
                    j = min(i + step, n)
                    e = ease(j / n)
                    v = {a: mix(now.get(a, q), q, e) for a, q in to.items()}
                    for name, side, *upper in hang:
                        if name in auto and j < n:
                            v[name] = droop(v, name, side, upper) + mix(was.get(name, 0), auto[name], e)
                    for name, side in wrist:
                        if name in auto and j < n:
                            v[name] += near(home[name] - swing(side, v) - v[name])
                    if "both" in auto and "both" in was and j < n:
                        v["A"] = grasp(v, mix(was["both"], auto["both"], e))
                    v.update(tick=1, ease="lin", hold=j - i - 1)
                    if j == n:
                        v["hold"] += max(0, k.get("hold", 0))
                        v["hit"] = k.get("hit", False)
                    out.append(v)
                    i = j
                now, was = to, auto
            return out

        flip = tuple(by.get("arm" + c, {}).get("bow", 1) for c in "AB")
        for keys in table.values():
            now = dict(home)
            if any(keys is d for d in done):
                continue
            done.append(keys)
            autos = []
            at = next((i for i, k in enumerate(keys) if k.get("hit")), None)
            if at is not None:  # 맞는 순간이 0.3초보다 이르면 읽히지 않는다: 첫 준비 자세를 늘린다
                keys[0]["tick"] += max(0, 9 - sum(k["tick"] + max(0, k.get("hold", 0)) for k in keys[:at]) - keys[at]["tick"])
            turns = [*arms, *(b["key"] for b in by.values() if b["role"] == "tool")]
            carry, most = dict.fromkeys(turns, 0), 185 if keys is table.get("debuff") else 255
            for k in keys:
                auto = {}
                if k.pop("rest", False):  # 돌아올 때도 가까운 쪽으로
                    auto = {n: 0 for n, *_ in [*hang, *wrist] if n not in k}
                    k.update({a: turned(v, 360 * round((angle(now[a]) - angle(v)) / 360) - carry[a]) if a in turns else v for a, v in home.items() if a not in k and a != "bow"})
                    k.update({a: 0 for a in now if a in by and a not in k and a not in home})  # 천과 날개도 처음 그림으로
                k.update({d: k[b] for d, b in twins if b in k})
                for n in turns:  # 먼 쪽으로 풍차 돌듯 돌지 않게 한 바퀴씩 옮긴다. 첫 자세로 갈 때는 늘 가까운 쪽
                    if n in k:
                        d = angle(k[n]) + carry[n] - angle(now[n])
                        if abs(d) > (180 if k is keys[0] else most):
                            carry[n] -= 360 * round(d / 360)
                        k[n] = turned(k[n], carry[n])
                now.update(k)
                if "both" in k:
                    auto["both"] = k.pop("both")
                    now["A"] = k["A"] = grasp(now, auto["both"])
                # 굽힌 채 그려진 팔은 처음 자리에서만 그 굽이를 지키고, 움직이면 팔꿈치가 뒤·아래로 온다 (bow 를 적으면 그쪽)
                now["bow"] = k["bow"] = tuple(b * f if c in home and not np.allclose(turned(now[c], -360 * round((angle(now[c]) - angle(home[c])) / 360)), home[c]) else 1 for b, f, c in zip(k.get("bow", (1, 1)), flip, "AB"))
                for n, side, *upper in hang:
                    if n not in k:
                        auto[n] = k.pop(n + "_", 0)
                        k[n] = droop(now, n, side, upper) + auto[n]
                for n, side in wrist:
                    if n not in k and side in k:
                        now[n] = k[n] = now[n] + near(home[n] - swing(side, now) - now[n])
                        auto[n] = 0
                now.update(k)
                autos.append(auto)
            if hang or wrist or any("both" in a for a in autos):
                keys[:] = finer(keys, autos)
    return go, table


def share(table, **same):
    """같은 동작을 나눠 쓴다: attack="holy_fire" """
    for a, b in same.items():
        table[a] = table[b]
    return table


SET = {}


# ── 그림을 통째로 다시 나누는 도구: 좌상·입상처럼 옷과 광배가 크게 겹친 그림 ──
def anew(s, neck, hip, wide, face):
    """머리만 남기고 뼈를 새로 시작한다. face 는 머리의 테두리"""
    s["trunk"] = (neck, hip, wide)
    top = min(face, key=lambda p: p[1])
    s["bones"] = [dict(name="head", role="head", a=neck, b=top, r=14, z=3, cut=[face], keep=[outside(face)])]


def low(s, y, at, r, z=-1, poly=None, **o):
    """y 아래의 옷자락·받침. at 은 허리"""
    p = poly or [(-5, y), (900, y), (900, 900), (-5, 900)]
    s["bones"].append(dict(name="skirt", role="skirt", a=(at[0], y), b=(at[0], 636), r=r, z=z, cut=[p], keep=[outside(p)], **o))


def circle(cx, cy, r, a0=0, a1=360, r0=0, n=30):
    """원·부채꼴·고리 (각도: 0 오른쪽, 90 위)"""
    at = lambda q, i: (cx + q * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy - q * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
    return [at(r, i) for i in range(n + 1)] + ([at(r0, i) for i in range(n, -1, -1)] if r0 else [(cx, cy)] if a1 - a0 < 360 else [])


def patchwork(*holes):
    """빈 자리 (다각형, (dx, dy)) 를 dx, dy 만큼 떨어진 곳의 그림으로 메우는 clone 값"""
    return [([(x + dx, y + dy) for x, y in poly], (-dx, -dy)) for poly, (dx, dy) in holes]


EVERY = [(-5, -5), (900, -5), (900, 900), (-5, 900)]


def aura(s, at, center, figure, floor, z=-3, big=1.08, fill=(), mend=()):
    """floor 위에서 몸을 뺀 나머지 전부가 불길·후광이다. 몸이 비킨 자리는 fill(patchwork 로 옆의 불길을 옮긴다)과 mend(둘레 색)로 메운다"""
    halo(s, at, center, (center[0], center[1] - 100), z=z, big=big)
    bone(s, "halo").update(cut=[[(-5, -5), (900, -5), (900, floor), (-5, floor)]], keep=[figure], mend=list(mend), clone=patchwork(*fill))


def plaster(s, *holes, z=.1):
    """팔이 비킨 가슴 자리에 깨끗한 옷감을 덧댄다 (hole 은 patchwork 와 같다). 몸통과 함께 휜다"""
    (x, y), (dx, dy) = holes[0][0][0], holes[0][1]
    s["bones"].append(dict(name="chest", role="head", face=False, a=(x + dx, y + dy), b=(x + dx, y + dy + 5), r=1, z=z, reach=.1, keep=[EVERY], clone=patchwork(*holes)))


def panel(x0, x1, y0, y1, dx, dy=0):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], (dx, dy)


def ride(x=0, up=0, squat=0, **o):
    """받침·구름을 탄 채로 미끄러지고 떠오른다"""
    return dict(x=x, squat=squat - up, F=(x, up, 0), K=(x, up, 0), **o)


# ── 강화와 약화: 박자는 같고 자세는 저마다 준다 ──
def swell(gather, burst, settle=None, hush=5):
    """힘이 차오른다: 웅크려 모았다가 터뜨린다"""
    return [key(hush, "io", **{**dict(squat=40, body=12, curl=16, head=12, puff=.97), **gather}),
            key(4, "out", **{**dict(squat=4, body=-8, curl=-13, head=-9, puff=1.05), **burst}),
            key(6, "io", **{**dict(body=-6, curl=-9, puff=1.02), **(settle or {})}),
            key(5, "io", rest=True)]


def sag(jolt, slump, sway=None, low=7):
    """맥이 풀린다: 움찔한 뒤 무너졌다가 겨우 선다"""
    return [key(3, "out", **{**dict(x=-14, squat=16, body=-9, curl=-8, head=-14, face="pain"), **jolt}),
            key(6, "io", **{**dict(x=-8, squat=80, pelvis=5, body=24, curl=26, head=30), **slump}),
            key(low, "io", **{**dict(squat=86, head=35), **(sway or {})}),
            key(6, "io", rest=True)]


# ── 부동명왕: 무거운 검과 견삭(번뇌를 묶는 밧줄). 발을 떼지 않는 왕이라 땅을 밟을 때마다 묵직하다 ──
def acalanatha(s):
    limb(s, "A", [(88, 190), (100, 200), (100, 225), (92, 262), (90, 275), (78, 290), (72, 310), (66, 335), (64, 362), (70, 375), (68, 385), (66, 402), (45, 403), (30, 395), (28, 370), (28, 350), (26, 320), (24, 300), (30, 285), (38, 265), (45, 240),
                  (52, 215), (62, 200), (75, 190)], (82, 212), (55, 290), (48, 388), 4)
    limb(s, "B", [(200, 195), (228, 200), (240, 222), (250, 245), (262, 270), (270, 285), (275, 300), (275, 330), (272, 350), (280, 365), (284, 380), (276, 392), (264, 398), (256, 392), (250, 380), (242, 372), (242, 350), (238, 330), (234, 310),
                  (232, 290), (222, 275), (212, 262), (205, 245), (198, 225)], (218, 212), (250, 290), (262, 384), 5)
    hilt = [(277, 364), (284, 345), (287, 331), (302, 331), (302, 352), (292, 364), (286, 374)]
    s["bones"] += [cloth("rope", "foreA", (50, 392), (40, 545), 3.9, [(28, 385), (32, 400), (45, 402), (66, 402), (70, 378), (78, 395), (82, 430), (80, 470), (62, 482), (45, 470), (38, 455), (34, 478), (40, 500), (38, 530), (40, 552), (20, 554), (20, 530),
                                                                             (24, 490), (24, 460), (20, 450), (8, 455), (8, 435), (14, 410), (20, 395)]),
                   tool("sword", "T", "B", (262, 384), (130, 582), 4.9, hilt,
                        [(222, 384), (232, 382), (240, 392), (250, 390), (262, 396), (274, 400), (272, 412), (262, 420), (250, 424), (248, 436), (200, 500), (165, 548), (138, 578), (128, 584), (128, 572), (145, 535), (180, 480), (222, 425), (230, 408), (224, 395)],
                        clone=[(hilt, (-13, 19)), (hilt, (-24, 34))], second=-.1)]
    s["bones"].append(cloth("apron", "body", (150, 372), (150, 530), -.5, [(98, 385), (205, 385), (201, 500), (176, 528), (130, 530), (100, 505)]))
    s["trunk"] = (*s["trunk"][:2], 76)
    bone(s, "thighB")["clone"] = [([(66, 380), (128, 380), (124, 545), (62, 545)], (106, 0))]
    mend(s, apron=[[(140, 480), (190, 420), (204, 420), (200, 500), (176, 528), (135, 528)]])


def acalanatha_p2(s):
    limb(s, "A", [(140, 188), (122, 182), (106, 172), (94, 164), (86, 150), (80, 122), (84, 100), (104, 80), (130, 62), (150, 54), (170, 40), (178, 30), (190, 34), (196, 52), (186, 58), (170, 68), (160, 76), (150, 90), (141, 110), (138, 125), (135, 135), (137, 150),
                  (150, 166)], (128, 172), (102, 108), (186, 42), 4)
    limb(s, "B", [(206, 20), (225, 22), (242, 38), (256, 54), (276, 64), (292, 75), (302, 95), (307, 106), (302, 130), (292, 150), (286, 170), (268, 182), (250, 187), (240, 166), (250, 150), (253, 130), (262, 115), (255, 100), (240, 76), (225, 62), (206, 57),
                  (190, 48), (185, 30), (194, 20)], (264, 172), (288, 104), (212, 30), 5)
    knob = [(222, 19), (238, 8), (248, 3), (253, 14), (244, 25), (231, 28)]
    grip = [(224, 18), (238, 11), (242, 22), (230, 28)]
    s["bones"] += [tool("sword", "T", "B", (212, 28), (0, 116), 4.9, knob, [(145, 22), (160, 14), (174, 26), (173, 50), (160, 56), (150, 59), (100, 81), (50, 101), (5, 119), (-1, 115), (20, 97), (60, 74), (110, 51), (138, 40), (145, 30)],
                        clone=[(grip, (-12, 5)), (grip, (-24, 10)), (grip, (-36, 15)), (grip, (-48, 20))], second=.1),
                   cloth("lash", "body", (280, 214), (325, 8), -1.6, [(272, 204), (300, 218), (340, 230), (368, 200), (372, 160), (330, 112), (300, 60), (302, -2), (336, -2), (346, 88), (393, 120), (393, 250), (330, 250), (272, 222)]),
                   cloth("lashB", "body", (106, 198), (28, 196), -1.6, [(-2, 168), (86, 168), (112, 190), (106, 206), (50, 242), (-2, 242)]),
                   cloth("apron", "body", (195, 372), (195, 522), -.5, [(146, 385), (250, 385), (246, 500), (222, 522), (176, 522), (148, 505)])]
    s["trunk"] = (*s["trunk"][:2], 80)
    # 머리 둘레의 흰 빛은 팔과 머리 사이에만 그려져 있어, 움직이면 투구처럼 보인다. 쉴 때만 남긴다
    face = [(195, 52), (206, 75), (216, 97), (228, 92), (232, 118), (262, 104), (264, 112), (230, 136), (233, 150), (240, 175), (226, 187), (215, 200), (195, 207), (175, 200), (163, 187), (153, 172), (158, 145), (162, 136), (128, 115), (129, 109), (160, 121), (157, 93), (171, 98), (183, 76)]
    bone(s, "head").update(cut=[face], keep=[outside(face)])
    s["bones"].insert(0, dict(name="glow", role="head", face=False, a=(150, 60), b=(150, 130), r=3, z=-1.8, reach=.1, cut=[[(120, 42), (285, 42), (275, 150), (250, 160), (242, 176), (150, 176), (138, 150)]], hold=[((150, 60), (150, 140), 8), ((240, 80), (240, 140), 8)]))


def acala(k):
    """k 는 사나움: 몸이 커질수록 더 깊이 디디고 더 크게 감는다"""
    return {
        "holy_arrow": [
            # 칼을 어깨 뒤로 눕혀 감았다가 한 발 내디디며 칼끝으로 멀리 겨눠 찌른다
            key(6, "out", x=-30 * k, squat=70 * k, K=(-54 * k, 0, 0), F=(10, 0, 0), pelvis=4, body=-8, curl=-6, head=8, twist=30, B=(-64, .62), T=84, A=(74, .8), apron=-8),
            key(2, "in", x=70, squat=46, F=(130, 34, -12), K=(-54 * k, 0, 32), pelvis=8, body=12, curl=0, twist=6, B=(-20, .46), T=88, apron=20),
            key(2, "out", hit=True, hold=2, x=140 * k, squat=96 * k, F=(196 * k, 0, 0), K=(-10, 0, 50), pelvis=12, body=24, curl=10, head=-4, twist=-34, B=(90, .98), T=90, A=(-64, .82), apron=26, face="shout"),
            key(4, "out", x=146 * k, squat=102 * k, body=27, B=(88, .96), apron=0),
            key(5, "io", x=60, squat=40, F=(90, 22, 0), K=(0, 0, 14), pelvis=2, body=8, curl=4, head=0, twist=0, B=(40, .8), T=20, A=(-20, .9), face=""),
            key(5, "io", rest=True)],
        "holy_fire": [
            # 두 손으로 칼을 정수리 위로 치켜들었다가 땅에 내리꽂아 불길을 솟게 한다
            key(6, "out", x=-20, squat=-6, K=(-34, 0, 0), F=(16, 0, 0), pelvis=-6, body=-16, curl=-18, head=-12, twist=-6, B=(176, .84), T=206, A=(160, .8), grab=1, apron=-10, face="shout"),
            key(2, "in", x=20, squat=30, F=(70, 40, 0), body=2, curl=-4, B=(130, .8), T=100, apron=14),
            key(2, "out", hit=True, arc=("T", .8), hold=3, x=66, squat=140 * k, F=(118, 0, 0), K=(-30, 0, 66), pelvis=10, body=30, curl=22, head=-14, twist=8, B=(48, .66), T=2, apron=30),
            key(6, "io", squat=146 * k, body=33, curl=24, head=-20, apron=4),
            key(4, "io", x=30, squat=50, F=(50, 14, 0), K=(0, 0, 16), pelvis=2, body=10, curl=8, head=0, twist=0, B=(24, .8), T=0, grab=0, A=(-8, .9), face=""),
            key(5, "io", rest=True)],
        "hex": [
            # 견삭을 등 뒤로 크게 휘둘러 감았다가 상대에게 던져 옭아맨다
            key(5, "out", x=-24, squat=44, K=(-44, 0, 0), F=(0, 0, 0), pelvis=2, body=-12, curl=-10, head=6, twist=-34, A=(214, .84), B=(-28, .8), T=-60, rope=-60),
            key(2, "in", x=20, squat=40, F=(70, 20, 0), body=4, curl=0, twist=0, A=(166, .8), rope=-70),
            key(2, "out", hit=True, hold=2, x=70 * k, squat=74 * k, F=(120 * k, 0, 0), K=(-34, 0, 36), pelvis=8, body=22, curl=10, head=-6, twist=36, A=(98, .98), rope=-6, B=(-50, .8), T=-80, apron=18, face="shout"),
            key(4, "io", x=64 * k, squat=80 * k, body=14, curl=4, twist=22, A=(84, .7), rope=6, apron=0),
            key(5, "io", rest=True)],
        "guard": [
            # 칼을 세워 몸 앞을 막고 두 발로 땅을 밟아 누른다
            key(3, "out", squat=-6, F=(30, 34, 0), body=-6, curl=-6, B=(110, .6), T=150, A=(60, .7)),
            key(3, "in", hit=True, squat=84 * k, F=(50, 0, 0), K=(-50, 0, 0), pelvis=2, body=8, curl=12, head=4, twist=-22, B=(64, .56), T=184, A=(52, .74), apron=14),
            key(9, "io", squat=88 * k, body=10, curl=14, T=180, apron=0),
            key(5, "io", rest=True)],
        "power": [
            # 칼을 몸에 붙여 숨을 모았다가 불길 속에서 하늘을 가른다
            key(6, "io", squat=74, K=(-44, 0, 0), F=(40, 0, 0), body=16, curl=20, head=18, twist=10, B=(20, .55), T=150, A=(30, .6), puff=.96),
            key(3, "out", hit=True, hold=2, squat=30, body=-12, curl=-20, head=-20, twist=-10, B=(150, .82), T=168, A=(-60, .8), puff=1.05, apron=-12, face="shout"),
            key(7, "io", squat=36, body=-10, T=172, puff=1.02, apron=4),
            key(5, "io", rest=True)],
        "buff": swell(dict(A=(16, .62), B=(24, .62), T=10, K=(-30, 0, 0), F=(30, 0, 0)), dict(A=(-52, .8), B=(52, .8), T=40, apron=-8)),
        "debuff": sag(dict(A=(-24, .9), B=(30, .9), T=0), dict(B=(34, .72), T=0, A=(10, .9), K=(-40, 0, 44), F=(30, 0, 0), squat=110), dict(squat=118)),
    }


ACALA = share(acala(1), attack="holy_arrow", cast="hex")
ACALA["holy_arrow_strong"] = [
    # 밧줄로 끌어당기듯 몸을 비틀어 감고, 앞발을 멀리 던지며 온몸의 무게로 꿰뚫는다
    key(6, "out", x=-50, squat=110, K=(-80, 0, 0), F=(20, 0, 0), pelvis=8, body=14, curl=14, head=0, twist=40, B=(-70, .7), T=78, A=(84, .9), apron=-8),
    key(5, "io", x=-60, squat=124, body=18, curl=18, twist=44, B=(-76, .74), T=84, A=(92, .96)),
    key(2, "in", x=110, squat=40, F=(200, 60, -20), K=(-60, 10, 46), pelvis=12, body=20, curl=4, twist=6, B=(-30, .5), T=90, A=(20, .7), apron=30, face="shout"),
    key(2, "out", hit=True, hold=4, x=230, squat=130, F=(300, 0, 0), K=(40, 0, 60), pelvis=16, body=36, curl=14, head=-10, twist=-40, B=(88, .99), T=90, A=(-80, .9), apron=36),
    key(5, "io", x=236, squat=138, body=39, B=(86, .97), apron=0),
    key(6, "io", x=110, squat=50, F=(140, 26, 0), K=(40, 10, 14), pelvis=4, body=10, curl=6, head=0, twist=0, B=(40, .8), T=20, A=(-10, .9), face=""),
    key(6, "io", rest=True)]

ACALA_1 = share(acala(1.12), attack="holy_arrow", cast="hex")
ACALA_1["holy_fire"] = [
    # 검은 불길을 끌어올리듯 칼을 땅에서부터 크게 쳐올린 뒤 그대로 머리 위에서 내려친다
    key(5, "out", x=-40, squat=100, K=(-70, 0, 0), F=(20, 0, 0), pelvis=6, body=26, curl=18, head=0, twist=34, B=(-60, .8), T=-86, A=(60, .7), apron=-8),
    key(3, "out", arc=("T", 1), x=40, squat=10, F=(100, 0, 0), K=(-50, 0, 40), pelvis=-4, body=-14, curl=-18, head=-6, twist=-30, B=(168, .95), T=190, A=(-40, .8), apron=24, face="shout"),
    key(2, "in", hit=True, arc=("T", 1), hold=3, x=120, squat=136, F=(180, 0, 0), K=(-10, 0, 60), pelvis=14, body=38, curl=24, head=-8, twist=10, B=(58, .95), T=54, A=(-70, .8), apron=34),
    key(5, "io", squat=144, body=42, curl=26, T=46, apron=0),
    key(5, "io", x=50, squat=46, F=(70, 18, 0), K=(0, 0, 16), pelvis=2, body=10, curl=6, head=0, twist=0, B=(24, .8), T=10, A=(-10, .9), face=""),
    key(5, "io", rest=True)]

ACALA_2 = share({
    "holy_arrow": [
        # 치켜든 칼을 뒤로 더 젖혔다가 뛰어들며 두 손으로 창처럼 내지른다
        key(6, "out", x=-50, squat=70, K=(-70, 0, 0), F=(0, 0, 0), pelvis=-4, body=-18, curl=-16, head=-6, twist=24, B=(196, .7), T=290, A=(180, .7), grab=1, lash=-20, lashB=14),
        key(2, "in", x=110, squat=0, F=(200, 80, -24), K=(-20, 40, 50), pelvis=6, body=4, curl=-6, twist=0, B=(150, .7), T=160, lash=-50, lashB=-20),
        key(2, "out", hit=True, arc=("T", .9), hold=3, x=220, squat=134, F=(290, 0, 0), K=(20, 0, 62), pelvis=16, body=36, curl=16, head=-16, twist=-24, B=(86, .97), T=88, grab=.9, apron=34, lash=-40, lashB=-40),
        key(5, "io", x=226, squat=142, body=40, T=86, apron=0, lash=10, lashB=10),
        key(5, "io", x=90, squat=40, F=(120, 24, 0), K=(30, 0, 18), pelvis=0, body=4, curl=0, head=0, twist=0, B=(150, .8), T=200, A=(170, .7), lash=-6, lashB=0),
        key(5, "io", rest=True)],
    "holy_fire": [
        # 두 발로 뛰어올라 떨어지며 칼을 땅에 박는다. 끊어진 밧줄이 위로 튄다
        key(5, "out", x=-10, squat=110, K=(-40, 0, 0), F=(40, 0, 0), pelvis=6, body=20, curl=20, head=10, B=(150, .56), T=250, A=(150, .56), grab=1, lash=16, lashB=-12),
        key(3, "out", x=60, squat=-16, F=(110, 50, 30), K=(0, 60, 50), pelvis=-6, body=-20, curl=-24, head=-16, B=(184, .7), T=262, lash=-26, lashB=26, apron=-14),
        key(2, "in", hit=True, arc=("T", .35), hold=3, x=120, squat=150, F=(190, 0, 0), K=(30, 0, 64), pelvis=12, body=38, curl=28, head=-16, B=(56, .8), T=14, lash=-54, lashB=50, apron=34),
        key(6, "io", squat=156, body=42, curl=30, lash=6, lashB=-4, apron=0),
        key(4, "io", x=50, squat=46, F=(70, 18, 0), K=(0, 0, 16), pelvis=0, body=6, curl=0, head=0, B=(150, .76), T=190, A=(160, .7), grab=0),
        key(5, "io", rest=True)],
    "hex": [
        # 한 손을 떼어 끊어진 밧줄을 채찍처럼 후려친다
        key(5, "out", x=-20, squat=40, K=(-44, 0, 0), F=(0, 0, 0), body=-12, curl=-12, twist=-30, A=(226, .8), B=(172, .86), T=236, lash=-30, lashB=30),
        key(3, "out", hit=True, hold=2, x=70, squat=78, F=(120, 0, 0), K=(-40, 0, 36), pelvis=8, body=20, curl=8, head=-8, twist=36, A=(94, .98), B=(200, .8), T=250, lash=60, lashB=-60, apron=18),
        key(6, "io", squat=84, body=16, A=(84, .84), lash=20, lashB=-10, apron=0),
        key(5, "io", rest=True)],
    "power": [
        # 칼을 내려 안았다가 하늘로 찌르며 포효한다
        key(6, "io", squat=90, K=(-50, 0, 0), F=(50, 0, 0), body=24, curl=26, head=24, B=(60, .5), T=196, A=(70, .5), grab=1, puff=.95, lash=18, lashB=-18),
        key(3, "out", hit=True, hold=2, squat=40, K=(-50, 0, 0), F=(50, 0, 0), body=-16, curl=-24, head=-26, B=(160, .74), T=166, puff=1.07, apron=-14, lash=-40, lashB=40),
        key(7, "io", squat=48, body=-14, puff=1.03, lash=-24, lashB=24, apron=4),
        key(5, "io", rest=True)],
    "buff": swell(dict(B=(196, .6), A=(180, .6), T=300, K=(-30, 0, 0), F=(30, 0, 0)), dict(squat=34, B=(130, .8), A=(230, .8), T=150, lash=-30, lashB=30)),
    "debuff": sag(dict(B=(150, .8), T=270), dict(B=(70, .66), T=10, A=(40, .7), grab=1, K=(-40, 0, 44), F=(30, 0, 0), squat=120, lash=24, lashB=-24), dict(squat=128)),
}, attack="holy_arrow", cast="power")

SET["buddhist_acalanatha"] = ready(acalanatha, ACALA, [("rope", "A")])
SET["buddhist_acalanatha_p1"] = ready(acalanatha, ACALA_1, [("rope", "A")])
for a in ACALA_2.values():
    for k in a:
        if not k.get("rest"):
            k["hide"] = {"glow": True}
SET["buddhist_acalanatha_p2"] = ready(acalanatha_p2, ACALA_2)


# ── 대일여래: 앉은 채로 떠올라 손바닥으로 누른다. 광배가 손짓을 따라 커지고 앞으로 나온다 ──
def vairocana(s):
    anew(s, (187, 190), (187, 390), 88, [(165, 68), (187, 60), (209, 68), (213, 80), (228, 94), (231, 122), (228, 165), (216, 176), (207, 190), (187, 200), (168, 190), (158, 176), (146, 165), (143, 122), (147, 94), (162, 80)])
    low(s, 384, (187, 390), 70)
    R = [(244, 200), (229, 215), (226, 250), (234, 290), (249, 320), (244, 340), (224, 350), (189, 352), (189, 387), (214, 387), (244, 380), (274, 382), (303, 386), (293, 340), (300, 310), (292, 270), (279, 220), (264, 205)]
    limb(s, "B", R, (262, 222), (284, 318), (232, 366), 4)
    limb(s, "A", [(375 - x, y) for x, y in R], (113, 222), (91, 318), (170, 368), 4.3)
    s["bones"] += [tool("palm", "T", "B", (232, 366), (189, 370), 3.9, [(189, 350), (224, 349), (236, 356), (238, 378), (214, 388), (189, 388)])]
    dome = [p for p in circle(187, 112, 112, -48, 228)[:-1]] + [(140, 184), (187, 178), (234, 184)]
    foot = [p for p in circle(187, 112, 110, 200, 340)[:-1]]
    halo(s, (187, 200), (187, 112), (187, 2), dome, clone=patchwork(
        ([(134, 56), (187, 56), (187, 172), (134, 172)], (-50, 0)), ([(187, 56), (240, 56), (240, 172), (187, 172)], (50, 0)),
        ([p for p in foot if p[0] < 187] + [(187, 222), (187, 150)], (-48, -92)), ([(187, 150), (187, 222)] + [p for p in foot if p[0] > 187], (48, -92))))


FRONT = {"halo": 6, "haloBig": 6}
VAIRO = share({
    "holy_strike": [
        # 여래신장: 떠올라 손을 거두었다가, 미끄러져 나가며 손바닥으로 하늘을 눌러 온다
        key(6, "out", **ride(-26, 46), body=-9, curl=-8, head=6, twist=26, B=(-40, .5), A=(70, .62)),
        key(2, "in", **ride(50, 40), body=8, curl=0, twist=4, B=(60, .34), A=(40, .6)),
        key(2, "out", hit=True, hold=2, **ride(120, 6), pelvis=4, body=18, curl=8, head=-10, twist=-30, B=(94, .99), T=186, A=(20, .5), hide=FLARE),
        key(5, "io", **ride(126, 0), body=20, B=(92, .97), T=182),
        key(4, "io", **ride(60, 14), body=6, curl=2, head=0, twist=0, B=(50, .6), A=(40, .5), hide={}),
        key(6, "io", rest=True)],
    "holy_fire": [
        # 두 손을 머리 위 광배까지 올렸다가 양옆으로 눌러 내리면 빛이 온 땅으로 번진다
        key(6, "out", **ride(0, 60), body=-6, curl=-10, head=-10, A=(212, .92), B=(150, .92), puff=1.03),
        key(3, "io", **ride(0, 70), body=-8, curl=-12, hide=FLARE),
        key(2, "in", hit=True, hold=3, **ride(0, 0, 14), body=8, curl=10, head=6, A=(-66, .95), B=(66, .95), T=150, puff=.98),
        key(6, "io", **ride(0, 0, 4), body=5, curl=6, A=(-60, .9), B=(60, .9)),
        key(6, "io", rest=True)],
    "holy_arrow_strong": [
        # 광배를 두 손 앞으로 끌어내려 법륜처럼 세웠다가 그대로 밀어 보낸다
        key(7, "io", **ride(-20, 30), body=-8, curl=-8, head=4, A=(214, .85), B=(146, .85), H=(176, .8), hide=FLARE),
        key(6, "io", **ride(-34, 40), body=-12, curl=-10, head=8, twist=8, A=(100, .55), B=(108, .5), H=(80, .5), O=0, Q=0, z=FRONT),
        key(2, "in", hit=True, hold=3, **ride(80, 10), pelvis=4, body=20, curl=8, head=-8, twist=0, A=(92, .99), B=(90, .99), H=(82, .99)),
        key(6, "io", **ride(90, 4), body=23, H=(84, .99)),
        key(4, "io", **ride(40, 20), body=4, curl=0, head=0, A=(60, .5), B=(60, .5), H=(150, .7), O=180, Q=180, hide={}, z={}),
        key(6, "io", rest=True)],
    "hex": [
        # 한 손으로 땅을 짚어 증명하고 다른 손을 들어 눈을 내리깐다: 땅이 무거워진다
        key(6, "out", **ride(0, 24), body=-7, curl=-6, head=-8, twist=-14, A=(214, .8), B=(60, .5)),
        key(3, "in", hit=True, hold=2, **ride(16, 0, 8), body=14, curl=12, head=14, twist=16, A=(26, .98), B=(128, .72), T=184, hide=FLARE),
        key(7, "io", **ride(18, 0, 12), body=16, curl=14, head=18),
        key(6, "io", rest=True)],
    "guard": [
        # 두 손바닥을 세워 보이고 광배가 앞을 가린다
        key(5, "out", **ride(-16, 10), body=-8, curl=-4, A=(60, .5), B=(60, .5)),
        key(3, "out", hit=True, hold=2, **ride(-10, 0), body=4, curl=4, head=2, A=(120, .8), B=(100, .84), T=182, H=(100, .7), z=FRONT, hide=FLARE),
        key(8, "io", **ride(-10, 6), H=(98, .72)),
        key(5, "io", rest=True, z={})],
    "power": [
        # 합장해 숨을 모으고 떠오른다. 광배가 한 번 크게 숨 쉰다
        key(6, "io", **ride(0, 0, 14), body=8, curl=14, head=16, A=(58, .56), B=(-58, .56), puff=.96),
        key(4, "out", hit=True, hold=2, **ride(0, 70), body=-4, curl=-8, head=-10, A=(76, .52), B=(-76, .52), puff=1.05, hide=FLARE),
        key(7, "io", **ride(0, 60), head=-6, puff=1.02),
        key(6, "io", rest=True)],
    "buff": swell(dict(**ride(0, 0, 12), A=(20, .6), B=(-20, .6)), dict(**ride(0, 40), A=(-40, .8), B=(40, .8), hide=FLARE), ride(0, 34)),
    "debuff": sag(dict(**ride(-14, 0), A=(-20, .8), B=(20, .8)), dict(**ride(-10, 0, 26), body=20, curl=24, head=26, A=(10, .85), B=(4, .85), H=(168, .86)), dict(**ride(-10, 0, 30), H=(164, .84))),
}, attack="holy_strike", cast="power")
SET["buddhist_mahavairocana"] = ready(vairocana, VAIRO, wrist=[("T", "B")])


# 2단계: 받침 위에 일어섰다. 우주의 불길이 몸을 감싸고 두 손의 번개로 친다
def vairocana_p1(s):
    anew(s, (177, 140), (180, 330), 82, [(146, 55), (156, 38), (177, 33), (197, 38), (207, 56), (211, 86), (208, 122), (199, 132), (190, 146), (177, 152), (163, 146), (154, 132), (145, 126), (142, 88)])
    figure = [(140, 128), (138, 100), (126, 92), (126, 72), (142, 68), (152, 38), (177, 31), (201, 38), (210, 66), (228, 72), (228, 92), (212, 100), (212, 126), (228, 136), (247, 145), (260, 166), (269, 198), (264, 206), (271, 232), (281, 262), (275, 300), (271, 340), (277, 420), (270, 456), (254, 460), (251, 485), (258, 512), (246, 522),
              (263, 562), (272, 583), (292, 590), (292, 624), (250, 636), (180, 641), (110, 637), (64, 623), (62, 592), (84, 584), (104, 540), (108, 522), (97, 510), (104, 488), (85, 487), (75, 460), (75, 378), (66, 352), (65, 328), (75, 304), (75, 262), (83, 222), (83, 196), (89, 164), (104, 143), (130, 136)]
    low(s, 400, (180, 330), 84, poly=[(100, 330), (258, 330), (258, 512), (246, 522), (264, 562), (272, 583), (294, 590), (294, 640), (60, 640), (60, 592), (84, 584), (104, 540), (108, 522), (97, 510), (104, 484)])
    aura(s, (177, 200), (177, 300), figure, 588, big=1.1, mend=[[(136, 30), (216, 30), (230, 70), (230, 140), (124, 140), (124, 70)]], fill=[
        panel(60, 118, 130, 588, -56), panel(118, 178, 130, 588, -112, 6), panel(177, 232, 130, 588, 112, 6), panel(232, 294, 130, 588, 58)])
    limb(s, "A", [(118, 142), (128, 160), (126, 195), (122, 230), (118, 270), (115, 300), (113, 320), (102, 350), (98, 378), (86, 378), (80, 362), (66, 350), (65, 325), (76, 308), (75, 270), (83, 225), (83, 197), (89, 163), (104, 143)], (106, 168), (97, 262), (90, 350), 4)
    limb(s, "B", [(240, 142), (258, 164), (269, 198), (264, 206), (271, 232), (280, 262), (274, 286), (256, 288), (244, 266), (237, 242), (226, 216), (212, 212), (206, 188), (212, 165), (222, 150), (240, 152)], (248, 172), (262, 262), (234, 208), 5)
    s["bones"] += [tool("palm", "T", "B", (234, 208), (238, 152), 5.2, [(205, 188), (212, 164), (222, 149), (245, 149), (251, 166), (246, 188), (243, 204), (240, 214), (224, 214), (212, 212)]),
                   sleeve("sleeveA", "foreA", (94, 330), (92, 482), 3.9, [(66, 352), (80, 362), (88, 378), (99, 376), (104, 350), (114, 318), (118, 330), (112, 420), (106, 484), (86, 488), (75, 460), (75, 378)]),
                   sleeve("sleeveB", "foreB", (262, 272), (262, 456), 4.9, [(238, 244), (246, 268), (257, 286), (274, 284), (276, 300), (271, 340), (278, 420), (270, 456), (254, 460), (244, 430), (240, 330)])]
    spare(s, [(118, 142), (128, 160), (126, 195), (122, 230), (118, 270), (115, 300), (113, 318), (76, 310), (75, 270), (83, 225), (83, 197), (89, 163), (104, 143)], (106, 168), (97, 256), (95, 312), (142, 4), 5,
          ((94, 316), (92, 482), [(75, 306), (118, 318), (118, 330), (112, 420), (106, 484), (86, 488), (75, 460), (75, 382), (99, 376), (104, 350)]), "palm")


HANG, WRIST = [("sleeveA", "A"), ("sleeveB", "B"), ("sleeveD", "D")], [("T", "B")]
VAIRO_1 = share({
    "holy_strike": [
        # 받침째 솟구쳤다가 떨어지며 번개 어린 손바닥을 내지른다
        key(6, "out", **ride(-30, 70), pelvis=-3, body=-12, curl=-10, head=4, twist=26, B=(-50, .55), A=(74, .75), hide=FLARE),
        key(2, "in", **ride(80, 56), pelvis=4, body=8, curl=-4, twist=4, B=(70, .4), A=(40, .6)),
        key(2, "out", hit=True, hold=3, **ride(170, 0, 40), pelvis=8, body=24, curl=12, head=-12, twist=-34, B=(92, .99), T=182, A=(-50, .8), hide={**FLARE, **LONG}),
        key(5, "io", **ride(176, 0, 46), body=27, B=(90, .97), T=180, hide=LONG),
        key(4, "io", **ride(80, 16), pelvis=0, body=6, curl=0, head=0, twist=0, B=(60, .6), A=(0, .9), hide={}),
        key(5, "io", rest=True)],
    "holy_fire": [
        # 두 팔을 끌어안아 불길을 모았다가 활짝 벌려 우주를 터뜨린다
        key(6, "out", **ride(0, 0, 60), pelvis=4, body=18, curl=20, head=14, A=(66, .62), B=(-50, .56), puff=.95),
        key(3, "out", hit=True, hold=4, **ride(0, 60), pelvis=-2, body=-12, curl=-18, head=-16, A=(-104, .97), B=(104, .97), T=140, puff=1.06, hide={**FLARE, **LONG}, O=186, Q=186),
        key(7, "io", **ride(0, 50), body=-9, curl=-14, A=(-96, .95), B=(96, .95), puff=1.03),
        key(6, "io", rest=True)],
    "guard": [
        # 받침을 쿵 내리찍고 손바닥을 세운다
        key(4, "out", **ride(-10, 50), body=-8, curl=-6, B=(110, .6), A=(30, .8)),
        key(2, "in", hit=True, hold=2, **ride(-6, 0, 50), pelvis=3, body=8, curl=12, head=2, twist=-22, B=(98, .86), T=180, A=(74, .7), hide={**FLARE, **LONG}),
        key(8, "io", **ride(-6, 0, 54), body=10, curl=14),
        key(6, "io", rest=True)],
    "power": [
        # 불길이 뒤로 휘돌고 두 손이 하늘과 땅을 가리킨다
        key(6, "io", **ride(0, 0, 40), body=12, curl=16, head=16, twist=12, A=(40, .6), B=(20, .5), puff=.96),
        key(3, "out", hit=True, hold=2, **ride(0, 40), body=-10, curl=-14, head=-18, twist=-12, B=(168, .97), A=(-14, .98), puff=1.05, hide={**FLARE, **LONG}, O=172, Q=172),
        key(7, "io", **ride(0, 34), body=-8, puff=1.02, O=176, Q=176),
        key(5, "io", rest=True)],
    "buff": swell(dict(**ride(0, 0, 40), A=(50, .6), B=(-30, .5)), dict(**ride(0, 30), A=(-60, .85), B=(60, .85), hide={**FLARE, **LONG}), ride(0, 26)),
    "debuff": sag(dict(**ride(-16, 0), A=(-20, .9), B=(40, .8)), dict(**ride(-10, 0, 80), body=24, curl=26, head=30, A=(16, .9), B=(10, .9)), ride(-10, 0, 88)),
}, attack="holy_strike", cast="power")
SET["buddhist_mahavairocana_p1"] = ready(vairocana_p1, VAIRO_1, HANG, WRIST)


# 3단계: 천 개의 무기를 든 손이 등 뒤에서 부채처럼 펴지고 닫힌다. 위·가운데·아래 부채가 시간차로 움직인다
def vairocana_p2(s):
    anew(s, (185, 140), (190, 330), 82, [(152, 70), (160, 48), (186, 38), (211, 48), (218, 72), (220, 100), (216, 124), (208, 134), (198, 148), (185, 154), (172, 148), (160, 134), (152, 126), (149, 96)])
    low(s, 400, (190, 330), 84, poly=[(112, 330), (264, 330), (263, 512), (252, 500), (262, 540), (272, 552), (320, 550), (324, 640), (48, 640), (48, 560), (74, 520), (88, 540), (104, 560), (112, 510), (106, 500), (114, 484)])
    fan = lambda name, a, b, poly: dict(name=name, role="wing", a=a, b=b, r=26, z=-3, cut=[poly], keep=[outside(poly), figure])
    figure = [(146, 126), (148, 66), (158, 44), (186, 36), (213, 44), (222, 66), (222, 124), (232, 138), (252, 142), (268, 168), (276, 196), (282, 236), (286, 262), (284, 300), (280, 330), (284, 420), (276, 452), (258, 456), (250, 520), (110, 520), (112, 482),
              (96, 482), (88, 460), (86, 376), (78, 356), (78, 326), (88, 300), (86, 250), (92, 222), (92, 194), (100, 160), (116, 142), (134, 138)]
    s["bones"] += [fan("fanTa", (130, 176), (116, 20), [(84, 60), (84, 0), (176, -2), (176, 30), (148, 62), (150, 150), (130, 172), (106, 172), (92, 110)]),
                   fan("fanMa", (116, 200), (30, 110), [(-2, 50), (40, 50), (54, -2), (90, -2), (92, 60), (102, 120), (122, 178), (108, 214), (-2, 214)]),
                   fan("fanLa", (112, 230), (34, 300), [(-2, 214), (112, 206), (124, 240), (96, 340), (84, 420), (56, 452), (-2, 430)]),
                   fan("fanTb", (244, 176), (252, 20), [(196, 30), (196, -2), (262, -2), (266, 40), (322, 40), (322, 96), (292, 110), (276, 172), (240, 172), (226, 150), (240, 62)]),
                   fan("fanMb", (258, 200), (345, 120), [(324, 40), (346, 40), (348, 60), (372, 60), (372, 214), (268, 214), (256, 190), (280, 160), (296, 108), (324, 96)]),
                   fan("fanLb", (264, 230), (340, 420), [(372, 212), (266, 208), (254, 236), (284, 300), (286, 340), (300, 440), (340, 476), (372, 470)])]
    limb(s, "A", [(118, 142), (134, 158), (132, 195), (128, 230), (124, 270), (120, 300), (118, 322), (110, 350), (108, 376), (94, 376), (86, 356), (78, 350), (78, 326), (88, 306), (86, 262), (92, 222), (91, 196), (99, 162)], (112, 168), (104, 262), (98, 350), 4)
    limb(s, "B", [(250, 142), (266, 164), (277, 196), (276, 210), (284, 240), (286, 264), (280, 288), (262, 290), (250, 266), (244, 242), (234, 216), (220, 212), (216, 188), (224, 160), (238, 150)], (256, 172), (270, 262), (242, 208), 5)
    s["bones"] += [tool("palm", "T", "B", (242, 208), (242, 152), 5.2, [(216, 190), (222, 164), (234, 148), (250, 150), (258, 168), (254, 190), (250, 212), (236, 216), (220, 212)]),
                   sleeve("sleeveA", "foreA", (104, 330), (100, 480), 3.9, [(86, 356), (94, 376), (108, 376), (112, 350), (120, 318), (126, 330), (120, 420), (114, 480), (96, 484), (87, 460), (85, 378)]),
                   sleeve("sleeveB", "foreB", (268, 272), (268, 452), 4.9, [(244, 246), (252, 270), (262, 288), (280, 286), (284, 300), (280, 340), (286, 420), (276, 454), (258, 456), (250, 430), (246, 330)])]
    spare(s, [(118, 142), (134, 158), (132, 195), (128, 230), (124, 270), (120, 300), (118, 320), (86, 312), (88, 304), (86, 262), (92, 222), (91, 196), (99, 162)], (112, 168), (104, 256), (103, 314), (144, 4), 5,
          ((102, 318), (100, 480), [(86, 306), (120, 318), (126, 330), (120, 420), (114, 480), (96, 484), (87, 460), (85, 382), (108, 376), (112, 350)]), "palm")


def fans(top=0, mid=0, low=0):
    """세 층의 부채. + 는 위로 편다, - 는 앞으로 모은다"""
    return dict(fanTa=top, fanTb=-top, fanMa=mid, fanMb=-mid, fanLa=low, fanLb=-low)


SPREAD = fans(8, 16, 26)
VAIRO_2 = share({
    "holy_strike": [
        # 모든 손이 뒤로 젖혀졌다가 한꺼번에 앞으로 쏟아지며 함께 친다
        key(6, "out", **ride(-40, 60), pelvis=-4, body=-14, curl=-12, head=2, twist=26, B=(-50, .55), A=(214, .8), fanTa=-30, fanMa=-20, fanLa=10, fanTb=-34, fanMb=-30, fanLb=-44),
        key(2, "in", **ride(90, 50), pelvis=4, body=10, curl=-4, twist=4, B=(70, .4), A=(150, .7)),
        key(2, "out", hit=True, hold=3, **ride(180, 0, 50), pelvis=10, body=28, curl=14, head=-14, twist=-30, B=(92, .99), T=182, A=(84, .95), hide=LONG, fanTa=44, fanMa=30, fanLa=40, fanTb=46, fanMb=36, fanLb=-30, face="shout"),
        key(5, "io", **ride(186, 0, 56), body=31, fanTa=50, fanTb=52, fanMb=42),
        key(4, "io", **ride(80, 14), pelvis=0, body=6, curl=0, head=0, twist=0, B=(60, .6), A=(10, .8), **fans(4, 8, 8), hide={}, face=""),
        key(5, "io", rest=True, **fans())],
    "holy_fire": [
        # 천 손이 한데 모였다가 가슴의 빛과 함께 활짝 터진다
        key(6, "out", **ride(0, 0, 70), pelvis=4, body=18, curl=20, head=16, A=(66, .62), B=(-50, .56), puff=.95, **fans(12, 40, 60)),
        key(3, "out", hit=True, hold=4, **ride(0, 70), pelvis=-2, body=-14, curl=-20, head=-20, A=(-104, .97), B=(104, .97), T=140, hide=LONG, puff=1.07, **fans(-22, -10, 14), face="shout"),
        key(7, "io", **ride(0, 60), body=-11, curl=-16, A=(-98, .95), B=(98, .95), puff=1.03, **fans(-16, -4, 20)),
        key(6, "io", rest=True, **fans())],
    "holy_arrow": [
        # 위의 손부터 아래로 차례차례 무기를 겨누고, 가슴의 빛을 두 손으로 쏘아 보낸다
        key(6, "out", **ride(-30, 30), body=-12, curl=-10, head=4, twist=16, A=(60, .45), B=(60, .4), fanTa=20, fanTb=30, fanMa=-10, fanMb=-10, fanLa=0, fanLb=0),
        key(4, "io", **ride(-40, 40), body=-15, curl=-12, twist=20, fanTa=60, fanTb=66, fanMa=20, fanMb=20, fanLa=10, fanLb=-30, puff=1.04),
        key(2, "out", hit=True, hold=2, **ride(70, 0, 30), pelvis=6, body=22, curl=8, head=-12, twist=-18, A=(92, .98), B=(88, .98), T=176, hide=LONG, fanTa=74, fanTb=80, fanMa=60, fanMb=40, fanLa=50, fanLb=-60, puff=1, face="shout"),
        key(6, "io", **ride(76, 0, 36), body=25),
        key(5, "io", **ride(20, 8), pelvis=0, body=4, curl=0, head=0, twist=0, A=(10, .85), B=(40, .6), **fans(10, 10, 10), hide={}, face=""),
        key(5, "io", rest=True, **fans())],
    "hex": [
        # 부채를 접고 고개를 숙였다가, 눈을 부릅뜨며 아래 손들로 짓누른다
        key(5, "out", **ride(0, 40), body=-8, curl=-6, head=-10, B=(150, .8), A=(212, .8), **fans(-10, 14, 34)),
        key(3, "in", hit=True, hold=2, **ride(24, 0, 50), pelvis=4, body=16, curl=14, head=6, B=(62, .95), hide=LONG, A=(20, .95), **fans(10, -24, -20)),
        key(7, "io", **ride(24, 0, 56), body=18, curl=16, **fans(6, -28, -24)),
        key(5, "io", rest=True, **fans())],
    "buff": swell(dict(**ride(0, 0, 50), A=(50, .6), B=(-30, .5), **fans(10, 26, 40)), dict(**ride(0, 40), A=(-60, .85), B=(60, .85), hide=LONG, **fans(-14, -6, 10)), ride(0, 34)),
    "debuff": sag(dict(**ride(-16, 0), A=(-20, .9), B=(40, .8), **fans(-10, -10, -10)), dict(**ride(-10, 0, 90), body=26, curl=26, head=32, A=(16, .9), B=(10, .9), **fans(-34, -40, -20)), dict(**ride(-10, 0, 98), **fans(-38, -46, -22))),
}, attack="holy_strike", cast="hex", power="holy_fire")
SET["buddhist_mahavairocana_p2"] = ready(vairocana_p2, VAIRO_2, HANG, WRIST)


# ── 불의 부처: 두 손에 받친 불씨가 커진다. 앉은 연꽃이 통째로 불꽃처럼 튀어 오른다 ──
PLUME = [(174, 0), (186, 30), (202, 42), (206, 78), (192, 98), (174, 104), (156, 98), (142, 78), (146, 42), (162, 30)]


def agni(s):
    anew(s, (173, 218), (174, 380), 84, [(158, 160), (140, 150), (142, 128), (156, 116), (152, 100), (166, 70), (174, 60), (184, 92), (192, 104), (190, 116), (204, 128), (208, 150), (198, 162), (206, 180), (202, 204), (190, 206), (184, 218), (173, 222), (162, 218), (156, 206), (146, 204), (142, 180), (150, 166)])
    low(s, 374, (174, 380), 60)
    figure = [(140, 214), (146, 200), (138, 140), (152, 118), (174, 66), (196, 118), (210, 140), (202, 200), (206, 212), (244, 224), (256, 250), (264, 276), (260, 310), (264, 330), (262, 348), (300, 364), (302, 385), (900, 385), (900, 900), (-5, 900), (-5, 385), (46, 385), (50, 364), (86, 348), (84, 330), (88, 310),
              (84, 276), (92, 250), (104, 224)]
    aura(s, (174, 280), (174, 190), figure, 392, big=1.12, mend=[[(150, 112), (168, 60), (174, 52), (190, 84), (200, 116)]], fill=[
        panel(136, 174, 90, 226, -38), panel(174, 212, 90, 226, 38), panel(40, 131, 222, 392, -55, -30), panel(131, 174, 222, 392, -95, -30), panel(174, 217, 222, 392, 95, -30), panel(217, 306, 222, 392, 55, -30)])
    L = [(118, 222), (134, 235), (138, 270), (131, 290), (128, 310), (145, 328), (160, 338), (175, 342), (175, 366), (160, 365), (138, 362), (120, 354), (98, 338), (88, 316), (91, 285), (86, 270), (97, 240), (106, 226)]
    limb(s, "A", L, (113, 240), (106, 318), (166, 354), 4)
    limb(s, "B", [(349 - x, y) for x, y in L], (236, 240), (243, 318), (183, 354), 4.3)
    s["bones"] += [tool("flame", "T", "B", (175, 350), (175, 292), 6, [(160, 346), (158, 326), (168, 306), (174, 296), (184, 314), (191, 332), (188, 347)]),
                   borrow("flameBig", "U", "B", (174, 96), (174, 2), 6, PLUME, size=1.25), borrow("flameA", "V", "A", (174, 96), (174, 2), 6, PLUME, size=1.25)]


BLAZE = {"flame": True, "flameBig": False}
AGNI = share({
    "holy_strike": [
        # 불씨를 손바닥에 올려 뒤로 젖혔다가 앞으로 던지듯 밀어친다
        key(6, "out", **ride(-24, 40), body=-10, curl=-8, head=8, twist=24, B=(150, .7), A=(30, .6), hide=BLAZE),
        key(2, "in", **ride(40, 30), body=6, curl=-2, twist=2, B=(130, .6), T=160, U=150),
        key(2, "out", hit=True, hold=2, **ride(96, 0, 10), pelvis=3, body=20, curl=8, head=-8, twist=-28, B=(92, .99), T=96, U=96, A=(-30, .8), hide={**BLAZE, **FLARE}),
        key(5, "io", **ride(100, 0, 14), body=22, T=120, U=120, hide=FLARE),
        key(4, "io", **ride(50, 12), body=5, curl=0, head=0, twist=0, B=(50, .6), T=180, U=180, A=(0, .8), hide={}),
        key(5, "io", rest=True)],
    "holy_fire_strong": [
        # 불꽃으로 솟구쳐 두 손의 불을 하늘에 모았다가, 연꽃째 내리꽂아 온 땅을 태운다
        key(6, "io", **ride(0, 0, 24), body=14, curl=18, head=18, A=(40, .6), B=(-40, .6), puff=.94, hide=BLAZE),
        key(6, "out", **ride(20, 130), body=-10, curl=-14, head=-14, A=(206, .95), B=(154, .95), puff=1.05, hide={**BLAZE, **FLARE, "flameA": False}),
        key(3, "io", **ride(24, 140), body=-12, A=(210, .97), B=(150, .97)),
        key(3, "in", hit=True, hold=4, **ride(60, 0, 34), pelvis=2, body=14, curl=16, head=8, A=(-70, .97), B=(70, .97), T=80, U=80, V=280, puff=.96),
        key(7, "io", **ride(60, 0, 20), body=8, curl=10, A=(-62, .93), B=(62, .93), T=150, U=150, V=210, hide=FLARE),
        key(6, "io", rest=True, V=180)],
    "hex": [
        # 불씨를 불어 재를 흩날린다: 고개를 숙이고 손바닥을 입가로 가져간다
        key(6, "io", **ride(-10, 14), body=-6, curl=-4, head=-6, B=(136, .5), A=(20, .7)),
        key(3, "out", hit=True, hold=2, **ride(14, 6), body=12, curl=10, head=18, B=(112, .72), T=110, U=110, hide=BLAZE),
        key(7, "io", **ride(16, 4), body=14, curl=12, head=22, T=100, U=100),
        key(5, "io", rest=True)],
    "guard": [
        # 두 팔을 벌려 등 뒤의 불길을 방패처럼 부풀린다
        key(4, "out", **ride(-8, 16), body=-4, curl=2, A=(40, .5), B=(-40, .5)),
        key(3, "out", hit=True, hold=2, **ride(-4, 0, 14), body=4, curl=8, A=(-46, .86), B=(46, .86), T=150, U=150, hide=FLARE, puff=1.03),
        key(8, "io", **ride(-4, 0, 18), curl=10, A=(-42, .84), B=(42, .84)),
        key(5, "io", rest=True)],
    "power": [
        # 불씨를 머리 위로 받들어 불기둥으로 키운다
        key(6, "io", **ride(0, 0, 18), body=10, curl=16, head=18, puff=.95),
        key(4, "out", hit=True, hold=2, **ride(0, 60), body=-8, curl=-12, head=-16, B=(158, .92), A=(202, .92), puff=1.05, hide={**BLAZE, **FLARE}),
        key(7, "io", **ride(0, 52), puff=1.02),
        key(5, "io", rest=True)],
    "buff": swell(dict(**ride(0, 0, 16)), dict(**ride(0, 30), A=(-30, .7), B=(40, .66), T=180, U=180, hide=BLAZE), ride(0, 24)),
    "debuff": sag(dict(**ride(-14, 0), A=(-10, .7), B=(20, .7)), dict(**ride(-8, 0, 28), body=20, curl=24, head=28, A=(14, .8), B=(0, .8), T=100), ride(-8, 0, 32)),
}, attack="holy_strike", cast="hex")
SET["buddhist_agni_buddha"] = ready(agni, AGNI)


# ── 관음: 발을 떼지 않고 미끄러진다. 버들가지와 정병, 긴 소매로 부드럽게 감았다가 한순간에 친다 ──
def guanyin_parts(s, G, z=0):
    """세 모습이 같은 몸이라 첫 그림의 좌표를 G 로 옮겨 쓴다"""
    P = lambda *q: [G(p) for p in q]
    anew(s, G((120, 128)), G((121, 290)), 62, P((118, 0), (142, 8), (157, 40), (160, 80), (154, 110), (150, 128), (136, 122), (120, 134), (104, 122), (90, 128), (84, 100), (84, 50), (97, 8)))
    y0 = G((0, 292))[1]
    low(s, y0, G((121, 292)), 40, poly=P((70, 292), (170, 292), (188, 484), (210, 470), (260, 720), (-24, 720), (30, 470), (52, 484)))
    limb(s, "A", P((86, 134), (99, 160), (101, 200), (99, 238), (120, 257), (137, 263), (135, 277), (105, 278), (88, 266), (70, 266), (40, 264), (22, 246), (25, 215), (36, 190), (49, 158), (64, 140)), G((66, 158)), G((46, 236)), G((112, 268)), 4)
    limb(s, "B", P((156, 134), (145, 160), (143, 196), (138, 176), (128, 172), (122, 184), (115, 190), (123, 199), (130, 222), (148, 238), (150, 257), (175, 264), (202, 267), (220, 246), (216, 212), (206, 190), (194, 158), (178, 140)), G((176, 158)), G((200, 238)), G((130, 194)), 5)
    dx, dy = np.subtract(G((100, 290)), G((100, 190))).round().astype(int).tolist()
    plaster(s, (P((96, 196), (104, 180), (150, 176), (176, 190), (176, 286), (98, 286)), (dx, dy)))
    s["bones"] += [sleeve("sleeveA", "foreA", G((66, 250)), G((52, 480)), 3.9, P((22, 238), (60, 236), (90, 262), (90, 292), (74, 330), (64, 400), (64, 470), (50, 486), (36, 466), (28, 400), (26, 300))),
                   sleeve("sleeveB", "foreB", G((182, 250)), G((192, 480)), 4.9, P((146, 236), (175, 262), (218, 248), (220, 290), (210, 390), (208, 470), (191, 486), (177, 462), (164, 380), (149, 330), (145, 280))),
                   tool("vase", "V", "A", G((120, 266)), G((119, 198)), 5.8, P((111, 196), (128, 196), (126, 220), (133, 245), (129, 266), (120, 271), (109, 266), (105, 245), (112, 225))),
                   tool("willow", "T", "B", G((126, 194)), G((142, 152)), 5.7, P((116, 192), (121, 165), (134, 150), (152, 151), (168, 175), (171, 208), (158, 214), (150, 186), (144, 166), (133, 170), (127, 193)))]


ROBES = [("sleeveA", "A"), ("sleeveB", "B")]


def guanyin(s):
    guanyin_parts(s, lambda p: p)


def drift(x=0, up=0, squat=0, trail=0):
    """발밑의 연꽃을 타고 미끄러진다. trail 은 치맛자락이 뒤에 남는 정도"""
    return dict(x=x, squat=squat - up, F=(x - trail, up, 0), K=(x - trail, up, 0))


GUANYIN = share({
    "holy_arrow": [
        # 버들가지를 정병에 적셔 어깨 뒤로 넘겼다가, 손목을 채며 물방울을 화살처럼 뿌린다
        key(6, "out", **drift(-30, 14, 10, -14), pelvis=-4, body=-12, curl=-12, head=6, twist=30, B=(212, .8), T=250, A=(40, .66), V=178),
        key(2, "in", **drift(40, 10, 10, 26), pelvis=6, body=10, curl=-4, twist=4, B=(160, .7), T=236, V=176),
        key(2, "out", hit=True, hold=2, **drift(90, 0, 40, 34), pelvis=10, body=24, curl=12, head=-10, twist=-30, B=(94, .98), T=92, A=(-30, .8), V=196),
        key(5, "io", **drift(94, 0, 44, 10), body=27, curl=14, B=(84, .95), T=70),
        key(4, "io", **drift(40, 6, 14), pelvis=2, body=6, curl=2, head=0, twist=0, B=(70, .6), T=150, A=(30, .6), V=180),
        key(5, "io", rest=True)],
    "holy_arrow_strong": [
        # 정병을 두 손으로 머리 위에 받들어 별빛을 담았다가, 병 입구를 겨눠 한 줄기로 쏟아 낸다
        key(7, "out", **drift(-10, 60), pelvis=-2, body=-10, curl=-14, head=-16, A=(168, .95), V=184, B=(190, .9), T=200, puff=1.03),
        key(6, "io", **drift(-30, 70, 0, -10), pelvis=-5, body=-16, curl=-14, head=2, twist=16, A=(206, .8), V=150),
        key(2, "in", hit=True, hold=4, **drift(90, 0, 50, 40), pelvis=10, body=26, curl=12, head=-14, twist=16, A=(96, .99), V=90, B=(-60, .9), T=250, puff=1),
        key(6, "io", **drift(96, 0, 56, 10), body=29, A=(94, .97), V=88),
        key(5, "io", **drift(40, 10, 10), pelvis=2, body=6, curl=2, head=0, twist=0, A=(50, .6), V=170, B=(60, .6), T=160),
        key(6, "io", rest=True)],
    "holy_fire": [
        # 소매를 안으로 휘감아 한 바퀴 돌 듯 움츠렸다가 양옆으로 활짝 뿌린다
        key(6, "out", **drift(0, 0, 60), pelvis=4, body=16, curl=20, head=18, twist=34, A=(70, .7), B=(-40, .6), V=160, T=210),
        key(3, "out", hit=True, hold=3, **drift(10, 50, 0, 16), pelvis=-4, body=-12, curl=-16, head=-14, twist=-20, A=(-100, .97), B=(102, .97), V=250, T=110, puff=1.04),
        key(7, "io", **drift(6, 40), body=-9, curl=-12, A=(-90, .94), B=(94, .94)),
        key(6, "io", rest=True)],
    "hex": [
        # 자비로운 얼굴로 정병을 기울여 독이 된 감로를 붓는다
        key(6, "io", **drift(-10, 24, 0, -8), pelvis=-3, body=-8, curl=-6, head=-8, A=(110, .8), V=176, B=(150, .7), T=190),
        key(3, "out", hit=True, hold=2, **drift(30, 14, 0, 14), pelvis=4, body=14, curl=12, head=14, twist=14, A=(104, .97), V=58, B=(-20, .7), T=160),
        key(7, "io", **drift(30, 10), body=16, curl=14, head=18, V=48),
        key(5, "io", rest=True)],
    "guard": [
        # 두 소매를 몸 앞에 겹쳐 하얀 벽을 세운다
        key(4, "out", **drift(0, 20), body=-8, curl=-6, A=(-60, .8), B=(60, .8), V=200, T=150),
        key(3, "out", hit=True, hold=2, **drift(-8, 0, 40), pelvis=3, body=8, curl=14, head=8, A=(84, .84), B=(56, .8), V=180, T=180, twist=10),
        key(8, "io", **drift(-8, 0, 46), body=10, curl=16),
        key(5, "io", rest=True)],
    "power": [
        # 떠오르며 버들가지로 하늘에 원을 그리고 정병을 높이 든다
        key(6, "io", **drift(0, 0, 40), body=12, curl=16, head=16, A=(30, .6), B=(20, .5), T=140, puff=.97),
        key(4, "out", hit=True, hold=2, **drift(0, 70), body=-8, curl=-14, head=-16, A=(-140, .9), V=186, B=(152, .95), T=196, puff=1.04),
        key(7, "io", **drift(0, 60), head=-12, T=176),
        key(5, "io", rest=True)],
    "buff": swell(dict(**drift(0, 0, 34), A=(24, .6), B=(20, .5), T=150), dict(**drift(0, 34), A=(-40, .74), V=190, B=(130, .8), T=170), drift(0, 28)),
    "debuff": sag(dict(**drift(-14, 0), A=(20, .7), B=(60, .6), T=150), dict(**drift(-10, 0, 74), body=22, curl=26, head=32, A=(14, .8), V=140, B=(10, .8), T=70), drift(-10, 0, 82)),
}, attack="holy_arrow", cast="hex")
SET["buddhist_guanyin"] = ready(guanyin, GUANYIN, ROBES)


# 2단계: 눈이 빛나고 학과 연꽃이 곁에 떠 있다. 학이 날아가 찌르고 연꽃이 돌며 막는다
def guanyin_p1(s):
    guanyin_parts(s, lambda p: (p[0] + 41, p[1]))
    ghost_arm(s, "C", (250, 200), (272, 150), 300)
    ghost_arm(s, "E", (80, 210), (48, 154), 240)
    s["bones"] += [tool("crane", "W", "C", (270, 152), (325, 148), 6, [(202, 66), (215, 68), (250, 130), (264, 125), (300, 84), (318, 88), (308, 132), (332, 140), (332, 154), (305, 154), (296, 185), (262, 196), (246, 190), (240, 170), (222, 150), (202, 100)]),
                   tool("bloom", "L", "E", (48, 154), (48, 112), -1.2, [(-2, 150), (12, 122), (40, 112), (72, 110), (100, 130), (102, 165), (88, 190), (70, 196), (74, 214), (70, 222), (56, 196), (10, 192), (-2, 170)])]


SHIELD = {"bloom": 6}
GUANYIN_1 = share({
    "holy_arrow": [
        # 버들가지로 겨눈 곳으로 학이 화살처럼 내리꽂힌다
        key(6, "out", **drift(-34, 30, 0, -14), pelvis=-4, body=-14, curl=-14, head=4, twist=30, B=(206, .85), T=236, A=(50, .7), V=170, C=(150, .5), W=130, L=200),
        key(2, "in", **drift(50, 20, 10, 30), pelvis=6, body=12, curl=-4, twist=4, B=(150, .7), T=200, C=(120, .7), W=100),
        key(2, "out", hit=True, hold=3, **drift(110, 0, 44, 40), pelvis=12, body=28, curl=12, head=-14, twist=-32, B=(92, .99), T=90, A=(-60, .85), V=214, C=(88, .98), W=84, L=260),
        key(5, "io", **drift(114, 0, 48, 10), body=31, C=(94, .95), W=96),
        key(5, "io", **drift(40, 10, 10), pelvis=2, body=6, curl=2, head=0, twist=0, B=(70, .6), T=150, A=(30, .6), V=180, C=(140, .5), W=110, L=200),
        key(5, "io", rest=True)],
    "holy_fire": [
        # 연꽃을 머리 위로 띄워 돌리다가 두 소매를 벌리며 빛을 터뜨린다
        key(6, "out", **drift(0, 0, 70), pelvis=4, body=18, curl=22, head=20, twist=30, A=(66, .7), B=(-40, .6), V=160, T=210, E=(120, .5), L=40, C=(196, .4), W=100),
        key(3, "out", hit=True, hold=4, **drift(10, 70, 0, 20), pelvis=-4, body=-14, curl=-18, head=-16, twist=-20, A=(-104, .98), B=(104, .98), V=256, T=106, E=(168, .98), L=-120, C=(140, .7), W=130, puff=1.05),
        key(7, "io", **drift(6, 58), body=-10, curl=-14, A=(-94, .95), B=(96, .95), L=-200),
        key(6, "io", rest=True, L=-180)],
    "hex": [
        # 빛나는 눈으로 내려다보며 정병을 높이 들어 거꾸로 쏟는다
        key(6, "out", **drift(-14, 44, 0, -10), pelvis=-4, body=-12, curl=-12, head=-10, A=(158, .9), V=186, B=(-20, .7), T=170, C=(170, .4), W=120),
        key(3, "in", hit=True, hold=2, **drift(40, 10, 10, 20), pelvis=6, body=18, curl=12, head=6, twist=16, A=(110, .99), V=32, C=(110, .6), W=80, L=220),
        key(7, "io", **drift(40, 6, 14), body=20, curl=14, V=22),
        key(5, "io", rest=True)],
    "guard": [
        # 연꽃이 돌며 앞으로 나와 방패가 되고 학이 날개로 감싼다
        key(4, "out", **drift(0, 24), body=-8, curl=-6, A=(-60, .8), B=(60, .8), V=200, T=150, E=(140, .5), L=120),
        key(3, "out", hit=True, hold=2, **drift(-8, 0, 44), pelvis=3, body=8, curl=14, head=6, A=(84, .84), B=(56, .8), V=180, T=180, twist=10, E=(94, .97), L=20, z=SHIELD, C=(150, .3), W=110),
        key(8, "io", **drift(-8, 0, 50), body=10, curl=16, L=-60),
        key(5, "io", rest=True, L=-180, z={})],
    "buff": swell(dict(**drift(0, 0, 40), A=(24, .6), B=(20, .5), T=150, C=(170, .3)), dict(**drift(0, 44), A=(-40, .74), V=190, B=(130, .8), T=170, C=(150, .45), W=120, E=(210, .5), L=240), drift(0, 36)),
    "debuff": sag(dict(**drift(-14, 0), A=(20, .7), B=(60, .6), T=150), dict(**drift(-10, 0, 80), body=24, curl=28, head=32, A=(14, .8), V=140, B=(10, .8), T=70, C=(80, .28), W=50, E=(-40, .35), L=250), drift(-10, 0, 90)),
}, attack="holy_arrow", cast="hex", power="holy_fire")
SET["buddhist_guanyin_p1"] = ready(guanyin_p1, GUANYIN_1, ROBES)


# 3단계: 천수관음. 등 뒤의 천 손이 세 겹 부채로 열리고 닫힌다
def guanyin_p2(s):
    guanyin_parts(s, lambda p: (180 + .87 * (p[0] - 121), 35 + .908 * p[1]))
    figure = [(146, 90), (150, 52), (166, 34), (194, 34), (212, 54), (216, 100), (212, 136), (240, 166), (264, 206), (270, 240), (266, 300), (262, 420), (262, 560), (100, 560), (104, 470), (100, 380), (94, 262), (98, 220), (116, 180), (146, 140)]
    fan = lambda name, a, b, poly, **o: dict(name=name, role="wing", a=a, b=b, r=26, z=-3, cut=[poly], keep=[outside(poly), figure], **o)
    ghost_arm(s, "C", (250, 200), (276, 180), 300)
    ghost_arm(s, "E", (110, 220), (80, 172), 240)
    ghost_arm(s, "H", (180, 160), (182, 90))
    s["bones"] += [fan("fanTa", (128, 176), (90, 60), [(110, 60), (142, 60), (150, 130), (140, 176), (112, 190), (22, 80), (60, 30), (110, 30)], mend=[[(70, 140), (120, 140), (120, 190), (80, 180)]]),
                   fan("fanMa", (116, 206), (10, 170), [(-2, 60), (24, 78), (118, 184), (120, 214), (-2, 214)], mend=[[(36, 140), (120, 140), (118, 214), (36, 212)]]),
                   fan("fanLa", (112, 232), (40, 330), [(-2, 212), (122, 208), (122, 250), (102, 372), (60, 380), (-2, 330)]),
                   fan("fanTb", (232, 176), (280, 60), [(216, 26), (262, 30), (300, 40), (340, 84), (250, 192), (222, 176), (214, 130)], mend=[[(222, 100), (300, 110), (290, 180), (240, 180)]]),
                   fan("fanMb", (246, 206), (352, 170), [(338, 80), (366, 60), (366, 216), (240, 216), (244, 186)], mend=[[(244, 120), (330, 120), (310, 212), (250, 212)]]),
                   fan("fanLb", (250, 232), (320, 330), [(366, 214), (240, 208), (240, 250), (258, 372), (300, 376), (366, 330)]),
                   tool("rainbow", "O", "H", (182, 90), (182, 0), -4, circle(182, 98, 100, 25, 155, 58, 16)),
                   tool("crane", "W", "C", (276, 180), (318, 168), 6, [(214, 104), (224, 104), (252, 160), (280, 140), (312, 116), (320, 120), (312, 160), (322, 164), (318, 172), (302, 180), (292, 206), (262, 212), (246, 206), (238, 184), (224, 168)]),
                   tool("bloom", "L", "E", (80, 172), (80, 140), -1.2, [(32, 172), (46, 150), (64, 144), (92, 138), (118, 156), (120, 180), (110, 196), (92, 208), (100, 232), (94, 238), (82, 210), (50, 210), (36, 194)])]


GUANYIN_2 = share({
    "holy_strike": [
        # 천 손이 뒤로 접혔다가 파도처럼 앞으로 쏟아진다. 위의 손이 먼저, 아래 손이 나중에 닿는다
        key(6, "out", **drift(-44, 50, 0, -16), pelvis=-5, body=-16, curl=-14, head=2, twist=28, B=(206, .85), T=230, A=(-50, .8), V=210, fanTa=-34, fanMa=-24, fanLa=6, fanTb=-40, fanMb=-40, fanLb=-60, C=(170, .3)),
        key(2, "in", **drift(80, 40, 0, 40), pelvis=6, body=12, curl=-4, twist=4, B=(150, .7), T=160, A=(20, .6), fanTa=20, fanTb=30),
        key(2, "out", hit=True, hold=3, **drift(170, 0, 50, 50), pelvis=12, body=30, curl=14, head=-16, twist=-30, B=(94, .99), T=94, A=(76, .95), V=120, fanTa=56, fanMa=44, fanLa=30, fanTb=62, fanMb=44, fanLb=10, C=(94, .7), W=84),
        key(5, "io", **drift(176, 0, 56, 16), body=34, fanTa=66, fanMa=56, fanLa=44, fanTb=70, fanMb=60, fanLb=30),
        key(5, "io", **drift(70, 14), pelvis=2, body=6, curl=2, head=0, twist=0, B=(70, .6), T=150, A=(30, .6), V=180, C=(140, .4), W=100, **fans(10, 10, 10)),
        key(5, "io", rest=True, **fans())],
    "holy_fire": [
        # 손이 모두 한 송이로 오므라졌다가 천 갈래로 피어나며 빛을 쏟는다
        key(6, "out", **drift(0, 0, 76), pelvis=4, body=18, curl=22, head=20, A=(66, .7), B=(-40, .6), V=160, T=210, puff=.96, **fans(26, 60, 90), E=(160, .5), L=60),
        key(3, "out", hit=True, hold=4, **drift(0, 80), pelvis=-3, body=-14, curl=-18, head=-18, A=(-104, .98), B=(104, .98), V=256, T=106, puff=1.06, **fans(-20, -12, -8), C=(130, .7), W=130, E=(214, .7), L=-100),
        key(7, "io", **drift(0, 68), body=-10, curl=-14, A=(-94, .95), B=(96, .95), puff=1.03, **fans(-14, -6, 0), L=-190),
        key(6, "io", rest=True, L=-180, **fans())],
    "hex": [
        # 눈빛이 쏟아지고 아래 손들이 상대를 움켜쥔다. 정병은 거꾸로 기운다
        key(6, "out", **drift(-14, 44, 0, -10), pelvis=-4, body=-12, curl=-12, head=-12, A=(158, .9), V=186, B=(-20, .7), T=170, C=(170, .4), W=120, **fans(-16, 10, 40)),
        key(3, "in", hit=True, hold=2, **drift(44, 6, 20, 20), pelvis=6, body=20, curl=14, head=4, twist=14, A=(110, .99), V=30, fanTa=10, fanMa=10, fanLa=20, fanTb=20, fanMb=30, fanLb=50, C=(110, .5), W=80),
        key(7, "io", **drift(44, 0, 30), body=22, curl=16, V=20, fanMb=38, fanLb=62),
        key(5, "io", rest=True, **fans())],
    "power": [
        # 두 손을 모으고 떠오르면 천 손이 차례로 펴지고 무지개가 돈다
        key(6, "io", **drift(0, 0, 50), body=12, curl=18, head=18, A=(50, .56), V=180, B=(10, .4), T=180, puff=.97, **fans(20, 34, 50)),
        key(4, "out", hit=True, hold=2, **drift(0, 90), body=-8, curl=-14, head=-16, A=(-140, .9), V=186, B=(152, .95), T=196, puff=1.05, **fans(-12, -8, -4), O=170),
        key(7, "io", **drift(0, 80), head=-12, **fans(-6, 2, 8), O=190),
        key(5, "io", rest=True, **fans())],
    "buff": swell(dict(**drift(0, 0, 44), A=(24, .6), B=(20, .5), T=150, **fans(12, 26, 40)), dict(**drift(0, 44), A=(-40, .74), V=190, B=(130, .8), T=170, **fans(-12, -6, 0)), drift(0, 36)),
    "debuff": sag(dict(**drift(-14, 0), A=(20, .7), B=(60, .6), T=150, **fans(-8, -8, -8)), dict(**drift(-10, 0, 80), body=24, curl=28, head=32, A=(14, .8), V=140, B=(10, .8), T=70, **fans(-40, -44, -20), C=(80, .3), W=50, E=(-30, .3), L=250), dict(**drift(-10, 0, 90), **fans(-46, -50, -24))),
}, attack="holy_strike", cast="hex", holy_arrow="holy_strike", guard="hex")
SET["buddhist_guanyin_p2"] = ready(guanyin_p2, GUANYIN_2, ROBES)


# ── 구름을 탄 무장들: 벌려 선 두 다리가 굽었다 펴지고 구름째 밀고 들어온다 ──
# 지옥의 문지기(소머리): 크고 느린 가시 방망이. 콧김을 뿜듯 고개를 내저었다가 땅을 부순다
def hell(s):
    skull = [(130, 86), (148, 110), (160, 118), (160, 100), (175, 80), (195, 66), (213, 80), (222, 100), (225, 118), (236, 104), (236, 86), (248, 100), (243, 130), (232, 143), (232, 156), (218, 162), (223, 174), (208, 192), (190, 192), (176, 174), (163, 168), (158, 152), (138, 154), (134, 140), (145, 128),
             (131, 110)]
    anew(s, (180, 190), (165, 335), 66, skull)
    L = [(108, 340), (70, 348), (53, 390), (68, 422), (94, 442), (102, 488), (66, 520), (66, 542), (102, 545), (147, 512), (132, 480), (132, 430), (140, 405), (124, 365)]
    R = [(203, 388), (242, 382), (262, 430), (288, 470), (290, 530), (318, 580), (296, 598), (273, 592), (260, 540), (243, 480), (210, 440)]
    cloud(s, 488, 180, ((60, 560), (320, 610)), (L, 506), (R, 556))
    s["bones"] += [cloth("cape", "body", (228, 352), (345, 485), -1.7, [(205, 345), (278, 380), (342, 408), (360, 505), (312, 484), (348, 532), (300, 524), (262, 432), (242, 384), (205, 392)]),
                   cloth("apron", "body", (165, 335), (200, 500), -.4, [(118, 345), (200, 345), (212, 400), (228, 480), (205, 508), (165, 482), (140, 405)])]
    leg(s, "L", L, (118, 350), (74, 392), (118, 492), (84, 532), -1.5, bend=-1)
    leg(s, "R", R, (210, 372), (238, 430), (276, 536), (300, 588), -1.2)
    ring = [(86, 110), (100, 50), (150, 8), (195, -2), (242, 12), (292, 60), (308, 120), (302, 170), (268, 214), (264, 192), (240, 184), (222, 174), (176, 174), (150, 172), (118, 190), (106, 206), (92, 188)]
    halo(s, (180, 200), (195, 130), (195, 10), ring, keep=[skull], mend=[skull])
    limb(s, "A", [(118, 188), (132, 202), (130, 240), (112, 266), (85, 270), (64, 256), (50, 224), (34, 216), (27, 190), (34, 170), (60, 166), (70, 190), (66, 210), (78, 224), (95, 214), (108, 200)], (118, 215), (82, 254), (48, 192), 4)
    limb(s, "B", [(232, 195), (255, 188), (276, 210), (286, 240), (300, 262), (318, 215), (312, 200), (342, 176), (332, 210), (332, 272), (318, 298), (290, 303), (258, 292), (234, 272), (214, 270), (196, 242), (186, 222), (200, 213), (222, 230), (240, 238), (240, 215)], (252, 212), (290, 276), (208, 244), 5)
    pole = [(36, 214), (50, 217), (45, 238), (32, 234)]
    s["bones"].append(tool("club", "T", "A", (48, 192), (80, 26), 3.9, [(81, 20), (94, 40), (106, 48), (97, 90), (85, 120), (67, 164), (60, 172), (47, 172), (45, 130), (42, 80), (54, 40)], [(34, 212), (53, 218), (43, 250), (34, 274), (22, 250)], clone=[(pole, (4, -20)), (pole, (8, -40))], second=-.32))
    plaster(s, ([(186, 208), (238, 208), (238, 272), (186, 272)], (-62, 4)))


HELL = share({
    "holy_strike": [
        # 방망이 무게에 끌려가듯 뒤로 크게 휘청였다가 구름째 들이받으며 내려찍는다
        key(7, "out", x=-50, squat=20, F=(-20, 0, 0), K=(-30, 0, 0), pelvis=-8, body=-20, curl=-14, head=-12, twist=-36, A=(214, .9), T=236, B=(70, .8), cape=-20, apron=-10, face="shout"),
        key(2, "in", x=50, squat=10, F=(70, 50, -10), K=(40, 40, 0), pelvis=6, body=8, curl=-4, head=0, twist=-6, A=(176, .95), T=220, cape=26, apron=14),
        key(3, "in", hit=True, hold=3, x=140, squat=70, F=(170, 0, 0), K=(110, 0, 0), pelvis=14, body=40, curl=22, head=-4, twist=30, A=(62, .98), T=62, B=(-60, .8), cape=50, apron=30),
        key(5, "io", x=144, squat=76, body=44, curl=25, A=(56, .95), T=56, cape=24, apron=16),
        key(5, "io", x=60, squat=30, F=(76, 20, 0), K=(40, 14, 0), pelvis=2, body=10, curl=6, head=4, twist=0, A=(10, .8), T=80, B=(20, .7), face="", cape=-10),
        key(6, "io", rest=True)],
    "holy_fire": [
        # 방망이로 구름을 후려쳐 지옥불을 솟게 한다: 낮게 옆으로 쓸어 올린다
        key(6, "out", x=-30, squat=64, F=(10, 0, 0), K=(-40, 0, 0), pelvis=8, body=26, curl=14, head=4, twist=-40, A=(-50, .9), T=-80, B=(60, .7), cape=-14),
        key(3, "out", hit=True, arc=("T", .5), hold=3, x=70, squat=30, F=(110, 0, 0), K=(30, 0, 0), pelvis=-4, body=-10, curl=-14, head=-14, twist=34, A=(130, .97), T=140, B=(-40, .8), cape=40, apron=24, face="shout"),
        key(6, "io", x=74, squat=40, body=-7, A=(136, .92), T=156, cape=6, apron=0),
        key(6, "io", rest=True)],
    "guard": [
        # 방망이를 가로로 눕혀 두 손으로 버티고 뿔을 들이민다
        key(4, "out", x=-10, squat=-6, F=(0, 0, 0), K=(-10, 0, 0), body=-8, curl=-8, head=-8, A=(120, .7), T=150, B=(90, .6)),
        key(3, "in", hit=True, hold=2, x=-6, squat=66, F=(20, 0, 0), K=(-30, 0, 0), pelvis=6, body=20, curl=18, head=16, A=(66, .72), T=112, B=(60, .5), cape=16, apron=12),
        key(8, "io", squat=72, body=22, curl=20, head=20, T=108, cape=0, apron=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=50, A=(20, .6), T=140, B=(40, .5)), dict(squat=0, A=(196, .8), T=190, B=(60, .9), head=-20, face="shout", cape=14)),
    "debuff": sag(dict(A=(200, .7), T=150, B=(50, .8)), dict(A=(20, .9), T=40, B=(20, .8), squat=70, body=28, F=(10, 0, 0), K=(-14, 0, 0)), dict(squat=78)),
}, attack="holy_strike", cast="holy_fire", hex="holy_fire", power="buff")
HELL["power"] = [{**k, **({"hit": True} if i == 1 else {})} for i, k in enumerate(HELL["buff"])]
SET["buddhist_hell_guardian"] = ready(hell, HELL)


# 금강역사: 맨몸의 권법가. 금강저를 쥔 주먹을 귀 뒤까지 당겼다가 온몸을 풀어 때리고, 빈손은 늘 앞을 막는다
def vajra(s):
    face = [(144, 112), (148, 92), (168, 87), (186, 98), (187, 116), (201, 130), (201, 165), (192, 190), (176, 192), (160, 186), (145, 180), (139, 150)]
    anew(s, (160, 192), (158, 318), 58, face)
    L = [(112, 316), (60, 328), (43, 350), (58, 386), (84, 430), (84, 450), (60, 475), (66, 489), (102, 482), (127, 456), (117, 425), (108, 382), (104, 350)]
    R = [(200, 403), (236, 398), (252, 450), (252, 510), (272, 535), (287, 556), (262, 574), (238, 562), (226, 520), (208, 470), (200, 440)]
    cloud(s, 462, 165, ((60, 540), (290, 590)), (L, 474), (R, 516))
    s["bones"].append(cloth("sash", "body", (156, 330), (190, 472), -.3, [(134, 316), (182, 316), (186, 400), (196, 440), (238, 470), (200, 484), (160, 468), (146, 400)]))
    leg(s, "L", L, (118, 330), (60, 352), (104, 436), (76, 478), -1.5, bend=-1)
    leg(s, "R", R, (190, 368), (218, 420), (240, 512), (266, 562), -1.2)
    A = [(128, 168), (137, 190), (118, 204), (90, 200), (60, 182), (53, 155), (68, 130), (76, 112), (84, 92), (110, 84), (120, 100), (106, 116), (96, 136), (91, 155), (110, 164)]
    B = [(214, 193), (238, 198), (256, 235), (274, 262), (250, 282), (215, 280), (190, 280), (170, 262), (184, 222), (196, 232), (210, 254), (234, 249), (214, 225)]
    P = [[(78, 70), (92, 62), (106, 75), (103, 90), (87, 92)], [(107, 106), (123, 111), (130, 130), (118, 138), (105, 122)]]
    torso = [(130, 168), (120, 200), (118, 250), (125, 290), (100, 320), (100, 360), (250, 360), (230, 320), (212, 290), (216, 240), (216, 196), (190, 185), (160, 178)]
    halo(s, (160, 230), (165, 172), (165, 20), [(-5, -5), (900, -5), (900, 330), (250, 330), (205, 300), (125, 300), (90, 330), (-5, 330)], keep=[torso, face], mend=[torso, face, A, B, *P])
    limb(s, "A", A, (124, 186), (66, 168), (102, 100), 4)
    limb(s, "B", B, (226, 206), (258, 262), (192, 248), 5)
    s["bones"].append(tool("vajra", "T", "A", (102, 100), (88, 64), 3.9, *P, clone=[([(88, 72), (104, 72), (102, 90), (90, 90)], (10, 20))], size=1.5))
    plaster(s, ([(170, 218), (214, 218), (214, 282), (170, 282)], (-42, -8)))


VAJRA = share({
    "blunt": [
        # 한 발을 크게 들어 구르고, 땅을 밟는 순간 금강저를 쥔 주먹이 나간다
        key(6, "out", x=-30, squat=16, F=(20, 70, -10), K=(-20, 0, 0), pelvis=-6, body=-14, curl=-10, head=6, twist=-44, A=(230, .7), T=200, B=(86, .8), sash=-14),
        key(2, "in", x=60, squat=40, F=(110, 24, 0), K=(40, 0, 10), pelvis=8, body=14, curl=0, twist=-14, A=(150, .5), T=150, sash=20, face="shout"),
        key(2, "out", hit=True, hold=3, x=130, squat=64, F=(170, 0, 0), K=(90, 0, 20), pelvis=12, body=26, curl=10, head=-6, twist=44, A=(88, .99), T=86, B=(-70, .7), sash=30),
        key(4, "out", x=134, squat=72, body=30, A=(84, .96), sash=0),
        key(5, "io", x=50, squat=24, F=(70, 26, 0), K=(30, 10, 0), pelvis=2, body=6, curl=2, head=0, twist=0, A=(150, .6), T=190, B=(70, .7), face=""),
        key(5, "io", rest=True)],
    "guard": [
        # 두 발을 벌려 버티고 손바닥을 앞으로 내밀어 멈춰 세운다
        key(4, "out", x=-10, squat=0, F=(0, 30, 0), body=-6, curl=-6, twist=-20, A=(200, .7), B=(60, .5)),
        key(2, "in", hit=True, hold=2, x=0, squat=70, F=(30, 0, 0), K=(-20, 0, 0), pelvis=4, body=8, curl=10, head=2, twist=-24, A=(240, .8), T=160, B=(94, .97), sash=16),
        key(8, "io", squat=76, body=10, curl=12, sash=0),
        key(5, "io", rest=True)],
    "power": [
        # 금강저와 손바닥을 맞부딪쳐 불꽃을 튀긴다
        key(5, "out", squat=10, body=-10, curl=-10, head=-6, A=(-90, .85), T=-110, B=(90, .9), sash=-10),
        key(2, "in", hit=True, hold=3, squat=70, pelvis=4, body=14, curl=18, head=6, A=(72, .62), T=120, B=(-30, .4), sash=20, face="shout"),
        key(7, "io", squat=60, body=10, curl=14, puff=1.04, sash=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=50, A=(60, .5), B=(-10, .4)), dict(squat=6, A=(214, .9), T=190, B=(70, .9), face="shout", sash=-10)),
    "debuff": sag(dict(A=(210, .7), B=(70, .7)), dict(A=(20, .8), T=30, B=(10, .7), squat=70), dict(squat=78)),
}, attack="blunt", cast="power", hex="guard")
SET["buddhist_vajrapani"] = ready(vajra, VAJRA)


# 호법신장: 언월도. 자루를 길게 잡고 머리 위로 돌려 넓게 벤다. 늘 큰 원을 그리는 사람
def dharma(s):
    face = [(134, 142), (138, 115), (165, 88), (192, 110), (197, 140), (202, 166), (182, 184), (165, 186), (146, 174)]
    anew(s, (168, 185), (178, 320), 62, face)
    L = [(84, 346), (136, 346), (138, 400), (117, 440), (107, 480), (94, 530), (76, 573), (44, 578), (36, 562), (58, 520), (60, 460), (68, 420)]
    R = [(213, 342), (262, 340), (283, 365), (278, 400), (272, 420), (267, 480), (293, 500), (292, 516), (255, 518), (220, 497), (223, 440), (213, 400)]
    cloud(s, 468, 180, ((60, 595), (320, 560)), (L, 560), (R, 506))
    s["bones"] += [cloth("cape", "body", (100, 345), (18, 468), -1.7, [(120, 308), (86, 350), (72, 416), (20, 438), (4, 480), (40, 492), (62, 470), (68, 430), (92, 380)]),
                   cloth("apron", "body", (182, 318), (145, 492), -.4, [(146, 312), (212, 312), (216, 350), (197, 440), (168, 497), (128, 502), (118, 470), (146, 390)])]
    leg(s, "L", L, (120, 345), (96, 430), (72, 536), (54, 568), -1.5)
    leg(s, "R", R, (212, 345), (254, 378), (240, 486), (282, 510), -1.2)
    halo(s, (168, 190), (165, 135), (165, 12), [(56, 110), (70, 40), (120, 12), (165, 2), (215, 12), (250, 50), (276, 110), (268, 170), (246, 205), (226, 186), (200, 172), (130, 172), (100, 172), (84, 195), (62, 160)], keep=[face], mend=[face])
    limb(s, "A", [(100, 173), (122, 190), (120, 226), (102, 247), (87, 276), (85, 310), (87, 330), (68, 344), (50, 330), (47, 290), (44, 256), (24, 238), (17, 188), (40, 183), (62, 216), (84, 200)], (100, 208), (66, 256), (66, 326), 4)
    limb(s, "B", [(200, 183), (226, 183), (247, 205), (257, 229), (276, 222), (302, 217), (308, 245), (292, 258), (256, 275), (228, 262), (213, 232), (203, 216)], (216, 202), (244, 256), (292, 238), 5)
    pole = [(284, 252), (300, 252), (298, 274), (282, 274)]
    s["bones"] += [tool("glaive", "T", "B", (292, 238), (302, 10), 4.9, [(258, 118), (258, 88), (286, 88), (291, 58), (302, 60), (299, 20), (292, -2), (320, 18), (337, 80), (336, 172), (310, 142), (306, 222), (282, 222), (285, 112)], [(283, 250), (301, 250), (290, 350), (286, 492), (261, 492), (271, 350)],
                        clone=[(pole, (1, -18)), (pole, (2, -34))], second=-.42),
                   cloth("ribbon", "glaive", (303, 166), (330, 292), 4.85, [(298, 150), (316, 160), (348, 290), (326, 304), (318, 282), (310, 304), (293, 296), (304, 240), (300, 190)])]


DHARMA = share({
    "holy_strike": [
        # 언월도를 등 뒤로 돌려 메고 구름째 미끄러져 들어가 머리 위에서 크게 내려벤다
        key(6, "out", x=-40, squat=30, F=(-10, 0, 0), K=(-30, 0, 0), pelvis=-4, body=-14, curl=-12, head=4, twist=34, B=(206, .8), T=262, A=(110, .7), cape=-16, apron=-10),
        key(2, "in", x=50, squat=20, F=(70, 40, -8), K=(44, 30, 0), pelvis=6, body=8, curl=-4, twist=8, B=(176, .92), T=216, A=(150, .7), cape=30, apron=16, face="shout"),
        key(3, "in", hit=True, arc=("T", .5), hold=3, x=140, squat=76, F=(170, 0, 0), K=(112, 0, 0), pelvis=14, body=34, curl=18, head=-8, twist=-30, B=(72, .98), T=70, A=(-50, .8), cape=44, apron=30),
        key(4, "out", x=144, squat=84, body=38, B=(66, .95), T=62, cape=0, apron=0),
        key(5, "io", x=54, squat=26, F=(70, 20, 0), K=(40, 14, 0), pelvis=2, body=8, curl=4, head=0, twist=0, B=(60, .7), T=140, A=(0, .9), face=""),
        key(5, "io", rest=True)],
    "holy_fire": [
        # 두 손으로 자루를 돌려 불의 고리를 그리며 온 사방을 쓴다
        key(5, "out", x=-20, squat=60, F=(10, 0, 0), K=(-30, 0, 0), pelvis=4, body=16, curl=14, twist=36, B=(-50, .7), T=-70, both=-.2, cape=-14),
        key(5, "io", hit=True, arc=("T", .45), hold=2, x=30, squat=10, F=(50, 0, 0), K=(10, 0, 0), pelvis=-4, body=-10, curl=-14, head=-10, twist=-30, B=(130, .94), T=130, A=(-70, .9), cape=40, apron=20, face="shout"),
        key(4, "out", arc=("T", .35), x=30, squat=20, body=-4, twist=0, B=(196, .9), T=250, cape=-20, apron=-14),
        key(6, "io", x=16, squat=30, B=(190, .86), T=262, body=0, curl=0, head=0, face=""),
        key(6, "io", rest=True)],
    "holy_arrow_strong": [
        # 창처럼 겨눠 당겼다가 구름을 박차고 멀리 꿰뚫는다
        key(7, "out", x=-60, squat=80, F=(-20, 0, 0), K=(-60, 0, 0), pelvis=8, body=14, curl=12, head=-2, twist=44, B=(-60, .6), T=84, both=-.2, cape=-20),
        key(6, "io", x=-74, squat=92, body=18, twist=50, B=(-70, .7), T=88, both=-.2),
        key(2, "in", x=90, squat=30, F=(130, 60, -14), K=(70, 50, 20), pelvis=12, body=20, curl=0, twist=6, B=(20, .4), T=90, both=-.3, cape=50, apron=30, face="shout"),
        key(2, "out", hit=True, hold=4, x=230, squat=88, F=(270, 0, 0), K=(190, 0, 0), pelvis=16, body=34, curl=12, head=-12, twist=-46, B=(90, .99), T=90, A=(-76, .9), cape=60, apron=40),
        key(5, "io", x=236, squat=96, body=37, B=(88, .97), cape=6, apron=0),
        key(6, "io", x=90, squat=30, F=(120, 24, 0), K=(70, 18, 0), pelvis=2, body=8, curl=4, head=0, twist=0, B=(70, .7), T=150, A=(0, .9), face=""),
        key(6, "io", rest=True)],
    "guard": [
        # 자루 끝으로 구름을 쿵 찍고 날을 세운다
        key(4, "out", squat=-8, F=(0, 0, 0), body=-6, curl=-6, B=(120, .84), T=176, cape=-8),
        key(3, "in", hit=True, hold=2, x=-6, squat=56, K=(-20, 0, 0), pelvis=4, body=10, curl=12, head=4, twist=-24, B=(84, .7), T=180, A=(74, .8), cape=18, apron=12),
        key(8, "io", squat=62, body=12, curl=14, cape=0, apron=0),
        key(5, "io", rest=True)],
    "power": [
        # 언월도를 머리 위에서 한 바퀴 돌려 하늘로 세운다
        key(5, "io", squat=50, K=(-14, 0, 0), body=14, curl=16, head=14, B=(60, .6), T=110, A=(30, .8)),
        key(5, "io", hit=True, hold=2, squat=0, body=-10, curl=-16, head=-16, B=(168, .97), T=186, A=(-70, .85), cape=-24, apron=-10, face="shout", puff=1.04),
        key(7, "io", squat=8, body=-8, T=182, cape=4),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=40, B=(60, .66), A=(30, .7)), dict(squat=4, B=(100, .8), T=172, A=(-60, .85), cape=-14)),
    "debuff": sag(dict(B=(80, .8), T=196, A=(-20, .9)), dict(B=(54, .8), T=176, A=(20, .9), squat=70, F=(10, 0, 0), K=(-10, 0, 0)), dict(squat=78)),
}, attack="holy_strike", cast="power", hex="guard")
SET["buddhist_dharma_general"] = ready(dharma, DHARMA, [("ribbon", "T")])


# 분노존: 외발로 춤추는 귀신. 들고 있던 발로 구름을 쾅 밟고, 여섯 팔의 금강령이 엇박으로 흔들린다
def wrath(s):
    face = [(118, 196), (106, 150), (112, 110), (140, 84), (175, 84), (212, 98), (228, 140), (226, 170), (214, 196), (190, 205), (175, 212), (150, 200)]
    anew(s, (172, 212), (170, 345), 60, face)
    L = [(95, 385), (80, 410), (90, 445), (125, 475), (136, 490), (148, 512), (118, 545), (128, 560), (152, 552), (182, 520), (168, 500), (163, 470), (152, 430), (125, 400)]
    R = [(250, 315), (285, 318), (294, 335), (286, 360), (252, 386), (232, 396), (248, 410), (248, 432), (228, 436), (183, 430), (184, 405), (205, 385), (215, 350), (228, 330)]
    cloud(s, 486, 170, ((100, 575), (270, 575)), (L, 496))
    leg(s, "L", L, (118, 380), (110, 432), (158, 498), (132, 552), -1.5, bend=-1)
    leg(s, "R", R, (200, 345), (278, 338), (208, 408), (240, 424), -1.2)
    s["bones"] += [cloth("scarfL", "body", (92, 380), (20, 400), -1.7, [(5, 365), (95, 380), (95, 440), (70, 470), (5, 470)]), cloth("scarfR", "body", (245, 380), (320, 400), -1.7, [(243, 380), (335, 360), (335, 470), (243, 470)])]
    halo(s, (172, 220), (172, 150), (172, 5), circle(172, 148, 172, -22, 202, 76), keep=[face], mend=[[(60, 130), (96, 130), (96, 200), (60, 200)], [(252, 130), (292, 130), (292, 200), (252, 200)]])
    limb(s, "A", [(8, 160), (22, 165), (38, 150), (50, 170), (60, 180), (72, 190), (118, 200), (122, 250), (92, 262), (44, 254), (46, 205), (30, 185), (14, 178)], (108, 218), (62, 212), (34, 168), 4)
    limb(s, "B", [(326, 118), (331, 133), (326, 155), (310, 180), (298, 195), (300, 238), (288, 252), (240, 236), (236, 200), (268, 188), (290, 165), (302, 140)], (240, 218), (286, 205), (314, 146), 4)
    limb(s, "C", [(78, 262), (92, 262), (112, 282), (92, 292), (62, 305), (45, 328), (20, 325), (14, 305), (50, 292)], (118, 262), (84, 278), (30, 312), 3.4)
    limb(s, "E", [(240, 248), (268, 245), (282, 275), (320, 282), (336, 295), (330, 310), (302, 314), (282, 304), (252, 282)], (236, 248), (268, 282), (318, 298), 3.4)
    s["bones"] += [tool("bell", "T", "A", (34, 168), (16, 212), 4.3, [(26, 152), (28, 138), (42, 138), (43, 152), (34, 162)], [(24, 172), (34, 180), (32, 212), (2, 212), (2, 200), (14, 184)], size=1.2),
                   tool("vajra", "U", "B", (314, 146), (290, 124), 4.3, [(282, 126), (290, 112), (306, 120), (306, 138), (292, 140)], [(318, 142), (340, 148), (338, 162), (326, 163), (314, 154)], size=1.2),
                   tool("ghanta", "V", "C", (30, 312), (46, 350), 3.6, [(6, 290), (18, 286), (26, 298), (20, 310), (8, 304)], [(36, 324), (48, 318), (62, 338), (60, 350), (38, 358), (32, 340)], size=1.2),
                   tool("dorje", "W", "E", (318, 298), (342, 280), 3.6, [(326, 290), (328, 276), (342, 272), (350, 282), (346, 294), (334, 298)], [(294, 314), (308, 308), (318, 318), (308, 332), (296, 330)], size=1.2)]


WRATH = share({
    "curse": [
        # 외발로 몸을 한껏 말았다가 들었던 발로 구름을 밟으며 종과 금강저를 한꺼번에 내지른다
        key(6, "out", x=-34, squat=10, F=(-40, 46, 0), K=(-30, 0, 0), pelvis=-6, body=-16, curl=-14, head=-10, twist=-30, A=(210, .9), T=30, B=(206, .8), U=200, C=(-60, .8), E=(150, .7), O=160, scarfL=-20, scarfR=-20),
        key(2, "in", x=50, squat=10, F=(80, 30, 0), K=(40, 20, 0), body=10, curl=-4, twist=4, A=(160, .8), B=(150, .8), E=(120, .6), face="shout"),
        key(2, "out", hit=True, hold=3, x=96, squat=44, F=(120, -76, 0), K=(70, 0, 0), pelvis=10, body=28, curl=14, head=-8, twist=24, A=(78, .99), T=-20, B=(100, .99), U=100, C=(20, .8), E=(84, .98), O=196, scarfL=34, scarfR=40),
        key(4, "out", x=100, squat=52, body=32, B=(94, .95), E=(76, .94), scarfL=8, scarfR=8),
        key(6, "io", x=40, squat=20, F=(50, 0, 0), K=(30, 14, 0), pelvis=2, body=6, curl=2, head=0, twist=0, A=(200, .8), B=(150, .8), C=(-50, .9), E=(60, .9), face="", O=180),
        key(5, "io", rest=True)],
    "hex": [
        # 종 두 개를 번갈아 흔들며 껑충 뛴다: 왼쪽 울림, 오른쪽 울림, 마지막에 온몸으로
        key(4, "out", x=-10, squat=30, body=-6, twist=-20, A=(230, .9), T=-40, C=(-90, .9), V=10, E=(60, .8), O=172, head=-12),
        key(4, "io", x=10, squat=34, body=8, twist=20, A=(200, .8), T=30, B=(170, .8), C=(-40, .8), V=60, E=(100, .9), O=188, head=10),
        key(3, "out", hit=True, hold=3, x=10, squat=-30, F=(10, 60, 0), K=(10, 40, 0), pelvis=-3, body=-10, curl=-14, head=-14, twist=0, A=(240, .99), T=-30, B=(116, .99), U=130, C=(-80, .98), V=0, E=(80, .98), O=200, scarfL=30, scarfR=-30, face="shout", puff=1.05),
        key(5, "in", x=6, squat=40, F=(6, -40, 0), K=(6, 0, 0), body=12, curl=10, head=8, A=(220, .8), B=(136, .8), T=10, O=186, scarfL=0, scarfR=0, puff=1),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=40, F=(-20, 10, 0), A=(200, .7), B=(160, .7), C=(-20, .7), E=(30, .7), O=165), dict(squat=-20, F=(0, 50, 0), K=(0, 26, 0), A=(226, .98), B=(134, .98), C=(-90, .95), E=(90, .95), O=200, face="shout"), dict(O=190, squat=0, K=(0, 0, 0))),
    "debuff": sag(dict(A=(220, .8), B=(140, .8)), dict(squat=60, F=(0, -60, 0), A=(-20, .9), T=-30, B=(30, .9), U=60, C=(-6, .9), E=(10, .9), O=164), dict(squat=68, O=158)),
}, attack="curse", cast="hex")
SET["buddhist_wrathful_spirit"] = ready(wrath, WRATH, [], [("V", "C"), ("W", "E"), ("U", "B")])


# 염라: 물소 머리를 타고 온다. 명부를 읽고, 올가미를 던지고, 철퇴로 판결한다. 물소는 받침이자 돌진하는 몸
def yama(s):
    face = [(140, 122), (140, 95), (164, 50), (180, 50), (204, 95), (208, 125), (202, 152), (190, 168), (172, 174), (155, 168), (146, 152)]
    anew(s, (172, 178), (172, 305), 60, face)
    low(s, 315, (172, 315), 40, z=-1.2, poly=[(95, 315), (245, 315), (262, 466), (210, 480), (130, 484), (48, 474), (50, 440), (90, 370)])
    bone(s, "skirt")["b"] = (172, 482)
    ox = [(-5, 440), (40, 412), (64, 418), (60, 445), (80, 470), (80, 505), (112, 500), (122, 484), (150, 484), (178, 480), (200, 478), (226, 488), (255, 505), (300, 510), (325, 480), (310, 450), (285, 420), (300, 412), (345, 450), (345, 645), (-5, 645)]
    s["bones"] += [dict(name="ox", role="skirt", a=(172, 478), b=(172, 479), r=4, z=-1.6, reach=.1, cut=[ox], hold=[((60, 525), (290, 525), 10)], keep=[outside(ox)]),
                   cloth("scarfL", "skirt", (88, 320), (30, 380), -1.8, [(5, 360), (50, 300), (82, 318), (90, 370), (80, 430), (20, 430)]), cloth("scarfR", "body", (248, 300), (290, 420), -1.8, [(246, 290), (265, 300), (316, 360), (316, 440), (250, 440), (252, 400)])]
    halo(s, (172, 180), (172, 108), (172, 8), circle(172, 106, 104, -40, 220, 56), keep=[face])
    ghost_arm(s, "A", (118, 208), (92, 250), 92)
    limb(s, "C", [(28, 146), (60, 160), (70, 165), (88, 175), (98, 200), (92, 210), (80, 204), (66, 184), (40, 172)], (112, 216), (86, 200), (54, 162), 3.3)
    limb(s, "B", [(212, 180), (235, 195), (250, 235), (262, 255), (285, 280), (305, 290), (311, 308), (292, 317), (272, 310), (262, 292), (240, 287), (222, 255), (212, 225)], (226, 210), (244, 268), (292, 302), 5)
    limb(s, "E", [(264, 155), (288, 156), (294, 180), (289, 205), (275, 225), (258, 245), (246, 236), (250, 210), (268, 195)], (236, 214), (264, 230), (279, 172), 3.2)
    s["bones"] += [tool("skull", "S", "C", (54, 162), (56, 136), 3.2, [(44, 146), (46, 134), (64, 134), (64, 152), (56, 156), (48, 154)], size=1.15),
                   tool("book", "U", "A", (92, 250), (90, 200), 5.5, [(36, 198), (62, 194), (84, 206), (104, 200), (138, 200), (148, 250), (112, 260), (108, 274), (84, 272), (78, 254), (50, 244)]),
                   sleeve("sleeveA", "foreA", (98, 262), (104, 348), 5.4, [(80, 256), (118, 262), (130, 300), (118, 348), (90, 348), (80, 300)]),
                   cloth("noose", "foreB", (290, 302), (285, 405), 4.9, [(268, 306), (284, 298), (312, 300), (316, 340), (302, 362), (278, 362), (274, 408), (260, 402), (264, 330)]),
                   tool("mace", "T", "E", (279, 172), (301, 86), 3.1, [(302, 78), (316, 100), (312, 122), (298, 132), (293, 156), (283, 158), (287, 130), (278, 110), (286, 92)], [(268, 184), (279, 186), (265, 249), (252, 247)], clone=[([(272, 186), (278, 187), (270, 218), (264, 216)], (7, -24))], second=-.4)]


def charge(x=0, up=0, squat=0, **o):
    return ride(x, up, squat, **o)


YAMA = share({
    "curse": [
        # 명부를 눈앞에 펼쳐 들고 이름을 짚은 뒤 철퇴를 앞으로 뻗어 판결한다
        key(6, "io", **charge(-20, 0, 10), pelvis=-2, body=-4, curl=6, head=14, twist=-10, A=(70, .8), U=176, B=(20, .7), C=(200, .7), E=(170, .7), T=176, O=164),
        key(4, "io", **charge(-34, 10, 0), body=-12, curl=-8, head=-8, twist=30, A=(40, .7), U=184, E=(204, .98), T=226, B=(-20, .7)),
        key(2, "out", hit=True, hold=3, **charge(80, 0, 44), pelvis=10, body=24, curl=10, head=-10, twist=-24, A=(10, .9), U=200, E=(92, .99), T=84, B=(-50, .8), C=(250, .8), O=210, scarfL=8, scarfR=30, noose=14, face="shout"),
        key(5, "io", **charge(84, 0, 50), body=27, E=(86, .96), T=78, scarfL=2, scarfR=4, noose=0),
        key(6, "io", rest=True)],
    "hex": [
        # 올가미를 머리 위로 휘휘 돌리다 물소의 돌진에 실어 던진다
        key(4, "out", **charge(-30, 0, 20), body=-8, curl=-8, twist=26, B=(200, .8), noose=-60, A=(10, .7), E=(200, .7), T=210, scarfL=-4),
        key(4, "io", **charge(-40, 16, 0), body=-14, curl=-10, head=4, twist=34, B=(160, .9), noose=60, scarfL=-6),
        key(2, "out", hit=True, hold=2, **charge(110, 0, 40), pelvis=10, body=26, curl=10, head=-12, twist=-30, B=(92, .99), noose=10, A=(-10, .9), U=200, E=(214, .9), T=232, scarfL=8, scarfR=36, O=205, face="shout"),
        key(5, "io", **charge(96, 0, 44), body=14, curl=4, twist=-6, B=(76, .7), noose=-8, scarfL=0, scarfR=0),
        key(6, "io", rest=True)],
    "buff": swell(dict(**charge(0, 0, 40), A=(60, .7), E=(180, .6), T=190, B=(20, .7), O=160), dict(**charge(0, 26), A=(0, .9), U=172, E=(160, .98), T=170, B=(60, .9), noose=-14, C=(206, .98), O=204, face="shout"), charge(0, 20)),
    "debuff": sag(dict(**charge(-14, 0), A=(20, .8), E=(160, .8), T=150, B=(40, .8)), dict(**charge(-10, 0, 60), A=(10, .98), U=150, E=(120, .6), T=120, B=(16, .9), C=(160, .5), O=150), charge(-10, 0, 68)),
}, attack="curse", cast="hex")
SET["buddhist_yama"] = ready(yama, YAMA, [("sleeveA", "A")], [("S", "C")])


# 다문천왕: 재보의 왕. 한 손에 빛나는 보탑, 다른 손에 보석을 토하는 족제비. 갑옷이 무거워 걸음마다 옷자락이 출렁인다
def vaisra(s):
    face = [(103, 60), (118, 28), (147, 12), (178, 28), (194, 60), (186, 100), (178, 132), (150, 150), (122, 142), (112, 110)]
    anew(s, (148, 145), (148, 320), 72, face)
    low(s, 335, (148, 335), 50, z=-1, poly=[(100, 335), (200, 335), (235, 440), (262, 566), (215, 556), (200, 520), (146, 602), (105, 560), (100, 520), (20, 566), (40, 440), (70, 360)])
    bone(s, "skirt").update(b=(148, 596), mend=[[(70, 335), (152, 335), (156, 428), (60, 428)]])
    leg(s, "L", [(58, 516), (106, 516), (106, 645), (25, 645), (28, 606), (60, 590)], (112, 340), (92, 450), (84, 590), (44, 630), -1.6, r=(12, 12, 12))
    leg(s, "R", [(176, 516), (226, 516), (228, 585), (265, 598), (258, 645), (170, 645)], (184, 340), (196, 450), (204, 590), (242, 626), -1.5, r=(12, 12, 12))
    halo(s, (148, 150), (147, 80), (147, 0), circle(147, 82, 90), keep=[face], mend=[face], big=1.2)
    limb(s, "A", [(60, 150), (92, 150), (95, 180), (88, 215), (84, 240), (62, 250), (90, 278), (128, 300), (126, 317), (100, 318), (70, 298), (52, 268), (40, 242), (18, 238), (35, 200)], (78, 168), (52, 256), (108, 306), 4)
    limb(s, "B", [(205, 150), (232, 148), (232, 215), (256, 224), (270, 205), (278, 212), (260, 240), (256, 272), (225, 278), (216, 252), (205, 240), (200, 200)], (214, 170), (236, 266), (250, 218), 5)
    s["bones"] += [sleeve("sleeveA", "foreA", (56, 268), (20, 428), 3.9, [(18, 240), (52, 268), (70, 298), (84, 320), (60, 345), (48, 410), (30, 436), (3, 432), (-2, 400), (18, 330)]),
                   sleeve("sleeveB", "foreB", (244, 266), (264, 424), 4.9, [(220, 276), (258, 268), (270, 240), (270, 300), (288, 395), (284, 428), (262, 430), (235, 400), (222, 350), (204, 300), (208, 262)]),
                   tool("rat", "M", "A", (108, 304), (98, 250), 4.2, [(48, 240), (80, 244), (104, 250), (128, 275), (130, 300), (114, 303), (94, 291), (80, 280), (72, 256)]),
                   cloth("gems", "foreA", (124, 302), (102, 400), 4.3, [(118, 302), (131, 300), (142, 340), (142, 370), (154, 395), (132, 427), (85, 428), (60, 408), (20, 408), (30, 384), (70, 382), (100, 360), (110, 330)]),
                   tool("pagoda", "P", "B", (252, 217), (254, 88), 5.8, [(253, 84), (262, 108), (296, 150), (284, 160), (284, 178), (296, 205), (294, 222), (268, 220), (272, 206), (254, 218), (246, 218), (216, 222), (214, 205), (225, 180), (232, 165), (212, 150), (240, 116)])]


VAISRA = share({
    "holy_strike": [
        # 보탑을 머리 위로 번쩍 들었다가 큰 걸음으로 내디디며 탑째 내려찍는다
        key(7, "out", x=-40, squat=4, F=(-20, 0, 0), K=(-50, 0, 0), pelvis=-6, body=-16, curl=-14, head=-8, twist=30, B=(196, .97), P=200, A=(60, .8), gems=-20, O=170, face="shout"),
        key(2, "in", x=50, squat=16, F=(110, 40, -10), K=(-40, 0, 20), pelvis=6, body=10, curl=-4, twist=4, B=(160, .96), P=160, gems=20),
        key(3, "in", hit=True, hold=3, x=120, squat=66, F=(176, 0, 0), K=(-10, 0, 50), pelvis=12, body=34, curl=16, head=-10, twist=-34, B=(74, .99), P=88, A=(-50, .9), gems=40, O=200),
        key(5, "io", x=124, squat=74, body=38, B=(68, .97), P=80, gems=0),
        key(5, "io", x=50, squat=30, F=(80, 22, 0), K=(0, 0, 14), pelvis=2, body=8, curl=4, head=0, twist=0, B=(80, .6), P=176, A=(10, .9), face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 족제비를 쓰다듬듯 당겼다가 앞으로 내밀면 보석 바람이 쏟아져 나간다
        key(6, "out", x=-24, squat=30, K=(-34, 0, 0), pelvis=2, body=-10, curl=6, head=12, twist=-34, A=(-40, .7), M=200, gems=-30, B=(120, .5)),
        key(3, "out", hit=True, hold=3, x=54, squat=54, F=(96, 0, 0), K=(-20, 0, 26), pelvis=8, body=22, curl=10, head=-6, twist=36, A=(74, .98), M=150, gems=90, B=(158, .8), P=186, O=195),
        key(6, "io", x=56, squat=60, body=25, A=(76, .96), gems=70),
        key(6, "io", rest=True)],
    "guard": [
        # 보탑을 앞으로 내밀어 빛의 문을 세우고 무릎을 굽혀 버틴다
        key(4, "out", squat=0, F=(20, 26, 0), body=-8, curl=-6, B=(130, .8), P=184, A=(20, .8)),
        key(3, "in", hit=True, hold=2, x=6, squat=60, F=(40, 0, 0), K=(-30, 0, 0), pelvis=5, body=12, curl=12, head=6, twist=-20, B=(88, .84), P=180, A=(70, .7), M=180, gems=16, O=196),
        key(8, "io", squat=66, body=14, gems=0),
        key(5, "io", rest=True)],
    "power": [
        # 보탑을 하늘 높이 받들자 광배가 돌고 보석이 발밑에서 솟는다
        key(6, "io", squat=44, body=14, curl=18, head=18, B=(60, .5), P=180, A=(30, .7), O=165),
        key(4, "out", hit=True, hold=2, squat=-4, body=-8, curl=-14, head=-16, B=(162, .99), P=180, A=(-60, .95), M=170, gems=-50, O=204, hide=FLARE, Q=190, puff=1.04),
        key(7, "io", squat=4, body=-6, O=196, gems=-20),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(squat=34, B=(60, .5), P=180, A=(30, .7)), dict(squat=2, B=(120, .84), P=180, A=(-30, .9), gems=-30, hide=FLARE, Q=196)),
    "debuff": sag(dict(B=(110, .6), P=166, A=(0, .9)), dict(B=(40, .74), P=140, A=(16, .9), M=150, F=(10, 0, 0), K=(-14, 0, 0)), dict(P=134)),
}, attack="holy_strike", cast="hex")
for k in VAISRA["buff"][-1:]:
    k["hide"] = {}
SET["buddhist_vaisravana"] = ready(vaisra, VAISRA, [("sleeveA", "A"), ("sleeveB", "B")])


# 마호라가: 뱀의 몸에 피리. 불 때는 온몸이 물결치고, 때릴 때는 피리를 몽둥이처럼 거꾸로 쥔다
def maho(s):
    face = [(150, 100), (146, 60), (160, 30), (200, 34), (245, 34), (272, 55), (274, 100), (260, 132), (246, 160), (226, 172), (190, 174), (162, 152)]
    anew(s, (210, 172), (215, 335), 62, face)
    low(s, 335, (225, 335), 46, z=-1, poly=[(165, 335), (270, 335), (290, 420), (420, 430), (420, 645), (-5, 645), (-5, 440), (60, 395), (120, 398), (160, 420)])
    flute = [[(147, 140), (160, 141), (240, 164), (242, 181), (150, 156)], [(278, 178), (312, 192), (310, 206), (274, 194)], [(325, 197), (390, 212), (385, 229), (322, 213)]]
    limb(s, "A", [(116, 188), (145, 183), (152, 215), (157, 240), (175, 250), (205, 235), (230, 205), (244, 168), (270, 170), (288, 184), (277, 206), (262, 212), (252, 242), (215, 264), (180, 292), (160, 302), (138, 292), (118, 250)], (133, 204), (156, 278), (262, 188), 4.5)
    limb(s, "B", [(262, 215), (280, 225), (300, 236), (298, 215), (288, 200), (302, 158), (313, 160), (314, 185), (342, 176), (338, 205), (330, 225), (334, 260), (323, 297), (300, 292), (268, 256)], (274, 222), (318, 280), (314, 204), 5)
    s["bones"] += [tool("flute", "T", "A", (262, 186), (387, 221), 4.8, *flute, clone=[([(276, 180), (308, 192), (306, 204), (274, 192)], (-32, -11)), ([(276, 180), (308, 192), (306, 204), (274, 192)], (22, 8))], second=.45),
                   cloth("serpent", "head", (238, 62), (190, 18), 3.1, [(180, -2), (252, -2), (252, 40), (244, 60), (222, 62), (214, 44), (186, 30)]),
                   cloth("smoke", "body", (168, 385), (105, 280), -1.7, [(80, 255), (138, 250), (160, 305), (160, 340), (200, 380), (195, 402), (150, 400), (80, 345)])]
    bone(s, "head")["mend"] = [flute[0]]


MAHO = share({
    "blunt": [
        # 꼬리로 밀며 몸을 뒤로 젖혔다가 피리를 위에서 비껴 후려친다
        key(6, "out", x=-54, squat=-6, F=(-20, 0, 0), K=(-20, 0, 0), pelvis=-10, body=-22, curl=-14, head=2, twist=-34, A=(206, .9), T=250, B=(80, .8), serpent=-20, smoke=20),
        key(2, "in", x=50, squat=0, F=(10, 0, 0), K=(10, 0, 0), pelvis=6, body=8, curl=-4, twist=-4, A=(160, .8), T=196, serpent=30, face="shout"),
        key(2, "out", hit=True, arc=("T", .5), hold=3, x=120, squat=50, F=(40, 0, 0), K=(40, 0, 0), pelvis=20, body=36, curl=14, head=-14, twist=34, A=(80, .98), T=72, B=(-50, .8), serpent=50, smoke=-30),
        key(4, "out", x=126, squat=56, body=40, A=(70, .96), T=54, serpent=10),
        key(5, "io", x=40, squat=14, F=(20, 0, 0), K=(20, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, A=(50, .8), T=90, B=(90, .8), face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 피리를 불며 허리에서 머리까지 좌우로 물결친다. 머리 위의 뱀이 고개를 쳐든다
        key(5, "io", x=-20, pelvis=-8, body=-6, curl=12, head=-12, serpent=-20, smoke=16),
        key(5, "io", x=16, squat=6, pelvis=10, body=4, curl=-14, head=12, serpent=20, smoke=-16),
        key(3, "out", hit=True, hold=3, x=34, squat=20, pelvis=12, body=22, curl=16, head=8, serpent=46, smoke=-30, puff=1.03),
        key(6, "io", x=-10, squat=6, pelvis=-6, body=-8, curl=8, head=-8, serpent=-10, smoke=0, puff=1),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=30, x=-6, body=16, serpent=-16), dict(squat=-10, body=-8, curl=-12, A=(170, .9), T=160, B=(110, .95), serpent=40, smoke=30), dict(T=150)),
    "debuff": sag(dict(squat=0, A=(70, .7), T=70, B=(90, .8)), dict(squat=40, pelvis=10, body=30, A=(20, .8), T=40, B=(20, .9), serpent=-40), dict(squat=44, serpent=-54)),
}, attack="blunt", cast="hex")
SET["buddhist_mahoraga"] = ready(maho, MAHO)


# 아수라왕: 앞팔의 칼과 활, 뒷팔의 방패 삼지창과 화살. 여러 팔이 위에서 아래로 차례차례 덮친다
def asura_king(s):
    face = [(140, 110), (160, 92), (178, 70), (198, 90), (214, 110), (214, 140), (203, 160), (192, 176), (165, 178), (152, 165), (145, 140)]
    anew(s, (177, 180), (180, 320), 62, face)
    L = [(95, 430), (135, 425), (146, 470), (118, 500), (100, 540), (97, 575), (85, 597), (60, 614), (33, 607), (33, 592), (60, 578), (70, 540), (66, 490), (78, 458)]
    R = [(240, 395), (262, 368), (295, 383), (292, 420), (272, 450), (264, 480), (272, 503), (302, 530), (300, 550), (270, 543), (230, 522), (236, 490), (235, 440)]
    cloud(s, 492, 180, ((150, 580), (330, 600)), (L, 606), (R, 512))
    leg(s, "L", L, (135, 350), (108, 445), (84, 562), (48, 606), -1.5, bend=-1)
    leg(s, "R", R, (222, 352), (276, 388), (250, 494), (288, 540), -1.2)
    s["bones"] += [cloth("cape", "body", (115, 372), (15, 480), -1.8, [(96, 380), (132, 355), (142, 400), (62, 442), (42, 470), (25, 517), (8, 492), (2, 440), (30, 422), (75, 400)]),
                   cloth("capeR", "body", (290, 385), (312, 490), -1.8, [(290, 375), (302, 390), (324, 470), (315, 496), (285, 472), (255, 480), (268, 452), (290, 420)]),
                   cloth("apron", "body", (180, 325), (165, 520), -.4, [(148, 345), (208, 345), (217, 400), (207, 470), (190, 517), (133, 527), (124, 490), (146, 430)])]
    halo(s, (178, 185), (178, 110), (178, 0), [(88, 60), (100, 30), (160, -5), (200, 5), (240, 40), (267, 90), (264, 132), (242, 184), (105, 184), (85, 130)], keep=[face], mend=[face])
    limb(s, "A", [(104, 183), (127, 195), (127, 230), (120, 250), (108, 264), (116, 290), (130, 303), (128, 326), (100, 328), (93, 300), (85, 270), (83, 240), (90, 210)], (110, 205), (97, 264), (113, 313), 5)
    limb(s, "B", [(228, 238), (262, 243), (274, 270), (292, 290), (310, 305), (313, 330), (285, 336), (267, 320), (268, 300), (245, 282), (224, 262)], (234, 226), (256, 270), (288, 317), 5)
    limb(s, "C", [(85, 88), (94, 110), (90, 135), (81, 150), (81, 170), (100, 176), (114, 182), (113, 202), (80, 207), (53, 187), (53, 160), (60, 130), (72, 105)], (114, 194), (64, 182), (78, 116), -1.4)
    limb(s, "E", [(268, 90), (290, 93), (297, 125), (300, 165), (291, 196), (260, 207), (237, 192), (238, 178), (270, 168), (273, 140), (266, 120)], (238, 194), (289, 184), (280, 116), -1.4)
    limb(s, "D", [(222, 185), (250, 193), (270, 208), (300, 210), (322, 198), (340, 207), (337, 224), (320, 230), (300, 237), (265, 242), (240, 227)], (228, 206), (270, 226), (328, 213), 3.6)
    ghost_arm(s, "G", (104, 215), (50, 265), 112)
    s["bones"] += [tool("sword", "T", "B", (288, 317), (162, 440), 4.9, [(294, 303), (308, 292), (315, 303), (305, 314)], [(250, 318), (280, 328), (287, 345), (272, 352), (240, 380), (165, 443), (159, 441), (175, 418), (240, 345), (262, 333)],
                        clone=[([(294, 303), (308, 292), (315, 303), (305, 314)], (-9, 9)), ([(294, 303), (308, 292), (315, 303), (305, 314)], (-18, 18))], size=1.15),
                   tool("bow", "U", "A", (113, 313), (10, 366), 4.8, [(-2, 362), (10, 350), (40, 358), (72, 348), (88, 326), (96, 318), (102, 330), (92, 356), (60, 372), (10, 374)], [(127, 300), (150, 299), (175, 270), (188, 235), (200, 220), (204, 240), (190, 272), (165, 306), (128, 311)]),
                   tool("arrows", "W", "D", (328, 213), (342, 152), 3.5, [(331, 148), (346, 148), (355, 160), (341, 196), (332, 203), (322, 197)], [(318, 229), (329, 229), (316, 284), (296, 272)]),
                   tool("shield", "S", "G", (50, 265), (24, 104), 4.7, [(45, 183), (72, 198), (87, 250), (87, 320), (73, 354), (48, 354), (18, 312), (3, 262), (3, 220), (18, 192)], [(6, 120), (22, 100), (42, 120), (44, 150), (29, 156), (35, 188), (20, 194), (19, 157), (6, 148)], [(44, 350), (55, 350), (62, 427), (51, 427)])]


ASURA_KING = share({
    "blunt": [
        # 방패를 밀어 앞을 열고, 화살 쥔 손이 찍고, 마지막에 칼이 내려온다
        key(6, "out", x=-40, squat=30, F=(-10, 0, 0), K=(-36, 0, 0), pelvis=-6, body=-18, curl=-12, head=4, twist=34, B=(208, .98), T=226, A=(60, .8), C=(200, .9), E=(210, .9), D=(170, .8), W=190, G=(-20, .7), S=170, cape=-16, apron=-10),
        key(2, "in", x=50, squat=30, F=(80, 44, -10), K=(30, 20, 10), pelvis=6, body=8, curl=-4, twist=6, B=(170, .98), T=200, G=(92, .97), S=176, D=(110, .9), W=120, cape=26, apron=14, face="shout"),
        key(3, "in", hit=True, arc=("T", .5), hold=3, x=150, squat=70, F=(186, 0, 0), K=(120, 0, 0), pelvis=14, body=34, curl=18, head=-10, twist=-34, B=(72, .99), T=66, D=(60, .98), W=40, A=(-60, .9), U=250, C=(150, .95), E=(130, .95), G=(-70, .9), S=190, O=196, cape=46, capeR=20, apron=30),
        key(4, "out", x=154, squat=78, body=38, B=(64, .97), T=54, cape=6, apron=4, capeR=0),
        key(5, "io", x=60, squat=30, F=(76, 24, 0), K=(44, 14, 0), pelvis=2, body=8, curl=4, head=0, twist=0, B=(50, .9), T=20, D=(80, .9), W=150, A=(0, .9), C=(230, .8), E=(140, .8), G=(-60, .5), face="", O=180),
        key(5, "io", rest=True)],
    "guard": [
        # 방패를 앞으로 돌려 세우고 뒤에서 칼과 화살이 노린다
        key(4, "out", x=-12, squat=0, F=(0, 20, 0), body=-8, curl=-6, G=(30, .5), S=180, B=(120, .8), T=130),
        key(3, "in", hit=True, hold=2, x=-4, squat=60, F=(20, 0, 0), K=(-24, 0, 0), pelvis=5, body=12, curl=14, head=8, twist=20, G=(84, .99), S=178, B=(200, .9), T=130, D=(190, .8), W=130, cape=14, apron=10),
        key(8, "io", squat=66, body=14, curl=16, cape=0, apron=0, S=174),
        key(5, "io", rest=True)],
    "hex": [
        # 여섯 팔이 바퀴살처럼 돌며 저마다 다른 인을 맺는다
        key(5, "out", squat=40, x=-10, body=10, curl=12, head=10, twist=-24, C=(250, .8), E=(170, .8), A=(30, .7), B=(-10, .8), D=(120, .7), W=150, G=(-20, .6), S=190, O=164, cape=-10),
        key(4, "io", squat=20, x=10, body=0, curl=-2, twist=20, C=(210, .95), E=(130, .95), A=(-60, .9), U=260, B=(60, .9), T=30, D=(70, .9), W=100, G=(-90, .9), S=170, O=184),
        key(3, "out", hit=True, hold=3, x=24, squat=6, body=-8, curl=-14, head=-14, twist=0, C=(170, .98), E=(190, .98), A=(-100, .98), U=230, B=(100, .98), T=70, D=(130, .97), W=130, G=(-130, .98), S=150, O=204, hide=FLARE, Q=204, cape=30, capeR=-20, face="shout"),
        key(5, "io", body=-4, O=194, hide={}, C=(180, .9), E=(178, .9), cape=0, capeR=0),
        key(5, "io", rest=True)],
    "power": [
        # 칼로 방패를 두드려 전쟁을 부른다
        key(5, "out", squat=30, x=-10, body=-6, twist=26, G=(60, .6), S=180, B=(160, .9), T=150, C=(230, .8), E=(140, .8)),
        key(2, "in", hit=True, hold=2, squat=62, x=10, pelvis=4, body=16, curl=12, twist=-10, G=(76, .7), S=176, B=(110, .6), T=170, D=(150, .8), W=160, face="shout", cape=20, apron=14),
        key(4, "out", squat=0, body=-10, curl=-14, head=-14, twist=0, G=(-90, .98), S=160, B=(150, .99), T=164, D=(110, .98), A=(-40, .9), C=(200, .98), E=(160, .98), hide=FLARE, Q=196, O=196, cape=-20, apron=-6),
        key(5, "io", squat=8, hide={}, O=186, cape=0, apron=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=44, B=(20, .8), T=10, G=(-20, .5), D=(100, .6), C=(250, .8), E=(110, .8)), dict(squat=4, B=(120, .95), T=150, G=(-80, .9), S=170, D=(130, .95), C=(196, .97), E=(164, .97), A=(-40, .9), O=196, cape=-16, face="shout")),
    "debuff": sag(dict(B=(80, .9), G=(-80, .8), D=(120, .8)), dict(B=(20, .95), T=10, D=(40, .9), W=60, G=(-20, .8), S=196, C=(-40, .8), E=(60, .8), A=(10, .9), O=166, F=(10, 0, 0), K=(-10, 0, 0)), dict(O=160)),
}, attack="blunt", cast="hex")
SET["buddhist_asura_king"] = ready(asura_king, ASURA_KING)


# 지장보살: 앉은 채로 모든 것을 한다. 석장을 내리찍어 고리를 울리고, 여의주를 받들어 어둠을 비춘다
def ksiti(s):
    face = [(142, 128), (122, 86), (150, 72), (175, 43), (202, 72), (229, 85), (214, 128), (212, 160), (195, 182), (175, 187), (155, 182), (143, 160)]
    anew(s, (176, 188), (180, 345), 76, face)
    shaft = fat([(212, 262), (223, 262), (168, 546), (154, 546)], 1.5)
    low(s, 350, (180, 350), 60, z=-1, mend=[shaft], poly=[(60, 350), (300, 350), (355, 350), (355, 645), (-5, 645), (-5, 350)])
    halo(s, (177, 190), (177, 108), (177, 0), circle(177, 110, 120), keep=[face], mend=[face, [(222, 38), (284, 38), (284, 150), (250, 210), (222, 210)]], big=1.14)
    limb(s, "A", [(100, 188), (120, 210), (120, 262), (106, 290), (126, 305), (152, 320), (166, 333), (194, 344), (194, 358), (165, 360), (135, 352), (100, 354), (73, 350), (70, 300), (83, 230)], (106, 212), (94, 316), (168, 346), 4)
    limb(s, "B", [(238, 196), (262, 203), (280, 260), (283, 300), (262, 322), (230, 310), (222, 276), (212, 262), (209, 235), (222, 212), (247, 230), (247, 252), (240, 215)], (246, 208), (264, 290), (226, 240), 5)
    s["bones"] += [tool("staff", "T", "B", (225, 240), (266, 46), 4.9, [(222, 100), (232, 58), (265, 38), (282, 70), (277, 100), (272, 142), (250, 135), (244, 165), (235, 213), (224, 213), (236, 150), (224, 132)], shaft,
                        clone=[([(229, 178), (241, 178), (234, 212), (223, 212)], (-7, 33)), ([(229, 178), (241, 178), (234, 212), (223, 212)], (-12, 55))]),
                   tool("orb", "M", "A", (172, 346), (172, 314), 4.3, circle(172, 330, 18), size=1.25)]


KSITI = share({
    "curse": [
        # 석장을 높이 들었다가 연꽃 받침을 쿵 찍어 고리를 울린다. 울림이 어깨를 타고 올라온다
        key(6, "out", **ride(-14, 30, 0), pelvis=-3, body=-8, curl=-8, head=-8, twist=-10, B=(190, .85), T=184, A=(20, .7), O=168),
        key(2, "in", hit=True, hold=3, **ride(4, 0, 44), pelvis=4, body=14, curl=12, head=10, twist=14, B=(120, .5), T=168, A=(50, .8), M=180, O=200),
        key(4, "out", **ride(4, 0, 20), body=4, curl=-4, head=-4, T=172, hide=FLARE, Q=200),
        key(6, "io", **ride(2, 0, 30), body=8, curl=4, head=6, O=190, hide={}),
        key(5, "io", rest=True)],
    "hex": [
        # 석장을 앞으로 기울여 고리로 상대를 겨누고, 받침째 스르르 다가간다
        key(6, "out", **ride(-40, 20, 0), pelvis=-5, body=-14, curl=-8, head=6, twist=24, B=(214, .7), T=206, A=(0, .7)),
        key(3, "in", hit=True, arc=("T", .35), hold=3, **ride(70, 0, 30), pelvis=8, body=24, curl=10, head=-12, twist=-26, B=(98, .96), T=104, A=(10, .8), O=206),
        key(6, "io", **ride(72, 0, 36), body=27, T=96),
        key(6, "io", rest=True)],
    "guard": [
        # 여의주를 가슴 앞으로 받쳐 빛의 막을 두른다
        key(4, "out", **ride(0, 14, 0), body=-6, curl=-6, A=(-30, .7), B=(150, .7), T=176),
        key(4, "out", hit=True, hold=3, **ride(-4, 0, 30), pelvis=3, body=8, curl=12, head=14, A=(82, .78), M=180, B=(130, .6), T=176, hide=FLARE, Q=188, O=188),
        key(8, "io", **ride(-4, 0, 34), body=9, curl=14, Q=196, O=196),
        key(5, "io", rest=True, hide={})],
    "power": [
        # 여의주를 머리 위로 올려 어둠을 비춘다
        key(6, "io", **ride(0, 0, 36), body=14, curl=18, head=20, A=(40, .6), B=(120, .4), T=172, O=165),
        key(5, "out", hit=True, hold=3, **ride(0, 50), body=-8, curl=-14, head=-16, A=(-150, .97), M=180, B=(120, .8), T=170, hide=FLARE, Q=200, O=200, puff=1.04),
        key(6, "io", **ride(0, 42), body=-6, Q=190, O=190),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(**ride(0, 0, 30), A=(50, .6), B=(130, .4), T=172), dict(**ride(0, 30), A=(70, .9), M=180, B=(140, .75), T=172, hide=FLARE, Q=190), ride(0, 26)),
    "debuff": sag(dict(**ride(-12, 0), B=(130, .6), T=186, A=(20, .7)), dict(**ride(-6, 0, 50), body=20, curl=26, head=34, A=(20, .86), M=170, B=(80, .5), T=150, O=160), dict(**ride(-6, 0, 56), T=146)),
}, attack="hex", cast="curse")
KSITI["buff"][-1]["hide"] = {}
SET["buddhist_ksitigarbha"] = ready(ksiti, KSITI)


# 광목천왕: 눈을 감은 채 구슬과 붉은 용을 다룬다. 스스로는 거의 움직이지 않다가 용을 놓는 순간만 매섭다
def virup(s):
    face = [(118, 50), (135, 18), (160, -2), (185, 18), (206, 50), (202, 90), (190, 118), (165, 140), (145, 132), (130, 117), (120, 80)]
    anew(s, (160, 135), (158, 320), 72, face)
    low(s, 335, (158, 335), 46, z=-1, poly=[(85, 335), (235, 335), (270, 440), (287, 520), (250, 562), (205, 562), (200, 520), (158, 552), (115, 520), (110, 562), (30, 562), (8, 520), (50, 440)])
    bone(s, "skirt")["b"] = (158, 562)
    leg(s, "L", [(95, 503), (138, 503), (148, 580), (120, 645), (92, 645), (96, 600), (106, 570)], (124, 340), (114, 440), (122, 572), (108, 632), -1.6, r=(12, 12, 12))
    leg(s, "R", [(170, 503), (217, 503), (210, 570), (217, 600), (219, 645), (188, 645), (163, 580)], (194, 340), (200, 440), (190, 572), (206, 632), -1.5, r=(12, 12, 12))
    s["bones"] += [cloth("tailL", "skirt", (18, 545), (35, 612), -1.2, [(-2, 535), (30, 562), (52, 600), (20, 620), (8, 570)]), cloth("tailR", "skirt", (270, 535), (238, 606), -1.2, [(285, 520), (262, 562), (250, 565), (228, 575), (238, 612), (280, 560)])]
    limb(s, "A", [(80, 138), (97, 150), (97, 200), (84, 235), (100, 245), (115, 235), (148, 242), (142, 257), (118, 267), (86, 280), (60, 272), (45, 247), (18, 242), (48, 190), (58, 153)], (78, 168), (58, 252), (128, 248), 4)
    limb(s, "B", [(233, 138), (252, 150), (272, 190), (300, 242), (272, 247), (260, 277), (235, 284), (205, 278), (175, 278), (155, 265), (180, 251), (205, 253), (233, 240), (226, 200), (223, 150)], (240, 166), (258, 254), (188, 262), 5)
    s["bones"] += [sleeve("sleeveA", "foreA", (58, 266), (28, 396), 3.9, [(18, 242), (45, 247), (62, 274), (87, 280), (82, 330), (55, 387), (30, 404), (3, 392), (13, 350), (28, 300)]),
                   sleeve("sleeveB", "foreB", (258, 268), (290, 396), 4.9, [(300, 242), (272, 247), (258, 279), (234, 286), (238, 330), (258, 387), (290, 403), (315, 392), (302, 350), (292, 300)]),
                   tool("pearl", "M", "A", (129, 248), (129, 214), 4.3, circle(129, 231, 18), size=1.2),
                   tool("dragon", "R", "B", (188, 262), (196, 176), 5.4, [(163, 207), (176, 180), (212, 165), (224, 198), (220, 215), (235, 235), (228, 257), (200, 257), (176, 250), (170, 232), (190, 217), (186, 208)],
                        [(122, 250), (140, 238), (168, 248), (180, 262), (160, 267), (147, 264), (152, 280), (182, 285), (207, 290), (202, 312), (180, 320), (150, 320), (160, 306), (180, 301), (140, 292), (123, 272)], size=1.15)]


VIRUP = share({
    "holy_strike": [
        # 용을 어깨 너머로 끌어당겼다가 팔을 뻗어 풀어 준다. 용머리가 상대를 문다
        key(6, "out", x=-30, squat=36, F=(0, 0, 0), K=(-50, 0, 0), pelvis=-4, body=-14, curl=-10, head=10, twist=34, B=(210, .7), R=226, A=(30, .7), tailL=-10, tailR=-10),
        key(2, "in", x=40, squat=24, F=(100, 34, -8), K=(-40, 0, 24), pelvis=6, body=8, curl=-4, twist=6, B=(150, .7), R=190, tailL=20, tailR=20),
        key(2, "out", hit=True, hold=3, x=100, squat=64, F=(160, 0, 0), K=(-10, 0, 46), pelvis=12, body=28, curl=12, head=-10, twist=-34, B=(94, .99), R=98, A=(-60, .9), M=150, tailL=30, tailR=30, face="shout"),
        key(5, "out", x=104, squat=72, body=32, B=(90, .97), R=80, tailL=0, tailR=0),
        key(5, "io", x=44, squat=30, F=(70, 20, 0), K=(0, 0, 12), pelvis=2, body=8, curl=4, head=0, twist=0, B=(70, .7), R=150, A=(0, .8), M=180, face=""),
        key(5, "io", rest=True)],
    "holy_arrow": [
        # 구슬을 눈높이로 들어 들여다보다가 손끝으로 튕겨 빛을 쏜다
        key(7, "io", x=-20, squat=24, K=(-30, 0, 0), pelvis=-2, body=-8, curl=4, head=14, twist=-28, A=(150, .56), M=180, B=(10, .5), R=170),
        key(2, "out", hit=True, hold=3, x=50, squat=40, F=(86, 0, 0), K=(-20, 0, 26), pelvis=7, body=18, curl=6, head=-8, twist=34, A=(72, .99), M=110, B=(-40, .7), R=200, tailL=24, tailR=24),
        key(5, "io", x=52, squat=46, body=21, A=(70, .97), M=130, tailL=0, tailR=0),
        key(5, "io", rest=True)],
    "command": [
        # 팔을 크게 돌려 용을 하늘로 풀어 부하를 부른다
        key(5, "io", squat=40, body=12, curl=14, head=14, B=(40, .5), R=150, A=(30, .6)),
        key(4, "out", hit=True, hold=3, squat=0, x=10, body=-8, curl=-12, head=-14, twist=-10, B=(150, .97), R=176, A=(-50, .9), M=180, tailL=-16, tailR=16),
        key(6, "io", squat=6, body=-6, B=(140, .95), R=196),
        key(5, "io", rest=True)],
    "hex": [
        # 용과 구슬을 엇갈려 돌리며 감은 눈으로 노려본다
        key(5, "io", x=-14, squat=26, twist=26, body=-4, A=(-30, .7), B=(140, .6), R=200, head=8),
        key(4, "io", hit=True, hold=2, x=18, squat=44, F=(50, 0, 0), K=(-10, 0, 14), pelvis=6, body=20, curl=14, head=-4, twist=-10, A=(66, .9), M=190, B=(84, .9), R=120, tailL=16, tailR=16),
        key(6, "io", squat=50, body=23, R=104, tailL=0, tailR=0),
        key(5, "io", rest=True)],
    "guard": [
        # 용이 앞을 휘감고 두 팔로 받친다
        key(4, "out", squat=0, body=-8, curl=-6, A=(-40, .8), B=(80, .8), R=170),
        key(3, "in", hit=True, hold=2, squat=56, F=(24, 0, 0), K=(-24, 0, 0), pelvis=4, body=10, curl=14, head=12, A=(76, .76), B=(70, .62), R=184, tailL=12, tailR=-12),
        key(8, "io", squat=62, body=12, curl=16, R=176, tailL=0, tailR=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=36, A=(40, .6), B=(10, .5), R=160), dict(squat=2, A=(-40, .84), M=180, B=(110, .85), R=178)),
    "debuff": sag(dict(A=(20, .8), B=(60, .7), R=190), dict(A=(20, .86), M=150, B=(20, .84), R=120, F=(10, 0, 0), K=(-14, 0, 0), squat=66), dict(squat=72, R=112)),
}, attack="holy_strike", cast="holy_arrow")
SET["buddhist_virupaksha"] = ready(virup, VIRUP, [("sleeveA", "A"), ("sleeveB", "B")])


# 마라의 장군: 검은 갑옷. 갈퀴손으로 옭아매고 철퇴로 끝낸다. 한 발을 내디딘 그림 그대로 성큼성큼 걷는다
def mara(s):
    face = [(150, 112), (132, 75), (142, 28), (180, -4), (225, -4), (262, 28), (276, 80), (264, 112), (242, 140), (227, 167), (205, 172), (185, 162), (172, 147), (158, 142)]
    anew(s, (205, 170), (212, 310), 68, face)
    low(s, 330, (212, 330), 46, z=-1, poly=[(118, 330), (292, 330), (302, 400), (322, 530), (285, 540), (242, 560), (238, 598), (183, 598), (188, 560), (160, 562), (150, 522), (82, 582), (23, 490), (88, 430), (108, 380)])
    bone(s, "skirt")["b"] = (200, 594)
    leg(s, "L", [(104, 560), (118, 520), (148, 440), (184, 450), (174, 520), (150, 580), (146, 645), (106, 632), (116, 600)], (172, 335), (156, 474), (130, 600), (128, 636), -.9, r=(20, 16, 10))
    leg(s, "R", [(250, 470), (285, 470), (288, 530), (264, 584), (248, 560), (252, 530)], (250, 335), (270, 460), (264, 548), (264, 580), -1.4, r=(16, 12, 8), bend=-1)
    limb(s, "A", [(100, 138), (135, 132), (162, 165), (147, 215), (127, 237), (105, 227), (96, 240), (86, 287), (68, 272), (50, 235), (43, 190), (36, 160), (20, 130), (45, 98), (77, 103), (92, 130), (88, 160), (73, 182), (82, 210), (90, 214), (94, 175)], (126, 178), (76, 250), (60, 148), 4)
    limb(s, "B", [(245, 148), (270, 152), (282, 200), (284, 250), (302, 283), (330, 295), (360, 303), (358, 330), (342, 342), (310, 327), (275, 307), (260, 280), (256, 230), (248, 190)], (262, 180), (282, 282), (342, 318), 5)
    s["bones"] += [tool("mace", "T", "B", (342, 318), (376, 162), 4.9, [(376, 155), (396, 185), (390, 208), (372, 217), (376, 250), (360, 268), (354, 300), (341, 300), (338, 240), (350, 225), (342, 180)], [(328, 336), (343, 336), (314, 472), (302, 484)], clone=[([(343, 270), (357, 270), (354, 300), (341, 300)], (-5, 24)), ([(330, 340), (342, 340), (336, 364), (325, 364)], (4, -18))], second=-.4),
                   sleeve("sleeveA", "armA", (114, 230), (48, 430), 3.9, [(97, 226), (127, 238), (138, 270), (122, 320), (97, 350), (82, 400), (45, 442), (36, 420), (48, 370), (70, 310), (78, 278)]),
                   cloth("ragA", "foreA", (68, 282), (5, 385), 3.8, [(70, 268), (74, 292), (28, 340), (24, 375), (0, 394), (-2, 350), (30, 300)]),
                   cloth("sash", "body", (262, 395), (342, 510), -.8, [(262, 378), (302, 410), (338, 455), (349, 517), (335, 507), (308, 450), (262, 410)])]


MARA = share({
    "curse": [
        # 갈퀴손을 얼굴 앞에서 천천히 오므렸다가 확 뻗어 혼을 움켜쥔다
        key(6, "out", x=-30, squat=40, F=(0, 0, 0), K=(-40, 0, 0), pelvis=2, body=-8, curl=4, head=14, twist=-40, A=(196, .7), B=(-20, .9), T=150, sash=-14),
        key(2, "in", x=30, squat=34, F=(90, 30, 0), body=8, curl=0, twist=0, A=(140, .6), sash=20, face="shout"),
        key(2, "out", hit=True, hold=3, x=90, squat=60, F=(140, 0, 0), K=(-20, 0, 30), pelvis=10, body=28, curl=10, head=-12, twist=40, A=(80, .99), B=(-60, .85), T=200, sash=30),
        key(5, "io", x=80, squat=66, body=20, curl=8, twist=20, A=(100, .7), sash=0),
        key(5, "io", x=30, squat=24, F=(50, 16, 0), K=(0, 0, 10), pelvis=2, body=6, curl=2, head=0, twist=0, A=(150, .7), B=(30, .9), T=170, face=""),
        key(5, "io", rest=True)],
    "curse_strong": [
        # 철퇴를 두 손으로 치켜들고 성큼 뛰어들어 땅을 부순다. 저주가 갈라진 틈에서 솟는다
        key(8, "out", x=-50, squat=-4, F=(-10, 0, 0), K=(-50, 0, 0), pelvis=-8, body=-22, curl=-16, head=-8, twist=20, B=(196, .95), T=226, A=(190, .9), grab=.8, sash=-24, face="shout"),
        key(4, "io", x=-60, squat=10, body=-26, T=236),
        key(2, "in", x=60, squat=-20, F=(110, 60, -14), K=(0, 30, 40), pelvis=4, body=4, curl=-6, twist=6, B=(172, .97), T=200, sash=40),
        key(3, "in", hit=True, arc=("T", .5), hold=3, x=130, squat=100, F=(196, 0, 0), K=(10, 0, 60), pelvis=16, body=44, curl=24, head=-16, twist=-24, B=(62, .97), T=50, grab=0, A=(-60, .9), sash=50),
        key(5, "io", x=132, squat=108, body=48, B=(58, .95), T=44, sash=0),
        key(6, "io", x=50, squat=40, F=(80, 24, 0), K=(0, 0, 16), pelvis=2, body=12, curl=6, head=0, twist=0, B=(40, .9), T=130, A=(170, .7), face=""),
        key(5, "io", rest=True)],
    "command": [
        # 철퇴로 땅을 짚고 갈퀴손을 휘저어 부하를 부른다
        key(5, "out", x=-10, squat=20, body=-10, curl=-6, twist=-24, A=(240, .8), B=(60, .8), T=176, sash=-10),
        key(3, "out", hit=True, hold=3, x=20, squat=30, F=(50, 0, 0), K=(-16, 0, 14), pelvis=6, body=16, curl=8, head=-10, twist=30, A=(112, .97), B=(40, .84), T=186, sash=16, face="shout"),
        key(5, "io", body=18, A=(96, .9), sash=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=44, A=(160, .5), B=(20, .8), T=160), dict(squat=2, A=(220, .95), B=(110, .9), T=172, sash=-16, face="shout")),
    "debuff": sag(dict(A=(210, .8), B=(60, .8), T=190), dict(A=(30, .8), B=(34, .88), T=178, squat=74, F=(10, 0, 0), K=(-10, 0, 0)), dict(squat=80)),
}, attack="curse", cast="command")
SET["buddhist_mara_general"] = ready(mara, MARA, [("sleeveA", "A", True), ("ragA", "A")])


# 용왕: 일곱 머리 후드가 몸보다 먼저 덮친다. 두 손은 끝까지 점잖다
def naga_king(s):
    face = [(130, 125), (145, 105), (163, 74), (182, 105), (199, 130), (199, 165), (204, 206), (185, 206), (163, 202), (145, 206), (121, 206), (130, 165)]
    anew(s, (163, 208), (163, 330), 62, face)
    low(s, 340, (163, 340), 42, z=-1, poly=[(104, 340), (225, 340), (235, 412), (290, 408), (340, 460), (340, 645), (-5, 645), (-5, 500), (60, 488), (106, 480)])
    s["bones"].append(dict(name="tip", role="tail", up="skirt", a=(106, 480), b=(22, 320), r=4, z=-1.3, cut=[[(8, 305), (32, 308), (47, 380), (64, 420), (58, 453), (80, 468), (112, 462), (110, 492), (70, 494), (26, 465), (26, 440), (48, 420), (8, 370)]]))
    halo(s, (163, 215), (163, 160), (163, 10), [(-5, -5), (335, -5), (335, 218), (246, 238), (236, 216), (198, 206), (128, 206), (90, 218), (80, 238), (-5, 218)], keep=[face], mend=[face], big=1.13)
    limb(s, "A", [(86, 213), (112, 223), (110, 270), (116, 298), (140, 303), (167, 311), (167, 324), (140, 324), (108, 324), (98, 320), (80, 332), (67, 300), (83, 240)], (98, 236), (82, 306), (146, 315), 4)
    limb(s, "B", [(222, 213), (242, 213), (252, 240), (265, 300), (246, 327), (225, 307), (205, 292), (183, 277), (179, 255), (188, 233), (205, 232), (210, 262), (219, 285), (226, 280), (214, 250)], (232, 236), (248, 304), (196, 264), 5)
    s["bones"] += [sleeve("sleeveA", "foreA", (90, 318), (92, 450), 3.9, [(68, 302), (82, 328), (100, 321), (113, 340), (106, 440), (92, 458), (76, 447), (70, 350)]),
                   sleeve("sleeveB", "foreB", (240, 316), (240, 450), 4.9, [(265, 300), (246, 327), (225, 307), (210, 310), (224, 400), (223, 440), (240, 458), (252, 440), (261, 360)]),
                   tool("lotus", "M", "A", (145, 312), (132, 266), 4.3, [(110, 282), (118, 264), (135, 260), (152, 270), (152, 285), (133, 296)], [(134, 292), (142, 292), (152, 308), (143, 310)], size=1.25)]


NAGA_KING = share({
    "holy_strike": [
        # 똬리를 눌러 몸을 낮췄다가 솟구치며 일곱 머리가 앞으로 내리꽂힌다
        key(6, "out", x=-50, squat=60, F=(-10, 0, 0), K=(-10, 0, 0), pelvis=-8, body=-20, curl=-14, head=6, twist=16, B=(180, .6), A=(20, .7), O=160, tip=-20),
        key(2, "in", x=40, squat=-10, F=(10, 0, 0), K=(10, 0, 0), pelvis=4, body=4, curl=-4, twist=0, B=(140, .7), O=172, hide=FLARE, Q=180, tip=20),
        key(3, "in", hit=True, hold=3, x=110, squat=60, F=(36, 0, 0), K=(36, 0, 0), pelvis=20, body=40, curl=22, head=-22, twist=-20, B=(96, .98), A=(-40, .9), Q=126, O=126, tip=44, face="shout"),
        key(5, "io", x=112, squat=66, body=43, Q=120, O=120, tip=10),
        key(5, "io", x=40, squat=20, F=(14, 0, 0), K=(14, 0, 0), pelvis=5, body=10, curl=4, head=0, twist=0, B=(110, .6), A=(20, .8), O=172, hide={}),
        key(5, "io", rest=True)],
    "holy_fire": [
        # 연꽃을 입가로 모아 숨을 불어넣고 손을 뻗어 물결로 흩뿌린다
        key(6, "io", x=-16, squat=30, pelvis=-3, body=-6, curl=12, head=14, twist=-24, A=(150, .56), M=180, B=(150, .5), O=172, tip=-14),
        key(3, "out", hit=True, hold=3, x=50, squat=30, F=(20, 0, 0), K=(20, 0, 0), pelvis=10, body=22, curl=6, head=-12, twist=32, A=(94, .99), M=120, B=(110, .85), O=196, hide=FLARE, Q=196, tip=30),
        key(6, "io", x=50, squat=36, body=24, M=104, Q=186, O=186, tip=0),
        key(5, "io", rest=True, hide={})],
    "power": [
        # 후드를 활짝 펴고 몸을 곧게 세워 두 배로 커 보인다
        key(6, "io", squat=50, body=16, curl=18, head=18, A=(40, .6), B=(130, .4), O=170, tip=10),
        key(4, "out", hit=True, hold=3, squat=-24, body=-6, curl=-12, head=-12, A=(-60, .9), M=190, B=(130, .9), hide=FLARE, Q=186, O=186, tip=-30, puff=1.05),
        key(6, "io", squat=-16, Q=176, O=176, tip=-10),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(squat=40, A=(40, .6), B=(130, .4)), dict(squat=-12, A=(-20, .8), M=180, B=(110, .7), hide=FLARE, Q=184, tip=-20)),
    "debuff": sag(dict(squat=6, A=(30, .8), B=(110, .6)), dict(squat=56, A=(24, .84), M=130, B=(30, .8), O=164, tip=30), dict(squat=62, O=158)),
}, attack="holy_strike", cast="holy_fire")
NAGA_KING["buff"][-1]["hide"] = {}
SET["buddhist_naga_king"] = ready(naga_king, NAGA_KING, [("sleeveA", "A"), ("sleeveB", "B")])


# 아수라 전사: 받침에 선 여섯 팔 무사. 무기 여섯이 부챗살처럼 접혔다 펴진다
def ashura(s):
    face = [(123, 130), (122, 108), (150, 93), (172, 66), (195, 93), (224, 108), (224, 150), (217, 187), (195, 187), (172, 194), (150, 187), (128, 187), (120, 150)]
    anew(s, (172, 192), (172, 320), 62, face)
    cloud(s, 536, 172, ((40, 600), (300, 600)))
    low(s, 325, (172, 325), 44, z=-1, poly=[(106, 325), (238, 325), (256, 500), (290, 470), (316, 466), (322, 520), (268, 540), (62, 540), (15, 522), (12, 438), (60, 465), (88, 490), (98, 400)])
    bone(s, "skirt")["b"] = (172, 536)
    halo(s, (172, 195), (172, 125), (172, 5), [(70, 140), (78, 90), (118, 45), (172, 0), (226, 45), (264, 90), (274, 140), (264, 184), (225, 194), (120, 194), (80, 184)], keep=[face], mend=[face])
    limb(s, "A", [(95, 225), (120, 230), (120, 275), (102, 310), (92, 335), (92, 362), (70, 364), (62, 340), (76, 300), (90, 270)], (112, 226), (100, 290), (78, 346), 5)
    limb(s, "B", [(226, 228), (252, 223), (254, 270), (272, 300), (280, 335), (280, 362), (262, 370), (248, 350), (243, 320), (230, 280)], (234, 226), (248, 292), (264, 346), 5)
    limb(s, "C", [(48, 106), (60, 130), (62, 150), (85, 178), (112, 186), (110, 214), (80, 214), (53, 187), (33, 150), (20, 130), (30, 110)], (112, 200), (68, 188), (38, 128), -1.4)
    limb(s, "E", [(293, 108), (320, 116), (324, 135), (310, 165), (292, 197), (260, 217), (236, 214), (236, 188), (262, 180), (284, 155), (288, 130)], (234, 202), (284, 184), (305, 125), -1.4)
    limb(s, "D", [(88, 230), (112, 238), (107, 264), (60, 277), (42, 277), (36, 262), (70, 248)], (112, 232), (82, 258), (44, 268), 3.5)
    limb(s, "G", [(243, 228), (262, 238), (290, 248), (318, 243), (334, 255), (330, 272), (300, 277), (262, 267), (243, 257)], (234, 234), (268, 256), (316, 260), 3.5)
    s["bones"] += [tool("axe", "T", "A", (78, 346), (30, 412), 5.6, [(92, 320), (104, 322), (92, 342), (84, 338)], [(60, 354), (76, 364), (52, 392), (70, 393), (70, 420), (50, 438), (25, 436), (12, 427), (15, 412), (30, 405), (15, 392), (26, 387)], clone=[([(60, 354), (76, 364), (62, 380), (50, 372)], (12, -16))], size=1.2),
                   tool("club", "U", "B", (264, 346), (322, 480), 5.6, [(238, 320), (250, 323), (257, 340), (246, 344)], [(260, 362), (282, 353), (302, 395), (336, 465), (332, 493), (303, 483), (283, 440), (280, 400)], clone=[([(266, 364), (280, 360), (288, 380), (274, 384)], (-9, -20))]),
                   tool("trident", "V", "C", (38, 126), (92, 30), -1.3, [(106, 2), (115, 30), (97, 65), (82, 67), (74, 92), (56, 102), (47, 117), (36, 112), (28, 97), (60, 76), (63, 30)], [(20, 141), (31, 146), (9, 181), (-2, 174)], clone=[([(20, 141), (31, 146), (22, 162), (12, 158)], (12, -18))]),
                   tool("sword", "W", "E", (305, 124), (206, 8), -1.3, [(196, -4), (222, 2), (292, 93), (308, 110), (296, 122), (278, 120), (240, 72), (206, 30)], [(314, 134), (330, 139), (327, 154), (311, 150)], clone=[([(278, 90), (292, 93), (304, 108), (290, 116)], (12, 14))]),
                   tool("wheel", "S", "D", (44, 268), (12, 232), 3.4, [(0, 240), (12, 226), (30, 233), (47, 265), (47, 290), (32, 304), (13, 292), (3, 265)], size=1.15),
                   tool("dorje", "J", "G", (316, 260), (332, 210), 3.4, [(328, 206), (342, 222), (334, 246), (320, 249), (306, 240), (308, 225)], [(304, 274), (319, 277), (320, 300), (300, 320), (290, 300), (293, 285)], size=1.15)]


ASHURA = share({
    "blunt": [
        # 왼쪽 무기 셋을 뒤로 모았다가 위에서부터 차례로 휘둘러 도끼, 삼지창, 방망이가 한 점에 모인다
        key(6, "out", **ride(-34, 0, 20), pelvis=-5, body=-18, curl=-14, head=4, twist=36, A=(220, .9), T=240, B=(206, .97), U=226, C=(230, .95), V=236, E=(196, .95), W=222, D=(-60, .9), G=(170, .8), J=200),
        key(2, "in", **ride(40, 24), body=6, curl=-4, twist=8, E=(130, .97), W=130, C=(180, .9), V=170, B=(180, .97), U=196, face="shout"),
        key(3, "in", hit=True, arc=("U", .5), hold=3, **ride(100, 0, 40), pelvis=10, body=32, curl=18, head=-10, twist=-34, B=(74, .99), U=70, E=(96, .99), W=84, C=(120, .98), V=100, A=(50, .9), T=70, D=(-90, .98), G=(60, .97), J=60, O=200),
        key(5, "io", **ride(102, 0, 46), body=36, B=(66, .97), U=58, E=(88, .97), W=74),
        key(5, "io", **ride(40, 14, 10), pelvis=2, body=8, curl=4, head=0, twist=0, A=(0, .9), T=0, B=(40, .9), U=60, C=(220, .9), V=180, E=(140, .9), W=180, D=(-80, .95), G=(90, .95), J=170, O=180, face=""),
        key(5, "io", rest=True)],
    "power": [
        # 무기를 가슴 앞에 모두 모아 맞부딪친 뒤 여섯 방향으로 벌려 세운다
        key(6, "io", **ride(0, 0, 40), body=12, curl=16, head=14, A=(50, .8), T=150, B=(-20, .8), U=200, C=(170, .8), V=160, E=(190, .8), W=200, D=(60, .6), G=(-50, .6), J=170, O=164),
        key(4, "out", hit=True, hold=3, **ride(0, 34), body=-8, curl=-14, head=-14, A=(-60, .98), T=-70, B=(64, .98), U=70, C=(214, .98), V=206, E=(146, .98), W=154, D=(-96, .98), S=250, G=(98, .98), J=100, O=200, hide=FLARE, Q=200, face="shout", puff=1.04),
        key(6, "io", **ride(0, 28), body=-6, O=190, Q=190),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(**ride(0, 0, 36), C=(200, .8), E=(170, .8), D=(-40, .8), G=(50, .8)), dict(**ride(0, 20), C=(216, .98), V=190, E=(140, .98), W=170, A=(-30, .97), B=(34, .97), O=196, face="shout"), ride(0, 16)),
    "debuff": sag(dict(**ride(-12, 0), C=(240, .8), E=(130, .8)), dict(**ride(-6, 0, 56), C=(-70, .8), V=220, E=(80, .8), W=140, D=(-30, .8), G=(40, .8), J=140, A=(10, .95), B=(10, .95), O=164), ride(-6, 0, 62)),
}, attack="blunt", cast="power", hex="power")
SET["buddhist_ashura_warrior"] = ready(ashura, ASHURA)


# 아수라: 두 발로 뛰는 붉은 싸움꾼. 여섯 팔의 무기가 하나씩 박자를 밀고 들어온다
def asura(s):
    face = [(103, 120), (118, 90), (123, 53), (160, 48), (187, 90), (192, 120), (182, 160), (165, 182), (140, 177), (124, 167)]
    anew(s, (152, 184), (155, 308), 64, face)
    low(s, 318, (155, 318), 40, z=-1, poly=[(85, 318), (212, 318), (230, 420), (292, 500), (292, 522), (230, 547), (140, 532), (83, 500), (76, 440), (73, 360)])
    bone(s, "skirt").update(b=(150, 534), mend=[[(96, 436), (140, 436), (140, 505), (100, 505)], [(182, 436), (228, 436), (230, 505), (190, 505)]])
    leg(s, "L", [(92, 440), (142, 440), (147, 480), (140, 520), (142, 567), (110, 582), (70, 600), (58, 577), (98, 553), (103, 520), (88, 480)], (122, 330), (116, 440), (122, 556), (78, 586), -1.6, bend=-1)
    leg(s, "R", [(178, 440), (230, 440), (234, 500), (232, 545), (253, 580), (253, 603), (213, 603), (196, 570), (198, 520), (178, 480)], (185, 330), (202, 440), (212, 552), (238, 592), -1.5)
    limb(s, "A", [(58, 280), (94, 266), (97, 300), (77, 330), (75, 378), (50, 387), (40, 360), (44, 320)], (92, 246), (70, 312), (58, 364), 3)
    limb(s, "B", [(180, 168), (215, 178), (237, 205), (257, 270), (260, 330), (258, 370), (230, 377), (216, 350), (228, 310), (220, 260), (203, 235), (196, 205)], (212, 200), (240, 270), (238, 352), 5)
    limb(s, "C", [(13, 172), (43, 172), (47, 195), (62, 215), (87, 223), (84, 260), (45, 264), (33, 225), (13, 200)], (96, 226), (48, 242), (28, 188), 3.2)
    limb(s, "E", [(276, 153), (306, 153), (310, 180), (297, 200), (287, 235), (264, 262), (248, 264), (243, 225), (260, 200), (270, 185)], (234, 218), (272, 236), (292, 168), -1.4)
    s["bones"] += [tool("mace", "T", "A", (58, 364), (20, 458), 3.4, [(68, 342), (76, 344), (75, 362), (68, 366)], [(43, 385), (60, 385), (50, 430), (45, 470), (18, 488), (3, 472), (-2, 445), (18, 430), (32, 423)], clone=[([(44, 387), (58, 387), (54, 406), (40, 406)], (9, -22))]),
                   tool("sword", "U", "C", (28, 188), (40, 4), 3.4, [(40, 2), (55, 40), (53, 140), (50, 167), (32, 173), (12, 167), (18, 140), (20, 60)], [(21, 203), (35, 203), (34, 231), (16, 229)], clone=[([(24, 206), (34, 206), (34, 222), (24, 222)], (0, -20))]),
                   tool("vajra", "V", "B", (238, 359), (146, 328), 5.6, [(143, 325), (165, 315), (177, 330), (222, 349), (217, 364), (165, 344), (146, 342)], [(257, 360), (290, 376), (315, 385), (307, 403), (286, 397), (253, 377)], clone=[([(195, 338), (220, 348), (216, 362), (191, 352)], (24, 9))]),
                   tool("bow", "W", "E", (292, 168), (230, 12), -1.3, [(213, 8), (237, 5), (237, 35), (272, 58), (297, 85), (303, 130), (315, 140), (297, 152), (285, 152), (284, 137), (259, 125), (268, 100), (253, 77), (219, 45)],
                        [(297, 188), (328, 188), (330, 240), (317, 250), (297, 290), (292, 335), (275, 353), (262, 335), (273, 290), (303, 250), (287, 225), (300, 205)], [(221, 40), (226, 40), (272, 325), (266, 325)])]


ASURA = share({
    "blunt": [
        # 금강저로 찌르는 척 밀고 들어가 불칼을 위에서 내려 긋는다
        key(5, "out", x=-34, squat=40, F=(0, 0, 0), K=(-50, 0, 0), pelvis=2, body=-12, curl=-8, head=6, twist=-38, C=(214, .97), U=236, B=(60, .6), V=90, A=(-60, .9), T=-80, E=(150, .8)),
        key(2, "in", x=40, squat=20, F=(110, 40, -10), K=(-40, 0, 24), pelvis=6, body=8, curl=-4, twist=-6, C=(176, .98), U=196, B=(96, .97), V=92, face="shout"),
        key(3, "in", hit=True, arc=("U", .5), hold=3, x=120, squat=74, F=(180, 0, 0), K=(0, 0, 54), pelvis=14, body=34, curl=16, head=-10, twist=38, C=(70, .99), U=66, B=(-50, .9), V=250, A=(-80, .95), T=-100, E=(200, .9)),
        key(4, "out", x=124, squat=82, body=38, C=(62, .97), U=54),
        key(5, "io", x=50, squat=34, F=(80, 24, 0), K=(0, 0, 14), pelvis=2, body=8, curl=4, head=0, twist=0, C=(170, .7), U=170, B=(10, .9), V=270, A=(-20, .95), T=-20, E=(140, .9), face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 활을 앞에 겨누고 온 팔을 비틀어 당겼다 놓는다
        key(6, "out", x=-20, squat=44, F=(20, 0, 0), K=(-44, 0, 0), pelvis=-2, body=-10, curl=-4, twist=30, E=(96, .98), W=184, C=(230, .8), U=214, B=(40, .5), V=250, A=(-50, .8)),
        key(2, "out", hit=True, hold=3, x=10, squat=30, F=(50, 0, 0), K=(-30, 0, 10), pelvis=4, body=12, curl=4, head=-8, twist=-24, E=(90, .99), W=168, C=(240, .97), U=230, B=(-60, .8), V=230, A=(-70, .97), T=-60, face="shout"),
        key(6, "io", x=8, squat=36, body=8, E=(84, .95), W=176),
        key(5, "io", rest=True)],
    "power": [
        # 가슴을 두드리듯 무기를 모았다가 고함과 함께 벌린다
        key(5, "io", squat=56, body=16, curl=18, head=16, A=(30, .8), T=20, B=(-20, .8), V=250, C=(200, .7), U=176, E=(170, .7)),
        key(3, "out", hit=True, hold=3, squat=4, F=(20, 0, 0), K=(-30, 0, 0), body=-12, curl=-16, head=-14, A=(-70, .97), T=-90, B=(80, .97), V=110, C=(214, .98), U=200, E=(140, .98), W=196, face="shout", puff=1.05),
        key(6, "io", squat=10, body=-8),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=44, B=(10, .8), C=(210, .7)), dict(squat=2, A=(-50, .95), T=-60, B=(60, .95), V=140, C=(206, .97), U=190, E=(146, .95), face="shout")),
    "debuff": sag(dict(B=(50, .9), C=(230, .8)), dict(squat=70, A=(0, .95), B=(20, .95), V=250, C=(-60, .8), U=230, E=(80, .8), W=140, F=(10, 0, 0), K=(-14, 0, 0)), dict(squat=76)),
}, attack="blunt", cast="hex")
SET["buddhist_asura"] = ready(asura, ASURA)


# ── 졸개들: 보스보다 짧고 빠르게, 버릇 하나씩 ──
# 저주승: 구부정하게 서서 종을 흔든다. 종소리마다 어깨가 움찔한다
def monk(s):
    face = [(143, 50), (143, 22), (158, 2), (178, 2), (197, 22), (200, 50), (191, 70), (185, 87), (170, 92), (155, 87), (149, 70)]
    anew(s, (170, 90), (172, 240), 60, face)
    low(s, 252, (172, 252), 44, z=-1, poly=[(95, 252), (240, 247), (262, 330), (313, 420), (320, 495), (262, 500), (280, 578), (250, 562), (185, 590), (65, 574), (57, 490), (57, 430), (95, 330)])
    bone(s, "skirt")["b"] = (172, 582)
    leg(s, "L", [(88, 500), (124, 500), (124, 612), (92, 645), (50, 645), (57, 610), (84, 580)], (134, 270), (112, 420), (104, 582), (74, 632), -1.6)
    leg(s, "R", [(208, 540), (242, 540), (247, 590), (282, 625), (274, 645), (230, 645), (206, 605)], (206, 270), (224, 420), (226, 586), (256, 632), -1.5)
    limb(s, "A", [(86, 100), (117, 113), (127, 170), (107, 216), (93, 250), (62, 241), (50, 234), (20, 238), (-3, 238), (-3, 188), (30, 193), (60, 193), (78, 150)], (106, 126), (86, 204), (38, 218), 4)
    limb(s, "B", [(225, 90), (250, 103), (265, 122), (268, 110), (262, 50), (273, 8), (294, 30), (304, 60), (310, 112), (304, 182), (290, 187), (260, 182), (240, 162), (220, 130)], (236, 116), (286, 164), (282, 58), 5)
    s["bones"] += [tool("bell", "T", "A", (42, 228), (47, 318), 4.3, [(34, 234), (46, 236), (62, 250), (74, 287), (57, 300), (52, 322), (36, 324), (33, 305), (26, 290), (28, 250)], size=1.25),
                   sleeve("sleeveA", "foreA", (86, 226), (66, 350), 3.9, [(62, 241), (93, 250), (107, 216), (112, 260), (82, 300), (77, 347), (64, 350), (58, 378), (50, 345), (60, 302), (74, 290), (62, 252)]),
                   sleeve("sleeveB", "foreB", (280, 180), (284, 306), 4.9, [(240, 162), (260, 182), (304, 180), (311, 250), (292, 302), (282, 320), (260, 265), (248, 240)])]


MONK = share({
    "curse": [
        # 종을 등 뒤로 숨겼다가 앞으로 내밀며 세 번 떤다
        key(6, "out", x=-24, squat=40, F=(10, 0, 0), K=(-36, 0, 0), pelvis=2, body=6, curl=14, head=16, twist=-34, A=(-50, .9), T=-30, B=(200, .7)),
        key(2, "out", hit=True, hold=2, x=60, squat=50, F=(110, 0, 0), K=(-20, 0, 30), pelvis=8, body=24, curl=14, head=-8, twist=36, A=(78, .99), T=30, B=(170, .6), face="shout"),
        key(2, "io", T=-26, head=-14), key(2, "io", T=22, head=-6), key(2, "io", T=-14, head=-12),
        key(4, "io", x=34, squat=40, F=(60, 12, 0), K=(-10, 0, 10), pelvis=4, body=14, curl=10, head=0, twist=10, A=(50, .8), T=0, face=""),
        key(5, "io", rest=True)],
    "cast": [
        # 염주 감은 손을 이마에 대고 중얼거리다가 손끝으로 겨눈다
        key(6, "io", x=-10, squat=34, body=10, curl=18, head=22, B=(196, .56), A=(20, .8), T=10),
        key(3, "out", hit=True, hold=3, x=30, squat=36, F=(60, 0, 0), K=(-20, 0, 16), pelvis=6, body=16, curl=4, head=-8, twist=-34, B=(104, .99), A=(-40, .9), T=-20, face="shout"),
        key(5, "io", squat=40, body=18, B=(98, .96)),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=44, A=(30, .7), T=10, B=(190, .6)), dict(squat=2, A=(-60, .95), T=-20, B=(172, .95), face="shout")),
    "debuff": sag(dict(A=(0, .9), T=20, B=(150, .7)), dict(squat=84, A=(10, .9), T=-10, B=(20, .8), F=(10, 0, 0), K=(-10, 0, 0)), dict(squat=90, T=12)),
}, attack="curse")
SET["buddhist_cursed_monk"] = ready(monk, MONK, [("sleeveA", "A"), ("sleeveB", "B")])


# 천신병: 양끝이 갈라진 창을 두 손으로 다룬다. 바르고 곧은 자세, 찌르고 나면 꼭 제자리로 돌아온다
def deva(s):
    face = [(138, 130), (143, 100), (172, 71), (202, 100), (211, 130), (203, 160), (190, 180), (172, 187), (155, 180), (145, 160)]
    anew(s, (172, 190), (172, 320), 62, face)
    low(s, 330, (172, 330), 44, z=-1, poly=[(122, 330), (226, 330), (242, 440), (264, 470), (258, 560), (302, 590), (265, 602), (215, 562), (170, 588), (72, 577), (70, 620), (4, 592), (4, 530), (76, 490), (98, 380)])
    bone(s, "skirt")["b"] = (172, 584)
    leg(s, "L", [(98, 505), (152, 505), (142, 560), (137, 600), (130, 645), (83, 645), (88, 600), (103, 570)], (142, 340), (124, 445), (118, 584), (102, 632), -1.6)
    leg(s, "R", [(178, 522), (224, 522), (214, 580), (253, 610), (248, 628), (176, 622), (176, 580)], (200, 340), (206, 445), (196, 584), (226, 618), -1.5)
    halo(s, (172, 195), (172, 122), (172, 20), circle(172, 118, 112, -48, 228), keep=[face], mend=[face, circle(172, 118, 100)])
    limb(s, "A", [(78, 180), (82, 155), (95, 146), (114, 154), (115, 172), (102, 190), (100, 198), (125, 188), (133, 215), (120, 247), (99, 264), (70, 257), (55, 230), (66, 200)], (120, 206), (84, 246), (98, 166), 4)
    limb(s, "B", [(210, 193), (242, 203), (257, 240), (278, 275), (264, 300), (264, 332), (247, 345), (240, 364), (225, 372), (203, 356), (210, 337), (227, 333), (226, 300), (220, 270), (213, 240)], (224, 214), (246, 290), (222, 352), 5)
    grip = [(125, 210), (135, 204), (151, 228), (141, 234)]
    s["bones"] += [sleeve("sleeveA", "foreA", (84, 262), (28, 358), 3.9, [(50, 245), (70, 257), (99, 264), (114, 250), (112, 290), (100, 322), (60, 357), (30, 369), (10, 352), (16, 320), (38, 300), (58, 275)]),
                   cloth("sleeveB", "foreB", (264, 310), (318, 242), 4.9, [(278, 275), (285, 240), (305, 230), (332, 236), (312, 260), (321, 300), (307, 337), (275, 345), (258, 332), (264, 300)]),
                   tool("spear", "T", "B", (222, 352), (352, 556), 4.8, [(-3, -3), (20, 6), (48, 56), (50, 40), (78, 65), (84, 85), (80, 110), (108, 148), (85, 155), (63, 121), (40, 114), (26, 86), (12, 64), (38, 70), (33, 55), (5, 15)],
                        [(100, 180), (111, 172), (217, 336), (206, 343)], [(224, 373), (235, 364), (276, 423), (302, 438), (327, 453), (341, 494), (320, 492), (359, 556), (345, 561), (305, 514), (302, 524), (273, 482), (270, 455), (260, 436)],
                        clone=[(grip, (-13, -20)), (grip, (-27, -42)), (grip, (-38, -59)), (grip, (70, 108)), (grip, (80, 124)), (grip, (93, 144))], second=-.5)]


DEVA = share({
    "holy_strike": [
        # 창을 몸 뒤로 길게 당겼다가 두 손으로 밀어 찌른다
        key(6, "out", x=-34, squat=50, F=(10, 0, 0), K=(-50, 0, 0), pelvis=2, body=-6, curl=-4, head=6, twist=30, B=(-30, .6), T=88, both=-.3, sleeveB=20),
        key(2, "in", x=50, squat=36, F=(120, 34, -10), K=(-40, 0, 26), pelvis=8, body=10, curl=0, twist=0, B=(40, .6), T=90, both=-.34, sleeveB=-40),
        key(2, "out", hit=True, hold=3, x=120, squat=74, F=(184, 0, 0), K=(0, 0, 54), pelvis=12, body=22, curl=8, head=-6, twist=-32, B=(92, .98), T=90, both=-.5, sleeveB=-90, face="shout"),
        key(4, "out", x=124, squat=80, body=25, B=(88, .96), both=-.5, sleeveB=-60),
        key(5, "io", x=50, squat=36, F=(80, 22, 0), K=(0, 0, 14), pelvis=2, body=6, curl=2, head=0, twist=0, B=(40, .8), T=60, both=-.5, sleeveB=0, face=""),
        key(5, "io", rest=True)],
    "power": [
        # 창을 바람개비처럼 돌려 땅에 세우고 후광을 편다
        key(5, "out", squat=40, body=8, curl=8, twist=-20, B=(60, .7), T=100, both=-.3, O=165),
        key(4, "io", squat=10, body=-6, curl=-8, twist=10, B=(120, .9), T=230),
        key(3, "out", hit=True, hold=3, squat=6, body=-8, curl=-12, head=-12, twist=0, B=(100, .84), T=360, A=(-60, .9), O=200, hide=FLARE, Q=200, puff=1.04, sleeveB=-30),
        key(6, "io", squat=12, body=-5, O=188, Q=188, sleeveB=-10),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(squat=36, B=(30, .7), T=40), dict(squat=4, B=(100, .8), T=0, A=(-40, .9), hide=FLARE, Q=196)),
    "debuff": sag(dict(B=(40, .8), T=20, A=(60, .7)), dict(squat=76, B=(50, .7), T=4, A=(20, .8), F=(10, 0, 0), K=(-10, 0, 0)), dict(squat=82)),
}, attack="holy_strike", cast="power")
DEVA["buff"][-1]["hide"] = {}
SET["buddhist_deva_soldier"] = ready(deva, DEVA, [("sleeveA", "A")])


# 법력 꼭두각시: 줄에 매달린 듯 뚝뚝 끊어 움직인다. 고개가 먼저 꺾이고 팔이 늦게 따라온다
def puppet(s):
    face = [(103, 60), (102, 40), (113, 13), (140, -3), (167, 13), (181, 40), (182, 108), (166, 94), (155, 102), (138, 107), (122, 102), (107, 108)]
    anew(s, (138, 110), (138, 290), 62, face)
    low(s, 305, (138, 305), 44, z=-1, poly=[(62, 305), (225, 305), (238, 385), (243, 420), (287, 586), (190, 573), (140, 582), (95, 562), (6, 585), (38, 480), (72, 400)])
    bone(s, "skirt").update(b=(140, 580), mend=[[(76, 300), (142, 300), (142, 446), (76, 446)]])
    leg(s, "L", [(76, 560), (110, 560), (112, 605), (90, 645), (42, 645), (48, 620), (70, 590)], (112, 320), (102, 440), (92, 588), (64, 632), -1.6)
    leg(s, "R", [(168, 560), (207, 560), (212, 595), (245, 625), (238, 645), (193, 645), (166, 605)], (174, 320), (184, 440), (190, 588), (222, 632), -1.5)
    limb(s, "A", [(58, 98), (87, 108), (82, 140), (77, 200), (62, 235), (74, 253), (92, 248), (117, 268), (133, 290), (133, 312), (108, 322), (93, 297), (70, 282), (60, 247), (8, 232), (6, 200), (28, 150)], (62, 126), (46, 238), (106, 290), 4)
    limb(s, "B", [(190, 106), (222, 98), (257, 150), (279, 200), (247, 212), (270, 235), (260, 260), (240, 262), (200, 234), (190, 237), (163, 207), (150, 180), (156, 160), (170, 138), (187, 165), (197, 195), (210, 210), (214, 200), (203, 170)], (208, 134), (256, 246), (174, 184), 5)
    s["bones"] += [sleeve("sleeveA", "foreA", (48, 252), (28, 472), 3.9, [(6, 230), (55, 234), (76, 247), (87, 277), (87, 300), (64, 400), (47, 472), (18, 482), (2, 400), (12, 330)]),
                   cloth("beads", "foreA", (108, 304), (105, 440), 4.3, [(83, 305), (94, 312), (92, 380), (105, 383), (123, 370), (126, 330), (118, 308), (128, 298), (140, 310), (137, 372), (117, 395), (112, 444), (93, 444), (95, 395), (80, 380), (76, 330)])]


PUPPET = share({
    "curse": [
        # 줄이 당겨진다: 머리, 어깨, 팔 차례로 들려 올라갔다가 줄이 끊긴 듯 앞으로 쏟아진다
        key(4, "out", squat=10, body=-6, curl=-4, head=-26, A=(-20, .9)),
        key(4, "out", x=-16, squat=-6, F=(10, 20, 0), K=(-16, 0, 20), body=-12, curl=-10, head=-18, twist=-20, A=(214, .8), B=(206, .8)),
        key(2, "in", hit=True, hold=3, x=70, squat=60, F=(120, 0, 0), K=(-20, 0, 40), pelvis=10, body=36, curl=24, head=18, twist=24, A=(76, .99), B=(84, .97), face="shout"),
        key(3, "out", head=34, A=(60, .9), B=(66, .9)),
        key(5, "io", x=30, squat=40, F=(50, 16, 0), K=(-10, 0, 10), pelvis=2, body=12, curl=8, head=16, twist=0, A=(30, .8), B=(50, .8), face=""),
        key(3, "out", rest=True, head=-14), key(3, "io", rest=True)],
    "hex": [
        # 고개를 옆으로 뚝 꺾은 채 손바닥을 천천히 내민다
        key(3, "out", head=30, body=-4, squat=16, B=(170, .6)),
        key(5, "io", head=34, body=-8, x=-10, squat=24, B=(190, .7), A=(10, .9), twist=20),
        key(3, "out", hit=True, hold=4, x=36, squat=40, F=(70, 0, 0), K=(-20, 0, 16), pelvis=5, body=16, curl=6, head=-26, twist=-30, B=(92, .99), A=(-40, .85)),
        key(5, "io", head=-30, body=18),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=50, head=30, A=(20, .8), B=(20, .7)), dict(squat=-4, F=(0, 14, 0), A=(-90, .95), B=(100, .95), head=-22)),
    "debuff": sag(dict(head=-30, A=(-40, .9), B=(120, .9)), dict(squat=94, body=30, curl=30, head=44, A=(6, .98), B=(8, .98), F=(16, 0, 0), K=(-16, 0, 0)), dict(squat=98, head=30)),
}, attack="curse", cast="hex")
SET["buddhist_dharma_puppet"] = ready(puppet, PUPPET, [("sleeveA", "A")])


# 지신: 이끼 낀 바위 거인. 밟고 있던 바위째 발을 들어 내리찍는다. 어깨가 먼저 돌고 주먹은 한참 뒤에 온다
def earth(s):
    face = [(122, 72), (123, 45), (133, 8), (165, -3), (197, 8), (206, 45), (208, 77), (197, 90), (165, 98), (133, 92)]
    anew(s, (165, 108), (165, 305), 92, face)
    low(s, 318, (165, 318), 54, z=-1, poly=[(85, 318), (260, 312), (306, 350), (303, 385), (262, 350), (215, 400), (185, 440), (192, 532), (140, 534), (36, 518), (35, 490), (70, 360)])
    bone(s, "skirt")["b"] = (140, 526)
    leg(s, "L", [(73, 470), (110, 478), (157, 520), (163, 597), (140, 600), (85, 616), (18, 602), (22, 578), (73, 555), (83, 530)], (124, 335), (114, 440), (116, 562), (50, 602), -1.6, r=(26, 22, 14), bend=-1)
    leg(s, "R", [(222, 345), (292, 338), (307, 390), (302, 460), (292, 503), (332, 528), (345, 555), (343, 577), (322, 602), (250, 645), (188, 634), (175, 590), (182, 520), (187, 440), (208, 380)], (214, 335), (262, 376), (248, 505), (268, 604), -.9, r=(30, 26, 16))
    limb(s, "A", [(38, 98), (82, 98), (87, 170), (82, 220), (105, 233), (140, 238), (182, 248), (193, 270), (167, 307), (125, 302), (95, 292), (75, 267), (50, 217), (2, 217), (12, 160)], (62, 136), (50, 242), (142, 270), 4, r=18)
    limb(s, "B", [(235, 82), (277, 75), (307, 110), (324, 170), (345, 240), (332, 278), (290, 288), (230, 264), (198, 247), (163, 207), (137, 182), (142, 163), (163, 163), (147, 135), (165, 127), (197, 165), (217, 205), (250, 213), (253, 180), (248, 130)], (284, 126), (306, 246), (170, 172), 5, r=18)
    s["bones"] += [sleeve("sleeveA", "foreA", (46, 244), (60, 428), 3.9, [(0, 216), (50, 214), (74, 267), (96, 292), (97, 422), (65, 438), (43, 427), (22, 387), (2, 340)]),
                   cloth("beads", "foreA", (132, 296), (130, 370), 4.3, [(103, 278), (120, 285), (122, 340), (130, 353), (143, 340), (149, 306), (166, 300), (167, 340), (147, 373), (118, 373), (98, 342)])]
    plaster(s, ([(138, 118), (200, 118), (200, 178), (138, 178)], (58, -6)), ([(100, 232), (166, 232), (166, 304), (100, 304)], (-88, 62)), ([(166, 206), (236, 206), (236, 304), (166, 304)], (-156, 90)))


EARTH = share({
    "blunt": [
        # 어깨를 뒤로 크게 돌린 뒤 바위 발을 들고, 발이 떨어지는 무게로 주먹을 내리친다
        key(7, "out", x=-40, squat=10, F=(-10, 50, -6), K=(-10, 0, 0), pelvis=-8, body=-18, curl=-14, head=8, twist=44, B=(200, .97), A=(40, .8)),
        key(3, "in", x=30, squat=10, F=(70, 60, -8), K=(0, 0, 10), pelvis=4, body=4, curl=-4, twist=16, B=(160, .97)),
        key(3, "in", hit=True, hold=4, x=100, squat=86, F=(130, 0, 0), K=(20, 0, 20), pelvis=14, body=38, curl=20, head=-10, twist=-44, B=(64, .99), A=(-60, .85), beads=30, face="shout"),
        key(4, "io", x=102, squat=94, body=42, beads=0),
        key(5, "io", x=44, squat=36, F=(60, 16, 0), K=(10, 0, 4), pelvis=4, body=12, curl=6, head=0, twist=0, B=(60, .7), A=(10, .9), face=""),
        key(5, "io", rest=True)],
    "guard": [
        # 두 팔을 얼굴 앞에 포개 바위가 된다
        key(5, "out", x=-6, squat=-6, body=-8, curl=-6, A=(-30, .9), B=(120, .9)),
        key(3, "in", hit=True, hold=3, x=-4, squat=70, F=(10, 0, 0), K=(-16, 0, 0), pelvis=6, body=22, curl=24, head=22, A=(96, .7), B=(-106, .56), twist=0, beads=16),
        key(8, "io", squat=76, body=24, curl=26, beads=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=50, A=(30, .8), B=(-20, .7)), dict(squat=4, F=(0, 26, 0), A=(-60, .95), B=(96, .95), face="shout"), dict(F=(0, 0, 0), squat=16)),
    "debuff": sag(dict(A=(20, .8), B=(100, .8)), dict(squat=80, A=(6, .97), B=(16, .95), F=(6, 0, 0), K=(-10, 0, 0)), dict(squat=88), low=8),
}, attack="blunt", cast="guard")
SET["buddhist_earth_spirit"] = ready(earth, EARTH, [("sleeveA", "A")])


# 가루다: 큰 날개가 몸보다 먼저 움직인다. 날개를 접어 떨어지고, 펴면서 불바람을 일으킨다
def garuda(s):
    face = [(218, 125), (228, 93), (258, 81), (274, 108), (296, 125), (296, 143), (282, 140), (286, 178), (255, 188), (222, 180), (226, 150)]
    anew(s, (255, 185), (255, 320), 70, face)
    low(s, 335, (255, 335), 46, z=-1, poly=[(188, 335), (312, 335), (338, 470), (322, 492), (292, 555), (222, 555), (195, 497), (173, 482), (180, 400)])
    bone(s, "skirt")["b"] = (255, 500)
    leg(s, "L", [(203, 455), (242, 455), (242, 510), (225, 540), (242, 570), (148, 570), (153, 550), (198, 535), (198, 510)], (228, 345), (224, 440), (214, 522), (194, 560), -1.5)
    leg(s, "R", [(278, 455), (314, 455), (320, 510), (320, 538), (366, 552), (366, 570), (276, 570), (295, 540), (283, 510)], (284, 345), (292, 440), (306, 522), (326, 560), -1.4)
    s["bones"] += [dict(name="wingL", role="wing", up="body", a=(206, 192), b=(20, 110), r=20, z=-2.4, cut=[[(-5, -5), (107, -5), (112, 30), (152, 78), (182, 140), (217, 178), (197, 200), (180, 215), (178, 262), (160, 300), (185, 325), (140, 302), (80, 252), (-5, 252)]]),
                   dict(name="wingR", role="wing", up="body", a=(310, 190), b=(490, 110), r=20, z=-2.4, cut=[[(515, -5), (403, -5), (383, 50), (338, 100), (318, 160), (300, 175), (332, 190), (347, 260), (354, 316), (400, 292), (440, 252), (515, 252)]]),
                   cloth("tailL", "skirt", (182, 440), (145, 505), -2, [(184, 398), (182, 440), (173, 485), (202, 520), (160, 528), (122, 490)]), cloth("tailR", "skirt", (332, 440), (370, 505), -2, [(328, 408), (337, 480), (308, 520), (345, 528), (389, 490)])]
    limb(s, "A", [(205, 183), (222, 198), (214, 245), (197, 270), (182, 310), (170, 330), (167, 357), (136, 352), (136, 325), (153, 298), (173, 260), (180, 215), (188, 190)], (204, 204), (182, 270), (152, 336), 4)
    limb(s, "B", [(303, 176), (337, 188), (354, 250), (352, 292), (308, 292), (297, 270), (280, 287), (243, 285), (243, 270), (262, 256), (290, 253), (298, 240), (296, 200)], (318, 204), (324, 276), (264, 272), 5)
    s["bones"] += [cloth("beads", "foreA", (153, 346), (155, 418), 4.3, [(136, 344), (167, 344), (170, 380), (160, 422), (146, 422), (138, 385)]),
                   sleeve("sleeveB", "foreB", (330, 288), (336, 422), 4.9, [(352, 285), (308, 292), (303, 330), (323, 400), (330, 428), (347, 402), (353, 330)])]


def flap(a, tail=0):
    """날개를 위로 a 도 든다"""
    return dict(wingL=a, wingR=-a, tailL=tail, tailR=-tail)


GARUDA = share({
    "fire": [
        # 날개를 치켜들며 솟구쳤다가 내리치는 힘으로 날아들어 불바람을 뿜는다
        key(6, "out", x=-40, squat=-50, F=(-30, 60, 20), K=(-50, 70, 30), pelvis=-6, body=-16, curl=-12, head=8, twist=-14, A=(-40, .8), B=(40, .6), **flap(34, 20)),
        key(2, "in", x=40, squat=-40, F=(20, 60, 40), K=(-10, 70, 50), pelvis=10, body=10, curl=-6, twist=0, **flap(10, -10), face="shout"),
        key(2, "out", hit=True, hold=3, x=120, squat=20, F=(140, 20, -10), K=(60, 30, 60), pelvis=18, body=34, curl=10, head=-26, twist=10, A=(-60, .95), B=(100, .97), beads=40, **flap(-44, -30)),
        key(4, "out", x=124, squat=16, body=30, beads=0, **flap(-30, -10)),
        key(5, "io", x=50, squat=-20, F=(56, 30, 0), K=(40, 30, 0), pelvis=2, body=6, curl=2, head=0, twist=0, A=(-10, .95), B=(10, .7), **flap(14, 6), face=""),
        key(5, "io", rest=True)],
    "power": [
        # 날개로 몸을 감쌌다가 활짝 펼쳐 솟는다
        key(6, "io", squat=50, body=16, curl=18, head=18, A=(40, .7), B=(-30, .6), **flap(-46, -20)),
        key(4, "out", hit=True, hold=3, squat=-50, F=(0, 40, 20), K=(0, 46, 20), body=-8, curl=-14, head=-18, A=(-70, .95), B=(100, .95), **flap(24, 24), face="shout", puff=1.04),
        key(6, "io", squat=-36, F=(0, 26, 10), K=(0, 30, 10), body=-6, **flap(6, 6)),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=44, A=(30, .7), **flap(-34, -10)), dict(squat=-10, A=(-40, .95), B=(80, .9), F=(0, 6, 0), K=(0, 6, 0), **flap(20, 16)), dict(squat=2, F=(0, 0, 0), K=(0, 0, 0), **flap(10, 8))),
    "debuff": sag(dict(**flap(14)), dict(squat=76, A=(8, .97), B=(10, .8), F=(8, 0, 0), K=(-8, 0, 0), **flap(-56, -20)), dict(squat=82, **flap(-62, -20))),
}, attack="fire", cast="power")
for keys in {id(k): k for k in GARUDA.values()}.values():  # 몸이 기울어도 두 날개는 짝을 맞춘다
    lean = {}
    for k in keys:
        lean.update({n: k[n] for n in ("body", "curl") if n in k})
        if "wingL" in k:
            g = .75 * (lean.get("body", 0) + lean.get("curl", 0))
            k["wingL"], k["wingR"] = k["wingL"] - g, k["wingR"] - g
SET["buddhist_garuda"] = ready(garuda, GARUDA, [("sleeveB", "B")])


# 아귀: 긴 팔을 늘어뜨리고 비틀거리다가 갑자기 물어뜯듯 할퀸다. 배가 무거워 늘 앞으로 쏠린다
def ghost(s):
    face = [(138, 45), (143, 13), (165, -3), (197, 2), (213, 25), (213, 60), (192, 92), (175, 95), (158, 82), (146, 62)]
    anew(s, (160, 104), (166, 320), 60, face)
    low(s, 325, (150, 325), 40, z=-1, poly=[(76, 325), (218, 325), (218, 480), (207, 548), (190, 502), (140, 555), (112, 594), (95, 562), (50, 567), (-3, 584), (-3, 558), (40, 480), (60, 400)])
    bone(s, "skirt")["b"] = (130, 575)
    leg(s, "L", [(108, 440), (127, 448), (117, 500), (87, 560), (77, 610), (74, 645), (36, 645), (38, 600), (56, 580), (60, 540), (83, 480)], (130, 340), (108, 462), (65, 592), (54, 634), -1.5, r=(14, 14, 10))
    leg(s, "R", [(160, 440), (212, 430), (206, 500), (188, 560), (188, 595), (198, 615), (167, 633), (147, 622), (156, 580)], (176, 340), (178, 450), (172, 584), (172, 622), -1.4, r=(14, 14, 10))
    art = [(80, 110), (102, 130), (92, 180), (62, 225), (44, 270), (42, 330), (44, 370), (54, 400), (47, 430), (40, 453), (8, 422), (6, 385), (18, 340), (13, 280), (13, 230), (38, 185), (58, 130)]
    limb(s, "A", art, (82, 142), (32, 246), (32, 392), 4)
    limb(s, "B", [(214, 288), (237, 320), (257, 350), (265, 400), (265, 445), (240, 443), (220, 410), (226, 370), (212, 330)], (190, 190), (216, 296), (242, 388), -1.4)
    spare(s, art, (82, 142), (32, 246), (32, 392), (106, 44), 5)


CLAW = {"armB": True, "armD": False}
GHOST = share({
    "curse": [
        # 배를 움켜쥐고 웅크렸다가 두 팔을 번갈아 휘둘러 할퀸다
        key(5, "out", x=-24, squat=50, F=(0, 0, 0), K=(-30, 0, 0), pelvis=6, body=16, curl=24, head=-6, twist=-20, A=(200, .7), B=(30, .7), hide=CLAW),
        key(2, "in", x=36, squat=40, F=(90, 26, 0), pelvis=8, body=20, curl=10, head=-20, twist=26, A=(110, .97), B=(200, .7), face="shout"),
        key(3, "in", hit=True, hold=3, x=80, squat=66, F=(116, 0, 0), K=(-6, 0, 30), pelvis=12, body=36, curl=18, head=-30, twist=-26, A=(20, .97), B=(74, .98)),
        key(4, "out", x=84, squat=72, body=39, B=(56, .96), A=(-20, .95)),
        key(5, "io", x=36, squat=40, F=(56, 16, 0), K=(-6, 0, 10), pelvis=4, body=14, curl=10, head=6, twist=0, A=(0, .9), B=(10, .9), face=""),
        key(5, "io", rest=True, hide={})],
    "hex": [
        # 목을 길게 빼고 두 손을 뻗어 더듬으며 숨을 들이켠다
        key(6, "io", x=-14, squat=30, body=-10, curl=-6, head=-24, twist=14, A=(-30, .8), B=(-10, .8), hide=CLAW),
        key(3, "out", hit=True, hold=4, x=40, squat=50, F=(70, 0, 0), K=(-20, 0, 20), pelvis=8, body=30, curl=8, head=-24, twist=0, A=(82, .97), B=(96, .97), face="shout"),
        key(5, "io", x=30, squat=46, body=20, curl=16, head=-10, A=(74, .6), B=(84, .6)),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(squat=50, A=(30, .8), B=(10, .8), hide=CLAW), dict(squat=4, A=(-90, .9), B=(110, .9), head=-30, face="shout")),
    "debuff": sag(dict(A=(20, .8), B=(30, .8), hide=CLAW), dict(squat=90, body=34, curl=30, A=(40, .7), B=(-10, .7), F=(10, 0, 0), K=(-10, 0, 0)), dict(squat=96)),
}, attack="curse", cast="hex")
for n in ("buff", "debuff"):
    GHOST[n][-1]["hide"] = {}
# 뻗은 팔을 다 내린 뒤에 처음 그림의 가려진 팔로 갈아 끼운다
GHOST["buff"][-1:] = [key(4, "io", squat=10, F=(0, 0, 0), K=(0, 0, 0), body=2, curl=2, head=0, twist=0, puff=1, A=(6, .95), B=(24, .92), face=""), key(2, "io", rest=True, hide={})]
SET["buddhist_hungry_ghost"] = ready(ghost, GHOST)


# 업보귀: 온몸에 사슬을 감은 덩치. 늘어진 사슬을 채찍처럼 쓰고, 움직일 때마다 사슬 고리가 늦게 따라 흔들린다
def karmic(s):
    face = [(93, 62), (87, 45), (103, 30), (116, 2), (132, 2), (147, 30), (166, 50), (163, 112), (150, 120), (128, 124), (108, 120), (94, 102)]
    anew(s, (128, 126), (126, 300), 74, face)
    low(s, 320, (126, 320), 50, z=-.6, poly=[(43, 320), (212, 320), (214, 390), (238, 400), (228, 428), (167, 442), (167, 470), (140, 510), (113, 485), (113, 442), (33, 442), (15, 427), (15, 383), (43, 370)])
    bone(s, "skirt").update(b=(126, 505), mend=[[(74, 318), (106, 318), (106, 414), (74, 414)]])
    leg(s, "L", [(38, 436), (117, 436), (114, 480), (90, 540), (82, 600), (62, 622), (40, 645), (7, 645), (7, 608), (33, 580), (38, 500), (30, 460)], (88, 335), (72, 455), (58, 584), (28, 630), -1.6, r=(22, 18, 13))
    leg(s, "R", [(148, 436), (217, 428), (220, 480), (202, 492), (202, 560), (247, 593), (251, 617), (200, 628), (148, 614), (148, 560), (141, 500), (158, 480)], (168, 335), (182, 455), (176, 584), (226, 614), -1.5, r=(22, 18, 13))
    limb(s, "A", [(48, 128), (64, 145), (72, 170), (67, 213), (90, 233), (115, 236), (148, 262), (147, 287), (120, 282), (95, 272), (60, 264), (23, 237), (16, 200), (23, 163)], (48, 172), (40, 240), (132, 266), 4, r=16)
    limb(s, "B", [(188, 128), (205, 138), (220, 175), (238, 205), (237, 230), (215, 242), (185, 227), (170, 212), (145, 207), (131, 185), (138, 163), (158, 163), (170, 188), (196, 198), (193, 165)], (208, 166), (226, 228), (152, 186), 5, r=16)
    s["bones"] += [cloth("chain", "foreA", (92, 244), (90, 402), 4.3, [(80, 232), (102, 232), (100, 412), (78, 412)]),
                   cloth("loopA", "foreA", (34, 238), (4, 246), 3.8, [(-3, 215), (25, 208), (20, 240), (42, 264), (35, 274), (-3, 272)]), cloth("loopB", "foreB", (228, 226), (250, 236), 4.8, [(237, 203), (255, 213), (255, 252), (235, 264), (213, 246), (236, 232)]),
                   cloth("loopL", "body", (76, 116), (28, 102), -1.6, [(20, 88), (60, 88), (80, 112), (60, 127), (45, 132), (22, 117)]), cloth("loopR", "body", (190, 130), (224, 118), -1.6, [(176, 118), (200, 100), (231, 113), (228, 152), (205, 162), (198, 137)])]


def rattle(a):
    """몸에 감긴 고리들이 함께 튄다"""
    return dict(loopA=a, loopB=-a, loopL=a, loopR=-a)


KARMIC = share({
    "curse": [
        # 사슬 감은 팔을 머리 위로 돌려 채찍처럼 내리친다. 배가 먼저 나가고 팔이 늦게 온다
        key(7, "out", x=-34, squat=40, F=(10, 0, 0), K=(-40, 0, 0), pelvis=-2, body=-14, curl=-10, head=8, twist=-40, A=(214, .95), chain_=60, B=(60, .6), **rattle(-24)),
        key(2, "in", x=40, squat=30, F=(100, 34, -8), K=(-30, 0, 16), pelvis=10, body=6, curl=-4, twist=-4, A=(166, .97), chain_=70, **rattle(20)),
        key(3, "in", hit=True, hold=3, x=90, squat=74, F=(140, 0, 0), K=(-10, 0, 40), pelvis=12, body=34, curl=18, head=-10, twist=40, A=(76, .99), chain_=-80, B=(-60, .8), **rattle(44), face="shout"),
        key(4, "out", x=94, squat=82, body=38, A=(66, .97), chain_=-30, **rattle(-10)),
        key(5, "io", x=40, squat=40, F=(60, 18, 0), K=(-6, 0, 10), pelvis=2, body=10, curl=6, head=0, twist=0, A=(30, .9), chain_=10, B=(20, .7), **rattle(6), face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 두 주먹에 사슬을 감아 양쪽으로 힘껏 당긴다
        key(6, "io", squat=60, body=18, curl=20, head=18, A=(80, .56), B=(-70, .56), **rattle(-20)),
        key(3, "out", hit=True, hold=4, squat=20, F=(20, 0, 0), K=(-20, 0, 0), body=-10, curl=-14, head=-14, A=(-80, .97), B=(84, .97), chain_=50, **rattle(50), face="shout", puff=1.05),
        key(5, "io", squat=28, body=-6, chain_=10, **rattle(10)),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=60, A=(60, .6), B=(-50, .6), **rattle(-20)), dict(squat=6, A=(-120, .9), B=(120, .9), chain_=40, **rattle(40), face="shout"), rattle(10)),
    "debuff": sag(dict(A=(20, .8), B=(40, .7), **rattle(30)), dict(squat=86, body=30, A=(20, .97), chain_=0, B=(10, .97), F=(10, 0, 0), K=(-10, 0, 0), **rattle(-20)), dict(squat=92, **rattle(-26)), low=8),
}, attack="curse", cast="hex")
SET["buddhist_karmic_fiend"] = ready(karmic, KARMIC, [("chain", "A")])


# 연꽃 정령: 연꽃 위에서 버들처럼 휜다. 종은 나긋하게, 꽃봉오리는 창처럼 쓴다
def lotus(s):
    face = [(62, 35), (83, 12), (117, -5), (147, 5), (168, 35), (157, 65), (152, 106), (130, 112), (117, 116), (100, 112), (84, 106), (76, 70)]
    anew(s, (117, 118), (117, 275), 54, face)
    low(s, 290, (117, 290), 36, z=-1, mend=[[(92, 262), (134, 262), (134, 312), (92, 312)]], poly=[(74, 290), (187, 290), (182, 350), (180, 470), (197, 548), (240, 552), (240, 645), (-5, 645), (-5, 552), (28, 548), (54, 500), (80, 470)])
    limb(s, "A", [(43, 143), (70, 150), (74, 200), (70, 221), (95, 223), (117, 238), (130, 262), (110, 270), (92, 253), (70, 247), (45, 217), (18, 227), (28, 185)], (60, 160), (54, 230), (114, 256), 4)
    limb(s, "B", [(166, 128), (184, 146), (196, 180), (198, 205), (202, 235), (190, 250), (172, 240), (152, 217), (140, 197), (135, 165), (143, 131), (157, 137), (165, 150), (161, 178), (166, 200), (171, 195), (168, 165)], (180, 152), (188, 236), (152, 170), 5)
    s["bones"] += [tool("bell", "T", "A", (113, 264), (112, 308), 4.3, [(110, 265), (119, 267), (132, 295), (130, 306), (112, 311), (95, 303), (101, 275)], size=1.35),
                   sleeve("sleeveA", "foreA", (48, 238), (40, 492), 3.9, [(16, 217), (45, 214), (72, 247), (84, 260), (82, 320), (80, 472), (64, 477), (64, 509), (15, 492), (2, 450), (18, 380), (13, 300)]),
                   tool("bud", "U", "B", (150, 172), (170, 94), 4.9, [(153, 100), (170, 89), (185, 110), (182, 121), (168, 129), (158, 146), (151, 144), (153, 125)], [(134, 194), (142, 196), (139, 214), (128, 212)], clone=[([(154, 124), (164, 126), (158, 145), (151, 143)], (-5, 17)), ([(154, 124), (164, 126), (158, 145), (151, 143)], (-11, 36)), ([(154, 124), (164, 126), (158, 145), (151, 143)], (-17, 54))], size=1.2)]


LOTUS = share({
    "holy_strike": [
        # 허리를 뒤로 젖혀 버들처럼 휘었다가 꽃봉오리로 콕 찌른다
        key(6, "out", **ride(-40, 12, 0), pelvis=-10, body=-22, curl=-14, head=10, twist=30, B=(214, .8), U=230, A=(30, .7), T=-20),
        key(2, "in", **ride(40, 20, 0), pelvis=6, body=8, curl=-6, twist=6, B=(140, .5), U=110),
        key(2, "out", hit=True, hold=3, **ride(100, 0, 30), pelvis=12, body=30, curl=12, head=-16, twist=-34, B=(92, .99), U=92, A=(-70, .95), T=-40, face="shout"),
        key(4, "io", **ride(102, 0, 34), body=33, U=84),
        key(5, "io", **ride(40, 12, 4), pelvis=2, body=6, curl=2, head=0, twist=0, B=(120, .6), U=160, A=(0, .8), T=0, face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 종을 좌우로 흔들며 허리를 반대로 튼다: 딸랑, 딸랑, 그리고 내민다
        key(4, "io", **ride(-14, 6), body=-10, curl=8, head=10, A=(-30, .8), T=-40, twist=-20),
        key(4, "io", **ride(10, 6), body=8, curl=-8, head=-10, A=(40, .8), T=40, twist=20),
        key(3, "out", hit=True, hold=3, **ride(40, 0, 20), pelvis=7, body=20, curl=8, head=-10, twist=34, A=(80, .98), T=20, B=(150, .7), U=200),
        key(2, "io", T=-20), key(3, "io", T=14, body=18),
        key(5, "io", rest=True)],
    "cast": [
        # 봉오리를 코끝에 대었다가 하늘로 올리면 온몸이 피어난다
        key(6, "io", **ride(0, 0, 24), body=12, curl=18, head=20, B=(170, .4), U=190, A=(40, .6)),
        key(4, "out", hit=True, hold=2, **ride(0, 30), pelvis=-3, body=-10, curl=-14, head=-16, B=(150, .98), U=170, A=(-70, .95), T=-20, puff=1.04),
        key(6, "io", **ride(0, 24), body=-7, U=186, T=10),
        key(5, "io", rest=True)],
    "buff": swell(dict(**ride(0, 0, 26), A=(40, .6), B=(180, .4)), dict(**ride(0, 24), A=(-40, .9), T=-10, B=(160, .7), U=180), ride(0, 20)),
    "debuff": sag(dict(**ride(-10, 0), A=(10, .8)), dict(**ride(-6, 0, 40), pelvis=10, body=34, curl=30, head=36, A=(10, .95), T=10, B=(20, .9), U=20), dict(**ride(-6, 0, 46), U=6)),
}, attack="holy_strike")
SET["buddhist_lotus_spirit"] = ready(lotus, LOTUS, [("sleeveA", "A")])


# 새끼 용: 알 껍데기를 벗지 못했다. 알째 통통 튀어 와서 문다
def spawn(s):
    face = [(148, 90), (153, 73), (175, 49), (197, 73), (208, 95), (201, 132), (175, 146), (150, 132), (143, 105)]
    anew(s, (174, 148), (172, 262), 54, face)
    low(s, 275, (172, 275), 34, z=-1, poly=[(128, 275), (220, 275), (222, 380), (205, 402), (178, 440), (165, 470), (260, 470), (260, 545), (95, 545), (92, 450), (110, 400)])
    bone(s, "skirt")["b"] = (150, 520)
    egg = [(58, 500), (72, 460), (90, 495), (105, 505), (118, 540), (150, 515), (178, 532), (218, 541), (235, 502), (262, 498), (264, 470), (180, 480), (180, 455), (245, 446), (275, 452), (297, 500), (297, 645), (48, 645)]
    s["bones"] += [dict(name="egg", role="skirt", a=(172, 450), b=(172, 451), r=4, z=-.5, reach=.1, cut=[egg], hold=[((100, 585), (250, 585), 10)], keep=[outside(egg)]),
                   dict(name="loop", role="tail", up="skirt", a=(222, 398), b=(306, 330), r=4, z=-1.6, cut=[[(238, 305), (335, 298), (335, 428), (205, 424), (205, 402), (260, 402), (292, 370), (290, 342), (250, 347)]]),
                   dict(name="tip", role="tail", up="skirt", a=(80, 390), b=(4, 402), r=4, z=-1.6, cut=[[(-5, 393), (68, 383), (78, 398), (50, 427), (-5, 423)]]),
                   cloth("capeL", "body", (126, 226), (80, 408), -1.3, [(113, 235), (137, 213), (127, 280), (127, 360), (95, 392), (83, 418), (67, 385), (98, 320)]), cloth("capeR", "body", (226, 232), (252, 418), -1.3, [(210, 235), (237, 235), (242, 320), (265, 400), (253, 428), (233, 402), (210, 387), (216, 300)])]
    halo(s, (174, 160), (174, 120), (174, 0), [(72, 18), (170, -5), (274, 18), (278, 127), (207, 147), (172, 142), (143, 150), (72, 127)], keep=[face], mend=[face], big=1.16)
    limb(s, "A", [(113, 158), (137, 173), (134, 215), (117, 237), (102, 257), (80, 287), (58, 294), (48, 275), (58, 260), (85, 243), (106, 205)], (124, 182), (112, 226), (66, 272), 4)
    limb(s, "B", [(213, 148), (234, 158), (242, 190), (250, 225), (247, 242), (225, 234), (212, 220), (193, 214), (183, 190), (198, 163), (212, 183), (222, 203), (224, 198), (216, 180)], (226, 174), (240, 232), (198, 194), 5)
    s["bones"].append(tool("bell", "T", "A", (66, 272), (84, 316), 4.3, [(43, 243), (60, 243), (68, 258), (62, 268), (48, 263)], [(60, 285), (75, 281), (99, 300), (98, 314), (70, 320), (64, 300)], size=1.25))


SPAWN = share({
    "bite_attack": [
        # 알을 뒤로 기우뚱 굴렸다가 통 튀어 올라 온몸을 뻗어 문다
        key(5, "out", **ride(-34, 0, 40), pelvis=-6, body=-16, curl=-14, head=8, B=(40, .6), A=(20, .7), T=-20, O=168, loop=-5, capeL=-14, capeR=-14),
        key(3, "out", **ride(30, 50, 0), pelvis=4, body=6, curl=-6, head=-6, A=(-60, .9), B=(100, .9), hide=FLARE, Q=176, loop=6, capeL=20, capeR=20, face="shout"),
        key(2, "in", hit=True, hold=3, **ride(96, 0, 10), pelvis=26, body=44, curl=20, head=-30, A=(-90, .97), T=-60, B=(120, .9), Q=150, loop=8, capeL=44, capeR=40),
        key(4, "io", **ride(100, 0, 16), body=40, Q=160, loop=0, capeL=10, capeR=10),
        key(5, "io", **ride(40, 24, 4), pelvis=4, body=8, curl=2, head=0, A=(-20, .9), T=0, B=(150, .5), hide={}, O=174, face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 방울을 머리 옆에서 짤랑이며 후드를 폈다 접었다 한다
        key(4, "io", **ride(-6, 0, 10), body=-6, head=12, A=(-120, .8), T=-70, O=172),
        key(3, "io", **ride(6, 6, 0), body=4, head=-10, A=(-100, .9), T=-20, O=186),
        key(2, "out", hit=True, hold=4, **ride(20, 14, 0), pelvis=5, body=14, curl=6, head=-8, twist=30, A=(96, .98), T=40, hide=FLARE, Q=190, B=(170, .6), capeL=20, capeR=20),
        key(4, "io", T=-10, body=10, capeL=0, capeR=0),
        key(5, "io", rest=True, hide={})],
    "buff": swell(dict(**ride(0, 0, 36), A=(40, .6), B=(190, .4)), dict(**ride(0, 40), A=(-110, .9), T=-60, B=(130, .9), hide=FLARE, Q=184), ride(0, 0)),
    "debuff": sag(dict(**ride(-10, 0), A=(-20, .8)), dict(**ride(-4, 0, 60), pelvis=8, body=30, A=(0, .95), T=0, B=(10, .9), O=160, loop=-6), dict(**ride(-4, 0, 68), O=154)),
}, attack="bite_attack", cast="hex")
SPAWN["buff"][-1]["hide"] = {}
SET["buddhist_naga_spawn"] = ready(spawn, SPAWN)


# 필사차: 뼈 날개의 흡혈귀. 날개로 몸을 가리고 다가와 손톱으로 긁어 혼을 뜯어낸다
def pish(s):
    face = [(214, 165), (215, 130), (235, 115), (262, 115), (280, 140), (283, 170), (272, 202), (250, 213), (230, 203)]
    anew(s, (248, 212), (225, 360), 66, face)
    low(s, 375, (225, 375), 46, z=-1, poly=[(128, 375), (272, 375), (287, 480), (302, 520), (313, 645), (240, 645), (188, 612), (170, 582), (93, 563), (107, 510), (128, 430)])
    s["bones"] += [dict(name="wingL", role="wing", up="body", a=(196, 186), b=(30, 260), r=18, z=-2.4, cut=[[(-5, 500), (-5, 200), (40, 95), (130, 15), (180, -5), (218, 5), (178, 40), (171, 100), (203, 170), (175, 186), (140, 200), (125, 240), (92, 270), (92, 330), (102, 445), (75, 495)]]),
                   dict(name="wingR", role="wing", up="body", a=(282, 192), b=(390, 260), r=18, z=-2.4, cut=[[(242, 3), (290, 7), (332, 58), (372, 88), (423, 250), (420, 300), (388, 435), (370, 445), (368, 385), (330, 362), (308, 340), (300, 300), (290, 270), (272, 212), (283, 180), (293, 110), (280, 55), (246, 20)]])]
    limb(s, "A", [(143, 193), (167, 198), (172, 240), (162, 274), (187, 283), (217, 308), (235, 350), (238, 382), (215, 363), (200, 389), (178, 340), (163, 302), (140, 300), (110, 292), (82, 282), (93, 240), (125, 223)], (152, 216), (106, 274), (186, 308), 4)
    limb(s, "B", [(268, 248), (292, 268), (310, 330), (327, 350), (342, 385), (368, 430), (368, 499), (345, 493), (312, 493), (316, 452), (303, 458), (295, 440), (303, 400), (296, 370), (283, 352), (260, 332), (253, 290)], (268, 246), (296, 338), (326, 392), 5)
    plaster(s, ([(168, 278), (242, 278), (242, 384), (168, 384)], (-10, 104)))
    s["bones"].append(sleeve("sleeveA", "foreA", (108, 290), (110, 432), 3.9, [(82, 281), (110, 292), (132, 301), (132, 340), (116, 444), (103, 400), (88, 360)]))


def spread(a, lean=0):
    """뼈 날개를 위로 a 도. lean 은 몸이 기운 만큼 되돌리는 값"""
    return dict(wingL=a - lean, wingR=-a - lean)


PISH = share({
    "curse": [
        # 날개를 접어 몸을 감추고 가라앉았다가, 날개를 펴며 튀어나와 손톱을 내리긋는다
        key(6, "out", **ride(-40, 0, 40), pelvis=2, body=14, curl=20, head=14, twist=24, B=(206, .8), A=(60, .6), **spread(-40, 24)),
        key(2, "in", **ride(40, 50), pelvis=4, body=4, curl=-6, head=-6, twist=6, B=(170, .97), A=(-30, .8), **spread(26), face="shout"),
        key(3, "in", hit=True, hold=3, **ride(110, 10, 10), pelvis=16, body=38, curl=16, head=-20, twist=-34, B=(66, .99), A=(-80, .95), **spread(16, 34)),
        key(4, "out", **ride(114, 4, 16), body=42, B=(50, .97), **spread(0, 36)),
        key(5, "io", **ride(44, 24), pelvis=2, body=6, curl=2, head=0, twist=0, B=(30, .8), A=(20, .8), **spread(10), face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 두 손을 모아 떨다가 긴 손가락을 펴 혼을 끌어당긴다
        key(6, "io", **ride(-10, 10), body=-6, curl=10, head=16, A=(110, .7), B=(120, .5), **spread(14)),
        key(3, "out", hit=True, hold=3, **ride(40, 20), pelvis=8, body=24, curl=8, head=-16, A=(74, .98), B=(98, .98), **spread(-16, 22), face="shout"),
        key(6, "io", **ride(10, 26), body=-4, curl=-4, head=-8, A=(60, .6), B=(70, .5), **spread(20)),
        key(5, "io", rest=True)],
    "buff": swell(dict(**ride(0, 0, 36), A=(60, .6), B=(40, .6), **spread(-30, 20)), dict(**ride(0, 40), A=(-70, .95), B=(100, .95), **spread(24, -14), face="shout"), dict(**ride(0, 34), **spread(10, -10))),
    "debuff": sag(dict(**ride(-14, 0), A=(20, .8), B=(60, .8), **spread(10, -10)), dict(**ride(-8, 0, 50), A=(20, .9), B=(10, .9), **spread(-34, 36)), dict(**ride(-8, 0, 56), **spread(-40, 38))),
}, attack="curse", cast="hex")
SET["buddhist_pishacha"] = ready(pish, PISH, [("sleeveA", "A")])


# 나찰: 날개 달린 창잡이. 공중에서 무릎을 접었다 떨어지며 두 손으로 창을 꽂는다
def raksh(s):
    face = [(118, 120), (163, 82), (210, 75), (262, 98), (283, 130), (298, 170), (292, 203), (257, 192), (250, 217), (215, 228), (188, 217), (178, 192), (125, 187), (128, 150)]
    anew(s, (214, 220), (200, 345), 66, face)
    low(s, 355, (200, 355), 44, z=-1, poly=[(98, 355), (257, 355), (287, 440), (295, 520), (242, 562), (232, 594), (188, 598), (188, 552), (163, 563), (158, 500), (123, 470), (130, 390)])
    bone(s, "skirt")["b"] = (210, 592)
    leg(s, "L", [(72, 365), (100, 348), (132, 370), (132, 400), (127, 450), (137, 503), (148, 530), (120, 563), (75, 571), (59, 556), (103, 520), (103, 480), (73, 420), (62, 385)], (136, 368), (82, 384), (122, 510), (80, 558), -1.5, bend=-1)
    leg(s, "R", [(238, 485), (292, 485), (295, 600), (291, 645), (256, 645), (238, 570)], (236, 368), (262, 485), (272, 596), (274, 636), -1.4)
    s["bones"] += [dict(name="wingL", role="wing", up="body", a=(152, 184), b=(30, 330), r=18, z=-2.4, hold=[((140, 50), (185, 16), 5)], mend=[[(112, 58), (166, 40), (165, 100), (170, 184), (140, 206), (112, 190), (106, 120)]], cut=[[(58, 170), (73, 130), (98, 70), (150, 12), (218, 0), (188, 30), (168, 60), (163, 85), (125, 115), (125, 180), (105, 190), (100, 230), (80, 260), (80, 300), (77, 370), (62, 370), (78, 485), (38, 440), (7, 340), (2, 290), (28, 190)]]),
                   dict(name="wingR", role="wing", up="body", a=(288, 202), b=(390, 270), r=18, z=-2.4, cut=[[(246, 3), (290, 7), (332, 58), (378, 108), (413, 240), (413, 290), (370, 425), (376, 325), (360, 374), (325, 334), (300, 232), (285, 217), (290, 190), (300, 110), (285, 60)]])]
    limb(s, "A", [(103, 195), (120, 183), (142, 200), (142, 215), (127, 235), (124, 258), (135, 233), (163, 228), (152, 282), (110, 302), (78, 297), (78, 260), (93, 235), (103, 220)], (152, 238), (98, 284), (124, 206), 4)
    limb(s, "B", [(248, 203), (292, 208), (307, 250), (325, 300), (312, 330), (297, 350), (292, 387), (265, 405), (233, 397), (236, 373), (260, 358), (273, 345), (278, 310), (268, 280), (260, 245)], (274, 226), (306, 302), (262, 382), 5)
    grip = [(200, 305), (212, 297), (236, 330), (223, 339)]
    s["bones"] += [cloth("rag", "foreA", (112, 292), (94, 342), 3.8, [(80, 296), (120, 296), (146, 245), (148, 300), (105, 338), (90, 346), (76, 310)]),
                   tool("spear", "T", "B", (262, 382), (409, 598), 4.8, [(29, -2), (26, 32), (39, 56), (37, 72), (43, 74), (55, 89), (67, 95), (73, 106), (75, 84), (65, 70), (54, 51), (70, 56), (85, 78), (93, 100), (108, 114), (125, 141), (104, 129), (87, 131), (97, 147), (109, 162), (121, 186), (108, 195), (92, 177), (82, 159), (72, 149), (71, 168), (77, 180), (66, 212), (61, 185), (44, 152), (18, 122), (0, 95), (-3, 65), (9, 28)],
                        [(138, 215), (150, 208), (167, 250), (252, 365), (241, 380), (155, 257), (136, 228)], [(264, 410), (280, 400), (320, 453), (339, 468), (343, 443), (353, 479), (395, 498), (360, 510), (374, 529), (390, 535), (418, 606), (405, 603), (370, 572), (353, 552), (336, 523), (326, 558), (316, 511), (282, 490), (314, 479), (303, 460)],
                        clone=[(grip, (22, 32)), (grip, (45, 66)), (grip, (58, 85)), (grip, (-60, -88)), (grip, (-82, -120))], second=-.4)]


RAKSH = share({
    "blunt": [
        # 날개를 쳐 솟아올라 무릎을 접고, 창을 거꾸로 세워 온몸으로 떨어진다
        key(6, "out", x=-40, squat=-60, F=(-20, 60, 10), K=(-40, 80, 20), pelvis=-6, body=-14, curl=-12, head=8, twist=20, B=(150, .6), T=60, both=-.36, **spread(24, -18)),
        key(2, "in", x=50, squat=-60, F=(60, 70, 20), K=(30, 90, 30), pelvis=8, body=8, curl=0, twist=4, B=(120, .6), T=56, both=-.36, **spread(10, 4), face="shout"),
        key(2, "in", hit=True, hold=3, x=120, squat=20, F=(140, 0, 0), K=(80, 20, 10), pelvis=14, body=32, curl=14, head=-12, twist=-26, B=(76, .97), T=60, both=-.45, rag=30, **spread(-36, 32)),
        key(4, "out", x=124, squat=30, body=36, B=(70, .95), T=56, both=-.45, rag=0, **spread(-20, 34)),
        key(5, "io", x=50, squat=-10, F=(60, 30, 0), K=(40, 40, 0), pelvis=2, body=8, curl=4, head=0, twist=0, B=(40, .7), T=50, both=-.5, face="", **spread(14, 6)),
        key(5, "io", rest=True)],
    "power": [
        # 창을 한 손으로 치켜들고 날개를 활짝 편다
        key(6, "io", squat=40, body=16, curl=16, head=16, B=(40, .6), T=90, A=(40, .6), **spread(-30, 20)),
        key(4, "out", hit=True, hold=3, squat=-50, F=(0, 36, 10), K=(0, 50, 10), body=-8, curl=-14, head=-14, B=(140, .97), T=150, A=(-70, .95), **spread(24, -16), face="shout"),
        key(6, "io", squat=-40, F=(0, 26, 10), K=(0, 40, 10), body=-6, T=140, **spread(8, -12)),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=40, B=(20, .7), T=60, A=(40, .7), **spread(-24, 18)), dict(squat=-24, F=(0, 20, 0), K=(0, 26, 0), B=(90, .9), T=170, A=(-50, .95), **spread(22, -14), face="shout"), spread(10, -10)),
    "debuff": sag(dict(B=(50, .8), T=30, A=(40, .7), **spread(10, -10)), dict(squat=70, B=(40, .8), T=10, A=(10, .9), F=(6, 0, 0), K=(-10, 0, 0), **spread(-30, 34)), dict(squat=76, **spread(-36, 36))),
}, attack="blunt", cast="power")
SET["buddhist_rakshasa"] = ready(raksh, RAKSH)


# 하늘 짐승: 갈기 센 사자. 뒷발로 일어서 앞발 둘로 내리누른다. 이 그림에서는 F 가 뒷발, K 가 옷자락 속 앞쪽 발이다
def beast(s):
    face = [(55, 60), (113, 12), (200, -5), (272, 18), (293, 100), (313, 170), (312, 228), (272, 252), (205, 218), (150, 192), (103, 182), (88, 140), (52, 92)]
    anew(s, (232, 232), (195, 430), 66, face)
    low(s, 440, (200, 440), 46, z=-1, poly=[(125, 440), (268, 440), (283, 440), (355, 440), (355, 645), (-5, 645), (5, 620), (80, 588), (108, 500)])
    bone(s, "skirt").update(b=(210, 606), leg="K")
    leg(s, "L", [(100, 385), (135, 430), (113, 490), (78, 530), (64, 590), (75, 617), (28, 621), (25, 598), (38, 540), (48, 430), (72, 385)], (112, 395), (78, 482), (48, 590), (56, 616), -1.4, bend=-1)
    s["bones"] += [dict(name="brush", role="tail", up="body", a=(56, 418), b=(44, 235), r=4, z=-2, cut=[[(-5, 145), (22, 198), (62, 228), (113, 258), (113, 312), (50, 334), (22, 370), (22, 400), (55, 412), (48, 434), (0, 405), (-5, 350), (60, 310), (80, 290), (12, 292), (-5, 230)]]),
                   cloth("ribbon", "body", (142, 212), (34, 140), -1.7, [(12, 150), (43, 107), (95, 107), (62, 150), (62, 180), (95, 193), (148, 203), (125, 228), (60, 208), (17, 182)])]
    limb(s, "A", [(138, 223), (177, 223), (207, 278), (217, 308), (252, 333), (278, 370), (287, 412), (262, 429), (233, 412), (220, 362), (200, 347), (165, 332), (138, 312), (136, 260)], (166, 262), (176, 320), (260, 394), 4, r=16)
    limb(s, "B", [(288, 298), (327, 303), (340, 330), (351, 380), (348, 420), (325, 456), (298, 442), (296, 413), (313, 395), (300, 370), (288, 340)], (296, 290), (324, 340), (322, 424), 3.5)


BEAST = share({
    "holy_strike": [
        # 뒷발로 일어서 앞발을 머리 위로 들었다가 온몸으로 덮쳐 누른다
        key(6, "out", x=-40, squat=-10, F=(-10, 0, 0), K=(-20, 30, 0), pelvis=-10, body=-20, curl=-10, head=8, A=(212, .95), B=(160, .95), brush=-20, ribbon=-20),
        key(2, "in", x=40, squat=-20, F=(10, 20, 30), K=(60, 50, 0), pelvis=4, body=6, curl=0, head=-6, A=(140, .98), B=(130, .98), brush=20, ribbon=24, face="shout"),
        key(3, "in", hit=True, hold=3, x=130, squat=40, F=(60, 0, 30), K=(116, 0, 0), pelvis=20, body=36, curl=14, head=-16, A=(74, .98), B=(60, .98), brush=40, ribbon=40),
        key(4, "io", x=134, squat=48, body=40, A=(64, .96), B=(50, .96), brush=10, ribbon=6),
        key(5, "io", x=50, squat=10, F=(30, 0, 0), K=(50, 20, 0), pelvis=4, body=8, curl=2, head=0, A=(60, .8), B=(40, .9), brush=-6, face=""),
        key(5, "io", rest=True)],
    "power": [
        # 숨을 들이켜 갈기를 부풀렸다가 하늘로 포효한다
        key(6, "io", squat=30, body=10, curl=14, head=18, A=(40, .8), B=(10, .8), brush=20, ribbon=10),
        key(4, "out", hit=True, hold=4, squat=-10, K=(0, 14, 0), pelvis=-4, body=-12, curl=-12, head=-26, A=(110, .9), B=(96, .9), brush=-30, ribbon=-24, face="shout", puff=1.05),
        key(5, "io", squat=-4, body=-8, head=-20, brush=-10, ribbon=-6),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=34, A=(40, .8), B=(10, .8), brush=20), dict(squat=-6, K=(0, 10, 0), body=-10, head=-18, A=(90, .95), B=(76, .95), brush=-24, ribbon=-20, face="shout"), dict(brush=-10, ribbon=-8)),
    "debuff": sag(dict(A=(60, .9), B=(40, .9), brush=-10), dict(squat=60, body=24, curl=20, head=26, A=(20, .95), B=(0, .95), F=(0, 0, 0), K=(0, 0, 0), brush=50, ribbon=30), dict(squat=66, brush=56)),
}, attack="holy_strike", cast="power")
SET["buddhist_sky_beast"] = ready(beast, BEAST)


# 증장천왕: 긴 칼을 손바닥에 얹고 재듯 바라본다. 쓸 때는 한 호흡에 크게 벤다. 왼발 아래에는 늘 잡귀를 밟고 있다
def virud(s):
    face = [(137, 95), (147, 58), (175, 35), (203, 58), (218, 95), (215, 130), (201, 157), (175, 173), (149, 157), (135, 130)]
    anew(s, (175, 172), (175, 330), 66, face)
    low(s, 345, (175, 345), 46, z=-1, poly=[(58, 345), (292, 345), (295, 480), (328, 520), (323, 553), (200, 548), (140, 575), (128, 548), (17, 554), (12, 520), (52, 480)])
    bone(s, "skirt")["b"] = (175, 555)
    leg(s, "L", [(93, 470), (147, 470), (142, 540), (124, 580), (125, 601), (60, 618), (47, 602), (88, 570), (86, 510)], (145, 350), (118, 470), (106, 577), (74, 608), -1.6)
    leg(s, "R", [(203, 470), (257, 470), (261, 530), (247, 568), (283, 603), (281, 625), (225, 615), (208, 580), (203, 530)], (206, 350), (230, 470), (232, 577), (266, 614), -1.5)
    imp = [(30, 618), (42, 598), (62, 616), (124, 600), (134, 640), (134, 645), (28, 645)]
    s["bones"] += [dict(name="imp", role="skirt", leg="K", a=(80, 598), b=(80, 599), r=4, z=-1.7, reach=.1, cut=[imp], hold=[((60, 628), (118, 624), 6)], keep=[outside(imp)]),
                   cloth("tailL", "skirt", (86, 552), (18, 596), -1.8, [(92, 545), (92, 575), (40, 590), (8, 604), (5, 590), (40, 565)]), cloth("tailR", "skirt", (262, 548), (336, 586), -1.8, [(255, 545), (290, 550), (352, 585), (330, 595), (270, 585)])]
    halo(s, (175, 175), (175, 102), (175, 0), circle(175, 102, 103, -36, 216), keep=[face], mend=[face, circle(175, 102, 92)])
    limb(s, "A", [(70, 132), (85, 142), (110, 148), (111, 165), (102, 195), (107, 213), (122, 197), (128, 230), (102, 272), (78, 288), (60, 262), (57, 225), (78, 200), (75, 170)], (114, 198), (80, 266), (92, 164), 4)
    limb(s, "B", [(216, 158), (257, 163), (277, 208), (304, 238), (275, 247), (288, 262), (272, 287), (245, 307), (225, 321), (198, 313), (190, 285), (225, 278), (238, 262), (226, 230), (218, 195)], (238, 184), (260, 268), (214, 300), 5)
    grip = [(222, 312), (232, 318), (228, 332), (218, 324)]
    s["bones"] += [cloth("scarfL", "body", (118, 134), (54, 190), -1.7, [(42, 105), (95, 108), (138, 132), (135, 148), (105, 146), (72, 128), (60, 165), (80, 200), (62, 214), (40, 160)]),
                   cloth("scarfR", "body", (220, 138), (292, 200), -1.7, [(213, 130), (258, 113), (302, 150), (302, 198), (272, 240), (253, 236), (284, 190), (268, 152), (225, 160)]),
                   cloth("flapA", "foreA", (74, 274), (18, 196), 3.8, [(-3, 190), (30, 179), (57, 200), (60, 240), (65, 268), (92, 287), (70, 298), (28, 288), (12, 250), (28, 222)]),
                   cloth("flapB", "foreB", (276, 268), (336, 200), 4.8, [(275, 247), (303, 240), (307, 200), (347, 182), (352, 250), (322, 293), (285, 295), (270, 287), (288, 262)]),
                   tool("sword", "T", "B", (214, 300), (34, 64), 4.9, [(31, 61), (48, 67), (59, 75), (102, 135), (114, 156), (152, 203), (189, 257), (201, 261), (208, 272), (198, 292), (179, 292), (170, 278), (171, 262), (164, 254), (129, 204), (101, 168), (73, 138), (42, 91)], [(210, 312), (225, 310), (242, 324), (237, 340), (220, 337), (208, 323)],
                        clone=[(grip, (-8, -10)), (grip, (-16, -20)), (grip, (-24, -30))], second=.6)]


VIRUD = share({
    "holy_strike": [
        # 칼을 어깨 너머로 길게 뉘었다가 앞발을 구르며 한 번에 가로지른다
        key(7, "out", x=-40, squat=44, F=(0, 0, 0), K=(-30, 0, 0), pelvis=0, body=-14, curl=-10, head=8, twist=38, B=(206, .85), T=262, A=(110, .7), flapB=-20, tailL=-14, tailR=-14),
        key(2, "in", x=40, squat=30, F=(110, 36, -10), K=(-20, 0, 20), pelvis=8, body=8, curl=-4, twist=8, B=(168, .95), T=206, A=(60, .6), flapB=20, tailL=20, tailR=20, face="shout"),
        key(3, "in", hit=True, arc=("T", .45), hold=3, x=110, squat=76, F=(176, 0, 0), K=(-6, 0, 40), pelvis=14, body=34, curl=16, head=-10, twist=-36, B=(74, .99), T=70, A=(-70, .95), flapA=30, flapB=-40, tailL=34, tailR=34),
        key(4, "out", x=114, squat=84, body=38, B=(64, .97), T=58, flapA=0, flapB=-20, tailL=0, tailR=0),
        key(5, "io", x=40, squat=36, F=(70, 20, 0), K=(0, 0, 10), pelvis=2, body=8, curl=4, head=0, twist=0, B=(80, .7), T=150, A=(10, .8), flapB=0, face=""),
        key(5, "io", rest=True)],
    "guard": [
        # 칼을 세워 두 손으로 버틴다. 칼면이 몸 앞에 벽을 세운다
        key(4, "out", x=-10, squat=10, F=(10, 20, 0), body=-8, curl=-6, twist=20, B=(100, .6), T=170, A=(60, .7)),
        key(3, "in", hit=True, hold=3, x=-4, squat=66, F=(40, 0, 0), K=(-20, 0, 0), pelvis=4, body=12, curl=12, head=6, twist=-14, B=(64, .7), T=176, both=.3, flapA=16, flapB=-16, tailL=14, tailR=14),
        key(7, "io", squat=72, body=14, both=.3, flapA=0, flapB=0, tailL=0, tailR=0),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=44, B=(30, .6), T=190), dict(squat=2, B=(130, .9), T=176, A=(-50, .9), hide=FLARE, Q=196, O=196, face="shout")),
    "debuff": sag(dict(B=(60, .7), T=200, A=(100, .7)), dict(squat=70, B=(46, .9), T=6, A=(10, .9), F=(10, 0, 0), K=(-6, 0, 0)), dict(squat=76)),
}, attack="holy_strike", cast="guard")
VIRUD["buff"][-1]["hide"] = {}
SET["buddhist_virudhaka"] = ready(virud, VIRUD)


# 야차: 머리에 나무가 자란 뚱보. 몽둥이를 질질 끌다가 몸을 한 바퀴 감아 올려친다. 나무는 늦게 흔들린다
def yaksha(s):
    face = [(93, 112), (36, 72), (36, 38), (68, 7), (130, -5), (192, 7), (237, 60), (234, 87), (200, 113), (182, 117), (167, 147), (135, 152), (110, 147), (98, 127)]
    anew(s, (136, 152), (140, 300), 78, face)
    low(s, 320, (140, 320), 52, z=-1, mend=[[(128, 420), (228, 355), (228, 512), (128, 522)]], poly=[(74, 320), (228, 320), (228, 400), (217, 500), (190, 512), (130, 524), (95, 508), (27, 503), (37, 430), (58, 400)])
    bone(s, "skirt")["b"] = (136, 514)
    leg(s, "L", [(48, 498), (88, 498), (81, 515), (81, 550), (60, 572), (12, 572), (15, 553), (48, 535)], (98, 335), (86, 425), (68, 522), (36, 562), -1.6)
    leg(s, "R", [(190, 488), (217, 488), (215, 525), (255, 553), (253, 572), (203, 572), (188, 540)], (188, 335), (200, 425), (205, 522), (236, 562), -1.5)
    bone(s, "thighR")["clone"] = bone(s, "thighR")["clone"] + [([(48, 498), (88, 498), (81, 515), (81, 540), (48, 540)], (138, 0))]
    limb(s, "A", [(33, 168), (72, 163), (82, 200), (95, 202), (118, 223), (115, 247), (87, 267), (77, 287), (50, 277), (45, 242), (3, 247), (12, 205)], (56, 188), (48, 256), (94, 240), 4, r=16)
    limb(s, "B", [(193, 148), (227, 163), (252, 208), (265, 260), (278, 320), (285, 350), (267, 383), (238, 375), (228, 345), (226, 290), (208, 240), (198, 200)], (216, 188), (240, 266), (256, 346), 5, r=16)
    s["bones"] += [sleeve("sleeveA", "foreA", (42, 256), (36, 438), 3.9, [(1, 247), (45, 242), (57, 285), (65, 330), (53, 400), (47, 444), (18, 432), (7, 380)]),
                   tool("bud", "M", "A", (95, 232), (98, 164), 4.3, [(81, 185), (98, 162), (116, 185), (110, 202), (102, 214), (90, 214), (86, 202)], size=1.15),
                   tool("club", "T", "B", (256, 346), (160, 552), 4.8, [(280, 322), (268, 300), (285, 269), (302, 269), (307, 290), (291, 307)], [(233, 358), (257, 374), (252, 410), (217, 500), (192, 557), (165, 572), (138, 563), (129, 535), (148, 490), (198, 400)], clone=[([(236, 372), (256, 382), (246, 408), (226, 398)], (12, -28)), ([(236, 372), (256, 382), (246, 408), (226, 398)], (24, -54))])]


YAKSHA = share({
    "slash": [
        # 몽둥이를 뒤로 끌며 등을 보일 만큼 감았다가 아래에서 위로 퍼 올린다
        key(6, "out", x=-34, squat=60, F=(10, 0, 0), K=(-40, 0, 0), pelvis=6, body=16, curl=14, head=8, twist=44, B=(-60, .85), T=-80, A=(60, .7), M=170),
        key(2, "in", x=30, squat=50, F=(90, 20, 0), pelvis=6, body=14, curl=4, head=0, twist=10, B=(36, .9), T=46, face="shout"),
        key(2, "out", hit=True, arc=("T", .5), hold=3, x=70, squat=20, F=(110, 0, 0), K=(-10, 0, 36), pelvis=2, body=-2, curl=-12, head=-16, twist=-36, B=(110, .98), T=124, A=(-60, .9), M=200),
        key(4, "out", x=72, squat=28, B=(126, .95), T=150, body=-6),
        key(5, "io", x=30, squat=30, F=(46, 16, 0), K=(-4, 0, 8), body=6, curl=4, head=6, twist=0, B=(70, .8), T=60, A=(0, .8), M=180, face=""),
        key(5, "io", rest=True)],
    "hex": [
        # 꽃봉오리를 내밀고 몽둥이로 땅을 쿵 찍으면 머리 위 나무가 부르르 떤다
        key(6, "out", x=-10, squat=6, body=-8, curl=-8, head=-10, twist=-24, A=(-40, .8), M=200, B=(150, .8), T=10),
        key(3, "in", hit=True, hold=3, x=20, squat=54, F=(50, 0, 0), K=(-16, 0, 14), pelvis=6, body=18, curl=12, head=14, twist=30, A=(84, .98), M=150, B=(78, .93), T=0),
        key(2, "io", head=2), key(2, "io", head=14), key(3, "io", head=6),
        key(5, "io", rest=True)],
    "buff": swell(dict(squat=50, B=(20, .7), T=-44, A=(50, .6)), dict(squat=4, B=(120, .95), T=160, A=(-50, .9), M=190, face="shout")),
    "debuff": sag(dict(B=(40, .8), T=-30, A=(20, .8)), dict(squat=76, B=(16, .9), T=78, A=(16, .95), M=130, F=(10, 0, 0), K=(-10, 0, 0)), dict(squat=82)),
}, attack="slash", cast="hex")
SET["buddhist_yaksha"] = ready(yaksha, YAKSHA, [("sleeveA", "A")])
