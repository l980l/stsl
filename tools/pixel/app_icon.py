#!/usr/bin/env python3
"""게임 아이콘 icon.svg 를 만든다. 펼친 책(기억) 위로 떠오른 태양과 눈(신화).

사용: python3 tools/pixel/app_icon.py [미리보기.png]
32×32 점을 8배로 키워 256×256 SVG 로 쓴다. 외부 그림은 쓰지 않는다.
"""
import sys
from pathlib import Path

N = 32
SCALE = 8
OUT = Path(__file__).resolve().parents[2] / "icon.svg"
COLORS = {
    "k": "#120e24", "n": "#1e1838", "v": "#2e2550", "b": "#7a5c1e", "g": "#c9a84c",
    "y": "#f0d870", "w": "#fff6cf", "p": "#e9dcb4", "s": "#b59a66", "r": "#881200", "R": "#cc2200",
}


def paint() -> list[list[str]]:
    g = [["n"] * N for _ in range(N)]

    def put(x: int, y: int, c: str) -> None:
        """좌우 대칭으로 찍는다."""
        g[y][x] = c
        g[y][N - 1 - x] = c

    for y in range(N):  # 태양 둘레의 옅은 빛
        for x in range(N // 2):
            if (x - 15.5) ** 2 + (y - 12.5) ** 2 < 11.6 ** 2:
                put(x, y, "v")
    for i in range(N):  # 금테
        for j, c in ((0, "k"), (1, "g" if 4 < i < 27 else "y"), (2, "b")):
            if j <= i < N - j:
                g[j][i] = g[N - 1 - j][i] = g[i][j] = g[i][N - 1 - j] = c
    for x, y in ((0, 0), (1, 0), (0, 1)):  # 모서리는 비운다
        for yy in (y, N - 1 - y):
            put(x, yy, " ")

    for x, y in ((15, 4), (15, 5), (9, 6), (10, 7), (6, 11), (7, 12), (7, 11)):  # 햇살
        put(x, y, "y")
    for y in range(7, 19):  # 태양
        for x in range(8, 16):
            d = ((x - 15.5) ** 2 + (y - 12.5) ** 2) ** 0.5
            if d < 5.8:
                put(x, y, "g" if d > 4.6 else "y")
    for x, y in ((11, 12), (12, 11), (13, 10), (14, 10), (15, 10), (12, 13), (13, 14), (14, 14), (15, 14)):
        put(x, y, "k")  # 눈
    for x in range(12, 16):
        for y in (11, 12, 13):
            if g[y][x] == "y":
                put(x, y, "w")
    for y in (11, 12, 13):
        put(15, y, "R" if y != 12 else "r")

    for x in range(5, 16):  # 펼친 책: 바깥으로 갈수록 살짝 들린다
        top = 20 + (1 if x > 12 else 0) + (1 if x == 15 else 0)
        for y in range(top, 26):
            put(x, y, "p")
        put(x, top, "w")
        put(x, 26, "s")
        put(x, 27, "r")
    for y in range(21, 28):
        put(4, y, "R")
    for y in range(22, 27):
        put(15, y, "s")
    for y in (22, 24):
        for x in range(7, 13):
            put(x, y, "s")
    return g


def main() -> None:
    g = paint()
    rects = []
    for y, row in enumerate(g):
        x = 0
        while x < N:
            end = x
            while end < N and row[end] == row[x]:
                end += 1
            if row[x] != " ":
                rects.append(f'<path fill="{COLORS[row[x]]}" d="M{x} {y}h{end - x}v1h-{end - x}z"/>')
            x = end
    size = N * SCALE
    OUT.write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
        f'viewBox="0 0 {N} {N}" shape-rendering="crispEdges">\n' + "\n".join(rects) + "\n</svg>\n"
    )
    if len(sys.argv) > 1:
        from PIL import Image

        im = Image.new("RGBA", (N, N))
        for y, row in enumerate(g):
            for x, c in enumerate(row):
                if c != " ":
                    im.putpixel((x, y), tuple(bytes.fromhex(COLORS[c][1:])) + (255,))
        im.resize((size, size), Image.NEAREST).save(sys.argv[1])


if __name__ == "__main__":
    main()
