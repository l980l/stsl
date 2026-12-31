# scenes/debug/vfx_preview_stage.gd
# VFX 프리뷰 두 장면의 공통 무대: 시전자·타겟 자리(드래그), 재생 입력, 자동 반복, 임팩트 표시.
# 빈 곳 클릭 → 타겟 지점 이동+재생. 무엇을 어떻게 재생할지는 각 프리뷰가 정한다.
extends Node2D

const _ACTOR_H := 192.0
# 캐릭터 노드 자리에서 발까지. battle_scene 과 동일 (SLOT_H 280 - 184)
const _FOOT_OFFSET_Y := 96.0
const _AUTO_INTERVAL := 1.8
# 4-way 비교 — 파티클 배율과 놓는 자리
const _COMPARE := [[0.1, -540.0], [0.25, -180.0], [0.5, 180.0], [1.0, 540.0]]

var _actor_w := 96.0
var _caster_pos := Vector2(420, 540)
var _target_pos := Vector2(1500, 540)
var _selected: Dictionary
var _compare_4way := false  # 한 번에 x0.1/x0.25/x0.5/x1.0 동시 spawn
var _info: Label
var _impact_label: Label  # 임팩트 시점 시각 마커 — VFX 의 screen_effect 콜백
var _dragging: int = -1  # 0=시전자, 1=타겟, -1=없음
var _auto := false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		_play(_selected)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(get_global_mouse_position())
		else:
			_dragging = -1
	elif event is InputEventMouseMotion and _dragging >= 0:
		if _dragging == 0:
			_caster_pos = get_global_mouse_position()
		else:
			_target_pos = get_global_mouse_position()
		queue_redraw()


func _draw() -> void:
	_draw_actor(_caster_pos, Color(1.0, 0.8, 0.3, 0.9), "시전자")
	_draw_actor(_target_pos, Color(1.0, 0.4, 0.4, 0.9), "타겟")


func _update_info() -> void:
	pass


func _play(_entry: Dictionary) -> void:
	pass


func _select_and_play(entry: Dictionary) -> void:
	_selected = entry
	_update_info()
	_play(entry)


# 어두운 배경(가산 블렌드 글로우 확인용)과 왼쪽 위 조작 칸
func _build_panel(title_text: String) -> VBoxContainer:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var panel := VBoxContainer.new()
	panel.position = Vector2(24, 8)
	add_child(panel)
	_add_text(panel, title_text)
	return panel


func _add_text(panel: Control, text: String, color: Color = Color.TRANSPARENT) -> Label:
	var label := Label.new()
	label.text = text
	if color != Color.TRANSPARENT:
		label.add_theme_color_override("font_color", color)
	panel.add_child(label)
	return label


func _add_button(row: Control, text: String, width: float, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 0.0)
	button.pressed.connect(on_press)
	row.add_child(button)
	return button


func _add_check(row: Control, text: String, on_toggle: Callable) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.toggled.connect(on_toggle)
	row.add_child(check)
	return check


func _add_auto_check(panel: Control) -> void:
	_add_check(panel, "자동 반복 (1.8s)", func(on: bool) -> void: _auto = on)


# 파티클 갯수 토글 — 다음 VFX spawn 부터 즉시 반영 (GameSettings.particle_quality)
func _add_particle_row(panel: Control) -> void:
	var label := _add_text(panel, "파티클 갯수 (현재: %s)" % GameSettings.particle_key)
	var row := HBoxContainer.new()
	panel.add_child(row)
	for i in GameSettings.PARTICLE_KEYS.size():
		_add_button(row, "x" + str(GameSettings.PARTICLE_VALUES[i]), 80.0, func() -> void:
			GameSettings.set_particle_quality(GameSettings.PARTICLE_KEYS[i])
			label.text = "파티클 갯수 (현재: %s)" % GameSettings.particle_key
			_update_info())


