"""japanese·norse 캐릭터의 관절. 쓰는 법은 kit.py"""
import math
from bones.kit import *

BONES = {
    "japanese_kappa": man((185, 150), (125, 110), (200, 260), (90, 200, 60, 280, 35, 390), (270, 150, 310, 250, 330, 390), ((145, 290), (250, 290)), ((130, 400), (240, 360)), ((160, 520), (260, 510)), robe=False),
    "japanese_tatami_monster": man((140, 85), (140, 40), (140, 270), (75, 110, 40, 190, 45, 290), (185, 110, 205, 200, 220, 300), ((100, 310), (175, 310)), ((80, 430), (175, 430)), ((45, 590), (195, 590)), robe=False),
    "japanese_tennyo": man((185, 125), (185, 80), (185, 270), (130, 160, 120, 230, 180, 240), (240, 160, 255, 230, 195, 240), robe=True, still=True,
                           add=[dict(name="c1", role="cloth", a=(110, 180), b=(30, 80), r=40, z=-3), dict(name="c2", role="cloth", a=(250, 180), b=(330, 90), r=45, z=-3), dict(name="c3", role="cloth", a=(270, 240), b=(370, 380), r=40, z=-3)]),
    "japanese_yuki_onna": man((195, 95), (200, 45), (200, 260), (145, 130, 165, 190, 240, 185), (235, 125, 280, 130, 305, 80), robe=True, still=True,
                              add=[dict(name="c1", role="cloth", a=(130, 250), b=(30, 330), r=40, z=1), dict(name="c2", role="cloth", a=(300, 160), b=(310, 330), r=35, z=1), dict(name="c3", role="cloth", a=(120, 90), b=(60, 200), r=40, z=-3)]),
    "norse_runestone_golem": man((180, 200), (180, 110), (180, 400), (90, 240, 70, 350, 160, 580), (270, 250, 300, 310, 315, 440), ((140, 430), (215, 430)), ((80, 510), (240, 500)), ((55, 600), (270, 600)), robe=False, heavy=.7),
    "norse_surtr_p2": man((175, 120), (175, 70), (180, 330), (100, 160, 50, 210, 45, 220), (255, 160, 285, 230, 290, 310), ((140, 350), (215, 350)), ((130, 460), (220, 460)), ((110, 580), (240, 580)), robe=False, heavy=.75, long=True, hold={"foreA": [((35, 0), (45, 230), 28), ((45, 230), (80, 610), 48)]}),
    "japanese_ushi_oni": rig((260, 250, 280, 380, 95), head(280, 200, 290, 100, 85), arm(150, 280, 140, 370, 150, 480, 45, z=2), arm(340, 330, 340, 430, 320, 580, 42, z=3, swing=.5), leg(90, 420, 80, 500, 75, 590, 20, z=-2), leg(230, 430, 225, 510, 240, 580, 20, z=-2), leg(400, 380, 420, 480, 440, 590, 20, z=-2), limb(400, 370, 430, 380, 14), tail(70, 330, 30, 420, 40), strike="arm1", bend=.7),
    "norse_fenrir_cub": rig((200, 280, 170, 380, 95), head(200, 240, 200, 90, 95), leg(135, 380, 140, 490, 150, 600, 30), leg(245, 380, 245, 490, 265, 600, 30), leg(60, 380, 50, 480, 45, 585, 24, z=-2), tail(40, 400, 15, 470, 22)),
    "norse_fenrir_cub_p1": rig((240, 260, 170, 380, 95), head(245, 230, 250, 110, 95), arm(160, 340, 200, 420, 240, 510, 32), arm(310, 340, 360, 400, 360, 490, 30, z=4), leg(110, 390, 110, 480, 85, 610, 26), leg(200, 440, 205, 510, 230, 580, 22), tail(80, 330, 40, 280, 35)),
    "norse_garmr": rig((110, 230, 130, 370, 90), head(120, 200, 125, 90, 80), leg(65, 380, 75, 480, 75, 585, 30), leg(170, 380, 180, 480, 185, 590, 30), leg(235, 380, 245, 480, 270, 580, 24, z=-2)),
    "norse_hrimfaxi_rider": rig((230, 230, 130, 360, 70), head(230, 210, 260, 110, 55), limb(240, 310, 260, 390, 26, z=2), limb(290, 290, 335, 360, 26), leg(80, 380, 75, 480, 75, 590, 26), leg(150, 410, 140, 480, 170, 570, 20), tail(50, 380, 30, 480, 30), ground(220, 480, 330, 560, 45), bend=.7),
    "norse_ice_wolf": rig((115, 200, 115, 390, 95), head(115, 170, 115, 40, 80), leg(60, 400, 65, 490, 65, 600, 28), leg(165, 400, 170, 490, 180, 600, 28)),
    "norse_skoll": rig((110, 230, 170, 370, 85), head(130, 180, 200, 70, 75), leg(80, 390, 95, 490, 85, 590, 28), leg(170, 420, 140, 510, 140, 600, 28), leg(280, 390, 285, 480, 305, 590, 24, z=-2), tail(285, 360, 300, 240, 32)),
    "norse_nidhogg_scale": rig((180, 340, 130, 480, 95), spine((210, 330, 55), (150, 200, 48), (130, 100, 40)), head(140, 100, 240, 45, 45, up=TOP), leg(60, 480, 70, 530, 80, 595, 28), leg(270, 500, 290, 550, 320, 580, 25), tail(300, 380, 330, 460, 35)),
    "norse_valkyrie": rig((205, 230, 200, 400, 55), head(203, 200, 203, 160, 34), arm(165, 210, 130, 230, 115, 190, 16, hold=[((55, 0), (155, 310), 9), ((85, 80), (85, 120), 16)]), head(260, 370, 335, 260, 48, z=2, swing=.6), wing(160, 330, 50, 230, 80), wing(280, 200, 350, 100, 60), limb(260, 420, 320, 520, 28, z=1), limb(320, 410, 340, 470, 22), leg(105, 430, 90, 520, 60, 620, 26), leg(180, 460, 140, 520, 145, 600, 22), tail(90, 410, 30, 470, 32), long=True, bend=.6),
    "japanese_dragon_serpent": rig((180, 360, 250, 470, 70), spine((230, 350, 55), (245, 260, 50), (180, 180, 45)), head(180, 160, 230, 100, 85, up=TOP), arm(270, 320, 310, 320, 340, 250, 18, z=2, up=("spine", 0)), tail(120, 520, 100, 580, 40), limb(380, 410, 420, 470, 28), still=True),
    "japanese_yamata_no_orochi": rig((195, 430, 195, 570, 60), spine((195, 430, 55), (175, 320, 65), (160, 230, 75)), head(130, 90, 170, 25, 38, up=TOP), head(195, 80, 220, 35, 30, up=TOP, z=2.5), head(200, 160, 265, 100, 36, up=TOP), head(205, 220, 265, 160, 36, up=TOP, z=3.2), head(210, 250, 270, 225, 32, up=TOP, z=3.4), head(110, 200, 150, 130, 45, up=TOP, z=4), head(110, 260, 150, 220, 42, up=TOP, z=5), ground(60, 560, 330, 580, 50), still=True),
    "norse_garlarr_snake": rig((170, 400, 170, 540, 100), spine((210, 360, 50), (190, 260, 48), (75, 170, 45), (75, 90, 42)), head(80, 90, 200, 50, 62, up=TOP), still=True),
    "norse_jormungandr": rig((185, 330, 185, 560, 160), spine((190, 260, 130), (190, 200, 100)), head(190, 120, 190, 180, 95, up=TOP), still=True, heavy=.7),
    "norse_jormungandr_p1": rig((185, 330, 185, 560, 160), spine((190, 270, 130), (190, 200, 100)), head(180, 110, 185, 220, 100, up=TOP), still=True, heavy=.7),
    "norse_jormungandr_p2": rig((185, 350, 185, 560, 160), spine((190, 300, 130), (190, 230, 110)), head(185, 230, 185, 60, 105, up=TOP), still=True, heavy=.7),
    "norse_jormungandr_shard": rig((170, 440, 210, 560, 110), spine((230, 400, 60), (170, 270, 58), (90, 150, 55), (170, 60, 55)), head(210, 100, 280, 170, 78, up=TOP), still=True),
    "norse_jormungandr_shard_p1": rig((170, 350, 210, 450, 110), spine((230, 330, 60), (170, 230, 58), (150, 130, 50)), head(160, 100, 100, 60, 58, up=TOP), head(200, 100, 280, 55, 58, up=TOP), still=True),
    "norse_lindworm_spawn": man((165, 135), (178, 50), (172, 330), (185, 200, 190, 250, 245, 300), (280, 210, 292, 265, 315, 335), robe=True, still=True, trunk=((215, 175), (170, 330), 72)),
    "norse_nidhogg_larva": rig((90, 400, 180, 490, 55), spine((90, 370, 45), (150, 270, 45), (215, 200, 40), (165, 100, 32)), head(165, 60, 235, 75, 42, up=TOP), wing(150, 215, 60, 200, 45, up=("spine", 1)), arm(200, 230, 200, 260, 210, 290, 14, up=("spine", 1)), tail(290, 460, 340, 560, 40), still=True),
    "japanese_foxfire": rig((170, 250, 175, 420, 100), head(172, 240, 175, 60, 75), cloth(60, 360, 55, 250, 35, z=1), cloth(60, 440, 45, 520, 45), cloth(290, 420, 300, 500, 55), cloth(200, 480, 190, 600, 50), still=True),
    "japanese_ittan_momen": rig((175, 110, 170, 340, 50), head(195, 90, 210, 30, 38), arm(140, 105, 80, 170, 60, 250, 32), arm(215, 190, 250, 215, 290, 240, 22, z=4), cloth(110, 350, 30, 460, 45, z=1), cloth(110, 460, 180, 600, 55), cloth(210, 390, 280, 460, 25), cloth(210, 440, 290, 520, 25), still=True),
    "norse_urdr_spider": rig((295, 60, 295, 170, 60), head(295, 140, 295, 190, 50), limb(200, 140, 140, 80, 18, z=-1, hold=[((200, 140), (140, 80), 16), ((140, 80), (20, 380), 18)]), limb(200, 160, 130, 110, 18, z=-2, hold=[((200, 160), (130, 110), 16), ((130, 110), (75, 440), 18)]), limb(210, 190, 165, 230, 18, z=2, hold=[((210, 190), (165, 230), 16), ((165, 230), (170, 490), 18)]), limb(390, 140, 450, 80, 18, z=-1, hold=[((390, 140), (450, 80), 16), ((450, 80), (570, 380), 18)]), limb(390, 160, 470, 110, 18, z=-2, hold=[((390, 160), (470, 110), 16), ((470, 110), (520, 440), 18)]), limb(370, 190, 430, 200, 18, z=2, hold=[((370, 190), (430, 200), 16), ((430, 200), (455, 310), 18), ((455, 310), (415, 490), 20)]), limb(245, 210, 250, 260, 10, z=2), limb(345, 210, 340, 260, 10, z=2)),
}
for v in ("p1", "p2"):  # 목이 늘어도 몸은 같다
    BONES[f"japanese_yamata_no_orochi_{v}"] = rig((205, 420, 205, 560, 60), spine((205, 420, 55), (180, 320, 65), (165, 230, 75)), head(130, 90, 160, 30, 38, up=TOP), head(195, 80, 220, 35, 30, up=TOP, z=2.5), head(200, 150, 250, 95, 36, up=TOP), head(215, 190, 320, 150, 36, up=TOP, z=3.2),
        head(210, 240, 265, 220, 32, up=TOP, z=3.4), head(110, 190, 150, 120, 45, up=TOP, z=4), head(110, 250, 145, 220, 42, up=TOP, z=5), head(100, 180, 40, 130, 40, up=TOP, z=2), ground(60, 560, 320, 580, 50), still=True)
