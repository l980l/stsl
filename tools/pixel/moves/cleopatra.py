"""파라오: 긴 드레스라 다리 대신 골반·허리·목의 곡선과 두 손목, 드레스 자락으로 연기한다.

손목이 따로 꺾인다: 손은 손목에 붙은 tool 이고 각도는 H(가까운 손) J(먼 손) 이다. 쥔 것은 cut/weapons/ 의 그림이다
(단검 strike, 독병 desert_recipe, 홀 queens_dignity, 앙크 방패 defend, 편 손 serpent_ritual 카드).
"""
from choreo import key

ARM = [(97, 118), (101, 112), (108, 111), (118, 121), (124, 134), (121, 150), (120, 172), (118, 180), (118, 200), (115, 235), (114, 250), (116, 253), (115, 262), (114, 290), (117, 300),
       (119, 307), (112, 311), (103, 313), (97, 311), (93, 290), (91, 270), (89, 258), (91, 250), (91, 240), (92, 220), (92, 190), (90, 175), (90, 165), (92, 150), (93, 132)]
HAND = [(95, 305), (117, 298), (119, 306), (123, 316), (126, 331), (126, 341), (121, 344), (118, 336), (120, 344), (126, 355), (123, 358), (113, 353), (102, 345), (97, 333), (96, 318)]
HAIR = [[(108, 74), (136, 84), (132, 97), (118, 101), (102, 108), (96, 116), (92, 130), (90, 165), (91, 250), (92, 262), (60, 262), (55, 180), (85, 100)],
        [(119, 174), (128, 186), (136, 205), (134, 218), (123, 240), (115, 260), (112, 250), (116, 200)]]
FAR = [(207, 192), (205.5, 210), (206, 230), (209, 241), (211, 250), (213, 270), (214.5, 290), (215, 305), (214.5, 330), (212, 350), (240, 350), (240, 250), (222, 235), (214, 195)]
SPLIT = [(158, 300), (152, 420), (142, 560), (134, 640)]


