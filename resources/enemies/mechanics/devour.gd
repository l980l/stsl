extends RefCounted
# C8 아귀의 굶주림: 행동한 아귀는 굶주리고, 다음 영웅 차례가 시작될 때 손패에서 카드 한 장을 먹는다.
# n_full 장을 먹으면 떠난다(죽음이 아님). 쓰러뜨리면 먹은 카드가 주인의 손으로 돌아온다.
const ID := "devour"
const ALERT := Color(1, 0.75, 0.3)


static func _state(bm: Object, me: int) -> Dictionary:
	var s: Dictionary = bm.mech_state(me, ID)
	s.merge({"eaten": 0, "hungry": false, "cards": []})
	return s


static func enemy_turn_end(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.acted:  # 기절·매혹으로 쉰 차례에는 굶주리지 않는다
		_state(bm, me).hungry = true
		bm.mech_notify("enemy_%d" % me)


static func hero_turn_start(bm: Object, me: int, ev: Dictionary) -> void:
	var s := _state(bm, me)
	if not s.hungry:
		return
	var p: Dictionary = bm.mech_params(me, ID)
	# 한 영웅 차례에 모든 아귀가 합쳐 먹는 장수. 못 먹은 아귀는 굶주린 채 다음 영웅을 기다린다.
	var hs: Dictionary = bm.mech_hero_state(ev.hero_id, ID)
	if hs.get("turn", -1) != bm.turn_count:
		hs.turn = bm.turn_count
		hs.n = 0
	if hs.n >= p.n_per_hero_turn:
		return
	hs.n += 1
	s.hungry = false
	s.eaten += 1  # 손이 비어도 센다 — 덱이 바닥난 영웅 앞에 아귀가 영영 남지 않게
	var hand: Array = bm.deck_mgr.get_hand(ev.hero_id) if bm.deck_mgr != null else []
	if hand.is_empty():
		bm.mech_toast.emit(me, "mech.devour.toast_empty", [], "intent:special")
	else:
		var card: Resource = _pick(hand, p.pick)
		hand.erase(card)
		s.cards.append(card)
		bm._enemy_stolen_cards.append(card)
		bm.cards_exhausted_by_enemy.emit([bm.tr(card.card_name)])
		bm.deck_mgr.hand_changed.emit()
	bm.mech_notify("enemy_%d" % me)
	if s.eaten >= p.n_full:
		bm.mech_toast.emit(me, "mech.devour.toast_leave", [], "intent:special")
		bm.mech_remove_enemy(me, "leave")  # 먹은 카드는 _enemy_stolen_cards 에 남아 전투가 끝나면 돌아온다


# 값이 같으면 손패 앞쪽 카드.
static func _pick(hand: Array, how: String) -> Resource:
	if how == "random":
		return hand.pick_random()
	var best: Resource = hand[0]
	for card: Resource in hand:
		if (card.cost > best.cost) if how == "priciest" else (card.cost < best.cost):
			best = card
	return best


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.dead != me or bm.deck_mgr == null:
		return
	var s := _state(bm, me)
	var returned := 0
	for card: Resource in s.cards:
		# 주인이 쓰러졌으면 그대로 둔다 — 전투가 끝날 때 뽑을 더미로 돌아온다.
		if (
				card not in bm._enemy_stolen_cards
				or not bm.team_mgr.is_alive(card.owner_id)
				or not bm.deck_mgr._heroes.has(card.owner_id)
		):
			continue
		bm._enemy_stolen_cards.erase(card)
		bm.deck_mgr.get_hand(card.owner_id).append(card)
		if bm._current_actor_id == "hero:" + card.owner_id:
			bm.deck_mgr.card_drawn.emit(card)
		returned += 1
	s.cards = []
	if returned > 0:
		bm.deck_mgr.hand_changed.emit()
		bm.mech_toast.emit(me, "mech.devour.toast_return", [returned], "intent:special")


static func readouts(bm: Object, me: int) -> Array:
	var s := _state(bm, me)
	var n_full: int = bm.mech_params(me, ID).n_full
	var chip := {
		"icon": "intent:special",
		"text": "%d/%d" % [s.eaten, n_full],
		"tip_key": "mech.devour.tip",
		"tip_args": [n_full],
	}
	if s.hungry:
		chip.tip_key = "mech.devour.tip_hungry"
		chip.color = ALERT
	return [chip]


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "mech.devour.name",
		"desc_key": "mech.devour.desc",
		"desc_args": [params.n_full],
	}
