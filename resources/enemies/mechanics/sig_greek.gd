extends RefCounted
# C12 그리스 휴브리스 — 한 번에 큰 피해를 받으면 그 자리에서 힘이 오른다. 독과 주인 없는 피해에는 반응하지 않는다.
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const EnemyRes := preload("res://resources/enemy_resource.gd")
const ID := "sig_greek"
# amt_threshold = 한 번에 받은 피해 문턱, amt_strength = 발동마다 얻는 힘, n_max = 전투마다 적 하나의 발동 상한.
const DEFAULTS := {
	EnemyRes.Grade.NORMAL: {"amt_threshold": 150, "amt_strength": 10, "n_max": 5},
	EnemyRes.Grade.ELITE: {"amt_threshold": 150, "amt_strength": 30, "n_max": 5},
	EnemyRes.Grade.BOSS: {"amt_threshold": 150, "amt_strength": 10, "n_max": 5},
}


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID)["n"] = 0


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev["target"] != me or ev["is_poison"] or ev["source_hero"] == "" or ev["hp_left"] <= 0:
		return
	var state: Dictionary = bm.mech_state(me, ID)
	if ev["amount"] < _p(bm, me, "amt_threshold") or state["n"] >= _p(bm, me, "n_max"):
		return
	state["n"] += 1
	var gain := _p(bm, me, "amt_strength")
	bm._apply_status_to_enemy(me, "strength", gain)
	bm.passive_buff_applied.emit(me, "strength", gain)
	bm.signature_fired.emit(me, "hubris", "")
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var n: int = bm.mech_state(me, ID)["n"]
	var most := _p(bm, me, "n_max")
	return [{"icon": "signature:hubris", "text": "%d/%d" % [
		n,
		most,
	], "tip_key": "mech.sig_greek.tip",
		"tip_args": [_p(bm, me, "amt_threshold"), _p(bm, me, "amt_strength"), n, most],
		"color": Color(1.0, 0.45, 0.2)}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	return {"name_key": "mech.sig_greek.name", "desc_key": "mech.sig_greek.desc",
		"desc_args": [
			_value(enemy, params, "amt_threshold"),
			_value(enemy, params, "amt_strength"),
			_value(enemy, params, "n_max"),
		]}


static func _p(bm: Object, me: int, key: String) -> int:
	return _value(bm._enemies[me], bm.mech_params(me, ID), key)


# 명시 매개변수가 먼저, 없으면 등급별 기본값. 아직 전투 수치로 바뀌지 않은 amt_ 값만 바꾼다.
static func _value(enemy: Resource, params: Dictionary, key: String) -> int:
	var value: int = int(params.get(key, DEFAULTS[enemy.grade][key]))
	var converted: bool = params.has(key) and SmallNumbers.is_converted(enemy)
	return (
			value
			if converted or not key.begins_with("amt_")
			else SmallNumbers.CombatScale.amount(value)
	)
