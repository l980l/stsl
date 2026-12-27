"""깃발을 든 성녀: 깃대를 창처럼 찌르고 휘두르며, 하늘을 가리켜 빛을 부르고, 깃발을 세워 동료를 북돋운다."""
from choreo import key

HAND_A = [(29, 318), (47, 320), (52, 322), (62, 338), (62, 356), (58, 370), (44, 364), (30, 350)]
HAND_B = [(189, 206), (194, 201), (202, 199), (210, 203), (212, 212), (211, 224), (207, 230), (199, 233), (188, 236), (181, 228), (181, 220)]
# 깃대의 가운데 줄 (y, x): 원래 그림에서 조금 휘어 있어 축으로 편다
ROD = [(3, 230), (20, 227.7), (35, 225.7), (75, 219.7), (135, 211.3), (190, 203.3), (240, 196), (300, 188), (380, 177.3), (480, 165), (605, 150.5)]
TOP, FIST = (230, 3), (200.5, 214)


def rod(y):
    for (y0, x0), (y1, x1) in zip(ROD, ROD[1:]):
        if y <= y1:
            return x0 + (x1 - x0) * (y - y0) / (y1 - y0)
    return ROD[-1][1]


def strip(y0, y1, w=4.2):
    ys = [y0, *(y for y, _ in ROD if y0 < y < y1), y1]
    return [(rod(y) - w, y) for y in ys] + [(rod(y) + w, y) for y in ys[::-1]]


HEAD = [(231, -1), (234, 8), (233, 14), (231, 20), (225, 20), (224, 12), (228, 4)]
FLAG = [(224, 17), (232, 17), (236, 40), (242, 80), (244, 140), (249, 200), (249, 228), (240, 246), (224, 268), (231, 296), (233, 316), (228, 342), (222, 372), (214, 368), (215, 350), (220, 330), (209, 304), (207, 284),
        (213, 240), (219, 195), (209, 178), (198, 170), (186, 163), (178, 151), (190, 112), (205, 76), (219, 36)]


def line(grip):
    """쥔 곳에서 창끝으로 그은 직선에서 깃대 그림이 벗어난 만큼 → axis"""
    ax, ay = rod(grip), grip
    L = ((TOP[0] - ax) ** 2 + (TOP[1] - ay) ** 2) ** .5
    ux, uy = (TOP[0] - ax) / L, (TOP[1] - ay) / L
    return sorted(((x - ax) * ux + (y - ay) * uy, -(x - ax) * uy + (y - ay) * ux) for y, x in ROD)


GRIPS = (214, 275, 335, 400, 150)  # 손이 깃대를 미끄러지며 쥐는 자리: 0 처음 쥔 곳, 1~3 점점 밑동 쪽, 4 천 바로 아래


def slide(i, **show):
    """i 번째 자리를 쥔다"""
    return {f"{n}{j}": j != i for n in ("pole", "flag") for j in range(5)} | show


def behind(i):
    """깃발이 얼굴과 뻗은 팔을 가리지 않게 몸 뒤로 보낸다"""
    return {f"flag{i}": -3, f"pole{i}": -2.9}


