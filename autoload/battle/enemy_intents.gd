extends RefCounted
# 적의 행동(IntentResource) 하나를 실행한다. 행동 종류마다 처리 함수가 하나씩 있다:
# (bm, cast: Cast) -> void. 새 행동은 _handlers 표에 한 줄을 더하면 된다.

const IntentRes = preload("res://resources/intent_resource.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const SignatureSys = preload("res://autoload/enemy_signature_system.gd")
const InteractionSys = preload("res://autoload/enemy_interaction_system.gd")
const EliteCounters = preload("res://resources/enemies/elite_counters.gd")
const DamageContext = preload("res://autoload/battle/damage_context.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")
const VfxSchedule = preload("res://autoload/battle/vfx_schedule.gd")

# 연출이 뜨기 전에 노릴 영웅을 정해 두는 행동 → 고를 때 쓰는 행동 종류 (도발이 통하는지를 가른다)
const AIMED_AS := {
	IntentRes.ActionType.ATTACK: IntentRes.ActionType.ATTACK,
	IntentRes.ActionType.DEBUFF: IntentRes.ActionType.DEBUFF,
	IntentRes.ActionType.MARK_TARGET: IntentRes.ActionType.MARK_TARGET,
	IntentRes.ActionType.MIMIC: IntentRes.ActionType.ATTACK,
	IntentRes.ActionType.DISPEL: IntentRes.ActionType.DEBUFF,
}
const ALLY_ACTIONS := [IntentRes.ActionType.HEAL_ALLY, IntentRes.ActionType.BUFF_ALLY]
const DEFAULT_DISPEL := ["strength", "block"]
const DEFAULT_AFFINITIES := ["holy_fire", "holy_strike", "holy_arrow", "holy_slash"]
# SPECIAL 자기 정화 → 지우는 상태
const CLEANSES := {
	"cleanse_poison": ["poison_dmg", "poison_dur"],
	"cleanse_debuff": ["weak", "vulnerable"],
	"cleanse_marks": ["marked_by"],
}

# 표에 없는 PREPARE 는 준비 턴 — 아무 효과 없음
static var _handlers: Dictionary = {
	IntentRes.ActionType.ATTACK: _attack,
	IntentRes.ActionType.BUFF: _buff,
	IntentRes.ActionType.DEBUFF: _debuff,
	IntentRes.ActionType.SPECIAL: _special,
	IntentRes.ActionType.CHARGE_UP: _charge_up,
	IntentRes.ActionType.HEAL_ALLY: _heal_ally,
	IntentRes.ActionType.BUFF_ALLY: _buff_ally,
	IntentRes.ActionType.COUNTER_PREPARE: _counter_prepare,
	IntentRes.ActionType.MARK_TARGET: _mark_target,
	IntentRes.ActionType.SACRIFICE: _sacrifice,
	IntentRes.ActionType.WARD: _ward,
	IntentRes.ActionType.SUMMON: _summon,
	IntentRes.ActionType.MIMIC: _mimic,
	IntentRes.ActionType.DISPEL: _dispel,
	IntentRes.ActionType.FORM_SWITCH: _form_switch,
	IntentRes.ActionType.CHANGE_AFFINITY: _change_affinity,
	IntentRes.ActionType.INFLICT_WEAKNESS: _inflict_weakness,
}


# 행동 하나를 실행하는 동안의 값.
class Cast extends RefCounted:
	var index: int  # 행동하는 적
	var intent: Resource
	var hero_id: String = ""  # 연출이 뜨기 전에 고른 영웅
	var ally: int = -1  # 연출이 뜨기 전에 고른 동료
	var action_block: Dictionary  # 맞은 영웅 → 이 행동 전에 쌓아 둔 방어 가운데 남은 것

	func hits_all() -> bool:
		return intent.target == IntentRes.TargetType.ALL

	# 노릴 영웅. 미리 고른 영웅이 그 사이에 쓰러졌으면 다시 고른다.
	func hero(bm: Object, aimed_as: int) -> String:
		if hero_id == "" or (bm.team_mgr and not bm.team_mgr.is_alive(hero_id)):
			return bm._pick_hero_target(intent.target, index, aimed_as)
		return hero_id

	# ALL 이면 생존 영웅 모두, 아니면 노린 영웅 하나
	func heroes(bm: Object, aimed_as: int) -> Array:
		if hits_all():
			if not bm.team_mgr:
				return []
			return bm.team_mgr.get_living_heroes().map(
					func(h: Resource) -> String: return h.hero_id
			)
		var picked: String = hero(bm, aimed_as)
		return [picked] if picked != "" else []


# dying: 죽으면서 쓰는 마지막 행동. 이미 죽었어도 취소하지 않는다.
static func execute(
		bm: Object, index: int, intent: Resource, action_block: Dictionary, dying: bool
) -> void:
	if bm._mech_is_gone(index):
		return  # 장치가 이미 내보낸 적 — 남은 충전 행동을 이어 가지 않는다
	if bm._mech_hooks.has(&"before_intent"):
		var event: Dictionary = {"intent": intent}
		var handled: bool = Mechanics.fire_owner(bm, &"before_intent", index, event)
		if handled or bm._mech_is_gone(index):
			return
		intent = event["intent"]  # 장치가 다른 행동으로 바꿔 넣을 수 있다
	var cast := Cast.new()
	cast.index = index
	cast.intent = intent
	cast.action_block = action_block
	if not await _show(bm, cast, dying):
		return
	if _handlers.has(intent.action_type):
		await _handlers[intent.action_type].call(bm, cast)


# 대상을 고르고 연출을 띄운 뒤 터질 때까지 기다린다. 그 사이 행동할 수 없게 됐으면 false.
static func _show(bm: Object, cast: Cast, dying: bool) -> bool:
	_aim(bm, cast)
	# 동료에게 거는 행동은 "enemy_번호"로 알린다
	var shown_target: String = "enemy_%d" % cast.ally if cast.ally >= 0 else cast.hero_id
	# VFX 차지 시작 — battle_scene 이 받아 caster→target VFX 재생
	bm.motion_wait = 0.0
	bm.intent_vfx_charge_start.emit(cast.index, cast.intent, shown_target)
	var motion: float = bm.motion_wait
	var delay: float = VfxSchedule.intent_delay(bm, cast.intent)
	if delay <= 0.0 and motion <= 0.0:
		return true
	# popup·SFX 동기화: fx.screen_effect 시점까지 대기 (늦으면 delay + 0.5초 뒤 진행)
	if delay > 0.0:
		await bm._await_vfx_impact(delay + motion + 0.5, motion - 0.05)
	else:
		await bm.get_tree().create_timer(motion).timeout
	# 차지 중 전투 종료 / 적 사망 시 데미지 적용 스킵
	if not bm.is_battle_active:
		return false
	var known: bool = cast.index >= 0 and cast.index < bm._enemy_alive.size()
	return dying or not known or bm._enemy_alive[cast.index]


# 단일 타겟 인텐트는 시그널 emit 전에 대상을 미리 결정 — battle_scene 이 정확한 위치에 VFX 표시
static func _aim(bm: Object, cast: Cast) -> void:
	var action: int = cast.intent.action_type
	if not cast.hits_all():
		if AIMED_AS.has(action):
			cast.hero_id = cast.hero(bm, AIMED_AS[action])
		elif (
				action == IntentRes.ActionType.SPECIAL and bm.team_mgr
				and VfxSchedule.special_look(cast.intent.status_type) == "mark"
		):
			# 장치와 같은 기준으로 고른다 (mechanics/doom.gd)
			var hero_ids: Array = Targeting.targetable_heroes(bm).map(
					func(h: Resource) -> String: return h.hero_id
			)
			cast.hero_id = bm._pick_highest_hp(hero_ids)
	if action in ALLY_ACTIONS:
		cast.ally = _pick_ally(bm, cast)


static func _pick_ally(bm: Object, cast: Cast) -> int:
	if cast.intent.target == IntentRes.TargetType.LOWEST_HP:
		return InteractionSys.pick_lowest_hp_ally(bm, cast.index)
	return InteractionSys.pick_random_ally(bm, cast.index)


# 미리 고른 동료가 그 사이에 쓰러졌으면 다시 고른다
static func _living_ally(bm: Object, cast: Cast) -> int:
	return cast.ally if bm.is_enemy_alive(cast.ally) else _pick_ally(bm, cast)


# ─── 공격 ───
static func _attack(bm: Object, cast: Cast) -> void:
	var intent: Resource = cast.intent
	var status: Dictionary = bm._enemy_status[cast.index]
	var ctx := DamageContext.new()
	ctx.base = intent.value
	ctx.flat = status.get("strength", 0)
	# T3-COUNTER: 누적된 counter_pool 가산 후 소진
	var counter_pool: int = status.get("counter_pool", 0)
	if counter_pool > 0:
		ctx.flat += counter_pool
		status["counter_pool"] = 0
		status["counter_ratio"] = 0.0
	ctx.out_pct = StatusRules.enemy_outgoing_pct(bm, cast.index)
	if bm._mech_hooks.has(&"enemy_outgoing"):
		Mechanics.fire_owner(
				bm, &"enemy_outgoing", cast.index,
				{"ctx": ctx, "intent": intent, "preview": false}
		)
	# CHANGE_AFFINITY override — intent.damage_type 대신 current_affinity 사용
	var damage_type: String = bm._resolve_enemy_damage_type(cast.index, intent.damage_type)
	bm.intent_look = intent.look
	var hero_ids: Array = cast.heroes(bm, IntentRes.ActionType.ATTACK)
	for hero_id: String in hero_ids:
		_hit_hero(bm, cast, ctx, hero_id, damage_type)
	var single: String = ""
	if not cast.hits_all() and not hero_ids.is_empty():
		single = hero_ids[0]
		# 시그니처 hook: 적의 단일 타겟 공격 (이집트 저주 누적)
		SignatureSys.on_enemy_attack(bm, cast.index, single)
	bm._trigger_active_powers(
			"enemy_attack", {"enemy_index": cast.index, "target_hero_id": single}
	)
	bm.intent_look = ""


static func _hit_hero(
		bm: Object, cast: Cast, ctx: DamageContext, hero_id: String, damage_type: String
) -> void:
	# 치명타: 영웅 status.marked_by 비어있지 않으면 +30% (마킹한 적 한정 X — 모든 적)
	var marks: Array = bm._hero_status.get(hero_id, {}).get("marked_by", [])
	var has_mark: bool = not marks.is_empty() and not Mechanics.has_flag(bm, "no_mark_crit")
	var crit: Dictionary = bm._roll_crit_enemy(has_mark)
	ctx.crit_mult = crit["crit_mult"]
	_remember_block(bm, cast, hero_id)
	bm._deal_damage_to_hero(
			hero_id, ctx.outgoing(), damage_type, crit["is_crit"], cast.index,
			cast.action_block
	)


static func _remember_block(bm: Object, cast: Cast, hero_id: String) -> void:
	if not cast.action_block.has(hero_id):
		cast.action_block[hero_id] = bm._hero_block.get(hero_id, 0)


# T3-MIMIC: 이전 플레이어 턴 누적 데미지의 N% 반사 (intent.value = 퍼센트, 50 = 50%)
static func _mimic(bm: Object, cast: Cast) -> void:
	var amount: int = int(bm._player_damage_this_turn * (float(cast.intent.value) / 100.0))
	if amount <= 0:
		return
	var hero_id: String = cast.hero(bm, IntentRes.ActionType.ATTACK)
	if hero_id != "":
		_remember_block(bm, cast, hero_id)
		bm._deal_damage_to_hero(
				hero_id, amount, cast.intent.damage_type, false, cast.index, cast.action_block
		)


# N턴 숨고르기. 첫 진입 시 charge_remaining 초기화. 매 적 턴 -1.
# 0 도달 시 payoff_intents 순차 실행 + advance 정상. 그 외엔 advance 차단.
static func _charge_up(bm: Object, cast: Cast) -> void:
	if cast.index >= bm._enemy_status.size():
		return
	var status: Dictionary = bm._enemy_status[cast.index]
	var left: int = status.get("charge_remaining", maxi(1, cast.intent.charge_turns)) - 1
	if left > 0:
		status["charge_remaining"] = left
		status["_charge_block_advance"] = true  # caller 가 advance skip + flag erase
		return
	status.erase("charge_remaining")
	for payoff: Resource in cast.intent.payoff_intents:
		if payoff != null:
			await bm._execute_intent_effects(cast.index, payoff, cast.action_block)


# ─── 자신·동료 ───
static func _buff(bm: Object, cast: Cast) -> void:
	var intent: Resource = cast.intent
	if intent.status_type in ["", "block"]:
		bm._enemy_block[cast.index] += intent.value
	elif intent.status_type in StatusRules.SPEED_KEYS:
		_add_speed(bm, cast, TurnQueue.enemy_actor(cast.index), bm._enemy_status[cast.index])
		bm.status_applied.emit(
				TurnQueue.enemy_actor(cast.index), intent.status_type, intent.value
		)
	else:
		bm._apply_status_to_enemy(cast.index, intent.status_type, intent.value)


# 일정 효과 — value=강도, duration=지속 턴. instance append (누적)
static func _add_speed(
		bm: Object, cast: Cast, actor_id: String, status: Dictionary
) -> void:
	StatusRules.add_speed_entry(
			bm, actor_id, status, cast.intent.status_type, cast.intent.value,
			maxi(1, cast.intent.duration)
	)


# 동료 1명 HP 회복 (target=LOWEST_HP 우선, 그 외 무작위)
static func _heal_ally(bm: Object, cast: Cast) -> void:
	var ally: int = _living_ally(bm, cast)
	if ally >= 0:
		InteractionSys.heal_ally(bm, cast.index, ally, cast.intent.value)


# 동료 1명에게 status 부여 (strength/block/weak 무관 status_type 따름)
static func _buff_ally(bm: Object, cast: Cast) -> void:
	var ally: int = _living_ally(bm, cast)
	if ally >= 0:
		InteractionSys.buff_ally(
				bm, cast.index, ally, cast.intent.status_type, cast.intent.value
		)


# T3-COUNTER: 다음 ATTACK까지 받은 데미지의 N% 누적 (intent.value = 퍼센트, 30 = 30%)
static func _counter_prepare(bm: Object, cast: Cast) -> void:
	bm._enemy_status[cast.index]["counter_ratio"] = float(cast.intent.value) / 100.0
	bm._enemy_status[cast.index]["counter_pool"] = 0


# T3-SACRIFICE: 자기 HP -10×value 깎고 strength +value (intent.value = strength gain)
static func _sacrifice(bm: Object, cast: Cast) -> void:
	var hp_cost: int = cast.intent.small_sacrifice_hp_cost
	if hp_cost < 0:
		hp_cost = cast.intent.value * bm.combat_literal(10)
	bm._enemy_hp[cast.index] = maxi(1, bm._enemy_hp[cast.index] - hp_cost)
	bm._apply_status_to_enemy(cast.index, "strength", cast.intent.value)
	bm.enemy_damaged.emit(cast.index, hp_cost, "", false)


# T3-WARD: N턴(intent.value) 동안 자기 invuln (모든 데미지 무시)
static func _ward(bm: Object, cast: Cast) -> void:
	bm._enemy_status[cast.index]["invuln"] = cast.intent.value


# Form 전환 — turn_modes 순환 (Melancholia Zorba 영감).
# 효과는 보스별 phase_patterns / damage 처리에서 mode 키 참조.
static func _form_switch(bm: Object, cast: Cast) -> void:
	var modes: Array = StatusRules.list_of(bm._enemies[cast.index], "turn_modes")
	if modes.is_empty():
		return
	var status: Dictionary = bm._enemy_status[cast.index]
	var next: int = (status.get("current_mode_index", 0) + 1) % modes.size()
	status["current_mode_index"] = next
	status["current_mode"] = modes[next]
	bm.status_applied.emit("enemy_%d" % cast.index, "form_" + str(modes[next]), 1)


# 자기 공격 damage_type 동적 변경 — Louis Unlock Affinity 영감.
# dynamic_affinity_pool 에서 랜덤 1개 픽. 빈 풀이면 4 기본 속성.
static func _change_affinity(bm: Object, cast: Cast) -> void:
	var pool: Array = StatusRules.list_of(bm._enemies[cast.index], "dynamic_affinity_pool")
	if pool.is_empty():
		pool = DEFAULT_AFFINITIES
	var chosen: String = pool[randi() % pool.size()]
	bm._enemy_status[cast.index]["current_affinity"] = chosen
	bm.status_applied.emit("enemy_%d" % cast.index, "affinity_" + chosen, 1)


# T3-SUMMON: 같은 mythology 의 normals 모듈에서 팩토리 호출, value 마릿수 spawn
# intent.status_type = 팩토리 함수 이름 (예: "scarab")
static func _summon(bm: Object, cast: Cast) -> void:
	var summoner: Resource = bm._enemies[cast.index]
	var factory: String = cast.intent.status_type
	if factory == "" or summoner == null or summoner.mythology == "":
		push_warning("[battle_manager] SUMMON 누락: factory_name 또는 mythology 미설정")
		return
	var myth: String = summoner.mythology
	var module: GDScript = load("res://resources/enemies/%s/%s_normals.gd" % [myth, myth])
	if module == null:
		return
	for _i: int in range(maxi(1, cast.intent.value)):
		if bm._enemies.size() >= bm.MECH_MAX_ENEMIES:
			break  # 화면 자리가 없다(mech_spawn 과 같은 기준). 남은 마리는 부르지 않는다.
		# 장면이 없으면 화면에 회색 상자로 나온다
		var minion: Resource = module.call(factory, summoner.character_scene)
		if minion == null:
			continue
		# 인원 보정을 받은 엘리트의 부하는 같은 비율로 줄여서 들인다.
		EliteCounters.fit_summon(summoner, minion)
		# 소환자가 원하면 부하에게 신화 시그니처를 붙이지 않는다(옥황상제의 천계 사자).
		if summoner.has_meta("plain_summons"):
			minion.signatures_enabled = false
		bm._add_enemy_to_battle(minion)


# ─── 영웅의 상태 ───
static func _debuff(bm: Object, cast: Cast) -> void:
	var status_type: String = cast.intent.status_type
	for hero_id: String in cast.heroes(bm, IntentRes.ActionType.DEBUFF):
		if status_type in StatusRules.SPEED_KEYS:
			var status: Dictionary = ResourceRules.hero_status_of(bm, hero_id)
			_add_speed(bm, cast, TurnQueue.hero_actor(hero_id), status)
			bm.status_applied.emit(hero_id, status_type, cast.intent.value)
		elif status_type == "taunt" and not cast.hits_all():
			# 적 부여 도발 — 같은 적 추가 부여 시 누적, 다른 적이면 덮어쓰기.
			StatusRules.taunt_hero(bm, hero_id, cast.intent.value, cast.index)
		else:
			bm._apply_status_to_hero(hero_id, status_type, cast.intent.value)


# T3-MARK: 한 영웅 마킹 — 마킹된 영웅은 적 공격의 치명타 확률이 오른다
static func _mark_target(bm: Object, cast: Cast) -> void:
	var hero_id: String = cast.hero(bm, IntentRes.ActionType.MARK_TARGET)
	if hero_id == "" or not bm.team_mgr:
		return
	var marks: Array = ResourceRules.hero_status_of(bm, hero_id).get_or_add("marked_by", [])
	if not marks.has(cast.index):
		marks.append(cast.index)


# 영웅 (또는 ALL) 의 status_type 키 제거 — Atlus Dekaja 영감.
# intent.status_type = 제거할 키 (예: "strength", "block"). 빈 문자열 = 기본 buff 셋 (strength + block).
static func _dispel(bm: Object, cast: Cast) -> void:
	var keys: Array = DEFAULT_DISPEL
	if cast.intent.status_type != "":
		keys = [cast.intent.status_type]
	for hero_id: String in cast.heroes(bm, IntentRes.ActionType.DEBUFF):
		for key: String in keys:
			StatusRules.dispel_hero_key(bm, hero_id, key, cast.intent.value)


# 일시적 약점 부여 — intent.status_type = 약점 type (예: "weak_fire"), value = N턴
static func _inflict_weakness(bm: Object, cast: Cast) -> void:
	var hero_id: String = bm._pick_hero_target(
			cast.intent.target, cast.index, IntentRes.ActionType.DEBUFF
	)
	if hero_id != "":
		var key: String = cast.intent.status_type
		bm._apply_status_to_hero(
				hero_id, key if key != "" else "weakness_inflicted", cast.intent.value
		)


# ─── SPECIAL — status_type 으로 변종 식별 ───
static func _special(bm: Object, cast: Cast) -> void:
	bm._execute_special(cast.index, cast.intent)


# 하위 호환: IntentResource.status_type 기본값 "weak"는 DEBUFF용으로, SPECIAL에선 미설정과 동일 취급 → remove_card.
static func special(bm: Object, index: int, intent: Resource) -> void:
	var variant: String = intent.status_type
	if variant in ["", "weak", "remove_card"]:
		_steal_cards(bm, index, intent.value)
	elif CLEANSES.has(variant):
		StatusRules.cleanse_enemy(bm, index, CLEANSES[variant])
	elif not Mechanics.fire_special(bm, index, intent):  # "mech:<id>" — 장치가 맡은 새 행동
		# 잘못된 데이터는 전투를 중단시키지 않고 무시한다. 상세 정보는 verbose 실행에서만 남긴다.
		print_verbose("[battle_manager] 알 수 없는 SPECIAL variant: %s" % variant)


# 카드 이번 전투 동안 빼앗김 — _enemy_stolen_cards 에 보관, 전투 종료 시 draw_pile 복원
static func _steal_cards(bm: Object, index: int, count: int) -> void:
	if not bm.deck_mgr:
		return
	var piles: Array = [bm.deck_mgr.draw_pile, bm.deck_mgr.hand, bm.deck_mgr.discard_pile]
	var names: Array = []
	var cards: Array = []
	for _i: int in range(count):
		var filled: Array = piles.filter(func(p: Array) -> bool: return not p.is_empty())
		if filled.is_empty():
			break
		var pile: Array = filled[randi() % filled.size()]
		var card: Resource = pile.pop_at(randi() % pile.size())
		bm._enemy_stolen_cards.append(card)
		names.append(bm.tr(card.card_name))
		cards.append(card)
	if cards.is_empty():
		return
	if bm._mech_hooks.has(&"cards_stolen"):
		Mechanics.fire_owner(bm, &"cards_stolen", index, {"cards": cards})
	bm.cards_exhausted_by_enemy.emit(names)
	bm.deck_mgr.hand_changed.emit()
