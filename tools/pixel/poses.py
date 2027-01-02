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
    "napoleon": dict(wind=1.10, slash=.91, hurt=1.11, guard=1.0, power=.99, command=.99, cannon=1.53, boom=1.53, scout=1.53, run=1.13, ram=1.13, kneel=1.13),
    "cleopatra": dict(wind=1.12, slash=1.12, hurt=1.12, guard=1.11, power=1.11, kiss=1.11),
    "yi_sun_sin": dict(wind=1.08, slash=1.02, hurt=1.16, guard=1.09, power=1.09, aid=1.09, cannon=1.27, boom=1.27, command=1.27, run=1.17, ram=1.17, kneel=1.17),
    "joan_of_arc": dict(wind=1.10, slash=.95, hurt=1.10, guard=1.19, pray=1.19, holy=1.19, run=1.16, smash=1.16),
    "genghis_khan": dict(wind=1.03, slash=1.02, bow=1.10, shot=1.10, hurt=1.12, guard=1.26, horn=1.26, power=1.26, run=1.21, ram=1.21, point=1.21),
    "musashi": dict(wind=1.0, slash=.78, hurt=1.0, guard=1.03, power=1.01, duel=1.01, crumple=1.85, fallen=1.85),
}
# 활시위는 한 점보다 가늘어 사라진다. 그 그림에서의 자리로 굵게 다시 긋는다.
STRING = {"bow": [(440, 8), (292, 196), (452, 424)], "shot": [(498, 8), (499, 412)]}
# 그 그림에서 투사체가 나가는 자리: 내민 손, 활은 화살촉, 대포는 포구
HAND = {
    "napoleon": dict(cannon=(420, 205), boom=(446, 212), scout=(172, 50)),
    "cleopatra": dict(wind=(310, 245), slash=(495, 75), kiss=(290, 78)),
    "yi_sun_sin": dict(cannon=(315, 318), boom=(378, 330)),
    "joan_of_arc": dict(wind=(485, 95), slash=(535, 160), pray=(190, 10), holy=(202, 15)),
    "genghis_khan": dict(bow=(598, 197), shot=(597, 194), point=(395, 75)),
    "musashi": dict(duel=(442, 70)),
}
# 발밑의 가로 자리. 땅에 닿은 대포나 칼 때문에 두 발의 가운데를 찾지 못하는 그림에만 적는다
FOOT = {
    "napoleon": dict(cannon=80, boom=108),
    "yi_sun_sin": dict(cannon=80, boom=145),
    "musashi": dict(power=225),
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
    """자세를 잡고 버틴다: 몬스터의 방어·강화·호령"""
    return [(p, 1, x, 3), (p, 1, x, 5), (p, 1, x, 2), (p, n, x, 0, HIT), ("idle", 2, x // 2, 2), ("idle", 1, 0)]


def ram(x, stay=8, hit="ram", roar=None):
    """몸을 낮춰 달려가 들이받거나 내려친다. roar 는 달리기 전에 기합을 넣는 자세"""
    start = [(roar, 1, -2, 2), (roar, 1, -3, 4), (roar, 1, -4, 2), *[(roar, 1, -4 - i % 2) for i in range(7)]] if roar else []
    return [*start, ("run", 1, -4), ("run", 1, -7), *[("run", 1, -9 - i % 2) for i in range(3 if roar else 5)], ("run", 1, 0, 2), ("run", 1, x // 3, 5), ("run", 1, x * 3 // 4, 3),
            (hit, 2, x, 0, HIT), (hit, 1, x + 3), (hit, stay, x + 5), *back(x)]


def cannon(n, stay):
    """심지에 불을 붙이고, 터지는 순간 대포와 함께 뒤로 밀린다"""
    return [("cannon", 2, 0), *[("cannon", 1, i % 2) for i in range(n)], ("boom", 1, -5, 1, HIT), ("boom", 1, -9, 2), ("boom", 1, -7), ("boom", stay, -4), ("idle", 2, -2, 2), ("idle", 1, 0)]


def block(p="guard"):
    """한 발 물러서며 막는다"""
    return [(p, 1, -2, 2), (p, 1, -5, 3), (p, 1, -7), (p, 13, -6, 0, HIT), ("idle", 2, -3, 1), ("idle", 1, 0)]


def call(p, n=15):
    """몸을 솟구치며 외친다: 호령, 강화"""
    return [(p, 1, 0, 2), (p, 1, 1, 5), (p, 1, 2, 6), (p, 1, 2, 3), (p, n, 2, 0, HIT), ("idle", 2, 1, 2), ("idle", 1, 0)]


def settle(p, n=15):
    """조용히 자세를 잡는다: 기도, 명상, 무릎 꿇기, 손 내밀기"""
    return [(p, 2, 0, 1), (p, 1, 0), (p, n, 0, 0, HIT), ("idle", 2, 0, 1), ("idle", 1, 0)]


def aim_at(p, n=3, stay=13):
    """겨눈다: 당겼다가 내민다"""
    return [(p, 1, -3, 1), *[(p, 1, -5)] * n, (p, 1, 3), (p, 1, 5, 0, HIT), (p, stay, 3), ("idle", 2, 1, 2), ("idle", 1, 0)]


def rise(n, stay):
    """무릎 꿇고 기도하다가 깃발을 하늘로 들어 빛을 부른다"""
    return [("pray", 1, 0), *[("pray", 1, i % 2) for i in range(n)], ("holy", 1, 1, 4), ("holy", 1, 1, 6), ("holy", 1, 1, 3), ("holy", 2, 1), ("holy", stay + 2, 1, 0, HIT), ("idle", 2, 0, 2), ("idle", 1, 0)]


COMMON = {
    "death": [("hurt", 1, -4), ("hurt", 2, -9), ("hurt", 5, -13)],
    "hurt": [("hurt", 1, -4), ("hurt", 1, -10), ("hurt", 2, -14), ("hurt", 5, -16), ("idle", 2, -8, 2), ("idle", 1, -2)],
    "debuff": [("hurt", 2, -3), ("hurt", 2, -5), *[("hurt", 2, -6 + i % 2) for i in range(5)], ("idle", 2, -3, 1), ("idle", 1, 0)],
    "buff": [("wind", 1, 0, 2), ("wind", 1, 0, 5), ("wind", 1, 0, 3), ("wind", 11, 0), ("idle", 2, 0, 2), ("idle", 1, 0)],
    "cast": hold("wind"), "guard": hold("wind", 13, -4), "power": hold("wind", 14), "command": hold("wind", 14), "hex": loose(3),
}
SWORD = {"attack": dash(60), "strong": dash(100, 14, 12, 14)}


def care(power, command=None, **more):
    """영웅의 공격이 아닌 동작. 이름은 이펙트의 분류다(characters/motion_pick.gd). 공격 자세를 쓰지 않는다."""
    hail = command or power
    return {**COMMON, "guard": block(), "power": power, "cast": power, "command": hail, "hex": hail,
            "buff": [(f[0], f[1], f[2], f[3] if len(f) > 3 else 0) for f in power], **more}


def blunt(near, far):
    return {"blunt": near, "blunt_strong": far, "holy_blunt": near, "holy_blunt_strong": far}


SHELL = {"explosive": cannon(7, 10), "explosive_strong": cannon(14, 13)}


def charge(roar):
    return blunt(ram(60), ram(100, 12, roar=roar))



TABLE = {
    # 칼로 베고, 어깨로 들이받고, 대포를 쏘고, 모자를 들어 군대를 부르고, 망원경으로 살핀다.
    "napoleon": {**care(call("power"), call("command"), sacrifice=settle("kneel"), mark=settle("scout")), **SWORD, **charge("command"), **SHELL},
    # 저주와 독은 손으로 내뿜고, 매혹은 손 키스로 보낸다. 걸어 나가지 않는다.
    "cleopatra": {**care(call("power"), hex=loose(3), charm=aim_at("kiss", 6, 11)), "attack": loose(6), "strong": loose(13, 12, 14)},
    # 긴 칼을 머리 위로 들어 내려치고, 함포를 쏘고, 깃발로 수군을 부른다.
    "yi_sun_sin": {**care(settle("power"), call("command"), heal=settle("aid"), sacrifice=settle("kneel")), "attack": dash(56, 6, 9), "strong": dash(100, 15, 14, 24), **charge("command"), **SHELL},
    # 깃발 창으로 찌르고 내려친다. 하늘에서 내리는 빛은 깃발을 들어 부르고, 날아가는 빛은 창끝에서 나간다.
    "joan_of_arc": {**care(call("holy"), heal=settle("pray"), sacrifice=settle("pray")),
                    **SWORD, **blunt(ram(60, hit="smash"), ram(100, 12, "smash", "holy")), "holy_strike": rise(4, 8), "holy_strike_strong": rise(9, 11),
                    "holy_bolt": loose(6), "holy_fire": loose(6), "holy_fire_strong": loose(12, 12)},
    # 가까이는 휜 칼, 멀리는 활. 방패로 막고 뿔나팔로 기병을 부른다.
    "genghis_khan": {**care(call("power"), call("horn"), heal=call("horn"), hex=aim_at("point"), mark=aim_at("point")), **SWORD, **charge("power"), "projectile": shoot(8, 8), "projectile_strong": shoot(15, 12)},
    # 두 칼을 벌렸다가 길게 찔러 벤다. 엇갈린 칼로 막고, 앉아서 마음을 비운다.
    "musashi": {**care(settle("power"), hex=aim_at("duel"), mark=aim_at("duel")), **SWORD},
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

# ── 대기 변화(stance)·쓰러짐(fallen)과 몬스터의 방어(guard)·강화(power): 그림이 있는 캐릭터만 쓴다 ──
# 셋을 한 장에 같은 크기로 그렸다. 대기 변화는 대기 그림과 같은 자세라서 그 넓이로 배율을 맞춘다
HEROES = tuple(HAND)
REST = ("stance", "power", "guard", "crumple", "fallen")
FIDGET = [("stance", 3, 0, 1), ("stance", 5, 0), ("stance", 5, 0, -1), ("stance", 8, 0, -2), ("stance", 5, 0, -1), ("stance", 6, 0), ("idle", 2, 0, 1), ("idle", 1, 0)]  # 음수는 숨을 내쉬며 가라앉는 점


def drop(name):
    """휘청이다가(있으면 무릎을 꿇고) 쓰러져 한 번 튄다."""
    knee = [("crumple", 1, -10, 2), ("crumple", 7, -10)] if has(name, "crumple") else []
    return [("hurt", 1, -4), ("hurt", 2, -9), ("hurt", 4, -13), *knee], [("fallen", 1, -7, 4 if knee else 15), ("fallen", 1, -8, 0 if knee else 6), ("fallen", 2, -8), ("fallen", 1, -8, 3), ("fallen", 2, -8)]


has = lambda name, p: (CUT / f"{name}_{p}.webp").exists()
for _n, _t in TABLE.items():
    if has(_n, "stance"):
        _t["fidget"] = FIDGET
    _calm = lambda fs: [(f[0], f[1], 0, 0, *f[4:]) for f in fs] if _n in STILL else fs
    if has(_n, "fallen"):
        _t["death"] = _calm(drop(_n)[0])
    if _n in HEROES:
        continue
    if has(_n, "power"):
        _t.update(dict.fromkeys(("cast", "power", "command"), _calm(call("power"))), buff=_calm([(*f[:4],) for f in call("power")]))
    if has(_n, "guard"):
        _t["guard"] = _calm(block())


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


def fit_rest(name, im):
    """대기 변화와 함께 그린 자세들의 배율과 밝기"""
    if not has(name, "stance"):
        return
    st = Image.open(CUT / f"{name}_stance.webp").convert("RGBA")
    on = lambda i: np.asarray(i.getchannel("A")) > 128
    z = round(float((on(im).sum() / on(st).sum()) ** .5) * GROW_REST.get(name, 1), 3)
    mean = lambda i: np.asarray(i)[on(i)][:, :3].mean(0)
    for p in REST:
        if has(name, p) and (p not in ("power", "guard") or name not in HEROES):
            SIZE[name].setdefault(p, z)
            if name != "daoist_jade_emperor_p1":  # 곁의 흰 사자 때문에 금빛 옷이 샛노래진다
                LIGHT[name, p] = np.clip(mean(im) / mean(st), .7, 1.25)  # 색마다 맞춘다. 대기 그림과 번갈아 나와 색이 다르면 튄다


# 대기 그림의 넓이가 원래 그림과 다르게 나와 키가 안 맞는 캐릭터 (날개를 접거나 소매를 모은 자세)
GROW_REST = {"musashi": 1.1, "buddhist_pishacha": .8, "daoist_child_immortal": 1.1, "daoist_dao_disciple": .92, "daoist_eastern_king_p1": .92, "daoist_jade_emperor_p2": .85, "daoist_iron_guard": 1.1, "daoist_twin_immortals": 1.05, "daoist_xuanwu_p2": .88, "greek_ares_soldier": 1.1, "greek_erinyes_p1": .95, "greek_tartaros_shade": 1.12, "norse_frost_giant": 1.12, "norse_valkyrie": .93}
# 머리가 왼쪽으로 가게 뒤집는 그림
FLIP = {
    (name, "fallen")
    for name in ("greek_fly_harpy", "greek_giant_ant", "greek_stymphalian_bird")
}


def fold(idx, n):
    """숨을 내쉰다: 가슴과 허리에서 n 줄을 빼 윗몸을 내린다. 도트를 다시 만들지 않아 무늬가 지글거리지 않는다"""
    h = len(idx)
    return np.delete(idx, [round(h * t) for t in (.5, .4, .58, .45)[:n]], 0)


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
    lit = LIGHT.get((name, p), LIGHT.get(name))
    if lit is None:
        return im
    im = _hue(name, im)
    if name in TONE:
        was, gain, now = TONE[name]
        a = np.asarray(im).astype(float)
        a[..., :3] = np.clip((a[..., :3] - was) * gain + now, 0, 255)
        return Image.fromarray(a.round().astype(np.uint8))
    r, g, b, a = im.split()
    return Image.merge("RGBA", [*(c.point(lambda v: min(255, round(v * t))) for c, t in zip((r, g, b), np.broadcast_to(lit, 3))), a])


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
        at[p] = (round(x * s) - _stand(name, p, idx, s), round(y * s) - len(idx) + 1)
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


def _stand(name, p, idx, scale):
    """그 자세의 발밑 가로 자리(점)"""
    at = FOOT.get(name, {}).get(p)
    return _foot(idx) if at is None else round(at * scale)


def _foot(idx):
    low = np.where((idx[-max(4, len(idx) // 10):] >= 0).any(0))[0]
    return round((low.min() + low.max()) / 2)


def fallen(name, meta, sheet, lying):
    """쓰러지는 뒷부분. 누운 그림(lying, frames() 가 만든다)이 있으면 그것을 쓰고, 없으면 대기 시트에서 기울어 눕는 그림을 가져온다"""
    if lying:
        return lying
    a, w, h = meta["anims"]["death"], meta["w"], meta["h"]
    out = []
    for i in range(3, len(a["holds"])):
        cell = sheet.crop((i * w, a["row"] * h, (i + 1) * w, (a["row"] + 1) * h))
        x0, y0, x1, y1 = cell.getchannel("A").getbbox()
        out.append((np.asarray(cell.crop((x0, y0, x1, y1))), x0 - meta["root"][0], y0 - meta["root"][1], 2, False))
    return out


def frames(name, idle, k, d, lift=0):
    """→ {동작: [(그림, 발밑에서 왼쪽, 위, 머무는 박자, 닿는 순간)]}. idle: (색 번호 배열, 발밑 가로 자리)
    lift: 떠 있는 몸의 대기 높이. 대기 사이에 나오는 대기 변화도 그만큼 띄워야 튀지 않는다"""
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
        if (name, p) in FLIP:
            idx = idx[:, ::-1]
        art[p] = (idx, idx.shape[1] // 2 if p == "fallen" else _stand(name, p, idx, d.k))
    d.k = old
    art["idle"] = idle
    px = {p: (d.image(idx), foot) for p, (idx, foot) in art.items()}  # 둘레에 한 점이 더 붙는다
    out = {}
    lie = {"lie": drop(name)[1]} if "fallen" in SIZE[name] else {}
    for anim, fs in {**TABLE[name], **lie}.items():
        rows = []
        for p, hold, x, *more in fs:
            up, hit = (more + [0, False][len(more):])[:2]
            im, foot = px[p]
            if up < 0:
                im, up = d.image(fold(art[p][0], -up)), 0
            if anim == "fidget":
                up += lift
            rows.append((im, x - foot - 1, 2 - up - im.shape[0], hold, hit))
        out[anim] = rows
    return out
