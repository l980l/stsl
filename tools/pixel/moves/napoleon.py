"""전장을 지휘하는 황제: 조끼에 넣었던 손으로 허리의 칼을 뽑아 베고, 칼끝으로 돌격을, 망원경과 손짓으로 포격을 명령한다."""
from choreo import key

HAND = [(71, 213), (77, 210), (93, 201), (93, 239), (80, 240), (73, 242), (70, 232)]
CUFF = [(20, 214), (47, 214), (70, 208), (75, 212), (73, 242), (80, 240), (76, 248), (60, 253), (30, 253), (18, 235)]
CORD = [(66, 149), (100, 146), (100, 200), (92, 201), (77, 210), (68, 211), (64, 190)]
FIST = [(127, 284), (133, 276), (143, 270), (150, 267), (158, 266), (170, 272), (178, 286), (174, 291), (166, 299), (152, 307), (143, 301), (137, 292), (135, 285)]
HILT = [[(134, 266), (145, 265), (147, 275), (141, 280), (134, 275)],
        [(133, 276), (139, 279), (136, 290), (138, 300), (144, 308), (152, 310), (146, 315), (139, 311), (131, 299), (130, 285)],
        [(138, 313), (155, 306), (170, 301), (173, 305), (170, 309), (160, 312), (146, 316), (142, 320), (138, 318)]]
GRIP = [(141, 279), (149, 273), (161, 305), (150, 310)]
SHEATH = [(151, 313), (160, 311), (166, 311), (171, 336), (179, 358), (192, 402), (230, 514), (229, 524), (221, 519), (205, 470), (176, 388), (160, 339)]
AROUND = [(120, 262), (150, 262), (158, 266), (170, 272), (178, 286), (177, 297), (172, 312), (172, 345), (160, 345), (147, 322), (134, 322), (126, 300)]  # 손과 자루 둘레의 자투리: 버리고 바지와 외투 색으로 메운다
TAIL_B = [(166, 298), (174, 293), (183, 291), (186, 318), (192, 380), (194, 402), (185, 392), (164, 336), (160, 311)]
TAIL_A = [(61, 249), (77, 249), (67, 272), (59, 296), (54, 310), (50, 328), (47, 328), (52, 300)]


def rig(s):
    by = {b["name"]: b for b in s["bones"]}
    by["armA"].update(keep=[CORD])
    by["foreA"].update(b=(82, 223), hold=[], cut=[CUFF, HAND], keep=[[(93, 190), (130, 190), (130, 260), (93, 260)]])
    by["foreB"].update(b=(154, 285), cut=[FIST])
    s["bones"].insert(0, dict(name="scrap", role="ground", a=(150, 290), b=(150, 300), r=1, z=1, hidden=True, cut=[AROUND]))
    s["bones"] += [
        dict(name="tailA", role="cloth", a=(68, 254), b=(50, 328), r=5, z=-.4, cut=[TAIL_A]),
        dict(name="tailB", role="cloth", a=(176, 300), b=(190, 398), r=2, z=-.5, cut=[TAIL_B]),
        dict(name="sheath", role="ground", a=(158, 312), b=(226, 520), r=6, z=2, cut=[SHEATH]),
        dict(name="sheath1", role="ground", a=(158, 312), b=(130, 520), r=6, z=-2, image="napoleon_sheath1.png", hidden=True),
        dict(name="sheath2", role="ground", a=(158, 312), b=(4, 450), r=6, z=-2, image="napoleon_sheath2.png", hidden=True),
        dict(name="hilt", role="ground", a=(158, 312), b=(140, 270), r=2, z=2.2, cut=HILT, mend=[GRIP]),
        dict(name="sabre", key="T", role="tool", hand="A", up="foreA", a=(33, 40), b=(386, 40), r=1, z=5.2, image="napoleon_sabre.png", size=.76, thick=1.45, hidden=True, rest=19, second=.42),
        dict(name="glass", key="U", role="tool", hand="A", up="foreA", a=(38, 19), b=(98, 19), r=1, z=5.3, image="napoleon_spyglass.png", size=.95, hidden=True, rest=90)]


