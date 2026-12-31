extends "res://autoload/battle_manager.gd"

# Evaluation-only ablation: both sides use production effects and small units.
# No gameplay setting or production balance rule is changed by this fixture.
var keep_block := false
var expired_block := 0
var attacked_actions := 0


func _execute_intent(enemy_index: int, intent: Resource, dying: bool = false) -> void:
	var action_block: Dictionary = {}
	_begin_enemy_action()
	await _execute_intent_effects(enemy_index, intent, action_block, dying)
	if not action_block.is_empty():
		attacked_actions += 1
	if not keep_block:
		# 본 게임과 같은 함수로 없앤다: 남는 방어를 지키는 권능도 그대로 반영된다.
		expired_block += _expire_action_block(action_block)
