"""buddhist·daoist 캐릭터의 관절. 쓰는 법은 kit.py"""
import math
from bones.kit import *

BONES = {
    "buddhist_acalanatha_p1": man((150, 190), (150, 150), (150, 330), (78, 205, 52, 270, 50, 365), (222, 205, 258, 275, 258, 370), ((115, 360), (188, 360)), ((100, 470), (205, 470)), ((95, 590), (205, 590)), aura=True, hold={"foreB": [((295, 335), (128, 580), 15)]}),
    "buddhist_acalanatha_p2": man((200, 185), (197, 140), (195, 330), (125, 180, 95, 120, 185, 35), (270, 180, 290, 110, 215, 30), ((155, 360), (235, 360)), ((145, 480), (255, 480)), ((125, 590), (265, 590)), aura=True, hold={"foreA": [((0, 115), (245, 8), 17)]}),
    "daoist_crimson_immortal": man((185, 155), (185, 115), (190, 270), (160, 170, 105, 185, 80, 130), (215, 175, 240, 220, 290, 260), robe=True),
    "daoist_eastern_king_p1": man((190, 165), (190, 110), (190, 300), (130, 190, 95, 235, 60, 150), (255, 190, 300, 240, 340, 180), robe=True, aura=True),
    "daoist_eastern_king_p2": man((160, 165), (160, 130), (150, 310), (105, 190, 70, 235, 45, 150), (225, 190, 270, 240, 300, 190), robe=True, aura=True),
    "daoist_immortal_sprite": man((225, 95), (225, 60), (230, 250), (165, 130, 180, 190, 245, 215), (250, 130, 275, 180, 320, 160), robe=True),
    "daoist_nine_dragon": man((180, 170), (180, 140), (190, 280), (120, 210, 100, 290, 165, 290), (225, 210, 260, 260, 280, 200), robe=True, aura=True),
    "daoist_river_spirit": man((190, 130), (185, 95), (190, 300), (125, 170, 130, 250, 230, 245), (240, 160, 255, 230, 240, 250), robe=True, hold={"foreA": [((275, 165), (190, 300), 7)]}),
    "daoist_wind_sprite": man((245, 220), (235, 180), (225, 350), (205, 240, 180, 310, 150, 370), (265, 240, 270, 280, 300, 220), robe=True, add=[dict(name="c1", role="cloth", a=(130, 260), b=(60, 120), r=60, z=-3), dict(name="c2", role="cloth", a=(130, 460), b=(40, 590), r=55, z=-3)]),
    "daoist_xuanwu_p1": man((215, 110), (215, 65), (215, 370), (130, 160, 95, 240, 105, 335), (300, 160, 330, 240, 325, 330), ((175, 400), (255, 400)), ((150, 480), (265, 480)), ((135, 590), (265, 580)), aura=True, robe=False, heavy=.75, hold={"foreA": [((120, 340), (245, 515), 15)]}),
    "daoist_xuanwu_p2": man((205, 155), (205, 110), (205, 370), (125, 170, 90, 260, 115, 345), (285, 170, 315, 250, 310, 340), ((160, 400), (245, 400)), ((140, 480), (250, 480)), ((125, 590), (250, 580)), aura=True, robe=False, heavy=.75, hold={"foreA": [((120, 345), (240, 530), 15)]},
                              add=[dict(name="sn1", role="tail", a=(70, 215), b=(60, 100), r=40, z=6), dict(name="sn2", role="tail", a=(330, 215), b=(345, 110), r=40, z=6)]),
    "buddhist_sky_beast": rig((235, 200, 190, 420, 70), head(235, 175, 240, 50, 78), arm(150, 240, 165, 330, 270, 410, 28), arm(290, 250, 330, 340, 325, 430, 25, z=4), tail(90, 380, 40, 250, 45), skirt(190, 430, 70)),
    "daoist_black_tortoise": rig((170, 250, 170, 450, 110), head(258, 340, 275, 190, 36), leg(175, 470, 170, 540, 160, 600, 34), leg(60, 470, 45, 540, 35, 595, 30), leg(285, 470, 300, 540, 325, 600, 30), tail(270, 260, 330, 325, 20, z=2), heavy=.6),
    "daoist_celestial_lion": rig((200, 230, 200, 390, 100), head(200, 200, 200, 60, 85), leg(125, 380, 125, 490, 115, 590, 32), leg(220, 390, 215, 500, 205, 600, 32), leg(310, 390, 315, 500, 330, 610, 24), tail(345, 390, 385, 490, 14), aura=True),
    "daoist_cloud_beast": rig((110, 260, 250, 400, 70), head(115, 210, 205, 110, 62), limb(60, 320, 50, 430, 26, z=2), limb(130, 330, 115, 440, 26, z=3), leg(280, 400, 300, 490, 290, 610, 28), leg(180, 420, 190, 500, 150, 595, 22), tail(285, 330, 370, 260, 40), bend=.7),
    "daoist_fire_salamander": rig((240, 290, 170, 460, 75), head(245, 280, 245, 180, 55), leg(180, 440, 200, 520, 225, 590, 27), leg(290, 430, 300, 500, 325, 560, 25), leg(90, 490, 100, 570, 95, 620, 27), tail(60, 490, 90, 250, 45)),
    "daoist_white_tiger": rig((160, 230, 190, 400, 90), head(165, 180, 165, 70, 82), arm(110, 300, 110, 410, 140, 500, 38, z=2, swing=.35), arm(240, 300, 215, 360, 215, 420, 36, z=3), leg(290, 350, 290, 470, 310, 580, 27), tail(310, 350, 310, 230, 22), ground(60, 580, 300, 610, 45), strike="arm3", bend=.6),
    "daoist_vermilion_bird": rig((200, 230, 170, 340, 60), head(185, 220, 175, 110, 46), wing(95, 190, 40, 380, 50, z=2), wing(265, 210, 260, 320, 38), tail(90, 430, 200, 540, 60), aura=True),
    "daoist_earth_dragon": rig((70, 330, 170, 430, 55), spine((80, 310, 60), (150, 215, 55), (115, 110, 45), (140, 40, 42)), head(150, 50, 235, 140, 48, up=TOP), arm(170, 230, 110, 290, 210, 330, 24, up=("spine", 0)), still=True),
}
# 후광·불길·왕좌·바위가 몸 뒤에 있다
for n in """buddhist_acalanatha buddhist_agni_buddha buddhist_ashura_warrior buddhist_asura_king buddhist_deva_soldier buddhist_dharma_general buddhist_guanyin_p2 buddhist_hell_guardian buddhist_ksitigarbha buddhist_mahavairocana buddhist_mahavairocana_p1 buddhist_mahavairocana_p2 buddhist_naga_king buddhist_naga_spawn buddhist_vaisravana buddhist_vajrapani buddhist_virudhaka buddhist_wrathful_spirit buddhist_yama daoist_jade_emperor daoist_jade_emperor_p1""".split():
    BONES.setdefault(n, {})["aura"] = True