# 후광·불길·왕좌·바위가 몸 뒤에 있다
for n in """japanese_raijin japanese_raijin_p1 japanese_raijin_p2 japanese_jorogumo japanese_shuten_doji_p2""".split():
    BONES.setdefault(n, {})["aura"] = True
# 받침·왕좌·배·구름에 붙어 있어 다리를 나누지 않는다
for n in """japanese_jorogumo""".split():
    BONES.setdefault(n, {}).update(robe=True, still=True, bend=.55)

# --- 자세 인식 위에 덮는 값: 손에 든 것, 날개, 가려진 손 ---
def oval(x, y, rx, ry, lean=0, n=20):
    """방패·부채: 기울어진 타원 다각형"""
    c, s = math.cos(math.radians(lean)), math.sin(math.radians(lean))
    pts = [(rx * math.cos(i / n * math.tau), ry * math.sin(i / n * math.tau)) for i in range(n)]
    return [(x + u * c - v * s, y + u * s + v * c) for u, v in pts]


def more(name, **o):
    BONES.setdefault(name, {}).update(o)


more("japanese_samurai_ghost", hold={"foreA": [((14, 292), (98, 352), 13), ((98, 352), (195, 438), 13), ((195, 435), (275, 480), 10)]})
more("japanese_invincible_ronin", hold={"foreA": [((5, 260), (52, 340), 12), ((52, 340), (115, 432), 11), ((115, 432), (225, 565), 10)], "thighA": [((12, 440), (78, 382), 11)]})
more("japanese_shuten_doji_p1", add=[dict(name="smoke", role="cloth", a=(180, 175), b=(300, 90), r=30, z=1, hold=[((225, 160), (300, 90), 28), ((300, 180), (325, 215), 28)])])
more("japanese_tengu", at={"right_hand_joint": (85, 290)}, hold={"foreA": [((45, 105), (60, 215), 17), ((60, 215), (98, 350), 15), ((98, 350), (152, 605), 12)]}, each={"foreB": dict(cut=[oval(268, 352, 42, 42), [(300, 335), (362, 325), (366, 350), (300, 360)]])},
     add=[dict(name="wingA", role="wing", a=(170, 170), b=(70, 90), r=80, z=-3), dict(name="wingB", role="wing", a=(300, 170), b=(385, 110), r=80, z=-3), dict(name="plume", role="tail", a=(310, 400), b=(350, 480), r=40, z=-2.5)])
