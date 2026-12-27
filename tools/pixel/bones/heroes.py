"""영웅 여섯의 관절. 쓰는 법은 kit.py"""
from bones.kit import *

BONES = {
    "cleopatra": dict(hold={"foreA": [((104, 295), (117, 345), 16)], "foreB": [((221, 284), (231, 336), 14)]}),
    "yi_sun_sin": dict(hold={"foreA": [((25, 300), (28, 342), 15)], "foreB": [((156, 300), (152, 342), 18)]}),
    "genghis_khan": dict(hold={"foreA": [((58, 265), (70, 322), 24)], "foreB": [((228, 280), (235, 318), 18), ((245, 316), (285, 300), 11), ((285, 300), (325, 250), 13)]}),
    "napoleon": dict(strike="armB", hold={"foreA": [((45, 238), (92, 215), 19)]}, each={"armA": dict(swing=.35), "foreA": dict(swing=.35)}),  # 왼손은 조끼에 넣은 채
    "joan_of_arc": dict(hold={"foreB": [((230, 0), (190, 290), 9), ((190, 290), (152, 605), 8), ((228, 45), (210, 130), 32), ((236, 140), (240, 260), 26), ((226, 260), (220, 365), 16)]}),
    "musashi": dict(hold={"foreA": [((20, 262), (85, 312), 13), ((85, 312), (185, 385), 10), ((185, 385), (274, 436), 9)]}),
}
# 왼팔을 치켜들 때 얼굴을 덮지 않게 머리 뒤로 지나간다
for n in ("cleopatra", "yi_sun_sin", "joan_of_arc", "genghis_khan", "musashi"):
    BONES.setdefault(n, {}).setdefault("each", {}).update(armA=dict(z=2.4), foreA=dict(z=2.6))
