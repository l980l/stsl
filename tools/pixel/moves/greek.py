"""그리스 신화의 적. 앞쪽은 뼈를 고치는 도구와 여럿이 나눠 쓰는 자세, 뒤쪽은 적마다 한 묶음(rig 과 동작)이다."""
import io
import math
from PIL import Image, ImageChops, ImageDraw
from choreo import key
from skeleton import ang

SET = {}


# ── 뼈를 고치는 도구 ──
def by(s):
    return {b["name"]: b for b in s["bones"]}


def oval(x, y, rx, ry, deg=0):
    c, n = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    p = [(rx * math.cos(i * math.pi / 12), ry * math.sin(i * math.pi / 12)) for i in range(24)]
    return [(x + u * c - v * n, y + u * n + v * c) for u, v in p]


class Rod:
    """긴 자루. pts 는 끝(날)에서 밑동까지 그림에 있는 가운데 줄이다. 휜 만큼은 axis 로 편다"""
    def __init__(self, *pts):
        self.p = pts
        self.d = [0]
        for a, b in zip(pts, pts[1:]):
            self.d.append(self.d[-1] + math.dist(a, b))
        self.L = self.d[-1]

    def at(self, s):
        i = max(1, min(len(self.p) - 1, next((i for i, d in enumerate(self.d) if d >= s), len(self.p) - 1)))
        t = (s - self.d[i - 1]) / (self.d[i] - self.d[i - 1])
        return tuple(a + (b - a) * t for a, b in zip(self.p[i - 1], self.p[i]))

    def near(self, q):
        return min((math.dist(self.at(s * .5), q), s * .5) for s in range(int(self.L * 2)))[1]

    def strip(self, s0, s1, w):
        a, b = [], []
        for i in range(17):
            s = s0 + (s1 - s0) * i / 16
            (x0, y0), (x1, y1) = self.at(s - 6), self.at(s + 6)
            k = w / math.dist((x0, y0), (x1, y1))
            x, y = self.at(s)
            a.append((x + (y1 - y0) * k, y - (x1 - x0) * k)), b.append((x - (y1 - y0) * k, y + (x1 - x0) * k))
        return a + b[::-1]

    def axis(self, a, b):
        L = math.dist(a, b)
        ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        return sorted(((x - a[0]) * ux + (y - a[1]) * uy, -(x - a[0]) * uy + (y - a[1]) * ux) for x, y in (self.at(self.L * i / 24) for i in range(25)))


def thing(s, name, key, hand, a, b, *cut, z=None, mends=None, keep=(), **k):
    """손에 든 단단한 것. a 는 쥔 곳, mends 는 {가려져 있던 조각: 메울 다각형들}"""
    B = by(s)
    f = B["fore" + hand]
    f["hold"] = []
    f["b"] = a
    for n, p in (mends or {}).items():
        B[n]["mend"] = B[n].get("mend", []) + p
    s["bones"].append({**dict(name=name, key=key, role="tool", hand=hand, up=f["name"], a=a, b=b, r=1, z=f["z"] - .05 if z is None else z, cut=list(cut), rest=ang(a, b) % 360), **k})


def cord(s, tool, a, b, hand="A", color=(214, 204, 180)):
    """활시위: 기울어도 도트에서 끊기지 않게 가로세로로 조금씩 비켜 겹쳐 긋는다"""
    s["strings"] = [dict(tool=tool, a=(a[0] + d, a[1]), b=(b[0] + d, b[1] + e), hand=hand, color=color) for d, e in ((0, 0), (2.2, 0), (-2.2, 0), (0, 2.2), (0, -2.2))]


def pole(s, hand, rod, grip, w, gap, head=(), slide=(), behind=(), also=(), name="pole", key="T", z=None, tip=0, **k):
    """긴 자루를 손에서 떼어 단단한 무기로 만든다. gap 은 손이 가린 길이의 반, also 는 다른 손이 가린 곳 [(자리, 반 길이)],
    slide 는 고쳐 쥘 자리(pole1, pole2 …), behind 는 자루가 가로지르던 뒤쪽 조각 {이름: (어디부터, 어디까지)}"""
    P, g = rod.at, rod.near(grip)
    holes = sorted([(g, gap)] + [(rod.near(q), r) for q, r in also])
    move = lambda a, b: tuple(round(q - p) for p, q in zip(P(a), P(b)))
    cuts, clone, at = [], [], 0
    for c, r in holes:
        cuts.append(rod.strip(at, c - r, w))
        clone += [(rod.strip(c - 2 * r - 1, c - r + 1, w), move(c - r, c)), (rod.strip(c + r - 1, c + 2 * r + 1, w), move(c + r, c))]
        at = c + r
    cuts.append(rod.strip(at, rod.L, w))
    second = k.pop("second", None)
    far = lambda q: dict(a=P(q), b=P(tip), axis=rod.axis(P(q), P(tip)), **({"second": (q - rod.near(second)) / (q - tip)} if second else {}))
    thing(s, name, key, hand, P(g), P(tip), *cuts, *head, z=z, mends={n: [rod.strip(rod.near(p), rod.near(q), w + 2)] for n, (p, q) in dict(behind).items()}, clone=clone, **{q: v for q, v in far(g).items() if q not in "ab"}, **k)
    first = s["bones"].pop()
    s["bones"] += [dict({q: v for q, v in first.items() if q not in ("cut", "clone")}, name=f"{name}{i + 1}", copy=name, hidden=True, **far(rod.near(q))) for i, q in enumerate(slide)] + [first]


def leg(s, n, a, k, f, toe, r, z, **o):
    """다리 하나: 넓적다리 → 정강이 → 발"""
    s["bones"] += [dict(name="thigh" + n, role="thigh", a=a, b=k, r=r, z=z, **o),
                   dict(name="shin" + n, role="shin", a=k, b=f, r=r * .85, z=z + .1, up="thigh" + n, **{q: v for q, v in o.items() if q == "reach"}),
                   dict(name="foot" + n, role="foot", a=f, b=toe, r=r * .6, z=z + .2, up="shin" + n)]


def free(s, *names):
    """날개처럼 크게 도는 것: 몸통에 뿌리 그림이 남지 않게 한다"""
    for b in s["bones"]:
        if b["name"].startswith(names):
            b["up"] = "root"


def drop(s, *names):
    s["bones"] = [b for b in s["bones"] if not b["name"].startswith(names)]


# ── 여럿이 나눠 쓰는 자세 ──
def hold(i, n=2, name="pole"):
    """i 번째 자리를 쥔다 (0 은 처음 쥔 자리)"""
    return {name + (str(j) if j else ""): j != i for j in range(n)}


def rest(n=5):
    return key(n, "io", rest=True)


def swell(lo, hi, t=(4, 4, 6, 5), **more):
    """강화: 웅크려 모았다가 터뜨린다"""
    return [key(t[0], "io", **{**dict(squat=40, body=14, curl=18, head=12, puff=.97), **lo}),
            key(t[1], "out", **{**dict(squat=6, body=-8, curl=-14, head=-8, puff=1.05), **hi}),
            key(t[2], "io", **more), rest(t[3])]


def sink(hurt, low, t=(3, 6, 6, 6), **more):
    """약화: 움찔하고 무너진다"""
    return [key(t[0], "out", **{**dict(x=-16, squat=20, body=-8, curl=-6, head=-14, face="pain"), **hurt}),
            key(t[1], "io", **{**dict(x=-10, squat=88, K=(-50, 0, 36), F=(26, 0, 0), pelvis=6, body=26, curl=28, head=32), **low}),
            key(t[2], "io", **more), rest(t[3])]


def give(name, rig=None, **m):
    """SET 에 올린다. "slash=attack" 처럼 글자로 적으면 같은 동작을 나눠 쓴다"""
    SET["greek_" + name] = (rig, {n: m[v] if isinstance(v, str) else v for n, v in m.items()})



def snakes(s, c, R, n=7, r=20, gap=70, z=2.9, up="head", at=.5):
    """머리의 뱀: 머리 둘레에서 바깥으로 뻗은 부드러운 뼈. 하나 걸러 limb 와 cloth 라 서로 엇갈려 꿈틀댄다"""
    B = by(s)[up]
    i = s["bones"].index(B) + 1
    hair = []
    for j in range(n):
        g = math.radians(180 + (360 - 2 * gap) * (j / (n - 1) - .5))
        u = (math.sin(g), math.cos(g))
        hair.append(dict(name=f"hair{j}", role="limb" if j % 2 else "cloth", up=up, a=(c[0] + u[0] * R * at, c[1] + u[1] * R * at), b=(c[0] + u[0] * R, c[1] + u[1] * R), r=r, z=z))
    s["bones"][i:i] = hair


def loose(keys, *names):
    """이름을 따로 부르는 목과 턱: 처음에 0 으로 놓고, 마지막 자세로 돌아가기 전에 0 으로 되돌린다"""
    z = {n: 0 for n in names}
    return [key(0, **z), *keys[:-2], {**keys[-2], **z}, keys[-1]]


def bone(name, role, a, b, r, z, up="body", *cut, **k):
    return dict(name=name, role=role, a=a, b=b, r=r, z=z, up=up, cut=list(cut), **k)


# ── 뮈르미돈: 개미처럼 낮고 빠르다. 방패 뒤에 숨어 달려들어 찌른다 ──
def rig(s):
    pole(s, "A", Rod((8, 1), (13, 80), (17, 150), (21, 235), (30, 400), (40, 560), (43, 604)), (21, 237), 6, 17, [[(5, 0), (12, 0), (27, 78), (22, 112), (12, 112), (0, 78)]], slide=[(29, 380)])
    by(s)["foreB"].update(a=(192, 215))
    by(s)["armB"].update(b=(192, 215), mend=[[(160, 172), (178, 160), (206, 212), (190, 224)]])
    thing(s, "shield", "U", "B", (196, 240), (196, 150), oval(194, 268, 45, 100), z=4.6)


