"""일본 신화의 적. 앞쪽은 뼈를 고치는 도구, 뒤쪽은 적마다 한 묶음(rig 과 동작)이다."""
import math
from choreo import key
from moves.egyptian import limb
from moves.greek import Rod, behind, bone, by, chip, drop, free, hold, leg, loose, neck, oval, pole, rest, sink, swell, thing

SET = {}
ALL = [(-9, -9), (900, -9), (900, 900), (-9, 900)]


# ── 도구 ──
def give(name, rig=None, **m):
    """SET 에 올린다. "slash=attack" 처럼 글자로 적으면 같은 동작을 나눠 쓴다"""
    def fit(s):
        if rig:
            rig(s)
        elbows(s)
    SET["japanese_" + name] = (fit, {n: m[v] if isinstance(v, str) else v for n, v in m.items()})


def elbows(s):
    """크게 굽은 팔은 그림에서 굽은 쪽으로 굽힌다. 서 있는 그림에서 동작으로 넘어갈 때 팔꿈치가 튀지 않는다"""
    for f in s["bones"]:
        u = by(s).get(f.get("up")) if f["role"] == "fore" else None
        if u:
            (x0, y0), (x1, y1), (x2, y2) = u["a"], f["a"], f["b"]
            h = ((x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0)) / max(1, math.dist(u["a"], f["b"]))
            if h > 20:
                u["bow"] = -1


def weave(poly, dx, dy):
    """poly 자리를 (dx, dy) 만큼 떨어진 곳의 옷감으로 채운다 (clone 값)"""
    return [(x + dx, y + dy) for x, y in poly], (-dx, -dy)


def graft(to, src, dy=0):
    """팔다리의 가려진 곳을 다른 팔다리 그림으로 채운다. to = [(높이, 왼쪽, 오른쪽)], src = [(높이, 왼쪽)]: 한 층씩 옮긴다 (clone 값)"""
    at = lambda t, y, i: next((p[i] + (q[i] - p[i]) * (y - p[0]) / (q[0] - p[0]) for p, q in zip(t, t[1:]) if p[0] <= y <= q[0]), t[0][i] if y < t[0][0] else t[-1][i])
    out = []
    for y in range(to[0][0], to[-1][0], 4):
        x0, x1, u = (round(q) for q in (at(to, y, 1), at(to, y, 2), at(src, y + dy, 1)))
        out.append(([(u, y + dy), (u + x1 - x0, y + dy), (u + x1 - x0, y + dy + 4), (u, y + dy + 4)], (x0 - u, -dy)))
    return out


def under(s, name, *cloth, z=.01):
    """팔과 무기에 가려져 있던 몸통: 같은 그림의 옷이나 살결을 옮겨 덮는다. 몸통과 똑같이 휜다"""
    x, y = s["trunk"][0]
    s["bones"].append(dict(name=name, role="head", a=(x, y), b=(x, y + 1), r=1, z=z, up="body", face=False, keep=[ALL], clone=[weave(*c) for c in cloth]))


# ── 아즈키아라이: 팥 바구니를 두 손으로 들어 올려 덮어씌운다. 저주는 팥 한 줌을 흩뿌린다 ──
def rig(s):
    B = by(s)
    sleeve = [(112, 84), (118, 112), (52, 152), (40, 196), (8, 196), (8, 150), (24, 124), (88, 84)]
    B["armA"].update(clone=[weave(sleeve, 92, 200)])
    thing(s, "basket", "T", "A", (30, 192), (78, 50), [(26, 118), (28, 88), (48, 58), (76, 48), (104, 50), (132, 70), (144, 100), (144, 130), (130, 130), (131, 100), (121, 79), (100, 64), (76, 64), (56, 72), (39, 92), (37, 118)],
          [(8, 122), (30, 113), (80, 108), (125, 116), (144, 128), (142, 165), (128, 205), (117, 227), (80, 234), (40, 224), (4, 206), (10, 165)], z=4.2, second=.4)
    under(s, "coat", ([(96, 100), (150, 100), (150, 240), (96, 240)], 40, 150))


pour = [key(5, "io", x=-14, squat=60, K=(-30, 0, 0), F=(10, 0, 0), pelvis=6, body=24, curl=14, head=0, A=(4, .7), T=150, grab=1),
        key(4, "out", x=-26, squat=-8, K=(-30, 0, 24), pelvis=-6, body=-16, curl=-14, head=6, A=(160, .9), T=186, face="shout"),
        key(2, "io", x=-28, squat=-4, body=-19),
        # 머리 위에서 뒤집어 내리친다
        key(3, "in", hit=True, x=110, squat=96, F=(150, 0, 0), K=(-10, 0, 46), pelvis=16, body=40, curl=22, head=-8, A=(70, .95), T=44),
        key(6, "out", x=114, squat=104, body=43, T=36),
        key(4, "io", x=40, squat=36, F=(50, 20, 0), K=(0, 0, 0), pelvis=4, body=14, curl=6, head=0, A=(10, .7), T=130, grab=0, face=""), rest(4)]
sow = [key(4, "io", x=-14, squat=30, K=(-24, 0, 0), body=8, curl=10, head=10, twist=-10, B=(20, .5), A=(-30, .9), T=158),
       key(3, "out", x=-20, squat=36, body=-8, curl=-6, twist=-16, B=(150, .7)),
       key(3, "in", hit=True, x=50, squat=46, F=(80, 0, 0), K=(-24, 0, 26), pelvis=8, body=22, curl=6, head=-6, twist=16, B=(88, .98), A=(-50, .9), T=150),
       key(3, "io", B=(70, .95)), key(3, "io", B=(96, .98), body=24), key(4, "io", x=10, squat=10, F=(14, 0, 0), K=(0, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=0, B=(60, .6)), rest(4)]
give("azuki_washer", rig, attack=pour, blunt="attack", hex=sow, cast="hex",
     buff=swell(dict(A=(-10, .8), T=150, B=(30, .5)), dict(A=(-60, .85), T=176, B=(150, .95), face="shut")),
     debuff=sink(dict(A=(-40, .9), T=170, B=(80, .6)), dict(A=(0, .95), T=140, B=(20, .5), squat=76), T=136))


# ── 혼돈의 텐구: 두 손을 엇걸어 할퀸다. 저주는 손바닥을 내밀어 짓누른다 ──
def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(74, 84), (108, 86), (108, 128), (94, 158), (87, 185), (85, 216), (93, 240), (105, 262), (104, 288), (96, 274), (86, 286), (101, 310), (92, 313), (60, 300), (50, 284), (50, 262), (42, 236), (46, 170), (60, 110)], (94, 108), (62, 200), (76, 292), z=5)
    limb(s, "B", [(204, 118), (216, 122), (222, 160), (240, 212), (254, 246), (262, 266), (272, 294), (268, 322), (256, 332), (246, 320), (246, 286), (240, 266), (230, 248), (218, 225), (210, 195)], (206, 132), (224, 215), (258, 312), z=4)


FRONT = {"armA": 5.2, "armB": 5}
rake = [key(4, "io", x=-24, squat=56, K=(-40, 0, 0), F=(10, 0, 0), pelvis=6, body=10, curl=10, head=0, twist=-26, A=(-90, .6), B=(100, .5), z=FRONT),
        key(3, "out", x=-34, squat=70, body=-6, curl=-8, twist=-34, A=(-140, .85), B=(150, .8), face="shout"),
        # 뛰어들며 두 손을 엇갈려 긋는다
        key(3, "in", hit=True, x=150, squat=88, F=(200, 0, 0), K=(0, 0, 48), pelvis=14, body=36, curl=16, head=-10, twist=30, A=(-290, .97), B=(10, .85)),
        key(5, "out", x=158, squat=96, body=39, A=(-306, .9), B=(-20, .85)),
        key(5, "io", x=60, squat=40, F=(80, 26, 0), K=(0, 0, 0), pelvis=4, body=12, curl=6, head=0, twist=0, A=(-350, .8), B=(10, .9), face=""), key(0, A=(10, .8), z={}), rest(4)]
crush = [key(4, "io", x=-10, squat=30, K=(-20, 0, 0), body=12, curl=12, head=10, A=(40, .45), B=(60, .4), z=FRONT),
         key(4, "out", x=-16, squat=6, body=-12, curl=-12, head=-4, A=(150, .8), B=(160, .85)),
         key(3, "in", hit=True, x=30, squat=74, F=(56, 0, 0), K=(-30, 0, 20), pelvis=8, body=24, curl=10, head=-12, A=(66, .92), B=(76, .97), face="shout"),
         key(3, "io", squat=66, A=(72, .85), B=(82, .9)), key(4, "io", squat=78, A=(62, .95), B=(72, .97), body=27), rest(6)]
give("chaos_tengu", rig, attack=rake, claw_attack="attack", hex=crush, cast="hex",
     buff=swell(dict(A=(20, .5), B=(30, .45), z=FRONT), dict(A=(-120, .9), B=(120, .95), face="shout", twist=0)),
     debuff=sink(dict(A=(-40, .8), B=(50, .8)), dict(A=(16, .95), B=(10, .95), head=36)))


# ── 저주받은 두루마리: 춤추듯 돌며 글씨 적힌 종이 띠를 채찍처럼 뿌린다 ──
def rig(s):
    B = by(s)
    B["foreA"].update(b=(68, 292), cut=[[(48, 250), (76, 248), (86, 300), (76, 320), (58, 304), (48, 280)]], keep=[[(-9, 320), (50, 306), (110, 330), (110, 480), (-9, 480)]])
    B["foreB"].update(b=(232, 296), cut=[[(218, 184), (226, 200), (240, 246), (240, 300), (232, 314), (220, 270), (202, 222), (192, 196)]])
    B["thighB"]["clone"] = graft([(236, 152, 206), (300, 154, 200), (380, 152, 192), (430, 150, 190)], [(290, 84), (340, 78), (380, 66), (400, 58)], 0)
    page = [(158, 256), (198, 256), (198, 396), (158, 396)]
    s["bones"] += [bone("whip", "cloth", (70, 296), (62, 590), 1, 5.4, "foreA", hidden=True, keep=[ALL], clone=[(page, (-108, 40)), (page, (-110, 178)), ([(140, 390), (190, 390), (160, 414), (134, 430), (124, 462), (118, 440)], (-108, 172))]),
                   bone("ribbon", "cloth", (76, 300), (12, 440), 16, 2.5, "foreA", [(40, 316), (68, 302), (88, 306), (84, 318), (62, 326), (34, 352), (18, 390), (22, 440), (8, 450), (2, 400), (4, 366)]),
                   bone("scroll", "cloth", (176, 250), (150, 430), 26, -.4, "body", [(152, 236), (198, 250), (202, 300), (184, 390), (160, 414), (134, 430), (124, 462), (118, 440), (140, 390), (152, 320)]),
                   bone("train", "cloth", (212, 270), (222, 400), 16, -1.4, "body", [(200, 236), (222, 280), (238, 360), (236, 390), (222, 432), (194, 436), (216, 372), (200, 360)])]


WHIP = {"whip": False, "ribbon": True}
lash = [key(4, "io", x=-20, squat=44, K=(-36, 0, 0), F=(0, 0, 0), pelvis=4, body=14, curl=12, head=6, twist=-30, A=(-60, .7), B=(70, .5), whip=-20, scroll=20, train=10, hide=WHIP),
        key(4, "out", x=-30, squat=10, K=(-36, 0, 20), pelvis=-6, body=-14, curl=-14, head=10, twist=-44, A=(-150, .95), B=(110, .8), whip=40, scroll=-24, train=-20),
        # 팔을 휘둘러 긴 종이 띠를 채찍처럼 튕긴다
        key(2, "in", x=60, squat=50, F=(120, 40, -10), pelvis=8, body=16, twist=10, A=(-215, .95), whip=70, z={"armA": 5.5}),
        key(2, "out", hit=True, x=110, squat=70, F=(170, 0, 0), K=(-10, 0, 50), pelvis=10, body=26, curl=4, head=-10, twist=40, A=(-268, .98), B=(-70, .85), whip=-14, scroll=40, train=30, face="shout"),
        key(3, "out", x=118, squat=76, whip=20, scroll=10), key(4, "io", whip=44, scroll=24, train=10, A=(-278, .95)),
        key(4, "io", x=40, squat=26, F=(60, 30, 0), K=(0, 0, 0), pelvis=2, body=8, curl=2, head=0, twist=0, A=(-330, .8), B=(10, .9), whip=20, scroll=0, train=0, face=""), key(0, A=(30, .8), hide={}, z={}), rest(4)]
recite = [key(4, "io", squat=24, body=12, curl=14, head=16, A=(30, .5), B=(30, .5), ribbon=20, scroll=14, train=10, face="shut"),
          key(4, "out", hit=True, squat=-10, K=(-4, 0, 16), F=(4, 0, 16), body=-10, curl=-12, head=-12, A=(-128, .95), B=(124, .95), ribbon=-60, scroll=-30, train=-34),
          key(4, "io", ribbon=-20, scroll=26, train=20), key(4, "io", ribbon=-50, scroll=-14, train=-16, squat=-4), rest(6)]
