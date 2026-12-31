# scenes/tutorial/tutorial_result.gd
# 레슨을 마치면 뜨는 창 — 배운 것 세 줄을 다시 보여 주고 다음 레슨으로 잇는다. 마지막 레슨에서는 원정에서 달라지는 점도 알린다.
extends CanvasLayer

const Lessons := preload("res://scenes/tutorial/lessons.gd")
const W := 820.0
const PAD := 56.0
const LINE_PX := 20
const BTN := Vector2(300, 52)

var list_button: Button
var next_button: Button
var panel: Panel
var _y := 0.0
var _chosen := false


static func open(
		parent: Node, lesson_id: String, on_list: Callable, on_next: Callable
) -> CanvasLayer:
	var window: CanvasLayer = new()
	window.layer = 40  # 설정 창(10) 위, 도감(50) 아래
	parent.add_child(window)
	window._build(lesson_id, on_list, on_next)
	return window


func _build(lesson_id: String, on_list: Callable, on_next: Callable) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.size = Vector2(1920, 1080)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)

	panel = Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = SacredPalette.INK_900
	box.border_color = SacredPalette.BRASS_500
	box.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", box)
	panel.size = Vector2(W, 400)
	add_child(panel)

	_y = 34.0
	var last := Lessons.next_of(lesson_id) == ""
	_heading(
			"%s  %d / %d" % [
				tr("tutorial.result.done"),
				Lessons.ORDER.find(lesson_id) + 1,
				Lessons.ORDER.size(),
			],
			16,
			SacredPalette.BRASS_400,
			6.0
	)
	_heading(tr("tutorial.%s.name" % lesson_id), 40, SacredPalette.BONE_100, 22.0)
	for i in 3:
		_line(tr("tutorial.%s.learn%d" % [lesson_id, i + 1]), SacredPalette.BONE_100)
	if last:
		_y += 10.0
		_heading(tr("tutorial.run.title"), 20, SacredPalette.BRASS_300, 12.0)
		for i in 3:
			_line(tr("tutorial.run.line%d" % (i + 1)), SacredPalette.FG_2)
	_y += 18.0
	var x := (W - BTN.x * 2.0 - 32.0) * 0.5
	list_button = _button(tr("tutorial.exit"), "VowButton", x, on_list)
	var next_text := "tutorial.result.next"
	if last:
		next_text = (
				"ui.game_over.btn_main_menu"
				if SaveManager.has_save()
				else "ui.main_menu.new_game"
		)
	next_button = _button(tr(next_text), "PrimaryButton", x + BTN.x + 32.0, on_next)
	panel.size = Vector2(W, _y + BTN.y + 40.0)
	panel.position = ((Vector2(1920, 1080) - panel.size) * 0.5).round()
	panel.pivot_offset = panel.size * 0.5
	SacredTheme.add_corner_brackets(panel)

	panel.modulate.a = 0.0
	panel.scale = Vector2(0.96, 0.96)
	var tw := create_tween().set_parallel(true).set_trans(
			Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.18)


func _heading(text: String, px: int, color: Color, gap: float) -> void:
	var lbl := Label.new()
	lbl.theme_type_variation = "TitleLabel" if px >= 24 else "EyebrowLabel"
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", color)
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(PAD, _y)
	lbl.size = Vector2(W - PAD * 2.0, px * 1.4)
	panel.add_child(lbl)
	_y += lbl.size.y + gap


func _line(text: String, color: Color) -> void:
	var gem := ColorRect.new()  # 황동 점
	gem.color = SacredPalette.BRASS_400
	gem.size = Vector2(8, 8)
	panel.add_child(gem)
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", LINE_PX)
	lbl.add_theme_color_override("font_color", color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.position = Vector2(PAD + 28.0, _y)
	lbl.size = Vector2(W - PAD * 2.0 - 28.0, 10)
	panel.add_child(lbl)
	lbl.text = LabelUtils.keep_words(
			text, lbl.get_theme_font("font"), lbl.get_theme_font_size("font_size"), lbl.size.x
	)
	lbl.size.y = lbl.get_minimum_size().y
	gem.position = Vector2(PAD + 4.0, _y + lbl.get_line_height() * 0.5 - 4.0).round()
	_y += lbl.size.y + 12.0


func _button(text: String, variation: String, x: float, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.theme_type_variation = variation
	btn.add_theme_font_size_override("font_size", 16)
	btn.position = Vector2(x, _y)
	btn.size = BTN
	btn.pressed.connect(func() -> void:
		if not _chosen:
			_chosen = true
			action.call())
	panel.add_child(btn)
	SacredTheme.animate_button(btn)
	return btn
