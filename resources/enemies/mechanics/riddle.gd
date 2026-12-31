# C3 스핑크스의 수수께끼 — 다음 차례까지 조건을 지키면 기절, 어기면 강타(패턴에서 수수께끼 바로 다음 공격).
# 조건은 모두 "하지 마라" 꼴이라 카드를 한 장도 안 내면 언제나 풀린다.
extends RefCounted

const ID := "riddle"
const IntentRes = preload("res://resources/intent_resource.gd")
const CardRes = preload("res://resources/card_resource.gd")
const RED := Color(1.0, 0.4, 0.4)


# 이 카드까지 냈을 때 수수께끼를 어겼는가. cards = 이 카드를 포함해 낸 장수.
static func is_broken(kind: String, card_type: int, cards: int, limit: int) -> bool:
	if cards <= 0:
		return false
	match kind:
		"no_attack":
			return card_type == CardRes.CardType.ATTACK
		"no_skill":
			return card_type == CardRes.CardType.SKILL
	return cards > limit


static func special(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if not s.get("active", false):
		var p: Dictionary = bm.mech_params(me, ID)
		var order: Array = p.get("order", ["no_attack", "max_cards", "no_skill"])
		var n: int = s.get("n", 0)
		s["kind"] = order[n % order.size()]
		s["n"] = n + 1
		s["limit"] = int(p.get("n_cards", 2)) * bm.team_mgr.get_living_heroes().size()
		s["active"] = true
	s["cards"] = 0
	s["broken"] = false
	s["hero_turns"] = 0
	bm.mech_toast.emit(
			me,
			"mech.riddle.toast." + s["kind"],
			[s["limit"]] if s["kind"] == "max_cards" else [],
			"intent:special"
	)
	bm.mech_notify("enemy_%d" % me)


static func hero_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if s.get("active", false):
		s["hero_turns"] += 1


static func card_played(bm: Object, me: int, ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	if not s.get("active", false) or s["broken"]:
		return
	s["cards"] += 1
	if is_broken(s["kind"], int(ev.card.card_type), s["cards"], s["limit"]):
		s["broken"] = true
		bm.mech_toast.emit(me, "mech.riddle.toast_broken", [], "intent:warning")
	bm.mech_notify("enemy_%d" % me)


# 스핑크스 차례 시작에 답을 매긴다. 의도 순번을 직접 정하므로 도중에 순번이 되돌아가도 결과는 같다.
static func enemy_turn_start(bm: Object, me: int, _ev: Dictionary) -> void:
	var s: Dictionary = bm.mech_state(me, ID)
	var pattern: Array = bm._get_active_pattern(me)
	var at: int = _riddle_index(pattern)
	if not s.get("active", false) or at < 0:
		return
	if s["hero_turns"] == 0:  # 아무 영웅도 차례를 갖지 못했다 — 같은 문제를 다시 낸다
		bm._enemy_intent_index[me] = at
		return
	s["active"] = false
	var strike: int = (at + 1) % pattern.size()
	if s["broken"]:
		bm._enemy_intent_index[me] = strike
		bm.mech_toast.emit(me, "mech.riddle.toast_failed", [], "intent:attack")
	else:
		bm._enemy_intent_index[me] = (strike + 1) % pattern.size()
		if bm._enemy_status[me].get("stun", 0) <= 0:
			bm._apply_status_to_enemy(me, "stun", 1)
		bm.mech_toast.emit(me, "mech.riddle.toast_solved", [], "intent:stun")
	bm.mech_notify("enemy_%d" % me)


static func _is_riddle(intent: Resource) -> bool:
	return intent.action_type == IntentRes.ActionType.SPECIAL and intent.status_type == "mech:" + ID


static func _riddle_index(pattern: Array) -> int:
	for i in range(pattern.size()):
		if _is_riddle(pattern[i]):
			return i
	return -1


static func readouts(bm: Object, me: int) -> Array:
	var s: Dictionary = bm.mech_state(me, ID)
	if not s.get("active", false):
		return [{"icon": "intent:special", "text": "", "tip_key": "mech.riddle.tip_idle"}]
	var chip := {"icon": "intent:special", "text": "X", "tip_key": "mech.riddle.tip." + s["kind"]}
	match s["kind"]:
		"no_attack":
			chip["icon"] = "intent:attack"
		"no_skill":
			chip["icon"] = "intent:skill"
		"max_cards":
			chip["text"] = "%d/%d" % [s["cards"], s["limit"]]
			chip["tip_args"] = [s["limit"], s["cards"]]
	if s["broken"]:
		chip.erase("tip_args")
		chip["tip_key"] = "mech.riddle.tip.broken"
		chip["color"] = RED
	return [chip]


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	if ev.index != me:
		return {}
	var s: Dictionary = bm.mech_state(me, ID)
	if s.get("active", false):
		# 다음 차례에 실제로 나올 것은 순번과 상관없이 강타(또는 기절)다.
		var pattern: Array = bm._get_active_pattern(me)
		var strike: Resource = pattern[(_riddle_index(pattern) + 1) % pattern.size()]
		var info := {"icon": "intent:attack", "number": bm.get_intent_display_damage(me, strike)}
		if s["broken"]:
			return info if ev.intent != strike else {}
		return info.merged({"tip_key": "mech.riddle.strike_tip"})
	if _is_riddle(ev.intent):
		return {
			"icon": "intent:special",
			"number": -1,
			"label_key": "mech.riddle.intent",
			"tip_key": "mech.riddle.intent_tip",
		}
	return {}


static func describe(_enemy: Resource, _p: Dictionary) -> Dictionary:
	return {"name_key": "mech.riddle.name", "desc_key": "mech.riddle.desc", "desc_args": []}