more("japanese_hannya", hold={"foreB": [((350, 5), (330, 160), 16), ((330, 160), (296, 480), 9), ((296, 480), (265, 615), 14)], "skirt": [((288, 607), (325, 610), 11)]})
more("norse_raven_scout", hold={"foreB": [((315, 25), (325, 80), 30), ((310, 90), (300, 250), 13), ((300, 250), (262, 580), 11)]},
     add=[dict(name="wingA", role="wing", a=(125, 130), b=(50, 330), r=70, z=-3)])
more("norse_lindworm_spawn", add=[dict(name="wingA", role="wing", a=(165, 195), b=(60, 230), r=70, z=-3), dict(name="wingB", role="wing", a=(285, 190), b=(312, 120), r=40, z=-3)])
AXES = {"norse_berserker": ((15, 228), (305, 372), (165, 360), (318, 222), (272, 350), (190, 590)), "norse_jotun_soldier": ((3, 213), (305, 368), (165, 355), (315, 215), (272, 345), (185, 590))}
for n, (a, b, c, d, e, f) in AXES.items():
    x, y = c
    more(n, hold={"foreA": [(a, b, 12)], "foreB": [(d, e, 12)], "shinB": [((222, 505), f, 12)]},
         each={"foreA": dict(cut=[[(x, y), (x + 50, y + 5), (x + 110, y - 25), (x + 145, y - 10), (x + 142, y + 100), (x + 90, y + 90), (x + 45, y + 65)]]), "foreB": dict(swing=.4), "armB": dict(swing=.5)})
