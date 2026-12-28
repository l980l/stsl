#!/usr/bin/env python3
"""원본 일러스트를 도트 그림으로 바꿔 게임이 읽는 파일로 뽑는다. 새로 그리지 않으므로 비율·옷·자세가 원본과 같다.

  python3 tools/pixel/build.py                전부 (Pillow, numpy, scipy 필요)
  python3 tools/pixel/build.py 이름 …         그 캐릭터만. pixel_sheets.gd 는 그대로 두고 meta/ 만 고친다
  python3 tools/pixel/build.py --cut [이름 …] 배경 지우기부터 다시 (맥 전용, cut.swift)
  python3 tools/pixel/build.py --table        meta/ 를 모아 pixel_sheets.gd 만 다시 쓴다

chars/*.py (캐릭터 표) + cut/*.webp (배경 지운 그림) → assets/pixel/characters/*.png, meta/*.json → assets/pixel/pixel_sheets.gd
아이콘은 icons.py 가 만든다.
"""
import json, math, runpy, subprocess, sys, tempfile
from multiprocessing import Pool
from pathlib import Path
import numpy as np
import joints
import moves
import poses
from acting import act
from choreo import FPS, LIGHT, Stage
from complete import OPEN, complete
from PIL import Image, ImageDraw, ImageFilter

from skeleton import DOT

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = ROOT / "assets/pixel"
CUT = HERE / "cut"
CUT_H = 640  # 지운 그림을 보관하는 높이 — 도트 높이의 네 배쯤이면 충분하다
INK = (12, 11, 20)
TONES = 32  # assets/shaders/pixel_pass.gdshader 의 tones 와 같은 수 — 색을 그 단계에 맞춰 셰이더 점무늬가 끼지 않게 한다

# h: 서 있는 키(점). 화면에서는 한 점이 2픽셀(pixel_sprite.gd 의 DOT).
# face: 차례 표시줄 얼굴의 가운데 [가로, 세로] (지운 그림에서의 비율). kind: 몸 —
#   human 두 발, beast 네발, low 납작하고 넓은 몸, heavy 골렘·거인(조금 작게 움직임), float 떠 있음(위아래로 흔들림), serpent 뱀·용. 팔다리 움직임은 bones/ 와 acting.py 가 정한다.
# hide: 자르기 전에 회색으로 덮을 배경, keep: 꼭 남길 자리 (둘 다 원본 그림에서의 비율 다각형 목록).
# erase: 지울 자리(지운 그림에서의 비율 다각형). storm: 보라 폭풍 배경을 먼저 걷어낸다. round: 잘린 아랫단을 둥글게.
# lift: 밝기(1보다 크면 밝게), sat: 색 진하기, sharp: 또렷함, colors: 색 수.
# 지운 그림을 읽은 뒤 손보는 값(--cut 없이 바뀐다). 자리는 모두 지운 그림에서의 비율, 적힌 순서대로 한다.
#   wipe: 지울 다각형 목록. tone: [(다각형, 밝기 곱(빨강·초록·파랑 따로도 됨), 감마)] 그 자리만 밝게·어둡게(감마가 1보다 작으면 어두운 곳이 밝아진다).
#   graft: 다른 그림(또는 자기 그림)의 조각을 붙인다 — dict(src 이름, poly 떼어 낼 자리, pin 조각의 기준점, at 붙일 점, scale (가로, 세로), rot 도, flip 좌우 뒤집기, under 몸 뒤에).
#   fold: [(위, 아래, 배율)] 그 높이 구간만 세로로 줄인다.
# face_size: 얼굴 칸 한 변(점). 없으면 22. 차례 표시줄 칸은 44픽셀이라 22나 44가 또렷하다.
# kind="poses" (병사): 자세마다 그림이 따로 있다. cut/<이름>_<자세>.webp 는 모두 같은 크기이고 맨 아랫줄이 땅이다. src·--cut 은 쓰지 않는다.
#   h: tall 픽셀(지운 그림에서 몸의 키)이 몇 점이 되는지, foot: 발밑 가로 자리(픽셀), muzzle: 총구·포구·활 끝 [가로, 세로](픽셀, fire 첫 자세에서)
#   poses: {동작: (초당 프레임, 반복, [(자세, 머무는 박자, place() 에 넘길 값 dict), …])} — idle·march·fire 를 모두 둔다.
CHARS = {k: v for f in sorted((HERE / "chars").glob("*.py")) for k, v in runpy.run_path(str(f))["CHARS"].items()}
FACE = 22  # 얼굴 칸 한 변(점)
META = HERE / "meta"


