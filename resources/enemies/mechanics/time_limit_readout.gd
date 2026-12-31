extends RefCounted
# 폭주까지 남은 영웅 차례 수. 폭주 자체(힘 증가)는 전투 관리자가 한다. 남은 수는 바퀴가 아니라 영웅 차례 그대로다.
const ID := "time_limit_readout"
const N_WARN := 5


static func hero_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_notify("enemy_%d" % me)


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if _left(bm, me) > 0 or state.get("told", false):
		return
	state["told"] = true
	bm.mech_toast.emit(me, "mech.time_limit_readout.toast", [], "status:strength")


static func readouts(bm: Object, me: int) -> Array:
	var left := _left(bm, me)
	if left <= 0:
		return [{
			"icon": "status:strength",
			"text": "!",
			"tip_key": "mech.time_limit_readout.tip_enraged",
			"tip_args": [],
			"color": Color(1.0, 0.3, 0.3),
		}]
	var chip := {
		"icon": "intent:warning",
		"text": str(left),
		"tip_key": "mech.time_limit_readout.tip",
		"tip_args": [left],
	}
	if left <= N_WARN:
		chip["color"] = Color(1.0, 0.6, 0.2)
	return [chip]


static func describe(enemy: Resource, _params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.time_limit_readout.name",
		"desc_key": "mech.time_limit_readout.desc",
		"desc_args": [enemy.time_limit_turns],
	}


static func _left(bm: Object, me: int) -> int:
	return maxi(0, bm.get_enemy(me).time_limit_turns - bm.turn_count)
