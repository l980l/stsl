extends RefCounted
# C14 메두사: 공격 카드로 때린 영웅에게 석화가 쌓인다. 이번 차례에 방어를 얻은 영웅은 거울을 들어, 차례당 정해진 수만큼 메두사에게 돌려준다.
# 메두사 상태 {"self": 되돌아온 석화, "need": 굳는 데 필요한 수}
# 영웅 상태 {"n": 석화, "b0": 마지막으로 본 방어, "mirror": 이번 차례에 방어를 얻었나, "sent": 이번 차례에 돌려준 수, "card": 마지막에 센
# 공격 카드}
const ID := "petrify_gaze"
const CardRes := preload("res://resources/card_resource.gd")


static func on_attach(bm: Object, me: int, _ev: Dictionary) -> void:
	bm.mech_state(me, ID).merge({"self": 0, "need": int(bm.mech_params(me, ID).n_self_stacks)})


static func hero_turn_start(bm: Object, _me: int, ev: Dictionary) -> void:
	bm.mech_hero_state(ev.hero_id, ID).merge(
			{"b0": bm.get_hero_block(ev.hero_id), "mirror": false, "sent": 0, "card": 0}, true
	)
	bm.mech_notify(ev.hero_id)


static func card_played(bm: Object, _me: int, ev: Dictionary) -> void:
	_watch_block(bm, ev.owner_id)["card"] = 0  # 같은 카드를 다시 내면 새로 센다
	bm.mech_notify(ev.owner_id)


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	# 직접 때린 공격 카드만. 병사·독·반사(ev.card 가 null)와 스킬 피해는 아니다.
	if ev.target != me or ev.card == null or ev.card.card_type != CardRes.CardType.ATTACK:
		return
	var hid: String = ev.card.owner_id
	var hs: Dictionary = _watch_block(bm, hid)
	var card: int = ev.card.get_instance_id()
	if card == hs["card"]:
		return
	hs["card"] = card
	var p: Dictionary = bm.mech_params(me, ID)
	if hs["mirror"]:
		if hs["sent"] < int(p.n_mirror_per_turn):
			hs["sent"] += 1
			_reflect(bm, me, ev.hp_left > 0)
	else:
		hs["n"] += 1
		if hs["n"] >= int(p.n_stacks) and ev.hp_left > 0:
			hs["n"] = 0
			if bm.get_hero_status(hid).get("stun", 0) <= 0:  # 기절이 겹쳐 두 차례가 되지 않게
				bm._apply_status_to_hero(hid, "stun", 1)
				bm.mech_toast.emit(me, "mech.petrify_gaze.toast_hero", [], "status:stun")
	bm.mech_notify(hid)


static func _reflect(bm: Object, me: int, alive: bool) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	s["self"] += 1
	if s["self"] >= s["need"] and alive:
		s["self"] = 0
		s["need"] += int(bm.mech_params(me, ID).n_self_step)
		if bm.get_enemy_status(me).get("stun", 0) <= 0:
			bm._apply_status_to_enemy(me, "stun", 1)
			bm.mech_toast.emit(me, "mech.petrify_gaze.toast_self", [], "status:stun")
	bm.mech_notify("enemy_%d" % me)


# 방어는 차례가 바뀌어도 남으므로 "남아 있는가"가 아니라 "이번 차례에 늘었는가"를 본다.
static func _watch_block(bm: Object, hid: String) -> Dictionary:
	var hs: Dictionary = bm.mech_hero_state(hid, ID)
	var block: int = bm.get_hero_block(hid)
	hs.merge({"n": 0, "b0": block, "mirror": false, "sent": 0, "card": 0})
	if block > hs["b0"]:
		hs["mirror"] = true
	hs["b0"] = block
	return hs


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.dead != me:
		return
	for hid: String in bm._mech_hero:
		bm._mech_hero[hid].erase(ID)
	bm.mech_notify("")


static func readouts(bm: Object, me: int) -> Array:
	var s: Dictionary = bm.mech_state(me, ID)
	return [{"icon": "status:stun", "text": "%d/%d" % [
		s["self"],
		s["need"],
	], "tip_key": "mech.petrify_gaze.self_tip",
		"tip_args": [s["need"], bm.mech_params(me, ID).n_self_step]}]


static func hero_readouts(bm: Object, me: int, hero_id: String) -> Array:
	var hs: Dictionary = bm.mech_hero_state(hero_id, ID)
	var stacks: int = int(bm.mech_params(me, ID).n_stacks)
	var out: Array = [{
		"icon": "status:stun",
		"text": "%d/%d" % [hs.get("n", 0), stacks],
		"tip_key": "mech.petrify_gaze.tip",
		"tip_args": [stacks],
	}]
	# 방어 카드의 방어는 card_played 뒤에 들어오므로, 아직 기록되지 않은 증가분도 본다.
	if (
			bm.get_current_hero_id() == hero_id
			and (hs.get("mirror", false) or bm.get_hero_block(hero_id) > hs.get(
					"b0", bm.get_hero_block(hero_id)
			))
	):
		out.append(
				{
					"icon": "status:counter_block",
					"text": "",
					"tip_key": "mech.petrify_gaze.mirror_tip",
				}
		)
	return out


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.petrify_gaze.name",
		"desc_key": "mech.petrify_gaze.desc",
		"desc_args": [params.n_stacks],
	}