more("norse_dark_elf", at={"left_forearm_joint": (228, 185), "left_hand_joint": (252, 262)}, hold={"foreA": [((8, 243), (75, 325), 13), ((75, 325), (180, 412), 13), ((180, 412), (285, 497), 20)]}, each={"foreB": dict(cut=[oval(257, 264, 50, 115)])})
more("norse_draugr", at={"left_forearm_joint": (205, 200), "left_hand_joint": (240, 285)}, hold={"foreA": [((8, 272), (50, 325), 15), ((32, 348), (72, 300), 14), ((50, 325), (247, 520), 19)]}, each={"foreB": dict(cut=[oval(248, 283, 42, 104, -8)])})
more("norse_einherjar_ghost", at={"right_hand_joint": (88, 285)}, hold={"foreB": [((318, 5), (305, 110), 17), ((305, 110), (255, 592), 11)], "footB": [((262, 614), (284, 616), 10)]}, trunk=((175, 130), (182, 298), 38),
     each={"armA": dict(swing=.5), "foreA": dict(swing=.5, cut=[oval(84, 297, 86, 111)])})
more("norse_fjorgynn", at={"right_forearm_joint": (68, 270), "right_hand_joint": (80, 370), "left_leg_joint": (260, 445), "left_foot_joint": (268, 605)}, heavy=.75,
     hold={"foreA": [((12, 285), (95, 385), 13), ((95, 385), (225, 530), 13)], "footB": [((292, 600), (312, 630), 18)]}, each={"armA": dict(swing=.66), "foreA": dict(swing=.75, cut=[[(235, 492), (278, 478), (324, 515), (322, 552), (285, 570), (262, 625), (228, 640), (168, 588), (200, 540)]])})
