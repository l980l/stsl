#!/usr/bin/env python3
"""큰 제목에 쓰는 굵은 도트 글꼴을 만든다 (assets/pixel/fonts/bold_*.woff).

갈무리 굵은체에는 가나·키릴·그리스 글자와 폴란드 글자가 없고, 유니폰트와 퓨전 픽셀에는 굵은체가 아예 없다.
그래서 보통 굵기 글꼴의 점을 오른쪽으로 한 점 늘려 굵게 만든다. 한자는 획 사이의 한 점짜리 틈을 메우지 않는다.
파일을 작게 하려고 번역 파일에 나오는 글자만 담는다. 번역에 새 글자가 생기면 다시 돌린다
(run_pixel_art 가 빠진 글자를 알려 준다). 필요: pip install pillow fonttools

    python3 tools/pixel/bold_fonts.py
"""
import csv
import glob
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT / "assets/pixel/fonts"
DOT = 100  # 점 하나의 글꼴 단위
BASIC = "".join(map(chr, [*range(0x20, 0x7F), *range(0xA1, 0x100)])) + "–—‘’“”…·×•"
LETTERS = "".join(map(chr, [*range(0x100, 0x180), *range(0x386, 0x3CF), *range(0x401, 0x460), *range(0x3041, 0x30FF)]))

# 만들 파일: (이름, 원본, 한 칸, 언어, 더 넣을 글자, 이 글꼴에 있는 글자는 뺀다)
JOBS = [
    ("bold_g12", "Galmuri11.woff", 12, ["ko", "pl", "ja", "ru", "el"], LETTERS, "Galmuri11-Bold.woff"),
    ("bold_u16_zh", "unifont.woff", 16, ["zh"], BASIC, None),
    ("bold_u16_zh_tw", "unifont_t.woff", 16, ["zh_TW"], BASIC, None),
    ("bold_f12_zh", "fusion12-zh_hans.woff", 12, ["zh"], BASIC, None),
    ("bold_f12_zh_tw", "fusion12-zh_tw.woff", 12, ["zh_TW"], BASIC, None),
]


def used_chars(locales):
    out = set()
    for path in glob.glob(str(ROOT / "resources/translations/strings*.csv")):
        with open(path, encoding="utf-8") as f:
            for row in csv.DictReader(f):
                for loc in locales:
                    out |= set(row.get(loc) or "")
    return out


def is_han(ch):
    return "\u3400" <= ch <= "\u9fff" or "\uf900" <= ch <= "\ufaff"


def dots(font, px, ch):
    """글자를 제 크기로 찍어 켜진 점들 (x, 기준선 위 y)."""
    pad = px
    im = Image.new("1", (px * 3, px * 3))
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((pad, pad * 2), ch, font=font, fill=1, anchor="ls")
    p = im.load()
    return {(x - pad, pad * 2 - 1 - y) for x in range(im.width) for y in range(im.height) if p[x, y]}


def bolder(on, han):
    return on | {(x + 1, y) for x, y in on if not han or (x + 2, y) not in on}


def outline(on):
    """켜진 점들을 네모로 묶어 그린다. 위아래로 같은 가로줄은 한 네모로."""
    pen = TTGlyphPen(None)
    runs = {}
    for y in {y for _, y in on}:
        xs = sorted(x for x, yy in on if yy == y)
        start = prev = xs[0]
        for x in xs[1:] + [None]:
            if x is None or x != prev + 1:
                runs.setdefault((start, prev + 1), []).append(y)
                start = x
            prev = x
    for (a, b), ys in runs.items():
        ys.sort()
        low = prev = ys[0]
        for y in ys[1:] + [None]:
            if y is None or y != prev + 1:
                box = [(a, low), (a, prev + 1), (b, prev + 1), (b, low)]
                pen.moveTo(tuple(v * DOT for v in box[0]))
                for pt in box[1:]:
                    pen.lineTo(tuple(v * DOT for v in pt))
                pen.closePath()
                low = y
            prev = y
    return pen.glyph()


def build(name, source, px, locales, extra, skip):
    src = TTFont(FONTS / source)
    have = set(src.getBestCmap())
    chars = {c for c in used_chars(locales) | set(extra) if ord(c) in have and ord(c) >= 0x20}
    if skip:
        chars -= {chr(c) for c in TTFont(FONTS / skip).getBestCmap()}
    font = ImageFont.truetype(str(FONTS / source), px)
    glyphs, widths, cmap = {".notdef": TTGlyphPen(None).glyph()}, {".notdef": (px * DOT, 0)}, {}
    for ch in sorted(chars):
        on = dots(font, px, ch)
        step = round(font.getlength(ch))
        gname = "u%04X" % ord(ch)
        cmap[ord(ch)] = gname
        glyphs[gname] = outline(bolder(on, is_han(ch))) if on else TTGlyphPen(None).glyph()
        left = min((x for x, _ in on), default=0) * DOT
        widths[gname] = ((step + (1 if on else 0)) * DOT, left)
    scale = px * DOT / src["head"].unitsPerEm
    up, down = round(src["hhea"].ascent * scale), round(src["hhea"].descent * scale)
    fb = FontBuilder(px * DOT, isTTF=True)
    fb.setupGlyphOrder(list(glyphs))
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    fb.setupHorizontalMetrics(widths)
    fb.setupHorizontalHeader(ascent=up, descent=down)
    fb.setupNameTable({"familyName": "STSL " + name, "styleName": "Regular"})  # 원본 이름을 쓰지 않는다 (OFL)
    fb.setupOS2(sTypoAscender=up, sTypoDescender=down, usWinAscent=max(up, 0), usWinDescent=max(-down, 0))
    fb.setupPost()
    fb.font["head"].created = fb.font["head"].modified = 3_800_000_000  # 다시 만들어도 같은 파일
    fb.font.recalcTimestamp = False
    fb.font.flavor = "woff"
    fb.save(FONTS / (name + ".woff"))
    print(name, len(chars), "글자", (FONTS / (name + ".woff")).stat().st_size // 1024, "KB")


if __name__ == "__main__":
    for job in JOBS:
        build(*job)
