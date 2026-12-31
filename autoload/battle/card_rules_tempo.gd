extends RefCounted
# 패·기력·비용·다음 공격처럼 차례의 흐름을 다루는 카드 규칙 (rule_id).

const CardConditions = preload("res://autoload/battle/card_conditions.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


static func handlers() -> Dictionary:
	return {
		"ally_attack_discount": _ally_attack_discount,
		"ally_next_card_free": _ally_next_card_free,
		"allies_next_turn_energy": _allies_next_turn_energy,
		"next_turn_energy": _next_turn_energy,
		"morale_attack_discount": _morale_attack_discount,
		"guard_attack_discount": _guard_attack_discount,
		"next_cards_cost_reduction": _next_cards_cost_reduction,
		"next_attack_cost_reduction": _next_attack_cost_reduction,
		"next_attack_first_hit_bonus": _next_attack_first_hit_bonus,
		"duel_preparation": _duel_preparation,
		"add_card_to_hand": _add_card_to_hand,
		"raise_token_cap": _raise_token_cap,
		"recruit_or_draw": _recruit_or_draw,
		"discard_for_draw": _discard_for_draw,
		"target_low_hp_draw": _target_low_hp_draw,
		"weak_enemy_draw": _weak_enemy_draw,
		"bank_draw": _bank_draw,
		"empty_reload": _empty_reload,
		"third_card_draw_once": _third_card_draw_once,
		"combo_energy_once": _combo_energy_once,
		"hand_empty_energy_once": _hand_empty_energy_once,
		"cleanse_self_weak_vulnerable_if_hand_empty": _cleanse_self_if_hand_empty,
	}


static func _ally_attack_discount(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var ally_id: String = play.ally_or_owner()
	var morale: int = bm._hero_status.get(play.owner_id, {}).get("morale", 0)
	if morale < int(params.consume) or not bm.team_mgr.is_alive(ally_id):
		return
	bm._spend_hero_resource(play.owner_id, "morale", params.consume)
	if ally_id == play.owner_id:
		bm.deck_mgr.reserve_cost_reduction(ally_id, params.amount, 1, true)
	else:
		PowerRules.queue_turn_bonus(
				bm, "power.queued_attack_discount", ally_id, params.amount
		)


static func _ally_next_card_free(bm: Object, play: CardPlay, _effect: Resource) -> void:
	var ally_id: String = play.ally_or_owner()
	if not bm.team_mgr.is_alive(ally_id):
		return
	if ally_id == play.owner_id:
		bm.deck_mgr.reserve_cost_reduction(ally_id, PowerRules.FREE_CARD_REDUCTION, 1)
	else:
		PowerRules.queue_turn_bonus(bm, "power.queued_card_free", ally_id, 1)


static func _allies_next_turn_energy(bm: Object, play: CardPlay, effect: Resource) -> void:
	for hero: Resource in bm.team_mgr.get_living_heroes():
		if hero.hero_id != play.owner_id:
			_queue_energy(bm, hero.hero_id, effect)


static func _next_turn_energy(bm: Object, play: CardPlay, effect: Resource) -> void:
	_queue_energy(bm, play.owner_id, effect)


static func _queue_energy(bm: Object, hero_id: String, effect: Resource) -> void:
	PowerRules.queue_turn_bonus(
			bm, "power.queued_energy", hero_id, effect.rule_params.amount, true
	)


static func _morale_attack_discount(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	if bm._hero_status.get(play.owner_id, {}).get("morale", 0) >= int(params.consume):
		bm._spend_hero_resource(play.owner_id, "morale", params.consume)
		bm.deck_mgr.reserve_cost_reduction(play.owner_id, params.amount, 1, true)


static func _guard_attack_discount(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	if bm._hero_block.get(play.owner_id, 0) >= int(params.threshold):
		bm.deck_mgr.reserve_cost_reduction(play.owner_id, params.amount, 1, true)


static func _next_cards_cost_reduction(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr:
		var params: Dictionary = effect.rule_params
		bm.deck_mgr.reserve_cost_reduction(play.owner_id, params.amount, params.count, false)


static func _next_attack_cost_reduction(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.deck_mgr:
		var params: Dictionary = effect.rule_params
		bm.deck_mgr.reserve_cost_reduction(play.owner_id, params.amount, params.count, true)


static func _next_attack_first_hit_bonus(bm: Object, play: CardPlay, effect: Resource) -> void:
	_raise_first_hit_bonus(bm, play.owner_id, effect.rule_params.amount)


static func _duel_preparation(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var solo: bool = CardConditions.solo_condition_met(bm, play.owner_id)
	_raise_first_hit_bonus(bm, play.owner_id, params.solo_amount if solo else params.amount)


# 다음 공격 강화는 겹치지 않고 큰 값만 남는다.
static func _raise_first_hit_bonus(bm: Object, hero_id: String, amount: int) -> void:
	var status: Dictionary = ResourceRules.hero_status_of(bm, hero_id)
	status["next_attack_first_hit_bonus"] = maxi(
			status.get("next_attack_first_hit_bonus", 0), amount
	)


static func _add_card_to_hand(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	bm._add_generated_card(play.owner_id, str(params.card), int(params.get("count", 1)))


static func _raise_token_cap(bm: Object, play: CardPlay, effect: Resource) -> void:
	bm._token_cap_bonus[play.owner_id] = maxi(
			int(bm._token_cap_bonus.get(play.owner_id, 0)),
			int(effect.rule_params.cap) - bm.TOKEN_MAX_STACK
	)


static func _recruit_or_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	var tokens: int = bm._hero_status.get(play.owner_id, {}).get("tokens", 0)
	# 카드 문구가 "6명"이라 상한이 늘어도 6에서 드로우로 바뀐다
	if tokens >= bm.TOKEN_MAX_STACK:
		bm.deck_mgr.draw_cards_h(play.owner_id, effect.rule_params.draw)
		return
	var room: int = bm.get_token_cap(play.owner_id) - tokens
	bm._apply_status_to_hero(
			play.owner_id, "tokens", mini(int(effect.rule_params.tokens), room)
	)


static func _discard_for_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	bm._trigger_discard_pick(effect.rule_params.draw, 0, play.owner_id, true, true)


# 처치한 것도 '절반 이하'로 친다: 죽였다고 보상이 사라지면 안 된다.
static func _target_low_hp_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not play.has_target(bm):
		return
	var max_hp: int = bm._enemies[play.target].max_hp
	if not bm._enemy_alive[play.target] or bm._enemy_hp[play.target] * 2 <= max_hp:
		bm.deck_mgr.draw_cards_h(play.owner_id, effect.rule_params.draw)


# 저주 보상: 약화된 생존 적 1명당 1장 더 (최대 cap).
static func _weak_enemy_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	var weakened: int = Targeting.living_enemies(bm).filter(
			func(i: int) -> bool: return bm._enemy_status[i].get("weak", 0) > 0
	).size()
	var params: Dictionary = effect.rule_params
	bm.deck_mgr.draw_cards_h(play.owner_id, int(params.draw) + mini(weakened, int(params.cap)))


static func _bank_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var cap: int = params.consume_cap
	var draw: int = int(params.draw)
	if bm._spend_hero_resource(play.owner_id, "sacrifice_bank", cap) == cap:
		draw += int(params.bonus_draw)
	bm.deck_mgr.draw_cards_h(play.owner_id, draw)


static func _empty_reload(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	if bm.deck_mgr.get_hand(play.owner_id).is_empty():
		bm._gain_block(play.owner_id, params.block)
		bm.deck_mgr.draw_cards_h(play.owner_id, params.draw)
	else:
		bm.deck_mgr.draw_cards_h(play.owner_id, params.fallback_draw)


static func _third_card_draw_once(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.deck_mgr:
		return
	var played: int = bm.deck_mgr.get_cards_played_this_turn(play.owner_id)
	if (
			played >= int(effect.rule_params.threshold)
			and ResourceRules.use_once_per_turn(bm, play.owner_id, "third_card_draw")
	):
		bm.deck_mgr.draw_cards_h(play.owner_id, effect.rule_params.draw)


static func _combo_energy_once(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not ResourceRules.use_once_per_turn(bm, play.owner_id, "synergy_combo_energy"):
		return
	var params: Dictionary = effect.rule_params
	var prior: int = maxi(0, bm.deck_mgr.get_cards_played_this_turn(play.owner_id) - 1)
	var energy: int = params.combo if prior >= int(params.threshold) else params.normal
	bm.deck_mgr.add_energy_h(play.owner_id, energy)


static func _hand_empty_energy_once(bm: Object, play: CardPlay, effect: Resource) -> void:
	if (
			_is_hand_empty(bm, play.owner_id)
			and ResourceRules.use_once_per_turn(bm, play.owner_id, "empty_hand_energy")
	):
		bm.deck_mgr.add_energy_h(play.owner_id, effect.rule_params.amount)


static func _cleanse_self_if_hand_empty(
		bm: Object, play: CardPlay, _effect: Resource
) -> void:
	if _is_hand_empty(bm, play.owner_id) and bm._hero_status.has(play.owner_id):
		bm._hero_status[play.owner_id].erase("weak")
		bm._hero_status[play.owner_id].erase("vulnerable")


static func _is_hand_empty(bm: Object, hero_id: String) -> bool:
	return bm.deck_mgr != null and bm.deck_mgr.get_hand(hero_id).is_empty()
