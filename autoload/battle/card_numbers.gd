extends RefCounted
# 카드 피해의 밑값과 보너스 계산. 상태를 바꾸지 않는다 — 카드 문구·예측 피해·실제 해결이 함께 쓴다.

const CardRes = preload("res://resources/card_resource.gd")
const EffectRes = preload("res://resources/effect_resource.gd")
const CardConditions = preload("res://autoload/battle/card_conditions.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")

# rule_id → 밑값 계산 함수. (bm, effect, owner_id, enemy_status, before_play) -> int
# before_play: 아직 손에 든 카드 (낸 뒤에는 이 카드도 이번 차례에 낸 수에 들어 있다)
static var _rule_damage: Dictionary = {
	"poison_tick_now": _poison_tick,
	"poison_burst_multiplier": _poison_burst,
	"block_multi_hit": _block_multi_hit,
	"block_damage_all": _block_damage,
	"consume_own_block": _consume_block,
	"debuff_cash_damage": _debuff_cash,
	"damage_per_debuff_type": _per_debuff_type,
	"consume_charm_damage": _consume_charm,
	"marked_cash_all": _marked_cash,
	"duel_status_damage": _duel_status,
	"morale_spend_damage": _morale_spend,
	"morale_all_damage": _morale_all,
	"team_morale_damage": _team_total.bind("morale"),
	"team_token_damage": _team_total.bind("tokens"),
	"token_count_damage_all": _token_count,
	"consume_own_tokens": _consume_tokens,
	"consume_own_tokens_all": _consume_tokens,
	"cards_played_damage_all": _cards_played,
	"other_card_this_turn_damage": _other_card,
	"sacrifice_bank_payoff": _sacrifice_bank,
}


# Pure projection used by card text and the queued-damage indicator.
static func base_damage(
		bm: Object, effect: Resource, owner_id: String, target: int, before_play: bool
) -> int:
	var status: Dictionary = {}
	if target >= 0 and target < bm._enemy_status.size():
		status = bm._enemy_status[target]
	match effect.rule_id:
		"paired_draw_damage":
			return paired_draw_damage(bm, owner_id, effect.rule_params)
		"sacrifice_total_damage_all":
			return effect.value + sacrifice_bonus(bm, owner_id, effect.rule_params)
		"heal_turn_damage", "heal_battle_damage":
			return heal_cash_damage(bm, effect)
		"intent_punish_damage":
			return effect.bonus_value if bm._enemy_intends_attack(target) else effect.value
	if _rule_damage.has(effect.rule_id):
		return _rule_damage[effect.rule_id].call(bm, effect, owner_id, status, before_play)
	if (
			effect.effect_type == EffectRes.EffectType.CONDITIONAL_DMG
			and _would_meet(bm, effect.status_type, owner_id, target, status, before_play)
	):
		return effect.bonus_value
	return effect.value


# 이 효과가 실제로 몇 번 치는가 (예상 피해와 실제 해결이 함께 쓴다).
static func effect_hits(bm: Object, card: Resource, effect: Resource) -> int:
	match effect.rule_id:
		"attack_chain_hits":
			var most: int = int(effect.rule_params.get("max_hits", effect.hit_count))
			return mini(effect.hit_count + _prior_attack_cards(bm, card), most)
		"repeat_if_healed_all":
			return effect.hit_count * (2 if bm._team_healed_turn > 0 else 1)
	return effect.hit_count


# 뽑은 카드 두 장마다 per_pair, 남은 한 장은 per_odd
@warning_ignore("integer_division")
static func paired_draw_damage(bm: Object, owner_id: String, params: Dictionary) -> int:
	var draws: int = bm.deck_mgr.get_draws_this_turn(owner_id) if bm.deck_mgr else 0
	if draws <= 0:
		return 0
	var damage: int = (draws / 2) * int(params.per_pair) + (draws % 2) * int(params.per_odd)
	return damage + int(params.get("upgrade_bonus", 0))


# 성전 회복량 피해 — 기본 피해 + 회복량의 percent% (cap 이 있으면 보너스 상한).
@warning_ignore("integer_division")
static func heal_cash_damage(bm: Object, effect: Resource) -> int:
	var params: Dictionary = effect.rule_params
	var healed: int = bm._team_healed_battle
	if effect.rule_id == "heal_turn_damage":
		healed = bm._team_healed_turn
	var bonus: int = healed * int(params.get("percent", 0)) / 100
	if params.has("cap"):
		bonus = mini(bonus, int(params.cap))
	return effect.value + bonus


