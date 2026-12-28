"""두 자루의 검객: 낮게 웅크렸다가 한 발 크게 내디뎌 올려 베고, 다음 발을 디디며 두 손으로 내려찍는다."""
from choreo import key


def on(t, n):
    """칼을 따라간 자리 t, 칼등에서 날 쪽으로 n → 그림 좌표"""
    return (22 + .8198 * t - .5726 * n, 262 + .5726 * t + .8198 * n)


line = lambda *p: [on(*q) for q in p]
GRIP, TIP = on(55, 3), on(305, 3)
HILT = line((-2, -4), (5, -4), (44, -2.5), (44, 8.5), (5, 8), (-2, 7))
GUARD = line((67, -5), (70, -11), (75, -12), (79, -7), (81, -3), (85, -3), (86, 10), (80, 10), (79, 16), (75, 19), (70, 16), (67, 9))
BLADE = line((85, -2), (145, 0), (195, 1), (255, 0), (285, -2.5), (306, -3.5), (300, 2), (290, 6.7), (275, 9.5), (255, 10.8), (205, 12), (145, 11.5), (85, 9.5))
HAND = line((25, -25), (45, -27), (68, -10), (66, 0), (68, 14), (60, 17), (48, 12), (42, 5), (38, -5))
SIDE = [(191, 275), (197, 272), (205, 277), (254, 246), (262, 250), (260, 259), (212, 292), (210, 299), (203, 301), (196, 294), (193, 283)]
CORD = [(178, 309), (202, 304), (204, 378), (184, 378)]
# 자루와 날의 가운데 줄이 손을 지나는 한 직선에 오도록 편다: (손에서의 거리, 벗어난 만큼)
AXIS = [(-57, -1), (-10, -.2), (14, 0), (30, .8), (90, 2.8), (150, 3.5), (200, 2.4), (220, 1.1), (235, -1), (250, -4.5)]


def rig(s):
    by = {b["name"]: b for b in s["bones"]}
    by["foreA"].update(hold=[], cut=[HAND], mend=[HILT])
    s["foot"] = (118, 636)
    s["bones"] = [b for b in s["bones"] if b["name"] != "skirt"] + [
        dict(name="long", key="T", role="tool", hand="A", up="foreA", a=GRIP, b=TIP, r=1, z=2.5, second=-.13, axis=AXIS, thick=1.25, cut=[HILT, GUARD, BLADE],
             clone=[(line((10, -2.5), (36, -2.5), (36, 8.5), (10, 8.5)), (25, 17))]),
        dict(name="short", key="U", role="tool", hand="B", up="foreB", a=GRIP, b=TIP, r=1, z=4.4, copy="long", axis=AXIS, thick=1.25, size=.72, hidden=True, rest=20),
        dict(name="sheath", role="ground", a=(200, 287), b=(260, 252), r=1, z=4.6, cut=[SIDE, CORD]),
        dict(name="thighK", role="thigh", a=(92, 306), b=(74, 446), r=44, z=-1.4, reach=9),
        dict(name="shinK", role="shin", a=(74, 446), b=(48, 600), r=42, z=-1.3, up="thighK", reach=9),
        dict(name="footK", role="foot", a=(48, 600), b=(62, 632), r=22, z=-1.2, up="shinK"),
        dict(name="thighF", role="thigh", a=(148, 306), b=(158, 446), r=44, z=-1.1, reach=9),
        dict(name="shinF", role="shin", a=(158, 446), b=(168, 592), r=42, z=-1, up="thighF", reach=9),
        dict(name="footF", role="foot", a=(172, 596), b=(206, 622), r=22, z=-.9, up="shinF")]


