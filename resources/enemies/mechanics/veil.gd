# C18 모래 망령의 장막 — 살아 있는 동안 (장막이 없는) 다른 적의 의도를 가린다. 화면만 가리고 행동은 그대로다.
extends RefCounted

const ID := "veil"


static func on_attach(bm: Object, _me: int, _ev: Dictionary) -> void:
	bm.mech_notify("")


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.dead != me:
		return
	bm.mech_notify("")
	var hidden_left: bool = false
	for i in range(bm.get_enemy_count()):
		if bm.is_enemy_alive(i):
			if bm.mech_has(i, ID):
				return  # 다른 망령이 아직 가리고 있다
			hidden_left = true
	if hidden_left:
		bm.mech_toast.emit(me, "mech.veil.toast_lifted", [], "intent:warning")


static func readouts(_bm: Object, _me: int) -> Array:
	return [{"icon": "intent:warning", "text": "", "tip_key": "mech.veil.tip"}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if (
			ev.index == me
			or not bm.is_enemy_alive(me)
			or not bm.is_enemy_alive(ev.index)
			or bm.mech_has(ev.index, ID)
	):
		return {}
	return {
		"hidden": true,
		"icon": "intent:warning",
		"number": -1,
		"tip_key": "mech.veil.hidden_tip",
	}


static func describe(_enemy: Resource, _p: Dictionary) -> Dictionary:
	return {"name_key": "mech.veil.name", "desc_key": "mech.veil.desc", "desc_args": []}
