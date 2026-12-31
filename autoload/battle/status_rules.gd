extends RefCounted
# 상태이상을 걸고 줄이고 지우는 규칙. 영웅 상태는 bm._hero_status, 적 상태는 bm._enemy_status 에 있다.
# 속도(speed_bonus / speed_penalty)만 [{value, dur}] 배열이고 나머지는 숫자다.

const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")

const SPEED_KEYS := ["speed_bonus", "speed_penalty"]
const PERMANENT: int = -1  # 줄지 않는 속도 항목의 dur
const POISON_TURNS: int = 3


# ─── 적에게 걸기 ───
static func apply_to_enemy(bm: Object, index: int, status_type: String, stacks: int) -> void:
	var status: Dictionary = bm._enemy_status[index]
	match status_type:
		"poison":
			_add_poison(status, stacks)
			var poisoner: String = bm._mech_source_of("")
			if poisoner != "":
				bm._mech_ledger_of(index)["poison_owner"] = poisoner
		"taunt":
			# source 는 taunt_enemy 가 별도로 처리하므로 여기서는 단순 max 만.
			# (직접 호출 시 fallback. 일반 흐름에선 taunt_enemy 사용.)
			status["taunt"] = maxi(status.get("taunt", 0), stacks)
		"charm":
			var charm: int = status.get("charm", 0) + stacks
			if charm >= charm_threshold(bm, index):
				enthrall(bm, index, true)
				return
			status["charm"] = charm
		_:
			status[status_type] = status.get(status_type, 0) + stacks
	bm.status_applied.emit("enemy_%d" % index, status_type, stacks)


# 매혹 저항을 반영한 반함 임계치 (모든 영웅의 power.charm_threshold_minus 합산 차감).
static func charm_threshold_for(bm: Object, resistance: int) -> int:
	var reduce: int = 0
	for power_key: String in bm._active_powers:
		if power_key.begins_with("power.charm_threshold_minus:"):
			reduce += int(bm._active_powers[power_key].get("value", 0))
	return maxi(1, bm.combat_literal(bm.CHARM_THRESHOLD_BASE) + resistance - reduce)


static func charm_threshold(bm: Object, index: int) -> int:
	var resistance: int = bm._enemy_status[index].get("charm_resistance", 0)
	return charm_threshold_for(bm, resistance)


# 매혹이 가득 차 반한다. by_card: 카드가 채웠다 ('이번 카드로 반하게 한 수'에 센다).
static func enthrall(bm: Object, index: int, by_card: bool) -> void:
	var status: Dictionary = bm._enemy_status[index]
	status["charm"] = 0
	status["enthrall"] = status.get("enthrall", 0) + 1
	bm.status_applied.emit("enemy_%d" % index, "enthrall", 1)
	if by_card:
		bm._enthralls_this_card += 1
	bm._trigger_active_powers("on_enthrall", {"enemy_index": index})


# 운명의 결투: 지정 적과 시전 영웅 사이의 피해만 +50%. 적 자신의 차례가
# 끝날 때 하나씩 줄어들어 value=3이면 적의 세 번 행동에 정확히 적용된다.
static func apply_duel_lock(bm: Object, index: int, owner_id: String, turns: int) -> void:
	if not bm.is_enemy_alive(index) or turns <= 0:
		return
	var status: Dictionary = bm._enemy_status[index]
	if status.get("duel_lock_owner", "") == owner_id:
		status["duel_lock"] = maxi(int(status.get("duel_lock", 0)), turns)
	else:
		status["duel_lock"] = turns
		status["duel_lock_owner"] = owner_id
	bm.status_applied.emit("enemy_%d" % index, "duel_lock", status["duel_lock"])


# ─── 영웅에게 걸기 ───
static func apply_to_hero(bm: Object, hero_id: String, status_type: String, stacks: int) -> void:
	var status: Dictionary = ResourceRules.hero_status_of(bm, hero_id)
	match status_type:
		"poison":
			_add_poison(status, stacks)
		"counter_pending":
			# 카운터 준비 — 중첩 X (binary). 항상 1 로 set.
			status[status_type] = 1
		_:
			status[status_type] = status.get(status_type, 0) + stacks
	bm.status_applied.emit(hero_id, status_type, stacks)


# ─── 도발 ───
# - 같은 source (이미 그 시전자가 도발 중) → 지속 시간 합산 (스택 누적)
# - 다른 source 또는 신규 → 덮어쓰기 (max 가 아니라 value 로 강제 갱신) + source 교체
static func taunt_enemy(bm: Object, index: int, turns: int, hero_id: String) -> void:
	if index >= 0 and index < bm._enemy_status.size():
		_taunt(bm._enemy_status[index], turns, hero_id)
		bm.status_applied.emit(
				"enemy_%d" % index, "taunt", bm._enemy_status[index]["taunt"]
		)


