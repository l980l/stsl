"""통제사: 허리춤에서 긴 칼을 뽑아 크게 베고, 칼끝으로 함대에 사격과 진형을 명령한다."""
from choreo import key

OUT = {"sword": False}
BOW = {"bow": False, "arrow": False}

HAND = [(136, 313), (166, 313), (166, 332), (162, 346), (155, 352), (146, 357), (139, 357), (136, 349), (143, 336), (137, 328)]
SLEEVE = [(149, 215), (146, 250), (142, 300), (140, 313), (198, 324), (190, 215)]
LEFT = [(145, 215), (170, 215), (172, 365), (129, 365), (129, 312), (140, 306)]  # 옷에 남은 손과 소매 자국은 떼어 내고
PATCH = [(129, 306), (148, 306), (167, 365), (129, 365)]  # 도포는 둘레 색으로 메운다
NAVY = {"K": [(92, 440), (98, 440), (98, 470), (92, 470)], "F": [(130, 440), (150, 440), (150, 470), (130, 470)]}


def rig(s):
    by = {b["name"]: b for b in s["bones"]}
    by["foreA"].update(hold=[], cut=[[(20, 314), (40, 314), (39, 350), (34, 356), (24, 340), (19, 326)]])
    by["foreB"].update(hold=[], cut=[SLEEVE, HAND])
    s["foot"] = (100, 636)

    def leg(k, x, thigh, boot, foot, toe):
        """도포 안의 다리: 신발만 그림에 있다. 넓적다리와 정강이는 도포 색으로 이어 무릎이 천을 밀고 나오게 한다"""
        return [
            dict(name="thigh" + k, role="thigh", a=(x, 320), b=(x + 2, 462), r=20, z=-1.6, reach=.1, cut=[NAVY[k]],
                 mend=[thigh]),
            dict(name="shin" + k, role="shin", a=(x + 2, 462), b=foot, r=20, z=-1.5, up="thigh" + k, reach=.1, cut=[boot],
                 mend=[[(x - 24, 440), (x + 26, 440), (x + 24, 500), (x + 18, 556), (x - 15, 556), (x - 20, 500)]]),
            dict(name="foot" + k, role="foot", a=foot, b=toe, r=20, z=-1.4, up="shin" + k, reach=.1)]
    legs = leg("K", 74, [(44, 325), (108, 325), (104, 482), (50, 482)], [(56, 553), (96, 553), (98, 640), (10, 640), (10, 606), (50, 590)], (76, 594), (30, 620)) \
        + leg("F", 146, [(110, 325), (160, 325), (172, 482), (120, 482)], [(130, 553), (171, 553), (174, 640), (126, 640)], (150, 602), (150, 632))
    skirt = by["skirt"]
    skirt.update(cut=[[(62, 318), (86, 318), (86, 552), (62, 552)], [(136, 318), (162, 318), (162, 552), (136, 552)]], mend=[*NAVY.values(), PATCH])
    s["bones"] = [skirt] + legs + [dict(name="junk", role="ground", a=(150, 340), b=(150, 350), r=1, z=-1, reach=.1, hidden=True, cut=[LEFT])] + [b for b in s["bones"] if b is not skirt] + [
        dict(name="hemF", copy="skirt", role="skirt", leg="F", a=skirt["a"], b=skirt["b"], r=1, z=-1.2),
        dict(name="hemK", copy="skirt", role="skirt", leg="K", a=skirt["a"], b=skirt["b"], r=1, z=-1.3),
        dict(name="sword", key="T", role="tool", hand="A", up="foreA", image="yi_sun_sin_sword.png", a=(86, 23), b=(352, 23), r=1, z=2.5, size=1.12, second=-.17, hidden=True, rest=20),
        dict(name="bow", key="U", role="tool", hand="B", up="foreB", image="yi_sun_sin_bow.png", a=(152, 193), b=(252, 193), r=1, z=4.4, size=.95, hidden=True, rest=90),
        dict(name="arrow", key="V", role="tool", hand="A", up="foreA", image="yi_sun_sin_arrow.png", a=(4, 23), b=(308, 23), r=1, z=4.6, size=.95, hidden=True, rest=90)]
    s["strings"] = [dict(tool="bow", a=(x, 4), b=(x, 382), hand="A", color=(168, 156, 132)) for x in (20, 24)]  # 두 줄을 겹쳐 한 점 굵기로