# 받침·왕좌·배·구름에 붙어 있어 다리를 나누지 않는다
for n in """buddhist_agni_buddha buddhist_asura_king buddhist_dharma_general buddhist_hell_guardian buddhist_ksitigarbha buddhist_mahavairocana buddhist_vajrapani buddhist_wrathful_spirit buddhist_yama daoist_jade_emperor buddhist_mahoraga buddhist_naga_king buddhist_naga_spawn""".split():
    BONES.setdefault(n, {}).update(robe=True, still=True, bend=.55)


def fix(name, **k):
    """이미 있는 항목에 덧붙인다. hold·each·at 은 뼈마다 합친다"""
    o = BONES.setdefault(name, {})
    for a, v in k.items():
        if isinstance(v, dict):
            d = dict(o.get(a, {}))
            for n, w in v.items():
                d[n] = {**d.get(n, {}), **w} if isinstance(w, dict) else w
            o[a] = d
        else:
            o[a] = v


def sleeves(name, A=None, B=None, arm=.4, fore=.2, **k):
    """늘어진 소매(다각형)를 아래팔에 통째로 붙인다. 아래팔을 조금만 돌려 소매가 아래로 드리운 채 팔이 들린다"""
    fix(name, each={"arm" + n: dict(swing=arm) for n, p in (("A", A), ("B", B)) if p} | {"fore" + n: dict(swing=fore, cut=[p]) for n, p in (("A", A), ("B", B)) if p})
    fix(name, **k)


def face(*p):
    """머리 다각형을 조금 키운다. 머리카락·관이 뒤에 남지 않게"""
    x, y = sum(a for a, _ in p) / len(p), sum(b for _, b in p) / len(p)
    return [[(x + (a - x) * 1.16, y + (b - y) * 1.12) for a, b in p]]


def seat(y, r=150):
    """받침대·왕좌: y 아래는 모두 옷자락 조각이 되고, 허리 둘레를 넓게 겹쳐 틈이 벌어지지 않는다"""
    return dict(r=r, cut=[[(0, y), (450, y), (450, 640), (0, 640)]])


def stuck(name, up, z, hold=(), cut=(), a=(0, 0), b=(0, 0), r=1):
    """up 뼈에 못 박힌 물건"""
    return dict(name=name, role="ground", up=up, z=z, a=a, b=b, r=r, hold=list(hold), cut=list(cut))


def under(x1, y1, x2, y2, r, **k):
    """옷자락 가운데 앞의 무기·소매에 가려진 곳. 옷자락과 함께 움직이고 뒤가 메워진다"""
    return dict(name="under", role="cloth", up="skirt", a=(x1, y1), b=(x2, y2), r=r, z=-.9, swing=0, **k)


# 후광·불길 앞의 머리: trunk 를 머리까지 올리면 머리가 비킨 자리가 후광 색으로 메워진다. 머리는 cut 으로 따로 준다
fix("buddhist_acalanatha", trunk=((150, 140), (148, 359), 100), strike="armB", each=dict(
    head=dict(cut=face((150, 55), (185, 95), (190, 140), (180, 190), (150, 205), (120, 190), (110, 140), (115, 95))), armA=dict(swing=.5), foreA=dict(swing=.25, cut=[[(5, 385), (90, 385), (75, 490), (45, 495), (45, 560), (8, 560)]])),
    hold=dict(armA=[((85, 215), (52, 278), 22)], foreA=[((52, 278), (45, 390), 24)], armB=[((215, 215), (246, 280), 22)], foreB=[((246, 280), (270, 385), 24), ((300, 340), (128, 582), 18), ((225, 400), (275, 425), 14)]))
