#!/usr/bin/env python3
"""이순신 병사: 총통을 미는 조선 수군. 카드 그림에서 조각을 오려 관절에서 돌려 붙인다.
  python3 tools/pixel/soldiers/yi_sun_sin.py  → tools/pixel/cut/soldier_yi_sun_sin_<자세>.webp
몸·얼굴 turtleship_drill 가운데 병사, 전립 strict_training 장수, 팔 naval_training 궁수, 총통·포가 fleet_fire 앞쪽 포(좌우 뒤집음).
바퀴는 원본에서 아래가 잘려 있어 그 색으로 살을 이어 그린다."""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
CARDS = ROOT / "assets/art/cards/yi_sun_sin"
CUT = ROOT / "tools/pixel/cut"
W, H, S = 640, 640, 2  # 완성 그림 크기, 작업 배율
INK = (10, 9, 20)


# ── 오리기·색 ───────────────────────────────────────────────
def cut(card, poly):
    im = Image.open(CARDS / f"{card}.png").convert("RGB")
    xs, ys = [p[0] for p in poly], [p[1] for p in poly]
    x0, y0, x1, y1 = min(xs) - 4, min(ys) - 4, max(xs) + 4, max(ys) + 4
    m = Image.new("L", ((x1 - x0) * 4, (y1 - y0) * 4))
    ImageDraw.Draw(m).polygon([((x - x0) * 4, (y - y0) * 4) for x, y in poly], fill=255)
    im = im.crop((x0, y0, x1, y1))
    im.putalpha(m.resize(im.size, Image.BOX))
    return im, (x0, y0)


