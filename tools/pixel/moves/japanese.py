"""일본 신화의 적. 앞쪽은 뼈를 고치는 도구, 뒤쪽은 적마다 한 묶음(rig 과 동작)이다."""
import math
from choreo import key
from skeleton import ang as ang_
from moves.egyptian import limb, outside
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


def hang(keys, name, side, *arm, k=1.0):
    """팔을 들어도 소매나 연기는 처음 방향을 지킨다 (role 은 wing). arm 은 그림에서 본 어깨, 팔꿈치, 손"""
    sh, el, hd = arm
    a, b, turn = math.dist(sh, el), math.dist(el, hd), 1 if (ang_(el, hd) - ang_(sh, hd) + 180) % 360 > 180 else -1
    back = 0
    for q in keys:
        if side in q:
            d = min(q[side][1], .99) * (a + b)
            bend = math.degrees(math.acos(max(-1, min(1, (d * d + b * b - a * a) / (2 * d * b)))))
            back = (q[side][0] + turn * bend - ang_(el, hd)) * k
        if side in q or name in q:
            q[name] = q.get(name, 0) + back
    return keys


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


# ── 텐뇨: 허공에서 몸을 한 바퀴 틀며 날개옷을 채찍처럼 휘두른다. 손에 든 구슬은 놓지 않는다 ──
def rig(s):
    drop(s, "arm", "fore", "c1", "c2", "c3")
    s["bones"] += [bone("c1", "cloth", (150, 214), (40, 130), 5, .4, "body", [(0, 20), (70, 8), (70, 62), (62, 112), (122, 140), (150, 192), (158, 222), (92, 217), (40, 204), (-2, 150)]),
                   bone("c2", "cloth", (222, 214), (340, 130), 5, .4, "body", [(214, 218), (230, 194), (262, 170), (290, 130), (280, 92), (222, 98), (224, 76), (290, 48), (342, 70), (358, 160), (342, 202), (300, 204), (250, 214)]),
                   bone("c3", "cloth", (232, 214), (370, 390), 5, .35, "body", [(230, 216), (260, 205), (300, 204), (370, 290), (352, 302), (388, 380), (370, 428), (340, 362), (298, 322), (280, 270), (250, 232)]),
                   bone("sleeveA", "cloth", (150, 226), (100, 400), 5, .3, "body", [(160, 214), (120, 222), (90, 216), (72, 290), (72, 340), (82, 412), (110, 414), (150, 386), (160, 330), (168, 250)]),
                   bone("sleeveB", "cloth", (222, 226), (275, 400), 5, .3, "body", [(214, 216), (250, 226), (290, 250), (300, 330), (292, 396), (270, 414), (240, 390), (214, 330), (208, 252)])]


TNY = ("c1", "c2", "c3", "sleeveA", "sleeveB")
whirl = [key(5, "io", x=-24, squat=10, pelvis=6, body=-14, curl=-8, head=8, twist=-40, c1=-24, c2=-30, c3=40, sleeveA=30, sleeveB=20),
         key(3, "io", x=-36, squat=-6, body=-20, twist=-50, c1=-34, c2=-56, c3=64, sleeveA=44, sleeveB=34),
         # 날개옷과 소매가 앞으로 채찍처럼 뻗는다
         key(3, "in", hit=True, x=130, squat=-30, pelvis=-12, body=32, curl=12, head=-6, twist=50, c1=-40, c2=56, c3=-70, sleeveA=-30, sleeveB=-66),
         key(3, "out", x=142, body=35, c1=-46, c2=70, c3=-88, sleeveB=-50), key(5, "io", x=136, squat=-20, body=26, c1=-20, c2=16, c3=-60, sleeveA=0),
         key(5, "io", x=30, squat=-6, pelvis=2, body=4, curl=0, head=0, twist=0, c1=6, c2=0, c3=8, sleeveB=0), rest(4)]
bless = [key(5, "io", squat=24, body=10, curl=12, head=18, c1=-20, c2=20, c3=20, sleeveA=-10, sleeveB=10, puff=.97),
         key(5, "out", hit=True, squat=-40, body=-6, curl=-8, head=-14, c1=20, c2=-24, c3=-30, sleeveA=40, sleeveB=-40, puff=1.04),
         key(4, "io", c1=4, c2=-6, c3=-10, sleeveA=26, sleeveB=-26, squat=-32), key(4, "io", c1=16, c2=-18, c3=-22, sleeveA=34, sleeveB=-34, squat=-20), rest(5)]
give("tennyo", rig, attack=loose(whirl, *TNY), blunt="attack", cast=loose(bless, *TNY),
     buff=loose([key(4, "io", squat=20, body=8, curl=10, head=16, c1=-16, c2=16, c3=16, sleeveA=-12, sleeveB=12, puff=.96), key(4, "out", squat=-50, body=-4, curl=-8, head=-10, twist=20, c1=26, c2=-30, c3=-40, sleeveA=50, sleeveB=-50, puff=1.05), key(4, "io", twist=-16, c1=6, c2=-8, c3=-12, sleeveA=26, sleeveB=-26), key(4, "io", squat=-20, twist=0, puff=1, body=0, curl=0, head=0, c1=10, c2=-10), rest(4)], *TNY),
     debuff=loose([key(3, "out", x=-16, squat=0, body=-10, head=-14, c1=20, c2=-20, sleeveA=20, sleeveB=-10), key(6, "io", x=-6, squat=60, body=20, curl=20, head=36, c1=-50, c2=60, c3=30, sleeveA=-6, sleeveB=10, puff=.95), key(6, "io", squat=66, head=40, c1=-56, c2=66), key(4, "io", squat=20, body=6, curl=4, head=8, c1=-10, c2=10, puff=1), rest(5)], *TNY))


# ── 야맘바: 갈기를 곤두세우고 지팡이를 도끼처럼 휘둘러 내리찍은 뒤, 남은 손톱으로 긁어 올린다 ──
def rig(s):
    s["keep_hold"] = True
    drop(s, "tool")
    limb(s, "A", [(100, 128), (128, 146), (120, 190), (120, 240), (96, 272), (92, 300), (102, 340), (78, 346), (78, 372), (62, 380), (42, 350), (46, 296), (20, 350), (2, 374), (8, 330), (0, 300), (30, 238), (48, 190), (80, 148)], (112, 148), (78, 215), (62, 318), z=4.6)
    limb(s, "B", [(224, 166), (233, 172), (228, 184), (234, 206), (262, 206), (274, 200), (280, 184), (308, 183), (312, 214), (290, 222), (262, 230), (268, 250), (266, 290), (252, 334), (236, 300), (222, 240), (221, 200)], (222, 176), (244, 222), (293, 202), z=4)
    by(s)["armB"]["clone"] = [weave([(212, 166), (240, 166), (240, 208), (212, 208)], 14, 46)]
    pole(s, "B", Rod((307, 36), (300, 100), (296, 150), (291, 205), (284, 260), (276, 330), (270, 380), (264, 440), (259, 500), (256, 536)), (291, 203), 12, 20, [[(276, 74), (328, 74), (332, 184), (310, 184), (306, 170), (290, 166), (276, 150)], [(266, 252), (302, 250), (304, 322), (268, 322)]], z=3.9, second=(276, 330), behind={})
    leg(s, "A", (134, 330), (116, 440), (108, 552), (108, 596), 10, -1.5)
    leg(s, "B", (196, 330), (204, 440), (198, 524), (240, 552), 10, -1.4)
    B = by(s)
    B["shinA"]["cut"] = [[(92, 468), (122, 468), (122, 528), (134, 556), (134, 604), (80, 604), (80, 552), (96, 530)]]
    B["shinB"]["cut"] = [[(184, 440), (218, 440), (216, 490), (264, 526), (262, 546), (250, 568), (178, 568), (170, 536), (182, 510)]]
    under(s, "robe", ([(94, 150), (134, 150), (134, 250), (98, 250)], 32, 6))


MANE = ("mane",)
hag = [key(4, "io", x=-20, squat=60, K=(-30, 0, 0), F=(10, 0, 0), pelvis=6, body=20, curl=14, head=6, twist=-20, B=(60, .6), T=200, A=(-30, .7), mane=-16),
       key(4, "out", x=-34, squat=-10, K=(-30, 0, 16), F=(-10, 50, 10), pelvis=-6, body=-18, curl=-14, head=4, twist=-26, B=(164, .92), T=236, A=(-110, .85), mane=44, face="shout"),
       key(3, "in", arc=("T", .6), hit=True, x=110, squat=70, F=(150, 0, 0), K=(-10, 0, 40), pelvis=12, body=36, curl=14, head=-14, twist=26, B=(66, .97), T=62, A=(-60, .8), mane=-40),
       key(3, "out", x=116, squat=74, T=56, mane=-10),
       # 손톱으로 긁어 올린다
       key(3, "in", x=140, body=30, twist=-10, A=(-280, .97), B=(30, .8), T=100, mane=20, z={"armA": 5}),
       key(4, "out", squat=60, body=22, A=(-240, .95), mane=30),
       key(5, "io", x=40, squat=20, F=(50, 0, 0), K=(0, 0, 0), pelvis=2, body=8, curl=4, head=0, twist=0, A=(-340, .85), B=(50, .85), T=160, mane=0, face=""), key(0, A=(20, .85)), rest(4)]
rattle = [key(4, "io", squat=20, body=10, curl=10, head=10, B=(76, .8), T=170, A=(20, .6), mane=-10),
          key(3, "in", squat=36, body=16, B=(56, .84), T=178, mane=10),
          key(4, "out", hit=True, x=16, squat=26, F=(24, 0, 0), body=4, curl=-6, head=-14, twist=24, A=(92, .97), B=(74, .85), T=182, mane=36, face="shout", z={"armA": 5}),
          key(3, "io", A=(98, .84), mane=20), key(3, "io", A=(88, .97), mane=40), key(3, "io", A=(98, .88), mane=24), rest(6)]
give("yamamba", rig, attack=loose(hag, *MANE), curse="attack", hex=loose(rattle, *MANE), cast="hex",
     buff=loose(swell(dict(A=(-10, .6), B=(56, .8), T=176, mane=-24), dict(A=(-120, .92), B=(110, .85), T=184, mane=56, face="shout"), mane=36), *MANE),
     debuff=loose(sink(dict(A=(-40, .8), mane=20), dict(A=(20, .7), B=(60, .9), T=170, mane=-24, K=(-20, 0, 0), F=(10, 0, 0), squat=66)), *MANE))


# ── 유키온나: 숨을 들이켜 손끝에 모았다가 입맞춤하듯 불어 보낸다. 몸은 눈보라처럼 떠다닌다 ──
def rig(s):
    drop(s, "armA", "foreA")
    B = by(s)
    B["armB"].update(a=(240, 128), b=(284, 140), r=10, z=1.2, cut=[[(236, 108), (262, 136), (278, 112), (300, 128), (300, 160), (262, 160), (240, 156)]])
    B["foreB"].update(a=(284, 140), b=(310, 76), r=10, z=1.3, cut=[[(276, 118), (288, 84), (310, 58), (330, 56), (342, 72), (318, 94), (300, 102), (296, 142), (280, 142)]])
    B["c2"].update(up="armB", a=(290, 146), b=(290, 350), r=6, z=1.1, cut=[[(270, 150), (282, 120), (296, 122), (318, 130), (330, 126), (344, 220), (340, 300), (300, 370), (278, 378), (264, 330), (290, 270), (280, 220), (240, 190), (240, 160)]])
    B["c1"].update(up="root", a=(150, 240), b=(20, 330), r=8, z=.3, cut=[[(150, 212), (110, 228), (60, 230), (10, 280), (0, 330), (20, 370), (32, 336), (46, 388), (60, 380), (56, 310), (110, 294), (160, 288), (190, 262), (180, 226)]])
    B["c3"].update(up="head", a=(176, 40), b=(80, 200), r=8, cut=[[(100, 56), (50, 112), (48, 146), (26, 178), (28, 206), (44, 233), (60, 231), (104, 231), (120, 222), (132, 212), (131, 206), (121, 190), (124, 140), (127, 116), (150, 96), (164, 70)]], keep=[[(20, 226), (200, 226), (200, 350), (20, 350)]])


