"""영웅과 몬스터의 동작: 자세마다 새로 그린 그림을 바꿔 끼운다. 뼈를 돌리지 않으므로 몸과 무기가 찌그러지지 않는다.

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

# ── 몬스터: 자세 셋(wind·slash·hurt)이 cut/poses 에 있으면 새 동작을 쓴다 ──
# 자리를 뜨지 못하는 적: 보좌나 연꽃에 앉았거나, 배를 탔거나, 너무 크다
STILL = {"greek_hades", "greek_hades_p1", "greek_charon", "egyptian_obelisk_guardian", "egyptian_obelisk_guardian_p1", "egyptian_tomb_wraith", "daoist_jade_emperor",
         "buddhist_agni_buddha", "buddhist_ksitigarbha", "buddhist_mahavairocana"}
BOW = {"greek_centaur", "greek_medusa", "norse_bone_archer", "norse_vanir_elf", "norse_vanir_elf_p1", "egyptian_sand_scout"}


def aim(n, stay):
    """활: 겨누고 버티다가 놓는다"""
    return [("wind", 1, 2), ("wind", 1, -2), *[("wind", 1, -4)] * n, ("slash", 1, -7, 0, HIT), ("slash", 1, -6), ("slash", stay, -4), ("idle", 2, -2, 2), ("idle", 1, 0)]


def foe(name):
    """throw: 불·저주·번개처럼 날아가는 공격(motion_pick.gd). 나머지 공격은 달려들어 친다"""
    far, far2 = (aim(8, 8), aim(15, 12)) if name in BOW else (loose(6), loose(13, 12, 14))
    near, near2 = (far, far2) if name in STILL | BOW else (dash(56, 5), dash(90, 13, 12, 10))
    t = {**COMMON, "attack": near, "strong": near2, "throw": far, "throw_strong": far2}
    if name in STILL:
        t = {a: [(f[0], f[1], 0, 0, *f[4:]) for f in fs] for a, fs in t.items()}
    return t


for _f in sorted(CUT.glob("*_wind.webp")):
    TABLE.setdefault(_f.stem[:-5], None)
TABLE = {n: t or foe(n) for n, t in TABLE.items()}


# 넓이로 맞추면 작아지는 적: 대기 그림에서 날개를 접었거나 옷이 홀쭉하다. 머리 크기를 견줘 더 키운다
GROW = {"greek_fly_harpy": 1.45, "greek_tartaros_shade": 1.15, "greek_charon": 1.15, "greek_poseidon_apostle": 1.1, "greek_myrmidon": 1.08, "norse_bone_archer": 1.1,
        "norse_dark_elf": 1.08, "norse_draugr": 1.1, "norse_frost_giant": 1.12, "norse_frost_wight": 1.1, "norse_lindworm_spawn": 1.1, "norse_nidhogg_larva": 1.12, "norse_volva_witch": 1.08, "norse_raven_scout": 1.08,
        "egyptian_jackal_priest": 1.35, "egyptian_jackal_warrior": 1.12, "egyptian_ka_spirit": 1.1, "egyptian_khopesh_warrior": 1.15, "egyptian_mummy_warrior": 1.08,
        "egyptian_anubis_guard": 1.08, "egyptian_sphinx_cub": 1.25, "egyptian_sand_rat": 1.25, "egyptian_osiris_p1": 1.08, "egyptian_desert_ghoul": 1.1, "egyptian_serqet": 1.1,
        "japanese_hone_onna": 1.25, "japanese_azuki_washer": 1.12, "japanese_cursed_scroll": 1.15, "japanese_ronin_ghost": 1.2, "japanese_samurai_ghost": 1.1, "japanese_yamabushi_ghost": 1.25,
        "japanese_nureriyon": 1.15, "japanese_iwato_guardian": 1.1, "japanese_foxfire": 1.2, "japanese_chaos_tengu": 1.1, "japanese_ittan_momen": 1.1, "japanese_shuten_doji": 1.08, "japanese_jorogumo": 1.08,
        "japanese_yamata_no_orochi": 1.25, "japanese_yamata_no_orochi_p1": 1.15, "japanese_yamata_no_orochi_p2": 1.15, "japanese_yamabiko": 1.15, "japanese_tatami_monster": 1.12, "japanese_yasha": 1.05,
        "daoist_eastern_king": 1.25, "daoist_eastern_king_p1": 1.08, "daoist_golden_elixir": 1.1, "daoist_hermit_ghost": 1.2, "daoist_child_immortal": 1.22, "daoist_dao_disciple": 1.15,
        "daoist_immortal_warrior": 1.12, "daoist_celestial_soldier": 1.08, "daoist_crimson_immortal": 1.08, "daoist_elder_hermit": 1.12, "daoist_black_tortoise": 1.12, "daoist_black_wind_immortal": 1.08,
        "daoist_iron_guard": 1.12, "daoist_jade_emperor_p1": 1.12, "daoist_mountain_spirit": 1.15, "daoist_nine_dragon": 1.08, "daoist_nine_tailed_spirit": 1.12, "daoist_river_spirit": 1.1,
        "daoist_silver_elixir": 1.1, "daoist_thunder_messenger": 1.08, "daoist_twin_immortals": 1.2, "daoist_wind_sprite": 1.12, "daoist_xuanwu": 1.08,
        "buddhist_ashura_warrior": 1.1, "buddhist_cursed_monk": 1.1, "buddhist_deva_soldier": 1.12, "buddhist_dharma_puppet": 1.1, "buddhist_earth_spirit": 1.1, "buddhist_guanyin": 1.2,
        "buddhist_hungry_ghost": 1.08, "buddhist_karmic_fiend": 1.15, "buddhist_lotus_spirit": 1.25, "buddhist_vaisravana": 1.1, "buddhist_virupaksha": 1.08, "buddhist_agni_buddha": 1.08,
        "buddhist_guanyin_p1": 1.15, "buddhist_ksitigarbha": 1.05, "buddhist_mahavairocana_p2": 1.08, "buddhist_naga_spawn": 1.15, "buddhist_pishacha": 1.05, "buddhist_rakshasa": 1.05,
        "buddhist_sky_beast": 1.12, "buddhist_wrathful_spirit": 1.1, "buddhist_yaksha": 1.08, "buddhist_yama": 1.12}
# 내민 자세의 맨 끝이 앞발이나 날개인데 입이나 부리에서 내뿜는 적: 공격 그림에서의 자리
TIP = {"greek_cerberus": (490, 150), "greek_chimera_cub": (335, 125), "greek_stymphalian_bird": (345, 205),
       "norse_fenrir_cub": (385, 92), "norse_fenrir_cub_p1": (368, 98), "norse_garmr": (395, 85), "norse_ice_wolf": (400, 85),
       "egyptian_isis_phantom_p1": (385, 132), "egyptian_ba_bird": (262, 155), "egyptian_seth_hound": (385, 90), "egyptian_desert_scorpion": (388, 55),
       "japanese_dragon_serpent": (350, 100), "japanese_jorogumo": (300, 118),
       "daoist_eastern_king": (372, 25), "daoist_celestial_lion": (300, 100),
       "daoist_jade_emperor_p1": (297, 106), "daoist_jade_emperor_p2": (279, 90), "daoist_mountain_spirit": (352, 22), "daoist_silver_elixir": (306, 48), "daoist_vermilion_bird": (378, 203)}
GOLD = {"daoist_jade_emperor", "daoist_jade_emperor_p1", "daoist_jade_emperor_p2", "buddhist_mahavairocana_p2"}  # 배경의 분홍이 비쳐 든 면류관 구슬과 가는 팔을 금빛으로 돌린다
VIOLET = {"buddhist_acalanatha_p1"}  # 배경의 분홍을 빼면서 파래진 보라 불꽃을 되돌린다
PALE = {"daoist_jade_emperor"}  # 대기 그림이 유난히 옅다: 색의 평균과 폭까지 맞춘다
TONE = {}
LIGHT = {}  # 몬스터마다 자세 그림의 밝기를 대기 그림에 맞추는 배율


def fit(name, im):
    """몬스터의 자세 셋은 한 장에 같은 크기로 그렸다. 몸의 넓이와 밝기를 대기 그림에 맞춘다"""
    if name not in SIZE:
        area = lambda i: (np.asarray(i.getchannel("A")) > 128).sum()
        lum = lambda i: np.asarray(i.convert("L"))[np.asarray(i.getchannel("A")) > 128].mean()
        ims = [Image.open(CUT / f"{name}_{p}.webp").convert("RGBA") for p in ("wind", "slash", "hurt")]
        z = float(np.median([area(im) / area(i) for i in ims])) ** .5 * GROW.get(name, 1)
        SIZE[name] = dict.fromkeys(("wind", "slash", "hurt"), round(z, 3))
        if name in PALE:
            see = lambda i: np.asarray(i)[np.asarray(i.getchannel("A")) > 128][:, :3].astype(float)
            was, now = np.vstack([see(i) for i in ims]), see(im)
            TONE[name] = was.mean(0), now.std(0) / was.std(0), now.mean(0)
        LIGHT[name] = float(np.clip(lum(im) / np.median([lum(i) for i in ims]), .7, 1.15))


def _hue(name, im):
    if name not in GOLD | VIOLET:
        return im
    a = np.asarray(im).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    if name in GOLD:
        at = (r > g) & (b > g + 4) & (r > (0 if name in ("daoist_jade_emperor", "daoist_jade_emperor_p1") else 120))  # 어두운 자주색 옷은 그대로
        a[at, :3] = (a[at, :3] @ [.299, .587, .114])[:, None] * [1.12, .98, .66]
    if name in VIOLET:
        k = np.clip((b - g - 45) / 50, 0, 1) * np.clip((b - 90) / 70, 0, 1)
        a[..., 0] = np.maximum(r, r + (b * .72 - r) * k)
        a[..., 1] = g - g * .25 * k
    return Image.fromarray(np.clip(a, 0, 255).round().astype(np.uint8))


def _open(name, p):
    im = Image.open(CUT / f"{name}_{p}.webp").convert("RGBA")
    if name not in LIGHT:
        return im
    im = _hue(name, im)
    if name in TONE:
        was, gain, now = TONE[name]
        a = np.asarray(im).astype(float)
        a[..., :3] = np.clip((a[..., :3] - was) * gain + now, 0, 255)
        return Image.fromarray(a.round().astype(np.uint8))
    r, g, b, a = im.split()
    return Image.merge("RGBA", [*(c.point(lambda v: min(255, round(v * LIGHT[name]))) for c in (r, g, b)), a])


def tips(name, k, d):
    """몬스터가 내쏘는 자리: 내민 자세의 맨 끝 → {동작: [발밑에서 옆, 위로 음수]}"""
    im = _open(name, "slash")
    old, d.k = d.k, k * SIZE[name]["slash"]
    idx = d.frame(im)
    d.k = old
    xs = np.where((idx >= 0).any(0))[0]
    rows = np.where((idx[:, xs.max() - 4:] >= 0).any(1))[0]
    at = [int(xs.max()) - 2 - _foot(idx), int(np.median(rows)) - len(idx) + 1]
    if name in TIP:
        s = k * SIZE[name]["slash"]
        at = [round(TIP[name][0] * s) - _foot(idx), round(TIP[name][1] * s) - len(idx) + 1]
    return {a: [at[0] + next(f[2] for f in fs if len(f) > 4), at[1]] for a, fs in TABLE[name].items() if a in ("throw", "throw_strong", "hex")}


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
    ims = {p: _open(name, p) for p in SIZE[name]}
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
