extends RefCounted
# C6 금강역사 한 쌍: 공격 ↔ 방어 두 박자를 돈다(의도 순번 0 = 공격, 1 = 방어). 짝이 있으면 서로 엇박이고,
# 짝이 쓰러지면 남은 쪽이 쓰러진 쪽의 힘 + amt_inherit 를 물려받는다. 혼자여도 같은 두 박자로 돈다.
const ID := "paired"
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")


# n = 지나간 자기 차례 수(기절한 차례도 센다), off = 엇박.
static func _state(bm: Object, me: int) -> Dictionary:
	var s: Dictionary = bm.mech_state(me, ID)
	s.merge({"partner": -1, "off": 0, "n": 0, "inherited": false})
	return s


static func _beat(s: Dictionary) -> int:
	return (s.n + s.off) % 2


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	var s := _state(bm, me)
	if s.partner >= 0:
		return  # 앞 번호가 이미 짝으로 골랐다
	for i in range(bm.get_enemy_count()):
		if (
				i == me
				or not bm.is_enemy_alive(i)
				or not bm.mech_has(i, ID)
				or bm.get_enemy(i).enemy_name != bm.get_enemy(me).enemy_name
		):
			continue
		var other := _state(bm, i)
		if other.partner >= 0 or other.inherited:
			continue
		s.partner = i
		other.partner = me
		# 번호가 작은 쪽의 박자는 그대로 두고 큰 쪽이 그 반대로 간다.
		var late: Dictionary = other if i > me else s
		late.off = 1 - _beat(s if i > me else other)
		bm._enemy_intent_index[maxi(i, me)] = _beat(late)
		return


static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var beat := _beat(_state(bm, me))
	bm._enemy_intent_index[me] = beat
	if beat == 0 and bm._enemy_block[me] > 0:  # 적의 방어는 저절로 풀리지 않는다
		bm._enemy_block[me] = 0
		bm.mech_notify("enemy_%d" % me)


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	var s := _state(bm, me)
	s.n += 1
	bm._enemy_intent_index[me] = _beat(s)
	bm.mech_notify("")  # 짝의 칩에 이쪽의 힘이 적혀 있다


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	var s := _state(bm, me)
	if ev.dead == me or ev.dead != s.partner or s.inherited:
		return
	var gain := _inheritance(bm, me, ev.dead)
	s.inherited = true
	s.partner = -1
	bm._apply_status_to_enemy(me, "strength", gain)
	bm.passive_buff_applied.emit(me, "strength", gain)
	bm.mech_toast.emit(me, "mech.paired.toast", [], "status:strength")
	bm.mech_notify("enemy_%d" % me)


static func _inheritance(bm: Object, me: int, partner: int) -> int:
	return int(
			bm._enemy_status[partner].get("strength", 0)
	) + int(bm.mech_params(me, ID).amt_inherit)


static func readouts(bm: Object, me: int) -> Array:
	var s := _state(bm, me)
	if s.inherited:
		return [{"icon": "status:strength", "text": "", "tip_key": "mech.paired.tip_done"}]
	if s.partner < 0 or not bm.is_enemy_alive(s.partner):
		return []
	return [{
		"icon": "status:strength",
		"text": "+%d" % _inheritance(bm, me, s.partner),
		"tip_key": "mech.paired.tip",
		"tip_args": [bm.mech_params(me, ID).amt_inherit],
	}]


static func describe(enemy: Resource, params: Dictionary) -> Dictionary:
	var gain: int = (
			params.amt_inherit
			if SmallNumbers.is_converted(enemy)
			else SmallNumbers.CombatScale.amount(params.amt_inherit)
	)
	return {"name_key": "mech.paired.name", "desc_key": "mech.paired.desc", "desc_args": [gain]}
