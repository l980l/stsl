extends RefCounted
# 카드 효과 하나를 처리 함수에 넘긴다. 처리 함수: (bm, play: CardPlay, effect) -> void
# 새 효과 종류는 card_effects_*.gd 의 handlers() 에 한 줄을 더하면 된다.
# rule_id 가 있는 효과는 effect_type 과 상관없이 card_rules.gd 가 맡는다.

const EffectRes = preload("res://resources/effect_resource.gd")
const DamageEffects = preload("res://autoload/battle/card_effects_damage.gd")
const StatusEffects = preload("res://autoload/battle/card_effects_status.gd")
const SupportEffects = preload("res://autoload/battle/card_effects_support.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const CardRules = preload("res://autoload/battle/card_rules.gd")
const CardStrike = preload("res://autoload/battle/card_strike.gd")

static var _handlers: Dictionary = {}  # EffectType → Callable


static func apply(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not _condition_met(bm, play, effect):
		return
	if effect.rule_id != "":
		CardRules.apply(bm, play, effect)
		bm._lived_at_hit = false
		if effect.effect_type == EffectRes.EffectType.DAMAGE:
			play.hit_bonus = 0
		return
	if _handlers.is_empty():
		for group: GDScript in [DamageEffects, StatusEffects, SupportEffects]:
			_handlers.merge(group.handlers())
	if _handlers.has(effect.effect_type):
		_handlers[effect.effect_type].call(bm, play, effect)


# 잔상 재시전: 규칙 효과와 피해만 한 번 더 일어난다.
static func apply_echo(bm: Object, play: CardPlay, effect: Resource) -> void:
	if not _condition_met(bm, play, effect):
		return
	if effect.rule_id != "":
		CardRules.apply(bm, play, effect)
	elif effect.effect_type == EffectRes.EffectType.CONDITIONAL_DMG:
		var amount: int = bm._card_effect_base_damage(effect, play.owner_id, play.target)
		CardStrike.hit(bm, play, effect, play.target, amount, 0)
	elif effect.effect_type == EffectRes.EffectType.DAMAGE:
		DamageEffects.echo_damage(bm, play, effect)


static func _condition_met(bm: Object, play: CardPlay, effect: Resource) -> bool:
	return effect.condition == "" or bm._evaluate_condition(effect.condition, play.card)