def sheathe(tick=5, **v):
    """칼을 허리 뒤로 되꽂는다"""
    return key(tick, "io", **{**dict(z={"sword": -2}, A=(30, .55), T=-62, B=(16, .66), grab=0, face="", body=8, curl=6, head=4, twist=-16, pelvis=2), **v})


MOVES = {
    "slash": [
        # 발도: 허리춤의 자루를 잡고 웅크렸다가, 크게 내디디며 뽑는 칼로 그대로 올려 벤다
        key(4, "out", hide=OUT, z={"sword": -2}, x=-30, squat=74, K=(-60, 0, 0), F=(30, 0, 0), pelvis=8, body=22, curl=16, head=2, twist=-34, A=(38, .5), T=-66, B=(18, .62)),
        key(3, "io", x=-38, squat=90, body=28, curl=18, head=0, twist=-42, A=(34, .46), T=-72),
        key(2, "in", x=90, squat=64, K=(-60, 0, 12), F=(180, 40, -16), pelvis=14, body=28, curl=8, twist=-30, A=(44, .55), T=-50, face="shout"),
        key(2, "out", arc=("T", 1), hit=True, z={}, x=182, squat=92, F=(250, 0, 0), K=(-10, 0, 12), pelvis=4, body=-6, curl=-14, head=8, twist=44, A=(122, .95), T=142, B=(-46, .72)),
        key(8, "out", x=192, squat=98, body=-10, curl=-16, A=(128, .93), T=152),
        key(4, "io", x=110, squat=44, F=(170, 26, 0), K=(0, 0, 20), body=4, curl=2, head=0, twist=10, A=(70, .7), T=70, B=(0, .7), face=""),
        sheathe(5, x=20, squat=26, F=(40, 14, 0), K=(0, 0, 0)),
        key(4, "io", rest=True)],
    "blunt": [
        # 사격 명령: 어깨에 멘 칼을 내딛는 발과 함께 앞으로 내뻗는다. 칼끝이 멈추는 순간 포가 나간다
        key(5, "out", hide=OUT, x=-34, squat=56, K=(-56, 0, 0), F=(20, 0, 0), pelvis=2, body=-4, curl=-8, head=6, twist=-34, A=(164, .52), T=246, B=(74, .7)),
        key(2, "io", x=-40, squat=62, T=252),
        key(3, "in", arc=("T", .8), hit=True, x=110, squat=88, F=(180, 0, 0), K=(-56, 0, 12), pelvis=10, body=22, curl=8, head=2, twist=34, A=(88, .97), T=90, B=(-60, .7), face="shout"),
        key(2, "out", x=92, squat=80, body=12, curl=0, head=-6, T=98),
        key(8, "io", x=104, squat=86, body=18, curl=6, head=2, T=90),
        sheathe(6, x=20, squat=26, F=(40, 16, 0), K=(0, 0, 0)),
        key(4, "io", rest=True)],
    "blunt_strong": [
        # 거북선 돌격: 두 손으로 칼을 허리에 붙이고 낮게 달려 온몸으로 들이받듯 찌른다
        key(5, "out", hide=OUT, x=-50, squat=92, K=(-90, 0, 0), F=(10, 0, 0), pelvis=12, body=34, curl=16, head=-6, twist=-34, A=(-20, .52), T=82, B=(20, .6), grab=1),
        key(3, "io", x=-60, squat=106, body=40, curl=20, head=-8, twist=-40, A=(-30, .5)),
        key(3, "in", x=80, squat=64, K=(-90, 0, 60), F=(160, 50, -12), body=40, curl=8, head=-4, face="shout"),
        key(3, "lin", x=210, squat=74, F=(180, 0, 0), K=(250, 60, 10), body=42),
        key(3, "lin", x=330, squat=66, K=(350, 0, 0), F=(400, 56, -12), body=40),
        key(2, "out", hit=True, x=420, squat=104, F=(520, 0, 0), K=(300, 0, 12), pelvis=14, body=36, curl=6, head=-6, twist=36, A=(80, .97), T=86),
        key(8, "out", x=432, squat=112, body=40, curl=10),
        key(5, "io", x=300, squat=50, F=(360, 40, 0), K=(240, 0, 10), body=10, curl=4, head=0, twist=0, A=(20, .6), T=60, grab=0, B=(20, .7), face=""),
        sheathe(5, x=130, squat=34, F=(200, 0, 0), K=(90, 40, 0)),
        key(4, "io", hide=OUT, x=30, squat=24, F=(50, 26, 0), K=(0, 0, 0), body=5, curl=2),
        key(4, "io", rest=True)],
    "explosive_strong": [
        # 일제 사격: 칼을 하늘 높이 들어 전열을 멈춰 세우고, 한 발 크게 디디며 내리그어 쏘라 외친다
        key(5, "out", hide=OUT, z={"sword": -2}, x=-10, squat=70, K=(-40, 0, 0), F=(30, 0, 0), pelvis=6, body=24, curl=20, head=10, twist=-30, A=(34, .5), T=-60, B=(20, .62)),
        key(4, "out", arc=("T", .5), z={}, x=-26, squat=-4, K=(-60, 0, 0), F=(34, 0, 20), pelvis=-4, body=-12, curl=-18, head=-10, twist=-24, A=(172, .96), T=196, B=(60, .8), face="shout"),
        key(5, "io", x=-34, squat=2, body=-15, curl=-20, head=-12, A=(176, .96), T=206),
        key(2, "in", x=90, squat=40, K=(-60, 0, 12), F=(200, 60, -14), body=8, curl=4, head=0, A=(160, .9), T=190),
        key(3, "out", arc=("T", 1), hit=True, x=190, squat=122, F=(290, 0, 0), K=(-20, 0, 12), pelvis=14, body=34, curl=20, head=-4, twist=38, A=(86, .97), T=88, B=(-80, .86)),
        key(2, "out", x=168, squat=104, body=16, curl=6, head=-12, A=(96, .92), T=102),
        key(8, "io", x=186, squat=118, body=30, curl=16, head=-2, A=(88, .96), T=90),
        key(5, "io", x=100, squat=46, F=(170, 30, 0), K=(0, 0, 20), body=8, curl=4, head=0, twist=4, A=(60, .7), T=50, B=(0, .7), face=""),
        sheathe(5, x=20, squat=26, F=(40, 14, 0), K=(0, 0, 0)),
        key(4, "io", rest=True)],
    "command": [
        # 진형 명령: 칼로 머리 위에 큰 원을 그리고 칼끝으로 나아갈 곳을 가리킨다
        key(4, "out", hide=OUT, z={"sword": -2}, x=-14, squat=40, K=(-30, 0, 0), F=(20, 0, 0), pelvis=4, body=14, curl=12, head=8, twist=-24, A=(34, .5), T=-60, B=(-20, .5)),
        key(4, "io", arc=("T", .45), z={}, squat=6, body=-8, curl=-12, head=-6, twist=-10, A=(160, .8), T=226, B=(-34, .5)),
        key(4, "out", arc=("T", .7), hit=True, x=54, squat=44, F=(110, 0, 0), K=(-30, 0, 12), pelvis=4, body=4, curl=-4, head=2, twist=30, A=(98, .97), T=100, B=(-40, .5), face="shout"),
        key(10, "io", x=60, squat=48, body=6, T=97),
        sheathe(6, x=14, squat=20, F=(30, 14, 0), K=(0, 0, 0)),
        key(4, "io", rest=True)],
    "guard": [
        # 칼을 세우고 왼손으로 칼등을 받쳐 막는다. 받은 힘에 몸이 눌렸다가 버틴다
        key(6, "out", hide=OUT, x=-6, squat=26, body=10, curl=8, twist=-20, A=(30, .5), T=90, B=(50, .5)),
        key(3, "snap", hit=True, x=-24, squat=74, K=(-80, 0, 0), F=(50, 0, 0), pelvis=6, body=12, curl=10, head=6, twist=14, A=(84, .72), T=172, B=(150, .58)),
        key(3, "out", x=-44, squat=92, pelvis=2, body=0, curl=4, head=14, A=(90, .6), T=180, B=(158, .54)),
        key(8, "io", x=-26, squat=80, pelvis=8, body=16, curl=10, head=4, A=(84, .74), T=170, B=(150, .6)),
        sheathe(5, x=-6, squat=24, K=(-20, 0, 0), F=(16, 0, 0)),
        key(4, "io", rest=True)],
    "power": [
        # 맹세: 칼을 가슴 앞에 곧게 세워 눈을 감고 숨을 모았다가, 두 발을 벌려 딛고 하늘을 찌르며 외친다
        key(5, "out", hide=OUT, x=-10, squat=48, K=(-44, 0, 0), F=(24, 0, 0), pelvis=4, body=14, curl=16, head=10, twist=-10, A=(62, .5), T=172, B=(24, .6), grab=1, bow=(1, -1), face="shut"),
        key(5, "io", x=-14, squat=78, body=20, curl=24, head=22, twist=-16, A=(56, .48), T=166, puff=.96),
        key(3, "out", hit=True, x=16, squat=44, K=(-84, 0, 0), F=(110, 0, 0), pelvis=-4, body=-14, curl=-20, head=-12, twist=22, A=(158, .97), T=166, grab=0, bow=(1, 1), B=(-50, .8), puff=1.06, face="shout"),
        key(9, "io", squat=38, body=-17, curl=-23, head=-16, A=(162, .97), T=172),
        sheathe(6, x=0, squat=26, K=(-20, 0, 0), F=(20, 0, 0), puff=1),
        key(4, "io", rest=True)],
    "hex": [
        # 신호 화살: 활을 들며 시위를 귀까지 당겼다가 놓는다. 맞은 적이 함대의 표적이 된다
        key(5, "out", hide=BOW, x=-10, squat=36, K=(-40, 0, 0), F=(40, 0, 0), body=10, curl=10, head=6, twist=6, A=(62, .5), V=60, B=(46, .8), U=60, pull=1, bow=(1, 1)),
        key(6, "io", x=-26, squat=54, K=(-70, 0, 0), F=(70, 0, 0), pelvis=-2, body=-6, curl=-8, head=6, twist=-34, A=(112, .34), V=96, B=(97, .97), U=96, bow=(-1, 1)),
        key(3, "io", x=-30, squat=58, body=-8, curl=-10, A=(116, .32), hit=True),
        key(1, "lin", hide={"bow": False}, pull=0, A=(-150, .5), body=-2, curl=-4, twist=-44),
        key(8, "out", x=-24, squat=50, A=(-100, .74), U=104, body=2),
        key(6, "io", hide={"bow": False}, x=-4, squat=20, K=(-20, 0, 0), F=(20, 0, 0), body=6, curl=4, head=2, twist=0, A=(0, .8), B=(20, .8), U=40, bow=(1, 1)),
        key(4, "io", rest=True)],
    "cast": [
        # 넓은 소매를 휘둘러 손바닥으로 흐름을 다스린다
        key(5, "out", x=-24, squat=70, K=(-50, 0, 0), F=(24, 0, 0), pelvis=6, body=20, curl=16, head=8, twist=-34, A=(-20, .55), B=(40, .5)),
        key(4, "out", hit=True, x=56, squat=52, F=(120, 0, 0), K=(-50, 0, 12), pelvis=2, body=-2, curl=-8, head=-2, twist=28, A=(100, .95), B=(-36, .66)),
        key(8, "io", x=60, squat=56, body=0, curl=-6, A=(94, .93)),
        key(6, "io", rest=True)],
    "buff": [
        # 옷깃을 여미듯 주먹을 가슴에 모았다가 어깨를 펴고 선다
        key(5, "io", squat=44, body=16, curl=20, head=14, A=(60, .42), B=(66, .42), puff=.97),
        key(4, "out", squat=4, K=(-24, 0, 0), F=(24, 0, 0), body=-10, curl=-16, head=-10, A=(4, .8), B=(14, .84), puff=1.05),
        key(7, "io", squat=8, body=-8, curl=-12),
        key(5, "io", rest=True)],
    "debuff": [
        # 휘청이며 한쪽 무릎이 꺾이고, 무릎을 짚고 버틴다
        key(3, "out", x=-18, squat=20, K=(-40, 0, 0), body=-10, curl=-8, head=-16, A=(8, .8), B=(30, .7), face="pain"),
        key(6, "io", x=-8, squat=112, K=(-80, 0, 12), F=(40, 0, 0), pelvis=8, body=28, curl=28, head=30, A=(4, .74), B=(26, .66)),
        key(7, "io", squat=118, body=30, curl=31, head=36),
        key(6, "io", rest=True)],
}
MOVES["attack"] = MOVES["slash"]