# ── 배경 지우기 ─────────────────────────────────────────────
def trim(im, th=40):
    return im.crop(im.getchannel("A").point(lambda v: 255 * (v > th)).getbbox())


def storm_mask(im):
    h, s, v = np.moveaxis(np.asarray(im.convert("HSV")).astype(int), -1, 0)
    return (h > 175) & (h < 225) & (s > 60) & (v > 45)


def big_parts(on):
    """몸에서 떨어져 떠 있는 부스러기(가장 큰 덩어리의 2% 미만)를 뺀 자리."""
    parts = []
    left = set(zip(*map(np.ndarray.tolist, np.where(on))))
    while left:
        todo = [left.pop()]
        part = list(todo)
        while todo:
            y, x = todo.pop()
            for q in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if q in left:
                    left.remove(q), todo.append(q), part.append(q)
        parts.append(part)
    big = max(map(len, parts))
    keep = np.zeros_like(on)
    for part in parts:
        if len(part) > big * .02:
            keep[tuple(np.array(part).T)] = True
    return keep


def smooth_star(im):
    """원본 아래 구석(오른쪽 또는 왼쪽)에 찍힌 별 자국을 둘레 색으로 메운다. 몸에 겹치면 흰 점으로 남기 때문이다."""
    a = np.asarray(im).astype(np.float32).copy()
    h, w, _ = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    star = lambda cx, r=.037: (np.abs(xx - w * cx) / w) ** .66 + (np.abs(yy - h * .9593) / w) ** .66 < r ** .66
    gray = a.mean(-1)
    cx = max((.927, .073), key=lambda c: gray[star(c, .02)].mean() - gray[star(c, .06) & ~star(c, .04)].mean())  # 둘레보다 밝은 쪽
    m = star(cx)
    y0, x0 = round(h * .96 - w * .06), round(w * cx - w * .06)
    box = np.s_[y0:y0 + round(w * .12), x0:x0 + round(w * .12)]
    part, hole = a[box].copy(), m[box]
    known = ~hole
    while not known.all():  # 바깥에서 안쪽으로 한 겹씩
        n = sum(np.roll(known, s, ax).astype(np.float32) for s in (1, -1) for ax in (0, 1))
        c = sum(np.roll(part * known[..., None], s, ax) for s in (1, -1) for ax in (0, 1))
        new = ~known & (n > 0)
        part[new] = c[new] / n[new][:, None]
        known |= new
    a[box] = part
    return Image.fromarray(a.round().astype(np.uint8))


