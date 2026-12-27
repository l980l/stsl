"""관절을 손으로 준 캐릭터. 좌표는 build.prepare 그림의 픽셀 (높이 640 안팎).

man(...)  자세 인식 대신 쓸 사람 관절. rig(...) 사람 꼴이 아닌 몸.
공통 값: aura 후광·연기가 팔에 딸려 가지 않게, robe 긴 옷(다리를 나누지 않음), hold 손에 든 것, still 자리에 붙은 몸, bend 허리를 굽히는 정도
"""


def man(neck, head, root, armR, armL, hips=None, knees=None, feet=None, **o):
    at = {"neck_1_joint": neck, "head_joint": head, "root": root}
    for s, arm in (("right", armR), ("left", armL)):
        if arm:
            at |= {s + "_shoulder_1_joint": arm[:2], s + "_forearm_joint": arm[2:4], s + "_hand_joint": arm[4:6]}
    for i, s in enumerate(("right", "left")):
        if hips:
            at |= {s + "_upLeg_joint": hips[i], s + "_leg_joint": knees[i], s + "_foot_joint": feet[i]}
    return {"at": at, "only": True, **o}


def bone(role, z, ax, ay, bx, by, r, up="body", **k):
    return [dict(role=role, a=(ax, ay), b=(bx, by), r=r, z=z, up=up, **k)]


head = lambda *a, z=3, **k: bone("head", z, *a, **k)
wing = lambda *a, z=-3, **k: bone("wing", z, *a, **k)
tail = lambda *a, z=-2, **k: bone("tail", z, *a, **k)
limb = lambda *a, z=-1, **k: bone("limb", z, *a, **k)
cloth = lambda *a, z=-2, **k: bone("cloth", z, *a, **k)
ground = lambda *a, z=-4, **k: bone("ground", z, *a, up="root", **k)


def arm(sx, sy, ex, ey, hx, hy, r, z=5, up="body", hold=(), **k):
    return [dict(role="arm", a=(sx, sy), b=(ex, ey), r=r, z=z, up=up, **k), dict(role="fore", a=(ex, ey), b=(hx, hy), r=r * .9, z=z + .5, up=-1, hold=list(hold), **k)]


def leg(hx, hy, kx, ky, fx, fy, r, z=-1):
    return [dict(role="thigh", a=(hx, hy), b=(kx, ky), r=r, z=z, up="body"), dict(role="shin", a=(kx, ky), b=(fx, fy), r=r * .85, z=z + .1, up=-1),
            dict(role="foot", a=(fx, fy), b=(fx + 4, fy + r * .6), r=r * .85, z=z + .2, up=-1)]


def skirt(x, y, r, z=-1):
    return [dict(role="skirt", a=(x, y), b=(x, 636), r=r, z=z, up="body")]


def spine(*pts, z=1, up="body"):
    """(x, y, 굵기) 를 밑동부터 차례로. 다음 뼈는 앞 뼈에 붙는다"""
    return [dict(role="spine", a=p[:2], b=q[:2], r=p[2], z=z + i * .1, up=up if i == 0 else -1) for i, (p, q) in enumerate(zip(pts, pts[1:]))]


def rig(trunk, *parts, **o):
    bones = [dict(b) for p in parts for b in p]
    for i, b in enumerate(bones):
        b["name"] = b["role"] + str(i)
        if b["up"] == -1:
            b["up"] = bones[i - 1]["name"]
        elif isinstance(b["up"], tuple):  # (역할, 몇 번째)
            b["up"] = [c["name"] for c in bones if c["role"] == b["up"][0]][b["up"][1]]
    return {"trunk": (trunk[:2], trunk[2:4], trunk[4]), "bones": bones, **o}


TOP = ("spine", -1)