SCR = ("ribbon", "scroll", "train", "whip")
give("cursed_scroll", rig, attack=loose(lash, *SCR), curse="attack", cast=loose(recite, *SCR), hex="cast",
     buff=loose(swell(dict(A=(20, .5), B=(20, .5), ribbon=20, scroll=16), dict(A=(-60, .95), B=(60, .95), ribbon=-70, scroll=-26, train=-20), ribbon=-30, scroll=14), *SCR),
     debuff=loose(sink(dict(ribbon=-20, scroll=-16), dict(A=(10, .9), B=(6, .9), ribbon=30, scroll=20), ribbon=36), *SCR))


# ── 오니: 철퇴를 두 손으로 머리 뒤까지 넘겨 땅을 부순다 ──
def rig(s):
    R = Rod((250, 590), (256, 500), (266, 390), (272, 300), (278, 250), (284, 190))
    CLUB = [(258, 362), (280, 362), (282, 400), (278, 430), (278, 470), (274, 512), (272, 560), (268, 588), (236, 584), (224, 556), (230, 520), (234, 470), (240, 430), (246, 398)]
    thing(s, "club", "T", "B", (279, 256), (250, 588), CLUB, [(262, 290), (284, 290), (280, 366), (256, 366)], [(268, 170), (298, 168), (302, 196), (292, 206), (290, 234), (270, 234), (272, 206), (266, 196)],
          z=4.45, second=.17, mends={"thighB": [[(224, 562), (250, 576), (272, 594), (236, 594)]]}, clone=[weave([(268, 230), (290, 230), (285, 292), (264, 292)], -4, 62)], axis=R.axis((279, 256), (250, 588)))
    by(s)["foreB"].update(cut=[[(228, 236), (252, 238), (266, 230), (292, 234), (304, 262), (298, 288), (262, 290), (230, 292)]])


smash = [key(5, "io", x=-20, squat=50, K=(-40, 0, 0), F=(10, 0, 0), pelvis=6, body=20, curl=14, head=0, twist=20, B=(-10, .75), T=320, A=(20, .7), grab=1),
         key(5, "out", x=-40, squat=0, pelvis=-8, body=-22, curl=-18, head=12, twist=10, B=(176, .85), T=232, face="shout"),
         key(2, "io", x=-42, squat=-4, body=-25, T=226),
         key(3, "in", hit=True, x=110, squat=120, F=(150, 0, 0), K=(-40, 0, 40), pelvis=20, body=50, curl=26, head=-14, twist=0, B=(44, .97), T=420, z={"armA": 4.8}),
         key(2, "out", squat=112, body=46, T=424), key(5, "out", squat=124, body=52, T=418),
         key(5, "io", x=40, squat=46, F=(50, 20, 0), K=(0, 0, 0), pelvis=6, body=16, curl=8, head=0, B=(50, .6), T=380, grab=0, A=(0, .9), z={}, face=""), rest(4)]
stomp = [key(5, "io", x=-10, squat=20, body=-6, curl=-6, F=(0, 70, 0), B=(60, .6), T=360, A=(-40, .6)),
         key(3, "in", hit=True, squat=70, F=(20, 0, 0), K=(-20, 0, 0), pelvis=6, body=26, curl=12, head=-20, A=(-60, .8), B=(80, .7), T=366, face="shout"),
         key(3, "io", squat=60, head=-10, twist=8), key(4, "io", squat=72, head=-24, twist=-8), rest(6)]
give("oni", rig, attack=smash, blunt="attack", power=stomp, cast="power",
     buff=swell(dict(A=(-10, .6), B=(40, .6), T=360), dict(A=(-120, .7), B=(120, .8), T=530, face="shout", squat=20), t=(4, 5, 6, 6)),
     debuff=sink(dict(A=(-40, .8), B=(70, .6), T=370), dict(A=(20, .8), B=(66, .7), T=364, squat=80), t=(4, 7, 6, 6)))


# ── 슈텐의 부하: 술 호리병을 머리 위에서 돌려 내리친다. 한 모금 마시면 사나워진다 ──
def rig(s):
    by(s)["armB"].update(b=(284, 196))
    by(s)["foreB"].update(a=(284, 196))
    thing(s, "gourd", "T", "B", (270, 122), (176, 8), [(164, 4), (182, 1), (200, 8), (232, 4), (250, 14), (280, 26), (300, 42), (336, 64), (352, 100), (346, 132), (318, 156), (296, 158), (262, 146), (240, 126), (236, 96), (226, 98), (210, 82), (186, 56), (182, 26), (168, 20)],
          [(222, 84), (240, 98), (232, 172), (212, 170), (216, 110)], z=4.6)


DOWN = -56  # 들고 있던 앞발을 땅에 내려놓는다
bash = [key(4, "io", x=-20, squat=40, K=(-30, 0, 0), F=(20, DOWN, 0), pelvis=4, body=16, curl=10, head=0, twist=16, B=(60, .5), T=190, A=(30, .6)),
        key(4, "out", x=-34, squat=0, pelvis=-6, body=-18, curl=-14, head=10, twist=-10, B=(196, .9), T=252, A=(60, .6), face="shout"),
        key(1, "lin", x=-36, body=-21, T=256),
        key(3, "in", hit=True, x=110, squat=90, F=(150, DOWN, 0), K=(-10, 0, 46), pelvis=16, body=40, curl=22, head=-12, twist=10, B=(56, .95), T=86, A=(-70, .8)),
        key(6, "out", x=116, squat=98, body=43, T=80),
        key(4, "io", x=40, squat=30, F=(50, DOWN + 24, 0), K=(0, 0, 0), pelvis=4, body=12, curl=6, head=0, twist=0, B=(100, .6), T=170, A=(-10, .9), face=""), rest(4)]
tumble = [key(4, "io", x=-20, squat=70, K=(-20, 0, 0), F=(20, DOWN, 0), pelvis=8, body=26, curl=16, head=8, B=(40, .5), T=170, A=(-60, .6)),
          # 배를 내밀며 뛰어오른다
          key(4, "out", x=90, squat=-130, K=(60, 150, 40), F=(130, 140, -10), pelvis=-10, body=-24, curl=-16, head=12, B=(186, .95), T=236, A=(170, .8), face="shout"),
          key(3, "io", x=130, squat=-140, body=-28, T=246),
          key(3, "in", hit=True, x=230, squat=110, K=(170, 0, 10), F=(300, DOWN, 0), pelvis=18, body=48, curl=24, head=-16, B=(46, .97), T=66, A=(40, .95), z={"armA": 4.4}),
          key(2, "out", squat=98, body=42), key(5, "out", squat=112, body=49),
          key(5, "io", x=90, squat=30, F=(120, DOWN + 30, 0), K=(60, 0, 0), pelvis=4, body=12, curl=6, head=0, B=(100, .6), T=170, A=(-10, .9), z={}, face=""), rest(4)]
drink = [key(4, "io", x=-6, squat=10, F=(10, DOWN, 0), body=-10, curl=-10, head=-14, B=(158, .46), T=292, A=(-30, .6)),
         key(4, "io", body=-18, curl=-14, head=-24, B=(166, .5), T=310),
         key(3, "in", hit=True, x=10, squat=50, F=(30, DOWN, 0), K=(-20, 0, 0), pelvis=4, body=20, curl=10, head=-16, B=(110, .85), T=206, A=(-80, .8), face="shout"),
         key(3, "io", squat=42, head=-6), key(4, "io", squat=52, head=-18), rest(5)]
give("shuten_minion", rig, attack=bash, blunt="attack", blunt_strong=tumble, power=drink, cast="power",
     buff=swell(dict(F=(10, DOWN, 0), B=(90, .6), T=200, A=(20, .6)), dict(squat=-30, F=(20, 40, 0), K=(0, 40, 10), B=(170, .97), T=216, A=(-120, .8), face="shout"), squat=0, F=(0, 0, 0), K=(0, 0, 0)),
     debuff=sink(dict(F=(0, DOWN, 0), B=(120, .7), T=200), dict(F=(20, DOWN, 0), B=(50, .7), T=110, A=(10, .9)), T=104))


# ── 야차: 손을 땅에 짚고 웅크렸다가 뛰어들며 아래에서 위로 찢어 올린다 ──
def rig(s):
    limb(s, "A", [(110, 92), (128, 98), (124, 132), (110, 166), (100, 202), (84, 218), (66, 244), (68, 266), (60, 302), (44, 310), (22, 292), (18, 262), (34, 234), (46, 200), (40, 178), (60, 160), (82, 140), (94, 110)], (114, 112), (76, 196), (44, 280), z=5)
    limb(s, "B", [(220, 94), (240, 108), (258, 150), (284, 164), (302, 205), (327, 262), (328, 290), (310, 314), (288, 302), (278, 262), (282, 244), (260, 214), (244, 196), (236, 165), (220, 130)], (228, 112), (272, 190), (304, 280), z=4)
    s["bones"] += [bone("flap", "cloth", (174, 270), (172, 500), 30, .3, "body", [(150, 278), (204, 278), (214, 420), (200, 492), (160, 506), (130, 526), (140, 460), (146, 380)]),
                   bone("capeA", "cloth", (90, 240), (20, 500), 20, -1.6, "body", [(96, 240), (84, 330), (62, 470), (20, 532), (0, 490), (4, 390), (58, 300), (76, 236)]),
                   bone("capeB", "cloth", (258, 250), (280, 390), 14, -1.7, "body", [(256, 250), (272, 300), (292, 380), (284, 396), (262, 400), (260, 300)])]