for n in ("norse_fjorgynn_p1", "norse_fjorgynn_p2"):  # 두 손으로 치켜든 망치는 머리에 가까운 손이 내리친다
    more(n, strike="armB", heavy=.75, hold={"foreB": [((38, 15), (270, 112), 13)]}, each={"foreB": dict(b=(300, 125), cut=[[(262, 58), (300, 45), (355, 65), (355, 195), (330, 205), (262, 200)]])})
more("norse_surtr", hold={"foreB": [((338, 130), (326, 265), 17), ((280, 270), (368, 278), 14), ((322, 285), (304, 545), 30), ((304, 545), (294, 612), 18)], "skirt": [((250, 230), (266, 300), 13)]}, strike="armB",
     each={n: dict(z=2.5 + i / 10, keep=[[(240, 205), (262, 222), (284, 262), (284, 420), (240, 420)]], **k) for i, (n, k) in enumerate({"armB": dict(swing=.65), "foreB": dict(b=(255, 330), swing=.75)}.items())})
BONES["norse_surtr_p1"] = man((195, 105), (190, 45), (195, 320), (118, 145, 85, 210, 50, 185), (265, 125, 305, 210, 312, 325), ((155, 340), (235, 340)), ((140, 460), (240, 465)), ((120, 595), (248, 585)), robe=False, heavy=.75, long=True,
                              hold={"foreA": [((38, 65), (48, 225), 24), ((5, 225), (105, 230), 14), ((52, 240), (60, 400), 48), ((60, 400), (88, 625), 30)]}, each={"foreA": dict(b=(72, 330))}, face=dict(eyes=[(178, 43, 6), (204, 43, 6)], mouth=(191, 72, 9)))
for n in ("norse_surtr_p1", "norse_surtr_p2"):
    more(n, add=[dict(name="cape", role="cloth", a=(275, 300), b=(335, 500), r=42, z=-3)])
BOW = [((0, 115), (32, 225), 11), ((32, 225), (112, 325), 11), ((112, 325), (165, 375), 11), ((165, 375), (230, 415), 11), ((230, 415), (320, 445), 11), ((320, 445), (380, 502), 11)]
# 옷자락 앞을 활이 가로지른다: skirt 는 빈자리를 메우지 않으므로 땅에 붙은 cloth 로 바꾼다
GOWN = dict(name="gown", role="cloth", up="root", a=(205, 330), b=(205, 545), r=105, z=-1, swing=0)
more("norse_vanir_elf", hold={"foreA": BOW + [((0, 115), (100, 210), 6), ((100, 210), (380, 500), 6)]}, strike="armB", drop=["skirt"], add=[GOWN])
# 빛나는 활에는 화살이 걸려 있다: 한 덩어리로 든다
more("norse_vanir_elf_p1", hold={"foreA": [(a, b, 18) for a, b, _ in BOW] + [((0, 115), (50, 165), 13), ((50, 165), (225, 270), 11), ((205, 285), (380, 500), 13), ((232, 262), (120, 385), 20), ((120, 385), (10, 510), 36)]}, strike="armB",
     each={"armA": dict(swing=.3), "foreA": dict(swing=.4)}, drop=["skirt"], add=[{**GOWN, "r": 80}])
more("norse_modgud_p1", hold={"foreB": [((255, 362), (325, 330), 12), ((290, 335), (398, 605), 16)]}, strike="armB")
more("japanese_koropokkuru", add=[dict(name="leaf", role="cloth", a=(35, 540), b=(95, 250), r=30, z=-3, hold=[((80, 265), (30, 565), 16)], cut=[[(-5, -5), (390, -5), (390, 295), (248, 292), (235, 250), (150, 252), (145, 300), (60, 280), (-5, 270)]])])
more("japanese_azuki_washer", each={"foreA": dict(cut=[[(5, 110), (25, 70), (60, 48), (105, 52), (140, 110), (146, 130), (132, 225), (20, 232), (0, 200)]], swing=.4), "armA": dict(swing=.45)})
more("japanese_hone_onna", at={"right_forearm_joint": (28, 205), "right_hand_joint": (165, 208), "left_forearm_joint": (165, 238), "left_hand_joint": (197, 312)}, hold={"foreA": [((30, 203), (120, 200), 13), ((120, 200), (182, 216), 10)]}, each={"armB": dict(swing=0)})
more("japanese_oni", hold={"foreB": [((285, 185), (270, 370), 17), ((270, 370), (252, 565), 27)], "footB": [((195, 612), (272, 612), 17)]})
more("japanese_iwato_guardian", at={"right_hand_joint": (122, 312)}, hold={"foreA": [((112, 300), (170, 405), 12), ((172, 405), (172, 405), 20)], "foreB": [((285, 225), (285, 268), 16)]},
     each={"armB": dict(swing=.6), "foreB": dict(swing=.4, cut=[oval(285, 157, 46, 66)]), "armA": dict(swing=.6)}, add=[dict(name="hair", role="cloth", a=(145, 60), b=(65, 190), r=32, z=-2), {**GOWN, "a": (165, 340), "b": (165, 550), "r": 110}], drop=["skirt"])
