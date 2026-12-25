#!/usr/bin/env python3
"""칭기즈 칸의 말 탄 궁수. 카드 그림 두 장을 오려 자세를 만든다 (맥 전용: 배경은 cut.swift 가 지운다).

  python3 tools/pixel/soldiers/genghis_khan.py   → cut/soldier_genghis_khan_<자세>.webp

말·안장·다리는 horse_charge (오른쪽으로 달리는 말), 활 쏘는 상체는 cavalry_retreat (말이 왼쪽을 보므로 사람만 쓴다).
다리는 셋(위·정강이·발굽)으로 오려 관절에서 돌린다. 각도는 곧게 아래가 0, 앞(오른쪽)이 +.
"""
import math, subprocess, tempfile
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent.parent
ART = HERE.parent.parent / "assets/art/cards/genghis_khan"
NAME = "soldier_genghis_khan"
W, H = 1136, 1000        # 합성판. 마지막에 SCALE 로 줄여 저장한다
GROUND = 1010
SCALE = .72
BELT, SEAT = (530, 378), (574, 372)  # 궁수의 허리띠를 말 탄 사람의 허리에 얹는다
BIG = 1.15               # 도트로 줄여도 얼굴이 읽히게 상체를 조금 키운다


def cut(names):
    with tempfile.TemporaryDirectory() as t:
        subprocess.run(["swift", str(HERE / "cut.swift"), t, *[str(ART / f"{n}.png") for n in names]], check=True)
        return [Image.open(f"{t}/{n}.png").convert("RGBA").copy() for n in names]


def mask(size, poly, blur=0):
    m = Image.new("L", size)
    ImageDraw.Draw(m).polygon(poly, fill=255)
    return m.filter(ImageFilter.GaussianBlur(blur)) if blur else m


def part(im, poly, blur=0, minus=()):
    """다각형 안만 남긴 조각."""
    a = np.asarray(im.getchannel("A")).astype(float) * np.asarray(mask(im.size, poly, blur)) / 255
    for p in minus:
        a *= 1 - np.asarray(mask(im.size, p)) / 255
    o = im.copy()
    o.putalpha(Image.fromarray(a.round().astype(np.uint8)))
    return o


def thick(im, r):
    """도트로 줄일 때 사라지는 가는 활·화살을 r 픽셀씩 굵게."""
    o = Image.new("RGBA", im.size)
    for x, y in sorted(((x, y) for x in range(-r, r + 1) for y in range(-r, r + 1) if x * x + y * y <= r * r + 1), key=lambda q: -math.hypot(*q)):
        o.alpha_composite(turn(im, 0, (0, 0), (x, y)))
    return o


def tint(im, gain, color=(0, 0, 0), t=0):
    a = np.asarray(im).astype(np.float32).copy()
    a[..., :3] = np.clip(a[..., :3] * gain * (1 - t) + np.array(color) * t, 0, 255)
    return Image.fromarray(a.round().astype(np.uint8))


def seat(im):
    """궁수 그림을 키워 말 위로 옮긴다."""
    x, y = BELT[0] - SEAT[0] / BIG, BELT[1] - SEAT[1] / BIG
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    a = np.asarray(Image.fromarray(a.round().astype(np.uint8)).transform((W, H + 60), Image.AFFINE, (1 / BIG, 0, x, 0, 1 / BIG, y - 60 / BIG), Image.BICUBIC)).astype(np.float32)
    a[..., :3] = np.clip(a[..., :3] / np.maximum(a[..., 3:], 1) * 255, 0, 255)
    return Image.fromarray(a.round().astype(np.uint8))


def seated(p):
    return SEAT[0] + (p[0] - BELT[0]) * BIG, SEAT[1] + (p[1] - BELT[1]) * BIG


def board(im, dx=0, dy=0):
    o = Image.new("RGBA", (W, H))
    o.paste(im, (dx, dy))
    return o