fix("buddhist_acalanatha_p1", trunk=((150, 140), (152, 360), 100), strike="armB", each=dict(
    head=dict(cut=face((150, 55), (185, 95), (190, 140), (180, 180), (150, 195), (120, 180), (110, 140), (115, 95))), armA=dict(swing=.5), foreA=dict(swing=.25, cut=[[(5, 385), (90, 385), (75, 490), (45, 495), (45, 560), (8, 560)]])),
    hold=dict(armA=[((85, 210), (52, 275), 22)], foreA=[((52, 278), (45, 390), 24)], armB=[((215, 210), (252, 275), 22)], foreB=[((254, 275), (270, 385), 24), ((300, 335), (128, 582), 18), ((225, 400), (275, 425), 14)]))
fix("buddhist_acalanatha_p2", each=dict(head=dict(cut=face((130, 105), (165, 60), (195, 50), (230, 60), (265, 105), (245, 150), (230, 185), (200, 205), (170, 185), (155, 150)))))
fix("buddhist_mahavairocana", trunk=((183, 130), (183, 363), 95), bend=.4, each=dict(skirt=seat(388), head=dict(cut=face((183, 58), (225, 90), (228, 150), (210, 192), (160, 192), (145, 150), (145, 90))), armA=dict(swing=.4), armB=dict(swing=.4), foreA=dict(swing=.4), foreB=dict(swing=.4)),
    hold=dict(armA=[((118, 215), (100, 300), 26)], armB=[((255, 215), (272, 300), 26)], foreA=[((95, 300), (160, 375), 30)], foreB=[((275, 300), (210, 375), 30)]))
fix("buddhist_mahavairocana_p1", trunk=((172, 100), (195, 318), 105), at=dict(left_shoulder_1_joint=(250, 165), left_forearm_joint=(270, 235), left_hand_joint=(230, 190)), bend=.6, each=dict(skirt=dict(r=120), 
    head=dict(cut=face((172, 32), (208, 65), (208, 120), (195, 142), (155, 142), (138, 120), (138, 65))), armA=dict(swing=.7, reach=1.3), foreA=dict(swing=.25, cut=[[(75, 300), (112, 300), (106, 480), (85, 480), (66, 380)]]),
    armB=dict(swing=.4, reach=1.3), foreB=dict(swing=.2, cut=[[(238, 215), (285, 215), (290, 440), (265, 455), (252, 330), (232, 240)]])),
    hold=dict(armA=[((112, 165), (98, 230), 20)], foreA=[((98, 230), (90, 340), 20)], foreB=[((262, 235), (228, 165), 18)]))
FAN = lambda n, p, a, b: dict(name=n, role="wing", a=a, b=b, r=55, z=-3, swing=.25, cut=[p])  # 부채처럼 펼친 손들
fix("buddhist_mahavairocana_p2", at=dict(left_shoulder_1_joint=(245, 160), left_forearm_joint=(268, 240), left_hand_joint=(235, 190)), each=dict(
    armA=dict(swing=.7, reach=1.1), foreA=dict(swing=.25, reach=1.2, cut=[[(88, 310), (118, 310), (108, 480), (88, 480)]]), armB=dict(swing=.4, reach=1.1), foreB=dict(swing=.2, reach=1.2, cut=[[(238, 215), (278, 215), (285, 440), (262, 450), (250, 330), (232, 240)]])),
    hold=dict(armA=[((118, 165), (102, 230), 18)], foreA=[((102, 230), (100, 350), 18)], foreB=[((262, 235), (235, 170), 16)]),
    add=[FAN("fanA", [(0, 0), (155, 0), (155, 45), (140, 120), (112, 150), (85, 215), (82, 330), (78, 385), (85, 400), (85, 530), (0, 530)], (115, 215), (35, 330)), FAN("fanB", [(205, 0), (375, 0), (375, 530), (292, 470), (288, 215), (270, 165), (222, 130), (215, 45)], (255, 215), (345, 330))])
GY = dict(armA=[((68, 160), (42, 225), 20)], foreA=[((42, 232), (120, 268), 17)], armB=[((172, 160), (198, 232), 20)], foreB=[((198, 236), (135, 215), 16)])
sleeves("buddhist_guanyin", [(20, 225), (65, 240), (110, 258), (100, 290), (75, 320), (78, 495), (30, 485)], [(205, 225), (222, 245), (215, 390), (205, 490), (168, 490), (162, 330), (150, 255)], hold=GY)
sleeves("buddhist_guanyin_p1", [(66, 225), (110, 240), (155, 258), (145, 290), (120, 320), (123, 495), (75, 485)], [(250, 225), (268, 245), (262, 390), (252, 495), (213, 490), (207, 330), (195, 255)],
    each=dict(armA=dict(keep=[[(0, 90), (92, 90), (92, 160), (70, 215), (0, 215)]])), hold={n: [((a[0] + 45, a[1]), (b[0] + 45, b[1]), r) for a, b, r in v] for n, v in GY.items()},
    add=[dict(name="bird", role="wing", a=(225, 190), b=(300, 100), r=40, z=-.5, swing=.35, cut=[[(203, 60), (330, 60), (330, 170), (262, 200), (238, 160), (215, 140)]])])
