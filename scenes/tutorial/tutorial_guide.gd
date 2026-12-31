# scenes/tutorial/tutorial_guide.gd
# 튜토리얼 안내의 겉모습 — 볼 곳만 남기고 어둡게 덮기, 황동 꺾쇠, 말 상자, 카드 끄는 손, 나가기 단추.
# 무엇을 언제 보여 줄지는 tutorial_coach.gd 가 정한다. 여기서는 받은 자리를 매 프레임 따라가기만 한다.
extends CanvasLayer

signal clicked  # 읽는 단계에서 화면을 눌렀다 (Space·Enter 도 같다)
signal missed  # 따라 하는 단계에서 엉뚱한 곳을 눌렀다
signal exit_requested

const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const SPOTLIGHT := preload("res://assets/shaders/tutorial_spotlight.gdshader")
const HAND := preload("res://assets/pixel/ui/cursors/grabbing_64.png")

const SCREEN := Vector2(1920, 1080)
const PANEL_W := 720.0
const PAD := Vector2(28, 22)
const TEXT_PX := 26
const NOTE_PX := 16
const HOLE_PAD := 10.0
const MAX_HOLES := 4
const EDGE := 16.0
const HAND_TIME := 1.7
# 스스로 싸우는 동안의 말 상자: 차례 표시 바로 아래, 시너지 그림과 적 사이의 빈 띠.
# 세 줄까지는 카메라가 가까이 와도 물러나도 체력과 예고를 가리지 않는다.
const DOCK := Vector2(100, 72)
const DOCK_W := 980.0
const DOCK_PAD_Y := 10.0

enum Wait { CLICK, HOVER, ACT, FREE }

var wait := Wait.CLICK
var quiet := false: set = _set_quiet  # 카드를 끌거나 효과가 도는 동안 덮개와 손을 치운다
var focus := Callable()  # () -> Array[Rect2]  볼 곳
var avoid := Callable()  # () -> Array[Rect2]  말 상자가 가리면 안 되는 곳
var drag_path := Callable()  # () -> Array[Vector2]  [카드, 놓을 곳]. 없으면 []

var panel: Panel
var body: RichTextLabel
var exit_button: Button
var _count: Label
var _note: Label
var _dim: ColorRect
var _marks: Control
var _hand: Sprite2D
var _path: Array = []
var _hand_go := 0.0
var _tail: TextureRect
var _panel_tween: Tween
var _glide: Tween
var _dim_strength := 0.0
var _dim_goal := 0.0
var mouse_at := Vector2(-1, -1)  # 마지막으로 지나간 마우스 자리
var _rects: Array[Rect2] = []
var _placed_rects: Array[Rect2] = []
var _moved_for := 0.0
var _place_in := 0  # 이만큼의 프레임 뒤에 자리를 다시 잡는다
var _clock := 0.0
var _shown_for := 0.0
var _nudge := 0.0


func _ready() -> void:
	layer = 8  # 전투 화면(5) 위, 설정 단추(9)·설정 창(10)·도감(50) 아래
	_dim = ColorRect.new()
	_dim.size = SCREEN
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.material = ShaderMaterial.new()
	(_dim.material as ShaderMaterial).shader = SPOTLIGHT
	_dim.visible = false
	add_child(_dim)

	_marks = Control.new()
	_marks.size = SCREEN
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)

	_build_panel()

	_hand = Sprite2D.new()
	_hand.texture = HAND
	_hand.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hand.visible = false
	add_child(_hand)

	_build_exit_button()


func _build_panel() -> void:
	panel = Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(SacredPalette.INK_1000, 0.97)
	box.border_color = SacredPalette.BRASS_500
	box.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", box)
	panel.size = Vector2(PANEL_W, 140)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	add_child(panel)

	_tail = TextureRect.new()
	_tail.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tail.modulate = SacredPalette.BRASS_300
	_tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_tail)

	body = RichTextLabel.new()
	body.bbcode_enabled = true
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("normal_font_size", TEXT_PX)
	body.add_theme_color_override("default_color", SacredPalette.BONE_100)
	body.add_theme_constant_override("line_separation", 8)
	body.position = PAD
	body.size = Vector2(PANEL_W - PAD.x * 2.0, 60)
	panel.add_child(body)

	_count = _note_label(HORIZONTAL_ALIGNMENT_LEFT, SacredPalette.FG_3)
	_note = _note_label(HORIZONTAL_ALIGNMENT_RIGHT, SacredPalette.BRASS_300)


