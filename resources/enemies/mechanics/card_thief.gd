extends RefCounted
# C2 카드 도둑 — 이 적을 쓰러뜨리면 이 적이 빼앗은 카드가 주인의 손으로 돌아온다.
# 카드 빼앗기(SPECIAL remove_card) 행동이 있는 적에게 저절로 붙는다.
# 쓰러뜨리지 못했거나 주인이 쓰러져 있으면 bm._enemy_stolen_cards 에 남아 전투 끝에 뽑을 더미로 돌아온다.
# 상태: cards = 이 적이 가진 카드
const IntentRes := preload("res://resources/intent_resource.gd")
const ID := "card_thief"


static func cards_stolen(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	s["cards"] = s.get("cards", []) + ev.cards
	bm.mech_notify("enemy_%d" % me)


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	if ev.dead != me:
		return
	var s: Dictionary = bm.mech_state(me, ID)
	var returned: int = give_back(bm, s.get("cards", []))
	s["cards"] = []
	if returned > 0:
		bm.mech_toast.emit(me, "mech.card_thief.toast", [returned], "intent:special")


# 카드를 주인의 손에 넣고 돌아간 장수를 돌려준다. 이미 돌아갔거나 주인이 쓰러진 카드는 그대로 둔다.
static func give_back(bm: Object, cards: Array) -> int:
	if bm.deck_mgr == null:
		return 0
	var returned: int = 0
	for card: Resource in cards:
		var owner: String = card.owner_id
		if (
				card not in bm._enemy_stolen_cards
				or not bm.team_mgr.is_alive(owner)
				or not bm.deck_mgr._heroes.has(owner)
		):
			continue
		bm._enemy_stolen_cards.erase(card)
		bm.deck_mgr.get_hand(owner).append(card)
		returned += 1
		if bm._current_actor_id == "hero:" + owner:
			bm.deck_mgr.card_drawn.emit(card)
	if returned > 0:
		bm.deck_mgr.hand_changed.emit()
	return returned


static func readouts(bm: Object, me: int) -> Array:
	var cards: Array = bm.mech_state(me, ID).get("cards", [])
	if cards.is_empty():
		return []
	var names: Array = cards.map(
			func(card: Resource) -> String: return TranslationServer.translate(card.card_name)
	)
	return [{"icon": "intent:special", "text": str(cards.size()), "tip_key": "mech.card_thief.tip",
		"tip_args": [cards.size(), ", ".join(names)]}]


static func intent_info(_bm: Object, me: int, ev: Dictionary) -> Dictionary:
	var intent: Resource = ev.intent
	if (
			ev.index != me
			or intent.action_type != IntentRes.ActionType.SPECIAL
			or intent.status_type not in ["", "weak", "remove_card"]
	):
		return {}
	var count: int = maxi(1, intent.value)
	return {"icon": "intent:special", "number": count, "label_key": "battle.intent.special",
		"tip_key": "mech.card_thief.intent_tip", "tip_args": [count]}


static func describe(_enemy: Resource, _params: Dictionary) -> Dictionary:
	return {"name_key": "mech.card_thief.name", "desc_key": "mech.card_thief.desc", "desc_args": []}