def turn(im, deg, at, to=None):
    """at 을 축으로 deg 만큼 돌리고(+ 는 앞으로 들기 = 화면에서 반시계) 축을 to 로 옮긴다."""
    to = to or at
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    a = np.asarray(im).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    m = (c, -s, at[0] - c * to[0] + s * to[1], s, c, at[1] - s * to[0] - c * to[1])
    a = np.asarray(Image.fromarray(a.round().astype(np.uint8)).transform(im.size, Image.AFFINE, m, Image.BICUBIC)).astype(np.float32)
    a[..., :3] = np.clip(a[..., :3] / np.maximum(a[..., 3:], 1) * 255, 0, 255)
    return Image.fromarray(a.round().astype(np.uint8))


# ── 말 (horse_charge 좌표) ───────────────────────────────
# 다리마다 (조각 다각형 셋, 관절 넷: 어깨/무릎/발목/발굽 끝)
LEGS = {
    "near_hind": ([[(326, 596), (380, 575), (430, 618), (434, 640), (425, 700), (434, 742), (425, 768), (384, 762), (386, 720), (372, 680), (343, 634)],
                   [(384, 728), (436, 734), (470, 786), (496, 815), (478, 838), (452, 824), (426, 794), (386, 768)],
                   [(460, 806), (497, 802), (528, 856), (480, 866), (478, 850), (462, 838)]],
                  [(385, 625), (410, 746), (478, 820), (504, 858)]),
    "far_hind": ([[(466, 640), (548, 640), (546, 672), (520, 700), (514, 740), (514, 762), (452, 748), (453, 728), (474, 690)],
                  [(453, 722), (514, 722), (530, 748), (574, 788), (562, 828), (536, 826), (516, 804), (453, 756)],
                  [(532, 800), (574, 782), (598, 872), (592, 888), (558, 884), (540, 850)]],
                 [(502, 660), (484, 738), (555, 806), (574, 872)]),
    "near_fore": ([[(604, 640), (655, 622), (694, 664), (704, 700), (726, 740), (722, 768), (690, 768), (674, 756), (670, 740), (640, 716), (596, 684)],
                   [(676, 736), (728, 736), (726, 776), (692, 798), (658, 828), (636, 818), (640, 780), (670, 768)],
                   [(657, 766), (668, 800), (656, 828), (624, 818), (572, 802), (588, 774), (620, 758)]],
                  [(642, 664), (702, 748), (650, 800), (594, 786)]),
    "far_fore": ([[(752, 640), (790, 616), (868, 662), (872, 702), (858, 728), (828, 718), (824, 696), (756, 694)],
                  [(824, 690), (874, 692), (858, 765), (853, 798), (814, 804), (804, 790), (827, 740)],
                  [(797, 782), (852, 782), (838, 816), (806, 852), (790, 862), (770, 846), (772, 812), (785, 796)]],
                 [(787, 660), (850, 702), (830, 792), (796, 846)]),
}
RIDER_OFF = [(130, 0), (130, 330), (370, 330), (370, 408), (450, 394), (476, 370), (505, 364), (640, 374), (652, 380), (668, 384), (690, 374),
             (704, 350), (724, 322), (745, 306), (775, 297), (790, 291), (790, 0)]
BODY_LOW = [(300, 0), (1000, 0), (1000, 600), (800, 600), (797, 636), (790, 664), (768, 688), (715, 677), (690, 682), (660, 692), (625, 692), (600, 682),
            (545, 673), (470, 658), (436, 640), (425, 656), (392, 664), (352, 652), (330, 612), (300, 560)]
TAIL = [(30, 470), (262, 470), (300, 482), (328, 492), (330, 506), (318, 545), (310, 640), (200, 700), (30, 700)]
DOCK = (322, 494)

# 걸음 한 바퀴: (때, 위, 정강이, 발굽) — 0 에 땅을 딛고 .3 에 뗀다
FORE = [(0, 26, 20, 42), (.15, 0, -2, 22), (.3, -26, -34, -20), (.45, -8, -92, -120), (.62, 34, -62, -95), (.82, 50, 14, 5), (1, 26, 20, 42)]
HIND = [(0, 14, 34, 48), (.15, -10, 12, 30), (.3, -38, -18, -5), (.45, -42, -66, -85), (.62, -8, -48, -60), (.82, 24, 22, 20), (1, 14, 34, 48)]
BEAT = {"near_hind": 0, "far_hind": .13, "near_fore": .38, "far_fore": .53}
STAND = {"near_hind": (-12, 4, 26, 12), "far_hind": (-10, 10, 26, -12), "near_fore": (2, -1, 24), "far_fore": (8, 1, 24)}  # 넷째 값: 다리를 내려 붙이는 거리


