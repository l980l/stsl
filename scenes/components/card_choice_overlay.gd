# scenes/components/card_choice_overlay.gd
# 덱에서 카드 1장을 고르는 공용 오버레이.
# 상점(제거·강화), 휴식처(강화), 이벤트(제거, 취소 불가)에서 쓴다.
# 카드 고르기 화면만 맡는다 — 실제 제거·강화와 뒤처리는 confirmed 시그널을 받는 쪽이 한다.
extends CanvasLayer

## 카드 선택 확정 시 발신. 인자는 선택된 카드 Resource.
signal confirmed(card: Resource)
## 닫히기 시작할 때 발신. 0.12초 뒤 스스로 사라진다.
signal closing

const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const SCREEN := Vector2(1920.0, 1080.0)
const PANEL_SIZE := Vector2(1300.0, 600.0)
const PANEL_POS := (SCREEN - PANEL_SIZE) * 0.5
const COLUMNS := 8
const WHEEL_STEP := 40
# 목록 카드: 기본 배율·자리. 마우스를 올리면 1.5배로 키운다.
const CARD_CELL := Vector2(137.0, 195.0)
const CARD_POS := Vector2(-1.75, -5.0)
const CARD_PIVOT := Vector2(70.0, 200.0)
const CARD_SCALE := 0.975
const CARD_HOVER_SCALE := 1.5
const CLOSED_SCALE := Vector2(0.9, 0.9)

var _cancelable: bool = true
var _overlay: Control = null
var _group: Control = null
var _scroll: ScrollContainer = null
var _wheel_ready: bool = true
var _card_parents: Dictionary = {}
var _card_tweens: Dictionary = {}
var _selected_card: Resource = null
var _selected_node: Control = null
var _confirm_btn: Button = null
var _closing: bool = false


# deck: 표시할 카드 배열.
# opts: {cancelable, title_text, confirm_text, wheel_after_hover}
#   wheel_after_hover — 카드에 한 번 마우스를 올린 뒤부터 휠을 직접 처리한다(상점 강화 목록).
func open(deck: Array, opts: Dictionary = {}) -> void:
	_cancelable = opts.get("cancelable", true)
	_wheel_ready = not opts.get("wheel_after_hover", false)
	layer = 10

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_overlay)
	_build_dim()

	_group = Control.new()
	_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.pivot_offset = SCREEN * 0.5
	_group.scale = CLOSED_SCALE
	_group.modulate.a = 0.0
	_overlay.add_child(_group)

	var column := _build_panel(opts.get("title_text", ""))
	if _cancelable:
		_build_close_button()
	var grid := _build_grid(column)
	for card: Resource in deck:
		_add_card(grid, card)
	_build_confirm_row(column, opts.get("confirm_text", ""))

	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_group, "scale", Vector2.ONE, 0.15)
	tw.parallel().tween_property(_group, "modulate:a", 1.0, 0.15)


func close() -> void:
	if _closing:
		return
	_closing = true
	closing.emit()
	for tw: Tween in _card_tweens.values():
		if tw.is_valid():
			tw.kill()
	_card_tweens.clear()
	var tw := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_group, "scale", CLOSED_SCALE, 0.12)
	tw.parallel().tween_property(_group, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)


func _input(ev: InputEvent) -> void:
	if _closing:
		return
	# 휠 스크롤
	if _wheel_ready and ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll.scroll_vertical -= WHEEL_STEP
			get_viewport().set_input_as_handled()
		elif ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll.scroll_vertical += WHEEL_STEP
			get_viewport().set_input_as_handled()
	# ESC — 취소 가능할 때만
	if _cancelable and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _build_dim() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	if _cancelable:
		dim.gui_input.connect(func(ev: InputEvent) -> void:
			if _is_left_press(ev):
				close()
		)
	_overlay.add_child(dim)


