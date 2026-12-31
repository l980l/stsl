extends RefCounted
# 방어·회복·부활·희생처럼 아군의 몸을 다루는 카드 규칙 (rule_id).

const CardPlay = preload("res://autoload/battle/card_play.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const SynergyRules = preload("res://autoload/battle/synergy_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


static func handlers() -> Dictionary:
	return {
		"resource_to_block": _resource_to_block,
		"charm_to_block": _charm_to_block,
		"block_transfer": _block_transfer,
		"block_per_prior_card": _block_per_prior_card,
		"block_if_target_survives": _block_if_target_survives,
		"block_ally_if_owner_survives": _block_ally_if_owner_survives,
		"discard_up_to_one_for_block": _discard_up_to_one_for_block,
		"formation_block": _formation_block,
		"formation_drill": _formation_drill,
		"team_block_consume_morale": _team_block_consume_morale,
		"sacrifice_bank_team_block": _sacrifice_bank_team_block,
		"morale_if_survives": _morale_if_survives,
		"heal_if_enemy_debuff": _heal_if_enemy_debuff,
		"heal_ally_if_owner_hp_below": _heal_ally_if_owner_hp_below,
		"overflow_heal": _overflow_heal,
		"block_to_heal": _block_to_heal,
		"delayed_team_heal": _delayed_team_heal,
		"revive_or_heal": _revive_or_heal,
		"sacrifice_then_power": _sacrifice_then_power,
	}


static func _resource_to_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var spent: int = bm._spend_hero_resource(
			play.owner_id, params.resource, params.consume_cap
	)
	var amount: int = int(params.get("base", 0)) + spent * int(params.per_resource)
	if effect.target == "ALL":
		_block_team(bm, amount)
	else:
		bm._gain_block(play.owner_id, amount)


static func _charm_to_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var cap: int = int(effect.rule_params.block_cap)
	var per_charm: int = int(effect.rule_params.block_per_charm)
	var gained: int = 0
	for i: int in Targeting.living_enemies(bm):
		if gained >= cap:
			break
		var needed: int = ceili(float(cap - gained) / per_charm)
		var spent: int = ResourceRules.spend_enemy_status(
				bm, i, "charm", mini(int(effect.rule_params.consume_cap), needed)
		)
		gained += mini(cap - gained, spent * per_charm)
	bm._gain_block(play.owner_id, gained)


static func _block_transfer(bm: Object, play: CardPlay, effect: Resource) -> void:
	var ally_id: String = play.ally_or_owner()
	if not bm.team_mgr.is_alive(ally_id):
		return
	var moved: int = 0
	if ally_id != play.owner_id:
		moved = ResourceRules.spend_block(bm, play.owner_id, effect.rule_params.consume_cap)
	bm._gain_block(ally_id, int(effect.rule_params.base) + moved)
	# 검사의 약속 (이순신×무사시): 이순신이 옮긴 방어만큼 무사시의 다음 공격 첫 타 피해 +
	if play.owner_id == "yi_sun_sin" and moved > 0:
		SynergyRules.bank_swordsman_vow(bm, moved)


static func _block_per_prior_card(bm: Object, play: CardPlay, effect: Resource) -> void:
	var prior: int = _prior_cards(bm, play.owner_id)
	var amount: int = mini(prior * int(effect.rule_params.per_card), effect.rule_params.cap)
	bm._gain_block(play.owner_id, amount)


static func _prior_cards(bm: Object, hero_id: String) -> int:
	if not bm.deck_mgr:
		return 0
	return maxi(0, bm.deck_mgr.get_cards_played_this_turn(hero_id) - 1)


static func _block_if_target_survives(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.is_enemy_alive(play.target) or bm._lived_at_hit:
		bm._gain_block(play.owner_id, effect.rule_params.amount)


static func _block_ally_if_owner_survives(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.team_mgr.is_alive(play.owner_id):
		bm._gain_block(play.ally_or_owner(), effect.rule_params.amount)


static func _discard_up_to_one_for_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	bm._gain_block(play.owner_id, effect.rule_params.amount)
	bm._trigger_discard_pick(0, 0, play.owner_id, true)


static func _formation_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var others: int = maxi(0, bm.team_mgr.get_living_heroes().size() - 1)
	var params: Dictionary = effect.rule_params
	bm._gain_block(play.owner_id, int(params.base) + others * int(params.per_other_ally))


static func _formation_drill(bm: Object, _play: CardPlay, effect: Resource) -> void:
	for hero: Resource in bm.team_mgr.get_living_heroes():
		if bm._hero_block.get(hero.hero_id, 0) <= 0:
			bm._gain_block(hero.hero_id, effect.rule_params.block)
		else:
			ResourceRules.grant_morale(bm, hero.hero_id, 1)


static func _team_block_consume_morale(bm: Object, _play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var spent: int = 0
	for hero: Resource in bm.team_mgr.get_living_heroes():
		spent += bm._spend_hero_resource(hero.hero_id, "morale", params.morale_per_hero)
	_block_team(bm, int(params.base) + spent * int(params.per_morale))


static func _sacrifice_bank_team_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var spent: int = bm._spend_hero_resource(
			play.owner_id, "sacrifice_bank", params.consume_cap
	)
	_block_team(bm, int(params.base) + spent)


static func _block_team(bm: Object, amount: int) -> void:
	for hero: Resource in bm.team_mgr.get_living_heroes():
		bm._gain_block(hero.hero_id, amount)


static func _morale_if_survives(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.is_enemy_alive(play.target) or bm._lived_at_hit:
		ResourceRules.grant_morale(bm, play.owner_id, effect.rule_params.amount)


static func _heal_if_enemy_debuff(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	if (
			bm.is_enemy_alive(play.target)
			and bm._enemy_status[play.target].get(params.status, 0) > 0
	):
		bm._heal_hero_safe(play.owner_id, params.amount)


static func _heal_ally_if_owner_hp_below(bm: Object, play: CardPlay, effect: Resource) -> void:
	var hp: int = bm.team_mgr.get_current_hp(play.owner_id)
	var max_hp: int = bm.team_mgr.get_hero(play.owner_id).max_hp
	if hp * 100 <= max_hp * int(effect.rule_params.hp_percent):
		bm._heal_hero_safe(play.ally_or_owner(), effect.rule_params.amount)


static func _overflow_heal(bm: Object, play: CardPlay, effect: Resource) -> void:
	var ally_id: String = play.ally_or_owner()
	if not bm.team_mgr.is_alive(ally_id):
		return
	var before: int = bm.team_mgr.get_current_hp(ally_id)
	var amount: int = effect.rule_params.heal
	if bm._heal_hero_safe(ally_id, amount):
		var restored: int = bm.team_mgr.get_current_hp(ally_id) - before
		var overflow: int = maxi(0, amount - restored)
		bm._gain_block(ally_id, mini(effect.rule_params.block_cap, overflow))


static func _block_to_heal(bm: Object, play: CardPlay, effect: Resource) -> void:
	var ally_id: String = play.ally_or_owner()
	if not bm.team_mgr.is_alive(ally_id):
		return
	var spent: int = ResourceRules.spend_block(bm, ally_id, effect.rule_params.consume_cap)
	if spent > 0:
		bm._heal_hero_safe(ally_id, spent)
	bm.deck_mgr.draw_cards_h(play.owner_id, effect.rule_params.draw)


static func _delayed_team_heal(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	bm._register_power(
			"power.limited_team_heal", play.owner_id, params.amount,
			{"remaining_turns": params.turns}
	)


static func _revive_or_heal(bm: Object, play: CardPlay, effect: Resource) -> void:
	var dead_id: String = ""
	for hero: Resource in bm.team_mgr.heroes:
		if not bm.team_mgr.is_alive(hero.hero_id):
			dead_id = hero.hero_id
			if dead_id == play.ally_id:
				break
	if dead_id == "":
		bm._heal_hero_safe(play.ally_or_owner(), effect.rule_params.heal)
		return
	var max_hp: int = bm.team_mgr.get_hero(dead_id).max_hp
	var hp: int = int(max_hp * float(effect.rule_params.revive_percent) / 100.0)
	bm.team_mgr.revive(dead_id, maxi(1, hp))


static func _sacrifice_then_power(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	ResourceRules.sacrifice_hp(bm, play.owner_id, params.sacrifice)
	if bm.team_mgr.is_alive(play.owner_id):
		bm._register_power(
				params.power, play.owner_id, params.amount, {"card_name": play.card.card_name}
		)
	bm._check_lose_condition()
