# scenes/battle/hand/card_drag.gd
# 카드를 끌어 대상에 놓는 흐름. 적과 아군을 모두 고르는 카드(혈전)는 적에게 놓으면 화살표가 그 적에서 이어지고,
# 빛나는 아군을 클릭하면 카드를 쓴다. 다른 곳 클릭·우클릭·ESC는 취소이고, 그때까지 손패와 에너지는 그대로다.
extends Node

signal started
signal ended
signal message_changed(text: String)

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const CardReadoutPanel := preload("res://scenes/battle/hand/card_readout_panel.gd")
const CardTargeting := preload("res://scenes/battle/hand/card_targeting.gd")
const DragArrow := preload("res://scenes/battle/hand/drag_arrow.gd")
const HandView := preload("res://scenes/battle/hand/hand_view.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const SlotBrackets := preload("res://scenes/battle/board/slot_brackets.gd")
const _CANCEL_DELAY := 0.25  # 집자마자 손패 위라고 취소로 보이지 않게
const _ENEMY_GLOW := Color(2.0, 0.6, 0.3)
const _ALLY_GLOW := Color(0.4, 2.0, 0.6)
const _DEAD_ALLY_GLOW := Color(1.0, 0.4, 2.0)
const _GOLD := Color(0.788, 0.659, 0.298)  # #c9a84c
const _GRAY := Color(0.45, 0.45, 0.45)
const _HINTS := {
	"enemy": "battle.drag_enemy",
	"enemy_ally": "battle.drag_enemy",
	"ally": "battle.drag_ally",
	"dead_ally": "battle.drag_dead_ally",
	"none": "battle.drag_release",
}

var card: Resource = null  # 끌고 있는 카드
# 이미 고른 적. -1 이 아니면 버튼을 뗀 채 아군을 클릭하기를 기다리는 중이다.
var ally_step_enemy := -1
var enabled := true  # 버릴 카드를 고르는 동안에는 끌 수 없다

var _board: BattleBoard
var _hand: HandView
var _readout: CardReadoutPanel
var _arrow: DragArrow
var _cancel_ready := false


func _init(board: BattleBoard, hand: HandView, readout: CardReadoutPanel) -> void:
	_board = board
	_hand = hand
	_readout = readout
	_arrow = DragArrow.new(board)


func on_drag_started(new_card: Resource, screen_pos: Vector2) -> void:
	if not enabled or not BattleManager.is_player_turn or not DeckManager.can_play(new_card):
		return
	if _hand.tutorial != null and not _hand.tutorial.can_play(new_card):
		return
	_arrow.clear()
	_arrow.start = screen_pos
	_arrow.end = screen_pos
	var node := _hand.node_of(new_card)
	if node != null:
		_arrow.start = node.get_meta("_fan_center", screen_pos)
		node.modulate = Color(1.0, 1.0, 1.0, 0.4)
	_cancel_ready = false
	get_tree().create_timer(_CANCEL_DELAY).timeout.connect(set.bind("_cancel_ready", true))
	pick_up(new_card)
	if CardTargeting.target_type(new_card, _board) != "none":
		_arrow.show()
	started.emit()


func on_drag_moved(_card: Resource, screen_pos: Vector2) -> void:
	if card == null:
		return  # 우클릭 등으로 이미 취소했다
	_arrow.end = screen_pos
	SacredTheme.set_named_cursor(cursor_for(screen_pos))
	var canceling := _cancel_ready and screen_pos.y >= Layout.BOTTOM_Y
	message_changed.emit(tr("battle.cancel_use") if canceling else _hint())
	if target_type() in ["enemy", "enemy_ally"]:
		aim_at(_board.enemy_at(screen_pos))


func on_drag_released(_card: Resource, screen_pos: Vector2) -> void:
	if card != null:
		drop(screen_pos)
	if ally_step_enemy < 0:  # 아군을 고를 때까지 전체 화면을 유지한다
		ended.emit()


## 카드를 집는다: 고를 수 있는 대상이 빛나고 커서가 쥔 손이 된다.
func pick_up(new_card: Resource) -> void:
	# 승리·패배 연출을 기다리는 동안에는 집지 않는다 — 숨은 마우스가 남지 않게
	if not enabled or not BattleManager.is_battle_active or not BattleManager.is_player_turn:
		return
	SacredTheme.set_named_cursor("grabbing")
	_hand.reset_fan()
	card = new_card
	_hand.hover_enabled = false
	_readout.show_card(card)
	message_changed.emit(_hint())
	match target_type():
		"enemy", "enemy_ally":
			_glow_enemies()
		"ally":
			_glow_heroes(func(_hero_id: String) -> bool: return true, _ALLY_GLOW)
		"dead_ally":
			_glow_heroes(
					func(hero_id: String) -> bool: return not TeamManager.is_alive(hero_id),
					_DEAD_ALLY_GLOW)


## 놓은 자리에 맞는 대상이 있으면 카드를 쓰고, 없으면 취소한다.
func drop(pos: Vector2) -> void:
	if pos.y < Layout.BOTTOM_Y:
		var kind := target_type()
		var enemy := _board.enemy_at(pos) if kind in ["enemy", "enemy_ally"] else -1
		if kind == "enemy_ally" and enemy >= 0 and CardTargeting.needs_ally_step(card):
			_start_ally_step(enemy)
			return
		var hero_id := ""
		if kind in ["ally", "dead_ally"]:
			hero_id = _board.hero_at(pos, kind == "ally")
		if kind == "none" or enemy >= 0:
			BattleManager.play_card(card, enemy)
		elif hero_id != "":
			BattleManager.play_card(card, -1, hero_id)
	cancel()


## 내려놓고 손패·커서·빛나는 칸을 되돌린다.
func cancel() -> void:
	_readout.clear()
	SacredTheme.clear_named_cursor()
	_arrow.clear()
	for node: Control in _hand.cards:
		if is_instance_valid(node):
			_hand.apply_state(node, node.get_meta("_card_res"))
			node.set_target_enemy_index(-1)
	card = null
	_hand.hover_enabled = true
	ally_step_enemy = -1
	message_changed.emit(tr("battle.msg_player_turn") if BattleManager.is_player_turn else "")
	_stop_glow(_board.enemy_slots)
	_stop_glow(_board.hero_slots)


## 겨누는 적에 맞춰 카드에 적힌 피해를 다시 계산한다. -1 이면 겨누는 적이 없다.
func aim_at(enemy_index: int) -> void:
	if _readout.card != card or _readout.target != enemy_index:
		_readout.show_card(card, enemy_index)
	var node := _hand.node_of(card)
	if node != null:
		node.set_target_enemy_index(enemy_index)


## 지금 골라야 하는 대상의 종류 (card_targeting.gd 와 같은 이름)
func target_type() -> String:
	return "ally" if ally_step_enemy >= 0 else CardTargeting.target_type(card, _board)


## 적 위 → attack, 아군 위 → ally, 취소할 자리나 잘못된 대상 → denied, 그 외 → grabbing
func cursor_for(pos: Vector2) -> String:
	if card == null:
		return "grabbing"
	if _cancel_ready and pos.y >= Layout.BOTTOM_Y:
		return "denied"
	var kind := target_type()
	if kind == "none":
		return "grabbing"
	if not _is_over_target(pos):
		return "denied"
	return "attack" if kind in ["enemy", "enemy_ally"] else "ally"


## 끌거나 아군을 고르는 중의 입력. 처리했으면 true
func handle_input(event: InputEvent) -> bool:
	if ally_step_enemy >= 0:
		_handle_ally_step(event)
		return true
	if (
			card != null and event is InputEventMouseButton
			and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	):
		cancel()
		get_viewport().set_input_as_handled()
		return true
	return false


func advance(delta: float) -> void:
	if card != null and _arrow.is_shown():
		var on_target := _arrow.end.y < Layout.BOTTOM_Y and _is_over_target(_arrow.end)
		_arrow.advance(delta, _GOLD if on_target else _GRAY)


func _hint() -> String:
	if ally_step_enemy >= 0:
		return tr("ui.battle.modal.ally_target.title")
	return tr(_HINTS[target_type()])


func _is_over_target(pos: Vector2) -> bool:
	match target_type():
		"enemy", "enemy_ally":
			return _board.enemy_at(pos) >= 0
		"ally":
			return _board.hero_at(pos, true) != ""
		"dead_ally":
			return _board.hero_at(pos, false) != ""
	return true


func _start_ally_step(enemy_index: int) -> void:
	ally_step_enemy = enemy_index
	var panel: ColorRect = _board.enemy_slots[enemy_index]["panel"]
	_arrow.start = panel.get_global_rect().get_center()
	_stop_glow(_board.enemy_slots)
	_glow_heroes(TeamManager.is_alive, _ALLY_GLOW)
	message_changed.emit(_hint())
	SacredTheme.set_named_cursor(cursor_for(_arrow.end))


func _handle_ally_step(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_arrow.end = event.global_position
		SacredTheme.set_named_cursor(cursor_for(_arrow.end))
	elif event is InputEventMouseButton and event.pressed:
		get_viewport().set_input_as_handled()
		if event.button_index == MOUSE_BUTTON_LEFT:
			var hero_id := _board.hero_at(event.global_position, true)
			if hero_id != "":
				BattleManager.play_card(card, ally_step_enemy, hero_id)
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_end_ally_step()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_end_ally_step()


func _end_ally_step() -> void:
	cancel()
	ended.emit()


func _glow_enemies() -> void:
	for i in range(_board.enemy_slots.size()):
		var panel: ColorRect = _board.enemy_slots[i]["panel"]
		if panel.visible and BattleManager.is_enemy_alive(i):
			SlotBrackets.start_glow(panel, _ENEMY_GLOW)


func _glow_heroes(filter: Callable, color: Color) -> void:
	for entry: Dictionary in _board.hero_slots:
		if entry["panel"].visible and filter.call(entry["hero_id"]):
			SlotBrackets.start_glow(entry["panel"], color)


func _stop_glow(entries: Array) -> void:
	for entry: Dictionary in entries:
		if entry["panel"].visible:
			SlotBrackets.stop_glow(entry["panel"])