sleeves("buddhist_guanyin_p2", [(92, 250), (120, 262), (190, 272), (185, 292), (150, 300), (140, 330), (138, 500), (105, 510), (98, 380)], [(240, 215), (268, 250), (268, 430), (255, 500), (228, 480), (225, 330), (205, 250)],
    at=dict(left_shoulder_1_joint=(232, 168), left_forearm_joint=(256, 245), left_hand_joint=(205, 205)), each=dict(armA=dict(reach=1.2), armB=dict(reach=1.2), head=dict(reach=1.4)),
    hold=dict(armA=[((135, 180), (112, 240), 18)], foreA=[((112, 248), (175, 278), 15)], armB=[((232, 180), (252, 240), 16)], foreB=[((254, 245), (200, 205), 14)]),
    add=[FAN("fanA", [(0, 50), (60, 15), (138, 45), (142, 145), (112, 175), (92, 245), (95, 400), (0, 400)], (110, 220), (30, 230)), FAN("fanB", [(235, 40), (300, 15), (375, 60), (375, 400), (272, 390), (270, 250), (258, 200), (238, 160), (230, 110)], (260, 220), (345, 230))])
fix("buddhist_asura_king", strike="armB", each=dict(armA=dict(reach=1.1, swing=.5), foreA=dict(reach=1.2, swing=.5), armB=dict(reach=1.2), foreB=dict(reach=1.3)), hold=dict(foreA=[((85, 245), (120, 320), 14)], foreB=[((262, 228), (335, 212), 14), ((345, 155), (312, 285), 14)]))
sleeves("buddhist_naga_king", [(72, 280), (105, 298), (160, 300), (170, 325), (125, 335), (112, 370), (115, 455), (88, 455), (75, 380)], [(242, 270), (255, 300), (252, 445), (225, 450), (212, 350), (195, 300)], trunk=((160, 150), (162, 365), 75),
    each=dict(head=dict(cut=face((162, 75), (192, 110), (195, 160), (180, 205), (162, 213), (145, 205), (130, 160), (132, 110)))), hold=dict(foreA=[((130, 280), (130, 285), 20)], foreB=[((238, 295), (190, 275), 14), ((190, 240), (190, 275), 11)]))
fix("buddhist_agni_buddha", trunk=((172, 160), (175, 362), 100), bend=.4, each=dict(skirt=seat(372), head=dict(cut=face((172, 95), (205, 140), (205, 190), (190, 225), (155, 225), (142, 190), (142, 140))), armA=dict(swing=.5), armB=dict(swing=.5), foreA=dict(swing=.5), foreB=dict(swing=.5)),
    hold=dict(armA=[((120, 240), (102, 312), 20)], armB=[((228, 240), (245, 312), 20)], foreA=[((102, 315), (160, 360), 18)], foreB=[((245, 315), (190, 360), 18)]))
sleeves("buddhist_vaisravana", [(30, 235), (70, 245), (125, 285), (125, 315), (85, 318), (65, 340), (60, 435), (5, 445), (3, 330)], [(222, 230), (250, 238), (285, 300), (295, 430), (258, 445), (245, 340), (225, 290)], trunk=((146, 90), (136, 350), 75),
    each=dict(head=dict(cut=face((146, 10), (190, 50), (195, 100), (182, 145), (146, 158), (110, 145), (98, 100), (102, 50))), foreB=dict(cut=[[(222, 230), (250, 238), (285, 300), (295, 430), (258, 445), (245, 340), (225, 290)], [(255, 85), (285, 130), (298, 180), (295, 215), (250, 240), (222, 215), (222, 175)]])))
fix("buddhist_mahoraga", trunk=((200, 130), (218, 378), 72), each=dict(armA=dict(swing=.5), armB=dict(swing=.5), foreA=dict(swing=.6), foreB=dict(swing=.5)), hold=dict(armA=[((145, 200), (160, 265), 22)], foreA=[((165, 270), (250, 200), 18)], foreB=[((155, 155), (390, 225), 8), ((312, 270), (318, 190), 20)]))
fix("buddhist_dharma_general", each=dict(armA=dict(reach=1.4, swing=.7), armB=dict(reach=1.3), foreB=dict(cut=[[(275, 88), (295, 55), (295, 0), (355, 0), (355, 300), (308, 300), (290, 240), (285, 130)]])), hold=dict(foreA=[((68, 240), (62, 330), 20)], foreB=[((294, 60), (288, 240), 9), ((288, 240), (278, 470), 9), ((245, 245), (295, 238), 16)]))
fix("buddhist_yama", at=dict(left_shoulder_1_joint=(236, 200), left_forearm_joint=(262, 235), left_hand_joint=(280, 180)), strike="armB", each=dict(armB=dict(reach=1.1), foreB=dict(reach=1.2)), hold=dict(foreB=[((302, 88), (256, 246), 8), ((302, 90), (292, 122), 17), ((268, 228), (282, 160), 14)]),
    add=[dict(name="armC", role="arm", a=(225, 210), b=(248, 262), r=16, z=4.2, swing=.5, reach=1.2), dict(name="foreC", role="fore", up="armC", a=(248, 262), b=(292, 305), r=14, z=4.3, reach=1.5, cut=[[(255, 292), (318, 290), (318, 375), (278, 405), (258, 400), (256, 330)]])])
fix("buddhist_ksitigarbha", trunk=((180, 120), (178, 358), 100), strike="armB", long=True, bend=.4, each=dict(skirt=seat(385), head=dict(cut=face((130, 60), (232, 60), (218, 115), (212, 170), (195, 192), (155, 192), (142, 170), (138, 115))), armA=dict(swing=.5), foreA=dict(swing=.35), armB=dict(swing=.3), foreB=dict(swing=.45)),
    hold=dict(armA=[((118, 215), (98, 290), 22)], foreA=[((98, 298), (150, 350), 18), ((172, 328), (170, 345), 20)], armB=[((240, 215), (260, 300), 20)], foreB=[((260, 312), (232, 250), 16), ((262, 45), (228, 310), 7), ((262, 60), (250, 110), 20)]))
