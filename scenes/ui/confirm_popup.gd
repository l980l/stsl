# scenes/ui/confirm_popup.gd
# 둘 중 하나를 고르는 창. 맵의 뒤로 가기, 메인 메뉴의 새 게임과 튜토리얼 권유가 함께 쓴다.
# 왼쪽은 조용한 단추, 오른쪽은 강조 단추다. ESC 는 닫기만 한다. 닫으면 갈 곳이 없는 화면은 on_escape 를 준다.
extends CanvasLayer

const PW := 580.0
const PH := 220.0
const MSG_H := 96.0
const BTN := Vector2(200.0, 46.0)
const GAP := 24.0

var _panel: Panel = null
var _msg: Label = null
var _buttons: Array[Button] = []
var _closing := false
var _on_escape := Callable()


# left, right = [문구, 눌렀을 때 부를 함수]. 닫기만 하는 단추는 Callable() 을 준다.
static func open(
		parent: Node, message: String, left: Array, right: Array, on_escape := Callable()
) -> CanvasLayer:
	var popup: CanvasLayer = new()
	popup._on_escape = on_escape
	popup._build(message, left, right)
	parent.add_child(popup)
	LabelUtils.fit_text(popup._msg, 20, 14)  # 화면에 붙은 뒤에만 잰다
	popup._grow_to_text()
	popup._pop_in()
	return popup


func _build(message: String, left: Array, right: Array) -> void:
	layer = 50

	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	_panel = Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = SacredPalette.INK_900
	ps.border_color = SacredPalette.BRASS_500
	ps.set_border_width_all(1)
	_panel.add_theme_stylebox_override("panel", ps)
	_panel.position = Vector2((1920.0 - PW) * 0.5, (1080.0 - PH) * 0.5)
	_panel.size = Vector2(PW, PH)
	_panel.pivot_offset = Vector2(PW, PH) * 0.5
	add_child(_panel)
	SacredTheme.add_corner_brackets(_panel)

	var msg := Label.new()
	msg.text = message
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.position = Vector2(40.0, 36.0)
	msg.size = Vector2(PW - 80.0, MSG_H)
	msg.add_theme_font_size_override("font_size", 20)
	msg.add_theme_color_override("font_color", SacredPalette.BONE_100)
	_panel.add_child(msg)
	_msg = msg

	var x := (PW - BTN.x * 2.0 - GAP) * 0.5
	_add_button(left, "VowButton", x)
	_add_button(right, "PrimaryButton", x + BTN.x + GAP)


# 번역이 길어 넉 줄이 되면 단추를 덮는다. 넘친 만큼 창을 늘리고 단추를 내린다.
func _grow_to_text() -> void:
	var extra := maxf(0.0, _msg.get_combined_minimum_size().y - MSG_H)
	if extra <= 0.0:
		return
	_panel.position.y -= extra * 0.5
	_panel.size.y += extra
	_panel.pivot_offset = _panel.size * 0.5
	for btn: Button in _buttons:
		btn.position.y += extra


func _add_button(choice: Array, variation: String, x: float) -> void:
	var btn := Button.new()
	btn.text = choice[0]
	btn.theme_type_variation = variation
	var mono := SacredTheme.font_for_file("SpaceMono-Regular.ttf")
	if mono:
		btn.add_theme_font_override("font", mono)
	btn.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	btn.position = Vector2(x, PH - 72.0)
	btn.size = BTN
	btn.pressed.connect(_choose.bind(choice[1]))
	_panel.add_child(btn)
	_buttons.append(btn)
	SacredTheme.animate_button(btn)


func _choose(action: Callable) -> void:
	if _closing:
		return
	close()
	if action.is_valid():
		action.call()


func _pop_in() -> void:
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.95, 0.95)
	var tw := create_tween().set_parallel(true).set_trans(
			Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.20)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.18)


func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_panel, "modulate:a", 0.0, 0.15)
	tw.tween_property(_panel, "scale", Vector2(0.95, 0.95), 0.15)
	tw.chain().tween_callback(queue_free)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_choose(_on_escape)
