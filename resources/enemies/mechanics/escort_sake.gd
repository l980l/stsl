extends RefCounted
# 슈텐도지의 술 시중: 졸개가 자기 힘을 올리는 대신 본체에게 술을 따라 힘 amt_str 과 최대 체력의 pct_heal % 를 준다.
# 본체가 쓰러지면 졸개는 원래대로 자기 힘을 올린다. 상태는 없다.
const ID := "escort_sake"
const Packs := preload("res://resources/enemies/escort_packs.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")


# 둘째 졸개는 한 박자 앞에서 시작해 서로 다른 차례에 따른다.
static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	if bm.mech_params(me, ID).role == "escort":
		var ahead: int = Packs.living(
				bm, me, bm.get_enemy(me).enemy_name
		).filter(func(i: int) -> bool: return i < me).size()
		bm._enemy_intent_index[me] = ahead % 2


# 이 행동이 술 따르기면 받을 본체의 번호, 아니면 -1.
static func _drinker(bm: Object, me: int, intent: Resource) -> int:
	var p: Dictionary = bm.mech_params(me, ID)
	if (
			p.role != "escort"
			or intent.action_type != IntentRes.ActionType.BUFF
			or intent.status_type != "strength"
	):
		return -1
	return Packs.main_of(bm, me, p)


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	var boss := _drinker(bm, me, ev.intent)
	if boss < 0:
		return false
	var p: Dictionary = bm.mech_params(me, ID)
	bm._apply_status_to_enemy(boss, "strength", p.amt_str)
	bm.passive_buff_applied.emit(boss, "strength", p.amt_str)
	Packs.heal(bm, boss, roundi(bm.get_enemy(boss).max_hp * p.pct_heal / 100.0))
	bm.mech_toast.emit(boss, "mech.escort_sake.toast", [p.amt_str], "intent:heal")
	return true


static func enemy_death(bm: Object, _me: int, _ev: Dictionary) -> void:
	bm.mech_notify("")  # 본체의 졸개 수, 졸개의 의도가 달라진다


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me or _drinker(bm, me, ev.intent) < 0:
		return {}
	var p: Dictionary = bm.mech_params(me, ID)
	return {
		"icon": "intent:heal",
		"number": -1,
		"label_key": "mech.escort_sake.intent",
		"tip_key": "mech.escort_sake.intent_tip",
		"tip_args": [Packs.shown(p.main_name), p.amt_str, p.pct_heal],
	}


static func readouts(bm: Object, me: int) -> Array:
	var p: Dictionary = bm.mech_params(me, ID)
	var left: int = Packs.living(bm, me, p.escort_name).size()
	if p.role != "main" or left == 0:
		return []
	return [{
		"icon": "intent:buff",
		"text": str(left),
		"tip_key": "mech.escort_sake.tip",
		"tip_args": [Packs.shown(p.escort_name), p.amt_str, p.pct_heal],
	}]


static func describe(enemy: Resource, p: Dictionary) -> Dictionary:
	var gain: int = (
			p.amt_str
			if SmallNumbers.is_converted(enemy)
			else SmallNumbers.CombatScale.amount(p.amt_str)
	)
	return {
		"name_key": "mech.escort_sake.name",
		"desc_key": "mech.escort_sake.desc",
		"desc_args": [Packs.shown(p.escort_name), gain, p.pct_heal],
	}
