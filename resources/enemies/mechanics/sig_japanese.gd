extends RefCounted
# C11 일본 결계 — 결계 한 겹이 공격 한 번의 피해를 0 으로 만들고 벗겨진다. 독은 막지 못한다.
const EnemyRes := preload("res://resources/enemy_resource.gd")
const ID := "sig_japanese"
# n_regen = 벗겨진 뒤 다시 생기기까지 이 적의 차례가 끝나는 횟수(최소 1).
# 1 이면 한 라운드에 공격을 한 번만 하는 파티는 피해를 전혀 못 줄 수 있다.
const DEFAULTS := {
	EnemyRes.Grade.NORMAL: {"n_regen": 2},
	EnemyRes.Grade.ELITE: {"n_regen": 2},
	EnemyRes.Grade.BOSS: {"n_regen": 2},
}


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID).merge({"ward": 1, "cd": 0}, true)


static func enemy_incoming(bm: Object, me: int, ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if state["ward"] != 1 or ev["ctx"].base <= 0:
		return
	state["ward"] = 0
	state["cd"] = _p(bm, me, "n_regen")
	ev["cancel"] = true
	bm.signature_fired.emit(me, "kekkai", "")
	bm.mech_notify("enemy_%d" % me)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if state["ward"] == 1:
		return
	state["cd"] -= 1
	if state["cd"] <= 0:
		state["ward"] = 1
		state["cd"] = 0
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var state: Dictionary = bm.mech_state(me, ID)
	if state["ward"] == 1:
		return [{"icon": "signature:kekkai", "text": "1", "tip_key": "mech.sig_japanese.tip_up",
			"tip_args": [_p(bm, me, "n_regen")], "color": Color(1.0, 0.55, 0.78)}]
	return [{"icon": "signature:kekkai", "text": "0", "tip_key": "mech.sig_japanese.tip_down",
		"tip_args": [state["cd"]], "color": Color(0.6, 0.6, 0.6)}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.sig_japanese.name",
		"desc_key": "mech.sig_japanese.desc",
		"desc_args": [_value(enemy, params, "n_regen")],
	}


static func _p(bm: Object, me: int, key: String) -> int:
	return _value(bm._enemies[me], bm.mech_params(me, ID), key)


# 명시 매개변수가 먼저, 없으면 등급별 기본값.
static func _value(enemy: Resource, params: Dictionary, key: String) -> int:
	return maxi(1, int(params.get(key, DEFAULTS[enemy.grade][key])))