sleeves("buddhist_virupaksha", [(40, 230), (70, 235), (135, 215), (150, 250), (110, 270), (75, 290), (65, 395), (5, 400), (10, 330)], [(270, 230), (300, 330), (308, 400), (255, 395), (240, 290), (195, 285), (195, 262), (240, 245)])
MG = [(150, 15), (170, 0), (240, 0), (268, 15), (262, 100), (238, 120), (232, 150), (205, 168), (180, 145), (165, 110), (146, 95)]
fix("buddhist_mara_general", at=dict(right_shoulder_1_joint=(125, 165), right_forearm_joint=(82, 235), right_hand_joint=(50, 165)), strike="armB", each=dict(head=dict(cut=[MG]), armA=dict(swing=.6), foreA=dict(swing=.4, cut=[[(0, 90), (85, 90), (75, 180), (95, 235), (85, 330), (60, 455), (15, 450), (0, 340)]])),
    hold=dict(foreB=[((375, 165), (315, 480), 9), ((378, 165), (362, 235), 26), ((262, 265), (345, 325), 18)]))
fix("buddhist_hell_guardian", trunk=((192, 135), (172, 325), 75), each=dict(head=dict(cut=face((140, 105), (190, 85), (215, 85), (242, 108), (235, 150), (215, 190), (188, 192), (165, 165), (142, 145))), foreA=dict(swing=.7), armA=dict(reach=1.3), armB=dict(reach=1.3)), hold=dict(foreA=[((78, 35), (52, 170), 24), ((52, 170), (35, 272), 14), ((88, 245), (48, 200), 20)]))
fix("buddhist_garuda", each=dict(armA=dict(reach=1.4), armB=dict(reach=1.4), foreA=dict(reach=1.6)), hold=dict(armA=[((200, 205), (182, 250), 17)], foreA=[((178, 255), (148, 335), 15), ((153, 335), (155, 420), 16)], armB=[((308, 205), (332, 250), 17)], foreB=[((335, 255), (250, 270), 14)]),
    add=[dict(name="wingA", role="wing", a=(185, 200), b=(60, 80), r=60, z=-3, cut=[[(0, 0), (115, 0), (175, 125), (205, 165), (186, 190), (162, 250), (138, 300), (110, 315), (0, 270)]]), dict(name="wingB", role="wing", a=(325, 200), b=(450, 80), r=60, z=-3, cut=[[(510, 0), (395, 0), (335, 125), (298, 170), (322, 190), (350, 250), (352, 295), (390, 315), (510, 270)]])])
fix("buddhist_yaksha", strike="armB", hold=dict(foreB=[((288, 275), (240, 385), 14), ((245, 385), (165, 550), 31), ((235, 260), (258, 355), 22)]), each=dict(skirt=dict(cut=[[(214, 505), (262, 505), (262, 575), (208, 575)]], hold=[((228, 540), (245, 565), 12)]), armA=dict(swing=.4), foreA=dict(swing=.3, cut=[[(0, 225), (45, 245), (100, 262), (60, 290), (55, 435), (5, 440)]])),
    add=[under(172, 390, 200, 535, 46, cut=[[(125, 380), (170, 380), (150, 505), (125, 505)]])])
fix("buddhist_pishacha", each=dict(armA=dict(reach=1.5), armB=dict(reach=1.5)), hold=dict(foreA=[((108, 270), (228, 345), 24)], foreB=[((278, 305), (320, 375), 20), ((320, 375), (345, 470), 32)]),
    add=[dict(name="wingA", role="wing", a=(150, 195), b=(110, 60), r=60, z=-3, cut=[[(0, 500), (0, 130), (130, 0), (215, 0), (178, 60), (162, 130), (165, 180), (120, 220), (92, 262), (98, 490)]]), dict(name="wingB", role="wing", a=(292, 195), b=(330, 60), r=60, z=-3, cut=[[(240, 0), (335, 0), (420, 150), (420, 440), (385, 440), (372, 365), (335, 335), (302, 250), (292, 170), (290, 100)]])])
fix("buddhist_asura", at=dict(right_shoulder_1_joint=(88, 218), right_forearm_joint=(52, 226), right_hand_joint=(30, 188)), each=dict(armA=dict(reach=1.2), foreA=dict(reach=1.3, swing=.75), armB=dict(reach=1.4, swing=.7), foreB=dict(reach=1.5)),
    hold=dict(foreA=[((40, 10), (35, 140), 18), ((28, 150), (24, 222), 17), ((50, 220), (30, 190), 16)], foreB=[((158, 322), (225, 352), 11), ((225, 352), (305, 392), 11), ((238, 260), (240, 355), 20)]))