# 성녀의 화염: 이번 전투에 카드로 바친 체력의 percent%. upcoming 은 이 카드가 먼저 바칠 체력.
@warning_ignore("integer_division")
static func sacrifice_bonus(
		bm: Object, hero_id: String, params: Dictionary, upcoming: int = 0
) -> int:
	var sacrificed: int = int(bm._sacrificed_battle.get(hero_id, 0)) + upcoming
	return mini(sacrificed * int(params.get("percent", 0)) / 100, int(params.get("cap", 0)))


# 검사의 결의: 이번 차례 첫 공격 카드를 해결하는 동안의 피해 배율 보너스.
static func attack_pct_bonus(bm: Object, card: Resource) -> float:
	if card == null:
		return 0.0
	var uses: Dictionary = bm._turn_effect_uses.get(card.owner_id, {})
	if int(uses.get("first_attack_card", 0)) != card.get_instance_id():
		return 0.0
	return _first_attack_pct(bm, card.owner_id)


# 손에 든 카드 미리보기: 아직 이번 차례에 공격 카드를 내지 않았다면 이 카드가 첫 공격이 된다.
static func attack_pct_preview(bm: Object, card: Resource) -> float:
	if card == null or int(card.card_type) != CardRes.CardType.ATTACK:
		return 0.0
	if bm._turn_effect_uses.get(card.owner_id, {}).has("first_attack_card"):
		return 0.0
	return _first_attack_pct(bm, card.owner_id)


# 피해 계산식을 거치지 않고 바로 피해를 넣는 옛 효과(방어 비례·무작위 연타)에도 같은 보너스를 준다.
static func with_attack_bonus(bm: Object, card: Resource, amount: int) -> int:
	return int(floor(amount * (1.0 + attack_pct_bonus(bm, card))))


static func _first_attack_pct(bm: Object, hero_id: String) -> float:
	return float(PowerRules.value_of(bm, "power.first_attack_bonus", hero_id)) / 100.0


# 선풍참: 이번 차례에 이 카드보다 먼저 낸 공격 카드 수. 이 카드를 해결하는 중이면 낼 때 적어 둔 수를 쓴다
# (무기가 닿기를 기다리는 동안 다른 공격을 더 내도 늘지 않는다. 그래서 내기 전 미리보기와 해결 중 계산이 같은 답을 낸다).
static func _prior_attack_cards(bm: Object, card: Resource) -> int:
	var uses: Dictionary = bm._turn_effect_uses.get(card.owner_id, {})
	var order: Dictionary = uses.get("attack_order", {})
	return int(order.get(card.get_instance_id(), uses.get("attack_cards", 0)))


# ─── CONDITIONAL_DMG 의 조건을 채운 것으로 보이는가 ───
# 손에 든 카드(before_play)는 낸 뒤의 손패 수와 낸 카드 수로 센다.
static func _would_meet(
		bm: Object, cond: String, owner_id: String, target: int, status: Dictionary,
		before_play: bool
) -> bool:
	match cond:
		"low_hp", "very_low_hp":
			var hero: Resource = bm.team_mgr.get_hero(owner_id) if bm.team_mgr else null
			var percent: int = 30 if cond == "very_low_hp" else 50
			return hero != null and _hero_hp_at_most(bm, hero, percent)
		"morale":
			return bm._hero_status.get(owner_id, {}).get("morale", 0) > 0
		"has_poison":
			return status.get("poison_dmg", 0) > 0
		"has_poison_1", "has_poison_2", "has_poison_5", "has_poison_10":
			return status.get("poison_dmg", 0) >= CardConditions.poison_gate(bm, cond)
		"enemy_count_1":
			return CardConditions.solo_condition_met(bm, owner_id)
		"has_debuffs_3":
			return CardConditions.has_three_debuffs(status)
		"cards_played_before":
			return _cards_played_by(bm, owner_id) >= (1 if before_play else 2)
		"team_hp_below_30":
			return bm.team_mgr != null and bm.team_mgr.get_living_heroes().any(
					func(h: Resource) -> bool: return _hero_hp_at_most(bm, h, 30)
			)
		"hand_size_0":
			var held: int = 1 if before_play else 0
			return bm.deck_mgr != null and bm.deck_mgr.get_hand(owner_id).size() <= held
		"enemy_hp_below_30":
			return _enemy_hp_at_most(bm, target, 30)
		"enemy_hp_below_50":
			return _enemy_hp_at_most(bm, target, 50)
	return false


static func _hero_hp_at_most(bm: Object, hero: Resource, percent: int) -> bool:
	return bm.team_mgr.get_current_hp(hero.hero_id) * 100 <= hero.max_hp * percent


static func _enemy_hp_at_most(bm: Object, target: int, percent: int) -> bool:
	if target < 0 or target >= bm._enemies.size():
		return false
	return bm._enemy_hp[target] * 100 <= bm._enemies[target].max_hp * percent


