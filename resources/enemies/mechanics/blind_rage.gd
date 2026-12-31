extends RefCounted
# C4 눈먼 사이클롭스: 약화가 걸린 채 단일 공격을 하면 대상이 "살아 있는 영웅 + 다른 적" 가운데 무작위.
const IntentRes = preload("res://resources/intent_resource.gd")
const ID := "blind_rage"


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	if not _is_blind_swing(bm, me, ev.intent):
		return false
	var others: Array = _others(bm, me)
	if others.is_empty():
		return false
	var heroes: int = _hero_count(bm)
	var roll: int = randi() % (heroes + others.size())
	if roll < heroes:
		return false  # 기본 경로가 영웅 한 명을 고른다 (도발도 평소대로)
	var victim: int = others[roll - heroes]
	bm.mech_toast.emit(me, "mech.blind_rage.toast", [], "status:weak")
	bm._deal_damage_to_enemy(
			victim, bm.get_intent_display_damage(me, ev.intent), ev.intent.damage_type
	)
	return true


static func _is_blind(bm: Object, me: int) -> bool:
	return bm._enemy_status[me].get("weak", 0) > 0


static func _is_blind_swing(bm: Object, me: int, intent: Resource) -> bool:
	return (
			_is_blind(bm, me)
			and intent.action_type == IntentRes.ActionType.ATTACK
			and intent.target != IntentRes.TargetType.ALL
	)


static func _others(bm: Object, me: int) -> Array:
	return range(bm.get_enemy_count()).filter(
			func(i: int) -> bool: return i != me and bm.is_enemy_alive(i)
	)


# 적이 노릴 수 있는 영웅 수 (exiled 는 _pick_hero_target 도 뺀다).
static func _hero_count(bm: Object) -> int:
	return bm.team_mgr.get_living_heroes().filter(func(h: Resource) -> bool:
		return bm.get_hero_status(h.hero_id).get("exiled", 0) <= 0).size()


static func readouts(bm: Object, me: int) -> Array:
	if _is_blind(bm, me):
		return [{
			"icon": "status:weak",
			"text": "",
			"tip_key": "mech.blind_rage.tip_on",
			"color": Color(1, 0.75, 0.3),
		}]
	return [{"icon": "status:weak", "text": "", "tip_key": "mech.blind_rage.tip"}]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me or not _is_blind_swing(bm, me, ev.intent):
		return {}
	var others: int = _others(bm, me).size()
	if others == 0:
		return {}
	return {"icon": "intent:attack", "number": bm.get_intent_display_damage(me, ev.intent),
		"tip_key": "mech.blind_rage.intent_tip", "tip_args": [_hero_count(bm), others]}


static func describe(_enemy: Resource, _params: Dictionary) -> Dictionary:
	return {"name_key": "mech.blind_rage.name", "desc_key": "mech.blind_rage.desc", "desc_args": []}
