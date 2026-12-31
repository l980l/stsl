extends RefCounted
# 독·저주·표식처럼 적의 상태를 다루는 카드 규칙 (rule_id).

const CardPlay = preload("res://autoload/battle/card_play.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")

# 정화 대상 디버프 (purge_to_poison)
const PURGED_KEYS := ["weak", "vulnerable", "poison_dmg", "poison_dur", "charm"]


static func handlers() -> Dictionary:
	return {
		"purge_to_poison": _purge_to_poison,
		"poison_by_debuff": _poison_by_debuff,
		"poison_seed_spread": _poison_seed_spread,
		"poison_existing_all_bonus": _poison_existing_all_bonus,
		"poison_tick_now": _poison_tick_now,
		"poison_burst_multiplier": _poison_burst_multiplier,
		"plague_burst": _plague_burst,
		"curse_weave": _curse_weave,
		"opening_status": _opening_status,
		"extend_enemy_debuffs": _extend_enemy_debuffs,
		"marked_scout": _marked_scout,
		"counter_reflect": _counter_reflect,
	}


static func _purge_to_poison(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var stacks: int = 0
	for hero: Resource in bm.team_mgr.get_living_heroes():
		var status: Dictionary = bm._hero_status.get(hero.hero_id, {})
		stacks += _debuff_weight(bm, status)
		var removed: bool = false
		for debuff: String in PURGED_KEYS:
			removed = status.erase(debuff) or removed
		if removed:
			# 수치 0·이름 없는 상태로 알린다: 아이콘만 새로 그리고, 디버프가 걸린 듯한 번쩍임은 내지 않는다.
			bm.status_applied.emit(hero.hero_id, "purged", 0)
	var poison: int = clampi(stacks * int(params.per_stack), int(params.min), int(params.cap))
	poison = PowerRules.amplified_stacks(bm, play.owner_id, "poison", poison)
	for i: int in Targeting.living_enemies(bm):
		bm._apply_status_to_enemy(i, "poison", poison)


# 걷어 낸 디버프의 무게: 약화·취약은 스택, 매혹은 1, 독은 10(기존 단위)마다 1
static func _debuff_weight(bm: Object, status: Dictionary) -> int:
	var weight: int = maxi(0, int(status.get("weak", 0)))
	weight += maxi(0, int(status.get("vulnerable", 0)))
	if int(status.get("charm", 0)) > 0:
		weight += 1
	if StatusRules.is_poisoned(status):
		weight += ceili(float(status.poison_dmg) / float(bm.combat_literal(10)))
	return weight


static func _poison_by_debuff(bm: Object, _play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	for i: int in Targeting.living_enemies(bm):
		var status: Dictionary = bm._enemy_status[i]
		var debuffed: bool = status.get("weak", 0) > 0 or status.get("vulnerable", 0) > 0
		var poison: int = int(params.debuffed) if debuffed else int(params.plain)
		bm._apply_status_to_enemy(i, "poison", poison)


static func _poison_seed_spread(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	if not StatusRules.is_poisoned(bm._enemy_status[play.target]):
		bm._apply_status_to_enemy(play.target, "poison", effect.rule_params.seed)
		return
	for i: int in Targeting.living_enemies(bm):
		if i != play.target:
			bm._apply_status_to_enemy(i, "poison", effect.rule_params.spread)


static func _poison_existing_all_bonus(bm: Object, _play: CardPlay, effect: Resource) -> void:
	for i: int in Targeting.living_enemies(bm):
		if StatusRules.is_poisoned(bm._enemy_status[i]):
			bm._enemy_status[i]["poison_dmg"] += int(effect.rule_params.amount)
			bm.status_applied.emit("enemy_%d" % i, "poison", effect.rule_params.amount)


static func _poison_tick_now(bm: Object, play: CardPlay, effect: Resource) -> void:
	var targets: Array = range(bm._enemies.size()) if effect.target == "ALL" else [play.target]
	for i: int in targets:
		if bm.is_enemy_alive(i) and StatusRules.is_poisoned(bm._enemy_status[i]):
			bm._tick_enemy_poison(i)


static func _poison_burst_multiplier(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	var status: Dictionary = bm._enemy_status[play.target]
	var poison: int = status.get("poison_dmg", 0) if status.get("poison_dur", 0) > 0 else 0
	status["poison_dmg"] = 0
	status["poison_dur"] = 0
	if poison > 0:
		var burst: int = poison * int(effect.rule_params.multiplier)
		bm._deal_damage_to_enemy(play.target, burst, effect.damage_type, false, play.owner_id)


# 파라오의 역병: 독을 터뜨린다. 이 카드로 죽은 적의 독은 살아남은 적에게 옮겨 간다.
static func _plague_burst(bm: Object, play: CardPlay, effect: Resource) -> void:
	var carried: Array = []
	for i: int in range(bm._enemies.size()):
		if not bm._enemy_alive[i]:
			continue
		var poison: int = int(bm._enemy_status[i].get("poison_dmg", 0))
		if poison <= 0:
			continue
		bm._enemy_status[i]["poison_dmg"] = 0
		bm._enemy_status[i]["poison_dur"] = 0
		bm._last_attacker[i] = play.owner_id
		@warning_ignore("integer_division")
		var burst: int = poison * int(effect.rule_params.percent) / 100
		bm._deal_damage_to_enemy(i, burst, effect.damage_type, false, play.owner_id)
		if not bm._enemy_alive[i]:
			carried.append(poison)
	for amount: int in carried:
		for i: int in Targeting.living_enemies(bm):
			bm._apply_status_to_enemy(i, "poison", amount)


static func _curse_weave(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	var params: Dictionary = effect.rule_params
	var had_weak: bool = bm._enemy_status[play.target].get("weak", 0) > 0
	var had_vulnerable: bool = bm._enemy_status[play.target].get("vulnerable", 0) > 0
	if had_vulnerable:
		bm._apply_status_to_enemy(play.target, "weak", params.weak)
	else:
		bm._apply_status_to_enemy(play.target, "vulnerable", params.vulnerable)
	if had_weak and had_vulnerable:
		bm.deck_mgr.draw_cards_h(play.owner_id, params.draw)


static func _opening_status(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	if bm.deck_mgr.get_cards_played_this_turn(play.owner_id) == 1:
		var params: Dictionary = effect.rule_params
		bm._apply_status_to_enemy(play.target, params.status, params.amount)


static func _extend_enemy_debuffs(bm: Object, _play: CardPlay, effect: Resource) -> void:
	var turns: int = int(effect.rule_params.turns)
	for i: int in Targeting.living_enemies(bm):
		for key: String in effect.rule_params.statuses:
			if bm._enemy_status[i].get(key, 0) > 0:
				bm._enemy_status[i][key] += turns
				bm.status_applied.emit("enemy_%d" % i, key, turns)


# 표식이 없으면 걸고, 이미 내 표식이 있으면 떼면서 더 많이 뽑는다 (차례당 한 번).
static func _marked_scout(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	var status: Dictionary = bm._enemy_status[play.target]
	var marks: Array = status.get("marked_by", []).duplicate()
	var draw: int = effect.rule_params.draw
	if (
			play.owner_id in marks
			and ResourceRules.use_once_per_turn(bm, play.owner_id, "synergy_marked_scout")
	):
		marks.erase(play.owner_id)
		draw = effect.rule_params.marked_draw
	elif play.owner_id not in marks:
		marks.append(play.owner_id)
	status["marked_by"] = marks
	bm.status_applied.emit("enemy_%d" % play.target, "marked_by", marks.size())
	bm.deck_mgr.draw_cards_h(play.owner_id, draw)


static func _counter_reflect(bm: Object, play: CardPlay, _effect: Resource) -> void:
	var index: int = play.target
	if index < 0:
		index = Targeting.counter_window_enemy(bm)
	if bm.is_counter_window_active(index):
		bm.mech_break_charge(index)
		bm.counter_triggered.emit(play.owner_id, index, true)
	else:
		bm._apply_status_to_hero(play.owner_id, "counter_pending", 1)
