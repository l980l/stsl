extends RefCounted
# 적과 아군에게 상태를 걸거나 지우는 카드 효과 (rule_id 가 없는 것).

const CardRes = preload("res://resources/card_resource.gd")
const EffectRes = preload("res://resources/effect_resource.gd")
const CardConditions = preload("res://autoload/battle/card_conditions.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")


static func handlers() -> Dictionary:
	return {
		EffectRes.EffectType.APPLY_STATUS: _apply_status,
		EffectRes.EffectType.CHARM: _charm,
		EffectRes.EffectType.STATUS_DOUBLE: _status_double,
		EffectRes.EffectType.PURGE_STATUS: _purge_status,
		EffectRes.EffectType.BUFF_SPEED: _buff_speed,
		EffectRes.EffectType.DEBUFF_SPEED: _debuff_speed,
		EffectRes.EffectType.MARK_ENEMY: _mark_enemy,
		EffectRes.EffectType.COUNTER_REFLECT: _counter_reflect,
		EffectRes.EffectType.DOUBLE_NEXT_DAMAGE: _double_next_damage,
	}


static func _apply_status(bm: Object, play: CardPlay, effect: Resource) -> void:
	if effect.status_type.begins_with("power."):
		_apply_power(bm, play, effect)
		return
	var stacks: int = PowerRules.amplified_stacks(
			bm, play.owner_id, effect.status_type, effect.value
	)
	if effect.status_type == "duel_lock":
		StatusRules.apply_duel_lock(bm, play.target, play.owner_id, stacks)
		return
	match effect.target:
		"SELF":
			bm._apply_status_to_hero(play.owner_id, effect.status_type, stacks)
		"ALLY":
			bm._apply_status_to_hero(play.ally_or_owner(), effect.status_type, stacks)
		"ALL_ALLIES":
			if bm.team_mgr:
				for hero: Resource in bm.team_mgr.get_living_heroes():
					bm._apply_status_to_hero(hero.hero_id, effect.status_type, stacks)
		_:
			play.each_enemy(bm, effect, func(i: int) -> void:
				if effect.status_type == "taunt":
					StatusRules.taunt_enemy(bm, i, stacks, play.owner_id)
				else:
					bm._apply_status_to_enemy(i, effect.status_type, stacks)
			)


static func _apply_power(bm: Object, play: CardPlay, effect: Resource) -> void:
	var owner_id: String = play.owner_id
	var params: Dictionary = {}
	if effect.bonus_value > 0:
		params["bonus_value"] = effect.bonus_value
	params.merge(effect.rule_params, true)
	params["card_name"] = play.card.card_name
	var is_speed: bool = effect.status_type == "power.speed_buff"
	var actor_id: String = TurnQueue.hero_actor(owner_id)
	var old_speed: int = TurnQueue.actor_speed(bm, actor_id) if is_speed else 0
	if effect.status_type == "power.spend_all_energy_poison_double":
		_spend_all_energy_on_poison(bm, owner_id)
	else:
		bm._register_power(effect.status_type, owner_id, effect.value, params)
	if effect.rule_params.get("immediate_morale", 0) > 0:
		bm._apply_status_to_hero(owner_id, "morale", effect.rule_params.immediate_morale)
		bm.morale_changed.emit(owner_id, bm._hero_status[owner_id].get("morale", 0))
	if is_speed:
		TurnQueue.adjust_for_speed_change(bm, actor_id, old_speed)


# 파라오의 독력: 남은 에너지를 한 번에 비우고, 이미 걸린 독만
# 에너지당 2배(2 * spent)로 선형 증폭한다. 새 독을 만들거나 권능을 남기지 않는다.
static func _spend_all_energy_on_poison(bm: Object, owner_id: String) -> void:
	if bm.deck_mgr == null:
		return
	var spent: int = bm.deck_mgr.get_energy(owner_id)
	if spent <= 0:
		return
	bm.deck_mgr.set_energy_h(owner_id, 0)
	for i: int in Targeting.living_enemies(bm):
		var status: Dictionary = bm._enemy_status[i]
		if StatusRules.is_poisoned(status):
			status["poison_dmg"] = int(status["poison_dmg"]) * spent * 2
			bm.status_applied.emit("enemy_%d" % i, "poison", status["poison_dmg"])


static func _charm(bm: Object, play: CardPlay, effect: Resource) -> void:
	# power.charm_double_apply: 적용 스택 수 배증
	var doubled: int = PowerRules.value_of(bm, "power.charm_double_apply", play.owner_id)
	var stacks: int = effect.value * (1 + maxi(0, doubled))
	play.each_enemy(bm, effect, func(i: int) -> void:
		if effect.target == "ALL" and effect.condition == "enemy_hp_below_50":
			if not CardConditions.enemy_hp_at_most(bm, i, 0.50):
				return
		bm._apply_status_to_enemy(i, "charm", stacks)
	)