YUK = ("c1", "c2", "c3")
breath = [key(5, "io", x=-20, squat=10, pelvis=8, body=-14, curl=-12, head=-16, twist=-20, B=(200, .62), c1=-20, c2=20, c3=20, bow=(1, 1)),
          key(3, "io", x=-30, squat=16, body=-20, head=-22, puff=1.04, c1=-28, c3=26),
          key(3, "in", hit=True, x=80, squat=-16, pelvis=-8, body=26, curl=14, head=8, twist=24, B=(98, .99), puff=.98, c1=40, c2=-40, c3=-44),
          key(3, "io", head=2, c1=26, c2=-20, c3=-24), key(3, "io", head=10, c1=42, c2=-36, c3=-46), key(3, "io", head=4, c1=30, c2=-24, c3=-30),
          key(5, "io", x=20, squat=-8, pelvis=2, body=4, curl=0, head=0, twist=0, B=(124, .8), c1=-8, c2=4, c3=10), rest(4)]
come = [key(5, "io", x=-10, squat=-10, body=-6, curl=-6, head=-14, B=(140, .7), c1=14, c2=10, c3=-14, twist=-14),
        key(4, "out", hit=True, x=16, squat=6, body=10, curl=4, head=14, twist=20, B=(100, .97), c1=-20, c2=-20, c3=20),
        key(4, "io", B=(140, .66), head=4, c1=6, c2=10), key(4, "io", B=(102, .97), head=16, c1=-14, c2=-16, c3=10), rest(6)]
give("yuki_onna", rig, attack=loose(breath, *YUK), ice="attack", hex=loose(come, *YUK), cast="hex",
     buff=loose([key(4, "io", squat=20, body=10, curl=12, head=16, B=(180, .5), c1=-14, c2=10, c3=-10, puff=.96), key(4, "out", squat=-44, body=-6, curl=-10, head=-14, B=(150, .97), c1=40, c2=-30, c3=40, puff=1.04), key(4, "io", c1=24, c2=-10, c3=24), key(4, "io", squat=-14, body=0, curl=0, head=0, puff=1, c1=16, c3=10), rest(4)], *YUK),
     debuff=loose([key(3, "out", x=-16, body=-12, head=-14, B=(110, .8), c1=20, c3=-20), key(6, "io", x=-6, squat=46, body=20, curl=20, head=36, B=(50, .8), c1=-16, c2=10, c3=-36, puff=.96), key(6, "io", squat=50, head=40), key(4, "io", squat=16, body=6, curl=4, head=8, B=(110, .8), c1=0, c3=-6, puff=1), rest(5)], *YUK))


# ── 이와토 수호자: 고헤이를 어깨 너머로 들었다가 빛으로 베고, 거울을 앞으로 내밀어 햇살을 쏜다 ──
def rig(s):
    s["keep_hold"] = True
    drop(s, "tool", "gown")
    limb(s, "A", [(118, 128), (150, 146), (160, 200), (150, 262), (145, 282), (136, 296), (135, 320), (125, 335), (107, 322), (107, 298), (88, 292), (40, 332), (58, 270), (88, 200), (104, 160)], (138, 148), (112, 235), (125, 316), z=5)
    limb(s, "B", [(226, 138), (246, 148), (262, 200), (276, 217), (300, 217), (301, 247), (276, 247), (268, 232), (256, 240), (244, 220), (230, 190)], (234, 152), (252, 215), (286, 234), z=4.2)
    STICK = [(125, 319), (131, 319), (160, 378), (163, 384), (155, 384), (150, 374)]
    shide = [[(158, 380), (158, 392), (146, 400), (140, 418), (126, 432), (114, 452), (102, 476), (90, 478), (90, 462), (100, 445), (112, 425), (124, 412), (134, 396), (146, 386)],
             [(156, 384), (162, 390), (160, 420), (142, 440), (126, 462), (122, 490), (114, 518), (104, 518), (110, 480), (124, 448), (142, 410)],
             [(152, 424), (166, 416), (166, 432), (156, 462), (138, 490), (136, 506), (126, 508), (124, 494), (132, 470), (140, 452), (148, 436)]]
    SCRAP = [(158, 380), (168, 388), (170, 420), (164, 462), (146, 490), (140, 512), (122, 514), (116, 522), (100, 522), (104, 486), (88, 482), (84, 464), (108, 420), (130, 398)]  # 종이 술이 덮은 옷자락
    gown = bone("gown", "skirt", (175, 330), (165, 560), 60, -1, "body", [(110, 330), (160, 330), (172, 372), (165, 440), (160, 540), (120, 575), (108, 580), (60, 545), (46, 500), (90, 400)], [(236, 330), (262, 360), (256, 430), (300, 515), (262, 470), (270, 540), (256, 584), (240, 540), (200, 530), (212, 460), (236, 440)],
                mend=[SCRAP, STICK])
    s["bones"].insert(0, gown)
    s["bones"].insert(1, bone("scrap", "cloth", (159, 384), (112, 510), 1, -2, "gown", SCRAP, hidden=True))
    thing(s, "wand", "T", "A", (127, 318), (159, 384), STICK, z=4.95)
    thing(s, "mirror", "U", "B", (286, 236), (286, 100), oval(286, 150, 47, 58), [(244, 190), (326, 190), (312, 214), (297, 222), (275, 222), (258, 212)], [(276, 247), (296, 247), (300, 272), (272, 272)], z=4.15, clone=[([(279, 205), (293, 205), (293, 222), (279, 222)], (0, 16)), ([(279, 247), (293, 247), (293, 256), (279, 256)], (0, -8))])
    s["bones"] += [bone("shide", "cloth", (159, 384), (112, 510), 4, 4.8, "wand", *shide),
                   bone("drapeA", "cloth", (124, 296), (40, 420), 6, 4.7, "foreA", [(145, 280), (145, 297), (110, 299), (112, 328), (76, 360), (82, 385), (54, 430), (52, 480), (46, 562), (28, 562), (18, 480), (2, 500), (-2, 478), (22, 440), (34, 424), (8, 400), (6, 370), (22, 350), (60, 316), (90, 290)]),
                   bone("drapeB", "wing", (264, 236), (282, 420), 6, 4.1, "foreB", [(246, 214), (276, 222), (276, 248), (291, 252), (291, 290), (304, 370), (300, 425), (322, 478), (304, 488), (290, 440), (272, 422), (252, 340), (242, 260)])]
    leg(s, "A", (182, 330), (174, 452), (176, 575), (176, 632), 12, -.8)
    leg(s, "B", (216, 330), (210, 452), (192, 575), (228, 616), 12, -.9)
    B = by(s)
    B["thighA"]["cut"] = [[(160, 370), (200, 340), (198, 456), (160, 456)]]
    B["thighB"]["cut"] = [[(198, 340), (240, 350), (234, 440), (212, 458), (196, 456)]]
    B["shinA"]["cut"] = [[(158, 456), (187, 456), (187, 560), (197, 600), (195, 642), (154, 642), (154, 600), (162, 560)]]
    B["shinB"]["cut"] = [[(187, 456), (214, 456), (198, 560), (238, 600), (238, 614), (220, 630), (197, 622), (187, 580)]]
    under(s, "coat", ([(118, 146), (142, 146), (142, 250), (118, 250)], 44, 96), ([(142, 140), (166, 140), (166, 250), (142, 250)], 20, 100), ([(120, 248), (142, 248), (142, 340), (126, 340)], 44, 14), ([(142, 248), (160, 248), (160, 344), (142, 344)], 20, 10))


DROOP = ("drapeB", "B", (234, 152), (252, 215), (286, 234))
IWA = ("shide", "drapeA", "drapeB")
sunslash = [key(4, "io", x=-20, squat=50, K=(-40, 0, 0), F=(10, 0, 0), pelvis=4, body=12, curl=6, head=0, twist=-28, A=(-50, .8), T=-20, B=(60, .7), U=182, shide=20, drapeA=-16),
            key(4, "out", x=-30, squat=16, K=(-40, 0, 14), body=-14, curl=-8, head=6, twist=-34, A=(-178, .92), T=-150, shide=40, drapeA=20, hair=20),
            key(3, "in", arc=("T", 1), hit=True, x=110, squat=70, F=(170, 0, 0), K=(-20, 0, 46), pelvis=10, body=30, curl=8, head=-10, twist=30, A=(-286, .97), T=-300, B=(10, .8), U=160, shide=-50, drapeA=-30, hair=-40),
            key(6, "out", x=118, squat=76, body=33, T=-312, shide=10, drapeA=0, hair=-10),
            key(5, "io", x=36, squat=24, F=(50, 20, 0), K=(0, 0, 0), pelvis=2, body=6, curl=2, head=0, twist=0, A=(-350, .85), T=-330, B=(40, .9), U=178, shide=0, hair=0), key(0, A=(10, .85), T=30), rest(4)]
sunbeam = [key(5, "io", x=-20, squat=40, K=(-40, 0, 0), F=(10, 0, 0), pelvis=4, body=-6, curl=-4, head=4, twist=26, B=(60, .5), U=196, A=(-40, .8), T=0, drapeB=10, shide=-10, hair=10),
           key(3, "io", x=-28, squat=46, body=-12, U=204, B=(64, .44)),
           # 거울을 내밀어 햇살을 쏜다
           key(3, "in", hit=True, x=50, squat=50, F=(90, 0, 0), K=(-30, 0, 24), pelvis=6, body=16, curl=2, head=-6, twist=-30, B=(92, .98), U=166, A=(-70, .9), T=-40, drapeB=-30, shide=30, hair=-30),
           key(2, "out", x=42, B=(94, .92), U=172, body=12), key(6, "io", B=(92, .96), U=168, drapeB=-6, hair=0), key(4, "io", x=10, squat=14, F=(16, 0, 0), K=(0, 0, 0), pelvis=0, body=2, twist=0, B=(50, .9), U=180, A=(0, .9), T=24, shide=0), rest(4)]
shelter = [key(4, "io", squat=20, body=-4, B=(40, .8), U=180, A=(-20, .8), T=10),
           key(4, "out", hit=True, x=-10, squat=80, F=(40, 0, 0), K=(-50, 0, 26), pelvis=6, body=10, curl=8, head=6, twist=-20, B=(100, .72), U=180, A=(40, .6), T=130, drapeA=-10, shide=-20, hair=14),
           key(6, "io", squat=86, U=178, shide=0, hair=0), key(4, "io", squat=20, x=0, F=(6, 0, 0), K=(0, 0, 0), body=0, curl=0, head=0, twist=0, B=(44, .9), A=(-10, .9), T=30), rest(4)]
pray = [key(5, "io", squat=26, body=14, curl=10, head=16, A=(20, .6), T=60, B=(50, .7), U=184, drapeA=10),
        key(4, "out", hit=True, squat=-4, body=-8, curl=-8, head=-14, A=(-150, .95), T=-170, B=(130, .95), U=184, drapeA=-30, drapeB=-20, shide=40, hair=20),
        key(5, "io", shide=-10, hair=4), key(0, T=190, A=(210, .95)), key(4, "io", A=(20, .8), T=60, B=(60, .8), U=180, shide=0, drapeA=0, drapeB=0, body=0, curl=0, head=0), rest(3)]
give("iwato_guardian", rig, attack=loose(hang(sunslash, *DROOP), *IWA), holy_slash="attack", holy_arrow=loose(hang(sunbeam, *DROOP), *IWA), guard=loose(hang(shelter, *DROOP), *IWA), cast=loose(hang(pray, *DROOP), *IWA),
     buff=loose(hang(swell(dict(A=(10, .7), T=40, B=(50, .7), U=182), dict(A=(-60, .9), T=-40, B=(140, .97), U=182, shide=30), shide=-10, B=(60, .85), A=(-10, .85), T=20), *DROOP), *IWA),
     debuff=loose(hang(sink(dict(A=(-20, .8), T=10, B=(60, .8), U=190), dict(A=(20, .7), T=20, B=(20, .8), U=150, squat=70, K=(-40, 0, 20), F=(10, 0, 0))), *DROOP), *IWA))