IN = {"sabre": 1.9}  # 칼집 안에 있는 동안 날은 칼집 뒤에 그린다
HIGH = {"armA": 2.6, "sabre": 2.5}  # 치켜든 팔은 머리 뒤로 지나가 얼굴을 가리지 않는다


def out(back=0, drawn=True):
    """칼을 뽑았다. back 은 몸을 낮출 때 칼집이 뒤로 젖혀진 정도 (0 그대로, 1, 2)"""
    return {"sabre": not drawn, "hilt": drawn, "sheath": back != 0, "sheath1": back != 1, "sheath2": back != 2}


def draw(a=3, b=3):
    """조끼에서 손을 빼 아래로 내리고, 몸을 틀어 왼쪽 허리의 자루를 쥔다"""
    return [key(a, "out", x=-14, squat=34, K=(-34, 0, 0), F=(14, 0, 0), pelvis=2, body=2, curl=2, head=4, twist=-22, A=(-14, .74), B=(-8, .84), tailA=8, tailB=6),
            key(b, "io", x=-18, squat=74, K=(-52, 0, 0), F=(34, 0, 0), pelvis=6, body=22, curl=16, head=-4, twist=34, A=(24, .98), B=(-16, .84))]


def sheathe():
    """칼끝을 칼집에 되돌리고 손을 조끼에 넣는다"""
    return [key(4, "io", x=20, squat=40, F=(34, 10, 0), K=(-10, 0, 0), pelvis=4, body=16, curl=12, head=6, twist=30, A=(26, .96), T=13, B=(-14, .84), hide=out(), z=IN, face="", tailA=0, tailB=0),
            key(5, "io", hide={}, z={}, rest=True)]


