# scenes/ui/settings_dropdown.gd
# 설정 창의 자체 드롭다운. OptionButton 의 builtin popup 이 battle 씬에서 회색·반투명으로 보여
# 단추와 목록 패널로 직접 만든다.
extends Button

signal picked(key: String)

const BoxStyle := preload("res://scenes/components/box_style.gd")

var _labels: Dictionary  # key → 보이는 글
var _arrow: Label
var _list: PanelContainer


# 목록은 같은 부모 안에서 z_index 로 위로 끌어올린다.
func _init(parent: Control, labels: Dictionary, left: float, top: float, right: float) -> void:
	_labels = labels
	offset_left = left
	offset_top = top - 2.0
	offset_right = right
	offset_bottom = top + 38.0
	focus_mode = Control.FOCUS_NONE
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	var normal := BoxStyle.make(SacredPalette.INK_900, SacredPalette.BRASS_700, Vector2(10, 6))
	var hover := BoxStyle.with_border(normal, SacredPalette.BRASS_500)
	BoxStyle.dress(self, normal, hover)
	add_theme_stylebox_override("focus", hover)
	add_theme_color_override("font_color", SacredPalette.BONE_100)
	add_theme_color_override("font_hover_color", SacredPalette.BRASS_300)
	add_theme_color_override("font_pressed_color", SacredPalette.BRASS_300)
	parent.add_child(self)
	_add_arrow()
	_add_list(parent)
	pressed.connect(func() -> void: _set_open(not _list.visible))


func show_key(key: String) -> void:
	text = _labels.get(key, key)


func _set_open(on: bool) -> void:
	_list.visible = on
	_arrow.text = "▲" if on else "▼"


func _add_arrow() -> void:
	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	_arrow.add_theme_font_size_override("font_size", 10)  # 장식 글리프 — 글자 크기 하한 예외
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_arrow)
	_arrow.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_arrow.offset_left = -22.0
	_arrow.offset_right = -10.0


func _add_list(parent: Control) -> void:
	_list = PanelContainer.new()
	_list.visible = false
	_list.offset_left = offset_left
	_list.offset_top = offset_bottom
	_list.offset_right = offset_right
	_list.offset_bottom = offset_bottom + _labels.size() * 32.0 + 4.0
	_list.z_index = 10
	_list.mouse_filter = Control.MOUSE_FILTER_STOP
	_list.add_theme_stylebox_override(
		"panel", BoxStyle.make(SacredPalette.INK_1000, SacredPalette.BRASS_700)
	)
	parent.add_child(_list)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	_list.add_child(rows)
	for key: String in _labels:
		var item := BoxStyle.make_menu_item(_labels[key], SacredTheme.FS_TEXT)
		item.add_theme_stylebox_override("focus", item.get_theme_stylebox("normal"))
		item.add_theme_color_override("font_pressed_color", SacredPalette.BRASS_300)
		item.pressed.connect(func() -> void:
			show_key(key)
			_set_open(false)
			picked.emit(key))
		rows.add_child(item)