stab = [key(4, "out", hide=hold(1), x=-24, squat=70, K=(-46, 0, 0), F=(30, 0, 0), pelvis=10, body=22, curl=12, head=-6, twist=-34, A=(-58, .66), T=96, B=(66, .7)),
        key(3, "in", x=80, squat=66, K=(-46, 0, 40), F=(150, 36, -14), body=30, twist=-30, A=(-40, .6), T=92, face="shout"),
        key(2, "out", hit=True, x=170, squat=88, F=(226, 0, 0), K=(10, 0, 50), pelvis=14, body=34, curl=2, head=-14, twist=34, A=(86, .97), T=88, B=(-20, .7)),
        key(6, "out", x=178, squat=92, body=36, T=87),
        key(4, "io", hide=hold(0), x=60, squat=36, F=(80, 22, 0), K=(0, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, A=(-10, .78), T=150, B=(20, .9), face=""), rest(4)]
leap = [key(6, "out", hide=hold(1), x=-30, squat=104, K=(-40, 0, 10), F=(26, 0, 0), pelvis=14, body=34, curl=16, head=-8, twist=-30, A=(-50, .6), T=120, B=(60, .7)),
        key(4, "out", x=110, squat=-96, K=(40, 140, 50), F=(160, 190, -20), pelvis=-6, body=-14, curl=-14, head=10, twist=-44, A=(190, .72), T=122, B=(70, .8), face="shout"),
        key(3, "io", x=150, squat=-104),
        key(3, "in", hit=True, x=250, squat=112, F=(320, 0, 0), K=(90, 0, 46), pelvis=16, body=42, curl=18, head=-8, twist=30, A=(66, .97), T=56, B=(-30, .8)),
        key(6, "out", x=256, squat=120, body=45, curl=20, T=54),
        key(4, "io", hide=hold(0), x=90, squat=40, F=(120, 24, 0), K=(60, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, A=(-6, .8), T=150, B=(20, .9), face=""), rest(4)]
beat = [key(4, "io", squat=36, body=12, curl=10, head=8, A=(6, .7), T=182, B=(50, .7)),
        key(3, "in", hit=True, squat=8, body=-4, curl=-8, head=-10, twist=20, A=(24, .7), T=184, B=(84, .98), face="shout"),
        key(4, "io", squat=26, body=8, B=(56, .74)), key(3, "in", squat=6, body=-6, B=(88, .99)), key(6, "io", squat=8), rest(4)]
give("myrmidon", rig, attack=stab, slash="attack", slash_strong=leap, cast=beat, power="cast",
     buff=swell(dict(B=(50, .7), A=(-4, .7), T=184), dict(B=(118, .95), A=(168, .7), T=186)),
     debuff=sink(dict(A=(-10, .8), B=(30, .8), T=180), dict(A=(20, .6), T=172, B=(20, .9))))


# ── 아레스의 병사: 방패로 밀어붙인 다음 창날로 크게 내리벤다 ──
def rig(s):
    pole(s, "A", Rod((2, 8), (10, 60), (17, 100), (21, 150), (36, 226), (47, 300), (60, 400), (72, 500), (80, 560), (88, 612)), (36, 226), 7, 17, [[(0, 5), (4, 5), (21, 60), (22, 100), (12, 100), (2, 60)]], slide=[(58, 385)], behind={"capeA": ((46, 292), (68, 462))})
    by(s)["foreB"].update(a=(228, 205))
    by(s)["armB"].update(b=(228, 205), mend=[[(198, 158), (220, 148), (246, 205), (226, 215)]])
    thing(s, "shield", "U", "B", (232, 230), (232, 140), oval(234, 250, 64, 93), z=4.6)


chop = [key(4, "out", hide=hold(1), x=-26, squat=60, K=(-50, 0, 0), F=(20, 0, 0), pelvis=6, body=14, curl=10, head=0, twist=-30, A=(-60, .7), T=226, B=(50, .7), cloth=10),
        # 방패로 밀고 들어간다
        key(3, "in", x=80, squat=70, F=(140, 0, 0), K=(-50, 0, 30), pelvis=12, body=26, curl=4, head=-6, twist=-44, A=(-120, .75), T=238, B=(88, .98), cloth=40, face="shout"),
        key(2, "io", x=96, squat=62, T=246, A=(-150, .8)),
        key(3, "in", hit=True, x=170, squat=104, K=(0, 0, 40), F=(196, 0, 0), pelvis=16, body=38, curl=20, head=-4, twist=34, A=(70, .97), T=66, B=(-30, .8), cloth=-20),
        key(6, "out", x=176, squat=112, body=42, T=58, cloth=14),
        key(4, "io", hide=hold(0), x=60, squat=36, F=(80, 22, 0), K=(0, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, A=(-10, .8), T=140, B=(20, .9), cloth=8, face=""), rest(4)]
stamp = [key(4, "io", x=-6, squat=10, F=(0, 70, 0), body=4, head=4, A=(30, .8), T=184, B=(40, .8), cloth=10),
         key(3, "in", hit=True, squat=50, F=(10, 0, 0), K=(-20, 0, 0), body=16, curl=8, head=-10, A=(24, .7), T=184, B=(84, .98), cloth=-24, face="shout"),
         key(5, "out", squat=30, body=-6, curl=-12, head=-16, cloth=20), key(4, "io", squat=20, cloth=6), rest(5)]
give("ares_soldier", rig, attack=chop, slash="attack", cast=stamp, power="cast",
     buff=swell(dict(B=(50, .7), A=(0, .7), T=186, cloth=-16), dict(B=(-30, .9), A=(160, .8), T=186, cloth=34, head=-14), cloth=14),
     debuff=sink(dict(A=(-20, .8), B=(40, .8), T=184, cloth=20), dict(A=(30, .62), T=172, B=(10, .9), cloth=-10)))


# ── 사티로스: 피리를 쥔 채 발을 구르다 뿔로 들이받는다 ──
def rig(s):
    s["keep_hold"] = True
    drop(s, "thigh", "shin", "foot")
    B = by(s)
    B["head"].update(cut=[[(48, 40), (90, 0), (260, 0), (278, 60), (268, 108), (225, 104), (206, 112), (172, 108), (150, 120), (118, 104), (100, 88), (60, 70)]], keep=[[(0, 108), (300, 118), (300, 640), (0, 640)]])
    B["foreA"].update(b=(165, 145), hold=[((45, 215), (140, 160), 18)], cut=[[(128, 140), (150, 118), (196, 116), (198, 150), (180, 168), (150, 172), (130, 164)]])
    B["foreB"].update(b=(245, 140), cut=[[(222, 124), (240, 112), (268, 128), (272, 170), (240, 170), (224, 158)]])
    leg(s, "A", (100, 300), (108, 415), (46, 500), (30, 628), 34, -1.5, reach=6)
    leg(s, "B", (196, 305), (270, 415), (198, 482), (280, 590), 34, -1, reach=6)
    hold_a = B["foreA"]["hold"]
    thing(s, "pipe", "T", "A", (165, 145), (245, 140), [(166, 104), (230, 116), (224, 162), (198, 168), (190, 198), (174, 196), (168, 168), (180, 168), (198, 150), (196, 116), (166, 116)], z=4.4, second=1)
    B["foreA"]["hold"] = hold_a


BACK = {"armA": 2, "pipe": 1.9, "armB": -.5}
ram = [key(4, "out", x=-30, squat=50, K=(-40, 0, 0), F=(-10, 60, 20), pelvis=10, body=24, curl=12, head=10, A=(30, .5), B=(20, .5), T=100, grab=1),
       key(3, "in", z=BACK, x=-20, squat=70, F=(0, 0, 0), body=40, curl=20, head=46, A=(-50, .7), B=(-30, .7), T=60, grab=0, bow=(1, 1), face="shout"),
       key(3, "in", x=110, squat=60, K=(-30, 0, 46), F=(170, 60, -10), pelvis=26, body=54, curl=18, head=66, A=(-80, .8), B=(-60, .7), T=20),
       key(2, "out", hit=True, x=226, squat=84, F=(300, 0, 0), K=(90, 0, 60), pelvis=32, body=66, curl=4, head=58, A=(-100, .9), B=(-80, .8), T=0),
       # 들이받은 뿔을 쳐든다
       key(3, "out", x=240, squat=36, pelvis=4, body=-2, curl=-18, head=-22, A=(-70, .8), B=(-20, .8), T=20),
       key(5, "io", x=236, squat=40), key(4, "io", z={}, x=90, squat=20, F=(110, 40, 0), K=(40, 0, 0), pelvis=2, body=6, curl=4, head=2, A=(70, .5), B=(30, .5), T=94, face=""), rest(4)]
play = [key(4, "io", squat=20, body=-6, curl=-6, head=-8, twist=-14, A=(100, .52), T=100, grab=1, F=(10, 30, 0)),
        key(4, "io", hit=True, squat=36, body=12, curl=8, head=6, twist=16, F=(20, 0, 0), T=84),
        key(4, "io", squat=20, body=-8, curl=-4, head=-8, twist=-14, K=(-10, 34, 10), T=102),
        key(4, "io", squat=34, body=8, curl=6, head=4, twist=10, K=(0, 0, 0), T=90), rest(4)]
give("satyr", rig, attack=ram, blunt="attack", cast=play,
     buff=swell(dict(A=(60, .5), T=100, grab=1), dict(squat=-50, K=(-10, 90, 30), F=(30, 50, -10), A=(172, .98), T=150, B=(172, .3), grab=0, head=-16, face="shout"), squat=0, K=(0, 0, 0), F=(10, 0, 0)),
     debuff=sink(dict(A=(70, .5), T=100, grab=1), dict(A=(20, .55), T=70)))


# ── 키클롭스: 느리고 묵직하다. 돌몽둥이를 두 손으로 머리 위까지 들어 땅을 부순다 ──
def rig(s):
    thing(s, "club", "T", "A", (64, 352), (196, 552), [(72, 372), (90, 356), (102, 362), (152, 425), (206, 482), (224, 520), (220, 548), (196, 574), (168, 576), (143, 560), (118, 510), (94, 446), (76, 396)], [(0, 262), (30, 264), (46, 300), (40, 326), (26, 324), (0, 296)],
          mends={"thighA": [[(84, 385), (150, 420), (170, 470), (90, 470)]], "thighB": [[(200, 480), (226, 500), (226, 575), (205, 575)]]}, second=.14, clone=[([(76, 368), (92, 356), (112, 380), (94, 392)], (-20, -28)), ([(24, 284), (40, 290), (46, 320), (36, 328)], (18, 26))])


smash = [key(5, "out", x=-20, squat=50, K=(-40, 0, 0), F=(20, 0, 0), pelvis=4, body=22, curl=14, head=4, twist=-24, A=(-10, .8), T=10, B=(40, .7)),
         key(5, "io", x=-34, squat=4, pelvis=-8, body=-22, curl=-18, head=8, twist=-16, A=(160, .86), T=212, grab=1, face="shout"),
         key(2, "io", x=-36, squat=0, body=-25, T=218),
         key(3, "in", hit=True, x=96, squat=120, F=(120, 0, 0), K=(-40, 0, 34), pelvis=22, body=52, curl=28, head=-8, twist=10, A=(34, .97), T=50),
         key(2, "out", squat=112, body=48, T=53), key(5, "out", squat=122, body=54, T=48),
         key(5, "io", x=30, squat=50, F=(40, 14, 0), K=(0, 0, 0), pelvis=6, body=18, curl=10, head=4, twist=0, A=(10, .85), T=40, grab=0, B=(20, .9), face=""), rest(4)]
heft = [key(5, "io", squat=34, body=18, curl=14, head=14, twist=-10, A=(0, .9), T=30, B=(30, .7)),
        key(4, "out", hit=True, squat=10, body=-12, curl=-16, head=-16, twist=14, A=(60, .5), T=150, B=(120, .5), face="shout"),
        key(4, "io", squat=20, body=-6, T=160), key(4, "io", squat=8, body=-14, T=146), rest(6)]
give("cyclops", rig, attack=smash, blunt="attack", cast=heft,
     buff=swell(dict(A=(0, .8), T=30, B=(20, .7)), dict(A=(-40, .8), B=(60, .8), T=20, face="shout"), t=(5, 4, 7, 6)),
     debuff=sink(dict(A=(-20, .9), T=20, B=(140, .55)), dict(A=(20, .9), T=44, B=(150, .5), squat=80), t=(4, 7, 6, 6)))


# ── 드리아스: 가지로 엮은 활에 덩굴의 저주를 메겨 쏜다 ──
def rig(s):
    drop(s, "skirt")
    s["bones"] += [dict(name="leaf", role="cloth", a=(96, 300), b=(74, 500), r=24, z=-1.4, cut=[[(50, 380), (84, 290), (112, 300), (106, 400), (100, 470), (80, 530), (55, 500)]]),
                   dict(name="leaf2", role="cloth", a=(186, 270), b=(186, 460), r=12, z=-.4, cut=[[(176, 290), (202, 262), (200, 420), (192, 480), (180, 470)]])]
    leg(s, "A", (126, 300), (122, 450), (106, 575), (128, 604), 20, -1.2, reach=5)
    leg(s, "B", (160, 290), (156, 430), (172, 575), (200, 622), 22, -.8, reach=5)
    BOW = [(243, 0), (252, 0), (248, 50), (262, 100), (283, 160), (290, 215), (272, 275), (264, 320), (272, 345), (258, 410), (232, 470), (204, 512), (204, 585), (192, 582), (188, 520), (214, 472), (240, 420), (254, 350), (242, 318), (256, 270), (272, 215), (268, 170), (246, 110), (232, 50)]
    LEAF = [[(226, 60), (240, 50), (246, 120), (226, 122)], [(250, 55), (272, 65), (262, 84), (250, 84)], [(276, 160), (294, 170), (292, 290), (270, 290)], [(250, 320), (276, 322), (270, 350), (252, 350)], [(256, 370), (272, 390), (262, 414), (244, 414)], [(212, 430), (238, 440), (236, 480), (212, 480)]]
    thing(s, "bow", "T", "B", (268, 140), (247, 6), BOW, *LEAF, z=4.4)
    s["bones"].append(dict(name="cord", role="ground", a=(230, 200), b=(230, 210), r=1, z=4.3, hidden=True, cut=[Rod((236, 60), (222, 280), (203, 540)).strip(0, 480, 3.4)]))
    s["bones"].append(dict(by(s)["bow"], name="longbow", copy="bow", hidden=True, cut=[]))
    cord(s, "longbow", (248, 10), (198, 574), color=(188, 196, 130))


NEW = {"bow": True, "longbow": False, "oldcord": True, "arrow": True, "shaft": False}  # 시위가 움직이는 동안은 활을 바꿔 든다
draw = [key(4, "io", x=-10, squat=30, K=(-30, 0, 0), F=(10, 0, 0), body=8, curl=6, twist=-10, B=(60, .8), T=184, A=(50, .8), bow=(-1, 1), cloth=6),
        # 한 발 디디며 활을 겨누고 시위를 얼굴까지 당긴다
        key(4, "out", x=20, squat=36, F=(70, 0, 0), K=(-40, 0, 10), body=-4, curl=-4, head=4, twist=26, B=(92, .97), T=190, A=(100, .4), pull=1, hide=NEW, cloth=-10),
        key(2, "io", x=16, body=-7, A=(98, .34)),
        key(1, "out", hit=True, x=20, body=-2, A=(-60, .6), pull=0, cloth=16, face="shout"),
        key(6, "out", x=24, twist=14, A=(-80, .8), T=180, cloth=8), key(4, "io", x=8, squat=14, F=(20, 10, 0), K=(0, 0, 0), body=2, twist=0, A=(-20, .9), B=(80, .8), T=186, hide={}, bow=(1, 1), face=""), rest(4)]
rain = [key(4, "io", x=-10, squat=70, K=(-40, 0, 0), F=(20, 0, 0), body=20, curl=14, head=10, twist=-14, B=(40, .7), T=176, A=(30, .7), bow=(-1, 1), cloth=20),
        # 하늘로 겨눈다
        key(5, "out", x=0, squat=20, F=(50, 0, 0), K=(-40, 0, 0), pelvis=-6, body=-20, curl=-14, head=-12, twist=24, B=(126, .97), T=218, A=(108, .4), pull=1, hide=NEW, cloth=-20),
        key(3, "io", x=-8, body=-24, A=(104, .34), T=220),
        key(1, "out", hit=True, x=-4, body=-16, A=(-50, .6), pull=0, cloth=24, face="shout"),
        key(6, "out", x=6, squat=30, A=(-70, .85), T=214, cloth=10), key(5, "io", x=8, squat=20, F=(20, 10, 0), K=(0, 0, 0), pelvis=0, body=4, curl=0, head=0, twist=0, A=(-20, .9), B=(80, .8), T=188, hide={}, bow=(1, 1), face=""), rest(4)]
# 손끝에서 덩굴이 뻗게 한다
vine = [key(4, "io", x=-12, squat=40, K=(-30, 0, 0), body=16, curl=14, head=12, twist=-30, A=(-20, .6), B=(60, .6), T=196, cloth=16),
        key(4, "out", hit=True, x=30, squat=30, F=(60, 0, 0), K=(-30, 0, 20), body=6, curl=-6, head=2, twist=36, A=(96, .97), B=(30, .7), T=206, z={"armA": 4.7}, cloth=-22, face="shout"),
        key(3, "io", A=(104, .9), body=2), key(5, "io", A=(92, .97), body=8, cloth=-6), rest(5)]
give("dryad", rig, attack=draw, curse="attack", curse_strong=rain, hex=vine, cast="hex",
     buff=swell(dict(A=(20, .6), B=(40, .6), T=178, cloth=20), dict(A=(-130, .9), B=(130, .9), T=186, cloth=-26), cloth=-14),
     debuff=sink(dict(A=(10, .8), B=(50, .8), T=170, cloth=-14), dict(A=(20, .8), B=(40, .75), T=196, cloth=10)))


# ── 켄타우로스: 앞발을 치켜들며 시위를 끝까지 당겼다가 앞발이 떨어질 때 쏜다 ──
def rig(s):
    s["bones"] = [b for b in s["bones"] if b["name"] != "skirt" and not b["name"].startswith("leg")]
    s["bones"] += [dict(name="horse", role="ground", a=(130, 340), b=(235, 400), r=60, z=-1, cut=[[(36, 300), (60, 300), (100, 322), (150, 318), (175, 345), (240, 350), (262, 390), (240, 420), (200, 440), (180, 452), (150, 440), (134, 425), (122, 440), (88, 452), (54, 430), (36, 400)]]),
                   dict(name="tail", role="tail", a=(262, 395), b=(262, 520), r=20, z=-1.6, cut=[[(248, 366), (274, 390), (276, 450), (262, 470), (236, 470), (236, 566), (214, 556), (200, 530), (208, 470), (236, 452), (250, 430)]])]
    leg(s, "A", (76, 425), (80, 510), (82, 590), (72, 630), 24, -.8, reach=4, knee=-1)
    leg(s, "B", (140, 420), (116, 490), (128, 570), (140, 594), 24, -.7, reach=4, knee=-1)
    leg(s, "C", (190, 430), (180, 505), (158, 580), (146, 606), 22, -2, reach=4)
    leg(s, "D", (240, 410), (252, 500), (258, 590), (262, 616), 28, -.9, reach=4)
    thing(s, "bow", "T", "B", (232, 108), (74, 4), [(66, 0), (82, 4), (92, 22), (140, 22), (176, 30), (212, 58), (230, 80), (216, 92), (196, 72), (168, 48), (130, 36), (88, 36), (68, 12)],
          [(238, 124), (268, 122), (284, 180), (282, 240), (266, 296), (276, 318), (268, 324), (254, 300), (258, 270), (266, 220), (262, 170), (244, 140)], z=4.4, clone=[([(196, 60), (216, 60), (232, 82), (212, 92)], (20, 26))])
    thing(s, "arrow", "U", "A", (76, 212), (262, 62), Rod((262, 62), (126, 172)).strip(0, 175, 3.4), [(240, 66), (266, 56), (266, 66), (248, 84)], z=4.3, thick=1.9)
    s["bones"] += [dict(name="oldcord", role="ground", a=(100, 220), b=(100, 230), r=1, z=4.2, cut=[[(66, 16), (80, 34), (78, 136), (70, 136)]]),
                   dict(s["bones"][-2], name="longbow", copy="bow", hidden=True, cut=[], clone=[]),
                   dict(s["bones"][-1], name="shaft", copy="arrow", hidden=True, cut=[], size=1.3)]
    cord(s, "longbow", (72, 8), (272, 318))


bolt = [key(3, "io", hide=NEW, pull=1, x=-14, squat=26, pelvis=0, body=8, curl=4, tail=10, bow=(1, 1), A=(-57, .16), B=(116, .85), T=226, U=118),
        # 앞발을 든다
        key(4, "out", x=20, squat=-46, K=(-40, 130, 30), F=(0, 0, 0), pelvis=20, body=6, curl=-14, head=4, twist=10, A=(-80, .24), B=(104, .97), T=214, U=104, tail=-30),
        key(3, "io", x=24, squat=-50, K=(-30, 140, 40), body=2, A=(-82, .3)),
        key(1, "out", hit=True, x=16, body=-4, A=(-100, .8), pull=0, hide={**NEW, "shaft": True}, T=208, face="shout"),
        # 앞발이 떨어지며 땅을 울린다
        key(3, "in", x=10, squat=34, K=(0, 0, 0), pelvis=0, body=10, curl=4, twist=0, A=(-110, .85), B=(100, .92), T=216, tail=20),
        key(5, "io", squat=26, body=4, A=(-150, .5), tail=6),
        # 화살통에서 새 화살을 꺼내 메긴다
        key(4, "io", hide=NEW, squat=8, body=2, A=(40, .3), U=124, B=(124, .9), T=230, pull=1, face=""), rest(4)]
stomp = [key(4, "out", squat=-40, K=(-30, 120, 30), pelvis=18, body=0, curl=-10, head=-6, B=(150, .9), T=258, A=(-57, .2), tail=-24, face="shout"),
         key(3, "in", hit=True, squat=30, K=(0, 0, 0), pelvis=0, body=14, curl=8, B=(120, .85), T=228, tail=20), key(6, "io", squat=20, body=8), rest(5)]
give("centaur", rig, attack=bolt, projectile="attack", cast=stomp,
     buff=swell(dict(squat=30, body=10, curl=8, tail=14, B=(120, .85)), dict(squat=-50, K=(-30, 140, 40), F=(0, 0, 0), pelvis=22, body=-2, curl=-16, B=(158, .95), T=262, tail=-30, face="shout"), squat=-30, K=(-30, 100, 20)),
     debuff=sink(dict(x=0, body=-6, B=(130, .9)), dict(x=0, squat=60, K=(0, 0, 0), F=(0, 0, 0), pelvis=-8, body=24, curl=20, head=30, B=(90, .7), T=200, A=(-40, .2), U=96, tail=10)))


# ── 돌조각 병사: 석상처럼 뚝뚝 끊어 움직이다가 한 팔을 망치처럼 휘두른다 ──
def rig(s):
    B = by(s)
    B["head"]["r"] = 30


def block(tick, stay, **v):
    """돌: 순식간에 옮기고 굳는다"""
    return key(tick, "snap", hold=stay, **v)


fist = [block(2, 2, x=-14, squat=34, K=(-36, 0, 0), body=8, twist=-20, A=(-60, .8), B=(40, .6)),
        block(2, 3, x=-24, squat=46, F=(24, 0, 0), body=-12, curl=-8, twist=-42, A=(-160, .9), B=(70, .7), bow=(-1, 1)),
        key(2, "in", x=70, squat=50, F=(150, 40, -10), K=(-36, 0, 30), body=16, twist=-20, A=(-190, .95)),
        key(2, "in", hit=True, hold=5, x=150, squat=104, F=(186, 0, 0), K=(0, 0, 46), pelvis=14, body=42, curl=18, head=-6, twist=36, A=(-304, .98), B=(-30, .7), z={"armA": 4.8}),
        block(3, 2, x=70, squat=50, F=(90, 0, 0), K=(0, 0, 0), pelvis=4, body=14, curl=4, head=0, twist=0, A=(-340, .9), B=(10, .9), bow=(1, 1)),
        block(2, 2, x=20, squat=16, F=(26, 0, 0), body=6, A=(-352, .95)), key(0, A=(8, .95)), rest(3)]
bar = [block(2, 2, squat=20, body=8, A=(30, .6), B=(20, .6)),
       block(3, 9, hit=True, x=-10, squat=96, K=(-60, 0, 44), F=(40, 0, 0), pelvis=6, body=20, curl=16, head=16, twist=10, A=(104, .56), B=(130, .44), z={"armA": 4.8}),
       block(3, 2, squat=40, K=(-20, 0, 0), F=(20, 0, 0), body=8, curl=4, head=2, twist=0, A=(20, .8), B=(16, .8)), rest(4)]
give("stone_shard", rig, attack=fist, blunt="attack", guard=bar, cast="guard",
     buff=[block(3, 3, squat=44, body=16, curl=12, head=14, A=(10, .7), B=(10, .7)), block(3, 7, squat=4, body=-8, curl=-10, head=-14, puff=1.04, A=(-70, .9), B=(76, .9)), rest(5)],
     debuff=[block(2, 3, x=-12, squat=16, body=-8, head=-10, A=(-30, .8), B=(30, .8)), block(3, 3, squat=60, K=(-40, 0, 20), F=(20, 0, 0), body=22, curl=14, head=30, A=(0, .95), B=(0, .95)), block(2, 5, squat=104, K=(-60, 0, 44), body=28, curl=20, head=38), rest(6)])


# ── 타르타로스의 그림자: 발 없이 떠서 미끄러지고, 두 팔을 벌려 덮친다 ──
wail = [key(5, "out", x=-40, squat=-20, F=(-30, 24, 0), K=(-50, 24, 10), pelvis=-6, body=-16, curl=-14, head=8, twist=-20, A=(-110, .85), B=(120, .8), limb=0, bow=(1, 1)),
        key(2, "io", x=-46, body=-20, A=(-118, .9), B=(128, .85)),
        key(3, "in", hit=True, x=170, squat=60, F=(60, 40, 30), K=(10, 50, 40), pelvis=30, body=52, curl=10, head=-20, twist=24, A=(94, .98), B=(80, .98), z={"armA": 4.8}, face="shout"),
        key(6, "out", x=196, squat=66, F=(110, 40, 20), K=(60, 50, 30), body=48, A=(74, .9), B=(60, .9)),
        key(4, "io", x=80, squat=10, F=(60, 24, 0), K=(40, 24, 0), pelvis=6, body=14, curl=6, head=2, twist=0, A=(20, .9), B=(20, .9), face=""), rest(5)]
veil = [key(4, "io", x=-10, squat=-10, F=(0, 20, 0), K=(0, 20, 0), body=-6, A=(-70, .8), B=(80, .8)),
        key(4, "out", hit=True, x=-20, squat=50, F=(0, 20, 0), K=(-10, 20, 0), pelvis=4, body=22, curl=26, head=30, twist=16, A=(80, .5), B=(40, .4), z={"armA": 4.8}),
        key(6, "io", squat=56, body=25, curl=28), rest(6)]
rise = [key(4, "io", squat=60, F=(0, 10, 0), K=(0, 10, 0), body=24, curl=26, head=28, A=(24, .5), B=(20, .5)),
        key(4, "out", hit=True, squat=-60, F=(-6, 60, 10), K=(-16, 70, 10), pelvis=-4, body=-14, curl=-18, head=-14, A=(-100, .95), B=(104, .95), face="shout"),
        key(6, "io", squat=-50, A=(-112, .95), B=(116, .95)), rest(6)]
give("tartaros_shade", None, attack=wail, curse="attack", guard=veil, power=rise, cast="power",
     buff=swell(dict(F=(0, 14, 0), K=(0, 14, 0), A=(30, .6), B=(20, .6)), dict(squat=-30, F=(0, 34, 0), K=(-8, 40, 0), A=(-60, .9), B=(64, .9), face="shout")),
     debuff=sink(dict(F=(0, 16, 0), K=(0, 16, 0), A=(-60, .8), B=(60, .8)), dict(F=(0, 0, 0), K=(-20, 0, 0), squat=70, A=(140, .5), B=(150, .4), z={"armA": 4.8})))


# ── 미노타우로스: 두 손 도끼를 어깨 너머로 넘겨 찍는다. 센 공격은 땅을 긁고 달려들어 뿔로 치받는다 ──
def rig(s):
    B = by(s)
    B["head"].update(cut=[[(116, 108), (150, 108), (172, 150), (240, 152), (262, 136), (284, 140), (284, 188), (248, 206), (236, 222), (218, 250), (182, 258), (164, 226), (126, 200), (112, 160)]], r=34)
    B["foreB"].update(a=(150, 332))
    pole(s, "A", Rod((86, 46), (79, 110), (72, 160), (58, 260), (50, 318), (40, 392)), (72, 162), 11, 24, [[(0, 0), (60, 0), (62, 40), (75, 44), (95, 46), (118, 50), (130, 50), (146, 90), (142, 122), (114, 160), (104, 160), (98, 112), (62, 104), (40, 100), (28, 132), (0, 110)]],
         also=[((50, 318), 26)], second=(50, 318), z=5.4)
    B["foreB"].update(b=(50, 318), hold=[])


axe = [key(4, "out", x=-20, squat=40, K=(-30, 0, 0), F=(20, 0, 0), pelvis=2, body=10, curl=8, head=4, twist=-20, A=(-140, .7), T=196, grab=1),
       key(4, "io", x=-36, squat=16, pelvis=-6, body=-20, curl=-14, head=10, twist=-34, A=(-176, .95), T=236, face="shout"),
       key(3, "in", hit=True, x=110, squat=110, F=(150, 0, 0), K=(-30, 0, 40), pelvis=20, body=46, curl=24, head=-10, twist=26, A=(-316, .98), T=48),
       key(7, "out", x=116, squat=118, body=49, T=42),
       key(5, "io", x=40, squat=40, F=(50, 18, 0), K=(0, 0, 0), pelvis=4, body=14, curl=6, head=0, twist=0, A=(-240, .7), T=120, face=""),
       key(4, "io", x=6, squat=10, F=(0, 0, 0), body=4, curl=2, A=(-166, .64), T=170), rest(3)]
gore = [key(4, "out", x=-20, squat=50, K=(-20, 0, 0), F=(-30, 50, 30), pelvis=10, body=30, curl=16, head=24, A=(-120, .8), T=240, grab=0, B=(-60, .8), bow=(1, 1)),
        key(2, "in", F=(20, 0, 0), x=-26, squat=66, body=38, head=34, face="shout"),
        key(4, "io", F=(-30, 50, 30), body=34), key(2, "in", F=(20, 0, 0), x=-30, squat=80, body=44, curl=20, head=40),
        # 뒷발로 땅을 차고 달려든다
        key(3, "in", x=110, squat=70, K=(200, 60, 0), F=(20, 0, 50), pelvis=28, body=56, curl=10, head=46, A=(-100, .85), T=262, B=(-70, .9)),
        key(3, "lin", x=250, squat=66, K=(210, 0, 20), F=(330, 60, -10), body=60, head=50),
        key(2, "out", hit=True, x=340, squat=96, F=(410, 0, 0), K=(210, 0, 50), pelvis=30, body=62, curl=8, head=44),
        # 뿔에 걸어 쳐든다
        key(3, "out", x=360, squat=20, K=(240, 0, 50), pelvis=-4, body=-16, curl=-24, head=-30, twist=20, A=(-60, .8), T=220, B=(-40, .9)),
        key(6, "io", x=356, squat=26), key(5, "io", x=140, squat=34, F=(180, 40, 0), K=(120, 0, 0), pelvis=4, body=14, curl=6, head=0, twist=0, A=(-140, .7), T=190, B=(-70, .9), face=""), rest(4)]
bellow = [key(4, "out", x=-10, squat=10, F=(10, 110, -10), pelvis=-4, body=-10, curl=-6, head=4, A=(-160, .7), T=190),
          key(3, "in", hit=True, x=10, squat=76, F=(30, 0, 0), K=(-20, 0, 0), pelvis=8, body=30, curl=14, head=-20, A=(-140, .75), T=204, face="shout"),
          key(3, "io", squat=66, head=-8), key(4, "io", squat=76, head=-22), rest(6)]
give("minotaur", rig, attack=axe, blunt="attack", claw_attack_strong=gore, hex=bellow, cast="hex",
     buff=swell(dict(A=(-120, .7), T=200, grab=1), dict(A=(-176, .97), T=184, face="shout", head=-20), t=(4, 4, 7, 6)),
     debuff=sink(dict(A=(-140, .7), T=190, grab=1), dict(A=(-300, .7), T=150, grab=1, squat=80), t=(4, 7, 6, 6)))


# ── 메두시드: 머리의 뱀이 먼저 곤두서고, 똬리를 뒤로 눌렀다가 얼굴을 들이민다 ──
def rig(s):
    snakes(s, (160, 100), 92, n=7, r=26, gap=78)
    by(s)["head"].update(r=26, cut=[[(140, 70), (182, 70), (190, 110), (176, 146), (160, 152), (146, 130)]])


SKIRT = lambda x: dict(F=(x, 0, 0), K=(x, 0, 0))
glare = [key(4, "io", limb=26, cloth=-26, x=-20, body=4, curl=8, head=10, A=(0, .8), B=(10, .95)),
         key(4, "out", limb=-30, cloth=30, x=-90, squat=70, **SKIRT(-10), pelvis=20, body=-18, curl=-20, head=14, twist=-24, A=(-70, .8), B=(20, .95)),
         key(3, "in", hit=True, limb=22, cloth=-14, x=150, squat=70, **SKIRT(60), pelvis=18, body=36, curl=0, head=-26, twist=20, A=(-90, .85), B=(-10, .95), face="shout"),
         key(6, "out", limb=-12, cloth=14, x=158, squat=76, body=39),
         key(5, "io", limb=6, cloth=-6, x=30, squat=16, **SKIRT(16), pelvis=2, body=8, curl=2, head=0, twist=0, A=(-10, .9), B=(16, .97), face=""), rest(5)]
beckon = [key(4, "io", limb=24, cloth=-24, x=-34, squat=30, pelvis=8, body=-10, curl=-4, head=6, twist=-20, A=(-30, .7), B=(20, .95)),
          key(5, "out", hit=True, limb=-26, cloth=24, x=40, squat=16, **SKIRT(10), pelvis=4, body=14, curl=-12, head=-8, twist=26, A=(106, .95), B=(0, .95), z={"armA": 4.8}),
          key(3, "io", limb=18, cloth=-18, A=(92, .8)), key(4, "io", limb=-10, cloth=10, A=(110, .97)), rest(6)]
give("medusid", rig, attack=glare, curse="attack", hex=beckon, cast="hex",
     buff=swell(dict(limb=30, cloth=-30, A=(20, .6), B=(20, .95)), dict(limb=-34, cloth=34, A=(-100, .95), B=(30, .97), x=0, face="shout"), limb=24, cloth=-24),
     debuff=sink(dict(limb=-20, cloth=20, A=(-30, .8), B=(30, .95)), dict(limb=34, cloth=30, squat=70, K=(0, 0, 0), F=(0, 0, 0), A=(130, .5), B=(-6, .95), z={"armA": 4.8}), limb=40, cloth=36))


# ── 아레스의 사냥개: 납작 엎드렸다가 튀어 올라 문다. 문 채로 목을 턴다 ──
def rig(s):
    B = by(s)
    tail = B["tail13"]
    s["bones"] = [b for b in s["bones"] if b["name"] not in ("head0", "tail13")] + [
        bone("neck", "spine", (112, 300), (135, 212), 50, 2.8, "body", [(20, 165), (50, 180), (100, 222), (165, 218), (190, 190), (204, 215), (180, 250), (140, 300), (95, 322), (60, 300), (50, 250), (20, 235)]),
        bone("head0", "head", (135, 200), (230, 90), 70, 3, "neck", [(95, 0), (290, 0), (300, 140), (262, 205), (196, 202), (186, 188), (160, 218), (100, 218), (48, 185), (60, 110)]),
        bone("jaw", "jaw", (200, 140), (244, 186), 14, 3.1, "head0", [(190, 152), (202, 128), (220, 150), (236, 160), (246, 150), (264, 164), (258, 182), (240, 198), (222, 208), (200, 198), (188, 176)]), tail]


HOWL = [key(4, "io", squat=40, body=-8, head=18, neck=8, jaw=-12, tail=20),
        key(4, "out", hit=True, squat=0, body=8, head=-34, neck=-18, jaw=8, tail=-50),
        key(4, "io", head=-30, jaw=3), key(4, "io", head=-36, jaw=9), key(4, "io", squat=8, body=2, head=-6, neck=0, jaw=0, tail=-6), rest(4)]
bite = [key(4, "out", x=-60, squat=90, K=(-10, 0, 0), F=(-10, 0, 0), body=-12, head=-8, neck=16, jaw=-6, tail=24),
        key(2, "io", x=-68, squat=98, jaw=4, head=-16),
        key(3, "out", x=140, squat=-80, K=(200, 150, -20), F=(60, 50, 60), body=16, head=-14, neck=-8, jaw=12, tail=-60),
        key(2, "in", hit=True, x=270, squat=40, K=(300, 0, 0), F=(190, 0, 40), body=-14, head=0, neck=30, jaw=-22, tail=-20),
        # 물고 턴다
        key(3, "io", x=250, head=-22, neck=4, tail=30), key(3, "io", x=272, squat=54, head=8, neck=28, tail=-30), key(4, "io", x=246, head=-14, neck=6, tail=10),
        key(4, "io", x=90, squat=20, K=(100, 40, 0), F=(70, 0, 0), body=2, head=0, neck=0, jaw=0, tail=0), rest(4)]
give("ares_hound", rig, attack=loose(bite, "neck"), bite_attack="attack", cast=loose(HOWL, "neck"), power="cast",
     buff=loose(swell(dict(body=-8, curl=0, head=16, neck=6, jaw=-10, tail=16), dict(body=10, curl=0, head=-20, neck=-14, jaw=10, tail=-60, F=(0, 0, 0)), tail=-30) [:-1] + [key(3, "io", squat=6, head=-6, puff=1), rest(4)], "neck"),
     debuff=loose(sink(dict(head=-14, neck=-10, jaw=10, tail=30, face=""), dict(K=(0, 0, 0), F=(0, 0, 0), body=-14, curl=0, head=30, neck=20, jaw=-14, tail=80, squat=70))[:-1] + [key(3, "io", squat=40, head=14, body=-6), rest(5)], "neck"))


# ── 케르베로스: 머리 셋이 차례로 문다. 불을 뿜을 때는 셋이 함께 고개를 젖힌다 ──
def rig(s):
    drop(s, "head")
    by(s)["tail9"].update(role="ground", up="root")  # 앉은 뒷다리와 감긴 꼬리는 땅에 붙어 있다
    s["bones"] += [
        bone("neck1", "spine", (140, 262), (104, 192), 34, 1.6, "body"), bone("head1", "head", (104, 192), (40, 130), 40, 2, "neck1", [(10, 60), (120, 55), (134, 120), (128, 150), (96, 196), (60, 206), (10, 170)]),
        bone("neck2", "spine", (236, 262), (268, 192), 34, 1.8, "body"), bone("head2", "head", (268, 192), (330, 130), 40, 2.2, "neck2", [(258, 50), (350, 60), (365, 180), (330, 205), (290, 200), (254, 172), (240, 130)]),
        bone("jaw2", "jaw", (300, 160), (326, 192), 9, 2.3, "head2", [(294, 162), (303, 156), (312, 172), (326, 172), (342, 180), (334, 198), (318, 200), (300, 190)]),
        bone("neck0", "spine", (188, 270), (185, 172), 42, 2.6, "body"), bone("head0", "head", (185, 168), (185, 60), 44, 3, "neck0", [(144, 0), (232, 0), (238, 130), (212, 158), (160, 158), (134, 120)])]


NECKS = ("neck0", "neck1", "neck2", "jaw2")
maul = [key(4, "out", x=-40, squat=50, F=(-6, 0, 0), K=(-30, 0, 0), body=-14, curl=-8, twist=-20, neck0=-14, neck1=-16, neck2=-26, jaw2=10, tail=16),
        key(2, "io", x=-46, squat=56, neck2=-30),
        key(3, "in", hit=True, x=110, squat=50, F=(150, 0, 0), K=(20, 0, 10), pelvis=8, body=22, curl=8, twist=26, neck2=30, jaw2=-24, neck0=-20, neck1=-10, tail=-24),
        # 가운데와 왼쪽 머리가 잇달아 덮친다
        key(3, "in", x=130, squat=62, body=28, neck2=10, neck0=22, jaw2=-10, neck1=-20),
        key(3, "in", x=140, squat=66, body=32, twist=40, neck0=14, neck1=44, neck2=-4, tail=10),
        key(5, "io", neck1=36), key(4, "io", x=40, squat=20, F=(50, 30, 0), K=(0, 0, 0), pelvis=2, body=6, curl=0, twist=0, tail=0), rest(5)]
hell = [key(5, "io", x=-30, squat=30, K=(-20, 0, 0), body=-12, curl=-14, neck0=-10, neck1=16, neck2=-24, jaw2=-16, head=-12, puff=1.05, tail=20),
        key(3, "io", x=-36, body=-16, neck1=22, neck2=-30, puff=1.08),
        key(3, "in", hit=True, x=50, squat=84, F=(70, 0, 0), K=(-20, 0, 10), pelvis=6, body=24, curl=12, neck0=14, neck1=-10, neck2=18, jaw2=14, head=12, puff=1, tail=-30),
        key(3, "io", neck0=8, neck1=-2, neck2=24, body=27), key(3, "io", neck0=18, neck1=-14, neck2=14), key(3, "io", neck0=10, neck1=-4, neck2=22),
        key(4, "io", x=14, squat=20, F=(10, 0, 0), K=(0, 0, 0), pelvis=0, body=4, curl=0, head=0, tail=0), rest(5)]
bay = [key(4, "io", squat=44, body=10, curl=8, neck0=16, neck1=-10, neck2=14, F=(6, 60, 0), tail=20),
       key(3, "out", hit=True, squat=30, F=(10, 0, 0), body=-10, curl=-12, neck0=-6, neck1=20, neck2=-26, jaw2=12, head=-10, tail=-40),
       key(4, "io", neck0=-14, neck1=12, neck2=-18, tail=-10), key(4, "io", neck0=-2, neck1=22, neck2=-28, tail=-36), key(4, "io", squat=10, F=(0, 0, 0), body=0, curl=0, head=0, tail=0), rest(4)]
give("cerberus", rig, attack=loose(maul, *NECKS), bite_attack="attack", fire=loose(hell, *NECKS), power=loose(bay, *NECKS), hex="power", cast="power",
     buff=loose([key(4, "io", squat=40, body=10, neck0=14, neck1=-10, neck2=16, puff=.97, tail=16), key(4, "out", squat=0, body=-8, curl=-10, neck0=-10, neck1=24, neck2=-30, jaw2=12, puff=1.06, tail=-40), key(6, "io", neck1=18, neck2=-24), key(3, "io", squat=6, body=0, curl=0, puff=1, tail=0), rest(4)], *NECKS),
     debuff=loose([key(3, "out", x=-16, squat=16, body=-8, neck0=-14, neck1=16, neck2=-20, jaw2=8), key(6, "io", x=-6, squat=84, body=16, curl=14, neck0=16, neck1=-34, neck2=36, jaw2=-14, tail=50), key(6, "io", squat=90, neck0=19), key(4, "io", squat=40, body=8, curl=4, tail=10), rest(5)], *NECKS))


# ── 키마이라 새끼: 앞발을 모으고 부풀었다가 불을 토한다. 꼬리의 뱀이 따라 친다 ──
def rig(s):
    s["face"] = dict(mouth=(146, 172, 17), ink=(40, 14, 10))
    s["bones"] = [b for b in s["bones"] if b["name"] != "head0"] + [
        bone("mane", "spine", (130, 330), (130, 250), 80, 2.5, "body"), bone("head0", "head", (130, 235), (130, 80), 88, 3, "mane", [(0, 0), (190, 0), (206, 60), (208, 150), (190, 210), (150, 240), (90, 236), (40, 200), (16, 90)])]


puffs = [key(4, "io", x=-50, squat=84, K=(-20, 0, 0), F=(-20, 0, 0), body=-6, mane=3, head=8, puff=.95, tail=-20),
         key(4, "out", x=-40, squat=-50, F=(-30, 70, 10), K=(-20, 120, -20), body=16, mane=-12, head=-12, puff=1.1, tail=-44),
         key(3, "in", hit=True, x=150, squat=60, F=(150, 0, 0), K=(190, 0, 0), body=-10, mane=22, head=8, puff=1, tail=40, face="shout"),
         key(3, "io", x=160, squat=48, mane=14, head=0, tail=26), key(3, "io", x=152, squat=64, mane=24, head=9, tail=38), key(3, "io", squat=52, mane=16, head=1, tail=24),
         key(4, "io", x=50, squat=16, F=(50, 30, 0), K=(40, 60, 0), body=0, head=0, tail=0, face=""), rest(5)]
yowl = [key(4, "io", squat=34, body=-4, mane=5, head=9, tail=20),
        key(4, "out", hit=True, squat=-6, K=(-10, 80, -10), body=12, mane=-8, head=-12, tail=-34, face="shout"),
        key(4, "io", head=-7, tail=10), key(4, "io", head=-13, tail=-30), key(4, "io", K=(0, 0, 0), body=0, head=-4, tail=0, face=""), rest(4)]
give("chimera_cub", rig, attack=loose(puffs, "mane"), fire="attack", power=loose(yowl, "mane"), cast="power",
     buff=loose([key(4, "io", squat=40, mane=5, head=8, tail=24, puff=.95), key(4, "out", squat=-4, body=6, mane=-6, head=-8, tail=-44, puff=1.07, face="shout"), key(6, "io", tail=-20), key(3, "io", squat=6, head=0, puff=1, tail=0, face=""), rest(4)], "mane"),
     debuff=loose([key(3, "out", x=-14, squat=14, mane=-10, head=-10, tail=-20), key(6, "io", x=-4, squat=80, body=-8, mane=8, head=14, tail=50), key(6, "io", squat=88, head=18, tail=56), key(4, "io", squat=30, body=0, head=10, tail=10), rest(5)], "mane"))


# ── 그리핀 새끼: 날개를 쳐 떠올랐다가 앞발톱으로 내리긋는다 ──
def rig(s):
    free(s, "wing")
    by(s)["wing1"].update(a=(135, 250), r=46)  # 뿌리의 동그라미가 머리에 닿으면 부리 그림자가 따라 나온다
    by(s)["wing2"].update(a=(326, 288), r=32)


rake = [key(4, "io", x=-24, squat=60, F=(0, 0, 0), K=(-10, 0, 0), body=14, curl=6, head=8, wing=-34, A=(-20, .7), B=(-10, .7), tail=20),
        key(4, "out", x=60, squat=-110, F=(50, 130, 40), K=(40, 120, 40), body=-10, curl=-6, head=10, wing=30, A=(-60, .7), B=(-40, .7), tail=-40),
        key(1, "lin", x=80, squat=-112, wing=34),
        key(3, "in", hit=True, x=190, squat=-30, F=(290, 90, -30), K=(330, 130, -30), pelvis=-26, body=-24, curl=0, head=26, wing=6, A=(74, .99), B=(92, .99), tail=-10, z={"armA": 3.5, "armB": 3.4}),
        key(3, "out", x=230, squat=50, F=(230, 0, 0), K=(210, 0, 0), pelvis=6, body=20, curl=8, head=0, wing=-50, A=(20, .95), B=(36, .95), tail=20),
        key(5, "io", squat=56, wing=-42),
        key(4, "io", x=80, squat=-20, F=(70, 50, 10), K=(60, 40, 10), pelvis=0, body=4, curl=0, head=0, wing=16, A=(-10, .9), B=(-10, .9), tail=0), rest(4)]
cry = [key(4, "io", squat=36, body=12, curl=8, head=16, wing=-30, A=(0, .7), B=(0, .7)),
       key(4, "out", hit=True, squat=-6, K=(-6, 30, 10), body=-10, curl=-8, head=-16, wing=26, A=(60, .8), B=(70, .8), tail=-40),
       key(3, "io", wing=10), key(4, "io", wing=30, tail=-10), rest(5)]
give("griffin_cub", rig, attack=rake, claw_attack="attack", power=cry, cast="power",
     buff=swell(dict(wing=-36, A=(10, .7), B=(10, .7), tail=20), dict(squat=-60, F=(0, 50, 20), K=(0, 60, 20), wing=34, A=(40, .8), B=(50, .8), tail=-40), wing=-6, squat=-10, F=(0, 0, 0), K=(0, 0, 0)),
     debuff=sink(dict(wing=20, A=(-20, .8), B=(10, .8)), dict(wing=-52, A=(10, .9), B=(10, .9), squat=70, K=(0, 0, 0), F=(0, 0, 0), tail=40)))


# ── 하피: 날아올라 몸을 젖히고 두 발의 갈고리 발톱부터 내리꽂는다 ──
def rig(s):
    free(s, "wing")


def flap(*w):
    """날갯짓: 잇달아 위아래로"""
    return [key(3, "io", wing=q) for q in w]


swoop = [key(4, "io", x=-20, squat=20, F=(0, -10, 0), K=(0, -10, 0), body=10, curl=6, head=6, wing=-50, tail=14),
         key(4, "out", x=20, squat=-90, F=(20, 110, 10), K=(10, 110, 10), pelvis=-6, body=-6, head=8, wing=18, tail=-16),
         key(3, "in", hit=True, x=190, squat=-30, F=(330, 120, -50), K=(300, 70, -40), pelvis=-34, body=-22, curl=6, head=26, wing=30, tail=-34, face="shout"),
         key(3, "out", x=206, squat=-20, F=(330, 70, -30), K=(290, 30, -20), wing=-40),
         key(3, "io", squat=-36, F=(300, 90, -10), K=(260, 60, -10), pelvis=-20, wing=10),
         key(4, "io", x=80, squat=-30, F=(90, 50, 0), K=(70, 50, 0), pelvis=0, body=0, curl=0, head=0, wing=-30, tail=0, face=""), rest(4)]
dive = [key(4, "io", squat=36, F=(0, -10, 0), K=(0, -10, 0), body=12, curl=8, head=10, wing=-56),
        key(4, "out", x=-40, squat=-150, F=(-30, 170, 10), K=(-40, 170, 10), body=-10, curl=-8, head=0, wing=22, tail=-10),
        key(3, "io", x=-50, squat=-170, F=(-20, 210, 10), K=(-30, 210, 10), wing=-20), key(3, "io", x=-56, squat=-190, F=(-20, 230, 0), K=(-30, 230, 0), pelvis=20, body=30, head=20, wing=32),
        # 날개를 접고 떨어진다
        key(3, "in", x=140, squat=-90, F=(220, 160, -30), K=(190, 130, -20), pelvis=-20, body=0, head=20, wing=40),
        key(2, "out", hit=True, x=260, squat=30, F=(420, 30, -40), K=(390, 0, -30), pelvis=-36, body=-20, curl=10, head=30, wing=36, tail=-30, face="shout"),
        key(6, "out", x=268, squat=40, wing=-46), key(4, "io", x=110, squat=-50, F=(120, 70, 0), K=(100, 70, 0), pelvis=0, body=0, curl=0, head=0, wing=14, tail=0, face=""), rest(5)]
shriek = [key(4, "io", squat=20, body=8, curl=8, head=12, wing=-46, tail=10),
          key(4, "out", hit=True, squat=-40, F=(10, 60, 10), K=(-6, 60, 10), body=-8, curl=-8, head=-10, wing=20, tail=-20, face="shout"), *flap(-10, 24, 6), rest(5)]
give("harpy", rig, attack=swoop, claw_attack="attack", claw_attack_strong=dive, cast=shriek,
     buff=swell(dict(wing=-50), dict(squat=-50, F=(0, 60, 0), K=(0, 60, 0), wing=24, tail=-20), wing=-10, squat=-20, F=(0, 20, 0), K=(0, 20, 0)),
     debuff=sink(dict(wing=16), dict(wing=-64, squat=60, F=(0, 0, 0), K=(0, 0, 0), tail=30)))


# ── 깃털 하피: 날개를 접은 채 껑충 뛰어 긴 다리로 두 번 걷어찬다 ──
kick = [key(4, "out", x=-24, squat=90, K=(-20, 0, 0), F=(0, 0, 0), pelvis=8, body=22, curl=12, head=-4, wing=-10),
        key(3, "out", x=60, squat=-60, K=(20, 90, 40), F=(100, 170, 10), pelvis=-10, body=-10, curl=-10, head=10, wing=34),
        key(1, "lin", x=76, squat=-66, F=(100, 180, 10)),
        key(2, "in", hit=True, x=150, squat=-60, K=(80, 120, 50), F=(350, 230, -70), pelvis=-30, body=-32, curl=-8, head=28, wing=52),
        key(3, "io", x=166, squat=-40, K=(90, 80, 50), F=(340, 190, -60), wing=40),
        # 발톱을 내리그으며 착지한다
        key(3, "in", x=200, squat=76, K=(130, 0, 20), F=(270, 0, 0), pelvis=8, body=24, curl=12, head=-8, wing=-14),
        key(5, "out", x=204, squat=84), key(4, "io", x=70, squat=20, K=(50, 40, 0), F=(80, 0, 0), pelvis=0, body=6, curl=0, head=0, wing=6), rest(4)]
caw = [key(4, "io", squat=40, body=14, curl=12, head=16, wing=-12), key(4, "out", hit=True, squat=-10, body=-10, curl=-10, head=-16, wing=44), *flap(20, 48, 30), rest(5)]
give("fly_harpy", None, attack=kick, claw_attack="attack", cast=caw,
     buff=swell(dict(wing=-10), dict(squat=-60, F=(10, 60, 10), K=(-10, 80, 20), wing=56), squat=0, F=(0, 0, 0), K=(0, 0, 0), wing=24),
     debuff=sink(dict(wing=30, face=""), dict(wing=-14)))


# ── 스팀팔로스의 새: 바위를 움켜쥔 채 청동 깃을 칼처럼 후려친다 ──
def rig(s):
    drop(s, "ground")
    free(s, "wing")
    s["bones"] += [bone("rock", "skirt", (230, 470), (230, 474), 60, -3, "root", [(150, 600), (190, 580), (196, 600), (250, 614), (262, 596), (262, 546), (284, 540), (276, 496), (300, 476), (330, 500), (344, 520), (372, 560), (376, 700), (100, 707), (120, 640)])]
    leg(s, "A", (190, 390), (184, 455), (208, 530), (220, 570), 28, -.8, reach=4)
    leg(s, "B", (245, 390), (290, 450), (338, 490), (350, 500), 24, -.9, reach=4)


gust = [key(4, "io", x=-30, squat=50, pelvis=-8, body=-20, curl=-6, head=4, wing=26, tail=-16),
        key(3, "io", x=-36, squat=56, body=-26, wing=36, twist=-20),
        key(3, "in", hit=True, x=80, squat=60, pelvis=14, body=34, curl=10, head=-14, wing=-56, twist=20, tail=24),
        key(6, "out", x=86, squat=66, body=38, wing=-66), key(4, "io", x=20, squat=10, pelvis=2, body=2, curl=0, head=0, wing=16, twist=0, tail=0), rest(5)]
# 고개를 틀어 노려보며 쇳소리를 낸다
screech = [key(4, "io", squat=30, body=10, curl=8, head=18, wing=-20, tail=10), key(4, "out", hit=True, x=30, squat=10, body=-8, curl=-16, head=-26, wing=26, tail=-14),
           *flap(8, 28, 10), rest(5)]
preen = [key(4, "io", squat=44, body=16, curl=10, head=24, wing=-30), key(4, "out", hit=True, squat=-14, body=-12, curl=-8, head=-12, wing=34), *flap(22, 38, 24), rest(5)]
give("stymphalian_bird", rig, attack=gust, slash="attack", hex=screech, cast="hex", power=preen,
     buff=swell(dict(wing=-26, head=20), dict(wing=36, squat=-10)), debuff=sink(dict(wing=20, face=""), dict(x=0, K=(0, 0, 0), F=(0, 0, 0), wing=-60, body=30, squat=56, tail=20)))


# ── 거대 개미: 큰턱을 벌렸다가 온몸으로 내리찍으며 다문다 ──
def rig(s):
    B = by(s)
    B["head0"].update(a=(190, 205), up="neck", cut=[[(30, 85), (150, 80), (172, 92), (200, 96), (250, 92), (262, 130), (256, 262), (226, 264), (222, 190), (190, 196), (130, 184), (110, 130), (70, 160), (44, 262), (28, 262)]])
    i = s["bones"].index(B["head0"])
    s["bones"].insert(i, bone("neck", "spine", (175, 260), (188, 205), 34, 2.4, "body"))
    s["bones"][i + 2:i + 2] = [bone("pinA", "jaw", (190, 112), (240, 10), 16, 3.2, "head0", [(172, 120), (168, 60), (190, 20), (230, 0), (285, 0), (250, 40), (214, 60), (202, 122)]),
                               bone("pinB", "jaw", (268, 118), (330, 30), 16, 3.1, "head0", [(246, 92), (284, 84), (298, 60), (310, 34), (308, 0), (340, 0), (340, 60), (300, 110), (262, 136), (248, 128)])]


ANT = ("neck", "pinA", "pinB")
snap = [key(4, "io", x=-40, squat=-10, body=-20, curl=-10, neck=-8, pinA=-14, pinB=12, limb=14, tail=16),
        key(2, "io", x=-46, squat=-14, body=-24, pinA=-17, pinB=15),
        key(3, "in", hit=True, x=130, squat=20, body=34, curl=10, neck=24, pinA=16, pinB=-16, limb=-16, tail=-26),
        key(6, "out", x=136, squat=24, body=37, pinA=13, pinB=-13), key(4, "io", x=40, squat=6, body=6, curl=0, limb=0, tail=0), rest(4)]
quake = [key(5, "io", x=-30, squat=30, body=10, curl=8, neck=10, pinA=8, pinB=-8, limb=-10, tail=-14),
         key(5, "out", x=-50, squat=-60, body=-30, curl=-14, neck=-14, pinA=-18, pinB=16, limb=24, tail=26),
         key(3, "io", x=-56, squat=-66, body=-34, limb=28),
         key(3, "in", hit=True, x=150, squat=40, body=48, curl=14, neck=28, pinA=17, pinB=-17, limb=-24, tail=-40),
         key(2, "out", squat=26, body=42), key(6, "out", squat=40, body=50), key(4, "io", x=50, squat=6, body=8, curl=0, limb=0, tail=0), rest(5)]
click = [key(4, "io", squat=10, body=-8, neck=-8, pinA=-14, pinB=12, limb=16), key(3, "in", hit=True, body=8, neck=12, pinA=15, pinB=-15, limb=-10),
         key(3, "io", neck=0, pinA=-12, pinB=10, limb=12), key(3, "in", neck=10, pinA=15, pinB=-15, limb=-8), key(4, "io", body=2, limb=0), rest(5)]
give("giant_ant", rig, attack=loose(snap, *ANT), blunt="attack", blunt_strong=loose(quake, *ANT), cast=loose(click, *ANT),
     buff=loose([key(4, "io", squat=24, body=10, neck=12, pinA=8, pinB=-8, limb=-14, puff=.96), key(4, "out", squat=-20, body=-10, neck=-14, pinA=-16, pinB=14, limb=24, puff=1.05, tail=14), key(6, "io", limb=14), key(3, "io", squat=0, body=0, limb=0, puff=1, tail=0), rest(4)], *ANT),
     debuff=loose([key(3, "out", x=-14, body=-10, neck=-10, limb=10), key(6, "io", x=0, squat=30, body=22, curl=14, neck=26, pinA=8, pinB=-8, limb=-30, tail=-20), key(6, "io", neck=30, limb=-34), key(4, "io", squat=10, body=8, curl=4, limb=-8, tail=0), rest(5)], *ANT))


# ── 불게: 집게를 딱딱거리며 옆걸음질하다가 두 집게를 잇달아 내지르며 불을 뿜는다 ──
def rig(s):
    s["bones"] += [bone("nipA", "jaw", (84, 104), (138, 50), 14, 5.6, "foreA", [(80, 96), (108, 90), (128, 64), (142, 38), (146, 60), (128, 110), (104, 140), (84, 120)]),
                   bone("nipB", "jaw", (256, 134), (202, 108), 14, 4.6, "foreB", [(198, 98), (214, 116), (246, 126), (262, 124), (264, 146), (240, 160), (214, 136), (198, 116)])]


NIP = ("nipA", "nipB", "limb4", "limb6", "limb7", "limb9", "limb10")
STEP = dict(limb6=16, limb7=-14, limb9=14, limb10=-14)
PETS = {n: -v for n, v in STEP.items()}
spit = [key(4, "io", x=-40, squat=30, body=-14, twist=-20, A=(200, .6), B=(-164, .7), nipA=24, nipB=-20, limb=10, **STEP),
        key(3, "io", x=-46, squat=44, body=-20, nipA=30, nipB=-26),
        key(3, "in", hit=True, x=90, squat=24, body=18, twist=26, A=(118, .97), B=(-256, .97), nipA=-10, nipB=10, limb=-14, **PETS),
        key(3, "io", x=96, squat=30, body=14, nipA=16, nipB=-14, A=(124, .9), B=(-262, .9)), key(3, "in", x=100, body=20, nipA=-10, nipB=10, A=(114, .98), B=(-252, .98)),
        key(4, "io", x=30, squat=10, body=2, twist=0, A=(170, .85), B=(-184, .85), limb=0), rest(4)]
blaze = [key(4, "io", x=-20, squat=60, body=10, A=(150, .5), B=(-160, .5), nipA=-8, nipB=8, limb=-12, puff=.96, **PETS),
         key(5, "out", x=-40, squat=-50, body=-18, curl=-8, A=(204, .98), B=(-192, .98), nipA=34, nipB=-30, limb=22, puff=1.06, **STEP),
         key(4, "io", x=-46, squat=-56, body=-22, A=(210, .98), B=(-186, .98), nipA=38, nipB=-34),
         key(3, "in", hit=True, x=130, squat=56, body=30, curl=8, A=(86, .97), B=(-286, .97), nipA=-10, nipB=10, limb=-26, puff=1, **PETS),
         key(2, "out", squat=40, body=26), key(6, "out", squat=54, body=31), key(5, "io", x=40, squat=12, body=4, curl=0, A=(160, .85), B=(-190, .85), limb=0), rest(5)]
shell = [key(3, "io", x=-8, squat=16, body=-6, A=(170, .8), B=(-170, .8), nipA=20, nipB=-16),
         key(4, "out", hit=True, x=-20, squat=74, body=8, curl=6, twist=10, A=(134, .46), B=(-138, .5), nipA=-10, nipB=10, limb=-22),
         key(4, "io", squat=68, x=-14), key(4, "io", squat=78, x=-20), key(4, "io", squat=20, x=0, body=0, curl=0, twist=0, A=(170, .8), B=(-174, .8), limb=0), rest(4)]
give("fire_crab", rig, attack=loose(spit, *NIP), fire="attack", fire_strong=loose(blaze, *NIP), guard=loose(shell, *NIP), cast="guard",
     buff=loose([key(4, "io", squat=40, body=6, A=(150, .55), B=(-160, .55), nipA=-8, nipB=8, limb=-14, puff=.96), key(4, "out", squat=-20, body=-6, A=(196, .97), B=(-190, .97), nipA=30, nipB=-26, limb=18, puff=1.05),
                 key(3, "in", nipA=-10, nipB=10), key(3, "out", nipA=26, nipB=-22), key(3, "io", squat=0, body=0, A=(178, .9), B=(-170, .9), limb=0, puff=1), rest(4)], *NIP),
     debuff=loose([key(3, "out", x=-20, squat=10, body=-10, A=(200, .8), B=(-170, .8), limb=14), key(6, "io", x=-10, squat=70, body=16, curl=10, A=(100, .6), B=(-284, .8), nipA=20, nipB=-20, limb=-30), key(6, "io", squat=76, body=19), key(4, "io", squat=20, body=4, curl=0, A=(160, .8), B=(-190, .8), limb=0), rest(5)], *NIP))


# ── 뱀 무리: 똬리는 땅에 두고 목을 S 자로 뒤로 당겼다가 튀어 나간다 ──
def behind(s):
    """목을 모두 똬리 뒤로 보낸다. 몸통이 목 뒤를 메우지 않아 고개를 크게 움직여도 빈 조각이 남지 않는다"""
    for b in s["bones"]:
        b["z"] -= 10


def neck(s, n, a, j, tip, r, z, up, skull, *throat, **k):
    """목 하나와 머리 하나. 목은 휘고 머리뼈는 휘지 않는다"""
    s["bones"] += [bone("neck" + n, "spine", a, j, r, z, up, *throat), bone("head" + n, "head", j, tip, k.get("rh", r), z + .1, "neck" + n, skull)]


def rig(s):
    s["face"] = {}
    s["trunk"] = ((190, 230), (190, 560), 140)
    s["bones"] = [bone("low", "spine", (110, 400), (110, 270), 62, 1, "body", [(48, 300), (60, 240), (110, 190), (150, 172), (190, 195), (215, 235), (170, 262), (158, 290), (160, 330), (120, 390), (60, 360)]),
                  bone("mid", "spine", (150, 225), (270, 140), 40, .9, "low", [(190, 205), (215, 235), (270, 190), (300, 120), (290, 60), (235, 110), (246, 130), (215, 200)], [(156, 290), (165, 262), (215, 235), (270, 190), (285, 172), (294, 182), (262, 222), (215, 262), (170, 284)])]
    neck(s, "0", (278, 120), (200, 60), (186, 190), 40, 1.2, "mid", [(120, 88), (190, 78), (232, 90), (250, 128), (232, 178), (204, 218), (178, 218), (142, 190), (114, 140)],
         [(290, 130), (300, 90), (280, 40), (230, 5), (170, 0), (125, 30), (116, 80), (130, 116), (160, 84), (200, 78), (230, 60), (250, 110)], rh=50)
    behind(s)


COIL = ("low", "mid", "neck0")
fang = [key(4, "io", x=-14, squat=6, body=-6, curl=-4, low=-12, mid=-6, neck0=-16, head=10),
        key(4, "io", x=-26, squat=12, body=-10, curl=-6, low=-18, mid=-12, neck0=-24, head=14),
        key(3, "in", hit=True, x=150, squat=10, body=14, curl=4, low=8, mid=14, neck0=82, head=-152),
        key(3, "io", low=2, mid=6, neck0=70, head=-126), key(4, "io", low=8, mid=12, neck0=80, head=-146),
        key(4, "io", x=24, squat=4, body=2, curl=0, low=2, mid=0, neck0=0, head=0), rest(4)]
hiss = [key(4, "io", body=6, low=8, mid=-6, neck0=24, head=-20), key(4, "out", hit=True, squat=-6, body=-4, curl=-3, low=-10, mid=-6, neck0=-20, head=12),
        key(4, "io", body=4, low=8, neck0=20, head=-18), key(4, "io", body=-3, low=-6, neck0=-10, head=8), rest(6)]
give("snake", rig, attack=loose(fang, *COIL), bite_attack="attack", hex=loose(hiss, *COIL), cast="hex",
     buff=loose([key(4, "io", squat=20, body=4, low=8, mid=6, neck0=12, puff=.93), key(4, "out", squat=-10, body=-4, low=-10, mid=-10, neck0=-16, head=8, puff=1.08), key(6, "io", low=-6, neck0=10, head=-10), key(3, "io", squat=0, body=0, low=0, head=0, puff=1), rest(4)], *COIL),
     debuff=loose([key(3, "out", x=-16, body=-6, low=-8, neck0=-14, head=6), key(6, "io", x=0, squat=20, body=10, curl=6, low=16, mid=16, neck0=44, head=-124, puff=.93), key(6, "io", low=19, neck0=48, head=-132), key(4, "io", squat=8, body=3, curl=0, low=4, neck0=10, head=-20, puff=1), rest(5)], *COIL))


# ── 히드라 머리: 목만 솟은 거대한 아가리. 가라앉으며 S 자로 휘었다가 덮어씌우듯 문다 ──
SWAY = ("spine0", "spine1")
gulp = [key(4, "io", x=-20, squat=40, body=-10, spine0=-16, spine1=14, head=8),
        key(4, "io", x=-36, squat=70, body=-18, curl=-8, spine0=-20, spine1=16, head=14, puff=.95),
        key(3, "in", hit=True, x=80, squat=20, body=26, curl=10, spine0=26, spine1=20, head=-4, puff=1.05),
        key(3, "io", x=84, spine1=8, head=-14), key(4, "io", x=80, squat=34, spine1=20, head=6), key(4, "io", x=20, squat=10, body=4, curl=0, spine0=0, spine1=0, head=0, puff=1), rest(4)]
retch = [key(4, "io", x=-10, squat=50, body=-6, spine0=14, spine1=-12, head=-10, puff=.93),
         key(4, "out", x=-24, squat=-20, body=-14, spine0=-18, spine1=-10, head=-14, puff=1.08),
         key(3, "in", hit=True, x=46, squat=30, body=14, spine0=20, spine1=14, head=12, puff=.97),
         key(3, "io", head=4, spine1=20), key(3, "io", head=16, spine1=8), key(3, "io", head=6, spine1=18), key(4, "io", x=10, squat=8, body=2, spine0=0, spine1=0, head=0, puff=1), rest(4)]
roar = [key(4, "io", squat=40, spine0=12, spine1=10, head=10, puff=.95), key(4, "out", hit=True, squat=-20, body=-6, spine0=-12, spine1=-14, head=-12, puff=1.06),
        key(3, "io", spine1=-6, head=-2), key(3, "io", spine1=-16, head=-16), key(3, "io", spine1=-6, head=-4), rest(6)]
give("hydra_head", None, attack=loose(gulp, *SWAY), bite_attack="attack", acid_spray=loose(retch, *SWAY), hex=roar, cast="hex",
     buff=loose([key(4, "io", squat=50, body=4, spine0=10, spine1=-14, puff=.93), key(4, "out", squat=-30, body=-4, spine0=-14, spine1=16, head=-10, puff=1.09), key(6, "io", spine0=10, spine1=-10), key(3, "io", squat=0, body=0, head=0, puff=1), rest(4)], *SWAY),
     debuff=loose([key(3, "out", x=-16, body=-10, spine0=-12, head=-12), key(6, "io", x=0, squat=80, body=16, spine0=24, spine1=20, head=24, puff=.95), key(6, "io", squat=86, spine1=26), key(4, "io", squat=20, body=4, spine0=4, spine1=0, head=6, puff=1), rest(5)], *SWAY))
SET["greek_hydra_head"][1]["hex"][-1] = rest(6)


# ── 라미아: 꼬리가 먼저 말려 올라가고, 허리를 S 자로 젖혔다가 독을 뿜는다 ──
def rig(s):
    B = by(s)
    B["foreA"]["cut"] = [[(138, 128), (170, 132), (212, 148), (234, 200), (222, 210), (204, 192), (190, 170), (160, 158), (138, 150)]]
    B["skirt"]["cut"] = [[(0, 410), (56, 410), (84, 452), (130, 452), (250, 520), (250, 640), (0, 640)], [(142, 352), (180, 330), (290, 330), (290, 450), (128, 440), (126, 402)]]
    B["tail1"].update(up="skirt", a=(110, 420), b=(150, 200), r=40, cut=[[(30, 180), (60, 160), (138, 150), (160, 158), (190, 172), (212, 210), (216, 260), (180, 310), (140, 350), (124, 400), (130, 450), (84, 450), (78, 400), (92, 340), (150, 280), (176, 230), (160, 195), (130, 190), (80, 210), (58, 264), (34, 240)]])


spew = [key(4, "io", tail=-26, x=-16, body=8, curl=8, head=10, A=(10, .6)),
        key(4, "out", tail=-40, x=-80, squat=50, **SKIRT(-6), pelvis=20, body=-22, curl=-20, head=16, twist=-20, A=(-60, .7)),
        key(3, "in", hit=True, tail=24, x=130, squat=60, **SKIRT(40), pelvis=16, body=38, curl=0, head=-22, twist=18, A=(-80, .9), face="shout"),
        key(6, "out", tail=10, x=136, squat=66, body=42), key(4, "io", tail=0, x=26, squat=12, **SKIRT(10), pelvis=2, body=6, curl=2, head=0, twist=0, A=(0, .7), face=""), rest(5)]
flood = [key(5, "io", tail=20, x=20, squat=60, body=22, curl=16, head=18, pelvis=4, A=(30, .6)),
         key(5, "out", tail=-50, x=-100, squat=20, **SKIRT(-10), pelvis=24, body=-30, curl=-26, head=10, twist=-26, A=(-110, .9)),
         key(4, "io", tail=-56, x=-106, squat=24, body=-34),
         key(3, "in", hit=True, tail=34, x=170, squat=90, **SKIRT(50), pelvis=22, body=50, curl=4, head=-26, twist=24, A=(-90, .97), face="shout"),
         key(3, "io", x=166, body=44, head=-18), key(3, "io", x=174, body=52, head=-28), key(4, "io", x=166, body=46, head=-18, tail=20),
         key(5, "io", tail=0, x=30, squat=16, **SKIRT(14), pelvis=2, body=8, curl=2, head=0, twist=0, A=(0, .7), face=""), rest(5)]
lure = [key(4, "io", tail=-20, x=-30, squat=20, pelvis=8, body=-10, curl=-6, head=8, twist=-16, A=(-10, .6)),
        key(5, "out", hit=True, tail=16, x=36, squat=16, pelvis=4, body=14, curl=-10, head=-8, twist=24, A=(100, .95), z={"armA": 4}), key(3, "io", A=(88, .8), tail=6), key(4, "io", A=(104, .97), tail=18), rest(6)]
give("lamia", rig, attack=spew, acid_spray="attack", acid_spray_strong=flood, hex=lure, cast="hex",
     buff=swell(dict(tail=24, A=(20, .6)), dict(tail=-46, A=(-100, .95), x=0, face="shout"), tail=-30),
     debuff=sink(dict(tail=-16, A=(-30, .8)), dict(tail=40, squat=70, K=(0, 0, 0), F=(0, 0, 0), A=(110, .5), z={"armA": 4}), tail=44))


# ── 히드라: 머리마다 따로 노린다. 하나가 물면 다음 머리가 잇달아 덮친다 ──
TOPS = [(160, 30), (175, 8), (215, 12), (242, 45), (236, 72), (225, 104), (205, 130), (194, 100), (188, 75), (165, 55)]
TOPN = [(95, 60), (110, 20), (150, 0), (170, 4), (166, 55), (150, 62), (145, 90), (165, 140), (192, 180), (200, 215), (160, 215), (110, 130)]
MIDS = [(248, 125), (262, 110), (290, 125), (318, 145), (314, 165), (314, 200), (290, 218), (280, 190), (262, 165), (248, 150)]
MIDN = [(165, 90), (200, 82), (240, 90), (264, 110), (250, 150), (230, 135), (208, 140), (212, 172), (200, 178), (175, 140)]
LOWS = [(72, 168), (90, 148), (120, 160), (146, 185), (138, 215), (140, 242), (110, 238), (90, 214), (72, 192)]
LOWN = [(18, 110), (40, 76), (75, 68), (100, 82), (140, 140), (165, 175), (150, 182), (110, 140), (85, 110), (72, 110), (70, 135), (88, 150), (72, 192), (45, 165)]


def coil(s, k=1.0):
    """땅에 붙은 똬리 위로 몸을 세운다. k 는 그림 크기의 배"""
    f = lambda p: (p[0] * k, p[1] * k)
    s["trunk"] = (f((235, 225)), f((205, 480)), 90 * k)
    s["bones"] = [bone("spine0", "spine", f((240, 325)), f((242, 250)), 46 * k, 1, "body", [f(q) for q in ((196, 335), (182, 292), (158, 256), (140, 216), (150, 200), (225, 195), (250, 230), (264, 300), (262, 335))]), bone("spine1", "spine", f((242, 250)), f((200, 185)), 44 * k, .95, "spine0", [f(q) for q in ((138, 218), (148, 194), (172, 196), (178, 226), (160, 258))],
                  mend=[[f(q) for q in ((152, 200), (228, 192), (256, 262), (252, 300), (194, 300), (164, 256))]])]  # 목이 꺾여도 몸통과 벌어지지 않게 밑에 겹친다
    P = lambda p: [f(q) for q in p]
    neck(s, "T", f((185, 200)), f((165, 32)), f((230, 60)), 34 * k, 2, "spine1", P(TOPS), P(TOPN))
    neck(s, "M", f((200, 180)), f((250, 135)), f((312, 165)), 30 * k, 2.4, "spine1", P(MIDS), P(MIDN))
    neck(s, "L", f((160, 190)), f((80, 170)), f((130, 225)), 34 * k, 2.8, "spine1", P(LOWS), P(LOWN))


HYD = ("spine0", "spine1", "neckT", "neckM", "neckL")


def hydra(more=(), k=1.0, w=1.0):
    """히드라 셋이 나눠 쓰는 동작. more 는 더 돋은 머리들, w 는 사나움"""
    N = HYD + tuple(more)
    e = lambda a, b: {n: (a if i % 2 else b) * w for i, n in enumerate(more)}
    S = lambda keys: loose(keys, *N)
    # 독: 머리들이 뒤로 젖혀졌다가 하나씩 앞으로 튀어 나가며 뱉는다
    acid = S([key(4, "io", x=-10, puff=0.95, body=-6, spine0=-6, spine1=-8, neckT=-14 * w, neckM=-16 * w, neckL=10, head=8, **e(-12, 12)),
              key(3, "io", x=-16, puff=0.93, body=-10, spine0=-10, neckT=-22 * w, neckM=-24 * w, neckL=16, head=12),
              key(3, "in", hit=True, x=50, puff=0.94, body=12, curl=2, spine0=10, spine1=10, neckM=2, neckT=-14, neckL=-8, head=-36, **e(16, -6)),
              key(3, "in", x=60, puff=0.93, body=16, neckT=14 * w, neckM=-8, head=-40, **e(-4, 20)),
              key(3, "in", x=66, puff=0.91, body=16, neckL=-34 * w, neckT=12, neckM=2, head=-36, **e(18, 4)),
              key(4, "io", neckL=-24, neckM=8, **e(6, 12)), key(4, "io", x=16, puff=0.98, body=2, curl=0, spine0=0, spine1=0, head=0), rest(5)])
    flood = S([key(5, "io", x=-10, puff=0.88, body=4, curl=2, spine0=6, spine1=8, neckT=18, neckM=14, neckL=-16, head=10, **e(12, -12)),
               key(5, "out", x=-40, puff=1.06, body=-12, curl=-3, spine0=-8, spine1=-6, neckT=-26 * w, neckM=-34 * w, neckL=26 * w, head=-14, **e(-22, 22)),
               key(4, "io", x=-46, puff=1.07, body=-16, neckM=-40 * w, neckL=32 * w, **e(-28, 28)),
               key(3, "in", hit=True, x=90, puff=0.88, body=20, curl=5, spine0=13, spine1=14, neckT=12 * w, neckM=0, neckL=-30 * w, head=-44, **e(24, 10)),
               key(3, "io", neckT=2, neckM=10, head=-34, **e(10, 24)), key(3, "io", neckT=14, neckM=-6, neckL=-18, head=-46, **e(26, 6)), key(4, "io", neckT=4, neckM=8, neckL=-32, **e(10, 20)),
               key(5, "io", x=24, puff=0.97, body=4, curl=0, spine0=1, spine1=0, head=0), rest(5)])
    roar = S([key(4, "io", puff=0.93, body=6, spine0=5, neckT=14, neckM=16, neckL=-12, head=10, **e(10, -10)),
              key(4, "out", hit=True, x=6, puff=1.04, body=-6, spine0=-6, spine1=-8, neckT=-18 * w, neckM=-22 * w, neckL=22 * w, head=-14, **e(-18, 18)),
              key(4, "io", neckT=-4, neckM=-26, neckL=12, head=-6, **e(-6, 24)), key(4, "io", neckT=-20, neckM=-10, neckL=24, head=-14, **e(-20, 8)), key(4, "io", x=0, puff=0.99, body=0, spine0=0, spine1=0, head=0), rest(4)])
    lull = S([key(5, "io", body=6, spine0=6, neckT=16, neckM=-18, neckL=14, head=8, **e(14, -14)), key(3, "io", hit=True, x=20, body=8, puff=0.97, neckT=-14, neckM=18, neckL=-18, head=-8, **e(-14, 14)),
              key(5, "io", body=4, neckT=14, neckM=-12, neckL=12, head=6, **e(12, -12)), key(4, "io", x=4, body=2, puff=0.99, spine0=0, head=0), rest(5)])
    buff = S([key(4, "io", puff=0.91, body=4, spine0=5, neckT=16, neckM=18, neckL=-18, head=8, **e(14, -14)), key(4, "out", puff=1.05, body=-4, spine0=-5, neckT=-18, neckM=-26, neckL=26, head=-14, **e(-22, 22)),
              key(6, "io", neckT=-10, neckM=-18, neckL=18, **e(-12, 14)), key(3, "io", puff=1.0, body=0, spine0=0, head=0), rest(4)])
    fall = S([key(3, "out", x=-16, puff=0.98, body=-8, spine0=-6, neckT=-14, neckM=-20, neckL=16, head=-10, **e(-14, 14)), key(6, "io", x=0, puff=0.87, body=12, curl=4, spine0=10, spine1=10, neckT=34, neckM=26, neckL=-40, head=20, **e(28, -24)),
              key(6, "io", puff=0.86, neckT=38, neckL=-44, head=24), key(4, "io", puff=0.96, body=2, curl=0, spine0=3, spine1=0, head=6), rest(5)])
    return dict(attack=acid, acid_spray="attack", acid_spray_strong=flood, power=roar, hex=lull, cast="hex", buff=buff, debuff=fall)


def rig(s):
    coil(s)
    behind(s)


give("hydra", rig, **hydra())


def rig(s):
    coil(s)
    by(s)["spine0"]["cut"].append([(196, 162), (250, 160), (292, 190), (296, 250), (280, 300), (262, 300), (250, 230), (225, 195)])
    by(s)["neckM"]["cut"].append([(232, 160), (252, 158), (264, 222), (240, 222)])
    chip(s, [(252, 150), (270, 156), (300, 184), (298, 222), (264, 222)])
    neck(s, "A", (120, 150), (80, 60), (112, 100), 26, 1.6, "spine1", [(56, 50), (72, 28), (106, 28), (122, 70), (118, 92), (112, 116), (86, 112), (70, 85)])
    neck(s, "C", (225, 130), (240, 62), (312, 90), 26, 1.5, "spine1", [(232, 50), (255, 33), (290, 36), (322, 65), (314, 85), (300, 108), (285, 100), (275, 82), (250, 72), (236, 70)])
    s["bones"].append(bone("flame", "cloth", (175, 285), (110, 225), 14, 2.7, "spine0", [(84, 214), (108, 238), (140, 242), (138, 226), (160, 244), (184, 290), (176, 304), (150, 284), (112, 246)]))
    behind(s)


give("hydra_p1", rig, **hydra(("neckA", "neckC"), w=1.15))


def rig(s):
    coil(s, .956)
    by(s)["spine0"]["cut"].append([(215, 185), (262, 185), (285, 215), (290, 290), (262, 310), (240, 290), (238, 222)])
    for n in ("neckL", "headL"):
        by(s)[n]["z"] += .4
    neck(s, "A", (110, 140), (72, 60), (50, 90), 24, 1.6, "spine1", [(26, 40), (50, 28), (82, 40), (88, 64), (80, 100), (50, 104), (36, 80)])
    neck(s, "C", (235, 130), (252, 80), (298, 64), 22, 1.5, "spine1", [(246, 60), (262, 40), (300, 38), (304, 60), (296, 98), (272, 102), (252, 84)])
    neck(s, "B", (180, 200), (130, 105), (168, 165), 26, 2.6, "spine1", [(128, 100), (150, 94), (184, 104), (182, 130), (172, 180), (150, 184), (138, 140)])
    s["bones"].append(bone("flame", "cloth", (170, 275), (110, 222), 14, 2.7, "spine0", [(94, 222), (104, 206), (126, 224), (140, 210), (176, 250), (182, 280), (168, 292), (140, 276), (110, 240)]))
    neck(s, "D", (95, 180), (62, 188), (25, 225), 14, 3.4, "neckL", [(0, 190), (20, 166), (50, 162), (72, 180), (60, 215), (50, 245), (30, 240)])
    neck(s, "E", (240, 260), (268, 205), (300, 245), 22, 2.2, "spine1", [(260, 196), (282, 190), (314, 206), (308, 236), (292, 262), (276, 250), (268, 225)])
    behind(s)


give("hydra_p2", rig, **hydra(("neckA", "neckC", "neckB", "neckE", "neckD"), w=1.3))


# ── 메두사: 머리의 뱀이 먼저 곤두선다. 한 발 물러서며 활을 세워 당기고, 저주할 때는 얼굴을 들이민다 ──
def rig(s):
    drop(s, "thigh", "shin", "foot", "skirt")
    B = by(s)
    B["head"].update(cut=[[(138, 78), (160, 68), (184, 74), (190, 110), (178, 126), (180, 146), (150, 150), (146, 118)]])
    snakes(s, (152, 90), 104, n=9, r=24, gap=62, at=.42)
    B["foreB"].update(b=(222, 298))
    leg(s, "A", (128, 285), (106, 420), (72, 578), (50, 632), 24, -1.5)
    leg(s, "B", (180, 285), (212, 440), (232, 566), (246, 612), 20, -1)
    B = by(s)
    B["thighB"]["clone"] = [([(114 - w, 328), (114 + w, 328), (112 + w, 384), (112 - w, 384)], d) for w, d in ((20, (70, -35)), (19, (82, -10)), (17, (93, 35)), (15, (104, 72)), (13, (110, 96)))]  # 치마 뒤의 넓적다리: 앞다리 살갗을 옮겨 잇는다
    s["bones"] += [bone("drape", "cloth", (180, 290), (280, 540), 40, -.6, "body", [(196, 330), (212, 330), (232, 390), (270, 430), (312, 470), (316, 560), (300, 590), (268, 600), (256, 560), (244, 500), (212, 450), (190, 420), (170, 350)]),
                   bone("veil", "cloth", (150, 330), (220, 500), 30, -1.2, "body", [(130, 370), (170, 350), (200, 440), (206, 508), (180, 490), (150, 440)])]
    BOW = [(0, 312), (28, 302), (64, 304), (106, 318), (136, 326), (160, 322), (180, 308), (204, 304), (232, 296), (236, 284), (262, 274), (280, 256), (292, 220), (304, 196), (330, 184), (336, 194), (312, 206), (300, 232), (290, 264), (268, 288), (246, 296), (232, 306), (204, 316), (188, 328), (168, 338), (130, 340), (96, 330), (60, 316), (26, 316), (8, 324)]
    thing(s, "bow", "T", "B", (224, 298), (332, 190), BOW, z=4.6, mends={"thighA": [[(88, 306), (160, 316), (160, 345), (88, 330)]], "drape": [[(170, 300), (215, 296), (215, 335), (170, 340)]]})
    R = Rod((272, 388), (148, 222))
    thing(s, "arrow", "U", "A", (146, 220), (272, 388), R.strip(0, 208, 3), [(258, 366), (268, 366), (276, 390), (262, 382)], z=4.4, thick=1.5, mends={"drape": [R.strip(10, 130, 6)]})
    s["bones"].append(dict(by(s)["bow"], name="longbow", copy="bow", hidden=True, cut=[], mend=[]))
    cord(s, "longbow", (5, 317), (331, 189), color=(206, 196, 150))


AIM = {"bow": True, "longbow": False}
GONE = {**AIM, "arrow": True}
pierce = [key(3, "io", limb=30, cloth=-30, x=-10, squat=26, K=(-20, 0, 0), body=8, curl=6, head=6, twist=-16, A=(60, .6), U=70, B=(60, .8), T=170),
          # 뒤로 물러서며 겨눈다
          key(4, "out", hide=AIM, limb=-24, cloth=24, x=-30, squat=50, K=(-90, 0, 0), F=(30, 0, 0), pelvis=-4, body=-10, curl=-8, head=6, twist=26, A=(96, .34), U=91, B=(92, .97), T=205, pull=1, bow=(-1, 1)),
          key(3, "io", limb=-30, cloth=30, x=-36, squat=54, body=-13, A=(94, .26)),
          key(1, "out", hide=GONE, hit=True, limb=26, cloth=-26, x=-24, body=-6, A=(-70, .7), pull=0, face="shout"),
          key(6, "out", limb=8, cloth=-8, x=-20, A=(-90, .85), T=200, twist=18), key(4, "io", hide={}, limb=0, cloth=0, x=0, squat=16, F=(6, 0, 0), K=(-10, 20, 0), pelvis=0, body=2, curl=0, head=0, twist=0, A=(14, .6), U=50, B=(30, .9), T=150, bow=(1, 1), face=""), rest(4)]
# 돌로 굳히는 눈
NOCK = {"arrow": True}
stare = [key(4, "io", hide=NOCK, limb=34, cloth=-34, x=-16, squat=40, K=(-30, 0, 0), body=14, curl=18, head=26, twist=-20, A=(30, .5), U=40, B=(20, .9), T=140),
         key(4, "out", limb=-40, cloth=40, x=-26, squat=30, body=-6, curl=-6, head=12, twist=-26, A=(-40, .8), U=20, B=(50, .9), T=150),
         key(2, "in", hit=True, limb=30, cloth=20, x=70, squat=70, F=(100, 0, 0), K=(-30, 0, 30), pelvis=10, body=30, curl=-6, head=-14, twist=24, A=(-80, .9), U=-20, B=(-20, .9), T=110, face="shout"),
         key(3, "io", limb=-10, cloth=34, x=76, squat=74, body=33), key(3, "io", limb=26, cloth=6), key(4, "io", limb=0, cloth=24),
         key(4, "io", limb=0, cloth=0, x=30, squat=24, F=(40, 20, 0), K=(0, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, A=(14, .6), U=40, B=(16, .95), T=136, face=""), rest(4)]
writhe = [key(4, "io", hide=NOCK, limb=26, cloth=-26, squat=36, body=12, curl=14, head=18, A=(40, .5), U=60, B=(30, .8), T=150),
          key(4, "out", hit=True, limb=-40, cloth=40, x=-10, squat=6, body=-12, curl=-14, head=-12, twist=16, A=(-110, .9), U=-60, B=(120, .9), T=220, face="shout"),
          key(3, "io", limb=20, cloth=-10), key(3, "io", limb=-34, cloth=34), key(3, "io", limb=0, cloth=0, body=-4, head=-4, A=(-60, .8), U=-10, B=(70, .9), T=170), rest(5)]
give("medusa", rig, attack=pierce, projectile="attack", curse=stare, hex=stare, power=writhe, cast="hex",
     buff=swell(dict(hide=NOCK, limb=30, cloth=-30, A=(40, .5), U=60, B=(30, .85), T=150), dict(limb=-44, cloth=44, A=(-70, .9), U=-20, B=(140, .92), T=230, face="shout"), limb=24, cloth=-20),
     debuff=sink(dict(hide=NOCK, limb=-24, cloth=24, A=(-30, .8), U=10, B=(40, .9), T=150), dict(limb=40, cloth=36, A=(120, .4), U=30, B=(10, .95), T=120), limb=46, cloth=44))


# ── 고르곤: 발톱으로 두 번 할퀸다. 뱀이 꿈틀한 다음에야 몸이 튀어 나간다 ──
def rig(s):
    B = by(s)
    drop(s, "skirt")
    B["head"].update(cut=[[(120, 76), (142, 66), (164, 76), (168, 112), (156, 140), (130, 140), (118, 112)]])
    B["foreA"].update(b=(24, 205), cut=[[(0, 130), (48, 128), (54, 176), (44, 200), (66, 226), (60, 256), (34, 246), (10, 200), (0, 170)]])
    B["foreB"].update(b=(256, 200), cut=[[(228, 170), (250, 140), (284, 136), (284, 180), (262, 226), (222, 254), (196, 252), (198, 230), (236, 214)]])
    B["armA"]["bow"] = -1
    B["thighA"]["mend"] = [[(84, 300), (138, 300), (124, 440), (70, 440)]]
    B["thighB"]["mend"] = [[(148, 300), (200, 300), (208, 440), (158, 440)]]
    snakes(s, (142, 82), 98, n=9, r=24, gap=58, at=.44)
    s["bones"] += [bone("kilt", "cloth", (140, 300), (140, 410), 60, -.5, "body", [(78, 296), (112, 270), (196, 280), (214, 390), (204, 400), (166, 420), (136, 432), (116, 420), (66, 404), (70, 350)])]


CLAWS = {"armA": 5, "armB": 4.6}
slashes = [key(4, "io", limb=30, cloth=-30, x=-24, squat=50, K=(-44, 0, 0), F=(16, 0, 0), pelvis=6, body=18, curl=12, head=4, twist=-30, A=(-110, .8), B=(60, .5)),
           key(3, "in", z=CLAWS, limb=-30, cloth=24, x=90, squat=64, F=(150, 30, -12), K=(-44, 0, 40), pelvis=12, body=30, curl=6, head=-8, twist=10, A=(-190, .97), B=(-60, .8), bow=(-1, 1), face="shout"),
           key(2, "in", hit=True, limb=-10, cloth=6, x=140, squat=84, F=(190, 0, 0), K=(0, 0, 46), body=40, curl=16, twist=36, A=(-300, .97), B=(-100, .9)),
           # 이어서 왼손을 올려 긋는다
           key(2, "io", x=150, squat=70, body=26, twist=10, A=(-320, .8), B=(20, .8)),
           key(3, "out", limb=30, cloth=-24, x=170, squat=40, body=-2, curl=-14, head=-12, twist=-30, B=(150, .97), A=(-370, .8)),
           key(5, "io", limb=10, cloth=-6, squat=44, body=2, B=(158, .92)), key(4, "io", z={}, limb=0, cloth=0, x=60, squat=24, F=(70, 24, 0), K=(10, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, A=(-404, .6), B=(70, .6), bow=(1, 1), face=""), key(0, A=(-44, .6)), rest(4)]
petrify = [key(4, "io", limb=34, cloth=-34, x=-10, squat=50, K=(-30, 0, 0), body=18, curl=20, head=28, A=(-90, .5), B=(100, .5)),
           key(4, "out", limb=-40, cloth=40, x=-20, squat=20, body=-10, curl=-14, head=8, A=(-120, .9), B=(120, .9)),
           key(2, "in", hit=True, limb=26, cloth=30, x=60, squat=76, F=(90, 0, 0), K=(-30, 0, 30), pelvis=10, body=32, curl=-4, head=-16, twist=10, A=(-96, .96), B=(-30, .9), face="shout"),
           key(3, "io", limb=-14, cloth=40, x=66, body=35), key(3, "io", limb=26, cloth=4), key(4, "io", limb=-6, cloth=26),
           key(4, "io", limb=0, cloth=0, x=24, squat=20, F=(30, 20, 0), K=(0, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, A=(-60, .65), B=(60, .6), face=""), rest(4)]
howl = [key(4, "io", limb=26, cloth=-26, squat=50, body=20, curl=18, head=22, A=(40, .5), B=(-30, .5), z=CLAWS),
        key(4, "out", hit=True, limb=-44, cloth=44, squat=14, K=(-20, 0, 0), F=(16, 0, 0), body=-14, curl=-16, head=-18, A=(-118, .97), B=(118, .97), face="shout"),
        key(3, "io", limb=24, cloth=-12, squat=20), key(3, "io", limb=-36, cloth=36, squat=12), key(4, "io", limb=0, cloth=0, F=(0, 0, 0), K=(0, 0, 0), body=-2, curl=0, head=0, A=(-70, .75), B=(72, .7), face=""), rest(4)]
GOR = dict(attack=slashes, claw_attack="attack", curse=petrify, hex=petrify, power=howl, cast="power",
     buff=swell(dict(limb=30, cloth=-30, A=(-30, .5), B=(40, .5)), dict(limb=-44, cloth=44, A=(-140, .9), B=(140, .9), face="shout"), limb=26, cloth=-20),
     debuff=sink(dict(limb=-24, cloth=24, A=(-80, .8), B=(80, .8)), dict(limb=40, cloth=36, A=(-160, .42), B=(-190, .42), z=CLAWS), limb=46, cloth=44))
give("gorgon", rig, **GOR)
# 본모습: 더 낮게, 더 멀리. 마지막에는 두 손을 함께 내리찍는다
frenzy = [*slashes[:5],
          key(3, "in", limb=-40, cloth=36, x=250, squat=100, F=(300, 0, 0), K=(120, 0, 50), pelvis=18, body=48, curl=20, head=-12, twist=6, A=(-298, .97), B=(66, .97)),
          key(5, "io", limb=-20, cloth=10, squat=106, body=51), key(4, "io", z={}, limb=0, cloth=0, x=90, squat=30, F=(110, 24, 0), K=(40, 0, 0), pelvis=2, body=10, curl=2, head=0, twist=0, A=(-404, .6), B=(70, .6), bow=(1, 1), face=""), key(0, A=(-44, .6)), rest(4)]
give("gorgon_p1", rig, **{**GOR, "attack": frenzy})


# ── 스킬라: 허리에 돋은 개들이 차례로 물어뜯고, 여인은 두 팔을 휘둘러 몰아댄다 ──
def dogs(s, *d):
    """허리의 개 머리: (이름, 목, 코끝, 굵기, 앞뒤, 다각형)"""
    s["bones"] += [bone("dog" + n, "limb", a, b, r, z, "body", *p) for n, a, b, r, z, *p in d]


def rig(s):
    drop(s, "limb", "head")
    B = by(s)
    sea = [(0, 310), (60, 304), (110, 316), (160, 338), (200, 330), (232, 306), (280, 304), (320, 330), (350, 312), (386, 300), (400, 286), (440, 306), (484, 320), (484, 370), (440, 396), (370, 380), (300, 356), (260, 346), (190, 372), (120, 380), (60, 400), (20, 390), (0, 360)]
    s["bones"] += [bone("sea", "ground", (240, 330), (240, 380), 30, 1, "root", sea),
                   bone("head", "head", (240, 96), (240, 30), 50, 3, "body", [(176, 30), (200, 0), (300, 0), (316, 60), (322, 110), (330, 180), (300, 184), (296, 130), (276, 110), (276, 200), (258, 200), (250, 100), (214, 96), (222, 180), (200, 200), (196, 130), (184, 150), (172, 160), (172, 90)])]
    dogs(s, ("A", (180, 200), (148, 192), 16, 1.6, [(144, 180), (170, 180), (200, 196), (200, 210), (160, 204), (146, 196)]),
         ("B", (190, 232), (110, 216), 24, 1.8, [(102, 200), (130, 200), (180, 206), (200, 230), (180, 250), (140, 246), (112, 252), (104, 228)]),
         ("D", (170, 296), (98, 296), 22, 1.7, [(86, 286), (120, 264), (140, 276), (150, 300), (170, 296), (160, 320), (120, 316), (104, 324), (90, 302)]),
         ("C", (196, 262), (146, 272), 28, 2.2, [(130, 248), (160, 240), (200, 246), (206, 280), (180, 300), (150, 304), (134, 276)]),
         ("E", (300, 214), (352, 196), 22, 1.6, [(300, 196), (330, 176), (358, 178), (362, 222), (330, 222), (300, 230)]),
         ("F", (300, 262), (380, 254), 28, 2, [(296, 240), (322, 228), (350, 236), (388, 244), (386, 264), (374, 292), (340, 282), (306, 286)]))
    s["bones"] += [bone("armt1", "tail", (130, 400), (120, 560), 25, -1, "body"), bone("armt2", "spine", (200, 400), (210, 600), 25, -1, "body"), bone("armt3", "tail", (330, 400), (370, 560), 25, -1.2, "body")]


DOG = tuple("dog" + c for c in "ABCDEF")


def bark(keys):
    """개들은 몸보다 크게 문다"""
    return loose([{n: v * 1.6 if n in DOG else v for n, v in k.items()} for k in keys], *DOG)


pack = [key(4, "io", x=-30, squat=16, body=-10, curl=-10, head=6, twist=-24, A=(-150, .9), B=(170, .9), dogA=-14, dogB=-20, dogC=-16, dogD=14, dogE=24, dogF=28, tail=20, spine=-14),
        key(3, "io", x=-40, squat=20, body=-16, dogE=30, dogF=36, dogB=-26, dogC=-22),
        # 앞의 두 마리가 먼저, 뒤의 개들이 이어 문다
        key(3, "in", hit=True, x=90, squat=20, body=24, curl=6, head=-6, twist=26, A=(-250, .95), B=(84, .98), dogE=-10, dogF=-26, dogB=10, dogC=16, tail=-26, spine=20, face="shout"),
        key(3, "in", x=100, dogE=-34, dogF=6, dogA=20, dogB=-14, dogD=-20), key(3, "in", x=106, body=28, dogF=-30, dogE=4, dogC=-14, dogB=20, dogD=12),
        key(4, "io", dogF=-6, dogE=-16, dogC=8), key(4, "io", x=30, squat=8, body=4, curl=0, head=0, twist=0, A=(-140, .85), B=(140, .9), tail=0, spine=0, face=""), rest(4)]
devour = [key(5, "io", x=-10, squat=30, body=16, curl=14, head=16, A=(-60, .6), B=(70, .6), dogA=16, dogB=20, dogC=14, dogD=-14, dogE=-18, dogF=-20, tail=-24, spine=20, puff=.96),
          key(5, "out", x=-40, squat=-50, body=-18, curl=-16, head=-10, A=(-166, .98), B=(166, .98), dogA=-24, dogB=-30, dogC=-24, dogD=24, dogE=34, dogF=38, tail=34, spine=-26, puff=1.05, face="shout"),
          key(3, "io", x=-46, squat=-54, body=-21, dogB=-36, dogF=44),
          key(3, "in", hit=True, x=170, squat=20, body=38, curl=14, head=-8, twist=20, A=(-280, .97), B=(66, .97), dogA=20, dogB=16, dogC=20, dogD=-16, dogE=-30, dogF=-34, tail=-36, spine=30, puff=1),
          key(3, "in", dogE=6, dogF=4, dogB=-14, dogC=-10), key(3, "in", x=176, body=42, dogE=-34, dogF=-38, dogB=20, dogC=18), key(4, "io", dogE=-12, dogF=-14),
          key(5, "io", x=50, squat=10, body=6, curl=0, head=0, twist=0, A=(-150, .85), B=(140, .9), tail=0, spine=0, face=""), rest(5)]
croon = [key(4, "io", squat=20, body=8, curl=10, head=12, twist=-14, A=(-80, .6), B=(90, .6), dogB=14, dogF=-14, dogE=10, tail=-14, spine=14),
         key(4, "out", hit=True, x=20, squat=-6, body=6, curl=-12, head=-8, twist=14, A=(-150, .97), B=(104, .97), dogA=-14, dogB=-22, dogC=-16, dogD=16, dogE=24, dogF=26, tail=20, spine=-20, face="shout"),
         key(3, "io", dogB=-6, dogF=6, B=(94, .85)), key(4, "io", dogB=-20, dogF=22, dogC=8, B=(108, .97)), key(4, "io", x=0, squat=0, body=2, curl=0, head=0, twist=0, A=(-130, .88), B=(130, .92), tail=0, spine=0, face=""), rest(4)]
SCY = dict(hex=bark(croon), cast="hex",
     buff=bark([key(4, "io", squat=40, body=10, curl=12, head=10, A=(-60, .6), B=(70, .6), dogB=16, dogC=12, dogF=-18, dogE=-12, tail=-20, puff=.96), key(4, "out", squat=-30, body=-10, curl=-12, head=-12, A=(-160, .97), B=(160, .97), dogA=-20, dogB=-28, dogC=-20, dogD=20, dogE=30, dogF=34, tail=30, spine=-20, puff=1.05, face="shout"), key(6, "io", dogB=-14, dogF=18, tail=16), key(3, "io", squat=0, body=0, curl=0, head=0, puff=1, A=(-124, .9), B=(130, .95), tail=0, spine=0, face=""), rest(4)]),
     debuff=bark([key(3, "out", x=-20, body=-10, head=-14, A=(-140, .8), B=(140, .8), dogB=-16, dogF=18, face="pain"), key(6, "io", x=0, squat=26, body=24, curl=22, head=28, A=(-60, .6), B=(40, .7), dogA=-10, dogB=-34, dogC=-30, dogD=-24, dogE=34, dogF=36, tail=24, spine=20), key(6, "io", squat=30, body=27), key(4, "io", squat=14, body=6, curl=4, head=4, A=(-110, .85), B=(110, .9), tail=0, spine=0, face=""), rest(5)]))
give("scylla", rig, attack=bark(pack), slash="attack", slash_strong=bark(devour), **SCY)


# 본모습: 바다가 소용돌이치고, 얼굴이 통째로 덮쳐 문다
def rig(s):
    drop(s, "limb")
    by(s)["head0"].update(r=80, cut=[[(56, 20), (100, 0), (260, 0), (298, 26), (290, 70), (240, 110), (232, 170), (214, 196), (150, 196), (130, 170), (120, 110), (76, 70)]])
    sea = [(0, 330), (50, 340), (100, 350), (150, 340), (200, 326), (250, 344), (290, 320), (330, 306), (357, 312), (357, 640), (0, 640)]
    s["bones"].append(bone("sea", "ground", (180, 360), (180, 420), 30, 1, "root", sea))
    dogs(s, ("A", (140, 226), (100, 226), 18, 1.6, [(92, 216), (118, 214), (140, 226), (130, 240), (100, 236)]),
         ("B", (124, 256), (62, 254), 22, 1.8, [(52, 238), (80, 234), (120, 240), (124, 268), (90, 272), (60, 278)]),
         ("D", (110, 318), (48, 318), 22, 1.7, [(38, 306), (70, 294), (90, 300), (110, 320), (96, 336), (60, 344), (40, 324)]),
         ("C", (128, 290), (90, 300), 24, 2.2, [(80, 284), (100, 270), (134, 274), (130, 306), (108, 326), (86, 310)]),
         ("E", (236, 244), (272, 226), 20, 1.6, [(230, 226), (256, 214), (282, 214), (280, 252), (250, 262), (232, 256)]),
         ("F", (240, 290), (302, 284), 26, 2, [(228, 270), (252, 262), (284, 268), (304, 276), (300, 314), (272, 306), (236, 312)]))


maw = [key(4, "io", x=-30, squat=30, body=-14, curl=-10, head=10, twist=-20, A=(-70, .8), B=(60, .7), dogA=-14, dogB=-22, dogC=-16, dogD=14, dogE=26, dogF=30, puff=1.04),
       key(3, "io", x=-40, squat=34, body=-20, head=16, dogB=-30, dogF=38, A=(-84, .85)),
       key(3, "in", hit=True, x=120, squat=20, body=30, curl=16, head=14, twist=24, A=(70, .97), B=(100, .97), z={"armA": 5}, dogE=-16, dogF=-30, dogB=14, dogC=16, puff=1),
       key(3, "in", x=126, head=30, dogE=-36, dogF=8, dogB=-14, dogD=-20), key(3, "in", x=136, body=36, head=16, dogF=-34, dogE=4, dogC=-14, dogD=10),
       key(4, "io", dogF=-10, dogE=-14), key(4, "io", x=36, squat=8, body=6, curl=0, head=0, twist=0, A=(0, .9), B=(30, .95), z={}), rest(4)]
rage = [key(4, "io", squat=40, body=10, curl=10, head=10, A=(20, .7), B=(-10, .7), dogB=14, dogF=-14, puff=.95),
        key(4, "out", hit=True, squat=-30, body=-8, curl=-10, head=-10, A=(-80, .97), B=(84, .97), dogA=-20, dogB=-30, dogC=-20, dogD=20, dogE=30, dogF=34, puff=1.06),
        key(3, "io", head=-2, dogB=-10, dogF=12), key(4, "io", head=-12, dogB=-28, dogF=30), key(4, "io", squat=0, body=0, curl=0, head=0, puff=1, A=(-40, .93), B=(40, .95)), rest(4)]
give("scylla_p1", rig, attack=bark(maw), slash="attack", hex=bark(rage), cast="hex",
     buff=bark([key(4, "io", squat=40, body=8, curl=10, head=8, A=(10, .7), B=(0, .7), dogB=16, dogF=-16, puff=.95), key(4, "out", squat=-30, body=-6, curl=-8, head=-8, A=(-110, .95), B=(110, .95), dogA=-20, dogB=-28, dogE=28, dogF=32, puff=1.07), key(6, "io", dogB=-14, dogF=16), key(3, "io", squat=0, body=0, curl=0, head=0, puff=1, A=(-40, .93), B=(40, .95)), rest(4)]),
     debuff=bark([key(3, "out", x=-20, body=-10, head=-10, A=(-60, .85), B=(60, .85), dogB=-16, dogF=18), key(6, "io", x=0, squat=50, body=20, curl=18, head=22, A=(-6, .9), B=(6, .9), dogB=-34, dogC=-30, dogD=-24, dogE=34, dogF=36), key(6, "io", squat=56, body=23), key(4, "io", squat=10, body=4, curl=2, head=4, A=(-20, .95), B=(20, .95)), rest(5)]))




# ── 카론: 배 위에 서서 노를 젓는다. 배는 몸이 기우는 쪽으로 흔들리고 노깃이 물 밑에서 솟아 후려친다 ──
def rig(s):
    drop(s, "skirt")
    B = by(s)
    s["bones"] += [bone("robe", "cloth", (160, 280), (160, 490), 60, -.6, "body", [(80, 300), (100, 270), (210, 270), (216, 300), (226, 380), (224, 490), (190, 494), (150, 516), (120, 480), (100, 500), (60, 500), (56, 480), (76, 400)])]
    boat = [(0, 530), (90, 526), (102, 552), (180, 548), (240, 530), (280, 508), (286, 490), (300, 490), (311, 540), (300, 640), (100, 640), (0, 560)]
    leg(s, "A", (120, 320), (112, 420), (112, 500), (118, 552), 20, -1.5)
    by(s)["footA"].update(z=.5, cut=[boat], hold=[((10, 548), (30, 590), 16)])  # 배는 발에 붙어 발목과 함께 기운다
    leg(s, "B", (200, 320), (194, 420), (194, 500), (204, 542), 20, -1.2)
    B["armB"]["cut"] = [[(200, 150), (228, 166), (238, 180), (238, 296), (214, 296), (206, 220)]]
    pole(s, "B", Rod((299, 0), (280, 42), (264, 80), (254, 102), (240, 130), (222, 170), (200, 218), (190, 240), (178, 264), (165, 295), (145, 335), (118, 390), (95, 440), (76, 485), (56, 540), (38, 580), (15, 625)), (248, 114), 5, 14, also=[((190, 239), 20)], second=(190, 239), behind={"robe": ((180, 260), (72, 490)), "footA": ((60, 530), (14, 620))}, z=4.7)
    B["foreA"].update(b=(190, 239), cut=[[(88, 190), (116, 176), (146, 200), (166, 222), (196, 226), (206, 240), (194, 256), (172, 254), (148, 240), (120, 250), (92, 244)]])


def sway(g, up=0):
    """배가 흔들린다: 두 발목을 함께 돌리면 발에 붙은 배도 기운다"""
    return dict(F=(0, up, g), K=(0, up, g))


row = [key(4, "io", x=-16, squat=26, pelvis=-5, body=-14, curl=-10, head=8, twist=-20, B=(110, .6), T=128, grab=1, cloth=14, **sway(-4)),
       key(3, "io", x=-24, squat=32, pelvis=-6, body=-19, T=114, cloth=18, **sway(-6)),
       key(3, "in", hit=True, x=34, squat=30, pelvis=7, body=30, curl=14, head=-10, twist=30, B=(96, .9), T=240, cloth=-26, face="shout", **sway(7)),
       key(3, "out", x=40, body=34, T=228, B=(88, .9), cloth=-10), key(4, "io", x=36, squat=26, body=26, T=236, **sway(-2)),
       key(4, "io", x=8, squat=10, pelvis=-2, body=4, curl=2, head=0, twist=0, B=(98, .55), T=176, cloth=6, face="", **sway(1)), rest(5)]
toll = [key(4, "io", x=-10, squat=20, pelvis=-3, body=12, curl=16, head=16, twist=-20, A=(10, .5), B=(94, .5), T=158, cloth=10, **sway(-3)),
        key(5, "out", hit=True, x=16, squat=14, pelvis=4, body=10, curl=-6, head=2, twist=26, A=(88, .97), z={"armA": 5}, cloth=-14, face="shout", **sway(3)),
        key(4, "io", A=(80, .86), pelvis=1, head=10, **sway(-1)), key(4, "io", A=(92, .97), pelvis=4, head=4, **sway(2)), rest(6)]
bar = [key(4, "io", x=-10, squat=14, pelvis=-4, body=-6, B=(110, .5), T=150, grab=1, cloth=8, **sway(-2)),
       key(4, "out", hit=True, x=-18, squat=40, pelvis=-5, body=14, curl=16, head=14, twist=16, B=(116, .66), T=108, cloth=-16, **sway(-5)), key(6, "io", squat=44, pelvis=-2, body=17, **sway(-3)),
       key(4, "io", x=-4, squat=12, body=4, curl=2, head=2, twist=0, pelvis=0, B=(94, .5), T=150, cloth=0, **sway(1)), rest(5)]
# 노 밑동으로 배 바닥을 찍어 물결을 일으킨다
knell = [key(4, "io", x=-10, squat=0, pelvis=-4, body=-8, curl=-10, head=-6, B=(140, .85), T=160, grab=1, cloth=16, **sway(-4)),
         key(3, "io", squat=-14, body=-11, B=(150, .97), **sway(-5, 14)),
         key(3, "in", hit=True, x=10, squat=46, pelvis=6, body=26, curl=18, head=4, B=(74, .7), T=156, cloth=-24, face="shout", **sway(5)),
         key(3, "io", head=14, **sway(-4)), key(4, "io", squat=38, **sway(3)), key(4, "io", x=0, squat=8, pelvis=0, body=4, curl=2, head=0, B=(94, .5), cloth=0, face="", **sway(-1)), rest(5)]
give("charon", rig, attack=row, curse=knell, guard=bar, hex=toll, cast="hex",
     buff=swell(dict(B=(90, .5), T=156, grab=1, cloth=12, squat=34, **sway(3)), dict(B=(150, .97), T=164, cloth=-26, squat=-6, face="shout", **sway(-4)), cloth=-12, **sway(2)),
     debuff=sink(dict(x=-8, B=(90, .6), T=150, cloth=10, **sway(-5)), dict(x=4, pelvis=0, squat=44, B=(80, .6), T=140, grab=1, cloth=-10, **sway(4))))


# ── 포세이돈의 사도: 산호 지팡이를 크게 휘둘러 파도를 몰아친다 ──
def rig(s):
    drop(s, "skirt")
    B = by(s)
    s["bones"] += [bone("kilt", "cloth", (126, 310), (136, 450), 40, -.5, "body", [(92, 300), (165, 300), (192, 400), (188, 470), (172, 440), (136, 456), (128, 440), (100, 494), (84, 456), (92, 400)]),
                   bone("rag", "cloth", (180, 250), (190, 440), 12, -1.4, "body", [(166, 250), (184, 230), (196, 330), (190, 400), (176, 340)])]
    leg(s, "A", (62, 320), (62, 420), (32, 560), (36, 612), 30, -1.5)
    leg(s, "B", (136, 320), (146, 440), (156, 550), (196, 588), 26, -1, mend=[[(112, 310), (164, 310), (168, 480), (130, 480)]])
    pole(s, "B", Rod((236, 8), (222, 110), (206, 208), (194, 336)), (206, 208), 9, 20, [[(192, 20), (271, 0), (271, 112), (238, 134), (230, 176), (222, 196), (204, 196), (208, 134), (190, 104)]], z=4.7)


surge = [key(4, "out", x=-26, squat=50, K=(-50, 0, 0), F=(16, 0, 0), pelvis=4, body=10, curl=10, head=6, twist=-20, B=(-40, .7), T=220, A=(40, .7), cloth=10),
         key(4, "io", x=-40, squat=24, pelvis=-8, body=-20, curl=-16, head=8, twist=-34, B=(-168, .97), T=232, A=(70, .8), cloth=16, face="shout"),
         key(3, "in", hit=True, x=100, squat=104, F=(140, 0, 0), K=(-50, 0, 40), pelvis=18, body=42, curl=18, head=-10, twist=28, B=(-282, .98), T=66, A=(-60, .8), cloth=-34),
         key(6, "out", x=108, squat=112, body=46, T=60, cloth=16), key(4, "io", x=40, squat=36, F=(50, 20, 0), K=(0, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, B=(-310, .8), T=140, A=(0, .9), cloth=6, face=""), key(0, B=(50, .8)), rest(4)]
tide = [key(4, "io", x=-10, squat=36, body=14, curl=12, head=12, twist=-16, B=(40, .7), T=176, A=(10, .6), cloth=12),
        key(4, "out", hit=True, x=16, squat=16, F=(30, 0, 0), K=(-20, 0, 0), body=-8, curl=-10, head=-10, twist=24, B=(126, .97), T=172, A=(98, .97), z={"armA": 4.9}, cloth=-26, face="shout"),
        key(4, "io", T=180, A=(88, .9), cloth=-10), key(4, "io", T=168, A=(102, .97), cloth=-22), rest(5)]
give("poseidon_apostle", rig, attack=surge, blunt="attack", hex=tide, cast="hex",
     buff=swell(dict(B=(40, .7), T=174, A=(20, .6), cloth=12), dict(B=(150, .97), T=178, A=(-70, .9), cloth=-30, face="shout"), cloth=-14),
     debuff=sink(dict(B=(50, .8), T=180, A=(-20, .9), cloth=10), dict(B=(44, .62), T=168, A=(110, .5), z={"armA": 4.9}, cloth=-8)))


# ── 에리니에스: 날개를 쳐 떠올랐다가 채찍을 어깨 너머로 넘겨 내리친다 ──
def chip(s, *polys):
    """그림에 딸려 온 빛 조각이나 틈: 몸과 함께 움직이면 지저분하므로 떼어 숨긴다"""
    s["bones"].append(bone("chip", "ground", (0, 0), (0, 9), 1, .1, "body", *polys, hidden=True))


def fury(s, whip, patch, k, robe=((186, 318), (300, 318), (318, 380), (330, 442), (288, 442), (286, 530), (228, 512), (208, 484), (208, 440), (166, 440), (172, 400)), legs=((172, 208, 440), (288, 330, 440)), junk=()):
    """날개·채찍·겉옷. whip 은 감긴 채찍의 다각형들이고, 내리칠 때는 같은 그림을 길게 편 lash 로 바꿔 든다"""
    B = by(s)
    drop(s, "skirt")
    free(s, "wing")
    a = B["foreB"]["b"]
    B["foreB"].update(hold=[], cut=[[(a[0] - 20, 338), (a[0] + 20, 338), (a[0] + 20, 392), (a[0] - 20, 392)]])
    for n, (x0, x1, y) in zip("AB", legs):  # 겉옷 밑으로 보이는 바지를 넓적다리까지 잇는다
        B["thigh" + n].update(cut=[[(x0, y), (x1, y), (x1, 500), (x0, 500)]], keep=[[(0, 0), (520, 0), (520, y - 8), (0, y - 8)]], mend=[[(x0 + 3, 340), (x1 - 3, 340), (x1 - 5, 505), (x0 + 5, 505)]])
    s["bones"] += [bone("robe", "cloth", (250, 335), (250, 500), 60, -.4, "body", list(robe), mend=[patch])]
    chip(s, [(286, 262), (293, 262), (304, 300), (304, 335), (296, 335), (288, 300)], [(187, 296), (195, 296), (182, 340), (174, 340)], *junk)
    s["bones"] += [bone("whip", "cloth", a, (a[0] - 4, a[1] + 120), 1, 4.4, "foreB", *whip)]
    s["bones"].append(dict(name="lash", key="T", role="tool", hand="B", up="foreB", a=a, r=1, z=4.4, copy="whip", hidden=True, rest=0, cut=[], **k))


def airy(keys):
    """몸이 기울어도 두 날개는 나란히 친다"""
    g, out = 0, []
    for k in keys:
        if "body" in k:
            g = -.75 * (k["body"] + .5 * k.get("curl", 0))
        out.append({**k, "wingA": g, "wingB": g})
    return loose(out, "wingA", "wingB")


def rig(s):
    ring = Rod((296, 380), (270, 388), (257, 420), (259, 455), (276, 484), (305, 498))
    fury(s, [ring.strip(0, ring.L, 9), [(326, 345), (372, 340), (374, 395), (364, 440), (352, 482), (330, 504), (296, 506), (288, 488), (318, 482), (334, 455), (339, 425), (332, 396), (322, 384)],
             Rod((288, 384), (268, 414), (272, 444), (300, 460), (338, 440)).strip(0, 150, 9)],
         [(262, 362), (314, 362), (322, 400), (328, 440), (290, 444), (284, 498), (250, 500), (244, 420)], dict(b=(305, 497), size=2.3, thick=.2))


LASH = {"whip": True, "lash": False}
crack = airy([key(4, "io", x=-20, squat=40, K=(-40, 0, 0), F=(10, 0, 0), pelvis=4, body=14, curl=10, head=4, twist=-24, wing=-30, B=(-30, .8), A=(50, .7), cloth=20),
         key(4, "out", x=-24, squat=-70, K=(-60, 60, 30), F=(30, 100, 10), pelvis=-8, body=-18, curl=-16, head=10, twist=-34, wing=26, B=(-160, .95), A=(76, .85), cloth=50, face="shout"),
         key(1, "lin", hide=LASH, T=-190, B=(-190, .95)),
         key(3, "in", hit=True, x=110, squat=70, F=(170, 0, 0), K=(-10, 0, 46), pelvis=14, body=34, curl=16, head=-10, twist=34, wing=-40, B=(-272, .98), T=-276, A=(-50, .8), cloth=-20),
         key(2, "out", x=116, squat=78, body=37, T=-290), key(3, "out", hide={}, B=(-300, .9), cloth=40), key(4, "io", cloth=-14, squat=74),
         key(4, "io", x=40, squat=20, F=(50, 24, 0), K=(0, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, wing=10, B=(-350, .9), A=(0, .9), cloth=8, face=""), key(0, B=(10, .9)), rest(4)])
# 손가락으로 죄인을 가리킨다
doom = airy([key(4, "io", x=-14, squat=40, K=(-30, 0, 0), body=16, curl=14, head=16, twist=-26, wing=-40, A=(-10, .55), B=(20, .85), cloth=16),
        key(4, "out", hit=True, x=30, squat=26, F=(60, 0, 0), K=(-30, 0, 16), pelvis=2, body=6, curl=-10, head=-8, twist=34, wing=26, A=(94, .97), z={"armA": 5}, B=(-40, .85), cloth=-26, face="shout"),
        key(3, "io", wing=10, cloth=-8), key(4, "io", wing=28, cloth=-22), rest(5)])
gale = airy([key(4, "io", squat=60, body=20, curl=18, head=20, wing=-54, A=(20, .6), B=(20, .7), cloth=14),
        key(4, "out", hit=True, squat=-90, F=(10, 80, 10), K=(-20, 110, 20), pelvis=-4, body=-12, curl=-14, head=-16, wing=34, A=(-80, .95), B=(90, .95), cloth=-30, face="shout"),
        key(3, "io", wing=-10, squat=-80), key(3, "io", wing=30, squat=-94), key(4, "io", squat=-10, F=(0, 10, 0), K=(0, 16, 0), body=2, curl=0, head=0, wing=-10, cloth=10, face=""), rest(4)])
# 떠올라 손을 머리 위로 치켜들었다가 날개를 접고 내려앉으며 죄를 내리누른다
press = airy([key(4, "io", x=-10, squat=-70, F=(10, 70, 10), K=(-20, 90, 20), pelvis=-4, body=-14, curl=-12, head=-10, twist=20, wing=30, A=(200, .95), z={"armA": 2.5}, B=(-60, .8), cloth=-20),
        key(3, "io", squat=-84, body=-18, A=(212, .98), wing=36),
        key(3, "in", hit=True, x=24, squat=66, F=(50, 0, 0), K=(-40, 0, 24), pelvis=12, body=34, curl=18, head=2, twist=-10, wing=-50, A=(58, .97), z={"armA": 5}, B=(-76, .9), cloth=36, face="shout"),
        key(4, "out", squat=78, body=38, wing=-40, A=(50, .92), cloth=10), key(3, "io", squat=70, wing=-52, A=(58, .97), cloth=20),
        key(4, "io", x=6, squat=6, F=(10, 10, 0), K=(0, 16, 0), pelvis=0, body=4, curl=2, head=2, twist=0, wing=0, A=(6, .92), B=(8, .92), cloth=0, face=""), rest(3)])
ERI = dict(curse=doom, hex=press, cast=gale,
           buff=airy(swell(dict(wing=-50, A=(20, .6), B=(20, .7), cloth=14), dict(squat=-50, F=(6, 50, 6), K=(-10, 66, 14), wing=32, A=(-110, .95), B=(110, .95), cloth=-30, face="shout"), wing=0, squat=-20, F=(0, 20, 0), K=(0, 26, 0))),
           debuff=airy(sink(dict(wing=16, A=(-30, .9), B=(40, .9), cloth=20), dict(wing=-40, A=(120, .45), B=(10, .95), z={"armA": 5}, cloth=-10))))
give("erinyes", rig, attack=crack, **ERI)


# 본모습: 빛나는 채찍. 한 번 내리치고 되감아 가로로 한 번 더 친다
def rig(s):
    a, b = Rod((352, 354), (322, 366)), Rod((290, 372), (250, 392), (225, 415), (212, 465), (245, 515), (310, 530), (375, 545), (390, 605))
    c = Rod((262, 470), (285, 492), (330, 500), (388, 472), (380, 505), (300, 535), (200, 575), (125, 575), (112, 550), (145, 535), (190, 536))
    fury(s, [b.strip(0, b.L, 13), c.strip(0, c.L, 11), Rod((262, 392), (246, 430), (258, 480), (290, 500)).strip(0, 125, 11), a.strip(0, 34, 7), [(278, 362), (300, 358), (300, 388), (284, 396)]],
         [(240, 372), (300, 372), (318, 392), (328, 440), (290, 460), (284, 505), (222, 500), (212, 420)], dict(b=(250, 590), size=1.3, thick=.16),
         robe=[(190, 318), (300, 318), (318, 380), (332, 466), (300, 458), (290, 480), (286, 530), (228, 512), (208, 484), (208, 440), (180, 440), (188, 380)], legs=((184, 208, 440), (296, 328, 468)),
         junk=[[(184, 330), (190, 330), (187, 400), (180, 450), (184, 500), (186, 566), (176, 560), (174, 480), (160, 440), (172, 392), (183, 386)], [(215, 372), (284, 372), (292, 395), (318, 470), (336, 476), (336, 502), (292, 520), (292, 545), (222, 545), (204, 500), (206, 410)], [(310, 386), (334, 386), (336, 442), (322, 442)]])
    by(s)["shinA"].update(cut=[[(180, 574), (214, 570), (214, 600), (176, 600)]], keep=[[(0, 0), (520, 0), (520, 566), (0, 566)]], mend=[[(186, 480), (214, 480), (212, 580), (184, 580)]])


twin = airy([*crack[1:5], key(2, "out", x=116, squat=78, body=37, T=-292),
        key(3, "io", x=130, squat=40, body=4, curl=-8, head=4, twist=-30, wing=20, B=(-420, .8), T=-430, F=(200, 40, 0)),
        key(3, "in", x=210, squat=84, F=(280, 0, 0), K=(100, 0, 46), pelvis=16, body=30, curl=8, head=-10, twist=40, wing=-44, B=(-264, .98), T=-262),
        key(4, "out", x=216, body=34, T=-258), key(4, "io", hide={}, x=70, squat=20, F=(90, 24, 0), K=(30, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, wing=10, B=(-350, .9), A=(0, .9), cloth=8, face=""), key(0, B=(10, .9)), rest(3)])
give("erinyes_p1", rig, **{**ERI, "attack": twin, "debuff": [{**k, "B": (74, .7), "cloth": 34} if k.get("squat") == 88 else k for k in ERI["debuff"]]})


# ── 헤파이스토스의 자동인형: 피스톤처럼 뚝 당겼다가 주먹을 꽂고, 그 반동으로 몸이 덜컥 밀린다 ──
def rig(s):
    B = by(s)
    B["foreA"].update(hold=[], b=(200, 345), cut=[[(0, 262), (22, 236), (56, 232), (90, 250), (150, 282), (196, 300), (236, 330), (246, 372), (222, 392), (170, 402), (120, 372), (60, 340), (20, 310)]])
    B["foreB"].update(hold=[], b=(272, 356), cut=[[(300, 262), (330, 244), (369, 260), (369, 310), (346, 350), (320, 380), (290, 400), (256, 382), (246, 340), (262, 312), (292, 304)]])


GEAR = {"armA": 5}
piston = [key(3, "out", x=-16, squat=30, K=(-30, 0, 0), body=6, twist=-16, A=(-30, .7), B=(40, .7)),
          key(4, "io", x=-40, squat=56, K=(-50, 0, 0), F=(20, 0, 0), pelvis=2, body=-10, curl=-6, head=8, twist=-40, A=(-96, .66), B=(76, .85), face="shout"),
          key(2, "io", x=-44, A=(-100, .56)),
          key(3, "in", hit=True, z=GEAR, x=120, squat=90, F=(150, 0, 0), K=(-50, 0, 40), pelvis=14, body=32, curl=10, head=-8, twist=44, A=(82, .98), B=(-20, .8)),
          key(3, "snap", x=86, body=16, twist=26, A=(78, .72), squat=70), key(4, "io", x=96, squat=78, body=20),
          key(4, "io", z={}, x=30, squat=30, F=(40, 20, 0), K=(0, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, A=(30, .75), B=(-10, .85), face=""), rest(4)]
clang = [key(4, "io", x=-8, squat=30, body=6, A=(-20, .8), B=(40, .8)),
         key(3, "in", hit=True, z=GEAR, x=-14, squat=80, K=(-50, 0, 20), F=(30, 0, 0), pelvis=4, body=18, curl=14, head=20, A=(112, .56), B=(-226, .5)),
         key(2, "snap", x=-24, body=14), key(5, "io", x=-18, squat=84, body=19), key(4, "io", z={}, x=0, squat=20, K=(0, 0, 0), F=(0, 0, 0), pelvis=0, body=4, curl=0, head=0, A=(30, .8), B=(-20, .85)), rest(4)]
boiler = [key(3, "io", squat=50, body=18, curl=12, head=18, A=(20, .7), B=(-10, .7), puff=.95),
          key(3, "snap", hit=True, squat=10, body=-8, curl=-8, head=-10, A=(-50, .85), B=(56, .85), puff=1.06, face="shout"),
          key(2, "snap", squat=24, puff=.98), key(3, "snap", squat=4, puff=1.07, head=-14), key(2, "snap", squat=22, puff=.98), key(3, "snap", squat=6, puff=1.06), key(4, "io", squat=10, body=0, curl=0, head=0, puff=1, A=(10, .8), B=(0, .85), face=""), rest(4)]
smash = [key(4, "out", x=-10, squat=20, body=-10, curl=-10, head=4, A=(-170, .85), B=(176, .85), bow=(-1, 1), z=GEAR, face="shout"),
         key(3, "in", hit=True, x=30, squat=110, F=(40, 0, 0), K=(-30, 0, 20), pelvis=14, body=44, curl=20, head=-6, A=(-326, .97), B=(24, .97)), key(5, "out", squat=116, body=47),
         key(4, "io", z={}, bow=(1, 1), x=10, squat=30, F=(10, 0, 0), K=(0, 0, 0), pelvis=2, body=10, curl=4, head=0, A=(-338, .8), B=(-10, .85), face=""), key(0, A=(22, .8)), rest(5)]
give("hephaestus_automaton", rig, attack=piston, explosive="attack", guard=clang, hex=smash, power=boiler, cast="power",
     buff=[key(3, "snap", squat=50, body=16, curl=10, head=14, A=(20, .7), B=(-10, .7), puff=.95), key(3, "snap", squat=6, body=-8, curl=-8, head=-10, A=(-60, .8), B=(64, .8), puff=1.07, face="shout"), key(3, "snap", A=(-162, .8), B=(162, .8), bow=(-1, 1)), key(5, "io", squat=12, puff=1.03), rest(5)],
     debuff=[key(2, "snap", x=-14, body=-10, head=-16, twist=-14, A=(-20, .8), B=(30, .8), face="pain"), key(2, "snap", x=-4, head=14, twist=10, squat=30), key(5, "io", squat=96, K=(-50, 0, 36), F=(20, 0, 0), body=28, curl=22, head=36, A=(16, .95), B=(-6, .95)), key(5, "io", head=42, body=31), rest(6)])


# 본모습: 한 팔은 포신, 한 팔은 날. 포를 겨누어 쏘고 반동에 몸이 튕긴다
def rig(s):
    B = by(s)
    B["foreA"].update(hold=[], b=(196, 390), cut=[[(0, 256), (30, 232), (84, 240), (128, 262), (150, 300), (216, 372), (220, 398), (206, 424), (206, 460), (188, 476), (150, 466), (116, 436), (90, 412), (40, 366), (8, 324)]])
    B["foreB"].update(hold=[], b=(352, 420), cut=[[(288, 262), (330, 250), (372, 256), (376, 330), (400, 390), (396, 450), (346, 476), (314, 430), (300, 350)]])
    chip(s, [(108, 225), (150, 225), (172, 290), (160, 318), (140, 322), (120, 290)])
    B["thighA"]["mend"] = [[(104, 370), (200, 370), (180, 470), (104, 470)]]


blast = [key(4, "io", x=-20, squat=40, K=(-50, 0, 0), F=(10, 0, 0), body=10, curl=6, head=4, twist=-20, A=(10, .7), B=(-20, .85)),
         key(4, "snap", z={"armA": 5, "head": 6}, x=-10, squat=60, K=(-70, 0, 0), F=(40, 0, 0), pelvis=4, body=6, twist=14, head=-2, A=(80, .93), B=(-60, .8)),
         key(1, "snap", hit=True, x=-50, body=-16, curl=-10, head=10, A=(66, .8)),
         key(3, "io", x=-40, body=-6, A=(76, .9)), key(1, "snap", x=-70, body=-20, head=12, A=(64, .78)), key(3, "io", x=-56, body=-8, A=(74, .89)), key(1, "snap", x=-84, body=-22, A=(62, .76)),
         key(4, "out", x=-70, squat=54, body=0, curl=0, A=(72, .88)), key(4, "io", z={}, x=-20, squat=24, K=(-20, 20, 0), F=(6, 0, 0), pelvis=0, body=4, head=0, twist=0, A=(30, .85), B=(6, .95)), rest(4)]
clang1 = [{**k, "B": (56, .6)} if k.get("hit") else k for k in clang]
give("hephaestus_automaton_p1", rig, attack=blast, explosive="attack", guard=clang1, hex=smash, power=boiler, cast="power",
     buff="buff_", debuff="debuff_", buff_=SET["greek_hephaestus_automaton"][1]["buff"], debuff_=SET["greek_hephaestus_automaton"][1]["debuff"])
for n in ("buff_", "debuff_"):
    del SET["greek_hephaestus_automaton_p1"][1][n]


# ── 하데스: 왕좌는 땅에 서 있고 몸만 움직인다. 앉은 채로 창을 치켜들었다가 반쯤 일어나며 내리꽂는다 ──
def throne(s, post, *cut):
    """왕좌: 디딘 뒷발에 붙어 몸이 앞으로 나가도 제자리에 남는다. 몸에 가렸던 등받이와 밑동은 보이는 기둥(post)과 돌을 옮겨 잇는다"""
    drop(s, "back", "under")
    by(s)["armA"]["bow"] = -1  # 창을 쥔 팔꿈치는 아래로
    fan = [(tuple(sum(q[i] for q in p) / len(p) for i in (0, 1)), q, 3) for p in cut for q in p]  # 팔과 창이 갈라 놓은 조각도 왕좌에 남긴다
    box = lambda x0, x1, y0, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    x0, x1, y0, y1 = post
    w, h = x1 - x0 - 1, y1 - y0
    tiles = [(box(x0, x1, y0, min(y1, 334 - 30 - h * j)), (-w * i, 30 + h * j)) for j in range(9) if y0 + 30 + h * j < 330 for i in range(1, (x0 - 70) // w + 1)]
    tiles += [(box(30, 48, 344, 566), (17 * i, 0)) for i in range(1, 16)]
    s["bones"].insert(0, dict(hold=fan, name="throne", role="skirt", leg="K", a=(180, -2), b=(180, -1), r=1, z=-4, up="body", cut=list(cut), clone=tiles))


def rig(s):
    throne(s, (282, 308, 108, 240), [(68, 105), (100, 105), (103, 134), (146, 134), (128, 165), (122, 184), (98, 206), (70, 250)], [(240, 134), (278, 134), (280, 105), (314, 105), (314, 264), (302, 250), (280, 204), (256, 180)],
           [(24, 336), (76, 336), (80, 400), (66, 460), (50, 530), (40, 592), (24, 592)], [(300, 345), (356, 345), (356, 592), (346, 592), (330, 500), (312, 420), (300, 400)])
    by(s)["skirt"]["hold"] = [((12, 624), (62, 612), 9), ((36, 590), (60, 600), 8)]
    pole(s, "A", Rod((33, 6), (36, 60), (39, 102), (40, 147), (44, 200), (47, 244), (53, 325), (59, 406), (67, 520), (75, 628)), (47, 244), 6, 23,
         [[(0, 0), (14, 0), (22, 80), (50, 80), (42, 0), (54, 0), (68, 80), (58, 104), (47, 110), (46, 150), (34, 150), (32, 110), (14, 102), (0, 80)]], behind={"throne": ((52, 330), (66, 500)), "skirt": ((56, 400), (75, 628))})


verdict = [key(4, "io", x=-8, squat=8, body=10, curl=12, head=12, twist=-10, A=(-50, .6), T=196, B=(20, .9), cloth=10),
           key(4, "out", x=16, squat=-50, body=-10, curl=-12, head=8, twist=-30, A=(-165, .92), T=232, B=(-30, .8), cloth=16, face="shout"),
           key(3, "in", hit=True, x=52, squat=-14, body=36, curl=22, head=-8, twist=34, A=(-292, .97), T=62, B=(-40, .8), cloth=-24),
           key(4, "out", x=56, body=40, T=56, cloth=12), key(3, "io", squat=-10, body=36),
           key(4, "io", x=8, squat=0, body=4, curl=2, head=0, twist=0, A=(-400, .7), T=170, B=(26, .98), cloth=4, face=""), key(0, A=(-40, .7)), rest(5)]
# 창 밑동으로 바닥을 찍는다. 찍을 때마다 몸이 울린다
knock = [key(4, "out", x=-4, squat=-10, body=-6, curl=-8, head=-6, A=(-120, .8), T=184, cloth=10),
         key(3, "in", hit=True, x=6, squat=16, body=16, curl=12, head=6, A=(-52, .5), T=182, cloth=-16, face="shout"),
         key(3, "out", squat=6, body=8, head=12), key(3, "io", squat=12, body=14, cloth=8), key(4, "io", squat=4, body=4, curl=2, head=2, face=""), rest(5)]
point = [key(4, "io", x=-6, squat=6, body=12, curl=14, head=16, twist=-14, B=(-10, .7), A=(-70, .6), T=188, cloth=10),
         key(4, "out", hit=True, x=24, squat=-26, body=16, curl=-4, head=-6, twist=-24, B=(88, .98), A=(-80, .8), T=196, cloth=-20, face="shout"),
         key(3, "io", B=(80, .86), head=4), key(4, "io", B=(92, .98), head=-6, cloth=-8), key(4, "io", x=4, squat=0, body=2, curl=0, head=0, twist=0, B=(34, .98), A=(-60, .6), T=186, face=""), rest(4)]
inferno = [key(5, "io", x=-8, squat=14, body=20, curl=20, head=24, twist=-16, A=(-40, .55), T=190, B=(10, .8), cloth=10),
           key(6, "out", x=10, squat=-60, body=-12, curl=-16, head=-18, twist=0, A=(-172, .97), T=184, B=(150, .9), cloth=-30, face="shout"),
           key(4, "io", squat=-66, body=-16, T=190, cloth=-14),
           key(3, "in", hit=True, x=26, squat=22, body=34, curl=26, head=8, twist=20, A=(-30, .5), T=176, B=(60, .9), cloth=34),
           key(3, "snap", squat=8, body=26, head=0), key(5, "out", squat=16, body=30, head=6, cloth=-10), key(5, "io", x=4, squat=2, body=4, curl=2, head=0, twist=0, A=(-56, .56), T=184, B=(32, .98), cloth=0, face=""), rest(5)]
dread = [key(4, "io", squat=10, body=16, curl=16, head=20, A=(-50, .5), T=186, B=(14, .8), cloth=8),
         key(4, "out", hit=True, squat=-44, body=-10, curl=-14, head=-16, A=(-110, .92), T=188, B=(116, .92), puff=1.04, cloth=-28, face="shout"),
         key(4, "io", squat=-36, cloth=-12), key(4, "io", squat=-46, cloth=-26, B=(122, .94)), key(4, "io", squat=0, body=2, curl=0, head=0, A=(-62, .6), T=186, B=(34, .98), puff=1, cloth=0, face=""), rest(4)]
FEET = dict(F=(0, 0, 0), K=(0, 0, 0))
give("hades", rig, attack=verdict, curse=point, fire_strong=inferno, hex=knock, power=dread, cast="hex",
     buff=swell(dict(squat=10, A=(-50, .5), T=186, B=(14, .8), cloth=8), dict(squat=-50, A=(-150, .9), T=186, B=(130, .9), cloth=-28, face="shout"), cloth=-12),
     debuff=sink(dict(squat=0, A=(-70, .6), T=196, B=(20, .9), cloth=14), dict(FEET, x=6, squat=26, pelvis=0, A=(-40, .5), T=172, B=(150, .45), cloth=-8)))


# 본모습: 왕좌에서 걸어 나와 창을 찌른다
def rig(s):
    drop(s, "skirt", "cape")
    leg(s, "A", (150, 350), (155, 480), (160, 572), (155, 604), 24, -1.5)
    leg(s, "B", (205, 350), (207, 480), (210, 590), (218, 632), 26, -1.2)
    B = by(s)
    B["shinA"]["cut"] = [[(140, 482), (174, 482), (176, 580), (148, 580)]]
    B["footA"]["cut"] = [[(146, 556), (176, 560), (176, 612), (144, 612)]]
    B["thighB"]["cut"] = [[(184, 380), (224, 330), (232, 500), (184, 500)]]
    s["bones"] += [bone("tailB", "cloth", (238, 330), (272, 540), 14, -2, "body", [(226, 326), (250, 326), (264, 400), (286, 480), (284, 548), (262, 548), (252, 490), (234, 504), (232, 440)]),
                   bone("coat", "cloth", (150, 330), (120, 480), 30, -.6, "body", [(122, 322), (212, 322), (204, 372), (182, 400), (160, 468), (128, 474), (92, 494), (70, 508), (92, 430), (110, 360)]),
                   bone("cape", "cloth", (270, 225), (365, 370), 26, -1.8, "body", [(262, 206), (300, 236), (345, 280), (376, 330), (374, 392), (358, 390), (350, 345), (318, 330), (292, 300), (284, 262), (262, 240)])]
    throne(s, (268, 297, 104, 150), [(68, 100), (145, 125), (125, 190), (112, 215), (68, 262)], [(222, 125), (300, 100), (300, 244), (250, 195)],
           [(26, 320), (74, 310), (56, 268), (84, 285), (122, 352), (104, 412), (76, 470), (100, 500), (142, 500), (146, 572), (82, 578), (26, 578)], [(258, 405), (278, 405), (300, 380), (338, 330), (338, 578), (220, 574), (222, 520), (245, 502), (266, 520), (268, 548), (284, 545), (285, 480), (264, 420)])
    pole(s, "A", Rod((38, 6), (40, 60), (42, 104), (44, 150), (46, 200), (47, 232), (51, 300), (55, 350), (63, 440), (68, 520), (74, 596)), (47, 232), 7, 23,
         [[(4, 0), (18, 0), (26, 80), (54, 80), (44, 0), (56, 0), (74, 66), (62, 100), (52, 112), (56, 160), (38, 170), (34, 112), (18, 102), (2, 60)]], behind={"throne": ((51, 300), (70, 560))})


stride = [key(4, "out", x=-14, squat=30, F=(-14, 40, 0), body=8, curl=8, head=2, twist=-26, A=(-70, .62), T=128, B=(50, .8), cloth=14),
          key(3, "io", x=-20, squat=36, F=(-6, 60, 0), pelvis=-4, body=-4, twist=-38, A=(-84, .72), T=100, B=(76, .9), cloth=18, face="shout"),
          key(3, "in", hit=True, x=96, squat=74, F=(170, 0, 0), K=(0, 0, 40), pelvis=14, body=34, curl=6, head=-12, twist=40, A=(82, .97), T=86, B=(-40, .85), cloth=-34),
          key(3, "out", x=102, squat=80, body=37, cloth=14), key(3, "io", twist=20, A=(70, .7), T=92, body=30), key(2, "in", twist=42, A=(84, .98), T=86, body=38, cloth=-10),
          key(4, "io", x=30, squat=24, F=(40, 24, 0), K=(0, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=0, A=(-20, .75), T=160, B=(8, .95), cloth=4, face=""), rest(5)]
seize = [key(4, "io", x=-10, squat=30, body=14, curl=14, head=14, twist=-10, B=(-20, .7), A=(-66, .7), T=188, cloth=12),
         key(4, "out", hit=True, x=50, squat=44, F=(90, 0, 0), K=(0, 0, 20), pelvis=8, body=22, curl=-4, head=-10, twist=-30, B=(88, .98), A=(-90, .85), T=204, cloth=-32, face="shout"),
         key(3, "io", B=(74, .7), head=2, cloth=-8), key(4, "io", B=(94, .98), head=-10, cloth=-24), key(4, "io", x=10, squat=10, F=(14, 14, 0), K=(0, 0, 0), pelvis=0, body=2, curl=0, head=0, twist=0, B=(20, .97), A=(-58, .78), T=186, cloth=0, face=""), rest(4)]
shock = [key(4, "out", x=-6, squat=-10, body=-10, curl=-10, head=-10, A=(-140, .92), T=186, B=(40, .8), cloth=14),
         key(3, "in", hit=True, x=10, squat=56, F=(24, 0, 0), body=22, curl=16, head=0, A=(-50, .62), T=182, B=(100, .9), cloth=-34, face="shout"),
         key(3, "snap", squat=40, body=16, head=8), key(4, "io", squat=50, body=20, cloth=-12), key(4, "io", x=0, squat=8, F=(0, 0, 0), body=2, curl=0, head=0, B=(16, .97), cloth=0, face=""), rest(5)]
give("hades_p1", rig, attack=stride, curse=seize, hex=shock, cast="hex",
     buff=swell(dict(A=(-50, .6), T=186, B=(20, .8), cloth=12), dict(A=(-150, .95), T=188, B=(136, .95), cloth=-40, face="shout"), cloth=-16),
     debuff=sink(dict(A=(-70, .7), T=196, B=(20, .9), cloth=20), dict(K=(0, 0, 20), A=(-40, .55), T=174, B=(140, .5), cloth=-14)))


class Borrow:
    """같은 인물의 다른 그림에서 오려 온 조각. flex 는 image 를 `무기 폴더 / 이름` 으로 여는데, 이 값은 그 자리에서 바로 그림을 건넨다"""
    def __init__(self, src, size, at, poly, over=(), tone=(1, 1, 1)):
        self.args = src, size, at, poly, over, tone

    def __rtruediv__(self, folder):
        src, size, (dx, dy), poly, over, tone = self.args
        im = Image.open(folder.parent / src).convert("RGBA")
        for piece, by_ in over:  # 가슴에 드리운 머리카락은 곁의 옷자락을 옮겨 덮는다
            m = Image.new("L", im.size)
            ImageDraw.Draw(m).polygon([(x + by_[0], y + by_[1]) for x, y in piece], fill=255)
            im.paste(ImageChops.offset(im, *by_), (0, 0), m)
        im = Image.merge("RGBA", [c.point(lambda v, g=g: min(255, round(v * g))) for c, g in zip(im.split(), (*tone, 1))])  # 옮겨 갈 그림의 밝기에 맞춘다
        m = Image.new("L", im.size)
        ImageDraw.Draw(m).polygon(poly, fill=255)
        out = Image.new("RGBA", size)
        out.paste(im, (dx, dy), ImageChops.multiply(m, im.getchannel("A")))
        f = io.BytesIO()
        out.save(f, "PNG")
        f.seek(0)
        return f


# 마지막 모습: 한 손에 영혼의 구체. 내밀고, 치켜들고, 창으로 두 번 찌른다
def rig(s):
    pole(s, "A", Rod((27, 6), (28, 50), (31, 92), (34, 150), (37, 207), (42, 280), (46, 330), (52, 400), (58, 470), (63, 530)), (37, 207), 8, 21,
         [[(0, 0), (10, 0), (18, 75), (34, 80), (34, 30), (44, 0), (54, 26), (56, 100), (42, 122), (46, 150), (28, 156), (26, 118), (4, 98), (0, 60)]])
    by(s)["armA"]["bow"] = -1
    by(s)["head"].update(a=(152, 118), r=12, cut=[[(70, 80), (250, 80), (262, 100), (225, 165), (190, 160), (176, 170), (138, 170), (120, 165), (72, 150)]])
    for n, *p in (("armA", (62, 150), (100, 150), (108, 185), (98, 212), (60, 225), (56, 190)), ("foreA", (48, 212), (100, 205), (98, 256), (60, 262), (44, 240)),
                  ("armB", (208, 170), (236, 164), (262, 200), (270, 250), (240, 262), (230, 215)), ("foreB", (228, 238), (272, 235), (268, 288), (238, 300), (226, 290))):
        by(s)[n].update(cut=[p], r=8 if n[:3] == "arm" else 15)
    chip(s, [(62, 60), (262, 60), (262, 306), (62, 312)])
    s["bones"].insert(0, s["bones"].pop())  # 구체의 빛이 묻은 옷은 버리고 둘레의 어두운 천으로 메운다
    # 구체에 가려 그림에 없는 가슴: 앞 모습의 같은 자리(목과 허리가 겹친다)에서 갑옷과 허리띠를 옮겨 온다
    chest = Borrow("greek_hades_p1.webp", (330, 593), (-29, -28),
                   [(128, 176), (150, 172), (212, 172), (236, 182), (240, 215), (240, 250), (240, 262), (240, 350), (122, 350), (124, 325), (124, 235), (122, 200)],
                   [([(171, 186), (195, 186), (195, 206), (171, 206)], (-24, 0)), ([(138, 206), (152, 206), (152, 230), (138, 230)], (13, 0)), ([(219, 172), (245, 172), (245, 224), (219, 224)], (-26, 0))], (1.2, 1.32, 1.4))
    s["bones"].append(dict(bone("chest", "head", (0, 0), (0, 9), 1, .05, "body"), image=chest, face=False))
    f = by(s)["foreB"]
    f["cut"] += [[(144, 272), (158, 266), (172, 262), (168, 246), (178, 240), (194, 256), (202, 250), (204, 232), (214, 232), (226, 262), (226, 290), (204, 304), (170, 302), (148, 290)]]
    thing(s, "orb", "U", "B", (190, 288), (160, 225), oval(162, 226, 66, 70), z=4.3)
    s["bones"].insert([b["name"] for b in s["bones"]].index("foreB"), s["bones"].pop())
    s["bones"] += [bone("tailB", "cloth", (246, 335), (286, 490), 14, -1.7, "body", [(236, 326), (262, 350), (286, 404), (302, 450), (292, 504), (276, 504), (270, 446), (254, 440), (252, 380)]),
                   bone("cape", "cloth", (246, 160), (325, 165), 6, -1, "body", [(244, 146), (262, 136), (304, 100), (296, 140), (332, 158), (300, 200), (262, 194), (246, 178)])]


impale = [key(4, "io", x=-14, squat=36, K=(-40, 0, 0), F=(16, 0, 0), pelvis=6, body=14, curl=12, head=8, twist=-16, A=(-60, .6), T=142, B=(40, .7), cloth=14),
          key(3, "out", x=-30, squat=30, F=(16, 40, 0), pelvis=0, body=-4, head=2, twist=-36, A=(-84, .72), T=104, cloth=20),
          key(3, "in", x=80, squat=56, F=(130, 0, 0), K=(-40, 0, 30), pelvis=12, body=28, curl=4, head=-8, twist=30, A=(84, .97), T=88, B=(-10, .8), cloth=-24, hit=True, face="shout"),
          key(3, "out", x=86, squat=62, body=31), key(3, "io", x=76, twist=-24, A=(-70, .66), T=98, body=14, B=(50, .75), cloth=16),
          key(3, "in", x=150, squat=84, F=(210, 0, 0), K=(40, 0, 44), pelvis=16, body=38, twist=40, A=(80, .98), T=82, B=(-30, .85), cloth=-30), key(4, "out", x=156, squat=90, body=41, cloth=12),
          key(4, "io", x=50, squat=26, F=(60, 26, 0), K=(20, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=0, A=(-10, .75), T=150, B=(6, .86), cloth=4, face=""), rest(4)]
souls = [key(4, "io", x=-24, squat=46, K=(-50, 0, 0), F=(4, 0, 0), pelvis=4, body=-6, curl=6, head=10, twist=24, B=(-14, .6), A=(-70, .8), T=192, cloth=16),
         key(4, "out", hit=True, x=70, squat=54, F=(120, 0, 0), K=(-40, 0, 24), pelvis=10, body=26, curl=2, head=-14, twist=-34, B=(84, .97), U=170, A=(-86, .9), T=214, cloth=-40, face="shout"),
         key(3, "io", x=62, body=20, B=(76, .82), U=184, cloth=-14), key(4, "io", x=74, body=28, B=(88, .98), U=166, cloth=-34),
         key(4, "io", x=16, squat=14, F=(24, 20, 0), K=(0, 0, 0), pelvis=0, body=4, curl=0, head=0, twist=0, B=(10, .86), U=205, A=(-50, .72), T=186, cloth=0, face=""), rest(4)]
wail = [key(4, "io", squat=50, body=20, curl=18, head=22, B=(20, .6), A=(-40, .6), T=184, cloth=14),
        key(4, "out", hit=True, squat=-10, K=(-20, 0, 0), F=(20, 0, 0), body=-12, curl=-16, head=-18, B=(140, .92), U=196, A=(-110, .92), T=192, cloth=-44, face="shout"),
        key(3, "io", cloth=-20, B=(134, .86)), key(3, "io", cloth=-42, B=(142, .94)), key(4, "io", squat=10, K=(0, 0, 0), F=(0, 0, 0), body=2, curl=0, head=0, B=(10, .84), U=206, A=(-48, .7), T=186, cloth=0, face=""), rest(5)]
give("hades_p2", rig, attack=impale, curse=souls, hex=wail, cast="hex",
     buff=swell(dict(B=(20, .65), A=(-40, .6), T=184, cloth=14), dict(B=(130, .8), U=200, A=(-150, .95), T=188, cloth=-44, face="shout"), cloth=-18),
     debuff=sink(dict(B=(20, .9), A=(-60, .8), T=196, cloth=20), dict(B=(30, .8), U=200, A=(-36, .62), T=172, cloth=-14)))


# ── 크로노스: 두 손으로 큰 낫을 어깨 뒤까지 돌렸다가 베어 내린다. 시간의 마법은 느리게 조이고 갑자기 푼다 ──
def scythe(s, rod, grip, *head):
    """tip 이 위를 보면 날은 뒤쪽에 있다. 앞으로 벨 때는 날이 아래로 오게 자루를 돌려 쥔 flip 을 쓴다"""
    pole(s, "B", rod, grip, 11, 36, list(head), second=(279, 300), z=4.7)
    B = by(s)
    s["bones"].insert(-1, dict({q: v for q, v in B["pole"].items() if q not in ("cut", "clone")}, name="flip", copy="pole", hidden=True, thick=-1))


GEARS = [(296, 10), (328, 12), (328, 30), (346, 30), (346, 64), (332, 112), (312, 130), (280, 124), (278, 98), (292, 84), (296, 60)]
LATCH, SPIKE = [(250, 415), (284, 425), (284, 448), (256, 472), (248, 440)], [(258, 558), (276, 552), (294, 600), (262, 638)]
BLADE = [(24, 82), (100, 16), (190, 0), (302, 6), (302, 60), (290, 72), (275, 84), (262, 62), (200, 40), (120, 44)]


def rig(s):
    by(s)["foreB"].update(b=(286, 232), cut=[[(222, 244), (240, 200), (264, 196), (308, 202), (314, 228), (304, 260), (270, 278), (238, 272)]])
    scythe(s, Rod((312, 14), (308, 60), (301, 105), (294, 160), (286, 232), (278, 290), (271, 345), (265, 400), (260, 450), (260, 510), (263, 550), (272, 598)), (286, 232), BLADE, GEARS, LATCH, SPIKE)


EDGE, BACKHAND = {"pole": True, "flip": False}, {}
reap = [key(4, "out", x=-20, squat=40, K=(-44, 0, 0), F=(10, 0, 0), pelvis=2, body=6, curl=6, head=4, twist=-20, B=(100, .6), T=216, grab=1),
        key(4, "io", x=-40, squat=50, K=(-60, 0, 0), F=(16, 30, 0), pelvis=-6, body=-18, curl=-14, head=10, twist=-44, B=(168, .7), T=258, face="shout"),
        key(1, "lin", x=-10, squat=56, body=-6, twist=-20, B=(150, .62), T=196), key(2, "in", hit=True, hide=EDGE, x=100, squat=96, F=(156, 0, 0), K=(-50, 0, 40), pelvis=16, body=40, curl=20, head=-8, twist=40, B=(74, .96), T=70),
        key(5, "out", x=108, squat=104, body=44, T=52, B=(56, .94)), key(4, "io", hide=BACKHAND, x=36, squat=36, F=(50, 26, 0), K=(0, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(44, .8), T=150, face=""), rest(5)]
aeon = [key(5, "io", x=-20, squat=60, K=(-40, 0, 0), F=(16, 0, 0), pelvis=4, body=18, curl=18, head=16, twist=-24, B=(70, .55), T=206, grab=1),
        key(5, "out", x=-34, squat=-6, K=(-50, 0, 10), F=(20, 0, 0), pelvis=-8, body=-20, curl=-18, head=-6, twist=-40, B=(172, .74), T=246, face="shout"),
        key(5, "io", x=-40, squat=6, body=-24, T=262),
        key(1, "lin", x=0, squat=40, body=-8, twist=-20, B=(150, .62), T=196), key(2, "in", hit=True, hide=EDGE, x=130, squat=128, F=(200, 0, 0), K=(-30, 0, 50), pelvis=18, body=50, curl=26, head=-10, twist=44, B=(62, .97), T=58),
        key(2, "snap", x=122, squat=114, body=44), key(6, "out", x=132, squat=130, body=51, T=52), key(5, "io", hide=BACKHAND, x=44, squat=40, F=(64, 28, 0), K=(0, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, B=(44, .8), T=150, face=""), rest(5)]
# 손을 비틀어 시간을 조인다
wind = [key(4, "io", x=-14, squat=36, K=(-30, 0, 0), body=12, curl=12, head=14, twist=-26, A=(20, .5), z={"armA": 5}, B=(40, .85), T=182),
        key(4, "out", hit=True, x=30, squat=30, F=(56, 0, 0), K=(-30, 0, 14), pelvis=4, body=14, curl=-6, head=-8, twist=30, A=(86, .97), B=(66, .7), T=166, face="shout"),
        key(3, "io", A=(74, .74), twist=16, head=4), key(4, "io", A=(94, .98), twist=32, head=-8), key(4, "io", z={}, x=6, squat=8, F=(8, 14, 0), K=(0, 0, 0), pelvis=0, body=2, curl=0, head=0, twist=0, A=(10, .95), B=(28, .9), T=176, face=""), rest(4)]
halt = [key(4, "out", x=-8, squat=-4, body=-8, curl=-10, head=-6, B=(110, .8), T=178, A=(-40, .8)),
        key(3, "in", hit=True, x=8, squat=56, F=(20, 0, 0), K=(-24, 0, 0), body=20, curl=16, head=0, B=(48, .7), T=176, A=(-80, .9), face="shout"),
        key(3, "snap", squat=42, body=14, head=8), key(4, "io", squat=52, body=18), key(4, "io", x=0, squat=8, F=(0, 0, 0), K=(0, 0, 0), body=2, curl=0, head=0, B=(32, .9), A=(-10, .95), face=""), rest(5)]
KRO = dict(cast=halt, power="cast", hex=wind, holy_fire="hex",
           buff=swell(dict(B=(50, .7), T=178, A=(10, .6)), dict(B=(124, .8), T=182, A=(-130, .9), face="shout")),
           debuff=sink(dict(B=(40, .85), T=182, A=(-30, .9)), dict(B=(56, .62), T=160, A=(110, .5), z={"armA": 5})))
give("kronos", rig, attack=reap, holy_strike="attack", holy_arrow_strong=aeon, **KRO)


# 본모습: 베어 내린 낫을 그대로 되돌려 올려 벤다
def rig(s):
    by(s)["foreB"].update(b=(289, 230), cut=[oval(288, 226, 56, 50), [(232, 200), (250, 190), (260, 270), (236, 266), (222, 240)]])
    by(s)["foreA"]["cut"] = [oval(55, 352, 54, 52), [(6, 250), (74, 250), (80, 330), (20, 330)]]
    scythe(s, Rod((316, 14), (312, 60), (304, 105), (296, 160), (289, 230), (281, 290), (275, 340), (266, 400), (261, 450), (262, 510), (266, 550), (279, 598)), (289, 230), BLADE, [(x + 3, y) for x, y in GEARS], LATCH, [(260, 558), (278, 552), (300, 600), (264, 638)])


reap2 = [*reap[:4], key(3, "out", x=108, squat=104, body=45, T=40, B=(50, .94)),
         key(3, "in", hide=BACKHAND, x=170, squat=40, F=(240, 0, 0), K=(40, 0, 30), pelvis=0, body=-8, curl=-12, head=-6, twist=-30, B=(112, .97), T=140),
         key(5, "out", x=176, squat=34, body=-13, T=164, B=(120, .9)), key(4, "io", x=60, squat=26, F=(80, 26, 0), K=(20, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=0, B=(50, .8), T=178, face=""), rest(5)]
give("kronos_p1", rig, attack=reap2, holy_strike="attack", **KRO)


# 마지막 모습: 배에서 도는 시간의 소용돌이와 매달린 시계들. 낫을 한 바퀴 돌려 벤다
def rig(s):
    drop(s, "skirt")
    by(s)["foreB"].update(b=(286, 222), cut=[oval(286, 222, 54, 50)])
    by(s)["foreA"]["cut"] = [oval(60, 345, 57, 54), [(6, 240), (74, 240), (80, 320), (20, 320)]]
    s["trunk"] = (*s["trunk"][:2], 70)
    by(s)["head"]["cut"] = [[(116, 62), (130, 38), (170, 34), (210, 48), (230, 66), (226, 104), (236, 136), (222, 156), (204, 168), (186, 176), (166, 170), (150, 150), (132, 130), (118, 100)]]
    by(s)["armB"].update(a=(238, 146), b=(248, 254), r=16, cut=[[(224, 112), (264, 130), (266, 192), (240, 204), (226, 180)]])
    by(s)["foreB"].update(a=(248, 254), cut=[oval(286, 222, 54, 50), [(232, 204), (264, 190), (266, 270), (236, 264)]])
    chip(s, oval(213, 296, 94, 88), oval(60, 345, 68, 66), [(262, 262), (312, 262), (312, 362), (262, 374), (286, 300)])  # 소용돌이의 빛이 번진 자리
    s["bones"].insert(0, s["bones"].pop())
    s["bones"] += [bone("clock", "ground", (213, 292), (213, 350), 4, 1, "body", oval(213, 294, 74, 74)),
                   bone("watchA", "cloth", (62, 382), (30, 440), 6, 4.9, "foreA", [(54, 378), (66, 384), (48, 416), (50, 446), (30, 458), (12, 446), (14, 424), (36, 416)]),
                   bone("watchB", "cloth", (178, 350), (160, 440), 6, 1.2, "body", [(172, 344), (186, 344), (170, 424), (176, 444), (158, 462), (144, 446), (150, 426), (164, 420)])]
    scythe(s, Rod((308, 14), (304, 60), (297, 110), (292, 160), (286, 222), (277, 290), (270, 350), (264, 380), (258, 420), (257, 510), (262, 550), (270, 598)), (286, 222), [(24, 82), (100, 16), (190, 0), (298, 6), (296, 60), (272, 84), (258, 62), (200, 40), (120, 44)],
           [(x - 3, y) for x, y in GEARS], [(x - 2, y - 10) for x, y in LATCH], [(256, 548), (274, 542), (290, 590), (256, 618)])


whirl = [key(4, "out", x=-24, squat=50, K=(-50, 0, 0), F=(10, 0, 0), pelvis=6, body=14, curl=10, head=4, twist=-30, B=(90, .55), T=214, grab=1, cloth=16),
         key(4, "io", x=-40, squat=20, K=(-60, 0, 0), F=(20, 40, 0), pelvis=-6, body=-20, curl=-16, head=10, twist=-46, B=(168, .7), T=258, cloth=30, face="shout"),
         key(1, "lin", x=0, squat=50, body=-6, twist=-20, B=(150, .62), T=196), key(2, "in", hit=True, hide=EDGE, x=110, squat=100, F=(170, 0, 0), K=(-40, 0, 44), pelvis=16, body=42, curl=20, head=-8, twist=42, B=(72, .97), T=66, cloth=-40),
         # 멈추지 않고 등 뒤로 돌려 다시 내리친다
         key(3, "lin", x=130, squat=60, body=10, twist=0, pelvis=0, F=(190, 50, 0), B=(-10, .7), T=-60, cloth=20),
         key(2, "lin", x=150, squat=50, body=-8, curl=-6, twist=-40, F=(210, 80, 0), B=(-150, .45), T=-140, cloth=30),
         key(3, "in", x=220, squat=116, F=(290, 0, 0), K=(90, 0, 50), pelvis=18, body=48, curl=22, twist=44, B=(-294, .97), T=-300, cloth=-40),
         key(4, "out", x=228, squat=124, body=51, T=-310, cloth=16), key(0, T=50, B=(66, .97)), key(4, "io", hide=BACKHAND, x=90, squat=40, F=(110, 28, 0), K=(40, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(46, .7), T=150, cloth=4, face=""), rest(4)]
unwind = [{**k, "cloth": c} for k, c in zip(wind, (16, -30, -8, -26, 6))] + wind[5:]
give("kronos_p2", rig, attack=whirl, holy_arrow="attack", **{**KRO, "hex": unwind, "cast": [{**k, "cloth": c} for k, c in zip(halt, (14, -30, 12, -10, 0))] + halt[5:]})