def step(keys, p):
    p %= 1
    for a, b in zip(keys, keys[1:]):
        if p <= b[0]:
            t = (p - a[0]) / (b[0] - a[0])
            return tuple(u + (v - u) * t for u, v in zip(a[1:], b[1:]))


def lean(a, b):
    return math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))


class Horse:
    def __init__(self, im):
        self.legs = {k: ([board(part(im, p, 1.5)) for p in polys], pts) for k, (polys, pts) in LEGS.items()}
        self.tail = board(part(im, TAIL, 1))
        body = part(im, BODY_LOW, 1, [RIDER_OFF])
        under = Image.new("RGBA", im.size)  # 고삐 쥔 손이 가렸던 갈기
        under.paste(im.crop((706, 330, 766, 392)), (646, 352))
        under = part(under, [(646, 392), (652, 378), (700, 352), (712, 346), (712, 392)], 1)
        under.alpha_composite(body)
        self.body = board(under)

    def leg(self, name, dirs):
        parts, pts = self.legs[name]
        out, at = Image.new("RGBA", (W, H)), pts[0]
        if name == "far_fore":  # 다리를 세우면 어깨 모서리가 가슴 앞으로 튀어나온다
            at = (at[0] - max(0, 55 - dirs[0]) * .45, at[1])
        if len(dirs) > 3:
            at = (at[0], at[1] + dirs[3])
        lay = []
        for im, a, b, d in zip(parts, pts, pts[1:], dirs):
            lay.append(turn(im, d - lean(a, b), a, at))
            n, r = math.dist(a, b), math.radians(d)
            at = (at[0] + n * math.sin(r), at[1] + n * math.cos(r))
        for i in reversed(lay):
            out.alpha_composite(i)
        return out

    def draw(self, dirs, tail):
        far = Image.new("RGBA", (W, H))
        far.alpha_composite(turn(self.tail, tail, DOCK))
        for n in ("far_hind", "far_fore"):
            far.alpha_composite(self.leg(n, dirs[n]))
        far.alpha_composite(self.body)
        for n in ("near_hind", "near_fore"):
            far.alpha_composite(self.leg(n, dirs[n]))
        return far


# ── 궁수 (cavalry_retreat 좌표) ───────────────────────────
TORSO = [(320, 20), (560, 20), (560, 190), (600, 196), (640, 210), (680, 216), (720, 219), (737, 212), (752, 206), (775, 206), (787, 212), (787, 252),
         (745, 256), (680, 270), (670, 280), (590, 279), (588, 300), (597, 312), (593, 330), (598, 360), (600, 392), (540, 394), (500, 399), (463, 393),
         (455, 360), (440, 330), (430, 345), (426, 340), (438, 300), (395, 287), (320, 287)]
FOREARM = [(376, 200), (440, 207), (480, 200), (500, 203), (512, 213), (514, 222), (503, 240), (488, 243), (470, 237), (440, 242), (390, 257), (380, 240)]
ELBOW = (384, 232)
BOW_UP = [(596, 20), (640, 20), (680, 78), (760, 100), (792, 140), (782, 194), (776, 206), (752, 206), (752, 150), (700, 118), (600, 80)]
BOW_LOW = [(752, 244), (778, 244), (792, 290), (782, 326), (740, 356), (705, 368), (705, 330), (752, 320)]
ARROW = [(504, 200), (552, 204), (560, 208), (784, 200), (786, 192), (828, 204), (790, 214), (786, 211), (560, 220), (552, 226), (504, 224)]
NOCK, HEAD = (506, 215), (823, 205)
GRIP_Y = 216