func _note_label(align: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", NOTE_PX)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size = Vector2(PANEL_W - PAD.x * 2.0, 22)
	panel.add_child(lbl)
	return lbl


# 도감 단추 바로 왼쪽 (2026-10-04 사용자 결정: 40×40, 간격 10, 위 10).
func _build_exit_button() -> void:
	exit_button = Button.new()
	exit_button.theme_type_variation = "IconButton"
	exit_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	exit_button.offset_left = -150
	exit_button.offset_right = -110
	exit_button.offset_top = 10
	exit_button.offset_bottom = 50
	exit_button.icon = preload("res://assets/art/ui/back_arrow.svg")
	IconUtils.dress_icon_button(exit_button, "back_arrow")
	exit_button.expand_icon = true
	exit_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	exit_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	exit_button.focus_mode = Control.FOCUS_NONE
	exit_button.disabled = true
	exit_button.pressed.connect(func() -> void: exit_requested.emit())
	add_child(exit_button)


# ── 보여 주기 ──

## text 의 *별표* 사이는 황동색으로 강조한다. count 는 "3 / 11" 같은 진행 표시.
func show_step(text: String, count: String, note: String, how: Wait) -> void:
	wait = how
	_shown_for = 0.0
	_rects = _focus_now()
	set_text(text, count, note)
	_place(false)
	_dim_goal = [0.58, 0.5, 0.34, 0.0][how]
	_clock = 0.0
	panel.visible = true
	panel.modulate.a = 0.0
	_kill_panel_tween()
	_panel_tween = create_tween()
	_panel_tween.tween_property(panel, "modulate:a", 1.0, 0.18)


## 단계는 그대로 두고 글만 바꾼다 (남은 횟수, 언어 변경, 마우스를 올린 뒤의 안내)
func set_text(text: String, count: String, note: String) -> void:
	var font := body.get_theme_font("normal_font")
	var parts := LabelUtils.keep_words(
			text, font, body.get_theme_font_size("normal_font_size"), _width() - PAD.x * 2.0
	).split("*")
	var out := ""
	for i in parts.size():
		out += (
				parts[i]
				if i % 2 == 0
				else "[color=#%s]%s[/color]" % [SacredPalette.BRASS_300.to_html(false), parts[i]]
		)
	body.text = out
	_count.text = count
	set_note(note)
	var before := panel.size
	_fit()
	if is_showing() and panel.size != before:  # 글이 길어지거나 짧아지면 자리를 다시 잡는다
		_place_in = 2  # 언어가 바뀌면 전투 화면의 이름표도 새로 놓이므로 그 뒤에


func set_note(note: String) -> void:
	_note.text = note


func hide_step() -> void:
	_dim_goal = 0.0
	_rects.clear()
	_hand.visible = false
	if not panel.visible:
		return
	_kill_panel_tween()
	_panel_tween = create_tween()
	_panel_tween.tween_property(panel, "modulate:a", 0.0, 0.12)
	_panel_tween.tween_callback(panel.hide)


func set_exit(enabled: bool, tip: String) -> void:
	exit_button.disabled = not enabled
	exit_button.tooltip_text = tip


## 엉뚱한 곳을 눌렀을 때 볼 곳을 한 번 크게 짚는다.
func nudge() -> void:
	_nudge = 1.0


func is_showing() -> bool:
	return panel.visible and _shown_for > 0.0


func _set_quiet(on: bool) -> void:
	quiet = on
	if on:
		_hand.visible = false


func _kill_panel_tween() -> void:
	if _panel_tween != null and _panel_tween.is_valid():
		_panel_tween.kill()


func _width() -> float:
	return DOCK_W if wait == Wait.FREE else PANEL_W


func _fit() -> void:
	var inner := _width() - PAD.x * 2.0
	var free := wait == Wait.FREE
	body.position.y = DOCK_PAD_Y if free else PAD.y
	body.size = Vector2(inner, 10)
	var h := body.get_content_height()
	body.size.y = h
	var foot := body.position.y + h + (6.0 if free else 14.0)
	for lbl: Label in [_count, _note]:
		lbl.position = Vector2(PAD.x, foot)
		lbl.size.x = inner
	panel.size = Vector2(_width(), foot + 22.0 + body.position.y - 4.0)


# ── 자리 잡기 ──

func _focus_now() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if focus.is_valid():
		for r: Rect2 in focus.call():
			if not r.has_area():
				continue
			var hole := r.grow(HOLE_PAD)
			for i in range(out.size() - 1, -1, -1):  # 겹치는 칸은 하나로 묶는다
				if out[i].intersects(hole):
					hole = hole.merge(out[i])
					out.remove_at(i)
			if out.size() < MAX_HOLES:
				out.append(hole)
	return out


# 화면을 훑어, 볼 곳과 중요한 숫자를 가리지 않으면서 볼 곳에 가장 가까운 자리를 고른다.
func _place(glide: bool) -> void:
	_placed_rects = _rects.duplicate()
	_moved_for = 0.0
	_place_in = 0
	var goal := DOCK
	if wait != Wait.FREE:
		goal = _best_spot(_rects, avoid.call() if avoid.is_valid() else [])
	_point_tail(goal)
	if _glide != null and _glide.is_valid():  # 먼저 미끄러지던 상자가 새 자리를 덮어쓰지 않게
		_glide.kill()
	if glide:
		_glide = create_tween()
		_glide.tween_property(
				panel, "position", goal, 0.2
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		panel.position = goal


func _best_spot(look: Array[Rect2], keep_clear: Array) -> Vector2:
	var size := panel.size
	var best := (SCREEN - size) * 0.5
	var best_cost := INF
	var x := EDGE
	while x <= SCREEN.x - size.x - EDGE:
		var y := 64.0
		while y <= SCREEN.y - size.y - EDGE:
			var here := Rect2(Vector2(x, y), size)
			var cost := 0.0
			for r: Rect2 in look:
				cost += here.grow(44.0).intersection(r).get_area() * 50.0
			for r: Rect2 in keep_clear:
				cost += here.grow(12.0).intersection(r).get_area() * 4.0
			if cost < best_cost:
				cost += (
						_gap(here, look[0])
						if not look.is_empty()
						else here.get_center().distance_to(Vector2(960, 470))
				)
				if cost < best_cost:
					best_cost = cost
					best = here.position
			y += 24.0
		x += 24.0
	return best.round()


## 카메라가 멈춘 뒤 coach 가 부른다.
func place_again() -> void:
	if is_showing():
		_rects = _focus_now()
		_place(true)


# 두 칸 사이의 거리. 나란히 놓인 자리를 조금 더 좋아하도록 가운데끼리의 어긋남도 더한다.
static func _gap(a: Rect2, b: Rect2) -> float:
	var ac := a.get_center()
	var bc := b.get_center()
	var dx := maxf(0.0, absf(ac.x - bc.x) - (a.size.x + b.size.x) * 0.5)
	var dy := maxf(0.0, absf(ac.y - bc.y) - (a.size.y + b.size.y) * 0.5)
	return Vector2(dx, dy).length() + ac.distance_to(bc) * 0.15


# 말 상자 가장자리에 볼 곳 쪽을 가리키는 화살표를 붙인다.
func _point_tail(at: Vector2) -> void:
	_tail.visible = wait != Wait.FREE and not _rects.is_empty()
	if not _tail.visible:
		return
	var here := Rect2(at, panel.size)
	var to := _rects[0].get_center()
	var from := here.get_center()
	var off := to - from
	var side := Vector2.ZERO
	var beyond := Vector2(absf(off.x) - here.size.x * 0.5, absf(off.y) - here.size.y * 0.5)
	if beyond.x > beyond.y:
		side = Vector2(signf(off.x), 0)
	else:
		side = Vector2(0, signf(off.y))
	_tail.texture = BattleDots.chevron(8, side.angle())
	_tail.size = _tail.texture.get_size() * 2.0
	_tail.stretch_mode = TextureRect.STRETCH_SCALE
	var spot := here.size * 0.5 + side * (here.size * 0.5 + Vector2(20, 20))
	if side.x == 0.0:
		spot.x = clampf(to.x - at.x, 40.0, here.size.x - 40.0)
	else:
		spot.y = clampf(to.y - at.y, 30.0, here.size.y - 30.0)
	_tail.set_meta("side", side)
	_tail.set_meta("spot", (spot - _tail.size * 0.5).round())


func _process(delta: float) -> void:
	_clock += delta
	_nudge = maxf(0.0, _nudge - delta * 1.6)
	var showing: bool = panel.visible and _panel_tween != null
	if showing:
		_shown_for += delta
		_rects = _focus_now()
		if _place_in > 0:
			_place_in -= 1
			if _place_in == 0:
				_place(false)
		_follow(delta)
	var goal := 0.0 if quiet else _dim_goal
	_dim_strength = move_toward(_dim_strength, goal, delta * 3.2)
	_dim.visible = _dim_strength > 0.01
	if _dim.visible:
		var mat := _dim.material as ShaderMaterial
		var holes: Array[Vector4] = []
		for r in _rects:
			holes.append(Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		while holes.size() < MAX_HOLES:
			holes.append(Vector4.ZERO)
		mat.set_shader_parameter("holes", holes)
		mat.set_shader_parameter("hole_count", _rects.size())
		mat.set_shader_parameter("strength", _dim_strength)
	_marks.queue_redraw()
	if _tail.visible and _tail.has_meta("spot"):
		var bob := roundf(absf(sin(_clock * 4.0)) * 4.0) * 2.0
		_tail.position = _tail.get_meta("spot") + _tail.get_meta("side") * bob
	_animate_hand()


# 카메라가 움직여 볼 곳이 달라지면, 멈춘 뒤에 말 상자를 다시 놓는다.
func _follow(delta: float) -> void:
	if wait == Wait.FREE or quiet:
		return
	var same := _rects.size() == _placed_rects.size()
	if same:
		for i in _rects.size():
			if (
					_rects[i].position.distance_to(_placed_rects[i].position) > 30.0
					or _rects[i].size.distance_to(_placed_rects[i].size) > 40.0
			):
				same = false
				break
	if same:
		_moved_for = 0.0
		return
	_moved_for += delta
	if _moved_for > 0.25:
		_place(true)


func _draw_marks() -> void:
	if quiet or not panel.visible:
		return
	var breath := roundf((sin(_clock * 4.0) * 0.5 + 0.5) * 3.0) * 2.0 + roundf(_nudge * 9.0) * 2.0
	var color := SacredPalette.BRASS_300.lerp(Color.WHITE, _nudge)
	_draw_path()
	for r in _rects:
		var b := r.grow(breath)
		b.position = (b.position * 0.5).round() * 2.0
		b.size = (b.size * 0.5).round() * 2.0
		var arm := minf(22.0, minf(b.size.x, b.size.y) * 0.4)
		for cx in [0.0, 1.0]:
			for cy in [0.0, 1.0]:
				var corner := b.position + b.size * Vector2(cx, cy)
				var sx: float = 1.0 - cx * 2.0
				var sy: float = 1.0 - cy * 2.0
				for part: Array in [[Color(0, 0, 0, 0.75), 2.0], [color, 0.0]]:
					var grow: float = part[1]
					_marks.draw_rect(
							Rect2(corner, Vector2(sx * arm, sy * 4.0)).abs().grow(grow), part[0]
					)
					_marks.draw_rect(
							Rect2(corner, Vector2(sx * 4.0, sy * arm)).abs().grow(grow), part[0]
					)


# 카드에서 놓을 곳까지 이어지는 화살표들. 손이 지나간 만큼 밝아진다.
func _draw_path() -> void:
	if not _hand.visible or _path.size() != 2:
		return
	var count := maxi(3, int((_path[0] as Vector2).distance_to(_path[1]) / 58.0))
	for i in range(1, count):
		var at := float(i) / count
		var spot := _along(at)
		var mark := BattleDots.chevron(6, (_along(at + 0.03) - _along(at - 0.03)).angle())
		var size := mark.get_size() * 2.0
		var lit := 0.95 if at <= _hand_go else 0.3
		_marks.draw_texture_rect(
				mark,
				Rect2((spot - size * 0.5).round(), size),
				false,
				Color(SacredPalette.BRASS_300, lit)
		)


func _along(t: float) -> Vector2:
	return (_path[0] as Vector2).lerp(_path[1], t) + Vector2(
			0, -90.0 * sin(clampf(t, 0.0, 1.0) * PI)
	)


func _animate_hand() -> void:
	_path = drag_path.call() if drag_path.is_valid() and panel.visible and not quiet else []
	_hand.visible = _path.size() == 2
	if not _hand.visible:
		return
	var t := fmod(_clock, HAND_TIME) / HAND_TIME
	var go := clampf((t - 0.18) / 0.5, 0.0, 1.0)
	_hand_go = go * go * (3.0 - 2.0 * go)
	_hand.position = _along(_hand_go).round()
	_hand.modulate.a = minf(clampf(t / 0.1, 0.0, 1.0), clampf((0.92 - t) / 0.12, 0.0, 1.0))


# ── 입력 ──

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		mouse_at = event.position
	if not is_showing() or quiet or wait == Wait.FREE:
		return
	if (
			event is InputEventKey
			and event.pressed
			and not event.echo
			and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]
	):
		if wait == Wait.CLICK and not _covered():
			_accept_click()
		return
	if not (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT
	):
		return
	if _covered() or exit_button.is_hovered():
		return
	if wait == Wait.CLICK:
		_accept_click()
	elif wait == Wait.HOVER:
		get_viewport().set_input_as_handled()
		missed.emit()
	else:
		for r in _rects:
			if r.has_point(event.position):
				return
		missed.emit()


func _accept_click() -> void:
	get_viewport().set_input_as_handled()
	if _shown_for >= 0.35:  # 앞 단계에서 연달아 누른 클릭으로 넘어가지 않게
		clicked.emit()


# 도감·설정처럼 안내보다 위에 뜬 창이나 단추가 마우스를 받고 있는가
func _covered() -> bool:
	var over := get_viewport().gui_get_hovered_control()
	if over == null:
		return false
	var host := over.get_canvas_layer_node()
	return host != null and host.layer > layer