# ── 스사노오의 검: 등 뒤로 숨긴 번개 칼을 머리 위로 뽑아 벼락처럼 내리벤다 ──
def rig(s):
    s["keep_hold"] = True
    drop(s, "tool")
    limb(s, "A", [(148, 82), (182, 102), (198, 150), (180, 166), (162, 215), (152, 220), (158, 255), (162, 284), (146, 292), (124, 286), (124, 250), (130, 205), (118, 176), (128, 160), (114, 150), (138, 118)], (168, 112), (146, 182), (144, 270), z=4.4)
    limb(s, "B", [(238, 104), (262, 114), (280, 172), (300, 204), (322, 209), (334, 228), (318, 247), (300, 230), (272, 224), (260, 195), (244, 160)], (248, 122), (268, 190), (318, 226), z=4)
    HILT = Rod((294, 241), (318, 225), (368, 192))
    TIP = [(83, 353), (92, 348), (106, 340), (118, 333), (130, 327), (151, 317), (145, 331), (138, 338), (124, 345), (110, 350), (97, 355)]
    thing(s, "hilt", "T", "B", (318, 226), (294, 241), HILT.strip(0, 12, 14), HILT.strip(34, 92, 11), z=3.95, clone=[(HILT.strip(36, 52, 9), (-20, 13)), (HILT.strip(36, 52, 9), (-36, 24))])
    R = Rod((84, 356), (150, 319), (300, 237), (318, 226))
    piece = [(110, 339), (138, 325), (142, 334), (114, 348)]
    s["bones"].append(dict(name="edge", key="T", role="tool", hand="B", up="foreB", a=(318, 226), b=(84, 356), r=1, z=-1.3, cut=[TIP], clone=[(piece, (25 * i, round(-13.5 * i))) for i in range(1, 8)], axis=R.axis((318, 226), (84, 354)), rest=ang_((318, 226), (84, 356)) % 360, thick=1.25))
    by(s)["hilt"].update(b=(294, 239), rest=ang_((318, 226), (84, 356)) % 360)
    B = by(s)
    B["skirt"].update(mend=[TIP], cut=[[(56, 330), (110, 300), (170, 296), (206, 282), (206, 340), (150, 350), (100, 410), (56, 410)]])
    B["edge"]["keep"] = [outside(TIP)]
    B["scarf"].update(up="armA", a=(140, 186), r=8, cut=[[(-2, 118), (60, 114), (100, 150), (110, 172), (150, 172), (166, 196), (164, 216), (124, 220), (80, 214), (56, 170), (24, 156), (-2, 140)]])
    leg(s, "A", (208, 290), (176, 402), (153, 580), (150, 634), 14, -.7)
    leg(s, "B", (244, 290), (236, 410), (228, 520), (264, 568), 14, -.8)
    B = by(s)
    B["thighA"]["cut"] = [[(232, 280), (204, 330), (164, 370), (152, 402), (196, 420), (222, 384), (234, 330)]]
    B["thighB"]["cut"] = [[(233, 290), (264, 330), (268, 380), (252, 410), (218, 406), (226, 360)]]
    B["shinA"]["cut"] = [[(150, 400), (198, 398), (196, 440), (180, 480), (172, 540), (168, 620), (150, 642), (132, 625), (136, 560), (146, 500), (150, 430)]]
    B["shinB"]["cut"] = [[(216, 404), (252, 402), (248, 440), (238, 520), (280, 566), (272, 576), (236, 562), (208, 546), (212, 510), (212, 440)]]


OUT = {"edge": 3.9}  # 칼을 몸 뒤에서 앞으로 꺼낸다
SUS = ("scarf",)
bolt = [key(4, "io", x=-20, squat=60, K=(-40, 0, 0), F=(10, 0, 0), pelvis=6, body=20, curl=8, head=-4, twist=24, B=(40, .7), T=290, A=(-40, .7), scarf=-14),
        key(4, "out", x=-34, squat=-6, K=(-40, 0, 20), pelvis=-6, body=-16, curl=-10, head=6, twist=10, B=(168, .92), T=224, z=OUT, A=(-90, .85), scarf=30, face="shout"),
        key(2, "io", x=-38, body=-20, T=230),
        key(3, "in", arc=("T", 1), hit=True, x=150, squat=84, F=(210, 0, 0), K=(-10, 0, 50), pelvis=14, body=38, curl=12, head=-14, twist=-24, B=(64, .98), T=52, A=(-80, .9), scarf=-40),
        key(7, "out", x=158, squat=90, body=42, T=44, scarf=10),
        key(4, "io", x=60, squat=36, F=(80, 20, 0), K=(0, 0, 0), pelvis=4, body=10, curl=4, head=0, twist=0, B=(40, .8), T=20, A=(-20, .9), scarf=0, face=""), key(0, T=380), key(4, "io", x=16, squat=10, F=(16, 0, 0), B=(34, .95), T=320, z={}), rest(3)]
aimed = [key(4, "io", x=-14, squat=30, K=(-30, 0, 0), body=8, curl=4, twist=20, B=(20, .6), T=300, A=(-20, .8), scarf=-10),
         key(4, "out", hit=True, x=30, squat=44, F=(70, 0, 0), K=(-30, 0, 16), pelvis=4, body=10, curl=0, head=-6, twist=-30, B=(94, .97), T=96, z=OUT, A=(-70, .8), scarf=26, face="shout"),
         key(8, "io", squat=48, T=92, scarf=6), key(4, "io", x=6, squat=14, F=(10, 0, 0), K=(0, 0, 0), body=2, twist=0, B=(40, .85), T=10, A=(-10, .9), face=""), key(0, T=370), key(2, "io", T=322, B=(34, .95), z={}), rest(3)]
skyfire = [key(5, "io", squat=40, K=(-20, 0, 0), body=16, curl=12, head=14, B=(30, .7), T=300, A=(20, .7), scarf=-12),
           key(4, "out", hit=True, squat=0, F=(16, 0, 0), K=(-20, 0, 0), body=-8, curl=-10, head=-18, B=(170, .97), T=182, z=OUT, A=(-50, .95), scarf=40, face="shout"),
           key(3, "io", scarf=16, T=186), key(3, "io", scarf=36, T=180), key(4, "io", squat=6, body=0, curl=0, head=0, B=(50, .85), T=270, A=(0, .9), scarf=0, face=""), key(2, "io", z={}, T=304, B=(34, .95)), rest(3)]
bar = [key(4, "io", squat=20, body=6, B=(40, .7), T=290, A=(10, .7), twist=10),
       key(4, "out", hit=True, x=-14, squat=64, K=(-50, 0, 16), F=(30, 0, 0), pelvis=4, body=4, curl=4, head=4, twist=-20, B=(104, .8), T=204, z=OUT, A=(40, .6), scarf=20),
       key(8, "io", squat=70, T=200, scarf=0), key(4, "io", squat=20, x=0, K=(-10, 0, 0), body=0, curl=0, B=(50, .85), T=270, A=(0, .9), twist=0), key(2, "io", z={}, T=304, B=(34, .95)), rest(3)]
give("susanoo_blade", rig, attack=loose(bolt, *SUS), lightning="attack", hex=loose(aimed, *SUS), cast="hex", power=loose(skyfire, *SUS), guard=loose(bar, *SUS),
     buff=loose(swell(dict(B=(30, .7), T=296, A=(20, .6)), dict(B=(130, .9), T=170, z=OUT, A=(-80, .92), scarf=40, face="shout"), T=290, z={}, B=(40, .9)), *SUS),
     debuff=loose(sink(dict(B=(50, .8), A=(-30, .8), scarf=14), dict(B=(30, .8), T=330, z=OUT, A=(30, .6), squat=84, scarf=-10), z={}, T=310, B=(34, .92)), *SUS))


# ── 라이진 (1막 보스): 허공에 떠서 등의 북을 두드린다. 북채로 치고, 번개 공을 던지고, 끝내 번개 칼을 뽑는다 ──
def drums(s, *poly, patch=()):
    """등에 진 북과 북틀. 몸보다 늦게 흔들린다"""
    s["bones"].insert(0, bone("drums", "limb", (170, 230), (172, 60), 2, -3, "body", *poly, clone=list(patch)))


def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(88, 148), (104, 152), (133, 178), (118, 205), (104, 232), (94, 262), (80, 285), (62, 300), (60, 340), (72, 365), (62, 394), (40, 394), (18, 385), (20, 270), (34, 250), (42, 225), (50, 200), (66, 178)], (102, 185), (48, 262), (45, 373), z=5)
    limb(s, "B", [(214, 158), (230, 155), (240, 165), (262, 190), (278, 225), (274, 240), (290, 262), (312, 290), (326, 335), (332, 360), (334, 380), (318, 388), (296, 382), (288, 360), (296, 345), (288, 320), (262, 300), (250, 268), (236, 240), (240, 200), (222, 175)], (228, 185), (272, 268), (314, 364), z=4)
    drums(s, [(-2, 100), (60, 92), (100, 110), (104, 150), (88, 150), (72, 172), (58, 190), (44, 215), (44, 222), (36, 240), (30, 256), (8, 256), (8, 230), (26, 225), (26, 190), (-2, 165)], [(78, 262), (98, 262), (98, 322), (72, 322), (74, 290)],
          [(50, 98), (80, 60), (64, 45), (64, 34), (84, 32), (92, 52), (102, 50), (104, 20), (140, -2), (190, -2), (212, 30), (214, 52), (222, 44), (240, 52), (236, 64), (250, 105), (290, 130), (290, 170), (270, 194), (262, 190), (248, 165), (232, 155), (216, 158), (212, 140), (204, 118), (198, 90), (184, 76), (165, 74), (148, 82), (140, 100), (140, 118), (140, 142), (130, 146), (118, 152), (104, 146)],
          patch=[([(148, 24), (206, 24), (200, 44), (188, 54), (166, 54), (154, 44)], (0, 30))])
    by(s)["head"]["cut"] = [[(139, 100), (142, 84), (152, 74), (170, 70), (188, 76), (200, 92), (204, 118), (200, 150), (190, 165), (178, 178), (160, 178), (146, 162), (140, 140)]]
    pole(s, "A", Rod((150, 416), (60, 379), (45, 373), (0, 355)), (45, 373), 8, 18, name="stickA", z=4.9, behind={"thighA": ((62, 380), (150, 416))})
    pole(s, "B", Rod((228, 416), (300, 372), (314, 364), (342, 347)), (314, 364), 8, 17, name="stickB", key="U", z=3.9, behind={"thighB": ((300, 372), (228, 416))})


DRUM = ("drums",)
HOP = dict(F=(0, 90, 30), K=(-20, 110, 50))
BOOM = dict(x=90, squat=40, F=(110, 0, 0), K=(-40, 0, 30), pelvis=8, body=34, curl=14, head=-16)
gather = key(5, "io", x=-16, squat=36, F=(10, 0, 0), K=(-20, 0, 10), pelvis=4, body=16, curl=12, head=8, A=(-30, .7), T=90, B=(40, .7), U=280, drums=-5)
thunder = [gather, key(5, "out", x=-24, squat=-70, **HOP, pelvis=-6, body=-20, curl=-18, head=4, A=(-165, .92), T=214, B=(158, .92), U=206, drums=8, face="shout"),
           key(2, "io", squat=-76, body=-24, T=226, U=216),
           # 두 북채를 한꺼번에 내리친다
           key(3, "in", hit=True, **BOOM, A=(-290, .97), T=66, B=(66, .97), U=70, drums=-14),
           key(2, "out", squat=48, body=37, drums=8), key(3, "io", drums=-5), key(4, "io", squat=46, drums=2),
           key(5, "io", x=30, squat=10, F=(30, 20, 10), K=(0, 0, 0), pelvis=2, body=6, curl=4, head=0, A=(-350, .8), T=80, B=(34, .85), U=130, face=""), key(0, A=(10, .8)), key(4, "io", x=8, squat=0, F=(6, 0, 0), A=(-14, .95), T=70, B=(29, .95), U=290), rest(3)]
