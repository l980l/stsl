#!/usr/bin/env python3
"""배경을 도트 그림으로 바꿔 assets/pixel/bg/ 에 뽑는다. 물체와 휴식처 그림은 원본을 변환하고, 구름·산등성이·땅 무늬처럼 게임이 도형으로 그리던 것만 여기서 만든다.

  python3 tools/pixel/bg.py                    전부 (Pillow, numpy 필요)
  python3 tools/pixel/bg.py objects [신화 …]   물체 (전부 뽑으면 표 bg_sheets.gd 도 다시 쓴다)
  python3 tools/pixel/bg.py scenery | scenes   하늘·땅 조각 | 휴식처 그림
  python3 tools/pixel/bg.py --render           svg 를 다시 그려 cut/bg/ 에 넣는다 (Godot 필요, GODOT_BIN)

한 점 = 화면 2픽셀 (characters/pixel_sprite.gd 의 DOT). 물체는 놓이는 크기(TIERS)마다 따로 뽑아 늘리지 않고 놓는다.
"""
import itertools, json, math, os, subprocess, sys, tempfile, zlib
from multiprocessing import Pool
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from build import INK, TONES, oklab, premul_resize

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = ROOT / "assets/pixel/bg"
CUT = HERE / "cut/bg"
MYTHS = ("greek", "norse", "egyptian", "buddhist", "daoist", "japanese")
# 게임이 고르는 배율(0.17~1.05)을 이 단계로 맞춘다. 이웃 단계 차이가 19%라 어긋남은 최대 9%로, 원래 있던 ±10% 흔들림 안이다.
TIERS = (.17, .2, .24, .285, .34, .405, .48, .57, .68, .81, .96)
LARGE = ("temple", "longhouse", "pyramid", "pagoda", "shrine")  # 큰 건물은 0.61배까지만 놓인다
WIND_AMP = 9.0  # scene_background.gd 의 wind_amp 최댓값 — 흔들려도 옆 그림이 비치지 않게 그만큼 띄운다
BAYER = (np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) + .5) / 16


def snap(rgb):
    return np.clip(np.round(np.round(np.asarray(rgb, float) / 255 * TONES) * 255 / TONES), 0, 255).astype(np.uint8)


def true_snap(c):
    """가까운 단계 가운데 색조가 가장 덜 바뀌는 것 — 회색 돌이 단계에 맞추다 보라·초록으로 물들지 않게."""
    base = np.asarray(c, float) / 255 * TONES
    cand = np.array([[f(v) for f, v in zip(fs, base)] for fs in itertools.product((math.floor, math.ceil), repeat=3)]).clip(0, TONES) * 255 / TONES
    d = oklab(cand) - oklab(c)
    return np.round(cand[(d ** 2 @ [1, 6, 6]).argmin()]).astype(np.uint8)


def bayer(h, w):
    return np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w]