class Archer:
    def __init__(self, im):
        self.arm = board(part(im, FOREARM, .7))
        self.arrow = board(tint(self._arrow(im), 1.25))
        self.bow = tint(thick(board(self._bow(im)), 3), 1.15, (128, 72, 34), .45)
        a = np.asarray(im).astype(np.float32).copy()
        for x in range(500, 700):  # 화살이 지나던 자리: 위아래 색으로 메운다
            y = 215 - (x - 506) * 10 / 317
            r = 14 if x < 556 else 6
            y0, y1 = round(y - r), round(y + r)
            for j in range(y0, y1 + 1):
                t = (j - y0) / (y1 - y0)
                a[j, x, :3] = a[y0 - 2, x, :3] * (1 - t) + a[y1 + 2, x, :3] * t
        for x0, y0, x1, y1 in ((505, 238, 596, 330), (500, 203, 536, 158)):  # 시위가 지나던 자리
            n = 4 * abs(x1 - x0)
            for i in range(n + 1):
                x, y = x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n
                for q in range(-2, 3):
                    a[round(y), round(x) + q, :3] = a[round(y), round(x) + (-5 if q < 0 else 5), :3]
        im = Image.fromarray(a.round().astype(np.uint8))
        under = Image.new("RGBA", im.size)  # 팔뚝이 내려갔을 때 보이는 소매와 어깨 갑옷
        under.paste(im.crop((392, 256, 448, 284)).resize((74, 60)), (378, 200))
        under.paste(im.crop((556, 197, 624, 243)).transpose(Image.FLIP_LEFT_RIGHT), (446, 202))
        a = np.asarray(under).copy()
        a[..., :3] = (a[..., :3] * (.62, .5, .42)).astype(np.uint8)
        under = part(Image.fromarray(a), FOREARM)
        torso = part(im, TORSO, .7, [FOREARM])
        torso.alpha_composite(under)
        torso.paste(tint(torso, 1.38), mask(im.size, [(478, 158), (532, 156), (532, 204), (490, 204)], 3))  # 투구 그늘 속 얼굴을 밝힌다
        self.torso = board(torso)

    def _arrow(self, im):
        o = thick(part(im, ARROW, .5), 2)
        o.alpha_composite(thick(part(im, [(784, 190), (830, 190), (830, 216), (784, 216)], .5), 5))
        return o

    def _bow(self, im):
        """아래 고자(활 끝)는 화살통에 가려 있어 위 고자를 뒤집어 잇는다."""
        o = part(im, BOW_UP, .5)
        tip = part(im, [(596, 20), (640, 20), (672, 84), (672, 106), (640, 106)], .5).transpose(Image.FLIP_TOP_BOTTOM)
        tip = tip.transform(im.size, Image.AFFINE, (1, 0, -38, 0, 1, im.height - 1 - 97 - 353), Image.BICUBIC)
        o.alpha_composite(tip)
        o.alpha_composite(part(im, BOW_LOW, .5))
        return o

    def draw(self, pull, arm=0, back=0, arrow=False):
        """pull 1 = 다 당김, 0 = 시위가 곧음. arm 팔뚝을 내리는 각도, back 팔뚝이 뒤로 물러나는 거리."""
        out = Image.new("RGBA", (W, H))
        b = np.asarray(self.bow)
        o = np.zeros_like(b)
        open_ = (1 - pull) * 34  # 시위가 풀리면 활이 펴진다
        bend = lambda y: round(open_ * min(1, abs(y - GRIP_Y) / 190) ** 1.6)
        for y in range(H):
            o[y] = np.roll(b[y], bend(y), 0)
        hand = turn(self.arm, -arm, ELBOW, (ELBOW[0] - back, ELBOW[1]))
        r = math.radians(arm)
        dx, dy = NOCK[0] - ELBOW[0], NOCK[1] - ELBOW[1]
        nock = (ELBOW[0] - back + dx * math.cos(r) - dy * math.sin(r), ELBOW[1] + dx * math.sin(r) + dy * math.cos(r))
        top, low = (612 + bend(45), 46), (650 + bend(405), 404)
        d = ImageDraw.Draw(out)
        cord = dict(fill=(196, 170, 130, 255), width=12)
        d.line([top, nock] if pull else [top, low], **cord)  # 얼굴을 가르지 않게 몸 뒤로
        out.alpha_composite(self.torso)
        if pull:
            d.line([nock, low], **cord)
        out.alpha_composite(Image.fromarray(o))
        if arrow:
            deg = math.degrees(math.atan2(nock[1] - 205, 790 - nock[0])) - math.degrees(math.atan2(NOCK[1] - 205, 790 - NOCK[0]))
            out.alpha_composite(turn(self.arrow, deg, NOCK, nock))
        out.alpha_composite(part(self.torso, [(738, 200), (790, 200), (790, 256), (738, 256)]))  # 활을 쥔 손은 활 앞에
        out.alpha_composite(hand)
        return out


