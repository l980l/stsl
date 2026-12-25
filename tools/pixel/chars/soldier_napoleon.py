# 나폴레옹 총병. 자세 그림은 tools/pixel/soldiers/napoleon.py 가 만든다.
CHARS = {
    "soldier_napoleon": dict(
        kind="poses", h=92, tall=648, foot=300, muzzle=(647, 203), face=(.435, .265), sat=1.05, sharp=90, colors=40,
        poses={
            "idle": (6, True, [("aim", 4), ("aim", 4, dict(grow=-1))]),
            "march": (12, True, [(f"walk{i}", 1) for i in range(8)]),
            "fire": (14, False, [("fire", 1), ("kick", 2), ("fire", 2), ("aim", 2)]),
        }),
}