more("japanese_nureriyon", at={"right_forearm_joint": (30, 265), "right_hand_joint": (112, 318)}, hold={"foreA": [((80, 300), (165, 345), 20)]})
more("japanese_susanoo_blade", add=[dict(name="scarf", role="cloth", a=(135, 185), b=(20, 130), r=32, z=-3)])
more("japanese_yamamba", hold={"foreB": [((305, 40), (290, 260), 18), ((290, 260), (258, 545), 11)]}, add=[dict(name="mane", role="cloth", a=(150, 60), b=(60, 140), r=45, z=2)])
more("japanese_raijin_p2", hold={"foreA": [((0, 270), (50, 365), 13), ((50, 365), (88, 442), 13)], "foreB": [((325, 345), (402, 445), 17)]})
CUP = {"armA": dict(swing=.35), "foreA": dict(swing=.35)}  # 잔을 든 팔은 가슴 앞에 두고 빈손으로 친다
more("japanese_shuten_doji", at={"right_hand_joint": (120, 225)}, hold={"foreA": [((85, 238), (148, 222), 30), ((140, 182), (142, 250), 24)]}, strike="armB", each=CUP)
more("japanese_shuten_doji_p1", at={"right_hand_joint": (145, 225)}, hold={"foreA": [((105, 240), (168, 222), 28), ((163, 182), (165, 245), 23)]}, strike="armB", each=CUP)
more("japanese_shuten_doji_p2", hold={"foreA": [((110, 340), (152, 365), 16), ((97, 400), (99, 402), 40)]})
more("norse_bone_archer", hold={"foreB": [((255, 5), (292, 120), 20), ((292, 120), (312, 240), 28), ((275, 260), (280, 285), 20), ((285, 320), (285, 385), 28), ((275, 390), (212, 492), 18)]},
     each={"armA": dict(keep=[[(35, 25), (115, 25), (122, 95), (95, 135), (62, 112)]])})
# 곤봉은 팔뚝과 반대로 서 있다: 팔뚝 뼈를 곤봉 쪽으로 눕혀야 치켜들고 내리칠 때 앞으로 나간다
more("norse_frost_giant", each={"foreA": dict(a=(113, 178), b=(55, 60))}, hold={"foreA": [((118, 262), (92, 195), 17), ((92, 195), (75, 130), 24), ((75, 110), (40, 40), 46)]})
more("norse_night_hag", hold={"foreB": [((310, 30), (290, 110), 46), ((305, 120), (300, 210), 24), ((300, 210), (290, 330), 13), ((290, 330), (278, 588), 13)]})
more("norse_ragnarok_herald", add=[dict(name="flagA", role="cloth", a=(110, 60), b=(55, 300), r=45, z=-3), dict(name="flagB", role="cloth", a=(260, 260), b=(330, 400), r=32, z=-3)])
more("norse_runestone_golem", trunk=((180, 200), (180, 360), 78))
more("norse_volva_witch", hold={"foreA": [((165, 280), (12, 495), 10), ((165, 278), (165, 278), 24)], "foreB": [((305, 25), (292, 200), 18), ((292, 200), (268, 610), 11)]}, each={"foreA": dict(swing=.5), "armA": dict(swing=.5)}, at={"right_hand_joint": (160, 278)})
more("norse_norn", hold={"foreA": [((215, 195), (150, 300), 10), ((150, 300), (8, 500), 9), ((150, 298), (150, 298), 22)], "skirt": [((88, 272), (45, 410), 6)]}, each={"skirt": dict(cut=[[(60, 250), (98, 255), (122, 296), (130, 305), (42, 430), (28, 440)]])}, at={"right_hand_joint": (150, 298)})
more("norse_modgud_p1", at={"right_forearm_joint": (165, 225), "right_hand_joint": (250, 270)}, add=[dict(name="wisp", role="cloth", a=(130, 185), b=(20, 40), r=28, z=-3)])
# 머리 뒤로 감긴 몸도 머리와 함께 움직인다. 관절 원이 몸 너비를 덮어 이음매가 벌어지지 않는다
for v, chin in ("", 215), ("_p1", 292), ("_p2", 290):
    coil = [(-5, -5), (395, -5), (395, 228), (242, 228), (242, chin), (138, chin), (138, 228), (-5, 228)]
    b = next(b for b in BONES["norse_jormungandr" + v]["bones"] if b["role"] == "head")
    b.update(a=(188, 215), b=(188, 70), r=165, cut=[coil])
