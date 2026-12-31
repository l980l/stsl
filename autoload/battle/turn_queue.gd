extends RefCounted
# 개체별 차례 큐 (ATB). bm._turn_queue_at: actor_id → 다음 차례까지 남은 값 (작을수록 먼저).
# actor_id 는 "hero:<hero_id>" / "enemy:<index>"

const HERO_PREFIX := "hero:"
const ENEMY_PREFIX := "enemy:"
const DEFAULT_SPEED: int = 50
const MISSING_ENEMY_SPEED: int = 40
const TURN_COST: float = 1000.0  # 한 차례의 비용. 속도로 나눈 만큼 기다린다
const GRADE_SPEED := {1: 53, 2: 65}  # 속도가 안 적힌 적: ELITE / BOSS
const NORMAL_SPEED: int = 45


static func hero_actor(hero_id: String) -> String:
	return HERO_PREFIX + hero_id


static func enemy_actor(index: int) -> String:
	return ENEMY_PREFIX + str(index)


# actor_id 가 가리키는 영웅 (적이거나 비어 있으면 "")
static func hero_of(actor_id: String) -> String:
	return actor_id.trim_prefix(HERO_PREFIX) if actor_id.begins_with(HERO_PREFIX) else ""


# ─── 속도 ───
# 적 유효 speed — EnemyResource.speed (없으면 grade 기반 기본값) + status/power 동적
static func enemy_speed(bm: Object, index: int) -> int:
	if index < 0 or index >= bm._enemies.size():
		return MISSING_ENEMY_SPEED
	var enemy: Resource = bm._enemies[index]
	var base: int = int(enemy.get("speed"))
	if base <= 0:
		base = GRADE_SPEED.get(int(enemy.get("grade")), NORMAL_SPEED)
	var status: Dictionary = {}
	if index < bm._enemy_status.size():
		status = bm._enemy_status[index]
	return _with_bonuses(bm, base, status, "enemy_%d" % index)


static func hero_speed(bm: Object, hero_id: String) -> int:
	if bm.team_mgr == null:
		return DEFAULT_SPEED
	for hero: Resource in bm.team_mgr.heroes:
		if hero.hero_id == hero_id:
			return _with_bonuses(
					bm, int(hero.speed), bm._hero_status.get(hero_id, {}), hero_id
			)
	return DEFAULT_SPEED


# speed_bonus / speed_penalty 인스턴스 배열의 value 합산
static func sum_instances(entries: Array) -> int:
	var total: int = 0
	for entry: Dictionary in entries:
		total += int(entry.get("value", 0))
	return total


static func actor_speed(bm: Object, actor_id: String) -> int:
	if actor_id.begins_with(HERO_PREFIX):
		return bm._hero_effective_speed(actor_id.trim_prefix(HERO_PREFIX))
	if actor_id.begins_with(ENEMY_PREFIX):
		return bm._enemy_effective_speed(int(actor_id.trim_prefix(ENEMY_PREFIX)))
	return DEFAULT_SPEED


# 본인이 모든 생존 적보다 빠른가 — 질주 보상 조건.
static func outpaces_enemies(bm: Object, hero_id: String) -> bool:
	var speed: int = bm._hero_effective_speed(hero_id)
	for i: int in range(bm._enemies.size()):
		if bm._enemy_alive[i] and bm._enemy_effective_speed(i) >= speed:
			return false
	return true


# ─── 큐 ───
# 초기 큐 — 모든 생존 액터의 next_at = 1000 / speed
static func initialize(bm: Object) -> void:
	bm._turn_queue_at.clear()
	bm._current_actor_id = ""
	if bm.team_mgr != null:
		for hero: Resource in bm.team_mgr.heroes:
			if bm.team_mgr.is_alive(hero.hero_id):
				bm._turn_queue_at[hero_actor(hero.hero_id)] = _cost(int(hero.speed))
	for i: int in range(bm._enemies.size()):
		if bm._enemy_alive[i]:
			bm._turn_queue_at[enemy_actor(i)] = _cost(bm._enemy_effective_speed(i))


# 다음 차례 액터 (가장 작은 값). 동률은 영웅 우선. 비어 있으면 "".
static func next_actor(queue: Dictionary) -> String:
	var best: String = ""
	var best_at: float = INF
	for actor_id: String in queue:
		var at: float = queue[actor_id]
		var hero_wins_tie: bool = (
				at == best_at and best != "" and actor_id.begins_with(HERO_PREFIX)
				and not best.begins_with(HERO_PREFIX)
		)
		if at < best_at or hero_wins_tie:
			best_at = at
			best = actor_id
	return best


# 차례 종료 후 진행 — 모두에서 본인의 값만큼 빼고 본인은 다음 차례 비용으로
static func advance(bm: Object, actor_id: String) -> void:
	if bm._turn_queue_at.has(actor_id):
		_spend_turn(bm, bm._turn_queue_at, actor_id)


static func remove(bm: Object, actor_id: String) -> void:
	bm._turn_queue_at.erase(actor_id)


# 전투 중에 들어온 액터(소환·부활) — 평균값 + 1턴 비용 (즉시 행동 방지)
static func join_late(bm: Object, actor_id: String) -> void:
	var average: float = 0.0
	var count: int = bm._turn_queue_at.size()
	if count > 0:
		for at: float in bm._turn_queue_at.values():
			average += at
		average /= float(count)
	bm._turn_queue_at[actor_id] = average + _cost(actor_speed(bm, actor_id))


# speed 변경 즉시 큐 비율 보정 + UI 갱신 신호.
# 호출 측: speed_bonus/speed_penalty/power.speed_buff 적용 직후, 변경 전 값을 old_speed 로 전달.
static func adjust_for_speed_change(bm: Object, actor_id: String, old_speed: int) -> void:
	var new_speed: int = actor_speed(bm, actor_id)
	if old_speed == new_speed or old_speed <= 0 or new_speed <= 0:
		return
	if bm._turn_queue_at.has(actor_id):
		bm._turn_queue_at[actor_id] = (
				bm._turn_queue_at[actor_id] * float(old_speed) / float(new_speed)
		)
	bm.turn_queue_changed.emit(bm.get_turn_queue_preview())


# UI 미리보기 — 다음 count 차례 시뮬레이션 (실제 큐는 건드리지 않음)
static func preview(bm: Object, count: int) -> Array:
	var queue: Dictionary = bm._turn_queue_at.duplicate()
	var order: Array = []
	for _turn: int in range(count):
		var actor_id: String = next_actor(queue)
		if actor_id == "":
			break
		order.append(actor_id)
		_spend_turn(bm, queue, actor_id)
	return order


static func _spend_turn(bm: Object, queue: Dictionary, actor_id: String) -> void:
	var base: float = queue[actor_id]
	for other: String in queue:
		queue[other] = queue[other] - base
	queue[actor_id] = _cost(actor_speed(bm, actor_id))


static func _cost(speed: int) -> float:
	return TURN_COST / maxi(1, speed)


static func _with_bonuses(bm: Object, base: int, status: Dictionary, power_owner: String) -> int:
	var bonus: int = (
			sum_instances(status.get("speed_bonus", []))
			- sum_instances(status.get("speed_penalty", []))
	)
	var power: Dictionary = bm._active_powers.get("power.speed_buff:" + power_owner, {})
	return maxi(1, base + bonus + int(power.get("value", 0)))
