"""정복자: 초원의 활과 휜 칼, 그리고 말. 화살통에서 화살을 뽑아 쏘고, 휜 칼로 내려찍고, 달려온 말에 뛰어올라 들이받는다."""
from choreo import key, mix

SHORT = [(238, 309), (246, 309), (254, 314), (262, 313), (272, 305), (278, 290), (281, 270), (288, 254), (297, 246), (305, 243), (314, 243), (327, 252), (326, 259), (314, 258), (304, 254), (296, 260), (290, 272), (286, 290), (280, 309), (268, 319), (255, 322), (240, 320), (236, 316)]
STUB = [(213, 323), (223, 311), (226, 318), (224, 325), (215, 335)]
CAPE = [(30, 206), (28, 222), (24, 240), (34, 252), (44, 285), (47, 300), (54, 325), (28, 350), (26, 376), (40, 388), (50, 400), (46, 425), (56, 470), (36, 484), (6, 460), (18, 330), (18, 300), (0, 285), (0, 262), (22, 196)]
CASE = [(99, 256), (104, 254), (113, 262), (125, 288), (110, 298), (92, 325), (60, 368), (42, 388), (26, 378), (24, 356), (32, 344), (56, 330), (86, 300), (84, 280)]
QUIVER = [(4, 60), (34, 56), (50, 105), (43, 116), (42, 124), (38, 137), (28, 122), (14, 104), (6, 82)]
HANDA = [(52, 290), (86, 284), (92, 312), (93, 326), (82, 334), (62, 330), (50, 318), (44, 304)]
HANDB = [(216, 296), (226, 288), (254, 290), (256, 304), (248, 312), (250, 322), (240, 331), (228, 331), (220, 322)]

SADDLE = [(365, 345), (365, 347), (367, 339), (370, 333), (371, 336), (371, 336), (369, 337), (367, 313)]  # 달리는 말 여덟 장의 안장 자리


def rig(s):
    by = {b["name"]: b for b in s["bones"]}
    by["foreA"].update(hold=[], cut=[HANDA, [(38, 232), (80, 232), (82, 286), (50, 292)]])
    by["foreB"].update(hold=[], cut=[HANDB])
    s["foot"] = (155, 634)
    by["shinA"].update(b=(80, 588))
    by["footA"].update(a=(80, 588), b=(76, 632))
    by["shinB"].update(b=(186, 566))
    by["footB"].update(a=(186, 566), b=(228, 600))
    tool = lambda name, key, hand, image, a, b, z, size, **v: dict(name=name, key=key, role="tool", hand=hand, up="fore" + hand, image=f"genghis_khan_{image}", a=a, b=b, r=1, z=z, size=size, hidden=True, **v)
    s["bones"] = [
        dict(name="cape", role="cloth", a=(60, 150), b=(28, 470), r=4, z=-1.8, reach=.1, cut=[CAPE], mend=[[(50, 112), (84, 112), (80, 300), (52, 330), (40, 250), (26, 200)]]),
        dict(name="quiver", role="ground", a=(50, 125), b=(20, 60), r=10, z=-1.7, reach=.1, cut=[QUIVER]),
        dict(name="case", role="ground", a=(110, 262), b=(35, 370), r=10, z=.5, reach=.1, cut=[CASE], mend=[CASE])] + s["bones"] + [
        dict(name="short", key="W", role="tool", hand="B", up="foreB", a=(238, 314), b=(325, 252), r=1, z=4.45, cut=[SHORT, STUB]),
        tool("saber", "T", "A", "saber.png", (186, 44), (17, 245), 2.5, 1.15, rest=20),
        tool("lance", "L", "A", "lance.png", (190, 18), (563, 14), 2.5, 1.0, rest=90, thick=1.2),
        tool("arrow", "V", "A", "arrow.png", (3, 36), (287, 31), 4.6, .95, rest=90),
        tool("arrow2", "P", "A", "arrow.png", (3, 36), (287, 31), 4.6, .95, rest=90),
        tool("arrow3", "Q", "A", "arrow.png", (3, 36), (287, 31), 4.6, .95, rest=90),
        tool("horn", "O", "A", "horn.png", (60, 100), (195, 35), 4.6, .9, rest=116),
        tool("bow", "U", "B", "bow.png", (114, 185), (214, 185), 4.4, 1.0, rest=90),
        tool("shield", "S", "B", "shield.png", (100, 125), (200, 125), 4.7, .95, rest=90),
        # 말을 붙들 보이지 않는 팔: 골반에서 말 안장까지의 자리
        dict(name="armC", role="arm", a=(141, 290.5), b=(341, 290.5), r=1, z=-3, reach=.01),
        dict(name="foreC", role="fore", a=(341, 290.5), b=(541, 290.5), r=1, z=-3, up="armC", reach=.01)] + [
        tool(f"horse{i}", "H", "C", f"horse{i}.webp", p, (p[0] + 100, p[1]), -.5, .92, rest=90) for i, p in enumerate(SADDLE)]
    s["strings"] = [dict(tool="bow", a=(x, 14), b=(x, 324), hand="A", color=(168, 150, 116)) for x in (9, 13)]


