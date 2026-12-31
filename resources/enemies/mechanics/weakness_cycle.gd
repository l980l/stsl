extends RefCounted
# 자기 차례마다 약점(속성 묶음)이 순서대로 돈다. 약점이 아닌 속성의 피해는 pct_off % 만 들어간다. 독 틱은 이 훅을 지나지 않아 그대로 들어간다.
# order: 도는 순서, pct_off: 틀린 속성이 들어가는 %, stack_stance: true 면 방어 태세의 절반과 곱해진다.
const ID := "weakness_cycle"
const FAMILIES := {
	"slash": ["slash", "holy_slash"],
	"shot": ["explosive", "bullet", "projectile", "holy_bolt", "holy_arrow"],
	"blunt": ["blunt", "holy_blunt", "holy_strike"],
	"hex": ["poison", "curse", "holy_fire", "fire"],
}


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID)["i"] = 0


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var order: Array = bm.mech_params(me, ID)["order"]
	var state: Dictionary = bm.mech_state(me, ID)
	state["i"] = (state["i"] + 1) % order.size()
	bm.mech_notify("enemy_%d" % me)
	bm.mech_toast.emit(
			me, "mech.weakness_cycle.toast", [_family_name(order[state["i"]])], "intent:mark"
	)


static func enemy_incoming(bm: Object, me: int, ev: Dictionary) -> void:
	var params: Dictionary = bm.mech_params(me, ID)
	if (
			ev.damage_type == ""
			or ev.damage_type in FAMILIES[params["order"][bm.mech_state(me, ID)["i"]]]
	):
		return
	var rate: float = params["pct_off"] / 100.0
	if not params["stack_stance"] and bm._is_enemy_in_defense_mode(me):
		rate = minf(1.0, rate / 0.5)  # 뒤이어 붙는 방어 태세 ×0.5 를 미리 되돌린다
	ev.ctx.mitigation.append(rate)


static func readouts(bm: Object, me: int) -> Array:
	var params: Dictionary = bm.mech_params(me, ID)
	var order: Array = params["order"]
	var i: int = bm.mech_state(me, ID)["i"]
	var now := _family_name(order[i])
	var next := _family_name(order[(i + 1) % order.size()])
	var elements: Array = FAMILIES[order[i]].map(
			func(e: String) -> String: return str(
					TranslationServer.translate("battle.element." + e)
			)
	)
	return [{"icon": "intent:mark", "text": "%s → %s" % [
		now,
		next,
	], "tip_key": "mech.weakness_cycle.tip",
		"tip_args": [now, "·".join(elements), params["pct_off"], next],
		"color": Color(1.0, 0.85, 0.3)}]


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {"name_key": "mech.weakness_cycle.name", "desc_key": "mech.weakness_cycle.desc",
		"desc_args": [" → ".join(params["order"].map(_family_name)), params["pct_off"]]}


static func _family_name(family: String) -> String:
	return str(TranslationServer.translate("mech.weakness_cycle.family." + family))
