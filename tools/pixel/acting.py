"""뼈의 역할만 보고 일곱 동작을 짠다. 사람·짐승·뱀·벌레가 같은 표를 쓴다."""
import math
import numpy as np
from skeleton import DOT, Puppet, ang, near

R, D = 150, 95  # 창: 발밑에서 옆·위로 R, 아래로 D 점
ROWS = {  # 초당 프레임, 반복, 박자
    "idle": (7, True, [1] * 8), "attack": (14, False, [1, 1, 1, 4, 2, 1, 1]), "cast": (10, False, [1, 2, 2, 3, 1, 1]), "hurt": (14, False, [2, 2, 2, 1]),
    "death": (11, False, [2, 2, 2, 1, 1, 1, 1, 1]), "buff": (12, False, [2, 1, 4, 2, 1, 1]), "debuff": (12, False, [1, 1, 1, 2, 4, 2]),
}


class Actor:
    def __init__(self, s, high, poles=()):
        self.poles = set(poles) | {b["name"] for b in s["bones"] if s.get("long") and b["role"] == "fore" and b["up"] == s.get("strike", "armA")}
        self.s, self.u = s, high / 640  # 거리는 키 640 기준
        self.by = {}
        for b in s["bones"]:
            self.by.setdefault(b["role"], []).append(b)
        self.fores = {b["up"]: b for b in self.by.get("fore", [])}
        pole = [b["up"] for b in self.by.get("fore", []) if b["name"] in poles]
        if pole:  # 창·지팡이를 든 팔로 내지른다
            s.setdefault("strike", pole[0])
            s.setdefault("long", True)
        self.main = s.get("strike") or (self.by["arm"][0]["name"] if "arm" in self.by else None)
        self.heavy = s.get("heavy", 1.0)  # 큰 몸은 폭을 줄인다
        for b in s["bones"]:
            if b["name"] in poles and "swing" not in b:
                b["swing"] = .45

    def arm(self, q, b, up, fore=None, w=1.0):
        """팔을 화면 기준 각도로 보낸다 (0 아래, 90 앞, 180 위). w 는 얼마나 따라갈지"""
        w *= b.get("swing", 1)
        r = near(ang(b["a"], b["b"]) - up) * w
        if abs(near(ang(b["a"], b["b"]) - up)) > 150:  # 등 뒤로 돌지 않게 앞쪽으로 든다
            r = -abs(r)
        q[b["name"]] = r
        f = self.fores.get(b["name"])
        if f:
            t = near(ang(f["a"], f["b"]) - (up if fore is None else fore)) * w * f.get("swing", 1)
            if f["name"] in self.poles and up > 100:  # 창·지팡이는 팔을 들어도 세운 채로 든다
                q[f["name"]] = near(-r)
            else:
                q[f["name"]] = np.clip(near(t - r), -140, 140)

    def pose(self, **k):
        """몸 전체 값 + arms=(주먹 쥔 팔 각도, 다른 팔 각도), head, legs=(앞발, 뒷발 내딛기), wing, tail, spine, limb, cloth"""
        u, h, q = self.u, self.heavy, {}
        for n in ("x", "y", "hipx", "squat"):
            q[n] = k.get(n, 0) * u * (h if n != "y" else 1)
        q["body"], q["tilt"], q["face"] = k.get("body", 0) * h * self.s.get("bend", 1), k.get("tilt", 0), k.get("face", "")
        q["limp"] = k.get("limp", False)
        if self.s.get("still"):
            q["squat"] = q["hipx"] = 0
        for i, b in enumerate(self.by.get("head", [])):
            q[b["name"]] = k.get("head", 0) * b.get("swing", 1) * (1 if i % 2 == 0 else .7)
        for b in self.by.get("jaw", []):
            q[b["name"]] = k.get("jaw", 0) * b.get("swing", 1)
        arms = self.by.get("arm", [])
        for b in arms:
            t = k.get("arms", (None, None))[0 if b["name"] == self.main else 1]
            if t is None:
                continue
            if isinstance(t, dict):  # 쉬는 자세에서 얼마나
                q[b["name"]] = t["add"][0] * b.get("swing", 1)
                if b["name"] in self.fores:
                    q[self.fores[b["name"]]["name"]] = t["add"][1] * self.fores[b["name"]].get("swing", 1)
            else:
                self.arm(q, b, *t)
        legs = sorted(self.by.get("thigh", []), key=lambda b: -b["a"][0])
        step = k.get("legs", (0, 0))
        for i, b in enumerate(legs):
            if q["limp"]:
                q[b["name"]] = (-6, 5)[i % 2]
            else:
                st = step[0] if i < (len(legs) + 1) // 2 else step[1]
                lift = k.get("lift", 0) if i == 0 else 0
                q[b["name"]] = np.array([st * u * h * b.get("swing", 1), -lift * u])
        for i, b in enumerate(self.by.get("wing", [])):
            back = 1 if b["b"][0] < b["a"][0] else -1
            q[b["name"]] = k.get("wing", 0) * back * b.get("swing", 1)
        ph = k.get("ph", 0)
        for role, wave in (("tail", 9), ("cloth", 5), ("limb", 4)):
            for i, b in enumerate(self.by.get(role, [])):
                q[b["name"]] = (k.get(role, 0) * (1 if role != "limb" or i % 2 == 0 else -1) + wave * k.get("live", 1) * math.sin(ph + i * 1.9)) * b.get("swing", 1)
        sp = self.by.get("spine", [])
        for i, b in enumerate(sp):
            q[b["name"]] = (k.get("spine", 0) / max(1, len(sp)) + 3.2 * k.get("live", 1) * math.sin(ph + i * 1.3)) * b.get("swing", 1)
        return q

    def script(self):
        P, add = self.pose, lambda a, b=0: {"add": (a, b)}
        t = [i / 8 * math.tau for i in range(8)]
        idle = [P(ph=a, squat=2.5 - 2.5 * math.cos(a), arms=(add(-1.5 + 1.5 * math.cos(a), -2 + 2 * math.cos(a)), add(1.5 - 1.5 * math.cos(a), 0)), head=1.2 * math.sin(a), wing=7 * math.sin(a), face="shut" if i == 6 else "") for i, a in enumerate(t)]
        long = self.s.get("long")  # 창·지팡이: 휘두르지 않고 내지른다
        up, hit, end = ((60, 60, .5), (88, 88, .75), (80, 80, .6)) if long else ((165, 215), (92, 80), (48, 40))
        attack = [
            P(body=-6, squat=14, hipx=-8, x=-6, head=4, arms=((110, 150, .7), add(12, 8)), wing=14, tail=8, spine=-14, limb=-8, jaw=6, ph=.5),
            P(body=-13, squat=26, hipx=-16, x=-16, head=9, arms=(up, add(26, 14)), wing=30, tail=16, spine=-34, limb=-16, cloth=8, jaw=14, face="shout", legs=(0, -10), ph=1),
            P(body=9, squat=18, hipx=26, x=44, head=-3, arms=(((130, 120) if not long else (80, 80, .6)), add(-14, -10)), wing=-10, tail=-10, spine=22, limb=14, cloth=-12, jaw=26, face="shout", legs=(46, -34), lift=16, ph=2),
            P(body=20, squat=34, hipx=34, x=74, head=-10, arms=(hit, add(-30, -16)), wing=-26, tail=-18, spine=46, limb=22, cloth=-16, jaw=30, face="shout", legs=(58, -52), ph=2.6),
            P(body=17, squat=30, hipx=30, x=70, head=-7, arms=(end, add(-24, -12)), wing=-18, tail=-12, spine=38, limb=14, cloth=-10, jaw=18, face="shout", legs=(54, -46), ph=3),
            P(body=8, squat=16, hipx=14, x=34, head=-2, arms=((30, 30, .4), add(-10, -4)), wing=-6, tail=-4, spine=16, limb=5, legs=(24, -18), ph=3.6),
            P(body=2, squat=5, hipx=4, x=10, arms=(add(-4, -4), add(-3, 0)), spine=5, legs=(6, -4), ph=4.2)]
        cast = [
            P(body=5, squat=18, head=8, arms=(add(10, 6), add(-8, 6)), spine=-8, face="shut", ph=0),
            P(body=-5, squat=4, y=3, head=-6, arms=((120, 160, .8), (110, 150, .85)), wing=18, tail=10, spine=-16, cloth=8, limb=-10, face="shut", ph=1.2),
            P(body=-8, squat=0, y=6, head=-10, arms=((138, 172, .9), (130, 165, .95)), wing=30, tail=14, spine=-20, cloth=12, limb=-14, jaw=12, face="shut", ph=2.4),
            P(body=9, squat=14, hipx=14, x=14, head=-2, arms=((88, 95, .8), (84, 90, .9)), wing=-14, tail=-10, spine=24, cloth=-10, limb=12, jaw=26, face="shout", legs=(18, -10), ph=3.6),
            P(body=5, squat=9, hipx=8, x=8, arms=((60, 60, .5), (55, 55, .5)), wing=-6, spine=12, cloth=-4, legs=(8, -4), ph=4.4),
            P(body=1, squat=3, arms=(add(-4, -4), add(-4, -2)), spine=3, ph=5.4)]
        hurt = [
            P(body=-17, squat=14, hipx=-20, x=-30, head=-16, arms=(add(24, -30), add(-34, -24)), wing=26, tail=20, spine=-36, cloth=16, limb=-18, jaw=20, face="pain", legs=(16, -14), ph=0),
            P(body=-14, squat=18, hipx=-18, x=-28, head=-4, arms=(add(16, -20), add(-24, -16)), wing=18, tail=12, spine=-28, cloth=8, limb=-10, jaw=14, face="pain", legs=(12, -12), ph=1),
            P(body=4, squat=16, hipx=-8, x=-14, head=12, arms=(add(4, -10), add(-8, -8)), wing=6, spine=-10, jaw=4, face="pain", legs=(4, -6), ph=2),
            P(body=1, squat=5, x=-4, head=4, arms=(add(0, -3), add(-2, 0)), spine=-3, ph=3)]
        death = self.s.get("die", "fall")
        first = [
            P(body=-18, squat=12, hipx=-18, x=-20, head=-20, arms=(add(30, -36), add(-40, -20)), wing=30, tail=20, spine=-34, limb=-20, cloth=14, jaw=26, face="pain", legs=(12, -12), ph=0),
            P(body=12, squat=70, hipx=-6, x=-14, head=18, arms=((4, 12, .8), (12, 24, .8)), wing=-10, tail=-14, spine=10, limb=16, jaw=8, face="pain", legs=(6, -14), ph=1, live=.6),
            P(body=20, squat=120, hipx=0, x=-10, head=30, arms=((8, 2, .9), (20, 6, .9)), wing=-24, tail=-24, spine=30, limb=26, jaw=4, face="shut", legs=(8, -24), ph=2, live=.4)]
        if death == "fall":
            lie = [(-38, .5), (-72, .8), (-92, 1), (-88, .95), (-91, 1)]
            rest = [P(tilt=a, limp=True, body=-6 * (1 - w), head=-12 + 8 * w, x=250 * w, arms=(add(26 - 14 * w, 8), add(-30 + 12 * w, -10)), wing=-20, tail=-10, limb=12, cloth=6, face="shut", live=0) for a, w in lie]
        else:  # 주저앉아 무너진다
            rest = [P(body=22 + 14 * w, squat=120 + 90 * w, x=-8, head=32 + 14 * w, arms=((10, 4), (24, 10)), wing=-24 - 18 * w, tail=-24, limb=26 + 20 * w, spine=40 + 60 * w, jaw=6, face="shut", live=0) for w in (.35, .7, 1, .94, 1)]
        buff = [
            P(body=8, squat=34, head=12, arms=(add(10, 14), add(-10, 14)), spine=-12, wing=-14, limb=10, face="shut", ph=0),
            P(body=-4, squat=0, y=10, head=-4, arms=((120, 165), (115, 160)), wing=22, spine=-10, cloth=8, limb=-10, face="shout", ph=1),
            P(body=-8, squat=-3, y=16, head=-10, arms=((160, 178), (152, 172)), wing=36, tail=14, spine=-22, cloth=12, limb=-16, jaw=24, face="shout", ph=2),
            P(body=-6, squat=8, head=-8, arms=((150, 172), (142, 166)), wing=30, tail=8, spine=-18, cloth=6, limb=-12, jaw=20, face="shout", ph=3),
            P(body=-2, squat=12, arms=((80, 100, .6), (76, 95, .6)), wing=10, spine=-6, ph=4),
            P(squat=5, arms=(add(-4, -6), add(4, -6)), ph=5)]
        debuff = [
            P(x=-9, squat=8, head=-7, arms=(add(9, -8), add(-9, -8)), wing=8, spine=-8, limb=8, face="wide", ph=0),
            P(x=9, squat=12, head=7, arms=(add(-8, -6), add(8, -6)), wing=-8, spine=8, limb=-8, face="wide", ph=2),
            P(x=-7, squat=18, head=-5, arms=(add(8, -6), add(-8, -6)), wing=6, spine=-6, limb=8, face="pain", ph=4),
            P(body=14, squat=46, head=24, arms=((2, 14, .85), (10, 24, .85)), wing=-24, tail=-16, spine=22, limb=16, cloth=-6, face="shut", ph=5, live=.4),
            P(body=18, squat=58, head=32, arms=((0, 8, .9), (8, 18, .9)), wing=-32, tail=-22, spine=30, limb=20, cloth=-8, face="shut", ph=5.6, live=.4),
            P(body=7, squat=22, head=12, arms=((4, 8, .4), (6, 12, .4)), wing=-10, spine=10, limb=6, ph=6)]
        return {"idle": idle, "attack": attack, "cast": cast, "hurt": hurt, "death": first + rest, "buff": buff, "debuff": debuff}


