#!/usr/bin/env python3
"""아이콘을 도트로 바꾼다.  python3 tools/pixel/icons.py

cut/icons/<종류>/*.png (원본 svg 를 긴 변 256점으로 그린 것) → assets/pixel/icons/<종류>/
줄이면 뭉개지는 작은 아이콘은 icons.txt 에 손으로 찍은 것을 쓴다.
"""
import numpy as np
from PIL import Image, ImageFilter
from build import CUT, HERE, INK, OUT, Dots, trim

BACK = (28, 24, 36)  # 반투명한 자리에 비치는 바탕색 (화면 배경과 비슷한 어두운 색)

# 한 변(점). 게임에서는 한 점을 2픽셀로 키운다. 렐릭·시너지는 16점이면 모래시계·족자가 뭉개져 24점으로 한다.
RELIC = 24
# grow: 가는 줄이 끊기지 않게 원본에서 굵게 하는 폭, th: 이보다 옅은 자리는 버린다 (그림자·빛무리 지우기)
RELIC_FIX = {
    "dharma_drum": {"th": 130}, "dharma_seal": {"th": 130}, "swift_seal": {"th": 130}, "five_elements_jade": {"th": 130},
    "immortal_crane_feather": {"th": 130}, "hourglass": {"th": 20, "grow": 1}, "serpent_bracelet": {"grow": 3},
    "artillery_horn": {"grow": 3}, "conquerors_whip": {"grow": 5}, "eye_of_horus": {"grow": 3},
    "niten_ichi_ryu": {"grow": 2}, "prayer_beads": {"th": 130}, "sacred_scroll": {"th": 150},
    "saints_tears": {"th": 100}, "scarab_talisman": {"grow": 3}, "tengu_feather": {"grow": 4},
    "thousand_horses": {"th": 190, "grow": 3}, "yin_yang_mirror": {"th": 130}, "turtle_ship_model": {"grow": 2},
}
SYNERGY_FIX = {
    "genghis_cleopatra": {"grow": 4}, "genghis_musashi": {"grow": 2}, "joan_genghis": {"grow": 2},
    "joan_musashi": {"grow": 4}, "joan_napoleon": {"th": 150, "grow": 1}, "napoleon_genghis": {"grow": 2},
    "napoleon_yi": {"grow": 5}, "yi_genghis": {"grow": 4},
}
# 게임에서 얻을 수 없는 렐릭 (relic_catalog.gd 에 없음)
UNUSED = {"dokkaebi_hammer_shard", "dragon_scale", "eight_immortals_charm", "queen_mother_peach_relic", "samtaegeuk_charm", "underworld_talisman"}


def load(kind, name):
    return Image.open(CUT / f"icons/{kind}/{name}.png").convert("RGBA")


def save(im, kind, name):
    (OUT / f"icons/{kind}").mkdir(parents=True, exist_ok=True)
    im.save(OUT / f"icons/{kind}/{name}.png", optimize=True)


def center(f, size):
    w, h = size if isinstance(size, tuple) else (size, size)
    o = np.zeros((h, w, 4), np.uint8)
    y, x = (h - f.shape[0]) // 2, (w - f.shape[1]) // 2
    o[y:y + f.shape[0], x:x + f.shape[1]] = f
    return Image.fromarray(o)


def picture(kind, name, size, th=60, grow=0, colors=14, sharp=50):
    """색이 있는 그림: 바탕에 비친 색으로 굳힌 뒤 팔레트를 정해 줄인다."""
    a = np.asarray(load(kind, name)).astype(float)
    on = a[..., 3] > th
    k = a[..., 3:] / 255
    a = np.dstack([a[..., :3] * k + np.array(BACK) * (1 - k), on * 255.0]).astype(np.uint8)
    if grow:  # 둘레의 빈자리를 가장 가까운 색으로 채워 가는 줄을 굵게 한다
        for _ in range(grow):
            for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
                b = np.roll(a, s, ax)
                m = (a[..., 3] == 0) & (b[..., 3] > 0)
                a[m] = b[m]
    im = trim(Image.fromarray(a), 90)
    w, h = size if isinstance(size, tuple) else (size, size)
    d = Dots(im, min((w - 2) / im.width, (h - 2) / im.height), colors=colors, gmax=1.0, sat=1.05, sharp=sharp)
    save(center(d.image(d.frame(im)), size), kind, name)


