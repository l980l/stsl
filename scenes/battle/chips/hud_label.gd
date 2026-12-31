# scenes/battle/chips/hud_label.gd
# 배경 위에 바로 놓이는 이름·HP·방어 숫자 라벨.
extends RefCounted


## 붉은 HP 바와 밝은 배경 위에서도 읽히도록 어두운 외곽선을 두른다.
static func outline(lbl: Label, color: Color) -> void:
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.06, 0.95))
	lbl.add_theme_constant_override("outline_size", 5)