fix("buddhist_virudhaka", trunk=((173, 110), (170, 348), 75), each=dict(head=dict(cut=face((173, 40), (212, 80), (212, 130), (200, 160), (173, 172), (148, 160), (138, 130), (138, 80))), armA=dict(reach=1.4), foreA=dict(reach=1.5, cut=[[(0, 180), (58, 178), (70, 240), (95, 262), (92, 285), (60, 300), (8, 290)], [(58, 125), (92, 125), (100, 175), (75, 185), (58, 170)]]), armB=dict(swing=.15), foreB=dict(swing=.15)))
fix("buddhist_vajrapani", trunk=((170, 130), (162, 305), 115), at=dict(left_shoulder_1_joint=(228, 188), left_forearm_joint=(275, 265), left_hand_joint=(205, 255)), each=dict(head=dict(cut=face((150, 90), (190, 90), (205, 130), (205, 170), (190, 192), (165, 185), (148, 150))), armB=dict(swing=.5), foreB=dict(swing=.5)),
    hold=dict(armA=[((122, 185), (62, 172), 22)], foreA=[((60, 172), (100, 95), 20), ((92, 72), (120, 130), 12)], armB=[((232, 190), (272, 255), 22)], foreB=[((272, 265), (200, 250), 20)]))
sleeves("buddhist_dharma_puppet", [(30, 225), (60, 235), (130, 285), (128, 305), (85, 300), (62, 330), (45, 475), (5, 480), (0, 330)])
sleeves("buddhist_lotus_spirit", [(25, 215), (60, 220), (120, 240), (125, 318), (100, 318), (92, 262), (65, 290), (62, 505), (12, 500)], each=dict(armB=dict(swing=.35), foreB=dict(swing=.4)), hold=dict(armB=[((162, 160), (186, 225), 19)], foreB=[((186, 228), (150, 185), 12), ((170, 112), (152, 180), 19)]))
fix("buddhist_naga_spawn", trunk=((172, 95), (172, 280), 66), each=dict(head=dict(cut=face((172, 30), (195, 70), (198, 130), (185, 148), (160, 148), (148, 130), (150, 70)))))
fix("buddhist_rakshasa", strike="armB", long=True, each=dict(armA=dict(swing=.3, reach=1.3), foreA=dict(swing=.3, reach=1.3), armB=dict(swing=.6, reach=1.5), foreB=dict(swing=.45, reach=1.2, cut=[[(0, 0), (35, 0), (45, 45), (110, 115), (122, 145), (88, 175), (62, 215), (0, 100)]])),
    under=36, hold=dict(foreA=[((98, 300), (118, 215), 18)], foreB=[((45, 80), (285, 415), 10), ((285, 410), (410, 598), 24), ((305, 300), (265, 375), 17)]),
    add=[dict(name="wingA", role="wing", a=(155, 185), b=(110, 60), r=45, z=-3, hold=[((28, 240), (28, 480), 9)], cut=[[(95, 40), (180, 0), (215, 0), (178, 55), (168, 110), (150, 160), (138, 140), (120, 95), (75, 60)], [(0, 200), (55, 225), (92, 200), (95, 300), (60, 370), (60, 420), (35, 540), (0, 420)]]),
         dict(name="wingB", role="wing", a=(290, 190), b=(350, 60), r=55, z=-3, cut=[[(240, 0), (300, 0), (420, 200), (420, 430), (360, 420), (325, 300), (308, 230), (282, 180), (290, 90)]])])
fix("buddhist_sky_beast", trunk=((235, 170), (190, 420), 70), each=dict(head0=dict(cut=[[(60, 50), (150, 0), (262, 5), (290, 100), (300, 185), (285, 250), (255, 262), (225, 235), (150, 215), (100, 232), (30, 225), (5, 170), (15, 110)]]), fore2=dict(keep=[[(288, 370), (365, 370), (365, 640), (260, 640)]]), fore4=dict(keep=[[(285, 455), (365, 455), (365, 640), (285, 640)]])))
sleeves("buddhist_earth_spirit", [(0, 200), (45, 205), (108, 245), (100, 278), (62, 290), (52, 500), (35, 505), (0, 300)])
fix("buddhist_cursed_monk", each=dict(foreA=dict(swing=.7)), hold=dict(foreA=[((88, 185), (30, 215), 18), ((45, 215), (45, 335), 20)]))
fix("buddhist_deva_soldier", trunk=((172, 140), (168, 365), 75), strike="armB", under=36, long=True, each=dict(head=dict(cut=face((172, 72), (205, 115), (205, 165), (190, 190), (155, 190), (140, 165), (142, 115))), armA=dict(swing=.3, reach=1.4), armB=dict(swing=.6),
    foreA=dict(swing=.3, cut=[[(15, 330), (45, 280), (62, 262), (98, 285), (85, 320), (50, 370), (12, 380)]]), foreB=dict(swing=.45, cut=[[(245, 265), (275, 285), (300, 230), (345, 238), (335, 290), (272, 332), (240, 310)]])),
    hold=dict(armA=[((112, 210), (78, 285), 17)], foreA=[((75, 285), (95, 170), 17)], foreB=[((5, 5), (103, 157), 7), ((103, 157), (212, 347), 7), ((212, 347), (360, 548), 8), ((5, 5), (80, 112), 20), ((285, 435), (355, 545), 26), ((250, 280), (228, 350), 15)]))
