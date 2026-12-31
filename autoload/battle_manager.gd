# autoload/battle_manager.gd
class_name BattleManagerClass
extends Node
# 전투의 창구(Facade): 전투 상태와 신호를 갖고, 차례를 진행하고, 화면·장치·테스트가 부르는 함수를 연다.
# 규칙은 autoload/battle/*.gd 의 정적 함수가 맡는다. 그 함수들은 이 노드를 bm 으로 받아 상태를 고치고,
# 시뮬레이션이 덮어쓰는 함수(_execute_intent, _roll_crit_enemy 등)는 반드시 bm 을 통해 부른다.

signal battle_started()
# 학살의 칸: 처치로 카드의 피해가 자랐다 (화면이 알림을 띄운다)
signal card_grew(card: Resource, amount: int)
signal battle_won()
signal battle_lost()
signal player_turn_started()
signal enemy_turn_started()
# 개체별 턴 시스템 (33옵스퀴르 식 ATB) — actor_id 는 "hero:<id>" 또는 "enemy:<idx>"
@warning_ignore("unused_signal")
signal turn_started(actor_id: String)
@warning_ignore("unused_signal")
signal turn_ended(actor_id: String)
@warning_ignore("unused_signal")
signal turn_queue_changed(preview: Array)  # 다음 N차례 미리보기 (UI 갱신)
signal enemy_died(enemy_index: int)
# is_crit: 치명타 여부 (UI popup 차별 표시용). 기본 false — 기존 호출처 호환.
@warning_ignore("unused_signal")
signal enemy_damaged(enemy_index: int, amount: int, damage_type: String, is_crit: bool)
@warning_ignore("unused_signal")
signal hero_damaged(hero_id: String, amount: int, damage_type: String, is_crit: bool)
@warning_ignore("unused_signal")
signal hero_block_gained(hero_id: String, amount: int)
@warning_ignore("unused_signal")
signal status_applied(target: String, status_type: String, stacks: int)
@warning_ignore("unused_signal")
signal morale_changed(hero_id: String, new_value: int)
@warning_ignore("unused_signal")
signal active_powers_changed()
signal enemy_counter_changed(enemy_index: int)
@warning_ignore("unused_signal")
signal card_pick_requested(action: String, draw_count: int)
@warning_ignore("unused_signal")
signal boss_phase_changed(enemy_index: int, new_phase: int)
signal enemy_spawned(enemy_index: int)  # T3-SUMMON: 런타임 적 추가 알림 (UI 갱신용)
# 신화 시그니처 발동 알림 (UI 토스트용).
# target_hero_id: 영웅 대상 시그니처(저주 등)의 타겟, 없으면 ""
@warning_ignore("unused_signal")
signal signature_fired(enemy_index: int, signature_name: String, target_hero_id: String)
# 카운터 발동 — VFX 트리거 (major = charge 보스 무효)
@warning_ignore("unused_signal")
signal counter_triggered(hero_id: String, enemy_index: int, is_major: bool)
# 병사들이 공격하러 나온다 — 화면이 줄을 세운다
@warning_ignore("unused_signal")
signal token_squad_called(hero_id: String, count: int)
# 토큰 (병사) 발사 — VFX/SFX 시각 처리용
@warning_ignore("unused_signal")
signal token_attack_fired(hero_id: String, token_index: int, enemy_index: int)
signal mech_changed(target: String)  # 장치 표시가 달라졌다 — "enemy_3" / hero_id / ""(전부)
# 장치 발동 알림 (icon 은 표시 칩과 같은 형식)
@warning_ignore("unused_signal")
signal mech_toast(enemy_index: int, text_key: String, args: Array, icon: String)
# phase_buffs / 시그너처 등 intent 외 자동 BUFF — battle_scene 이 VFX spawn 용도
@warning_ignore("unused_signal")
signal passive_buff_applied(enemy_index: int, status_type: String, value: int)
signal hero_turn_skipped(hero_id: String)  # 스턴 등으로 영웅 차례 자동 종료 — 토스트·VFX 용
# 교차 영웅 시너지 발동 — battle_scene 토스트용
@warning_ignore("unused_signal")
signal synergy_triggered(synergy_key: String, hero_id: String)
# 시너지 등으로 영웅 방어도 획득 — battle_scene defense_buff VFX용
@warning_ignore("unused_signal")
signal hero_block_vfx(hero_id: String)
# 시너지 데미지/상태이상 — 지정 시전자에서 VFX 발사
@warning_ignore("unused_signal")
signal synergy_effect_vfx(caster_hero_id: String, vfx_status: String, enemy_indices: Array)
# 시너지 반격 — 지정 시전자→적 VFX 발사. battle_scene 이 VFX 임팩트 시점에 상태이상 적용.
@warning_ignore("unused_signal")
signal synergy_counter_vfx(
		caster_hero_id: String, target_enemy_index: int, status_type: String, stacks: int
)
# 시너지 아군 효과 VFX — 회복/속도버프 등.
# battle_scene 이 대상 전원에 VFX 재생, 임팩트 시점에 효과 적용.
@warning_ignore("unused_signal")
signal synergy_ally_vfx(vfx_kind: String, hero_ids: Array, value: int, duration: int)
# 시너지 생명 흡수 VFX — 적 위치에서 각 아군에게 빔.
# battle_scene 이 적→각 아군 life_drain 재생, 임팩트 시점에 회복 적용.
@warning_ignore("unused_signal")
signal synergy_drain_vfx(hero_ids: Array, value: int, target_enemy_index: int)
# VFX 차지 시작 — battle_scene 이 받아 caster→target VFX 재생.
# 차지(IMPACT_DELAY) 이후 데미지/상태 적용 + 기존 시그널 (hero_damaged 등) emit.
# target_hero_id: 단일 타겟의 영웅 id ("" 이면 ALL 또는 미지정)
@warning_ignore("unused_signal")
signal intent_vfx_charge_start(enemy_index: int, intent: Resource, target_hero_id: String)
@warning_ignore("unused_signal")
signal card_vfx_charge_start(card: Resource, target_enemy_index: int, target_hero_id: String)
# 카드의 모든 효과(VFX impact 포함)가 적용된 뒤 발생. 튜토리얼 등 순차 UI가 사용한다.
signal card_effects_resolved(card: Resource)
# fx 임팩트 도달(screen_effect) 시점 중계 — battle_scene 의 fx.screen_effect 가 emit.
# popup·SFX 동기화: timer 보정 대신 fx 의 실제 임팩트 시점에 데미지 적용.
signal vfx_impact_resolved
# 적 SPECIAL 인텐트가 카드 N장을 이번 전투 동안 exhaust 시켰을 때 (battle_scene 토스트용)
@warning_ignore("unused_signal")
signal cards_exhausted_by_enemy(card_names: Array)
# 독 DoT tick — 데미지 시그널과 별개로 가스 VFX/SFX 트리거 (target = "enemy_X" 또는 hero_id)
@warning_ignore("unused_signal")
signal poison_tick_applied(target: String, amount: int)
# 차지 중 카드의 예측 데미지 — UI 가 사망 예정 적을 즉시 dim/비활성화 + 추가 ATTACK 거부
signal pending_damage_changed(enemy_index: int)