def cut_out(chars):
    CUT.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        (t / "in").mkdir(), (t / "out").mkdir()
        src = {}
        for name, c in chars.items():
            src[name] = smooth_star(Image.open(ROOT / f"assets/art/{c['src']}.png").convert("RGB"))
            pre = src[name].copy()
            if c.get("storm"):  # 폭풍을 밝은 회색으로 바꾸면 몸만 대상으로 잡힌다
                a = np.asarray(pre).copy()
                a[storm_mask(pre)] = 215
                pre = Image.fromarray(a)
            for poly in c.get("hide", []):
                ImageDraw.Draw(pre).polygon([(x * pre.width, y * pre.height) for x, y in poly], fill=(215, 215, 215))
            pre.save(t / "in" / f"{name}.png")
        subprocess.run(["swift", str(HERE / "cut.swift"), str(t / "out"), *map(str, sorted((t / "in").glob("*.png")))], check=True)
        for name, c in chars.items():
            im = src[name].copy()
            alpha = Image.open(t / "out" / f"{name}.png").convert("RGBA").getchannel("A")
            for poly in c.get("keep", []):
                ImageDraw.Draw(alpha).polygon([(x * im.width, y * im.height) for x, y in poly], fill=255)
            im.putalpha(alpha)
            im = trim(im)
            k = CUT_H / im.height
            im = premul_resize(im, (round(im.width * k), CUT_H))
            d = ImageDraw.Draw(im)
            for poly in c.get("erase", []):
                d.polygon([(x * im.width, y * im.height) for x, y in poly], fill=(0, 0, 0, 0))
            if c.get("round"):  # 화면 끝에서 잘린 그림: 아랫단 양쪽 모서리를 타원으로 깎는다
                w, h = im.size
                r = h * c["round"]
                yy, xx = np.mgrid[0:h, 0:w]
                a = np.asarray(im).copy()
                a[(yy > h - r) & (((xx - w / 2) / (w / 2)) ** 2 + ((yy - (h - r)) / r) ** 2 > 1)] = 0
                im = Image.fromarray(a)
            if c.get("storm"):  # 머리 사이에 남은 어두운 하늘: 무늬 없이 평평한 회색 덩어리
                a = np.asarray(im).copy()
                rgb = a[..., :3].astype(int)
                flat = np.asarray(im.convert("L").filter(ImageFilter.MaxFilter(5))).astype(int) - np.asarray(im.convert("L").filter(ImageFilter.MinFilter(5)))
                sky = (flat < 14) & (rgb.max(-1) - rgb.min(-1) < 16) & (rgb.max(-1) > 48) & (np.mgrid[0:im.height, 0:im.width][0] < im.height * .3)
                m = Image.fromarray((sky * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(7))
                a[np.asarray(m) > 0] = 0
                im = Image.fromarray(a)
            a = np.asarray(im).copy()
            a[~big_parts(a[..., 3] > 40)] = 0
            im = Image.fromarray(a)
            trim(im).save(CUT / f"{name}.webp", quality=90, method=6)
            print("배경 지움:", name)


# ── 도트로 바꾸기 ───────────────────────────────────────────
def premul_resize(im, size):
    a = np.asarray(im.convert("RGBA")).astype(np.float32)
    a[..., :3] *= a[..., 3:] / 255
    ch = [np.asarray(Image.fromarray(a[..., i]).resize(size, Image.LANCZOS if i < 3 else Image.BOX)) for i in range(4)]
    rgb = np.stack(ch[:3], -1) / np.maximum(ch[3], 1)[..., None] * 255
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), np.clip(ch[3], 0, 255)]).round().astype(np.uint8))


def oklab(rgb):
    c = np.asarray(rgb, float) / 255
    c = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
    m1 = np.array([[.4122214708, .5363325363, .0514459929], [.2119034982, .6806995451, .1073969566], [.0883024619, .2817188376, .6299787005]])
    m2 = np.array([[.2104542553, .793617785, -.0040720468], [1.9779984951, -2.428592205, .4505937099], [.0259040371, .7827717662, -.808675766]])
    return np.cbrt(c @ m1.T) @ m2.T


