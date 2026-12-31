extends RefCounted
# 카드별 특수 규칙(EffectResource.rule_id)을 처리 함수에 넘긴다.
# 처리 함수: (bm, play: CardPlay, effect) -> void. 새 규칙은 주제에 맞는 card_rules_*.gd 의
# handlers() 에 한 줄을 더하면 된다. 표에 없는 규칙은 카드를 낼 때 아무 일도 하지 않는다:
# duel_counts_solo·on_discard_play·in_hand_revive 는 결투 상태·버림·쓰러짐에서,
# cost_per_missing_hp·cost_zero_below_hp 는 비용을 계산할 때 따로 본다.

const AttackRules = preload("res://autoload/battle/card_rules_attack.gd")
const AfflictionRules = preload("res://autoload/battle/card_rules_affliction.gd")
const GuardRules = preload("res://autoload/battle/card_rules_guard.gd")
const TempoRules = preload("res://autoload/battle/card_rules_tempo.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")

static var _handlers: Dictionary = {}  # rule_id → Callable


static func apply(bm: Object, play: CardPlay, effect: Resource) -> void:
	if _handlers.is_empty():
		for group: GDScript in [AttackRules, AfflictionRules, GuardRules, TempoRules]:
			_handlers.merge(group.handlers())
	if _handlers.has(effect.rule_id):
		_handlers[effect.rule_id].call(bm, play, effect)
