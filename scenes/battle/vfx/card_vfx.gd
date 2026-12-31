# scenes/battle/vfx/card_vfx.gd
# 영웅 카드의 연출. 무엇이 누구에게 언제 뜨는지는 BattleManager.vfx_steps 가 정하고, 여기서는 그 시각에 띄운다.
extends Node

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Catalog := preload("res://scenes/battle/vfx/effect_catalog.gd")
const EffectSpawner := preload("res://scenes/battle/vfx/effect_spawner.gd")
const MotionPick := preload("res://characters/motion_pick.gd")
const SoldierSquad := preload("res://scenes/battle/soldier_squad.gd")
const UnitMotion := preload("res://scenes/battle/vfx/unit_motion.gd")
const _CLOCK := 60.0  # 연출 하나의 시계. 가장 긴 카드보다 넉넉히

var motions_waiting := 0  # 무기가 닿기를 기다리는 카드 수

var _board: BattleBoard
var _effects: EffectSpawner
var _soldiers: SoldierSquad


func _init(board: BattleBoard, effects: EffectSpawner, soldiers: SoldierSquad) -> void:
	_board = board
	_effects = effects
	_soldiers = soldiers


func on_card_charge(card: Resource, enemy_index: int, _target_hero_id: String) -> void:
	var owner_id: String = card.owner_id
	var owner_node: Node2D = _board.hero_chars.get(owner_id)
	if owner_node == null:
		return
	var steps: Array = BattleManager.vfx_steps
	var wait := UnitMotion.act(
			owner_node, owner_id, MotionPick.for_card(owner_id, card, steps),
			MotionPick.flight_key(card),
			BattleManager.card_impact_delay(steps), MotionPick.is_strong(card),
			_rush_target(card, enemy_index))
	var origin := UnitMotion.attack_origin(owner_node, INF)  # 적은 늘 오른쪽에 선다
	var take: int = owner_node.pixel.take if owner_node.get("pixel") != null else 0
	if wait > 0.0:
		BattleManager.motion_wait = wait
		motions_waiting += 1
		await get_tree().create_timer(wait).timeout
		motions_waiting -= 1
	var clock := get_tree().create_timer(_CLOCK)
	for step: Dictionary in steps:
		var left: float = step["start"] - (_CLOCK - clock.time_left)
		if left > 0.0:
			await get_tree().create_timer(left).timeout
		_play_step(step, owner_node, origin, take)


## 병사 소환 — 새로 설 자리마다 빛기둥이 서고 병사가 나온다.
## 자리가 다 차 있으면 아무것도 하지 않는다 (BattleManager 는 시간이 지나면 스스로 넘어간다).
func summon_soldiers(hero_id: String, from: Vector2, count: int) -> void:
	if _board.unit_node(hero_id) == null:
		return
	var standing: int = BattleManager.get_hero_status(hero_id).get("tokens", 0)
	var added := mini(count, BattleManager.get_token_cap(hero_id) - standing)
	if added <= 0:
		return
	var area := _board.soldier_area_pos()
	# 빛기둥 발치 = 병사 발치
	var pillars: Array = range(added).map(func(i: int) -> Vector2:
		return SoldierSquad.slot(area, standing + i, hero_id))
	var fx := _effects.make("summon_burst")
	fx.set_spawn_positions(pillars)
	fx.screen_effect.connect(_soldiers.summon.bind(hero_id, standing, added))
	fx.play(from, pillars[0])