def rig(s):
    by = {b["name"]: b for b in s["bones"]}
    s["trunk"] = (s["trunk"][0], s["trunk"][1], 44)
    held = lambda name, a, b, hand, k, z, rest=0, **o: dict(name=name, key=k, role="tool", hand=hand, up="fore" + hand, a=a, b=b, r=1, z=z, rest=rest, hidden=True, image=f"cleopatra_{o.pop('img', name[:-1])}.png", **o)
    s["bones"] = [
        by["head"],
        dict(name="hair", role="cloth", a=(112, 92), b=(88, 256), r=5, z=-.7, up="head", cut=HAIR, mend=[[(93, 112), (119, 112), (120, 180), (116, 244), (91, 244)]]),
        dict(name="skirtK", role="skirt", leg="K", a=(165, 303), b=(165, 636), r=60, z=-1, cut=[SPLIT + [(-1, 640), (-1, 560), (70, 440), (97, 300)]],
             mend=[[(121, 258), (130, 258), (130, 362), (101, 362), (103, 340), (111, 300)], [(150, 300), (212, 300), (222, 420), (237, 600), (237, 617), (130, 618)]]),
        dict(name="skirtM", role="skirt", a=(165, 303), b=(165, 636), r=60, z=-1.05, copy="skirtK"),  # 크게 내디딜 때 앞뒤 자락 사이를 채운다
        dict(name="skirtF", role="skirt", leg="F", a=(171, 303), b=(171, 636), r=60, z=-.9, cut=[SPLIT[::-1] + [(240, 300), (240, 640)]]),
        dict(name="farB", role="ground", a=(212, 220), b=(224, 330), r=1, z=-2, cut=[FAR], hidden=True),
        dict(name="armA", role="arm", a=(108, 126), b=(104, 212), r=15, z=3.2, cut=[ARM], keep=[[(0, 0), (88, 0), (88, 640), (0, 640)], [(126, 0), (240, 0), (240, 640), (126, 640)]]),
        dict(name="foreA", role="fore", a=(104, 212), b=(107, 304), r=13, z=3.3, up="armA", cut=[[p for p in ARM if p[1] > 214]], keep=[[(119, 214), (117, 250), (118, 262), (116.5, 290), (120, 306), (240, 306), (240, 214)], [(0, 200), (88, 200), (88, 310), (0, 310)]]),
        dict(name="handA", key="H", role="tool", hand="A", up="foreA", a=(107, 304), b=(121, 353), r=7, z=3.25, cut=[HAND], second=.45),
        dict(name="armB", role="arm", a=(188, 124), b=(198.8, 209.4), r=15, z=-.4, image="cleopatra_arm.png"),
        dict(name="foreB", role="fore", a=(198.8, 209.4), b=(221.7, 298.6), r=13, z=-.3, up="armB", image="cleopatra_arm.png"),
        dict(name="handB", key="J", role="tool", hand="B", up="foreB", a=(107, 304), b=(121, 353), r=7, z=-.35, copy="handA", rest=-6)]
    for h, k, z, rest in (("A", "H", 3.25, 16), ("B", "J", -.35, -6)):
        s["bones"] += [held("palm" + h, (14, 40), (60, 20), h, k, z, rest), held("push" + h, (14, 8), (60, 28), h, k, z, rest), held("fist" + h, (17, 9), (31, 58), h, k, z, rest)]
    s["bones"] += [
        held("flaskA", (37, 142), (37, 5), "A", "T", 3.22, img="flask", size=1.1),
        held("bigA", (37, 134), (37, 5), "A", "T", 3.22, img="flask", size=1.6),
        held("knifeA", (31, 6), (222, 27), "A", "T", 3.22, img="dagger"),
        held("staffA", (182, 38), (5, 17), "A", "T", 3.22, 160, img="staff", thick=1.4),
        held("shieldB", (95, 190), (95, 20), "B", "S", 5, 170, img="shield")]


HANDS = ("hand", "palm", "push", "fist")


def show(a="hand", b="hand", *held):
    """가까운 손과 먼 손의 모양, 쥔 것"""
    return {**{n + "A": n != a for n in HANDS}, **{n + "B": n != b for n in HANDS}, **{n: False for n in held}}


FRONT = {"armB": 4.4, "handB": 4.35, "palmB": 4.35, "pushB": 4.35, "fistB": 4.35}  # 먼 팔을 몸 앞에 그린다