# ── 자세 ────────────────────────────────────────────────
def pose(horse, archer, dirs, tail, up=0, pitch=0, **bow):
    """가장 낮은 발굽이 땅에 닿게 놓고 up 만큼 띄운다."""
    o = Image.new("RGBA", (W, H + 60))
    o.paste(horse.draw(dirs, tail), (0, 60))
    o.alpha_composite(seat(archer.draw(**bow)))
    if pitch:
        o = turn(o, pitch, (560, 620))
    ys = np.where((np.asarray(o)[..., 3] > 120).any(1))[0]
    return turn(o, 0, (0, ys.max()), (0, GROUND - up))


def poses(horse, archer):
    rest = dict(pull=0, arm=38, back=4)
    out = {
        "idle": pose(horse, archer, STAND, 52, pull=1, arrow=True),
        "aim0": pose(horse, archer, STAND, 50, pull=.35, arm=24, arrow=True),
        "aim1": pose(horse, archer, STAND, 51, pull=.7, arm=11, arrow=True),
        "fire0": pose(horse, archer, STAND, 52, pull=0, back=14),
        "fire1": pose(horse, archer, STAND, 46, pull=0, arm=4, back=28),
        "fire2": pose(horse, archer, STAND, 48, pull=0, arm=22, back=16),
        "rest": pose(horse, archer, STAND, 51, **rest),
    }
    for i in range(8):
        p = i / 8
        dirs = {k: step(HIND if "hind" in k else FORE, p - b) for k, b in BEAT.items()}
        out[f"run{i}"] = pose(horse, archer, dirs, 14 + 9 * math.sin(p * math.tau), up=16 if i == 7 else 0,
                              pitch=1.6 * math.cos((p - .05) * math.tau), **rest)
    return out


def main():
    h, a = cut(["horse_charge", "cavalry_retreat"])
    ims = poses(Horse(h), Archer(a))
    on = np.max([np.asarray(i)[..., 3] for i in ims.values()], 0) > 40
    xs, ys = np.where(on.any(0))[0], np.where(on.any(1))[0]
    box = (xs.min() - 4, ys.min() - 4, xs.max() + 5, GROUND + 1)
    size = (round((box[2] - box[0]) * SCALE), round((box[3] - box[1]) * SCALE))
    for n, i in ims.items():
        q = np.asarray(i.crop(box)).astype(np.float32)
        q[..., :3] *= q[..., 3:] / 255
        q = np.asarray(Image.fromarray(q.round().astype(np.uint8)).resize(size, Image.LANCZOS)).astype(np.float32)
        q[..., :3] = np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255)
        Image.fromarray(q.round().astype(np.uint8)).save(HERE / f"cut/{NAME}_{n}.webp", quality=90, method=6)
    dy = GROUND - np.where((np.asarray(Horse(h).draw(STAND, 52))[..., 3] > 120).any(1))[0].max()
    p = lambda q: (round((q[0] - box[0]) * SCALE), round((q[1] + dy - box[1]) * SCALE))
    print("크기", size, "발밑", p((560, 0))[0], "화살촉 끝", p(seated((HEAD[0] + 5, HEAD[1]))), "얼굴", p(seated((508, 178))), "키", size[1] - p(seated((610, 26)))[1])


if __name__ == "__main__":
    main()
