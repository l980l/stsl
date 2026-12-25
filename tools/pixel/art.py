#!/usr/bin/env python3
"""카드·이벤트 일러스트를 도트로 바꾼다. 원본(assets/art, git 밖) → assets/pixel/art (git 안).

  python3 tools/pixel/art.py             전부
  python3 tools/pixel/art.py 이름 …      그 그림만 (napoleon/strike, events/arhat_joins)

카드 한 장은 화면에 나오는 네 크기를 세로로 이어 붙인 118×293 그림이다. 크기마다 따로 줄여야 점이 고르다.
크기를 바꾸면 scenes/card/card_scene_v2.gd 의 ART_SIZES 도 같이 바꾼다. 제미나이 별은 tools/cards/remove_gemini_mark.py 로 먼저 지운다.
"""
import sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from build import OUT, ROOT, Dots

CARD = [(118, 98), (90, 75), (84, 70), (60, 50)]  # 올려 본 카드 1.4배, 카드 고르기, 손패, 상점
EVENT = [(880, 340)]
SKIP = {"cardframes", "cardgems", "cardtypes", "illustrations"}
# 얼굴이 작아 뭉개지는 카드는 이만큼 잘라 키운다: (가운데 가로, 세로, 남길 비율)
CROP = {
    "napoleon/imperial_infantry_call": (.5, .6, .7),
    "napoleon/guard_charge": (.5, .52, .78),
    "napoleon/defend": (.5, .55, .8),
    "joan_of_arc/holy_smite": (.5, .72, .6),
    "cleopatra/cleopatras_kiss": (.52, .36, .7),
    "genghis_khan/plunderers_instinct": (.5, .4, .86),
}


class Art(Dots):
    """캐릭터와 달리 밝기를 건드리지 않고, 정한 크기에 딱 맞춘다."""
    size = None

    def _tone(self, rgb):
        g = (rgb @ [.299, .587, .114])[..., None]
        return np.clip(g + (rgb - g) * 1.06, 0, 255)

    def _down(self, im):
        d = np.asarray(im.resize(self.size, Image.LANCZOS)).astype(float)
        s = np.asarray(im.resize([n // 2 for n in self.size], Image.BOX).resize(self.size, Image.BICUBIC)).astype(float)
        d = np.clip(d + np.clip((d - s) * .22, -10, 10), 0, 255)  # 흰 테가 생기지 않을 만큼만 또렷하게
        return d, np.ones(d.shape[:2], bool)


def crop(im, ratio, spot):
    x, y, part = spot
    w = min(im.width, im.height * ratio) * part
    h = w / ratio
    l, t = min(max(im.width * x - w / 2, 0), im.width - w), min(max(im.height * y - h / 2, 0), im.height - h)
    return im.crop([round(v) for v in (l, t, l + w, t + h)])


def convert(name):
    event = name.startswith("events/")
    sizes = EVENT if event else CARD
    im = Image.open(ROOT / "assets/art" / (name if event else f"cards/{name}")).convert("RGB")
    im = crop(im, sizes[0][0] / sizes[0][1], CROP.get(name.removesuffix(".png"), (.5, .5, 1)))
    Art.size = (440, 170) if event else sizes[0]
    d = Art(im, 1, colors=96 if event else 64)
    rows = []
    for Art.size in sizes:
        px = d.pal[d.frame(im)]
        rows.append(np.pad(px, ((0, 0), (0, sizes[0][0] - px.shape[1]), (0, 0)), mode="edge"))
    out = OUT / "art" / (name if event else f"cards/{name}")
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(np.vstack(rows)).quantize(256, dither=Image.Dither.NONE).save(out, optimize=True)


def main():
    art = ROOT / "assets/art"
    names = [f"{f.parent.name}/{f.name}" for f in sorted([*art.glob("cards/*/*.png"), *art.glob("events/*.png")]) if f.parent.name not in SKIP]
    if want := sys.argv[1:]:
        names = [n for n in names if n.removesuffix(".png") in want]
    with Pool(6) as p:
        p.map(convert, names, chunksize=4)
    print(len(names), "장")


if __name__ == "__main__":
    main()