const IntentRes = preload("res://resources/intent_resource.gd")
const RelicRes = preload("res://resources/relic_resource.gd")
const CombatScale = preload("res://resources/balance/combat_scale.gd")
const EnemySmallNumbers = preload("res://resources/balance/enemy_small_numbers.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const CardConditions = preload("res://autoload/battle/card_conditions.gd")
const CardNumbers = preload("res://autoload/battle/card_numbers.gd")
const CardPlay = preload("res://autoload/battle/card_play.gd")
const CardResolver = preload("res://autoload/battle/card_resolver.gd")
const DamageContext = preload("res://autoload/battle/damage_context.gd")
const DamageForecast = preload("res://autoload/battle/damage_forecast.gd")
const DamageRules = preload("res://autoload/battle/damage_rules.gd")
const EnemyIntents = preload("res://autoload/battle/enemy_intents.gd")
const EnemyTurn = preload("res://autoload/battle/enemy_turn.gd")
const HandRules = preload("res://autoload/battle/hand_rules.gd")
const MechanicState = preload("res://autoload/battle/mechanic_state.gd")
const PowerRules = preload("res://autoload/battle/power_rules.gd")
const ResourceRules = preload("res://autoload/battle/resource_rules.gd")
const SoldierRules = preload("res://autoload/battle/soldier_rules.gd")
const StatusRules = preload("res://autoload/battle/status_rules.gd")
const SynergyRules = preload("res://autoload/battle/synergy_rules.gd")
const Targeting = preload("res://autoload/battle/targeting.gd")
const TurnQueue = preload("res://autoload/battle/turn_queue.gd")
const VfxSchedule = preload("res://autoload/battle/vfx_schedule.gd")

const TOKEN_DMG_PER_STACK: int = 25
const TOKEN_MAX_STACK: int = 6
# 병사가 걸어 나오는 시간 (scenes/battle/soldier_squad.gd 의 MARCH)
const SOLDIER_MARCH_TIME: float = 0.55
const CHARM_THRESHOLD_BASE: int = 100
const CARD_PING_LIMIT: int = 8  # 기동의 권능: 차례당 발동 횟수
const HEX_STATUSES := VfxSchedule.HEX_STATUSES
const MECH_MAX_ENEMIES: int = 6  # 화면 자리 수. 죽은 적도 자리를 차지한다.
# _mech_source_hint: 누구의 피해도 아님 (매혹된 적의 공격 등)
const MECH_NO_SOURCE: String = "-"

# Resources already use the selected units; never divide incoming card/intent
# values again. Explicit legacy mode is reserved for comparison harnesses.
var combat_unit_divisor: int = 10 if CombatScale.enabled() else 1

# 튜토리얼 — 켜져 있는 동안 치명타는 나오지 않고, 허용한 카드와 차례 종료만 받는다
# (scenes/tutorial/tutorial_coach.gd).
var tutorial_active: bool = false
var tutorial_allowed_cards: Array = []
var tutorial_allow_end_turn: bool = false
var tutorial_effect_pending: bool = false

# 의존성 주입 — 프로덕션: BattleScene이 설정, 테스트: 직접 할당
var team_mgr: Variant = null
var deck_mgr: Variant = null
var turn_interval: float = 0.0  # BattleScene이 0.2로 설정, 테스트는 기본 0.0 (await 스킵)

# 배틀 상태
var is_battle_active: bool = false
var is_player_turn: bool = false
var debug_hero_invincible: bool = false

# 전투 통계 (보상 씬에서 TALLY 표시용)
var turn_count: int = 0
var damage_taken_this_battle: int = 0

# ── 화면과 주고받는 값 ──
# 무기가 닿는 순간에 맞추려고 화면이 이펙트를 늦춘 시간(초).
# battle_scene 이 *_vfx_charge_start 를 받는 즉시 적는다.
var motion_wait: float = 0.0
# 지금 내는 카드의 연출 순서표와, 무작위 연타가 맞힐 적 번호.
# card_vfx_charge_start 를 보내기 직전에 정한다.
var vfx_steps: Array = []
var vfx_picks: Array = []
var hit_look: String = ""  # 지금 적에게 들어가는 피해가 다른 종류로 보일 때 (EffectResource.look)
# 영웅에게 들어가는 피해가 다른 종류로 보일 때 (IntentResource.look). 되받아친 피해에는 쓰지 않는다
var intent_look: String = ""
# 쓰거나 지워서 줄어든 값을 알리는 중. 화면은 이때 버프·디버프 동작을 하지 않는다
var status_dropping: bool = false
# VFX용 — 현재 행동 중인 공격자 (int=적 인덱스 / String=hero_id / null).
# _execute_intent 동안만 유효. battle_scene이 lightning 등 빔 VFX 시전자 좌표 결정에 사용.
var _vfx_caster: Variant = null

# ── 적 상태 (같은 번호끼리 한 마리) ──
var _enemies: Array = []
var _enemy_hp: Array = []
var _enemy_alive: Array = []
var _enemy_block: Array = []
var _enemy_status: Array = []
var _enemy_intent_index: Array = []
var _enemy_phase: Array = []
var _enemy_strength_remainders: Dictionary = {}
var _last_attacker: Dictionary = {}
# 적별 카드 타입 카운터: { enemy_index: { "count": int, "fired_count": int } }
var _enemy_card_counters: Dictionary = {}
# 적 SPECIAL remove_card 로 이번 전투 동안 빼앗긴 카드 (전투 종료 시 draw_pile 복원)
var _enemy_stolen_cards: Array = []
# 차지 중 카드의 예측 누적 데미지 — UI 가 사망 예정 적 dim/비활성화 + 추가 ATTACK 카드 거부
var _pending_dmg_to_enemy: Dictionary = {}  # enemy_index(int) → int

# ── 몬스터 장치 (battle/mechanic_state.gd, resources/enemies/mechanics/README.md) ──
var _mech: Array = []  # 적마다 {"ids": [장치 id], "p": {id: 매개변수}, "s": {id: 상태}}
var _mech_hero: Dictionary = {}  # hero_id → {id: 상태}
var _mech_global: Dictionary = {}  # 전역 장치 id → 상태
# 적마다 {"total": {hero_id: 피해}, "round": {…}, "last": {"hero", "amount"},
# "poison_owner": 독을 건 영웅}
var _mech_ledger: Array = []
var _mech_hooks: Dictionary = {}  # 이 전투의 장치들이 구현한 훅 이름 (없는 훅은 부르지도 않는다)
var _mech_source_hint: String = ""  # 지금 들어가는 피해의 주인 (카드 효과·병사·반사)
# 지금 효과를 넣고 있는 카드. 연출을 기다리는 동안과 병사·반사 피해에는 null
var _mech_card_ctx: Resource = null

# ── 영웅 상태 (HP는 TeamManager가 관리) ──
var _hero_block: Dictionary = {}
var _hero_status: Dictionary = {}
# 지속 효과 (권능 카드): { "<key>": { "value": int, "owner_id": String, "params": Dictionary }, ... }
var _active_powers: Dictionary = {}
var _token_cap_bonus: Dictionary = {}  # hero_id → 이번 전투 병사 상한 추가분 (제국의 영광)
# hero_id → 이번 전투에서 카드로 바친 체력 합 (성녀의 화염)
var _sacrificed_battle: Dictionary = {}
# 성전 보상용 아군 실제 회복량 — 이번 영웅 차례 / 이번 전투 누적 (회복할 때 집계).
var _team_healed_turn: int = 0
var _team_healed_battle: int = 0

# ── 이번 차례 장부 ──
var _in_player_turn: bool = false  # MIMIC 트래커 게이트
# T3-MIMIC: 플레이어 턴 동안 적에게 가한 누적 데미지 — 영웅 차례마다 리셋, MIMIC 인텐트가 비율로 반사
var _player_damage_this_turn: int = 0
var _cards_played_this_turn: int = 0  # 이번 플레이어 턴 카드 사용 횟수 (만리 원정용)
var _cards_drawn_this_turn: int = 0
var _turn_effect_uses: Dictionary = {}  # hero_id → {차례당 N번 효과: 쓴 횟수, 공격 카드 순서}
# 람세스의 방패: 이번 영웅 차례에 취약한 적 공격으로 클레오파트라가 방어를 얻은 횟수.
var _vulnerable_guard_hits: int = 0
# 십자군의 신앙: 이번 영웅 차례의 회복 횟수.
var _vulnerable_heal_hits: int = 0
# 수호 천사: 이번 영웅 차례에 넘친 회복으로 준 방어.
var _overheal_block_turn: int = 0
# 포격 리듬: 이번 적 행동에서 이미 반격했는가.
var _full_block_counter_fired: bool = false

# ── 지금 해결하는 카드 ──
var _kills_this_card: int = 0
var _enthralls_this_card: int = 0
var _in_echo_replay: bool = false
# 공격이 닿은 순간에 맞은 적이 살아 있었는가 (VfxSchedule.SURVIVE_RULES)
var _lived_at_hit: bool = false
# 가시(엘리트 견제): 공격 카드를 해결하는 동안 그 카드 주인. 병사 공격은 제외한다.
var _thorns_attacker: String = ""
var _firing_token: bool = false
# DISCARD_PICK_DRAW 모달 대기 중 상태 (빈 Dictionary면 대기 없음)
var _pending_discard_pick: Dictionary = {}

# ── 차례 큐 (battle/turn_queue.gd) ──
var _turn_queue_at: Dictionary = {}  # actor_id → 다음 차례 카운터 (작을수록 먼저)
var _current_actor_id: String = ""
# 시간의 모래시계 (relic TIME_HOURGLASS) 카운터 — 전투 시작 시 0, 매 영웅 차례 종료마다 ++
var _hourglass_counter: int = 0

var _test_disable_crit: bool = false  # 테스트 환경 — 정확한 데미지 검증 위해 crit 비활성


# ─── 전투 시작·끝 ───
func setup_battle(enemies: Array, is_tutorial: bool = false) -> void:
	_reset_tutorial(is_tutorial)
	if deck_mgr != null:
		deck_mgr.consolidate_for_battle()
		# 영웅별 덱 분배 — owner_id 기준
		if team_mgr != null:
			deck_mgr.setup_for_battle(
					team_mgr.heroes.map(func(h: Resource) -> String: return h.hero_id)
			)
	_reset_battle_ledgers()
	_clear_battle_state()
	_enemies = enemies.map(_in_battle_units)  # 넘겨받은 배열은 건드리지 않는다
	_connect_managers()
	for i: int in range(_enemies.size()):
		var enemy: Resource = _enemies[i]
		var trigger: Variant = enemy.get("card_count_trigger")
		if trigger is Dictionary and not trigger.is_empty():
			_enemy_card_counters[i] = {"count": 0, "fired_count": 0}
		var status: Dictionary = {}
		if enemy.charm_resistance > 0:
			status["charm_resistance"] = enemy.charm_resistance
		_append_enemy_slot(enemy, status)
	is_battle_active = true
	_hourglass_counter = 0
	MechanicState.attach_all(self)
	TurnQueue.initialize(self)
	battle_started.emit()
	_trigger_relics(RelicRes.TriggerType.BATTLE_START)


func clear() -> void:
	_reset_tutorial(false)
	_enemy_strength_remainders.clear()
	_enemies.clear()
	_clear_battle_state()
	MechanicState.reset(self)
	is_battle_active = false
	is_player_turn = false
	turn_count = 0
	damage_taken_this_battle = 0


# ─── 차례 진행 (ATB 큐) ───
# 외부 호출 진입점 (battle_scene). 큐를 보고 다음 actor 차례 시작.
# 이름은 호환성 — 실제 동작은 "다음 영웅/적 actor 차례 시작".
func start_player_turn() -> void:
	if not is_battle_active:
		return
	# 큐가 비어있으면 초기화 (호환 — setup_battle 후 첫 호출)
	if _turn_queue_at.is_empty():
		TurnQueue.initialize(self)
	await _run_next_actor_turn()


func end_player_turn() -> void:
	if not is_player_turn or not is_battle_active:
		return
	if not _pending_discard_pick.is_empty():
		return
	if tutorial_active and (tutorial_effect_pending or not tutorial_allow_end_turn):
		return
	is_player_turn = false
	_in_player_turn = false
	# 현재 hero (없으면 fallback — 첫 hero)
	var hero_id: String = ""
	if _current_actor_id.begins_with(TurnQueue.HERO_PREFIX):
		hero_id = get_current_hero_id()
	elif team_mgr != null and team_mgr.heroes.size() > 0:
		hero_id = team_mgr.heroes[0].hero_id
	_trigger_relics(RelicRes.TriggerType.PLAYER_TURN_END, {"hero_id": hero_id})
	if hero_id != "" and (team_mgr == null or team_mgr.is_alive(hero_id)):
		_trigger_active_powers("player_turn_end", {"hero_id": hero_id})
	if deck_mgr and hero_id != "":
		deck_mgr.end_hero_turn(hero_id)
	if _mech_hooks.has(&"hero_turn_end"):
		Mechanics.fire_all(self, &"hero_turn_end", {"hero_id": hero_id})
	var decayed: bool = _phase_hero_post(hero_id)
	if decayed and turn_interval > 0.0:
		await get_tree().create_timer(turn_interval).timeout
	if not is_battle_active:
		return
	# 큐 진행 — 현재 영웅 차례 비용 +1000/speed
	TurnQueue.advance(self, _current_actor_id)
	turn_ended.emit(_current_actor_id)
	_current_actor_id = ""
	# 영웅 종료 후 인터벌 제거 — 다음 actor 의 시작 인터벌 (영웅/적 각각) 으로 통합
	if is_battle_active:
		await _run_next_actor_turn()


func get_current_actor_id() -> String:
	return _current_actor_id


func get_current_hero_id() -> String:
	return TurnQueue.hero_of(_current_actor_id)


func get_turn_queue_preview(count: int = 5) -> Array:
	return TurnQueue.preview(self, count)


# ─── 카드 ───
func play_card(card: Resource, target_enemy_index: int, target_hero_id: String = "") -> bool:
	if not _can_play(card):
		return false
	# 적 부여 도발 lock — 시전 영웅이 적이 부여한 taunt 상태면 SINGLE 효과 타겟을 그 적으로 강제.
	# ALL 타겟 카드는 영향 X (자연스럽게 모든 적 포함).
	# 도발 적이 이미 사망했으면 lock 해제 (cleanup 이 처리).
	var locked: int = _get_taunt_lock_target(card.owner_id)
	if locked >= 0 and _card_has_single_target(card):
		target_enemy_index = locked
	# ATTACK 카드 단일 타겟 — 사망 예정(앞 카드 누적으로 effective_hp 0) 적 거부
	if is_enemy_doomed(target_enemy_index) and DamageForecast.card_has_damage(card):
		return false
	# DeckManager emits hand/energy changes synchronously;
	# lock the tutorial before those UI updates.
	tutorial_effect_pending = tutorial_active
	if deck_mgr == null or not deck_mgr.play_card(card):
		tutorial_effect_pending = false
		return false
	_cards_played_this_turn += 1
	_track_card_type_counters(card)
	if _mech_hooks.has(&"card_played"):
		Mechanics.fire_all(self, &"card_played", {
			"card": card, "owner_id": card.owner_id, "target": target_enemy_index,
		})
	_start_card_effects(card, target_enemy_index, target_hero_id)  # fire-and-forget
	return true


func get_pending_discard_owner() -> String:
	return _pending_discard_pick.get("owner_id", "")


func is_discard_pick_optional() -> bool:
	return _pending_discard_pick.get("optional", false)


func resolve_pending_discard_pick(picked_card: Resource) -> void:
	HandRules.resolve_discard(self, picked_card)


# 병사 상한. 제국의 영광이 이번 전투 동안 올린다.
func get_token_cap(hero_id: String) -> int:
	return TOKEN_MAX_STACK + int(_token_cap_bonus.get(hero_id, 0))


# ─── 연출 시간표 (battle/vfx_schedule.gd) ───
func card_vfx_steps(
		card: Resource, target_enemy_index: int = -1, target_hero_id: String = ""
) -> Array:
	var play := CardPlay.new(card, target_enemy_index, target_hero_id)
	return VfxSchedule.card_vfx_steps(self, play)


func card_impact_delay(steps: Array) -> float:
	return VfxSchedule.card_impact_delay(self, steps)


func intent_impact_delay(intent: Resource) -> float:
	return VfxSchedule.intent_delay(self, intent)


func special_look(variant: String) -> String:
	return VfxSchedule.special_look(variant)


func is_heavy_intent(enemy_index: int, intent: Resource) -> bool:
	return VfxSchedule.is_heavy_intent(get_enemy(enemy_index), intent)


# ─── 예상 피해 (battle/damage_forecast.gd) ───
func get_intent_display_damage(enemy_index: int, intent: Resource) -> int:
	return DamageForecast.intent_damage(self, enemy_index, intent)


func estimate_effect_damage(
		effect: Resource, owner_id: String, target_enemy_index: int = -1, card: Resource = null
) -> int:
	return DamageForecast.effect_damage(self, effect, owner_id, target_enemy_index, card)


func get_pending_dmg(index: int) -> int:
	return int(_pending_dmg_to_enemy.get(index, 0))


func get_enemy_effective_hp(index: int) -> int:
	return maxi(0, get_enemy_hp(index) - get_pending_dmg(index))


func is_enemy_doomed(index: int) -> bool:
	return is_enemy_alive(index) and get_enemy_effective_hp(index) <= 0


# VFX 미리 결정용 — 카드의 charm stacks 가 적용되면 enthrall 발동할지 사전 판정
# (실제 적용은 _apply_status_to_enemy 가 수행. 여기서는 시각이펙트 분기만)
func will_enthrall_enemy(enemy_index: int, charm_stacks: int) -> bool:
	if not is_enemy_alive(enemy_index):
		return false
	var charm: int = _enemy_status[enemy_index].get("charm", 0)
	return charm + charm_stacks >= StatusRules.charm_threshold(self, enemy_index)


func charm_threshold_for_resistance(resistance: int) -> int:
	return StatusRules.charm_threshold_for(self, resistance)


# ─── 시너지 (battle/synergy_rules.gd) ───
func get_active_synergies() -> Array:
	return SynergyRules.active(self)


func has_synergy_bonus(card: Resource) -> bool:
	return SynergyRules.has_bonus(self, card)


# 시너지 VFX 임팩트 시점에 battle_scene 이 호출 — 상태이상 적용 (status_applied → 폰트 동기).
# source_hero: 시너지를 건 영웅 (독 피해의 주인을 적어 두는 데만 쓴다).
func apply_synergy_status_to_enemy(
		enemy_index: int, status_type: String, stacks: int, source_hero: String = ""
) -> void:
	if not is_enemy_alive(enemy_index):
		return
	var prev_hint: String = _mech_source_hint
	if source_hero != "":
		_mech_source_hint = source_hero
	_apply_status_to_enemy(enemy_index, status_type, stacks)
	_mech_source_hint = prev_hint


# 시너지 아군 효과 — battle_scene 이 VFX 임팩트 시점에 호출 (heal / speed_buff / morale).
func apply_synergy_ally_effect(
		vfx_kind: String, hero_id: String, value: int, duration: int
) -> void:
	if team_mgr == null or not team_mgr.is_alive(hero_id):
		return
	match vfx_kind:
		"heal":
			_heal_hero_safe(hero_id, value)
		"speed_buff":
			apply_speed_bonus(hero_id, value, duration)
		"morale":
			ResourceRules.raise_morale(self, hero_id, value)


func apply_speed_bonus(hero_id: String, value: int, dur: int) -> void:
	StatusRules.add_hero_speed(self, hero_id, value, dur)


# ─── 상태 읽기 ───
func get_enemy_count() -> int:
	return _enemies.size()


func get_enemy(index: int) -> Resource:
	if index < 0 or index >= _enemies.size():
		return null
	return _enemies[index]


func get_enemy_hp(index: int) -> int:
	if index < 0 or index >= _enemy_hp.size():
		return 0
	return _enemy_hp[index]


func get_enemy_block(index: int) -> int:
	if index < 0 or index >= _enemy_block.size():
		return 0
	return _enemy_block[index]


func get_enemy_status(index: int) -> Dictionary:
	if index < 0 or index >= _enemy_status.size():
		return {}
	return _enemy_status[index].duplicate()


func is_enemy_alive(index: int) -> bool:
	if index < 0 or index >= _enemy_alive.size():
		return false
	return _enemy_alive[index]


func get_enemy_counter(enemy_index: int) -> Dictionary:
	if not _enemy_card_counters.has(enemy_index):
		return {}
	var trigger: Dictionary = _enemies[enemy_index].card_count_trigger
	return {
		"count": _enemy_card_counters[enemy_index].get("count", 0),
		"threshold": trigger.get("threshold", 0),
		"card_type": trigger.get("card_type", -1),
		"intent": trigger.get("intent"),
		"tooltip_key": trigger.get("tooltip_key", ""),
	}


# 단일 intent — 첫 항목만 (기존 호환성).
func get_enemy_current_intent(index: int) -> Resource:
	var intents: Array = get_enemy_current_intents(index)
	return intents[0] if not intents.is_empty() else null


# 같은 턴에 동시 발동할 모든 intent (가로로 함께 표시되어야 하는 묶음).
# CHARGE_UP 마지막 턴이면 payoff_intents 전체, 그 외엔 [현재 intent] 단일.
func get_enemy_current_intents(index: int) -> Array:
	if index < 0 or index >= _enemies.size():
		return []
	var pattern: Array = _get_active_pattern(index)
	if pattern.is_empty():
		return []
	var intent: Resource = pattern[_enemy_intent_index[index]]
	if intent == null:
		return []
	if intent.action_type == IntentRes.ActionType.CHARGE_UP:
		var status: Dictionary = {}
		if index < _enemy_status.size():
			status = _enemy_status[index]
		if status.get("charge_remaining", maxi(1, intent.charge_turns)) <= 1:
			var payoffs: Array = intent.payoff_intents.filter(
					func(payoff: Resource) -> bool: return payoff != null
			)
			if not payoffs.is_empty():
				return payoffs
	return [intent]


# 카운터 윈도우 활성 — counter_window_intent.enabled + (이미 차지 중 OR 현재 의도가 CHARGE_UP).
# 워닝 의도 표시 시점부터 카운터 사용 가능 (charge_remaining 부여 전이라도).
func is_counter_window_active(index: int) -> bool:
	if not is_enemy_alive(index):
		return false
	var window: Variant = _enemies[index].get("counter_window_intent")
	if window == null or not bool(window.get("enabled", false)):
		return false
	if _enemy_status[index].get("charge_remaining", 0) > 0:
		return true
	return get_enemy_current_intents(index).any(
			func(intent: Resource) -> bool:
				return (
						intent != null
						and intent.action_type == IntentRes.ActionType.CHARGE_UP
				)
	)


func get_hero_block(hero_id: String) -> int:
	return _hero_block.get(hero_id, 0)


func get_hero_status(hero_id: String) -> Dictionary:
	return _hero_status.get(hero_id, {}).duplicate()


func get_all_active_powers() -> Dictionary:
	return _active_powers.duplicate()


# ─── 피해 계산식 (battle/damage_context.gd) ───
static func compute_damage(ctx: DamageContext) -> int:
	return ctx.rounded()


# Preserve the rate of repeated tiny enemy gains without fractional strength
# or rounding every authored +1 into an entire new combat point.
@warning_ignore("integer_division")
func gain_authored_enemy_strength(index: int, legacy_amount: int, source: String) -> int:
	var divisor: int = maxi(1, combat_unit_divisor)
	var key: String = "%d:%s" % [index, source]
	var total: int = int(_enemy_strength_remainders.get(key, 0)) + legacy_amount
	var gained: int = total / divisor
	_enemy_strength_remainders[key] = total % divisor
	if gained > 0:
		_apply_status_to_enemy(index, "strength", gained)
	return gained


# ─── 몬스터 장치가 쓰는 창구 (battle/mechanic_state.gd) ───
# 장치의 전투 상태. 고칠 수 있는 Dictionary 를 돌려주고, 없으면 만든다. idx < 0 은 전역 장치.
func mech_state(idx: int, id: String) -> Dictionary:
	return MechanicState.state(self, idx, id)


# 적 데이터에 적힌 매개변수 (읽기 전용으로 쓸 것). 붙어 있지 않으면 빈 Dictionary.
func mech_params(idx: int, id: String) -> Dictionary:
	return _mech[idx]["p"].get(id, {}) if idx >= 0 and idx < _mech.size() else {}


func mech_hero_state(hero_id: String, id: String) -> Dictionary:
	return MechanicState.hero_state(self, hero_id, id)


func mech_has(idx: int, id: String) -> bool:
	return idx >= 0 and idx < _mech.size() and id in _mech[idx]["ids"]


func mech_has_global(id: String) -> bool:
	return _mech_global.has(id)


# 충전을 끊고 기절시킨다: 충전 취소, 패턴은 처음부터. 충전 중이 아니면 false.
func mech_break_charge(idx: int, stun_turns: int = 1) -> bool:
	return MechanicState.break_charge(self, idx, stun_turns)


# 충전 중이거나 다음 행동이 충전인가 (카운터 카드 허용 여부인 counter_window_intent 와 무관).
func mech_is_charging(idx: int) -> bool:
	return MechanicState.is_charging(self, idx)


# 죽음이 아닌 퇴장(도망·분열·자폭). 단말마·시그니처·enemy_death 훅·처치 보상이 없다.
func mech_remove_enemy(idx: int, reason: String) -> void:
	MechanicState.remove_enemy(self, idx, reason)


# 전투 중에 적을 들인다. 새 번호를 돌려주고, 자리가 없으면 -1. 적 데이터는 옛 단위(×10)로 만든다.
func mech_spawn(enemy: Resource) -> int:
	if enemy == null or not is_battle_active or _enemies.size() >= MECH_MAX_ENEMIES:
		return -1
	_add_enemy_to_battle(enemy)
	return _enemies.size() - 1


# 이번 라운드(그 적의 지난 차례가 끝난 뒤)에 받은 피해. hero_id 를 주면 그 영웅의 몫만.
func mech_damage_round(idx: int, hero_id: String = "") -> int:
	return MechanicState.damage_round(self, idx, hero_id)


# 이 전투에서 받은 피해 {hero_id: 피해, "": 누구의 것도 아닌 피해}. 사본이다.
func mech_damage_total(idx: int) -> Dictionary:
	if idx < 0 or idx >= _mech_ledger.size():
		return {}
	return _mech_ledger[idx]["total"].duplicate()


# 장치 표시를 다시 그리게 한다. "enemy_3" / hero_id / ""(전부)
func mech_notify(target: String = "") -> void:
	mech_changed.emit(target)


# 화면의 표시 칩. 형식은 resources/enemies/mechanics/README.md
func mech_enemy_readouts(idx: int) -> Array:
	return MechanicState.enemy_readouts(self, idx)


func mech_hero_readouts(hero_id: String) -> Array:
	return MechanicState.hero_readouts(self, hero_id)


func mech_intent_info(idx: int, intent: Resource) -> Dictionary:
	return MechanicState.intent_info(self, idx, intent)


# ─── 디버그 ───
func debug_instant_win() -> void:
	if not is_battle_active:
		return
	for i: int in range(_enemies.size()):
		if _enemy_alive[i]:
			_enemy_hp[i] = 0
			_enemy_alive[i] = false
			StatusRules.forget_enemy(self, i)
			enemy_died.emit(i)
	_finish_battle(true)


func debug_add_dummy_enemy(max_count: int = 6) -> bool:
	if _enemies.size() >= max_count:
		return false
	var enemy := EnemyResource.new()
	enemy.enemy_name = "debug.dummy_enemy"
	enemy.max_hp = combat_literal(100)
	_enemies.append(enemy)
	_append_enemy_slot(enemy, {})
	MechanicState.sync(self)
	return true


func debug_add_dummy_token(hero_id: String) -> void:
	var status: Dictionary = ResourceRules.hero_status_of(self, hero_id)
	status["tokens"] = mini(status.get("tokens", 0) + 1, get_token_cap(hero_id))


func debug_set_enemy_hp(index: int, hp: int) -> void:
	if index < 0 or index >= _enemy_hp.size():
		return
	hp = maxi(0, hp)
	_enemy_hp[index] = hp
	if hp == 0 and _enemy_alive[index]:
		_enemy_alive[index] = false
		TurnQueue.remove(self, TurnQueue.enemy_actor(index))
		StatusRules.forget_enemy(self, index)
		enemy_died.emit(index)
		_check_win_condition()
	elif hp > 0:
		_enemy_alive[index] = true
	# UI 갱신만 — enemy_damaged 는 데미지 popup ("Block" 등) 트리거하므로 사용 X.
	pending_damage_changed.emit(index)
	_check_phase_transition(index)


# ─── 전투 시작·끝 (내부) ───
func _reset_tutorial(active: bool) -> void:
	tutorial_active = active
	tutorial_allowed_cards = []
	tutorial_allow_end_turn = false
	tutorial_effect_pending = false


func _reset_battle_ledgers() -> void:
	turn_count = 0
	damage_taken_this_battle = 0
	_team_healed_battle = 0
	_full_block_counter_fired = false
	_reset_hero_turn_ledgers()
	_enemy_strength_remainders.clear()
	_token_cap_bonus.clear()
	_sacrificed_battle.clear()
	_active_powers.clear()
	_turn_effect_uses.clear()
	_pending_discard_pick.clear()
	_enemy_card_counters.clear()


func _reset_hero_turn_ledgers() -> void:
	_team_healed_turn = 0
	_vulnerable_guard_hits = 0
	_overheal_block_turn = 0
	_vulnerable_heal_hits = 0


func _clear_battle_state() -> void:
	_enemy_hp.clear()
	_enemy_alive.clear()
	_enemy_block.clear()
	_enemy_status.clear()
	_enemy_intent_index.clear()
	_enemy_phase.clear()
	_hero_block.clear()
	_hero_status.clear()
	_last_attacker.clear()


func _connect_managers() -> void:
	if team_mgr != null:
		# 부활 시그널 연결 (중복 방지)
		if not team_mgr.hero_revived.is_connected(_on_hero_revived_clear_state):
			team_mgr.hero_revived.connect(_on_hero_revived_clear_state)
		if not team_mgr.hero_died.is_connected(_on_hero_died_queue):
			team_mgr.hero_died.connect(_on_hero_died_queue)
		team_mgr.death_guard = _death_guard_hp
	if deck_mgr:
		deck_mgr.cost_modifier = _dynamic_card_cost


# 적 데이터는 옛 단위(×10)로 적혀 있다. 작은 수 전투면 바꿔 들인다.
func _in_battle_units(enemy: Resource) -> Resource:
	if combat_unit_divisor > 1 and CombatScale.enabled():
		return EnemySmallNumbers.convert(enemy)
	return enemy


func _append_enemy_slot(enemy: Resource, status: Dictionary) -> void:
	_enemy_hp.append(enemy.max_hp)
	_enemy_alive.append(true)
	_enemy_block.append(0)
	_enemy_status.append(status)
	_enemy_intent_index.append(0)
	_enemy_phase.append(0)


# T3-SUMMON: 런타임에 적 1마리를 전투에 추가. 모든 _enemy_* 배열 동기화 + 시그널 발화.
func _add_enemy_to_battle(enemy: Resource) -> void:
	if enemy == null:
		return
	enemy = _in_battle_units(enemy)
	_enemies.append(enemy)
	_append_enemy_slot(enemy, {})
	var index: int = _enemies.size() - 1
	TurnQueue.join_late(self, TurnQueue.enemy_actor(index))
	MechanicState.sync(self)
	if _mech_hooks.has(&"on_attach"):
		Mechanics.fire_owner(self, &"on_attach", index, {"spawned": true})
	enemy_spawned.emit(index)


func _check_win_condition() -> void:
	if not is_battle_active or _enemy_alive.has(true):
		return
	# 적 전멸 — 영웅도 전멸이면 패배 우선 (동시 KO 시 패배)
	_finish_battle(team_mgr == null or not team_mgr.get_living_heroes().is_empty())


func _check_lose_condition() -> void:
	if not is_battle_active or team_mgr == null:
		return
	if team_mgr.get_living_heroes().is_empty():
		_finish_battle(false)


func _finish_battle(won: bool) -> void:
	is_battle_active = false
	MechanicState.battle_end(self, won)
	# 적 SPECIAL 로 빼앗긴 카드 — 전투 종료 시 draw_pile 으로 복원
	if deck_mgr != null:
		for card: Resource in _enemy_stolen_cards:
			deck_mgr.draw_pile.append(card)
		_enemy_stolen_cards.clear()
	if won:
		battle_won.emit()
	else:
		battle_lost.emit()


func _on_hero_revived_clear_state(hero_id: String) -> void:
	# 부활 시 블록·상태 초기화 (사망 전 독/출혈/블록 제거)
	_hero_block[hero_id] = 0
	_hero_status[hero_id] = {}
	_mech_hero.erase(hero_id)
	mech_notify(hero_id)
	var actor_id: String = TurnQueue.hero_actor(hero_id)
	if not _turn_queue_at.has(actor_id):
		TurnQueue.join_late(self, actor_id)


func _on_hero_died_queue(hero_id: String) -> void:
	TurnQueue.remove(self, TurnQueue.hero_actor(hero_id))
	_cleanup_hero_status_on_death(hero_id)


# ─── 차례 진행 (내부) ───
# 큐 다음 actor 시작. hero → 사용자 입력 대기. enemy → 자동 진행 후 chain.
func _run_next_actor_turn() -> void:
	if not is_battle_active:
		return
	var next_id: String = TurnQueue.next_actor(_turn_queue_at)
	if next_id == "":
		return
	turn_queue_changed.emit(get_turn_queue_preview())
	if next_id.begins_with(TurnQueue.HERO_PREFIX):
		await _start_hero_turn(TurnQueue.hero_of(next_id))
		return
	await _run_one_enemy_turn(int(next_id.trim_prefix(TurnQueue.ENEMY_PREFIX)))
	# 적 차례 후 다음 actor 자동 진행 — 1x (적→적 너무 느림 방지)
	if is_battle_active:
		await _pause_between_turns()
		if is_battle_active:
			await _run_next_actor_turn()


func _pause_between_turns() -> void:
	if turn_interval > 0.0:
		await get_tree().create_timer(turn_interval * _turn_interval_mul()).timeout


# 단일 영웅 차례 시작 — 본인 영웅만 phase 처리, 입력 대기
func _start_hero_turn(hid: String) -> void:
	_current_actor_id = TurnQueue.hero_actor(hid)
	turn_count += 1
	_player_damage_this_turn = 0
	_in_player_turn = true
	# 영웅 차례 시작 인터벌 — 1x (적→영웅 너무 빠름 방지, 카메라 줌인과 동시 진행)
	await _pause_between_turns()
	if not is_battle_active:
		return
	var acted: bool = await _phase_hero_pre(hid)
	if acted and turn_interval > 0.0:
		await get_tree().create_timer(turn_interval).timeout
	if not is_battle_active:
		return
	# A poison tick may have killed this actor during the pre-turn animation.
	# Never reopen input for a dead hero; advance the surviving queue instead.
	if team_mgr == null or not team_mgr.is_alive(hid):
		is_player_turn = false
		_in_player_turn = false
		_current_actor_id = ""
		await _run_next_actor_turn()
		return
	_phase_hero_main(hid)
	turn_started.emit(_current_actor_id)
	if _mech_hooks.has(&"hero_turn_start"):
		Mechanics.fire_all(self, &"hero_turn_start", {"hero_id": hid})
		if not is_battle_active:
			return
		# 장치가 이 영웅을 쓰러뜨렸다 — 죽은 영웅의 차례를 열어 두지 않는다
		if not team_mgr.is_alive(hid):
			await end_player_turn()
			return
	if _hero_status.get(hid, {}).get("stun", 0) > 0:
		await _skip_stunned_hero(hid)


# 스턴 — 카드 뽑기·power trigger 까지는 정상이지만 본인 행동은 막고 자동 종료.
# 잔여 stun -1 후 hero_turn_skipped 시그널 → battle_scene 토스트/VFX, 잠깐 대기 후 end_player_turn.
func _skip_stunned_hero(hid: String) -> void:
	_hero_status[hid]["stun"] -= 1
	hero_turn_skipped.emit(hid)
	if is_inside_tree() and turn_interval > 0.0:
		await get_tree().create_timer(1.0 * _turn_interval_mul()).timeout
	if is_player_turn and is_battle_active:
		await end_player_turn()


# 본인 영웅 차례 시작 사전 처리 — 본인 토큰 공격 + 본인 poison tick
func _phase_hero_pre(hid: String) -> bool:
	if team_mgr == null or not team_mgr.is_alive(hid):
		return false
	_reset_hero_turn_ledgers()
	var acted: bool = false
	var soldiers: int = _hero_status.get(hid, {}).get("tokens", 0)
	# 본인 병사가 없으면 파트너 병사도 합류하지 않는다.
	if soldiers > 0:
		acted = await _run_token_attacks(hid, soldiers)
		if not is_battle_active:
			return acted
		var partner: String = SynergyRules.volley_partner(self, hid)
		var partner_soldiers: int = _hero_status.get(partner, {}).get("tokens", 0)
		if partner_soldiers > 0:
			synergy_triggered.emit("synergy.yi_genghis.name", hid)
			if is_inside_tree():
				await get_tree().create_timer(SoldierRules.PARTNER_DELAY).timeout
			if not is_battle_active:
				return acted
			var joined: bool = await _run_token_attacks(partner, partner_soldiers)
			acted = acted or joined
	if StatusRules.is_poisoned(_hero_status.get(hid, {})):
		_tick_hero_poison(hid)
		acted = true
	return acted


# 본인 영웅 차례 메인 — power trigger·덱 시작. 방어구는 턴 넘어 유지(리셋 안 함)
func _phase_hero_main(hid: String) -> void:
	is_player_turn = true
	_cards_played_this_turn = 0
	_cards_drawn_this_turn = 0
	_turn_effect_uses[hid] = {}
	if deck_mgr:
		deck_mgr.start_hero_turn(hid)
	_trigger_active_powers("player_turn_start", {"hero_id": hid})
	_trigger_relics(
			RelicRes.TriggerType.PLAYER_TURN_START, {"turn": turn_count, "hero_id": hid}
	)
	player_turn_started.emit()


# 본인 영웅 차례 종료 — 본인 status -1
func _phase_hero_post(hid: String) -> bool:
	var old_speed: int = _hero_effective_speed(hid)
	var status: Dictionary = _hero_status.get(hid, {})
	status.erase("next_attack_first_hit_bonus")
	SynergyRules.on_hero_turn_end(self, hid)
	var decayed: bool = StatusRules.decay_hero(status)
	TurnQueue.adjust_for_speed_change(self, TurnQueue.hero_actor(hid), old_speed)
	_check_win_condition()
	return decayed


# Legacy 호환 — 테스트가 직접 호출. 모든 생존 적을 순차 진행.
func _execute_enemy_turn() -> void:
	if not is_battle_active:
		return
	enemy_turn_started.emit()
	var first: bool = true
	for i: int in range(_enemies.size()):
		if not _enemy_alive[i]:
			continue
		if not first:
			await _pause_between_turns()
		first = false
		await _run_one_enemy_turn(i, true)  # legacy 모드: 큐 카운터 진행 스킵
	_check_win_condition()
	_check_lose_condition()


func _run_one_enemy_turn(i: int, legacy: bool = false) -> void:
	await EnemyTurn.run(self, i, legacy)


func _hero_effective_speed(hid: String) -> int:
	return TurnQueue.hero_speed(self, hid)


func _enemy_effective_speed(enemy_index: int) -> int:
	return TurnQueue.enemy_speed(self, enemy_index)


func _sum_speed_instances(entries: Array) -> int:
	return TurnQueue.sum_instances(entries)


# ─── 카드 (내부) ───
func _can_play(card: Resource) -> bool:
	if not is_player_turn or not is_battle_active or not _pending_discard_pick.is_empty():
		return false
	if tutorial_active:
		if tutorial_effect_pending or card.card_name not in tutorial_allowed_cards:
			return false
	# silence — 시전 영웅이 silence 상태면 카드 사용 불가 (Ameno-sagiri Foolish Whisper 영감).
	return _hero_status.get(card.owner_id, {}).get("silence", 0) <= 0


func _get_taunt_lock_target(owner_id: String) -> int:
	return Targeting.taunt_lock(self, owner_id)


# 카드의 효과 중 SINGLE 타겟이 하나라도 있으면 true. 모두 SELF/ALL/SELF면 false.
func _card_has_single_target(card: Resource) -> bool:
	return card.effects.any(func(e: Resource) -> bool: return e.target == "SINGLE")


# play_card 를 동기로 유지하면서 _apply_card_effects 의 await 패턴을 흡수.
func _start_card_effects(
		card: Resource, target_enemy_index: int, target_hero_id: String
) -> void:
	await _apply_card_effects(card, target_enemy_index, target_hero_id)
	tutorial_effect_pending = false
	card_effects_resolved.emit(card)


func _apply_card_effects(
		card: Resource, target_enemy_index: int, target_hero_id: String = ""
) -> void:
	await CardResolver.run(self, card, target_enemy_index, target_hero_id)


func _evaluate_condition(cond: String, card: Resource) -> bool:
	return CardConditions.condition_met(self, cond, card)


func _card_effect_base_damage(
		effect: Resource, owner_id: String, target: int, before_play: bool = false
) -> int:
	return CardNumbers.base_damage(self, effect, owner_id, target, before_play)


func _estimate_card_damage(card: Resource, target_enemy_index: int) -> Dictionary:
	return DamageForecast.card_damage(self, card, target_enemy_index)


func _effect_hits(card: Resource, effect: Resource) -> int:
	return CardNumbers.effect_hits(self, card, effect)


func _effect_vfx_group(effect: Resource, card: Resource = null) -> String:
	return VfxSchedule.effect_group(self, effect, card)


func _apply_synergy_bonus(card: Resource, target_enemy_index: int) -> void:
	SynergyRules.after_card(self, card, target_enemy_index)


func _add_generated_card(hero_id: String, card_name: String, count: int) -> void:
	HandRules.add_generated_card(self, hero_id, card_name, count)


func _trigger_discard_pick(
		draw_count: int, energy_gain: int, owner_id: String = "", optional: bool = false,
		reward_requires_discard: bool = false
) -> void:
	HandRules.request_discard(
			self, draw_count, energy_gain, owner_id, optional, reward_requires_discard
	)


func _death_guard_hp(hero_id: String) -> int:
	return HandRules.death_guard_hp(self, hero_id)


func _dynamic_card_cost(hero_id: String, card: Resource) -> int:
	return HandRules.dynamic_cost(self, hero_id, card)


func _track_card_type_counters(card: Resource) -> void:
	for i: int in _enemy_card_counters:
		if not _enemy_alive[i]:
			continue
		var trigger: Dictionary = _enemies[i].card_count_trigger
		if int(card.card_type) != int(trigger.get("card_type", -1)):
			continue
		var counter: Dictionary = _enemy_card_counters[i]
		counter["count"] += 1
		var threshold: int = trigger.get("threshold", 0)
		var fired: int = counter.get("fired_count", 0)
		var spent: bool = fired >= 1 and not trigger.get("repeat", true)
		if threshold > 0 and counter["count"] >= threshold and not spent:
			counter["fired_count"] = fired + 1
			counter["count"] = 0
			var intent: Variant = trigger.get("intent")
			if intent is IntentRes:
				_execute_intent(i, intent)
		enemy_counter_changed.emit(i)


# ─── 권능·병사 (battle/power_rules.gd, battle/soldier_rules.gd) ───
func _register_power(
		key: String, owner_id: String, value: int, params: Dictionary = {}
) -> void:
	PowerRules.register(self, key, owner_id, value, params)


func _trigger_active_powers(phase: String, ctx: Dictionary = {}) -> void:
	PowerRules.trigger(self, phase, ctx)


func _hero_strength(owner_id: String) -> int:
	return PowerRules.hero_strength(self, owner_id)


func _run_token_attacks(owner_id: String, count: int) -> bool:
	return await SoldierRules.run_attacks(self, owner_id, count)


func _fire_token(
		owner_id: String, token_index: int, forced_target: int = -1, extra_damage: int = 0
) -> bool:
	return SoldierRules.fire(self, owner_id, token_index, forced_target, extra_damage)


# ─── 적 행동 (battle/enemy_intents.gd) ───
func _execute_intent(enemy_index: int, intent: Resource, dying: bool = false) -> void:
	# One action includes every CHARGE_UP payoff hit, but not double_action's
	# separate next intent. Local state also keeps overlapping death triggers
	# from clearing another action's targets.
	var action_block: Dictionary = {}
	_begin_enemy_action()
	await _execute_intent_effects(enemy_index, intent, action_block, dying)
	_expire_action_block(action_block)


# 적 행동 하나가 시작될 때 행동당 1회짜리 효과를 되돌린다 (시뮬레이션용 전투 관리자도 이 함수를 쓴다).
func _begin_enemy_action() -> void:
	_full_block_counter_fired = false


# 적 행동이 끝난 뒤, 공격 전에 쌓아 둔 방어 가운데 남은 것을 없애고 없앤 양을 돌려준다.
func _expire_action_block(action_block: Dictionary) -> int:
	var expired: int = 0
	for hero_id: String in action_block:
		# 거북의 권능: 공격 뒤 남은 방어 가운데 권능 값(%)만큼은 사라지지 않는다.
		var leftover: int = int(action_block[hero_id])
		var kept_pct: int = PowerRules.value_of(self, "power.block_retain", hero_id)
		expired += ResourceRules.spend_block(
				self, hero_id, leftover - int(leftover * kept_pct / 100.0)
		)
	return expired


func _execute_intent_effects(
		enemy_index: int, intent: Resource, action_block: Dictionary, dying: bool = false
) -> void:
	await EnemyIntents.execute(self, enemy_index, intent, action_block, dying)


func _execute_special(enemy_index: int, intent: Resource) -> void:
	EnemyIntents.special(self, enemy_index, intent)


func _pick_hero_target(target_type: int, enemy_index: int, action_type: int = -1) -> String:
	return Targeting.hero_for_enemy(self, target_type, enemy_index, action_type)


func _pick_highest_hp(hero_ids: Array) -> String:
	return Targeting.highest_hp(self, hero_ids)


# 강철 일격: 대상이 이번에 공격하려는가.
func _enemy_intends_attack(enemy_index: int) -> bool:
	if not is_enemy_alive(enemy_index):
		return false
	return get_enemy_current_intents(enemy_index).any(
			func(intent: Resource) -> bool:
				return intent != null and intent.action_type == IntentRes.ActionType.ATTACK
	)


func _get_active_pattern(enemy_index: int) -> Array:
	var enemy: Resource = _enemies[enemy_index]
	var phase: int = _enemy_phase[enemy_index]
	if phase < enemy.phase_patterns.size():
		return enemy.phase_patterns[phase]
	return enemy.intent_pattern


# CHANGE_AFFINITY override: 보스의 current_affinity 가 있으면 그것으로 damage_type 대체.
func _resolve_enemy_damage_type(enemy_index: int, intent_damage_type: String) -> String:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return intent_damage_type
	var affinity: String = _enemy_status[enemy_index].get("current_affinity", "")
	return affinity if affinity != "" else intent_damage_type


func _is_enemy_in_defense_mode(enemy_index: int) -> bool:
	return StatusRules.form_index(self, enemy_index) == 0


func _get_living_enemy_count() -> int:
	return _enemy_alive.count(true)


# ─── 피해·회복 (battle/damage_rules.gd) ───
static func _outgoing_damage(ctx: DamageContext) -> float:
	return ctx.outgoing()


func _deal_damage_to_enemy(
		enemy_index: int, incoming_amount: float, damage_type: String = "",
		is_crit: bool = false, source_owner: String = ""
) -> void:
	DamageRules.deal_to_enemy(
			self, enemy_index, incoming_amount, damage_type, is_crit, source_owner
	)


func _deal_damage_to_hero(
		hero_id: String, incoming_amount: float, damage_type: String = "",
		is_crit: bool = false, from_enemy_index: int = -1, action_block: Dictionary = {},
		leave_alive: bool = false
) -> void:
	DamageRules.deal_to_hero(
			self, hero_id, incoming_amount, damage_type, is_crit, from_enemy_index,
			action_block, leave_alive
	)


func _tick_hero_poison(hero_id: String) -> void:
	DamageRules.tick_hero_poison(self, hero_id)


func _tick_enemy_poison(enemy_index: int) -> void:
	DamageRules.tick_enemy_poison(self, enemy_index)


func _heal_hero_safe(hero_id: String, amount: int) -> bool:
	return DamageRules.heal_hero(self, hero_id, amount)


func _roll_crit(target_enemy_index: int, has_mark: bool, attacker: String = "") -> Dictionary:
	return DamageRules.roll_crit(self, target_enemy_index, has_mark, attacker)


func _roll_crit_enemy(has_mark: bool) -> Dictionary:
	return DamageRules.roll_enemy_crit(self, has_mark)


func _check_phase_transition(enemy_index: int) -> void:
	DamageRules.check_phase(self, enemy_index)


func combat_literal(legacy_amount: int) -> int:
	if legacy_amount <= 0:
		return legacy_amount
	var divisor: int = maxi(1, combat_unit_divisor)
	@warning_ignore("integer_division")
	return maxi(1, (legacy_amount + divisor / 2) / divisor)


# ─── 상태·자원 (battle/status_rules.gd, battle/resource_rules.gd) ───
func _apply_status_to_enemy(enemy_index: int, status_type: String, stacks: int) -> void:
	StatusRules.apply_to_enemy(self, enemy_index, status_type, stacks)


func _apply_status_to_hero(hero_id: String, status_type: String, stacks: int) -> void:
	StatusRules.apply_to_hero(self, hero_id, status_type, stacks)


# Legacy 호환 (테스트가 직접 호출). 신규 코드는 StatusRules.taunt_enemy 사용 권장.
func _set_enemy_taunt_source(enemy_index: int, hero_id: String) -> void:
	if enemy_index >= 0 and enemy_index < _enemy_status.size():
		_enemy_status[enemy_index]["taunt_source"] = hero_id


func _cleanup_hero_status_on_death(hero_id: String) -> void:
	StatusRules.forget_hero(self, hero_id)


func _gain_block(hero_id: String, amount: int) -> void:
	ResourceRules.gain_block(self, hero_id, amount)


func _spend_hero_resource(owner_id: String, key: String, cap: int) -> int:
	return ResourceRules.spend_hero_resource(self, owner_id, key, cap)


# ─── 몬스터 장치 (내부) ───
# mech_remove_enemy 로 떠난 적인가 (죽은 적은 아니다 — 단말마는 죽은 뒤에도 실행된다).
func _mech_is_gone(idx: int) -> bool:
	return idx >= 0 and idx < _mech.size() and _mech[idx].has("removed")


func _mech_ledger_of(idx: int) -> Dictionary:
	return MechanicState.ledger_of(self, idx)


func _mech_source_of(source_owner: String) -> String:
	return MechanicState.source_of(self, source_owner)


# ─── 바깥 노드 ───
# autoload GameManager 참조 — Engine.get_singleton()은 autoload를 못 찾으므로
# (autoload는 /root 아래 노드일 뿐 엔진 싱글톤이 아님) SceneTree root에서 직접 가져온다.
func _get_gm() -> Object:
	var loop: MainLoop = Engine.get_main_loop()
	if loop and loop.root:
		return loop.root.get_node_or_null("GameManager")
	return null


func _trigger_relics(trigger: int, context: Dictionary = {}) -> void:
	var game: Object = _get_gm()
	if game and game.is_inside_tree():
		game.trigger_relics(trigger, context)


# GameSettings autoload 안전 접근 — CLI test 환경에서 식별자 미인식 회피
# null(=test 환경) 시 0 반환 → 모든 await 스킵 → 동기 즉시 적용 유지
func _vfx_speed_mul() -> float:
	return _speed_setting(&"vfx_speed_multiplier")


func _turn_interval_mul() -> float:
	return _speed_setting(&"turn_interval_multiplier")


func _speed_setting(setting: StringName) -> float:
	if not is_inside_tree():
		return 0.0
	var settings: Node = get_node_or_null("/root/GameSettings")
	return settings.get(setting) if settings else 0.0


# fx 의 screen_effect 시그널(=실제 임팩트 시점) 까지 대기.
# fx 가 emit 안 하는 경우(예: 비공격 즉발) fallback_timeout 후 진행.
# ignore_before 초 안에 온 신호는 같은 카드의 다른 연출이 먼저 터진 것이므로 넘긴다.
func _await_vfx_impact(fallback_timeout: float, ignore_before: float = 0.0) -> void:
	# 단위 테스트에서는 BattleManager가 SceneTree 밖에 있으므로 즉시 완료한다.
	if not is_inside_tree() or fallback_timeout <= 0.0:
		return
	var done: Array = [false]
	var early: Array = [ignore_before > 0.0]
	var on_resolve: Callable = func() -> void:
		if not early[0]:
			done[0] = true
	vfx_impact_resolved.connect(on_resolve)
	if early[0]:
		get_tree().create_timer(ignore_before).timeout.connect(
				func() -> void: early[0] = false
		)
	get_tree().create_timer(fallback_timeout).timeout.connect(func() -> void: done[0] = true)
	while not done[0]:
		await get_tree().process_frame
	vfx_impact_resolved.disconnect(on_resolve)
