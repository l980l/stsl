extends RefCounted
# 약점 부여 → 속성 변경 → 그 속성으로 강타. 약점이 걸린 영웅은 그 속성의 적 공격을 50% 더 받는다.
# 전역(me = -1)이 피해·지속 시간·영웅 칩을 맡고, 명시로 붙은 보스(me >= 0)가 바뀐 속성을 되돌리는 일과 보스 칩을 맡는다.
# 행동: "mech:hero_weakness:inflict:<속성>" (value = 턴), "mech:hero_weakness:shift:<속성>" (value = 바뀐 채
# 치는 공격 차례 수)
const ID := "hero_weakness"
const IntentRes = preload("res://resources/intent_resource.gd")
const PCT_BONUS := 50


static func special(bm: Object, me: int, ev: Dictionary) -> void:
	var verb: String = ev.arg.get_slice(":", 0)
	var element: String = ev.arg.get_slice(":", 1)
	if verb == "inflict":
		for hero: Resource in bm.team_mgr.get_living_heroes():
			var weak: Dictionary = bm.mech_hero_state(hero.hero_id, ID)
			weak[element] = maxi(int(weak.get(element, 0)), ev.intent.value)
			bm.mech_notify(hero.hero_id)
		bm.mech_toast.emit(
				me, "mech.hero_weakness.toast_inflict", [_element_name(element)], "intent:debuff"
		)
	elif verb == "shift":
		bm._enemy_status[me]["current_affinity"] = element
		bm.mech_state(me, ID)["n_left"] = maxi(1, ev.intent.value)
		bm.mech_notify("enemy_%d" % me)
		bm.mech_toast.emit(
				me, "mech.hero_weakness.toast_shift", [_element_name(element)], "intent:special"
		)


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	var state: Dictionary = bm.mech_state(me, ID)
	if ev.intent.action_type == IntentRes.ActionType.ATTACK and int(state.get("n_left", 0)) > 0:
		state["used"] = true
	return false


# 한 차례에 여러 번 쳐도(충전 뒤 행동·두 번 행동) 한 번으로 센다.
static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if not state.get("used", false):
		return
	state["used"] = false
	state["n_left"] -= 1
	if state["n_left"] <= 0:
		bm._enemy_status[me].erase("current_affinity")
	bm.mech_notify("enemy_%d" % me)


# from_enemy < 0 은 인과응보처럼 적의 공격이 아닌 피해다.
static func hero_incoming(bm: Object, me: int, ev: Dictionary) -> void:
	if me >= 0 or ev.from_enemy < 0:
		return
	if int(bm.mech_hero_state(ev.hero_id, ID).get(ev.damage_type, 0)) > 0:
		ev.ctx.in_pct += PCT_BONUS / 100.0


static func hero_turn_end(bm: Object, me: int, ev: Dictionary) -> void:
	if me >= 0:
		return
	var weak: Dictionary = bm.mech_hero_state(ev.hero_id, ID)
	if weak.is_empty():
		return
	for element: String in weak.keys():
		weak[element] -= 1
		if weak[element] <= 0:
			weak.erase(element)
	bm.mech_notify(ev.hero_id)


static func hero_readouts(bm: Object, me: int, hero_id: String) -> Array:
	if me >= 0 or not bm.team_mgr.is_alive(hero_id):
		return []
	var out: Array = []
	var weak: Dictionary = bm.mech_hero_state(hero_id, ID)
	for element: String in weak:
		var label := _element_name(element)
		out.append({"icon": "intent:debuff", "text": "%s %d" % [
			label,
			weak[element],
		], "tip_key": "mech.hero_weakness.tip",
			"tip_args": [label, PCT_BONUS, weak[element]], "color": Color(1.0, 0.6, 0.3)})
	return out


static func readouts(bm: Object, me: int) -> Array:
	var element: String = bm._enemy_status[me].get("current_affinity", "")
	if element == "":
		return []
	var label := _element_name(element)
	return [{"icon": "intent:special", "text": label, "tip_key": "mech.hero_weakness.affinity_tip",
		"tip_args": [int(bm.mech_state(me, ID).get("n_left", 0)), label]}]


static func intent_info(_bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if me != ev.index:
		return {}
	var status: String = ev.intent.status_type
	var label := _element_name(status.get_slice(":", 3))
	if status.begins_with("mech:hero_weakness:inflict:"):
		return {
			"icon": "intent:debuff",
			"number": ev.intent.value,
			"label_key": "mech.hero_weakness.intent_inflict",
			"tip_key": "mech.hero_weakness.intent_inflict_tip",
			"tip_args": [label, ev.intent.value, PCT_BONUS],
		}
	if status.begins_with("mech:hero_weakness:shift:"):
		return {
			"icon": "intent:special",
			"number": -1,
			"label_key": "mech.hero_weakness.intent_shift",
			"tip_key": "mech.hero_weakness.intent_shift_tip",
			"tip_args": [label, label, PCT_BONUS],
		}
	return {}


static func describe(enemy: Resource, _params: Dictionary) -> Dictionary:
	for pattern: Array in enemy.phase_patterns + [enemy.intent_pattern]:
		for intent: Resource in pattern:
			if intent.status_type.begins_with("mech:hero_weakness:inflict:"):
				return {
					"name_key": "mech.hero_weakness.name",
					"desc_key": "mech.hero_weakness.desc",
					"desc_args": [
						_element_name(intent.status_type.get_slice(":", 3)),
						intent.value,
						PCT_BONUS,
					],
				}
	return {}


static func _element_name(element: String) -> String:
	return str(TranslationServer.translate("battle.element." + element))