static func taunt_hero(bm: Object, hero_id: String, turns: int, enemy_index: int) -> void:
	var status: Dictionary = ResourceRules.hero_status_of(bm, hero_id)
	_taunt(status, turns, enemy_index)
	bm.status_applied.emit(hero_id, "taunt", status["taunt"])


# ─── 속도 ───
# 고쳐 쓸 수 있는 속도 항목 배열. 없으면 만든다.
static func speed_entries(status: Dictionary, key: String) -> Array:
	if typeof(status.get(key)) != TYPE_ARRAY:
		status[key] = []
	return status[key]


# 항목을 하나 쌓고 차례 큐를 맞춘다. status_applied 는 부르는 쪽이 보낸다.
static func add_speed_entry(
		bm: Object, actor_id: String, status: Dictionary, key: String, value: int, turns: int
) -> void:
	var old_speed: int = TurnQueue.actor_speed(bm, actor_id)
	speed_entries(status, key).append({"value": value, "dur": turns})
	TurnQueue.adjust_for_speed_change(bm, actor_id, old_speed)


# 속도 버프 — speed_bonus 스택 추가 + 턴 큐 갱신 + status_applied(상태 아이콘). 시너지·릴릭 공용.
static func add_hero_speed(bm: Object, hero_id: String, value: int, turns: int) -> void:
	add_speed_entry(
			bm, TurnQueue.hero_actor(hero_id), ResourceRules.hero_status_of(bm, hero_id),
			"speed_bonus", value, turns
	)
	bm.status_applied.emit(hero_id, "speed_bonus", value)


# ─── 차례마다 줄이기 ───
# 하나 줄인다. 줄일 것이 있었으면 true.
static func count_down(status: Dictionary, key: String) -> bool:
	if status.get(key, 0) <= 0:
		return false
	status[key] -= 1
	return true


# 도발을 하나 줄이고, 0 이 되면 시전자 기록도 지운다 (lock 해제). 풀렸으면 true.
static func count_down_taunt(status: Dictionary) -> bool:
	if not count_down(status, "taunt") or status["taunt"] > 0:
		return false
	return status.erase("taunt_source")


# 영웅 차례 끝. 줄인 것이 있었으면 true.
static func decay_hero(status: Dictionary) -> bool:
	var decayed: bool = status.get("taunt", 0) > 0
	count_down_taunt(status)
	for key: String in ["weak", "vulnerable", "silence"]:
		decayed = count_down(status, key) or decayed
	return decay_speed(status) or decayed


# 속도 항목의 dur 을 하나씩 줄이고 끝난 것을 뺀다. 줄일 것이 있었으면 true.
static func decay_speed(status: Dictionary) -> bool:
	var had_any: bool = false
	for key: String in SPEED_KEYS:
		var entries: Array = status.get(key, [])
		if entries.is_empty():
			continue
		had_any = true
		var kept: Array = []
		for entry: Dictionary in entries:
			var left: int = int(entry.get("dur", 0)) - 1
			if entry.get("dur", 0) == PERMANENT:
				kept.append(entry)
			elif entry.get("skip_current_end", false):
				entry.erase("skip_current_end")
				kept.append(entry)
			elif left > 0:
				kept.append({"value": int(entry.get("value", 0)), "dur": left})
		status[key] = kept
	return had_any


# ─── 상태 읽기 ───
static func is_poisoned(status: Dictionary) -> bool:
	return status.get("poison_dmg", 0) > 0 and status.get("poison_dur", 0) > 0


static func in_duel_with(status: Dictionary, hero_id: String) -> bool:
	return status.get("duel_lock", 0) > 0 and status.get("duel_lock_owner", "") == hero_id


# 걸린 디버프 종류 수 (약화·취약·독·매혹)
static func debuff_kinds(status: Dictionary) -> int:
	var kinds: int = 1 if is_poisoned(status) else 0
	for key: String in ["weak", "vulnerable", "charm"]:
		if status.get(key, 0) > 0:
			kinds += 1
	return kinds


# FORM_SWITCH: 지금 자세의 turn_modes 번호 (자세가 없는 적은 -1).
# 관습: turn_modes[0] = defense (받는 피해 50%), 그 뒤 = offense (주는 피해 1.5배)
static func form_index(bm: Object, index: int) -> int:
	if index < 0 or index >= bm._enemy_status.size():
		return -1
	if list_of(bm._enemies[index], "turn_modes").is_empty():
		return -1
	return bm._enemy_status[index].get("current_mode_index", 0)


