extends RefCounted
# 피해를 주는 카드 효과 (rule_id 가 없는 것).

const EffectRes = preload("res://resources/effect_resource.gd")
const CombatScale = preload("res://resources/balance/combat_scale.gd")
const CardConditions = preload("res://autoload/battle/card_conditions.gd")
const CardNumbers = preload("res://autoload/battle/card_numbers.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const CardStrike = preload("res://autoload/battle/card_strike.gd")
const DamageContext = preload("res://autoload/battle/damage_context.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")


static func handlers() -> Dictionary:
	return {
		EffectRes.EffectType.DAMAGE: _damage,
		EffectRes.EffectType.CONDITIONAL_DMG: _conditional_damage,
		EffectRes.EffectType.CONSUME_MORALE: _consume_morale,
		EffectRes.EffectType.POISON_BURST: _poison_burst,
		EffectRes.EffectType.COUNTER_BLOCK: _counter_block,
		EffectRes.EffectType.PER_DRAW_DMG: _damage_per_draw,
		EffectRes.EffectType.DAMAGE_PER_BLOCK: _damage_per_block,
		EffectRes.EffectType.DAMAGE_PER_DEAD_ALLY: _damage_per_dead_ally,
		EffectRes.EffectType.DAMAGE_PER_HAND_SIZE: _damage_per_hand_size,
		EffectRes.EffectType.DAMAGE_PER_TOKEN: _damage_per_token,
		EffectRes.EffectType.DAMAGE_PER_TEAM_MORALE: _damage_per_team_morale,
		EffectRes.EffectType.DAMAGE_PER_TEAM_TOKEN: _damage_per_team_token,
		EffectRes.EffectType.DAMAGE_PER_CHARMED_ENEMY: _damage_per_charmed_enemy,
		EffectRes.EffectType.DAMAGE_PER_STATUS_TYPE: _damage_per_status_type,
		EffectRes.EffectType.ENERGY_TO_DAMAGE: _energy_to_damage,
		EffectRes.EffectType.CHARM_TO_DAMAGE: _charm_to_damage,
		EffectRes.EffectType.SACRIFICE_PAYOFF: _sacrifice_payoff,
		EffectRes.EffectType.MULTI_HIT_RANDOM: _multi_hit_random,
	}


# 잔상으로 되풀이되는 DAMAGE. 치명타와 첫 타 보너스가 없다.
static func echo_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var amount: float = effect.value
	if CombatScale.enabled():
		var ctx := DamageContext.new()
		ctx.base = effect.value
		ctx.flat = bm._hero_strength(play.owner_id)
		ctx.out_pct = CardStrike.outgoing_pct(bm, play.card)
		amount = ctx.outgoing()
	else:
		if bm._hero_status.get(play.owner_id, {}).get("weak", 0) > 0:
			amount = int(amount * 0.75)
		amount += bm._hero_strength(play.owner_id)
	var per_hit: int = PowerRules.value_of(bm, "power.bonus_per_hit", play.owner_id)
	for _hit: int in range(effect.hit_count):
		play.each_enemy(bm, effect, func(i: int) -> void:
			bm._deal_damage_to_enemy(i, amount, effect.damage_type)
			if per_hit > 0:
				bm._deal_damage_to_enemy(i, per_hit, effect.damage_type)
			bm._last_attacker[i] = play.owner_id
		)


static func _damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	var strength: int = bm._hero_strength(play.owner_id)
	var ctx := DamageContext.new()
	ctx.base = effect.value
	ctx.out_pct = CardStrike.outgoing_pct(bm, play.card)
	# power.bonus_per_hit: 히트당 추가 피해
	var per_hit: int = PowerRules.value_of(bm, "power.bonus_per_hit", play.owner_id)
	var look: String = effect.look if effect.target != "ALL" else ""
	for hit: int in range(effect.hit_count):
		ctx.flat = strength + (play.hit_bonus if hit == 0 else 0)
		play.each_enemy(bm, effect, func(i: int) -> void:
			_damage_one(bm, play, effect, ctx, i, per_hit, look)
		)
	play.hit_bonus = 0
	# power.every_nth_attack_bonus: N번째 DAMAGE 효과마다 추가 피해
	PowerRules.trigger_damage_rhythm(bm, play.owner_id, effect, play.target)


static func _damage_one(
		bm: Object, play: CardPlay, effect: Resource, ctx: DamageContext, index: int,
		per_hit: int, look: String
) -> void:
	var crit: Dictionary = bm._roll_crit(index, CardStrike.is_marked(bm, index), play.owner_id)
	ctx.crit_mult = crit["crit_mult"]
	bm.hit_look = look
	bm._deal_damage_to_enemy(
			index, ctx.outgoing(), effect.damage_type, crit["is_crit"], play.owner_id
	)
	if per_hit > 0:
		bm._deal_damage_to_enemy(index, per_hit, effect.damage_type)
	bm.hit_look = ""
	bm._last_attacker[index] = play.owner_id


static func _conditional_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not play.has_target(bm):
		return
	var amount: int = effect.value
	if effect.status_type == "dead_ally_count":
		# 사망 아군 수 × bonus_value + value 피해
		amount += effect.bonus_value * Targeting.dead_hero_count(bm)
	elif CardConditions.damage_condition_met(bm, effect.status_type, play):
		amount = effect.bonus_value
	CardStrike.hit(bm, play, effect, play.target, amount, play.hit_bonus)
	play.hit_bonus = 0


static func _consume_morale(bm: Object, play: CardPlay, effect: Resource) -> void:
	var owner_id: String = play.owner_id
	var morale: int = bm._hero_status.get(owner_id, {}).get("morale", 0)
	if morale < effect.value:
		return
	bm._hero_status[owner_id]["morale"] = morale - effect.value
	bm.morale_changed.emit(owner_id, morale - effect.value)
	if effect.value > 0:
		ResourceRules.on_morale_spent(bm, owner_id)
	if play.has_target(bm):
		bm._deal_damage_to_enemy(play.target, effect.bonus_value, effect.damage_type)


static func _poison_burst(bm: Object, play: CardPlay, effect: Resource) -> void:
	play.each_enemy(bm, effect, func(i: int) -> void:
		var poison: int = bm._enemy_status[i].get("poison_dmg", 0)
		if poison > 0:
			@warning_ignore("integer_division")
			var burst: int = poison * effect.value / 100
			bm._deal_damage_to_enemy(i, burst, effect.damage_type)
			bm._enemy_status[i]["poison_dmg"] = 0
			bm._enemy_status[i]["poison_dur"] = 0
	)


static func _counter_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var damage: int = int(bm._hero_block.get(play.owner_id, 0) * effect.value / 100.0)
	if play.target >= 0 and damage > 0:
		bm._deal_damage_to_enemy(play.target, damage)


# 본인 영웅의 이번 차례 드로우 수 × value
static func _damage_per_draw(bm: Object, play: CardPlay, effect: Resource) -> void:
	var drawn: int = bm.deck_mgr.get_draws_this_turn(play.owner_id) if bm.deck_mgr else 0
	if play.target >= 0 and drawn > 0:
		bm._deal_damage_to_enemy(play.target, drawn * effect.value)


static func _damage_per_block(bm: Object, play: CardPlay, effect: Resource) -> void:
	var damage: int = int(bm._hero_block.get(play.owner_id, 0) * effect.value / 100.0)
	if play.target >= 0 and damage > 0:
		damage = CardNumbers.with_attack_bonus(bm, play.card, damage)
		bm._deal_damage_to_enemy(play.target, damage)


static func _damage_per_dead_ally(bm: Object, play: CardPlay, effect: Resource) -> void:
	var dead: int = Targeting.dead_hero_count(bm)
	if play.target >= 0 and dead > 0:
		bm._deal_damage_to_enemy(play.target, dead * effect.value, effect.damage_type)


static func _damage_per_hand_size(bm: Object, play: CardPlay, effect: Resource) -> void:
	if play.target < 0 or not bm.deck_mgr:
		return
	var hand_size: int = bm.deck_mgr.get_hand(play.owner_id).size()
	if hand_size > 0:
		bm._deal_damage_to_enemy(play.target, hand_size * effect.value, effect.damage_type)


static func _damage_per_token(bm: Object, play: CardPlay, effect: Resource) -> void:
	var tokens: int = bm._hero_status.get(play.owner_id, {}).get("tokens", 0)
	if tokens > 0:
		var bonus: int = PowerRules.value_of(bm, "power.token_bonus_dmg", play.owner_id)
		_hit_with(bm, play, effect, tokens * (effect.value + bonus))


# 교차 영웅: 생존 영웅 전원의 사기 합산 × value 피해
static func _damage_per_team_morale(bm: Object, play: CardPlay, effect: Resource) -> void:
	var total: int = ResourceRules.team_total(bm, "morale")
	if total > 0:
		_hit_with(bm, play, effect, total * effect.value)


# 교차 영웅: 생존 영웅 전원의 토큰 합산 × value 피해
static func _damage_per_team_token(bm: Object, play: CardPlay, effect: Resource) -> void:
	var total: int = ResourceRules.team_total(bm, "tokens")
	if total > 0:
		_hit_with(bm, play, effect, total * effect.value)


# charm 스택 보유 적 수 × value 피해
static func _damage_per_charmed_enemy(bm: Object, play: CardPlay, effect: Resource) -> void:
	var charmed: int = 0
	for i: int in range(bm._enemies.size()):
		if bm._enemy_alive[i] and bm._enemy_status[i].get("charm", 0) > 0:
			charmed += 1
	_hit_with(bm, play, effect, charmed * effect.value)


static func _damage_per_status_type(bm: Object, play: CardPlay, effect: Resource) -> void:
	for i: int in play.enemies_hit(bm, effect):
		var kinds: int = StatusRules.debuff_kinds(bm._enemy_status[i])
		if kinds > 0:
			bm._deal_damage_to_enemy(i, kinds * effect.value, effect.damage_type)
			bm._last_attacker[i] = play.owner_id


# 본인 영웅의 현재 에너지 × value (모두 소비)
static func _energy_to_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	if play.target < 0 or not bm.deck_mgr:
		return
	var energy: int = bm.deck_mgr.get_energy(play.owner_id)
	if energy > 0:
		bm._deal_damage_to_enemy(play.target, energy * effect.value, effect.damage_type)
		bm.deck_mgr.set_energy_h(play.owner_id, 0)


static func _charm_to_damage(bm: Object, play: CardPlay, effect: Resource) -> void:
	for i: int in play.enemies_hit(bm, effect):
		var charm: int = bm._enemy_status[i].get("charm", 0)
		if charm > 0:
			bm._enemy_status[i]["charm"] = 0
			bm._deal_damage_to_enemy(i, charm * effect.bonus_value, effect.damage_type)


# 희생 수치 100(기존 단위)마다 value 만큼 방어 또는 피해. 수치는 줄지 않는다.
static func _sacrifice_payoff(bm: Object, play: CardPlay, effect: Resource) -> void:
	var banked: int = bm._hero_status.get(play.owner_id, {}).get("sacrifice_bank", 0)
	@warning_ignore("integer_division")
	var payout: int = (banked / bm.combat_literal(100)) * effect.value
	if banked <= 0 or payout <= 0:
		return
	if effect.status_type != "block":
		_hit_with(bm, play, effect, payout)
	elif effect.target == "ALL" and bm.team_mgr:
		for hero: Resource in bm.team_mgr.heroes:
			ResourceRules.add_block_quietly(bm, hero.hero_id, payout)
	else:
		ResourceRules.add_block_quietly(bm, play.owner_id, payout)


static func _multi_hit_random(bm: Object, play: CardPlay, effect: Resource) -> void:
	for hit: int in range(effect.hit_count):
		var living: Array = Targeting.living_enemies(bm)
		if living.is_empty():
			break
		var index: int
		if hit < play.picks.size() and play.picks[hit] in living:
			index = play.picks[hit]
		else:
			index = living[randi() % living.size()]
		var amount: int = CardNumbers.with_attack_bonus(bm, play.card, effect.value)
		bm._deal_damage_to_enemy(index, amount, effect.damage_type)
		bm._last_attacker[index] = play.owner_id


static func _hit_with(bm: Object, play: CardPlay, effect: Resource, amount: int) -> void:
	play.each_enemy(bm, effect, func(i: int) -> void:
		bm._deal_damage_to_enemy(i, amount, effect.damage_type)
	)
