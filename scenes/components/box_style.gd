# scenes/components/box_style.gd
# 테두리 1px 상자와, 그 상자를 쓰는 단추·목록 줄의 모양.
extends RefCounted


# margins는 좌우·상하 안쪽 여백이다. -1은 정하지 않음을 뜻한다.
static func make(fill: Color, border: Color, margins: Vector2 = Vector2(-1, -1)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	_set_margins(style, margins)
	return style


# 같은 상자에서 테두리 색만 바꾼 것
static func with_border(style: StyleBoxFlat, border: Color) -> StyleBoxFlat:
	var out := style.duplicate() as StyleBoxFlat
	out.border_color = border
	return out


static func dress(button: Button, normal: StyleBox, active: StyleBox) -> void:
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", active)
	button.add_theme_stylebox_override("pressed", active)


# 드롭다운 목록의 한 줄
static func make_menu_item(text: String, font_size: int) -> Button:
	var item := Button.new()
	item.text = text
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.focus_mode = Control.FOCUS_NONE
	item.custom_minimum_size = Vector2(0, 28)
	item.add_theme_font_size_override("font_size", font_size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color.TRANSPARENT
	_set_margins(normal, Vector2(10, 4))
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(SacredPalette.BRASS_700, 0.35)
	dress(item, normal, hover)
	item.add_theme_color_override("font_color", SacredPalette.BONE_100)
	item.add_theme_color_override("font_hover_color", SacredPalette.BRASS_300)
	return item


static func _set_margins(style: StyleBoxFlat, margins: Vector2) -> void:
	style.set_content_margin(SIDE_LEFT, margins.x)
	style.set_content_margin(SIDE_RIGHT, margins.x)
	style.set_content_margin(SIDE_TOP, margins.y)
	style.set_content_margin(SIDE_BOTTOM, margins.y)
