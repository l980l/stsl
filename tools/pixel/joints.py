"""자세 인식 결과(joints.json)로 사람 꼴의 뼈대를 만든다. 손으로 고칠 것은 bones/ 에 적는다."""
import json, math
from pathlib import Path
import numpy as np

HERE = Path(__file__).parent


def human(im, p, face, o):
    """p: {관절 이름: [x, y, 믿음]}  o: 손으로 준 값 (scale 팔 굵기, robe 긴 옷, …)"""
    H, W = im.height, im.width
    g = lambda n: np.array(p[n][:2]) if n in p and p[n][2] > .12 else None
    neck, root = g("neck_1_joint"), g("root")
    sh = [g(s + "_shoulder_1_joint") for s in ("right", "left")]
    hips = [g(s + "_upLeg_joint") for s in ("right", "left")]
    if neck is None and all(v is not None for v in sh):
        neck = sum(sh) / 2
    if root is None and all(v is not None for v in hips):
        root = sum(hips) / 2
    if neck is None or root is None:
        return None
    L = np.hypot(*(root - neck))
    wide = np.hypot(*(sh[0] - sh[1])) if all(v is not None for v in sh) else L * .6
    t = o.get("thick", 1)
    tr = max(wide * .5, L * .27)
    head = g("head_joint")
    eyes = [e for e in (g("right_eye_joint"), g("left_eye_joint")) if e is not None]
    c = head if head is not None else (sum(eyes) / len(eyes) if eyes else neck - [0, L * .4])
    top = c + (c - neck) * .5
    chin = neck + (c - neck) * .28
    bones = [dict(name="head", role="head", a=tuple(chin), b=tuple(top), r=max(np.hypot(*(c - neck)) * .62, 12), z=3)]
    for i, side in enumerate(("right", "left")):
        a, e, h = sh[i], g(side + "_forearm_joint"), g(side + "_hand_joint")
        if a is None or e is None or h is None:
            continue
        r = L * .125 * t
        tip = h + (h - e) * .3
        n = "AB"[i]
        bones.append(dict(name="arm" + n, role="arm", a=tuple(a), b=tuple(e), r=r, z=5 if i == 0 else 4))
        bones.append(dict(name="fore" + n, role="fore", a=tuple(e), b=tuple(tip), r=r * .9, z=5.5 if i == 0 else 4.5, up="arm" + n))
    alpha = np.asarray(im)[..., 3] > 128
    legs = []
    for i, side in enumerate(("right", "left")):
        a, kn, f = hips[i], g(side + "_leg_joint"), g(side + "_foot_joint")
        if a is None or kn is None or f is None or f[1] < kn[1]:
            continue
        legs.append((i, a, kn, f))
    gap = 0
    if len(legs) == 2:  # 두 정강이 사이가 비어 있나 → 긴 옷인지
        for q in np.linspace(.35, .85, 9):
            x0, x1 = (l[2] + (l[3] - l[2]) * q for l in legs)
            y = int(np.clip((x0[1] + x1[1]) / 2, 0, H - 1))
            s = sorted((int(np.clip(x0[0], 0, W - 1)), int(np.clip(x1[0], 0, W - 1))))
            gap += (~alpha[y, s[0]:s[1] + 1]).any()
    robe = o.get("robe", len(legs) < 2 or gap < 4)
    hip = root if len(legs) < 2 else sum(l[1] for l in legs) / 2
    if robe:
        bones.append(dict(name="skirt", role="skirt", a=(hip[0], hip[1]), b=(hip[0], H - 4), r=L * .5, z=-1))
    else:
        for i, a, kn, f in legs:
            r, n = L * .16 * t, "AB"[i]
            z = -1.5 if i == 0 else -1
            bones.append(dict(name="thigh" + n, role="thigh", a=tuple(a), b=tuple(kn), r=r, z=z))
            bones.append(dict(name="shin" + n, role="shin", a=tuple(kn), b=tuple(f), r=r * .85, z=z + .1, up="thigh" + n))
            bones.append(dict(name="foot" + n, role="foot", a=tuple(f), b=(f[0] + (8 if i else -4), min(H - 4, f[1] + L * .13)), r=r * .8, z=z + .2, up="shin" + n))
    cols = np.where(alpha[-max(4, H // 9):].any(0))[0]
    s = dict(trunk=(tuple(neck), tuple(hip), tr), foot=((cols.min() + cols.max()) / 2, H - 1), bones=bones)
    f = {}
    if face and "eyeL" in face:
        f["eyes"] = [((e[0] + e[2]) / 2, (e[1] + e[3]) / 2, max((e[2] - e[0]) * .55, 3.6)) for e in (face["eyeL"], face["eyeR"])]
        m = face.get("mouth")
        if m:
            f["mouth"] = ((m[0] + m[2]) / 2, (m[1] + m[3]) / 2, max((m[2] - m[0]) * .45, 4.5))
    elif len(eyes) == 2 and o.get("eyes", True):
        gap = max(abs(eyes[0][0] - eyes[1][0]), L * .06)
        f["eyes"] = [(*e, gap * .28) for e in eyes]
        m = sum(eyes) / 2 + (neck - c) / max(np.hypot(*(neck - c)), 1) * gap * 1.15
        f["mouth"] = (*m, gap * .3)
    if f:
        s["face"] = f
    return s


def skeleton(name, im):
    """뼈대. 관절을 못 찾으면 멈춘다: bones/ 에 그 캐릭터의 뼈를 직접 적는다"""
    from bones import BONES
    o = dict(BONES.get(name, {}))
    data = json.loads((HERE / "joints.json").read_text()).get(name, {})
    if "bones" in o:
        s = {**o, "bones": [dict(b) for b in o["bones"]]}
        on = np.where((np.asarray(im)[-max(4, im.height // 9):, :, 3] > 128).any(0))[0]
        s.setdefault("foot", ((on.min() + on.max()) / 2, im.height - 1))
    else:
        s = human(im, {**({} if o.get("only") else data.get("human", {})), **{k: [*v, 1] for k, v in o.get("at", {}).items()}}, data.get("face"), o)
        if s is None:
            raise SystemExit(f"{name}: 관절이 없다. tools/pixel/bones/ 에 뼈를 적는다")
        s.update({k: v for k, v in o.items() if k not in ("at", "each", "robe", "thick", "eyes", "add", "drop", "only", "hold")})
        s["bones"] = [b for b in s["bones"] if b["name"] not in o.get("drop", ())] + o.get("add", [])
    for b in s["bones"]:
        b.update(o.get("each", {}).get(b["name"], {}))
        if b["name"] in o.get("hold", {}):
            b["hold"] = o["hold"][b["name"]]
    return s