fix("buddhist_ashura_warrior", trunk=((172, 150), (175, 325), 80), at=dict(right_shoulder_1_joint=(98, 202), right_forearm_joint=(65, 190), right_hand_joint=(42, 130), left_shoulder_1_joint=(242, 202), left_forearm_joint=(275, 190), left_hand_joint=(298, 130)), strike="armB",
    each=dict(head=dict(cut=face((172, 70), (215, 100), (222, 140), (218, 185), (172, 202), (125, 185), (122, 140), (130, 100))), armA=dict(reach=1.2, swing=.7), foreA=dict(reach=1.3), armB=dict(reach=1.2), foreB=dict(reach=1.3)),
    hold=dict(foreA=[((5, 172), (60, 80), 7), ((55, 85), (105, 15), 22), ((65, 188), (38, 125), 15)], foreB=[((208, 5), (295, 105), 15), ((290, 100), (322, 145), 13), ((275, 188), (300, 125), 15)]),
    add=[dict(name="armC", role="arm", a=(108, 255), b=(90, 290), r=15, z=4.2, swing=.5, reach=1.2), dict(name="foreC", role="fore", up="armC", a=(90, 290), b=(75, 350), r=14, z=4.3, reach=1.4, hold=[((98, 325), (20, 425), 7)], cut=[[(15, 385), (62, 390), (68, 420), (50, 435), (12, 435)]]),
         dict(name="armD", role="arm", a=(230, 255), b=(250, 290), r=15, z=4.2, swing=.5, reach=1.2), dict(name="foreD", role="fore", up="armD", a=(250, 290), b=(268, 350), r=14, z=4.3, reach=1.4, hold=[((248, 325), (285, 395), 8), ((285, 395), (328, 485), 18)])])
fix("daoist_azure_guardian", hold=dict(foreA=[((105, 370), (142, 420), 28)], foreB=[((292, 370), (272, 425), 26)]))
fix("daoist_black_tortoise", each=dict(tail10=dict(up="head0")))
fix("daoist_celestial_lion", each=dict(thigh1=dict(reach=2)))
fix("daoist_celestial_soldier", strike="armA", long=False, under=30, each=dict(foreA=dict(swing=1)), hold=dict(foreA=[((12, 65), (75, 480), 1), ((15, 70), (125, 300), 9), ((130, 315), (60, 485), 9), ((75, 470), (5, 625), 30)]))
sleeves("daoist_child_immortal", [(12, 232), (60, 232), (140, 205), (168, 215), (150, 238), (80, 262), (92, 380), (62, 392), (10, 330)], [(165, 228), (190, 232), (208, 330), (205, 385), (175, 390), (158, 300)], at=dict(left_forearm_joint=(172, 280)), hold=dict(foreB=[((185, 192), (188, 200), 40)]))
sleeves("daoist_dragon_king_child", [(30, 275), (60, 290), (130, 300), (125, 330), (85, 335), (78, 445), (45, 440), (15, 380)], [(230, 280), (250, 330), (252, 400), (225, 420), (205, 345), (165, 365), (148, 345), (180, 318)])
fix("daoist_earth_dragon", each=dict(arm4=dict(cut=[[(150, 215), (190, 235), (135, 300), (100, 300), (105, 270)]]), fore5=dict(cut=[[(105, 280), (150, 285), (200, 268), (268, 258), (270, 375), (228, 398), (190, 365), (120, 315)]])))
sleeves("daoist_eastern_king", [(95, 215), (125, 225), (180, 245), (185, 280), (155, 285), (150, 345), (130, 430), (100, 420), (80, 330)], [(290, 215), (312, 330), (300, 420), (270, 440), (255, 345), (235, 285), (205, 285), (205, 245), (255, 230)],
    hold=dict(foreB=[((207, 225), (222, 290), 15)]), add=[dict(name="crane", role="cloth", up="root", a=(60, 600), b=(50, 320), r=40, z=-2, swing=.6, cut=[[(0, 290), (62, 290), (75, 385), (108, 425), (110, 470), (95, 500), (92, 615), (45, 618), (20, 420)]])])
fix("daoist_elder_hermit", under=20, each=dict(armA=dict(swing=.6), foreA=dict(swing=.45, cut=[[(0, 0), (75, 0), (85, 190), (55, 200), (10, 185)], [(0, 300), (50, 230), (100, 240), (88, 330), (45, 440), (0, 440)]])), hold=dict(foreA=[((60, 60), (93, 632), 8), ((92, 245), (65, 222), 18)]))
sleeves("daoist_golden_elixir", [(48, 215), (90, 215), (160, 190), (200, 205), (165, 232), (120, 250), (108, 330), (112, 425), (60, 425), (20, 340), (25, 250)], [(225, 235), (260, 270), (268, 430), (235, 440), (222, 330), (215, 270)],
    each=dict(foreB=dict(cut=[[(225, 235), (260, 270), (268, 430), (235, 440), (222, 330), (215, 270)], [(210, 158), (315, 155), (318, 270), (222, 268)]])))
sleeves("daoist_hermit_ghost", [(85, 210), (120, 215), (185, 215), (200, 240), (165, 250), (130, 330), (95, 400), (62, 395), (50, 330)], [(228, 200), (262, 180), (285, 330), (280, 380), (255, 370), (240, 270)], add=[under(100, 300, 80, 400, 50)], hold=dict(foreB=[((232, 198), (320, 142), 18), ((225, 245), (270, 180), 13)]))
sleeves("daoist_immortal_sprite", [(95, 240), (130, 205), (180, 190), (262, 205), (268, 238), (205, 250), (165, 330), (112, 470), (60, 518), (30, 430), (70, 320)], [(270, 185), (318, 170), (335, 290), (358, 400), (345, 460), (292, 435), (272, 300)],
    at=dict(right_forearm_joint=(125, 225), left_hand_joint=(330, 165)), trunk=((225, 95), (230, 250), 60), hold=dict(foreB=[((278, 185), (345, 155), 20), ((345, 132), (350, 135), 36)]))
