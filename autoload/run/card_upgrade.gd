# autoload/run/card_upgrade.gd
# 카드 한 장을 한 단계 강화한다.
extends RefCounted

const E := EffectResource.EffectType

const RATES := {
	CardResource.Rarity.COMMON: 0.08,
	CardResource.Rarity.UNCOMMON: 0.10,
	CardResource.Rarity.RARE: 0.12,
	CardResource.Rarity.LEGENDARY: 0.14,
	CardResource.Rarity.DIVINE: 0.16,
}
# 기본값의 비율로 느는 효과
const PERCENT_TYPES := [
	E.DAMAGE,
	E.BLOCK,
	E.HEAL,
	E.BLOCK_ALL,
	E.HEAL_ALL,
	E.FORMATION_BLOCK,
	E.COUNTER_BLOCK,
	E.POISON_BURST,
	E.CONSUME_MORALE,
	E.CONDITIONAL_DMG,
	E.PER_DRAW_DMG,
]
# 한 단계에 1씩 느는 효과
const STEP_TYPES := [
	E.DRAW,
	E.ENERGY,
	E.GAIN_MORALE,
	E.APPLY_STATUS,
	E.CHARM,
	E.COST_NEXT,
	E.SUMMON_TOKEN,
	E.ON_KILL_DRAW,
]


static func apply(card: Resource) -> void:
	if not card.can_upgrade():
		return
	card.upgrade_level += 1
	# v3 카드에는 카드별로 승인된 1강 수치만 적용한다. 명시되지 않은
	# 보조 효과는 그대로 두어, 예전 일괄 퍼센트 강화가 새 카드에 섞이지 않는다.
	if card.has_explicit_upgrade:
		_apply_explicit(card)
	else:
		_apply_by_rate(card)


static func _apply_explicit(card: Resource) -> void:
	if card.upgrade_cost >= 0:
		card.cost = card.upgrade_cost
	for effect: Resource in card.effects:
		if effect.upgrade_target != "":
			effect.target = effect.upgrade_target
		if effect.upgrade_value >= 0:
			effect.value = effect.upgrade_value
		if effect.upgrade_bonus_value >= 0:
			effect.bonus_value = effect.upgrade_bonus_value
		for param: Variant in effect.upgrade_rule_params:
			effect.rule_params[param] = effect.upgrade_rule_params[param]


static func _apply_by_rate(card: Resource) -> void:
	var level: int = card.upgrade_level
	var rate: float = RATES.get(card.rarity, 0.0)
	for effect: Resource in card.effects:
		var is_power: bool = effect.status_type.begins_with("power.")
		if effect.effect_type in PERCENT_TYPES:
			effect.value = int(effect.base_value * (1.0 + rate * level))
			effect.bonus_value = int(effect.base_bonus_value * (1.0 + rate * level))
		elif effect.effect_type == E.APPLY_STATUS and is_power:
			effect.value = effect.base_value + level
		elif effect.effect_type in STEP_TYPES:
			var bonus: int = effect.base_bonus_value
			effect.value = effect.base_value + level
			effect.bonus_value = bonus + level if bonus > 0 else 0