TAILS = ("flap", "capeA", "capeB")
rip = [key(4, "io", x=-30, squat=110, K=(-40, 0, 20), F=(20, 0, 0), pelvis=14, body=40, curl=16, head=-16, twist=-16, A=(14, .95), B=(30, .9), flap=-10, capeA=-14, z=FRONT),
       key(3, "io", x=-36, squat=122, body=46, head=-24, A=(6, .97)),
       # 뛰어들며 낮게 파고든다
       key(3, "in", x=130, squat=70, F=(190, 40, -14), K=(-40, 0, 50), pelvis=16, body=40, curl=6, head=-10, twist=-24, A=(-60, .8), B=(-40, .8), flap=-50, capeA=-60, face="shout"),
       key(3, "out", hit=True, x=190, squat=36, F=(230, 0, 0), K=(60, 0, 46), pelvis=-4, body=-14, curl=-18, head=6, twist=30, A=(140, .97), B=(112, .95), flap=30, capeA=10, capeB=20),
       key(5, "out", x=194, squat=32, body=-18, A=(152, .92), B=(124, .9), flap=0, capeA=-10),
       key(4, "io", x=70, squat=30, F=(90, 24, 0), K=(10, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, A=(50, .6), B=(50, .7), flap=0, capeA=0, capeB=0, face=""), rest(4)]
leer = [key(5, "io", x=-14, squat=36, K=(-24, 0, 0), body=16, curl=16, head=24, A=(-20, .6), B=(20, .6), flap=8),
        # 세 번째 눈을 부릅뜨고 얼굴을 들이민다
        key(3, "out", hit=True, x=50, squat=70, F=(80, 0, 0), K=(-24, 0, 24), pelvis=12, body=34, curl=-6, head=-18, A=(-60, .8), B=(70, .8), flap=-24, capeA=-20, face="shout"),
        key(3, "io", twist=10, A=(-50, .75), B=(80, .75)), key(3, "io", twist=-8, A=(-66, .8), B=(66, .8)), key(3, "io", twist=6, flap=0, capeA=0), rest(5)]
drum = [key(5, "io", squat=30, body=-6, curl=-6, head=-8, A=(60, .5), B=(100, .8), z=FRONT, flap=10),
        key(3, "in", hit=True, squat=36, body=4, A=(-40, .7), B=(-66, .36), bow=(1, -1), face="shout"), key(3, "in", A=(76, .44), B=(80, .7), bow=(1, 1), body=-4),
        key(3, "in", A=(-50, .7), B=(-66, .36), bow=(1, -1), body=4), key(4, "out", squat=10, body=-12, curl=-14, head=-18, A=(-120, .9), B=(120, .9), bow=(1, 1), flap=-20, capeA=-30, capeB=20), rest(5)]
give("yasha", rig, attack=loose(rip, *TAILS), slash="attack", hex=loose(leer, *TAILS), power=loose(drum, *TAILS), cast="hex",
     buff=loose(swell(dict(A=(20, .6), B=(20, .6), flap=10), dict(A=(-100, .8), B=(104, .85), flap=-20, capeA=-34, capeB=26, face="shout"), flap=10, capeA=0, capeB=0), *TAILS),
     debuff=loose(sink(dict(A=(-40, .8), B=(40, .8), capeA=-10), dict(A=(10, .97), B=(14, .95), flap=12, capeA=14, squat=100)), *TAILS))


# ── 다다미 괴물: 돗자리처럼 몸을 돌돌 말았다가 확 펴지며 두 팔을 도리깨처럼 내리친다 ──
def rig(s):
    limb(s, "A", [(58, 94), (84, 84), (98, 108), (86, 150), (68, 174), (54, 206), (52, 262), (64, 286), (72, 314), (64, 336), (38, 322), (30, 290), (33, 240), (25, 205), (34, 165), (50, 130)], (74, 106), (42, 200), (52, 306), z=5)
    limb(s, "B", [(182, 165), (197, 195), (214, 235), (230, 268), (242, 300), (232, 334), (210, 334), (214, 300), (210, 275), (195, 245), (183, 205)], (174, 116), (192, 206), (226, 306), z=4)
    by(s)["armB"]["clone"] = graft([(104, 162, 186), (150, 168, 192), (212, 180, 206)], [(104, 58), (130, 52), (160, 38), (200, 27)])


ROLL = dict(squat=112, K=(-20, 0, 0), F=(10, 0, 0), pelvis=14, body=40, curl=44, head=70, A=(40, .5), B=(50, .45), z=FRONT)
unroll = [key(5, "io", x=-20, **ROLL),
          key(2, "io", x=-26, squat=122, curl=50, head=80),
          key(3, "out", x=20, squat=-10, F=(40, 60, 0), K=(-20, 0, 40), pelvis=-6, body=-16, curl=-20, head=0, A=(182, .97), B=(184, .97)),
          key(3, "in", hit=True, x=140, squat=80, F=(180, 0, 0), K=(-10, 0, 50), pelvis=20, body=46, curl=8, head=0, A=(70, .97), B=(80, .97)),
          key(6, "out", x=146, squat=88, body=50, A=(58, .97), B=(66, .97)),
          key(4, "io", x=50, squat=30, F=(60, 20, 0), K=(0, 0, 0), pelvis=4, body=14, curl=8, head=6, A=(14, .9), B=(20, .9)), rest(4)]
press = [key(4, "io", x=-20, **ROLL),
         # 말린 채로 튀어 올라 공중에서 펴진다
         key(4, "out", x=110, squat=-90, F=(130, 190, 0), K=(90, 200, 10), pelvis=40, body=70, curl=50, head=120, A=(80, .5), B=(90, .5)),
         key(3, "io", x=170, squat=-100, F=(120, 190, 30), K=(60, 190, 40), pelvis=30, body=36, curl=0, head=20, A=(160, .97), B=(168, .97)),
         key(3, "in", hit=True, x=280, squat=130, F=(360, 0, 0), K=(150, 0, 60), pelvis=30, body=66, curl=6, head=50, A=(66, .97), B=(74, .97)),
         key(2, "out", squat=120, body=60), key(5, "out", squat=132, body=68),
         key(5, "io", x=100, squat=60, F=(120, 20, 0), K=(60, 0, 0), pelvis=8, body=24, curl=20, head=24, A=(10, .9), B=(20, .9)), rest(5)]
curlup = [key(4, "io", x=6, squat=14, body=-10, curl=-12, head=-8, A=(-60, .8), B=(70, .8)), key(5, "out", hit=True, x=-10, **ROLL), key(3, "io", squat=118, curl=48), key(6, "io", squat=110, curl=43), rest(6)]
give("tatami_monster", rig, attack=unroll, blunt="attack", blunt_strong=press, guard=curlup, cast="guard",
     buff=[key(4, "io", squat=60, body=20, curl=30, head=40, A=(30, .5), B=(40, .5), puff=.95, z=FRONT), key(4, "out", squat=-6, body=-8, curl=-10, head=-10, A=(-100, .97), B=(100, .97), puff=1.07), key(2, "io", twist=10), key(2, "io", twist=-10), key(3, "io", twist=0), rest(5)],
     debuff=sink(dict(A=(-30, .9), B=(30, .9)), dict(A=(0, .97), B=(4, .97), body=34, curl=40, head=70)))


# ── 야마비코: 숨을 들이켰다가 두 손을 입에 대고 외친다. 외침은 메아리처럼 한 번 더 울린다 ──
def rig(s):
    limb(s, "A", [(58, 104), (86, 110), (84, 180), (76, 240), (62, 286), (72, 310), (89, 345), (86, 386), (66, 378), (54, 330), (42, 300), (46, 334), (28, 332), (16, 285), (0, 272), (6, 230), (26, 165)], (74, 118), (38, 236), (76, 362), z=5)
    limb(s, "B", [(158, 106), (182, 138), (203, 195), (212, 230), (207, 274), (194, 274), (188, 250), (180, 242), (160, 262), (142, 269), (132, 262), (136, 244), (150, 228), (166, 218), (168, 200), (160, 160)], (166, 126), (200, 218), (144, 252), z=4)


CALL = dict(A=(116, .42), B=(170, .34), bow=(1, 1), z=FRONT)
echo = [key(4, "io", x=-16, squat=30, K=(-24, 0, 0), body=10, curl=10, head=10, A=(40, .5), B=(20, .4), z=FRONT),
        key(4, "out", x=-34, squat=10, pelvis=-6, body=-20, curl=-14, head=-6, puff=1.05, A=(60, .5), B=(110, .4)),
        key(3, "in", hit=True, x=60, squat=56, F=(100, 0, 0), K=(-24, 0, 36), pelvis=10, body=28, curl=8, head=-6, puff=.97, A=(108, .55), B=(140, .5), face="shout"),
        # 메아리
        key(3, "io", x=46, squat=44, body=16, head=2), key(3, "out", x=64, squat=58, body=31, head=-8), key(3, "io", x=60, body=27),
        key(4, "io", x=20, squat=16, F=(30, 14, 0), K=(0, 0, 0), pelvis=2, body=6, curl=2, head=0, puff=1, A=(20, .7), B=(10, .45), face=""), rest(4)]
hop = [key(4, "io", squat=60, K=(-16, 0, 0), F=(10, 0, 0), body=20, curl=16, head=-10, A=(-40, .6), B=(60, .4), z=FRONT),
       # 원숭이처럼 껑충 뛰며 두 팔을 흔든다
       key(4, "out", hit=True, x=10, squat=-70, K=(-10, 90, 30), F=(30, 100, -10), body=-6, curl=-8, head=-6, A=(-150, .8), B=(150, .8), face="shout"),
       key(3, "in", x=16, squat=60, K=(0, 0, 0), F=(30, 0, 0), body=18, curl=12, A=(-110, .6), B=(110, .6)),
       key(3, "out", squat=30, A=(-150, .8), B=(150, .8)), key(3, "io", squat=44, A=(-120, .65), B=(120, .65)), rest(5)]
give("yamabiko", rig, attack=echo, curse="attack", hex=hop, cast="hex",
     buff=swell(dict(A=(30, .5), B=(20, .4), z=FRONT), dict(A=(-120, .7), B=(120, .7), face="shout")),
     debuff=sink(dict(A=(60, .5), B=(120, .4), z=FRONT), dict(A=(120, .46), B=(186, .4), head=36)))


# ── 로닌의 망령: 칼집에 든 칼. 낮게 웅크려 칼자루를 잡고, 한 번에 뽑아 벤 다음 조용히 거둔다 ──
def rig(s):
    limb(s, "A", [(42, 130), (78, 130), (80, 180), (75, 250), (72, 290), (64, 300), (62, 316), (69, 348), (62, 367), (40, 357), (31, 330), (34, 296), (26, 302), (3, 281), (12, 220), (30, 196), (32, 160)], (62, 138), (40, 224), (47, 332), z=5)
    limb(s, "B", [(148, 126), (164, 134), (182, 180), (201, 208), (201, 300), (186, 300), (178, 262), (160, 263), (138, 274), (122, 262), (124, 250), (138, 238), (150, 224), (170, 220), (168, 200), (152, 170)], (152, 142), (192, 216), (142, 250), z=4)
    s["bones"] += [bone("hilt", "ground", (124, 238), (90, 190), 1, .3, "body", Rod((88, 188), (124, 236)).strip(0, 60, 8), oval(126, 237, 18, 12, -42)),
                   bone("sheath", "ground", (150, 262), (222, 374), 1, .2, "body", Rod((158, 274), (180, 302), (200, 336), (222, 374)).strip(0, 118, 8), mend=[Rod((126, 240), (160, 276)).strip(0, 50, 6)]),
                   dict(name="sword", key="T", role="tool", hand="A", up="foreA", image="yi_sun_sin_sword.png", a=(86, 23), b=(352, 23), r=1, z=4.9, size=.98, thick=1.35, second=-.17, hidden=True, rest=40)]


DRAWN = {"hilt": True, "sword": False}
iai = [key(5, "io", x=-20, squat=84, K=(-60, 0, 0), F=(30, 0, 0), pelvis=8, body=26, curl=12, head=-4, twist=30, A=(34, .44), B=(10, .5), z=FRONT),
       key(3, "io", x=-26, squat=98, body=31, head=-10, twist=36),
       # 뽑는 순간이 곧 베는 순간
       key(1, "lin", hide=DRAWN, x=60, squat=84, F=(130, 30, -10), K=(-60, 0, 40), body=24, twist=10, A=(50, .5), T=34),
       key(2, "out", arc=("T", .8), hit=True, x=170, squat=96, F=(230, 0, 0), K=(-10, 0, 54), pelvis=10, body=10, curl=-8, head=6, twist=-34, A=(108, .97), T=112, B=(-50, .8)),
       key(8, "out", x=180, squat=102, body=7, curl=-10, A=(114, .95), T=120),
       key(5, "io", x=60, squat=50, F=(80, 16, 0), K=(0, 0, 0), pelvis=4, body=12, curl=6, head=4, twist=16, A=(60, .5), T=50, B=(0, .5)),
       key(3, "io", hide={}, x=16, squat=22, F=(20, 0, 0), body=8, twist=20, A=(36, .44)), rest(4)]
vow = [key(5, "io", squat=40, K=(-24, 0, 0), body=14, curl=12, head=14, twist=20, A=(34, .44), z=FRONT),
       key(1, "lin", hide=DRAWN, T=40, A=(50, .45)),
       key(3, "out", hit=True, squat=6, body=-6, curl=-10, head=2, twist=-10, A=(120, .6), T=182, B=(20, .6)),
       key(7, "io", squat=10, body=-4, A=(122, .56), T=178), key(4, "io", squat=20, body=6, curl=4, twist=16, A=(50, .46), T=50), key(2, "io", hide={}, A=(34, .44)), rest(4)]
give("ronin_ghost", rig, attack=iai, slash="attack", power=vow, cast="power",
     buff=swell(dict(A=(34, .44), twist=20, z=FRONT), dict(A=(-40, .85), B=(10, .6), head=-12, squat=-8, twist=0)),
     debuff=sink(dict(A=(-30, .85), B=(20, .5)), dict(A=(30, .9), B=(-10, .5), head=40)))


# ── 사무라이의 망령: 두 손으로 칼을 머리 위까지 곧게 들었다가, 발을 구르며 단칼에 내리벤다 ──
def rig(s):
    limb(s, "A", [(66, 110), (122, 124), (118, 170), (92, 217), (82, 224), (85, 300), (92, 326), (90, 344), (78, 352), (56, 344), (56, 322), (60, 300), (46, 250), (18, 258), (34, 232), (32, 202), (48, 150)], (95, 136), (62, 236), (76, 334), z=5)
    limb(s, "B", [(188, 122), (202, 126), (219, 190), (219, 216), (212, 228), (231, 290), (245, 322), (241, 346), (230, 355), (215, 342), (218, 312), (204, 280), (198, 240), (196, 200)], (196, 140), (208, 236), (230, 322), z=4)
    hilt = [(6, 286), (16, 279), (62, 313), (56, 327), (28, 311)]
    thing(s, "sword", "T", "A", (72, 334), (275, 480), hilt, [(14, 298), (27, 308), (31, 346), (22, 346)], [(78, 358), (84, 369), (94, 367), (107, 350), (107, 337), (96, 333)], [(94, 354), (102, 345), (150, 379), (187, 412), (182, 420), (197, 448), (172, 428), (150, 402), (122, 386), (98, 364)], [(194, 427), (240, 451), (277, 480), (262, 483), (240, 473), (213, 453)],
          z=4.9, second=-.17, clone=[([(24, 291), (56, 314), (50, 323), (18, 300)], (28, 21)), ([(198, 431), (238, 451), (232, 467), (206, 446)], (-22, -16))], mends={"thighB": [[(150, 376), (190, 400), (200, 450), (160, 430)]]})
    B = by(s)
    B["thighA"]["clone"] = graft([(366, 88, 140), (420, 86, 128), (476, 80, 112)], [(366, 150), (450, 156)], 0)
    s["bones"].append(bone("coat", "cloth", (100, 366), (40, 510), 20, -.5, "body", [(64, 368), (142, 374), (132, 400), (108, 466), (62, 520), (2, 522), (28, 442), (58, 390)]))


men = [key(4, "io", x=-16, squat=20, K=(-20, 0, 0), pelvis=2, body=10, curl=6, head=4, twist=-10, A=(40, .6), T=120, grab=1, coat=10),
       # 곧게 치켜든다
       key(4, "out", x=-30, squat=-4, K=(-30, 0, 16), F=(10, 60, 0), pelvis=-4, body=-12, curl=-10, head=8, twist=0, A=(150, .72), T=214, coat=-10),
       key(2, "io", body=-14, T=218),
       key(3, "in", arc=("T", 1), hit=True, x=150, squat=100, F=(210, 0, 0), K=(20, 0, 40), pelvis=12, body=28, curl=16, head=-6, A=(66, .93), T=66, coat=-50),
       key(7, "out", x=156, squat=108, body=31, T=60, coat=-10),
       key(5, "io", x=60, squat=36, F=(80, 20, 0), K=(0, 0, 0), pelvis=4, body=10, curl=4, head=0, A=(40, .7), T=100, coat=10), rest(4)]
kamae = [key(4, "io", squat=20, body=8, curl=8, head=8, A=(20, .7), T=60, coat=6),
         key(4, "out", hit=True, x=-10, squat=56, K=(-50, 0, 0), F=(40, 0, 0), pelvis=4, body=4, curl=-4, head=2, twist=20, A=(96, .6), T=200, grab=1, coat=-24),
         key(4, "io", squat=62, coat=12), key(4, "io", squat=56, coat=-8), rest(5)]
give("samurai_ghost", rig, attack=loose(men, "coat"), slash="attack", power=loose(kamae, "coat"), cast="power",
     buff=loose(swell(dict(A=(20, .7), T=50, coat=10), dict(A=(150, .75), T=182, grab=1, coat=-30), coat=6), "coat"),
     debuff=loose(sink(dict(A=(-10, .85), T=60, coat=-10), dict(A=(36, .62), T=10, B=(24, .7), coat=14, squat=100)), "coat"))


# ── 무적의 로닌: 칼을 늘어뜨린 채 미끄러지듯 파고들어 밑에서 가로 벤다. 벤 다음에는 피를 털어 낸다 ──
def rig(s):
    limb(s, "A", [(72, 106), (106, 110), (102, 160), (82, 220), (76, 300), (66, 262), (66, 300), (69, 326), (56, 338), (36, 326), (27, 300), (38, 262), (16, 252), (30, 200), (50, 140)], (86, 126), (52, 230), (48, 318), z=5)
    limb(s, "B", [(196, 116), (206, 160), (226, 208), (244, 274), (230, 268), (238, 350), (222, 352), (214, 300), (208, 262), (206, 200), (198, 170)], (194, 136), (218, 236), (228, 334), z=4)
    R = Rod((224, 566), (205, 551), (174, 513), (133, 459), (93, 403), (60, 349), (6, 262))
    BLADE = [(62, 344), (101, 399), (141, 457), (181, 513), (211, 551), (226, 568), (203, 555), (179, 526), (159, 503), (129, 464), (99, 424), (79, 398), (55, 355)]
    thing(s, "sword", "T", "A", R.at(R.near((49, 326))), (224, 566), [(-2, 262), (8, 254), (38, 304), (30, 316)], [(38, 346), (46, 354), (62, 348), (71, 334), (62, 327), (46, 336)], BLADE, z=4.9, second=-.16, clone=[weave([(26, 300), (42, 300), (62, 336), (44, 342)], -18, -30)],
          axis=R.axis(R.at(R.near((49, 326))), (224, 566)), mends={"thighA": [R.strip(142, 270, 11)], "thighB": [R.strip(0, 92, 11)]})
    by(s)["thighB"]["cut"] = by(s)["thighB"].get("cut", []) + [[(103, 397), (143, 455), (183, 511), (213, 549), (229, 567), (250, 540), (180, 420), (110, 390)]]  # 칼등에 맞닿은 옷은 다리의 것이다
    s["bones"] += [bone("sheath", "ground", (180, 240), (300, 440), 1, .3, "body", Rod((116, 164), (176, 236)).strip(0, 94, 9), oval(178, 233, 16, 9, -45), Rod((202, 276), (250, 352), (300, 440)).strip(0, 192, 9)),
                   bone("short", "ground", (212, 240), (265, 185), 1, .4, "body", [(260, 178), (272, 190), (226, 234), (218, 254), (204, 258), (196, 234), (214, 226)]),
                   bone("tail", "ground", (68, 380), (16, 438), 1, -2, "body", [(10, 430), (64, 374), (74, 386), (24, 446)])]


draw = [key(4, "io", x=-24, squat=70, K=(-46, 0, 0), F=(20, 0, 0), pelvis=6, body=22, curl=10, head=-6, twist=-30, A=(-46, .85), T=-52, B=(30, .6)),
        key(4, "io", x=-32, squat=80, body=25, twist=-36, T=-60, A=(-54, .85)),
        # 낮게 미끄러진다
        key(3, "in", x=140, squat=96, F=(210, 14, -8), K=(20, 0, 50), pelvis=12, body=32, head=-14, T=-70),
        key(2, "out", arc=("T", 1), hit=True, x=214, squat=78, F=(270, 0, 0), K=(40, 0, 54), pelvis=6, body=4, curl=-10, head=4, twist=34, A=(100, .97), T=104, B=(-40, .8)),
        key(6, "out", x=222, squat=84, body=1, A=(108, .95), T=114),
        # 피를 털어 낸다
        key(4, "io", x=170, squat=30, F=(210, 0, 0), K=(120, 0, 0), pelvis=0, body=-2, curl=0, head=8, twist=10, A=(70, .6), T=130),
        key(2, "out", A=(10, .95), T=18), key(4, "io", x=30, squat=16, F=(40, 20, 0), K=(0, 0, 0), body=4, head=0, twist=0, A=(-10, .9), T=30, B=(0, .9)), rest(4)]
stand = [key(5, "io", squat=36, K=(-20, 0, 0), body=12, curl=10, head=14, A=(0, .85), T=20, B=(30, .6)),
         key(3, "out", hit=True, x=-6, squat=30, K=(-40, 0, 0), F=(30, 0, 0), body=-4, curl=-6, head=-4, twist=14, A=(116, .56), T=206, grab=1, face="shout"),
         key(9, "io", squat=36, body=-1, T=202), rest(5)]
aim = [key(4, "io", x=-10, squat=24, K=(-20, 0, 0), body=6, curl=4, twist=-24, A=(-30, .75), T=-10),
       key(4, "out", hit=True, x=30, squat=40, F=(60, 0, 0), K=(-20, 0, 14), pelvis=4, body=8, curl=0, head=-4, twist=26, A=(94, .95), T=95, B=(-20, .8)),
       key(9, "io", squat=44, T=91), rest(6)]
give("invincible_ronin", rig, attack=draw, slash="attack", power=stand, hex=aim, cast="hex",
     buff=swell(dict(A=(0, .8), T=16), dict(A=(-60, .8), T=-120, B=(40, .7), twist=-10, head=-6)),
     debuff=sink(dict(A=(-14, .9), T=40), dict(A=(30, .66), T=8, B=(20, .7), squat=94)))


# ── 야마부시의 망령: 소라 나각을 입에 대고 숨을 모았다가, 칼날 같은 소리를 내뿜는다 ──
def rig(s):
    drop(s, "toolA", "skirt")
    s["keep_hold"] = True
    limb(s, "A", [(74, 104), (110, 102), (112, 160), (102, 206), (98, 236), (92, 262), (98, 284), (74, 298), (64, 268), (58, 232), (40, 258), (6, 307), (2, 292), (24, 250), (44, 196), (60, 150)], (92, 118), (76, 212), (88, 296), z=5)
    limb(s, "B", [(186, 116), (198, 122), (216, 180), (232, 228), (222, 236), (232, 280), (238, 310), (230, 340), (220, 336), (218, 300), (206, 270), (204, 232), (194, 190)], (188, 130), (212, 222), (228, 306), z=4)
    thing(s, "conch", "T", "A", (92, 300), (40, 283), [(36, 280), (48, 280), (74, 300), (88, 272), (100, 258), (130, 260), (144, 282), (140, 312), (118, 324), (102, 331), (78, 323), (52, 314)], z=4.95, second=-.9, size=1.15)
    under(s, "robe", ([(84, 240), (150, 240), (150, 336), (84, 336)], 26, 96))
    leg(s, "A", (120, 330), (112, 430), (76, 576), (72, 622), 24, -1.5, reach=4)
    leg(s, "B", (186, 330), (196, 430), (188, 570), (236, 604), 24, -1.2, reach=4)
    s["bones"] += [bone("hemA", "cloth", (90, 330), (30, 490), 30, -.6, "body", [(56, 330), (110, 322), (146, 330), (134, 380), (96, 400), (60, 440), (4, 524), (0, 500), (24, 430), (44, 366)]),
                   bone("hemB", "cloth", (160, 330), (140, 510), 34, -.5, "body", [(134, 320), (184, 320), (200, 372), (176, 420), (170, 470), (146, 520), (118, 530), (106, 506), (130, 420)]),
                   bone("hemC", "cloth", (210, 330), (216, 440), 14, -.7, "body", [(196, 320), (222, 330), (230, 380), (222, 440), (210, 446), (204, 390)])]


HEM = ("hemA", "hemB", "hemC")
BLOW = dict(A=(110, .74), T=254, B=(100, .7), grab=1)
howl = [key(5, "io", x=-20, squat=44, K=(-34, 0, 0), F=(10, 0, 0), pelvis=4, body=8, curl=10, head=4, twist=-14, z=FRONT, A=(80, .6), T=252, B=(60, .6), grab=1, hemA=10, hemB=10),
        key(3, "io", x=-34, squat=24, pelvis=-6, body=-16, curl=-10, head=-4, puff=1.05, **BLOW, hemA=-6, hemB=-6),
        key(2, "in", hit=True, x=70, squat=66, F=(120, 0, 0), K=(-34, 0, 40), pelvis=10, body=22, curl=6, head=-8, twist=10, puff=.96, A=(100, .8), T=262, hemA=-40, hemB=-36, hemC=-20),
        key(3, "io", x=64, squat=60, body=18, hemA=-20), key(4, "io", x=74, squat=68, body=24, hemA=-36, hemB=-24),
        key(5, "io", x=20, squat=20, F=(34, 14, 0), K=(0, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=0, puff=1, A=(20, .8), T=250, B=(10, .9), grab=0, hemA=10, hemB=8, hemC=0), rest(5)]
call = [key(5, "io", squat=36, K=(-16, 0, 0), body=12, curl=12, head=8, z=FRONT, A=(80, .6), T=252, B=(60, .6), grab=1, hemA=10),
        key(3, "out", hit=True, squat=6, body=-12, curl=-16, head=-24, puff=1.05, A=(136, .8), T=292, hemA=-20, hemB=-16),
        key(4, "io", squat=12, puff=.98, hemA=10, hemB=10), key(4, "io", squat=6, puff=1.04, hemA=-14, hemB=-10), rest(6)]
give("yamabushi_ghost", rig, attack=loose(howl, *HEM), slash="attack", power=loose(call, *HEM), cast="power",
     buff=loose(swell(dict(A=(40, .6), T=252, B=(30, .6), z=FRONT, hemA=10), dict(A=(-60, .9), T=240, B=(60, .9), hemA=-30, hemB=-24, hemC=14)), *HEM),
     debuff=loose(sink(dict(A=(-20, .9), hemA=-10), dict(A=(30, .9), T=240, B=(10, .9), hemA=14, hemB=10)), *HEM))


# ── 한냐: 언월도를 손목으로 돌리다가 어깨 너머로 넘겨 내리벤다. 센 저주는 한 바퀴 더 돌며 날아든다 ──
def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(132, 158), (162, 166), (168, 210), (160, 262), (152, 294), (141, 304), (151, 345), (149, 364), (134, 354), (121, 330), (120, 298), (92, 282), (88, 262), (108, 206)], (146, 172), (126, 262), (138, 340), z=5)
    limb(s, "B", [(230, 146), (262, 213), (282, 228), (306, 224), (314, 216), (336, 218), (338, 240), (312, 248), (284, 250), (268, 244), (250, 226), (236, 190)], (238, 164), (266, 232), (324, 233), z=4.5)
    R = Rod((348, -8), (333, 150), (323, 235), (300, 455), (292, 497), (281, 630))
    pole(s, "B", R, (323, 235), 6, 13, [[(326, 0), (344, 8), (356, 40), (354, 92), (347, 140), (343, 160), (321, 160), (321, 140), (332, 130), (326, 85), (338, 70), (334, 30)], [(284, 452), (307, 452), (309, 500), (299, 520), (293, 560), (277, 600), (256, 621), (264, 590), (276, 560), (280, 520), (278, 492)]], z=4.4, second=(312, 330), behind={"skirt": ((286, 572), (283, 604))})
    s["bones"] += [bone("tassel", "cloth", (342, 156), (352, 250), 8, 4.35, "pole", [(338, 148), (350, 170), (365, 240), (352, 255), (337, 246), (341, 200)]),
                   bone("sleeveA", "cloth", (128, 304), (78, 460), 24, 2, "foreA", [(98, 290), (121, 300), (122, 330), (138, 352), (122, 430), (96, 456), (66, 480), (50, 440), (53, 390), (84, 330)]),
                   bone("sleeveB", "cloth", (270, 246), (270, 450), 20, .4, "armB", [(258, 236), (268, 246), (284, 252), (292, 380), (282, 463), (260, 455), (247, 430), (254, 330)]),
                   bone("hair", "cloth", (165, 84), (70, 210), 30, 2.7, "head", [(160, 60), (180, 100), (186, 150), (160, 160), (132, 160), (120, 200), (76, 272), (44, 180), (38, 116), (70, 76), (110, 76)])]


