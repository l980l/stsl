"""영웅 동작: 자세마다 새로 그린 그림을 바꿔 끼운다. 뼈를 돌리지 않으므로 몸과 무기가 찌그러지지 않는다.

그림은 cut/poses/<이름>_<자세>.webp (배경 지움, 맨 아랫줄이 땅). 새 자세는 key.py 로 분홍 배경을 지워 넣는다.
타격감은 박자와 자리에서 나온다: 낮게 모으기 → 두 칸 돌진 → 닿는 순간 멈칫 → 미끄러지며 돌아오기.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

CUT = Path(__file__).resolve().parent / "cut/poses"
# 그림마다 인물 크기가 조금씩 달라서 머리 크기를 대기 그림에 맞춘다: {자세: 대기 그림(높이 640) 기준 배율}
SIZE = {
    "napoleon": dict(wind=1.10, slash=.91, hurt=1.11),
    "cleopatra": dict(wind=1.12, slash=1.12, hurt=1.12),
    "yi_sun_sin": dict(wind=1.08, slash=1.02, hurt=1.16),
    "joan_of_arc": dict(wind=1.10, slash=.95, hurt=1.10),
    "genghis_khan": dict(wind=1.03, slash=1.02, bow=1.10, shot=1.10, hurt=1.12),
    "musashi": dict(wind=1.0, slash=.78, hurt=1.0),
}
# 활시위는 한 점보다 가늘어 사라진다. 그 그림에서의 자리로 굵게 다시 긋는다.
STRING = {"bow": [(440, 8), (292, 196), (452, 424)], "shot": [(498, 8), (499, 412)]}
# 그 그림에서 투사체가 나가는 자리: 내민 손, 활은 화살촉
HAND = {
    "napoleon": dict(wind=(428, 215), slash=(650, 145)),
    "cleopatra": dict(wind=(310, 245), slash=(495, 75)),
    "yi_sun_sin": dict(wind=(400, 150), slash=(400, 285)),
    "joan_of_arc": dict(wind=(485, 95), slash=(535, 160)),
    "genghis_khan": dict(wind=(590, 385), slash=(715, 135), bow=(598, 197), shot=(597, 194)),
    "musashi": dict(wind=(400, 285), slash=(765, 150)),
}

# 한 칸 = (자세, 머무는 박자(1/24초), 앞으로 나간 점[, 떠오른 점[, 닿는 순간]])
HIT = True
back = lambda x: [("idle", 2, round(x * .62), 4), ("idle", 2, round(x * .24), 5), ("idle", 2, round(x * .06), 1), ("idle", 1, 0)]
gather = lambda n: [("wind", 1, -3), ("wind", 1, -6), *[("wind", 1, -8 - i % 2) for i in range(n)]]  # 떨며 힘을 모은다


def dash(x, n=5, stay=8, up=3):
    """달려들어 벤다. up: 뛰어오르는 높이. 전투에서는 표의 go 를 늘려 표적 앞까지 간다(characters/pixel_sprite.gd)."""
    return [*gather(n), ("wind", 1, 0, up // 2), ("wind", 1, x // 3, up), ("wind", 1, x * 3 // 4, up),
            ("slash", 2, x, 0, HIT), ("slash", 1, x + 2), ("slash", stay, x + 4), *back(x)]


def loose(n, stay=9, x=8):
    """제자리에서 내쏜다: 주문, 포격 명령"""
    return [*gather(n), ("wind", 1, -3), ("slash", 1, x + 3, 0, HIT), ("slash", 1, x + 1), ("slash", stay, x), ("idle", 2, x // 2, 2), ("idle", 1, 0)]


def shoot(n, stay=9):
    """활을 겨누고 버티다가 놓는다. 겨누는 동안 화살촉이 흔들리지 않게 가만히 선다."""
    return [("bow", 1, 2), ("bow", 1, -2), *[("bow", 1, -4)] * n, ("shot", 1, -7, 0, HIT), ("shot", 1, -6), ("shot", stay, -4), ("idle", 2, -2, 2), ("idle", 1, 0)]


def hold(p, n=12, x=0):
    """자세를 잡고 버틴다: 방어, 강화, 호령"""
    return [(p, 1, x, 3), (p, 1, x, 5), (p, 1, x, 2), (p, n, x, 0, HIT), ("idle", 2, x // 2, 2), ("idle", 1, 0)]


COMMON = {
    "death": [("hurt", 1, -4), ("hurt", 2, -9), ("hurt", 5, -13)],
    "hurt": [("hurt", 1, -4), ("hurt", 1, -10), ("hurt", 2, -14), ("hurt", 5, -16), ("idle", 2, -8, 2), ("idle", 1, -2)],
    "debuff": [("hurt", 2, -3), ("hurt", 2, -5), *[("hurt", 2, -6 + i % 2) for i in range(5)], ("idle", 2, -3, 1), ("idle", 1, 0)],
    "buff": [("wind", 1, 0, 2), ("wind", 1, 0, 5), ("wind", 1, 0, 3), ("wind", 11, 0), ("idle", 2, 0, 2), ("idle", 1, 0)],
    "cast": hold("wind"), "guard": hold("wind", 13, -4), "power": hold("wind", 14), "command": hold("wind", 14), "hex": loose(3),
}
SWORD = {"attack": dash(60), "strong": dash(100, 14, 12, 14)}
TABLE = {
    # 칼을 높이 들어 돌격을 외치고 달려든다. 포격은 칼끝으로 겨눠 명령한다.
    "napoleon": {**COMMON, **SWORD, "bullet": loose(6), "bullet_strong": loose(12, 12), "explosive": loose(6), "explosive_strong": loose(12, 12)},
    # 뱀처럼 손을 치켜들었다가 저주를 내뿜는다. 걸어 나가지 않는다.
    "cleopatra": {**COMMON, "attack": loose(6), "strong": loose(13, 12, 14), "guard": hold("hurt", 13)},
    # 긴 칼을 머리 위로 들어 한 번에 내려친다.
    "yi_sun_sin": {**COMMON, "attack": dash(56, 6, 9), "strong": dash(100, 15, 14, 24), "explosive_strong": loose(12, 12)},
    # 깃발 창을 당겼다가 찌른다. 깃발을 세워 막고, 성스러운 빛은 창끝에서 나간다.
    "joan_of_arc": {**COMMON, **SWORD, "guard": hold("hurt", 13), "holy_strike": loose(6), "holy_strike_strong": loose(12, 12), "holy_bolt": loose(6), "holy_fire": loose(6), "holy_fire_strong": loose(12, 12)},
    # 가까이는 휜 칼, 멀리는 활.
    "genghis_khan": {**COMMON, **SWORD, "projectile": shoot(8, 8), "projectile_strong": shoot(15, 12)},
    # 두 칼을 벌렸다가 길게 찔러 벤다.
    "musashi": {**COMMON, **SWORD},
}
# 공격은 characters/motion_pick.gd 가 <종류>_strong → strong → <종류> → attack 순으로 찾는다


def going(name):
    """달려드는 동작에서 프레임마다 나아간 점 → {동작: [점]}"""
    return {a: [max(0, f[2]) for f in fs] for a, fs in TABLE[name].items() if any(len(f) > 4 and f[2] >= 40 for f in fs)}


def hands(name, k, d):
    """내쏘는 동작에서 프레임마다 손(활은 화살촉)의 자리 → {동작: [[발밑에서 옆, 위로 음수]]}. 투사체가 여기서 나간다"""
    at, old = {}, d.k
    for p, (x, y) in HAND[name].items():
        im = Image.open(CUT / f"{name}_{p}.webp").convert("RGBA")
        d.k = s = k * SIZE[name][p]
        idx = d.frame(im)
        at[p] = (round(x * s) - _foot(idx), round(y * s) - len(idx) + 1)
    d.k = old
    out = {}
    for a, fs in TABLE[name].items():
        if a in going(name) or not any(len(f) > 4 for f in fs) or fs[0][0] not in at:
            continue
        rows = []
        for p, _, x, *up in fs:
            h = at.get(p)
            rows.append([h[0] + x, h[1] - (up[0] if up else 0)] if h else rows[-1])  # 대기 자세로 돌아가면 마지막 자리
        out[a] = rows
    return out


def _foot(idx):
    low = np.where((idx[-max(4, len(idx) // 10):] >= 0).any(0))[0]
    return round((low.min() + low.max()) / 2)


def fallen(meta, sheet):
    """맞은 자세로 휘청이다가 쓰러진다. 눕는 그림은 대기 시트에서 가져온다."""
    a, w, h = meta["anims"]["death"], meta["w"], meta["h"]
    out = []
    for i in range(3, len(a["holds"])):
        cell = sheet.crop((i * w, a["row"] * h, (i + 1) * w, (a["row"] + 1) * h))
        x0, y0, x1, y1 = cell.getchannel("A").getbbox()
        out.append((np.asarray(cell.crop((x0, y0, x1, y1))), x0 - meta["root"][0], y0 - meta["root"][1], 2, False))
    return out


def frames(name, idle, k, d):
    """→ {동작: [(그림, 발밑에서 왼쪽, 위, 머무는 박자, 닿는 순간)]}. idle: (색 번호 배열, 발밑 가로 자리)"""
    ims = {p: Image.open(CUT / f"{name}_{p}.webp").convert("RGBA") for p in SIZE[name]}
    for p, im in ims.items():
        if p in STRING:
            ImageDraw.Draw(im).line(STRING[p], fill=(150, 132, 108, 255), width=round(1.1 / (k * SIZE[name][p])))
    old = d.k
    for p, im in ims.items():
        d.k = k * SIZE[name][p]
        d.learn(im, 10)
    art = {}
    for p, im in ims.items():
        d.k = k * SIZE[name][p]
        idx = d.frame(im)
        art[p] = (idx, _foot(idx))
    d.k = old
    art["idle"] = idle
    px = {p: (d.image(idx), foot) for p, (idx, foot) in art.items()}  # 둘레에 한 점이 더 붙는다
    out = {}
    for anim, fs in TABLE[name].items():
        rows = []
        for p, hold, x, *more in fs:
            up, hit = (more + [0, False][len(more):])[:2]
            im, foot = px[p]
            rows.append((im, x - foot - 1, 2 - up - im.shape[0], hold, hit))
        out[anim] = rows
    return out
