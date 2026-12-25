#!/usr/bin/env python3
"""나폴레옹 총병. 카드 그림에서 오린 조각을 관절에서 돌려 자세를 만든다.

  python3 tools/pixel/soldiers/napoleon.py     → tools/pixel/cut/soldier_napoleon_<자세>.webp

몸·머리·다리·걸을 때의 총: cards/napoleon/defend.png 가운데 병사 / 겨누는 상반신과 총: cards/napoleon/salvo.png 앞에서 두 번째 병사
붉은 바지는 흰 바지와 검은 각반으로, 조끼는 남색으로 바꾼다.
"""
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
CARDS = HERE.parent.parent.parent / "assets/art/cards/napoleon"
CUT = HERE.parent / "cut"
W, H, GROUND = 760, 720, 716
HIP = (300, 0)  # 판에서 엉덩이 관절의 가로 자리

DEFEND = np.asarray(Image.open(CARDS / "defend.png").convert("RGB")).astype(np.float32)
SALVO = np.asarray(Image.open(CARDS / "salvo.png").convert("RGB")).astype(np.float32)


# ── 오리기와 색 바꾸기 ─────────────────────────────────────
def mask(*polys, soft=.7):
    im = Image.new("L", (DEFEND.shape[1] * 2, DEFEND.shape[0] * 2))
    for p in polys:
        ImageDraw.Draw(im).polygon([(x * 2, y * 2) for x, y in p], fill=255)
    return np.asarray(im.resize((DEFEND.shape[1], DEFEND.shape[0]), Image.BOX).filter(ImageFilter.GaussianBlur(soft))).astype(np.float32) / 255


def lum(a):
    return a @ np.array([.299, .587, .114], np.float32)


