extends RefCounted
# C20 헤파이스토스 불게: 패턴의 n_fuse 번째 행동(평범한 전체 공격)이 폭발이고, 그 차례가 끝나면 사라진다.
const ID := "fuse"


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	if ev.intent == _blast(bm, me):
		bm.mech_state(me, ID)["lit"] = true
	return false


static func enemy_turn_end(bm: Object, me: int, _ev: Dictionary) -> void:
	if bm.mech_state(me, ID).get("lit", false):
		bm.mech_toast.emit(me, "mech.fuse.toast", [], "intent:attack_all")
		bm.mech_remove_enemy(me, ID)


# 페이즈가 넘어가면 기본 규칙이 패턴을 처음으로 되돌려 도화선까지 다시 길어진다.
# 기본 규칙보다 먼저 페이즈를 넘기고(힘은 그대로 붙는다) 순번을 되살려 "세 번째 차례에 터진다"를 지킨다.
static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.target != me or ev.hp_left <= 0:
		return
	var step: int = bm._enemy_intent_index[me]
	bm._check_phase_transition(me)
	if bm._enemy_intent_index[me] != step:
		bm._enemy_intent_index[me] = step
		bm.mech_notify("enemy_%d" % me)


static func _blast(bm: Object, me: int) -> Resource:
	return bm._get_active_pattern(me)[int(bm.mech_params(me, ID).n_fuse) - 1]


static func readouts(bm: Object, me: int) -> Array:
	var left: int = int(bm.mech_params(me, ID).n_fuse) - bm._enemy_intent_index[me]
	return [{
		"icon": "ui:clock",
		"text": str(left),
		"tip_key": "mech.fuse.tip",
		"tip_args": [left, bm.get_intent_display_damage(me, _blast(bm, me))],
	}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me or ev.intent != _blast(bm, me):
		return {}
	var damage: int = bm.get_intent_display_damage(me, ev.intent)
	return {
		"icon": "intent:attack_all",
		"number": damage,
		"label_key": "mech.fuse.intent",
		"tip_key": "mech.fuse.intent_tip",
		"tip_args": [damage],
	}


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.fuse.name",
		"desc_key": "mech.fuse.desc",
		"desc_args": [params.n_fuse],
	}