# 제목이 놓인 패널을 만들고, 목록과 확인 버튼이 이어질 세로 칸을 돌려준다.
func _build_panel(title_text: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	panel.position = PANEL_POS
	_group.add_child(panel)

	_add_strip(SacredTheme.make_top_fade_tex(), PANEL_POS, Vector2(PANEL_SIZE.x, 80.0))
	_add_strip(
		SacredTheme.make_center_bright_h_tex(),
		PANEL_POS + Vector2(20.0, 60.0),
		Vector2(1260.0, 2.0)
	)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.clip_children = Control.CLIP_CHILDREN_ONLY
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = title_text
	title.add_theme_font_size_override("font_size", 20)
	column.add_child(title)
	LabelUtils.fit_text(title, 20, 14)
	return column


func _add_strip(texture: Texture2D, pos: Vector2, size: Vector2) -> void:
	var strip := TextureRect.new()
	strip.texture = texture
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_SCALE
	strip.position = pos
	strip.size = size
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_group.add_child(strip)


func _build_close_button() -> void:
	var btn := Button.new()
	btn.theme_type_variation = "IconButton"
	btn.text = "✕"
	btn.add_theme_font_size_override("font_size", 20)
	btn.custom_minimum_size = Vector2(40.0, 40.0)
	btn.pressed.connect(close)
	_group.add_child(btn)
	btn.position = PANEL_POS + Vector2(PANEL_SIZE.x - 56.0, 12.0)
	btn.size = Vector2(40.0, 40.0)
	SacredTheme.animate_button(btn)


func _build_grid(column: VBoxContainer) -> GridContainer:
	var clip_box := Control.new()
	clip_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(clip_box)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.clip_contents = true
	clip_box.add_child(_scroll)
	SacredTheme.style_sacred_scrollbar(_scroll)

	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	_scroll.add_child(margin)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	margin.add_child(grid)
	return grid


func _add_card(grid: GridContainer, card: Resource) -> void:
	var cell := Control.new()
	cell.custom_minimum_size = CARD_CELL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	grid.add_child(cell)

	var node: Control = CARD_SCENE.instantiate()
	GameSettings.apply_card_transform(node, CARD_POS, CARD_PIVOT, CARD_SCALE)
	node.setup(card, node.Mode.REWARD)
	cell.add_child(node)

	node.card_hovered.connect(func(_c: Resource) -> void: _show_card_hover(node))
	node.card_unhovered.connect(func(_c: Resource) -> void: _clear_card_hover(node))
	node.gui_input.connect(func(ev: InputEvent) -> void:
		if _is_left_press(ev):
			_on_select_card(card, node)
	)


func _build_confirm_row(column: VBoxContainer, confirm_text: String) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_add_row_spacer(row)
	_confirm_btn = Button.new()
	_confirm_btn.text = confirm_text
	_confirm_btn.custom_minimum_size = Vector2(200.0, 44.0)
	_confirm_btn.add_theme_font_size_override("font_size", 16)
	_confirm_btn.disabled = true
	_confirm_btn.pressed.connect(_on_confirm)
	row.add_child(_confirm_btn)
	SacredTheme.animate_button(_confirm_btn)
	_add_row_spacer(row)


func _add_row_spacer(row: HBoxContainer) -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)


static func _is_left_press(ev: InputEvent) -> bool:
	return ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT


# 키운 카드가 목록 칸에 잘리지 않도록 잠시 오버레이로 옮긴다.
func _show_card_hover(node: Control) -> void:
	if node in _card_tweens:
		_card_tweens[node].kill()
	_wheel_ready = true
	if node.get_parent() != _overlay:
		_card_parents[node] = node.get_parent()
		node.reparent(_overlay, true)
	node.z_index = 50
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "scale", GameSettings.get_card_scale(CARD_HOVER_SCALE), 0.22)
	_card_tweens[node] = tw


func _clear_card_hover(node: Control) -> void:
	if node in _card_tweens:
		_card_tweens[node].kill()
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "scale", GameSettings.get_card_scale(CARD_SCALE), 0.16)
	tw.tween_callback(_return_card.bind(node))
	_card_tweens[node] = tw


func _return_card(node: Control) -> void:
	node.z_index = 0
	if node not in _card_parents:
		return
	var cell: Node = _card_parents[node]
	_card_parents.erase(node)
	if is_instance_valid(cell):
		node.reparent(cell, false)
		GameSettings.apply_card_transform(node, CARD_POS, CARD_PIVOT, CARD_SCALE)


func _on_select_card(card: Resource, node: Control) -> void:
	if is_instance_valid(_selected_node):
		_selected_node.tween_glow(0.0, 0.12)
	_selected_card = card
	_selected_node = node
	node.tween_glow(1.0, 0.15)
	_confirm_btn.disabled = false


func _on_confirm() -> void:
	if _selected_card == null or _closing:
		return
	confirmed.emit(_selected_card)
	close()