def peel(img, m, n=9):
    """오린 선 안쪽에 남은 밝은 배경을 바깥에서부터 n 픽셀까지 걷어낸다."""
    out, bright = m < .5, lum(img) > 165
    for _ in range(n):
        near = out.copy()
        for s in (1, -1):
            near |= np.roll(out, s, 0) | np.roll(out, s, 1)
        out |= near & bright
    keep = Image.fromarray((~out * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(.7))
    return m * np.asarray(keep).astype(np.float32) / 255


def ramp(a, lo, hi, dark, mid, light):
    """밝기를 세 색 사이로 옮긴다."""
    t = np.clip((lum(a) - lo) / (hi - lo), 0, 1)[..., None]
    d, m, l = (np.array(c, np.float32) for c in (dark, mid, light))
    return np.where(t < .5, d + (m - d) * t * 2, m + (l - m) * (t * 2 - 1))


def mix(a, b, m):
    return a + (b - a) * m[..., None]


def reddish(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return np.clip((r - np.maximum(g, b) * 1.75 - 8) / 18, 0, 1)


def bluish(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return np.clip((b - r + 4) / 14, 0, 1) * (lum(a) < 120)


def goldish(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return np.clip((r - b * 1.35 - 12) / 20, 0, 1) * np.clip((g - r * .55) / 12, 0, 1)


def navy(a, lo, hi):
    return ramp(a, lo, hi, (18, 24, 50), (30, 54, 100), (54, 94, 150))


def trousers(a):
    return ramp(a, 10, 100, (146, 130, 116), (222, 209, 186), (250, 244, 226))


def gaiter(a):
    return ramp(a, 10, 110, (20, 19, 26), (44, 42, 50), (92, 90, 100))


# ── 조각 (좌표는 원본 카드의 픽셀) ─────────────────────────
HEAD = [(636, 250), (655, 243), (690, 236), (700, 238), (700, 230), (706, 222), (703, 212), (710, 204), (722, 205), (731, 214), (728, 228), (724, 238),
        (725, 247), (722, 268), (720, 282), (718, 303), (718, 311), (726, 322), (722, 325), (713, 325), (715, 340), (711, 345), (724, 356), (712, 359),
        (708, 357), (708, 366), (700, 369), (698, 376), (700, 382), (692, 396), (684, 394), (655, 378), (641, 366), (646, 354), (652, 345), (650, 322), (647, 300), (640, 275)]
MARCH = [(641, 366), (655, 374), (692, 390), (699, 380), (725, 385), (731, 400), (731, 412), (726, 424), (757, 390), (795, 344), (812, 321), (826, 301), (834, 305), (822, 330),
         (815, 345), (765, 405), (740, 432), (744, 448), (743, 470), (750, 483), (752, 497), (748, 510), (738, 520), (723, 520), (724, 535), (735, 558), (745, 595), (747, 628),
         (735, 592), (712, 550), (704, 533), (690, 533), (660, 570), (635, 607), (612, 645), (598, 672), (592, 640), (593, 608), (586, 598), (600, 582), (598, 545),
         (566, 512), (560, 495), (563, 470), (575, 440), (585, 412), (588, 395), (594, 384), (603, 378), (618, 378), (636, 374)]
GUN = [(722, 428), (757, 390), (812, 321), (836, 301), (822, 330), (765, 405), (735, 440), (712, 470), (700, 500), (690, 520), (676, 532), (640, 580), (609, 622), (586, 598), (630, 552), (655, 520), (656, 498), (668, 498)]
HANDS = [[(706, 445), (722, 432), (742, 438), (744, 455), (730, 475), (708, 462)], [(645, 520), (672, 540), (670, 550), (655, 562), (632, 548)]]
HIPS = [(690, 533), (712, 548), (735, 590), (742, 620), (720, 650), (690, 648), (672, 630), (662, 600), (670, 560)]
THIGH = [(690, 562), (715, 560), (735, 590), (746, 625), (752, 655), (757, 682), (754, 704), (746, 718), (730, 726), (710, 720), (700, 690), (688, 655), (683, 625), (683, 590)]
SHIN = [(704, 690), (715, 678), (740, 674), (760, 684), (765, 740), (768, 780), (773, 817), (745, 828), (724, 833), (716, 795), (709, 765), (706, 715)]
SHOE = [(724, 826), (745, 822), (768, 814), (775, 820), (790, 833), (805, 840), (811, 849), (805, 855), (780, 855), (760, 850), (725, 850)]
P_HIP, P_KNEE, P_ANKLE = (712, 592), (735, 700), (747, 822)
WAIST = (697, 536)
HEAD_K = 1.1  # 머리는 조금 크게 — 도트에서 얼굴이 읽히게

AIM = [(381, 555), (383, 535), (392, 515), (394, 503), (402, 494), (420, 490), (440, 493), (478, 482), (500, 477), (522, 478), (540, 470), (531, 460), (536, 456), (543, 463), (549, 457),
       (556, 460), (553, 469), (577, 466), (620, 455), (700, 434), (812, 402), (819, 404), (820, 414), (783, 422), (778, 431), (816, 420), (818, 426), (760, 441), (667, 466),
       (668, 472), (658, 484), (640, 497), (645, 505), (643, 545), (632, 552), (628, 575), (618, 592), (600, 593), (553, 574), (548, 600), (544, 640), (541, 668),
       (562, 705), (578, 745), (560, 752), (520, 672), (462, 672), (440, 720), (405, 760), (372, 752), (398, 700), (412, 665), (417, 620), (412, 580), (386, 564)]
AIM_HOLE = [(556, 507), (558, 496), (621, 479), (623, 494), (612, 505), (601, 530), (597, 538), (585, 531), (574, 519), (570, 511)]
AIM_WAIST = (490, 664)


def paint():
    """카드 두 장의 색을 병사 옷 색으로 바꾼다."""
    d, s = DEFEND.copy(), SALVO.copy()
    # 걷는 상반신: 남색을 밝게, 조끼는 남색으로
    gun, hands = mask(GUN), mask(*HANDS)
    vest = mask([(655, 392), (690, 392), (724, 425), (724, 540), (664, 540), (640, 470)]) * (1 - gun) * (1 - hands)
    d = mix(d, navy(d, 4, 95), bluish(d) * (1 - gun))
    d = mix(d, navy(DEFEND, 8, 80), reddish(DEFEND) * vest)
    straps = mask([(600, 376), (700, 376), (732, 395), (732, 440), (690, 500), (640, 520), (600, 510)]) * (1 - gun) * (1 - hands)
    d = mix(d, ramp(DEFEND, 60, 225, (150, 134, 110), (214, 200, 170), (246, 238, 216)), goldish(DEFEND) * straps * (lum(DEFEND) > 70))
    # 얼굴: 작게 줄여도 읽히게 그늘을 살색으로 올린다
    face = mask([(664, 322), (716, 324), (716, 341), (711, 346), (708, 367), (700, 370), (684, 366), (676, 350)], [(656, 322), (668, 330), (668, 346), (658, 344)])
    skin = face * np.clip((DEFEND[..., 0] - 62) / 25, 0, 1) * (1 - np.clip((DEFEND[..., 1] - DEFEND[..., 0] * .72) / 8, 0, 1))
    d = mix(d, ramp(DEFEND, 30, 185, (150, 88, 62), (212, 146, 104), (246, 196, 150)), skin)
    # 겨누는 상반신: 번진 붓 자국을 위아래 색으로 메운다
    for x in range(405, 546):
        y = 654 - (x - 405) * .296
        a, b = int(y - 17 + (x - 405) * .03), int(y + 16 - (x - 405) * .04)
        t = np.linspace(0, 1, b - a)[:, None]
        s[a:b, x] = s[a, x] * (1 - t) + s[b, x] * t
    s0 = s.copy()
    gun = mask([(430, 505), (480, 478), (530, 455), (560, 455), (820, 395), (822, 430), (668, 470), (620, 480), (560, 495), (555, 512), (525, 508), (480, 500)])
    s = mix(s, navy(s0, 8, 75), bluish(s0) * (1 - gun))
    low = mask([(400, 590), (560, 590), (590, 770), (350, 770)])
    s = mix(s, navy(s0, 8, 75), reddish(s0) * low)
    s = mix(s, ramp(s0, 15, 70, (70, 36, 22), (118, 64, 34), (150, 88, 48)), gun * reddish(s0) * (1 - mask([(480, 470), (538, 480), (548, 505), (480, 512)], [(615, 445), (670, 445), (670, 480), (615, 500)])))
    gold = goldish(s0)
    ep = mask([(388, 488), (445, 488), (440, 512), (390, 525)], [(545, 505), (575, 505), (575, 550), (545, 550)], [(444, 498), (484, 490), (490, 512), (450, 530)])
    s = mix(s, ramp(s0, 60, 170, (110, 14, 30), (176, 24, 44), (214, 50, 60)), gold * ep)
    belt = mask([(465, 555), (500, 550), (545, 640), (560, 705), (540, 690), (470, 590)], [(460, 645), (510, 645), (512, 672), (458, 672)])
    s = mix(s, ramp(s0, 70, 175, (150, 134, 110), (214, 200, 170), (240, 228, 200)), gold * belt)
    return d, s


D, S = paint()
LEG_W, LEG_B = trousers(DEFEND), gaiter(DEFEND)


# ── 판에 붙이기 ─────────────────────────────────────────────
def paste(board, img, m, src, dst, deg=0, k=1.0, shade=1.0, taper=None):
    """src(원본 자리)가 판의 dst 에 오게, deg 만큼 시계 방향으로 돌리고 k 배 키워 붙인다. taper=(아래쪽 거리, 폭 비율): 아래로 갈수록 좁게."""
    c, n = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    u, v = (xx - dst[0]) / k, (yy - dst[1]) / k
    x, y = c * u + n * v, -n * u + c * v
    if taper:
        axis = (P_ANKLE[0] - P_KNEE[0]) / (P_ANKLE[1] - P_KNEE[1]) * y
        x = axis + (x - axis) / (1 + (taper[1] - 1) * np.clip(y / taper[0], 0, 1))
    x, y = x + src[0], y + src[1]
    h, w = m.shape
    ok = (x >= 0) & (y >= 0) & (x < w - 1) & (y < h - 1)
    x, y = np.where(ok, x, 0), np.where(ok, y, 0)
    i, j = x.astype(int), y.astype(int)
    fx, fy = (x - i)[..., None], (y - j)[..., None]
    f = lambda a: (a[j, i] * (1 - fx) + a[j, i + 1] * fx) * (1 - fy) + (a[j + 1, i] * (1 - fx) + a[j + 1, i + 1] * fx) * fy
    a = f(m[..., None])[..., 0] * ok
    rgb = np.clip(f(img) * shade, 0, 255)
    out = a + board[..., 3] * (1 - a)
    board[..., :3] = (rgb * a[..., None] + board[..., :3] * (board[..., 3] * (1 - a))[..., None]) / np.maximum(out, 1e-4)[..., None]
    board[..., 3] = out


def turn(p, deg):
    c, n = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return p[0] * c - p[1] * n, p[0] * n + p[1] * c


M = {k: mask(v) for k, v in dict(head=HEAD, march=MARCH, hips=HIPS, thigh=THIGH, shin=SHIN, shoe=SHOE, aim=AIM).items()}
M["aim"] = peel(SALVO, M["aim"] * (1 - mask(AIM_HOLE)))
M["march"], M["head"] = peel(DEFEND, M["march"], 3), peel(DEFEND, M["head"], 3)


L1 = math.hypot(P_KNEE[0] - P_HIP[0], P_KNEE[1] - P_HIP[1])
L2 = math.hypot(P_ANKLE[0] - P_KNEE[0], P_ANKLE[1] - P_KNEE[1])


def bend(hip, ankle):
    """엉덩이와 발목 자리에서 허벅지·정강이 각도를 푼다. 무릎은 앞(오른쪽)으로 굽는다."""
    dx, dy = ankle[0] - hip[0], ankle[1] - hip[1]
    r = min(math.hypot(dx, dy), L1 + L2 - .5)
    way = math.atan2(dx, dy)
    a = way + math.acos((L1 ** 2 + r ** 2 - L2 ** 2) / (2 * L1 * r))
    knee = hip[0] + L1 * math.sin(a), hip[1] + L1 * math.cos(a)
    b = math.atan2(ankle[0] - knee[0], ankle[1] - knee[1])
    rest = lambda p, q: math.atan2(q[0] - p[0], q[1] - p[1])
    return knee, math.degrees(rest(P_HIP, P_KNEE) - a), math.degrees(rest(P_KNEE, P_ANKLE) - b)


def ankle_at(x, up, c):
    """발을 c 만큼 돌렸을 때 신발 맨 아래가 땅에서 up 만큼 떠 있는 발목 자리."""
    return x, GROUND - up - max(turn((p - P_ANKLE[0], q - P_ANKLE[1]), c)[1] for p, q in SHOE)


def leg(board, hip, foot, shade):
    ankle = ankle_at(HIP[0] + foot[0], *foot[1:])
    knee, a, b = bend(hip, ankle)
    paste(board, LEG_B, M["shoe"], P_ANKLE, ankle, foot[2], shade=shade)
    paste(board, LEG_W, M["thigh"], P_HIP, hip, a, shade=shade)
    paste(board, LEG_B, M["shin"], P_KNEE, knee, b, shade=shade, taper=(122, .72))


def body(near, far, tall, upper):
    """near·far = 발 (엉덩이에서 앞으로 간 거리, 뜬 높이, 발 각도 — +는 뒤꿈치가 들린다), tall = 엉덩이 높이."""
    board = np.zeros((H, W, 4), np.float32)
    x, y = HIP[0], GROUND - tall
    leg(board, (x + 6, y), far, .72)
    paste(board, LEG_W, M["hips"], (697, 592), (x - 9, y), 0, shade=.92)
    leg(board, (x, y), near, 1)
    upper(board, (x - 9, y - 56))
    return board


def carry(deg=0):
    def f(board, w):
        paste(board, D, M["march"], WAIST, w, deg)
        n = turn((690 - WAIST[0], 385 - WAIST[1]), deg)
        paste(board, D, M["head"], (690, 385), (w[0] + n[0], w[1] + n[1]), deg, HEAD_K)
    return f


def aim(deg=11, dx=0, dy=0, head=4):
    def f(board, w):
        w = w[0] + dx, w[1] + dy
        n = turn((497 - AIM_WAIST[0], 486 - AIM_WAIST[1]), deg)
        paste(board, D, M["head"], (700, 368), (w[0] + n[0], w[1] + n[1]), head, HEAD_K)
        paste(board, S, M["aim"], AIM_WAIST, w, deg)
    return f


# 걸음: 뒤꿈치 딛기 → 몸무게 싣기 → 버티기 → 밀기 → 발끝 떼기 → 접어 들기 → 지나가기 → 뻗기. 다른 발은 반 바퀴 늦다
STEP = [(70, 0, -10), (36, 0, 0), (0, 0, 0), (-36, 0, 8), (-72, 0, 30), (-62, 30, 48), (-8, 40, 24), (48, 20, -6)]
TALL = [253, 253, 262, 260]
STAND = ((60, 0, 0), (-74, 0, 4), 248)
POSES = {f"walk{i}": lambda i=i: body(STEP[i], STEP[(i + 4) % 8], TALL[i % 4], carry()) for i in range(8)}
POSES["aim"] = lambda: body(*STAND, aim())
POSES["fire"] = lambda: body(*STAND, aim(8, -3, 0, 3))
POSES["kick"] = lambda: body(*STAND, aim(3, -10, 1, -3))


def main():
    for name, make in POSES.items():
        b = make()
        b[..., 3] *= 255
        Image.fromarray(b.round().clip(0, 255).astype(np.uint8)).save(CUT / f"soldier_napoleon_{name}.webp", quality=90, method=6)
    print("병사 자세", len(POSES))


if __name__ == "__main__":
    main()