static func _cards_played_by(bm: Object, hero_id: String) -> int:
	return bm.deck_mgr.get_cards_played_this_turn(hero_id) if bm.deck_mgr else 0


static func _hero_amount(bm: Object, hero_id: String, key: String) -> int:
	return int(bm._hero_status.get(hero_id, {}).get(key, 0))


# ─── 규칙마다의 밑값 (_rule_damage) ───
static func _poison_tick(
		_bm: Object, _effect: Resource, _owner_id: String, status: Dictionary, _before: bool
) -> int:
	return int(status.get("poison_dmg", 0)) if status.get("poison_dur", 0) > 0 else 0


static func _poison_burst(
		_bm: Object, effect: Resource, _owner_id: String, status: Dictionary, _before: bool
) -> int:
	if status.get("poison_dur", 0) <= 0:
		return 0
	return int(status.get("poison_dmg", 0)) * int(effect.rule_params.multiplier)


static func _block_multi_hit(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	return effect.value + mini(
			bm._hero_block.get(owner_id, 0), effect.rule_params.consume_cap
	)


static func _block_damage(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	return effect.value + bm._hero_block.get(owner_id, 0)


static func _consume_block(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	var params: Dictionary = effect.rule_params
	var spent: int = mini(bm._hero_block.get(owner_id, 0), params.consume_cap)
	return effect.value + int(spent * float(params.multiplier))


static func _debuff_cash(
		_bm: Object, effect: Resource, _owner_id: String, status: Dictionary, _before: bool
) -> int:
	var spent: int = 0
	for key: String in effect.rule_params.statuses:
		spent += mini(int(status.get(key, 0)), int(effect.rule_params.consume_cap))
	return effect.value + spent * effect.bonus_value


static func _per_debuff_type(
		_bm: Object, effect: Resource, _owner_id: String, status: Dictionary, _before: bool
) -> int:
	var kinds: int = StatusRules.debuff_kinds(status)
	return effect.value + mini(kinds, effect.rule_params.cap) * effect.bonus_value


static func _consume_charm(
		_bm: Object, effect: Resource, _owner_id: String, status: Dictionary, _before: bool
) -> int:
	var spent: int = mini(status.get("charm", 0), effect.rule_params.consume_cap)
	return effect.value + spent * effect.bonus_value


static func _marked_cash(
		_bm: Object, effect: Resource, owner_id: String, status: Dictionary, _before: bool
) -> int:
	var marked: bool = owner_id in status.get("marked_by", [])
	return effect.value + (effect.bonus_value if marked else 0)


static func _duel_status(
		bm: Object, effect: Resource, owner_id: String, status: Dictionary, _before: bool
) -> int:
	var params: Dictionary = effect.rule_params
	var empowered: bool = (
			CardConditions.solo_condition_met(bm, owner_id)
			and status.get(params.status, 0) >= int(params.consume)
	)
	return effect.bonus_value if empowered else effect.value


static func _morale_spend(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	var affordable: bool = (
			_hero_amount(bm, owner_id, "morale") >= int(effect.rule_params.consume)
	)
	return effect.bonus_value if affordable else effect.value


static func _morale_all(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	var spent: int = mini(
			_hero_amount(bm, owner_id, "morale"), int(effect.rule_params.consume_cap)
	)
	return effect.value + spent * effect.bonus_value


static func _team_total(
		bm: Object, effect: Resource, _owner_id: String, _status: Dictionary, _before: bool,
		key: String
) -> int:
	var total: int = ResourceRules.team_total(bm, key)
	return effect.value + mini(total * effect.bonus_value, effect.rule_params.cap)


static func _token_count(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	return effect.value + _hero_amount(bm, owner_id, "tokens") * effect.bonus_value


static func _consume_tokens(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	var params: Dictionary = effect.rule_params
	var cap: int = params.get("consume_cap", params.get("consume", 0))
	return effect.value + mini(_hero_amount(bm, owner_id, "tokens"), cap) * effect.bonus_value


static func _cards_played(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, before: bool
) -> int:
	var played: int = _cards_played_by(bm, owner_id) + (1 if before else 0)
	return effect.value + maxi(1, played) * effect.bonus_value


static func _other_card(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, before: bool
) -> int:
	var enough: int = 1 if before else 2
	return effect.bonus_value if _cards_played_by(bm, owner_id) >= enough else effect.value


static func _sacrifice_bank(
		bm: Object, effect: Resource, owner_id: String, _status: Dictionary, _before: bool
) -> int:
	return effect.value + mini(
			_hero_amount(bm, owner_id, "sacrifice_bank"), effect.rule_params.consume_cap
	)
