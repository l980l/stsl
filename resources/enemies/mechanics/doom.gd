# C15 노른의 운명 선고 — 체력이 가장 많은 영웅에게 선고하고, 노른 차례 몇 번 뒤 큰 피해. 그 전에 노른에게 문턱만큼 피해를 주면 풀린다.
extends RefCounted

const ID := "doom"
const IntentRes = preload("res://resources/intent_resource.gd")
const RED := Color(1.0, 0.4, 0.4)


static func special(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if _is_live(bm, s):
		return  # 한 번에 한 명
	var candidates: Array = []
	for hero in bm.team_mgr.get_living_heroes():
		if bm._hero_status.get(hero.hero_id, {}).get("exiled", 0) <= 0:
			candidates.append(hero.hero_id)
	if candidates.is_empty():
		return
	s.merge(
			{
				"active": true,
				"target": bm._pick_highest_hp(candidates),
				"left": _turns(bm, me),
				"dmg": _doom_damage(bm, me),
				"need": _need(bm, me),
				"done": 0,
			},
			true
	)
	bm.mech_toast.emit(me, "mech.doom.toast_set", [], "status:death_rattle")
	bm.mech_notify("")


# 기절·매혹된 차례에도 줄어든다 — 운명은 미룰 수 없다.
static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	_drop_if_target_dead(bm, s)
	if not s.get("active", false):
		return
	s["left"] -= 1
	if s["left"] > 0:
		bm.mech_notify("")
		return
	# 표시를 먼저 지운다. 이 피해로 전투가 끝나거나 반사로 노른이 죽을 수 있어서 뒤에는 아무것도 하지 않는다.
	s["active"] = false
	bm.mech_toast.emit(me, "mech.doom.toast_hit", [], "status:death_rattle")
	bm.mech_notify("")
	bm._deal_damage_to_hero(s["target"], s["dmg"], "curse", false, me)


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if ev.target != me or ev.hp_left <= 0 or not _is_live(bm, s):
		return
	s["done"] += ev.amount
	if s["done"] >= s["need"]:
		s["active"] = false
		bm.mech_toast.emit(me, "mech.doom.toast_broken", [], "status:death_rattle")
	bm.mech_notify("")


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if ev.dead == me and s.get("active", false):
		s["active"] = false
		bm.mech_notify("")


# 대상이 쓰러지면 선고도 사라진다. 되살아나도 돌아오지 않게 되살리는 카드보다 먼저 지운다.
static func hero_damaged(bm: Object, me: int, _ev: Dictionary) -> void:
	_drop_if_target_dead(bm, bm.mech_state(me, ID))


static func hero_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	_drop_if_target_dead(bm, bm.mech_state(me, ID))


static func _drop_if_target_dead(bm: Object, s: Dictionary) -> void:
	if s.get("active", false) and not bm.team_mgr.is_alive(s["target"]):
		s["active"] = false
		bm.mech_notify("")


static func _is_live(bm: Object, s: Dictionary) -> bool:
	return s.get("active", false) and bm.team_mgr.is_alive(s["target"])


static func _turns(bm: Object, me: int) -> int:
	return int(bm.mech_params(me, ID).get("n_turns", 3))


static func _need(bm: Object, me: int) -> int:
	return maxi(
			1,
			ceili(
					bm.get_enemy(me).max_hp
							* int(bm.mech_params(me, ID).get("pct_break", 35))
							/ 100.0
			)
	)


# 공격 의도의 값에서 가져와 막·인원 배율을 그대로 따른다. 힘·약화로는 바뀌지 않는다.
static func _doom_damage(bm: Object, me: int) -> int:
	for intent: Resource in bm.get_enemy(me).intent_pattern:
		if intent.action_type == IntentRes.ActionType.ATTACK:
			return maxi(
					1,
					floori(intent.value * int(bm.mech_params(me, ID).get("pct_doom", 100)) / 100.0)
			)
	return 1


static func readouts(bm: Object, me: int) -> Array:
	var s: Dictionary = bm.mech_state(me, ID)
	if not _is_live(bm, s):
		return []
	return [{
		"icon": "status:death_rattle",
		"text": "%d/%d" % [s["done"], s["need"]],
		"tip_key": "mech.doom.tip",
		"tip_args": [s["need"] - s["done"], s["left"], s["dmg"]],
	}]


static func hero_readouts(bm: Object, me: int, hero_id: String) -> Array:
	var s: Dictionary = bm.mech_state(me, ID)
	if not _is_live(bm, s) or s["target"] != hero_id:
		return []
	return [{
		"icon": "status:death_rattle",
		"text": str(s["left"]),
		"tip_key": "mech.doom.hero_tip",
		"tip_args": [s["left"], s["dmg"], s["need"] - s["done"]],
		"color": RED,
	}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if (
			ev.index != me
			or ev.intent.action_type != IntentRes.ActionType.SPECIAL
			or ev.intent.status_type != "mech:" + ID
	):
		return {}
	var dmg: int = _doom_damage(bm, me)
	return {
		"icon": "status:death_rattle",
		"number": dmg,
		"label_key": "mech.doom.intent",
		"tip_key": "mech.doom.intent_tip",
		"tip_args": [_turns(bm, me), dmg, _need(bm, me)],
	}


static func describe(_enemy: Resource, p: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.doom.name",
		"desc_key": "mech.doom.desc",
		"desc_args": [int(p.get("n_turns", 3)), int(p.get("pct_break", 35))],
	}