class Dots:
    """그림 한 장의 팔레트를 정하고, 같은 팔레트로 크기·기울기가 다른 프레임도 바꾼다."""

    def __init__(self, im, k, colors=32, gmax=1.25, sat=1.1, sharp=110, lift=1.0):
        self.k, self.sat, self.sharp = k, sat, sharp
        rgb, on = self._down(im)
        g = rgb[on] @ [.299, .587, .114]
        lo, hi = np.percentile(g, [2, 98.5])
        self.gain, self.mid = min(235 / max(hi - lo, 60), gmax), np.median(g)
        self.to = self.mid * lift * min(1.18, 1 + (gmax - 1) * .6)
        px = self._tone(rgb[on])
        lab = oklab(px)
        cs = [lab.mean(0)]
        for _ in range(colors - 1):  # 가장 먼 색부터 뽑아 훈장·눈 같은 작은 색도 살린다
            cs.append(lab[np.argmax(np.min([((lab - c) ** 2).sum(1) for c in cs], 0))])
        cs = np.array(cs)
        for _ in range(14):
            n = ((lab[:, None] - cs[None]) ** 2).sum(-1).argmin(1)
            cs = np.array([lab[n == i].mean(0) if (n == i).any() else cs[i] for i in range(len(cs))])
        used = [i for i in range(len(cs)) if (n == i).any()]
        self.cs = cs[used]
        self.pal = np.round(np.round(np.array([px[n == i].mean(0) for i in used]) / 255 * TONES) * 255 / TONES).astype(np.uint8)

    def learn(self, im, colors=8):
        """몸에 없는 색(쥐여 준 무기)을 팔레트에 더한다"""
        rgb, on = self._down(im)
        px = self._tone(rgb[on])
        lab = oklab(px)
        for _ in range(colors):
            far = ((lab[:, None] - self.cs[None]) ** 2).sum(-1).min(1)
            i = far.argmax()
            if far[i] < .002:
                return
            near = ((lab - lab[i]) ** 2).sum(-1) < .002
            self.cs = np.vstack([self.cs, lab[near].mean(0)])
            self.pal = np.vstack([self.pal, np.round(np.round(px[near].mean(0) / 255 * TONES) * 255 / TONES).astype(np.uint8)])

    def _down(self, im):
        a = im.getchannel("A")
        if self.sharp:
            im = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=.9 / self.k, percent=self.sharp, threshold=0))
            im.putalpha(a)
        d = np.asarray(premul_resize(im, (max(1, round(im.width * self.k)), max(1, round(im.height * self.k)))))
        return d[..., :3].astype(float), d[..., 3] > 118

    def _tone(self, rgb):
        f = (rgb - self.mid) * self.gain + self.to
        g = (f @ [.299, .587, .114])[..., None]
        return np.clip(g + (f - g) * self.sat, 0, 255)

    def frame(self, im):
        """색 번호 배열 (-1 = 빈칸). 외딴 점은 색이 비슷할 때만 이웃에 합친다."""
        rgb, on = self._down(im)
        idx = np.full(on.shape, -1)
        idx[on] = ((oklab(self._tone(rgb[on]))[:, None] - self.cs[None]) ** 2).sum(-1).argmin(1)
        out, (h, w) = idx.copy(), idx.shape
        for y, x in zip(*np.where(idx >= 0)):
            nb = [idx[j, i] for j, i in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)) if 0 <= j < h and 0 <= i < w and idx[j, i] >= 0]
            if nb and idx[y, x] not in nb:
                b = max(set(nb), key=nb.count)
                if ((self.cs[b] - self.cs[idx[y, x]]) ** 2).sum() < .006:
                    out[y, x] = b
        out[~big_parts(out >= 0)] = -1
        return out

    def image(self, idx):
        """색을 입히고 바깥에 1점 외곽선을 두른다."""
        m = np.pad(idx, 1, constant_values=-1)
        on = m >= 0
        e = np.zeros_like(on)
        e[1:] |= on[:-1]; e[:-1] |= on[1:]; e[:, 1:] |= on[:, :-1]; e[:, :-1] |= on[:, 1:]
        o = np.zeros((*m.shape, 4), np.uint8)
        o[on, :3] = self.pal[m[on]]
        o[on, 3] = 255
        o[e & ~on] = (*(round(round(v / 255 * TONES) * 255 / TONES) for v in INK), 255)
        return o


# ── 움직임: 다 바꾼 도트를 줄 단위로 옮긴다. 다시 줄이지 않으니 무늬가 지글거리지 않는다 ─────
CANVAS = (640, 290, 320, 250)  # 작업판 너비·높이, 발밑 x·y


def place(idx, foot, lean=0, dx=0, grow=0, sway=0, phase=0.0, fold=.38, up=0):
    """lean 머리가 앞으로 나가는 점, grow 가슴 높이에서 늘리는(+)·접는(-) 줄 수, sway 뱀처럼 좌우로 흐르는 폭, up 떠오르는 점."""
    W, H, fx, fy = CANVAS
    h, w = idx.shape
    rows = list(range(h))
    cut = round(h * fold)
    # 가슴부터 발목까지 고르게 나눠 빼거나 겹친다. 한곳에 몰면 몸이 끊겨 보인다.
    at = {round(cut + (h * .92 - cut) * i / max(1, abs(grow))) for i in range(abs(grow))}
    rows = [y for y in rows for _ in range((0 if grow < 0 else 2) if y in at else 1)]
    o, n = np.full((H, W), -1), len(rows)
    for j, y in enumerate(rows):
        t = 1 - (j + 1) / n  # 발 0 → 머리 1
        x0 = fx - foot + dx + round(lean * t ** 1.4) + round(sway * t * math.sin(phase + t * 5))
        o[fy - up - n + j + 1, x0:x0 + w] = idx[y]
    return o