MOVES = {
    "poison": [
        # 독병을 머리 뒤로 젖혀 들고 빈손으로 겨눈다
        key(4, "out", x=-34, squat=44, K=(-44, 0, 0), F=(-4, 0, 0), pelvis=12, body=-16, curl=-14, head=8, twist=-34, A=(220, .66), T=198, H=198, B=(82, .84), J=110, hair=-6, hide=show("fist", "palm", "flaskA")),
        key(3, "io", x=-44, squat=60, body=-20, curl=-18, A=(228, .6), T=222, H=222),
        # 한 발 미끄러져 나가며 팔꿈치가 먼저, 손목이 나중에 넘어온다
        key(2, "in", x=50, squat=44, F=(104, 0, 0), pelvis=2, body=4, curl=-6, twist=-4, A=(178, .7), T=226, H=226, B=(60, .7), hair=26),
        key(2, "out", hit=True, x=124, squat=84, F=(176, 0, 0), K=(6, 0, 0), pelvis=12, body=26, curl=14, head=2, twist=34, A=(112, .97), T=104, H=104, B=(-36, .74), J=-60, hair=40),
        key(7, "out", x=134, squat=94, body=32, curl=20, A=(72, .95), H=60, T=60, hair=6, hide=show("push", "hand")),
        key(5, "io", x=70, squat=34, F=(94, 0, 0), K=(20, 0, 0), pelvis=4, body=8, curl=4, head=0, twist=6, A=(40, .74), H=40, B=(0, .85), J=0, hair=-6, hide={}),
        key(5, "io", rest=True)],
    "poison_strong": [
        # 큰 독병을 품에 안고 웅크린다
        key(5, "out", x=-24, squat=96, K=(-44, 0, 0), F=(30, 0, 0), pelvis=4, body=24, curl=22, head=16, twist=-8, A=(44, .6), H=150, T=150, J=130, grab=1, hair=8, hide=show("fist", "fist", "bigA"), z=FRONT),
        # 두 손으로 머리 위로 치켜들며 등을 활처럼 젖힌다
        key(5, "out", x=-40, squat=0, F=(0, 0, 0), pelvis=14, body=-18, curl=-24, head=-10, twist=0, A=(194, .95), H=188, T=188, J=172, hair=-8, z={}),
        key(3, "io", x=-46, squat=12, body=-24, curl=-30, A=(208, .9), H=212, T=212, J=196, hair=-12),
        # 크게 내디디며 온몸을 접어 내던진다
        key(2, "in", x=90, squat=30, F=(170, 0, 0), pelvis=2, body=2, curl=-12, head=4, A=(182, .92), H=208, T=208, J=192, hair=34),
        key(2, "out", hit=True, x=180, squat=120, F=(252, 0, 0), K=(40, 0, 0), pelvis=16, body=40, curl=22, head=0, twist=12, A=(108, .95), H=96, T=96, J=90, hair=54, face="shout"),
        key(8, "out", x=192, squat=134, body=50, curl=30, grab=0, A=(66, .95), H=66, B=(58, .95), J=62, hair=6, hide=show("push", "push")),
        key(6, "io", x=100, squat=48, F=(130, 0, 0), K=(44, 0, 0), pelvis=4, body=14, curl=8, head=0, twist=2, A=(34, .74), H=40, B=(20, .8), J=20, hair=-8, face="", hide={}),
        key(6, "io", rest=True)],
    "slash": [
        # 단검을 어깨 너머로 감아 올리고 빈손을 앞으로 뻗는다
        key(4, "out", x=-34, squat=48, K=(-46, 0, 0), F=(0, 0, 0), pelvis=12, body=-14, curl=-14, head=8, twist=-38, A=(212, .68), T=244, H=184, B=(78, .8), J=100, hair=-6, hide=show("fist", "palm", "knifeA")),
        key(2, "io", x=-42, squat=60, body=-18, T=254, H=194),
        key(2, "in", x=80, squat=50, F=(150, 0, 0), pelvis=2, body=6, curl=-4, twist=-10, A=(186, .74), T=246, H=186, hair=28),
        # 비스듬히 내려 벤다
        key(3, "out", arc=("T", 1), hit=True, x=166, squat=104, F=(230, 0, 0), K=(16, 0, 0), pelvis=14, body=32, curl=18, head=-2, twist=36, A=(66, .94), T=46, H=-14, B=(-60, .76), J=-80, hair=44, face="shout"),
        key(7, "out", x=176, squat=112, body=36, curl=22, A=(56, .92), T=36, H=-24, hair=8),
        key(5, "io", x=94, squat=40, F=(120, 0, 0), K=(30, 0, 0), pelvis=4, body=10, curl=4, twist=4, A=(24, .76), T=60, H=0, B=(0, .85), J=0, hair=-6, face="", hide=show("fist", "hand", "knifeA")),
        key(5, "io", hide={}, rest=True)],
    "curse": [
        # 손바닥을 가슴 앞에 모으고 몸을 뒤로 감는다
        key(4, "out", x=-34, squat=46, K=(-46, 0, 0), F=(0, 0, 0), pelvis=-6, body=12, curl=18, head=6, twist=-32, A=(70, .46), H=150, B=(76, .62), J=150, hair=4, hide=show("push", "push")),
        key(3, "io", x=-42, squat=60, body=14, curl=22, twist=-38, A=(56, .4), H=140, B=(70, .56)),
        # 허리가 풀리며 손바닥이 곧게 뻗는다
        key(3, "snap", hit=True, x=110, squat=76, F=(170, 0, 0), K=(-6, 0, 0), pelvis=14, body=14, curl=-10, head=4, twist=36, A=(96, .98), H=178, B=(-70, .82), J=-100, hair=44, face="shout", hide=show("push", "hand")),
        key(9, "io", x=118, squat=84, body=17, curl=-8, H=170, hair=4),
        key(5, "io", x=54, squat=30, F=(76, 0, 0), K=(10, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=4, A=(30, .76), H=40, B=(0, .85), J=0, hair=-6, face="", hide={}),
        key(5, "io", rest=True)],
    "curse_strong": [
        # 두 손을 배 앞에 엇걸고 낮게 가라앉는다
        key(5, "out", squat=104, K=(-50, 0, 0), F=(36, 0, 0), pelvis=2, body=26, curl=24, head=24, twist=-8, A=(30, .56), H=70, B=(24, .58), J=50, hair=10, hide=show("palm", "palm"), z=FRONT),
        # 저주를 끌어 올리며 두 팔을 하늘로 펼친다
        key(6, "out", x=-24, squat=-8, K=(-34, 0, 0), F=(0, 0, 0), pelvis=12, body=-16, curl=-24, head=-16, twist=-10, A=(212, .92), H=190, B=(142, .94), J=160, hair=-8, z={}),
        key(3, "io", x=-30, body=-20, curl=-28, A=(218, .88), H=204, hair=12),
        # 두 손바닥을 한꺼번에 내지른다
        key(2, "in", x=60, squat=46, F=(140, 0, 0), pelvis=2, body=6, curl=-6, head=0, A=(150, .5), H=170, B=(120, .5), J=166, hair=36, hide=show("push", "push")),
        key(3, "snap", hit=True, x=160, squat=108, F=(230, 0, 0), K=(14, 0, 0), pelvis=16, body=28, curl=4, head=0, twist=16, A=(100, .98), H=180, B=(86, .98), J=166, hair=52, face="shout"),
        key(9, "io", x=170, squat=118, body=32, curl=6, H=174, J=160, hair=6),
        key(6, "io", x=84, squat=42, F=(110, 0, 0), K=(26, 0, 0), pelvis=4, body=10, curl=4, twist=4, A=(28, .76), H=36, B=(8, .82), J=8, hair=-8, face="", hide={}),
        key(6, "io", rest=True)],
    "hex": [
        # 허리를 틀어 손을 입가로 거둔다
        key(5, "io", x=-20, squat=24, K=(-14, 0, 0), pelvis=-14, body=12, curl=-4, head=-8, twist=-24, A=(104, .42), H=176, B=(16, .62), J=30, hair=-4, hide=show("palm", "hand")),
        # 골반이 앞으로 흐르며 손바닥을 내민다
        key(5, "out", hit=True, x=52, squat=36, F=(84, 0, 0), K=(-10, 0, 0), pelvis=18, body=-8, curl=-10, head=14, twist=24, A=(92, .94), H=90, hair=22),
        # 손끝을 말아 부른다
        key(4, "io", x=42, squat=30, pelvis=10, body=-10, head=2, A=(84, .7), H=172, hair=-4),
        key(5, "io", x=52, squat=36, pelvis=18, body=-8, head=14, A=(90, .92), H=98, hair=8),
        key(6, "io", rest=True)],
    "power": [
        # 홀을 짚고 고개를 숙여 숨을 모은다
        key(5, "out", squat=74, K=(-34, 0, 0), F=(26, 0, 0), pelvis=4, body=20, curl=20, head=20, twist=-8, A=(56, .66), T=172, H=112, B=(24, .6), J=40, hair=6, hide=show("fist", "palm", "staffA")),
        key(3, "io", squat=84, body=24, curl=24, head=24),
        # 가슴을 열며 두 팔을 하늘로 치켜든다
        key(4, "out", hit=True, x=6, squat=-10, K=(0, 0, 0), F=(0, 0, 0), pelvis=14, body=-12, curl=-20, head=-18, twist=14, A=(198, .95), T=190, H=130, B=(138, .95), J=150, hair=-12, puff=1.03),
        key(10, "io", squat=-6, body=-14, curl=-22, head=-20, T=182, H=122, hair=16),
        key(4, "io", squat=20, pelvis=4, body=4, curl=2, head=0, twist=0, A=(50, .66), T=172, H=112, B=(30, .84), J=30, hair=-4, puff=1),
        key(4, "io", hide={}, rest=True)],
    "guard": [
        # 금빛 앙크 방패를 끌어 올려 몸을 가리고 두 손으로 버틴다
        key(4, "out", x=-6, squat=20, body=-6, twist=-10, B=(40, .7), J=60, S=140, A=(40, .6), H=60, hide=show("push", "fist", "shieldB")),
        key(4, "snap", hit=True, x=-34, squat=104, K=(-84, 0, 0), F=(30, 0, 0), pelvis=10, body=20, curl=14, head=-4, twist=20, B=(84, .6), J=90, S=184, A=(84, .62), H=120, hair=20),
        key(10, "io", x=-40, squat=112, body=22, curl=16, S=181, hair=4),
        key(4, "io", x=-14, squat=30, K=(-20, 0, 0), F=(6, 0, 0), pelvis=2, body=2, curl=2, head=0, twist=0, B=(34, .74), J=50, S=150, A=(30, .7), H=50),
        key(4, "io", hide={}, rest=True)],
    "cast": [
        # 두 손을 가슴에 모았다가 앞으로 펼친다
        key(5, "io", x=-14, squat=30, pelvis=-6, body=12, curl=14, head=14, twist=-12, A=(70, .42), H=130, B=(60, .5), J=130, hide=show("palm", "palm")),
        key(5, "out", hit=True, x=30, squat=16, F=(50, 0, 0), pelvis=12, body=-8, curl=-12, head=0, twist=14, A=(106, .88), H=112, B=(70, .92), J=90, hair=16),
        key(6, "io", x=32, squat=20, A=(102, .9), H=102, hair=2),
        key(6, "io", hide={}, rest=True)],
    "buff": [
        # 손바닥을 위로 하고 가슴을 편다. 머리카락이 떠오른다
        key(4, "io", squat=36, body=12, curl=16, head=16, A=(24, .66), H=50, B=(24, .66), J=50, puff=.98, hide=show("palm", "palm")),
        key(5, "out", squat=-8, pelvis=8, body=-10, curl=-16, head=-14, A=(66, .72), H=126, B=(78, .84), J=130, hair=18, puff=1.03),
        key(7, "io", squat=-4, body=-8, curl=-14, A=(72, .74), hair=26),
        key(5, "io", hide={}, rest=True)],
    "debuff": [
        # 휘청 물러났다가 가슴을 짚고 무너져 앉는다
        key(3, "out", x=-34, squat=20, K=(-30, 0, 0), pelvis=-8, body=-12, curl=-12, head=-18, A=(40, .6), H=60, B=(60, .74), J=100, hair=-12, face="pain", hide=show("push", "push")),
        key(6, "io", x=-20, squat=150, K=(-60, 0, 0), F=(24, 0, 0), pelvis=6, body=22, curl=28, head=32, A=(76, .42), H=150, B=(24, .86), J=30, hair=24, hide=show("push", "hand")),
        key(7, "io", squat=160, body=25, curl=31, head=38, hair=10),
        key(6, "io", rest=True)],
}
MOVES["attack"] = MOVES["slash"]
MOVES["command"] = MOVES["power"]