def shift(m, dy, dx, fill=False):
    o = np.full_like(m, fill)
    h, w = m.shape[:2]
    o[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = m[max(0, -dy):h + min(0, -dy), max(0, -dx):w + min(0, -dx)]
    return o


def noise(rng, h, w, sy, sx, wrap=False):
    """-1~1 사이의 부드러운 얼룩. sy·sx 는 얼룩 하나의 크기(점)."""
    gh, gw = math.ceil(h / sy) + 2, math.ceil(w / sx) + (0 if wrap else 2)
    g = rng.uniform(-1, 1, (gh, gw))
    y, x = np.arange(h) / sy, np.arange(w) * (gw / w if wrap else 1 / sx)
    yi, xi = y.astype(int), x.astype(int)
    fy, fx = (y - yi)[:, None], (x - xi)[None]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b = g[yi][:, xi % gw], g[yi][:, (xi + 1) % gw]
    c, d = g[yi + 1][:, xi % gw], g[yi + 1][:, (xi + 1) % gw]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def palette(rgb, n):
    """가장 먼 색부터 뽑은 뒤 다듬는다 (build.Dots 와 같은 방식). 돌려주는 값: 기준색(oklab), 칠할 색."""
    if len(rgb) > 9000:
        rgb = rgb[np.random.default_rng(1).choice(len(rgb), 9000, replace=False)]
    lab = oklab(rgb)
    cs = [lab.mean(0)]
    for _ in range(n - 1):
        cs.append(lab[np.argmax(np.min([((lab - c) ** 2).sum(1) for c in cs], 0))])
    cs = np.array(cs)
    for _ in range(12):
        near = ((lab[:, None] - cs[None]) ** 2).sum(-1).argmin(1)
        cs = np.array([lab[near == i].mean(0) if (near == i).any() else cs[i] for i in range(len(cs))])
    used = [i for i in range(len(cs)) if (near == i).any()]
    return cs[used], np.array([true_snap(rgb[near == i].mean(0)) for i in used])


def nearest(rgb, cs):
    lab = oklab(rgb)
    return np.concatenate([((p[:, None] - cs[None]) ** 2).sum(-1).argmin(1) for p in np.array_split(lab, len(lab) // 20000 + 1)])


# ── 물체 ────────────────────────────────────────────────────
def kind_of(name):
    if name.endswith("_flame"):
        return "flame"
    if name.endswith("_leaves"):
        return "needle" if name.startswith(("cypress", "spruce", "pine")) else "thin" if name.startswith(("bamboo", "palm", "weeping_willow")) else "leaf"
    if any(k in name for k in ("grass", "flower", "lotus", "edelweiss", "chrysanthemum")) and not name.startswith("column"):
        return "thin"
    if name.endswith("_trunk"):
        return "thin" if name.startswith("bamboo") else "wood"
    return "wood" if name.startswith(("longhouse", "torii")) else "stone"


def clumps(rng, h, w, ry, rx):
    """잎 덩어리: 덩어리마다 왼쪽 위가 밝고 오른쪽 아래가 어둡다. 돌려주는 값: 밝기(-1~1), 덩어리 가장자리까지의 거리."""
    gy, gx = np.mgrid[0:math.ceil(h / ry) + 2, 0:math.ceil(w / rx) + 2]
    py = ((gy - .5 + rng.uniform(-.35, .35, gy.shape)) * ry).ravel()
    px = ((gx - .5 + rng.uniform(-.35, .35, gx.shape) + (gy % 2) * .5) * rx).ravel()
    yy, xx = np.mgrid[0:h, 0:w]
    dy, dx = (yy[..., None] - py) / ry, (xx[..., None] - px) / rx
    i = (dy ** 2 + dx ** 2).argmin(-1)[..., None]
    dy, dx = np.take_along_axis(dy, i, -1)[..., 0], np.take_along_axis(dx, i, -1)[..., 0]
    return np.clip(-(dy * 1.25 + dx * .7), -1, 1), np.hypot(dy, dx)


def shade(rng, kind, on, s):
    """원본의 매끈한 면에 얹는 결 — 밝기에 곱하는 값."""
    h, w = on.shape
    f = np.ones((h, w))
    if kind in ("leaf", "needle"):
        r = np.clip(9 * s + 1.6, 2.6, 8)
        c, _ = clumps(rng, h, w, r * (.62 if kind == "leaf" else .8), r * (1 if kind == "leaf" else .7))
        f += c * (.24 if kind == "leaf" else .3)
    elif kind == "wood":
        f += noise(rng, h, w, 9, 1.3) * .13
    elif kind == "stone":
        f += noise(rng, h, w, 4, 6) * .045
        speck = rng.random((h, w))
        f[speck > .982] -= .11
        f[speck < .012] += .08
    if kind not in ("thin", "flame"):
        edge = .16 if kind != "stone" else .2
        f[on & ~shift(on, 1, 0)] += edge  # 위쪽 가장자리에 빛
        f[on & ~shift(on, 0, 1)] += edge * .5
        f[on & ~shift(on, -1, 0)] -= edge
        f[on & ~shift(on, 0, -1)] -= edge * .8
    return f


def threads(al):
    """한 점보다 가는 줄기·끈·창대의 자리. 그냥 줄이면 끊어지므로 줄마다 가장 진한 점을 남긴다."""
    out = np.zeros_like(al, bool)
    for d in ((0, 1), (1, 0)):
        lo, hi = shift(al, *d, 0), shift(al, -d[0], -d[1], 0)
        far = np.maximum(shift(al, d[0] * 2, d[1] * 2, 0), shift(al, -d[0] * 2, -d[1] * 2, 0))
        out |= (al > .12) & (al >= lo) & (al > hi) & (far < .3) & (al + lo + hi < 1.6)
    return out


def down(im, kind, s, rng):
    """원본(2배로 그린 svg)을 배율 s 의 점 크기로 줄인다. 색과 채운 자리."""
    size = (max(1, round(im.width * s / 4)), max(1, round(im.height * s / 4)))
    a = np.asarray(im).copy()
    clear = a[..., 3] > (235 if kind == "flame" else 110)
    if kind != "flame":  # 옅고 검은 바닥 그림자는 게임이 따로 그린다
        clear &= (a[..., 3] > 215) | (a[..., :3].max(-1) > 34)
        a[..., 3] = np.where(clear, 255, 0)
    d = np.asarray(premul_resize(Image.fromarray(a), size)).astype(float)
    solid = np.asarray(Image.fromarray(clear.astype(np.float32)).resize(size, Image.BOX))
    line = threads(solid)
    if kind == "flame":  # 불빛과 연기는 점을 성기게 찍어 옅게 한다
        return d[..., :3], (d[..., 3] / 255 > .16 + bayer(*size[::-1]) * .5) | line
    # 가장자리의 색은 고르게 평균 낸 값이 정확하다 (선명하게 줄인 값은 거의 빈 칸에서 튄다)
    flat = a[..., :3] * clear[..., None].astype(np.float32)
    flat = np.stack([np.asarray(Image.fromarray(flat[..., i]).resize(size, Image.BOX)) for i in range(3)], -1) / np.maximum(solid, 1e-3)[..., None]
    rgb = np.where((solid < .6)[..., None], flat, d[..., :3])
    # 칠한 넓이가 원본과 같아지는 문턱
    v = np.sort(solid.ravel())[::-1]
    on = solid >= min(np.clip(v[min(len(v) - 1, round(solid.sum()))], .22, .5), v[0])
    if kind in ("leaf", "needle") and min(size) > 12:  # 잎 가장자리를 덩어리 모양으로 1점쯤 울퉁불퉁하게
        r = np.clip(9 * s + 1.6, 2.6, 8)
        soft = np.asarray(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.1))) / 255
        _, far = clumps(rng, *size[::-1], r * .62, r)
        on = soft > .5 + np.clip(far - .45, -.3, .4) * .9
    known = solid > .05
    for _ in range(4):  # 원본에 없던 자리는 옆 색으로 채운다
        ways = ((1, 0), (-1, 0), (0, 1), (0, -1))
        n = sum(shift(known, *w).astype(float) for w in ways)
        c = sum(shift(rgb * known[..., None], *w, 0) for w in ways)
        new = ~known & (n > 0)
        rgb[new] = c[new] / n[new][:, None]
        known = known | new
    return rgb, on | line


def drop_specks(on, least):
    """least 점보다 작은 외딴 조각을 뺀다. 가는 가지는 대각선으로만 이어지므로 여덟 방향을 붙은 것으로 센다."""
    ways = [(y, x) for y in (-1, 0, 1) for x in (-1, 0, 1) if y or x]
    lab = np.where(on, np.arange(on.size).reshape(on.shape) + 1, 0)
    while True:
        n = np.max([lab, *(shift(lab, *d, 0) for d in ways)], 0) * on
        if (n == lab).all():
            break
        lab = n
    ids, cnt = np.unique(lab[on], return_counts=True)
    return on & ~np.isin(lab, ids[cnt < least])


def convert(path):
    """그림 한 장 → 배율마다 [RGBA 배열, 발밑에서 왼쪽 위까지 x·y]."""
    name = path.stem
    kind = kind_of(name)
    im = Image.open(path).convert("RGBA")
    tiers = [s for s in TIERS if not (name.startswith(LARGE) and s > .57)]
    layers = []
    for s in tiers:
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        rgb, on = down(im, kind, s, rng)
        if kind != "flame":
            clean = drop_specks(on, 2 if kind == "thin" else 3)
            on = clean if clean.any() else on
        layers.append((np.clip(rgb * shade(rng, kind, on, s)[..., None], 0, 255), on))
    cs, pal = palette(np.concatenate([c[o] for c, o in layers[-3:]]), {"leaf": 9, "needle": 8, "thin": 10, "flame": 9, "wood": 13, "stone": 17}[kind])
    out = []
    for rgb, on in layers:
        h, w = on.shape
        o = np.zeros((h + 2, w + 2, 4), np.uint8)
        body = np.zeros((h + 2, w + 2), bool)
        body[1:-1, 1:-1] = on
        o[body, :3] = pal[nearest(rgb[on], cs)] if on.any() else 0
        o[body, 3] = 255
        if kind != "flame":  # 바깥 1점 외곽선 — 이웃 색이 조금 섞인 어두운 색이라 캐릭터의 먹선보다 약하다
            around = [(shift(body, *d), shift(o[..., :3], *d, 0)) for d in ((1, 0), (-1, 0), (0, 1), (0, -1))]
            n = sum(m.astype(int) for m, _ in around)
            mean = sum(c.astype(float) * m[..., None] for m, c in around) / np.maximum(n, 1)[..., None]
            line = (n > 0) & ~body
            mix = .42 if kind == "thin" else .2
            o[line, :3] = snap(np.array(INK) * (1 - mix) + mean[line] * mix)
            o[line, 3] = 255
        ys, xs = np.where(o[..., 3] > 0)
        x0, y0 = xs.min(), ys.min()
        out.append((o[y0:ys.max() + 1, x0:xs.max() + 1], int(x0 - 1 - w // 2), int(y0 - 1 - h), h))
    return tiers, out


def build_object(job):
    """물체 하나(나뉜 조각은 한 장에 모은다)를 그림으로 저장하고 표를 돌려준다."""
    myth, obj, parts = job
    rows, y, wide, meta = [], 1, 1, {}
    for part, path in parts:
        tiers, imgs = convert(path)
        x, tall, m = 1, 0, []
        for s, (a, ox, oy, full) in zip(tiers, imgs):
            pad = math.ceil(WIND_AMP * s / 2) + 1
            rows.append((a, x + pad, y))
            m.append([x + pad, y, a.shape[1], a.shape[0], ox, oy, full])
            x += a.shape[1] + pad * 2
            tall = max(tall, a.shape[0])
        meta[part] = m
        y += tall + 2
        wide = max(wide, x)
    sheet = np.zeros((y, wide, 4), np.uint8)
    for a, x, y in rows:
        sheet[y:y + a.shape[0], x:x + a.shape[1]] = a
    (OUT / myth).mkdir(parents=True, exist_ok=True)
    Image.fromarray(sheet).save(OUT / myth / f"{obj}.png", optimize=True)
    return obj, meta


def objects(myths):
    jobs = []
    for myth in myths:
        by = {}
        for f in sorted((CUT / "objects" / myth).glob("*.webp")):
            obj, _, part = f.stem.rpartition("_")
            if part not in ("trunk", "leaves", "base", "flame"):
                obj, part = f.stem, ""
            by.setdefault(obj, []).append((part, f))
        # 나뉜 물체의 통짜 원본(그리스 12장)은 게임이 쓰지 않으므로 뽑지 않는다
        jobs += [(myth, o, [p for p in ps if p[0]] or ps) for o, ps in by.items()]
    with Pool(2) as pool:
        table = dict(pool.map(build_object, jobs, chunksize=1))
    print(f"물체 {len(table)}개, 조각 {sum(map(len, table.values()))}장")
    if set(myths) == set(MYTHS):
        rows = "\n".join(f"\t{json.dumps(k)}: {json.dumps(v)}," for k, v in table.items())
        (OUT / "bg_sheets.gd").write_text(
            "# assets/pixel/bg/bg_sheets.gd\n# 자동 생성: python3 tools/pixel/bg.py — 직접 고치지 않는다.\n"
            "# 물체 → 조각(통짜는 \"\") → 배율마다 [그림 속 x, y, 너비, 높이, 발밑에서 왼쪽 x, 발밑에서 위쪽 y, 원본 전체 높이] (점 단위)\n"
            f"extends RefCounted\n\nconst TIERS := {json.dumps(TIERS)}\nconst OBJECTS := {{\n{rows}\n}}\n")


# ── 하늘과 땅 조각 (흰색~회색. 게임이 신화·막·시간의 색을 곱한다) ───────────
def save(name, a):
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray(a).save(OUT / f"{name}.png", optimize=True)


def gray(tone, alpha):
    t = snap(np.repeat((np.clip(tone, 0, 1) * 255)[..., None], 3, -1))
    return np.dstack([t, np.where(alpha, 255, 0).astype(np.uint8) if alpha.dtype == bool else alpha])


def cloud(i):
    rng = np.random.default_rng(40 + i)
    w, h = int(rng.integers(130, 215)), int(rng.integers(26, 36))
    yy, xx = np.mgrid[0:h, 0:w]
    base = h - 5
    top = np.full((h, w), -9.0)  # 봉우리마다 위가 밝은 공처럼 칠한다
    on = np.zeros((h, w), bool)
    n = int(rng.integers(9, 13))
    for k in range(n):
        t = (k + .5) / n
        r = (4 + (h * .52 - 4) * math.sin(math.pi * t) ** .8) * rng.uniform(.72, 1.05)
        cx, cy = w * (.07 + .86 * t) + rng.uniform(-3, 3), base - r * rng.uniform(.55, .95)
        d = np.hypot((xx - cx) / 1.45, yy - cy) / r
        m = (d < 1) & (yy < base + rng.integers(-1, 2))
        on |= m
        top = np.where(m, np.maximum(top, -(yy - cy) / r * .8 - (xx - cx) / r * .25), top)
    t = .5 + top * .3 - (yy / h - .5) * .5
    lv = np.floor(np.clip(t, 0, .999) * 3 + (bayer(h, w) - .5) * .8).clip(0, 3)
    tail = (yy >= base - 2) & (bayer(h, w) > .55)  # 밑단은 성기게 풀어진다
    return gray(.76 + lv * .08, on & ~tail)


def ridge(i):
    """지평선 산등성이. 원래처럼 봉우리 11개를 잇고, 잔 굴곡과 빛 받는 비탈을 더한다."""
    rng = np.random.default_rng(70 + i)
    w, h = 1060, 56
    px = np.linspace(0, w, 11)
    ph = rng.uniform(.4, 1, 11) * 47.5
    x = np.arange(w)
    y = np.interp(x, px, ph) + noise(rng, 1, w, 1, 13)[0] * 2.6 + noise(rng, 1, w, 1, 4)[0] * 1.3
    top = np.round(h - y).astype(int)
    yy, xx = np.mgrid[0:h, 0:w]
    on = yy >= top[None]
    deep = (yy - top[None]) / 26
    lit = np.interp(x, (px[:-1] + px[1:]) / 2, np.sign(np.diff(ph)))[None]  # 왼쪽 비탈이 밝다
    skew = noise(rng, h, w + h, 7, 9)
    f = np.take_along_axis(skew, (xx + yy // 2), 1)
    t = .45 + lit * .22 + f * .38 + deep * .25
    lv = np.floor(np.clip(t, 0, .999) * 4 + (bayer(h, w) - .5) * .7).clip(0, 3)
    tone = .74 + lv * .075
    tone[on & ~shift(on, 1, 0)] = 1.0
    return gray(tone, on)


def disc(r, moon):
    n = int(r * 2 + 3)
    yy, xx = np.mgrid[0:n, 0:n] - n // 2
    d = np.hypot(yy, xx)
    t = 1 - (d / r) ** 2 * .16 + (bayer(n, n) - .5) * .05
    if moon:
        t -= np.clip((xx + yy) / r, 0, 1) * .16
        for cy, cx, cr in ((-6, -4, 4.2), (3, 6, 3.2), (7, -5, 2.6), (-3, 8, 2.0), (1, -10, 1.8)):
            t -= (np.hypot(yy - cy, xx - cx) < cr) * .13
    return gray(np.floor(np.clip(t, 0, 1) * 14) / 14, d < r)


def halo(r):
    n = int(r * 2 + 3)
    yy, xx = np.mgrid[0:n, 0:n] - n // 2
    a = np.clip(1 - np.hypot(yy, xx) / r, 0, 1)
    lv = np.floor(a * 4 + bayer(n, n)) / 4  # 고리 네 겹을 점 섞기로 잇는다
    return gray(np.ones((n, n)), (np.clip(lv, 0, 1) * 255).astype(np.uint8))


GROUND = (1152, 405)  # 지평선부터 화면 아래까지


def ground(myth):
    """땅 무늬. 검은 점·흰 점을 옅게 얹는다. 가까울수록 얼룩과 풀포기가 커진다."""
    w, h = GROUND
    rng = np.random.default_rng(zlib.crc32(myth.encode()))
    a = np.zeros((h, w, 4), np.uint8)
    b = bayer(h, w)
    y = np.arange(h)
    v = np.cumsum(1 / (2.2 + y * .052))  # 원근: 멀리 있는 줄일수록 촘촘하다
    big, small = (noise(rng, 400, w, sy, sx, True) for sy, sx in ((9, 72), (4, 26)))
    at = np.clip(v * 6, 0, 398)
    lo, part = at.astype(int), (at % 1)[:, None]
    t = sum((n[lo] * (1 - part) + n[lo + 1] * part) * k for n, k in ((big, .75), (small, .55)))
    if myth == "egyptian":  # 바람이 만든 모래 물결
        xx = np.arange(w)[None]
        t = t * .55 + np.sin(v[:, None] * 2.3 + np.sin(xx * math.tau / w * 5) * 1.7 + np.sin(xx * math.tau / w * 13 + 1) * .5) * .42
    near = np.clip(y / 90, .25, 1)[:, None]
    k = t * near + (b - .5) * .12

    def put(m, c, al):
        a[m] = (c, c, c, al)
    put(k < -.3, 0, 34), put(k < -.52, 0, 58)
    put(k > .34, 255, 10), put(k > .56, 255, 19)

    def dot(yy, xx, c, al):
        if 0 <= yy < h:
            a[int(yy), int(xx) % w] = (c, c, c, al)
    items = {"greek": (.62, .3), "norse": (.35, .5), "egyptian": (.12, .75), "buddhist": (.72, .16), "daoist": (.45, .45), "japanese": (.66, .22)}[myth]
    for _ in range(620):
        yy = h * rng.uniform(.03, 1) ** .8
        xx, s, r = rng.integers(w), 1 + yy / h * 3.2, rng.random()
        if r < items[0]:  # 풀포기: 가운데가 높고 양옆으로 벌어진 잎
            for bl in range(-round(s * .8), round(s * .8) + 1):
                tall = max(1, round(s * rng.uniform(.9, 1.7) - abs(bl) * .5))
                for q in range(tall):
                    dot(yy - q, xx + bl * 2 + (np.sign(bl) if q > tall / 2 else 0), 0, 120)
                if s > 2:
                    dot(yy - tall, xx + bl * 2 + np.sign(bl), 255, 46)
        elif r < items[0] + items[1]:  # 자갈: 위는 밝고 아래는 어둡다
            rw = max(1, round(s * rng.uniform(.6, 1.3)))
            rh = max(1, round(rw * .55))
            for q in range(-rh, rh + 1):
                span = round(rw * math.sqrt(max(0, 1 - (q / (rh + .4)) ** 2)))
                for p in range(-span, span + 1):
                    dot(yy + q, xx + p, *((255, 52) if q < 0 else (0, 70) if q < rh else (0, 120)))
        else:  # 짧은 금·흙 줄
            for p in range(round(s * rng.uniform(1.5, 4))):
                dot(yy + (p // 3) % 2, xx + p, 0, 90)
    a[:3, :, 3] = 0
    return a


def scenery():
    for i in range(6):
        save(f"cloud_{i}", cloud(i))
    for i in range(4):
        save(f"ridge_{i}", ridge(i))
    save("sun", disc(29, False)), save("moon", disc(19.5, True)), save("halo", halo(68)), save("halo_small", halo(33))
    for m in MYTHS:
        save(f"ground_{m}", ground(m))
    w = np.zeros((9, 3, 4), np.uint8)  # 빗줄기: 아래가 진하고 살짝 기울었다
    for y, al in enumerate((60, 60, 110, 110, 170, 170, 220, 255, 255)):
        w[y, 0 if y < 4 else 1] = (255, 255, 255, al)
    save("rain", w)
    big = np.full((4, 4, 4), 255, np.uint8)
    big[::3, ::3, 3] = 0
    save("snow_big", big), save("snow_small", big[1:3, 1:3])
    # 새: 원본을 게임이 놓는 크기(0.7배)로 줄이고, 등 위의 날개만 올린 모습과 내린 모습을 더한다
    im = Image.open(CUT / "critters/bird.webp").convert("RGBA")
    rgb, on = down(im, "thin", .7, None)
    h, w = on.shape[0] + 8, on.shape[1]
    s = np.zeros((h, w * 2, 4), np.uint8)
    for f, up in ((0, -1), (1, 1)):
        body = np.zeros((h, w, 4), np.uint8)
        body[4:-4][on] = np.dstack([snap(rgb), np.full(on.shape, 255, np.uint8)])[on]
        for q in range(5):  # 끝으로 갈수록 좁아지며 꼬리 쪽으로 젖혀지는 날개
            body[9 + (q + (up > 0)) * up, 8 - q // 2:14 - q] = (*snap((14, 14, 22)), 255)
        s[:, f * w:f * w + w] = body
    save("bird", s)
    print("하늘·땅 조각 저장")


# ── 휴식처 그림 ──────────────────────────────────────────────
def scene(path):
    im = Image.open(path).convert("RGB").filter(ImageFilter.MedianFilter(3))  # 종이 결은 점으로 바꾸면 지저분한 얼룩이 된다
    im = im.filter(ImageFilter.UnsharpMask(radius=1.8, percent=90, threshold=0)).resize((im.width // 2, im.height // 2), Image.LANCZOS)
    a = np.asarray(im).astype(float)
    h, w = a.shape[:2]
    cs, pal = palette(a.reshape(-1, 3), 56)
    a = np.clip(a + (bayer(h, w)[..., None] - .5) * 6, 0, 255)  # 하늘의 띠를 점으로 풀어 준다
    idx = nearest(a.reshape(-1, 3), cs).reshape(h, w)
    save(path.stem, pal[idx])
    return path.stem


def scenes():
    with Pool(2) as pool:
        print("그림", pool.map(scene, sorted((ROOT / "assets/art/scenes").glob("rest_*.png")), chunksize=1))


def render():
    with tempfile.TemporaryDirectory() as t:
        subprocess.run([os.environ.get("GODOT_BIN", "/Applications/Godot_mono.app/Contents/MacOS/Godot"), "--headless", "--path", str(ROOT),
                        "-s", "res://tools/pixel/bg_render.gd"], env={**os.environ, "BG_OUT": t}, check=True)
        store(Path(t))


def store(src):
    for f in sorted(src.rglob("*.png")):
        to = (CUT / f.relative_to(src)).with_suffix(".webp")
        to.parent.mkdir(parents=True, exist_ok=True)
        Image.open(f).save(to, lossless=True, method=6)


def main():
    args = sys.argv[1:]
    if "--render" in args:
        return render()
    what = args[0] if args else "all"
    if what in ("all", "objects"):
        objects(args[1:] or MYTHS)
    if what in ("all", "scenery"):
        scenery()
    if what in ("all", "scenes"):
        scenes()


if __name__ == "__main__":
    main()
