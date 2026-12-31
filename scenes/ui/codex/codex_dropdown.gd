# scenes/ui/codex/codex_dropdown.gd
# 도감 툴바의 자체 드롭다운. 목록을 화면 루트에 띄워 컨테이너 클리핑/배틀씬 회색 이슈를 피한다.
extends Button

signal picked(key: String)

const BoxStyle := preload("res://scenes/components/box_style.gd")
const Kit := preload("res://scenes/ui/codex/codex_kit.gd")
const WIDTH := 112.0

var _labels: Dictionary  # key → 보이는 글
var _arrow: Label
var _catcher: Control  # 외부 클릭 닫기용 (목록 아래)
var _popup: PanelContainer


# host는 목록을 얹을 전체 화면 노드다.
func _init(labels: Dictionary, current: String, host: Control) -> void:
	_labels = labels
	focus_mode = Control.FOCUS_NONE
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size = Vector2(WIDTH, 30)
	add_theme_font_size_override("font_size", Kit.fs(11))
	text = labels.get(current, current)
	var normal := BoxStyle.make(SacredPalette.INK_900, SacredPalette.BRASS_700, Vector2(10, 5))
	normal.set_content_margin(SIDE_RIGHT, 24)
	BoxStyle.dress(self, normal, BoxStyle.with_border(normal, SacredPalette.BRASS_500))
	add_theme_color_override("font_color", SacredPalette.BONE_100)
	add_theme_color_override("font_hover_color", SacredPalette.BRASS_300)
	add_theme_color_override("font_pressed_color", SacredPalette.BRASS_300)
	_add_arrow()
	_add_catcher(host)
	_add_popup(host)
	pressed.connect(_toggle)


func close() -> void:
	_popup.visible = false
	_catcher.visible = false
	_arrow.text = "▼"


func _toggle() -> void:
	if _popup.visible:
		close()
		return
	var rect := get_global_rect()
	_popup.position = Vector2(rect.position.x, rect.end.y + 2.0)
	_popup.custom_minimum_size = Vector2(rect.size.x, 0)
	_popup.size = Vector2(rect.size.x, 0)
	_catcher.visible = true
	_popup.visible = true
	_arrow.text = "▲"


func _add_arrow() -> void:
	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	_arrow.add_theme_font_size_override("font_size", Kit.fs(9))
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_arrow)
	_arrow.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_arrow.offset_left = -20.0
	_arrow.offset_right = -8.0


# 열린 동안 화면을 덮으므로 드롭다운 둘이 함께 열리지 않는다.
func _add_catcher(host: Control) -> void:
	_catcher = Control.new()
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.visible = false
	_catcher.z_index = 99
	_catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close())
	host.add_child(_catcher)


func _add_popup(host: Control) -> void:
	_popup = PanelContainer.new()
	_popup.visible = false
	_popup.z_index = 100
	_popup.add_theme_stylebox_override(
		"panel", BoxStyle.make(SacredPalette.INK_1000, SacredPalette.BRASS_700)
	)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	_popup.add_child(list)
	for key: String in _labels:
		list.add_child(_make_item(key))
	host.add_child(_popup)


func _make_item(key: String) -> Button:
	var item := BoxStyle.make_menu_item(_labels[key], Kit.fs(11))
	item.custom_minimum_size.x = WIDTH
	item.pressed.connect(func() -> void:
		text = _labels[key]
		close()
		picked.emit(key))
	return item