def glyph(kind, name, size, top, bottom, disc=False, cut=.42):
    """단색 선 아이콘: 모양만 줄이고 위에서 아래로 색을 입힌다. disc 는 어두운 원반을 깐다."""
    im = trim(load(kind, name), 90).getchannel("A")
    k = ((size[0] if isinstance(size, tuple) else size) - 2) / max(im.size)
    w, h = round(im.width * k), round(im.height * k)
    on = np.asarray(im.resize((w, h), Image.BOX)) / 255 > cut
    m = np.pad(on, 1)
    e = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0
    if not disc:  # 외곽선은 위아래·좌우만
        e = m.copy()
        e[1:] |= m[:-1]; e[:-1] |= m[1:]; e[:, 1:] |= m[:, :-1]; e[:, :-1] |= m[:, 1:]
    o = np.zeros((*m.shape, 4), np.uint8)
    if disc:
        yy, xx = np.mgrid[0:m.shape[0], 0:m.shape[1]]
        o[(yy - (m.shape[0] - 1) / 2) ** 2 + (xx - (m.shape[1] - 1) / 2) ** 2 < (size / 2 - 1) ** 2] = (*BACK, 255)
    o[e] = (*INK, 255)
    for y in range(m.shape[0]):
        t = round(y / m.shape[0] * 5) / 5  # 여섯 단계
        o[y, m[y]] = (*(round(a * (1 - t) + b * t) for a, b in zip(top, bottom)), 255)
    save(center(o, size), kind, name)


def crest(name):
    """장 선택 지도: 카드에 그대로 까는 넓은 그림이라 외곽선 없이 금빛 해안선만 또렷하게."""
    a = np.asarray(load("ui", name)).astype(float)
    n = a.shape[1] // 140
    a = a[:a.shape[0] // n * n, :140 * n].reshape(a.shape[0] // n, n, 140, n, 4).transpose(0, 2, 1, 3, 4).reshape(-1, 140, n * n, 4)
    lum = a[..., :3].max(-1) * a[..., 3] / 255
    line = (lum > 90).sum(-1) >= n * n * .3
    line[[0, -1]] = True  # 테두리는 끊기지 않게 한 점으로
    line[:, [0, -1]] = True
    fill = (a[..., 3] > 128).mean(-1) > .5
    o = np.zeros((*line.shape, 4), np.uint8)
    o[fill] = (30, 21, 53, 255)
    o[line] = (158, 131, 66, 255)
    save(Image.fromarray(o), "ui", name)


def build_letter_icons():
    """icons.txt: 손으로 찍은 아이콘"""
    pal, n = {}, 0
    for block in (HERE / "icons.txt").read_text().split("\n[")[1:]:
        head, *rows = block.strip().split("\n")
        if head == "palette]":
            pal = {k: tuple(bytes.fromhex(v)) for k, v in map(str.split, rows)}
            continue
        h, w = len(rows), len(rows[0])
        at = lambda y, x: 0 <= y < h and 0 <= x < w and rows[y][x] != "."
        o = np.zeros((h, w, 4), np.uint8)
        for y in range(h):
            for x in range(w):
                if at(y, x):
                    o[y, x] = (*pal[rows[y][x]], 255)
                elif at(y - 1, x) or at(y + 1, x) or at(y, x - 1) or at(y, x + 1):
                    o[y, x] = (*INK, 255)
        save(Image.fromarray(o), *head[:-1].split("/"))
        n += 1
    return n


def main():
    names = lambda kind: [f.stem for f in sorted((CUT / f"icons/{kind}").glob("*.png")) if f.stem not in UNUSED]
    for n in names("relic"):
        picture("relic", n, RELIC, **RELIC_FIX.get(n, {}))
    for n in names("synergy"):
        picture("synergy", n, RELIC, **SYNERGY_FIX.get(n, {}))
    # 화면 단추·장식. 크기는 각 자리의 칸을 2로 나눈 점 수
    picture("ui", "deck-fan", 38, th=130)
    picture("ui", "end-turn-skip", 38, th=130)
    picture("ui", "lock_icon", 24)
    picture("ui", "back_arrow", (32, 22), grow=2, colors=2, sharp=0)
    glyph("ui", "arrow_chevron", (34, 18), (255, 255, 255), (255, 255, 255))
    glyph("toast", "victory", 48, (255, 227, 122), (224, 153, 31), disc=True)
    glyph("toast", "defeat", 48, (217, 59, 64), (158, 158, 168), disc=True)
    for n in names("card"):  # 카드 종류 표시. 글 뒤에 옅게 깔려 원본처럼 회색으로 둔다
        glyph("card", n, 16, (128, 128, 138), (88, 88, 98))
    crest("chapter1_crest")
    crest("chapter2_crest")
    print(f"손으로 찍은 것 {build_letter_icons()}개, 모두 {len(list((OUT / 'icons').rglob('*.png')))}개")


if __name__ == "__main__":
    main()