fix("daoist_iron_guard", strike="armA", long=True, under=20, each=dict(armA=dict(swing=.6), foreA=dict(swing=.6), armB=dict(swing=.4), foreB=dict(swing=.5)), hold=dict(foreA=[((112, 230), (130, 335), 20)]),
    add=[dict(name="shield", role="cloth", up="foreB", a=(312, 330), b=(310, 600), r=58, z=-.5, swing=0, cut=[[(262, 330), (300, 312), (335, 310), (355, 335), (355, 560), (342, 640), (290, 600), (266, 480)]]), stuck("spear", "foreA", 5.6, [((0, 188), (280, 490), 7), ((285, 495), (335, 565), 13)], [[(0, 195), (30, 205), (28, 275), (5, 265)], [(250, 420), (320, 465), (300, 485), (262, 470)]])])
fix("daoist_jade_emperor", trunk=((180, 195), (178, 335), 110), bend=.4, each=dict(skirt=seat(360), head=dict(cut=face((140, 0), (220, 0), (218, 130), (195, 188), (165, 188), (145, 130))), armA=dict(swing=.45, reach=1.1), armB=dict(swing=.45, reach=1.1), foreA=dict(swing=.4, reach=1.2), foreB=dict(swing=.4, reach=1.2)),
    hold=dict(armA=[((112, 200), (82, 262), 25)], armB=[((245, 200), (272, 262), 25)], foreA=[((80, 265), (122, 335), 22)], foreB=[((275, 265), (235, 335), 22)]))
fix("daoist_jade_emperor_p1", each=dict(head=dict(cut=face((142, 40), (218, 40), (215, 150), (195, 198), (165, 198), (145, 150))), armA=dict(reach=1.3), armB=dict(reach=1.3), foreA=dict(reach=1.3), foreB=dict(reach=1.2)))
fix("daoist_jade_puppet", at=dict(right_shoulder_1_joint=(145, 115), right_forearm_joint=(90, 205), right_hand_joint=(85, 335)), strike="armA", long=False, under=30, each=dict(armA=dict(reach=1.8), foreA=dict(swing=.85)), hold=dict(foreA=[((88, 210), (88, 350), 24), ((0, 215), (170, 450), 8), ((170, 445), (320, 625), 32)]))
sleeves("daoist_mountain_spirit", [(35, 200), (70, 215), (125, 230), (125, 260), (95, 262), (75, 300), (62, 410), (20, 400), (18, 270)], hold=dict(foreB=[((295, 0), (293, 190), 22), ((220, 198), (295, 180), 17)]), each=dict(armB=dict(swing=.6), foreB=dict(swing=.6)))
fix("daoist_nine_tailed_spirit", each=dict(armA=dict(swing=.55), foreA=dict(swing=.6)))
fix("daoist_thunder_messenger", hold=dict(foreA=[((0, 190), (85, 305), 11), ((110, 325), (195, 400), 8), ((108, 210), (100, 315), 18)]), add=[under(160, 330, 170, 430, 45)])
PAL = [(0, 0), (168, 0), (166, 100), (182, 130), (190, 230), (198, 300), (192, 420), (196, 560), (204, 640), (0, 640)]
fix("daoist_twin_immortals", strike="armB", each=dict(armA=dict(swing=.3)), add=[
    dict(name="pal", role="cloth", up="root", a=(110, 630), b=(110, 150), r=95, z=-.5, swing=.45, cut=[PAL]), dict(name="palhead", role="head", up="pal", a=(110, 110), b=(112, 45), r=22, z=2, face=False, cut=[[(75, 30), (125, 15), (165, 25), (150, 80), (140, 110), (118, 128), (95, 108), (80, 80)]]),
    dict(name="fan", role="limb", up="pal", a=(78, 262), b=(80, 180), r=15, z=3, swing=.9, cut=[[(0, 215), (15, 190), (70, 168), (130, 178), (163, 230), (108, 245), (98, 275), (58, 275), (45, 245)]])])


def ring(cx, cy, r1, r0, a0, a1):
    """고리 조각 (각도: 0 오른쪽, 90 위)"""
    p = lambda r, t: (cx + r * math.cos(math.radians(t)), cy - r * math.sin(math.radians(t)))
    t = [a0 + (a1 - a0) * i / 24 for i in range(25)]
    return [p(r1, a) for a in t] + [p(r0, a) for a in reversed(t)]


BONES["daoist_vermilion_bird"]["bones"].append(stuck("fire", "body", -4, cut=[ring(183, 128, 140, 73, -8, 188)]))
fix("daoist_xuanwu", hold=dict(foreA=[((85, 330), (222, 525), 14), ((72, 220), (78, 335), 22)]), each=dict(armA=dict(keep=[[(0, 0), (92, 0), (72, 130), (48, 190), (44, 290), (0, 330)]]), foreA=dict(keep=[[(0, 0), (60, 0), (48, 190), (44, 290), (0, 330)]])))
# 맨팔을 머리 위로 들 때 얼굴을 덮지 않을 만큼만 든다
for n in "daoist_black_wind_immortal daoist_immortal_warrior daoist_dao_disciple daoist_jade_emperor_p1 daoist_jade_emperor_p2 buddhist_karmic_fiend daoist_nine_dragon".split():
    fix(n, each=dict(armA=dict(swing=.55), foreA=dict(swing=.6)))