def rig(s):
    by = {b["name"]: b for b in s["bones"]}
    by["foreA"].update(cut=[HAND_A])
    by["foreB"].update(b=FIST, hold=[], cut=[HAND_B])
    tasset = [[(50, 282), (62, 279), (112, 288), (128, 286), (140, 290), (147, 300), (153, 356), (144, 346), (138, 343), (92, 343), (66, 354), (60, 338), (52, 322)]]
    by["thighA"].update(keep=tasset, mend=[[(54, 285), (100, 285), (100, 356), (54, 356)]])
    by["thighB"].update(keep=tasset, mend=[[(97, 288), (140, 288), (142, 350), (97, 350)]])
    first = dict(role="tool", key="T", hand="B", up="foreB", b=TOP, r=1, z=4.45, thick=1.25)
    for i in (1, 2, 3, 4, 0):  # 0 이 마지막이라야 다른 손이 이 깃대를 잡는다
        y = GRIPS[i]
        a = (rod(y), y)
        L = ((TOP[0] - a[0]) ** 2 + (TOP[1] - y) ** 2) ** .5
        s["bones"] += [
            dict(name=f"flag{i}", role="cloth", a=(228.5, 18), b=(222, 366), r=4, z=4.4, up=f"pole{i}", cut=[] if i else [FLAG], hold=[] if i else [((217, 50), (194, 148), 5)], mend=[] if i else [strip(20, 176, 5.5)], **({"copy": "flag0", "hidden": True} if i else {})),
            dict(first, name=f"pole{i}", a=a, axis=line(y), second=-105 / L, **({"copy": "pole0", "hidden": True} if i else dict(
                cut=[HEAD, strip(18, 199), strip(233, 607)],
                clone=[(strip(89, 104), (2, -15)), (strip(118, 132), (-2, 14)), (strip(238, 276), (5, -38))])))]


def fold(ease="io"):
    """깃대를 처음 자리로 세우고 숨을 고른다. 짚은 채로 고쳐 쥘 때는 "out" 이라야 밑동이 땅에 박히지 않는다"""
    return [key(5, ease, hide=slide(0), z={}, x=16, squat=10, F=(26, 10, 0), K=(0, 0, 0), pelvis=2, body=6, curl=4, head=4, twist=6, A=(4, .9), B=(73, .78), T=174, grab=0, cloth=12, face="", puff=1),
            key(5, "io", rest=True)]


def rise():
    """꿇었던 무릎을 편다: 손이 깃대를 타고 올라간다"""
    return [key(3, "out", hide=slide(1), x=4, squat=76, F=(40, 0, 0), K=(-40, 0, 10), pelvis=6, body=16, curl=8, head=6, twist=6, A=(20, .8), B=(80, .8), T=175, cloth=16, face="")] + fold("out")