def blend(a, b, t):
    return {n: mix(a[n], b[n], t) for n in b}


def ride(frames, a, b, held, on=True, **last):
    """말의 그림을 한 칸에 한 장씩 넘기며 자세 a 에서 b 로 간다. on: 안장에 앉음 (다리는 말 그림에 있다)"""
    out = []
    for n, i in enumerate(frames):
        v = blend(a, b, (n + 1) / len(frames))
        hide = {"short": True, held: False, f"horse{i}": False}
        if on:
            v.update(squat=347 - (703 - SADDLE[i][1]) * .92 + v.get("squat", 0), F=(v["x"], 0, 0), K=(v["x"], 0, 0), C=(-90, 0))
            hide.update(thighA=True, thighB=True, case=True)
        out.append(key(1, "lin", hide=hide, **v))
    out[-1].update(last)
    return out


BOW = {"short": True, "bow": False, "arrow": False}
LOOSE = {"short": True, "bow": False}
SABER = {"saber": False}
CALL = key(3, "out", x=-16, squat=66, K=(-50, 0, 0), F=(24, 0, 0), pelvis=6, body=20, curl=14, head=-8, twist=-24, A=(-40, .6), B=(20, .6), C=(-90, .97), H=90, L=120, T=90, face="shout")
UP = dict(x=-16, squat=-30, F=(30, 90, -20), K=(-20, 120, 30), pelvis=6, body=16, curl=10, head=-6, twist=-20, A=(-60, .7), B=(40, .6), C=(-90, .97), H=94, L=110, T=130)

