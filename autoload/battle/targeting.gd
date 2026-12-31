extends RefCounted
# 누구를 고르는가: 적이 노릴 영웅, 도발로 묶인 대상, 살아 있는 적·쓰러진 영웅.

const IntentRes = preload("res://resources/intent_resource.gd")

# 영웅을 해치는 행동. 도발한 영웅에게 끌려간다 (동료에게 거는 행동은 도발과 무관).
const OFFENSIVE_ACTIONS := [
	IntentRes.ActionType.ATTACK,
	IntentRes.ActionType.DEBUFF,
	IntentRes.ActionType.MARK_TARGET,
	IntentRes.ActionType.MIMIC,
]


# ─── 적이 고르는 영웅 ───
static func hero_for_enemy(
		bm: Object, target_type: int, enemy_index: int, action_type: int
) -> String:
	if bm.team_mgr == null:
		return ""
	var living: Array = targetable_heroes(bm)
	if living.is_empty():
		return ""
	if action_type in OFFENSIVE_ACTIONS:
		var taunter: String = _taunter_of(bm, enemy_index)
		if taunter != "":
			return taunter
	match target_type:
		IntentRes.TargetType.RANDOM:
			return living[randi() % living.size()].hero_id
		IntentRes.TargetType.LOWEST_HP:
			return _lowest_current_hp(bm, living)
		IntentRes.TargetType.LAST_ATTACKER:
			var last_id: String = bm._last_attacker.get(enemy_index, "")
			if last_id != "" and bm.team_mgr.is_alive(last_id):
				return last_id
			return living[randi() % living.size()].hero_id
	return ""


# exiled 상태 영웅 제외 (Renoir Vanish 영감) — 적의 target select 에서 제외.
static func targetable_heroes(bm: Object) -> Array:
	return bm.team_mgr.get_living_heroes().filter(
			func(h: Resource) -> bool:
				return bm._hero_status.get(h.hero_id, {}).get("exiled", 0) <= 0
	)


static func highest_hp(bm: Object, hero_ids: Array) -> String:
	var best_id: String = ""
	var best_hp: int = 0
	for hero_id: String in hero_ids:
		var hp: int = bm.team_mgr.get_current_hp(hero_id)
		if best_id == "" or hp > best_hp:
			best_hp = hp
			best_id = hero_id
	return best_id


# ─── 아군 고르기 ───
static func can_act(bm: Object, hero_id: String) -> bool:
	return bm.team_mgr == null or bm.team_mgr.is_alive(hero_id)


# 체력 비율이 가장 낮은 생존 영웅 (없으면 "").
static func lowest_hp_hero(bm: Object) -> String:
	var best: String = ""
	var min_ratio: float = 2.0
	if bm.team_mgr == null:
		return best
	for hero: Resource in bm.team_mgr.get_living_heroes():
		var hp: int = bm.team_mgr.get_current_hp(hero.hero_id)
		var ratio: float = float(hp) / float(maxi(1, hero.max_hp))
		if ratio < min_ratio:
			min_ratio = ratio
			best = hero.hero_id
	return best


# HEAL 이 회복시킬 영웅
static func heal_target(
		bm: Object, effect: Resource, owner_id: String, ally_id: String
) -> String:
	if effect.target != "LOWEST_HP":
		return ally_id if effect.target != "SELF" and ally_id != "" else owner_id
	var weakest: String = lowest_hp_hero(bm)
	return weakest if weakest != "" else owner_id


static func dead_hero_count(bm: Object) -> int:
	if not bm.team_mgr:
		return 0
	return bm.team_mgr.heroes.filter(
			func(h: Resource) -> bool: return not bm.team_mgr.is_alive(h.hero_id)
	).size()


static func first_dead_hero(bm: Object) -> String:
	for hero: Resource in bm.team_mgr.heroes:
		if not bm.team_mgr.is_alive(hero.hero_id):
			return hero.hero_id
	return ""


# ─── 적 고르기 ───
static func living_enemies(bm: Object) -> Array:
	return range(bm._enemies.size()).filter(func(i: int) -> bool: return bm._enemy_alive[i])


# 지금 카운터를 받을 수 있는 첫 적 (없으면 -1)
static func counter_window_enemy(bm: Object) -> int:
	for i: int in range(bm._enemies.size()):
		if bm.is_counter_window_active(i):
			return i
	return -1


# 시전 영웅이 적 부여 도발 상태면 lock 대상 적 index 반환. 아니면 -1.
# 도발 적이 이미 사망했으면 cleanup 이 source 를 지운 상태이므로 -1.
static func taunt_lock(bm: Object, owner_id: String) -> int:
	var status: Dictionary = bm._hero_status.get(owner_id, {})
	if status.get("taunt", 0) <= 0:
		return -1
	var source: int = status.get("taunt_source", -1)
	if source < 0 or source >= bm._enemy_status.size() or bm.team_mgr == null:
		return -1
	# 쓰러지는 중이라 아직 정리되지 않은 적도 거른다.
	if source < bm._enemy_hp.size() and bm._enemy_hp[source] <= 0:
		return -1
	return source


# 이 적을 도발한 영웅 (없으면 "").
# 단 매혹/반함 (charm 또는 enthrall) 이 우선 — 매혹된 적은 도발 시전자에게 끌리지 않음.
static func _taunter_of(bm: Object, enemy_index: int) -> String:
	if enemy_index < 0 or enemy_index >= bm._enemy_status.size():
		return ""
	var status: Dictionary = bm._enemy_status[enemy_index]
	if status.get("charm", 0) > 0 or status.get("enthrall", 0) > 0:
		return ""
	var source: String = status.get("taunt_source", "")
	if status.get("taunt", 0) > 0 and source != "" and bm.team_mgr.is_alive(source):
		return source
	return ""


static func _lowest_current_hp(bm: Object, heroes: Array) -> String:
	var lowest: Resource = heroes[0]
	for hero: Resource in heroes:
		if bm.team_mgr.get_current_hp(hero.hero_id) < bm.team_mgr.get_current_hp(lowest.hero_id):
			lowest = hero
	return lowest.hero_id
