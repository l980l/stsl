extends RefCounted
# 태세 표시. turn_modes 의 0번은 방어(받는 피해 절반), 나머지는 공격(주는 피해 1.5배)이다. 규칙은 전투 관리자에 있고 여기서는 보여 주기만 한다.
const ID := "stance_readout"
const IntentRes = preload("res://resources/intent_resource.gd")
const PCT := 50


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID)["seen"] = _current(bm, me)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	var mode := _current(bm, me)
	if int(state.get("seen", 0)) == mode:
		return
	state["seen"] = mode
	bm.mech_notify("enemy_%d" % me)
	bm.mech_toast.emit(
			me,
			"mech.stance_readout.toast",
			[_mode_name(bm.get_enemy(me), mode)],
			"intent:block" if mode == 0 else "intent:attack"
	)


static func readouts(bm: Object, me: int) -> Array:
	var mode := _current(bm, me)
	var args := [_mode_name(bm.get_enemy(me), mode), PCT]
	if mode == 0:
		return [{
			"icon": "intent:block",
			"text": "-%d%%" % PCT,
			"tip_key": "mech.stance_readout.tip_def",
			"tip_args": args,
		}]
	return [{
		"icon": "intent:attack",
		"text": "+%d%%" % PCT,
		"tip_key": "mech.stance_readout.tip_off",
		"tip_args": args,
		"color": Color(1.0, 0.5, 0.4),
	}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if me != ev.index or ev.intent.action_type != IntentRes.ActionType.FORM_SWITCH:
		return {}
	var enemy: Resource = bm.get_enemy(me)
	var next: int = (_current(bm, me) + 1) % enemy.turn_modes.size()
	return {"icon": "intent:form_switch", "number": -1, "label_key": "mech.stance_readout.intent",
		"tip_key": "mech.stance_readout.intent_tip_def"
				if next == 0
				else "mech.stance_readout.intent_tip_off",
		"tip_args": [_mode_name(enemy, next), PCT]}


static func describe(enemy: Resource, _params: Dictionary) -> Dictionary:
	var offense: Array = range(1, enemy.turn_modes.size()).map(
			func(mode: int) -> String: return _mode_name(enemy, mode)
	)
	return {"name_key": "mech.stance_readout.name", "desc_key": "mech.stance_readout.desc",
		"desc_args": [_mode_name(enemy, 0), PCT, "·".join(offense), PCT]}


static func _current(bm: Object, me: int) -> int:
	return int(bm._enemy_status[me].get("current_mode_index", 0))


static func _mode_name(enemy: Resource, mode: int) -> String:
	return str(
			TranslationServer.translate("mech.stance_readout.mode." + str(enemy.turn_modes[mode]))
	)