HAN = ("tassel", "sleeveA", "sleeveB", "hair")
wheel = [key(4, "io", x=-14, squat=24, F=(0, 0, 0), K=(-10, 0, 0), body=10, curl=8, head=4, twist=16, B=(80, .7), T=90, A=(20, .7), sleeveA=14, sleeveB=10, hair=10, tassel=20),
         # 언월도가 한 바퀴 돈다
         key(3, "lin", x=-24, B=(110, .7), T=-90, tassel=60), key(3, "lin", x=-34, squat=6, pelvis=-6, body=-14, curl=-10, head=6, twist=-20, B=(168, .8), T=-150, A=(130, .8), sleeveA=-20, sleeveB=-10, hair=-14, grab=1),
         key(3, "in", arc=("T", .7), hit=True, x=130, squat=70, F=(110, 0, 0), K=(60, 0, 0), pelvis=14, body=34, curl=14, head=-14, twist=20, B=(70, .97), T=-296, tassel=30, sleeveA=40, sleeveB=40, hair=36, face="shout"),
         key(7, "out", x=136, squat=76, body=37, T=-303, tassel=-10, sleeveA=0, sleeveB=0, hair=0),
         key(5, "io", x=40, squat=20, F=(30, 0, 0), K=(20, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(70, .7), T=-240, A=(20, .85), grab=0, tassel=0, sleeveA=10, sleeveB=0, face=""), key(3, "io", x=6, squat=4, F=(0, 0, 0), K=(0, 0, 0), body=2, curl=0, B=(58, .75), T=-188, sleeveA=0), key(0, T=172), rest(2)]
storm = [key(4, "io", x=-20, squat=50, body=22, curl=14, head=8, twist=26, B=(50, .6), T=120, A=(30, .6), sleeveA=16, sleeveB=14, hair=16, tassel=20),
         # 치솟으며 두 바퀴
         key(4, "lin", x=20, squat=-60, F=(20, 70, 0), K=(10, 70, 0), body=-6, curl=-8, head=0, twist=-10, B=(110, .8), T=-90, A=(-60, .9), sleeveA=-40, sleeveB=-20, hair=-30, tassel=80),
         key(4, "lin", x=60, squat=-110, F=(60, 120, 0), K=(50, 120, 0), T=-270, B=(130, .85)),
         key(3, "lin", x=80, squat=-120, F=(80, 130, 0), K=(70, 130, 0), pelvis=-8, body=-18, curl=-14, head=8, twist=-20, B=(172, .85), T=-500, A=(130, .8), grab=1, sleeveA=-50, hair=-40),
         key(3, "in", arc=("T", .8), hit=True, x=220, squat=96, F=(190, 0, 0), K=(150, 0, 0), pelvis=18, body=44, curl=18, head=-16, twist=20, B=(60, .97), T=-664, tassel=30, sleeveA=70, sleeveB=60, hair=60, face="shout"),
         key(2, "out", squat=88, body=40), key(6, "out", squat=100, body=46, T=-668, tassel=-10, sleeveA=0, sleeveB=0, hair=0),
         key(5, "io", x=70, squat=24, F=(60, 0, 0), K=(50, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, B=(70, .7), T=-600, A=(20, .85), grab=0, tassel=0, sleeveA=10, face=""), key(4, "io", x=6, squat=4, F=(0, 0, 0), K=(0, 0, 0), body=2, curl=0, B=(58, .75), T=-548, sleeveA=0), key(0, T=172), rest(2)]
fend = [key(3, "io", x=-6, squat=10, body=6, B=(80, .75), T=120, A=(30, .8), sleeveA=10),
        # 앞에서 바퀴처럼 돌려 막는다
        key(5, "lin", hit=True, x=-16, squat=36, body=4, curl=6, head=6, twist=10, B=(92, .8), T=-120, tassel=80, sleeveB=20, hair=-10), key(5, "lin", T=-360), key(4, "out", squat=44, T=-500, tassel=20, B=(88, .75)),
        key(3, "io", T=-508, tassel=0, sleeveB=0, hair=0, sleeveA=0), key(0, T=212), rest(5)]
seethe = [key(5, "io", squat=36, body=16, curl=16, head=22, B=(40, .7), T=176, A=(40, .5), sleeveA=16, hair=18),
          key(3, "out", hit=True, squat=0, body=-10, curl=-14, head=-18, B=(80, .85), T=178, A=(-110, .9), sleeveA=-40, sleeveB=-20, hair=-50, tassel=-30, face="shout"),
          key(3, "io", hair=20, sleeveA=0), key(3, "io", hair=-40, sleeveA=-30), key(3, "io", hair=0, sleeveA=0, sleeveB=0, tassel=0), rest(5)]
give("hannya", rig, attack=loose(wheel, *HAN), curse="attack", curse_strong=loose(storm, *HAN), guard=loose(fend, *HAN), power=loose(seethe, *HAN), cast="power",
     buff=loose(swell(dict(A=(30, .6), B=(50, .7), T=176, hair=14, sleeveA=12), dict(A=(-70, .9), B=(110, .85), T=178, hair=-40, sleeveA=-30, sleeveB=-20), hair=10, sleeveA=6), *HAN),
     debuff=loose(sink(dict(A=(-20, .8), hair=-16, sleeveA=-14), dict(A=(20, .9), B=(40, .75), T=160, K=(0, 0, 0), F=(0, 0, 0), squat=66, hair=24, sleeveA=16, sleeveB=14), hair=30), *HAN))


# ── 호네온나: 뼈가 어긋난 듯 고개가 먼저 꺾이고, 앙상한 두 손이 뻗어 나와 목을 조른다 ──
def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(40, 98), (76, 110), (78, 160), (64, 188), (90, 185), (130, 187), (160, 199), (189, 225), (180, 230), (167, 218), (170, 236), (158, 248), (150, 224), (152, 246), (140, 240), (133, 213), (100, 208), (84, 218), (78, 345), (60, 330), (52, 300), (36, 382), (26, 380), (26, 320), (10, 344), (4, 290), (14, 250), (2, 200), (10, 160)], (58, 118), (32, 202), (148, 212), z=5)
    limb(s, "B", [(128, 118), (144, 126), (157, 180), (165, 236), (179, 252), (195, 284), (211, 304), (219, 350), (194, 367), (180, 354), (183, 300), (168, 270), (150, 242), (140, 190)], (134, 130), (164, 240), (202, 326), z=4)
    under(s, "robe", ([(40, 100), (99, 100), (99, 182), (46, 182)], 58, 158), ([(46, 180), (99, 180), (99, 262), (54, 262)], 58, 78), ([(52, 258), (90, 258), (90, 312), (60, 312)], 60, 28), ([(99, 190), (164, 190), (164, 262), (99, 262)], 0, 78))
    s["bones"].append(bone("hair", "cloth", (76, 40), (60, 150), 14, 3.2, "head", [(66, 30), (84, 20), (92, 60), (92, 130), (84, 190), (74, 186), (72, 130), (52, 140), (30, 150), (54, 90)]))