strong = [{**gather, "tick": 4}, key(3, "out", squat=-20, F=(0, 30, 10), K=(-10, 40, 20), body=-8, curl=-6, twist=-24, A=(-140, .8), T=250, B=(60, .7), U=250),
          # 왼북, 오른북을 차례로 울리고 뛰어올라 내리꽂는다
          key(2, "in", A=(-128, .66), T=200, body=-10, twist=-30, drums=-9, puff=1.02), key(3, "out", A=(-60, .8), T=120, B=(150, .9), U=140, twist=20, drums=5),
          key(2, "in", B=(140, .62), U=200, twist=28, body=-6, drums=10), key(4, "out", x=-30, squat=-104, F=(0, 130, 40), K=(-20, 150, 60), pelvis=-8, body=-26, curl=-20, head=6, twist=0, A=(-165, .95), T=220, B=(160, .95), U=212, drums=6, face="shout"),
          key(1, "io", squat=-110, T=230, U=222),
          key(3, "in", hit=True, **{**BOOM, "x": 120, "squat": 84, "F": (150, 0, 0), "body": 42}, A=(-296, .97), T=54, B=(60, .97), U=58, drums=-18),
          key(2, "out", squat=92, body=45, drums=10), key(3, "io", drums=-3),
          key(4, "io", x=36, squat=20, F=(40, 20, 10), K=(0, 0, 0), pelvis=2, body=8, curl=4, head=0, puff=1, A=(-350, .8), T=80, B=(34, .85), U=130, face=""), key(0, A=(10, .8)), key(4, "io", x=8, squat=0, F=(6, 0, 0), A=(-14, .95), T=70, B=(29, .95), U=290), rest(3)]
beat = [key(4, "io", squat=10, body=10, curl=8, head=8, A=(-60, .7), T=110, B=(70, .7), U=250, drums=-4), key(3, "out", squat=-40, F=(0, 40, 20), K=(-10, 50, 30), body=-10, curl=-10, head=-6, A=(-140, .95), T=240, B=(146, .95), U=130, drums=5, face="shout"),
        key(2, "in", hit=True, squat=-34, A=(-128, .64), T=196, B=(140, .62), U=196, drums=-10, puff=1.04), key(3, "out", A=(-136, .9), T=236, B=(142, .9), U=136, drums=7), key(3, "io", drums=-4),
        key(5, "io", squat=-6, F=(0, 10, 4), K=(0, 10, 4), body=0, curl=0, head=0, A=(-40, .85), T=90, B=(46, .85), U=270, puff=1, face="", drums=1), rest(4)]
doom = [key(4, "io", x=-10, squat=16, body=-6, curl=-4, twist=20, A=(-50, .7), T=100, B=(60, .5), U=240, drums=4), key(3, "out", x=-14, squat=-30, F=(0, 30, 16), K=(-10, 40, 24), B=(140, .7), U=214, A=(-130, .85), T=226),
        # 북채로 찍어 가리킨다: 다음 벼락이 떨어질 자리
        key(3, "in", hit=True, x=40, squat=-10, F=(30, 20, 10), K=(-20, 30, 24), body=16, curl=4, head=-8, twist=-30, B=(86, .98), U=88, A=(-150, .9), T=214, drums=-8, face="shout"),
        key(7, "io", squat=-16, B=(88, .97), U=84, drums=0), key(5, "io", x=6, squat=0, F=(4, 0, 0), K=(0, 0, 0), body=2, curl=0, head=0, twist=0, A=(-40, .85), T=100, B=(40, .85), U=270, face=""), rest(4)]
roll = [key(4, "io", squat=30, K=(-16, 0, 6), body=14, curl=12, head=12, A=(-60, .7), T=120, B=(70, .7), U=240, drums=-4), key(3, "out", squat=-40, F=(0, 40, 20), K=(-10, 50, 30), body=-8, curl=-10, head=-10, A=(-128, .62), T=196, B=(150, .92), U=140, drums=-8, face="shout"),
        *(q for i in range(2) for q in (key(2, "in", squat=-48 - i * 12, F=(0, 48 + i * 12, 22), K=(-10, 58 + i * 12, 32), B=(140, .62), U=196, A=(-140, .92), T=240, twist=14, drums=8 + i * 3, puff=1.02 + i * .02, **({"hit": True} if not i else {})),
                                        key(2, "in", A=(-128, .62), T=196, B=(150, .92), U=140, twist=-14, drums=-9 - i * 3))),
        key(4, "out", squat=-60, body=-16, curl=-14, head=-16, twist=0, A=(-140, .97), T=226, B=(140, .97), U=146, drums=4, puff=1.05), key(5, "io", squat=-4, F=(0, 6, 4), K=(0, 6, 4), body=0, curl=0, head=0, A=(-40, .85), T=90, B=(46, .85), U=270, puff=1, drums=0, face=""), rest(3)]
give("raijin", rig, attack=loose(thunder, *DRUM), lightning="attack", lightning_strong=loose(strong, *DRUM), cast=loose(beat, *DRUM), hex=loose(doom, *DRUM), power=loose(roll, *DRUM),
     buff=loose(swell(dict(A=(-20, .6), T=100, B=(40, .6), U=270, drums=-5), dict(squat=-50, F=(0, 50, 24), K=(-10, 60, 34), A=(-120, .95), T=250, B=(120, .95), U=110, drums=8, face="shout"), drums=-3, squat=-30, F=(0, 30, 20), K=(-10, 40, 30)), *DRUM),
     debuff=loose(sink(dict(A=(-50, .85), T=60, B=(60, .85), U=300, drums=8), dict(A=(10, .8), T=40, B=(20, .8), U=320, drums=-12, squat=80)), *DRUM))


def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(100, 148), (118, 150), (142, 176), (128, 205), (112, 232), (104, 262), (90, 285), (82, 312), (80, 326), (28, 326), (30, 275), (42, 250), (52, 225), (60, 200), (74, 178)], (110, 185), (58, 268), (43, 355), z=5)
    limb(s, "B", [(222, 162), (240, 155), (252, 168), (272, 200), (284, 226), (282, 238), (300, 262), (322, 290), (318, 322), (282, 326), (268, 305), (256, 272), (244, 242), (248, 210), (232, 180)], (236, 186), (280, 265), (318, 355), z=4)
    drums(s, [(6, 100), (70, 92), (108, 110), (112, 150), (98, 150), (82, 172), (66, 190), (54, 215), (50, 254), (18, 256), (18, 230), (36, 225), (36, 192), (6, 165)], [(80, 264), (106, 262), (108, 322), (80, 322)],
          [(56, 98), (86, 62), (72, 45), (72, 32), (92, 32), (100, 52), (108, 50), (110, 20), (146, -2), (196, -2), (216, 30), (218, 52), (228, 42), (248, 50), (242, 66), (258, 102), (298, 125), (298, 170), (280, 194), (270, 190), (256, 165), (240, 153), (224, 160), (218, 140), (214, 118), (206, 90), (192, 78), (172, 74), (156, 82), (146, 100), (146, 118), (146, 142), (134, 152), (118, 152), (104, 146)],
          patch=[([(154, 24), (212, 24), (206, 44), (194, 54), (172, 54), (160, 44)], (0, 30))])
    by(s)["head"]["cut"] = [[(146, 100), (149, 84), (159, 74), (177, 70), (195, 76), (207, 92), (211, 118), (207, 150), (197, 165), (185, 178), (167, 178), (153, 162), (147, 140)]]
    thing(s, "orbA", "T", "A", (43, 355), (43, 305), oval(43, 356, 46, 54), z=5.3)
    thing(s, "orbB", "U", "B", (318, 355), (318, 308), oval(319, 356, 45, 46), z=4.3)


HOP1 = dict(F=(0, 110, 34), K=(-20, 130, 54))
hurl = [key(5, "io", x=-16, squat=36, F=(10, 0, 0), K=(-20, 0, 10), pelvis=4, body=18, curl=14, head=8, A=(10, .7), T=160, B=(20, .7), U=190, drums=-6),
        key(5, "out", x=-30, squat=-90, **HOP1, pelvis=-8, body=-24, curl=-20, head=6, A=(-175, .9), T=220, B=(168, .9), U=140, drums=9, face="shout"),
        key(2, "io", squat=-98, body=-28),
        # 두 공을 머리 위에서 맞부딪혀 앞으로 내던진다
        key(3, "in", hit=True, **{**BOOM, "x": 110, "squat": 56, "F": (140, 0, 0)}, A=(-278, .97), T=60, B=(80, .97), U=100, drums=-16),
        key(2, "out", body=38, squat=64, drums=9), key(3, "io", drums=-6), key(4, "io", drums=2),
        key(5, "io", x=30, squat=10, F=(30, 20, 10), K=(0, 0, 0), pelvis=2, body=6, curl=4, head=0, A=(-340, .85), T=150, B=(34, .9), U=180, face=""), key(0, A=(20, .85)), rest(5)]
doom1 = [key(4, "io", x=-10, squat=10, body=-8, curl=-6, twist=-20, A=(-100, .7), T=200, B=(40, .8), U=170, drums=5), key(3, "out", x=-16, squat=-40, F=(0, 40, 16), K=(-10, 50, 24), body=-14, A=(-160, .8), T=220, head=8),
         key(3, "in", hit=True, x=50, squat=-16, F=(40, 26, 10), K=(-20, 36, 24), body=20, curl=6, head=-10, twist=30, A=(-272, .98), T=80, B=(-10, .85), U=180, drums=-9, face="shout"),
         key(3, "io", T=100, drums=3), key(4, "io", T=70, squat=-22, drums=-2), key(5, "io", x=10, squat=0, F=(6, 0, 0), K=(0, 0, 0), body=2, curl=0, head=0, twist=0, A=(-340, .85), T=150, B=(29, .95), face=""), key(0, A=(20, .85)), rest(4)]
charge = [key(4, "io", squat=36, K=(-16, 0, 6), body=18, curl=16, head=14, A=(30, .6), T=160, B=(10, .6), U=200, drums=-6, puff=.97), key(4, "out", hit=True, squat=-70, **{"F": (0, 70, 26), "K": (-10, 80, 36)}, body=-14, curl=-16, head=-16, A=(-120, .97), T=230, B=(120, .97), U=130, drums=9, puff=1.05, face="shout"),
          key(2, "io", drums=-7, T=200, U=160), key(2, "io", drums=7, T=240, U=120, squat=-80), key(2, "io", drums=-5, T=200, U=160), key(2, "io", drums=4, T=230, U=130),
          key(5, "io", squat=-4, F=(0, 6, 4), K=(0, 6, 4), body=0, curl=0, head=0, puff=1, A=(-40, .9), T=190, B=(40, .9), U=180, drums=0, face=""), rest(3)]
give("raijin_p1", rig, attack=loose(hurl, *DRUM), lightning="attack", hex=loose(doom1, *DRUM), cast="hex", power=loose(charge, *DRUM),
     buff=loose(swell(dict(A=(20, .6), T=170, B=(10, .6), U=190, drums=-6), dict(squat=-60, F=(0, 60, 24), K=(-10, 70, 34), A=(-150, .95), T=210, B=(150, .95), U=150, drums=9, face="shout"), drums=-3, squat=-36, F=(0, 36, 20), K=(-10, 46, 30)), *DRUM),
     debuff=loose(sink(dict(A=(-50, .85), T=200, B=(60, .85), U=160, drums=9), dict(A=(10, .8), T=150, B=(10, .8), U=200, drums=-13, squat=80)), *DRUM))


