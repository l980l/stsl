# scenes/battle/hud/brass_rule.gd
# 양 끝이 사라지는 황동 줄과 그 가운데의 ✦ — 배너 밑과 손패 위에 같이 쓴다.
extends RefCounted


static func make_line(pos: Vector2, width: float, alpha: float) -> TextureRect:
	var brass := SacredPalette.BRASS_500
	return make_strip(Rect2(pos, Vector2(width, 2)), Color(brass, alpha))


## 가운데만 color 이고 양 끝은 투명한 띠
static func make_strip(rect: Rect2, color: Color) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color.TRANSPARENT, color, Color.TRANSPARENT])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	var strip := TextureRect.new()
	strip.texture = texture
	strip.position = rect.position
	strip.size = rect.size
	strip.stretch_mode = TextureRect.STRETCH_SCALE
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return strip


static func make_diamond(pos: Vector2, width: float) -> Label:
	var diamond := Label.new()
	diamond.text = "✦"
	diamond.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	diamond.add_theme_font_size_override("font_size", 10)  # 장식 글리프 — 글자 크기 하한 예외
	diamond.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	diamond.position = pos
	diamond.size = Vector2(width, 12)
	diamond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return diamond