def poly_mask(size, poly):
    m = Image.new("L", size)
    ImageDraw.Draw(m).polygon([(x * size[0], y * size[1]) for x, y in poly], fill=255)
    return m


def fold_rows(im, zones, t=1.0):
    """zones 높이 구간만 세로로 줄인다. t 는 진행(0~1)."""
    parts, y = [], 0
    for a, b, f in [*zones, (1, 1, 1)]:
        a, b = round(a * im.height), round(b * im.height)
        if a > y:
            parts.append(im.crop((0, y, im.width, a)))
        if b > a:
            parts.append(premul_resize(im.crop((0, a, im.width, b)), (im.width, max(1, round((b - a) * (1 - (1 - f) * t))))))
        y = b
    out = Image.new("RGBA", (im.width, sum(p.height for p in parts)))
    y = 0
    for p in parts:
        out.paste(p, (0, y))
        y += p.height
    return out


def touch_up(im, c):
    if not any(k in c for k in ("wipe", "tone", "graft", "fold")):
        return im
    a = np.asarray(im).copy()
    for poly in c.get("wipe", []):
        a[np.asarray(poly_mask(im.size, poly)) > 0] = 0
    for poly, gain, gamma in c.get("tone", []):
        m = np.asarray(poly_mask(im.size, poly).filter(ImageFilter.GaussianBlur(4)))[..., None] / 255
        rgb = a[..., :3].astype(float)
        a[..., :3] = np.clip(rgb * (1 - m) + (rgb / 255) ** gamma * 255 * gain * m, 0, 255).round()
    im = Image.fromarray(a)
    w, h = im.size
    pad = max(w, h)
    big = Image.new("RGBA", (w + 2 * pad, h + 2 * pad))
    big.paste(im, (pad, pad))
    for g in c.get("graft", []):
        src = Image.open(CUT / f"{g['src']}.webp").convert("RGBA")
        p = np.asarray(src).copy()
        p[np.asarray(poly_mask(src.size, g["poly"])) == 0] = 0
        sx, sy = g.get("scale", (1, 1))
        piece = premul_resize(Image.fromarray(p), (round(src.width * sx), round(src.height * sy)))
        px, py = g["pin"][0] * piece.width, g["pin"][1] * piece.height
        if g.get("flip"):
            piece, px = piece.transpose(Image.FLIP_LEFT_RIGHT), piece.width - px
        layer = Image.new("RGBA", big.size)
        x, y = pad + g["at"][0] * w, pad + g["at"][1] * h
        layer.paste(piece, (round(x - px), round(y - py)))
        if g.get("rot"):
            layer = layer.convert("RGBa").rotate(g["rot"], Image.BICUBIC, center=(x, y)).convert("RGBA")
        big = Image.alpha_composite(layer, big) if g.get("under") else Image.alpha_composite(big, layer)
    a = np.asarray(big).copy()
    a[~big_parts(a[..., 3] > 40)] = 0
    im = trim(Image.fromarray(a))
    return fold_rows(im, c["fold"]) if "fold" in c else im


def pose_motions(name, c):
    ims = {f[0]: Image.open(CUT / f"{name}_{f[0]}.webp").convert("RGBA") for v in c["poses"].values() for f in v[2]}
    if len({i.size for i in ims.values()}) != 1:
        raise SystemExit(f"{name}: 자세 그림의 크기가 서로 다르다")
    im = ims[c["poses"]["idle"][2][0][0]]
    d = Dots(im, c["h"] / c["tall"], colors=c.get("colors", 32), sat=c.get("sat", 1.1), sharp=c.get("sharp", 100), lift=c.get("lift", 1.0))
    idx = {k: d.frame(i) for k, i in ims.items()}
    foot = round(c["foot"] * d.k)
    m = {a: (fps, loop, [place(idx[f[0]], foot, **(f[2] if len(f) > 2 else {})) for f in fs], [f[1] for f in fs]) for a, (fps, loop, fs) in c["poses"].items()}
    return d, idx[c["poses"]["idle"][2][0][0]], foot, m


