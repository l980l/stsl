"""분홍 배경(#FF00FF)에 그린 자세 그림에서 인물만 남긴다 → cut/poses/<파일 이름>.webp (poses.py 가 쓴다)

    python3 -B tools/pixel/key.py <그림.png>...        파일 이름은 <영웅>_<자세>.png
    python3 -B tools/pixel/key.py --sheet <그림.png>... 한 장에 자세 셋(wind·slash·hurt)이 나란한 몬스터, 파일 이름은 <몬스터>.png
                                                        두 마리를 위아래 두 줄로 그렸으면 <위>+<아래>.png
    python3 -B tools/pixel/key.py --hero <그림.png>...  한 장에 영웅의 자세 셋이 나란하면 <영웅>_<자세>+<자세>+<자세>.png
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from poses import CUT


POSES = ["wind", "slash", "hurt"]


def clear(im):
    """→ (분홍을 뺀 색, 불투명도, 덩어리 번호, 덩어리마다 넓이)"""
    a = np.asarray(im.convert("RGB")).astype(float)
    bg = np.median(a[:40].reshape(-1, 3), 0)
    r, g, b = np.moveaxis(a, -1, 0)
    pink = np.clip((np.minimum(r, b) - g) / (min(bg[0], bg[2]) - bg[1]), 0, 1)
    alpha = np.clip((1 - pink - .12) / .76, 0, 1)
    if im.size == (1344, 756):  # 구석의 옅은 표시가 배경에 놓인 부분
        spot = alpha[600:672, 1188:1260]
        spot[spot < .4] = 0
    body = (1 - pink)[..., None]
    rgb = np.clip((a - bg * (1 - body)) / np.maximum(body, .15), 0, 255)  # 테두리에 밴 분홍을 뺀다
    parts, n = nd.label(alpha > .12, np.ones((3, 3)))
    return rgb, alpha, parts, nd.sum(alpha > .12, parts, range(1, n + 1))


def cut(rgb, alpha, keep):
    out = Image.fromarray(np.dstack([rgb, np.where(keep, alpha, 0) * 255]).round().astype(np.uint8))
    return out.crop(out.getchannel("A").point(lambda v: 255 * (v > 40)).getbbox())


def key(im):
    rgb, alpha, parts, size = clear(im)
    return cut(rgb, alpha, parts == 1 + np.argmax(size))  # 가장 큰 덩어리만: 구석의 표시를 지운다


def split(im, rows=1):
    """자세 셋을 왼쪽부터, 두 줄이면 윗줄부터 떼어 낸다. 몸에서 떨어진 불꽃이나 구슬은 가장 가까운 몸에 붙인다"""
    rgb, alpha, parts, size = clear(im)
    n = 3 * rows
    big = np.argsort(-size)[:n] + 1
    if len(big) < n or size[big[-1] - 1] < size[big[0] - 1] * (.35 if rows == 1 else .15):
        raise SystemExit("자세가 서로 붙었거나 모자란다: " + str([int(v) for v in size[big - 1]]))
    box = nd.find_objects(parts)
    mid = lambda b, ax: box[b - 1][ax].start + box[b - 1][ax].stop
    big = sorted(big, key=lambda b: mid(b, 0))
    big = [b for i in range(rows) for b in sorted(big[i * 3:i * 3 + 3], key=lambda b: mid(b, 1))]
    far = [nd.distance_transform_edt(parts != b) for b in big]
    own = {b: [b] for b in big}
    for i in np.flatnonzero(size > 60) + 1:
        if i in own:
            continue
        gap = [f[parts == i].min() for f in far]
        solid = alpha[parts == i].max()  # 구석의 표시는 반투명하다
        if min(gap) < 45 and solid > .8:
            own[big[int(np.argmin(gap))]].append(i)
    return [cut(rgb, alpha, np.isin(parts, own[b])) for b in big]


if __name__ == "__main__":
    sheet, hero = "--sheet" in sys.argv, "--hero" in sys.argv
    for f in (Path(a) for a in sys.argv[1:] if not a.startswith("--")):
        im = Image.open(f)
        if hero:
            first, *rest = f.stem.split("+")
            name, pose = first.rsplit("_", 1)
            for one, p in zip(split(im), [pose, *rest]):
                one.save(CUT / f"{name}_{p}.webp", quality=92)
        elif sheet:
            names = f.stem.split("+")
            for i, one in enumerate(split(im, len(names))):
                one.save(CUT / f"{names[i // 3]}_{POSES[i % 3]}.webp", quality=85)
        else:
            key(im).save(CUT / f"{f.stem}.webp", quality=92)
        print(f.stem)