def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(118, 152), (136, 152), (162, 180), (148, 205), (132, 230), (126, 258), (106, 290), (98, 310), (78, 345), (76, 380), (62, 398), (46, 396), (26, 380), (26, 360), (44, 340), (50, 320), (50, 275), (62, 255), (72, 225), (90, 185)], (134, 188), (84, 262), (51, 366), z=5)
    limb(s, "B", [(238, 160), (256, 155), (268, 168), (290, 200), (308, 226), (306, 238), (324, 262), (346, 300), (354, 335), (362, 375), (352, 392), (334, 390), (320, 372), (312, 362), (324, 345), (316, 320), (290, 300), (276, 268), (262, 240), (266, 212), (248, 182)], (252, 186), (296, 262), (341, 368), z=4)
    drums(s, [(26, 100), (40, 84), (72, 84), (98, 100), (120, 120), (122, 150), (112, 156), (96, 176), (88, 190), (76, 210), (74, 252), (44, 254), (44, 230), (58, 228), (58, 188), (36, 170)],
          [(84, 98), (112, 58), (104, 46), (104, 34), (120, 36), (128, 56), (148, 44), (148, -2), (236, -2), (240, 52), (252, 58), (258, 48), (275, 52), (272, 66), (284, 96), (320, 96), (342, 130), (330, 180), (306, 188), (288, 178), (268, 160), (246, 150), (240, 140), (234, 118), (232, 92), (218, 80), (196, 76), (176, 82), (170, 100), (168, 118), (170, 142), (158, 158), (146, 154), (128, 90), (100, 100)],
          patch=[([(168, 20), (228, 20), (222, 38), (208, 48), (186, 48), (174, 38)], (0, 32))])
    by(s)["head"]["cut"] = [[(168, 118), (168, 92), (176, 78), (195, 72), (215, 76), (232, 90), (238, 118), (238, 140), (228, 165), (215, 186), (196, 186), (180, 172), (170, 145)]]
    thing(s, "boltA", "T", "A", (51, 366), (0, 268), [(-2, 264), (12, 268), (38, 305), (54, 342), (54, 354), (40, 358), (26, 330), (6, 290)], [(62, 398), (76, 382), (88, 425), (88, 446), (76, 430), (64, 408)], z=4.9, clone=[([(28, 318), (46, 318), (56, 352), (40, 356)], (14, 34)), ([(62, 398), (76, 384), (84, 412), (72, 418)], (-10, -24))])
    thing(s, "boltB", "U", "B", (341, 368), (402, 443), [(336, 384), (362, 370), (386, 405), (403, 444), (376, 430), (354, 406)], [(256, 270), (275, 285), (300, 310), (324, 342), (318, 358), (290, 330), (262, 300)], z=3.9, clone=[([(292, 312), (318, 342), (308, 352), (284, 326)], (28, 32))])


SPLIT = dict(A=(-40, .8), T=170, B=(70, .8), U=80)
cross = [key(4, "io", x=-20, squat=40, F=(10, 0, 0), K=(-30, 0, 12), pelvis=6, body=20, curl=12, head=4, twist=-24, A=(20, .6), T=150, B=(-10, .6), U=20, drums=-6),
         key(5, "out", x=-34, squat=-84, **HOP1, pelvis=-8, body=-22, curl=-18, head=6, twist=-30, A=(-165, .93), T=236, B=(110, .85), U=120, drums=9, face="shout"),
         # 뛰어들며 왼 번개, 이어 오른 번개로 엇갈려 벤다
         key(3, "in", arc=("T", .8), hit=True, x=90, squat=30, F=(110, 0, 0), K=(-40, 20, 30), pelvis=6, body=24, curl=8, head=-10, twist=30, A=(-286, .97), T=70, B=(150, .9), U=200, drums=-12),
         key(3, "out", squat=40, B=(168, .92), U=236, twist=34, drums=5),
         key(3, "in", arc=("U", .8), x=150, squat=70, F=(200, 0, 0), K=(0, 0, 44), body=40, curl=14, twist=-30, B=(60, .98), U=54, A=(-354, .92), T=36, drums=-14),
         key(5, "out", x=156, squat=76, body=43, U=46, drums=6),
         key(5, "io", x=50, squat=16, F=(60, 24, 10), K=(0, 0, 0), pelvis=2, body=8, curl=4, head=0, twist=0, A=(-370, .85), T=120, B=(34, .9), U=42, drums=0, face=""), key(0, A=(-10, .85)), rest(5)]
skewer = [key(5, "io", x=-16, squat=16, F=(0, 10, 4), K=(-20, 10, 10), body=-12, curl=-8, head=4, twist=30, B=(-10, .5), U=80, A=(-120, .85), T=210, drums=6), key(3, "in", hit=True, x=70, squat=-10, F=(60, 24, 10), K=(-30, 34, 30), body=20, curl=2, head=-10, twist=-34, B=(90, .99), U=90, A=(-100, .95), T=240, drums=-10, face="shout"),
          key(3, "io", U=94, drums=4), key(4, "io", U=88, drums=-2), key(5, "io", x=10, squat=0, F=(6, 0, 0), K=(0, 0, 0), body=2, curl=0, head=0, twist=0, A=(-40, .9), T=214, B=(40, .85), U=50, face="", drums=0), rest(4)]
crown = [key(4, "io", squat=36, K=(-16, 0, 6), body=18, curl=16, head=14, A=(20, .6), T=130, B=(0, .6), U=40, drums=-6), key(4, "out", hit=True, squat=-80, F=(0, 80, 28), K=(-10, 92, 38), body=-14, curl=-16, head=-18, A=(-150, .97), T=160, B=(150, .97), U=200, drums=10, puff=1.05, face="shout"),
         key(2, "io", drums=-8), key(2, "io", drums=8, squat=-90, T=168, U=192), key(2, "io", drums=-6, T=158, U=202), key(3, "io", drums=4),
         key(5, "io", squat=-4, F=(0, 6, 4), K=(0, 6, 4), body=0, curl=0, head=0, puff=1, A=(-40, .9), T=200, B=(40, .9), U=60, drums=0, face=""), rest(3)]
give("raijin_p2", rig, attack=loose(cross, *DRUM), lightning="attack", hex=loose(skewer, *DRUM), cast="hex", power=loose(crown, *DRUM),
     buff=loose(swell(dict(A=(20, .6), T=140, B=(0, .6), U=40, drums=-6), dict(squat=-64, F=(0, 64, 24), K=(-10, 74, 34), A=(-110, .97), T=240, B=(110, .97), U=110, drums=10, face="shout"), drums=-4, squat=-40, F=(0, 40, 20), K=(-10, 50, 30)), *DRUM),
     debuff=loose(sink(dict(A=(-50, .85), T=220, B=(60, .85), U=60, drums=9), dict(A=(10, .8), T=230, B=(10, .8), U=20, drums=-13, squat=80)), *DRUM))


def stride(s, split, x, hem):
    """긴 옷자락을 앞뒤로 나눠 디딘 발을 따라가게 한다. 사이는 온전한 자락이 뒤에서 채운다"""
    B = by(s)["skirt"]
    a, b = B["a"], B["b"]
    inner = [q for q in split if q[1] < hem] + [(split[-1][0], hem)]
    s["bones"].remove(B)
    s["bones"][:0] = [bone("robeK", "skirt", a, b, 60, -1, "body", [*split, (-5, split[-1][1]), (-5, split[0][1])], leg="K", mend=B.get("mend", []), clone=[weave([*inner, *[(q[0] + x, q[1]) for q in inner[::-1]]], -x - 4, 0)]),
                      bone("robeM", "skirt", a, b, 60, -1.05, copy="robeK"),
                      bone("robeF", "skirt", a, b, 60, -.9, "body", [*split, (900, split[-1][1]), (900, split[0][1])], leg="F")]


# ── 슈텐도지 (보스): 술에 취해 비틀거리다 벼락같이 친다. 독이 오르면 술기운을 뿜고, 끝내 어깨에 멘 붉은 칼을 휘두른다 ──
def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(50, 152), (88, 156), (98, 180), (96, 200), (105, 200), (105, 232), (86, 262), (82, 300), (66, 350), (50, 358), (30, 342), (6, 285), (-2, 262), (10, 230), (30, 195)], (78, 178), (32, 258), (106, 218), z=5)
    limb(s, "B", [(200, 150), (216, 152), (235, 168), (250, 215), (268, 270), (288, 318), (274, 336), (288, 350), (288, 395), (262, 424), (246, 405), (246, 380), (240, 350), (232, 320), (222, 270), (210, 210)], (216, 176), (246, 262), (264, 372), z=4)
    stride(s, [(158, 290), (160, 380), (166, 480), (172, 645)], 58, 580)
    thing(s, "jar", "T", "A", (108, 218), (138, 172), [(113, 172), (162, 172), (160, 190), (166, 240), (152, 258), (120, 258), (116, 245), (98, 232), (98, 204), (117, 192)], z=5.2)
    under(s, "robe", ([(94, 170), (166, 170), (166, 290), (94, 290)], 66, 0), ([(60, 170), (100, 170), (100, 300), (60, 300)], 132, 10))


TIPSY = dict(A=(132, .62), T=92)  # 술을 들이켠다
haymaker = [key(4, "io", x=-10, squat=16, K=(-16, 0, 0), body=-10, curl=-10, head=-18, twist=10, **TIPSY, B=(10, .9)),
            key(4, "io", x=-34, squat=34, K=(-50, 0, 0), F=(-10, 10, -8), pelvis=-4, body=-14, curl=-6, head=8, twist=26, A=(50, .6), T=140, B=(150, .6)),
            key(2, "out", x=-40, squat=40, body=-20, twist=36, B=(176, .8), face="shout"),
            # 비틀대던 몸을 통째로 실어 후려친다
            key(3, "in", hit=True, x=140, squat=76, F=(190, 0, 0), K=(0, 0, 46), pelvis=12, body=38, curl=14, head=-16, twist=-34, B=(86, .99), A=(-50, .8), T=170),
            key(3, "out", x=152, squat=82, body=42, B=(110, .97), twist=-40), key(4, "io", squat=84),
            key(5, "io", x=60, squat=30, F=(74, 20, 0), K=(20, 0, 0), pelvis=2, body=-4, curl=-4, head=8, twist=0, B=(30, .95), A=(20, .7), T=150, face=""), key(5, "io", x=10, squat=12, F=(10, 0, 0), K=(0, 0, 0), body=6, curl=2, head=-4), rest(4)]
quake = [key(4, "io", x=-10, squat=20, K=(-16, 0, 0), body=-14, curl=-12, head=-22, twist=6, **TIPSY, B=(20, .8)), key(3, "io", head=-28, body=-18, T=74, squat=26),
         key(4, "out", x=-36, squat=-60, F=(10, 80, 20), K=(-30, 90, 36), pelvis=-6, body=-24, curl=-18, head=0, twist=0, A=(-170, .9), T=190, B=(166, .95), face="shout"),
         key(2, "io", squat=-66, body=-28),
         # 뛰어올라 두 주먹과 뿔로 땅을 찍는다
         key(3, "in", hit=True, x=140, squat=126, F=(190, 0, 0), K=(20, 0, 50), pelvis=16, body=52, curl=26, head=4, A=(-306, .9), T=60, B=(40, .97), puff=.96),
         key(3, "out", squat=134, body=55), key(4, "io", squat=128, puff=1),
         key(5, "io", x=50, squat=40, F=(60, 20, 0), K=(10, 0, 0), pelvis=4, body=14, curl=8, head=0, A=(-330, .7), T=130, B=(26, .95), face=""), key(0, A=(30, .7)), key(4, "io", x=8, squat=12, F=(10, 0, 0), K=(0, 0, 0), body=4, curl=2), rest(3)]
