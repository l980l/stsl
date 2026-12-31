extends RefCounted
# 피해를 주는 카드 규칙 (rule_id).

const CardConditions = preload("res://autoload/battle/card_conditions.gd")
const CardNumbers = preload("res://autoload/battle/card_numbers.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const CardStrike = preload("res://autoload/battle/card_strike.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")


static func handlers() -> Dictionary:
	return {
		"cards_played_damage_all": _cards_played_damage_all,
		"other_card_this_turn_damage": _other_card_this_turn_damage,
		"paired_draw_damage": _paired_draw_damage,
		"kill_growth_damage": _kill_growth_damage,
		"intent_punish_damage": _intent_punish_damage,
		"duel_status_damage": _duel_status_damage,
		"attack_chain_hits": _attack_chain_hits,
		"block_multi_hit": _block_multi_hit,
		"block_damage_all": _block_damage_all,
		"consume_own_block": _consume_own_block,
		"morale_all_damage": _morale_all_damage,
		"morale_spend_damage": _morale_spend_damage,
		"team_morale_damage": _team_morale_damage,
		"team_token_damage": _team_token_damage,
		"token_count_damage_all": _token_count_damage_all,
		"consume_own_tokens": _consume_own_tokens,
		"consume_own_tokens_all": _consume_own_tokens,
		"soldier_volley": _soldier_volley,
		"soldiers_strike_marked": _soldiers_strike_marked,
		"marked_cash_all": _marked_cash_all,
		"debuff_cash_damage": _debuff_cash_damage,
		"damage_per_debuff_type": _damage_per_debuff_type,
		"consume_charm_damage": _consume_charm_damage,
		"heal_turn_damage": _heal_cash_damage,
		"heal_battle_damage": _heal_cash_damage,
		"repeat_if_healed_all": _repeat_if_healed_all,
		"sacrifice_total_damage_all": _sacrifice_total_damage_all,
		"sacrifice_bank_payoff": _sacrifice_bank_payoff,
	}


static func _cards_played_damage_all(bm: Object, play: CardPlay, effect: Resource) -> void:
	var played: int = 1
	if bm.deck_mgr:
		played = maxi(1, bm.deck_mgr.get_cards_played_this_turn(play.owner_id))
	var amount: int = effect.value + played * effect.bonus_value
	CardStrike.hit_all(bm, play, effect, amount, play.hit_bonus)


static func _other_card_this_turn_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var prior: int = 0
	if bm.deck_mgr:
		prior = bm.deck_mgr.get_cards_played_this_turn(play.owner_id) - 1
	var amount: int = effect.bonus_value if prior > 0 else effect.value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


static func _paired_draw_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var damage: int = CardNumbers.paired_draw_damage(bm, play.owner_id, effect.rule_params)
	# Preserve legacy PER_DRAW_DMG: no strength, weak or crit additions.
	if bm.is_enemy_alive(play.target) and damage > 0:
		bm._deal_damage_to_enemy(play.target, damage)


# 학살의 칸: 이 카드로 처치하면 이번 런 동안 이 카드의 피해가 자란다.
static func _kill_growth_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var kills_before: int = bm._kills_this_card
	CardStrike.hit(bm, play, effect, play.target, effect.value, play.hit_bonus)
	if bm._kills_this_card <= kills_before:
		return
	var params: Dictionary = effect.rule_params
	var grown: int = play.card.grow_run_bonus(effect, int(params.growth), int(params.cap))
	if grown > 0:
		bm.card_grew.emit(play.card, grown)


# 강철 일격: 공격을 준비 중인 적을 치면 더 세고, 그 공격을 약화시킨다.
static func _intent_punish_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	var attacking: bool = bm._enemy_intends_attack(play.target)
	var amount: int = effect.bonus_value if attacking else effect.value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)
	if attacking and bm._enemy_alive[play.target]:
		bm._apply_status_to_enemy(play.target, "weak", int(effect.rule_params.weak))


static func _duel_status_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	var params: Dictionary = effect.rule_params
	var stacks: int = bm._enemy_status[play.target].get(params.status, 0)
	var empowered: bool = (
			CardConditions.solo_condition_met(bm, play.owner_id)
			and stacks >= int(params.consume)
	)
	if empowered:
		ResourceRules.spend_enemy_status(bm, play.target, params.status, params.consume)
	var amount: int = effect.bonus_value if empowered else effect.value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


