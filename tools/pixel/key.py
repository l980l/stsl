"""분홍 배경(#FF00FF)에 그린 자세 그림에서 인물만 남긴다 → cut/poses/<파일 이름>.webp (poses.py 가 쓴다)

    python3 -B tools/pixel/key.py <그림.png>...        파일 이름은 <영웅>_<자세>.png
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from poses import CUT


def key(im):
    a = np.asarray(im.convert("RGB")).astype(float)
    bg = np.median(a[:40].reshape(-1, 3), 0)
    r, g, b = np.moveaxis(a, -1, 0)
    pink = np.clip((np.minimum(r, b) - g) / (min(bg[0], bg[2]) - bg[1]), 0, 1)
    alpha = np.clip((1 - pink - .12) / .76, 0, 1)
    body = (1 - pink)[..., None]
    rgb = np.clip((a - bg * (1 - body)) / np.maximum(body, .15), 0, 255)  # 테두리에 밴 분홍을 뺀다
    parts, n = nd.label(alpha > .12, np.ones((3, 3)))
    alpha[parts != 1 + np.argmax(nd.sum(alpha > .12, parts, range(1, n + 1)))] = 0  # 가장 큰 덩어리만: 구석의 표시를 지운다
    out = Image.fromarray(np.dstack([rgb, alpha * 255]).round().astype(np.uint8))
    return out.crop(out.getchannel("A").point(lambda v: 255 * (v > 40)).getbbox())


if __name__ == "__main__":
    for f in map(Path, sys.argv[1:]):
        key(Image.open(f)).save(CUT / f"{f.stem}.webp", quality=92)
        print(f.stem)
