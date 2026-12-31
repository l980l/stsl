extends RefCounted
# C7 케르베로스: 물기 = CHARGE_UP(1) 뒤 행동 여러 개(머리마다 하나).
# 지난 케르베로스 차례 뒤로 낸 스킬 카드만큼 뒤쪽 머리부터 잠들어 이번 물기를 건너뛴다.
const IntentRes = preload("res://resources/intent_resource.gd")
const CardRes = preload("res://resources/card_resource.gd")
const ID := "sleepy_heads"


# 팩토리가 쓰는 물기 행동 하나. value 는 옛 단위(×10), 머리 하나의 피해.
static func bite(value: int, heads: int) -> Resource:
	var it := IntentRes.new()
	it.action_type = IntentRes.ActionType.CHARGE_UP
	it.charge_turns = 1
	for _head in range(heads):
		var hit := IntentRes.new()
		hit.action_type = IntentRes.ActionType.ATTACK
		hit.value = value
		hit.target = IntentRes.TargetType.RANDOM
		hit.damage_type = "bite_attack"
		it.payoff_intents.append(hit)
	return it


static func card_played(bm: Object, me: int, ev: Dictionary) -> void:
	if int(ev.card.card_type) != CardRes.CardType.SKILL:
		return
	var s: Dictionary = bm.mech_state(me, ID)
	s["skills"] = int(s.get("skills", 0)) + 1
	bm.mech_notify("enemy_%d" % me)


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	return _head_asleep(bm, me, ev.intent)


# 실제 물기는 before_intent 가 건너뛴다. 여기서는 의도 숫자(와 그것을 읽는 자동 플레이)만 0 으로 맞춘다.
static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.preview and _head_asleep(bm, me, ev.intent):
		ev.ctx.mitigation.append(0.0)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID)["skills"] = 0
	bm.mech_notify("enemy_%d" % me)


static func _asleep(bm: Object, me: int) -> int:
	var p: Dictionary = bm.mech_params(me, ID)
	return mini(
			int(bm.mech_state(me, ID).get("skills", 0)) / int(p.n_per_head), int(p.n_max_asleep)
	)


static func _head_asleep(bm: Object, me: int, intent: Resource) -> bool:
	for step: Resource in bm._get_active_pattern(me):
		if step.action_type == IntentRes.ActionType.CHARGE_UP:
			var head: int = step.payoff_intents.find(intent)
			if head >= 0:
				return head >= int(bm.mech_params(me, ID).n_heads) - _asleep(bm, me)
	return false


static func readouts(bm: Object, me: int) -> Array:
	var p: Dictionary = bm.mech_params(me, ID)
	return [{"icon": "intent:skill", "text": "%d/%d" % [_asleep(bm, me), p.n_max_asleep],
		"tip_key": "mech.sleepy_heads.tip", "tip_args": [p.n_per_head, p.n_max_asleep]}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me or not _head_asleep(bm, me, ev.intent):
		return {}
	return {
		"icon": "status:stun",
		"number": -1,
		"label_key": "mech.sleepy_heads.intent",
		"tip_key": "mech.sleepy_heads.intent_tip",
	}


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.sleepy_heads.name",
		"desc_key": "mech.sleepy_heads.desc",
		"desc_args": [params.n_per_head, params.n_max_asleep],
	}
