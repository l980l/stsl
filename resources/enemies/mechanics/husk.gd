extends RefCounted
# C5 시해선의 허물: 처음 쓰러지면 체력 1 의 허물로 남고(같은 적의 상태), 다음 자기 차례에 되살아나 그 차례는 쉰다.
# 그 전에 피해를 1 이라도 받으면 완전히 쓰러진다. 되살아남은 한 번뿐이다(늘리면 전투가 끝나지 않을 수 있다).
const ID := "husk"
const ALERT := Color(1, 0.75, 0.3)
enum { FRESH, HUSK, REVIVED }
# 허물이 되면 벗겨지는 상태. 힘은 남는다.
const SHED := ["poison_dmg", "poison_dur", "weak", "vulnerable", "stun", "charm", "enthrall"]


static func _state(bm: Object, me: int) -> Dictionary:
	var s: Dictionary = bm.mech_state(me, ID)
	s.merge({"phase": FRESH, "skip": false})
	return s


static func _revive_hp(bm: Object, me: int) -> int:
	return maxi(1, ceili(bm.get_enemy(me).max_hp * bm.mech_params(me, ID).pct_revive / 100.0))


static func enemy_lethal(bm: Object, me: int, _ev: Dictionary) -> bool:
	var s := _state(bm, me)
	if s.phase != FRESH:
		return false
	s.phase = HUSK
	bm._enemy_hp[me] = 1
	bm._enemy_block[me] = 0
	for key: String in SHED:
		bm._enemy_status[me].erase(key)
	bm.mech_toast.emit(me, "mech.husk.toast_shed", [], "status:death_rattle")
	bm.mech_notify("enemy_%d" % me)
	return true


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var s := _state(bm, me)
	if s.phase != HUSK:
		return
	s.phase = REVIVED
	s.skip = true
	bm._enemy_hp[me] = _revive_hp(bm, me)
	bm._enemy_intent_index[me] = 0
	bm.mech_toast.emit(me, "mech.husk.toast_revive", [], "intent:heal")
	bm.mech_notify("enemy_%d" % me)


# 되살아난 차례와, 차례 시작의 독으로 방금 허물이 된 차례에는 행동하지 않는다.
static func before_intent(bm: Object, me: int, _ev: Dictionary) -> bool:
	var s := _state(bm, me)
	return s.skip or s.phase == HUSK


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var s := _state(bm, me)
	if s.skip:
		s.skip = false
		bm._enemy_intent_index[me] = 0  # 쉰 차례에 넘어간 순번을 되돌린다
		bm.mech_notify("enemy_%d" % me)


# 허물의 의도 숫자는 0 이다.
static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.preview and _state(bm, me).phase == HUSK:
		ev.ctx.mitigation.append(0.0)


static func readouts(bm: Object, me: int) -> Array:
	match _state(bm, me).phase:
		FRESH:
			return [{
				"icon": "status:death_rattle",
				"text": "1",
				"tip_key": "mech.husk.tip",
				"tip_args": [bm.mech_params(me, ID).pct_revive],
			}]
		HUSK:
			return [{
				"icon": "status:death_rattle",
				"text": "",
				"tip_key": "mech.husk.tip_husk",
				"tip_args": [_revive_hp(bm, me)],
				"gray": 0.7,
				"color": ALERT,
			}]
	return []


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me or _state(bm, me).phase != HUSK:
		return {}
	var hp := _revive_hp(bm, me)
	return {
		"icon": "intent:heal",
		"number": hp,
		"label_key": "mech.husk.intent",
		"tip_key": "mech.husk.intent_tip",
		"tip_args": [hp],
	}


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.husk.name",
		"desc_key": "mech.husk.desc",
		"desc_args": [params.pct_revive],
	}
