# C9 펜리르 새끼의 사슬 — 묶인 동안 공격하지 못한다. 차례 수나 피해 문턱을 채우면 풀려나 곧바로 물고, 처음 몇 번은 두 배로 문다.
extends RefCounted

const ID := "chained"
const IntentRes = preload("res://resources/intent_resource.gd")
const RED := Color(1.0, 0.4, 0.4)


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	var p: Dictionary = bm.mech_params(me, ID)
	bm.mech_state(me, ID).merge({
		"chained": true, "left": int(p.get("n_turns", 3)), "dmg": 0, "rage": 0, "acting": false,
		"need": maxi(1, ceili(bm.get_enemy(me).max_hp * int(p.get("pct_break", 25)) / 100.0)),
	}, true)


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID)["acting"] = true


# 안전장치: 묶인 채 공격 순번에 닿아도 공격하지 않는다.
static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	return (
			bm.mech_state(me, ID).get("chained", false)
			and ev.intent.action_type == IntentRes.ActionType.ATTACK
	)


static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if s.get("chained", false):
		ev.ctx.mitigation.append(0.0)
	elif s.get("rage", 0) > 0:
		ev.ctx.out_pct += int(bm.mech_params(me, ID).get("pct_rage", 100)) / 100.0
		if not ev.preview:
			s["rage"] -= 1
			bm.mech_notify("enemy_%d" % me)


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if ev.target != me or ev.hp_left <= 0 or not s.get("chained", false):
		return
	s["dmg"] += ev.amount
	# 자기 차례 도중(독)에 문턱을 넘으면 그 차례의 예고된 행동을 마친 뒤 풀린다 — 예고 없는 두 배 공격을 막는다.
	if s["dmg"] >= s["need"] and not s["acting"]:
		_release(bm, me, s)
	else:
		bm.mech_notify("enemy_%d" % me)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	s["acting"] = false
	if not s.get("chained", false):
		return
	s["left"] -= 1
	if s["left"] <= 0 or s["dmg"] >= s["need"]:
		_release(bm, me, s)
	else:
		bm.mech_notify("enemy_%d" % me)


static func _release(bm: Object, me: int, s: Dictionary) -> void:
	s["chained"] = false
	s["rage"] = int(bm.mech_params(me, ID).get("n_rage", 2))
	var pattern: Array = bm._get_active_pattern(me)
	for i in range(pattern.size()):
		if pattern[i].action_type == IntentRes.ActionType.ATTACK:
			bm._enemy_intent_index[me] = i
			break
	bm.mech_toast.emit(me, "mech.chained.toast", [], "ui:lock_icon")
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var s: Dictionary = bm.mech_state(me, ID)
	if s.get("chained", false):
		var args := [
			maxi(0, s["need"] - s["dmg"]),
			s["left"],
			int(bm.mech_params(me, ID).get("n_rage", 2)),
		]
		return [
			{
				"icon": "ui:lock_icon",
				"text": "%d/%d" % [s["dmg"], s["need"]],
				"tip_key": "mech.chained.tip",
				"tip_args": args,
			},
			{
				"icon": "ui:clock",
				"text": str(s["left"]),
				"tip_key": "mech.chained.tip",
				"tip_args": args,
			},
		]
	if s.get("rage", 0) > 0:
		return [{
			"icon": "status:strength",
			"text": "x2",
			"tip_key": "mech.chained.rage_tip",
			"tip_args": [s["rage"]],
			"color": RED,
		}]
	return []


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if (
			ev.index != me
			or ev.intent.action_type != IntentRes.ActionType.ATTACK
			or not bm.mech_state(me, ID).get("chained", false)
	):
		return {}
	return {
		"icon": "ui:lock_icon",
		"number": -1,
		"label_key": "mech.chained.intent",
		"tip_key": "mech.chained.intent_tip",
	}


static func describe(_enemy: Resource, p: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.chained.name",
		"desc_key": "mech.chained.desc",
		"desc_args": [
			int(p.get("n_turns", 3)),
			int(p.get("pct_break", 25)),
			int(p.get("n_rage", 2)),
		],
	}