MOVES = {
    "slash_strong": [
        # 준비: 무게를 뒷발에 싣고 몸을 비틀어 칼을 등 뒤로 감춘다
        key(5, "out", x=-34, squat=84, K=(-64, 0, 0), F=(34, 0, 0), pelvis=6, body=20, curl=14, head=4, twist=-38, A=(-58, .62), T=-104, B=(48, .62), grab=0),
        key(3, "io", x=-46, squat=102, body=26, curl=18, head=2, twist=-44, A=(-64, .58), T=-114),
        # 내딛기: 뒷발로 땅을 밀고 앞발을 멀리 던진다
        key(2, "in", x=100, squat=66, K=(-64, 0, 42), F=(190, 44, -16), pelvis=14, body=30, curl=8, head=0, twist=-30, A=(-40, .62), T=-96, face="shout"),
        # 올려베기: 앞발이 닿는 순간 허리가 풀리며 가슴이 열린다
        key(3, "out", arc=("T", 1), x=196, squat=92, F=(262, 0, 0), K=(-8, 0, 52), pelvis=4, body=-6, curl=-12, head=6, twist=40, A=(118, .93), T=146, B=(-34, .7)),
        key(3, "out", x=206, squat=98, body=-10, curl=-14, A=(124, .9), T=154),
        # 치켜들기: 뒷발을 앞으로 옮기며 등을 활처럼 젖힌다
        key(4, "io", x=300, squat=-4, K=(380, 78, -10), F=(262, 0, 20), pelvis=-6, body=-20, curl=-20, head=2, twist=-10, A=(172, .7), T=248, grab=1),
        key(1, "out", x=306, squat=-8, T=252),
        # 내려찍기: 디디면서 온몸을 접는다
        key(3, "in", arc=("T", 1), hit=True, x=424, squat=118, K=(640, 0, 0), F=(262, 0, 54), pelvis=16, body=40, curl=26, head=10, twist=10, A=(58, .86), T=52),
        key(8, "out", x=432, squat=128, body=44, curl=30, head=6, A=(52, .84), T=44),
        # 일어나 물러난다
        key(5, "io", x=360, squat=60, K=(470, 30, 0), F=(230, 0, 20), pelvis=4, body=12, curl=6, head=0, twist=0, A=(10, .74), T=50, grab=0, face=""),
        key(4, "io", x=180, squat=34, K=(190, 44, 10), F=(170, 20, 0), body=8, curl=4, A=(-6, .8), T=54),
        key(4, "io", x=40, squat=26, K=(0, 0, 0), F=(70, 24, 0), body=6, curl=2),
        key(4, "io", rest=True)],
    "slash": [
        key(4, "out", x=-30, squat=84, K=(-56, 0, 0), F=(34, 0, 0), pelvis=6, body=20, curl=14, head=4, twist=-40, A=(-60, .6), T=-108, B=(48, .62)),
        key(2, "io", x=-36, squat=92, T=-114),
        key(2, "in", x=100, squat=66, K=(-56, 0, 42), F=(190, 40, -16), pelvis=14, body=28, curl=8, twist=-30, A=(-40, .62), T=-96, face="shout"),
        key(3, "out", arc=("T", 1), hit=True, x=190, squat=92, F=(256, 0, 0), K=(0, 0, 50), pelvis=4, body=-6, curl=-12, head=6, twist=40, A=(118, .93), T=146, B=(-34, .7)),
        key(6, "out", x=200, squat=98, body=-10, curl=-14, A=(124, .9), T=154),
        key(4, "io", x=130, squat=44, F=(190, 26, 0), K=(0, 0, 20), body=6, curl=4, head=0, twist=4, A=(40, .72), T=80, B=(0, .8), face=""),
        key(4, "io", x=36, squat=24, F=(50, 14, 0), K=(0, 0, 0), body=5, A=(-4, .8), T=56),
        key(4, "io", rest=True)],
    "holy_slash": [
        # 두 칼을 가슴 앞에서 엇걸었다가 뛰어들며 양쪽으로 펼쳐 벤다
        key(4, "out", x=-20, squat=70, K=(-50, 0, 0), F=(24, 0, 0), pelvis=4, body=14, curl=16, head=6, twist=-14, A=(66, .6), T=208, B=(84, .55), U=150, hide={"short": False}),
        key(3, "io", x=-28, squat=88, body=20, curl=20, A=(60, .56), T=216, B=(80, .5), U=142),
        key(2, "in", x=110, squat=30, K=(-20, 40, 40), F=(210, 60, -10), pelvis=10, body=16, curl=6, twist=-6, A=(70, .6), T=206, B=(90, .55), U=150, face="shout"),
        key(3, "out", arc=("T", .9), hit=True, x=200, squat=96, F=(270, 0, 0), K=(20, 0, 50), pelvis=4, body=10, curl=-10, head=2, twist=22, A=(74, .92), T=64, B=(-70, .86), U=-62),
        key(7, "out", x=208, squat=102, body=8, curl=-14, A=(70, .92), T=56, B=(-76, .88), U=-70),
        key(4, "io", x=120, squat=44, F=(180, 26, 0), K=(20, 0, 20), body=6, curl=4, twist=0, A=(24, .72), T=70, B=(-10, .8), U=10, face=""),
        key(4, "io", x=36, squat=24, F=(50, 14, 0), K=(0, 0, 0), body=5, curl=0, A=(-4, .8), T=56, B=(0, .85), U=20),
        key(4, "io", rest=True)],
    "guard": [
        # 칼을 세워 몸 앞을 막고 무게를 낮춘다
        key(4, "out", x=-10, squat=20, body=6, A=(40, .7), T=120, B=(30, .7)),
        key(4, "snap", hit=True, x=-20, squat=76, K=(-60, 0, 0), F=(46, 0, 0), pelvis=4, body=10, curl=12, head=2, twist=24, A=(72, .62), T=196, grab=1),
        key(10, "io", squat=82, body=12, curl=14, T=192),
        key(6, "io", rest=True)],
    "power": [
        # 칼끝을 땅으로 늘어뜨리고 숨을 모았다가, 등을 젖히며 칼을 하늘로 치켜든다
        key(6, "io", squat=62, K=(-40, 0, 0), F=(30, 0, 0), body=20, curl=22, head=16, A=(10, .7), T=16, B=(20, .7), puff=.97),
        key(4, "io", squat=72, body=24, curl=26, head=20, T=10),
        key(4, "out", hit=True, arc=("T", .7), squat=14, body=-10, curl=-20, head=-14, twist=16, A=(166, .9), T=172, B=(-30, .72), puff=1.04, face="shout"),
        key(10, "io", squat=10, body=-12, curl=-22, head=-16, T=176),
        key(6, "io", rest=True)],
    "hex": [
        # 한 발 내디디며 칼끝으로 상대를 겨눠 눈빛으로 누른다
        key(4, "out", x=-14, squat=40, K=(-34, 0, 0), body=10, curl=8, twist=-26, A=(-30, .62), T=-30, B=(40, .6)),
        key(4, "snap", hit=True, x=70, squat=66, F=(110, 0, 0), K=(-34, 0, 30), pelvis=6, body=14, curl=4, head=6, twist=28, A=(86, .94), T=92, B=(-24, .7)),
        key(10, "io", squat=70, body=16, T=90),
        key(4, "io", x=24, squat=24, F=(40, 16, 0), K=(0, 0, 0), body=5, twist=4, A=(20, .8), T=60, B=(0, .85)),
        key(4, "io", rest=True)],
    "cast": [
        # 칼을 옆으로 눕혀 날을 훑으며 마음을 가다듬는다
        key(6, "io", squat=36, K=(-30, 0, 0), F=(24, 0, 0), body=8, curl=12, head=14, twist=10, A=(56, .56), T=112, B=(70, .7)),
        key(6, "io", hit=True, squat=42, body=6, curl=8, head=6, A=(60, .6), T=104, B=(86, .92)),
        key(6, "io", squat=36, body=4, curl=2, head=0),
        key(6, "io", rest=True)],
    "buff": [
        # 힘이 차오른다: 어깨를 웅크렸다가 가슴을 편다
        key(4, "io", squat=40, body=14, curl=18, head=12, A=(14, .7), T=40, B=(24, .66), puff=.97),
        key(4, "out", squat=8, body=-8, curl=-14, head=-8, A=(-24, .86), T=30, B=(-14, .84), puff=1.05),
        key(6, "io", squat=12, body=-6, curl=-10),
        key(5, "io", rest=True)],
    "debuff": [
        # 무릎이 풀리고 고개가 떨어진다. 칼끝으로 땅을 짚어 버틴다
        key(3, "out", x=-16, squat=20, body=-8, curl=-6, head=-14, A=(-10, .8), T=60, B=(10, .8), face="pain"),
        key(6, "io", x=-10, squat=96, K=(-60, 0, 40), F=(30, 0, 0), pelvis=6, body=26, curl=30, head=34, A=(30, .74), T=14, B=(12, .8)),
        key(7, "io", squat=104, body=28, curl=32, head=38),
        key(6, "io", rest=True)],
}
MOVES["attack"] = MOVES["slash"]
MOVES["strong"] = MOVES["slash_strong"]  # 속성이 달라도 비싼 공격은 크게 벤다
MOVES["command"] = MOVES["power"]
