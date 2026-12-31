# scenes/battle/hand/hand_view.gd
# 부채꼴 손패: 지금 차례인 영웅의 카드를 놓고, 마우스를 올린 카드를 키운다.
extends Node

signal card_clicked(card: Resource)
signal drag_started(card: Resource, screen_pos: Vector2)
signal drag_moved(card: Resource, screen_pos: Vector2)
signal drag_released(card: Resource, screen_pos: Vector2)

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const CardReadoutPanel := preload("res://scenes/battle/hand/card_readout_panel.gd")
const CardTargeting := preload("res://scenes/battle/hand/card_targeting.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const _CARD_SCALE := 1.4
const _HOVER_SCALE := _CARD_SCALE * 1.4
const _CARD_PIVOT := Vector2(70, 100)
const _BASE_Y := 960.0
const _FAN_RADIUS := 1200.0
const _FAN_ANGLE_PER_CARD := 0.10
const _FAN_MAX_ANGLE := 0.9
# 카드 중심 간격 상한 — 카드 폭(140×1.4=196) + 여백. 적은 손패에서 제목이 겹치지 않게
const _MAX_GAP := 200.0
const _MOVE_TIME := 0.12
const _Z := 1500
const _Z_HOVER := 1700  # 다른 카드 위
const _HP_COST_RULES := ["cost_per_missing_hp", "cost_zero_below_hp"]

var cards: Array = []  # 손패 차례대로 놓인 카드 노드
var tutorial: Node = null  # 튜토리얼 레슨일 때만 있다
var hover_enabled := true  # 카드를 끄는 동안에는 다른 카드를 키우지 않는다

var _board: BattleBoard
var _readout: CardReadoutPanel


func _init(board: BattleBoard, readout: CardReadoutPanel) -> void:
	_board = board
	_readout = readout


## 손패를 다시 놓는다. 카드가 그대로면 노드(와 끌거나 올려 둔 상태)를 그대로 두고 내용만 맞춘다.
func refresh(force_rebuild: bool = false) -> void:
	_readout.refresh()
	# 적 차례와 차례 사이에는 빈 손패
	var hero_id: String = BattleManager.get_current_hero_id()
	var hand: Array = DeckManager.get_hand(hero_id) if hero_id != "" else []
	if not force_rebuild and _shows(hand):
		for i in range(hand.size()):
			cards[i].setup(hand[i], cards[i].Mode.HAND)
			apply_state(cards[i], hand[i])
		return
	var kept := _take_reusable(hand, force_rebuild)
	var places := _fan_places(hand.size())
	for i in range(hand.size()):
		var card: Resource = hand[i]
		var node: Control = kept.get(card)
		kept.erase(card)
		if node != null:
			_stop_tween(node)
			node.modulate = Color.WHITE
			_place(node, card, places[i], i)
			node.set_target_enemy_index(-1)
			node.get_parent().move_child(node, -1)  # 새로 만든 카드와 같은 앞뒤 차례
			node.setup(card, node.Mode.HAND)
		else:
			node = CARD_SCENE.instantiate()
			_place(node, card, places[i], i)
			node.setup(card, node.Mode.HAND)
			_connect_card(node)
			_board.add_ui(node)
		apply_state(node, card)  # 빛 재질은 카드가 _ready 를 지나야 있다
		cards.append(node)
	_raise_hovered()


## 힘·약화처럼 피해량이 바뀌었을 때 카드 글을 다시 계산한다.
func refresh_damage() -> void:
	_readout.refresh()
	refresh_look()


func refresh_look() -> void:
	for node: Control in _living_cards():
		node.refresh()


## 체력에 따라 비용이 달라지는 카드(위기 돌파·사지결단)가 손에 있으면, 차례 중 체력이 바뀔 때
## 비용 숫자와 낼 수 있는지를 다시 맞춘다. 손패 구성이 바뀌는 경우는 refresh 가 맡는다.
func refresh_hp_costs(hero_id: String) -> void:
	if hero_id != BattleManager.get_current_hero_id():
		return
	var hand: Array = DeckManager.get_hand(hero_id)
	if hand.size() != cards.size():
		return
	for i in range(hand.size()):
		if _is_showing(i, hand[i]) and hand[i].effects.any(_depends_on_hp):
			cards[i].setup(hand[i], cards[i].Mode.HAND)
			apply_state(cards[i], hand[i])


## 낼 수 있는지에 맞춰 밝기와 빛을 정한다.
func apply_state(node: Control, card: Resource) -> void:
	if tutorial != null and tutorial.style_card(node, card):
		return
	var alive: bool = TeamManager.is_alive(card.owner_id)
	node.set_owner_dead(not alive)
	if alive:
		node.set_disabled(not DeckManager.can_play(card))
	# 적이 반격할 틈을 보이면 받아치는 카드가 황금↔파랑으로 빛난다
	if CardTargeting.is_counter(card) and _can_counter_now():
		node.start_glow_pulse(Color(1.0, 0.85, 0.3), Color(0.35, 0.65, 1.0), 1.2)
		node.show_glow(1.0)
	else:
		node.stop_glow_pulse()
		node.hide_glow()


## 손패의 밝기를 모두 다시 맞춘다 (에너지가 바뀌었을 때).
func refresh_states() -> void:
	var hero_id: String = BattleManager.get_current_hero_id()
	var hand: Array = DeckManager.get_hand(hero_id) if hero_id != "" else []
	for i in range(mini(cards.size(), hand.size())):
		apply_state(cards[i], hand[i])


func mark_owner_dead(hero_id: String) -> void:
	var hand: Array = DeckManager.hand
	for i in range(mini(cards.size(), hand.size())):
		if hand[i].owner_id == hero_id:
			cards[i].set_owner_dead(true)


## 그 카드를 보여 주는 노드. 손패에 없으면 null
func node_of(card: Resource) -> Control:
	for node: Control in _living_cards():
		if node.get_meta("_card_res", null) == card:
			return node
	return null


## 키웠던 카드를 부채꼴 자리로 돌려놓는다.
func reset_fan() -> void:
	for node: Control in _living_cards():
		var tween := _restart_tween(node)
		tween.tween_property(node, "position", node.get_meta("_fan_pos"), _MOVE_TIME)
		tween.tween_property(node, "rotation", node.get_meta("_fan_rot"), _MOVE_TIME)
		tween.tween_property(node, "scale", GameSettings.get_card_scale(_CARD_SCALE), _MOVE_TIME)
		node.z_index = _Z + node.get_meta("_fan_idx", 0)


func on_card_hovered(card: Resource, node: Control) -> void:
	if not hover_enabled:
		return
	_readout.show_card(card)
	AudioManager.play_sfx("card_hover", -10.0)
	_raise(node)


func on_card_unhovered(card: Resource) -> void:
	if hover_enabled and _readout.card == card:
		_readout.clear()
	reset_fan()


func _living_cards() -> Array:
	return cards.filter(is_instance_valid)


func _is_showing(index: int, card: Resource) -> bool:
	var node: Variant = cards[index]
	return (
			is_instance_valid(node)
			and not node.is_queued_for_deletion()
			and node.get_meta("_card_res", null) == card)


func _shows(hand: Array) -> bool:
	return hand.size() == cards.size() and range(hand.size()).all(func(i: int) -> bool:
		return _is_showing(i, hand[i]))


# 손에 남은 카드의 노드는 다시 쓴다 (카드 → 노드). 노드 하나를 만드는 데 2~4ms 가 들어
# 카드를 낼 때마다 화면이 끊긴다. 나머지는 지운다.
func _take_reusable(hand: Array, force_rebuild: bool) -> Dictionary:
	var kept := {}
	for node: Variant in cards:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		var card: Resource = node.get_meta("_card_res", null)
		if force_rebuild or kept.has(card) or not hand.has(card):
			node.queue_free()
		else:
			kept[card] = node
	cards.clear()
	return kept


# 카드 count 장의 [가운데 좌표, 기울기].
# 카드가 적으면 기울기는 그대로 두고 반지름만 키워 간격을 넓힌다(옆 카드에 제목이 가리지 않게).
# 전체 폭은 손패가 많을 때의 부채꼴 폭(반지름 × 최대 각도)을 넘지 않는다.
func _fan_places(count: int) -> Array:
	var step := _FAN_ANGLE_PER_CARD
	var radius := _FAN_RADIUS
	if count > 1:
		step = minf(_FAN_ANGLE_PER_CARD, _FAN_MAX_ANGLE / float(count - 1))
		var widest := _FAN_RADIUS * _FAN_MAX_ANGLE / float(count - 1)
		radius = clampf(widest, _FAN_RADIUS * step, _MAX_GAP) / step
	var pivot := Vector2(Layout.WINDOW_W / 2.0, _BASE_Y + radius)
	return range(count).map(func(i: int) -> Array:
		var angle: float = (i - (count - 1) / 2.0) * step
		return [pivot + Vector2(sin(angle), -cos(angle)) * radius, angle])


func _place(node: Control, card: Resource, place: Array, index: int) -> void:
	var center: Vector2 = place[0]
	var angle: float = place[1]
	GameSettings.apply_card_transform(
			node, center - _CARD_PIVOT * _CARD_SCALE, _CARD_PIVOT, _CARD_SCALE)
	node.rotation = angle
	node.z_index = _Z + index
	node.set_meta("_fan_pos", node.position)
	node.set_meta("_fan_rot", node.rotation)
	node.set_meta("_fan_idx", index)
	node.set_meta("_fan_center", center)
	node.set_meta(
			"_fan_title_pos", center + Vector2(0, -70.0 * _CARD_SCALE).rotated(angle))
	node.set_meta("_card_res", card)


func _connect_card(node: Control) -> void:
	node.card_clicked.connect(card_clicked.emit)
	node.card_drag_started.connect(drag_started.emit)
	node.card_drag_moved.connect(drag_moved.emit)
	node.card_drag_released.connect(drag_released.emit)
	node.card_hovered.connect(on_card_hovered.bind(node))
	node.card_unhovered.connect(on_card_unhovered)


# 다시 쓴 카드에는 마우스가 올라왔다는 신호가 새로 오지 않으므로, 올려 둔 카드를 다시 키운다.
func _raise_hovered() -> void:
	var under := get_viewport().gui_get_hovered_control() if is_inside_tree() else null
	if not hover_enabled or under == null:
		return
	for node: Control in cards:
		if node == under or node.is_ancestor_of(under):
			_raise(node)


# 마우스가 올라간 카드를 키우고 옆 카드를 벌린다.
func _raise(raised: Control) -> void:
	var raised_idx: int = raised.get_meta("_fan_idx", -1)
	if raised_idx < 0:
		return
	for node: Control in _living_cards():
		var idx: int = node.get_meta("_fan_idx", 0)
		var home: Vector2 = node.get_meta("_fan_pos")
		var tween := _restart_tween(node)
		if idx == raised_idx:
			var to_scale := GameSettings.get_card_scale(_HOVER_SCALE)
			# 커진 카드의 아래 끝이 화면 밖으로 나가지 않을 만큼 올린다
			var pivot_y := node.pivot_offset.y
			var bottom := home.y + pivot_y + to_scale.y * (node.custom_minimum_size.y - pivot_y)
			var lift := maxf(60.0, bottom - (Layout.WINDOW_H - 20.0))
			tween.tween_property(node, "scale", to_scale, _MOVE_TIME)
			tween.tween_property(node, "position", home + Vector2(0, -lift), _MOVE_TIME)
			tween.tween_property(node, "rotation", 0.0, _MOVE_TIME)
			node.z_index = _Z_HOVER
		else:
			var side := signf(idx - raised_idx)
			var push := side * 35.0 * maxf(0.0, 1.0 - absi(idx - raised_idx) / 4.0)
			var to_scale := GameSettings.get_card_scale(_CARD_SCALE)
			tween.tween_property(node, "position", home + Vector2(push, 0), _MOVE_TIME)
			tween.tween_property(node, "rotation", node.get_meta("_fan_rot"), _MOVE_TIME)
			tween.tween_property(node, "scale", to_scale, _MOVE_TIME)
			node.z_index = _Z + idx


func _restart_tween(node: Control) -> Tween:
	_stop_tween(node)
	var tween := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_QUAD)
	node.set_meta("_fan_tween", tween)
	return tween


# 부채꼴 자리로 가던 움직임을 멈춘다. 다시 쓰는 카드를 옛 자리로 끌고 가지 않게 한다.
func _stop_tween(node: Control) -> void:
	if node.has_meta("_fan_tween"):
		(node.get_meta("_fan_tween") as Tween).kill()


# 받아칠 틈은 적이 강공격을 예고할 때부터 열린다.
func _can_counter_now() -> bool:
	return range(BattleManager.get_enemy_count()).any(BattleManager.is_counter_window_active)


func _depends_on_hp(effect: Resource) -> bool:
	return effect.rule_id in _HP_COST_RULES
