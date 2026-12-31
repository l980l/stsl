extends RefCounted
# 적 한 마리의 차례: 시작 처리 → 독 → 행동(또는 기절·반함) → 끝 처리.

const IntentRes = preload("res://resources/intent_resource.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const SignatureSys = preload("res://autoload/enemy_signature_system.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")
const VfxSchedule = preload("res://autoload/battle/vfx_schedule.gd")

const TIME_LIMIT_STRENGTH: int = 5
const STUN_POPUP_TIME: float = 0.9


# legacy=true 면 차례 큐를 건드리지 않는다 (테스트 호환용).
static func run(bm: Object, index: int, legacy: bool) -> void:
	if not bm.is_battle_active or not bm.is_enemy_alive(index):
		return
	if not legacy and not await _open(bm, index):
		return
	_grow_over_time(bm, index)
	if not await _run_start_hooks(bm, index, legacy):
		return
	_decay_at_start(bm._enemy_status[index])
	if not await _suffer_poison(bm, index, legacy):
		return
	var acted: bool = await _act(bm, index)  # 기절·반함으로 넘긴 차례는 false
	if index < bm._enemy_status.size():
		_decay_at_end(bm, index, acted)
	if not legacy:
		_close(bm, bm.is_battle_active)


static func _open(bm: Object, index: int) -> bool:
	bm._current_actor_id = TurnQueue.enemy_actor(index)
	bm._in_player_turn = false  # MIMIC 트래커 게이트 종료
	bm.enemy_turn_started.emit()
	bm.turn_started.emit(bm._current_actor_id)
	# 적 차례 시작 인터벌 — 사용자가 적 차례 인식 시간 (영웅 차례보다 짧게 느껴지지 않게 2배)
	await _pause(bm)
	return bm.is_battle_active


static func _close(bm: Object, advance: bool) -> void:
	if advance:
		TurnQueue.advance(bm, bm._current_actor_id)
	bm.turn_ended.emit(bm._current_actor_id)
	bm._current_actor_id = ""


static func _pause(bm: Object) -> void:
	if bm.turn_interval > 0.0:
		var wait: float = bm.turn_interval * 2.0 * bm._turn_interval_mul()
		await bm.get_tree().create_timer(wait).timeout


static func _grow_over_time(bm: Object, index: int) -> void:
	var enemy: Resource = bm._enemies[index]
	# time_limit (Okumura 영감) — turn_count 초과 시 광폭화 strength +5/turn 누적
	var limit: Variant = enemy.get("time_limit_turns")
	if limit != null and int(limit) > 0 and bm.turn_count >= int(limit):
		bm.gain_authored_enemy_strength(index, TIME_LIMIT_STRENGTH, "time_limit")
	# dynamic_resistance (Kunino Quad-Converge 영감) — 매 enemy turn 시작 시 풀에서 1개 픽
	var pool: Array = StatusRules.list_of(enemy, "dynamic_resistance_pool")
	if not pool.is_empty():
		bm._enemy_status[index]["current_weakness"] = pool[randi() % pool.size()]
		bm.status_applied.emit("enemy_%d" % index, "current_weakness", 1)


# 시그니처·장치의 차례 시작 훅. 차례를 이어 갈 수 없으면 false.
static func _run_start_hooks(bm: Object, index: int, legacy: bool) -> bool:
	# 휴브리스 pending 처리, 도교 음양, 일본 결계.
	# emit 된 passive_buff_applied 횟수만큼 VFX impact 대기 — 후속 intent VFX 와 순차 처리
	for _buff: int in range(SignatureSys.on_enemy_turn_start(bm, index)):
		await bm._await_vfx_impact(VfxSchedule.look_delay("power") + 0.5)
		if not bm.is_battle_active:
			return false
	if bm._mech_hooks.has(&"enemy_turn_start") and bm._enemy_alive[index]:
		Mechanics.fire_owner(bm, &"enemy_turn_start", index, {})
		# 장치가 전투를 끝냈거나 이 적을 내보냈다 (도망·자폭)
		if not bm.is_battle_active or not bm._enemy_alive[index]:
			if not legacy:
				_close(bm, true)
			return false
	return true


# vulnerable: 자기 턴 시작 시 -1 (즉시 본인 행동에 영향 없음 — 표준 디버프 decay)
static func _decay_at_start(status: Dictionary) -> void:
	StatusRules.count_down(status, "vulnerable")
	StatusRules.decay_speed(status)


# 본인 poison tick (영웅이 가한 독 — 본인 차례 시작 시 발동). 쓰러졌으면 false.
static func _suffer_poison(bm: Object, index: int, legacy: bool) -> bool:
	if not StatusRules.is_poisoned(bm._enemy_status[index]):
		return true
	bm._tick_enemy_poison(index)
	# 독 적용 후 인터벌 — 공격과 분리해서 인식 시간 (2x — 독 데미지 popup 시각 확인 시간)
	if not legacy:
		await _pause(bm)
	if bm._enemy_alive[index]:
		return true
	if not legacy:
		_close(bm, true)
	return false


# 행동했으면 true. 반한 적은 동료를 치고, 기절한 적은 쉰다.
static func _act(bm: Object, index: int) -> bool:
	var status: Dictionary = bm._enemy_status[index]
	# T3-WARD: invuln 카운트 매 턴 감소 (만료 시 0)
	StatusRules.count_down(status, "invuln")
	if status.get("charm", 0) >= StatusRules.charm_threshold(bm, index):
		StatusRules.enthrall(bm, index, false)
	if status.get("enthrall", 0) > 0:
		_attack_ally(bm, index)
		return false
	if status.get("stun", 0) > 0:
		await _skip_stunned(bm, index)
		return false
	if not await _play_intent(bm, index):
		return false
	# double_action (Renoir/Izanami Enrage 영감) — 적이 같은 turn 안 한 번 더 행동.
	# 매 사용 시 1 decrement. 적 사망 시 skip.
	if bm.is_enemy_alive(index) and bm._enemy_status[index].get("double_action", 0) > 0:
		bm._enemy_status[index]["double_action"] -= 1
		await _play_intent(bm, index)
	return true


static func _attack_ally(bm: Object, index: int) -> void:
	var status: Dictionary = bm._enemy_status[index]
	status["enthrall"] -= 1
	ResourceRules.emit_status_drop(bm, "enemy_%d" % index, "enthrall", status["enthrall"])
	var others: Array = Targeting.living_enemies(bm)
	others.erase(index)
	if not others.is_empty():
		var target: int = others[randi() % others.size()]
		var pattern: Array = bm._get_active_pattern(index)
		if not pattern.is_empty():
			var intent: Resource = pattern[bm._enemy_intent_index[index]]
			if intent.action_type == IntentRes.ActionType.ATTACK:
				var prev_hint: String = bm._mech_source_hint
				# 매혹된 적의 공격은 어느 영웅의 피해도 아니다
				bm._mech_source_hint = bm.MECH_NO_SOURCE
				bm._deal_damage_to_enemy(target, intent.value)
				bm._mech_source_hint = prev_hint
	_advance_pattern(bm, index, bm._get_active_pattern(index))


# 스턴 — 이번 turn skip + stun -1. intent advance 도 차단.
static func _skip_stunned(bm: Object, index: int) -> void:
	var status: Dictionary = bm._enemy_status[index]
	status["stun"] -= 1
	var left: int = status["stun"]
	ResourceRules.emit_status_drop(bm, "enemy_%d" % index, "stun", left)
	# STUN popup 페이드 시간만큼 대기 (남은 스턴이 있을 때만 popup 표시됨)
	if left > 0:
		await bm.get_tree().create_timer(STUN_POPUP_TIME).timeout


# 지금 패턴의 행동 하나를 하고 다음 행동으로 넘어간다. 패턴이 없으면 false.
static func _play_intent(bm: Object, index: int) -> bool:
	var pattern: Array = bm._get_active_pattern(index)
	if pattern.is_empty():
		return false
	bm._vfx_caster = index  # 이 적이 공격자 — lightning 등 빔 VFX 시전자 좌표용
	await bm._execute_intent(index, pattern[bm._enemy_intent_index[index]])
	bm._vfx_caster = null
	# CHARGE_UP 진행 중이면 같은 intent 유지 (advance 차단)
	if (
			index < bm._enemy_status.size()
			and bm._enemy_status[index].get("_charge_block_advance", false)
	):
		bm._enemy_status[index].erase("_charge_block_advance")
	else:
		_advance_pattern(bm, index, pattern)
	return true


static func _advance_pattern(bm: Object, index: int, pattern: Array) -> void:
	if not pattern.is_empty():
		bm._enemy_intent_index[index] = (bm._enemy_intent_index[index] + 1) % pattern.size()


# 적 turn 종료 시 weak·도발·결투 decay — 부여 시점부터 N turn 유지 보장 (시작 decay 대신).
static func _decay_at_end(bm: Object, index: int, acted: bool) -> void:
	if (
			bm._mech_hooks.has(&"enemy_turn_end") and bm.is_battle_active
			and bm._enemy_alive[index]
	):
		Mechanics.fire_owner(bm, &"enemy_turn_end", index, {"acted": acted})
	bm._mech_ledger_of(index)["round"] = {}
	var status: Dictionary = bm._enemy_status[index]
	StatusRules.count_down(status, "weak")
	if StatusRules.count_down_taunt(status):
		bm.status_applied.emit("enemy_%d" % index, "taunt", 0)
	if StatusRules.count_down(status, "duel_lock"):
		if status["duel_lock"] <= 0:
			status.erase("duel_lock_owner")
		bm.status_applied.emit("enemy_%d" % index, "duel_lock", status["duel_lock"])