MOVES = {
    "slash": draw() + [
        # 발도: 앞발을 던지며 칼집에서 곧장 올려 벤다
        key(1, "lin", hide=out(), z=IN, x=16, squat=70, F=(100, 34, -14), K=(-56, 0, 6), A=(50, .84), T=19, B=(-24, .84)),
        key(3, "out", arc=("T", 1), hit=True, hide=out(2), z={}, x=128, squat=94, F=(204, 0, 0), K=(-56, 0, 8), pelvis=8, body=10, curl=-14, head=2, twist=42, A=(122, .97), T=140, B=(-52, .84), face="shout", tailA=30, tailB=26),
        key(7, "out", x=138, squat=100, body=6, curl=-18, A=(128, .95), T=150, tailA=14, tailB=10),
        key(4, "io", hide=out(1), x=70, squat=40, F=(110, 20, 0), K=(-20, 0, 0), pelvis=4, body=8, curl=2, head=0, twist=10, A=(70, .7), T=80, B=(-16, .84), face="")] + sheathe(),
    "blunt": draw() + [
        # 칼을 하늘로 뽑아 들고 무릎을 높이 들었다가
        key(3, "out", hide=out(1), z=HIGH, x=4, squat=-10, F=(64, 100, -20), K=(-20, 0, 0), pelvis=-4, body=-10, curl=-14, head=-6, twist=-18, A=(190, .97), T=192, B=(-30, .8), face="shout", tailA=16, tailB=10),
        # 발을 구르며 칼끝으로 적진을 가리킨다: 돌격!
        key(3, "in", arc=("T", .8), hit=True, hide=out(2), z={}, x=96, squat=82, F=(170, 0, 0), K=(-36, 0, 6), pelvis=10, body=22, curl=4, head=-2, twist=40, A=(92, .99), T=90, B=(-52, .84), tailA=30, tailB=26),
        key(8, "out", x=102, squat=88, body=24, T=88, tailA=12, tailB=8),
        key(4, "io", hide=out(1), x=54, squat=34, F=(84, 18, 0), K=(-10, 0, 0), pelvis=4, body=8, curl=2, head=0, twist=10, A=(60, .72), T=70, B=(-14, .84), face="")] + sheathe(),
    "blunt_strong": draw() + [
        # 칼을 치켜들어 군단을 일으키고
        key(3, "out", hide=out(1), z=HIGH, x=-8, squat=-6, F=(24, 40, 0), K=(-30, 0, 0), pelvis=-6, body=-14, curl=-18, head=-8, twist=-24, A=(188, .98), T=184, B=(60, .8), face="shout", tailA=14, tailB=8),
        key(3, "io", x=-10, squat=6, F=(24, 0, 0), T=206),
        # 앞장서 달린다: 칼은 뒤로 끌고 몸은 낮게
        key(3, "io", hide=out(2), x=130, squat=52, K=(190, 70, 24), F=(24, 0, 40), pelvis=18, body=34, curl=8, head=-10, twist=-34, A=(-62, .84), T=262, B=(70, .62), tailA=38, tailB=34),
        key(3, "io", x=286, squat=20, K=(250, 0, 10), F=(330, 104, -24), pelvis=10, body=20, curl=-4, head=-6, twist=-40, A=(-150, .84), T=212, B=(84, .74)),
        # 온몸으로 뛰어들며 내려친다
        key(3, "in", arc=("T", 1), hit=True, z={}, x=396, squat=112, F=(480, 0, 0), K=(262, 0, 10), pelvis=16, body=38, curl=22, head=2, twist=44, A=(66, .97), T=62, B=(-64, .88), tailA=44, tailB=40),
        key(9, "out", x=408, squat=122, body=42, curl=26, A=(58, .94), T=52, tailA=14, tailB=10),
        key(5, "io", hide=out(1), x=330, squat=54, F=(400, 28, 0), K=(262, 0, 0), pelvis=4, body=12, curl=6, head=0, twist=6, A=(40, .7), T=70, B=(-10, .84), face=""),
        key(4, "io", x=170, squat=36, F=(200, 0, 0), K=(150, 44, 0), body=8, curl=2, A=(30, .7), T=60)] + sheathe(),
    "explosive": [
        # 조끼 안에서 망원경을 꺼내 적진을 살피며 한 손을 치켜들고
        key(3, "out", x=-10, squat=22, K=(-20, 0, 0), body=8, curl=8, head=6, twist=-10, A=(10, .56), U=60, B=(20, .8)),
        key(4, "out", hide={"glass": False}, x=-6, squat=26, K=(-40, 0, 0), F=(30, 0, 0), pelvis=0, body=2, curl=2, head=4, twist=-8, A=(124, .8), U=93, B=(172, .97), tailA=8, tailB=6),
        key(2, "io", squat=20, body=0),
        # 한 발 나서며 손을 내리꽂아 포격을 명한다
        key(3, "in", hit=True, hide={"glass": False, **out(1, False)}, x=62, squat=74, F=(132, 0, 0), K=(-40, 0, 4), pelvis=8, body=18, curl=8, head=-6, twist=-30, A=(128, .78), U=90, B=(80, .99), face="shout", tailA=20, tailB=16),
        # 포성에 몸이 밀린다
        key(2, "out", x=34, squat=84, pelvis=-4, body=-2, curl=-2, head=2, A=(124, .82), U=97, B=(90, .97), face="", tailA=-24, tailB=-28),
        key(7, "io", x=46, squat=72, pelvis=2, body=10, curl=4, head=-2, U=91, B=(82, .97), tailA=0, tailB=0),
        key(5, "io", hide={"glass": False}, x=14, squat=26, F=(30, 12, 0), K=(-14, 0, 0), body=6, curl=4, head=2, twist=0, A=(30, .56), U=70, B=(10, .8)),
        key(5, "io", hide={}, rest=True)],
    "explosive_strong": draw() + [
        # 칼을 얼굴 앞에 곧추세워 포대를 겨누게 하고
        key(4, "out", hide=out(), z={}, x=-14, squat=6, F=(10, 0, 0), K=(-20, 0, 0), pelvis=-2, body=-4, curl=-6, head=2, twist=20, A=(98, .62), T=180, B=(-24, .84)),
        # 하늘 높이 들어 올렸다가
        key(4, "out", z=HIGH, x=-20, squat=-6, F=(20, 0, 0), K=(-20, 0, 0), body=-14, curl=-18, head=-12, twist=-22, A=(188, .98), T=200, B=(-40, .84), face="shout", tailA=10, tailB=6),
        # 한쪽 무릎을 꿇으며 크게 내리긋는다: 전 포대 발사!
        key(4, "in", arc=("T", 1), hit=True, hide=out(2), z={}, x=44, squat=150, F=(136, 0, 0), K=(-70, 0, 0), pelvis=6, body=28, curl=16, head=-10, twist=42, A=(74, .99), T=70, B=(-70, .88), tailA=40, tailB=30),
        # 포성이 몰려와 외투가 뒤집히고, 손으로 모자를 눌러 잡는다
        key(3, "out", x=26, squat=146, pelvis=-4, body=2, curl=6, head=16, twist=14, A=(64, .94), T=70, B=(176, .62), face="", tailA=70, tailB=60),
        key(8, "io", x=30, squat=144, body=6, tailA=36, tailB=30),
        key(5, "io", hide=out(1), x=30, squat=44, F=(60, 10, 0), K=(-14, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=16, A=(56, .72), T=64, B=(-14, .84), tailA=4, tailB=4)] + sheathe(),
    "guard": draw(2, 3) + [
        # 칼을 비껴 세우고 다른 손으로 칼등을 받친다
        key(4, "snap", hit=True, hide=out(2), z={}, x=-24, squat=92, F=(60, 0, 0), K=(-80, 0, 0), pelvis=4, body=16, curl=12, head=0, twist=10, A=(84, .6), T=128, B=(110, .84), grab=1, tailA=16, tailB=12),
        key(9, "io", x=-28, squat=94, body=18, curl=14, T=126, tailA=4, tailB=4),
        key(3, "io", hide=out(1), grab=0, x=0, squat=48, F=(30, 0, 0), K=(-20, 0, 0), pelvis=4, body=10, curl=6, twist=20, A=(56, .72), T=70, B=(-10, .84))] + sheathe(),
    "power": draw(3, 4) + [
        # 가슴을 활짝 열고 칼과 손을 하늘로: 황제의 권능
        key(4, "out", hit=True, arc=("T", .7), hide=out(), z=HIGH, x=0, squat=8, F=(34, 0, 0), K=(-40, 0, 0), pelvis=-2, body=-12, curl=-20, head=-16, twist=-6, A=(200, .96), T=170, B=(140, .94), puff=1.04, face="shout", tailA=22, tailB=-18),
        key(10, "io", squat=2, body=-14, curl=-22, head=-18, A=(202, .97), T=174, tailA=8, tailB=-6),
        key(5, "io", z={}, x=6, squat=30, F=(26, 0, 0), K=(-14, 0, 0), body=4, curl=2, head=0, twist=12, A=(80, .7), T=80, B=(-4, .84), puff=1, face="", tailA=0, tailB=0)] + sheathe(),
    "hex": [
        # 턱을 들고 내려다보다가, 한 발 나서며 손끝으로 상대를 찍는다
        key(5, "out", x=-16, squat=16, K=(-26, 0, 0), pelvis=-4, body=-8, curl=-10, head=-12, twist=-30, A=(-44, .7), B=(-8, .84)),
        key(4, "snap", hit=True, hide=out(1, False), x=54, squat=54, F=(96, 0, 0), K=(-26, 0, 4), pelvis=6, body=16, curl=6, head=0, twist=40, A=(90, .99), B=(-20, .8), tailA=18, tailB=14),
        key(9, "io", x=58, squat=58, body=18, A=(86, .98), tailA=2, tailB=2),
        key(4, "io", hide={}, x=20, squat=20, F=(34, 12, 0), K=(0, 0, 0), pelvis=0, body=4, curl=2, twist=8, A=(30, .6), B=(-8, .84)),
        key(4, "io", rest=True)],
    "command": [
        # 몸을 낮춰 땅을 훑듯 손을 뻗었다가
        key(5, "io", x=6, squat=78, F=(50, 0, 0), K=(-46, 0, 0), pelvis=6, body=30, curl=18, head=-6, twist=30, A=(30, .9), B=(-16, .84), tailA=6, tailB=4),
        # 일어서며 높이 떠올린다: 군대여, 일어나라!
        key(5, "out", hit=True, x=30, squat=-2, F=(50, 0, 0), K=(-10, 0, 0), pelvis=-4, body=-10, curl=-16, head=-14, twist=26, A=(142, .99), B=(-34, .84), puff=1.03, face="shout", tailA=22, tailB=16),
        key(9, "io", x=28, squat=4, body=-8, A=(146, .97), tailA=4, tailB=4),
        key(4, "io", x=12, squat=16, F=(20, 8, 0), K=(0, 0, 0), pelvis=0, body=4, curl=4, head=0, twist=8, A=(40, .62), B=(-8, .84), puff=1, face=""),
        key(4, "io", rest=True)],
    "cast": [
        # 손을 빼 뒤로 치켜들며 운명을 움켜쥔다
        key(4, "io", x=-6, squat=34, K=(-26, 0, 0), F=(16, 0, 0), body=12, curl=10, head=10, twist=10, A=(0, .66), B=(-6, .84)),
        key(5, "out", hit=True, z=HIGH, x=4, squat=10, F=(26, 0, 0), K=(-26, 0, 0), pelvis=-2, body=-6, curl=-8, head=0, twist=-30, A=(238, .84), B=(-6, .84), tailA=16, tailB=10),
        key(8, "io", squat=14, body=-4, A=(228, .74), tailA=0, tailB=0),
        key(3, "io", squat=14, body=4, curl=2, twist=0, A=(110, .5)),
        key(4, "io", z={}, rest=True)],
    "buff": [
        # 주먹을 가슴에 모았다가 하늘로 치켜들며 가슴을 내민다
        key(4, "io", squat=44, K=(-20, 0, 0), F=(12, 0, 0), body=16, curl=16, head=14, twist=10, A=(26, .56), B=(-10, .8), puff=.97),
        key(4, "out", z=HIGH, squat=-6, K=(-20, 0, 0), F=(18, 0, 0), pelvis=-4, body=-10, curl=-16, head=-14, twist=-20, A=(204, .92), B=(-14, .86), puff=1.05, face="shout", tailA=18, tailB=12),
        key(7, "io", squat=0, body=-8, curl=-12, head=-12, A=(206, .86), tailA=0, tailB=0),
        key(2, "io", squat=14, body=2, curl=0, head=0, twist=0, A=(120, .56), puff=1, face=""),
        key(4, "io", z={}, rest=True)],
    "debuff": [
        # 휘청이며 무릎을 꿇고, 떨어진 고개를 손으로 받친다
        key(3, "out", x=-20, squat=22, K=(-30, 0, 0), body=-12, curl=-8, head=-16, twist=-14, A=(-20, .8), B=(-20, .8), face="pain"),
        key(6, "io", hide=out(2, False), x=-14, squat=136, K=(-76, 0, 0), F=(50, 0, 0), pelvis=4, body=26, curl=28, head=26, twist=16, A=(104, .56), B=(12, .8)),
        key(7, "io", squat=142, body=28, curl=30, head=32, A=(100, .54)),
        key(3, "io", hide=out(1, False), x=-6, squat=60, K=(-30, 0, 0), F=(20, 0, 0), body=14, curl=14, head=14, twist=6, A=(60, .56), B=(0, .84), face=""),
        key(4, "io", hide={}, rest=True)],
}
MOVES["attack"] = MOVES["slash"]
