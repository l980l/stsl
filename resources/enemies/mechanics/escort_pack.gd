extends RefCounted
# 스콜 늑대의 무리: 함께 온 호위가 쓰러질 때마다 본체의 공격 피해가 pct_rage % 씩 오른다(최대 n_max 번).
# 본체의 상태: escorts = 함께 시작한 호위 번호(나중에 불려 온 적은 세지 않는다), rage = 쓰러진 수.
const ID := "escort_pack"
const Packs := preload("res://resources/enemies/escort_packs.gd")


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role == "main":
		bm.mech_state(me, ID).merge({"escorts": Packs.living(bm, me, p.escort_name), "rage": 0})


static func _bonus(bm: Object, me: int) -> int:
	return int(bm.mech_state(me, ID).get("rage", 0)) * int(bm.mech_params(me, ID).pct_rage)


static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	if bm.mech_params(me, ID).role == "main":
		ev.ctx.out_pct += _bonus(bm, me) / 100.0


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role != "main":
		return
	if ev.dead == me:
		bm.mech_notify("")  # 남은 호위의 칩을 지운다
		return
	var s: Dictionary = bm.mech_state(me, ID)
	if ev.dead in s.get("escorts", []) and s.rage < p.n_max:
		s.rage += 1
		bm.mech_toast.emit(me, "mech.escort_pack.toast", [_bonus(bm, me)], "status:strength")
		bm.mech_notify("enemy_%d" % me)


static func readouts(bm: Object, me: int) -> Array:
	var p: Dictionary = bm.mech_params(me, ID)
	if p.role == "main":
		var bonus := _bonus(bm, me)
		return [{
			"icon": "status:strength",
			"text": "+%d%%" % bonus,
			"tip_key": "mech.escort_pack.tip",
			"tip_args": [Packs.shown(p.escort_name), p.pct_rage, bonus],
		}]
	if Packs.main_of(bm, me, p) < 0:
		return []
	return [{
		"icon": "intent:buff",
		"tip_key": "mech.escort_pack.tip_escort",
		"tip_args": [Packs.shown(p.main_name), p.pct_rage],
	}]


static func describe(_enemy: Resource, p: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.escort_pack.name",
		"desc_key": "mech.escort_pack.desc",
		"desc_args": [Packs.shown(p.escort_name), p.pct_rage, p.n_max],
	}