static func _status_double(bm: Object, play: CardPlay, effect: Resource) -> void:
	for i: int in play.enemies_hit(bm, effect):
		for key: String in ["weak", "vulnerable", "poison_dmg", "charm"]:
			var stacks: int = bm._enemy_status[i].get(key, 0)
			if stacks > 0:
				bm._enemy_status[i][key] = stacks * 2
				bm.status_applied.emit("enemy_%d" % i, key, stacks * 2)


static func _purge_status(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.team_mgr:
		return
	var purged: Array = bm.team_mgr.heroes
	if effect.target != "ALL":
		purged = purged.filter(func(h: Resource) -> bool: return h.hero_id == play.owner_id)
	for hero: Resource in purged:
		if not bm._hero_status.has(hero.hero_id):
			continue
		for debuff: String in ["weak", "vulnerable", "poison_dmg", "charm"]:
			bm._hero_status[hero.hero_id].erase(debuff)
	# 성스러운 독 (잔다르크×클레오파트라): 정화한 아군을 힐 100
	if play.owner_id == "joan_of_arc" and bm.team_mgr.is_alive("cleopatra"):
		for hero: Resource in purged:
			bm._heal_hero_safe(hero.hero_id, bm.combat_literal(100))


# value = 강도, bonus_value = 지속 턴. target SELF/ALL_ALLIES/ALLY. instance append (누적)
static func _buff_speed(bm: Object, play: CardPlay, effect: Resource) -> void:
	var hero_ids: Array = [play.ally_or_owner() if effect.target == "ALLY" else play.owner_id]
	if effect.target == "ALL_ALLIES" and bm.team_mgr:
		hero_ids = bm.team_mgr.get_living_heroes().map(
				func(h: Resource) -> String: return h.hero_id
		)
	for hero_id: String in hero_ids:
		var actor_id: String = TurnQueue.hero_actor(hero_id)
		var old_speed: int = TurnQueue.actor_speed(bm, actor_id)
		var entries: Array = StatusRules.speed_entries(
				ResourceRules.hero_status_of(bm, hero_id), "speed_bonus"
		)
		var entry: Dictionary = {"value": effect.value, "dur": effect.bonus_value}
		if effect.rule_params.get("exclude_current_turn_end", false):
			entry["skip_current_end"] = true
		if play.card.card_type == CardRes.CardType.POWER:
			entries = _replace_power_entry(entries, entry, play.card.card_name)
			bm._hero_status[hero_id]["speed_bonus"] = entries
		entries.append(entry)
		TurnQueue.adjust_for_speed_change(bm, actor_id, old_speed)
		bm.status_applied.emit(hero_id, "speed_bonus", effect.value)


# 권능 카드의 속도는 전투 내내 가고, 같은 카드끼리는 겹치지 않고 큰 값만 남는다.
static func _replace_power_entry(entries: Array, entry: Dictionary, card_name: String) -> Array:
	entry["dur"] = -1
	for old: Dictionary in entries:
		if old.get("card_name", "") == card_name:
			entry["value"] = maxi(entry["value"], old.get("value", 0))
	entry["card_name"] = card_name
	return entries.filter(
			func(old: Dictionary) -> bool: return old.get("card_name", "") != card_name
	)


static func _debuff_speed(bm: Object, play: CardPlay, effect: Resource) -> void:
	for i: int in play.enemies_hit(bm, effect):
		StatusRules.add_speed_entry(
				bm, TurnQueue.enemy_actor(i), bm._enemy_status[i], "speed_penalty",
				effect.value, effect.bonus_value
		)
		bm.status_applied.emit("enemy_%d" % i, "speed_penalty", effect.value)


# 영웅이 적 마킹 — 모든 영웅의 그 적 공격 치명타 확률 +30%.
# target SINGLE 만 지원. 같은 영웅이 같은 적 중복 마킹 시 noop.
static func _mark_enemy(bm: Object, play: CardPlay, _effect: Resource) -> void:
	if not play.has_target(bm):
		return
	var marks: Array = bm._enemy_status[play.target].get_or_add("marked_by", [])
	if not marks.has(play.owner_id):
		marks.append(play.owner_id)
		bm.status_applied.emit("enemy_%d" % play.target, "marked_by", marks.size())


# 카운터 (universal starter). 카드 자체는 타겟 미지정 — counter window 활성 적 자동 선택.
# A) counter window 활성 보스 → 즉시 차지 무효 + stun 1 (워닝 의도 표시 중에도 발동)
# B) 그 외 → 영웅에 counter_pending 부여 (다음 받는 공격에서 50% 반감 + 100% 반사)
static func _counter_reflect(bm: Object, play: CardPlay, _effect: Resource) -> void:
	var index: int = play.target
	if not bm.is_counter_window_active(index):
		index = Targeting.counter_window_enemy(bm)
	if index >= 0:
		bm.mech_break_charge(index)
		bm.counter_triggered.emit(play.owner_id, index, true)
	else:
		bm._apply_status_to_hero(play.owner_id, "counter_pending", 1)


# 본인 영웅 다음 데미지 ×2 + 글로벌 슬롯도 등록 (cross-hero / poison tick 호환)
static func _double_next_damage(bm: Object, play: CardPlay, _effect: Resource) -> void:
	PowerRules.arm_double_next_damage(bm, play.owner_id)