MOVES = {
    "slash": [
        # 초승달 내려찍기: 허리에서 뽑은 칼을 어깨 뒤로 크게 돌려, 발을 구르며 대각선으로 내려찍는다
        key(4, "out", hide=SABER, x=-36, squat=72, K=(-70, 0, 0), F=(20, 0, 0), pelvis=4, body=-6, curl=-10, head=8, twist=-44, A=(222, .62), T=222, B=(60, .6)),
        key(3, "io", x=-46, squat=84, body=-10, curl=-14, twist=-50, A=(214, .66), T=232),
        key(2, "in", x=80, squat=40, K=(-70, 0, 40), F=(190, 60, -20), pelvis=10, body=10, curl=0, head=0, twist=-30, A=(184, .8), T=196, face="shout"),
        key(3, "out", arc=("T", 1), hit=True, x=176, squat=112, F=(270, 0, 0), K=(-20, 0, 54), pelvis=16, body=36, curl=22, head=-6, twist=36, A=(58, .93), T=54, B=(-60, .7)),
        key(8, "out", x=186, squat=120, body=40, curl=26, head=-8, A=(42, .88), T=34),
        key(5, "io", x=110, squat=54, F=(170, 30, 0), K=(0, 0, 20), pelvis=6, body=12, curl=6, head=0, twist=0, A=(20, .7), T=10, B=(-10, .75), face=""),
        key(4, "io", x=20, squat=24, F=(40, 14, 0), K=(0, 0, 0), body=5, curl=2, A=(4, .7), T=-40),
        key(4, "io", rest=True)],
    "slash_strong": [
        # 학살: 낮게 쓸어 벤 기세로 몸을 돌리며 뛰어올라, 온몸의 무게로 내려찍고 무릎을 꿇는다
        key(5, "out", hide=SABER, x=-44, squat=100, K=(-84, 0, 0), F=(20, 0, 0), pelvis=10, body=26, curl=18, head=0, twist=-50, A=(-70, .7), T=-84, B=(50, .55)),
        key(2, "in", x=70, squat=84, K=(-84, 0, 40), F=(150, 30, -16), body=30, twist=-30, A=(-40, .7), T=-60, face="shout"),
        key(3, "out", arc=("T", .9), x=150, squat=100, F=(214, 0, 0), K=(0, 0, 50), pelvis=8, body=10, curl=0, head=4, twist=46, A=(96, .95), T=112, B=(-50, .8)),
        key(4, "io", x=250, squat=-20, F=(260, 110, 20), K=(200, 150, 40), pelvis=-4, body=-16, curl=-20, head=4, twist=-20, A=(176, .92), T=226, B=(120, .6)),
        key(2, "io", x=300, squat=-40, F=(320, 150, 10), K=(240, 170, 40), body=-20, curl=-24, A=(186, .92), T=240),
        key(3, "in", arc=("T", 1), hit=True, x=400, squat=136, F=(500, 0, 0), K=(330, 0, 60), pelvis=20, body=46, curl=30, head=-4, twist=30, A=(60, .92), T=48, B=(-90, .9)),
        key(9, "out", x=408, squat=142, body=50, curl=32, head=-6, A=(52, .9), T=38),
        key(5, "io", x=300, squat=50, F=(360, 40, 0), K=(240, 20, 20), pelvis=6, body=14, curl=6, head=0, twist=0, A=(20, .7), T=30, B=(0, .75), face=""),
        key(4, "io", x=140, squat=34, F=(150, 0, 0), K=(120, 50, 10), body=8, curl=4),
        key(4, "io", x=30, squat=24, F=(50, 26, 0), K=(0, 0, 0), body=5, curl=2, A=(6, .75), T=-30),
        key(4, "io", rest=True)],
    "blunt": [
        # 기마 돌격: 달려온 말에 뛰어올라 창을 겨드랑이에 끼고 들이받는다
        CALL,
        *ride([4, 5, 6, 7], UP, dict(UP, x=30, squat=-50, C=(-90, .2), L=120, A=(-10, .6)), "lance", on=False),
        *ride([0, 1, 2, 3, 4, 5, 6, 7], dict(x=30, H=94, pelvis=8, body=10, curl=6, head=-6, twist=-20, A=(-10, .55), L=112, B=(66, .62)),
              dict(x=430, H=90, pelvis=14, body=30, curl=14, head=-14, twist=20, A=(16, .56), L=90, B=(60, .7)), "lance"),
        *ride([0, 3], dict(x=430, H=90, pelvis=14, body=30, curl=14, head=-14, twist=20, A=(16, .56), L=90, B=(60, .7)),
              dict(x=510, H=84, pelvis=18, body=38, curl=18, head=-18, twist=34, A=(52, .8), L=88, B=(50, .6)), "lance", hit=True, hold=5),
        *ride([2, 1, 0, 7, 6, 5], dict(x=510, H=84, pelvis=18, body=34, curl=14, head=-14, twist=20, A=(40, .7), L=96, B=(50, .6)),
              dict(x=70, H=94, pelvis=0, body=4, curl=2, head=0, twist=0, A=(0, .6), L=120, B=(50, .6)), "lance", face=""),
        *ride([4, 3, 2], dict(x=70, squat=-20, F=(100, 70, -10), K=(40, 90, 20), body=6, curl=4, head=0, A=(0, .6), L=120, B=(30, .7), C=(-90, .1)),
              dict(x=10, squat=40, F=(30, 0, 0), K=(-20, 0, 0), body=12, curl=8, head=4, A=(4, .8), L=130, B=(14, .8), C=(-90, .95)), "lance", on=False),
        key(5, "io", rest=True)],
    "blunt_strong": [
        # 전쟁의 대가: 내달리던 말이 앞발을 치켜들었다가, 온 무게로 짓밟아 내리친다
        CALL,
        *ride([4, 5, 6, 7], UP, dict(UP, x=30, squat=-50, C=(-90, .2), T=190, A=(150, .7)), "saber", on=False),
        *ride([0, 1, 2, 3, 4, 5, 6], dict(x=30, H=94, pelvis=8, body=10, curl=6, head=-6, twist=-20, A=(160, .7), T=200, B=(66, .62)),
              dict(x=380, H=92, pelvis=12, body=24, curl=12, head=-10, twist=-34, A=(224, .8), T=240, B=(60, .7)), "saber"),
        *ride([7, 7, 0, 0], dict(x=380, squat=0, H=92, pelvis=10, body=20, curl=10, head=-10, twist=-34, A=(224, .8), T=240, B=(60, .7)),
              dict(x=300, squat=20, H=116, pelvis=6, body=-8, curl=-8, head=-2, twist=-30, A=(188, .92), T=196, B=(70, .7)), "saber"),
        *ride([0, 0, 0], dict(x=300, squat=20, H=116, pelvis=6, body=-8, curl=-8, head=-2, twist=-30, A=(188, .92), T=196, B=(70, .7)),
              dict(x=296, squat=22, H=120, pelvis=6, body=-12, curl=-12, head=0, twist=-34, A=(180, .95), T=204, B=(74, .7)), "saber"),
        *ride([1, 3], dict(x=296, squat=22, H=120, pelvis=6, body=-12, curl=-12, head=0, twist=-34, A=(180, .95), T=204, B=(74, .7)),
              dict(x=500, squat=0, H=80, pelvis=20, body=44, curl=22, head=-14, twist=30, A=(64, .92), T=58, B=(40, .6)), "saber", hit=True, arc=("T", .9), hold=9),
        *ride([2, 1, 0, 7, 6, 5], dict(x=500, squat=0, H=82, pelvis=16, body=34, curl=14, head=-10, twist=20, A=(50, .8), T=30, B=(50, .6)),
              dict(x=70, squat=0, H=94, pelvis=0, body=4, curl=2, head=0, twist=0, A=(10, .65), T=-30, B=(50, .6)), "saber", face=""),
        *ride([4, 3, 2], dict(x=70, squat=-20, F=(100, 70, -10), K=(40, 90, 20), body=6, curl=4, head=0, A=(10, .65), T=-30, B=(30, .7), C=(-90, .1)),
              dict(x=10, squat=40, F=(30, 0, 0), K=(-20, 0, 0), body=12, curl=8, head=4, A=(8, .75), T=-30, B=(14, .8), C=(-90, .95)), "saber", on=False),
        key(5, "io", rest=True)],
    "projectile": [
        # 화살통에서 화살을 뽑아 걸고, 가슴을 열며 귀까지 당겼다가 놓는다
        key(3, "out", hide=LOOSE, x=-10, squat=30, K=(-30, 0, 0), F=(30, 0, 0), body=4, curl=2, head=4, twist=16, A=(-140, .42), V=150, B=(40, .7), U=50, bow=(-1, 1)),
        key(3, "io", hide=BOW, x=-4, squat=44, K=(-50, 0, 0), F=(60, 0, 0), body=8, curl=6, twist=14, A=(76, .56), V=84, B=(74, .86), U=84, pull=.6),
        key(4, "out", x=-24, squat=62, K=(-70, 0, 0), F=(80, 0, 0), pelvis=-2, body=-8, curl=-10, head=8, twist=-36, A=(108, .34), V=92, B=(95, .98), U=92, pull=1),
        key(2, "lin", hit=True, x=-28, squat=66, body=-10, curl=-12, A=(112, .32)),
        key(1, "lin", hide=LOOSE, x=-16, squat=60, body=-2, curl=-4, twist=-46, A=(-150, .52), U=98, pull=0),
        key(8, "out", x=-18, squat=58, body=0, A=(-112, .72), U=106),
        key(5, "io", x=-4, squat=22, K=(-20, 0, 0), F=(20, 0, 0), pelvis=0, body=6, curl=4, head=2, twist=0, A=(-10, .8), B=(20, .85), U=50, bow=(1, 1)),
        key(4, "io", rest=True)],
    "projectile_strong": [
        # 일제 사격: 무릎을 꿇고 세 대를 한꺼번에 걸어, 하늘로 쏘아 올린다
        key(4, "out", hide=LOOSE, x=-10, squat=50, K=(-50, 0, 0), F=(40, 0, 0), body=10, curl=8, head=4, twist=16, A=(-140, .42), V=150, B=(30, .7), U=40, bow=(-1, 1)),
        key(4, "io", hide={**BOW, "arrow2": False, "arrow3": False}, x=-20, squat=120, K=(-110, 0, 56), F=(70, 0, 0), body=16, curl=12, twist=14, A=(66, .54), V=70, P=58, Q=82, B=(62, .84), U=70, pull=.6),
        key(6, "out", x=-40, squat=134, K=(-110, 0, 62), pelvis=-6, body=-22, curl=-18, head=-8, twist=-38, A=(136, .34), V=122, P=108, Q=136, B=(124, .98), U=122, pull=1),
        key(4, "lin", hit=True, x=-46, squat=140, body=-26, curl=-20, A=(140, .32), face="shout"),
        key(1, "lin", hide=LOOSE, x=-30, squat=126, body=-16, curl=-10, twist=-48, A=(-130, .5), U=128, pull=0),
        key(9, "out", x=-34, squat=122, body=-14, A=(-96, .8), U=125),
        key(6, "io", x=-4, squat=30, K=(-20, 0, 0), F=(20, 0, 0), pelvis=0, body=8, curl=4, head=2, twist=0, A=(-10, .8), B=(20, .85), U=50, bow=(1, 1), face=""),
        key(4, "io", rest=True)],
    "guard": [
        # 둥근 방패를 치켜들고 그 뒤로 몸을 숨긴다. 맞는 힘에 밀렸다가 버틴다
        key(6, "out", hide={"short": True, "shield": False}, x=-6, squat=30, body=10, curl=6, twist=-10, B=(30, .6), S=80, A=(-10, .7)),
        key(3, "snap", hit=True, x=-10, squat=92, K=(-80, 0, 0), F=(70, 0, 0), pelvis=8, body=18, curl=14, head=0, twist=-26, B=(100, .72), S=58, A=(-30, .6)),
        key(3, "out", x=-34, squat=112, pelvis=2, body=4, curl=10, head=12, B=(108, .5), S=66),
        key(8, "io", x=-14, squat=98, pelvis=8, body=20, curl=14, head=0, B=(98, .74), S=57),
        key(5, "io", x=-4, squat=26, K=(-20, 0, 0), F=(16, 0, 0), pelvis=0, body=8, curl=4, twist=0, B=(24, .75), S=84, A=(-4, .85)),
        key(4, "io", rest=True)],
    "power": [
        # 칸의 분노: 몸을 웅크려 힘을 모았다가, 칼과 활을 양손에 치켜들고 포효한다
        key(5, "out", hide=SABER, x=-6, squat=70, K=(-50, 0, 0), F=(40, 0, 0), pelvis=6, body=26, curl=24, head=20, twist=-6, A=(40, .5), T=70, B=(40, .5), W=200, puff=.96),
        key(4, "io", squat=88, body=32, curl=28, head=26, A=(34, .46), T=60, B=(34, .46), W=206),
        key(3, "out", hit=True, x=6, squat=40, K=(-96, 0, 0), F=(100, 0, 0), pelvis=-4, body=-14, curl=-20, head=-16, twist=0, A=(214, .92), T=206, B=(140, .92), W=150, puff=1.07, face="shout"),
        key(10, "io", squat=34, body=-18, curl=-24, head=-20, A=(210, .94), T=200, B=(144, .94), W=156),
        key(6, "io", x=0, squat=22, K=(-20, 0, 0), F=(20, 0, 0), pelvis=0, body=6, curl=4, head=2, A=(10, .75), T=40, B=(20, .85), W=120, puff=1, face=""),
        key(4, "io", rest=True)],
    "command": [
        # 기마 소환: 뿔나팔을 들어 숨을 들이켜고, 하늘을 향해 길게 분다
        key(5, "out", hide={"horn": False, "short": True}, x=-4, squat=44, K=(-34, 0, 0), F=(30, 0, 0), pelvis=2, body=12, curl=12, head=12, twist=-10, A=(50, .5), O=96, B=(40, .6), puff=1.02),
        key(4, "io", squat=30, body=-4, curl=-6, head=2, A=(78, .55), O=112, B=(60, .62), puff=1.06),
        key(3, "out", hit=True, x=10, squat=40, K=(-60, 0, 0), F=(70, 0, 0), body=-12, curl=-14, head=-12, twist=10, A=(96, .56), O=136, B=(74, .66), puff=.98),
        key(11, "io", squat=46, body=-18, curl=-20, head=-18, A=(99, .56), O=140, puff=.94),
        key(5, "io", x=0, squat=20, K=(-16, 0, 0), F=(16, 0, 0), pelvis=0, body=6, curl=4, head=4, twist=0, A=(30, .6), O=100, B=(0, .9), puff=1),
        key(4, "io", rest=True)],
    "hex": [
        # 사냥감 지목: 칼을 뽑아 목표를 겨누고, 몸을 기울여 노려본다
        key(6, "out", hide=SABER, x=-20, squat=50, K=(-50, 0, 0), F=(20, 0, 0), pelvis=2, body=-4, curl=-6, head=8, twist=-36, A=(210, .6), T=210, B=(20, .7)),
        key(3, "out", arc=("T", .8), hit=True, x=70, squat=76, F=(140, 0, 0), K=(-50, 0, 36), pelvis=10, body=22, curl=10, head=-4, twist=34, A=(92, .97), T=98, B=(-50, .7)),
        key(10, "io", x=76, squat=82, body=26, curl=14, head=-8, T=94),
        key(5, "io", x=20, squat=24, F=(40, 16, 0), K=(0, 0, 0), pelvis=0, body=6, curl=2, head=0, twist=0, A=(15, .7), T=-20, B=(0, .85)),
        key(4, "io", rest=True)],
    "cast": [
        # 대칸의 명령: 주먹을 끌어당겼다가 팔을 내질러 나아갈 곳을 가리킨다
        key(5, "out", x=-20, squat=60, K=(-50, 0, 0), F=(20, 0, 0), pelvis=4, body=12, curl=10, head=4, twist=-36, A=(-60, .5), B=(40, .6)),
        key(4, "out", hit=True, x=50, squat=56, F=(120, 0, 0), K=(-50, 0, 34), pelvis=4, body=10, curl=-4, head=-2, twist=34, A=(98, .97), B=(-36, .75), face="shout"),
        key(9, "io", x=54, squat=60, body=12, A=(95, .96)),
        key(6, "io", rest=True)],
    "buff": [
        # 주먹으로 가슴을 치고 어깨를 편다
        key(4, "io", squat=34, body=6, curl=8, head=6, twist=-20, A=(-40, .6)),
        key(3, "out", squat=48, body=12, curl=14, head=10, twist=16, A=(70, .4), puff=.96),
        key(4, "out", squat=6, K=(-24, 0, 0), F=(24, 0, 0), body=-10, curl=-14, head=-12, twist=0, A=(-6, .82), B=(10, .85), puff=1.06, face="shout"),
        key(6, "io", squat=10, body=-8, curl=-11),
        key(5, "io", rest=True)],
    "debuff": [
        # 비틀거리다 한쪽 무릎이 땅에 닿고, 주먹으로 땅을 짚어 버틴다
        key(3, "out", x=-20, squat=24, K=(-46, 0, 0), body=-10, curl=-8, head=-16, A=(10, .75), B=(30, .8), face="pain"),
        key(6, "io", x=0, squat=130, K=(-100, 0, 56), F=(50, 0, 0), pelvis=10, body=40, curl=26, head=26, twist=10, A=(24, .96), B=(6, .7)),
        key(7, "io", squat=136, body=43, curl=29, head=32),
        key(6, "io", rest=True)],
}
MOVES["attack"] = MOVES["slash"]