def prepare(name, c):
    """(손질하고 잘린 곳까지 이은 그림, 한 점의 배율, 그 그림에 맞춘 설정)"""
    im = touch_up(Image.open(CUT / f"{name}.webp").convert("RGBA"), c)
    k = c["h"] / im.height
    if name in OPEN:
        im, (w, h) = trim(im), im.size
        im, (dx, dy) = complete(im, OPEN[name])
        c = {**c, "face": ((c["face"][0] * w + dx) / im.width, (c["face"][1] * h + dy) / im.height)}
        if "muzzle" in c:
            c["muzzle"] = (c["muzzle"][0] + dx, c["muzzle"][1] + dy)
    return im, k, c


def dots(im, k, c):
    return Dots(im, k, colors=c.get("colors", 32), sat=c.get("sat", 1.1), sharp=c.get("sharp", 100), lift=c.get("lift", 1.0))


REACH = (230, 200, 60)  # 새 동작의 창: 발밑에서 옆·위·아래로 몇 점


def choreograph(name, c, only=None):
    """moves/ 에 짠 동작을 그린다 → {동작: [(그림, 왼쪽, 위, 머무는 칸, 맞는 순간)]}. 왼쪽·위는 처음 선 발밑에서 잰 점이고 돌진한 거리를 담는다"""
    found = moves.find(name)
    if not found:
        return {}
    rig, table = found
    im, k, c = prepare(name, c)
    s = joints.skeleton(name, im)
    if rig:
        rig(s)
    d = dots(im, k, c)
    for b in s["bones"]:
        if b.get("image"):
            d.k = k * b.get("size", 1)
            d.learn(Image.open(CUT / "weapons" / b["image"]).convert("RGBA"))
    d.k = 1 / DOT
    stage = Stage(im, s, k, twos=True)
    X, U, D = REACH
    size, at = (2 * X * DOT, (U + D) * DOT), (X * DOT, U * DOT)
    out = {}
    for anim, keys in table.items():
        if only and anim not in only:
            continue
        fs, t = [], 0
        for v, hold, hit, light in stage.frames(keys):
            px = d.image(d.frame(stage.draw(v, size, at, t * .35)))  # 둘레에 한 점이 더 붙는다
            if light:
                l = np.asarray(stage.light(light, v, size, at).resize((2 * X, U + D), Image.BOX)).astype(int)
                on = np.pad(l[..., 3] > 120, 1) & (px[..., 3] == 0)
                l = np.pad(l, ((1, 1), (1, 1), (0, 0)))
                px[on, :3] = LIGHT[np.abs(l[on][:, None, :3] - LIGHT).sum(-1).argmin(1)]
                px[on, 3] = 255
            t += hold
            ys, xs = np.where(px[..., 3] > 0)
            x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
            if x0 == 0 or y0 == 0 or x1 == px.shape[1] or y1 == px.shape[0]:
                raise SystemExit(f"{name} {anim} {len(fs)}번째 그림이 창 밖으로 잘린다")
            ox, oy = stage.origin(v)
            fs.append((px[y0:y1, x0:x1].copy(), int(x0) - X - 1 + round(ox * k), int(y0) - U - 1 - round(oy * k), hold, hit))
        out[anim] = fs
    return out


