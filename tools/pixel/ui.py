#!/usr/bin/env python3
"""UI 부품 그림을 만든다.  python3 tools/pixel/ui.py

커서: cut/cursors/*.png (원본 svg 를 24배로 그린 것, 768px) → assets/pixel/ui/cursors/<이름>_<설정 크기>.png
부품: 체크·라디오·스위치·손잡이·화살표를 아래 글자 그림으로 찍는다 → assets/pixel/ui/*.png
상자·테두리·후광은 그림이 아니라 pixel_box.gd 와 pixel_ui_*.gdshader 가 그린다. 쓰는 법은 UI_KIT.md.
"""
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
CUT = HERE / "cut/cursors"
OUT = HERE.parents[1] / "assets/pixel/ui"
INK = (12, 11, 20)
DOT = 2

SIZES = (32, 48, 64, 96)  # settings_overlay.gd 의 커서 크기 S M L XL
BIG = {"grabbing": 1.5}  # sacred_theme.gd _CURSOR_MAP 의 scale
# 이 비율보다 많이 덮인 점만 칠한다 (가는 줄은 낮게)
COVER = {"wait": 0.5, "pointer": 0.26, "grab": 0.2}


def arrow(n):
    """기본 화살표: 빗변이 들쭉날쭉해지지 않게 45도로 다시 세운다. 뾰족한 끝은 원본처럼 3/32 자리."""
    t = round(n * 3 / 32)
    h = round(n * 13 / 32)
    m = np.zeros((n, n), bool)
    for i in range(h):
        m[t + i, t:t + i + 1] = True
    neck, w = h // 2, max(3, round(n / 9))
    for j in range(neck):
        m[t + h + j, t:t + neck - j] = True
    for j in range(round(n * 7 / 32)):
        x = t + neck - 1 + (j + 1) // 2
        m[t + h - 1 + j, x:x + w] = True
    p = np.pad(m, 1)
    inner = p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:] & m
    out = np.zeros((n, n, 4), np.uint8)
    out[m] = (212, 169, 72, 255)
    out[inner] = (14, 14, 18, 255)
    return out


def cursor(name, size):
    n = round(size * BIG.get(name, 1.0)) // DOT
    a = np.asarray(Image.open(CUT / f"{name}.png").convert("RGBA")).astype(float) / 255
    side = a.shape[0]
    edge = np.linspace(0, side, n + 1).round().astype(int)
    out = np.zeros((n, n, 4), np.uint8)
    solid = a[..., 3] > 0.55  # 반투명한 그림자·속 채움은 뺀다
    colors = np.unique((a[solid][:, :3] * 255).round().astype(int), axis=0, return_counts=True)
    main = colors[0][np.argsort(-colors[1])][:5]
    for y in range(n):
        for x in range(n):
            s = np.s_[edge[y]:edge[y + 1], edge[x]:edge[x + 1]]
            on = solid[s]
            if on.mean() < COVER.get(name, 0.3):
                continue
            px = a[s][on][:, :3] * 255
            near = np.argmin(((px[:, None] - main[None]) ** 2).sum(2), axis=1)
            # 밝은 줄이 어두운 속에 묻히지 않게 밝은 색에 표를 더 준다
            vote = np.bincount(near, minlength=len(main)) * (1 + main.sum(1) / 255)
            out[y, x] = (*main[vote.argmax()], 255)
    if name == "default":
        out = arrow(n)
    # 어느 배경에서도 보이게 둘레에 먹선
    p = np.pad(out[..., 3] > 0, 1)
    ring = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & (out[..., 3] == 0)
    out[ring] = (*INK, 255)
    return Image.fromarray(out).resize((n * DOT, n * DOT), Image.NEAREST)


C = {".": None, "k": INK, "d": (122, 92, 30), "g": (201, 168, 76), "y": (245, 232, 154), "n": (26, 18, 48), "w": (245, 240, 232)}
BOX = ["kddddddddk", *["dnnnnnnnnd"] * 8, "kddddddddk"]


def put(rows, marks, c="y"):
    rows = [list(r) for r in rows]
    for y, line in enumerate(marks):
        for x, ch in enumerate(line):
            if ch == "#":
                rows[y][x] = c
    return ["".join(r) for r in rows]


ART = {
    "check_off": BOX,
    "check_on": put(BOX, ["", "", ".......##.", "......##..", ".##..##...", "..####....", "...##.....", ""]),
    "radio_off": ["...dddd...", ".ddnnnndd.", ".dnnnnnnd.", *["dnnnnnnnnd"] * 4, ".dnnnnnnd.", ".ddnnnndd.", "...dddd..."],
    "radio_on": put(["...dddd...", ".ddnnnndd.", ".dnnnnnnd.", *["dnnnnnnnnd"] * 4, ".dnnnnnnd.", ".ddnnnndd.", "...dddd..."],
                    ["", "", "", "....##....", "...####...", "...####...", "....##...."]),
    "switch_off": ["kddddddddddddddk", "dnnnnnnnnnnnnnnd", *["dnggggnnnnnnnnnd"] * 6, "dnnnnnnnnnnnnnnd", "kddddddddddddddk"],
    "switch_on": ["kggggggggggggggk", "gddddddddddddddg", *["gdddddddddyyyydg"] * 6, "gddddddddddddddg", "kggggggggggggggk"],
    "knob": ["..kkkk..", ".kggggk.", "kgwwwwgk", "kgwwwwgk", "kgwwwwgk", "kgwwwwgk", ".kggggk.", "..kkkk.."],
    "knob_on": ["..kkkk..", ".kyyyyk.", "kywwwwyk", "kywwwwyk", "kywwwwyk", "kywwwwyk", ".kyyyyk.", "..kkkk.."],
    "arrow_down": ["ggggggg", ".ggggg.", "..ggg..", "...g..."],
    "close": ["g.....g", "gg...gg", ".gg.gg.", "..ggg..", ".gg.gg.", "gg...gg", "g.....g"],
    "close_on": ["y.....y", "yy...yy", ".yy.yy.", "..yyy..", ".yy.yy.", "yy...yy", "y.....y"],
    "updown": ["...g...", "..ggg..", ".ggggg.", ".......", ".......", ".ggggg.", "..ggg..", "...g..."],
}


def stamp(rows):
    a = np.zeros((len(rows), max(map(len, rows)), 4), np.uint8)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if C[ch]:
                a[y, x] = (*C[ch], 255)
    return Image.fromarray(a).resize((a.shape[1] * DOT, a.shape[0] * DOT), Image.NEAREST)


if __name__ == "__main__":
    (OUT / "cursors").mkdir(parents=True, exist_ok=True)
    names = sorted(p.stem for p in CUT.glob("*.png"))
    for name in names:
        for size in SIZES:
            cursor(name, size).save(OUT / f"cursors/{name}_{size}.png", optimize=True)
    for name, rows in ART.items():
        stamp(rows).save(OUT / f"{name}.png", optimize=True)
    print(f"커서 {len(names)}종 × {len(SIZES)}크기, 부품 {len(ART)}개")