strangle = [key(4, "io", x=-14, squat=30, K=(-24, 0, 0), body=6, curl=8, head=34, twist=-10, A=(-10, .5), B=(20, .7), hair=10),
            key(2, "snap", x=-24, squat=40, body=-10, curl=-10, head=-22, twist=-20, A=(-50, .6), B=(60, .6), hair=-20),
            key(2, "io", A=(-60, .55), B=(70, .5), head=-28),
            # 두 손이 목을 향해 튀어 나간다
            key(2, "in", hit=True, x=130, squat=62, F=(180, 0, 0), K=(-10, 0, 50), pelvis=14, body=34, curl=8, head=-20, twist=16, A=(84, .98), B=(92, .98), hair=-60, z=FRONT, face="shout"),
            key(2, "out", x=126, A=(92, .86), B=(100, .88), head=10, hair=-30), key(2, "out", x=134, A=(82, .98), B=(90, .98), head=-24), key(2, "out", A=(92, .86), B=(100, .88), head=8), key(3, "out", A=(84, .95), B=(92, .95), head=-14, hair=-10),
            key(5, "io", x=40, squat=26, F=(56, 14, 0), K=(0, 0, 0), pelvis=4, body=10, curl=4, head=16, twist=0, A=(50, .6), B=(40, .8), hair=0, face=""), rest(4)]
wither = [key(5, "io", x=-8, squat=16, body=8, curl=10, head=26, twist=-10, A=(80, .5), B=(40, .7), hair=8, z=FRONT),
          key(4, "out", hit=True, x=16, squat=30, F=(30, 0, 0), body=10, curl=-4, head=-26, twist=22, B=(98, .97), A=(60, .5), hair=-10),
          # 뼈 손가락을 까딱인다
          key(3, "io", B=(108, .8), head=-6), key(3, "io", B=(94, .97), head=-26), key(3, "io", B=(106, .84), head=-10, hair=0), rest(6)]
give("hone_onna", rig, attack=loose(strangle, "hair"), curse="attack", hex=loose(wither, "hair"), cast="hex",
     buff=loose(swell(dict(A=(60, .5), B=(20, .6), hair=12, z=FRONT), dict(A=(120, .8), B=(120, .9), head=-24, hair=-30, face="shout"), hair=0), "hair"),
     debuff=loose(sink(dict(A=(40, .5), B=(30, .8), head=-30), dict(A=(20, .8), B=(10, .95), head=48, hair=16)), "hair"))


# ── 누라리횬: 느긋하게 뒷짐 지듯 물러났다가 부채를 휙 튕긴다. 저주할 때는 부채로 입을 가리고 비웃는다 ──
def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(70, 178), (112, 174), (116, 230), (102, 264), (86, 290), (101, 296), (121, 314), (126, 330), (118, 336), (102, 335), (80, 313), (66, 332), (62, 390), (44, 404), (20, 372), (-2, 260), (8, 234), (50, 198)], (90, 198), (32, 262), (112, 324), z=5)
    limb(s, "B", [(184, 188), (200, 200), (222, 280), (239, 340), (221, 354), (224, 386), (212, 422), (203, 422), (202, 360), (203, 345), (196, 300), (186, 240)], (188, 206), (208, 288), (214, 386), z=4)
    thing(s, "fan", "T", "A", (114, 322), (166, 340), [(118, 312), (134, 311), (173, 317), (158, 362), (140, 350), (120, 328)], z=4.9, size=1.35)
    under(s, "robe", ([(72, 192), (134, 192), (134, 240), (66, 240)], 6, 206), ([(62, 236), (134, 236), (134, 400), (62, 400)], 6, 82), ([(134, 296), (176, 296), (176, 364), (134, 364)], 4, 76), ([(182, 200), (206, 200), (206, 350), (182, 350)], -72, 120))


flick = [key(5, "io", x=-20, squat=20, F=(0, 0, 0), K=(-10, 0, 0), pelvis=2, body=-8, curl=-6, head=-14, twist=-26, A=(-46, .75), T=-30, B=(-30, .9), z=FRONT),
         key(3, "io", x=-28, squat=26, body=-12, head=-20, twist=-32, A=(-60, .8), T=-50),
         key(2, "out", hit=True, x=70, squat=50, F=(60, 0, 0), K=(20, 0, 0), pelvis=8, body=24, curl=6, head=12, twist=28, A=(98, .97), T=116, B=(-50, .9), face="shout"),
         key(7, "out", x=76, squat=54, body=27, head=22, A=(104, .95), T=124),
         key(4, "io", x=26, squat=18, F=(20, 0, 0), K=(10, 0, 0), pelvis=2, body=8, curl=2, head=4, twist=0, A=(60, .6), T=90, B=(0, .9), face=""), rest(5)]
smirk = [key(5, "io", x=-6, squat=10, body=-4, curl=-4, head=-10, A=(120, .6), T=170, B=(-20, .9), twist=-10, z=FRONT),
         key(3, "io", head=2, body=2, A=(122, .64), T=176, squat=16),
         # 부채를 내리며 가리킨다
         key(3, "out", hit=True, x=20, squat=30, F=(20, 0, 0), body=12, curl=0, head=-6, twist=22, A=(84, .97), T=86),
         key(8, "io", squat=34, head=-12, T=82), rest(6)]
give("nureriyon", rig, attack=flick, curse="attack", hex=smirk, cast="hex",
     buff=swell(dict(A=(110, .55), T=160, z=FRONT, squat=26, head=20), dict(A=(130, .85), T=140, B=(-40, .9), head=-16)),
     debuff=sink(dict(A=(-10, .8), T=30, head=-24), dict(A=(20, .9), T=20, K=(0, 0, 0), F=(0, 0, 0), squat=60, head=44)))


# ── 코로폿쿠루: 세워 둔 머위 잎을 움켜쥐고 온몸으로 휘두른다. 잎이 커서 몸이 딸려 간다 ──
def rig(s):
    limb(s, "A", [(142, 338), (160, 350), (162, 380), (146, 410), (134, 424), (150, 430), (167, 450), (158, 465), (136, 465), (122, 456), (104, 461), (81, 410), (83, 380), (110, 350)], (146, 356), (98, 400), (150, 448), z=5)
    limb(s, "B", [(254, 346), (276, 360), (295, 395), (289, 456), (274, 465), (255, 463), (251, 440), (262, 428), (256, 400), (246, 370)], (256, 362), (284, 408), (262, 450), z=4)
    drop(s, "leaf")
    s["bones"] += [bone("leaf", "skirt", (200, -3), (200, -2), 40, -3, "body", Rod((96, 270), (80, 360), (55, 470), (30, 570)).strip(0, 330, 16), [(20, 264), (0, 190), (0, 90), (20, 20), (90, 0), (262, 0), (350, 30), (387, 130), (387, 190), (352, 256), (330, 260), (298, 291), (240, 284), (240, 262), (206, 242), (170, 252), (150, 268), (150, 300), (100, 280), (72, 262)], leg="K", clone=[weave([(140, 230), (256, 230), (256, 294), (140, 300)], 0, -80)]),
                   dict(name="blade", key="T", role="tool", hand="A", copy="leaf", a=(62, 440), b=(100, 262), r=1, z=5.2, hidden=True, rest=168, second=.3, up="foreA")]


