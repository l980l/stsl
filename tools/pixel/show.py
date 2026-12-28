#!/usr/bin/env python3
"""짠 동작을 눈으로 본다. 게임 파일은 건드리지 않는다.

  python3 -B tools/pixel/show.py <폴더> <이름> [동작 …]   <폴더>/<이름>_<동작>.gif 와 _all.png(모든 프레임), _key.png(여섯 장 크게)
  python3 -B tools/pixel/show.py <폴더> <이름> --pieces    조각 나누기: 무기가 팔에 묻지 않았나, 손이 제대로 잘렸나
  python3 -B tools/pixel/show.py <폴더> <이름> --grid      좌표 격자를 입힌 원본 (rig 을 적을 때)
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
import build, joints, moves
from choreo import FPS, Stage

BG, GROUND = (58, 64, 60, 255), (40, 46, 42, 255)


def compose(fs, w, h, fx, fy):
    out = []
    for px, x, y, hold, hit in fs:
        b = Image.new("RGBA", (w, h), BG)
        b.paste(GROUND, (0, fy, w, h))
        b.alpha_composite(Image.fromarray(px), (fx + x, fy + y))
        out.append((b.convert("RGB"), hold, hit, (fx + x + px.shape[1] // 2, fy + y + px.shape[0] // 2)))
    return out


def main():
    out, name, *rest = sys.argv[1:]
    out = Path(out)
    c = build.CHARS[name]
    if rest[:1] in (["--pieces"], ["--grid"]):
        im, k, c = build.prepare(name, c)
        if rest[0] == "--grid":
            z = 2
            b = Image.new("RGBA", im.size, (112, 106, 122, 255))
            b.alpha_composite(im)
            b = b.resize((im.width * z, im.height * z))
            d = ImageDraw.Draw(b)
            for v in range(0, max(im.size), 20):
                col = (255, 255, 0) if v % 100 == 0 else (150, 150, 60)
                d.line([(v * z, 0), (v * z, b.height)], fill=col)
                d.line([(0, v * z), (b.width, v * z)], fill=col)
                if v % 40 == 0:
                    d.text((v * z + 2, 0), str(v), fill="yellow"), d.text((0, v * z), str(v), fill="yellow")
            b.convert("RGB").save(out / f"{name}_grid.png")
            return
        s = joints.skeleton(name, im)
        found = moves.find(name)
        if found and found[0]:
            found[0](s)
        f = Stage(im, s, k).p
        w = im.width + 10
        S = Image.new("RGB", (w * len(f.pix), im.height + 14), (112, 106, 122))
        for i, (n, (P, a, _)) in enumerate(f.pix.items()):
            p = Image.fromarray(a)
            S.paste(p, (i * w, 14), p)
            ImageDraw.Draw(S).text((i * w, 0), n, fill="yellow")
        S.save(out / f"{name}_pieces.png")
        for b in s["bones"]:
            print(b["name"], b["role"], "a", tuple(round(float(q)) for q in b["a"]), "b", tuple(round(float(q)) for q in b["b"]), "z", b["z"], b.get("up", ""))
        return
    for anim, fs in build.choreograph(name, c, rest).items():
        x0, x1 = min(f[1] for f in fs), max(f[1] + f[0].shape[1] for f in fs)
        y0, y1 = min(f[2] for f in fs), max(f[2] + f[0].shape[0] for f in fs)
        w, h, fx, fy = x1 - x0 + 16, max(y1, 4) - y0 + 16, 8 - x0, 8 - y0
        g = compose(fs, w, h, fx, fy)
        big = [i.resize((w * 3, h * 3), 0) for i, *_ in g]
        big[0].save(out / f"{name}_{anim}.gif", save_all=True, append_images=big[1:], loop=0, duration=[round(q[1] * 1000 / FPS) + (400 if i == len(g) - 1 else 0) for i, q in enumerate(g)])
        cw, ch = 200, h
        cols = 8
        A = Image.new("RGB", (cw * cols, ch * -(-len(g) // cols)), BG[:3])
        crop = lambda im, c: im.crop((c[0] - cw // 2, 0, c[0] + cw // 2, ch))
        for i, (im, hold, hit, mid) in enumerate(g):
            t = Image.new("RGB", (cw, ch), BG[:3])
            sx = max(0, mid[0] - cw // 2)
            t.paste(im.crop((sx, 0, min(w, sx + cw), h)))
            ImageDraw.Draw(t).text((2, 0), f"{i} x{hold}{' HIT' if hit else ''}", fill="yellow" if hit else (170, 170, 170))
            A.paste(t, (i % cols * cw, i // cols * ch))
        A.save(out / f"{name}_{anim}_all.png")
        hits = [i for i, q in enumerate(g) if q[2]]
        pick = sorted(set(np.linspace(1, len(g) - 2, 6 - min(2, len(hits))).round().astype(int).tolist() + hits[:2]))[:6]
        K = Image.new("RGB", (200 * 3 * 3, h * 3 * 2), BG[:3])
        for n, i in enumerate(pick):
            im, _, _, mid = g[i]
            sx = max(0, mid[0] - 100)
            t = im.crop((sx, 0, min(w, sx + 200), h))
            K.paste(t.resize((t.width * 3, h * 3), 0), (n % 3 * 600, n // 3 * h * 3))
        K.save(out / f"{name}_{anim}_key.png")
        t = np.cumsum([q[1] for q in g]) / FPS
        print(f"{name} {anim}: {len(g)}장, {t[-1]:.2f}초, 맞는 순간 {[round(float(t[i] - g[i][1] / FPS), 2) for i in hits]}초")


if __name__ == "__main__":
    main()