def pack(name, acts):
    """동작 그림을 한 장에 모은다 → 표에 넣을 값"""
    seen, order, table = {}, [], {}
    for anim, fs in acts.items():
        rows = []
        for px, x, y, hold, hit in fs:
            key = (px.shape, px.tobytes())
            if key not in seen:
                seen[key] = len(order)
                order.append(px)
            rows.append((seen[key], x, y))
        hits = [i for i, f in enumerate(fs) if f[4]]
        table[anim] = {"fps": FPS, "loop": False, "holds": [f[3] for f in fs], "hits": hits, "frames": rows}
    spot, x, y, high, W = [None] * len(order), 0, 0, 0, 1024
    for i in sorted(range(len(order)), key=lambda i: -order[i].shape[0]):
        h, w = order[i].shape[:2]
        if x + w > W:
            x, y, high = 0, y + high + 1, 0
        spot[i] = (x, y, w, h)
        x, high = x + w + 1, max(high, h)
    sheet = np.zeros((y + high, W, 4), np.uint8)
    for px, (x, y, w, h) in zip(order, spot):
        sheet[y:y + h, x:x + w] = px
    (OUT / "moves").mkdir(exist_ok=True)
    save_indexed(sheet, OUT / f"moves/{name}.png")
    for a in table.values():
        a["frames"] = [[*spot[i], x, y] for i, x, y in a["frames"]]
    return table