HELD = {"leaf": True, "blade": False}
BACK = {"blade": -3}  # 잎이 얼굴을 가리지 않게 몸 뒤로 든다
REACH = dict(A=(-46, .84), body=-8, twist=-20)  # 잎자루로 손을 뻗는다
swat = [key(3, "io", **REACH),
        key(4, "io", hide=HELD, z=BACK, x=-16, squat=26, K=(-20, 0, 0), body=4, curl=4, twist=-26, A=(-20, .7), T=170, grab=1, B=(30, .7)),
        key(4, "out", x=-26, squat=-6, K=(-20, 0, 20), pelvis=-6, body=-16, curl=-10, twist=-20, A=(150, .8), T=214, face="shout"),
        key(3, "in", hit=True, x=70, squat=40, F=(90, 0, 0), K=(-10, 0, 40), pelvis=14, body=32, curl=12, head=-8, twist=20, A=(94, .95), T=102, z={}),
        # 잎의 무게에 끌려간다
        key(4, "out", x=104, squat=50, F=(120, 0, 0), K=(30, 0, 40), body=40, A=(80, .97), T=94), key(3, "io", T=97),
        key(5, "io", x=20, squat=10, F=(20, 10, 0), K=(0, 0, 0), pelvis=0, body=4, curl=2, head=0, twist=-14, z=BACK, A=(-20, .7), T=170, grab=0, face=""), key(2, "io", hide={}, z={}, x=0, A=(-46, .84), squat=0, F=(0, 0, 0)), rest(4)]
glide = [key(3, "io", **REACH), key(3, "io", hide=HELD, z=BACK, x=-10, squat=50, body=16, curl=10, A=(20, .6), T=176, B=(30, .6), grab=1),
         # 잎을 우산처럼 받쳐 떠오른다
         key(4, "out", x=50, squat=-130, F=(60, 150, 20), K=(30, 140, 30), body=-8, curl=-6, A=(168, .9), T=182, face="shout"),
         key(5, "io", x=110, squat=-140, F=(120, 140, -10), K=(80, 150, 10), body=-14, T=206),
         key(3, "in", hit=True, x=190, squat=56, F=(230, 0, 0), K=(120, 0, 30), pelvis=16, body=44, curl=16, head=-12, z={}, A=(84, .97), T=100),
         key(2, "out", squat=48, body=40, T=104), key(5, "out", squat=58, body=46, T=95),
         key(5, "io", x=50, squat=10, F=(50, 20, 0), K=(20, 0, 0), pelvis=0, body=4, curl=2, head=0, twist=-14, z=BACK, A=(-20, .7), T=170, grab=0, face=""), key(2, "io", hide={}, z={}, x=0, A=(-46, .84), squat=0, F=(0, 0, 0), K=(0, 0, 0)), rest(4)]
give("koropokkuru", rig, attack=swat, slash="attack", slash_strong=glide, cast=[key(4, "io", squat=20, body=10, curl=8, head=6, A=(20, .7), B=(20, .7)), key(4, "out", hit=True, squat=-30, F=(6, 30, 0), K=(0, 20, 0), body=-8, A=(-150, .95), B=(150, .95), face="shout"), key(3, "in", squat=14, F=(0, 0, 0), K=(0, 0, 0), A=(-120, .8), B=(120, .8)), key(5, "io", squat=4), rest(5)],
     buff=swell(dict(squat=26, A=(20, .7), B=(20, .7)), dict(squat=-24, F=(4, 26, 0), K=(0, 0, 14), A=(-130, .95), B=(140, .95), face="shout"), squat=0, F=(0, 0, 0), K=(0, 0, 0)),
     debuff=sink(dict(squat=6, A=(-40, .9), B=(40, .9)), dict(squat=36, K=(-20, 0, 14), A=(10, .95), B=(6, .95), head=26)))


# ── 갓파: 스모꾼. 두 주먹을 땅에 대고 웅크렸다가 튀어 나가 손바닥으로 밀친다. 센 공격은 개구리처럼 뛰어 덮친다 ──
def rig(s):
    by(s)["thighB"].update(b=(236, 365), cut=[[(200, 300), (222, 280), (262, 276), (286, 320), (266, 366), (272, 420), (284, 480), (230, 484), (224, 440), (198, 396), (190, 350)]])
    by(s)["shinB"].update(a=(236, 365))
    by(s)["armB"]["cut"] = [[(262, 160), (292, 178), (330, 215), (350, 220), (356, 290), (300, 290), (300, 240), (262, 215), (250, 190)]]


sumo = [key(5, "io", x=-20, squat=110, F=(20, 0, 0), K=(-40, 0, 20), pelvis=14, body=34, curl=14, head=-14, A=(4, .84), B=(10, .82)),
        key(2, "io", x=-28, squat=118, body=38),
        # 땅을 박차고 한 손씩 밀친다
        key(3, "in", hit=True, x=130, squat=66, F=(170, 0, 0), K=(10, 0, 46), pelvis=12, body=30, curl=6, head=-16, twist=-30, A=(-20, .6), B=(92, .99)),
        key(3, "out", x=136, squat=72, body=24, twist=0, B=(80, .55), A=(40, .5)),
        key(3, "in", x=180, squat=74, F=(200, 0, 0), K=(50, 0, 46), body=36, twist=-34, A=(-50, .8), B=(86, .99)),
        key(4, "out", x=184, squat=80, body=38),
        key(5, "io", x=50, squat=34, F=(60, 20, 0), K=(0, 0, 0), pelvis=4, body=12, curl=4, head=0, twist=0, A=(0, .8), B=(10, .85), z={}), rest(4)]
shiko = [key(4, "io", x=-20, squat=30, F=(10, 0, 0), K=(-20, 0, 0), pelvis=-6, body=-14, curl=-6, twist=-10, A=(-10, .8), B=(20, .8)),
         # 다리를 번쩍 들어 구른다
         key(4, "out", x=-40, squat=10, F=(80, 150, -30), pelvis=-14, body=-26, curl=-10, head=10, A=(-20, .7), B=(40, .7)),
         key(3, "in", x=-10, squat=120, F=(60, 0, 0), K=(-50, 0, 10), pelvis=10, body=30, curl=16, head=-10, A=(-20, .8), B=(16, .8)),
         # 개구리처럼 뛰어오른다
         key(4, "out", x=120, squat=-110, F=(150, 130, 30), K=(80, 110, 50), pelvis=4, body=10, curl=-14, head=-4, A=(170, .9), B=(160, .9), z={"armA": 4.6}, face="shout"),
         key(3, "in", hit=True, x=230, squat=126, F=(260, 0, 0), K=(140, 0, 40), pelvis=20, body=54, curl=20, head=-24, A=(56, .97), B=(60, .97)),
         key(2, "out", squat=112, body=48), key(5, "out", squat=124, body=54),
         key(5, "io", x=70, squat=36, F=(80, 20, 0), K=(20, 0, 0), pelvis=4, body=12, curl=4, head=0, A=(0, .8), B=(10, .85), z={}, face=""), rest(4)]
# 머리의 물을 출렁이며 손짓해 물속으로 부른다
lure = [key(4, "io", squat=50, body=20, curl=14, head=14, twist=-14, A=(20, .6), B=(20, .7)),
        key(4, "out", hit=True, x=20, squat=30, F=(30, 0, 0), body=8, curl=-6, head=-12, twist=-22, B=(98, .97), A=(-30, .8)),
        key(4, "io", B=(120, .5), head=10, body=2, curl=6), key(4, "io", B=(94, .98), head=-14, body=12, curl=-6), rest(6)]
give("kappa", rig, attack=sumo, blunt="attack", blunt_strong=shiko, hex=lure, cast="hex",
     buff=swell(dict(squat=90, F=(30, 0, 0), K=(-30, 0, 0), A=(-10, .8), B=(20, .8)), dict(squat=60, F=(30, 0, 0), K=(-30, 0, 0), A=(-60, .95), B=(100, .95)), squat=66),
     debuff=sink(dict(A=(-30, .8), B=(40, .8)), dict(A=(130, .6), B=(20, .95), z={"armA": 4.6})))


# ── 우시오니: 바위 주먹을 짚은 채 뒷다리로 일어서 온 무게로 내리찍는다. 저주할 때는 뿔을 낮추고 발톱을 떤다 ──
def rig(s):
    B = by(s)
    out = lambda p: [[(-9, -9), (900, -9), (900, 900), (-9, 900), (-9, -9), *p, p[0]]]
    A = [(104, 268), (130, 258), (164, 282), (174, 318), (152, 345), (152, 380), (168, 425), (196, 444), (202, 476), (191, 522), (155, 540), (106, 524), (95, 480), (93, 420), (98, 400), (88, 360), (98, 300)]
    C = [(300, 326), (336, 312), (364, 340), (358, 382), (366, 420), (390, 440), (393, 520), (377, 592), (342, 637), (284, 637), (259, 590), (260, 554), (298, 530), (317, 470), (308, 420), (300, 380)]
    B["arm1"].update(a=(138, 300), b=(124, 376), r=18, cut=[A], keep=out(A), z=4)
    B["fore2"].update(a=(124, 376), b=(150, 484), r=18, keep=out(A), z=4.1)
    B["arm3"].update(a=(332, 336), b=(342, 440), r=18, cut=[C], keep=out(C), z=4.2)
    B["fore4"].update(a=(342, 440), b=(318, 580), r=18, keep=out(C), z=4.3)
    free(s, "tail", "limb", "thigh")
    under(s, "hide", ([(102, 306), (150, 290), (176, 330), (176, 440), (140, 446), (102, 420)], 108, 0))


rock = [key(5, "io", x=-16, squat=40, F=(0, 0, 0), K=(0, 0, 0), B=(0, 0, 0), body=18, curl=10, head=14, twist=-12, A=(-20, .8), tail=20, limb=14),
        # 앞발을 들고 일어선다
        key(5, "out", x=-40, squat=-60, B=(-10, 150, 30), pelvis=-14, body=-26, curl=-10, head=-20, twist=-10, A=(206, .98), tail=-40, limb=-40),
        key(2, "io", x=-46, squat=-66, body=-27),
        key(3, "in", hit=True, x=90, squat=70, F=(60, 0, 0), K=(40, 0, 10), B=(110, 0, 0), pelvis=2, body=34, curl=8, head=16, twist=20, A=(30, .98), tail=40, limb=30),
        key(2, "out", squat=60, body=30, head=8), key(6, "out", squat=74, body=36, head=14, tail=0),
        key(5, "io", x=30, squat=20, F=(10, 20, 0), K=(0, 0, 0), B=(20, 20, 0), pelvis=2, body=10, curl=4, head=0, twist=0, A=(0, .9), tail=0, limb=0), rest(4)]
gorehorn = [key(5, "io", x=-20, squat=60, body=26, curl=14, head=30, A=(-16, .85), tail=-20, limb=20),
            key(4, "out", hit=True, x=20, squat=20, body=-6, curl=-14, head=-24, A=(-30, .97), tail=40, limb=-40),
            key(3, "io", head=-6, limb=-16, tail=20), key(3, "io", head=-26, limb=-44, tail=44), key(3, "io", head=-10, limb=-20), rest(6)]
drumfist = [key(4, "io", squat=10, body=-8, curl=-6, head=-6, A=(120, .6), tail=-20, limb=-10),
            key(3, "in", hit=True, squat=50, body=22, curl=6, head=8, A=(6, 1), tail=30, limb=20),
            key(4, "out", squat=0, B=(0, 90, 20), body=-12, curl=-10, head=-18, twist=-14, tail=-30, limb=-30),
            key(3, "in", squat=54, B=(0, 0, 0), body=24, head=6, twist=0, tail=30, limb=20), key(3, "out", squat=40, body=16, head=-20), rest(6)]
give("ushi_oni", rig, attack=rock, blunt="attack", hex=gorehorn, cast="hex", power=drumfist,
     buff=[key(4, "io", squat=50, body=20, curl=14, head=16, A=(-20, .8), tail=16, limb=20, puff=.97), key(4, "out", squat=-40, B=(0, 110, 30), pelvis=-10, body=-20, curl=-14, head=-22, A=(-60, .97), tail=-50, limb=-40, puff=1.06),
           key(5, "io", squat=-30, tail=-30, limb=-20), key(3, "in", squat=30, B=(0, 0, 0), pelvis=0, body=10, curl=4, head=0, A=(0, .95), puff=1, tail=10, limb=10), rest(4)],
     debuff=[key(3, "out", x=-20, squat=10, body=-10, head=-14, A=(-40, .9), tail=-30, limb=-20), key(6, "io", x=-6, squat=90, body=26, curl=20, head=36, A=(-24, .7), tail=50, limb=44), key(6, "io", squat=96, head=40), key(5, "io", squat=30, body=10, curl=6, head=10, A=(0, .9), tail=10, limb=8), rest(5)])


# ── 가샤도쿠로: 뼈를 달그락거리며 두 손을 높이 쳐들어 손뼉 치듯 덮친다. 막을 때는 두 팔을 갈비 앞에서 엇건다 ──
def rig(s):
    drop(s, "skirt")
    leg(s, "A", (124, 376), (72, 512), (48, 625), (46, 650), 16, -1.2)
    leg(s, "B", (216, 376), (278, 468), (218, 552), (250, 585), 16, -1)
    B = by(s)
    B["thighA"]["cut"] = [[(86, 372), (126, 364), (134, 384), (114, 396), (114, 455), (98, 500), (60, 512), (52, 500), (76, 430), (80, 400)]]
    B["thighB"]["cut"] = [[(204, 366), (230, 368), (246, 400), (298, 450), (298, 478), (256, 486), (250, 460), (226, 440), (212, 415), (198, 385)]]


