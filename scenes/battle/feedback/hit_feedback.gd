# scenes/battle/feedback/hit_feedback.gd
# 맞은 순간의 반응: 숫자, 번쩍임, 밀림, 물드는 색, 움찔하는 동작, 맞은 자리의 입자.
# 카드 공격은 곧바로, 병사의 발은 명중할 때(soldier_shots.gd) 부른다.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Catalog := preload("res://scenes/battle/vfx/effect_catalog.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const Popups := preload("res://scenes/battle/feedback/popups.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
const _FLASH := Color(1.0, 0.2, 0.2, 1.0)
const _FROZEN := {"color": Color(0.66, 0.82, 1.3), "in": 0.15, "hold": 1.5, "out": 0.45}
# 그을음은 잔불 시간 동안 남는다
const _SCORCHED := {"color": Color(0.55, 0.4, 0.32), "in": 0.2, "hold": 1.5, "out": 0.8}
const _POISONED := {"color": Color(0.72, 1.05, 0.55), "in": 0.25, "hold": 2.0, "out": 0.7}
const _TINTS := {
	"ice": _FROZEN,
	"fire": _SCORCHED,
	"explosive": _SCORCHED,
	"poison": _POISONED,
	"acid_spray": _POISONED,
}
# 피해량 → 밀리는 거리(px). 위에서부터 본다.
const _PUSH_STEPS := [[100, 20.0], [30, 12.0], [1, 6.0]]

var _board: BattleBoard
var _effects: EffectSpawner
var _popups: Popups


func _init(board: BattleBoard, effects: EffectSpawner, popups: Popups) -> void:
	_board = board
	_effects = effects
	_popups = popups


func show_hit(unit: String, amount: int, element: String, is_crit: bool) -> void:
	var popup_pos := _board.popup_pos(unit)
	if popup_pos.is_finite():
		_popups.show_damage(popup_pos, amount, is_crit, unit)
	var node := _board.unit_node(unit)
	if node == null:
		return
	var is_hero := not unit.begins_with("enemy_")
	flash(node, _FLASH, 0.18)
	# 맞은 쪽으로 밀린다: 영웅은 왼쪽, 몬스터는 오른쪽
	_push(node, amount, -1.0 if is_hero else 1.0)
	if amount > 0:
		UnitMotion.play(node, "hurt")
	if _TINTS.has(element):
		_tint(node, _TINTS[element])
	UnitMotion.play_clip(node, "hurt")
	# 날아오는 이펙트가 없는 종류(slash 등)는 맞은 자리의 입자로 보인다
	if amount > 0 and not Catalog.has_beam(element):
		_effects.burst(node.global_position + EffectSpawner.jitter(), element, is_hero)


func flash(node: Node2D, color: Color, duration: float) -> void:
	if node != null and node.has_method("flash"):
		node.flash(color, duration)


func _push(node: Node2D, amount: int, direction: float) -> void:
	if amount <= 0:
		return
	if node.has_meta("_shake_tween"):
		var previous: Tween = node.get_meta("_shake_tween")
		if previous.is_valid():
			previous.kill()
			node.position = node.get_meta("_shake_orig_pos")
	var size := 0.0
	for step: Array in _PUSH_STEPS:
		if amount >= step[0]:
			size = step[1]
			break
	var home := node.position
	node.set_meta("_shake_orig_pos", home)
	var tw := _board.stage.create_tween()
	for swing: Array in [[1.0, 0.04], [-0.7, 0.06], [0.4, 0.06], [0.0, 0.08]]:
		var offset := Vector2(size * swing[0] * direction, 0)
		tw.tween_property(node, "position", home + offset, swing[1])
	node.set_meta("_shake_tween", tw)


func _tint(node: Node2D, look: Dictionary) -> void:
	var tw := node.create_tween()
	tw.tween_property(node, "modulate", look["color"], look["in"])
	tw.tween_interval(look["hold"])
	tw.tween_property(node, "modulate", Color(1, 1, 1), look["out"])