def stand(idx):
    """(색 번호 배열, 두 발 사이의 가로 자리)"""
    low = np.where((idx[-max(4, len(idx) // 8):] >= 0).any(0))[0]
    return idx, round((low.min() + low.max()) / 2)


def build_character(name, c):
    if name in poses.TABLE:  # 영웅: 대기·쓰러짐만 시트에 두고 나머지는 자세 그림을 바꿔 끼운다
        meta = build_sheet(name, c, (None, poses.TABLE[name].keys() - {"death"}))
        im, k, c = prepare(name, c)
        d = dots(im, k, c)
        acts = poses.frames(name, stand(d.frame(im)), k, d)
        acts["death"] += poses.fallen(meta, Image.open(OUT / f"characters/{name}.png").convert("RGBA"))
    else:
        meta = build_sheet(name, c, moves.find(name))
        acts = choreograph(name, c)
    if acts:
        meta["anims"].update(pack(name, acts))
        for a, at in (poses.hands(name, k, d) if name in poses.TABLE else {}).items():
            meta["anims"][a]["hand"] = at
        for a, go in (poses.going(name) if name in poses.TABLE else {}).items():
            meta["anims"][a]["go"] = go
        print(f"{name}: 새 동작 {', '.join(f'{a} {len(f)}장' for a, f in acts.items())}")
    return meta


def build_sheet(name, c, found):
    if c["kind"] == "poses":
        d, base, foot, m = pose_motions(name, c)
        return write_sheet(name, c, d, base, foot, m)
    im, k, c = prepare(name, c)
    d = dots(im, k, c)
    base, foot = stand(d.frame(im))
    m = act(im, joints.skeleton(name, im), d, k, CANVAS, c["kind"])
    if found:  # 새로 짠 동작은 따로 담는다 (choreograph)
        m = {a: v for a, v in m.items() if a not in found[1]}
    if name.endswith(("_p1", "_p2")):  # 단계가 바뀔 때: 떨다가 몸을 세운다
        p = lambda **k: place(base, foot, **k)
        m["phase"] = (10, False, [p(grow=-6), p(dx=-3, grow=-5), p(dx=3, grow=-4), p(dx=-3, grow=-2), p(grow=8, sway=3, phase=2), p(grow=3)], [2, 1, 1, 1, 5, 2])
    return write_sheet(name, c, d, base, foot, m)


def save_indexed(px, path):
    """색이 256가지를 넘지 않으면 색표를 쓰는 PNG 로 줄인다. 화면에 나오는 색은 그대로다"""
    px[px[..., 3] == 0] = 0
    pal, idx = np.unique(px.reshape(-1, 4), axis=0, return_inverse=True)
    if len(pal) > 256:
        return Image.fromarray(px).save(path, optimize=True)
    im = Image.fromarray(idx.reshape(px.shape[:2]).astype(np.uint8), "P")
    im.putpalette(pal[:, :3].astype(np.uint8).tobytes())
    im.save(path, optimize=True, transparency=bytes(pal[:, 3].astype(np.uint8)))


def write_sheet(name, c, d, base, foot, m):
    imgs = {k: [d.image(f) for f in v[2]] for k, v in m.items()}
    on = np.any([f[..., 3] > 0 for v in imgs.values() for f in v], 0)
    ys, xs = np.where(on)
    if ys.min() == 0 or xs.min() == 0 or xs.max() == on.shape[1] - 1:
        raise SystemExit(f"{name}: 그림이 작업판 밖으로 잘린다")
    x0, y0, w, h = xs.min() - 1, ys.min() - 1, xs.max() - xs.min() + 3, ys.max() - ys.min() + 3
    root = [CANVAS[2] + 1 - x0, CANVAS[3] + 1 - y0]
    sheet = np.zeros((h * len(imgs), w * max(map(len, imgs.values())), 4), np.uint8)
    for r, v in enumerate(imgs.values()):
        for i, f in enumerate(v):
            sheet[r * h:r * h + h, i * w:i * w + w] = f[y0:y0 + h, x0:x0 + w]
    save_indexed(sheet, OUT / f"characters/{name}.png")
    ys, xs = np.where(np.any([f[..., 3] > 0 for f in imgs["idle"]], 0))
    ox, oy = CANVAS[2] + 1, CANVAS[3] + 1
    side = c.get("face_size", FACE)
    face = [round(c["face"][0] * base.shape[1]) - foot - side // 2, round((c["face"][1] - 1) * base.shape[0]) - side // 2]
    face = [max(-r, min(v, size - r - side)) for v, r, size in zip(face, root, (w, h))] + [side]  # 한 칸을 벗어나면 옆 프레임이 비친다
    meta = {
        "w": w, "h": h, "root": root, "face": face,
        "anims": {k: {"row": r, "fps": v[0], "loop": v[1], "holds": v[3]} for r, (k, v) in enumerate(m.items())},
        "box": [xs.min() - ox, ys.min() - oy, xs.max() - xs.min() + 1, ys.max() - ys.min() + 1],
    }
    if "muzzle" in c:  # 발밑에서 잰 점
        meta["muzzle"] = [round(c["muzzle"][0] * d.k) - foot, round(c["muzzle"][1] * d.k) - base.shape[0]]
    print(f"{name}: {sheet.shape[1]}×{sheet.shape[0]}, {len(d.pal)}색, 대기 {meta['box'][2]}×{meta['box'][3]}점")
    return json.loads(json.dumps(meta, default=int))


def write_table():
    rows = [f"\t{json.dumps(f.stem)}: {f.read_text().strip()}," for f in sorted(META.glob("*.json")) if f.stem in CHARS]
    (OUT / "pixel_sheets.gd").write_text(
        "# assets/pixel/pixel_sheets.gd\n# 자동 생성: python3 tools/pixel/build.py — 직접 고치지 않는다.\n"
        "# w·h 한 칸 크기, root 발밑 위치, face 얼굴 칸(발밑 기준 [왼쪽, 위, 한 변]), box 대기 동작이 차지하는 칸, holds 프레임마다 머무는 박자 (모두 점 단위)\n# frames 가 있는 동작은 moves/<이름>.png 에 있다: [시트 x, y, 너비, 높이, 발밑에서 왼쪽, 위]. hits 맞는 순간의 프레임, go 표적에게 달려드는 동작에서 프레임마다 나아간 점, hand 프레임마다 투사체가 나가는 손이나 화살촉의 자리(발밑에서 [옆, 위])\n"
        "extends RefCounted\n\nconst SHEETS := {\n" + "\n".join(rows) + "\n}\n")
    print(f"표에 {len(rows)}명")


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    pick = {n: CHARS[n] for n in names or CHARS}
    if "--table" in sys.argv:
        return write_table()
    if "--cut" in sys.argv:
        cut_out({n: c for n, c in pick.items() if c["kind"] != "poses"})
    META.mkdir(exist_ok=True)
    with Pool(min(len(pick), 6 if not names else 2)) as pool:
        for n, m in zip(pick, pool.starmap(build_character, pick.items(), chunksize=1)):
            (META / f"{n}.json").write_text(json.dumps(m) + "\n")
    if not names:
        write_table()


if __name__ == "__main__":
    main()