claps = [key(5, "io", x=-20, squat=60, K=(-30, 0, 0), F=(0, 0, 0), pelvis=6, body=16, curl=16, head=20, A=(-130, .5), B=(100, .5)),
         key(5, "out", x=-34, squat=-20, K=(-30, 0, 30), pelvis=-6, body=-20, curl=-18, head=-14, A=(-172, .97), B=(150, .97), face="shout"),
         key(2, "io", x=-38, body=-23, head=-6),
         key(3, "in", hit=True, x=110, squat=100, F=(150, 0, 0), K=(-20, 0, 46), pelvis=20, body=46, curl=24, head=0, A=(-306, .99), B=(52, .97), z={"armA": 2.5, "armB": 5}),
         # 뼈가 덜컥거린다
         key(2, "out", squat=88, body=41, head=16, A=(-302, .92), B=(56, .9)), key(2, "io", squat=100, body=46, head=-2, A=(-306, .99), B=(52, .97)), key(4, "out", squat=96, head=10),
         key(4, "io", x=30, squat=30, F=(40, 20, 0), K=(0, 0, 0), pelvis=4, body=10, curl=6, head=0, A=(-240, .7), B=(80, .7), face=""), key(4, "io", x=0, squat=8, F=(0, 0, 0), body=0, curl=0, A=(-160, .56), B=(108, .5), z={}), rest(3)]
ribs = [key(3, "io", squat=10, body=-6, curl=-6, A=(-150, .7), B=(110, .7), head=-10),
        key(5, "io", hit=True, x=-16, squat=60, K=(-40, 0, 0), F=(20, 0, 0), body=14, curl=16, head=20, A=(-262, .5), B=(-94, .42), bow=(1, 1), z=FRONT),
        key(2, "io", squat=54, head=8), key(2, "io", squat=62, head=22), key(2, "io", squat=56, head=10), key(4, "io", squat=60, head=18),
        key(4, "io", x=0, squat=10, K=(0, 0, 0), F=(0, 0, 0), body=0, curl=0, head=0, A=(-160, .56), B=(108, .5), z={}), rest(3)]
rattle = [key(5, "io", squat=40, body=16, curl=16, head=26, A=(-110, .45), B=(80, .42)),
          key(4, "out", hit=True, squat=0, body=-10, curl=-14, head=-22, A=(-160, .9), B=(130, .9), face="shout"),
          key(2, "io", head=-4), key(2, "io", head=-24), key(2, "io", head=-6), key(3, "io", head=-20), rest(6)]
give("gashadokuro", rig, attack=claps, blunt="attack", guard=ribs, cast=rattle,
     buff=swell(dict(A=(-120, .42), B=(90, .42)), dict(A=(-150, .95), B=(124, .95), face="shout")),
     debuff=sink(dict(A=(-120, .8), B=(90, .8)), dict(A=(-40, .8), B=(30, .8), face="")))


# ── 잇탄모멘: 허공에서 몸을 배배 꼬았다가 채찍처럼 휘갈긴다. 저주는 두 자락을 벌려 휘감는다 ──
def rig(s):
    free(s, "cloth")
    B = by(s)
    B["arm1"].update(a=(150, 112), r=20)
    B["cloth5"].update(z=-2.2)


float_ = dict(F=(0, 0, 0), K=(0, 0, 0))
flog = [key(5, "io", x=-30, squat=-20, pelvis=10, body=-14, curl=-14, head=10, twist=-26, A=(-70, .8), B=(40, .6), cloth=26, cloth6=20),
        key(3, "io", x=-44, squat=-30, pelvis=16, body=-24, twist=-30, A=(-120, .9), cloth=34),
        # 몸 전체가 채찍이 된다
        key(3, "in", hit=True, x=140, squat=10, pelvis=-14, body=40, curl=20, head=10, twist=50, A=(-280, .99), B=(80, .95), cloth=-44, cloth6=-20, z={"arm1": 5, "armA": 5}),
        key(3, "out", x=160, squat=16, body=46, A=(-300, .97), cloth=-20), key(4, "io", x=150, pelvis=-6, body=36, A=(-310, .9), cloth=24, cloth6=10),
        key(5, "io", x=50, squat=-16, pelvis=4, body=6, curl=0, head=0, twist=0, A=(-350, .8), B=(50, .8), cloth=-14, cloth6=0), key(0, A=(10, .8)), key(4, "io", x=8, squat=0, A=(-30, .85), z={}, cloth=6), rest(3)]
shroud = [key(5, "io", x=-10, squat=-30, pelvis=6, body=-10, curl=-10, head=-10, A=(-100, .95), B=(110, .95), cloth=30, cloth6=14),
          key(4, "out", hit=True, x=30, squat=0, pelvis=-4, body=18, curl=16, head=16, A=(40, .6), B=(20, .5), cloth=-34, cloth6=-16, twist=20, z={"arm1": 5, "armA": 5}),
          key(4, "io", body=10, twist=-20, cloth=20), key(4, "io", body=14, twist=16, cloth=-20), key(4, "io", x=8, body=2, curl=0, head=0, twist=0, cloth=8, cloth6=0), rest(4)]
give("ittan_momen", rig, attack=loose(flog, "cloth6"), slash="attack", hex=loose(shroud, "cloth6"), cast="hex",
     buff=loose([key(4, "io", squat=10, body=10, curl=16, head=16, A=(10, .6), B=(20, .5), cloth=-20, twist=-30, puff=.95), key(4, "out", squat=-50, body=-8, curl=-12, head=-10, A=(-110, .97), B=(120, .97), cloth=36, twist=20, puff=1.05), key(4, "io", cloth=-10), key(4, "io", cloth=26, squat=-40), key(3, "io", squat=-6, body=0, curl=0, head=0, twist=0, cloth=6, puff=1), rest(4)], "cloth6"),
     debuff=loose([key(3, "out", x=-20, squat=-10, body=-14, head=-14, cloth=20, A=(-60, .8), B=(60, .8)), key(6, "io", x=-6, squat=46, body=26, curl=26, head=40, cloth=-16, A=(16, .9), B=(10, .8), puff=.95), key(6, "io", squat=52, cloth=8), key(4, "io", squat=16, body=8, curl=4, head=8, cloth=0, puff=1), rest(5)], "cloth6"))


# ── 여우불: 불길을 오므려 삼켰다가 혀처럼 뱉으며 덮친다. 저주할 때는 고개를 갸웃거리며 일렁인다 ──
def rig(s):
    free(s, "cloth")


gulpfire = [key(5, "io", x=-20, squat=40, pelvis=8, body=-10, curl=-12, head=16, puff=.88, cloth=-26),
            key(3, "io", x=-60, squat=70, pelvis=14, body=-26, curl=-16, head=16, puff=.8, cloth=-40),
            key(3, "in", hit=True, x=190, squat=-20, pelvis=16, body=62, curl=20, head=24, puff=1.24, cloth=50),
            key(3, "io", x=200, body=54, head=44, cloth=24), key(3, "io", body=64, head=22, cloth=50), key(3, "io", x=180, body=54, head=40, cloth=20),
            key(5, "io", x=30, squat=-16, pelvis=2, body=6, curl=0, head=0, puff=1, cloth=-12), rest(4)]
flicker = [key(5, "io", x=-10, squat=20, body=-10, curl=-6, head=-22, puff=.96, cloth=-24, twist=-20),
           key(4, "out", hit=True, x=24, squat=-20, body=12, curl=8, head=24, puff=1.08, cloth=30, twist=20),
           key(4, "io", body=-4, head=-18, cloth=-20, twist=-14), key(4, "io", body=8, head=16, cloth=24, twist=12), rest(5)]
give("foxfire", rig, attack=gulpfire, fire="attack", hex=flicker, cast="hex",
     buff=[key(4, "io", squat=36, body=4, curl=8, head=12, puff=.86, cloth=-28), key(4, "out", squat=-40, body=-4, curl=-6, head=-12, puff=1.26, cloth=44), key(3, "io", puff=1.14, cloth=20), key(3, "io", puff=1.24, cloth=42), key(3, "io", squat=-6, body=0, curl=0, head=0, puff=1, cloth=4), rest(4)],
     debuff=[key(3, "out", x=-16, body=-12, head=-18, puff=.94, cloth=18), key(6, "io", x=0, squat=60, body=14, curl=16, head=34, puff=.78, cloth=-40), key(3, "io", puff=.82, cloth=-26), key(3, "io", puff=.76, cloth=-42), key(4, "io", squat=20, body=4, curl=2, head=8, puff=.94, cloth=-8), rest(5)])


# ── 용사: 똬리는 구슬을 쥔 채 두고 목을 S 자로 당겼다가 이마로 들이받는다 ──
def rig(s):
    s["bones"] = [bone("low", "spine", (238, 372), (280, 262), 44, .9, "body", [(196, 352), (222, 340), (236, 300), (234, 270), (250, 212), (288, 230), (304, 262), (306, 310), (292, 352), (262, 388), (214, 392)]),
                  bone("mid", "spine", (276, 280), (182, 190), 40, 1, "low", [(150, 178), (170, 164), (218, 178), (262, 203), (292, 240), (304, 276), (290, 304), (238, 292), (234, 268), (204, 256), (180, 250), (158, 232)]),
                  bone("head0", "head", (186, 186), (290, 150), 50, 1.2, "mid", [(70, 100), (100, 45), (136, 0), (252, 0), (292, 60), (322, 150), (292, 202), (256, 187), (216, 179), (186, 186), (190, 215), (170, 246), (160, 262), (140, 230), (108, 216), (106, 165)]),
                  bone("claw", "limb", (288, 322), (338, 250), 16, 1.1, "low", [(286, 300), (312, 300), (322, 235), (350, 222), (376, 240), (372, 280), (352, 300), (334, 300), (326, 330), (326, 372), (264, 398), (270, 380), (300, 362), (296, 340)]),
                  bone("tail", "tail", (300, 545), (345, 600), 14, -1, "root", [(300, 526), (330, 540), (352, 562), (366, 630), (350, 640), (264, 640), (300, 620), (318, 590), (310, 556), (286, 552)]),
                  bone("paw", "limb", (378, 420), (405, 500), 14, .5, "root", [(384, 420), (396, 356), (412, 400), (442, 420), (442, 480), (420, 490), (412, 520), (380, 512), (378, 470)])]
    behind(s)


DRA = ("low", "mid", "claw", "paw")
ram = [key(4, "io", x=-10, squat=6, body=-5, low=-10, mid=-12, head=16, claw=-20, tail=20, paw=-10),
       key(4, "io", x=-24, squat=14, body=-10, low=-16, mid=-22, head=30, claw=-44, tail=36, paw=-16),
       key(3, "in", hit=True, x=140, squat=6, body=14, curl=4, low=18, mid=40, head=-40, claw=40, tail=-40, paw=16),
       key(3, "io", x=146, low=12, mid=30, head=-26, tail=-10), key(4, "io", x=140, low=17, mid=38, head=-38, claw=20, tail=20),
       key(5, "io", x=30, squat=2, body=2, curl=0, low=2, mid=4, head=0, claw=0, tail=0, paw=0), rest(4)]
orb = [key(5, "io", squat=14, body=-4, low=-10, mid=34, head=-10, claw=-30, tail=-20),
       key(4, "out", hit=True, x=16, squat=-4, body=4, low=10, mid=-30, head=18, claw=46, tail=30, puff=1.04), key(4, "io", mid=8, low=2, head=-8, claw=0, tail=-10), key(4, "io", mid=-14, low=7, head=6, claw=26, tail=20), rest(6)]
give("dragon_serpent", rig, attack=loose(ram, *DRA), blunt="attack", hex=loose(orb, *DRA), cast="hex",
     buff=loose([key(4, "io", squat=16, low=6, mid=16, head=6, claw=-20, tail=20, puff=.95), key(4, "out", squat=-10, body=-4, low=-10, mid=-18, head=16, claw=40, tail=-40, puff=1.06), key(3, "io", head=4, mid=-12), key(3, "io", head=18, mid=-20, tail=-20), key(3, "io", squat=0, body=0, low=0, head=0, puff=1, tail=0), rest(4)], *DRA),
     debuff=loose([key(3, "out", x=-16, body=-6, low=-8, mid=-10, head=-10, claw=30), key(6, "io", x=0, squat=20, body=8, low=14, mid=40, head=26, claw=-50, tail=30, paw=20, puff=.95), key(6, "io", mid=44, head=30), key(4, "io", squat=6, body=2, low=3, mid=8, head=6, puff=1), rest(5)], *DRA))


