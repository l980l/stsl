# scenes/components/deck_viewer_frame.gd
# 덱 보기 창의 틀: 어두운 배경, 금테 창, 닫기 단추, 열고 닫는 움직임. 전투와 지도가 같이 쓴다.
# 창 안의 내용은 여는 쪽이 body 에 채운다.
extends CanvasLayer

signal closing  # 닫히기 시작했다 (흐려진 뒤 스스로 사라진다)

const WIDTH := 1300.0
const _SCREEN := Vector2(1920, 1080)
const _CLOSED_SCALE := Vector2(0.9, 0.9)

var overlay := Control.new()  # 창 위로 카드를 꺼내 키울 때 쓰는 화면 전체 칸
var body := VBoxContainer.new()

var _group := Control.new()
var _close_pos: Vector2
var _is_closing := false


## look: height, backdrop(배경 색), margin(창 안쪽 여백), rule_y(제목 밑줄 높이), close_y,
## 그리고 고르면 panel_style 과 brackets(SacredTheme.add_corner_brackets 의 나머지 인자)
func _init(look: Dictionary) -> void:
	layer = 10
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = look["backdrop"]
	backdrop.gui_input.connect(_on_backdrop_input)
	overlay.add_child(backdrop)
	_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.pivot_offset = _SCREEN / 2.0
	_group.scale = _CLOSED_SCALE
	_group.modulate.a = 0.0
	overlay.add_child(_group)
	_build_window(look)


func _ready() -> void:
	_add_close_button()  # 트리에 들어와 테마를 받은 뒤라야 정한 크기가 된다
	_animate(Vector2.ONE, 1.0, 0.15, Tween.EASE_OUT)


func close() -> void:
	if _is_closing:
		return
	_is_closing = true
	closing.emit()
	_animate(_CLOSED_SCALE, 0.0, 0.12, Tween.EASE_IN).tween_callback(queue_free)


func _on_backdrop_input(event: InputEvent) -> void:
	if (
			event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
	):
		close()


func _animate(to_scale: Vector2, alpha: float, time: float, ease_type: Tween.EaseType) -> Tween:
	var tween := create_tween().set_ease(ease_type).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_group, "scale", to_scale, time)
	tween.parallel().tween_property(_group, "modulate:a", alpha, time)
	return tween


func _build_window(look: Dictionary) -> void:
	var size := Vector2(WIDTH, look["height"])
	var corner := (_SCREEN - size) / 2.0
	var margin: Vector2 = look["margin"]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = size
	panel.position = corner
	if look.has("panel_style"):
		panel.add_theme_stylebox_override("panel", look["panel_style"])
	_group.add_child(panel)
	# PanelContainer 는 자식의 자리를 정해 버리므로 모서리 장식은 옆에 따로 놓는다
	var brackets := Control.new()
	brackets.position = corner
	brackets.size = size
	brackets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.add_child(brackets)
	SacredTheme.add_corner_brackets.callv([brackets] + look.get("brackets", []))
	_add_strip(SacredTheme.make_top_fade_tex(), Rect2(corner, Vector2(WIDTH, 80)))
	_add_strip(
			SacredTheme.make_center_bright_h_tex(),
			Rect2(corner + Vector2(margin.x, look["rule_y"]), Vector2(WIDTH - margin.x * 2.0, 2)))
	var inset := MarginContainer.new()
	for side: String in ["margin_left", "margin_right"]:
		inset.add_theme_constant_override(side, int(margin.x))
	for side: String in ["margin_top", "margin_bottom"]:
		inset.add_theme_constant_override(side, int(margin.y))
	inset.clip_children = Control.CLIP_CHILDREN_ONLY
	panel.add_child(inset)
	body.add_theme_constant_override("separation", 8)
	inset.add_child(body)
	_close_pos = corner + Vector2(WIDTH - 56, look["close_y"])


func _add_strip(texture: Texture2D, rect: Rect2) -> void:
	var strip := TextureRect.new()
	strip.texture = texture
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_SCALE
	strip.position = rect.position
	strip.size = rect.size
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.add_child(strip)


func _add_close_button() -> void:
	var btn := Button.new()
	btn.theme_type_variation = "IconButton"
	btn.text = "✕"
	btn.add_theme_font_size_override("font_size", 20)
	btn.custom_minimum_size = Vector2(40, 40)
	btn.pressed.connect(close)
	_group.add_child(btn)
	btn.position = _close_pos
	btn.size = Vector2(40, 40)
	SacredTheme.animate_button(btn)