toast = [key(4, "io", squat=24, body=8, curl=8, head=8, A=(40, .5), T=150, B=(20, .7)), key(4, "out", hit=True, squat=-4, body=-8, curl=-8, head=-12, A=(128, .97), T=170, B=(70, .7), twist=-10, face="shout"), key(4, "io", T=150, head=-6), key(4, "io", T=172, head=-14), key(4, "io", squat=10, body=0, curl=0, head=0, A=(50, .55), twist=0, B=(24, .9), T=148, face=""), rest(4)]
breathe = [key(5, "io", x=-14, squat=16, K=(-20, 0, 0), body=-14, curl=-14, head=-22, twist=8, **TIPSY, B=(-20, .8), puff=1.05),
           # 머금은 술을 안개처럼 뿜는다
           key(3, "in", hit=True, x=50, squat=40, F=(80, 0, 0), K=(-20, 0, 20), pelvis=6, body=28, curl=16, head=16, twist=-10, A=(-10, .7), T=130, B=(-60, .9), puff=.93, face="shout"),
           key(3, "io", head=4, body=24), key(3, "io", head=22, body=30), key(3, "io", head=8), key(4, "io", x=6, squat=12, F=(8, 0, 0), K=(0, 0, 0), pelvis=0, body=4, curl=2, head=0, twist=0, puff=1, B=(24, .95), A=(30, .6), T=144, face=""), rest(3)]
guzzle = [key(3, "io", squat=20, body=8, curl=6, head=6, A=(50, .5), B=(20, .7)), key(4, "out", squat=10, body=-14, curl=-14, head=-26, A=(140, .7), T=66, B=(-20, .8)), key(3, "io", head=-32, T=56, puff=1.03),
          key(3, "out", hit=True, squat=40, F=(24, 0, 0), K=(-24, 0, 0), body=6, curl=-10, head=-14, A=(-100, .95), T=200, B=(104, .97), puff=1.07, face="shout"), key(3, "io", head=-6, squat=46), key(3, "io", head=-16, squat=40), key(4, "io", squat=12, F=(0, 0, 0), K=(0, 0, 0), body=0, curl=0, head=0, puff=1, A=(10, .7), T=150, B=(26, .95), face=""), rest(3)]
drunk = dict(buff=swell(dict(A=(40, .5), T=146, B=(20, .7)), dict(A=(-90, .95), T=190, B=(96, .97), face="shout", F=(20, 0, 0), K=(-20, 0, 0)), head=-14),
             debuff=[key(3, "out", x=-20, squat=20, body=-12, curl=-8, head=-16, A=(10, .7), T=130, B=(50, .9), face="pain"), key(4, "io", x=20, squat=40, F=(50, 0, 0), body=16, curl=10, head=20, twist=16, B=(-20, .9)), key(4, "io", x=-30, squat=80, F=(40, 0, 0), K=(-60, 0, 30), body=24, curl=26, head=34, twist=-10, A=(20, .8), T=110, B=(30, .8)), key(4, "io", head=38, squat=84), rest(6)])
give("shuten_doji", rig, attack=haymaker, blunt="attack", blunt_strong=quake, cast=toast, hex=breathe, power=guzzle, **drunk)


def rig(s):
    s["keep_hold"] = True
    limb(s, "A", [(62, 152), (100, 156), (118, 180), (118, 200), (126, 206), (126, 240), (112, 262), (106, 300), (90, 350), (76, 362), (56, 345), (32, 290), (24, 262), (34, 225), (50, 195), (62, 180)], (100, 178), (56, 258), (130, 222), z=5)
    limb(s, "B", [(222, 152), (240, 158), (262, 180), (272, 215), (285, 232), (300, 240), (318, 235), (318, 224), (330, 222), (338, 232), (345, 222), (355, 240), (354, 258), (336, 280), (318, 295), (322, 330), (316, 368), (298, 374), (270, 345), (262, 310), (250, 270), (238, 220)], (234, 178), (276, 282), (336, 244), z=4)
    ROD = Rod((262, 204), (236, 230), (172, 286), (118, 338), (60, 396), (8, 456))
    B = by(s)
    B["skirt"]["mend"] = [ROD.strip(130, 215, 15)]
    stride(s, [(184, 290), (184, 380), (188, 480), (192, 645)], 58, 582)
    s["bones"].append(bone("sheath", "skirt", (170, 290), (170, 294), 1, 2, "body", ROD.strip(-6, ROD.L + 8, 13), oval(168, 286, 14, 20, -40)))
    B["armB"]["clone"] = [weave([(218, 152), (262, 160), (290, 232), (276, 320), (240, 270)], -186, 62)]
    thing(s, "jar", "T", "A", (132, 222), (162, 172), [(138, 172), (185, 172), (183, 190), (190, 240), (176, 258), (146, 260), (140, 245), (120, 234), (120, 204), (138, 192)], z=5.2)
    B["smoke"].update(role="wing", up="foreA", a=(134, 220), b=(300, 60), r=2, z=5.1, cut=[[(152, 181), (153, 172), (165, 163), (178, 155), (200, 158), (218, 163), (232, 156), (238, 138), (245, 110), (262, 98), (268, 60), (300, 42), (312, 40), (328, 60), (330, 110), (312, 128), (316, 160), (300, 170), (262, 174), (250, 184), (238, 190), (228, 190), (214, 184), (200, 172), (186, 168), (174, 176)]])
    B["smoke"]["keep"] = [outside(B["smoke"]["cut"][0])]
    s["bones"].append(bone("swirl", "cloth", (290, 226), (320, 172), 3, 3.9, "foreB", [(280, 226), (284, 200), (303, 178), (318, 167), (340, 174), (347, 205), (330, 222), (316, 214), (326, 204), (318, 190), (300, 196), (296, 214), (312, 226), (288, 236)]))
    under(s, "robe", ([(92, 172), (182, 172), (182, 292), (92, 292)], 14, 250), ([(180, 184), (262, 184), (250, 292), (180, 292)], -60, 250))


STEAM = ("smoke", "A", (100, 178), (56, 258), (130, 222))
FUME = ("smoke", "swirl")
venom = [key(4, "io", x=-16, squat=30, K=(-30, 0, 0), body=14, curl=10, head=6, twist=20, A=(40, .5), T=150, B=(20, .7), smoke=-16, swirl=-10),
         key(4, "out", x=-34, squat=-10, K=(-40, 0, 14), pelvis=-6, body=-20, curl=-14, head=4, twist=34, B=(170, .85), A=(60, .6), T=160, smoke=-34, swirl=30, face="shout"),
         key(2, "io", x=-38, body=-24, B=(184, .8)),
         # 손톱으로 할퀴어 내린 뒤 술기운을 채찍처럼 후려친다
         key(3, "in", hit=True, x=130, squat=70, F=(180, 0, 0), K=(-10, 0, 44), pelvis=12, body=36, curl=12, head=-14, twist=-36, B=(64, .99), A=(-60, .85), T=190, smoke=-50, swirl=-60),
         key(3, "out", squat=76, body=39, B=(40, .97), smoke=-20),
         key(3, "in", x=150, body=30, twist=30, A=(80, .97), T=110, smoke=60, B=(-20, .8), swirl=0), key(4, "out", smoke=76, T=100), key(5, "io", x=50, squat=26, F=(60, 20, 0), K=(0, 0, 0), pelvis=2, body=6, curl=4, head=0, twist=0, A=(40, .6), T=146, B=(70, .7), smoke=10, face=""), rest(5)]
fumes = [key(5, "io", x=-14, squat=16, K=(-20, 0, 0), body=-10, curl=-10, head=-16, twist=-16, A=(110, .5), T=170, B=(110, .6), smoke=-30, swirl=16, puff=1.04),
         key(3, "in", hit=True, x=50, squat=40, F=(80, 0, 0), K=(-20, 0, 20), pelvis=6, body=24, curl=12, head=8, twist=26, A=(84, .97), T=104, B=(130, .8), smoke=20, swirl=-20, puff=.95, face="shout"),
         key(4, "io", smoke=44, head=14), key(4, "io", smoke=16, head=4), key(4, "io", x=6, squat=12, F=(8, 0, 0), K=(0, 0, 0), pelvis=0, body=4, curl=2, head=0, twist=0, puff=1, A=(44, .5), T=147, B=(76, .75), smoke=0, swirl=0, face=""), rest(4)]
gulp = [key(3, "io", squat=20, body=8, curl=6, head=6, B=(60, .6), smoke=-10), key(4, "out", squat=10, body=-14, curl=-14, head=-24, A=(140, .62), T=84, B=(30, .7), smoke=-40, swirl=20),
        key(3, "out", hit=True, squat=44, F=(24, 0, 0), K=(-24, 0, 0), body=4, curl=-10, head=-14, A=(-80, .9), T=170, B=(120, .97), smoke=30, swirl=-30, puff=1.07, face="shout"), key(3, "io", head=-6, smoke=-14), key(3, "io", head=-16, smoke=24), key(4, "io", squat=12, F=(0, 0, 0), K=(0, 0, 0), body=0, curl=0, head=0, puff=1, A=(30, .6), T=147, B=(76, .75), smoke=0, swirl=0, face=""), rest(3)]
give("shuten_doji_p1", rig, attack=loose(hang(venom, *STEAM), *FUME), blunt="attack", hex=loose(hang(fumes, *STEAM), *FUME), cast="hex", power=loose(hang(gulp, *STEAM), *FUME),
     buff=loose(hang(swell(dict(A=(40, .5), T=150, B=(60, .6), smoke=-20), dict(A=(-80, .92), T=180, B=(110, .97), face="shout", F=(20, 0, 0), K=(-20, 0, 0), smoke=36, swirl=-24), smoke=10, A=(20, .6), B=(80, .8), T=150), *STEAM), *FUME),
     debuff=loose(hang([key(3, "out", x=-20, squat=20, body=-12, curl=-8, head=-16, A=(20, .6), T=130, B=(100, .8), smoke=20, face="pain"), key(4, "io", x=20, squat=40, F=(50, 0, 0), body=16, curl=10, head=20, twist=16, B=(20, .9), smoke=-20), key(4, "io", x=-30, squat=80, F=(40, 0, 0), K=(-60, 0, 30), body=24, curl=26, head=34, twist=-10, A=(20, .8), T=110, B=(40, .8), smoke=36), key(4, "io", head=38, squat=84), key(4, "io", squat=30, head=10, body=8), rest(3)], *STEAM), *FUME))