# ── 텐구: 날개를 쳐 솟았다가 발톱으로 내리꽂고, 석장으로 한 번 더 후린다. 저주는 부채로 부채질한 바람이다 ──
def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(158, 196), (178, 188), (184, 240), (170, 300), (150, 302), (142, 282), (108, 298), (92, 308), (70, 302), (64, 284), (78, 272), (104, 272), (130, 258), (145, 238)], (174, 208), (152, 262), (84, 288), z=5)
    limb(s, "B", [(284, 178), (312, 182), (346, 230), (356, 270), (340, 284), (338, 350), (318, 357), (300, 342), (306, 320), (314, 282), (296, 292), (288, 250)], (298, 198), (326, 262), (322, 334), z=4)
    R = Rod((46, 104), (52, 145), (60, 180), (67, 215), (76, 255), (84, 290), (94, 332), (104, 385), (116, 440), (132, 502), (148, 565), (155, 596))
    pole(s, "A", R, (84, 289), 8, 18, [[(28, 96), (60, 96), (68, 160), (40, 160)], [(42, 155), (72, 155), (78, 195), (70, 216), (45, 212), (40, 180)], [(82, 328), (114, 328), (117, 372), (88, 372)]], z=4.9, second=(116, 440), behind={"footA": ((146, 556), (155, 596))})
    thing(s, "fan", "U", "B", (320, 334), (268, 352), oval(268, 353, 40, 39), [(230, 356), (300, 338), (300, 348), (236, 366)], [(330, 330), (362, 322), (366, 392), (346, 392), (344, 340)], z=3.9)
    by(s)["wingA"]["clone"] = [weave(R.strip(-10, 130, 26), 52, 6), weave(R.strip(130, 205, 22), -34, -6)]  # 지팡이에 가렸던 깃털
    under(s, "coat", (oval(268, 353, 42, 42), -66, 0))


talon = [key(4, "io", x=-20, squat=50, F=(0, 0, 0), K=(-10, 0, 0), pelvis=4, body=16, curl=8, head=0, wing=-40, A=(-40, .8), T=190, B=(10, .7), U=-80, plume=20),
         key(4, "out", x=40, squat=-90, F=(60, 110, 0), K=(20, 110, 20), pelvis=-6, body=-8, curl=-6, head=8, wing=26, A=(-110, .9), T=220, B=(-20, .8), plume=-20),
         key(1, "lin", x=60, squat=-94, wing=30),
         # 발톱부터 내리꽂는다
         key(3, "in", hit=True, x=150, squat=-50, F=(330, 170, -60), K=(130, 110, 30), pelvis=-26, body=-24, curl=-4, head=22, wing=-20, plume=-40, face="shout"),
         key(2, "out", x=162, squat=-40, F=(330, 150, -50), wing=-34),
         key(3, "in", arc=("T", .5), x=200, squat=60, F=(260, 0, 0), K=(120, 0, 40), pelvis=10, body=34, curl=12, head=-10, twist=24, A=(-284, .95), T=62, wing=34, plume=20),
         key(5, "out", x=206, squat=68, T=54, wing=20), key(0, A=(76, .95)),
         key(5, "io", x=60, squat=-10, F=(70, 40, 0), K=(40, 40, 0), pelvis=0, body=4, curl=0, head=0, twist=0, A=(-10, .7), T=170, wing=-20, B=(10, .85), plume=0, face=""), rest(4)]
gale = [key(4, "io", x=-10, squat=30, K=(-20, 0, 0), body=8, curl=8, twist=-26, B=(-30, .6), U=-120, wing=-30, A=(-40, .8), T=188, plume=10),
        key(4, "out", hit=True, x=20, squat=20, F=(40, 0, 0), K=(-20, 0, 10), body=-6, curl=-6, head=-6, twist=30, B=(96, .97), U=60, wing=30, plume=-20, face="shout"),
        key(3, "io", B=(40, .8), U=-30, wing=0), key(3, "out", B=(100, .97), U=70, wing=30), key(4, "io", U=60, wing=20), rest(5)]
TEN = ("plume",)
give("tengu", rig, attack=loose(talon, *TEN), claw_attack="attack", hex=loose(gale, *TEN), cast="hex",
     buff=loose(swell(dict(wing=-36, A=(-20, .7), T=176, B=(20, .5), U=-60), dict(squat=-40, F=(4, 40, 10), K=(0, 40, 20), wing=36, A=(-150, .9), T=184, B=(110, .9), U=100), squat=-20, F=(0, 20, 0), K=(0, 20, 0), wing=0), *TEN),
     debuff=loose(sink(dict(wing=20, A=(-30, .8), T=180, B=(40, .7)), dict(wing=-50, A=(20, .8), T=172, B=(20, .9), U=-40)), *TEN))


# ── 조로구모: 등에서 뻗은 거미 다리가 먼저 솟고, 몸이 뒤따라 덮치며 다리 끝으로 찍는다 ──
def rig(s):
    drop(s, "skirt")
    limb(s, "A", [(134, 130), (156, 134), (162, 180), (142, 214), (124, 236), (106, 226), (108, 185), (112, 166), (90, 142), (88, 122), (110, 118), (124, 142), (130, 152)], (148, 146), (126, 212), (104, 140), z=4)
    limb(s, "B", [(222, 134), (240, 132), (250, 160), (262, 168), (274, 136), (290, 124), (304, 138), (296, 160), (284, 172), (278, 222), (262, 232), (240, 210), (222, 180)], (230, 146), (258, 212), (290, 142), z=4)
    U, W = "root", "wing"
    s["bones"] += [
        bone("l1", W, (140, 125), (30, 12), 6, -2, U, [(140, 135), (128, 80), (100, 40), (50, 2), (8, 0), (8, 30), (36, 136), (44, 136), (44, 40), (90, 78), (112, 124), (130, 142)]),
        bone("r1", W, (240, 128), (335, 28), 6, -2, U, [(236, 140), (246, 90), (300, 40), (338, 22), (358, 60), (380, 80), (372, 130), (340, 190), (318, 188), (340, 160), (352, 100), (330, 60), (300, 80), (276, 110), (262, 138)]),
        bone("l3", W, (105, 225), (10, 350), 6, -3.5, U, [(106, 210), (52, 224), (30, 260), (20, 330), (6, 350), (54, 416), (60, 400), (30, 350), (44, 290), (54, 250), (106, 236)]),
        bone("r3", W, (280, 225), (320, 250), 6, -3.5, U, [(276, 222), (312, 224), (326, 250), (322, 300), (308, 300), (304, 260), (276, 240)]),
        bone("l2", W, (112, 195), (12, 235), 6, -2.5, U, [(112, 180), (72, 142), (52, 142), (34, 200), (0, 236), (10, 270), (70, 345), (84, 358), (76, 330), (32, 262), (30, 236), (54, 200), (68, 176), (106, 208)]),
        bone("r2", W, (276, 190), (362, 236), 6, -2.5, U, [(272, 180), (300, 160), (326, 160), (336, 200), (368, 232), (364, 280), (344, 340), (322, 366), (330, 330), (346, 280), (344, 240), (318, 214), (306, 188), (278, 200)]),
        bone("sleeveA", "cloth", (126, 212), (125, 400), 8, 3.9, "armA", [(108, 180), (150, 196), (146, 250), (142, 330), (136, 396), (122, 412), (108, 350), (104, 270)]),
        bone("sleeveB", "cloth", (258, 212), (262, 390), 8, 3.9, "armB", [(238, 200), (282, 176), (284, 230), (276, 330), (268, 408), (250, 400), (242, 330), (240, 260)]),
        bone("gown", "skirt", (196, 236), (196, 500), 50, -1, "body", [(144, 226), (240, 226), (246, 300), (242, 400), (246, 470), (230, 520), (196, 482), (150, 500), (118, 505), (110, 470), (146, 380), (142, 300)]),
        bone("pile", "skirt", (190, 470), (190, 474), 60, -3, U, [(168, 478), (204, 478), (214, 524), (240, 530), (270, 540), (300, 640), (84, 640), (84, 540), (130, 540), (160, 530)])]
    B = by(s)
    # 옷자락 뒤에 숨은 다리 뿌리: 보이는 마디를 안쪽으로 옮겨 잇는다
    for n, q, d in (("l1", [(100, 90), (130, 84), (142, 130), (120, 140)], (16, 26)), ("r1", [(246, 90), (280, 90), (262, 138), (238, 138)], (-14, 24)), ("l2", [(66, 140), (112, 178), (112, 204), (66, 180)], (40, 28)), ("r2", [(278, 160), (326, 160), (318, 206), (278, 200)], (-40, 18)),
                    ("l3", [(56, 222), (106, 210), (106, 237), (56, 247)], (44, -6)), ("r3", [(276, 222), (312, 224), (306, 246), (276, 240)], (-34, -4))):
        B[n]["clone"] = [(q, d), (q, (d[0] * 2, d[1] * 2))]
    s["bones"] += [dict(name="thighL", role="thigh", a=(120, 280), b=(64, 385), r=6, z=-2.2, up=U, knee=-1, cut=[[(120, 262), (100, 270), (50, 310), (54, 344), (56, 400), (80, 400), (82, 340), (106, 310), (124, 300)]], clone=[([(80, 296), (120, 262), (124, 300), (92, 326)], (34, -30))]),
                   dict(name="shinL", role="shin", a=(64, 385), b=(128, 545), r=6, z=-2.1, up="thighL", cut=[[(52, 398), (82, 398), (80, 440), (100, 490), (138, 560), (118, 550), (70, 470), (54, 440)]]),
                   dict(name="thighR", role="thigh", a=(272, 280), b=(330, 400), r=6, z=-2.2, up=U, cut=[[(268, 256), (290, 280), (322, 300), (330, 340), (338, 400), (304, 400), (306, 336), (276, 312)]], clone=[([(272, 258), (322, 300), (306, 334), (276, 312)], (-36, -30))]),
                   dict(name="shinR", role="shin", a=(330, 400), b=(256, 536), r=6, z=-2.1, up="thighR", cut=[[(304, 398), (340, 398), (344, 432), (310, 490), (264, 540), (236, 546), (290, 490), (314, 440)]])]


SPI = ("l1", "l2", "l3", "r1", "r2", "r3")
pounce = [key(5, "io", x=-20, squat=26, body=10, curl=12, head=16, l1=16, r1=20, r2=14, l2=-8, A=(-120, .4), B=(110, .4), cloth=10),
          key(4, "out", x=-40, squat=-30, body=-18, curl=-12, head=-10, l1=-20, r1=-44, r2=-50, l2=24, r3=-20, l3=16, A=(-100, .9), B=(120, .9), cloth=30),
          key(2, "io", x=-46, body=-22, r1=-50, r2=-56),
          # 위쪽 다리들이 머리 위에서 앞으로 꽂힌다
          key(3, "in", hit=True, x=130, squat=40, body=30, curl=20, head=-6, l1=66, r1=58, r2=24, l2=-20, r3=20, l3=-10, A=(-60, .6), B=(86, .97), cloth=-30, z={"r1": 4.6, "r2": 4.5}, face="shout"),
          key(2, "io", x=118, r1=40, r2=10, l1=54, head=6), key(2, "in", x=134, r1=62, r2=28, l1=68, head=-8), key(4, "out", x=130, r1=56, r2=22),
          key(5, "io", x=30, squat=6, body=8, curl=4, head=0, l1=10, r1=4, r2=0, l2=0, l3=0, r3=0, A=(-90, .4), B=(110, .5), cloth=0, z={}, face=""), rest(4)]
thread = [key(5, "io", body=6, curl=8, head=12, A=(-120, .3), B=(110, .3), wing=-14, l1=-6, r1=6, l3=8, r3=-8, twist=-16, cloth=8),
          key(4, "out", hit=True, x=16, squat=-4, body=-6, curl=-6, head=-14, A=(-110, .97), B=(112, .97), wing=14, l1=16, r1=-12, l3=-10, r3=10, twist=14, cloth=-24),
          key(3, "io", wing=2, l1=0, r1=8, l2=10, r2=-10), key(3, "io", wing=14, l1=18, r1=-14, l2=-8, r2=8), key(4, "io", wing=4, l1=4, r1=0, l2=6, r2=-4, A=(-120, .7), B=(108, .7)), rest(5)]
throne = [key(4, "io", squat=14, body=12, curl=14, head=22, wing=-22, l1=-16, r1=16, A=(-60, .6), B=(60, .6), cloth=10),
          key(5, "out", hit=True, squat=-24, body=-8, curl=-10, head=-16, wing=22, l1=22, r1=-22, l2=14, r2=-14, A=(-70, .97), B=(80, .97), cloth=-30, face="shout"),
          key(3, "io", l1=10, r1=-26, l2=20, r2=-6), key(3, "io", l1=26, r1=-10, l2=6, r2=-20), key(3, "io", l1=12, r1=-14, l2=8, r2=-8), rest(6)]
give("jorogumo", rig, attack=loose(pounce, *SPI), bite_attack="attack", hex=loose(thread, *SPI), cast="hex", power=loose(throne, *SPI),
     buff=loose([key(4, "io", squat=16, body=8, curl=12, head=18, wing=-24, A=(-130, .3), B=(120, .3), cloth=8), key(4, "out", squat=-20, body=-6, curl=-10, head=-14, wing=26, A=(-150, .9), B=(150, .9), cloth=-30, puff=1.04), key(3, "io", wing=14), key(3, "io", wing=26), key(3, "io", squat=0, body=0, curl=0, head=0, wing=0, puff=1, cloth=0), rest(4)], *SPI),
     debuff=loose([key(3, "out", x=-14, body=-10, head=-14, wing=16, A=(-90, .8), B=(80, .8)), key(6, "io", x=-4, squat=30, body=20, curl=22, head=38, wing=-40, l1=-10, r1=10, A=(-10, .8), B=(10, .8), cloth=10), key(6, "io", squat=34, wing=-44), key(4, "io", squat=10, body=6, curl=4, head=8, wing=-8), rest(5)], *SPI))