# 카드 연출 하나를 대상마다 띄운다.
func _play_step(step: Dictionary, owner_node: Node2D, origin: Vector2, take: int) -> void:
	if not is_instance_valid(owner_node):
		return
	if step.has("foe") and not BattleManager.is_enemy_alive(step["foe"]):
		return  # 살아남아야 얻는 효과인데 쓰러졌다
	step = _split_charm(step, owner_node, origin, take)
	for unit: String in step["units"]:
		var node := _board.unit_node(unit)
		if node == null:
			continue
		if unit.begins_with("enemy_") and not BattleManager.is_enemy_alive(_index_of(unit)):
			continue
		_play_look(step, unit, node, owner_node, origin, UnitMotion.still_acting(owner_node, take))
	if step["effect"].rule_id == "purge_to_poison":
		# 아군의 저주가 씻기는 순간과 독이 닿는 순간을 맞춘다
		var wait: float = step["at"] - step["start"] - Catalog.PurgeStatus.IMPACT_DELAY
		await get_tree().create_timer(wait).timeout
		for hero: Resource in TeamManager.get_living_heroes():
			_effects.play_on_body("purge", _board.unit_node(hero.hero_id))


func _play_look(
		step: Dictionary, unit: String, node: Node2D, owner_node: Node2D, origin: Vector2,
		shooter: Node2D) -> void:
	var effect: Resource = step["effect"]
	var from := owner_node.global_position
	var at := node.global_position
	var foot := BattleBoard.foot_pos(node)
	match step["look"]:
		"hit":
			_effects.fire(effect.vfx_type(), origin, at + EffectSpawner.jitter(), foot, shooter)
		"charm":
			var status := "enthrall" if _will_enthrall(unit, effect) else "charm"
			_effects.afflict(status, from, at, foot, shooter)
		"weak", "vulnerable", "poison", "enthrall":
			_effects.afflict(step["look"], from, at, foot, shooter)
		"mark":
			_effects.carry(_effects.play("mark", from, at, foot), shooter)
		"taunt":
			_effects.play("taunt", from, at, BattleBoard.foot_pos(owner_node))
		"slow":
			_effects.play_at("slow", node)
		"summon":
			summon_soldiers(unit, from, int(effect.rule_params.get("tokens", effect.value)))
		_:
			_effects.play_on_body(step["look"], node, unit == "joan_of_arc")


# 반하는 적과 매혹만 걸리는 적이 섞이면, 짧은 연출을 늦게 띄워 함께 닿게 한다.
func _split_charm(step: Dictionary, owner_node: Node2D, origin: Vector2, take: int) -> Dictionary:
	var units: Array = step["units"]
	if step["look"] != "charm" or units.size() < 2:
		return step
	var soon: Array = units.filter(func(unit: String) -> bool:
		return not _will_enthrall(unit, step["effect"]))
	if (
			step["effect"].effect_type != EffectResource.EffectType.CHARM
			or soon.is_empty()
			or soon.size() == units.size()
	):
		return step
	var late := step.duplicate()
	late["units"] = soon
	var wait: float = Catalog.Infatuation.IMPACT_DELAY - Catalog.CharmKiss.IMPACT_DELAY
	get_tree().create_timer(wait).timeout.connect(
			_play_step.bind(late, owner_node, origin, take))
	var now := step.duplicate()
	now["units"] = units.filter(func(unit: String) -> bool: return not unit in soon)
	return now


# 이 카드의 매혹이 쌓여 반하게 되는가
static func _will_enthrall(unit: String, effect: Resource) -> bool:
	return (
			effect.effect_type == EffectResource.EffectType.CHARM
			and BattleManager.will_enthrall_enemy(_index_of(unit), effect.value))


# 영웅이 달려들 적의 자리. 전체 공격은 가장 앞에 선 적에게 간다. 없으면 INF
func _rush_target(card: Resource, enemy_index: int) -> Vector2:
	var front := Vector2.INF
	for i in range(_board.enemy_chars.size()):
		var node: Node2D = _board.enemy_chars[i]
		if node == null or not BattleManager.is_enemy_alive(i):
			continue
		if i == enemy_index:
			return node.global_position
		if node.global_position.x < front.x:
			front = node.global_position
	return front if MotionPick.card_damage_type(card) != "" else Vector2.INF


static func _index_of(unit: String) -> int:
	return unit.trim_prefix("enemy_").to_int() if unit.begins_with("enemy_") else -1
