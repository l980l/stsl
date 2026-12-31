# autoload/run/relic_effects.gd
# 유물 하나의 효과를 파티·덱·전투에 적용한다.
# 새 효과 종류는 처리 함수를 하나 만들고 _handlers에 한 줄 더하면 된다.
extends RefCounted

const RelicRes := preload("res://resources/relic_resource.gd")
const CombatScale := preload("res://resources/balance/combat_scale.gd")
const UNTIL_BATTLE_END := 9999

static var _handlers := {
	RelicRes.EffectType.HEAL: _heal,
	RelicRes.EffectType.ENERGY: _add_energy,
	RelicRes.EffectType.DRAW: _draw_cards,
	RelicRes.EffectType.BLOCK: _add_block,
	RelicRes.EffectType.APPLY_STATUS_ENEMY: _apply_status_to_enemies,
	RelicRes.EffectType.GAIN_MORALE: _gain_morale,
	RelicRes.EffectType.MAX_HP: _raise_max_hp,
	RelicRes.EffectType.DAMAGE_HERO: _damage_random_hero,
	RelicRes.EffectType.BUFF_SPEED_TEAM: _speed_up_team,
	RelicRes.EffectType.TIME_HOURGLASS: _turn_hourglass,
	RelicRes.EffectType.RUN_STRENGTH: _grant_run_strength,
}


# 효과가 닿을 대상들. 단위 테스트처럼 매니저가 없는 곳에서는 null일 수 있다.
class Scope:
	extends RefCounted
	var team: Object
	var deck: Object
	var battle: Object
	# 본인 영웅 차례 (PLAYER_TURN_START/END) — 있으면 그 영웅에게만, 없으면 전체 (호환)
	var hero_id := ""
	var battles_won := 0
	var kills := 0


# COST_REDUCTION 같은 PASSIVE 유물은 다른 곳에서 처리하므로 표에 없으면 넘어간다.
static func apply(relic: Resource, value: int, context: Dictionary, scope: Scope) -> void:
	if _handlers.has(relic.effect_type) and _condition_met(relic, context):
		scope.hero_id = context.get("hero_id", "")
		_handlers[relic.effect_type].call(relic, value, scope)


# 저주 유물의 대가
static func apply_penalty(relic: Resource, scope: Scope) -> void:
	if scope.team == null:
		return
	if relic.penalty_effect_type == RelicRes.EffectType.DAMAGE_HERO:
		_damage_random_hero(relic, relic.penalty_value, scope)
	else:
		push_warning("미처리 penalty_effect_type = %d" % relic.penalty_effect_type)


# condition_value > 0 — 트리거별 발동 조건
static func _condition_met(relic: Resource, context: Dictionary) -> bool:
	if relic.condition_value <= 0:
		return true
	if relic.effect_type == RelicRes.EffectType.TIME_HOURGLASS:
		return true  # condition_value 는 hourglass 의 period — 효과 자체에서 처리
	if relic.trigger == RelicRes.TriggerType.PLAYER_TURN_START:
		# 성스러운 두루마리 — condition_value번째 턴에만 발동
		return context.get("turn", 0) == relic.condition_value
	# ON_HERO_DAMAGED — 받은 피해가 condition_value 이상일 때만 발동
	return context.get("amount", 0) >= relic.condition_value


# 차례인 영웅 하나, 없으면 파티 모두
static func _target_ids(scope: Scope) -> Array:
	return [scope.hero_id] if scope.hero_id != "" else _team_ids(scope)


static func _team_ids(scope: Scope) -> Array:
	return scope.team.heroes.map(func(hero: Resource) -> String: return hero.hero_id)