def rig(s):
    s["keep_hold"] = True
    drop(s, "toolA")
    limb(s, "A", [(128, 182), (160, 180), (174, 196), (166, 230), (152, 262), (150, 285), (126, 296), (124, 335), (142, 350), (136, 372), (138, 392), (120, 395), (104, 375), (102, 350), (94, 338), (84, 354), (40, 364), (36, 320), (60, 280), (84, 262), (98, 250), (100, 225), (112, 200)], (148, 208), (110, 288), (124, 366), z=4.4)
    limb(s, "B", [(262, 205), (285, 212), (300, 235), (302, 262), (304, 205), (296, 188), (310, 181), (330, 183), (342, 195), (332, 215), (332, 275), (336, 285), (346, 310), (330, 300), (352, 350), (320, 330), (305, 310), (305, 340), (275, 325), (268, 290), (258, 260), (250, 225)], (264, 222), (312, 288), (322, 196), z=4)
    by(s)["head"]["cut"] = [[(74, -2), (348, -2), (348, 118), (330, 150), (290, 160), (272, 150), (240, 150), (234, 180), (220, 194), (192, 194), (176, 170), (172, 146), (100, 150), (94, 118), (74, 80)]]
    BLADE = [(48, 171), (62, 156), (120, 157), (190, 162), (296, 172), (306, 176), (376, 197), (376, 220), (334, 211), (304, 209), (288, 207), (255, 191), (190, 177), (120, 173)]
    CASE = Rod((240, 303), (262, 335), (302, 388), (358, 460))
    s["bones"].append(bone("sheath", "skirt", (246, 325), (246, 329), 1, .5, "body", CASE.strip(-4, CASE.L + 4, 14)))
    thing(s, "gourd", "U", "A", (126, 366), (100, 404), [(142, 352), (160, 342), (171, 344), (168, 356), (155, 364), (152, 386), (138, 392), (132, 404), (130, 432), (120, 442), (92, 440), (66, 418), (60, 392), (72, 372), (92, 366), (108, 372), (122, 394), (138, 390), (136, 372)], z=4.3)
    thing(s, "sword", "T", "B", (322, 196), (54, 166), [(50, 169), (62, 158), (120, 159), (190, 164), (192, 175), (120, 171)], [(230, 170), (262, 175), (296, 185), (294, 196), (255, 189), (232, 183)], [(290, 174), (303, 178), (303, 207), (290, 205)], [(334, 193), (374, 200), (374, 217), (334, 209)], z=2.95, keep=[outside(BLADE)],
          clone=[weave([(186, 162), (234, 169), (234, 184), (186, 176)], -46, -5), ([(338, 193), (372, 199), (372, 214), (338, 209)], (-34, -5))])
    s["bones"] += [bone("flameA", "cloth", (108, 225), (50, 90), 2, -3, "body", [(18, 180), (20, 150), (40, 90), (60, 74), (90, 74), (118, 62), (120, 72), (100, 84), (92, 120), (80, 130), (100, 150), (130, 158), (60, 158), (52, 168), (110, 173), (130, 188), (112, 200), (100, 224), (98, 246), (70, 226), (40, 212)]),
                   bone("tailA", "cloth", (92, 255), (40, 460), 2, -.4, "body", [(-2, 280), (20, 250), (60, 244), (98, 250), (92, 262), (60, 266), (40, 290), (28, 310), (20, 340), (36, 380), (50, 420), (60, 450), (100, 480), (140, 500), (168, 530), (176, 570), (158, 592), (162, 560), (140, 520), (100, 502), (36, 482), (32, 400), (2, 340)]),
                   bone("tailB", "cloth", (306, 410), (385, 240), 2, -3, "body", [(302, 360), (315, 345), (338, 350), (345, 370), (360, 330), (386, 270), (382, 220), (348, 158), (372, 168), (400, 230), (400, 300), (388, 330), (388, 402), (340, 422), (300, 434), (298, 412), (330, 395), (310, 385)])]
    for n in ("flameA", "tailA", "tailB"):
        by(s)[n]["keep"] = [outside(by(s)[n]["cut"][0])]
    by(s)["shinA"]["clone"] = [weave([(96, 470), (180, 480), (180, 560), (96, 540)], 128, 4)]
    by(s)["thighB"]["clone"] = [weave([(240, 330), (330, 330), (330, 470), (240, 470)], -90, 20)]
    s["bones"].sort(key=lambda b: b["name"] == "sword")


AURA = ("flameA", "tailA", "tailB")
DRAWN = dict(z={"sword": 3.95})  # 어깨 뒤의 칼을 몸 앞으로
cleave = [key(4, "io", x=-18, squat=50, K=(-40, 0, 0), F=(10, 0, 0), pelvis=6, body=18, curl=10, head=4, twist=24, B=(120, .6), T=250, A=(20, .8), U=330, flameA=-10, tailA=-10, tailB=10),
          key(4, "out", x=-36, squat=-20, F=(0, 40, 0), K=(-40, 0, 20), pelvis=-6, body=-22, curl=-14, head=8, twist=14, B=(154, .82), T=242, A=(-70, .85), U=290, flameA=24, tailA=6, tailB=-20, face="shout", **DRAWN),
          key(2, "io", x=-40, body=-26, T=250),
          key(3, "in", arc=("T", 1), hit=True, x=150, squat=90, F=(210, 0, 0), K=(-10, 0, 50), pelvis=14, body=42, curl=14, head=-16, twist=-26, B=(58, .98), T=46, A=(-90, .9), U=280, flameA=-30, tailA=-30, tailB=30),
          key(4, "out", x=158, squat=96, body=45, T=36, tailA=6),
          # 되받아 올려 벤다
          key(3, "in", arc=("T", .8), x=170, squat=50, body=8, curl=-4, head=-4, twist=10, B=(130, .9), T=140, tailB=-20, flameA=20), key(4, "out", body=2, T=158, B=(136, .88)),
          key(5, "io", x=60, squat=24, F=(76, 20, 0), K=(0, 0, 0), pelvis=2, body=4, curl=2, head=0, twist=0, B=(150, .7), T=230, A=(-10, .9), U=324, tailB=0, flameA=0, tailA=0, face=""), key(3, "io", z={}, T=258, B=(120, .5), x=16, F=(16, 0, 0)), rest(3)]
menace = [key(4, "io", x=-10, squat=20, body=-8, curl=-6, twist=10, B=(140, .7), T=230, A=(10, .8), U=330, tailA=10, **DRAWN), key(4, "out", hit=True, x=40, squat=46, F=(70, 0, 0), K=(-26, 0, 14), pelvis=4, body=14, curl=4, head=-8, twist=-24, B=(92, .98), T=96, A=(-60, .85), U=300, flameA=-20, tailA=-16, tailB=20, face="shout"),
          key(4, "io", T=90, tailB=8), key(4, "io", T=94, tailB=20, tailA=-6), key(4, "io", x=10, squat=16, F=(12, 0, 0), K=(0, 0, 0), body=2, curl=0, head=0, twist=0, B=(150, .7), T=220, A=(-10, .9), U=324, tailA=0, tailB=0, flameA=0, face=""), key(2, "io", z={}, T=258, B=(120, .5)), rest(3)]
rage = [key(4, "io", squat=60, K=(-30, 0, 10), F=(16, 0, 0), body=20, curl=18, head=16, B=(110, .5), T=250, A=(20, .7), U=334, flameA=-16, tailA=-16, tailB=16), key(4, "out", hit=True, squat=20, F=(26, 0, 0), K=(-26, 0, 0), body=-12, curl=-14, head=-18, B=(150, .8), T=196, A=(-110, .92), U=270, flameA=30, tailA=8, tailB=-34, puff=1.05, face="shout", **DRAWN),
        key(3, "io", flameA=14, tailA=14, tailB=-14, head=-12), key(3, "io", flameA=32, tailA=12, tailB=-36, head=-20), key(4, "io", squat=10, F=(0, 0, 0), K=(0, 0, 0), body=0, curl=0, head=0, puff=1, B=(150, .7), T=230, A=(-10, .9), U=324, flameA=6, tailA=6, tailB=-6, face=""), key(2, "io", z={}, T=258, B=(120, .5)), rest(3)]
give("shuten_doji_p2", rig, attack=loose(cleave, *AURA), blunt="attack", hex=loose(menace, *AURA), cast="hex", power=loose(rage, *AURA),
     buff=loose(swell(dict(B=(110, .5), T=256, A=(20, .6), U=334, flameA=-14, tailA=-14, tailB=14), dict(B=(120, .6), T=250, A=(120, .85), U=380, flameA=30, tailA=8, tailB=-30, face="shout", F=(20, 0, 0), K=(-20, 0, 0)), flameA=10, tailB=-8, U=330, A=(-10, .9)), *AURA),
     debuff=loose(sink(dict(B=(130, .5), T=250, A=(-30, .85), U=320, flameA=20, tailB=20), dict(B=(60, .7), T=20, A=(10, .85), U=340, flameA=-40, tailA=-20, tailB=40, z={"sword": 3.95}), z={}, B=(110, .5), T=240, squat=40, body=10, curl=8, head=10), *AURA))


# ── 야마타노오로치 (보스): 똬리 위로 여러 목이 물결친다. 머리들이 차례로 튀어 나가 문다 ──
def orochi(s, kx=1.0, ky=1.0, gape=False):
    """왼쪽 다섯 머리는 앞에서부터 겹쳐 있고 오른쪽 넷은 부채처럼 벌어져 있다"""
    f = lambda p: (round(p[0] * kx), round(p[1] * ky))
    P = lambda *q: [f(p) for p in q]
    C = lambda t, dx, dy: ([(round(x), round(y)) for x, y in P(*t)], (round(dx * kx), round(dy * ky)))  # t 의 비늘을 (dx, dy) 만큼 옮긴다
    s["face"] = {}
    s["trunk"] = (f((195, 420)), f((195, 570)), 62)
    ground = next(b for b in s["bones"] if b["role"] == "ground")
    ground["cut"] = [P((-5, 645), (-5, 540), (40, 500), (60, 488), (156, 493), (158, 520), (150, 545), (140, 570), (150, 600), (190, 622), (190, 645)), P((241, 522), (252, 490), (300, 495), (362, 560), (362, 625), (200, 625), (205, 610), (225, 590), (238, 550))]
    chest = P((62, 130), (62, 230), (98, 310), (118, 344), (228, 344), (236, 300), (240, 200), (215, 120), (190, 60), (110, 60))
    s["bones"] = [ground, bone("spine0", "spine", f((195, 430)), f((180, 320)), 46, 1, "body", P((95, 270), (150, 230), (236, 230), (240, 330), (224, 360), (246, 440), (246, 462), (150, 462), (150, 420), (118, 340), (105, 305))),
                  bone("spine1", "spine", f((180, 320)), f((165, 180)), 44, .9, "spine0", chest,
                       clone=[C(((158, 390), (232, 390), (238, 490), (158, 490)), -34, -150), C(((158, 390), (232, 390), (238, 490), (158, 490)), -20, -110), C(((158, 400), (232, 400), (238, 490), (158, 490)), -40, -230), C(((158, 400), (232, 400), (238, 490), (158, 490)), -30, -300)])]
    N = lambda n, a, j, tip, z, up, skull, *throat, **k: neck(s, n, f(a), f(j), f(tip), 24, z, up, P(*skull), *[P(*t) for t in throat], **k)
    N("1", (138, 95), (132, 22), (186, 32), 1.5, "spine1", ((132, 6), (150, -1), (175, 6), (193, 24), (192, 40), (165, 40), (146, 38), (134, 28)), ((118, 50), (118, 28), (126, 8), (140, -1), (152, 2), (138, 24), (148, 38), (156, 40), (152, 52)))
    N("6", (178, 150), (188, 42), (242, 56), 1.4, "spine1", ((190, 30), (200, 21), (225, 22), (246, 42), (248, 62), (232, 65), (210, 63), (192, 59), (186, 46)), ((156, 50), (168, 36), (182, 25), (198, 21), (192, 58), (186, 66), (180, 85), (182, 105), (188, 140), (174, 140), (168, 118), (178, 100), (176, 80), (160, 56)))
    N("7", (188, 150), (212, 92), (282, 120), 1.7, "spine1", ((230, 82), (250, 73), (268, 80), (286, 104), (288, 126), (270, 130), (250, 120), (232, 108)), ((182, 138), (184, 110), (195, 90), (215, 76), (240, 71), (252, 74), (232, 84), (232, 104), (215, 114), (205, 124), (200, 134)))
    N("8", (190, 320), (198, 143), (278, 172), 2.0, "spine0", ((222, 140), (240, 128), (264, 134), (282, 160), (284, 180), (268, 184), (245, 172), (226, 160)), ((165, 180), (172, 150), (186, 132), (205, 125), (230, 124), (244, 129), (222, 142), (224, 160), (210, 164), (200, 172), (192, 190), (196, 250), (205, 320), (200, 345), (180, 345), (172, 300), (165, 240)))
    N("9", (216, 330), (222, 190), (276, 248), 2.3, "spine0", ((237, 205), (248, 188), (264, 194), (284, 225), (286, 250), (272, 256), (255, 248), (240, 225)), ((190, 210), (195, 190), (210, 173), (235, 170), (254, 178), (250, 190), (237, 203), (240, 224), (226, 208), (218, 225), (224, 260), (234, 290), (232, 330), (222, 360), (206, 350), (208, 320), (204, 270), (192, 230)))
    N("2", (126, 150), (124, 65), (175, 98), 2.6, "spine1", ((130, 62), (145, 50), (160, 57), (178, 80), (179, 102), (165, 106), (145, 98), (130, 84)), ((100, 106), (100, 75), (110, 53), (126, 45), (146, 45), (152, 54), (132, 62), (130, 84), (142, 97), (160, 106), (150, 112), (130, 103), (110, 107)))
    N("3", (122, 210), (116, 118), (175, 150), 2.9, "spine1", ((127, 120), (145, 105), (160, 108), (180, 132), (180, 154), (165, 157), (145, 148), (128, 138)), ((90, 164), (89, 130), (100, 107), (118, 98), (140, 98), (152, 106), (128, 118), (126, 138), (145, 150), (167, 158), (167, 168), (135, 163), (110, 157)))
    N("4", (118, 280), (108, 175), (170, 214), 3.2, "spine0", ((122, 175), (140, 164), (158, 172), (175, 200), (174, 218), (155, 220), (135, 208), (122, 195)), ((84, 220), (80, 190), (87, 167), (105, 156), (128, 155), (147, 163), (122, 174), (120, 195), (135, 210), (155, 221), (162, 226), (140, 219), (120, 206), (100, 206)))
    N("5", (150, 345), (103, 226), (168, 270), 3.5, "spine0", ((118, 232), (130, 214), (148, 220), (168, 245), (174, 262), (167, 275), (145, 268), (125, 252)), ((84, 264), (81, 235), (89, 214), (108, 204), (130, 205), (144, 213), (120, 228), (118, 250), (128, 262), (140, 290), (165, 330), (175, 352), (140, 352), (118, 325), (98, 300)))
    B = by(s)
    for n, t, dx, dy in (("neck1", ((104, 64), (128, 64), (128, 104), (104, 104)), 17, -18), ("neck2", ((94, 116), (122, 116), (122, 158), (94, 158)), 10, -16), ("neck3", ((86, 174), (118, 174), (118, 206), (86, 206)), 6, -14), ("neck4", ((86, 224), (116, 224), (120, 270), (90, 270)), 2, -12)):
        B[n]["clone"] = [C(t, dx, dy), C(t, dx + 2, dy + 34)]  # 앞의 목에 가린 밑동
    if gape:
        for n, *t in (("head8", (200, 126), (245, 122), (276, 134), (278, 160), (262, 200), (244, 196), (232, 176), (226, 150)), ("head3", (122, 112), (160, 104), (178, 122), (176, 140), (164, 172), (150, 172), (138, 158), (130, 138)), ("head9", (240, 205), (285, 232), (285, 250), (268, 266), (256, 262), (246, 236)), ("head5", (128, 250), (170, 262), (166, 284), (150, 290), (138, 276))):
            B[n]["cut"].append(P(*t))