def act(im, s, d, k, canvas, kind="human"):
    """{동작: (fps, 반복, [작업판에 놓은 색 번호], 박자)}"""
    W, H, fx, fy = canvas
    s.setdefault("heavy", .8 if kind == "heavy" else 1)
    puppet = Puppet(im, s, k)
    actor = Actor(s, im.height, puppet.poles)
    size, at = (2 * R * DOT, (R + 70 + D) * DOT), (R * DOT, (R + 70) * DOT)
    keep, d.k = d.k, 1 / DOT
    out = {}
    try:
        for name, qs in actor.script().items():
            frames = []
            for i, q in enumerate(qs):
                idx = d.frame(puppet.draw(q, size, at))
                if (idx[0] >= 0).any() or (idx[-1] >= 0).any() or (idx[:, 0] >= 0).any() or (idx[:, -1] >= 0).any():
                    raise SystemExit(f"{name} {i}번째 프레임이 창 밖으로 잘린다: 그 뼈의 swing 을 줄인다")
                on = np.where((idx >= 0).any(1))[0]
                base = R + 70
                if abs(q["tilt"]) > 20 or on.max() >= base + s.get("under", 3):  # 누운 몸은 땅에 닿게 옮긴다
                    idx = np.roll(idx, base - 1 - int(on.max()), 0)
                    on = np.where((idx >= 0).any(1))[0]
                top = max(0, base - fy)
                part = idx[top:base + H - fy]
                o = np.full((H, W), -1)
                y0 = fy - base + top + 1
                if kind == "float":  # 떠 있는 몸: 쓰러질 때만 땅에 닿는다
                    y0 -= {"idle": (4, 5, 6, 6, 5, 4, 3, 3), "death": (4, 3, 1, 0, 0, 0, 0, 0)}.get(name, (4,) * 8)[i]
                part = part[:H - y0]
                o[y0:y0 + part.shape[0], fx - R:fx + R] = part
                frames.append(o)
            fps, loop, holds = ROWS[name]
            out[name] = (fps, loop, frames, holds)
    finally:
        d.k = keep
    return out
