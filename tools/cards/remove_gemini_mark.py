#!/usr/bin/env python3
"""카드 그림 오른쪽 아래에 찍힌 제미나이 별 표시를 지운다. 덮어 칠하지 않고, 반투명 흰색이 섞이기 전 색으로 되돌린다.

  python3 tools/cards/remove_gemini_mark.py          별이 있는 카드를 지우고 저장
  python3 tools/cards/remove_gemini_mark.py --check  고치지 않고 별이 남은 카드만 알려 준다

이미 지운 카드는 건너뛰므로 여러 번 돌려도 된다. 카드 그림은 git 에 없으니 새 카드를 넣었으면 먼저 따로 복사해 둔다.
"""
import base64, io, sys, zlib
from pathlib import Path
import numpy as np
from PIL import Image

CARDS = Path(__file__).resolve().parents[2] / "assets/art/cards"
HEROES = ("cleopatra", "genghis_khan", "joan_of_arc", "musashi", "napoleon", "yi_sun_sin")
SIZE = (1136, 944)  # 별 자리는 이 크기에서만 맞다
X, Y, N = 1056, 864, 48  # 별이 찍힌 칸의 왼쪽 위와 한 변
# 픽셀마다 흰색이 섞인 비율 × 500. 배경이 평평한 카드 75장에서 구했다.
MIX = """
eNqVVttxgzAQZFKAXUGgA6eBQEVOB04FIRVAKhEVhA6kDqCB7H0FSacHDAZJg2Fs75329h6iKHaXVEXOqglNDv6L0ObgFTBlwBsQKINQT8sSyf
AKCxyo0t0vfEB9jntKj0BZdGoEn5q7McA9jQ30pW/T7RT+qoxn3kJdz/Ajc+c1nEvJaH7+HMK7GG55HWThIizMpFeHbMx+yyfwN+UwTiCzD9S+
wcdMFs8GnAb9eeyUsIDjHLtnZtstyh6sOmMDGxs6unLt2//r+Ky/L7eutuB2dslhFPMOfBxL2Ta6GLlgggH8Twh5sDylineHU95ef97GSyCLul
Urrl6TgHLfppZD6MHAqBg2YoGGqN2qzhOl6OltljLadH+pQq6covB9IJq9PnQahbit82m/LyvJnmP9db2tu/IlGIyBftB9uBwPQl88do/jBus9
dzbsThpY+JiNwXg2H64ybgJVng6g2xzVf8qIvsN3ySNpgAqnv0w8jVgfqnKOo8NJtSkMWzvJ51FhZkufcZ5q9+8ZB/BEyHqBaEHfWe8bQJ31gi
Kf5eof+DoZWw==
"""
ALPHA = np.frombuffer(zlib.decompress(base64.b64decode(MIX)), np.uint8).reshape(N, N) / 500


def edges(im):
    return (np.abs(np.diff(im, axis=0))[:, :-1] + np.abs(np.diff(im, axis=1))[:-1]).mean(-1)


def unmix(part, a):
    return np.clip((part - 255 * a) / (1 - a), 0, 255)


def has_mark(box):
    """별 테두리를 따라, 되돌린 쪽이 지금보다 매끄러우면 별이 있는 것이다. 이미 지운 그림은 되돌리면 오히려 거칠어진다."""
    a = np.pad(ALPHA, 2)[..., None]
    rim = edges(a) > .08
    raw = (box - 255 * a) / (1 - a)  # 넘치는 값을 자르지 않아야 이미 지운 그림이 드러난다
    return edges(box)[rim].mean() > edges(raw)[rim].mean()


def main():
    check = "--check" in sys.argv
    files = sorted(f for h in HEROES for f in (CARDS / h).glob("*.png"))
    found = skipped = 0
    for f in files:
        im = Image.open(f)
        if im.size != SIZE or im.mode not in ("RGB", "RGBA"):
            print("크기나 형식이 달라 건너뜀:", f.relative_to(CARDS), im.size, im.mode)
            continue
        px = np.asarray(im).copy()
        if not has_mark(px[Y - 2:Y + N + 2, X - 2:X + N + 2, :3].astype(float)):
            skipped += 1
            continue
        found += 1
        if check:
            print("별 있음:", f.relative_to(CARDS))
            continue
        part = px[Y:Y + N, X:X + N, :3]
        part[:] = np.where(ALPHA[..., None] > 0, unmix(part.astype(float), ALPHA[..., None]).round(), part)
        out = io.BytesIO()
        Image.fromarray(px).save(out, "PNG", optimize=True)
        f.write_bytes(out.getvalue())
    print(f"카드 {len(files)}장: {'별 있음' if check else '지움'} {found}, 별 없음 {skipped}")


if __name__ == "__main__":
    main()
