# scenes/battle/vfx/status_auras.gd
# 상태가 풀릴 때까지 머리 위에 떠 있는 것: 스턴의 별, 반함의 하트. 캐릭터를 따라다닌다.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const _STATUSES := ["stun", "enthrall"]
const _HEAD_Y := -100.0
const _HERO_STUN_Y := -120.0

var _board: BattleBoard
var _effects: EffectSpawner
var _shown: Dictionary = {}  # "상태:대상" → 이펙트


func _init(board: BattleBoard, effects: EffectSpawner) -> void:
	_board = board
	_effects = effects


## stacks 가 있으면 띄우고(이미 떠 있으면 그대로), 0 이면 서서히 지운다.
func update(status: String, unit: String, stacks: int) -> void:
	if not status in _STATUSES:
		return
	var key := "%s:%s" % [status, unit]
	var current: Variant = _shown.get(key)
	if stacks <= 0:
		if is_instance_valid(current):
			current.stop()
		_shown.erase(key)
		return
	var node := _board.unit_node(unit)
	if is_instance_valid(current) or node == null:
		return
	var on_hero := not unit.begins_with("enemy_")
	var fx := _effects.make(status)
	fx.set_persistent(true)
	fx.set_target_node(node, _HERO_STUN_Y if status == "stun" and on_hero else _HEAD_Y)
	fx.play(node.global_position, node.global_position)
	_shown[key] = fx


## 쓰러진 캐릭터의 것을 지운다.
func clear(unit: String) -> void:
	for status: String in _STATUSES:
		update(status, unit, 0)