static func _heal(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.team == null:
		return
	for hero_id: String in _target_ids(scope):
		scope.team.heal(hero_id, value)


static func _add_energy(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.deck == null:
		return
	var ids: Array = [scope.hero_id] if scope.hero_id != "" else scope.deck.hero_ids()
	for hero_id: String in ids:
		scope.deck.add_energy_h(hero_id, value)


static func _draw_cards(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.deck == null:
		return
	if scope.hero_id != "":
		scope.deck.draw_cards_h(scope.hero_id, value)
	else:
		scope.deck.draw_cards(value)


static func _add_block(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.battle == null or scope.team == null:
		return
	var block: Dictionary = scope.battle._hero_block
	for hero_id: String in _target_ids(scope):
		block[hero_id] = block.get(hero_id, 0) + value


static func _apply_status_to_enemies(relic: Resource, value: int, scope: Scope) -> void:
	var battle := scope.battle
	if battle == null or not battle.is_battle_active:
		return
	# relic.status_type 사용. 빈 문자열이면 fallback으로 poison (기존 동작)
	var status: String = relic.status_type if relic.status_type != "" else "poison"
	for i in range(battle._enemies.size()):
		if battle._enemy_alive[i]:
			battle._apply_status_to_enemy(i, status, value)


static func _gain_morale(relic: Resource, value: int, scope: Scope) -> void:
	if scope.battle != null:
		scope.battle._apply_status_to_hero(relic.owner_hero_id, "morale", value)


static func _raise_max_hp(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.team == null:
		return
	for hero_id: String in _team_ids(scope):
		scope.team.increase_max_hp(hero_id, value)


static func _damage_random_hero(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.team == null:
		return
	var living: Array = scope.team.get_living_heroes()
	if living.is_empty():
		return
	scope.team.take_damage(living[randi() % living.size()].hero_id, value)
	if scope.battle != null:
		scope.battle._check_lose_condition()


# 신속의 인장 — BATTLE_START 시 모든 영웅 속도 +value (speed_bonus 상태 = 영웅 상태 아이콘, 전투 끝까지)
static func _speed_up_team(_relic: Resource, value: int, scope: Scope) -> void:
	if scope.battle == null or scope.team == null:
		return
	for hero_id: String in _team_ids(scope):
		scope.battle.apply_speed_bonus(hero_id, value, UNTIL_BATTLE_END)


# 시간의 모래시계 — 매 영웅 차례 종료 시 counter++, condition_value 배수마다 모든 영웅 속도 +value (누적)
static func _turn_hourglass(relic: Resource, value: int, scope: Scope) -> void:
	if scope.battle == null or scope.team == null:
		return
	scope.battle._hourglass_counter += 1
	var period: int = max(1, relic.condition_value)
	if scope.battle._hourglass_counter % period == 0:
		_speed_up_team(relic, value, scope)


# "점점 강해지는" 렐릭 — BATTLE_START 시점에 런 카운터를 BM 파워로 세팅.
# status_type으로 메커니즘 구분. _active_powers는 매 전투 초기화되므로 누적처럼 동작.
static func _grant_run_strength(relic: Resource, value: int, scope: Scope) -> void:
	if scope.battle == null or scope.team == null:
		return
	var counter := 0
	match relic.status_type:
		"battles_strength", "battles_per_hit":
			counter = scope.battles_won
		"kills_strength":
			counter = scope.kills
	var amount: int = CombatScale.accumulated(counter * value)
	if amount <= 0:
		return
	if relic.status_type == "battles_per_hit":
		# 카드 히트당 보너스 — 전용 영웅에게만
		if relic.owner_hero_id != "":
			_add_power(scope.battle, "power.bonus_per_hit", relic.owner_hero_id, amount)
		return
	# 영웅 전체 데미지 보너스
	for hero_id: String in _team_ids(scope):
		_add_power(scope.battle, "power.strength_player", hero_id, amount)


static func _add_power(battle: Object, power: String, hero_id: String, amount: int) -> void:
	var power_key := power + ":" + hero_id
	var current: int = battle._active_powers.get(power_key, {}).get("value", 0)
	battle._active_powers[power_key] = {
		"value": current + amount, "owner_id": hero_id, "params": {}
	}
