extends RefCounted
# 손패에 얽힌 규칙: 버릴 카드 고르기, 버려질 때·쓰러질 때 발동하는 카드, 비용 변화, 만들어 넣는 카드.

const CardCatalog = preload("res://resources/card_catalog.gd")
const SmallNumberProfile = preload("res://resources/balance/small_number_profile.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


# ─── 버릴 카드 고르기 ───
static func request_discard(
		bm: Object, draw_count: int, energy_gain: int, owner_id: String, optional: bool,
		reward_requires_discard: bool
) -> void:
	if not bm.deck_mgr:
		return
	owner_id = _hand_owner(bm, owner_id)
	if not bm.deck_mgr.get_hand(owner_id).is_empty():
		bm._pending_discard_pick = {
			"draw_count": draw_count,
			"energy_gain": energy_gain,
			"owner_id": owner_id,
			"optional": optional,
			"reward_requires_discard": reward_requires_discard,
		}
		bm.card_pick_requested.emit("discard_optional" if optional else "discard", draw_count)
	elif not reward_requires_discard:
		_pay_discard_reward(bm, draw_count, energy_gain, owner_id)


# picked: 고른 카드 (null = 버리지 않음)
static func resolve_discard(bm: Object, picked: Resource) -> void:
	var pick: Dictionary = bm._pending_discard_pick
	if pick.is_empty():
		return
	var owner_id: String = pick.get("owner_id", "")
	if picked == null:
		if not pick.get("optional", false):
			return
	elif picked.owner_id != owner_id or not bm.deck_mgr.get_hand(owner_id).has(picked):
		return
	bm._pending_discard_pick = {}
	if bm.deck_mgr and picked != null:
		bm.deck_mgr.discard_card(picked)
	if picked != null or not pick.get("reward_requires_discard", false):
		_pay_discard_reward(
				bm, pick.get("draw_count", 0), pick.get("energy_gain", 0), owner_id
		)
	# 보상(드로우)까지 끝난 손패를 기준으로 발동한다: 연출 대기 유무와 상관없이 같은 결과가 나온다.
	_play_on_discard(bm, picked)


# ─── 조건부 비용·생존 ───
# 위기 돌파·사지결단: 체력에 따라 달라지는 비용. 덱 관리자가 비용을 물을 때 부른다.
@warning_ignore("integer_division")
static func dynamic_cost(bm: Object, hero_id: String, card: Resource) -> int:
	if bm.team_mgr == null or not bm.team_mgr.has_hero(hero_id):
		return card.cost
	var hero: Resource = bm.team_mgr.get_hero(hero_id)
	if hero == null:
		return card.cost
	var max_hp: int = maxi(1, hero.max_hp)
	var hp: int = clampi(bm.team_mgr.get_current_hp(hero_id), 0, max_hp)
	var cost: int = card.cost
	for effect: Resource in card.effects:
		match effect.rule_id:
			"cost_per_missing_hp":
				var step: int = maxi(1, int(effect.rule_params.get("hp_percent", 25)))
				cost -= ((max_hp - hp) * 100) / (max_hp * step)
			"cost_zero_below_hp":
				if hp * 100 <= max_hp * int(effect.rule_params.get("hp_percent", 50)):
					cost = 0
	return maxi(0, cost)


# 불사조: 손에 든 채 쓰러질 피해를 받으면 대신 버틴다. 남길 체력을 돌려준다 (0이면 쓰러진다).
static func death_guard_hp(bm: Object, hero_id: String) -> int:
	if not bm.is_battle_active or bm.deck_mgr == null or bm.team_mgr == null:
		return 0
	var hero: Resource = bm.team_mgr.get_hero(hero_id)
	if hero == null:
		return 0
	for card: Resource in bm.deck_mgr.get_hand(hero_id):
		var rule: Resource = _effect_with_rule(card, "in_hand_revive")
		if rule != null:
			bm.deck_mgr.exhaust_card(card)
			var percent: int = int(rule.rule_params.get("revive_percent", 40))
			var saved: int = maxi(1, int(hero.max_hp * percent / 100.0))
			bm.synergy_ally_vfx.emit("heal", [hero_id], saved, 0)
			return saved
	return 0


# 신호 나팔: 도감의 카드를 복사해 손에 넣는다. 만든 카드는 쓰거나 차례가 끝나면 사라진다.
static func add_generated_card(
		bm: Object, hero_id: String, card_name: String, count: int
) -> void:
	if bm.deck_mgr == null:
		return
	for definition: Resource in CardCatalog.get_all_cards():
		if definition.owner_id != hero_id or definition.card_name != card_name:
			continue
		for _i: int in range(count):
			var copy: Resource = definition.duplicate(true)
			# 작은 수 전투인데 도감이 옛 단위 카드를 준 환경(시뮬레이션·검사)에서는 전투와 같은 단위로 바꾼다.
			if bm.combat_unit_divisor > 1 and not SmallNumberProfile.is_candidate(copy):
				copy = SmallNumberProfile.candidate_pair(definition).base
			copy.is_exhaust = true
			copy.is_ethereal = true
			bm.deck_mgr.add_temp_card_to_hand(hero_id, copy)
		return


static func _pay_discard_reward(
		bm: Object, draw_count: int, energy_gain: int, owner_id: String
) -> void:
	if not bm.deck_mgr:
		return
	owner_id = _hand_owner(bm, owner_id)
	bm.deck_mgr.draw_cards_h(owner_id, draw_count)
	bm._cards_drawn_this_turn += draw_count
	if energy_gain > 0:
		bm.deck_mgr.add_energy_h(owner_id, energy_gain)


# 주인이 안 적혔으면 지금 차례인 영웅, 그것도 없으면 첫 영웅
static func _hand_owner(bm: Object, owner_id: String) -> String:
	if owner_id == "":
		owner_id = bm.get_current_hero_id()
	if owner_id == "" and not bm.deck_mgr._heroes.is_empty():
		owner_id = bm.deck_mgr._heroes.keys()[0]
	return owner_id


# 무심검: 카드 효과로 손에서 버려지면 비용 없이 발동한다. 대상은 도발한 적, 없으면 체력이 가장 낮은 적.
static func _play_on_discard(bm: Object, card: Resource) -> void:
	if card == null or not bm.is_battle_active or not Targeting.can_act(bm, card.owner_id):
		return
	if _effect_with_rule(card, "on_discard_play") == null:
		return
	var target: int = bm._get_taunt_lock_target(card.owner_id)
	if target < 0:
		for i: int in Targeting.living_enemies(bm):
			if bm.is_enemy_doomed(i):
				continue
			if target < 0 or bm._enemy_hp[i] < bm._enemy_hp[target]:
				target = i
	if target >= 0:
		bm._start_card_effects(card, target, "")


static func _effect_with_rule(card: Resource, rule_id: String) -> Resource:
	for effect: Resource in card.effects:
		if effect.rule_id == rule_id:
			return effect
	return null