def flank(s, k=1.0):
    """옆으로 더 돋은 여섯 머리"""
    P = lambda q: [(round(x * k), round(y)) for x, y in q]
    for n, a, j, tip, up, skull, throat in (
            ("A", (112, 145), (72, 100), (24, 100), "spine1", ((18, 92), (40, 83), (62, 87), (70, 100), (62, 116), (66, 134), (46, 141), (20, 137), (22, 127), (46, 126), (50, 112), (22, 107)), ((62, 86), (85, 91), (102, 112), (102, 146), (84, 143), (76, 124), (64, 116), (70, 100))),
            ("B", (108, 172), (52, 155), (4, 176), "spine1", ((-2, 165), (14, 147), (38, 140), (52, 150), (48, 166), (28, 181), (8, 188), (-2, 180)), ((38, 140), (62, 136), (90, 145), (92, 182), (78, 176), (60, 169), (46, 168), (52, 150))),
            ("C", (104, 200), (55, 198), (28, 244), "spine1", ((16, 226), (28, 203), (46, 191), (56, 204), (56, 222), (48, 252), (36, 252), (18, 238)), ((44, 193), (60, 177), (80, 169), (88, 206), (68, 208), (56, 221), (54, 202))),
            ("D", (222, 160), (285, 138), (338, 134), "spine1", ((285, 128), (300, 119), (322, 121), (340, 130), (338, 142), (320, 141), (305, 146), (290, 143)), ((245, 127), (265, 127), (290, 129), (290, 145), (300, 152), (290, 160), (275, 150), (260, 140))),
            ("F", (232, 190), (284, 190), (328, 222), "spine1", ((282, 190), (300, 187), (320, 199), (334, 216), (330, 226), (312, 215), (308, 238), (294, 238), (288, 215)), ((256, 166), (275, 163), (297, 175), (304, 188), (288, 200), (284, 214), (278, 196), (262, 182)))):
        neck(s, n, *P((a, j, tip)), 20, .5 if n != "C" else .6, up, P(skull), P(throat), rh=14)
    B, scales = by(s), P([(165, 422), (212, 418), (215, 444), (166, 450)])
    B["neckD"]["clone"] = [(scales, (round(53 * k), -283)), (scales, (round(28 * k), -276))]  # 앞의 머리에 가린 목
    B["neckF"]["clone"] = [(scales, (round(58 * k), -244))]
    s["bones"].append(bone("headE", "head", *P(((292, 152), (342, 162))), 14, .55, "neckD", P([(290, 149), (305, 146), (330, 149), (346, 158), (344, 167), (322, 167), (328, 186), (318, 191), (308, 178), (295, 166)])))


ORO = tuple("neck" + c for c in "123456789") + ("spine0", "spine1")


def serpent(more=(), w=1.0):
    """오로치 셋이 나눠 쓰는 동작. more 는 옆으로 더 돋은 목, w 는 사나움"""
    names = ORO + tuple("neck" + c for c in more)
    L, R, X = "12345", "6789", more
    S = lambda keys: loose(keys, *names)

    def fan(l, r, x=0, wave=0, at=0):
        """왼목 l, 오른목 r, 옆목 x 만큼 휘고, 목마다 wave 만큼 엇갈린다"""
        out = {}
        for g, v in ((L, l), (R, r), (X, x)):
            for i, c in enumerate(g):
                side = -1 if g is X and c in "ABC" else 1
                out["neck" + c] = (v * side + wave * math.sin(i * 1.7 + at + (0 if g is L else 1.3))) * w
        return out
    snap = lambda s_, *on: {("neck" + c): v * w for c, v in on}
    bite = S([key(5, "io", x=-14, puff=.96, body=-6, curl=-3, spine0=-8, spine1=-8, head=10, **fan(-9, -12, -8, 4)),
              key(3, "io", x=-22, puff=.95, body=-9, spine0=-12, spine1=-10, head=14, **fan(-13, -17, -12, 5, 1)),
              # 오른쪽 머리들이 먼저, 이어 앞쪽 머리들이 물어뜯는다
              key(3, "in", hit=True, x=70, puff=.95, body=11, curl=3, spine0=12, spine1=9, head=-24, **fan(-8, 24, 14, 5, 2)),
              key(3, "in", x=84, body=14, spine0=14, spine1=13, head=-20, **fan(17, 8, 4, 5, 3)),
              key(3, "in", x=92, body=15, head=-26, **fan(6, 26, 18, 7, 4)),
              key(4, "io", x=88, body=13, head=-14, **fan(14, 14, 8, 6, 5)), key(5, "io", x=20, puff=.99, body=2, curl=0, spine0=1, spine1=1, head=0, **fan(-3, -3, 0, 4, 6)), rest(5)])
    maul = S([key(5, "io", x=-10, puff=.93, body=5, curl=2, spine0=6, spine1=6, head=10, **fan(8, 10, 8, 5)),
              key(5, "out", x=-40, puff=1.05, body=-12, curl=-4, spine0=-13, spine1=-12, head=16, **fan(-16, -22, -16, 6, 1)),
              key(3, "io", x=-46, body=-15, **fan(-19, -26, -20, 7, 2)),
              key(3, "in", hit=True, x=110, puff=.92, body=19, curl=6, spine0=17, spine1=15, head=-34, **fan(17, 26, 18, 4, 3)),
              key(3, "out", x=118, body=21, head=-14, **fan(6, 10, 4, 9, 4)), key(3, "in", x=122, head=-32, **fan(19, 28, 20, 6, 5)), key(4, "io", head=-16, body=16, **fan(9, 12, 6, 8, 6)),
              key(5, "io", x=26, puff=.98, body=4, curl=0, spine0=2, spine1=2, head=0, **fan(-3, -3, 0, 5, 7)), rest(5)])
    flame = S([key(5, "io", x=-16, puff=1.0, body=-7, curl=-3, spine0=-9, spine1=-9, head=6, **fan(-10, -14, -10, 3)),
               key(5, "io", x=-26, puff=1.06, body=-11, spine0=-13, head=12, **fan(-14, -20, -14, 3, 1)),
               key(3, "in", hit=True, x=50, puff=.92, body=11, curl=3, spine0=11, spine1=9, head=-28, **fan(10, 18, 12, 3, 2)),
               # 불길을 뿜는 동안 목들이 부채처럼 훑는다
               key(3, "io", head=-20, **fan(16, 10, 18, 5, 3)), key(3, "io", head=-30, **fan(6, 24, 6, 5, 4)), key(3, "io", head=-20, **fan(16, 12, 16, 5, 5)),
               key(5, "io", x=12, puff=.99, body=2, curl=0, spine0=1, spine1=1, head=0, **fan(-2, -2, 0, 4, 6)), rest(5)])
    gaze = S([key(4, "io", body=-3, spine0=-4, head=6, **fan(-6, -6, -6, 10, 0)), key(4, "io", hit=True, x=16, body=5, spine0=5, spine1=4, head=-8, **fan(4, 8, 6, 12, 2.4)), key(4, "io", body=2, head=6, **fan(0, 2, -4, 13, 4.6)), key(4, "io", body=4, head=-6, **fan(4, 5, 5, 11, 6.8)), key(4, "io", x=2, body=0, spine0=0, spine1=0, head=0, **fan(0, 0, 0, 5, 8.6)), rest(4)])
    roar = S([key(4, "io", puff=.92, body=6, curl=3, spine0=7, spine1=6, head=12, **fan(12, 12, 10, 4)), key(4, "out", hit=True, puff=1.06, body=-6, curl=-3, spine0=-8, spine1=-7, head=-18, **fan(-16, 18, 20, 5, 1)),
              key(3, "io", head=-10, **fan(-12, 14, 14, 9, 2)), key(3, "io", head=-20, **fan(-17, 20, 22, 7, 3.5)), key(4, "io", puff=1, body=0, curl=0, spine0=0, spine1=0, head=0, **fan(-2, 2, 2, 4, 5)), rest(4)])
    rise = S([key(4, "io", puff=.92, body=4, spine0=6, spine1=5, head=10, **fan(10, 10, 8, 5)), key(4, "out", puff=1.06, body=-3, spine0=-5, spine1=-5, head=-12, **fan(-12, 12, 16, 8, 1)), key(6, "io", puff=1.03, head=-6, **fan(-8, 9, 10, 9, 3)), key(2, "io", puff=1.01, body=0, spine0=0, spine1=0, head=0, **fan(-3, 3, 3, 4, 4)), rest(3)])
    fall = S([key(3, "out", x=-14, puff=.98, body=-7, spine0=-8, spine1=-6, head=-12, **fan(-10, -14, -10, 7)), key(6, "io", x=0, puff=.88, body=13, curl=6, spine0=15, spine1=14, head=20, **fan(18, 28, -16, 6, 1)), key(6, "io", puff=.87, head=26, **fan(20, 32, -20, 5, 2)), key(3, "io", puff=.96, body=4, curl=1, spine0=4, spine1=4, head=6, **fan(4, 6, -2, 4, 3)), rest(4)])
    return dict(attack=bite, bite_attack="attack", bite_attack_strong=maul, fire=flame, hex=gaze, cast="hex", power=roar, buff=rise, debuff=fall)


def rig(s):
    orochi(s)
    behind(s)


give("yamata_no_orochi", rig, **serpent())


def rig(s):
    orochi(s, .982, .99)
    flank(s)
    behind(s)


give("yamata_no_orochi_p1", rig, **serpent("ABCDF", 1.12))


def rig(s):
    orochi(s, .966, .978, gape=True)
    flank(s, .985)
    behind(s)


give("yamata_no_orochi_p2", rig, **serpent("ABCDF", 1.25))
