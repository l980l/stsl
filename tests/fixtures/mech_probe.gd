extends RefCounted
# 기반 테스트용 가짜 장치. 불린 훅을 전부 적기만 하고 전투는 건드리지 않는다. 새 장치를 쓸 때 함수 모양의 예시로도 본다.
# 적에게 붙이기: enemy.mechanics.append({"id": "res://tests/fixtures/mech_probe.gd"})
# 어떤 훅에서 특별한 일을 시키려면: Probe.act["before_intent"] = func(bm, me, ev): return true
const ID := "res://tests/fixtures/mech_probe.gd"

static var calls: Array = []  # [{"hook": 이름, "me": 적 번호, "ev": 그때의 값 사본}]
static var act: Dictionary = {}  # 훅 이름 → Callable. 돌려준 값이 훅의 답이 된다


static func reset() -> void:
	calls.clear()
	act.clear()


static func names() -> Array:
	return calls.map(func(c: Dictionary) -> String: return c["hook"])


static func last(hook: String) -> Dictionary:
	for i in range(calls.size() - 1, -1, -1):
		if calls[i]["hook"] == hook:
			return calls[i]
	return {}


static func _note(hook: String, bm: Object, me: int, ev: Dictionary) -> Variant:
	calls.append({"hook": hook, "me": me, "ev": ev.duplicate()})
	return act[hook].call(bm, me, ev) if act.has(hook) else null


# ─── 사건 훅 ───
static func on_attach(bm: Object, me: int, ev: Dictionary) -> void:
	_note("on_attach", bm, me, ev)


static func enemy_turn_start(bm: Object, me: int, ev: Dictionary) -> void:
	_note("enemy_turn_start", bm, me, ev)


static func before_intent(bm: Object, me: int, ev: Dictionary) -> bool:
	return _note("before_intent", bm, me, ev) == true


static func special(bm: Object, me: int, ev: Dictionary) -> void:
	_note("special", bm, me, ev)


static func enemy_outgoing(bm: Object, me: int, ev: Dictionary) -> void:
	_note("enemy_outgoing", bm, me, ev)


static func enemy_incoming(bm: Object, me: int, ev: Dictionary) -> void:
	_note("enemy_incoming", bm, me, ev)


static func enemy_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	_note("enemy_damaged", bm, me, ev)


static func enemy_lethal(bm: Object, me: int, ev: Dictionary) -> bool:
	return _note("enemy_lethal", bm, me, ev) == true


static func enemy_death(bm: Object, me: int, ev: Dictionary) -> void:
	_note("enemy_death", bm, me, ev)


static func enemy_turn_end(bm: Object, me: int, ev: Dictionary) -> void:
	_note("enemy_turn_end", bm, me, ev)


static func hero_incoming(bm: Object, me: int, ev: Dictionary) -> void:
	_note("hero_incoming", bm, me, ev)


static func hero_damaged(bm: Object, me: int, ev: Dictionary) -> void:
	_note("hero_damaged", bm, me, ev)


static func card_played(bm: Object, me: int, ev: Dictionary) -> void:
	_note("card_played", bm, me, ev)


static func cards_stolen(bm: Object, me: int, ev: Dictionary) -> void:
	_note("cards_stolen", bm, me, ev)


static func hero_turn_start(bm: Object, me: int, ev: Dictionary) -> void:
	_note("hero_turn_start", bm, me, ev)


static func hero_turn_end(bm: Object, me: int, ev: Dictionary) -> void:
	_note("hero_turn_end", bm, me, ev)


static func battle_end(bm: Object, me: int, ev: Dictionary) -> void:
	_note("battle_end", bm, me, ev)


# ─── 화면이 읽는 값 (불린 기록은 남기지 않는다) ───
static func readouts(bm: Object, me: int) -> Array:
	return act["readouts"].call(bm, me) if act.has("readouts") else []


static func hero_readouts(bm: Object, me: int, hero_id: String) -> Array:
	return act["hero_readouts"].call(bm, me, hero_id) if act.has("hero_readouts") else []


static func intent_info(bm: Object, me: int, ev: Dictionary) -> Dictionary:
	return act["intent_info"].call(bm, me, ev) if act.has("intent_info") else {}


static func describe(_enemy: Resource, params: Dictionary) -> Dictionary:
	return {
		"name_key": "probe.name",
		"desc_key": "probe.desc",
		"desc_args": [int(params.get("n_value", 0))],
	}
