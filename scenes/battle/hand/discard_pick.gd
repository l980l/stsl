# scenes/battle/hand/discard_pick.gd
# 버릴 카드 고르기: 손패에서 한 장을 누르고 확인한다. 명상처럼 버리지 않아도 되는 카드는 건너뛸 수 있다.
extends Node

signal opened
signal closed

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const HandView := preload("res://scenes/battle/hand/hand_view.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")

var in_progress := false
var owner_id := ""  # 카드를 쓴 영웅. 그 영웅의 손패에서만 고른다 ("" 이면 모두)
var overlay: CanvasLayer = null

var _board: BattleBoard
var _hand: HandView
var _picked: Resource = null
var _confirm_btn: Button = null
var _is_optional := false


func _init(board: BattleBoard, hand: HandView) -> void:
	_board = board
	_hand = hand


func on_requested(action: String, _draw_count: int) -> void:
	if in_progress:
		return
	_is_optional = action == "discard_optional"
	owner_id = BattleManager.get_pending_discard_owner()
	var selectable: Array = DeckManager.get_hand(owner_id) if owner_id != "" else DeckManager.hand
	if selectable.is_empty():  # 명상은 빈 손에서도 쓸 수 있다. 고를 카드가 없으면 바로 건너뛴다.
		if _is_optional:
			BattleManager.resolve_pending_discard_pick(null)
		return
	in_progress = true
	_picked = null
	for node: Variant in _hand.cards:
		if is_instance_valid(node):
			var allowed := _can_pick(node.get_meta("_card_res", null))
			node.set_disabled(not allowed)
			node.set_pick_selectable(allowed)
	_show_overlay()
	opened.emit()


func on_card_clicked(card: Resource) -> void:
	if not in_progress or not _can_pick(card):
		return
	for node: Variant in _hand.cards:
		if is_instance_valid(node):
			node.hide_glow()
	_picked = card
	var picked_node := _hand.node_of(card)
	if picked_node != null:
		picked_node.set_glow_color(SacredPalette.BRASS_500)
		picked_node.show_glow(2.2)
	_confirm_btn.disabled = false


func confirm() -> void:
	if _picked != null:
		_resolve(_picked)


func skip() -> void:
	if _is_optional:
		_resolve(null)


func _can_pick(card: Resource) -> bool:
	return card != null and (owner_id == "" or card.owner_id == owner_id)


func _resolve(card: Resource) -> void:
	_close()
	BattleManager.resolve_pending_discard_pick(card)


func _close() -> void:
	in_progress = false
	_picked = null
	_confirm_btn = null
	owner_id = ""
	_is_optional = false
	for node: Variant in _hand.cards:
		if is_instance_valid(node):
			node.set_pick_selectable(false)
			node.hide_glow()
	if overlay != null:
		overlay.queue_free()
		overlay = null
	closed.emit()


func _show_overlay() -> void:
	overlay = CanvasLayer.new()
	overlay.layer = 5
	_board.stage.add_child(overlay)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(root)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	root.add_child(column)
	column.position = Vector2(Layout.WINDOW_W / 2.0 - 100.0, Layout.BOTTOM_Y - 360.0)

	var title := Label.new()
	title.text = tr(
			"ui.battle.modal.discard_optional.title" if _is_optional
			else "ui.battle.modal.discard_pick.title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	title.add_theme_font_size_override("font_size", 18)
	column.add_child(title)
	BattleDots.attach_text(title)

	_confirm_btn = _make_button("ui.battle.modal.discard_pick.confirm", 44, confirm)
	_confirm_btn.theme_type_variation = "PrimaryButton"
	_confirm_btn.disabled = true
	column.add_child(_confirm_btn)
	SacredTheme.animate_button(_confirm_btn)
	if _is_optional:
		var skip_btn := _make_button("ui.battle.modal.discard_optional.skip", 36, skip)
		column.add_child(skip_btn)
		SacredTheme.animate_button(skip_btn)


func _make_button(text_key: String, height: float, on_pressed: Callable) -> Button:
	var btn := Button.new()
	btn.text = tr(text_key)
	btn.custom_minimum_size = Vector2(200, height)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(on_pressed)
	return btn
