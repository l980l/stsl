#!/usr/bin/env python3
"""이벤트 일러스트는 도트로, 카드 일러스트는 그림 그대로 크기만 줄인다. 원본은 assets/art (git 밖).

  python3 tools/pixel/art.py             전부
  python3 tools/pixel/art.py 이름 …      그 그림만 (napoleon/strike, events/arhat_joins)

이벤트 → assets/pixel/art/events, 카드 → assets/card_art (둘 다 git 안).
카드는 1.4배로 올려 봤을 때의 두 배 크기다. 큰 원본을 게임에서 바로 줄이면 가장자리가 거칠고 불러오는 데 오래 걸린다.
제미나이 별은 tools/cards/remove_gemini_mark.py 로 먼저 지운다.
"""
import sys
from multiprocessing import Pool
import numpy as np
from PIL import Image
from build import OUT, ROOT, Dots

CARD = (472, 394)
EVENT = (880, 340)
SKIP = {"cardframes", "cardgems", "cardtypes", "illustrations"}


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


def crop(im, ratio):
    w = min(im.width, im.height * ratio)
    h = w / ratio
    l, t = (im.width - w) / 2, (im.height - h) / 2
    return im.crop([round(v) for v in (l, t, l + w, t + h)])


def convert(name):
    event = name.startswith("events/")
    im = Image.open(ROOT / "assets/art" / (name if event else f"cards/{name}")).convert("RGB")
    size = EVENT if event else CARD
    im = crop(im, size[0] / size[1])
    out = OUT / "art" / name if event else (ROOT / "assets/card_art" / name).with_suffix(".webp")
    out.parent.mkdir(parents=True, exist_ok=True)
    if not event:
        im.resize(size, Image.LANCZOS).save(out, quality=92, method=6)
        return
    Art.size = (440, 170)
    d = Art(im, 1, colors=96)
    Art.size = size
    Image.fromarray(d.pal[d.frame(im)]).quantize(256, dither=Image.Dither.NONE).save(out, optimize=True)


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