MOVES = {
    "holy_strike": [
        # 깃대를 눕히며 뒷손으로 밑동을 잡고 허리를 비튼다
        key(4, "io", hide=slide(1), x=-24, squat=60, K=(-60, 0, 0), F=(20, 0, 0), pelvis=4, body=8, curl=8, head=2, twist=-34, B=(60, .62), T=108, grab=1, cloth=-20),
        key(3, "io", hide=slide(2), x=-40, squat=84, K=(-60, 0, 0), body=6, curl=10, twist=-44, B=(30, .5), T=94, cloth=-40),
        # 앞발을 던지며 창끝으로 꿰뚫는다
        key(3, "in", hit=True, hide=slide(3), x=130, squat=98, F=(210, 0, 0), K=(-60, 0, 10), pelvis=12, body=26, curl=2, head=-4, twist=30, B=(88, .99), T=88, cloth=14, face="shout"),
        key(7, "out", x=140, squat=104, body=28, T=87, cloth=-44),
        key(5, "io", hide=slide(1), x=70, squat=44, F=(100, 20, 0), K=(-20, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(70, .7), T=130, cloth=-10, face="")] + fold(),
    "holy_strike_strong": [
        # 깃발을 하늘 높이 들어 빛을 모으고
        key(5, "out", hide=slide(1), x=-20, squat=4, K=(-30, 0, 0), F=(14, 0, 0), pelvis=-4, body=-8, curl=-14, head=-14, twist=-14, A=(206, .95), B=(150, .97), T=178, cloth=-46, puff=1.03),
        key(3, "io", squat=0, cloth=-20),
        # 웅크렸다가
        key(3, "io", hide=slide(2), z={"flag2": -2}, x=20, squat=112, K=(-30, 0, 30), F=(50, 0, 0), pelvis=14, body=30, curl=20, head=-6, twist=-36, B=(60, .5), T=112, grab=1, cloth=20, puff=1),
        # 뛰어올라
        key(4, "out", x=170, squat=-120, K=(110, 170, 50), F=(230, 210, -20), pelvis=0, body=-6, curl=-12, head=8, twist=-44, B=(120, .62), T=96, cloth=16, face="shout"),
        # 온몸을 실어 내리꽂는다
        key(3, "in", hit=True, hide=slide(3), z={}, x=330, squat=138, F=(420, 0, 0), K=(150, 0, 20), pelvis=18, body=40, curl=16, head=-8, twist=30, B=(74, .99), T=68, cloth=26),
        key(9, "out", x=338, squat=146, body=43, curl=18, T=66, cloth=-26),
        key(5, "io", hide=slide(1), x=230, squat=50, F=(280, 24, 0), K=(150, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, B=(70, .7), T=130, cloth=-10, face=""),
        key(4, "io", x=110, squat=26, F=(130, 0, 0), K=(90, 40, 0), T=150)] + fold(),
    "blunt": [
        # 깃대를 어깨 너머로 크게 넘겼다가
        key(5, "io", hide=slide(1), z={"flag1": -2}, x=-30, squat=50, K=(-60, 0, 0), F=(14, 0, 0), pelvis=-2, body=-8, curl=-6, head=6, twist=-34, B=(120, .7), T=216, grab=1, cloth=-20),
        key(2, "io", squat=60, T=226),
        # 한 발 내디디며 내려친다
        key(3, "in", hit=True, hide=slide(2), z={}, x=96, squat=96, F=(170, 0, 0), K=(-60, 0, 10), pelvis=12, body=32, curl=20, head=0, twist=30, B=(74, .97), T=58, cloth=40, face="shout"),
        key(7, "out", x=102, squat=104, body=35, curl=22, T=52, cloth=-10),
        key(5, "io", hide=slide(1), x=56, squat=40, F=(86, 20, 0), K=(-20, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(80, .7), T=124, cloth=0, face="")] + fold(),
    "holy_blunt": [
        # 깃대를 옆구리에 끼고 달려가
        key(4, "io", hide=slide(2), x=-20, squat=66, K=(-50, 0, 10), F=(20, 0, 0), pelvis=8, body=20, curl=12, head=-4, twist=-34, B=(50, .56), T=102, grab=1, cloth=10),
        key(3, "io", x=110, squat=46, K=(180, 70, 20), F=(20, 0, 44), pelvis=16, body=30, curl=6, head=-10, T=98, cloth=-10, face="shout"),
        key(3, "io", x=240, squat=34, K=(190, 0, 20), F=(290, 90, -20), body=26, T=96, cloth=6),
        # 온몸으로 들이받는다
        key(3, "in", hit=True, hide=slide(3), x=370, squat=110, F=(450, 0, 0), K=(190, 0, 16), pelvis=20, body=40, curl=6, head=-14, twist=34, B=(88, .99), T=94, cloth=20),
        key(6, "out", x=380, squat=116, body=42, T=93, cloth=-36),
        key(4, "io", hide=slide(1), x=260, squat=46, F=(310, 24, 0), K=(180, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(70, .7), T=130, cloth=-10, face=""),
        key(3, "io", x=120, squat=26, F=(140, 0, 0), K=(100, 40, 0), T=150)] + fold(),
    "holy_blunt_strong": [
        # 깃발을 머리 위에서 한 바퀴 돌리고
        key(4, "io", hide=slide(1), z={"flag1": -2}, x=-20, squat=44, K=(-40, 0, 0), F=(20, 0, 0), body=6, curl=4, twist=-30, A=(-30, .8), B=(110, .8), T=230, cloth=30),
        key(4, "lin", x=0, squat=20, body=-4, curl=-8, head=-4, twist=20, B=(116, .96), T=50, cloth=50),
        key(4, "lin", x=20, squat=30, F=(60, 0, 0), body=0, twist=-20, T=-130),
        key(1, "lin", T=195),
        # 뛰어오르며 두 손으로 넘겨 들었다가
        key(3, "out", x=160, squat=-90, K=(90, 130, 40), F=(210, 170, -20), pelvis=-4, body=-16, curl=-18, head=8, twist=-34, B=(140, .8), T=222, grab=1, cloth=10, face="shout"),
        # 땅이 갈라지게 내려친다
        key(3, "in", hit=True, hide=slide(2), z={}, x=310, squat=150, F=(400, 0, 0), K=(180, 0, 20), pelvis=16, body=44, curl=30, head=0, twist=30, B=(80, .97), T=66, cloth=46),
        key(9, "out", x=316, squat=158, body=47, curl=32, T=64, cloth=-14),
        key(5, "io", hide=slide(1), x=220, squat=50, F=(270, 24, 0), K=(150, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, B=(80, .7), T=124, cloth=0, face=""),
        key(4, "io", x=110, squat=26, F=(130, 0, 0), K=(90, 40, 0), T=150)] + fold(),
    "holy_bolt": [
        # 하늘을 가리켜 빛을 움켜쥐고
        key(5, "out", x=-20, squat=22, K=(-44, 0, 0), F=(10, 0, 0), pelvis=-4, body=-10, curl=-14, head=-14, twist=-34, A=(196, .97), B=(77, .85), T=174, cloth=-24),
        key(3, "io", squat=34, A=(214, .72), B=(83, .83)),
        # 적에게 던진다
        key(3, "in", hit=True, x=50, squat=60, F=(110, 0, 0), K=(-44, 0, 16), pelvis=8, body=22, curl=8, head=0, twist=40, A=(90, .99), hide=slide(2), z=behind(2), B=(20, .66), T=212, cloth=30, face="shout"),
        key(7, "out", x=56, squat=66, body=25, A=(84, .97), B=(24, .6), cloth=-14),
        key(3, "out", hide=slide(1), z={}, x=34, squat=40, F=(70, 14, 0), K=(-20, 0, 0), pelvis=4, body=12, curl=6, head=2, twist=14, A=(40, .7), B=(74, .68), T=182, cloth=10, face="")] + fold("out"),
    "holy_fire_strong": [
        # 가슴에 손을 얹고 고개를 숙여 불꽃을 품었다가
        key(6, "io", x=-10, squat=70, K=(-50, 0, 10), F=(20, 0, 0), pelvis=4, body=22, curl=24, head=26, twist=14, A=(52, .5), B=(97, .52), T=176, hide=slide(1), cloth=10, puff=.97, face="shut"),
        key(6, "io", squat=80, body=25, curl=27, head=30, A=(56, .48), B=(110, .55), cloth=-8),
        # 온몸을 활짝 열어 터뜨린다
        key(3, "out", hit=True, hide=slide(4), x=20, squat=24, F=(60, 0, 0), K=(-60, 0, 0), pelvis=-4, body=-12, curl=-22, head=-14, twist=-16, A=(-104, .97), B=(99, .99), T=172, cloth=-70, puff=1.06, face="shout"),
        key(10, "io", squat=18, body=-14, curl=-24, head=-16, A=(-110, .97), cloth=-40)] + fold(),
    "power": [
        # 깃발을 낮게 끌어 숨을 모으고
        key(5, "io", hide=slide(1), z={"flag1": -2}, x=-20, squat=70, K=(-50, 0, 0), F=(16, 0, 0), pelvis=4, body=22, curl=18, head=14, twist=-24, A=(-20, .8), B=(48, .7), T=236, cloth=-30, puff=.97),
        key(1, "io", squat=74, T=240),
        # 높이 쳐들어 휘날린다
        key(4, "out", hide=slide(0), z={}, x=10, squat=-6, F=(30, 0, 0), K=(-40, 0, 0), pelvis=-4, body=-8, curl=-14, head=-12, twist=10, A=(-50, .86), B=(136, .99), T=166, cloth=40, puff=1.04, face="shout"),
        # 땅에 내리꽂아 세우고 하늘을 가리킨다
        key(2, "in", hit=True, hide=slide(4), x=14, squat=20, F=(50, 0, 0), body=-6, curl=-10, head=-10, twist=-10, A=(206, .97), B=(100, .98), T=176, cloth=-64),
        key(10, "io", squat=16, body=-9, curl=-14, head=-14, A=(208, .98), B=(98, .98), cloth=-34),
        key(3, "io", squat=18, body=0, curl=0, head=0, A=(90, .5), B=(104, .99), cloth=-10, puff=1, face="")] + fold(),
    "guard": [
        # 깃대를 두 손으로 비껴 들어 천을 방패처럼 드리운다
        key(5, "io", x=-6, squat=26, body=4, curl=2, twist=-14, B=(76, .74), T=156, grab=1, cloth=-10),
        key(4, "snap", hit=True, x=-26, squat=92, K=(-80, 0, 0), F=(56, 0, 0), pelvis=4, body=14, curl=12, head=-2, twist=14, B=(104, .8), T=140, cloth=-52),
        key(9, "io", x=-30, squat=98, body=16, curl=14, T=139, cloth=-36)] + fold(),
    "hex": [
        # 깃대를 짚고 심판의 손가락으로 상대를 가리킨다
        key(5, "io", x=-16, squat=20, K=(-34, 0, 0), pelvis=-2, body=-6, curl=-8, head=-10, twist=-30, A=(-40, .74), B=(74, .82), T=174, cloth=-16),
        key(4, "snap", hit=True, x=40, squat=56, F=(96, 0, 0), K=(-34, 0, 10), pelvis=6, body=16, curl=6, head=4, twist=38, A=(92, .99), hide=slide(1), z=behind(1), B=(62, .5), T=190, cloth=30),
        key(9, "io", x=44, squat=60, body=18, A=(88, .98), B=(67, .49), cloth=4)] + fold("out"),
    "cast": [
        # 깃대를 세운 채 무릎을 꿇고 고개를 숙여 기도하다가
        key(6, "io", hide=slide(2), x=-6, squat=150, K=(-80, 0, 40), F=(46, 0, 0), pelvis=2, body=12, curl=14, head=26, twist=16, A=(66, .48), B=(92, .91), T=177, cloth=10, face="shut"),
        # 고개를 들며 빛을 청한다
        key(5, "io", hit=True, squat=146, body=-2, curl=-6, head=-14, A=(126, .84), B=(77, .94), cloth=-30),
        key(8, "io", squat=144, body=-4, curl=-8, head=-16, A=(130, .88), cloth=-16)] + rise(),
    "buff": [
        # 깃발이 바람을 받고 고개를 든다
        key(4, "io", squat=36, K=(-24, 0, 0), body=12, curl=14, head=14, A=(16, .8), B=(95, .7), T=172, cloth=20, puff=.97),
        key(4, "out", hide=slide(4), squat=0, K=(-24, 0, 0), F=(18, 0, 0), pelvis=-4, body=-8, curl=-14, head=-14, twist=-16, A=(-40, .92), B=(91, .97), T=174, cloth=-56, puff=1.05),
        key(6, "io", body=-6, curl=-10, cloth=-30),
        key(6, "io", rest=True)],
    "debuff": [
        # 무릎이 꺾이고 깃대에 매달려 버틴다
        key(3, "out", x=-16, squat=24, K=(-20, 0, 0), body=-10, curl=-6, head=-14, A=(-24, .84), B=(70, .82), T=168, cloth=20, face="pain"),
        key(6, "io", hide=slide(2), x=-4, squat=152, K=(-80, 0, 40), F=(40, 0, 0), pelvis=6, body=26, curl=26, head=30, twist=20, A=(4, .86), B=(104, .83), T=166, cloth=-6),
        key(4, "io", squat=158, body=28, curl=28, head=36, B=(109, .85), cloth=0)] + rise(),
}
MOVES["attack"] = MOVES["blunt"]
MOVES["command"] = MOVES["power"]
