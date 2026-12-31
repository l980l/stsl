# scenes/map/map_deck_viewer.gd
# 지도의 덱 보기: 덱 전체를 한 격자에 놓고, 마우스를 올린 카드를 창 위로 꺼내 키운다.
extends "res://scenes/components/deck_viewer_frame.gd"

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const _COLUMNS := 8
const _CELL := Vector2(137, 195)
const _CARD_POS := Vector2(-1.75, -5.0)
const _CARD_PIVOT := Vector2(70.0, 200.0)
const _CARD_SCALE := 0.975
const _HOVER_SCALE := 1.5
const _WHEEL_STEP := 40

var _title: String
var _cards: Array
var _scroll := ScrollContainer.new()
var _wheel_scrolls := false  # 창 위로 꺼낸 카드가 휠을 가로채므로 한 번 꺼낸 뒤부터 직접 굴린다
var _tweens := {}  # 카드 노드 → 크기를 바꾸는 트윈
var _cells := {}  # 꺼낸 카드 노드 → 돌아갈 칸


func _init(title: String, cards: Array) -> void:
	_title = title
	_cards = cards
	super({
		"height": 700.0, "backdrop": Color(SacredPalette.INK_1000, 0.85), "margin": Vector2(20, 14),
		"rule_y": 62.0, "close_y": 12.0,
	})


func _ready() -> void:
	var title_label := Label.new()
	title_label.theme_type_variation = "TitleLabel"
	title_label.text = _title
	title_label.add_theme_font_size_override("font_size", 22)
	body.add_child(title_label)
	# 자리 잡기 전 너비로 재면 도트 글자가 작게 줄어든다
	LabelUtils.fit_text(title_label, 22, 14, 1180.0 if PixelSprite.enabled else -1.0)
	var clip := Control.new()
	clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(clip)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.add_child(_scroll)
	SacredTheme.style_sacred_scrollbar(_scroll)
	var grid := GridContainer.new()
	grid.columns = _COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(grid)
	for card: Resource in _cards:
		grid.add_child(_make_cell(card))
	super()


func _input(event: InputEvent) -> void:
	if not _wheel_scrolls or _is_closing or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		_scroll.scroll_vertical -= _WHEEL_STEP
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_scroll.scroll_vertical += _WHEEL_STEP
	else:
		return
	get_viewport().set_input_as_handled()


func _make_cell(card: Resource) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = _CELL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var node: Control = CARD_SCENE.instantiate()
	GameSettings.apply_card_transform(node, _CARD_POS, _CARD_PIVOT, _CARD_SCALE)
	node.setup(card, node.Mode.REWARD)
	cell.add_child(node)
	node.card_hovered.connect(_on_card_hovered.bind(node).unbind(1))
	node.card_unhovered.connect(_on_card_unhovered.bind(node).unbind(1))
	return cell


func _on_card_hovered(node: Control) -> void:
	_wheel_scrolls = true
	if not _is_closing and node.get_parent() != overlay:
		_cells[node] = node.get_parent()
		node.reparent(overlay, true)
	node.z_index = 50
	_resize(node, _HOVER_SCALE, 0.22)


func _on_card_unhovered(node: Control) -> void:
	_resize(node, _CARD_SCALE, 0.16).tween_callback(_put_back.bind(node))


func _resize(node: Control, to_scale: float, time: float) -> Tween:
	if node in _tweens:
		_tweens[node].kill()
	var tween := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(node, "scale", GameSettings.get_card_scale(to_scale), time)
	_tweens[node] = tween
	return tween


func _put_back(node: Control) -> void:
	node.z_index = 0
	if node in _cells:
		node.reparent(_cells[node], false)
		_cells.erase(node)
		GameSettings.apply_card_transform(node, _CARD_POS, _CARD_PIVOT, _CARD_SCALE)
