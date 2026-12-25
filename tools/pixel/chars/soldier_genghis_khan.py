# 말 탄 궁수. 자세 그림은 tools/pixel/soldiers/genghis_khan.py 가 만든다. 값의 뜻은 tools/pixel/build.py 위쪽 설명을 본다.
CHARS = {
    "soldier_genghis_khan": dict(
        kind="poses", h=105, tall=674, foot=367, muzzle=(624, 179), face=(.545, .20), sharp=80, sat=.92, lift=.9, colors=44,
        poses={
            "idle": (6, True, [("idle", 4), ("idle", 4, dict(grow=-1))]),
            "march": (14, True, [(f"run{i}", 1) for i in range(8)]),
            "aim": (12, False, [("rest", 1), ("aim0", 1), ("aim1", 1), ("idle", 1)]),
            "fire": (14, False, [("fire0", 1), ("fire1", 2), ("fire2", 2), ("rest", 2)]),
        }),
}
