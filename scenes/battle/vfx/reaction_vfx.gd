# scenes/battle/vfx/reaction_vfx.gd
# 카드·의도와 별개로 터지는 연출: 시너지, 반격, 독 피해, 방어도.
# 시너지는 이펙트가 닿는 순간 그 효과를 적용한다 → 숫자와 상태 글자가 연출에 맞춰 뜬다.
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const _ALLY_EFFECTS := {"heal": "heal", "speed_buff": "speed", "morale": "morale"}

var _board: BattleBoard
var _effects: EffectSpawner


func _init(board: BattleBoard, effects: EffectSpawner) -> void:
	_board = board
	_effects = effects


## 독 DoT tick
func on_poison_tick(target: String, _amount: int) -> void:
	var node := _board.unit_node(target)
	if node != null:
		_effects.play_at("poison_tick", node)


## 영웅 → 적 카운터. 일반 = counter_pending 반사, major = 충전 중인 보스의 강공격 무효 + 스턴.
func on_counter_triggered(hero_id: String, enemy_index: int, is_major: bool) -> void:
	var hero := _board.unit_node(hero_id)
	var enemy := _board.enemy_char(enemy_index)
	if hero == null or enemy == null:
		return
	var fx := _effects.make("counter_major" if is_major else "counter")
	fx.set_is_major(is_major)
	if not is_major:
		fx.lead = fx.HIT_DELAY - 0.1  # 반사 피해와 거의 동시에 벤다
	fx.play(hero.global_position, enemy.global_position)


## 시너지 등으로 이미 얻은 방어에 뒤따르는 연출 — 모으는 동작 없이 숫자와 함께 뜬다.
func on_hero_block(hero_id: String) -> void:
	var node := _board.unit_node(hero_id)
	if node == null:
		return
	var fx := _effects.make("block", BattleBoard.foot_pos(node), false)
	fx.charge = 0.0
	fx.play(node.global_position, node.global_position)
	_effects.ride(fx, node)


## 시너지 데미지·상태이상 — 지정 시전자가 적들에게
func on_synergy_effect(caster_id: String, status: String, enemy_indices: Array) -> void:
	var caster := _board.unit_node(caster_id)
	if caster == null:
		return
	for index: int in enemy_indices:
		var enemy := _living_enemy(index)
		if enemy != null:
			_effects.afflict(
					status, caster.global_position, enemy.global_position,
					BattleBoard.foot_pos(enemy))


## 시너지 반격 (예: 독침 반격 = 클레오파트라)
func on_synergy_counter(caster_id: String, enemy_index: int, status: String, stacks: int) -> void:
	var caster := _board.unit_node(caster_id)
	var enemy := _living_enemy(enemy_index)
	if caster != null and enemy != null:
		_effects.afflict_then(
				status, caster.global_position, enemy,
				BattleManager.apply_synergy_status_to_enemy.bind(
						enemy_index, status, stacks, caster_id))


## 시너지 생명 흡수 — 적에게서 각 아군에게 (신의 원정·성스러운 독)
func on_synergy_drain(hero_ids: Array, value: int, enemy_index: int) -> void:
	var enemy := _board.enemy_char(enemy_index)
	if enemy == null:
		on_synergy_ally("heal", hero_ids, value, 0)
		return
	for hero_id: String in hero_ids:
		var hero := _board.unit_node(hero_id)
		if hero == null:
			continue
		var fx := _effects.make("life_drain")
		fx.set_ground_anchors(BattleBoard.foot_pos(hero), BattleBoard.foot_pos(enemy))
		fx.screen_effect.connect(
				BattleManager.apply_synergy_ally_effect.bind("heal", hero_id, value, 0))
		# caster = 흡수자(아군), target = 피해 대상(적)
		fx.play(hero.global_position, enemy.global_position)


## 시너지 아군 효과 — 회복(신의 원정)·속도(희생의 칼날)·사기
func on_synergy_ally(kind: String, hero_ids: Array, value: int, duration: int) -> void:
	if not _ALLY_EFFECTS.has(kind):
		return
	for hero_id: String in hero_ids:
		var hero := _board.unit_node(hero_id)
		if hero != null:
			_effects.play_then(
					_ALLY_EFFECTS[kind], hero,
					BattleManager.apply_synergy_ally_effect.bind(kind, hero_id, value, duration))


func _living_enemy(index: int) -> Node2D:
	var node := _board.enemy_char(index)
	return node if node != null and BattleManager.is_enemy_alive(index) else null
