extends RefCounted
# 피해와 회복을 실제로 넣는 규칙: 방어로 막고, 체력을 깎고, 딸린 효과와 죽음을 처리한다.

const RelicRes = preload("res://resources/relic_resource.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const SignatureSys = preload("res://autoload/enemy_signature_system.gd")
const DamageContext = preload("res://autoload/battle/damage_context.gd")
const MechanicState = preload("res://autoload/battle/mechanic_state.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const SynergyRules = preload("res://autoload/battle/synergy_rules.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")

# 치명타 — 기본 확률 5%, 마킹(marked_by) 시 +30% (총 35%), 발동 시 데미지 ×2
const CRIT_BASE_RATE: float = 0.05
const CRIT_MARK_BONUS: float = 0.30
const CRIT_MULTIPLIER: float = 2.0


# ─── 치명타 ───
# 반환: {crit_mult: float, is_crit: bool}
static func roll_crit(
		bm: Object, enemy_index: int, has_mark: bool, attacker: String
) -> Dictionary:
	if bm.tutorial_active:
		return _crit_result(false)
	# 초원의 결투사는 확률이 아닌 확정 규칙이라 테스트의 치명타 끄기보다 먼저 판정한다.
	var is_crit: bool = SynergyRules.steppe_duel_crit(bm, enemy_index, attacker)
	if not is_crit:
		if bm._test_disable_crit:
			return _crit_result(false)
		var certain: bool = SynergyRules.crit_is_certain(bm, enemy_index)
		is_crit = randf() < (1.0 if certain else _crit_rate(has_mark))
	if is_crit:
		SynergyRules.on_crit(bm, enemy_index)
	return _crit_result(is_crit)


# 적 공격 전용 치명타 굴림. 아군 시너지(독날·초원의 결투사·신의 원정) 적용 안 함.
static func roll_enemy_crit(bm: Object, has_mark: bool) -> Dictionary:
	if bm._test_disable_crit or bm.tutorial_active:
		return _crit_result(false)
	return _crit_result(randf() < _crit_rate(has_mark))


# ─── 적이 받는 피해 ───
static func deal_to_enemy(
		bm: Object, index: int, incoming: float, damage_type: String, is_crit: bool,
		source_owner: String
) -> void:
	if not bm._enemy_alive[index]:
		return
	var source_hero: String = bm._mech_source_of(source_owner)
	var ctx := DamageContext.new()
	ctx.base = incoming
	if _enemy_ignores_hit(bm, index, ctx, damage_type, is_crit, source_hero):
		bm.enemy_damaged.emit(index, 0, damage_type, false)
		return
	_add_enemy_modifiers(bm, index, ctx, damage_type, source_owner)
	var amount: int = ctx.rounded()
	var absorbed: int = mini(bm._enemy_block[index], amount)
	bm._enemy_block[index] -= absorbed
	amount -= absorbed
	var hp_lost: int = mini(amount, bm._enemy_hp[index])
	bm._enemy_hp[index] = maxi(0, bm._enemy_hp[index] - amount)
	bm.enemy_damaged.emit(index, amount, damage_type, is_crit)
	if amount > 0:
		_count_enemy_damage(bm, index, amount)
		SignatureSys.on_enemy_damaged(bm, index, amount)
		MechanicState.after_damage(
				bm, index, amount, hp_lost, damage_type, source_hero, false
		)
	_apply_thorns(bm, index)
	if _is_felled(bm, index, source_hero):
		bm._kills_this_card += 1
		_defeat_enemy(bm, index, source_hero)
		PowerRules.on_enemy_killed(bm, source_owner)
		var killer: String = source_owner
		if killer == "":
			killer = bm.get_current_hero_id()
		SynergyRules.on_enemy_killed(bm, killer)
	bm._check_phase_transition(index)
	bm._check_win_condition()


# 본인 차례 시작의 독 (영웅이 건 것)
static func tick_enemy_poison(bm: Object, index: int) -> void:
	var status: Dictionary = bm._enemy_status[index]
	if not StatusRules.is_poisoned(status):
		return
	var amount: int = status["poison_dmg"]
	var turns: int = status["poison_dur"]
	if PowerRules.consume_double_next_damage(bm):
		amount *= 2
	var hp_lost: int = mini(amount, bm._enemy_hp[index])
	bm._enemy_hp[index] = maxi(0, bm._enemy_hp[index] - amount)
	bm.enemy_damaged.emit(index, amount, "poison", false)
	bm.poison_tick_applied.emit("enemy_%d" % index, amount)
	SignatureSys.on_enemy_damaged(bm, index, amount)
	var poisoner: String = bm._mech_ledger_of(index).get("poison_owner", "")
	MechanicState.after_damage(bm, index, amount, hp_lost, "poison", poisoner, true)
	_shorten_poison(status, turns)
	if _is_felled(bm, index, poisoner):
		_defeat_enemy(bm, index, poisoner)
		bm._check_win_condition()


# 체력이 문턱 아래로 내려간 적을 다음 단계로 넘긴다.
static func check_phase(bm: Object, index: int) -> void:
	if not bm._enemy_alive[index]:
		return
	var enemy: Resource = bm._enemies[index]
	var phase: int = bm._enemy_phase[index]
	if phase >= enemy.phase_thresholds.size():
		return
	if float(bm._enemy_hp[index]) / float(enemy.max_hp) > enemy.phase_thresholds[phase]:
		return
	bm._enemy_phase[index] += 1
	bm._enemy_intent_index[index] = 0
	bm.boss_phase_changed.emit(index, bm._enemy_phase[index])
	var heal_ratios: Array = StatusRules.list_of(enemy, "phase_heal_ratios")
	if phase < heal_ratios.size() and heal_ratios[phase] > 0.0:
		bm._enemy_hp[index] = int(enemy.max_hp * heal_ratios[phase])
		# UI 갱신만 — enemy_damaged 는 데미지 popup 트리거하므로 사용 X.
		bm.pending_damage_changed.emit(index)
	# Phase 전환 시 자동 status 부여 (광폭화·디스트레스 등)
	var phase_buffs: Array = StatusRules.list_of(enemy, "phase_buffs")
	if phase < phase_buffs.size():
		for buff: Dictionary in phase_buffs[phase]:
			var status_type: String = buff.get("status", "")
			var value: int = int(buff.get("value", 0))
			bm._apply_status_to_enemy(index, status_type, value)
			# 자동 BUFF VFX 트리거 — battle_scene 이 받아 warrior_buff 등 spawn
			bm.passive_buff_applied.emit(index, status_type, value)


# ─── 영웅이 받는 피해 ───
# leave_alive: 취약 같은 배율이 붙은 뒤에도 영웅 체력을 1 아래로 내리지 않는다 (인과응보용).
static func deal_to_hero(
		bm: Object, hero_id: String, incoming: float, damage_type: String, is_crit: bool,
		from_enemy: int, action_block: Dictionary, leave_alive: bool
) -> void:
	if bm.debug_hero_invincible:
		return
	if bm.team_mgr == null or not bm.team_mgr.is_alive(hero_id):
		return
	var by_enemy: bool = from_enemy >= 0 and from_enemy < bm._enemies.size()
	var ctx: DamageContext = _hero_context(
			bm, hero_id, incoming, damage_type, is_crit, from_enemy
	)
	var countered: bool = (
			by_enemy and bm._hero_status.get(hero_id, {}).get("counter_pending", 0) > 0
	)
	# counter_pending: 다음 받는 공격을 반감하고 그대로 되돌려준다. 1회 소멸
	if countered:
		ctx.mitigation.append(0.5)
	var amount: int = ctx.rounded()
	if countered:
		_reflect(bm, hero_id, from_enemy, ctx, damage_type)
	if by_enemy:
		SynergyRules.on_hero_hit(bm, hero_id, from_enemy)
	var absorbed: int = _absorb_with_block(bm, hero_id, amount, action_block)
	amount -= absorbed
	if leave_alive:
		amount = clampi(amount, 0, bm.team_mgr.get_current_hp(hero_id) - 1)
	if amount > 0:
		bm.damage_taken_this_battle += amount
		bm.team_mgr.take_damage(hero_id, amount)
		bm._trigger_relics(
				RelicRes.TriggerType.ON_HERO_DAMAGED, {"hero_id": hero_id, "amount": amount}
		)
	if bm._mech_hooks.has(&"hero_damaged"):
		Mechanics.fire_all(bm, &"hero_damaged", {
			"hero_id": hero_id, "amount": amount, "absorbed": absorbed,
			"damage_type": damage_type, "from_enemy": from_enemy,
		})
	bm.hero_damaged.emit(hero_id, amount, damage_type, is_crit)
	if by_enemy and absorbed > 0 and amount == 0 and not bm._full_block_counter_fired:
		PowerRules.on_full_block(bm, from_enemy)
	# 영웅 사망 시 보유 토큰 전멸
	if not bm.team_mgr.is_alive(hero_id) and bm._hero_status.has(hero_id):
		bm._hero_status[hero_id]["tokens"] = 0
		bm.status_applied.emit(hero_id, "tokens", 0)
	bm._check_lose_condition()


static func tick_hero_poison(bm: Object, hero_id: String) -> void:
	if bm.debug_hero_invincible:
		return
	if not StatusRules.is_poisoned(bm._hero_status.get(hero_id, {})):
		return
	var amount: int = bm._hero_status[hero_id]["poison_dmg"]
	var turns: int = bm._hero_status[hero_id]["poison_dur"]
	bm.team_mgr.take_damage(hero_id, amount)
	# 데미지 popup 표시용 — battle_scene._on_hero_damaged 가 popup·VFX 처리 (tick_enemy_poison 대칭)
	bm.hero_damaged.emit(hero_id, amount, "poison", false)
	bm.poison_tick_applied.emit(hero_id, amount)
	_shorten_poison(bm._hero_status[hero_id], turns)
	bm._check_lose_condition()


# heal 시 heal_block status 가 있으면 차단 (Dualliste Inverted 영감).
# 반환: 실제 회복 적용 여부 (true) / 차단 (false).
static func heal_hero(bm: Object, hero_id: String, amount: int) -> bool:
	if bm._hero_status.get(hero_id, {}).get("heal_block", 0) > 0 or bm.team_mgr == null:
		return false
	var before: int = bm.team_mgr.get_current_hp(hero_id)
	bm.team_mgr.heal(hero_id, amount)
	var healed: int = bm.team_mgr.get_current_hp(hero_id) - before
	bm._team_healed_turn += healed
	bm._team_healed_battle += healed
	if amount > healed and bm.team_mgr.is_alive(hero_id):
		PowerRules.on_overheal(bm, hero_id, amount - healed)
	SynergyRules.on_heal(bm, hero_id, amount, healed)
	return true


# ─── 내부 ───
static func _crit_rate(has_mark: bool) -> float:
	return CRIT_BASE_RATE + (CRIT_MARK_BONUS if has_mark else 0.0)


static func _crit_result(is_crit: bool) -> Dictionary:
	return {"crit_mult": CRIT_MULTIPLIER if is_crit else 1.0, "is_crit": is_crit}


# T3-WARD: invuln 활성화 시 데미지 무시. 장치도 피해를 취소할 수 있다.
# double_next_damage 를 소진하기 전에 본다.
static func _enemy_ignores_hit(
		bm: Object, index: int, ctx: DamageContext, damage_type: String, is_crit: bool,
		source_hero: String
) -> bool:
	if bm._enemy_status[index].get("invuln", 0) > 0:
		return true
	if not bm._mech_hooks.has(&"enemy_incoming"):
		return false
	var event: Dictionary = {
		"ctx": ctx, "damage_type": damage_type, "source_hero": source_hero,
		"is_crit": is_crit, "card": bm._mech_card_ctx, "cancel": false,
	}
	Mechanics.fire_owner(bm, &"enemy_incoming", index, event)
	return event["cancel"]


static func _add_enemy_modifiers(
		bm: Object, index: int, ctx: DamageContext, damage_type: String, source_owner: String
) -> void:
	var status: Dictionary = bm._enemy_status[index]
	# double_next_damage: 플래그를 소진하고 ×2 는 ctx 가 담당
	if PowerRules.consume_double_next_damage(bm):
		ctx.dnd_mult = 2.0
	if status.get("vulnerable", 0) > 0:
		ctx.in_pct += 0.5
		PowerRules.on_vulnerable_hit(bm, source_owner)
	# Fate Duel: only its caster gains the bonus against the marked enemy.
	# Most card damage calls omit source_owner, so use the active hero turn as the
	# authoritative owner for normal play while retaining explicit-source callers.
	var duelist: String = source_owner if source_owner != "" else bm.get_current_hero_id()
	if StatusRules.in_duel_with(status, duelist):
		ctx.in_pct += 0.5
	if bm._is_enemy_in_defense_mode(index):
		ctx.mitigation.append(0.5)
	# dynamic_resistance (Kunino Quad-Converge 영감) — current_weakness 와 damage_type 불일치 시 0.2배
	var weakness: String = status.get("current_weakness", "")
	if weakness != "" and damage_type != "" and damage_type != weakness:
		ctx.mitigation.append(0.2)


static func _count_enemy_damage(bm: Object, index: int, amount: int) -> void:
	# T3-MIMIC: 플레이어 턴 동안 가한 데미지 누적 (MIMIC 인텐트가 비율로 반사)
	if bm._in_player_turn:
		bm._player_damage_this_turn += amount
	# T3-COUNTER: counter_ratio 설정된 적은 받은 데미지의 N% counter_pool에 누적
	var status: Dictionary = bm._enemy_status[index]
	var ratio: float = status.get("counter_ratio", 0.0)
	if ratio > 0.0:
		status["counter_pool"] = status.get("counter_pool", 0) + int(amount * ratio)


# 가시 — 공격 카드로 맞을 때마다 때린 영웅에게 고정 피해. 영웅 방어가 먼저 막는다.
static func _apply_thorns(bm: Object, index: int) -> void:
	if bm._thorns_attacker == "" or bm._firing_token or index >= bm._enemy_status.size():
		return
	var thorns: int = int(bm._enemy_status[index].get("thorns", 0))
	if thorns <= 0 or bm.team_mgr == null or not bm.team_mgr.is_alive(bm._thorns_attacker):
		return
	bm._deal_damage_to_hero(bm._thorns_attacker, thorns, "thorns")


static func _is_felled(bm: Object, index: int, source_hero: String) -> bool:
	return (
			bm._enemy_hp[index] == 0 and bm._enemy_alive[index]
			and not MechanicState.survives(bm, index, source_hero)
	)


static func _defeat_enemy(bm: Object, index: int, source_hero: String) -> void:
	bm._enemy_alive[index] = false
	TurnQueue.remove(bm, TurnQueue.enemy_actor(index))
	# DEATH-RATTLE: 사망 직후 1회 실행. 자기 자신은 이미 _enemy_alive=false 상태이므로
	# BUFF_ALLY 등 동료 효과는 자신을 제외한 살아있는 동료에게만 적용됨.
	var last_act: Resource = bm._enemies[index].get("death_trigger")
	if last_act != null:
		bm._execute_intent(index, last_act, true)
	# 시그니처 hook: 사망 (불교 인과응보)
	SignatureSys.on_enemy_death(bm, index)
	if bm._mech_hooks.has(&"enemy_death"):
		Mechanics.fire_all(
				bm, &"enemy_death", {"dead": index, "source_hero": source_hero}, index
		)
	StatusRules.forget_enemy(bm, index)
	bm.enemy_died.emit(index)


static func _hero_context(
		bm: Object, hero_id: String, incoming: float, damage_type: String, is_crit: bool,
		from_enemy: int
) -> DamageContext:
	var ctx := DamageContext.new()
	ctx.base = incoming
	if bm._hero_status.get(hero_id, {}).get("vulnerable", 0) > 0:
		ctx.in_pct += 0.5
	# Fate Duel: the marked enemy's damage is amplified only against its duelist.
	if from_enemy >= 0 and from_enemy < bm._enemy_status.size():
		if StatusRules.in_duel_with(bm._enemy_status[from_enemy], hero_id):
			ctx.in_pct += 0.5
	if bm._mech_hooks.has(&"hero_incoming"):
		Mechanics.fire_all(bm, &"hero_incoming", {
			"hero_id": hero_id, "ctx": ctx, "damage_type": damage_type,
			"from_enemy": from_enemy, "is_crit": is_crit,
		})
	return ctx


static func _reflect(
		bm: Object, hero_id: String, from_enemy: int, ctx: DamageContext, damage_type: String
) -> void:
	if bm._enemy_alive[from_enemy]:
		var prev_hint: String = bm._mech_source_hint
		var prev_card: Resource = bm._mech_card_ctx
		bm._mech_source_hint = hero_id  # 반사 피해는 반사한 영웅의 것
		bm._mech_card_ctx = null
		# 반감 전의 피해를 되돌려준다 (vulnerable 은 적용한 뒤)
		var reflected: int = int(ctx.base * (1.0 + ctx.in_pct))
		bm._deal_damage_to_enemy(from_enemy, reflected, damage_type)
		bm._mech_source_hint = prev_hint
		bm._mech_card_ctx = prev_card
	bm._hero_status[hero_id]["counter_pending"] = 0
	bm.status_applied.emit(hero_id, "counter_pending", 0)
	# 반사 피해가 이미 들어갔으므로 베는 연출도 같은 순간에 시작한다
	if bm.is_inside_tree():
		bm.counter_triggered.emit(hero_id, from_enemy, false)


static func _absorb_with_block(
		bm: Object, hero_id: String, amount: int, action_block: Dictionary
) -> int:
	var block: int = bm._hero_block.get(hero_id, 0)
	var absorbed: int = mini(block, amount)
	bm._hero_block[hero_id] = block - absorbed
	# Consume the pre-attack pool first. Reactive Block gained later belongs to
	# the next attack and must not be erased when this action finishes.
	if action_block.has(hero_id):
		action_block[hero_id] = maxi(0, int(action_block[hero_id]) - absorbed)
	return absorbed


# turns: 틱이 시작될 때의 남은 차례 (틱 도중 새로 걸린 독이 있어도 이 값에서 줄인다)
static func _shorten_poison(status: Dictionary, turns: int) -> void:
	if turns > 1:
		status["poison_dur"] = turns - 1
	else:
		status["poison_dmg"] = 0
		status["poison_dur"] = 0
