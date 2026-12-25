# 이순신 병사 (총통을 미는 수군). 자세 그림은 tools/pixel/soldiers/yi_sun_sin.py 가 만든다.
CHARS = {
    "soldier_yi_sun_sin": dict(kind="poses", h=88, tall=576, foot=290, muzzle=(567, 397), face=(.21, .16), colors=44, sat=1.2, sharp=90, lift=1.05, poses={
        "idle": (6, True, [("aim", 4, {}), ("aim", 4, dict(grow=-1, fold=.45))]),
        "march": (12, True, [(f"march{i}", 1, {}) for i in range(1, 9)]),
        "fire": (14, False, [("fire1", 1, {}), ("fire2", 2, {}), ("fire3", 2, {}), ("fire4", 2, {})]),
    }),
}