func _add_compare_check(row: Control) -> CheckBox:
	return _add_check(
		row,
		"4-way 비교 (x0.1 | x0.25 | x0.5 | x1.0 동시 spawn)",
		func(on: bool) -> void: _compare_4way = on
	)


# 조작 칸을 다 채운 뒤: 설명 글, 화면 가운데 임팩트 표시, 자동 반복 시계
func _finish_panel(panel: Control) -> void:
	_info = _add_text(panel, "")
	_update_info()
	_impact_label = Label.new()
	_impact_label.add_theme_font_size_override("font_size", 36)
	_impact_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_impact_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_impact_label.add_theme_constant_override("outline_size", 6)
	_impact_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_impact_label.modulate.a = 0.0
	add_child(_impact_label)

	var timer := Timer.new()
	timer.wait_time = _AUTO_INTERVAL
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		if _auto:
			_play(_selected))
	add_child(timer)


func _add_fx(script: GDScript) -> Node2D:
	var fx: Node2D = script.new()
	add_child(fx)
	fx.position = Vector2.ZERO
	return fx


# 임팩트 시점에 화면을 번쩍이고 marker 글을 띄운다.
func _watch_impact(fx: Node2D, marker: String) -> void:
	if not fx.has_signal("screen_effect"):
		return
	fx.connect("screen_effect", _preview_flash)
	fx.connect("screen_effect", _show_impact_marker.bind(marker))


func _show_impact_marker(marker: String) -> void:
	_impact_label.text = marker
	_impact_label.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_impact_label, "modulate:a", 1.0, 0.05)
	tween.tween_interval(0.7)
	tween.tween_property(_impact_label, "modulate:a", 0.0, 0.3)


func _preview_flash() -> void:
	var flash := ColorRect.new()
	flash.color = Color(0.86, 0.92, 1.0)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.modulate.a = 0.0
	add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash, "modulate:a", 0.6, 0.03)
	tween.tween_property(flash, "modulate:a", 0.0, 0.3)
	tween.tween_callback(flash.queue_free)


# 비교 모드 — 각 타겟 위 라벨. VFX 지속 시간만큼 페이드아웃.
func _spawn_compare_label(target_pos: Vector2, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 4)
	label.position = target_pos + Vector2(-40.0, -180.0)
	label.size = Vector2(80, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	var tween := create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.tween_callback(label.queue_free)


func _foot_pos(center: Vector2) -> Vector2:
	return center + Vector2(0.0, _FOOT_OFFSET_Y)


# 사각형 내부 클릭은 드래그, 빈 곳은 타겟 이동+재생
func _press(point: Vector2) -> void:
	if _actor_rect(_caster_pos).has_point(point):
		_dragging = 0
	elif _actor_rect(_target_pos).has_point(point):
		_dragging = 1
	else:
		_target_pos = point
		queue_redraw()
		_play(_selected)


func _actor_rect(center: Vector2) -> Rect2:
	var rect_size := Vector2(_actor_w, _ACTOR_H)
	return Rect2(center - rect_size * 0.5, rect_size)


# 인게임 캐릭터 그림 영역. 가운데 점 = 노드 자리, 십자 = 발(set_ground_anchor 로 주입되는 점)
func _draw_actor(center: Vector2, color: Color, label: String) -> void:
	var rect := _actor_rect(center)
	draw_rect(rect, Color(color, 0.10), true)
	draw_rect(rect, color, false, 1.5)
	draw_circle(center, 4.0, color)
	var foot := _foot_pos(center)
	draw_line(foot - Vector2(8.0, 0.0), foot + Vector2(8.0, 0.0), color, 2.0)
	draw_line(foot - Vector2(0.0, 4.0), foot + Vector2(0.0, 4.0), color, 2.0)
	var font := ThemeDB.fallback_font
	var left := HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font, rect.position + Vector2(-2.0, -6.0), label, left, -1, 14)
	draw_string(font, foot + Vector2(10.0, 4.0), "foot", left, -1, 11, Color(color, 0.7))
