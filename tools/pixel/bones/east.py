"""buddhist·daoist 캐릭터의 관절. 쓰는 법은 kit.py"""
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