# 선풍참: 이번 차례에 먼저 낸 공격 카드 1장당 1회 더 벤다.
static func _attack_chain_hits(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.is_enemy_alive(play.target):
		_hit_repeatedly(bm, play, effect, bm._effect_hits(play.card, effect), effect.value)


static func _block_multi_hit(bm: Object, play: CardPlay, effect: Resource) -> void:
	if bm.is_enemy_alive(play.target):
		var spent: int = ResourceRules.spend_block(
				bm, play.owner_id, effect.rule_params.consume_cap
		)
		_hit_repeatedly(bm, play, effect, effect.hit_count, effect.value + spent)


# 노린 적을 여러 번 벤다. 도중에 주인이 (가시 등으로) 쓰러지면 멈춘다.
static func _hit_repeatedly(
		bm: Object, play: CardPlay, effect: Resource, hits: int, amount: int
) -> void:
	var owner_id: String = play.owner_id
	var per_hit: int = PowerRules.value_of(bm, "power.bonus_per_hit", owner_id)
	for hit: int in range(hits):
		if bm.team_mgr != null and not bm.team_mgr.is_alive(owner_id):
			break
		var bonus: int = play.hit_bonus if hit == 0 else 0
		CardStrike.hit(bm, play, effect, play.target, amount, bonus)
		# Preserve the normal multi-hit power's separate bonus hit;
		# it is not multiplied by outgoing weakness or critical chance.
		if per_hit > 0 and bm.is_enemy_alive(play.target) and bm.team_mgr.is_alive(owner_id):
			bm._deal_damage_to_enemy(play.target, per_hit, effect.damage_type)
	if not bm._in_echo_replay and bm.team_mgr.is_alive(owner_id):
		PowerRules.trigger_damage_rhythm(bm, owner_id, effect, play.target)


# 거북선 이정표: 현재 방어만큼 모든 적에게 피해, 방어는 소비하지 않는다.
static func _block_damage_all(bm: Object, play: CardPlay, effect: Resource) -> void:
	var amount: int = effect.value + bm._hero_block.get(play.owner_id, 0)
	CardStrike.hit_all(bm, play, effect, amount, play.hit_bonus)


static func _consume_own_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var block: int = bm._hero_block.get(play.owner_id, 0)
	var spent: int = mini(block, params.consume_cap)
	bm._hero_block[play.owner_id] = block - spent
	bm.hero_block_gained.emit(play.owner_id, -spent)
	var amount: int = effect.value + int(spent * float(params.multiplier))
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


# 보로디노 포격: 사기를 상한까지 전부 쓰고, 쓴 만큼 세진다.
static func _morale_all_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var cap: int = int(effect.rule_params.consume_cap)
	var spent: int = bm._spend_hero_resource(play.owner_id, "morale", cap)
	var amount: int = effect.value + spent * effect.bonus_value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


static func _morale_spend_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var amount: int = effect.value
	var cost: int = effect.rule_params.consume
	if bm._hero_status.get(play.owner_id, {}).get("morale", 0) >= cost:
		bm._spend_hero_resource(play.owner_id, "morale", cost)
		amount = effect.bonus_value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


static func _team_morale_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	_team_total_damage(bm, play, effect, "morale")


static func _team_token_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	_team_total_damage(bm, play, effect, "tokens")


static func _team_total_damage(
		bm: Object, play: CardPlay, effect: Resource, key: String
) -> void:
	var total: int = ResourceRules.team_total(bm, key)
	var amount: int = effect.value + mini(total * effect.bonus_value, effect.rule_params.cap)
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


static func _token_count_damage_all(bm: Object, play: CardPlay, effect: Resource) -> void:
	var tokens: int = int(bm._hero_status.get(play.owner_id, {}).get("tokens", 0))
	var amount: int = effect.value + tokens * effect.bonus_value
	CardStrike.hit_all(bm, play, effect, amount, play.hit_bonus)


static func _consume_own_tokens(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var cap: int = params.get("consume_cap", params.get("consume", 0))
	var spent: int = bm._spend_hero_resource(play.owner_id, "tokens", cap)
	var amount: int = effect.value + spent * effect.bonus_value
	if effect.rule_id.ends_with("_all"):
		CardStrike.hit_all(bm, play, effect, amount, play.hit_bonus)
	else:
		CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


# 질주 보상: 모든 적 피해 후 병사 전원이 즉시 공격하고, 모든 적보다 빠르면 한 번 더 공격한다.
static func _soldier_volley(bm: Object, play: CardPlay, effect: Resource) -> void:
	CardStrike.hit_all(bm, play, effect, effect.value, play.hit_bonus)
	var volleys: int = 2 if TurnQueue.outpaces_enemies(bm, play.owner_id) else 1
	for _volley: int in range(volleys):
		for soldier: int in _soldiers_of(bm, play.owner_id):
			bm._fire_token(play.owner_id, soldier)


# 약탈자의 본능: 병사 전원이 즉시 공격한다. 마킹된 적이 있으면 그 적을 친다 (마킹은 남는다).
static func _soldiers_strike_marked(bm: Object, play: CardPlay, effect: Resource) -> void:
	for soldier: int in _soldiers_of(bm, play.owner_id):
		var marked: Array = Targeting.living_enemies(bm).filter(
				func(i: int) -> bool: return CardStrike.is_marked(bm, i)
		)
		var target: int = -1
		if not marked.is_empty():
			target = marked[randi() % marked.size()]
		bm._fire_token(play.owner_id, soldier, target, int(effect.rule_params.get("extra", 0)))


static func _soldiers_of(bm: Object, hero_id: String) -> Array:
	return range(int(bm._hero_status.get(hero_id, {}).get("tokens", 0)))


static func _marked_cash_all(bm: Object, play: CardPlay, effect: Resource) -> void:
	var any_spent: bool = false
	for i: int in range(bm._enemies.size()):
		if not bm._enemy_alive[i]:
			continue
		var spent: bool = StatusRules.erase_mark(bm, i, play.owner_id)
		any_spent = any_spent or spent
		var amount: int = effect.value + (effect.bonus_value if spent else 0)
		CardStrike.hit(bm, play, effect, i, amount, play.hit_bonus)
	if any_spent:
		bm.deck_mgr.draw_cards_h(play.owner_id, effect.rule_params.draw)


static func _debuff_cash_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var params: Dictionary = effect.rule_params
	var targets: Array = range(bm._enemies.size()) if effect.target == "ALL" else [play.target]
	for i: int in targets:
		if not bm.is_enemy_alive(i):
			continue
		var spent: int = 0
		for key: String in params.statuses:
			spent += ResourceRules.spend_enemy_status(bm, i, key, params.consume_cap)
		var amount: int = effect.value + spent * effect.bonus_value
		CardStrike.hit(bm, play, effect, i, amount, play.hit_bonus)


static func _damage_per_debuff_type(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	var kinds: int = StatusRules.debuff_kinds(bm._enemy_status[play.target])
	var amount: int = effect.value + mini(kinds, effect.rule_params.cap) * effect.bonus_value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)


static func _consume_charm_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not bm.is_enemy_alive(play.target):
		return
	# Base hit resolves first; a killed target cannot pay the follow-up.
	CardStrike.hit(bm, play, effect, play.target, effect.value, play.hit_bonus)
	if not bm._enemy_alive[play.target]:
		return
	var status: Dictionary = bm._enemy_status[play.target]
	var spent: int = mini(status.get("charm", 0), effect.rule_params.consume_cap)
	status["charm"] = status.get("charm", 0) - spent
	bm.status_applied.emit("enemy_%d" % play.target, "charm", status["charm"])
	if spent > 0:
		bm._deal_damage_to_enemy(
				play.target, spent * effect.bonus_value, effect.damage_type, false, play.owner_id
		)


# 성전 보상: 아군이 실제로 회복한 양을 모든 적 피해로 바꾼다.
static func _heal_cash_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var amount: int = CardNumbers.heal_cash_damage(bm, effect)
	CardStrike.hit_all(bm, play, effect, amount, play.hit_bonus)


# 신성의 물결: 이번 차례에 아군 체력이 회복됐다면 한 번 더.
static func _repeat_if_healed_all(bm: Object, play: CardPlay, effect: Resource) -> void:
	for wave: int in range(bm._effect_hits(play.card, effect)):
		var bonus: int = play.hit_bonus if wave == 0 else 0
		CardStrike.hit_all(bm, play, effect, effect.value, bonus)


static func _sacrifice_total_damage_all(bm: Object, play: CardPlay, effect: Resource) -> void:
	var bonus: int = CardNumbers.sacrifice_bonus(bm, play.owner_id, effect.rule_params)
	CardStrike.hit_all(bm, play, effect, effect.value + bonus, play.hit_bonus)


static func _sacrifice_bank_payoff(bm: Object, play: CardPlay, effect: Resource) -> void:
	var cap: int = effect.rule_params.consume_cap
	var spent: int = bm._spend_hero_resource(play.owner_id, "sacrifice_bank", cap)
	CardStrike.hit_all(bm, play, effect, effect.value + spent, play.hit_bonus)
