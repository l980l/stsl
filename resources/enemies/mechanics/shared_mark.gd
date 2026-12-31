extends RefCounted
# C21 표식 — 표식 찍힌 영웅은 모든 적의 공격에 피해를 50% 더 받는다(취약·약점과 합산). 전역 장치.
# 찍기(MARK_TARGET)와 풀기(찍은 적의 죽음)는 전투 관리자의 marked_by 그대로다.
const IntentRes := preload("res://resources/intent_resource.gd")
const ID := "shared_mark"
const FLAGS := ["no_mark_crit"]  # 옛 규칙(적의 치명타 확률 +30%)을 끈다
const PCT_MARK := 50


static func hero_incoming(bm: Object, _me: int, ev: Dictionary) -> void:
	# 때린 적이 없는 피해(인과응보·가시)에는 붙지 않는다.
	if (
			ev.from_enemy >= 0
			and not bm._hero_status.get(ev.hero_id, {}).get("marked_by", []).is_empty()
	):
		ev.ctx.in_pct += PCT_MARK / 100.0


static func intent_info(_bm: Object, _me: int, ev: Dictionary) -> Dictionary:
	if ev.intent.action_type != IntentRes.ActionType.MARK_TARGET:
		return {}
	return {"icon": "intent:mark", "number": -1, "label_key": "battle.intent.mark_target",
		"tip_key": "mech.shared_mark.intent_tip", "tip_args": [PCT_MARK]}


# 표식을 찍는 적에게만 설명이 있다.
static func describe(enemy: Resource, _params: Dictionary) -> Dictionary:
	var patterns: Array = [enemy.intent_pattern] + enemy.phase_patterns
	for pattern: Array in patterns:
		for intent: Resource in pattern:
			if intent != null and intent.action_type == IntentRes.ActionType.MARK_TARGET:
				return {
					"name_key": "mech.shared_mark.name",
					"desc_key": "mech.shared_mark.desc",
					"desc_args": [PCT_MARK],
				}
	return {}
