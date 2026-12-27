"""관절을 고칠 때 보는 그림. 게임 파일은 건드리지 않는다.

python3 -B tools/pixel/preview.py poses <출력 앞부분> <이름…>   한 줄에 한 명: 조각 색칠 + 자세 여덟 (한 장에 8명)
python3 -B tools/pixel/preview.py grid  <출력 앞부분> <이름…>   bones/*.py 에 적을 좌표를 읽는 눈금 (한 장에 8명)
python3 -B tools/pixel/preview.py list <신화…>                  그 신화의 캐릭터 이름
"""
import sys, traceback
from multiprocessing import Pool
import numpy as np
from PIL import Image, ImageDraw
import acting, build, joints, skeleton

SHOW = [("idle", 0), ("attack", 1), ("attack", 3), ("cast", 2), ("hurt", 0), ("buff", 2), ("debuff", 4), ("death", 7)]
W, H, BACK = 230, 230, (96, 92, 108, 255)


def poses(name):
    try:
        im, k, c = build.prepare(name, build.CHARS[name])
        s = joints.skeleton(name, im)
        d = build.dots(im, k, c)
        puppet = skeleton.Puppet(im, s, k)
        script = acting.Actor(s, im.height, puppet.poles).script()
        row = Image.new("RGBA", (180 + W * len(SHOW), H), BACK)
        parts, rng = Image.new("RGBA", im.size), np.random.RandomState(3)
        for p, off in puppet.pieces.values():
            tint = Image.new("RGBA", p.size, (*(int(v) for v in rng.randint(40, 255, 3)), 255))
            q = Image.blend(p, tint, .55)
            q.putalpha(p.getchannel("A"))
            parts.alpha_composite(q, off)
        z = min(175 / im.width, 215 / im.height)
        row.alpha_composite(parts.resize((round(im.width * z), round(im.height * z))))
        d.k, base, R = 1 / acting.DOT, acting.R + 70, acting.R
        for i, (a, j) in enumerate(SHOW):
            x = d.image(d.frame(puppet.draw(script[a][j], (2 * R * 3, (base + acting.D) * 3), (R * 3, base * 3))))
            low = np.where(x[..., 3].any(1))[0].max() if a == "death" else base
            t = Image.fromarray(x)
            row.alpha_composite(t.crop((R - W // 2, low + 22 - H, R + W // 2, low + 22)), (180 + i * W, 0))
        ImageDraw.Draw(row).text((2, H - 12), name, fill=(255, 240, 120))
        return row
    except Exception:
        print(name, traceback.format_exc()[-400:])


def grid(name):
    im = build.prepare(name, build.CHARS[name])[0]
    z = min(480 / im.width, 660 / im.height)
    o = Image.new("RGBA", (500, 700), (110, 106, 122, 255))
    t = im.resize((round(im.width * z), round(im.height * z)))
    o.alpha_composite(t)
    d = ImageDraw.Draw(o)
    for v in range(0, im.width, 50):
        d.line([v * z, 0, v * z, t.height], fill=(255, 255, 0) if v % 100 == 0 else (190, 190, 120))
        d.text((v * z + 1, t.height + 1), str(v))
    for v in range(0, im.height, 50):
        d.line([0, v * z, t.width, v * z], fill=(255, 255, 0) if v % 100 == 0 else (190, 190, 120))
        d.text((1, v * z), str(v))
    d.text((60, 684), name, fill=(255, 240, 120))
    return o


if __name__ == "__main__":
    kind, *names = sys.argv[1:]
    if kind == "list":
        print(*[n for n in build.CHARS if n.startswith(tuple(names))])
        sys.exit()
    out, *names = names
    with Pool(2) as pool:
        done = [r for r in pool.map(poses if kind == "poses" else grid, names, chunksize=1) if r]
    cols = 1 if kind == "poses" else 4
    for g in range(0, len(done), 8):
        part = done[g:g + 8]
        w, h = part[0].size
        sheet = Image.new("RGB", (w * cols, h * -(-len(part) // cols)))
        for i, r in enumerate(part):
            sheet.paste(r.convert("RGB"), (i % cols * w, i // cols * h))
        sheet.save(f"{out}{g // 8}.png")
        print(f"{out}{g // 8}.png")