# 손끝과 소매가 다리·옷자락에 남지 않게 아래팔로 옮긴다
for n, a, b in (
    ("japanese_chaos_tengu", [((65, 235), (92, 300), 22)], [((248, 262), (262, 322), 16)]),
    ("japanese_hannya", [((128, 318), (145, 358), 14), ((95, 320), (90, 440), 38)], []),
    ("japanese_nureriyon", [((42, 285), (44, 368), 36)], [((212, 350), (213, 412), 13)]),
    ("japanese_oni", [((35, 310), (50, 362), 28)], []),
    ("japanese_raijin", [((40, 350), (38, 380), 22)], []),
    ("japanese_raijin_p1", [((45, 355), (46, 357), 52)], [((330, 355), (331, 357), 48)]),
    ("japanese_ronin_ghost", [((44, 300), (55, 355), 15)], []),
    ("japanese_samurai_ghost", [], [((218, 298), (230, 350), 15)]),
    ("japanese_shuten_doji", [], [((260, 335), (268, 405), 22)]),
    ("japanese_susanoo_blade", [((140, 215), (145, 280), 18)], []),
    ("japanese_tatami_monster", [((42, 288), (50, 330), 17)], []),
    ("japanese_yamabiko", [((57, 312), (75, 368), 14)], []),
    ("japanese_yamabushi_ghost", [((82, 285), (118, 292), 30), ((45, 292), (70, 296), 14)], [((222, 280), (235, 332), 14)]),
    ("japanese_yamamba", [((64, 285), (84, 372), 19)], []),
    ("norse_berserker", [((122, 250), (130, 295), 20)], []),
    ("norse_jotun_soldier", [((118, 245), (132, 295), 20)], []),
    ("norse_frost_wight", [((80, 272), (95, 322), 30)], []),
    ("norse_troll_warrior", [((40, 330), (42, 425), 32)], []),
    ("norse_vanir_elf", [((122, 300), (133, 342), 17)], []),
    ("norse_vanir_elf_p1", [((122, 300), (133, 342), 17)], []),
):
    hold = BONES.setdefault(n, {}).setdefault("hold", {})
    for part, lines in ("foreA", a), ("foreB", b):
        if lines:
            hold[part] = hold.get(part, []) + lines
# 왼팔을 치켜들 때 얼굴을 덮지 않게 머리 뒤로 지나간다
for n in """japanese_azuki_washer japanese_chaos_tengu japanese_hannya japanese_hone_onna japanese_invincible_ronin japanese_iwato_guardian japanese_kappa japanese_koropokkuru japanese_nureriyon japanese_oni
japanese_raijin japanese_raijin_p1 japanese_raijin_p2 japanese_ronin_ghost japanese_samurai_ghost japanese_shuten_doji_p2 japanese_susanoo_blade japanese_tatami_monster japanese_tengu japanese_yamabiko japanese_yamabushi_ghost japanese_yamamba japanese_yasha
norse_berserker norse_bone_archer norse_dark_elf norse_draugr norse_einherjar_ghost norse_fjorgynn norse_frost_giant norse_frost_wight norse_jotun_soldier norse_modgud norse_night_hag norse_norn norse_raven_scout
norse_surtr norse_surtr_p1 norse_troll_warrior norse_vanir_elf norse_vanir_elf_p1""".split():
    each = BONES.setdefault(n, {}).setdefault("each", {})
    for part, z in ("armA", 2.4), ("foreA", 2.6):
        each[part] = {**each.get(part, {}), "z": z}
