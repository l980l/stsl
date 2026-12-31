extends RefCounted
# C10 도교 음양 — 자기 차례가 끝날 때마다 음과 양이 바뀐다. 양은 더 세게 때리고 음은 덜 맞는다(독 제외).
# 차례 끝에 바꾸므로 영웅 차례에 보이는 태세가 곧 다음 공격의 태세다. 태세(turn_modes)가 따로 있는 보스는 끈다.
const EnemyRes := preload("res://resources/enemy_resource.gd")
const ID := "sig_daoist"
# pct_yang_out = 양일 때 주는 피해 증가, pct_yin_in = 음일 때 받는 피해 감소.
const DEFAULTS := {
	EnemyRes.Grade.NORMAL: {"pct_yang_out": 50, "pct_yin_in": 50},
	EnemyRes.Grade.ELITE: {"pct_yang_out": 25, "pct_yin_in": 50},
	EnemyRes.Grade.BOSS: {"pct_yang_out": 50, "pct_yin_in": 50},
}


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID).merge(
			{"yang": me % 2 == 1, "off": not bm._enemies[me].turn_modes.is_empty()}, true
	)


static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if state["yang"] and not state["off"]:
		ev["ctx"].out_pct += _p(bm, me, "pct_yang_out") / 100.0


static func enemy_incoming(bm: Object, me: int, ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if not state["yang"] and not state["off"]:
		ev["ctx"].mitigation.append(1.0 - _p(bm, me, "pct_yin_in") / 100.0)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var state: Dictionary = bm.mech_state(me, ID)
	if state["off"]:
		return
	state["yang"] = not state["yang"]
	bm.signature_fired.emit(me, "yin_yang", "")
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var state: Dictionary = bm.mech_state(me, ID)
	if state["off"]:
		return []
	if state["yang"]:
		var out := _p(bm, me, "pct_yang_out")
		return [{
			"icon": "signature:yin_yang",
			"text": "+%d%%" % out,
			"tip_key": "mech.sig_daoist.tip_yang",
			"tip_args": [out],
			"color": Color(1.0, 0.75, 0.3),
		}]
	var less := _p(bm, me, "pct_yin_in")
	return [{
		"icon": "signature:yin_yang",
		"text": "-%d%%" % less,
		"tip_key": "mech.sig_daoist.tip_yin",
		"tip_args": [less],
		"color": Color(0.6, 0.8, 1.0),
	}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	if not enemy.turn_modes.is_empty():
		return {}
	return {"name_key": "mech.sig_daoist.name", "desc_key": "mech.sig_daoist.desc",
		"desc_args": [_value(enemy, params, "pct_yang_out"), _value(enemy, params, "pct_yin_in")]}


static func _p(bm: Object, me: int, key: String) -> int:
	return _value(bm._enemies[me], bm.mech_params(me, ID), key)


# 명시 매개변수가 먼저, 없으면 등급별 기본값.
static func _value(enemy: Resource, params: Dictionary, key: String) -> int:
	return int(params.get(key, DEFAULTS[enemy.grade][key]))
