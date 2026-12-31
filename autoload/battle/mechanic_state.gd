extends RefCounted
# 몬스터 장치 — 상태 저장, 피해 기록, 장치가 쓰는 도우미. 장치의 규칙 자체는
# resources/enemies/mechanics/ 에 있고, 훅을 부르는 일은 enemy_mechanic_system.gd 가 한다.

const IntentRes = preload("res://resources/intent_resource.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")


static func reset(bm: Object) -> void:
	bm._mech.clear()
	bm._mech_ledger.clear()
	bm._mech_hero.clear()
	bm._mech_global.clear()
	bm._mech_hooks.clear()
	bm._mech_source_hint = ""
	bm._mech_card_ctx = null


# 전투를 시작하며 전역 장치와 적마다의 장치를 붙인다.
static func attach_all(bm: Object) -> void:
	reset(bm)
	for id: String in Mechanics.global_ids():
		bm._mech_global[id] = {}
		bm._mech_hooks.merge(Mechanics.hooks_of(id))
	sync(bm)
	if bm._mech_hooks.has(&"on_attach"):
		Mechanics.fire_global(bm, &"on_attach", {"spawned": false})
		for i: int in range(bm._enemies.size()):
			Mechanics.fire_owner(bm, &"on_attach", i, {"spawned": false})


# 적 배열보다 짧으면 모자란 칸을 채운다 (setup_battle, 소환, 테스트가 적 배열에 직접 넣은 경우).
static func sync(bm: Object) -> void:
	while bm._mech.size() < bm._enemies.size():
		var entry: Dictionary = Mechanics.entry_for(bm._enemies[bm._mech.size()])
		bm._mech.append(entry)
		for id: String in entry["ids"]:
			bm._mech_hooks.merge(Mechanics.hooks_of(id))
	while bm._mech_ledger.size() < bm._enemies.size():
		bm._mech_ledger.append({"total": {}, "round": {}, "last": {}})


static func state(bm: Object, index: int, id: String) -> Dictionary:
	var store: Dictionary = bm._mech_global
	if index >= 0:
		sync(bm)
		if index >= bm._mech.size():
			return {}
		store = bm._mech[index]["s"]
	return store.get_or_add(id, {})


static func hero_state(bm: Object, hero_id: String, id: String) -> Dictionary:
	return bm._mech_hero.get_or_add(hero_id, {}).get_or_add(id, {})


# ─── 충전·퇴장 ───
static func is_charging(bm: Object, index: int) -> bool:
	if not bm.is_enemy_alive(index):
		return false
	if bm._enemy_status[index].get("charge_remaining", 0) > 0:
		return true
	var pattern: Array = bm._get_active_pattern(index)
	if pattern.is_empty():
		return false
	var intent: Resource = pattern[bm._enemy_intent_index[index]]
	return intent != null and intent.action_type == IntentRes.ActionType.CHARGE_UP


static func break_charge(bm: Object, index: int, stun_turns: int) -> bool:
	if not is_charging(bm, index):
		return false
	bm._enemy_status[index].erase("charge_remaining")
	bm._enemy_status[index].erase("_charge_block_advance")
	bm._enemy_intent_index[index] = 0
	bm._apply_status_to_enemy(index, "stun", stun_turns)
	return true


static func remove_enemy(bm: Object, index: int, reason: String) -> void:
	if not bm.is_enemy_alive(index):
		return
	sync(bm)
	bm._mech[index]["removed"] = reason
	bm._enemy_hp[index] = 0
	bm._enemy_alive[index] = false
	TurnQueue.remove(bm, TurnQueue.enemy_actor(index))
	StatusRules.forget_enemy(bm, index)
	bm.enemy_died.emit(index)
	bm.mech_notify("")  # 이 적이 걸어 둔 영웅 칩과 동료의 표시도 달라진다
	bm._check_win_condition()


# ─── 피해 기록 ───
static func ledger_of(bm: Object, index: int) -> Dictionary:
	sync(bm)
	return bm._mech_ledger[index]


# 이 피해가 어느 영웅의 것인가: 넘겨받은 영웅 → 카드·병사·반사 표시 → 지금 차례인 영웅 → 없음("").
static func source_of(bm: Object, source_owner: String) -> String:
	if source_owner != "":
		return source_owner
	if bm._mech_source_hint != "":
		return "" if bm._mech_source_hint == bm.MECH_NO_SOURCE else bm._mech_source_hint
	return bm.get_current_hero_id()


static func damage_round(bm: Object, index: int, hero_id: String) -> int:
	if index < 0 or index >= bm._mech_ledger.size():
		return 0
	var dealt: Dictionary = bm._mech_ledger[index]["round"]
	if hero_id != "":
		return int(dealt.get(hero_id, 0))
	var sum: int = 0
	for amount: int in dealt.values():
		sum += amount
	return sum


# amount 는 방어를 뺀 피해, hp_lost 는 그 가운데 실제로 줄어든 체력. 기록에는 hp_lost 만 남는다.
static func after_damage(
		bm: Object, index: int, amount: int, hp_lost: int, damage_type: String,
		source_hero: String, is_poison: bool
) -> void:
	var ledger: Dictionary = ledger_of(bm, index)
	for key: String in ["total", "round"]:
		ledger[key][source_hero] = int(ledger[key].get(source_hero, 0)) + hp_lost
	ledger["last"] = {"hero": source_hero, "amount": hp_lost}
	if bm._mech_hooks.has(&"enemy_damaged"):
		var event: Dictionary = {
			"target": index,
			"amount": amount,
			"hp_lost": hp_lost,
			"damage_type": damage_type,
			"source_hero": source_hero,
			"is_poison": is_poison,
			"card": null if is_poison else bm._mech_card_ctx,
			"hp_left": bm._enemy_hp[index],
		}
		Mechanics.fire_all(bm, &"enemy_damaged", event, index)


# 체력 0 이 된 적을 장치가 살려 두는가. 살아남은 적의 체력은 최소 1이다.
static func survives(bm: Object, index: int, source_hero: String) -> bool:
	if not bm._mech_hooks.has(&"enemy_lethal"):
		return false
	if not Mechanics.fire_owner(bm, &"enemy_lethal", index, {"source_hero": source_hero}):
		return false
	if bm._enemy_alive[index]:  # 장치가 그 자리에서 내보냈으면(분열) 그대로 둔다
		bm._enemy_hp[index] = maxi(1, bm._enemy_hp[index])
	return true


static func battle_end(bm: Object, won: bool) -> void:
	if bm._mech_hooks.has(&"battle_end"):
		Mechanics.fire_all(bm, &"battle_end", {"won": won}, -1, true)


# ─── 화면 표시 ───
static func enemy_readouts(bm: Object, index: int) -> Array:
	if not bm._mech_hooks.has(&"readouts"):
		return []
	if not bm.is_enemy_alive(index) or index >= bm._mech.size():
		return []
	return Mechanics.enemy_readouts(bm, index)


static func hero_readouts(bm: Object, hero_id: String) -> Array:
	if not bm._mech_hooks.has(&"hero_readouts"):
		return []
	return Mechanics.hero_readouts(bm, hero_id)


static func intent_info(bm: Object, index: int, intent: Resource) -> Dictionary:
	if intent == null:
		return {}
	if not bm._mech_hooks.has(&"intent_info") and Mechanics.parse_intent(intent).is_empty():
		return {}
	return Mechanics.intent_info(bm, index, intent)