# 적이 주는 피해에 붙는 %: weak −25%, FORM_SWITCH offense +50%
static func enemy_outgoing_pct(bm: Object, index: int) -> float:
	var pct: float = 0.0
	if bm._enemy_status[index].get("weak", 0) > 0:
		pct -= 0.25
	if form_index(bm, index) > 0:
		pct += 0.5
	return pct


# 데이터에 그 배열이 없으면 빈 배열
static func list_of(data: Resource, key: String) -> Array:
	var value: Variant = data.get(key)
	return value if value != null else []


# ─── 지우기 ───
# 내가 건 표식을 뗀다. 있었으면 true.
static func erase_mark(bm: Object, index: int, hero_id: String) -> bool:
	var marks: Array = bm._enemy_status[index].get("marked_by", []).duplicate()
	if hero_id not in marks:
		return false
	marks.erase(hero_id)
	bm._enemy_status[index]["marked_by"] = marks
	bm.status_applied.emit("enemy_%d" % index, "marked_by", marks.size())
	return true


# 영웅 상태 하나 지우기. amount > 0 이면 그만큼만 줄인다(병사 일부 지우기).
# 방어는 _hero_status 가 아니라 _hero_block 에 있다.
static func dispel_hero_key(bm: Object, hero_id: String, key: String, amount: int) -> void:
	var status: Dictionary = bm._hero_status.get(hero_id, {})
	if key == "block":
		if status.has("block"):
			status["block"] = 0  # 예전 경로로 상태에 들어간 방어도 함께 지운다
		var block: int = bm._hero_block.get(hero_id, 0)
		if block > 0:
			bm._hero_block[hero_id] = maxi(0, block - amount) if amount > 0 else 0
			bm.status_applied.emit(hero_id, "block", bm._hero_block[hero_id])
		return
	if int(status.get(key, 0)) <= 0:
		return
	var left: int = maxi(0, int(status[key]) - amount) if amount > 0 else 0
	status[key] = left
	ResourceRules.emit_status_drop(bm, hero_id, key, left)


# 엘리트 자기 정화 — 독·약화/취약·표식처럼 영웅이 쌓은 적 상태를 지운다.
static func cleanse_enemy(bm: Object, index: int, keys: Array) -> void:
	if index < 0 or index >= bm._enemy_status.size():
		return
	var status: Dictionary = bm._enemy_status[index]
	for key: String in keys:
		if status.has(key):
			status[key] = [] if typeof(status[key]) == TYPE_ARRAY else 0
			bm.status_applied.emit("enemy_%d" % index, key, 0)


# 적 사망 시 그 적이 부여한 영웅 status 정리 (taunt_source, marked_by).
# enemy_died.emit 전에 호출 — UI 가 갱신된 status 를 읽도록.
static func forget_enemy(bm: Object, index: int) -> void:
	for hero_id: String in bm._hero_status.keys():
		_forget_source(bm, hero_id, bm._hero_status[hero_id], index, -1)


# 영웅 사망 시 그 영웅이 부여한 적 status 정리 (taunt_source, marked_by).
# 영웅이 부여한 도발은 그 영웅이 죽으면 강제 타겟이 없어지므로 해제.
# 마킹도 같이 — 그 영웅이 부여한 마크는 영웅 사망 시 의미 없음.
static func forget_hero(bm: Object, hero_id: String) -> void:
	for i: int in range(bm._enemy_status.size()):
		_forget_source(bm, "enemy_%d" % i, bm._enemy_status[i], hero_id, "")


static func _forget_source(
		bm: Object, target: String, status: Dictionary, source: Variant, no_source: Variant
) -> void:
	if status.get("taunt_source", no_source) == source:
		status["taunt"] = 0
		status.erase("taunt_source")
		bm.status_applied.emit(target, "taunt", 0)
	# 다른 쪽이 부여한 마크는 유지
	var marked: Array = status.get("marked_by", [])
	if marked.has(source):
		marked.erase(source)
		status["marked_by"] = marked
		bm.status_applied.emit(target, "marked_by", marked.size())


static func _add_poison(status: Dictionary, stacks: int) -> void:
	status["poison_dmg"] = status.get("poison_dmg", 0) + stacks
	status["poison_dur"] = POISON_TURNS


static func _taunt(status: Dictionary, turns: int, source: Variant) -> void:
	var current: int = status.get("taunt", 0)
	if current > 0 and status.get("taunt_source") == source:
		status["taunt"] = current + turns
	else:
		status["taunt"] = turns
		status["taunt_source"] = source