def ramp(im, stops, where=None):
    """밝기를 색 띠로 바꾼다. stops: [(밝기, 색)…], where: 바꿀 자리(rgb 배열 → 참거짓)."""
    a = np.asarray(im).copy()
    rgb = a[..., :3].astype(float)
    g = rgb @ [.299, .587, .114]
    new = np.stack([np.interp(g, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
    on = np.ones(g.shape, bool) if where is None else where(rgb)
    a[on, :3] = new[on].astype(np.uint8)
    return Image.fromarray(a)


def gain(im, k, add=(0, 0, 0)):
    a = np.asarray(im).astype(float).copy()
    a[..., :3] = np.clip(a[..., :3] * k + add, 0, 255)
    return Image.fromarray(a.astype(np.uint8))


NAVY = [(0, (8, 9, 24)), (14, (12, 14, 36)), (40, (24, 44, 96)), (60, (36, 66, 134)), (75, (44, 80, 154)), (110, (74, 122, 200)), (255, (190, 215, 245))]
CLOTH = [(0, (20, 16, 24)), (70, (126, 104, 88)), (125, (184, 160, 132)), (185, (232, 216, 188)), (255, (252, 244, 226))]
RED = [(0, (24, 8, 16)), (10, (60, 12, 20)), (55, (186, 34, 34)), (90, (226, 62, 48)), (255, (255, 170, 140))]
BRONZE = [(0, (14, 13, 20)), (14, (36, 29, 30)), (45, (104, 77, 45)), (80, (176, 132, 66)), (125, (232, 186, 96)), (255, (255, 238, 180))]


# ── 조각 ────────────────────────────────────────────────────
def pieces():
    P = {}
    T = "turtleship_drill"
    # 윗몸: 창이 지나는 세로 띠는 양옆 색으로 메운다
    im, o = cut(T, [(236, 420), (229, 433), (200, 444), (190, 453), (164, 488), (190, 500), (205, 512), (210, 530), (208, 566), (314, 566), (310, 530), (312, 520), (325, 511), (338, 490), (322, 458), (300, 443), (283, 433), (276, 420)])
    a = np.asarray(im).copy()
    x0, x1 = 188 - o[0], 204 - o[0]
    for x in range(x0, x1):
        t = (x - x0) / (x1 - x0)
        a[:, x, :3] = a[:, x0 - 1, :3] * (1 - t) + a[:, x1, :3] * t
    # 빈 왼쪽(뒤 병사 자리)이 섞이지 않게 어깨 아래 소매 끝은 어두운 선으로 남는다
    im = Image.fromarray(a)
    yy = np.mgrid[0:im.height, 0:im.width][0] + o[1]
    xx = np.mgrid[0:im.height, 0:im.width][1] + o[0]
    collar = lambda c: (c.min(-1) > 120) | ((c[..., 0] > 170) & (c[..., 1] > 110)) | ((yy < 455) & (np.abs(xx - 262) < 24))
    sash = lambda c: (yy > 531) & (c[..., 2] > c[..., 0] + 14)
    base = im
    im = ramp(im, NAVY, lambda c: ~collar(c) & ~sash(c))
    P["body"] = (ramp(im, RED, lambda c: sash(np.asarray(base)[..., :3].astype(float))), o)
    a = np.asarray(P["body"][0]).copy()  # 가까운 쪽 어깨: 소매 위를 덮는다
    m = Image.new("L", im.size)
    ImageDraw.Draw(m).polygon([(x - o[0], y - o[1]) for x, y in [(226, 434), (200, 444), (190, 453), (164, 488), (190, 499), (214, 507), (226, 482), (231, 455)]], fill=255)
    a[..., 3] = np.minimum(a[..., 3], np.asarray(m))
    P["cap"] = (Image.fromarray(a), o)
    # 얼굴
    im, o = cut(T, [(232, 372), (283, 372), (284, 392), (280, 410), (279, 428), (274, 440), (267, 449), (258, 440), (246, 428), (240, 418), (238, 409), (231, 402), (229, 392), (232, 388)])
    a = np.asarray(im).astype(float)
    dark = (a[..., 0] > 70) & (a[..., 0] < 150) & (a[..., 0] > a[..., 2] * 1.6)  # 얼굴의 그늘을 옅게
    a[dark, :3] = a[dark, :3] * 1.45 + (6, 22, 6)
    skin = a[..., 0] > 150
    a[skin, :3] = a[skin, :3] * 1.08 + (4, 14, 14)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    for x in (252, 271):  # 도트 한 점(원본 6픽셀쯤)으로 줄여도 눈이 남게 굵게 덧칠한다
        d.rounded_rectangle((x - o[0], 390 - o[1], x + 9 - o[0], 396 - o[1]), 2, fill=(20, 12, 20))
    P["head"] = (im, o)
    # 옷자락 (안쪽 노란 치마는 트임 사이로만 보인다)
    im, o = cut(T, [(219, 548), (210, 568), (206, 600), (196, 640), (185, 700), (182, 726), (205, 733), (240, 738), (260, 742), (281, 745), (310, 741), (332, 733), (328, 690), (320, 640), (312, 600), (310, 568), (302, 548)])
    a = np.asarray(im).copy()
    x0, x1 = 188 - o[0], 205 - o[0]
    a[:, x0:x1, :3] = a[:, x1:x1 + 1, :3]
    im = Image.fromarray(a)
    yellow = lambda c: (c[..., 0] > 95) & (c[..., 1] > c[..., 2] + 32)
    b = np.asarray(im)[..., :3].astype(float)
    im = ramp(im, NAVY, lambda c: ~yellow(b))
    P["skirt"] = (ramp(im, CLOTH, lambda c: yellow(b)), o)
    # 종아리와 목화. 신은 아주 검어 윤곽만 있으므로 밝은 쪽을 살짝 넣는다
    im, o = cut(T, [(264, 746), (314, 746), (317, 770), (313, 795), (308, 806), (302, 808), (301, 845), (305, 853), (318, 864), (333, 873), (330, 880), (312, 884), (290, 881), (283, 879), (275, 878), (272, 870), (272, 855), (270, 808), (262, 792), (261, 765)])
    a = np.asarray(im).copy()
    yy, xx = np.mgrid[0:im.height, 0:im.width]
    yy, xx = yy + o[1], xx + o[0]
    pants = yy < 807
    im = ramp(im, CLOTH, lambda c: pants)
    a = np.asarray(im).copy()
    boot = ~pants
    shine = np.clip(1 - np.abs(xx - (292 + np.clip(yy - 848, 0, 40) * .75)) / 9, 0, 1)
    a[boot, :3] = (np.array([26, 24, 38]) + shine[..., None] * np.array([52, 50, 62]))[boot]
    P["shin"] = (Image.fromarray(a.astype(np.uint8)), o)
    # 허벅지: 바지 천 조각을 늘인다
    th = ramp(Image.open(CARDS / f"{T}.png").convert("RGB").crop((262, 748, 322, 784)).convert("RGBA"), CLOTH).resize((52, 230), Image.BICUBIC)
    P["thigh"] = (th, (0, 0))
    # 팔
    N = "naval_training"
    im, o = cut(N, [(793, 370), (820, 371), (830, 375), (842, 369), (868, 368), (880, 362), (892, 363), (902, 369), (906, 380), (905, 405), (906, 416), (890, 436), (878, 437), (850, 435), (836, 441), (815, 436), (798, 426), (788, 411), (787, 392)])
    P["sleeve"] = (ramp(im, CLOTH), o)
    im, o = cut(N, [(898, 372), (940, 366), (958, 363), (964, 351), (973, 345), (1000, 345), (1003, 352), (1003, 366), (998, 381), (990, 383), (979, 388), (967, 388), (940, 397), (906, 411), (893, 398), (890, 385)])
    xx = np.mgrid[0:im.height, 0:im.width][1] + o[0]
    skin = [(0, (96, 44, 34)), (45, (176, 96, 64)), (75, (214, 130, 84)), (150, (240, 170, 112)), (255, (255, 220, 180))]
    im = ramp(im, skin, lambda c: xx >= 960)
    P["fore"] = (ramp(im, NAVY, lambda c: xx < 960), o)
    # 전립
    P["hat"] = cut("strict_training", hat_poly())
    # 총통
    F = "fleet_fire"
    im, o = cut(F, BARREL)
    a = np.asarray(im).astype(float)
    a[..., :3] = np.clip((a[..., :3] - 6) * 1.15, 0, 255)
    P["barrel"] = (ramp(Image.fromarray(a.astype(np.uint8)), BRONZE), o)
    im, o = cut(F, CARRIAGE)
    P["carriage"] = (gain(im, 1.5, (10, 4, 0)), o)
    return P


def hat_poly():
    v = [(470, 200), (482, 188), (520, 130), (560, 85), (600, 52), (620, 45), (630, 55), (630, 75), (640, 92), (665, 105), (685, 125), (698, 152), (712, 163), (714, 173), (745, 175), (780, 182), (770, 190), (730, 198), (690, 200), (640, 205), (590, 212), (540, 216), (507, 214), (503, 250), (498, 288), (475, 285), (472, 262), (456, 262), (462, 235)]
    return [(round(280 + x / 1.4), round(y / 1.4)) for x, y in v]


BARREL = [(258, 550), (256, 522), (263, 497), (275, 480), (290, 470), (308, 467), (325, 470), (345, 480), (362, 491), (376, 496), (400, 501), (450, 512), (500, 523), (545, 533), (590, 543), (612, 547), (636, 552), (646, 557), (649, 545), (660, 533), (685, 528), (702, 524), (716, 530), (733, 529), (748, 545), (754, 572), (772, 580), (796, 581), (812, 589), (850, 598), (885, 608), (900, 603), (916, 608), (945, 615), (980, 621),
          (988, 632), (996, 655), (998, 680), (1010, 694), (1035, 690), (1048, 705), (1050, 722), (1044, 745), (1030, 759), (1006, 759), (996, 748), (984, 752), (968, 772), (948, 790), (925, 788), (880, 770), (850, 745), (800, 712), (740, 690), (700, 676), (560, 660), (540, 650), (500, 637), (450, 621), (400, 606), (372, 596), (350, 597), (335, 589), (290, 587), (272, 580), (262, 565)]
CARRIAGE = [(512, 658), (545, 650), (575, 640), (590, 636), (605, 627), (628, 624), (645, 630), (658, 645), (668, 655), (710, 662), (712, 668), (778, 676), (781, 711), (807, 715), (809, 744), (857, 752), (862, 795), (922, 803), (927, 847), (1000, 860), (985, 880), (985, 925), (510, 925), (508, 680)]


def wheel(r, deg):
    """살 여섯 개짜리 나무 바퀴. 쇠테의 밝은 자리는 돌지 않는다."""
    k, n = 4, r * 2 + 8
    c = n * k / 2
    im = Image.new("RGBA", (n * k, n * k))
    d = ImageDraw.Draw(im)
    disc = lambda q, f: d.ellipse((c - q * k, c - q * k, c + q * k, c + q * k), fill=f)
    disc(r, INK), disc(r - 3, (92, 96, 116)), disc(r * .86, INK), disc(r * .83, (150, 92, 46)), disc(r * .64, INK)
    d.arc((c - (r - 4) * k, c - (r - 4) * k, c + (r - 4) * k, c + (r - 4) * k), 190, 330, fill=(168, 174, 196), width=5 * k)
    d.arc((c - r * .81 * k, c - r * .81 * k, c + r * .81 * k, c + r * .81 * k), 185, 340, fill=(206, 138, 70), width=round(r * .08 * k))
    hole = Image.new("L", im.size)
    ImageDraw.Draw(hole).ellipse((c - r * .62 * k,) * 2 + (c + r * .62 * k,) * 2, fill=255)
    a = np.asarray(im).copy()
    a[np.asarray(hole) > 0] = (34, 22, 26, 255)
    im = Image.fromarray(a)
    d = ImageDraw.Draw(im)
    for i in range(6):
        t = math.radians(deg + i * 60)
        p = (c + math.cos(t) * r * .7 * k, c + math.sin(t) * r * .7 * k)
        d.line((c, c, *p), fill=(188, 122, 62) if math.sin(t) < .3 else (140, 84, 44), width=round(r * .17 * k))
    for q, f in ((r * .27, INK), (r * .22, (150, 92, 46)), (r * .11, (226, 170, 92))):
        d.ellipse((c - q * k, c - q * k, c + q * k, c + q * k), fill=f)
    return im.resize((n, n), Image.LANCZOS), (0, 0)


# ── 붙이기 ──────────────────────────────────────────────────
def put(cv, piece, pivot, pos, deg=0, sx=1.0, sy=None, line=0, shade=1.0):
    """원본 좌표 pivot 을 완성 그림 pos 에 놓고 시계 방향으로 deg 돌린다. line: 겹치는 자리의 어두운 외곽선 두께."""
    im, o = piece
    sy = sy or abs(sx)
    if shade != 1:
        im = gain(im, shade)
    px, py = pivot[0] - o[0], pivot[1] - o[1]
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    # 돌린 조각이 놓일 네모만 계산한다
    cs = [((x - px) * sx * S, (y - py) * sy * S) for x in (0, im.width) for y in (0, im.height)]
    xs, ys = [c * x - s * y for x, y in cs], [s * x + c * y for x, y in cs]
    m0 = (line + 2) * S
    X0, Y0 = math.floor(pos[0] * S + min(xs)) - m0, math.floor(pos[1] * S + min(ys)) - m0
    size = (math.ceil(max(xs) - min(xs)) + 2 * m0 + 2, math.ceil(max(ys) - min(ys)) + 2 * m0 + 2)
    X, Y = pos[0] * S - X0, pos[1] * S - Y0
    a = np.asarray(im).astype(float)
    a[..., :3] *= a[..., 3:] / 255
    m = (c / (sx * S), s / (sx * S), px - (c * X + s * Y) / (sx * S), -s / (sy * S), c / (sy * S), py - (-s * X + c * Y) / (sy * S))
    a = np.asarray(Image.fromarray(a.astype(np.uint8)).transform(size, Image.AFFINE, m, Image.BICUBIC)).astype(float)
    a[..., :3] = np.clip(a[..., :3] / np.maximum(a[..., 3:], 1) * 255, 0, 255)
    q = Image.fromarray(a.astype(np.uint8))
    lay = Image.new("RGBA", cv.size)
    if line:
        e = q.getchannel("A").filter(ImageFilter.MaxFilter(line * S * 2 + 1)).filter(ImageFilter.GaussianBlur(1))
        k = Image.new("RGBA", size, (*INK, 0))
        k.putalpha(e)
        k.alpha_composite(q)
        q = k
    lay.paste(q, (X0, Y0))
    cv.alpha_composite(lay)


def turn(p, piv, pos, deg, sx=1.0, sy=1.0):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    x, y = (p[0] - piv[0]) * sx, (p[1] - piv[1]) * sy
    return pos[0] + c * x - s * y, pos[1] + s * x + c * y


HIP = (262, 560)      # 몸 조각의 허리
THIGH, SHIN = 172, 118  # 허리→무릎, 무릎→발바닥


def leg(cv, P, hip, thigh, knee, shade):
    """thigh 앞으로 내민 각도, knee 뒤로 접은 각도."""
    t = math.radians(thigh)
    k = (hip[0] + math.sin(t) * THIGH, hip[1] + math.cos(t) * THIGH)
    put(cv, P["thigh"], (26, 0), hip, -thigh, 1, THIGH / 230 * 1.06, 2, shade)
    put(cv, P["shin"], (289, 764), k, -(thigh - knee), 1, SHIN / 120, 2, shade)


def arm(cv, P, sh, goal, shade=1.0, k=1.0):
    """어깨 sh 에서 주먹이 goal 에 닿게 팔꿈치를 (아래로) 굽힌다. 닿지 않으면 그쪽으로 끝까지 뻗는다."""
    s0, e0, f0 = (800, 400), (897, 392), (985, 364)
    l1, l2 = math.dist(s0, e0) * k, math.dist(e0, f0) * k
    dx, dy = goal[0] - sh[0], goal[1] - sh[1]
    q = min(math.hypot(dx, dy), (l1 + l2) * .995)
    mid = math.atan2(dy, dx)
    up = mid + math.acos((l1 * l1 + q * q - l2 * l2) / (2 * l1 * q))
    el = (sh[0] + math.cos(up) * l1, sh[1] + math.sin(up) * l1)
    end = (sh[0] + math.cos(mid) * q, sh[1] + math.sin(mid) * q)
    fore = math.atan2(end[1] - el[1], end[0] - el[0])
    put(cv, P["fore"], e0, el, math.degrees(fore - math.atan2(f0[1] - e0[1], f0[0] - e0[0])), k, line=2, shade=shade)
    put(cv, P["sleeve"], s0, sh, math.degrees(up - math.atan2(e0[1] - s0[1], e0[0] - s0[0])), k, line=2, shade=shade)
    return end


def linstock(cv, fist, deg):
    """화승대: 나무 막대 끝에 불붙은 심지."""
    d = ImageDraw.Draw(cv)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    at = lambda q: ((fist[0] + c * q) * S, (fist[1] + s * q) * S)
    d.line((*at(-46), *at(92)), fill=INK, width=13 * S)
    d.line((*at(-43), *at(80)), fill=(168, 104, 54), width=7 * S)
    x, y = at(88)
    for r, f in ((15, INK), (12, (255, 74, 20)), (6, (255, 226, 120))):
        d.ellipse((x - r * S, y - r * S, x + r * S, y + r * S), fill=f)


CX, CK, FLOOR = 570, .46, H - 1


def cannon(cv, P, dx=0, kick=0, spin=0):
    """dx 뒤로 밀림, kick 포신이 들리는 각도. 포구 자리를 돌려준다."""
    r = 62
    x = lambda n: CX - dx - (n - 256) * CK
    y = lambda n: FLOOR - 58 - (925 - n) * CK
    for n in (590, 925):  # 반대쪽 바퀴
        put(cv, wheel(r, spin + 20), (r + 4, r + 4), (x(n) + 15, FLOOR - r - 5), 0, 1, shade=.45)
    piv = (610, 665)
    put(cv, P["barrel"], piv, (x(piv[0]), y(piv[1])), -kick, -CK, CK, 3)
    put(cv, P["carriage"], (256, 925), (x(256), y(925)), 0, -CK, CK, 3)
    for n in (590, 925):
        put(cv, wheel(r, spin), (r + 4, r + 4), (x(n), FLOOR - r + 1), 0, 1)
    at = lambda q: turn(q, piv, (x(piv[0]), y(piv[1])), -kick, -CK, CK)
    return at((262, 525)), at((905, 600)), at((985, 635))  # 포구, 심지 구멍, 포 뒤끝


def ground(cv):
    """발바닥이 땅에서 뜬 만큼 (양수면 내려야 한다)."""
    ys = np.where((np.asarray(cv.getchannel("A")) > 128).any(1))[0]
    return FLOOR - ys.max() / S


BK = .86  # 윗몸을 살짝 돌아선 폭으로


def scene(P, hx, lean, legs, near, far, stick=None, gun={}, head=0, skirt=(1, 0)):
    """near·far: 손이 닿을 자리. 숫자 쌍이면 그대로, ("vent"|"tail", x, y) 면 포의 그 자리에서 떨어진 만큼. skirt: 옷자락 폭과 기울기."""
    cv = Image.new("RGBA", (W * S, H * S))
    muzzle, vent, tail = cannon(Image.new("RGBA", cv.size), P, **gun)
    spot = lambda g: g if len(g) == 2 else tuple(v + d for v, d in zip({"vent": vent, "tail": tail}[g[0]], g[1:]))
    hy = FLOOR - THIGH - SHIN - 30
    t = Image.new("RGBA", (W * S, (H + 80) * S))
    for a, b in legs:
        leg(t, P, (hx, hy), a, b, 1)
    hy += ground(t)
    top = lambda p: turn(p, HIP, (hx, hy - 24), lean, BK, 1)
    arm(cv, P, top((302, 474)), spot(far), .72)
    leg(cv, P, (hx + 6, hy), *legs[0], .68)
    leg(cv, P, (hx - 4, hy), *legs[1], 1)
    put(cv, P["skirt"], (262, 556), (hx + lean * .25, hy - 24), skirt[1], BK * 1.02 * skirt[0], .94, 2)
    put(cv, P["body"], HIP, (hx, hy - 24), lean, BK, 1, 2)
    nk = top((258, 434))
    put(cv, P["head"], (258, 434), nk, lean * .3 + head, 1.14, line=2)
    hd = turn((257, 380), (258, 434), nk, lean * .3 + head, 1.14, 1.14)
    put(cv, P["hat"], (726, 146), hd, lean * .3 + head + 1, .7, line=1)
    cannon(cv, P, **gun)
    sh = top((206, 476))
    if stick is not None:
        linstock(cv, arm(Image.new("RGBA", cv.size), P, sh, spot(near)), stick)
    arm(cv, P, sh, spot(near))
    put(cv, P["cap"], HIP, (hx, hy - 24), lean, BK, 1, 1)
    return cv.resize((W, H), Image.LANCZOS), muzzle


def poses(P):
    out = {}
    stand = [(14, 3), (-9, 5)]
    out["aim"] = scene(P, 122, 6, stand, ("vent", -76, -92), ("tail", 6, -4), 28)
    out["fire1"] = scene(P, 122, 9, stand, ("vent", -76, -52), ("tail", 6, -4), 34)
    out["fire2"] = scene(P, 116, -8, [(19, 4), (-14, 3)], (250, 210), (226, 330), -34, dict(dx=30, kick=6, spin=-28), -3, (1.08, 2))
    out["fire3"] = scene(P, 117, -4, [(18, 4), (-13, 4)], (258, 250), (230, 370), -16, dict(dx=21, kick=3, spin=-20), -2, (1.05, 1))
    out["fire4"] = scene(P, 120, 2, stand, ("vent", -76, -120), ("tail", 6, -10), 8, dict(dx=9, spin=-8))
    for i in range(8):
        f = i / 8 * math.tau
        L = [(4 + 20 * math.sin(q), 8 + 46 * max(0, math.cos(q)) ** 1.3) for q in (f, f + math.pi)]
        wide = abs(math.sin(f))
        out[f"march{i + 1}"] = scene(P, 150, 28 + 1.5 * math.cos(2 * f), L, ("tail", 14, 2), ("tail", 40, -8), None, dict(spin=i * 22.5), -7, (1 + .2 * wide, 3 - 5 * wide))
    return out


if __name__ == "__main__":
    P = pieces()
    for n, (im, mz) in poses(P).items():
        im.save(CUT / f"soldier_yi_sun_sin_{n}.webp", quality=90, method=6)
        print(n, im.getbbox(), "포구", [round(v) for v in mz])
