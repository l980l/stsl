extends RefCounted
# 트롤 전사의 버팀돌: 골렘이 살아 있으면 충전하는 동안 자기 차례가 끝날 때마다 방어를 얻는다.
# 골렘이 쓰러지면 한 번 기절하고, 충전 중이었으면 충전도 풀린다(패턴은 처음부터).
# 본체의 상태: escorts = 함께 시작한 호위 번호, done = 이미 무너졌나.
const ID := "escort_brace"
const Packs := preload("res://resources/enemies/escort_packs.gd")
const ChargeBreak := preload("res://resources/enemies/mechanics/charge_break.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role == "main":
		bm.mech_state(me, ID).merge({"escorts": Packs.living(bm, me, p.escort_name), "done": false})


static func _standing(bm: Object, me: int) -> bool:
	return bm.mech_state(me, ID).get("escorts", []).any(
			func(i: int) -> bool: return bm.is_enemy_alive(i)
	)


# 인원 보정을 받은 본체는 방어도 같은 비율로 준다.
static func _block(bm: Object, me: int) -> int:
	return maxi(
			1,
			roundi(
					bm.mech_params(me, ID).amt_brace
							* float(bm.get_enemy(me).get_meta("party_scale", 1.0))
			)
	)


static func enemy_turn_end(bm: Object, me: int, ev: Dictionary) -> void:
	if (
			bm.mech_params(me, ID).role == "main"
			and ev.acted
			and _standing(bm, me)
			and ChargeBreak.is_charging(bm, me)
	):
		bm._enemy_block[me] += _block(bm, me)
		bm.mech_notify("enemy_%d" % me)


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role != "main":
		return
	if ev.dead == me:
		bm.mech_notify("")  # 남은 호위의 칩을 지운다
		return
	var s: Dictionary = bm.mech_state(me, ID)
	if s.get("done", false) or not ev.dead in s.get("escorts", []):
		return
	s.done = true
	# 이미 기절해 있으면 기절을 더하지 않고 충전만 푼다.
	var stun: int = 0 if int(bm._enemy_status[me].get("stun", 0)) > 0 else int(p.n_stun)
	if ChargeBreak.is_charging(bm, me):
		bm.mech_break_charge(me, stun)
	elif stun > 0:
		bm._apply_status_to_enemy(me, "stun", stun)
	bm.mech_toast.emit(me, "mech.escort_brace.toast", [], "status:stun")
	bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role == "main":
		if not _standing(bm, me):
			return []
		var block := _block(bm, me)
		return [{
			"icon": "intent:block",
			"text": str(block),
			"tip_key": "mech.escort_brace.tip",
			"tip_args": [Packs.shown(p.escort_name), block, p.n_stun],
		}]
	if Packs.main_of(bm, me, p) < 0:
		return []
	return [{
		"icon": "status:stun",
		"tip_key": "mech.escort_brace.tip_escort",
		"tip_args": [Packs.shown(p.main_name), p.n_stun],
	}]


static func describe(enemy: Resource, p: Dictionary) -> Dictionary:
	var block: int = (
			p.amt_brace
			if SmallNumbers.is_converted(enemy)
			else SmallNumbers.CombatScale.amount(p.amt_brace)
	)
	var golem := Packs.shown(p.escort_name)
	return {
		"name_key": "mech.escort_brace.name",
		"desc_key": "mech.escort_brace.desc",
		"desc_args": [golem, block, golem, p.n_stun],
	}
