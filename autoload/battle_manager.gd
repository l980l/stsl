# autoload/battle_manager.gd
class_name BattleManagerClass
extends Node

const EffectRes = preload("res://resources/effect_resource.gd")
const CardRes  = preload("res://resources/card_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const RelicRes = preload("res://resources/relic_resource.gd")
const InteractionSys = preload("res://autoload/enemy_interaction_system.gd")
const SignatureSys = preload("res://autoload/enemy_signature_system.gd")
const Mechanics = preload("res://autoload/enemy_mechanic_system.gd")
const EliteCounters = preload("res://resources/enemies/elite_counters.gd")

# VFX 임팩트 지연 조회 — 각 VFX 스크립트의 IMPACT_DELAY 상수 참조 (단일 진실)
# 이펙트는 전투 화면이 들고 있다. 여기서는 시간표만 읽으므로 처음 쓸 때 불러온다 (시작이 빨라진다).
static var _vfx_cache: Dictionary = {}
static func _vfx(path: String) -> GDScript:
	if not _vfx_cache.has(path):
		_vfx_cache[path] = load(path)
	return _vfx_cache[path]
var _VFX_LIGHTNING_BEAM:
	get: return _vfx("res://scenes/vfx/lightning_beam_gpu.gd")
var _VFX_ICE_SHARDS:
	get: return _vfx("res://scenes/vfx/ice_shards_gpu.gd")
var _VFX_FIRE_BLAST:
	get: return _vfx("res://scenes/vfx/fire_blast_gpu.gd")
var _VFX_POISON_SPLASH:
	get: return _vfx("res://scenes/vfx/poison_splash_gpu.gd")
var _VFX_ACID_SPRAY:
	get: return _vfx("res://scenes/vfx/acid_spray_gpu.gd")
var _VFX_NEEDLE_STING:
	get: return _vfx("res://scenes/vfx/needle_sting_gpu.gd")
var _VFX_BITE_ATTACK:
	get: return _vfx("res://scenes/vfx/bite_attack_gpu.gd")
var _VFX_CLAW_ATTACK:
	get: return _vfx("res://scenes/vfx/claw_attack_gpu.gd")
var _VFX_ARROW_SHOT:
	get: return _vfx("res://scenes/vfx/arrow_shot_gpu.gd")
var _VFX_EXPLOSION_BLAST:
	get: return _vfx("res://scenes/vfx/explosion_blast_gpu.gd")
var _VFX_BLUNT_SMASH:
	get: return _vfx("res://scenes/vfx/blunt_smash_gpu.gd")
var _VFX_BULLET_SHOT:
	get: return _vfx("res://scenes/vfx/bullet_shot_gpu.gd")
var _VFX_HOLY_STRIKE:
	get: return _vfx("res://scenes/vfx/holy_strike_gpu.gd")
var _VFX_HOLY_SLASH:
	get: return _vfx("res://scenes/vfx/holy_slash_gpu.gd")
var _VFX_HOLY_ARROW:
	get: return _vfx("res://scenes/vfx/holy_arrow_gpu.gd")
var _VFX_HOLY_FIRE:
	get: return _vfx("res://scenes/vfx/holy_fire_gpu.gd")
var _VFX_HOLY_BLUNT:
	get: return _vfx("res://scenes/vfx/holy_blunt_gpu.gd")
var _VFX_DEBUFF_HEX:
	get: return _vfx("res://scenes/vfx/debuff_hex_gpu.gd")
var _VFX_VULNERABLE:
	get: return _vfx("res://scenes/vfx/vulnerable_debuff_gpu.gd")
var _VFX_WEAKEN:
	get: return _vfx("res://scenes/vfx/weaken_debuff_gpu.gd")
var _VFX_CHARM_KISS:
	get: return _vfx("res://scenes/vfx/charm_kiss_gpu.gd")
var _VFX_INFATUATION:
	get: return _vfx("res://scenes/vfx/infatuation_gpu.gd")
var _VFX_HOLY_BUFF:
	get: return _vfx("res://scenes/vfx/holy_buff_gpu.gd")
var _VFX_WARRIOR_BUFF:
	get: return _vfx("res://scenes/vfx/warrior_buff_gpu.gd")
var _VFX_DEFENSE_BUFF:
	get: return _vfx("res://scenes/vfx/defense_buff.gd")
var _VFX_HEAL_BLESSING:
	get: return _vfx("res://scenes/vfx/heal_blessing_gpu.gd")
var _VFX_POWER_UP:
	get: return _vfx("res://scenes/vfx/power_up_gpu.gd")
var _VFX_SUMMON_CIRCLE:
	get: return _vfx("res://scenes/vfx/summon_circle_gpu.gd")
var _VFX_TARGET_MARKING:
	get: return _vfx("res://scenes/vfx/target_marking_gpu.gd")
var _VFX_MIMIC:
	get: return _vfx("res://scenes/vfx/mimic_gpu.gd")
var _VFX_SACRIFICE:
	get: return _vfx("res://scenes/vfx/sacrifice_gpu.gd")
var _VFX_COUNTER_PREPARE:
	get: return _vfx("res://scenes/vfx/counter_prepare.gd")
var _VFX_STEAL_CARD:
	get: return _vfx("res://scenes/vfx/steal_card_gpu.gd")
var _VFX_SPEED_BUFF:
	get: return _vfx("res://scenes/vfx/speed_buff_gpu.gd")
var _VFX_SLOW_DEBUFF:
	get: return _vfx("res://scenes/vfx/slow_debuff_gpu.gd")
var _VFX_MORALE_BOOST:
	get: return _vfx("res://scenes/vfx/morale_boost_gpu.gd")
var _VFX_PURGE_STATUS:
	get: return _vfx("res://scenes/vfx/purge_status_gpu.gd")
var _VFX_SUMMON_BURST:
	get: return _vfx("res://scenes/vfx/summon_burst_gpu.gd")
var _VFX_TAUNT:
	get: return _vfx("res://scenes/vfx/taunt.gd")
var _VFX_DISPEL:
	get: return _vfx("res://scenes/vfx/dispel_gpu.gd")
var _VFX_FORM_CHANGE:
	get: return _vfx("res://scenes/vfx/form_change_gpu.gd")

const TOKEN_DMG_PER_STACK: int = 25
const TOKEN_MAX_STACK: int = 6
const SOLDIER_MARCH_TIME: float = 0.55  # 병사가 걸어 나오는 시간 (scenes/battle/soldier_squad.gd 의 MARCH)
const CHARM_THRESHOLD_BASE: int = 100

# Resources already use the selected units; never divide incoming card/intent
# values again. Explicit legacy mode is reserved for comparison harnesses.
var combat_unit_divisor: int = 10 if preload("res://resources/balance/combat_scale.gd").enabled() else 1
var _enemy_strength_remainders: Dictionary = {}

# Preserve the rate of repeated tiny enemy gains without fractional strength
# or rounding every authored +1 into an entire new combat point.
@warning_ignore("integer_division")
func gain_authored_enemy_strength(index: int, legacy_amount: int, source: String) -> int:
	var divisor := maxi(1, combat_unit_divisor)
	var key := "%d:%s" % [index, source]
	var total: int = int(_enemy_strength_remainders.get(key, 0)) + legacy_amount
	var gained: int = total / divisor
	_enemy_strength_remainders[key] = total % divisor
	if gained > 0:
		_apply_status_to_enemy(index, "strength", gained)
	return gained

func _combat_literal(legacy_amount: int) -> int:
	if legacy_amount <= 0:
		return legacy_amount
	var divisor: int = max(1, combat_unit_divisor)
	return max(1, int((legacy_amount + divisor / 2) / divisor))

# 치명타 시스템 — 기본 확률 5%, 마킹(marked_by) 시 +30% (총 35%), 발동 시 데미지 ×2
const CRIT_BASE_RATE: float = 0.05
const CRIT_MARK_BONUS: float = 0.30
const CRIT_MULTIPLIER: float = 2.0
const SWORDSMAN_VOW_BANK_CAP: int = 60  # 검사의 약속: 이순신 차례 끝 방어 이월 상한 (기존 단위)

# 튜토리얼 — 켜져 있는 동안 치명타는 나오지 않고, 허용한 카드와 차례 종료만 받는다 (scenes/tutorial/tutorial_coach.gd).
var tutorial_active: bool = false
var tutorial_allowed_cards: Array = []
var tutorial_allow_end_turn: bool = false
var tutorial_effect_pending: bool = false

# 의존성 주입 — 프로덕션: BattleScene이 설정, 테스트: 직접 할당
var team_mgr = null
var deck_mgr = null
var turn_interval: float = 0.0  # BattleScene이 0.2로 설정, 테스트는 기본 0.0 (await 스킵)

# 배틀 상태
var is_battle_active: bool = false
var is_player_turn: bool = false

# 적 상태
var _enemies: Array = []
var _enemy_hp: Array = []
var _enemy_alive: Array = []
var _enemy_block: Array = []
var _enemy_status: Array = []
var _enemy_intent_index: Array = []
var _enemy_phase: Array = []
var _last_attacker: Dictionary = {}
# ── 몬스터 장치 (enemy_mechanic_system.gd, resources/enemies/mechanics/README.md) ──
const MECH_MAX_ENEMIES: int = 6       # 화면 자리 수. 죽은 적도 자리를 차지한다.
const MECH_NO_SOURCE: String = "-"    # _mech_source_hint: 누구의 피해도 아님 (매혹된 적의 공격 등)
var _mech: Array = []                 # 적마다 {"ids": [장치 id], "p": {id: 매개변수}, "s": {id: 상태}}
var _mech_hero: Dictionary = {}       # hero_id → {id: 상태}
var _mech_global: Dictionary = {}     # 전역 장치 id → 상태
var _mech_ledger: Array = []          # 적마다 {"total": {hero_id: 피해}, "round": {…}, "last": {"hero", "amount"}, "poison_owner": 독을 건 영웅}
var _mech_hooks: Dictionary = {}      # 이 전투의 장치들이 구현한 훅 이름 (없는 훅은 부르지도 않는다)
var _mech_source_hint: String = ""    # 지금 들어가는 피해의 주인 (카드 효과·병사·반사)
var _mech_card_ctx: Resource = null   # 지금 효과를 넣고 있는 카드. 연출을 기다리는 동안과 병사·반사 피해에는 null
# VFX용 — 현재 행동 중인 공격자 (int=적 인덱스 / String=hero_id / null).
# _execute_intent 동안만 유효. battle_scene이 lightning 등 빔 VFX 시전자 좌표 결정에 사용.
var _vfx_caster = null

var debug_hero_invincible: bool = false

# 전투 통계 (보상 씬에서 TALLY 표시용)
var turn_count: int = 0
var damage_taken_this_battle: int = 0
# T3-MIMIC: 플레이어 턴 동안 적에게 가한 누적 데미지 — start_player_turn에서 리셋, MIMIC 인텐트가 비율로 반사
var _player_damage_this_turn: int = 0
var _in_player_turn: bool = false  # MIMIC 트래커 게이트
# 가시(엘리트 견제): 공격 카드를 해결하는 동안 그 카드 주인. 병사 공격은 제외한다.
var _thorns_attacker: String = ""
var _firing_token: bool = false

# 영웅 상태 (HP는 TeamManager가 관리)
var _hero_block: Dictionary = {}
# 성전 보상용 아군 실제 회복량 — 이번 영웅 차례 / 이번 전투 누적 (_heal_hero_safe 에서 집계).
var _team_healed_turn: int = 0
var _team_healed_battle: int = 0
# 람세스의 방패: 이번 영웅 차례에 취약한 적 공격으로 클레오파트라가 방어를 얻은 횟수.
var _vulnerable_guard_hits: int = 0
const VULNERABLE_GUARD_LIMIT: int = 3
# ── 파티 연결 개편 (resources/cards/party_link_revision.gd) ──
# 수호 천사: 이번 영웅 차례에 넘친 회복으로 준 방어. 십자군의 신앙: 이번 영웅 차례의 회복 횟수.
var _overheal_block_turn: int = 0
var _vulnerable_heal_hits: int = 0
const VULNERABLE_HEAL_LIMIT: int = 3
# 황제의 군단: 차례 시작 때 병사가 이만큼 있으면 사기를 얻는다. 정복 칙령: 방어로 세는 사기 상한.
const LEGION_MORALE_SOLDIERS: int = 3
const MORALE_GUARD_CAP: int = 5
# 황제의 포위령: '다음 카드 비용 0'을 기존 비용 할인 예약으로 표현하는 값.
const FREE_CARD_REDUCTION: int = 99
# 포격 리듬: 이번 적 행동에서 이미 반격했는가.
var _full_block_counter_fired: bool = false
# 2차 개편 (docs/game_design/card_change_plan_2026-12-25.md §7).
var _token_cap_bonus: Dictionary = {}    # hero_id → 이번 전투 병사 상한 추가분 (제국의 영광)
var _sacrificed_battle: Dictionary = {}  # hero_id → 이번 전투에서 카드로 바친 체력 합 (성녀의 화염)
const CARD_PING_LIMIT: int = 8           # 기동의 권능: 차례당 발동 횟수
var _hero_status: Dictionary = {}

# 지속 효과 (권능 카드): { "<key>": { "value": int, "owner_id": String, "params": Dictionary }, ... }
var _active_powers: Dictionary = {}

# DISCARD_PICK_DRAW 모달 대기 중 상태 (빈 Dictionary면 대기 없음)
var _pending_discard_pick: Dictionary = {}

# 이번 플레이어 턴 카드 사용 횟수 (만리 원정용)
var _cards_played_this_turn: int = 0
# 적별 카드 타입 카운터: { enemy_index: { "count": int, "fired_count": int } }
var _enemy_card_counters: Dictionary = {}
var _cards_drawn_this_turn: int = 0
var _kills_this_card: int = 0
var _enthralls_this_card: int = 0
var _in_echo_replay: bool = false
var _turn_effect_uses: Dictionary = {}

# 개체별 턴 큐 (ATB) — actor_id → 다음 차례 카운터 (작을수록 먼저)
var _turn_queue_at: Dictionary = {}
# 시간의 모래시계 (relic TIME_HOURGLASS) 카운터 — 전투 시작 시 0, 매 영웅 차례 종료마다 ++
var _hourglass_counter: int = 0
var _current_actor_id: String = ""

signal battle_started()
signal card_grew(card: Resource, amount: int)  # 학살의 칸: 처치로 카드의 피해가 자랐다 (화면이 알림을 띄운다)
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
var hit_look := ""  # 지금 적에게 들어가는 피해가 다른 종류로 보일 때 (EffectResource.look)
var intent_look := ""  # 영웅에게 들어가는 피해가 다른 종류로 보일 때 (IntentResource.look). 되받아친 피해에는 쓰지 않는다
# is_crit: 치명타 여부 (UI popup 차별 표시용). 기본 false — 기존 호출처 호환.
signal enemy_damaged(enemy_index: int, amount: int, damage_type: String, is_crit: bool)
signal hero_damaged(hero_id: String, amount: int, damage_type: String, is_crit: bool)
signal hero_block_gained(hero_id: String, amount: int)
signal status_applied(target: String, status_type: String, stacks: int)
var status_dropping := false  # 쓰거나 지워서 줄어든 값을 알리는 중. 화면은 이때 버프·디버프 동작을 하지 않는다
signal morale_changed(hero_id: String, new_value: int)
signal active_powers_changed()
signal enemy_counter_changed(enemy_index: int)
signal card_pick_requested(action: String, draw_count: int)
signal boss_phase_changed(enemy_index: int, new_phase: int)
signal enemy_spawned(enemy_index: int)  # T3-SUMMON: 런타임 적 추가 알림 (UI 갱신용)
@warning_ignore("unused_signal")
signal signature_fired(enemy_index: int, signature_name: String, target_hero_id: String)  # 신화 시그니처 발동 알림 (UI 토스트용). target_hero_id: 영웅 대상 시그니처(저주 등)의 타겟, 없으면 ""
signal counter_triggered(hero_id: String, enemy_index: int, is_major: bool)  # 카운터 발동 — VFX 트리거 (major = charge 보스 무효)
signal token_squad_called(hero_id: String, count: int)  # 병사들이 공격하러 나온다 — 화면이 줄을 세운다
signal token_attack_fired(hero_id: String, token_index: int, enemy_index: int)  # 토큰 (병사) 발사 — VFX/SFX 시각 처리용
signal mech_changed(target: String)  # 장치 표시가 달라졌다 — "enemy_3" / hero_id / ""(전부)
signal mech_toast(enemy_index: int, text_key: String, args: Array, icon: String)  # 장치 발동 알림 (icon 은 표시 칩과 같은 형식)
signal passive_buff_applied(enemy_index: int, status_type: String, value: int)  # phase_buffs / 시그너처 등 intent 외 자동 BUFF — battle_scene 이 VFX spawn 용도
signal hero_turn_skipped(hero_id: String)  # 스턴 등으로 영웅 차례 자동 종료 — 토스트·VFX 용
signal synergy_triggered(synergy_key: String, hero_id: String)  # 교차 영웅 시너지 발동 — battle_scene 토스트용
signal hero_block_vfx(hero_id: String)  # 시너지 등으로 영웅 방어도 획득 — battle_scene defense_buff VFX용
@warning_ignore("unused_signal")
signal synergy_effect_vfx(caster_hero_id: String, vfx_status: String, enemy_indices: Array)  # 시너지 데미지/상태이상 — 지정 시전자에서 VFX 발사
# 시너지 반격 — 지정 시전자→적 VFX 발사. battle_scene 이 VFX 임팩트 시점에 상태이상 적용.
signal synergy_counter_vfx(caster_hero_id: String, target_enemy_index: int, status_type: String, stacks: int)
# 시너지 아군 효과 VFX — 회복/속도버프 등. battle_scene 이 대상 전원에 VFX 재생, 임팩트 시점에 효과 적용.
signal synergy_ally_vfx(vfx_kind: String, hero_ids: Array, value: int, duration: int)
# 시너지 생명 흡수 VFX — 적 위치에서 각 아군에게 빔. battle_scene 이 적→각 아군 life_drain 재생, 임팩트 시점에 회복 적용.
signal synergy_drain_vfx(hero_ids: Array, value: int, target_enemy_index: int)

# VFX 차지 시작 — battle_scene 이 받아 caster→target VFX 재생.
# 차지(IMPACT_DELAY) 이후 데미지/상태 적용 + 기존 시그널 (hero_damaged 등) emit.
# target_hero_id: 단일 타겟의 영웅 id ("" 이면 ALL 또는 미지정)
signal intent_vfx_charge_start(enemy_index: int, intent: Resource, target_hero_id: String)
signal card_vfx_charge_start(card: Resource, target_enemy_index: int, target_hero_id: String)
# 카드의 모든 효과(VFX impact 포함)가 적용된 뒤 발생. 튜토리얼 등 순차 UI가 사용한다.
signal card_effects_resolved(card: Resource)
# fx 임팩트 도달(screen_effect) 시점 중계 — battle_scene 의 fx.screen_effect 가 emit.
# popup·SFX 동기화: timer 보정 대신 fx 의 실제 임팩트 시점에 데미지 적용.
signal vfx_impact_resolved
# 적 SPECIAL 인텐트가 카드 N장을 이번 전투 동안 exhaust 시켰을 때 (battle_scene 토스트용)
signal cards_exhausted_by_enemy(card_names: Array)

# 독 DoT tick — 데미지 시그널과 별개로 가스 VFX/SFX 트리거 (target = "enemy_X" 또는 hero_id)
signal poison_tick_applied(target: String, amount: int)

# 차지 중 카드의 예측 누적 데미지 — UI 가 사망 예정 적 dim/비활성화 + 추가 ATTACK 카드 거부
var _pending_dmg_to_enemy: Dictionary = {}  # enemy_index(int) → int
# 적 SPECIAL remove_card 로 이번 전투 동안 빼앗긴 카드 (전투 종료 시 draw_pile 복원)
var _enemy_stolen_cards: Array = []

# GameSettings autoload 안전 접근 — CLI test 환경에서 식별자 미인식 회피
# null(=test 환경) 시 0 반환 → 모든 await 스킵 → 동기 즉시 적용 유지
func _vfx_speed_mul() -> float:
	if not is_inside_tree():
		return 0.0
	var gs := get_node_or_null("/root/GameSettings")
	return gs.vfx_speed_multiplier if gs else 0.0

func _turn_interval_mul() -> float:
	if not is_inside_tree():
		return 0.0
	var gs := get_node_or_null("/root/GameSettings")
	return gs.turn_interval_multiplier if gs else 0.0

# ── VFX 임팩트 지연 (초) — vfx_speed_multiplier 적용된 값 ──
func _vfx_impact_delay_for_damage_type(dtype: String) -> float:
	var base: float = 0.0
	match dtype:
		"lightning":   base = _VFX_LIGHTNING_BEAM.IMPACT_DELAY
		"ice":         base = _VFX_ICE_SHARDS.IMPACT_DELAY
		"fire":        base = _VFX_FIRE_BLAST.IMPACT_DELAY
		"poison":      base = _VFX_POISON_SPLASH.IMPACT_DELAY
		"acid_spray":  base = _VFX_ACID_SPRAY.IMPACT_DELAY
		"needle_sting": base = _VFX_NEEDLE_STING.IMPACT_DELAY
		"bite_attack": base = _VFX_BITE_ATTACK.IMPACT_DELAY
		"claw_attack": base = _VFX_CLAW_ATTACK.IMPACT_DELAY
		"projectile":  base = _VFX_ARROW_SHOT.IMPACT_DELAY
		"explosive":   base = _VFX_EXPLOSION_BLAST.IMPACT_DELAY
		"blunt":       base = _VFX_BLUNT_SMASH.IMPACT_DELAY
		"bullet":      base = _VFX_BULLET_SHOT.IMPACT_DELAY
		"holy_strike": base = _VFX_HOLY_STRIKE.IMPACT_DELAY
		"holy_slash":  base = _VFX_HOLY_SLASH.IMPACT_DELAY
		"holy_bolt", "holy_arrow": base = _VFX_HOLY_ARROW.IMPACT_DELAY
		"holy_fire":   base = _VFX_HOLY_FIRE.IMPACT_DELAY
		"holy_blunt":  base = _VFX_HOLY_BLUNT.IMPACT_DELAY
		"curse":       base = _VFX_DEBUFF_HEX.IMPACT_DELAY  # curse 공격 = debuff hex 빔
		"charm":       base = _VFX_CHARM_KISS.IMPACT_DELAY
		_:             base = 0.0  # slash 등 impact-only — 즉발
	return base * _vfx_speed_mul()

func _vfx_impact_delay_for_status(stype: String) -> float:
	var base: float = 0.0
	if stype == "weak":
		base = _VFX_WEAKEN.IMPACT_DELAY
	elif stype == "vulnerable":
		base = _VFX_VULNERABLE.IMPACT_DELAY
	elif stype == "charm":
		base = _VFX_CHARM_KISS.IMPACT_DELAY
	elif stype == "enthrall":
		base = _VFX_INFATUATION.IMPACT_DELAY
	elif stype == "poison":
		base = _VFX_POISON_SPLASH.IMPACT_DELAY
	elif stype in HEX_STATUSES:
		base = _VFX_DEBUFF_HEX.IMPACT_DELAY
	elif stype.begins_with("power."):
		base = _VFX_HOLY_BUFF.IMPACT_DELAY  # holy_buff / warrior_buff 동일 차지
	return base * _vfx_speed_mul()

# 전용 연출이 없어 저주 빔을 함께 쓰는 상태이상
const HEX_STATUSES := ["heal_block", "silence", "stun"]

# 몸에 거는 연출이 터지기까지의 시간(초, 속도 설정을 곱하기 전)
func _look_delay(look: String) -> float:
	match look:
		"power":     return _VFX_WARRIOR_BUFF.IMPACT_DELAY
		"block":     return _VFX_DEFENSE_BUFF.IMPACT_DELAY
		"heal":      return _VFX_HEAL_BLESSING.IMPACT_DELAY
		"speed":     return _VFX_SPEED_BUFF.IMPACT_DELAY
		"slow":      return _VFX_SLOW_DEBUFF.IMPACT_DELAY
		"morale":    return _VFX_MORALE_BOOST.IMPACT_DELAY
		"sacrifice": return _VFX_SACRIFICE.IMPACT_DELAY
		"purge":     return _VFX_PURGE_STATUS.IMPACT_DELAY
		"summon":    return _VFX_SUMMON_BURST.IMPACT_DELAY
		"taunt":     return _VFX_TAUNT.IMPACT_DELAY
		"mark":      return _VFX_TARGET_MARKING.IMPACT_DELAY
	return 0.0

# 적 인텐트 차지 시간
func _intent_vfx_impact_delay(intent: Resource) -> float:
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			return _vfx_impact_delay_for_damage_type(intent.vfx_type())
		IntentRes.ActionType.BUFF:
			# 적 자기 강화 — block(defense_buff) / power.*(warrior_buff)
			return _look_delay({"block": "block", "speed_bonus": "speed"}.get(intent.status_type, "power")) * _vfx_speed_mul()
		IntentRes.ActionType.DEBUFF:
			if intent.status_type in ["speed_penalty", "taunt"]:
				return _look_delay("slow" if intent.status_type == "speed_penalty" else "taunt") * _vfx_speed_mul()
			# 침처럼 공격 연출로 거는 상태이상은 그 공격이 닿을 때
			var hit := _vfx_impact_delay_for_damage_type(intent.damage_type)
			if hit > 0.0:
				return hit
			return _vfx_impact_delay_for_status(intent.status_type)
		IntentRes.ActionType.CHARGE_UP:
			return _VFX_POWER_UP.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.SUMMON:
			return _VFX_SUMMON_CIRCLE.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.WARD:
			return _VFX_DEFENSE_BUFF.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.HEAL_ALLY:
			return _VFX_HEAL_BLESSING.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.BUFF_ALLY:
			# block 이면 defense_buff, 그 외 warrior_buff
			var base: float = _VFX_DEFENSE_BUFF.IMPACT_DELAY if intent.status_type == "block" else _VFX_WARRIOR_BUFF.IMPACT_DELAY
			return base * _vfx_speed_mul()
		IntentRes.ActionType.MARK_TARGET:
			return _VFX_TARGET_MARKING.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.MIMIC:
			return _VFX_MIMIC.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.SACRIFICE:
			return _VFX_SACRIFICE.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.COUNTER_PREPARE:
			return _VFX_COUNTER_PREPARE.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.SPECIAL:
			# remove_card variant (또는 미설정·"weak") 만 steal_card VFX
			var v: String = intent.status_type
			if v == "" or v == "weak" or v == "remove_card":
				return _VFX_STEAL_CARD.IMPACT_DELAY * _vfx_speed_mul()
			var look := special_look(v)
			return (_VFX_DEBUFF_HEX.IMPACT_DELAY if look == "hex" else _look_delay(look)) * _vfx_speed_mul()
		IntentRes.ActionType.DISPEL:
			return _VFX_DISPEL.IMPACT_DELAY * _vfx_speed_mul()
		IntentRes.ActionType.FORM_SWITCH:
			return _VFX_FORM_CHANGE.IMPACT_DELAY * _vfx_speed_mul()
		_:
			return 0.0

# 카드 빼앗기 말고 다른 SPECIAL 의 연출. hex = 영웅 모두에게 거는 저주, mark = 노린 영웅, 나머지는 자기 몸
func special_look(variant: String) -> String:
	if variant.begins_with("cleanse_"):
		return "purge"
	match variant.get_slice(":", 1) + ":" + variant.get_slice(":", 2):
		"riddle:", "hero_weakness:inflict":
			return "hex"
		"hero_weakness:shift":
			return "power"
		"doom:":
			return "mark"
	return ""

# ── 카드 연출 순서표 ──
# 화면(battle_scene)이 띄우는 것과 효과가 들어가는 시각이 모두 card_vfx_steps 하나에서 나온다.
# 규칙 효과의 연출: rule_id → [묶음, 연출, 누구에게(self/ally/heroes/others/target/enemies)]
const RULE_LOOKS := {
	"ally_attack_discount": ["ally", "power", "ally"],
	"ally_next_card_free": ["ally", "power", "ally"],
	"allies_next_turn_energy": ["ally", "power", "others"],
	"heal_ally_if_owner_hp_below": ["heal", "heal", "ally"],
	"heal_if_enemy_debuff": ["heal", "heal", "self"],
	"overflow_heal": ["heal", "heal", "ally"],
	"block_to_heal": ["heal", "heal", "ally"],
	"block_transfer": ["block", "block", "ally"],
	"block_ally_if_owner_survives": ["block", "block", "ally"],
	"block_if_target_survives": ["block", "block", "self"],
	"block_per_prior_card": ["block", "block", "self"],
	"formation_block": ["block", "block", "self"],
	"discard_up_to_one_for_block": ["block", "block", "self"],
	"charm_to_block": ["block", "block", "self"],
	"formation_drill": ["block", "block", "heroes"],
	"team_block_consume_morale": ["block", "block", "heroes"],
	"sacrifice_bank_team_block": ["block", "block", "heroes"],
	"morale_if_survives": ["buff", "morale", "self"],
	"marked_scout": ["mark", "mark", "target"],
	"purge_to_poison": ["debuff", "poison", "enemies"],
	"poison_by_debuff": ["debuff", "poison", "enemies"],
	"poison_existing_all_bonus": ["debuff", "poison", "enemies"],
	"extend_enemy_debuffs": ["debuff", "weak", "enemies"],
}
# 패·기력·비용만 바꾸는 규칙. 몸에 걸리는 것이 없으니 연출을 기다리지 않고 바로 들어간다.
const _HAND_RULES := ["add_card_to_hand", "target_low_hp_draw", "discard_for_draw", "bank_draw", "combo_energy_once", "third_card_draw_once", "hand_empty_energy_once", "next_cards_cost_reduction", "next_attack_cost_reduction", "guard_attack_discount", "weak_enemy_draw", "morale_attack_discount",
	# 바로 이어 내는 카드가 쓰는 장부. 연출을 기다리면 다음 카드가 놓친다.
	"next_attack_first_hit_bonus", "duel_preparation", "cleanse_self_weak_vulnerable_if_hand_empty", "raise_token_cap"]
# 맞은 적이 살아남았는지는 공격이 닿은 순간에 정해진다. 연출을 기다리는 사이 다른 카드가 처치해도 그대로 준다.
const _SURVIVE_RULES := ["block_if_target_survives", "morale_if_survives"]
var _lived_at_hit := false

# 효과 하나의 연출 {"group", "look", "units"} — 없으면 빈 사전. 같은 묶음은 한 번만 뜬다.
func _effect_look(card: Resource, e: Resource, target_enemy_index: int, target_hero_id: String) -> Dictionary:
	var owner: String = card.owner_id
	var ally: String = target_hero_id if target_hero_id != "" else owner
	var foe: Array = ["enemy_%d" % target_enemy_index]
	if e.damage_type != "":
		var hit: Array = foe
		if e.target == "ALL":
			hit = _units_of("enemies", owner)
		elif e.effect_type == EffectRes.EffectType.MULTI_HIT_RANDOM:
			hit = []
			for i: int in vfx_picks:
				if not "enemy_%d" % i in hit:
					hit.append("enemy_%d" % i)
		return {"group": "attack", "look": "hit", "units": hit}
	# 지금 상태로는 회복·방어가 생기지 않는 규칙은 그 연출을 띄우지 않는다
	match e.rule_id:
		"heal_if_enemy_debuff":
			if target_enemy_index < 0 or target_enemy_index >= _enemy_status.size() or int(_enemy_status[target_enemy_index].get(e.rule_params.status, 0)) <= 0:
				return {}
		"block_to_heal":
			if int(_hero_block.get(ally, 0)) <= 0:
				return {"group": "buff", "look": "power", "units": [owner]}
		"block_per_prior_card":
			if deck_mgr == null or deck_mgr.get_cards_played_this_turn(owner) <= 1:
				return {"group": "buff", "look": "power", "units": [owner]}
	if RULE_LOOKS.has(e.rule_id):
		var r: Array = RULE_LOOKS[e.rule_id]
		return {"group": r[0], "look": r[1], "units": [ally] if r[2] == "ally" else foe if r[2] == "target" else _units_of(r[2], owner)}
	match e.rule_id:
		"resource_to_block":
			return {"group": "block", "look": "block", "units": _units_of("heroes" if e.target == "ALL" else "self", owner)}
		"curse_weave":
			var cursed: bool = target_enemy_index >= 0 and target_enemy_index < _enemy_status.size() and _enemy_status[target_enemy_index].get("vulnerable", 0) > 0
			return {"group": "debuff", "look": "weak" if cursed else "vulnerable", "units": foe}
		"revive_or_heal":
			if team_mgr != null and team_mgr.get_living_heroes().size() == team_mgr.heroes.size():
				return {"group": "heal", "look": "heal", "units": [ally]}
		"duel_counts_solo":
			return {}
		"poison_seed_spread":
			if target_enemy_index >= 0 and target_enemy_index < _enemy_status.size() and int(_enemy_status[target_enemy_index].get("poison_dmg", 0)) > 0:
				return {"group": "debuff", "look": "poison", "units": _units_of("enemies", owner).filter(func(u: String) -> bool: return u != foe[0])}
			return {"group": "debuff", "look": "poison", "units": foe}
		"recruit_or_draw":
			if int(_hero_status.get(owner, {}).get("tokens", 0)) < TOKEN_MAX_STACK:
				return {"group": "summon", "look": "summon", "units": [owner]}
	match e.effect_type:
		EffectRes.EffectType.APPLY_STATUS:
			if e.status_type.begins_with("power.") or e.target == "SELF":
				return {"group": "buff", "look": "power", "units": [owner]}
			if e.status_type == "duel_lock":
				return {"group": "mark", "look": "mark", "units": foe}
			if e.status_type in ["weak", "vulnerable", "charm", "enthrall", "poison", "taunt"]:
				return {"group": "debuff", "look": e.status_type, "units": _units_of("enemies", owner) if e.target == "ALL" else foe}
		EffectRes.EffectType.CHARM:
			return {"group": "debuff", "look": "charm", "units": _units_of("enemies", owner) if e.target == "ALL" else foe}
		EffectRes.EffectType.DEBUFF_SPEED:
			return {"group": "debuff", "look": "slow", "units": _units_of("enemies", owner) if e.target == "ALL" else foe}
		EffectRes.EffectType.MARK_ENEMY:
			return {"group": "mark", "look": "mark", "units": foe}
		EffectRes.EffectType.HEAL:
			return {"group": "heal", "look": "heal", "units": [_heal_target(e, owner, target_hero_id)]}
		EffectRes.EffectType.HEAL_ALL:
			return {"group": "heal", "look": "heal", "units": _units_of("heroes", owner)}
		EffectRes.EffectType.HEAL_PER_DEAD_ALLY:
			if team_mgr != null and team_mgr.get_living_heroes().size() < team_mgr.heroes.size():
				return {"group": "heal", "look": "heal", "units": _units_of("heroes" if e.target == "ALL" else "self", owner)}
		EffectRes.EffectType.BLOCK:
			return {"group": "block", "look": "block", "units": [ally if e.target == "ALLY" else owner]}
		EffectRes.EffectType.FORMATION_BLOCK, EffectRes.EffectType.BLOCK_PER_CARDS_PLAYED:
			return {"group": "block", "look": "block", "units": [owner]}
		EffectRes.EffectType.MORALE_TO_BLOCK:
			if _hero_status.get(owner, {}).get("morale", 0) > 0 or _card_gives_morale(card):
				return {"group": "block", "look": "block", "units": [owner]}
		EffectRes.EffectType.BLOCK_ALL, EffectRes.EffectType.CONSUME_TEAM_MORALE:
			return {"group": "block", "look": "block", "units": _units_of("heroes", owner)}
		EffectRes.EffectType.SUMMON_TOKEN:
			var cap := get_token_cap(owner)
			for other: Resource in card.effects:  # 이 카드가 먼저 늘리는 상한
				if other.rule_id == "raise_token_cap":
					cap = maxi(cap, int(other.rule_params.cap))
			if int(_hero_status.get(owner, {}).get("tokens", 0)) < cap:
				return {"group": "summon", "look": "summon", "units": [owner]}
		EffectRes.EffectType.PURGE_STATUS:
			return {"group": "purge", "look": "purge", "units": _units_of("heroes" if e.target in ["ALL", "ALL_ALLIES"] else "self", owner)}
		EffectRes.EffectType.BUFF_SPEED:
			return {"group": "buff", "look": "speed", "units": _units_of("heroes", owner) if e.target == "ALL_ALLIES" else [ally if e.target == "ALLY" else owner]}
		EffectRes.EffectType.SACRIFICE_HP:
			return {"group": "buff", "look": "sacrifice", "units": [owner]}
		EffectRes.EffectType.GAIN_MORALE:
			return {"group": "buff", "look": "morale", "units": [owner]}
	return {}

func _card_gives_morale(card: Resource) -> bool:
	return card.effects.any(func(e: Resource) -> bool: return e.effect_type == EffectRes.EffectType.GAIN_MORALE)

func _units_of(who: String, owner: String) -> Array:
	if who == "self" or team_mgr == null:
		return [owner]
	if who == "enemies":
		return range(_enemies.size()).filter(func(i: int) -> bool: return _enemy_alive[i]).map(func(i: int) -> String: return "enemy_%d" % i)
	var ids: Array = team_mgr.get_living_heroes().map(func(h: Resource) -> String: return h.hero_id)
	if who == "others":
		ids.erase(owner)
	return ids

# HEAL 이 회복시킬 영웅
func _heal_target(effect: Resource, owner: String, target_hero_id: String) -> String:
	if effect.target != "LOWEST_HP":
		return target_hero_id if effect.target != "SELF" and target_hero_id != "" else owner
	var min_ratio: float = 2.0
	var heal_id := owner
	for hero in team_mgr.get_living_heroes():
		var ratio: float = float(team_mgr.get_current_hp(hero.hero_id)) / float(max(1, hero.max_hp))
		if ratio < min_ratio:
			min_ratio = ratio
			heal_id = hero.hero_id
	return heal_id

# 연출이 뜬 뒤 터지기까지의 시간(초, 속도 설정을 곱하기 전)
func _step_delay(e: Resource, look: String, target_enemy_index: int) -> float:
	var mul := _vfx_speed_mul()
	if mul <= 0.0:
		return 0.0
	if look == "hit":
		return _vfx_impact_delay_for_damage_type(e.vfx_type()) / mul
	# 반하게 될 적에게는 매혹 빔(긴 차지)이 간다
	if look == "charm" and e.effect_type == EffectRes.EffectType.CHARM:
		var foes: Array = range(_enemies.size()) if e.target == "ALL" else [target_enemy_index]
		if foes.any(func(i: int) -> bool: return will_enthrall_enemy(i, e.value)):
			look = "enthrall"
	var body := _look_delay(look)
	return body if body > 0.0 else _vfx_impact_delay_for_status(look) / mul

# 이 카드가 차례로 띄우는 연출. [{"group", "look", "units", "effect", "start": 뜨는 시각, "at": 터지는 시각}]
# 효과는 적힌 순서대로 들어가므로, 뒤에 적힌 연출이 앞의 것보다 먼저 터지지 않게 늦춰 띄운다.
func card_vfx_steps(card: Resource, target_enemy_index: int = -1, target_hero_id: String = "") -> Array:
	var steps: Array = []
	var groups := {}
	var last := 0.0
	for e: Resource in card.effects:
		if e.condition != "" and e.damage_type == "" and not _evaluate_condition(e.condition, card):
			continue
		var step := _effect_look(card, e, target_enemy_index, target_hero_id)
		if step.is_empty() or groups.has(step["group"]):
			continue
		# 공격에 딸린 저주는 공격이 닿을 때 함께 걸린다. 공격이 가지 않는 적에게만 따로 띄운다.
		var beside: bool = step["group"] == "debuff" and groups.has("attack")
		if beside:
			step["units"] = step["units"].filter(func(u: String) -> bool: return not u in groups["attack"])
			if step["units"].is_empty():
				continue
		groups[step["group"]] = step["units"]
		var delay := _step_delay(e, step["look"], target_enemy_index)
		step["effect"] = e
		if e.rule_id in _SURVIVE_RULES:
			step["foe"] = target_enemy_index
		step["start"] = 0.0 if steps.is_empty() else maxf(0.0 if beside else steps.size() * VFX_STEP_DELAY, last - delay)
		step["at"] = step["start"] + delay
		last = step["at"]
		steps.append(step)
	return steps

# 효과가 속한 연출 묶음 ("none" = 연출 없음)
func _effect_vfx_group(effect: Resource, card: Resource = null) -> String:
	if card == null:
		card = CardRes.new()
		card.effects.append(effect)
	return _effect_look(card, effect, 0, "").get("group", "none")

# 이 효과가 들어갈 연출. 없으면 빈 사전
func _step_of(steps: Array, card: Resource, effect: Resource, target_enemy_index: int, target_hero_id: String) -> Dictionary:
	if effect.rule_id in _HAND_RULES and effect.damage_type == "":
		return {}
	var group: String = _effect_look(card, effect, target_enemy_index, target_hero_id).get("group", "")
	for want: String in [group, "attack"] if group == "debuff" else [group]:
		for step: Dictionary in steps:
			if step["group"] == want:
				return step
	return {}

# 한 카드에 연출이 여럿이면 화면은 0.25초 간격으로 차례로 띄운다. 이 효과의 연출이 뜨기까지의 시간.
const VFX_STEP_DELAY := 0.25
# 무기가 닿는 순간에 맞추려고 화면이 이펙트를 늦춘 시간(초). battle_scene 이 *_vfx_charge_start 를 받는 즉시 적는다.
var motion_wait := 0.0
# 지금 내는 카드의 연출 순서표와, 무작위 연타가 맞힐 적 번호. card_vfx_charge_start 를 보내기 직전에 정한다.
var vfx_steps: Array = []
var vfx_picks: Array = []

# 카드를 낸 뒤 동작이 맞출 이펙트가 닿기까지의 시간. 공격이 있으면 공격, 다음은 날아가는 저주, 없으면 처음 뜨는 이펙트.
func card_impact_delay(steps: Array) -> float:
	var hits: Array = steps.filter(func(s: Dictionary) -> bool: return s["look"] == "hit")
	var thrown: Array = steps.filter(func(s: Dictionary) -> bool: return s["look"] in ["weak", "vulnerable", "poison", "enthrall", "charm", "mark"])
	for s: Dictionary in hits + thrown + steps:
		return s["at"] * _vfx_speed_mul()
	return 0.0

func intent_impact_delay(intent: Resource) -> float:
	return _intent_vfx_impact_delay(intent)

# 그 적의 공격 가운데 가장 센 것 (공격이 둘 이상이고 차이가 뚜렷할 때) — 큰 동작과 잔상을 쓴다
func is_heavy_intent(enemy_index: int, intent: Resource) -> bool:
	var er: Resource = get_enemy(enemy_index)
	if er == null:
		return false
	var low := 99999
	var high := 0
	for list in [er.intent_pattern] + er.phase_patterns:
		for it in list:
			if it.action_type == IntentRes.ActionType.ATTACK:
				low = mini(low, it.value)
				high = maxi(high, it.value)
	return intent.value >= high and high >= low * 1.4

# 차지 중 카드의 예측 데미지 — UI 가 사망 예정 적을 즉시 dim/비활성화 + 추가 ATTACK 거부
signal pending_damage_changed(enemy_index: int)

# 적 인텐트 표시용 — strength·weak·FORM_SWITCH·counter_pool 적용된 실제 데미지 추정
# (치명타·dnd·타겟별 vulnerable 은 미포함 — 실제 경로의 _execute_intent 와 버킷 동일)
func get_intent_display_damage(enemy_index: int, intent: Resource) -> int:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return intent.value
	var status: Dictionary = _enemy_status[enemy_index]
	var ctx := DamageContext.new()
	ctx.base = intent.value
	# strength → flat (실제 경로 동일)
	ctx.flat = status.get("strength", 0)
	# counter_pool → flat 가산 (실제 경로 동일: _atk_ctx.flat += counter_pool)
	ctx.flat += status.get("counter_pool", 0)
	# weak → out_pct -0.25
	if status.get("weak", 0) > 0:
		ctx.out_pct -= 0.25
	# FORM_SWITCH offense → out_pct +0.5
	if _is_enemy_in_offense_mode(enemy_index):
		ctx.out_pct += 0.5
	if intent.action_type == IntentRes.ActionType.ATTACK and _mech_hooks.has(&"enemy_outgoing"):
		Mechanics.fire_owner(self, &"enemy_outgoing", enemy_index, {"ctx": ctx, "intent": intent, "preview": true})
	# crit_mult = 1.0, dnd_mult = 1.0 (미리보기: 확률·1회성 미포함)
	return compute_damage(ctx)

func _card_has_damage(card: Resource) -> bool:
	for effect in card.effects:
		if effect.damage_type != "":
			return true
	return false

# UI 용 — 단일 DAMAGE effect 의 buff/debuff 반영 데미지 (1회 hit 기준).
# target_enemy_index >= 0 시 그 적의 vulnerable/황제의무도 추가 반영. -1 면 hero 측만.
# DAMAGE 아니면 effect.value 그대로.
# 치명타·dnd 는 미포함 (실제 경로 _apply_card_effects 와 동일 버킷, 비치명타 기준)
func estimate_effect_damage(effect: Resource, owner_id: String, target_enemy_index: int = -1, card: Resource = null) -> int:
	if effect.rule_id == "poison_tick_now":
		return _card_effect_base_damage(effect, owner_id, target_enemy_index, true)
	if effect.rule_id == "paired_draw_damage":
		var pair_ctx := DamageContext.new()
		pair_ctx.base = _paired_draw_damage(owner_id, effect.rule_params)
		if target_enemy_index >= 0 and target_enemy_index < _enemy_status.size():
			var pair_status: Dictionary = _enemy_status[target_enemy_index]
			if pair_status.get("invuln", 0) > 0:
				return 0
			if pair_status.get("vulnerable", 0) > 0:
				pair_ctx.in_pct += 0.5
			if pair_status.get("duel_lock", 0) > 0 and pair_status.get("duel_lock_owner", "") == owner_id:
				pair_ctx.in_pct += 0.5
			if _is_enemy_in_defense_mode(target_enemy_index):
				pair_ctx.mitigation.append(0.5)
		return compute_damage(pair_ctx)
	if effect.effect_type not in [EffectRes.EffectType.DAMAGE, EffectRes.EffectType.CONDITIONAL_DMG]:
		return effect.value
	var owner_status: Dictionary = _hero_status.get(owner_id, {})
	var ctx := DamageContext.new()
	ctx.base = _card_effect_base_damage(effect, owner_id, target_enemy_index, true)
	# 성녀의 화염: 이 카드가 먼저 바칠 체력도 미리 센다.
	if effect.rule_id == "sacrifice_total_damage_all" and card != null:
		var upcoming: int = 0
		for own_effect in card.effects:
			if own_effect.effect_type == EffectRes.EffectType.SACRIFICE_HP:
				upcoming += own_effect.value
		ctx.base = effect.value + _sacrifice_bonus(owner_id, effect.rule_params, upcoming)
	# strength → flat
	ctx.flat = _hero_strength(owner_id)
	# 검사의 결의 — 카드를 넘겨받았고 그 카드가 이번 차례 첫 공격이 될 때만 반영
	ctx.out_pct += _attack_pct_preview(card)
	# weak → out_pct -0.25
	if owner_status.get("weak", 0) > 0:
		ctx.out_pct -= 0.25
	if target_enemy_index >= 0 and target_enemy_index < _enemy_status.size():
		var t_status: Dictionary = _damage_status_after_spend(effect, _enemy_status[target_enemy_index])
		if t_status.get("duel_lock", 0) > 0 and t_status.get("duel_lock_owner", "") == owner_id:
			ctx.in_pct += 0.5
		# FORM_SWITCH offense → out_pct +0.5 (적이 공격자인 경우는 없으므로 영웅 측 카드 기준 불필요)
		# vulnerable → in_pct +0.5
		if t_status.get("vulnerable", 0) > 0:
			ctx.in_pct += 0.5
	# crit_mult = 1.0, dnd_mult = 1.0 (미리보기: 확률·1회성 미포함)
	return compute_damage(ctx)

# Pure projection used by card text and the queued-damage indicator.
func _card_effect_base_damage(effect: Resource, owner_id: String, target: int, before_play: bool = false) -> int:
	var st: Dictionary = _hero_status.get(owner_id, {})
	var enemy_st: Dictionary = _enemy_status[target] if target >= 0 and target < _enemy_status.size() else {}
	var p: Dictionary = effect.rule_params
	match effect.rule_id:
		"poison_tick_now": return int(enemy_st.get("poison_dmg", 0)) if enemy_st.get("poison_dur", 0) > 0 else 0
		"block_multi_hit": return effect.value + mini(_hero_block.get(owner_id, 0), p.consume_cap)
		"debuff_cash_damage":
			var spent := 0
			for key in p.statuses:
				spent += mini(int(enemy_st.get(key, 0)), int(p.consume_cap))
			return effect.value + spent * effect.bonus_value
		"marked_cash_all": return effect.value + (effect.bonus_value if owner_id in enemy_st.get("marked_by", []) else 0)
		"duel_status_damage": return effect.bonus_value if _solo_condition_met(owner_id) and enemy_st.get(p.status, 0) >= int(p.consume) else effect.value
		"paired_draw_damage": return _paired_draw_damage(owner_id, p)
		"morale_spend_damage": return effect.bonus_value if st.get("morale", 0) >= int(p.consume) else effect.value
		"block_damage_all": return effect.value + _hero_block.get(owner_id, 0)
		"cards_played_damage_all":
			var played: int = (deck_mgr.get_cards_played_this_turn(owner_id) if deck_mgr else 0) + (1 if before_play else 0)
			return effect.value + maxi(1, played) * effect.bonus_value
		"morale_all_damage": return effect.value + mini(int(st.get("morale", 0)), int(p.consume_cap)) * effect.bonus_value
		"token_count_damage_all": return effect.value + int(st.get("tokens", 0)) * effect.bonus_value
		"sacrifice_total_damage_all": return effect.value + _sacrifice_bonus(owner_id, p)
		"intent_punish_damage": return effect.bonus_value if _enemy_intends_attack(target) else effect.value
		"heal_turn_damage", "heal_battle_damage": return _heal_cash_damage(effect)
		"consume_own_block": return effect.value + int(mini(_hero_block.get(owner_id, 0), p.consume_cap) * float(p.multiplier))
		"consume_own_tokens", "consume_own_tokens_all": return effect.value + mini(st.get("tokens", 0), p.get("consume_cap", p.get("consume", 0))) * effect.bonus_value
		"team_morale_damage", "team_token_damage":
			var total := 0
			var key := "morale" if effect.rule_id == "team_morale_damage" else "tokens"
			if team_mgr:
				for hero in team_mgr.get_living_heroes():
					total += int(_hero_status.get(hero.hero_id, {}).get(key, 0))
			return effect.value + mini(total * effect.bonus_value, p.cap)
		"damage_per_debuff_type":
			var count := 0
			for key in ["weak", "vulnerable", "charm"]:
				if enemy_st.get(key, 0) > 0:
					count += 1
			if enemy_st.get("poison_dmg", 0) > 0 and enemy_st.get("poison_dur", 0) > 0:
				count += 1
			return effect.value + mini(count, p.cap) * effect.bonus_value
		"consume_charm_damage": return effect.value + mini(enemy_st.get("charm", 0), p.consume_cap) * effect.bonus_value
		"poison_burst_multiplier": return int(enemy_st.get("poison_dmg", 0)) * int(p.multiplier) if enemy_st.get("poison_dur", 0) > 0 else 0
		"sacrifice_bank_payoff": return effect.value + mini(st.get("sacrifice_bank", 0), p.consume_cap)
		"other_card_this_turn_damage":
			var prior: int = deck_mgr.get_cards_played_this_turn(owner_id) if deck_mgr else 0
			return effect.bonus_value if prior >= (1 if before_play else 2) else effect.value
	if effect.effect_type == EffectRes.EffectType.CONDITIONAL_DMG:
		match effect.status_type:
			"low_hp", "very_low_hp":
				var owner: Resource = team_mgr.get_hero(owner_id) if team_mgr else null
				var threshold := 30 if effect.status_type == "very_low_hp" else 50
				if owner != null and team_mgr.get_current_hp(owner_id) * 100 <= owner.max_hp * threshold:
					return effect.bonus_value
			"morale":
				if st.get("morale", 0) > 0:
					return effect.bonus_value
			"has_poison":
				if enemy_st.get("poison_dmg", 0) > 0:
					return effect.bonus_value
			"has_poison_1", "has_poison_2", "has_poison_5", "has_poison_10":
				var gate: int = effect.status_type.trim_prefix("has_poison_").to_int()
				if gate >= 5:
					gate = _combat_literal(gate)
				if enemy_st.get("poison_dmg", 0) >= gate:
					return effect.bonus_value
			"enemy_count_1":
				if _solo_condition_met(owner_id):
					return effect.bonus_value
			"has_debuffs_3":
				var count := int(enemy_st.get("weak", 0) > 0) + int(enemy_st.get("vulnerable", 0) > 0) + int(enemy_st.get("poison_dmg", 0) > 0)
				if count >= 3:
					return effect.bonus_value
			"cards_played_before":
				if deck_mgr and deck_mgr.get_cards_played_this_turn(owner_id) >= (1 if before_play else 2):
					return effect.bonus_value
			"team_hp_below_30":
				if team_mgr:
					for hero in team_mgr.get_living_heroes():
						if team_mgr.get_current_hp(hero.hero_id) * 100 <= hero.max_hp * 30:
							return effect.bonus_value
			"hand_size_0":
				if deck_mgr and deck_mgr.get_hand(owner_id).size() <= (1 if before_play else 0):
					return effect.bonus_value
			"enemy_hp_below_30", "enemy_hp_below_50":
				var threshold := 30 if effect.status_type.ends_with("30") else 50
				if target >= 0 and target < _enemies.size() and _enemy_hp[target] * 100 <= _enemies[target].max_hp * threshold:
					return effect.bonus_value
	return effect.value

func _damage_status_after_spend(effect: Resource, source: Dictionary) -> Dictionary:
	if effect.rule_id != "debuff_cash_damage":
		return source
	var projected := source.duplicate(true)
	for key in effect.rule_params.statuses:
		projected[key] = maxi(0, int(projected.get(key, 0)) - int(effect.rule_params.consume_cap))
	return projected

@warning_ignore("integer_division")
func _paired_draw_damage(owner_id: String, params: Dictionary) -> int:
	var draws: int = deck_mgr.get_draws_this_turn(owner_id) if deck_mgr else 0
	if draws <= 0:
		return 0
	return (draws / 2) * int(params.per_pair) + (draws % 2) * int(params.per_odd) + int(params.get("upgrade_bonus", 0))

# 카드의 단일 타겟/ALL 데미지 추정 — compute_damage 파이프라인 사용 (실제 경로 동일 버킷)
# 결과: enemy_index → 예측 데미지 합 (hit_count 포함)
# 치명타·dnd·bonus_per_hit 는 미포함 (확률·1회성)
func _estimate_card_damage(card: Resource, target_enemy_index: int) -> Dictionary:
	var result: Dictionary = {}
	var owner_status: Dictionary = _hero_status.get(card.owner_id, {})
	var _str_flat: int = _hero_strength(card.owner_id)
	var _base_out_pct: float = _attack_pct_bonus(card)
	if owner_status.get("weak", 0) > 0:
		_base_out_pct -= 0.25
	for effect in card.effects:
		if effect.damage_type == "":
			continue
		if effect.condition != "" and not _evaluate_condition(effect.condition, card):
			continue
		var targets: Array = []
		if effect.target == "ALL":
			for i in range(_enemies.size()):
				if _enemy_alive[i]:
					targets.append(i)
		else:
			if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
				targets.append(target_enemy_index)
		for ti in targets:
			if effect.rule_id == "poison_tick_now":
				result[ti] = int(result.get(ti, 0)) + _card_effect_base_damage(effect, card.owner_id, ti)
				continue
			if effect.rule_id == "paired_draw_damage":
				result[ti] = int(result.get(ti, 0)) + estimate_effect_damage(effect, card.owner_id, ti)
				continue
			var t_status: Dictionary = _damage_status_after_spend(effect, _enemy_status[ti]) if ti < _enemy_status.size() else {}
			var ctx := DamageContext.new()
			ctx.base = _card_effect_base_damage(effect, card.owner_id, ti)
			ctx.flat = 0 if effect.rule_id == "poison_burst_multiplier" else _str_flat
			ctx.out_pct = _base_out_pct
			if t_status.get("duel_lock", 0) > 0 and t_status.get("duel_lock_owner", "") == card.owner_id:
				ctx.in_pct += 0.5
			# vulnerable → in_pct +0.5
			if t_status.get("vulnerable", 0) > 0:
				ctx.in_pct += 0.5
			# crit_mult = 1.0, dnd_mult = 1.0 (미리보기: 확률·1회성 미포함)
			var t_dmg: int = compute_damage(ctx)
			var prev: int = int(result[ti]) if result.has(ti) else 0
			result[ti] = prev + t_dmg * _effect_hits(card, effect)
	return result

func _add_pending_dmg(idx: int, amount: int) -> void:
	if amount <= 0:
		return
	var cur: int = _pending_dmg_to_enemy[idx] if _pending_dmg_to_enemy.has(idx) else 0
	_pending_dmg_to_enemy[idx] = cur + amount
	pending_damage_changed.emit(idx)

func _clear_pending_dmg(idx: int, amount: int) -> void:
	if amount <= 0 or not _pending_dmg_to_enemy.has(idx):
		return
	var v: int = int(_pending_dmg_to_enemy[idx]) - amount
	if v <= 0:
		_pending_dmg_to_enemy.erase(idx)
	else:
		_pending_dmg_to_enemy[idx] = v
	pending_damage_changed.emit(idx)

func get_pending_dmg(idx: int) -> int:
	return int(_pending_dmg_to_enemy[idx]) if _pending_dmg_to_enemy.has(idx) else 0

func get_enemy_effective_hp(idx: int) -> int:
	return max(0, get_enemy_hp(idx) - get_pending_dmg(idx))

func is_enemy_doomed(idx: int) -> bool:
	if idx < 0 or idx >= _enemy_hp.size():
		return false
	if not _enemy_alive[idx]:
		return false
	return get_enemy_effective_hp(idx) <= 0

# fx 의 screen_effect 시그널(=실제 임팩트 시점) 까지 대기.
# fx 가 emit 안 하는 경우(예: 비공격 즉발) fallback_timeout 후 진행.
# ignore_before 초 안에 온 신호는 같은 카드의 다른 연출이 먼저 터진 것이므로 넘긴다.
func _await_vfx_impact(fallback_timeout: float, ignore_before: float = 0.0) -> void:
	# 단위 테스트에서는 BattleManager가 SceneTree 밖에 있으므로 즉시 완료한다.
	if not is_inside_tree() or fallback_timeout <= 0.0:
		return
	var done := [false]
	var early := [ignore_before > 0.0]
	var on_resolve := func() -> void:
		if not early[0]:
			done[0] = true
	vfx_impact_resolved.connect(on_resolve)
	if early[0]:
		get_tree().create_timer(ignore_before).timeout.connect(func() -> void: early[0] = false)
	get_tree().create_timer(fallback_timeout).timeout.connect(func() -> void: done[0] = true)
	while not done[0]:
		await get_tree().process_frame
	vfx_impact_resolved.disconnect(on_resolve)

# 시너지 추가 효과 VFX 임팩트까지 대기 — 추가 데미지/상태이상 폰트를 빔 명중 시점에 동기화.
# 테스트 환경(_vfx_speed_mul()==0)에서는 0 → await 스킵 → 동기 즉시 적용.
func _await_synergy_impact(vfx_status: String) -> void:
	var _d: float = _vfx_impact_delay_for_status(vfx_status)
	if _d > 0.0:
		await _await_vfx_impact(_d + 0.5)

# 검사의 약속 (이순신×무사시): 무사시가 공격할 때 이순신에게 방어가 있으면 두 영웅 속도 +1 (전투 동안).
func _swordsman_vow_speed() -> void:
	if not team_mgr.is_alive("yi_sun_sin") or _hero_block.get("yi_sun_sin", 0) <= 0:
		return
	for hid in ["musashi", "yi_sun_sin"]:
		var aid: String = "hero:" + hid
		var old_speed: int = _actor_speed(aid)
		if not _hero_status.has(hid):
			_hero_status[hid] = {}
		if typeof(_hero_status[hid].get("speed_bonus")) != TYPE_ARRAY:
			_hero_status[hid]["speed_bonus"] = []
		# 전투 지속(dur 999) 항목 하나에 누적 — 툴팁 1줄 유지
		var perm = null
		for entry in _hero_status[hid]["speed_bonus"]:
			if typeof(entry) == TYPE_DICTIONARY and int(entry.get("dur", 0)) >= 999:
				perm = entry
				break
		if perm != null:
			perm["value"] = int(perm.get("value", 0)) + 1
		else:
			_hero_status[hid]["speed_bonus"].append({"value": 1, "dur": 999})
		_adjust_turn_queue_for_speed_change(aid, old_speed)
		status_applied.emit(hid, "speed_bonus", 1)
	synergy_triggered.emit("synergy.musashi_yi.name", "musashi")

func _add_first_hit_bonus(hero_id: String, amount: int) -> void:
	if not _hero_status.has(hero_id):
		_hero_status[hero_id] = {}
	_hero_status[hero_id]["next_attack_first_hit_bonus"] = _hero_status[hero_id].get("next_attack_first_hit_bonus", 0) + amount

func _grant_morale(hero_id: String, amount: int) -> void:
	if not _hero_status.has(hero_id):
		_hero_status[hero_id] = {}
	var new_morale: int = _hero_status[hero_id].get("morale", 0) + amount
	_hero_status[hero_id]["morale"] = new_morale
	status_applied.emit(hero_id, "morale", amount)
	morale_changed.emit(hero_id, new_morale)

func setup_battle(enemies: Array, is_tutorial: bool = false) -> void:
	tutorial_active = is_tutorial
	tutorial_allowed_cards = []
	tutorial_allow_end_turn = false
	tutorial_effect_pending = false
	if deck_mgr != null:
		deck_mgr.consolidate_for_battle()
		# 영웅별 덱 분배 — owner_id 기준
		if team_mgr != null:
			var hero_ids: Array = []
			for hero in team_mgr.heroes:
				hero_ids.append(hero.hero_id)
			deck_mgr.setup_for_battle(hero_ids)
	turn_count = 0
	_enemy_strength_remainders.clear()
	_team_healed_turn = 0
	_vulnerable_guard_hits = 0
	_overheal_block_turn = 0
	_vulnerable_heal_hits = 0
	_full_block_counter_fired = false
	_token_cap_bonus.clear()
	_sacrificed_battle.clear()
	_team_healed_battle = 0
	damage_taken_this_battle = 0
	_enemies = enemies.duplicate()
	if combat_unit_divisor > 1 and preload("res://resources/balance/combat_scale.gd").enabled():
		for i in range(_enemies.size()):
			_enemies[i] = preload("res://resources/balance/enemy_small_numbers.gd").convert(_enemies[i])
	_enemy_hp.clear()
	_enemy_alive.clear()
	_enemy_block.clear()
	_enemy_status.clear()
	_enemy_intent_index.clear()
	_hero_block.clear()
	_hero_status.clear()
	_last_attacker.clear()
	_active_powers.clear()
	_turn_effect_uses.clear()
	_pending_discard_pick.clear()
	_enemy_card_counters.clear()
	# 부활 시그널 연결 (중복 방지)
	if team_mgr != null:
		if not team_mgr.hero_revived.is_connected(_on_hero_revived_clear_state):
			team_mgr.hero_revived.connect(_on_hero_revived_clear_state)
		if not team_mgr.hero_died.is_connected(_on_hero_died_queue):
			team_mgr.hero_died.connect(_on_hero_died_queue)
		team_mgr.death_guard = _death_guard_hp
	if deck_mgr:
		deck_mgr.cost_modifier = _dynamic_card_cost
	for ei in range(_enemies.size()):
		var trig = _enemies[ei].get("card_count_trigger")
		if trig != null and trig is Dictionary and trig.size() > 0:
			_enemy_card_counters[ei] = {"count": 0, "fired_count": 0}
	for enemy in _enemies:
		_enemy_hp.append(enemy.max_hp)
		_enemy_alive.append(true)
		_enemy_block.append(0)
		var initial_status: Dictionary = {}
		if enemy.charm_resistance > 0:
			initial_status["charm_resistance"] = enemy.charm_resistance
		_enemy_status.append(initial_status)
		_enemy_intent_index.append(0)
	_enemy_phase.clear()
	for _e in _enemies:
		_enemy_phase.append(0)
	is_battle_active = true
	_hourglass_counter = 0
	_mech_reset()
	for _mg_id: String in Mechanics.global_ids():
		_mech_global[_mg_id] = {}
		_mech_hooks.merge(Mechanics.hooks_of(_mg_id))
	_mech_sync()
	if _mech_hooks.has(&"on_attach"):
		Mechanics.fire_global(self, &"on_attach", {"spawned": false})
		for _mi in range(_enemies.size()):
			Mechanics.fire_owner(self, &"on_attach", _mi, {"spawned": false})
	_initialize_turn_counters()
	battle_started.emit()
	var _gm_bs = _get_gm()
	if _gm_bs and _gm_bs.is_inside_tree():
		_gm_bs.trigger_relics(RelicRes.TriggerType.BATTLE_START)

# autoload GameManager 참조 — Engine.get_singleton()은 autoload를 못 찾으므로
# (autoload는 /root 아래 노드일 뿐 엔진 싱글톤이 아님) SceneTree root에서 직접 가져온다.
func _get_gm() -> Object:
	var ml := Engine.get_main_loop()
	if ml and ml.root:
		return ml.root.get_node_or_null("GameManager")
	return null

# ── 개체별 턴 큐 (ATB) 헬퍼 ──
# actor_id 포맷: "hero:<hero_id>" / "enemy:<index>"
func _actor_id_for_hero(hid: String) -> String:
	return "hero:" + hid

func _actor_id_for_enemy(idx: int) -> String:
	return "enemy:" + str(idx)

func _parse_actor_id(actor_id: String) -> Dictionary:
	var parts := actor_id.split(":", false, 1)
	if parts.size() < 2:
		return {}
	return {"kind": parts[0], "key": parts[1]}

# 적 유효 speed — EnemyResource.speed (없으면 grade 기반 기본값) + status/power 동적
func _enemy_effective_speed(enemy_index: int) -> int:
	if enemy_index < 0 or enemy_index >= _enemies.size():
		return 40
	var enemy = _enemies[enemy_index]
	var base: int = int(enemy.get("speed"))
	if base <= 0:
		# grade 기본값 — NORMAL 45 / ELITE 53 / BOSS 65
		var grade: int = int(enemy.get("grade"))
		match grade:
			1: base = 53  # ELITE
			2: base = 65  # BOSS
			_: base = 45  # NORMAL
	var st: Dictionary = _enemy_status[enemy_index] if enemy_index < _enemy_status.size() else {}
	var bonus: int = _sum_speed_instances(st.get("speed_bonus", [])) - _sum_speed_instances(st.get("speed_penalty", []))
	var power_buff: int = _active_powers.get("power.speed_buff:enemy_%d" % enemy_index, {}).get("value", 0)
	return max(1, base + bonus + power_buff)

func _hero_effective_speed(hid: String) -> int:
	if team_mgr == null:
		return 50
	for hero in team_mgr.heroes:
		if hero.hero_id == hid:
			# base + Σ(status.speed_bonus instances) - Σ(status.speed_penalty instances) + power.speed_buff
			# speed_bonus / speed_penalty = Array of {value: int, dur: int} — 여러 buff/debuff 합산
			var st: Dictionary = _hero_status.get(hid, {})
			var bonus: int = _sum_speed_instances(st.get("speed_bonus", [])) - _sum_speed_instances(st.get("speed_penalty", []))
			var power_buff: int = _active_powers.get("power.speed_buff:" + hid, {}).get("value", 0)
			return max(1, int(hero.speed) + bonus + power_buff)
	return 50

# speed_bonus / speed_penalty 인스턴스 배열의 value 합산
func _sum_speed_instances(arr: Array) -> int:
	var total: int = 0
	for ins in arr:
		total += int(ins.get("value", 0))
	return total

func _actor_speed(actor_id: String) -> int:
	var p := _parse_actor_id(actor_id)
	if p.is_empty():
		return 50
	if p["kind"] == "hero":
		return _hero_effective_speed(p["key"])
	elif p["kind"] == "enemy":
		return _enemy_effective_speed(int(p["key"]))
	return 50

# speed 변경 즉시 _turn_queue_at 비율 보정 + UI 갱신 신호.
# 호출 측: speed_bonus/speed_penalty/power.speed_buff 적용 직후, old_speed 인자로 변경 전 값 전달.
func _adjust_turn_queue_for_speed_change(actor_id: String, old_speed: int) -> void:
	var new_speed: int = _actor_speed(actor_id)
	if old_speed == new_speed or old_speed <= 0 or new_speed <= 0:
		return
	if _turn_queue_at.has(actor_id):
		_turn_queue_at[actor_id] = _turn_queue_at[actor_id] * float(old_speed) / float(new_speed)
	turn_queue_changed.emit(get_turn_queue_preview())

# 초기 큐 — 모든 생존 액터의 next_at = 1000 / speed
func _initialize_turn_counters() -> void:
	_turn_queue_at.clear()
	_current_actor_id = ""
	if team_mgr != null:
		for hero in team_mgr.heroes:
			if team_mgr.is_alive(hero.hero_id):
				var aid := _actor_id_for_hero(hero.hero_id)
				_turn_queue_at[aid] = 1000.0 / max(1, int(hero.speed))
	for i in range(_enemies.size()):
		if _enemy_alive[i]:
			var aid := _actor_id_for_enemy(i)
			_turn_queue_at[aid] = 1000.0 / max(1, _enemy_effective_speed(i))

func get_current_actor_id() -> String:
	return _current_actor_id

func get_current_hero_id() -> String:
	if _current_actor_id.begins_with("hero:"):
		return _current_actor_id.substr(5)
	return ""

# 다음 차례 액터 (가장 작은 _next_turn_at). 동률은 영웅 우선.
func _peek_next_actor() -> String:
	if _turn_queue_at.is_empty():
		return ""
	var best_aid: String = ""
	var best_val: float = INF
	for aid in _turn_queue_at:
		var v: float = _turn_queue_at[aid]
		if v < best_val:
			best_val = v
			best_aid = aid
		elif v == best_val and best_aid != "" and aid.begins_with("hero:") and not best_aid.begins_with("hero:"):
			best_aid = aid
	return best_aid

# 차례 종료 후 카운터 진행 — 모든 액터에서 best_val 만큼 빼고 본인은 +cost 추가
func _advance_turn_counter(actor_id: String) -> void:
	if not _turn_queue_at.has(actor_id):
		return
	var base: float = _turn_queue_at[actor_id]
	for aid in _turn_queue_at.keys():
		_turn_queue_at[aid] = _turn_queue_at[aid] - base
	_turn_queue_at[actor_id] = 1000.0 / max(1, _actor_speed(actor_id))

func _remove_from_queue(actor_id: String) -> void:
	if _turn_queue_at.has(actor_id):
		_turn_queue_at.erase(actor_id)

# UI 미리보기 — 다음 count 차례 시뮬레이션 (실제 큐는 건드리지 않음)
func get_turn_queue_preview(count: int = 5) -> Array:
	var sim: Dictionary = _turn_queue_at.duplicate()
	var result: Array = []
	for _i in range(count):
		if sim.is_empty():
			break
		var best_aid: String = ""
		var best_val: float = INF
		for aid in sim:
			var v: float = sim[aid]
			if v < best_val:
				best_val = v
				best_aid = aid
			elif v == best_val and best_aid != "" and aid.begins_with("hero:") and not best_aid.begins_with("hero:"):
				best_aid = aid
		if best_aid == "":
			break
		result.append(best_aid)
		var cost: float = 1000.0 / max(1, _actor_speed(best_aid))
		var base: float = sim[best_aid]
		for aid in sim.keys():
			sim[aid] = sim[aid] - base
		sim[best_aid] = cost
	return result

## ───────────────────────────────────────────────
## 영구 큐 (ATB) — 개체별 차례 시스템
## ───────────────────────────────────────────────

# 외부 호출 진입점 (battle_scene). 큐를 보고 다음 actor 차례 시작.
# 이름은 호환성 — 실제 동작은 "다음 영웅/적 actor 차례 시작".
func start_player_turn() -> void:
	if not is_battle_active:
		return
	# 큐가 비어있으면 초기화 (호환 — setup_battle 후 첫 호출)
	if _turn_queue_at.is_empty():
		_initialize_turn_counters()
	await _run_next_actor_turn()

# 큐 다음 actor 시작. hero → 사용자 입력 대기. enemy → 자동 진행 후 chain.
func _run_next_actor_turn() -> void:
	if not is_battle_active:
		return
	var next_id: String = _peek_next_actor()
	if next_id == "":
		return
	turn_queue_changed.emit(get_turn_queue_preview())
	if next_id.begins_with("hero:"):
		var hid: String = next_id.substr(5)
		await _start_hero_turn(hid)
	elif next_id.begins_with("enemy:"):
		var idx: int = int(next_id.substr(6))
		await _run_one_enemy_turn(idx)
		# 적 차례 후 다음 actor 자동 진행 — 1x (적→적 너무 느림 방지)
		if is_battle_active:
			if turn_interval > 0.0:
				await get_tree().create_timer(turn_interval * _turn_interval_mul()).timeout
			if is_battle_active:
				await _run_next_actor_turn()

# 단일 영웅 차례 시작 — 본인 영웅만 phase 처리, 입력 대기
func _start_hero_turn(hid: String) -> void:
	_current_actor_id = _actor_id_for_hero(hid)
	turn_count += 1
	_player_damage_this_turn = 0  # T3-MIMIC 트래커 리셋
	_in_player_turn = true
	# 영웅 차례 시작 인터벌 — 1x (적→영웅 너무 빠름 방지, 카메라 줌인과 동시 진행)
	if turn_interval > 0.0:
		await get_tree().create_timer(turn_interval * _turn_interval_mul()).timeout
	if not is_battle_active:
		return
	var pre_did: bool = await _phase_hero_pre(hid)
	if pre_did and turn_interval > 0.0:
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
		if not team_mgr.is_alive(hid):  # 장치가 이 영웅을 쓰러뜨렸다 — 죽은 영웅의 차례를 열어 두지 않는다
			await end_player_turn()
			return
	# 스턴 체크 — 카드 뽑기·power trigger 까지는 정상이지만 본인 행동은 막고 자동 종료.
	# 잔여 stun -1 후 hero_turn_skipped 시그널 → battle_scene 토스트/VFX, 잠깐 대기 후 end_player_turn.
	if _hero_status.get(hid, {}).get("stun", 0) > 0:
		_hero_status[hid]["stun"] = max(0, _hero_status[hid]["stun"] - 1)
		hero_turn_skipped.emit(hid)
		if is_inside_tree() and turn_interval > 0.0:
			await get_tree().create_timer(1.0 * _turn_interval_mul()).timeout
		if is_player_turn and is_battle_active:
			await end_player_turn()

# 영웅별 병사 토큰 공격 종류 — 이순신: 함포 폭발 / 칭기즈칸: 화살 / 그 외: 총탄
@warning_ignore("shadowed_variable_base_class")
func _token_dtype_for(owner: String) -> String:
	match owner:
		"yi_sun_sin": return "explosive"
		"genghis_khan": return "projectile"
		_: return "bullet"

# 한 영웅의 병사 토큰 일괄 공격 — owner 기준 VFX·dtype·시너지 후처리
@warning_ignore("shadowed_variable_base_class")
func _run_token_attacks(owner: String, count: int) -> bool:
	var did: bool = false
	if _enemy_alive.has(true):
		token_squad_called.emit(owner, count)
		if is_inside_tree() and turn_interval > 0.0:  # 다 나와 선 뒤에 쏜다
			var gs := get_node_or_null("/root/GameSettings")
			await get_tree().create_timer(SOLDIER_MARCH_TIME / maxf(gs.anim_speed_multiplier if gs else 1.0, 0.01)).timeout
			if not is_battle_active:
				return did
	for _ti in range(count):
		if not _fire_token(owner, _ti):
			break
		did = true
		# 토큰 사이 짧은 랜덤 지연 — SFX 겹침 방지 (0.08~0.18s)
		if count > 1 and is_inside_tree():
			await get_tree().create_timer(0.08 + randf() * 0.10).timeout
			if not is_battle_active:
				return did
	return did

# 병사 1명의 공격 1회 — 랜덤 생존 적에게 병사 피해(+칸의 깃발 보너스)와 조합 시너지. 생존 적이 없으면 false.
@warning_ignore("shadowed_variable_base_class")
func _fire_token(owner: String, token_index: int, forced_target: int = -1, extra_damage: int = 0) -> bool:
	var alive_indices: Array = []
	for ei in range(_enemies.size()):
		if _enemy_alive[ei]:
			alive_indices.append(ei)
	if alive_indices.is_empty():
		return false
	var pick: int = forced_target if forced_target in alive_indices else alive_indices[randi() % alive_indices.size()]
	_last_attacker[pick] = owner
	# 토큰 인덱스 + 타겟 적 전달 — battle_scene 이 병사 타일 위치에서 VFX 발사
	token_attack_fired.emit(owner, token_index, pick)
	var bonus: int = _active_powers.get("power.token_bonus_dmg:" + owner, {}).get("value", 0)
	var _prev_hint: String = _mech_source_hint
	var _prev_card: Resource = _mech_card_ctx
	_mech_card_ctx = null
	_mech_source_hint = owner  # 병사가 준 피해·독은 병사 주인의 것 (source_owner 를 넘기면 결투·처치 보상까지 바뀐다)
	_firing_token = true
	_deal_damage_to_enemy(pick, _combat_literal(TOKEN_DMG_PER_STACK) + bonus + extra_damage, _token_dtype_for(owner))
	_firing_token = false
	# 혼란의 돌격 (황제×파라오): 나폴레옹 병사 공격 1회당 매혹 +3
	if owner == "napoleon" and team_mgr.is_alive("cleopatra") and _enemy_alive[pick]:
		_apply_status_to_enemy(pick, "charm", _combat_literal(3))
		synergy_triggered.emit("synergy.napoleon_cleopatra.name", owner)
	# 약탈과 독 (정복자×파라오): 칭기즈칸 병사 공격 1회당 독 +5
	if owner == "genghis_khan" and team_mgr.is_alive("cleopatra") and _enemy_alive[pick]:
		_apply_status_to_enemy(pick, "poison", _combat_literal(5))
		synergy_triggered.emit("synergy.genghis_cleopatra.name", owner)
	_mech_source_hint = _prev_hint
	_mech_card_ctx = _prev_card
	return true

# 람세스의 방패: 아군 영웅(차례 중인 영웅 포함)이 취약한 적을 칠 때마다 클레오파트라 방어 (차례당 3회).
func _vulnerable_guard(source_owner: String) -> void:
	var hitter: String = source_owner
	if hitter == "" and _current_actor_id.begins_with("hero:"):
		hitter = _current_actor_id.substr(5)
	if hitter == "" or team_mgr == null:
		return
	var power: Dictionary = _active_powers.get("power.vulnerable_hit_block:cleopatra", {})
	if team_mgr.is_alive("cleopatra") and not power.is_empty() and _vulnerable_guard_hits < VULNERABLE_GUARD_LIMIT:
		_vulnerable_guard_hits += 1
		_gain_block("cleopatra", int(power.get("value", 0)))
	# 십자군의 신앙: 같은 순간에 체력 비율이 가장 낮은 아군을 회복시킨다 (차례당 3회).
	for key in _active_powers.keys():
		if not key.begins_with("power.vulnerable_hit_heal:") or _vulnerable_heal_hits >= VULNERABLE_HEAL_LIMIT:
			continue
		if not team_mgr.is_alive(_active_powers[key].get("owner_id", "")):
			continue
		var heal_id: String = _lowest_hp_hero()
		if heal_id != "":
			_vulnerable_heal_hits += 1
			_heal_hero_safe(heal_id, int(_active_powers[key].get("value", 0)))

# 체력 비율이 가장 낮은 생존 영웅 (없으면 "").
func _lowest_hp_hero() -> String:
	var best: String = ""
	var min_ratio: float = 2.0
	if team_mgr == null:
		return best
	for hero in team_mgr.get_living_heroes():
		var ratio: float = float(team_mgr.get_current_hp(hero.hero_id)) / float(max(1, hero.max_hp))
		if ratio < min_ratio:
			min_ratio = ratio
			best = hero.hero_id
	return best

# 병사 상한. 제국의 영광이 이번 전투 동안 올린다.
func get_token_cap(hero_id: String) -> int:
	return TOKEN_MAX_STACK + int(_token_cap_bonus.get(hero_id, 0))

# 위기 돌파·사지결단: 체력에 따라 달라지는 비용. 덱 관리자가 비용을 물을 때 부른다.
@warning_ignore("integer_division")
func _dynamic_card_cost(hero_id: String, card: Resource) -> int:
	var hero: Resource = team_mgr.get_hero(hero_id) if team_mgr != null and team_mgr.has_hero(hero_id) else null
	if hero == null:
		return card.cost
	var max_hp: int = maxi(1, hero.max_hp)
	var hp: int = clampi(team_mgr.get_current_hp(hero_id), 0, max_hp)
	var cost: int = card.cost
	for effect in card.effects:
		match effect.rule_id:
			"cost_per_missing_hp":
				cost -= ((max_hp - hp) * 100) / (max_hp * maxi(1, int(effect.rule_params.get("hp_percent", 25))))
			"cost_zero_below_hp":
				if hp * 100 <= max_hp * int(effect.rule_params.get("hp_percent", 50)):
					cost = 0
	return maxi(0, cost)

# 성녀의 화염: 카드로 바친 체력을 전투 동안 센다 (희생 수치와 달리 쓰여도 줄지 않는다).
func _record_sacrifice(hero_id: String, amount: int) -> void:
	if amount > 0:
		_sacrificed_battle[hero_id] = int(_sacrificed_battle.get(hero_id, 0)) + amount

func _sacrifice_bonus(hero_id: String, params: Dictionary, upcoming: int = 0) -> int:
	return mini((int(_sacrificed_battle.get(hero_id, 0)) + upcoming) * int(params.get("percent", 0)) / 100, int(params.get("cap", 0)))

# 선풍참: 이번 차례에 이 카드보다 먼저 낸 공격 카드 수. 이 카드를 해결하는 중이면 낼 때 적어 둔 수를 쓴다
# (무기가 닿기를 기다리는 동안 다른 공격을 더 내도 늘지 않는다. 그래서 내기 전 미리보기와 해결 중 계산이 같은 답을 낸다).
func _prior_attack_cards(card: Resource) -> int:
	var uses: Dictionary = _turn_effect_uses.get(card.owner_id, {})
	return int(uses.get("attack_order", {}).get(card.get_instance_id(), uses.get("attack_cards", 0)))

# 이 효과가 실제로 몇 번 치는가 (예상 피해와 실제 해결이 함께 쓴다).
func _effect_hits(card: Resource, effect: Resource) -> int:
	match effect.rule_id:
		"attack_chain_hits": return mini(effect.hit_count + _prior_attack_cards(card), int(effect.rule_params.get("max_hits", effect.hit_count)))
		"repeat_if_healed_all": return effect.hit_count * (2 if _team_healed_turn > 0 else 1)
	return effect.hit_count

# 강철 일격: 대상이 이번에 공격하려는가.
func _enemy_intends_attack(enemy_index: int) -> bool:
	if enemy_index < 0 or enemy_index >= _enemies.size() or not _enemy_alive[enemy_index]:
		return false
	for intent in get_enemy_current_intents(enemy_index):
		if intent != null and intent.action_type == IntentRes.ActionType.ATTACK:
			return true
	return false

# 기동의 권능: 카드를 낼 때마다 무작위 적에게 피해 (차례당 CARD_PING_LIMIT회).
func _card_play_ping(owner_id: String, power: Dictionary) -> void:
	if power.is_empty() or (team_mgr != null and not team_mgr.is_alive(owner_id)):
		return
	var alive: Array = []
	for ei in range(_enemies.size()):
		if _enemy_alive[ei]:
			alive.append(ei)
	if alive.is_empty() or not _use_turn_effect_limited(owner_id, "card_play_ping", CARD_PING_LIMIT):
		return
	var pick: int = alive[randi() % alive.size()]
	_last_attacker[pick] = owner_id
	_deal_damage_to_enemy(pick, int(power.get("value", 0)), "projectile", false, owner_id)

# 운명의 결투: 이 영웅이 결투 중이면 '적이 1명' 조건을 채운 것으로 본다.
func _solo_condition_met(hero_id: String) -> bool:
	if _get_living_enemy_count() == 1:
		return true
	for i in range(_enemies.size()):
		if _enemy_alive[i] and _enemy_status[i].get("duel_lock", 0) > 0 and _enemy_status[i].get("duel_lock_owner", "") == hero_id:
			return true
	return false

# 다음 차례에 받을 보너스를 예약한다. 받는 영웅의 권능 목록에 보이고, 그 영웅 차례가 시작될 때 쓰이고 사라진다.
func _queue_turn_bonus(key: String, hero_id: String, amount: int, additive: bool = false) -> void:
	var power_key: String = key + ":" + hero_id
	var current: int = int(_active_powers.get(power_key, {}).get("value", 0))
	_active_powers[power_key] = {"value": current + amount if additive else maxi(current, amount), "owner_id": hero_id, "params": {}}
	active_powers_changed.emit()

# 차례당 limit 번까지만 쓰는 효과 (_use_turn_effect 의 횟수판).
func _use_turn_effect_limited(owner_id: String, key: String, limit: int) -> bool:
	if not _turn_effect_uses.has(owner_id):
		_turn_effect_uses[owner_id] = {}
	var used: int = int(_turn_effect_uses[owner_id].get(key, 0))
	if used >= limit:
		return false
	_turn_effect_uses[owner_id][key] = used + 1
	return true

# 황제의 의지: 내 차례에 내 사기를 소비할 때마다 카드 1장 (차례당 권능 값만큼).
func _on_morale_spent(hero_id: String) -> void:
	var power: Dictionary = _active_powers.get("power.morale_spend_draw:" + hero_id, {})
	if power.is_empty() or deck_mgr == null or get_current_hero_id() != hero_id:
		return
	if _use_turn_effect_limited(hero_id, "morale_spend_draw", int(power.get("value", 0))):
		deck_mgr.draw_cards_h(hero_id, 1)

# 검사의 결의: 이번 차례 첫 공격 카드를 해결하는 동안의 피해 배율 보너스.
func _attack_pct_bonus(card: Resource) -> float:
	if card == null:
		return 0.0
	var power: Dictionary = _active_powers.get("power.first_attack_bonus:" + card.owner_id, {})
	if power.is_empty() or int(_turn_effect_uses.get(card.owner_id, {}).get("first_attack_card", 0)) != card.get_instance_id():
		return 0.0
	return float(power.get("value", 0)) / 100.0

# 피해 계산식을 거치지 않고 바로 피해를 넣는 옛 효과(방어 비례·무작위 연타)에도 같은 보너스를 준다.
func _with_attack_bonus(card: Resource, amount: int) -> int:
	return int(floor(amount * (1.0 + _attack_pct_bonus(card))))

# 손에 든 카드 미리보기: 아직 이번 차례에 공격 카드를 내지 않았다면 이 카드가 첫 공격이 된다.
func _attack_pct_preview(card: Resource) -> float:
	if card == null or int(card.card_type) != CardRes.CardType.ATTACK:
		return 0.0
	var power: Dictionary = _active_powers.get("power.first_attack_bonus:" + card.owner_id, {})
	if power.is_empty() or _turn_effect_uses.get(card.owner_id, {}).has("first_attack_card"):
		return 0.0
	return float(power.get("value", 0)) / 100.0

# 불사조: 손에 든 채 쓰러질 피해를 받으면 대신 버틴다. 남길 체력을 돌려준다 (0이면 쓰러진다).
func _death_guard_hp(hero_id: String) -> int:
	if not is_battle_active or deck_mgr == null or team_mgr == null:
		return 0
	var hero: Resource = team_mgr.get_hero(hero_id)
	if hero == null:
		return 0
	for card in deck_mgr.get_hand(hero_id):
		for effect in card.effects:
			if effect.rule_id != "in_hand_revive":
				continue
			deck_mgr.exhaust_card(card)
			var saved: int = maxi(1, int(hero.max_hp * int(effect.rule_params.get("revive_percent", 40)) / 100.0))
			synergy_ally_vfx.emit("heal", [hero_id], saved, 0)
			return saved
	return 0

# 신호 나팔: 도감의 카드를 복사해 손에 넣는다. 만든 카드는 쓰거나 차례가 끝나면 사라진다.
func _add_generated_card(hero_id: String, card_name: String, count: int) -> void:
	if deck_mgr == null:
		return
	for definition in preload("res://resources/card_catalog.gd").get_all_cards():
		if definition.owner_id != hero_id or definition.card_name != card_name:
			continue
		for _i in range(count):
			var copy: Resource = definition.duplicate(true)
			# 작은 수 전투인데 도감이 옛 단위 카드를 준 환경(시뮬레이션·검사)에서는 전투와 같은 단위로 바꾼다.
			var profile := preload("res://resources/balance/small_number_profile.gd")
			if combat_unit_divisor > 1 and not profile.is_candidate(copy):
				copy = profile.candidate_pair(definition).base
			copy.is_exhaust = true
			copy.is_ethereal = true
			deck_mgr.add_temp_card_to_hand(hero_id, copy)
		return

# 무심검: 카드 효과로 손에서 버려지면 비용 없이 발동한다. 대상은 도발한 적, 없으면 체력이 가장 낮은 적.
func _trigger_discard_play(card: Resource) -> void:
	if card == null or not is_battle_active or (team_mgr != null and not team_mgr.is_alive(card.owner_id)):
		return
	var has_rule := false
	for effect in card.effects:
		if effect.rule_id == "on_discard_play":
			has_rule = true
			break
	if not has_rule:
		return
	var target: int = _get_taunt_lock_target(card.owner_id)
	if target < 0:
		for i in range(_enemies.size()):
			if _enemy_alive[i] and not is_enemy_doomed(i) and (target < 0 or _enemy_hp[i] < _enemy_hp[target]):
				target = i
	if target >= 0:
		_start_card_effects(card, target, "")

# 매혹 저항을 반영한 반함 임계치 (모든 영웅의 power.charm_threshold_minus 합산 차감).
func charm_threshold_for_resistance(resistance: int) -> int:
	var reduce: int = 0
	for key in _active_powers:
		if key.begins_with("power.charm_threshold_minus:"):
			reduce += int(_active_powers[key].get("value", 0))
	return maxi(1, _combat_literal(CHARM_THRESHOLD_BASE) + resistance - reduce)

# 성전 회복량 피해 — 기본 피해 + 회복량의 percent% (cap 이 있으면 보너스 상한).
func _heal_cash_damage(effect: Resource) -> int:
	var p: Dictionary = effect.rule_params
	var healed: int = _team_healed_turn if effect.rule_id == "heal_turn_damage" else _team_healed_battle
	var bonus: int = int(healed * int(p.get("percent", 0)) / 100)
	if p.has("cap"):
		bonus = mini(bonus, int(p.cap))
	return effect.value + bonus

# 본인이 모든 생존 적보다 빠른가 — 질주 보상 조건.
func _owner_outpaces_enemies(hid: String) -> bool:
	var speed: int = _hero_effective_speed(hid)
	for ei in range(_enemies.size()):
		if _enemy_alive[ei] and _enemy_effective_speed(ei) >= speed:
			return false
	return true

# 본인 영웅 차례 시작 사전 처리 — 본인 토큰 공격 + 본인 poison tick
func _phase_hero_pre(hid: String) -> bool:
	if team_mgr == null or not team_mgr.is_alive(hid):
		return false
	_team_healed_turn = 0
	_vulnerable_guard_hits = 0
	_overheal_block_turn = 0
	_vulnerable_heal_hits = 0
	var did_work: bool = false
	var token_count: int = _hero_status.get(hid, {}).get("tokens", 0)
	# 본인 병사가 있을 때만 토큰 공격 — 본인 병사가 없으면 파트너 병사도 합류하지 않음
	if token_count > 0:
		# 본인 병사 먼저 공격 (출현 → 공격 → 복귀)
		if await _run_token_attacks(hid, token_count):
			did_work = true
		if not is_battle_active:
			return did_work
		# 수륙 협공 (이순신×칭기즈칸): 본인 병사 복귀 후 파트너 병사가 이어서 합동 공격
		if (hid == "yi_sun_sin" or hid == "genghis_khan") and team_mgr.is_alive("yi_sun_sin") and team_mgr.is_alive("genghis_khan"):
			var _jt_partner: String = "genghis_khan" if hid == "yi_sun_sin" else "yi_sun_sin"
			var _jt_extra: int = _hero_status.get(_jt_partner, {}).get("tokens", 0)
			if _jt_extra > 0:
				synergy_triggered.emit("synergy.yi_genghis.name", hid)
				# 본인 병사가 모두 복귀할 때까지 대기 후 파트너 병사 출현
				if is_inside_tree():
					await get_tree().create_timer(0.6).timeout
				if not is_battle_active:
					return did_work
				if await _run_token_attacks(_jt_partner, _jt_extra):
					did_work = true
	# 본인 poison tick (영웅이 받은 독)
	var dmg: int = _hero_status.get(hid, {}).get("poison_dmg", 0)
	var dur: int = _hero_status.get(hid, {}).get("poison_dur", 0)
	if dmg > 0 and dur > 0:
		_tick_hero_poison(hid)
		did_work = true
	return did_work

# 본인 영웅 차례 메인 — power trigger·덱 시작. 방어구는 턴 넘어 유지(리셋 안 함)
func _phase_hero_main(hid: String) -> void:
	is_player_turn = true
	_cards_played_this_turn = 0
	_cards_drawn_this_turn = 0
	_turn_effect_uses[hid] = {}
	if deck_mgr:
		deck_mgr.start_hero_turn(hid)
	_trigger_active_powers("player_turn_start", {"hero_id": hid})
	var _gm_pts = _get_gm()
	if _gm_pts and _gm_pts.is_inside_tree():
		_gm_pts.trigger_relics(RelicRes.TriggerType.PLAYER_TURN_START, {"turn": turn_count, "hero_id": hid})
	player_turn_started.emit()

# 본인 영웅 차례 종료 — 본인 status -1
func _phase_hero_post(hid: String) -> bool:
	var did_work: bool = false
	var old_speed: int = _hero_effective_speed(hid)
	if _hero_status.has(hid):
		_hero_status[hid].erase("next_attack_first_hit_bonus")
	# 검사의 약속 (이순신×무사시): 이순신 차례가 끝날 때 남은 방어의 절반(최대 6)을 무사시 다음 공격 첫 타에 더한다.
	if hid == "yi_sun_sin" and team_mgr.is_alive("musashi"):
		var banked: int = mini(_hero_block.get(hid, 0) / 2, _combat_literal(SWORDSMAN_VOW_BANK_CAP))
		if banked > 0:
			_add_first_hit_bonus("musashi", banked)
			synergy_triggered.emit("synergy.musashi_yi.name", hid)
	for stype: String in ["weak", "vulnerable", "taunt", "silence"]:
		var cur: int = _hero_status.get(hid, {}).get(stype, 0)
		if cur > 0:
			if not _hero_status.has(hid):
				_hero_status[hid] = {}
			_hero_status[hid][stype] = cur - 1
			# 도발 0 도달 시 taunt_source 도 정리 (적 부여 도발의 lock 해제)
			if stype == "taunt" and _hero_status[hid][stype] == 0 and _hero_status[hid].has("taunt_source"):
				_hero_status[hid].erase("taunt_source")
			did_work = true
	# speed_bonus / speed_penalty — Array of {value, dur}. 각 instance dur -1, dur<=0 인 인스턴스 제거
	for key in ["speed_bonus", "speed_penalty"]:
		var arr: Array = _hero_status.get(hid, {}).get(key, [])
		if arr.is_empty():
			continue
		var kept: Array = []
		for ins in arr:
			if ins.get("dur", 0) == -1:
				kept.append(ins)
				continue
			if ins.get("skip_current_end", false):
				ins.erase("skip_current_end")
				kept.append(ins)
				continue
			var new_dur: int = int(ins.get("dur", 0)) - 1
			if new_dur > 0:
				kept.append({"value": int(ins.get("value", 0)), "dur": new_dur})
		if not _hero_status.has(hid):
			_hero_status[hid] = {}
		_hero_status[hid][key] = kept
		did_work = true
	_adjust_turn_queue_for_speed_change(_actor_id_for_hero(hid), old_speed)
	_check_win_condition()
	return did_work

func play_card(card: Resource, target_enemy_index: int, target_hero_id: String = "") -> bool:
	if not is_player_turn or not is_battle_active:
		return false
	if not _pending_discard_pick.is_empty():
		return false
	if tutorial_active and (tutorial_effect_pending or card.card_name not in tutorial_allowed_cards):
		return false
	# silence — 시전 영웅이 silence 상태면 카드 사용 불가 (Ameno-sagiri Foolish Whisper 영감).
	if _hero_status.get(card.owner_id, {}).get("silence", 0) > 0:
		return false
	# 적 부여 도발 lock — 시전 영웅이 적이 부여한 taunt 상태면 SINGLE 효과 타겟을 그 적으로 강제.
	# ALL 타겟 카드는 영향 X (자연스럽게 모든 적 포함). 도발 적이 이미 사망했으면 lock 해제 (cleanup 이 처리).
	var lock_idx: int = _get_taunt_lock_target(card.owner_id)
	if lock_idx >= 0 and _card_has_single_target(card):
		target_enemy_index = lock_idx
	# ATTACK 카드 단일 타겟 — 사망 예정(앞 카드 누적으로 effective_hp 0) 적 거부
	if target_enemy_index >= 0 and is_enemy_doomed(target_enemy_index) and _card_has_damage(card):
		return false
	# DeckManager emits hand/energy changes synchronously; lock the tutorial before those UI updates.
	tutorial_effect_pending = tutorial_active
	if deck_mgr == null or not deck_mgr.play_card(card):
		tutorial_effect_pending = false
		return false
	_cards_played_this_turn += 1
	_track_card_type_counters(card)
	if _mech_hooks.has(&"card_played"):
		Mechanics.fire_all(self, &"card_played", {"card": card, "owner_id": card.owner_id, "target": target_enemy_index})
	_start_card_effects(card, target_enemy_index, target_hero_id)  # fire-and-forget
	return true

# 시전 영웅이 적 부여 도발 상태면 lock 대상 적 index 반환. 아니면 -1.
# 도발 적이 이미 사망했으면 cleanup 이 source 를 지운 상태이므로 -1.
func _get_taunt_lock_target(owner_id: String) -> int:
	var status: Dictionary = _hero_status.get(owner_id, {})
	if status.get("taunt", 0) <= 0:
		return -1
	var src: int = status.get("taunt_source", -1)
	if src < 0 or src >= _enemy_status.size():
		return -1
	# 적이 살아있나? 죽었으면 cleanup hook 이 곧 정리하지만 그 전에 사용 시 안전.
	if team_mgr == null or _is_enemy_dead(src):
		return -1
	return src

# 카드의 효과 중 SINGLE 타겟이 하나라도 있으면 true. 모두 SELF/ALL/SELF면 false.
func _card_has_single_target(card: Resource) -> bool:
	for eff in card.effects:
		if eff.target == "SINGLE":
			return true
	return false

# 적 사망 여부 (battle_manager 가 자체 추적). _enemy_hp_remaining 또는 _enemy_block 등 활용 어렵다면
# team_mgr 의 적 시스템 통해 확인. 가장 안전: _enemy_max_hp 와 누적 데미지 비교 대신,
# 이미 battle_scene 이 enemy_died 시 panel.queue_free 하므로 _enemy_status 가 비어있으면 죽음.
func _is_enemy_dead(enemy_index: int) -> bool:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return true
	# _enemy_status 는 사망 시 클리어되지 않음 — 별도 alive 마커 필요. 안전한 폴백: hp 0 여부.
	if _enemy_hp.size() > enemy_index and _enemy_hp[enemy_index] <= 0:
		return true
	return false

# play_card 를 동기로 유지하면서 _apply_card_effects 의 await 패턴을 흡수.
func _start_card_effects(card: Resource, target_enemy_index: int, target_hero_id: String) -> void:
	await _apply_card_effects(card, target_enemy_index, target_hero_id)
	tutorial_effect_pending = false
	card_effects_resolved.emit(card)

func end_player_turn() -> void:
	if not is_player_turn or not is_battle_active:
		return
	if not _pending_discard_pick.is_empty():
		return
	if tutorial_active and (tutorial_effect_pending or not tutorial_allow_end_turn):
		return
	is_player_turn = false
	_in_player_turn = false
	# 현재 hero actor id 추출 (없으면 fallback — 첫 hero)
	var hid: String = ""
	if _current_actor_id.begins_with("hero:"):
		hid = _current_actor_id.substr(5)
	elif team_mgr != null and team_mgr.heroes.size() > 0:
		hid = team_mgr.heroes[0].hero_id
	var _gm_pte = _get_gm()
	if _gm_pte and _gm_pte.is_inside_tree():
		_gm_pte.trigger_relics(RelicRes.TriggerType.PLAYER_TURN_END, {"hero_id": hid})
	if hid != "" and (team_mgr == null or team_mgr.is_alive(hid)):
		_trigger_active_powers("player_turn_end", {"hero_id": hid})
	if deck_mgr and hid != "":
		deck_mgr.end_hero_turn(hid)
	if _mech_hooks.has(&"hero_turn_end"):
		Mechanics.fire_all(self, &"hero_turn_end", {"hero_id": hid})
	var post_did: bool = _phase_hero_post(hid)
	if post_did and turn_interval > 0.0:
		await get_tree().create_timer(turn_interval).timeout
	if not is_battle_active:
		return
	# 큐 진행 — 현재 영웅 차례 비용 +1000/speed
	_advance_turn_counter(_current_actor_id)
	turn_ended.emit(_current_actor_id)
	_current_actor_id = ""
	# 영웅 종료 후 인터벌 제거 — 다음 actor 의 시작 인터벌 (영웅/적 각각) 으로 통합
	if is_battle_active:
		await _run_next_actor_turn()

const DND_KEY := "power.double_next_damage:__global__"

func _hero_strength(owner_id: String) -> int:
	return int(_hero_status.get(owner_id, {}).get("strength", 0)) + int(_active_powers.get("power.strength_player:" + owner_id, {}).get("value", 0))

func _gain_block(hero_id: String, amount: int) -> void:
	if amount <= 0 or (team_mgr != null and not team_mgr.is_alive(hero_id)):
		return
	_hero_block[hero_id] = _hero_block.get(hero_id, 0) + amount
	hero_block_gained.emit(hero_id, amount)

func _use_turn_effect(owner_id: String, key: String) -> bool:
	if not _turn_effect_uses.has(owner_id):
		_turn_effect_uses[owner_id] = {}
	if _turn_effect_uses[owner_id].get(key, false):
		return false
	_turn_effect_uses[owner_id][key] = true
	return true

func _emit_status_drop(target: String, key: String, left: int) -> void:
	status_dropping = true
	status_applied.emit(target, key, left)
	status_dropping = false

func _spend_hero_resource(owner_id: String, key: String, cap: int) -> int:
	if not _hero_status.has(owner_id):
		_hero_status[owner_id] = {}
	var spent: int = mini(_hero_status[owner_id].get(key, 0), cap)
	_hero_status[owner_id][key] = _hero_status[owner_id].get(key, 0) - spent
	_emit_status_drop(owner_id, key, _hero_status[owner_id][key])
	if key == "morale":
		morale_changed.emit(owner_id, _hero_status[owner_id][key])
		if spent > 0:
			_on_morale_spent(owner_id)
	return spent

func _revision_damage(card: Resource, effect: Resource, target: int, amount: int, all: bool = false, first_bonus: int = 0) -> void:
	var ctx := DamageContext.new()
	ctx.base = amount
	ctx.flat = _hero_strength(card.owner_id) + first_bonus
	var base_out_pct := _attack_pct_bonus(card)
	if _hero_status.get(card.owner_id, {}).get("weak", 0) > 0:
		base_out_pct -= 0.25
	var targets: Array = range(_enemies.size()) if all else [target]
	for idx in targets:
		if idx < 0 or idx >= _enemies.size() or not _enemy_alive[idx]:
			continue
		var crit := _roll_crit(idx, not _enemy_status[idx].get("marked_by", []).is_empty(), card.owner_id)
		ctx.out_pct = base_out_pct
		ctx.crit_mult = crit.crit_mult
		_last_attacker[idx] = card.owner_id
		_deal_damage_to_enemy(idx, _outgoing_damage(ctx), effect.damage_type, crit.is_crit, card.owner_id)

func _apply_revision_effect(card: Resource, effect: Resource, target: int, ally: String, first_bonus: int = 0) -> void:
	var p: Dictionary = effect.rule_params
	var hid: String = card.owner_id
	var ally_id: String = ally if ally != "" else hid
	var target_alive: bool = target >= 0 and target < _enemies.size() and _enemy_alive[target]
	match effect.rule_id:
		# ── 파티 연결 개편 ──
		"ally_attack_discount":
			if _hero_status.get(hid, {}).get("morale", 0) >= int(p.consume) and team_mgr.is_alive(ally_id):
				_spend_hero_resource(hid, "morale", p.consume)
				if ally_id == hid:
					deck_mgr.reserve_cost_reduction(hid, p.amount, 1, true)
				else:
					_queue_turn_bonus("power.queued_attack_discount", ally_id, p.amount)
		"ally_next_card_free":
			if team_mgr.is_alive(ally_id):
				if ally_id == hid:
					deck_mgr.reserve_cost_reduction(hid, FREE_CARD_REDUCTION, 1)
				else:
					_queue_turn_bonus("power.queued_card_free", ally_id, 1)
		"allies_next_turn_energy":
			for hero in team_mgr.get_living_heroes():
				if hero.hero_id != hid:
					_queue_turn_bonus("power.queued_energy", hero.hero_id, p.amount, true)
		"next_turn_energy":
			_queue_turn_bonus("power.queued_energy", hid, p.amount, true)
		"cards_played_damage_all":
			var played: int = maxi(1, deck_mgr.get_cards_played_this_turn(hid)) if deck_mgr else 1
			_revision_damage(card, effect, target, effect.value + played * effect.bonus_value, true, first_bonus)
		"add_card_to_hand":
			_add_generated_card(hid, str(p.card), int(p.get("count", 1)))
		"target_low_hp_draw":
			# 처치한 것도 '절반 이하'로 친다: 죽였다고 보상이 사라지면 안 된다.
			if target >= 0 and target < _enemies.size() and (not _enemy_alive[target] or _enemy_hp[target] * 2 <= _enemies[target].max_hp):
				deck_mgr.draw_cards_h(hid, p.draw)
		"purge_to_poison":
			var stacks := 0
			for hero in team_mgr.get_living_heroes():
				var hero_st: Dictionary = _hero_status.get(hero.hero_id, {})
				stacks += maxi(0, int(hero_st.get("weak", 0))) + maxi(0, int(hero_st.get("vulnerable", 0)))
				if int(hero_st.get("charm", 0)) > 0:
					stacks += 1
				if int(hero_st.get("poison_dmg", 0)) > 0 and int(hero_st.get("poison_dur", 0)) > 0:
					stacks += ceili(float(hero_st.poison_dmg) / float(_combat_literal(10)))
				var removed := false
				for debuff in ["weak", "vulnerable", "poison_dmg", "poison_dur", "charm"]:
					if hero_st.has(debuff):
						hero_st.erase(debuff)
						removed = true
				if removed:
					# 수치 0·이름 없는 상태로 알린다: 아이콘만 새로 그리고, 디버프가 걸린 듯한 번쩍임은 내지 않는다.
					status_applied.emit(hero.hero_id, "purged", 0)
			var poison: int = clampi(stacks * int(p.per_stack), int(p.min), int(p.cap))
			poison += _active_powers.get("power.debuff_amplify:" + hid, {}).get("value", 0)
			if _active_powers.has("power.poison_double_application:" + hid):
				poison *= 2
			for i in range(_enemies.size()):
				if _enemy_alive[i]:
					_apply_status_to_enemy(i, "poison", poison)
		"duel_counts_solo", "on_discard_play", "in_hand_revive":
			pass  # 낼 때는 아무 일도 하지 않는다: 결투 상태·버림·쓰러짐에서 따로 본다.
		# ── 2차 개편 ──
		"morale_all_damage":
			# 보로디노 포격: 사기를 상한까지 전부 쓰고, 쓴 만큼 세진다.
			var spent_morale: int = _spend_hero_resource(hid, "morale", int(p.consume_cap))
			_revision_damage(card, effect, target, effect.value + spent_morale * effect.bonus_value, false, first_bonus)
		"raise_token_cap":
			_token_cap_bonus[hid] = maxi(int(_token_cap_bonus.get(hid, 0)), int(p.cap) - TOKEN_MAX_STACK)
		"token_count_damage_all":
			_revision_damage(card, effect, target, effect.value + int(_hero_status.get(hid, {}).get("tokens", 0)) * effect.bonus_value, true, first_bonus)
		"poison_by_debuff":
			for ei in range(_enemies.size()):
				if _enemy_alive[ei]:
					var debuffed: bool = _enemy_status[ei].get("weak", 0) > 0 or _enemy_status[ei].get("vulnerable", 0) > 0
					_apply_status_to_enemy(ei, "poison", int(p.debuffed) if debuffed else int(p.plain))
		"plague_burst":
			# 파라오의 역병: 독을 터뜨린다. 이 카드로 죽은 적의 독은 살아남은 적에게 옮겨 간다.
			var carried: Array = []
			for ei in range(_enemies.size()):
				if not _enemy_alive[ei]:
					continue
				var plague: int = int(_enemy_status[ei].get("poison_dmg", 0))
				if plague <= 0:
					continue
				_enemy_status[ei]["poison_dmg"] = 0
				_enemy_status[ei]["poison_dur"] = 0
				_last_attacker[ei] = hid
				_deal_damage_to_enemy(ei, plague * int(p.percent) / 100, effect.damage_type, false, hid)
				if not _enemy_alive[ei]:
					carried.append(plague)
			for amount in carried:
				for ei in range(_enemies.size()):
					if _enemy_alive[ei]:
						_apply_status_to_enemy(ei, "poison", amount)
		"cost_per_missing_hp", "cost_zero_below_hp":
			pass  # 비용 규칙: _dynamic_card_cost 가 낼 때와 화면에서 계산한다.
		"repeat_if_healed_all":
			# 신성의 물결: 이번 차례에 아군 체력이 회복됐다면 한 번 더.
			for wave in range(_effect_hits(card, effect)):
				_revision_damage(card, effect, target, effect.value, true, first_bonus if wave == 0 else 0)
		"sacrifice_total_damage_all":
			_revision_damage(card, effect, target, effect.value + _sacrifice_bonus(hid, p), true, first_bonus)
		"kill_growth_damage":
			# 학살의 칸: 이 카드로 처치하면 이번 런 동안 이 카드의 피해가 자란다.
			var kills_before: int = _kills_this_card
			_revision_damage(card, effect, target, effect.value, false, first_bonus)
			var grown: int = card.grow_run_bonus(effect, int(p.growth), int(p.cap)) if _kills_this_card > kills_before else 0
			if grown > 0:
				card_grew.emit(card, grown)
		"soldiers_strike_marked":
			# 약탈자의 본능: 병사 전원이 즉시 공격한다. 마킹된 적이 있으면 그 적을 친다 (마킹은 남는다).
			for ti in range(int(_hero_status.get(hid, {}).get("tokens", 0))):
				var marked: Array = []
				for ei in range(_enemies.size()):
					if _enemy_alive[ei] and not _enemy_status[ei].get("marked_by", []).is_empty():
						marked.append(ei)
				_fire_token(hid, ti, marked[randi() % marked.size()] if not marked.is_empty() else -1, int(p.get("extra", 0)))
		"intent_punish_damage":
			# 강철 일격: 공격을 준비 중인 적을 치면 더 세고, 그 공격을 약화시킨다.
			if target_alive:
				var attacking: bool = _enemy_intends_attack(target)
				_revision_damage(card, effect, target, effect.bonus_value if attacking else effect.value, false, first_bonus)
				if attacking and _enemy_alive[target]:
					_apply_status_to_enemy(target, "weak", int(p.weak))
		"attack_chain_hits":
			# 선풍참: 이번 차례에 먼저 낸 공격 카드 1장당 1회 더 벤다.
			if target_alive:
				var chain_bonus_hit: int = _active_powers.get("power.bonus_per_hit:" + hid, {}).get("value", 0)
				for hit in range(_effect_hits(card, effect)):
					if team_mgr != null and not team_mgr.is_alive(hid):
						break
					_revision_damage(card, effect, target, effect.value, false, first_bonus if hit == 0 else 0)
					if chain_bonus_hit > 0 and is_enemy_alive(target) and team_mgr.is_alive(hid):
						_deal_damage_to_enemy(target, chain_bonus_hit, effect.damage_type)
				if not _in_echo_replay and team_mgr.is_alive(hid):
					_trigger_damage_rhythm(card, effect, target)
		"morale_if_survives":
			if target_alive or _lived_at_hit:
				_apply_status_to_hero(hid, "morale", p.amount)
				morale_changed.emit(hid, _hero_status[hid].morale)
		"resource_to_block":
			var spent := _spend_hero_resource(hid, p.resource, p.consume_cap)
			var amount: int = int(p.get("base", 0)) + spent * int(p.per_resource)
			if effect.target == "ALL":
				for hero in team_mgr.get_living_heroes():
					_gain_block(hero.hero_id, amount)
			else:
				_gain_block(hid, amount)
		"recruit_or_draw":
			var tokens: int = _hero_status.get(hid, {}).get("tokens", 0)
			if tokens >= TOKEN_MAX_STACK:  # 카드 문구가 "6명"이라 상한이 늘어도 6에서 드로우로 바뀐다
				deck_mgr.draw_cards_h(hid, p.draw)
			else:
				_apply_status_to_hero(hid, "tokens", mini(int(p.tokens), get_token_cap(hid) - tokens))
		"discard_for_draw":
			_trigger_discard_pick(p.draw, 0, hid, true, true)
		"morale_attack_discount":
			if _hero_status.get(hid, {}).get("morale", 0) >= int(p.consume):
				_spend_hero_resource(hid, "morale", p.consume)
				deck_mgr.reserve_cost_reduction(hid, p.amount, 1, true)
		"poison_seed_spread":
			if target_alive:
				var poisoned: bool = _enemy_status[target].get("poison_dmg", 0) > 0 and _enemy_status[target].get("poison_dur", 0) > 0
				if poisoned:
					for i in range(_enemies.size()):
						if i != target and _enemy_alive[i]:
							_apply_status_to_enemy(i, "poison", p.spread)
				else:
					_apply_status_to_enemy(target, "poison", p.seed)
		"poison_tick_now":
			var targets: Array = range(_enemies.size()) if effect.target == "ALL" else [target]
			for i in targets:
				if is_enemy_alive(i) and _enemy_status[i].get("poison_dur", 0) > 0 and _enemy_status[i].get("poison_dmg", 0) > 0:
					_tick_enemy_poison(i)
		"curse_weave":
			if target_alive:
				var had_weak: bool = _enemy_status[target].get("weak", 0) > 0
				var had_vulnerable: bool = _enemy_status[target].get("vulnerable", 0) > 0
				_apply_status_to_enemy(target, "weak" if had_vulnerable else "vulnerable", p.weak if had_vulnerable else p.vulnerable)
				if had_weak and had_vulnerable:
					deck_mgr.draw_cards_h(hid, p.draw)
		"debuff_cash_damage":
			var targets: Array = range(_enemies.size()) if effect.target == "ALL" else [target]
			for i in targets:
				if not is_enemy_alive(i):
					continue
				var spent := 0
				for key in p.statuses:
					spent += _spend_enemy_status(i, key, p.consume_cap)
				_revision_damage(card, effect, i, effect.value + spent * effect.bonus_value, false, first_bonus)
		"charm_to_block":
			var gained := 0
			for i in range(_enemies.size()):
				if not _enemy_alive[i] or gained >= int(p.block_cap):
					continue
				var remaining_charm := ceili(float(int(p.block_cap) - gained) / int(p.block_per_charm))
				var spent := _spend_enemy_status(i, "charm", mini(int(p.consume_cap), remaining_charm))
				gained += mini(int(p.block_cap) - gained, spent * int(p.block_per_charm))
			_gain_block(hid, gained)
		"guard_attack_discount":
			if _hero_block.get(hid, 0) >= int(p.threshold):
				deck_mgr.reserve_cost_reduction(hid, p.amount, 1, true)
		"block_transfer":
			if team_mgr.is_alive(ally_id):
				var moved := _spend_block(hid, p.consume_cap) if ally_id != hid else 0
				_gain_block(ally_id, int(p.base) + moved)
				# 검사의 약속 (이순신×무사시): 이순신이 옮긴 방어만큼 무사시의 다음 공격 첫 타 피해 +
				if hid == "yi_sun_sin" and moved > 0 and team_mgr.is_alive("musashi"):
					_add_first_hit_bonus("musashi", moved)
					synergy_triggered.emit("synergy.musashi_yi.name", hid)
		"formation_drill":
			for hero in team_mgr.get_living_heroes():
				if _hero_block.get(hero.hero_id, 0) <= 0:
					_gain_block(hero.hero_id, p.block)
				else:
					_apply_status_to_hero(hero.hero_id, "morale", 1)
					morale_changed.emit(hero.hero_id, _hero_status[hero.hero_id].morale)
		"heal_if_enemy_debuff":
			if target_alive and _enemy_status[target].get(p.status, 0) > 0:
				_heal_hero_safe(hid, p.amount)
		"overflow_heal":
			if team_mgr.is_alive(ally_id):
				var before: int = team_mgr.get_current_hp(ally_id)
				var amount: int = p.heal
				if _heal_hero_safe(ally_id, amount):
					var restored: int = team_mgr.get_current_hp(ally_id) - before
					_gain_block(ally_id, mini(p.block_cap, maxi(0, amount - restored)))
		"block_to_heal":
			if team_mgr.is_alive(ally_id):
				var spent := _spend_block(ally_id, p.consume_cap)
				if spent > 0:
					_heal_hero_safe(ally_id, spent)
				deck_mgr.draw_cards_h(hid, p.draw)
		"bank_draw":
			var spent := _spend_hero_resource(hid, "sacrifice_bank", p.consume_cap)
			deck_mgr.draw_cards_h(hid, int(p.draw) + (int(p.bonus_draw) if spent == int(p.consume_cap) else 0))
		"opening_status":
			if target_alive and deck_mgr.get_cards_played_this_turn(hid) == 1:
				_apply_status_to_enemy(target, p.status, p.amount)
		"combo_energy_once":
			if _use_turn_effect(hid, "synergy_combo_energy"):
				var prior: int = maxi(0, deck_mgr.get_cards_played_this_turn(hid) - 1)
				deck_mgr.add_energy_h(hid, p.combo if prior >= int(p.threshold) else p.normal)
		"marked_scout":
			if target_alive:
				var marks: Array = _enemy_status[target].get("marked_by", []).duplicate()
				if hid in marks and _use_turn_effect(hid, "synergy_marked_scout"):
					marks.erase(hid)
					_enemy_status[target]["marked_by"] = marks
					status_applied.emit("enemy_%d" % target, "marked_by", marks.size())
					deck_mgr.draw_cards_h(hid, p.marked_draw)
				else:
					if hid not in marks:
						marks.append(hid)
					_enemy_status[target]["marked_by"] = marks
					status_applied.emit("enemy_%d" % target, "marked_by", marks.size())
					deck_mgr.draw_cards_h(hid, p.draw)
		"marked_cash_all":
			var any_spent := false
			for i in range(_enemies.size()):
				if not _enemy_alive[i]:
					continue
				var marks: Array = _enemy_status[i].get("marked_by", []).duplicate()
				var spent: bool = hid in marks
				if spent:
					marks.erase(hid)
					_enemy_status[i]["marked_by"] = marks
					status_applied.emit("enemy_%d" % i, "marked_by", marks.size())
					any_spent = true
				_revision_damage(card, effect, i, effect.value + (effect.bonus_value if spent else 0), false, first_bonus)
			if any_spent:
				deck_mgr.draw_cards_h(hid, p.draw)
		"block_multi_hit":
			if target_alive:
				var spent := _spend_block(hid, p.consume_cap)
				var per_hit: int = _active_powers.get("power.bonus_per_hit:" + hid, {}).get("value", 0)
				for hit in range(effect.hit_count):
					if team_mgr != null and not team_mgr.is_alive(hid):
						break
					_revision_damage(card, effect, target, effect.value + spent, false, first_bonus if hit == 0 else 0)
					# Preserve the normal multi-hit power's separate bonus hit;
					# it is not multiplied by outgoing weakness or critical chance.
					if per_hit > 0 and is_enemy_alive(target) and team_mgr.is_alive(hid):
						_deal_damage_to_enemy(target, per_hit, effect.damage_type)
				if not _in_echo_replay and team_mgr.is_alive(hid):
					_trigger_damage_rhythm(card, effect, target)
		"duel_preparation":
			var amount: int = p.solo_amount if _solo_condition_met(hid) else p.amount
			if not _hero_status.has(hid):
				_hero_status[hid] = {}
			_hero_status[hid]["next_attack_first_hit_bonus"] = maxi(_hero_status[hid].get("next_attack_first_hit_bonus", 0), amount)
		"duel_status_damage":
			if target_alive:
				var empowered: bool = _solo_condition_met(hid) and _enemy_status[target].get(p.status, 0) >= int(p.consume)
				if empowered:
					_spend_enemy_status(target, p.status, p.consume)
				_revision_damage(card, effect, target, effect.bonus_value if empowered else effect.value, false, first_bonus)
		"empty_reload":
			if deck_mgr.get_hand(hid).is_empty():
				_gain_block(hid, p.block)
				deck_mgr.draw_cards_h(hid, p.draw)
			else:
				deck_mgr.draw_cards_h(hid, p.fallback_draw)
		"paired_draw_damage":
			var damage: int = _paired_draw_damage(hid, p)
			# Preserve legacy PER_DRAW_DMG: no strength, weak or crit additions.
			if target_alive and damage > 0:
				_deal_damage_to_enemy(target, damage)
		"weak_enemy_draw":
			# 저주 보상: 약화된 생존 적 1명당 1장 더 (최대 cap).
			var weakened := 0
			for ei in range(_enemies.size()):
				if _enemy_alive[ei] and _enemy_status[ei].get("weak", 0) > 0:
					weakened += 1
			deck_mgr.draw_cards_h(hid, int(p.draw) + mini(weakened, int(p.cap)))
		"heal_turn_damage", "heal_battle_damage":
			# 성전 보상: 아군이 실제로 회복한 양을 모든 적 피해로 바꾼다.
			_revision_damage(card, effect, target, _heal_cash_damage(effect), true, first_bonus)
		"block_damage_all":
			# 거북선 이정표: 현재 방어만큼 모든 적에게 피해, 방어는 소비하지 않는다.
			_revision_damage(card, effect, target, effect.value + _hero_block.get(hid, 0), true, first_bonus)
		"soldier_volley":
			# 질주 보상: 모든 적 피해 후 병사 전원이 즉시 공격하고, 모든 적보다 빠르면 한 번 더 공격한다.
			_revision_damage(card, effect, target, effect.value, true, first_bonus)
			var volleys: int = 2 if _owner_outpaces_enemies(hid) else 1
			for _v in range(volleys):
				for ti in range(int(_hero_status.get(hid, {}).get("tokens", 0))):
					_fire_token(hid, ti)
		"morale_spend_damage":
			var damage: int = effect.value
			if _hero_status.get(hid, {}).get("morale", 0) >= int(p.consume):
				_spend_hero_resource(hid, "morale", p.consume)
				damage = effect.bonus_value
			_revision_damage(card, effect, target, damage, false, first_bonus)
		"consume_own_block":
			var spent: int = mini(_hero_block.get(hid, 0), p.consume_cap)
			_hero_block[hid] = _hero_block.get(hid, 0) - spent
			hero_block_gained.emit(hid, -spent)
			_revision_damage(card, effect, target, effect.value + int(spent * float(p.multiplier)), false, first_bonus)
		"consume_own_tokens", "consume_own_tokens_all":
			var spent: int = _spend_hero_resource(hid, "tokens", p.get("consume_cap", p.get("consume", 0)))
			_revision_damage(card, effect, target, effect.value + spent * effect.bonus_value, effect.rule_id.ends_with("_all"), first_bonus)
		"team_morale_damage", "team_token_damage":
			var total := 0
			var key := "morale" if effect.rule_id == "team_morale_damage" else "tokens"
			if team_mgr:
				for hero in team_mgr.get_living_heroes():
					total += int(_hero_status.get(hero.hero_id, {}).get(key, 0))
			_revision_damage(card, effect, target, effect.value + mini(total * effect.bonus_value, p.cap), false, first_bonus)
		"damage_per_debuff_type":
			if target_alive:
				var count := 0
				var st: Dictionary = _enemy_status[target]
				for key in ["weak", "vulnerable", "charm"]:
					if st.get(key, 0) > 0:
						count += 1
				if st.get("poison_dmg", 0) > 0 and st.get("poison_dur", 0) > 0:
					count += 1
				_revision_damage(card, effect, target, effect.value + mini(count, p.cap) * effect.bonus_value, false, first_bonus)
		"poison_burst_multiplier":
			if target_alive:
				var poison: int = _enemy_status[target].get("poison_dmg", 0) if _enemy_status[target].get("poison_dur", 0) > 0 else 0
				_enemy_status[target]["poison_dmg"] = 0
				_enemy_status[target]["poison_dur"] = 0
				if poison > 0:
					_deal_damage_to_enemy(target, poison * int(p.multiplier), effect.damage_type, false, hid)
		"consume_charm_damage":
			if target_alive:
				# Base hit resolves first; a killed target cannot pay the follow-up.
				_revision_damage(card, effect, target, effect.value, false, first_bonus)
				if _enemy_alive[target]:
					var spent: int = mini(_enemy_status[target].get("charm", 0), p.consume_cap)
					_enemy_status[target]["charm"] = _enemy_status[target].get("charm", 0) - spent
					status_applied.emit("enemy_%d" % target, "charm", _enemy_status[target]["charm"])
					if spent > 0:
						_deal_damage_to_enemy(target, spent * effect.bonus_value, effect.damage_type, false, hid)
		"poison_existing_all_bonus", "extend_enemy_debuffs":
			for i in range(_enemies.size()):
				if not _enemy_alive[i]:
					continue
				if effect.rule_id == "poison_existing_all_bonus":
					if _enemy_status[i].get("poison_dmg", 0) > 0 and _enemy_status[i].get("poison_dur", 0) > 0:
						_enemy_status[i]["poison_dmg"] += int(p.amount)
						status_applied.emit("enemy_%d" % i, "poison", p.amount)
				else:
					for key in p.statuses:
						if _enemy_status[i].get(key, 0) > 0:
							_enemy_status[i][key] += int(p.turns)
							status_applied.emit("enemy_%d" % i, key, p.turns)
		"formation_block":
			_gain_block(hid, int(p.base) + maxi(0, team_mgr.get_living_heroes().size() - 1) * int(p.per_other_ally))
		"heal_ally_if_owner_hp_below":
			if team_mgr.get_current_hp(hid) * 100 <= team_mgr.get_hero(hid).max_hp * int(p.hp_percent):
				_heal_hero_safe(ally_id, p.amount)
		"team_block_consume_morale":
			var spent := 0
			for hero in team_mgr.get_living_heroes():
				spent += _spend_hero_resource(hero.hero_id, "morale", p.morale_per_hero)
			for hero in team_mgr.get_living_heroes():
				_gain_block(hero.hero_id, int(p.base) + spent * int(p.per_morale))
		"block_ally_if_owner_survives":
			if team_mgr.is_alive(hid):
				_gain_block(ally_id, p.amount)
		"delayed_team_heal":
			_register_power("power.limited_team_heal", hid, p.amount, {"remaining_turns": p.turns})
		"revive_or_heal":
			var dead_id := ""
			for hero in team_mgr.heroes:
				if not team_mgr.is_alive(hero.hero_id):
					dead_id = hero.hero_id
					if dead_id == ally:
						break
			if dead_id != "":
				team_mgr.revive(dead_id, maxi(1, int(team_mgr.get_hero(dead_id).max_hp * float(p.revive_percent) / 100.0)))
			else:
				_heal_hero_safe(ally_id, p.heal)
		"sacrifice_then_power":
			var hp_before: int = team_mgr.get_current_hp(hid)
			team_mgr.take_damage(hid, p.sacrifice)
			if not _hero_status.has(hid):
				_hero_status[hid] = {}
			_hero_status[hid]["sacrifice_bank"] = _hero_status[hid].get("sacrifice_bank", 0) + hp_before - team_mgr.get_current_hp(hid)
			_record_sacrifice(hid, hp_before - team_mgr.get_current_hp(hid))
			status_applied.emit(hid, "sacrifice_bank", _hero_status[hid]["sacrifice_bank"])
			if team_mgr.is_alive(hid):
				_register_power(p.power, hid, p.amount, {"card_name": card.card_name})
			_check_lose_condition()
		"sacrifice_bank_payoff", "sacrifice_bank_team_block":
			var spent := _spend_hero_resource(hid, "sacrifice_bank", p.consume_cap)
			if effect.rule_id == "sacrifice_bank_payoff":
				_revision_damage(card, effect, target, effect.value + spent, true, first_bonus)
			else:
				for hero in team_mgr.get_living_heroes():
					_gain_block(hero.hero_id, int(p.base) + spent)
		"other_card_this_turn_damage":
			var prior: int = deck_mgr.get_cards_played_this_turn(hid) - 1 if deck_mgr else 0
			_revision_damage(card, effect, target, effect.bonus_value if prior > 0 else effect.value, false, first_bonus)
		"third_card_draw_once":
			if deck_mgr and deck_mgr.get_cards_played_this_turn(hid) >= int(p.threshold) and _use_turn_effect(hid, "third_card_draw"):
				deck_mgr.draw_cards_h(hid, p.draw)
		"block_per_prior_card":
			var prior: int = maxi(0, deck_mgr.get_cards_played_this_turn(hid) - 1) if deck_mgr else 0
			_gain_block(hid, mini(prior * int(p.per_card), p.cap))
		"next_cards_cost_reduction", "next_attack_cost_reduction":
			if deck_mgr:
				deck_mgr.reserve_cost_reduction(hid, p.amount, p.count, effect.rule_id == "next_attack_cost_reduction")
		"next_attack_first_hit_bonus":
			if not _hero_status.has(hid):
				_hero_status[hid] = {}
			_hero_status[hid]["next_attack_first_hit_bonus"] = maxi(_hero_status[hid].get("next_attack_first_hit_bonus", 0), p.amount)
		"discard_up_to_one_for_block":
			_gain_block(hid, p.amount)
			_trigger_discard_pick(0, 0, hid, true)
		"block_if_target_survives":
			if target_alive or _lived_at_hit:
				_gain_block(hid, p.amount)
		"hand_empty_energy_once":
			if deck_mgr and deck_mgr.get_hand(hid).is_empty() and _use_turn_effect(hid, "empty_hand_energy"):
				deck_mgr.add_energy_h(hid, p.amount)
		"cleanse_self_weak_vulnerable_if_hand_empty":
			if deck_mgr and deck_mgr.get_hand(hid).is_empty() and _hero_status.has(hid):
				_hero_status[hid].erase("weak")
				_hero_status[hid].erase("vulnerable")
		"counter_reflect":
			if target < 0:
				for i in range(_enemies.size()):
					if is_counter_window_active(i):
						target = i
						break
			if is_counter_window_active(target):
				mech_break_charge(target)
				counter_triggered.emit(hid, target, true)
			else:
				if not _hero_status.has(hid):
					_hero_status[hid] = {}
				_hero_status[hid]["counter_pending"] = 1
				status_applied.emit(hid, "counter_pending", 1)

func _trigger_damage_rhythm(card: Resource, effect: Resource, target: int) -> void:
	for key in _active_powers.keys():
		if not key.begins_with("power.every_nth_attack_bonus:") or _active_powers[key].get("owner_id", "") != card.owner_id:
			continue
		var power: Dictionary = _active_powers[key]
		var interval: int = int(power.get("params", {}).get("bonus_value", 3))
		if interval <= 0:
			interval = 3
		if not power.has("params"):
			power["params"] = {}
		power.params["count"] = int(power.params.get("count", 0)) + 1
		if int(power.params.count) < interval:
			continue
		power.params["count"] = 0
		var amount: int = power.get("value", 0)
		if amount <= 0:
			continue
		var targets: Array = range(_enemies.size()) if effect.target == "ALL" else [target]
		for i in targets:
			if is_enemy_alive(i):
				_deal_damage_to_enemy(i, amount, effect.damage_type)

func _spend_block(hero_id: String, cap: int) -> int:
	var spent: int = mini(_hero_block.get(hero_id, 0), maxi(0, cap))
	_hero_block[hero_id] = _hero_block.get(hero_id, 0) - spent
	if spent > 0:
		hero_block_gained.emit(hero_id, -spent)
	return spent

func _spend_enemy_status(index: int, key: String, cap: int) -> int:
	var spent: int = mini(int(_enemy_status[index].get(key, 0)), maxi(0, cap))
	_enemy_status[index][key] = int(_enemy_status[index].get(key, 0)) - spent
	if spent > 0:
		status_applied.emit("enemy_%d" % index, key, _enemy_status[index][key])
	return spent

func _dnd_key(hid: String) -> String:
	return "power.double_next_damage:" + hid

func _consume_double_next_damage(amount: int) -> int:
	# 현재 hero actor 의 DND 우선, 없으면 글로벌 키. 한 번 ×2 적용 후 둘 다 erase.
	var consumed: bool = false
	if _current_actor_id.begins_with("hero:"):
		var hid: String = _current_actor_id.substr(5)
		var key: String = _dnd_key(hid)
		if _active_powers.has(key):
			amount *= 2
			_active_powers.erase(key)
			consumed = true
	if _active_powers.has(DND_KEY):
		if not consumed:
			amount *= 2
		_active_powers.erase(DND_KEY)
		consumed = true
	if consumed:
		active_powers_changed.emit()
	return amount

func _apply_discard_pick_reward(draw_count: int, energy_gain: int, owner_id: String = "") -> void:
	if not deck_mgr:
		return
	if owner_id == "":
		owner_id = get_current_hero_id()
	if owner_id == "" and not deck_mgr._heroes.is_empty():
		owner_id = deck_mgr._heroes.keys()[0]
	deck_mgr.draw_cards_h(owner_id, draw_count)
	_cards_drawn_this_turn += draw_count
	if energy_gain > 0:
		deck_mgr.add_energy_h(owner_id, energy_gain)

func _trigger_discard_pick(draw_count: int, energy_gain: int, owner_id: String = "", optional: bool = false, reward_requires_discard: bool = false) -> void:
	if not deck_mgr:
		return
	if owner_id == "":
		owner_id = get_current_hero_id()
	if owner_id == "" and not deck_mgr._heroes.is_empty():
		owner_id = deck_mgr._heroes.keys()[0]
	if deck_mgr.get_hand(owner_id).is_empty():
		if not reward_requires_discard:
			_apply_discard_pick_reward(draw_count, energy_gain, owner_id)
	else:
		_pending_discard_pick = {"draw_count": draw_count, "energy_gain": energy_gain, "owner_id": owner_id, "optional": optional, "reward_requires_discard": reward_requires_discard}
		card_pick_requested.emit("discard_optional" if optional else "discard", draw_count)

func get_pending_discard_owner() -> String:
	return _pending_discard_pick.get("owner_id", "")

func is_discard_pick_optional() -> bool:
	return _pending_discard_pick.get("optional", false)

func resolve_pending_discard_pick(picked_card: Resource) -> void:
	if _pending_discard_pick.is_empty():
		return
	var draw_count: int = _pending_discard_pick.get("draw_count", 0)
	var energy_gain: int = _pending_discard_pick.get("energy_gain", 0)
	var reward_requires_discard: bool = _pending_discard_pick.get("reward_requires_discard", false)
	var owner_id: String = get_pending_discard_owner()
	if picked_card == null and not is_discard_pick_optional():
		return
	if picked_card != null and (picked_card.owner_id != owner_id or not deck_mgr.get_hand(owner_id).has(picked_card)):
		return
	_pending_discard_pick = {}
	if deck_mgr and picked_card != null:
		deck_mgr.discard_card(picked_card)
	if picked_card != null or not reward_requires_discard:
		_apply_discard_pick_reward(draw_count, energy_gain, owner_id)
	# 보상(드로우)까지 끝난 손패를 기준으로 발동한다: 연출 대기 유무와 상관없이 같은 결과가 나온다.
	_trigger_discard_play(picked_card)

func _register_power(key: String, owner_id: String, value: int, params: Dictionary = {}) -> void:
	var power_key: String = key + ":" + owner_id
	if key == "power.strength_player" and params.has("card_name"):
		var source: String = params.card_name
		var sources: Dictionary = _active_powers.get(power_key, {}).get("params", {}).get("sources", {})
		sources[source] = maxi(sources.get(source, 0), value)
		var total := 0
		for strength in sources.values():
			total += int(strength)
		_active_powers[power_key] = {"value": total, "owner_id": owner_id, "params": {"sources": sources}}
		active_powers_changed.emit()
		return
	if _active_powers.has(power_key):
		var existing: Dictionary = _active_powers[power_key]
		existing["value"] = maxi(existing.get("value", 0), value)
		for param in params:
			if typeof(params[param]) == TYPE_INT:
				existing["params"][param] = maxi(existing["params"].get(param, 0), params[param])
			elif not existing["params"].has(param):
				existing["params"][param] = params[param]
		active_powers_changed.emit()
		return
	_active_powers[power_key] = {
		"value": value,
		"owner_id": owner_id,
		"params": params.duplicate(true),
	}
	active_powers_changed.emit()

func _trigger_active_powers(phase: String, ctx: Dictionary = {}) -> void:
	# 본인 영웅 차례 한정 — owner_id 영웅 power 만 발동 (owner 없는 글로벌 power 는 모든 영웅 차례에 발동, 3× 효과)
	var target_hero: String = ctx.get("hero_id", "")
	for power_key in _active_powers.keys():
		var power: Dictionary = _active_powers[power_key]
		var key: String = power_key.split(":")[0] if ":" in power_key else power_key
		var owner_id: String = power.get("owner_id", "")
		var v: int = power.get("value", 0)
		# player_turn_start 시 본인 영웅 power 만 발동 (다른 영웅 차례에는 skip)
		if phase in ["player_turn_start", "player_turn_end"] and target_hero != "" and owner_id != "" and owner_id != target_hero:
			continue
		if phase == "player_turn_start" and key in ["power.poison_per_turn", "power.block_per_turn", "power.heal_team_per_turn"]:
			var params: Dictionary = power.get("params", {})
			var period: int = int(params.get("upgrade_tick_period", 0))
			if period > 0:
				params["_upgrade_tick_count"] = int(params.get("_upgrade_tick_count", 0)) + 1
				if int(params["_upgrade_tick_count"]) % period == 0:
					v += int(params.get("upgrade_tick_bonus", 0))
		match key:
			"power.poison_per_turn":
				if phase == "player_turn_start":
					for ei in range(_enemies.size()):
						if _enemy_alive[ei]:
							_apply_status_to_enemy(ei, "poison", v)
			"power.block_per_turn":
				if phase == "player_turn_start":
					_hero_block[owner_id] = _hero_block.get(owner_id, 0) + v
			"power.guard_weakest":
				# 진형의 힘: 내 차례가 시작될 때 체력 비율이 가장 낮은 아군에게 방어.
				if phase == "player_turn_start":
					_gain_block(_lowest_hp_hero(), v)
			"power.heal_team_per_turn", "power.limited_team_heal":
				if phase == "player_turn_start" and team_mgr:
					for hero in team_mgr.heroes:
						_heal_hero_safe(hero.hero_id, v)
					if power.get("params", {}).has("remaining_turns"):
						power["params"]["remaining_turns"] -= 1
						if power["params"]["remaining_turns"] <= 0:
							_active_powers.erase(power_key)
			"power.draw_per_turn":
				if phase == "player_turn_start" and deck_mgr:
					# 본인 영웅에게 추가 드로우
					deck_mgr.draw_cards_h(owner_id, v)
					_cards_drawn_this_turn += v  # legacy 호환 카운터
			"power.counter_per_attack":
				if phase == "enemy_attack":
					var enemy_idx: int = ctx.get("enemy_index", -1)
					var blk: int = _hero_block.get(owner_id, 0)
					if enemy_idx >= 0 and blk > 0:
						_deal_damage_to_enemy(enemy_idx, int(blk * v / 100.0))
			"power.morale_per_turn":
				if phase == "player_turn_start":
					if not _hero_status.has(owner_id):
						_hero_status[owner_id] = {}
					var cur_morale: int = _hero_status[owner_id].get("morale", 0) + v
					_hero_status[owner_id]["morale"] = cur_morale
					morale_changed.emit(owner_id, cur_morale)
			"power.summon_per_turn":
				if phase == "player_turn_start":
					if not _hero_status.has(owner_id):
						_hero_status[owner_id] = {}
					var cur_tok: int = _hero_status[owner_id].get("tokens", 0)
					_hero_status[owner_id]["tokens"] = min(cur_tok + v, get_token_cap(owner_id))
					status_applied.emit(owner_id, "tokens", v)
				# ── 파티 연결 개편: 예약 보너스는 받는 영웅의 차례가 시작될 때 쓰이고 사라진다 ──
			"power.queued_attack_discount":
				if phase == "player_turn_start" and deck_mgr:
					deck_mgr.reserve_cost_reduction(owner_id, v, 1, true)
					_active_powers.erase(power_key)
			"power.queued_card_free":
				if phase == "player_turn_start" and deck_mgr:
					deck_mgr.reserve_cost_reduction(owner_id, FREE_CARD_REDUCTION, 1)
					_active_powers.erase(power_key)
			"power.queued_energy":
				if phase == "player_turn_start" and deck_mgr:
					deck_mgr.add_energy_h(owner_id, v)
					_active_powers.erase(power_key)
			"power.soldier_morale":
				if phase == "player_turn_start" and int(_hero_status.get(owner_id, {}).get("tokens", 0)) >= LEGION_MORALE_SOLDIERS:
					_grant_morale(owner_id, v)
			"power.morale_end_block":
				if phase == "player_turn_end":
					_gain_block(owner_id, mini(int(_hero_status.get(owner_id, {}).get("morale", 0)), MORALE_GUARD_CAP) * v)
			"power.on_enthrall_strength":
				if phase == "on_enthrall":
					var _oes_id: String = power.get("owner_id", "")
					var cur_str: int = _active_powers.get("power.strength_player:" + _oes_id, {}).get("value", 0)
					_active_powers["power.strength_player:" + _oes_id] = {
						"value": cur_str + v,
						"owner_id": _oes_id,
						"params": {},
					}
					active_powers_changed.emit()
	if phase == "player_turn_start":
		active_powers_changed.emit()

func _track_card_type_counters(card: Resource) -> void:
	for ei in _enemy_card_counters:
		if not _enemy_alive[int(ei)]:
			continue
		var trigger: Dictionary = _enemies[int(ei)].card_count_trigger
		if int(card.card_type) != int(trigger.get("card_type", -1)):
			continue
		var ctr: Dictionary = _enemy_card_counters[ei]
		ctr["count"] += 1
		var threshold: int = trigger.get("threshold", 0)
		var fired: int = ctr.get("fired_count", 0)
		var should_fire: bool = threshold > 0 and ctr["count"] >= threshold
		if should_fire and not trigger.get("repeat", true) and fired >= 1:
			should_fire = false
		if should_fire:
			ctr["fired_count"] = fired + 1
			ctr["count"] = 0
			var intent: Resource = trigger.get("intent")
			if intent != null and intent is IntentRes:
				_execute_intent(int(ei), intent)
		enemy_counter_changed.emit(int(ei))

func get_enemy_counter(enemy_index: int) -> Dictionary:
	if not _enemy_card_counters.has(enemy_index):
		return {}
	var ctr: Dictionary = _enemy_card_counters[enemy_index]
	var trigger: Dictionary = _enemies[enemy_index].card_count_trigger
	return {
		"count": ctr.get("count", 0),
		"threshold": trigger.get("threshold", 0),
		"card_type": trigger.get("card_type", -1),
		"intent": trigger.get("intent"),
		"tooltip_key": trigger.get("tooltip_key", ""),
	}

# 무작위 연타가 맞힐 적을 미리 고른다 — 연출이 실제로 맞을 적에게 가도록. 그 사이에 쓰러진 적은 맞힐 때 다시 고른다.
func _roll_random_hits(card: Resource) -> Array:
	var out: Array = []
	for e: Resource in card.effects:
		if e.effect_type == EffectRes.EffectType.MULTI_HIT_RANDOM and out.is_empty():
			var living: Array = range(_enemies.size()).filter(func(i: int) -> bool: return _enemy_alive[i])
			for _h in range(e.hit_count if not living.is_empty() else 0):
				out.append(living[randi() % living.size()])
	return out

func _apply_card_effects(card: Resource, target_enemy_index: int, target_hero_id: String = "") -> void:
	# 카드 소유 영웅이 사망 상태면 효과 없음
	if team_mgr and not team_mgr.is_alive(card.owner_id):
		return
	# 검사의 결의: 이번 차례 첫 공격 카드를 기록한다 (예측 피해보다 먼저).
	if card.card_type == CardRes.CardType.ATTACK and not _in_echo_replay:
		if not _turn_effect_uses.has(card.owner_id):
			_turn_effect_uses[card.owner_id] = {}
		if not _turn_effect_uses[card.owner_id].has("first_attack_card"):
			_turn_effect_uses[card.owner_id]["first_attack_card"] = card.get_instance_id()
		# 선풍참: 이번 차례에 낸 공격 카드 수. 이 카드보다 먼저 낸 수는 카드마다 적어 둔다.
		var _uses: Dictionary = _turn_effect_uses[card.owner_id]
		var _prior: int = int(_uses.get("attack_cards", 0))
		_uses["attack_cards"] = _prior + 1
		_uses.get_or_add("attack_order", {})[card.get_instance_id()] = _prior
	# 기동의 권능: 이 카드를 내기 전에 이미 올라와 있던 권능만 발동한다 (권능 카드 자신은 세지 않는다).
	var ping_power: Dictionary = _active_powers.get("power.card_play_ping:" + card.owner_id, {})
	# VFX 차지 시작 — battle_scene 이 받아 owner→target VFX 재생
	motion_wait = 0.0
	vfx_picks = _roll_random_hits(card)
	var _picks := vfx_picks
	var _steps := card_vfx_steps(card, target_enemy_index, target_hero_id)
	vfx_steps = _steps
	card_vfx_charge_start.emit(card, target_enemy_index, target_hero_id)
	var _wait := motion_wait
	# 차지 중 카드의 예측 데미지 즉시 누적 — 다음 카드 입력 시 사망 예정 적 차단/UI 갱신
	var _pending_estimate := _estimate_card_damage(card, target_enemy_index)
	for _ei in _pending_estimate:
		_add_pending_dmg(_ei, _pending_estimate[_ei])
	# 각 효과를 자기 VFX 그룹의 impact 시점에 맞춰 적용 — 데미지/상태 폰트가 해당 VFX 임팩트와 동기.
	# 효과를 impact delay 오름차순(동일 delay 는 원래 순서 유지)으로 정렬 후, 각 효과 적용 직전
	# 자기 VFX 그룹 impact 까지 대기. ATTACK 카드는 모든 효과가 같은 delay → 한 번에 적용 (기존 동작).
	# 테스트 환경(_vfx_speed_mul()==0)에서는 모든 delay 0 → 대기 없이 즉시 일괄 적용.
	# 화면의 연출은 속도 설정과 상관없이 같은 빠르기로 뜬다. 그래서 설정을 곱하지 않은 시간으로 기다린다.
	var _mul := _vfx_speed_mul()
	var _several := _steps.size() > 1
	var _clock: SceneTreeTimer = get_tree().create_timer(60.0) if _mul > 0.0 else null
	var _ordered: Array = []
	for _oi in range(card.effects.size()):
		var _step := _step_of(_steps, card, card.effects[_oi], target_enemy_index, target_hero_id) if _mul > 0.0 else {}
		# 베기처럼 이펙트가 따로 없는 공격은 무기가 닿는 순간까지만 기다린다
		var _sd: float = _step["at"] + _wait if not _step.is_empty() else 0.0
		var _entry := [_sd, _oi, card.effects[_oi], not _step.is_empty() and _step["at"] > _step["start"]]
		# 다음 공격 강화는 방어 연출을 기다리지 않는다. 바로 이어 낸 공격이 쓸 수 있어야 한다.
		if card.card_type != CardRes.CardType.ATTACK and card.effects[_oi].rule_id in ["next_attack_first_hit_bonus", "duel_preparation"]:
			_ordered.push_front(_entry)
		else:
			_ordered.append(_entry)
	# Effects resolve in authored order; VFX timing must not reorder sacrifice/payoff.
	_kills_this_card = 0
	_enthralls_this_card = 0
	var next_hit_bonus: int = 0
	if card.card_type == CardRes.CardType.ATTACK:
		next_hit_bonus = _hero_status.get(card.owner_id, {}).get("next_attack_first_hit_bonus", 0)
		if _hero_status.has(card.owner_id):
			_hero_status[card.owner_id].erase("next_attack_first_hit_bonus")
		if card.owner_id == "musashi":
			_swordsman_vow_speed()
		# 황제의 무도 (나폴레옹×무사시): 적이 1명뿐일 때 무사시가 공격하면 나폴레옹 사기 +1 (무사시 차례당 1회)
		if card.owner_id == "musashi" and _get_living_enemy_count() == 1 and team_mgr.is_alive("napoleon") and _use_turn_effect("musashi", "synergy_emperor_dance_solo"):
			_grant_morale("napoleon", 1)
			synergy_triggered.emit("synergy.napoleon_musashi.name", "musashi")
	var first_damage_effect := true
	var _stage_elapsed := 0.0
	var _pending_cleared := false
	# 여기서 들어가는 피해·독은 이 카드와 그 주인의 것. 연출을 기다리는 동안에는 꺼 둔다 — 그 사이의 피해는 남의 것이다.
	var _prev_hint: String = _mech_source_hint
	var _prev_card: Resource = _mech_card_ctx
	_mech_source_hint = card.owner_id
	_mech_card_ctx = card
	# 가시에 찔릴 영웅과 이 카드의 처치·반함 수도 같다. 기다리는 동안 다른 카드가 고쳐 쓰므로 보관했다가 되돌린다.
	var _prev_thorns: String = _thorns_attacker
	var _own_thorns: String = card.owner_id if card.card_type == CardRes.CardType.ATTACK else ""
	_thorns_attacker = _own_thorns
	for _op in _ordered:
		if team_mgr and not team_mgr.is_alive(card.owner_id):
			break
		var _stage_d: float = _op[0]
		var effect = _op[2]
		if _stage_d > _stage_elapsed + 0.02:
			# 이 효과 VFX 그룹의 impact 까지 대기 (다음 vfx_impact_resolved 신호 = 이 그룹 빔).
			_mech_source_hint = _prev_hint
			_mech_card_ctx = _prev_card
			_thorns_attacker = _prev_thorns
			var _own_kills: int = _kills_this_card
			var _own_enthralls: int = _enthralls_this_card
			var _left: float = _stage_d - (60.0 - _clock.time_left)
			var _lived: bool = effect.rule_id in _SURVIVE_RULES and target_enemy_index >= 0 and target_enemy_index < _enemy_alive.size() and _enemy_alive[target_enemy_index]
			if _left > 0.0:
				# 연출이 여럿이면 제 차례보다 이른 신호는 다른 연출의 것이다. 무기가 아직 닿지 않았을 때의 신호도 그렇다.
				if _op[3]:
					await _await_vfx_impact(_left + 0.5, _left - 0.1 if _several else _wait - (60.0 - _clock.time_left) - 0.05)
				else:
					await get_tree().create_timer(_left).timeout
			_stage_elapsed = _stage_d
			if not is_battle_active:
				if not _pending_cleared:
					for _ei in _pending_estimate:
						_clear_pending_dmg(_ei, _pending_estimate[_ei])
				return
			if team_mgr and not team_mgr.is_alive(card.owner_id):
				if not _pending_cleared:
					for _ei in _pending_estimate:
						_clear_pending_dmg(_ei, _pending_estimate[_ei])
				return
			_prev_hint = _mech_source_hint
			_prev_card = _mech_card_ctx
			_mech_source_hint = card.owner_id
			_mech_card_ctx = card
			_prev_thorns = _thorns_attacker
			_thorns_attacker = _own_thorns
			_kills_this_card = _own_kills
			_enthralls_this_card = _own_enthralls
			_lived_at_hit = _lived
		# 첫 실제 적용 직전 1회 pending(예측 데미지) 차감 → 실제 데미지 시그널이 hp 갱신
		if not _pending_cleared:
			for _ei in _pending_estimate:
				_clear_pending_dmg(_ei, _pending_estimate[_ei])
			_pending_cleared = true
		# condition 필드 평가 — 조건 불충족 시 이 효과 스킵
		if effect.condition != "" and not _evaluate_condition(effect.condition, card):
			continue
		if effect.rule_id != "":
			_apply_revision_effect(card, effect, target_enemy_index, target_hero_id, next_hit_bonus if first_damage_effect else 0)
			_lived_at_hit = false
			if effect.effect_type == EffectRes.EffectType.DAMAGE:
				first_damage_effect = false
			continue
		match effect.effect_type:
			EffectRes.EffectType.DAMAGE:
				var owner_status: Dictionary = _hero_status.get(card.owner_id, {})
				# power.strength_player: 영웅 측 strength 플랫 보너스
				var _str_flat: int = _hero_strength(card.owner_id)
				# 공격자 out_pct 기본값 — weak(-0.25), 검사의 결의(첫 공격 카드)
				var _base_out_pct: float = _attack_pct_bonus(card)
				if owner_status.get("weak", 0) > 0:
					_base_out_pct -= 0.25
				# power.bonus_per_hit: 히트당 추가 피해
				var _bph: int = _active_powers.get("power.bonus_per_hit:" + card.owner_id, {}).get("value", 0)
				for _hit in range(effect.hit_count):
					if effect.target == "ALL":
						for i in range(_enemies.size()):
							if _enemy_alive[i]:
								# 치명타 — 적 status.marked_by 비어있지 않으면 +30%
								var _all_hm: bool = not _enemy_status[i].get("marked_by", []).is_empty()
								var _all_cr: Dictionary = _roll_crit(i, _all_hm, card.owner_id)
								var _all_out_pct: float = _base_out_pct
								var _all_ctx := DamageContext.new()
								_all_ctx.base = effect.value
								_all_ctx.flat = _str_flat + (next_hit_bonus if _hit == 0 and first_damage_effect else 0)
								_all_ctx.out_pct = _all_out_pct
								_all_ctx.crit_mult = _all_cr["crit_mult"]
								var _all_dmg: float = _outgoing_damage(_all_ctx)
								_deal_damage_to_enemy(i, _all_dmg, effect.damage_type, _all_cr["is_crit"], card.owner_id)
								if _bph > 0:
									_deal_damage_to_enemy(i, _bph, effect.damage_type)
								_last_attacker[i] = card.owner_id
					else:
						if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
							var _hm: bool = not _enemy_status[target_enemy_index].get("marked_by", []).is_empty()
							var _cr: Dictionary = _roll_crit(target_enemy_index, _hm, card.owner_id)
							var _sgl_out_pct: float = _base_out_pct
							var _sgl_ctx := DamageContext.new()
							_sgl_ctx.base = effect.value
							_sgl_ctx.flat = _str_flat + (next_hit_bonus if _hit == 0 and first_damage_effect else 0)
							_sgl_ctx.out_pct = _sgl_out_pct
							_sgl_ctx.crit_mult = _cr["crit_mult"]
							var _sgl_dmg: float = _outgoing_damage(_sgl_ctx)
							hit_look = effect.look
							_deal_damage_to_enemy(target_enemy_index, _sgl_dmg, effect.damage_type, _cr["is_crit"], card.owner_id)
							if _bph > 0:
								_deal_damage_to_enemy(target_enemy_index, _bph, effect.damage_type)
							hit_look = ""
							_last_attacker[target_enemy_index] = card.owner_id
				# power.every_nth_attack_bonus: N번째 DAMAGE 효과마다 추가 피해
				first_damage_effect = false
				_trigger_damage_rhythm(card, effect, target_enemy_index)
			EffectRes.EffectType.BLOCK:
				var block_id: String = target_hero_id if effect.target == "ALLY" and target_hero_id != "" else card.owner_id
				_gain_block(block_id, effect.value)
			EffectRes.EffectType.APPLY_STATUS:
				if effect.status_type.begins_with("power."):
					var _pw_params: Dictionary = {}
					if effect.bonus_value > 0:
						_pw_params["bonus_value"] = effect.bonus_value
					_pw_params.merge(effect.rule_params, true)
					_pw_params["card_name"] = card.card_name
					var _pw_aid: String = "hero:" + card.owner_id
					var _pw_old_sp: int = _actor_speed(_pw_aid) if effect.status_type == "power.speed_buff" else 0
					if effect.status_type == "power.spend_all_energy_poison_double":
						_spend_all_energy_poison_double(card.owner_id)
					else:
						_register_power(effect.status_type, card.owner_id, effect.value, _pw_params)
					if effect.rule_params.get("immediate_morale", 0) > 0:
						_apply_status_to_hero(card.owner_id, "morale", effect.rule_params.immediate_morale)
						morale_changed.emit(card.owner_id, _hero_status[card.owner_id].get("morale", 0))
					if effect.status_type == "power.speed_buff":
						_adjust_turn_queue_for_speed_change(_pw_aid, _pw_old_sp)
				else:
					var _as_stacks: int = effect.value
					# power.debuff_amplify: 약화/취약/독 부여 시 추가 스택
					if effect.status_type in ["weak", "vulnerable", "poison"]:
						_as_stacks += _active_powers.get("power.debuff_amplify:" + card.owner_id, {}).get("value", 0)
					# power.poison_double_application: 독 부여 시 스택 ×2
					if effect.status_type == "poison" and _active_powers.has("power.poison_double_application:" + card.owner_id):
						_as_stacks = _as_stacks * 2
					if effect.status_type == "duel_lock":
						_apply_duel_lock(target_enemy_index, card.owner_id, _as_stacks)
					elif effect.target == "ALL":
						for i in range(_enemies.size()):
							if _enemy_alive[i]:
								if effect.status_type == "taunt":
									_apply_taunt_to_enemy(i, _as_stacks, card.owner_id)
								else:
									_apply_status_to_enemy(i, effect.status_type, _as_stacks)
					elif effect.target == "SELF":
						_apply_status_to_hero(card.owner_id, effect.status_type, _as_stacks)
					elif effect.target == "ALL_ALLIES":
						if team_mgr:
							for hero in team_mgr.get_living_heroes():
								_apply_status_to_hero(hero.hero_id, effect.status_type, _as_stacks)
					elif effect.target == "ALLY":
						var ally_id: String = target_hero_id if target_hero_id != "" else card.owner_id
						_apply_status_to_hero(ally_id, effect.status_type, _as_stacks)
					else:
						if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
							if effect.status_type == "taunt":
								_apply_taunt_to_enemy(target_enemy_index, _as_stacks, card.owner_id)
							else:
								_apply_status_to_enemy(target_enemy_index, effect.status_type, _as_stacks)
			EffectRes.EffectType.DRAW:
				if deck_mgr:
					deck_mgr.draw_cards_h(card.owner_id, effect.value)
					_cards_drawn_this_turn += effect.value
			EffectRes.EffectType.ENERGY:
				if deck_mgr:
					deck_mgr.add_energy_h(card.owner_id, effect.value)
			EffectRes.EffectType.HEAL:
				if team_mgr:
					var heal_id := _heal_target(effect, card.owner_id, target_hero_id)
					_heal_hero_safe(heal_id, effect.value)
					# 성녀의 방패 (잔다르크×이순신): 잔다르크 힐 시 대상 방어구 +40
					if card.owner_id == "joan_of_arc" and team_mgr.is_alive("yi_sun_sin"):
						_hero_block[heal_id] = _hero_block.get(heal_id, 0) + _combat_literal(40)
						hero_block_gained.emit(heal_id, _combat_literal(40))
						hero_block_vfx.emit(heal_id)
			EffectRes.EffectType.GAIN_MORALE:
				if not _hero_status.has(card.owner_id):
					_hero_status[card.owner_id] = {}
				var new_morale: int = _hero_status[card.owner_id].get("morale", 0) + effect.value
				_hero_status[card.owner_id]["morale"] = new_morale
				status_applied.emit(card.owner_id, "morale", effect.value)
				morale_changed.emit(card.owner_id, new_morale)
			EffectRes.EffectType.CHARM:
				var _charm_stacks: int = effect.value
				# power.charm_double_apply: 적용 스택 수 배증
				var _cdbl: int = _active_powers.get("power.charm_double_apply:" + card.owner_id, {}).get("value", 0)
				if _cdbl > 0:
					_charm_stacks = _charm_stacks * (1 + _cdbl)
				if effect.target == "ALL":
					for ei in range(_enemies.size()):
						if not _enemy_alive[ei]:
							continue
						if effect.condition == "enemy_hp_below_50":
							var _max_chp: int = _enemies[ei].max_hp
							if not (_max_chp > 0 and float(_enemy_hp[ei]) / float(_max_chp) <= 0.50):
								continue
						_apply_status_to_enemy(ei, "charm", _charm_stacks)
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					_apply_status_to_enemy(target_enemy_index, "charm", _charm_stacks)
			EffectRes.EffectType.CONSUME_MORALE:
				var morale: int = _hero_status.get(card.owner_id, {}).get("morale", 0)
				if morale >= effect.value:
					var new_morale: int = morale - effect.value
					_hero_status[card.owner_id]["morale"] = new_morale
					morale_changed.emit(card.owner_id, new_morale)
					if effect.value > 0:
						_on_morale_spent(card.owner_id)
					if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
						_deal_damage_to_enemy(target_enemy_index, effect.bonus_value, effect.damage_type)
			EffectRes.EffectType.POISON_BURST:
				if effect.target == "ALL":
					for _pbi in range(_enemies.size()):
						if _enemy_alive[_pbi]:
							var _pb_pdmg: int = _enemy_status[_pbi].get("poison_dmg", 0)
							if _pb_pdmg > 0:
								var _pb_dmg: int = _pb_pdmg * effect.value / 100
								_deal_damage_to_enemy(_pbi, _pb_dmg, effect.damage_type)
								_enemy_status[_pbi]["poison_dmg"] = 0
								_enemy_status[_pbi]["poison_dur"] = 0
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					var pdmg: int = _enemy_status[target_enemy_index].get("poison_dmg", 0)
					if pdmg > 0:
						var burst_dmg: int = pdmg * effect.value / 100
						_deal_damage_to_enemy(target_enemy_index, burst_dmg, effect.damage_type)
						_enemy_status[target_enemy_index]["poison_dmg"] = 0
						_enemy_status[target_enemy_index]["poison_dur"] = 0
			EffectRes.EffectType.COUNTER_BLOCK:
				var block: int = _hero_block.get(card.owner_id, 0)
				var dmg: int = int(block * effect.value / 100.0)
				if target_enemy_index >= 0 and dmg > 0:
					_deal_damage_to_enemy(target_enemy_index, dmg)
			EffectRes.EffectType.BLOCK_ALL:
				if team_mgr:
					# 사망 영웅 제외 — 살아있는 영웅만 BLOCK
					for hero in team_mgr.heroes:
						if team_mgr.is_alive(hero.hero_id):
							_hero_block[hero.hero_id] = _hero_block.get(hero.hero_id, 0) + effect.value
							hero_block_gained.emit(hero.hero_id, effect.value)
			EffectRes.EffectType.HEAL_ALL:
				if team_mgr:
					var heal_amt: int = effect.value
					if effect.status_type == "dead_ally_count":
						var dead_count: int = 0
						for hero in team_mgr.heroes:
							if not team_mgr.is_alive(hero.hero_id):
								dead_count += 1
						heal_amt = effect.value * dead_count
					heal_amt = heal_amt
					# 사망 영웅 제외 — 살아있는 영웅만 HEAL (REVIVE 는 별도 effect_type)
					for hero in team_mgr.heroes:
						if team_mgr.is_alive(hero.hero_id):
							_heal_hero_safe(hero.hero_id, heal_amt)
			EffectRes.EffectType.FORMATION_BLOCK:
				if team_mgr:
					var count: int = team_mgr.get_living_heroes().size()
					_hero_block[card.owner_id] = _hero_block.get(card.owner_id, 0) + count * effect.value
			EffectRes.EffectType.COST_NEXT:
				if deck_mgr:
					deck_mgr.add_pending_cost_reduction(card.owner_id, effect.value)
			EffectRes.EffectType.CONDITIONAL_DMG:
				if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					if effect.status_type == "dead_ally_count":
						# 사망 아군 수 × bonus_value + value 피해
						var dead_count: int = 0
						if team_mgr:
							for h in team_mgr.heroes:
								if not team_mgr.is_alive(h.hero_id):
									dead_count += 1
						var total_dmg: int = effect.value + effect.bonus_value * dead_count
						_revision_damage(card, effect, target_enemy_index, total_dmg, false, next_hit_bonus if first_damage_effect else 0)
					else:
						var condition_met: bool
						var es: Dictionary = _enemy_status[target_enemy_index]
						match effect.status_type:
							"low_hp", "very_low_hp":
								condition_met = _evaluate_condition(effect.status_type, card)
							"morale":
								condition_met = _hero_status.get(card.owner_id, {}).get("morale", 0) > 0
							"has_poison":
								condition_met = es.get("poison_dmg", 0) > 0
							"has_poison_5":
								condition_met = es.get("poison_dmg", 0) >= _combat_literal(5)
							"has_poison_10":
								condition_met = es.get("poison_dmg", 0) >= _combat_literal(10)
							"has_poison_1", "has_poison_2":
								condition_met = es.get("poison_dmg", 0) >= effect.status_type.trim_prefix("has_poison_").to_int()
							"has_debuffs_3":
								var dc: int = 0
								for dt: String in ["weak", "vulnerable"]:
									if es.get(dt, 0) > 0:
										dc += 1
								if es.get("poison_dmg", 0) > 0:
									dc += 1
								condition_met = dc >= 3
							"enemy_count_1":
								condition_met = _solo_condition_met(card.owner_id)
							"hand_size_0":
								condition_met = deck_mgr != null and deck_mgr.get_hand(card.owner_id).is_empty()
							"cards_played_before":
								condition_met = deck_mgr != null and deck_mgr.get_cards_played_this_turn(card.owner_id) >= 2
							"enemy_hp_below_30":
								var _max_hp_30: int = _enemies[target_enemy_index].max_hp
								condition_met = _max_hp_30 > 0 and float(_enemy_hp[target_enemy_index]) / float(_max_hp_30) <= 0.30
							"enemy_hp_below_50":
								var _max_hp_50: int = _enemies[target_enemy_index].max_hp
								condition_met = _max_hp_50 > 0 and float(_enemy_hp[target_enemy_index]) / float(_max_hp_50) <= 0.50
							"team_hp_below_30":
								var below_30: bool = false
								if team_mgr:
									for h in team_mgr.heroes:
										if team_mgr.is_alive(h.hero_id):
											var ratio: float = float(team_mgr.get_current_hp(h.hero_id)) / float(h.max_hp)
											if ratio <= 0.30:
												below_30 = true
												break
								condition_met = below_30
							_:
								condition_met = es.get(effect.status_type, 0) > 0
						var dmg: int = effect.bonus_value if condition_met else effect.value
						_revision_damage(card, effect, target_enemy_index, dmg, false, next_hit_bonus if first_damage_effect else 0)
					first_damage_effect = false
			EffectRes.EffectType.SUMMON_TOKEN:
				if not _hero_status.has(card.owner_id):
					_hero_status[card.owner_id] = {}
				var cur: int = _hero_status[card.owner_id].get("tokens", 0)
				_hero_status[card.owner_id]["tokens"] = min(cur + effect.value, get_token_cap(card.owner_id))
				status_applied.emit(card.owner_id, "tokens", effect.value)
			EffectRes.EffectType.REVIVE:
				if team_mgr:
					var revive_id: String = target_hero_id
					if revive_id == "" or team_mgr.is_alive(revive_id):
						for hero in team_mgr.heroes:
							if not team_mgr.is_alive(hero.hero_id):
								revive_id = hero.hero_id
								break
					if revive_id != "" and not team_mgr.is_alive(revive_id):
						var revive_hero = team_mgr.get_hero(revive_id)
						if revive_hero != null:
							var revive_hp: int = max(1, revive_hero.max_hp * effect.value / 100)
							team_mgr.revive(revive_id, revive_hp)
			EffectRes.EffectType.SACRIFICE_HP:
				if team_mgr:
					var hp_before: int = team_mgr.get_current_hp(card.owner_id)
					team_mgr.take_damage(card.owner_id, effect.value)
					# 전투 중 누적 희생 HP — 잔다르크 고유 상태이상 sacrifice_bank (상태이상 UI 표시)
					if not _hero_status.has(card.owner_id):
						_hero_status[card.owner_id] = {}
					var _bank_total: int = _hero_status[card.owner_id].get("sacrifice_bank", 0) + hp_before - team_mgr.get_current_hp(card.owner_id)
					_hero_status[card.owner_id]["sacrifice_bank"] = _bank_total
					_record_sacrifice(card.owner_id, hp_before - team_mgr.get_current_hp(card.owner_id))
					status_applied.emit(card.owner_id, "sacrifice_bank", _bank_total)
					_check_lose_condition()
			EffectRes.EffectType.COST_ZERO_TURN:
				if deck_mgr:
					deck_mgr.set_pending_all_cost_zero(card.owner_id, true)
			EffectRes.EffectType.BLOCK_PER_CARDS_PLAYED:
				# 본인 영웅 차례 내 카드 사용 횟수 (DeckManager 영웅별)
				var played: int = deck_mgr.get_cards_played_this_turn(card.owner_id) if deck_mgr else 0
				var block_amount: int = played * effect.value
				_hero_block[card.owner_id] = _hero_block.get(card.owner_id, 0) + block_amount
			EffectRes.EffectType.ON_KILL_DRAW:
				# 이번 카드로 처치된 적 수만큼 본인 영웅 드로우
				if deck_mgr:
					for _i in range(_kills_this_card):
						deck_mgr.draw_cards_h(card.owner_id, effect.value)
			EffectRes.EffectType.DRAW_PER_ENTHRALL:
				# 이번 카드로 반함 발동 횟수 × value, 본인 영웅 드로우
				if deck_mgr and _enthralls_this_card > 0:
					var _draw_amt: int = _enthralls_this_card * effect.value
					deck_mgr.draw_cards_h(card.owner_id, _draw_amt)
					_cards_drawn_this_turn += _draw_amt
			EffectRes.EffectType.DAMAGE_PER_CHARMED_ENEMY:
				# charm 스택 보유 적 수 × value 피해
				var _charmed_count: int = 0
				for _cei in range(_enemies.size()):
					if _enemy_alive[_cei] and _enemy_status[_cei].get("charm", 0) > 0:
						_charmed_count += 1
				var _cpce_dmg: int = _charmed_count * effect.value
				if effect.target == "ALL":
					for _cei2 in range(_enemies.size()):
						if _enemy_alive[_cei2]:
							_deal_damage_to_enemy(_cei2, _cpce_dmg, effect.damage_type)
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					_deal_damage_to_enemy(target_enemy_index, _cpce_dmg, effect.damage_type)
			EffectRes.EffectType.PURGE_STATUS:
				if team_mgr:
					var heroes_to_purge: Array = []
					if effect.target == "ALL":
						heroes_to_purge = team_mgr.heroes
					else:
						for h in team_mgr.heroes:
							if h.hero_id == card.owner_id:
								heroes_to_purge = [h]
								break
					for h in heroes_to_purge:
						if not _hero_status.has(h.hero_id):
							continue
						for debuff in ["weak", "vulnerable", "poison_dmg", "charm"]:
							_hero_status[h.hero_id].erase(debuff)
					# 성스러운 독 (잔다르크×클레오파트라): 정화한 아군을 힐 100
					if card.owner_id == "joan_of_arc" and team_mgr.is_alive("cleopatra"):
						for _sv_h in heroes_to_purge:
							_heal_hero_safe(_sv_h.hero_id, _combat_literal(100))
			EffectRes.EffectType.PER_DRAW_DMG:
				# 본인 영웅의 이번 차례 드로우 수 × value
				var drawn: int = deck_mgr.get_draws_this_turn(card.owner_id) if deck_mgr else 0
				if target_enemy_index >= 0 and drawn > 0:
					var dmg: int = drawn * effect.value
					_deal_damage_to_enemy(target_enemy_index, dmg)
			EffectRes.EffectType.DAMAGE_PER_BLOCK:
				var block: int = _hero_block.get(card.owner_id, 0)
				var dmg: int = int(block * effect.value / 100.0)
				if target_enemy_index >= 0 and dmg > 0:
					_deal_damage_to_enemy(target_enemy_index, _with_attack_bonus(card, dmg))
			EffectRes.EffectType.DAMAGE_PER_DEAD_ALLY:
				if target_enemy_index >= 0 and team_mgr:
					var dead_count: int = 0
					for h in team_mgr.heroes:
						if not team_mgr.is_alive(h.hero_id):
							dead_count += 1
					if dead_count > 0:
						_deal_damage_to_enemy(target_enemy_index, dead_count * effect.value, effect.damage_type)
			EffectRes.EffectType.DOUBLE_NEXT_DAMAGE:
				# 본인 영웅 다음 데미지 ×2 + 글로벌 슬롯도 등록 (cross-hero / poison tick 호환)
				_active_powers[_dnd_key(card.owner_id)] = {"value": 1, "owner_id": card.owner_id, "params": {}}
				_active_powers[DND_KEY] = {"value": 1, "owner_id": "__global__", "params": {}}
				active_powers_changed.emit()
			EffectRes.EffectType.DISCARD_PICK_DRAW:
				_trigger_discard_pick(effect.value, 1, card.owner_id)
			EffectRes.EffectType.MORALE_TO_BLOCK:
				var morale: int = _hero_status.get(card.owner_id, {}).get("morale", 0)
				if morale > 0:
					_hero_block[card.owner_id] = _hero_block.get(card.owner_id, 0) + morale * effect.value
			EffectRes.EffectType.DAMAGE_PER_HAND_SIZE:
				# 본인 영웅의 현재 핸드 크기 × value
				if target_enemy_index >= 0 and deck_mgr:
					var hand_size: int = deck_mgr.get_hand(card.owner_id).size()
					if hand_size > 0:
						_deal_damage_to_enemy(target_enemy_index, hand_size * effect.value, effect.damage_type)
			EffectRes.EffectType.DAMAGE_PER_TOKEN:
				var _dpt_tokens: int = _hero_status.get(card.owner_id, {}).get("tokens", 0)
				if _dpt_tokens > 0:
					var _dpt_bonus: int = _active_powers.get("power.token_bonus_dmg:" + card.owner_id, {}).get("value", 0)
					var _dpt_dmg: int = _dpt_tokens * (effect.value + _dpt_bonus)
					if effect.target == "ALL":
						for i in range(_enemies.size()):
							if _enemy_alive[i]:
								_deal_damage_to_enemy(i, _dpt_dmg, effect.damage_type)
					elif target_enemy_index >= 0:
						_deal_damage_to_enemy(target_enemy_index, _dpt_dmg, effect.damage_type)
			EffectRes.EffectType.DAMAGE_PER_TEAM_MORALE:
				# 교차 영웅: 생존 영웅 전원의 사기 합산 × value 피해
				if team_mgr:
					var _dptm_total: int = 0
					for h in team_mgr.heroes:
						if team_mgr.is_alive(h.hero_id):
							_dptm_total += _hero_status.get(h.hero_id, {}).get("morale", 0)
					if _dptm_total > 0:
						var _dptm_dmg: int = _dptm_total * effect.value
						if effect.target == "ALL":
							for i in range(_enemies.size()):
								if _enemy_alive[i]:
									_deal_damage_to_enemy(i, _dptm_dmg, effect.damage_type)
						elif target_enemy_index >= 0:
							_deal_damage_to_enemy(target_enemy_index, _dptm_dmg, effect.damage_type)
			EffectRes.EffectType.DAMAGE_PER_TEAM_TOKEN:
				# 교차 영웅: 생존 영웅 전원의 토큰 합산 × value 피해
				if team_mgr:
					var _dptt_total: int = 0
					for h in team_mgr.heroes:
						if team_mgr.is_alive(h.hero_id):
							_dptt_total += _hero_status.get(h.hero_id, {}).get("tokens", 0)
					if _dptt_total > 0:
						var _dptt_dmg: int = _dptt_total * effect.value
						if effect.target == "ALL":
							for i in range(_enemies.size()):
								if _enemy_alive[i]:
									_deal_damage_to_enemy(i, _dptt_dmg, effect.damage_type)
						elif target_enemy_index >= 0:
							_deal_damage_to_enemy(target_enemy_index, _dptt_dmg, effect.damage_type)
			EffectRes.EffectType.CONSUME_TEAM_MORALE:
				# 교차 영웅: 생존 영웅 각자 value 사기 소모 → 소모 총량 × bonus_value 만큼 팀 전체 방어
				if team_mgr:
					var _ctm_spent: int = 0
					for h in team_mgr.heroes:
						if not team_mgr.is_alive(h.hero_id):
							continue
						var _ctm_m: int = _hero_status.get(h.hero_id, {}).get("morale", 0)
						var _ctm_take: int = min(_ctm_m, effect.value)
						if _ctm_take > 0:
							if not _hero_status.has(h.hero_id):
								_hero_status[h.hero_id] = {}
							_hero_status[h.hero_id]["morale"] = _ctm_m - _ctm_take
							morale_changed.emit(h.hero_id, _ctm_m - _ctm_take)
							_on_morale_spent(h.hero_id)
							_ctm_spent += _ctm_take
					if _ctm_spent > 0:
						var _ctm_block: int = _ctm_spent * effect.bonus_value
						for h2 in team_mgr.heroes:
							if team_mgr.is_alive(h2.hero_id):
								_hero_block[h2.hero_id] = _hero_block.get(h2.hero_id, 0) + _ctm_block
								hero_block_gained.emit(h2.hero_id, _ctm_block)
			EffectRes.EffectType.HEAL_PER_DEAD_ALLY:
				if team_mgr:
					var dead_count: int = 0
					for h in team_mgr.heroes:
						if not team_mgr.is_alive(h.hero_id):
							dead_count += 1
					if dead_count > 0:
						var heal_amt: int = dead_count * effect.value
						if effect.target == "ALL":
							for hero in team_mgr.heroes:
								_heal_hero_safe(hero.hero_id, heal_amt)
						else:
							_heal_hero_safe(card.owner_id, heal_amt)
			EffectRes.EffectType.ENERGY_TO_DAMAGE:
				# 본인 영웅의 현재 에너지 × value (모두 소비)
				if target_enemy_index >= 0 and deck_mgr:
					var energy: int = deck_mgr.get_energy(card.owner_id)
					if energy > 0:
						_deal_damage_to_enemy(target_enemy_index, energy * effect.value, effect.damage_type)
						deck_mgr.set_energy_h(card.owner_id, 0)
			EffectRes.EffectType.STATUS_DOUBLE:
				var sd_targets: Array = []
				if effect.target == "ALL":
					for i in range(_enemies.size()):
						if _enemy_alive[i]:
							sd_targets.append(i)
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					sd_targets = [target_enemy_index]
				for i in sd_targets:
					for key in ["weak", "vulnerable", "poison_dmg", "charm"]:
						var cur: int = _enemy_status[i].get(key, 0)
						if cur > 0:
							_enemy_status[i][key] = cur * 2
							status_applied.emit("enemy_%d" % i, key, cur * 2)
			EffectRes.EffectType.SACRIFICE_PAYOFF:
				var _banked: int = _hero_status.get(card.owner_id, {}).get("sacrifice_bank", 0)
				if _banked > 0:
					@warning_ignore("integer_division")
					var _payout: int = (_banked / _combat_literal(100)) * effect.value
					if _payout > 0:
						if effect.status_type == "block":
							if effect.target == "ALL" and team_mgr:
								for hero in team_mgr.heroes:
									_hero_block[hero.hero_id] = _hero_block.get(hero.hero_id, 0) + _payout
							else:
								_hero_block[card.owner_id] = _hero_block.get(card.owner_id, 0) + _payout
						else:
							if effect.target == "ALL":
								for i in range(_enemies.size()):
									if _enemy_alive[i]:
										_deal_damage_to_enemy(i, _payout, effect.damage_type)
							elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
								_deal_damage_to_enemy(target_enemy_index, _payout, effect.damage_type)
			EffectRes.EffectType.CHARM_TO_DAMAGE:
				var _ctd_targets: Array = []
				if effect.target == "ALL":
					for i in range(_enemies.size()):
						if _enemy_alive[i]:
							_ctd_targets.append(i)
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					_ctd_targets = [target_enemy_index]
				for i in _ctd_targets:
					var _cstacks: int = _enemy_status[i].get("charm", 0)
					if _cstacks > 0:
						_enemy_status[i]["charm"] = 0
						_deal_damage_to_enemy(i, _cstacks * effect.bonus_value, effect.damage_type)
			EffectRes.EffectType.MULTI_HIT_RANDOM:
				var _mhr_living: Array = []
				for i in range(_enemies.size()):
					if _enemy_alive[i]:
						_mhr_living.append(i)
				for _h in range(effect.hit_count):
					if _mhr_living.is_empty():
						break
					var _rand_e: int = _picks[_h] if _h < _picks.size() and _picks[_h] in _mhr_living else _mhr_living[randi() % _mhr_living.size()]
					_deal_damage_to_enemy(_rand_e, _with_attack_bonus(card, effect.value), effect.damage_type)
					_last_attacker[_rand_e] = card.owner_id
					_mhr_living.clear()
					for i in range(_enemies.size()):
						if _enemy_alive[i]:
							_mhr_living.append(i)
			EffectRes.EffectType.DAMAGE_PER_STATUS_TYPE:
				var _dpst_targets: Array = []
				if effect.target == "ALL":
					for i in range(_enemies.size()):
						if _enemy_alive[i]:
							_dpst_targets.append(i)
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					_dpst_targets.append(target_enemy_index)
				for _di in _dpst_targets:
					var _dst: Dictionary = _enemy_status[_di]
					var _types: int = 0
					if _dst.get("weak", 0) > 0: _types += 1
					if _dst.get("vulnerable", 0) > 0: _types += 1
					if _dst.get("poison_dmg", 0) > 0 and _dst.get("poison_dur", 0) > 0: _types += 1
					if _dst.get("charm", 0) > 0: _types += 1
					if _types > 0:
						_deal_damage_to_enemy(_di, _types * effect.value, effect.damage_type)
						_last_attacker[_di] = card.owner_id
			EffectRes.EffectType.BUFF_SPEED:
				# value = 강도, bonus_value = 지속 턴. target SELF/ALL_ALLIES/ALLY. instance append (누적)
				var _bs_targets: Array = []
				if effect.target == "ALL_ALLIES" and team_mgr:
					for h in team_mgr.get_living_heroes():
						_bs_targets.append(h.hero_id)
				elif effect.target == "ALLY":
					_bs_targets.append(target_hero_id if target_hero_id != "" else card.owner_id)
				else:
					_bs_targets.append(card.owner_id)
				for _bs_hid in _bs_targets:
					var _bs_aid: String = "hero:" + _bs_hid
					var _bs_old_sp: int = _actor_speed(_bs_aid)
					if not _hero_status.has(_bs_hid):
						_hero_status[_bs_hid] = {}
					if not _hero_status[_bs_hid].has("speed_bonus") or typeof(_hero_status[_bs_hid]["speed_bonus"]) != TYPE_ARRAY:
						_hero_status[_bs_hid]["speed_bonus"] = []
					var speed_instance: Dictionary = {"value": effect.value, "dur": effect.bonus_value}
					if effect.rule_params.get("exclude_current_turn_end", false):
						speed_instance["skip_current_end"] = true
					if card.card_type == CardRes.CardType.POWER:
						speed_instance["dur"] = -1
						for ins in _hero_status[_bs_hid]["speed_bonus"]:
							if ins.get("card_name", "") == card.card_name:
								speed_instance["value"] = maxi(speed_instance["value"], ins.get("value", 0))
						_hero_status[_bs_hid]["speed_bonus"] = _hero_status[_bs_hid]["speed_bonus"].filter(func(ins): return ins.get("card_name", "") != card.card_name)
						speed_instance["card_name"] = card.card_name
					_hero_status[_bs_hid]["speed_bonus"].append(speed_instance)
					_adjust_turn_queue_for_speed_change(_bs_aid, _bs_old_sp)
					status_applied.emit(_bs_hid, "speed_bonus", effect.value)
			EffectRes.EffectType.DEBUFF_SPEED:
				var _ds_targets: Array = []
				if effect.target == "ALL":
					for i in range(_enemies.size()):
						if _enemy_alive[i]:
							_ds_targets.append(i)
				elif target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					_ds_targets.append(target_enemy_index)
				for _ds_ei in _ds_targets:
					var _ds_aid: String = "enemy:%d" % _ds_ei
					var _ds_old_sp: int = _actor_speed(_ds_aid)
					if not _enemy_status[_ds_ei].has("speed_penalty") or typeof(_enemy_status[_ds_ei]["speed_penalty"]) != TYPE_ARRAY:
						_enemy_status[_ds_ei]["speed_penalty"] = []
					_enemy_status[_ds_ei]["speed_penalty"].append({"value": effect.value, "dur": effect.bonus_value})
					_adjust_turn_queue_for_speed_change(_ds_aid, _ds_old_sp)
					status_applied.emit("enemy_%d" % _ds_ei, "speed_penalty", effect.value)
			EffectRes.EffectType.MARK_ENEMY:
				# 영웅이 적 마킹 — 모든 영웅의 그 적 공격 치명타 확률 +30%.
				# target SINGLE 만 지원. 같은 영웅이 같은 적 중복 마킹 시 noop.
				if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
					if not _enemy_status[target_enemy_index].has("marked_by"):
						_enemy_status[target_enemy_index]["marked_by"] = []
					var _me_arr: Array = _enemy_status[target_enemy_index]["marked_by"]
					if not _me_arr.has(card.owner_id):
						_me_arr.append(card.owner_id)
						_enemy_status[target_enemy_index]["marked_by"] = _me_arr
						status_applied.emit("enemy_%d" % target_enemy_index, "marked_by", _me_arr.size())
			EffectRes.EffectType.COUNTER_REFLECT:
				# 카운터 (universal starter). 카드 자체는 타겟 미지정 — counter window 활성 적 자동 선택.
				# A) counter window 활성 보스 → 즉시 차지 무효 + stun 1 (워닝 의도 표시 중에도 발동)
				# B) 그 외 → 영웅에 counter_pending 부여 (다음 받는 공격에서 50% 반감 + 100% 반사)
				var _cr_target: int = target_enemy_index
				if _cr_target < 0 or not is_counter_window_active(_cr_target):
					for _ci in range(_enemies.size()):
						if is_counter_window_active(_ci):
							_cr_target = _ci
							break
				var _cr_a_done: bool = false
				if is_counter_window_active(_cr_target):
					mech_break_charge(_cr_target)
					counter_triggered.emit(card.owner_id, _cr_target, true)
					_cr_a_done = true
				if not _cr_a_done:
					# 모드 B — 영웅에 counter_pending 부여
					_apply_status_to_hero(card.owner_id, "counter_pending", 1)
	# power.echo_next_attack: 이 ATTACK 카드 효과 전체를 1회 재시전 (재진입 가드)
	if not _in_echo_replay and card.card_type == CardRes.CardType.ATTACK and (team_mgr == null or team_mgr.is_alive(card.owner_id)):
		var _echo_key: String = "power.echo_next_attack:" + card.owner_id
		if _active_powers.has(_echo_key):
			_active_powers.erase(_echo_key)
			active_powers_changed.emit()
			_in_echo_replay = true
			for effect in card.effects:
				if team_mgr != null and not team_mgr.is_alive(card.owner_id):
					break
				if effect.condition != "" and not _evaluate_condition(effect.condition, card):
					continue
				if effect.rule_id != "":
					_apply_revision_effect(card, effect, target_enemy_index, target_hero_id)
					continue
				match effect.effect_type:
					EffectRes.EffectType.CONDITIONAL_DMG:
						_revision_damage(card, effect, target_enemy_index, _card_effect_base_damage(effect, card.owner_id, target_enemy_index))
					EffectRes.EffectType.DAMAGE:
						var dmg2: float = effect.value
						var _os2: Dictionary = _hero_status.get(card.owner_id, {})
						if preload("res://resources/balance/combat_scale.gd").enabled():
							var echo_ctx := DamageContext.new()
							echo_ctx.base = effect.value
							echo_ctx.flat = _hero_strength(card.owner_id)
							echo_ctx.out_pct = _attack_pct_bonus(card)
							if _os2.get("weak", 0) > 0:
								echo_ctx.out_pct -= 0.25
							dmg2 = _outgoing_damage(echo_ctx)
						else:
							if _os2.get("weak", 0) > 0:
								dmg2 = int(dmg2 * 0.75)
							dmg2 += _hero_strength(card.owner_id)
						var _bph2: int = _active_powers.get("power.bonus_per_hit:" + card.owner_id, {}).get("value", 0)
						for _eh in range(effect.hit_count):
							if effect.target == "ALL":
								for i in range(_enemies.size()):
									if _enemy_alive[i]:
										_deal_damage_to_enemy(i, dmg2, effect.damage_type)
										if _bph2 > 0:
											_deal_damage_to_enemy(i, _bph2, effect.damage_type)
										_last_attacker[i] = card.owner_id
							else:
								if target_enemy_index >= 0 and target_enemy_index < _enemies.size():
									_deal_damage_to_enemy(target_enemy_index, dmg2, effect.damage_type)
									if _bph2 > 0:
										_deal_damage_to_enemy(target_enemy_index, _bph2, effect.damage_type)
									_last_attacker[target_enemy_index] = card.owner_id
			_in_echo_replay = false
	_mech_source_hint = _prev_hint
	_mech_card_ctx = _prev_card
	# 검사의 결의: 첫 공격 카드의 해결이 끝났다. 같은 카드를 이번 차례에 다시 내도 보너스는 없다.
	if int(_turn_effect_uses.get(card.owner_id, {}).get("first_attack_card", 0)) == card.get_instance_id():
		_turn_effect_uses[card.owner_id]["first_attack_card"] = 0
	_turn_effect_uses.get(card.owner_id, {}).get("attack_order", {}).erase(card.get_instance_id())
	_card_play_ping(card.owner_id, ping_power)
	_apply_synergy_bonus(card, target_enemy_index)
	_thorns_attacker = _prev_thorns

## dnd 플래그 존재 여부 확인 후 소진 — ×2는 적용하지 않음.
## _deal_damage_to_enemy 전용: compute_damage ctx.dnd_mult 에서 ×2를 담당하므로
## _consume_double_next_damage(×2 반환) 대신 이 함수로 플래그만 소진한다.
func _consume_dnd_flag() -> bool:
	var consumed: bool = false
	if _current_actor_id.begins_with("hero:"):
		var hid: String = _current_actor_id.substr(5)
		var key: String = _dnd_key(hid)
		if _active_powers.has(key):
			_active_powers.erase(key)
			consumed = true
	if _active_powers.has(DND_KEY):
		_active_powers.erase(DND_KEY)
		consumed = true
	if consumed:
		active_powers_changed.emit()
	return consumed


func _deal_damage_to_enemy(enemy_index: int, incoming_amount: float, damage_type: String = "", is_crit: bool = false, source_owner: String = "") -> void:
	if not _enemy_alive[enemy_index]:
		return
	# ── 받는 측 DamageContext 구성 ──
	var ctx := DamageContext.new()
	ctx.base = incoming_amount
	# T3-WARD: invuln 활성화 시 데미지 무시 — dnd 소진 전에 early-return
	if _enemy_status[enemy_index].get("invuln", 0) > 0:
		enemy_damaged.emit(enemy_index, 0, damage_type, false)
		return
	var _mech_src: String = _mech_source_of(source_owner)
	if _mech_hooks.has(&"enemy_incoming"):
		var _in_ev := {"ctx": ctx, "damage_type": damage_type, "source_hero": _mech_src, "is_crit": is_crit, "card": _mech_card_ctx, "cancel": false}
		Mechanics.fire_owner(self, &"enemy_incoming", enemy_index, _in_ev)
		if _in_ev["cancel"]:
			enemy_damaged.emit(enemy_index, 0, damage_type, false)
			return
	# double_next_damage: 플래그 확인·소진 후 ctx.dnd_mult=2.0 (×2는 ctx가 담당)
	if _consume_dnd_flag():
		ctx.dnd_mult = 2.0
	# vulnerable: 받는 측 +50%
	if _enemy_status[enemy_index].get("vulnerable", 0) > 0:
		ctx.in_pct += 0.5
		_vulnerable_guard(source_owner)
	# Fate Duel: only its caster gains the bonus against the marked enemy.
	# Most card damage calls omit source_owner, so use the active hero turn as the
	# authoritative owner for normal play while retaining explicit-source callers.
	var duel_owner: String = source_owner
	if duel_owner == "" and _current_actor_id.begins_with("hero:"):
		duel_owner = _current_actor_id.substr(5)
	if _enemy_status[enemy_index].get("duel_lock", 0) > 0 and _enemy_status[enemy_index].get("duel_lock_owner", "") == duel_owner:
		ctx.in_pct += 0.5
	# FORM_SWITCH defense — turn_modes 의 index 0 = defense 모드. 받는 damage 50%.
	if _is_enemy_in_defense_mode(enemy_index):
		ctx.mitigation.append(0.5)
	# dynamic_resistance (Kunino Quad-Converge 영감) — current_weakness 와 damage_type 불일치 시 0.2배
	var _cur_weak: String = _enemy_status[enemy_index].get("current_weakness", "")
	if _cur_weak != "" and damage_type != "" and damage_type != _cur_weak:
		ctx.mitigation.append(0.2)
	var amount: int = compute_damage(ctx)
	var absorbed: int = min(_enemy_block[enemy_index], amount)
	_enemy_block[enemy_index] -= absorbed
	amount -= absorbed
	var _hp_lost: int = mini(amount, _enemy_hp[enemy_index])
	_enemy_hp[enemy_index] = max(0, _enemy_hp[enemy_index] - amount)
	enemy_damaged.emit(enemy_index, amount, damage_type, is_crit)
	# T3-MIMIC: 플레이어 턴 동안 가한 데미지 누적 (MIMIC 인텐트가 비율로 반사)
	if amount > 0 and _in_player_turn:
		_player_damage_this_turn += amount
	# T3-COUNTER: counter_ratio 설정된 적은 받은 데미지의 N% counter_pool에 누적
	if amount > 0:
		var counter_ratio: float = _enemy_status[enemy_index].get("counter_ratio", 0.0)
		if counter_ratio > 0.0:
			_enemy_status[enemy_index]["counter_pool"] = _enemy_status[enemy_index].get("counter_pool", 0) + int(amount * counter_ratio)
	# 시그니처 hook: 받음 (휴브리스/라그나로크/damage_taken 누적)
	if amount > 0:
		SignatureSys.on_enemy_damaged(self, enemy_index, amount)
		_mech_after_damage(enemy_index, amount, _hp_lost, damage_type, _mech_src, false)
	_apply_thorns(enemy_index)
	if _enemy_hp[enemy_index] == 0 and _enemy_alive[enemy_index] and not _mech_survives(enemy_index, _mech_src):
		_enemy_alive[enemy_index] = false
		_remove_from_queue(_actor_id_for_enemy(enemy_index))
		_kills_this_card += 1
		_fire_death_trigger(enemy_index)
		# 시그니처 hook: 사망 (불교 인과응보)
		SignatureSys.on_enemy_death(self, enemy_index)
		if _mech_hooks.has(&"enemy_death"):
			Mechanics.fire_all(self, &"enemy_death", {"dead": enemy_index, "source_hero": _mech_src}, enemy_index)
		_cleanup_enemy_status_on_death(enemy_index)
		enemy_died.emit(enemy_index)
		for _pke in _active_powers:
			if _pke.split(":")[0] == "power.on_kill_energy":
				if deck_mgr:
					deck_mgr.add_energy_h(_active_powers[_pke].get("owner_id", ""), _active_powers[_pke].get("value", 1))
		if source_owner != "" and deck_mgr:
			var bounty: Dictionary = _active_powers.get("power.on_kill_energy_once:" + source_owner, {})
			if not bounty.is_empty() and _use_turn_effect(source_owner, "kill_energy"):
				deck_mgr.add_energy_h(source_owner, bounty.get("value", 1))
		# 황제의 무도 (나폴레옹×무사시): 무사시가 처치해 적이 1명만 남으면 나폴레옹 사기 +2 (차례당 1회)
		if duel_owner == "musashi" and _get_living_enemy_count() == 1 and team_mgr.is_alive("napoleon") and _use_turn_effect("musashi", "synergy_emperor_dance"):
			_grant_morale("napoleon", 2)
			synergy_triggered.emit("synergy.napoleon_musashi.name", "musashi")
	_check_phase_transition(enemy_index)
	_check_win_condition()

# leave_alive: 취약 같은 배율이 붙은 뒤에도 영웅 체력을 1 아래로 내리지 않는다 (인과응보용).
func _deal_damage_to_hero(hero_id: String, incoming_amount: float, damage_type: String = "", is_crit: bool = false, from_enemy_index: int = -1, action_block: Dictionary = {}, leave_alive: bool = false) -> void:
	if debug_hero_invincible:
		return
	if team_mgr == null or not team_mgr.is_alive(hero_id):
		return
	var status: Dictionary = _hero_status.get(hero_id, {})
	# ── 받는 측 DamageContext 구성 ──
	var ctx := DamageContext.new()
	ctx.base = incoming_amount
	# vulnerable: 받는 측 +50%
	if status.get("vulnerable", 0) > 0:
		ctx.in_pct += 0.5
	# Fate Duel: the marked enemy's damage is amplified only against its duelist.
	if from_enemy_index >= 0 and from_enemy_index < _enemy_status.size():
		var duel_status: Dictionary = _enemy_status[from_enemy_index]
		if duel_status.get("duel_lock", 0) > 0 and duel_status.get("duel_lock_owner", "") == hero_id:
			ctx.in_pct += 0.5
	if _mech_hooks.has(&"hero_incoming"):
		Mechanics.fire_all(self, &"hero_incoming", {"hero_id": hero_id, "ctx": ctx, "damage_type": damage_type, "from_enemy": from_enemy_index, "is_crit": is_crit})
	# counter_pending: 반감(×0.5)만 mitigation에 추가 — 반사·소진·VFX는 아래에서 그대로 처리
	if status.get("counter_pending", 0) > 0 and from_enemy_index >= 0 and from_enemy_index < _enemies.size():
		ctx.mitigation.append(0.5)
	var amount: int = compute_damage(ctx)
	# counter_pending — 다음 받는 공격 100% 반사 + 1회 소멸 + VFX. (반감은 위 ctx에서 완료)
	if status.get("counter_pending", 0) > 0 and from_enemy_index >= 0 and from_enemy_index < _enemies.size():
		var _reflect_amt: int = int(ctx.base * (1.0 + ctx.in_pct))  # vulnerable 적용 후 반사 (구버전 동작 복원)
		if _enemy_alive[from_enemy_index]:
			var _prev_hint: String = _mech_source_hint
			var _prev_card: Resource = _mech_card_ctx
			_mech_source_hint = hero_id  # 반사 피해는 반사한 영웅의 것
			_mech_card_ctx = null
			_deal_damage_to_enemy(from_enemy_index, _reflect_amt, damage_type)
			_mech_source_hint = _prev_hint
			_mech_card_ctx = _prev_card
		_hero_status[hero_id]["counter_pending"] = 0
		status_applied.emit(hero_id, "counter_pending", 0)
		# 반사 피해가 이미 들어갔으므로 베는 연출도 같은 순간에 시작한다
		if is_inside_tree():
			counter_triggered.emit(hero_id, from_enemy_index, false)
	# 독침 반격 (이순신×클레오파트라): 파티원 피격 시 클레오파트라가 공격한 적에 독 30 반격.
	# 적 공격 impact 이후 — 클레오 → 적 독 VFX, VFX 임팩트 시점에 poison 적용 (battle_scene).
	if from_enemy_index >= 0 and from_enemy_index < _enemies.size() and _enemy_alive[from_enemy_index] and team_mgr.is_alive("yi_sun_sin") and team_mgr.is_alive("cleopatra"):
		synergy_triggered.emit("synergy.yi_cleopatra.name", hero_id)
		if is_inside_tree():
			var _vc_ei: int = from_enemy_index
			get_tree().create_timer(0.2).timeout.connect(func() -> void:
				if _vc_ei < _enemy_alive.size() and _enemy_alive[_vc_ei]:
					synergy_counter_vfx.emit("cleopatra", _vc_ei, "poison", _combat_literal(30)))
		else:
			apply_synergy_status_to_enemy(from_enemy_index, "poison", _combat_literal(30), "cleopatra")  # 테스트 환경 — VFX 없이 즉시
	var block: int = _hero_block.get(hero_id, 0)
	var absorbed: int = min(block, amount)
	_hero_block[hero_id] = block - absorbed
	# Consume the pre-attack pool first. Reactive Block gained below belongs to
	# the next attack and must not be erased when this action finishes.
	if action_block.has(hero_id):
		action_block[hero_id] = maxi(0, int(action_block[hero_id]) - absorbed)
	amount -= absorbed
	if leave_alive:
		amount = clampi(amount, 0, team_mgr.get_current_hp(hero_id) - 1)
	if amount > 0:
		damage_taken_this_battle += amount
		team_mgr.take_damage(hero_id, amount)
		var _gm_hd = _get_gm()
		if _gm_hd and _gm_hd.is_inside_tree():
			_gm_hd.trigger_relics(RelicRes.TriggerType.ON_HERO_DAMAGED,
				{"hero_id": hero_id, "amount": amount})
	if _mech_hooks.has(&"hero_damaged"):
		Mechanics.fire_all(self, &"hero_damaged", {"hero_id": hero_id, "amount": amount, "absorbed": absorbed, "damage_type": damage_type, "from_enemy": from_enemy_index})
	hero_damaged.emit(hero_id, amount, damage_type, is_crit)
	# 포격 리듬: 아군이 적의 공격을 방어로 전부 막으면 그 적에게 반격 (적 행동당 1회).
	if absorbed > 0 and amount == 0 and from_enemy_index >= 0 and from_enemy_index < _enemies.size() and not _full_block_counter_fired:
		for _fbc_key in _active_powers.keys():
			if not _fbc_key.begins_with("power.full_block_counter:") or not _enemy_alive[from_enemy_index]:
				continue
			var _fbc_owner: String = _active_powers[_fbc_key].get("owner_id", "")
			if team_mgr.is_alive(_fbc_owner):
				_full_block_counter_fired = true
				_deal_damage_to_enemy(from_enemy_index, int(_active_powers[_fbc_key].get("value", 0)), "explosive", false, _fbc_owner)
	# 영웅 사망 시 보유 토큰 전멸
	if not team_mgr.is_alive(hero_id) and _hero_status.has(hero_id):
		_hero_status[hero_id]["tokens"] = 0
		status_applied.emit(hero_id, "tokens", 0)
	_check_lose_condition()

func _apply_status_to_enemy(enemy_index: int, status_type: String, stacks: int) -> void:
	if status_type == "poison":
		_enemy_status[enemy_index]["poison_dmg"] = _enemy_status[enemy_index].get("poison_dmg", 0) + stacks
		_enemy_status[enemy_index]["poison_dur"] = 3
		var _poisoner: String = _mech_source_of("")
		if _poisoner != "":
			_mech_ledger_of(enemy_index)["poison_owner"] = _poisoner
	elif status_type == "taunt":
		# 도발 — source 는 _apply_taunt_to_enemy 가 별도로 처리하므로 여기서는 단순 max 만.
		# (직접 호출 시 fallback. 일반 흐름에선 _apply_taunt_to_enemy 사용.)
		var cur: int = _enemy_status[enemy_index].get("taunt", 0)
		_enemy_status[enemy_index]["taunt"] = max(cur, stacks)
	elif status_type == "charm":
		var new_charm: int = _enemy_status[enemy_index].get("charm", 0) + stacks
		# power.charm_threshold_minus: 임계치 하향 (모든 영웅의 합산)
		var _charm_reduce: int = 0
		for _cpk in _active_powers:
			if _cpk.begins_with("power.charm_threshold_minus:"):
				_charm_reduce += _active_powers[_cpk].get("value", 0)
		var threshold: int = max(1, _combat_literal(CHARM_THRESHOLD_BASE) + _enemy_status[enemy_index].get("charm_resistance", 0) - _charm_reduce)
		if new_charm >= threshold:
			_enemy_status[enemy_index]["charm"] = 0
			_enemy_status[enemy_index]["enthrall"] = _enemy_status[enemy_index].get("enthrall", 0) + 1
			status_applied.emit("enemy_%d" % enemy_index, "enthrall", 1)
			_enthralls_this_card += 1
			_trigger_active_powers("on_enthrall", {"enemy_index": enemy_index})
			return
		else:
			_enemy_status[enemy_index]["charm"] = new_charm
	else:
		_enemy_status[enemy_index][status_type] = _enemy_status[enemy_index].get(status_type, 0) + stacks
	status_applied.emit("enemy_%d" % enemy_index, status_type, stacks)

# 파라오의 독력: 남은 에너지를 한 번에 비우고, 이미 걸린 독만
# 에너지당 2배(2 * spent)로 선형 증폭한다. 새 독을 만들거나 권능을 남기지 않는다.
func _spend_all_energy_poison_double(owner_id: String) -> void:
	if deck_mgr == null:
		return
	var spent: int = deck_mgr.get_energy(owner_id)
	if spent <= 0:
		return
	deck_mgr.set_energy_h(owner_id, 0)
	var multiplier: int = spent * 2
	for enemy_index in range(_enemies.size()):
		if not _enemy_alive[enemy_index]:
			continue
		var status: Dictionary = _enemy_status[enemy_index]
		if status.get("poison_dmg", 0) <= 0 or status.get("poison_dur", 0) <= 0:
			continue
		status["poison_dmg"] = int(status["poison_dmg"]) * multiplier
		status_applied.emit("enemy_%d" % enemy_index, "poison", status["poison_dmg"])

# 운명의 결투: 지정 적과 시전 영웅 사이의 피해만 +50%. 적 자신의 차례가
# 끝날 때 하나씩 줄어들어 value=3이면 적의 세 번 행동에 정확히 적용된다.
func _apply_duel_lock(enemy_index: int, owner_id: String, turns: int) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_status.size() or not _enemy_alive[enemy_index] or turns <= 0:
		return
	var status: Dictionary = _enemy_status[enemy_index]
	if status.get("duel_lock_owner", "") == owner_id:
		status["duel_lock"] = max(int(status.get("duel_lock", 0)), turns)
	else:
		status["duel_lock"] = turns
		status["duel_lock_owner"] = owner_id
	status_applied.emit("enemy_%d" % enemy_index, "duel_lock", status["duel_lock"])


# 시너지 VFX 임팩트 시점에 battle_scene 이 호출 — 상태이상 적용 (status_applied → 폰트 동기).
# source_hero: 시너지를 건 영웅 (독 피해의 주인을 적어 두는 데만 쓴다).
func apply_synergy_status_to_enemy(enemy_index: int, status_type: String, stacks: int, source_hero: String = "") -> void:
	if enemy_index >= 0 and enemy_index < _enemy_alive.size() and _enemy_alive[enemy_index]:
		var _prev_hint: String = _mech_source_hint
		if source_hero != "":
			_mech_source_hint = source_hero
		_apply_status_to_enemy(enemy_index, status_type, stacks)
		_mech_source_hint = _prev_hint

# 속도 버프 — speed_bonus 스택 추가 + 턴 큐 갱신 + status_applied(상태 아이콘). 시너지·릴릭 공용.
func apply_speed_bonus(hero_id: String, value: int, dur: int) -> void:
	var _aid: String = "hero:" + hero_id
	var _old: int = _actor_speed(_aid)
	if not _hero_status.has(hero_id):
		_hero_status[hero_id] = {}
	if not _hero_status[hero_id].has("speed_bonus") or typeof(_hero_status[hero_id]["speed_bonus"]) != TYPE_ARRAY:
		_hero_status[hero_id]["speed_bonus"] = []
	_hero_status[hero_id]["speed_bonus"].append({"value": value, "dur": dur})
	_adjust_turn_queue_for_speed_change(_aid, _old)
	status_applied.emit(hero_id, "speed_bonus", value)

# 시너지 아군 효과 — battle_scene 이 VFX 임팩트 시점에 호출 (heal / speed_buff).
func apply_synergy_ally_effect(vfx_kind: String, hero_id: String, value: int, duration: int) -> void:
	if team_mgr == null or not team_mgr.is_alive(hero_id):
		return
	if vfx_kind == "heal":
		_heal_hero_safe(hero_id, value)
	elif vfx_kind == "speed_buff":
		apply_speed_bonus(hero_id, value, duration)
	elif vfx_kind == "morale":
		if not _hero_status.has(hero_id):
			_hero_status[hero_id] = {}
		var _m: int = _hero_status[hero_id].get("morale", 0) + value
		_hero_status[hero_id]["morale"] = _m
		morale_changed.emit(hero_id, _m)

# 영웅이 적에게 도발 부여 — source 비교로 누적/덮어쓰기 결정.
# - 같은 source (이미 그 영웅이 도발 중) → 지속 시간 합산 (스택 누적)
# - 다른 source → 기존 덮어쓰기 (max 가 아니라 value 로 강제 갱신) + source 교체
# - 신규 → value 설정 + source 등록
func _apply_taunt_to_enemy(enemy_index: int, value: int, source_hero_id: String) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return
	var cur_src: String = _enemy_status[enemy_index].get("taunt_source", "")
	var cur_val: int = _enemy_status[enemy_index].get("taunt", 0)
	if cur_src == source_hero_id and cur_val > 0:
		# 같은 시전자 — 누적
		_enemy_status[enemy_index]["taunt"] = cur_val + value
	else:
		# 다른 시전자 또는 신규 — 덮어쓰기 + source 교체
		_enemy_status[enemy_index]["taunt"] = value
		_enemy_status[enemy_index]["taunt_source"] = source_hero_id
	status_applied.emit("enemy_%d" % enemy_index, "taunt", _enemy_status[enemy_index]["taunt"])

# 적이 영웅에게 도발 부여 — 대칭 로직.
func _apply_taunt_to_hero(hero_id: String, value: int, source_enemy_index: int) -> void:
	if not _hero_status.has(hero_id):
		_hero_status[hero_id] = {}
	var cur_src: int = _hero_status[hero_id].get("taunt_source", -1)
	var cur_val: int = _hero_status[hero_id].get("taunt", 0)
	if cur_src == source_enemy_index and cur_val > 0:
		_hero_status[hero_id]["taunt"] = cur_val + value
	else:
		_hero_status[hero_id]["taunt"] = value
		_hero_status[hero_id]["taunt_source"] = source_enemy_index
	status_applied.emit(hero_id, "taunt", _hero_status[hero_id]["taunt"])

# Legacy 호환 (테스트가 직접 호출). 신규 코드는 _apply_taunt_to_enemy 사용 권장.
func _set_enemy_taunt_source(enemy_index: int, hero_id: String) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return
	_enemy_status[enemy_index]["taunt_source"] = hero_id

# FORM_SWITCH helper: 현재 mode 가 turn_modes 의 첫 항목 (index 0) 이면 "defense" 로 간주.
# defense 모드 보스: 받는 damage 50%. offense 모드: 주는 damage 1.5x (apply_offense_bonus).
func _is_enemy_in_defense_mode(enemy_index: int) -> bool:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return false
	var src: Resource = _enemies[enemy_index]
	var modes: Array = src.get("turn_modes") if src.get("turn_modes") != null else []
	if modes.is_empty():
		return false
	var cur_idx: int = _enemy_status[enemy_index].get("current_mode_index", 0)
	return cur_idx == 0  # turn_modes[0] = defense (관습)

# FORM_SWITCH offense 모드: 주는 damage 1.5x.
func _is_enemy_in_offense_mode(enemy_index: int) -> bool:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return false
	var src: Resource = _enemies[enemy_index]
	var modes: Array = src.get("turn_modes") if src.get("turn_modes") != null else []
	if modes.is_empty():
		return false
	var cur_idx: int = _enemy_status[enemy_index].get("current_mode_index", 0)
	return cur_idx > 0  # index >= 1 = offense

# CHANGE_AFFINITY override: 보스의 current_affinity 가 있으면 그것으로 damage_type 대체.
func _resolve_enemy_damage_type(enemy_index: int, intent_damage_type: String) -> String:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return intent_damage_type
	var override: String = _enemy_status[enemy_index].get("current_affinity", "")
	return override if override != "" else intent_damage_type

# heal 시 heal_block status 가 있으면 차단 (Dualliste Inverted 영감).
# 반환: 실제 회복 적용 여부 (true) / 차단 (false).
func _heal_hero_safe(hero_id: String, amount: int) -> bool:
	if _hero_status.get(hero_id, {}).get("heal_block", 0) > 0:
		return false
	if team_mgr == null:
		return false
	var before_hp: int = team_mgr.get_current_hp(hero_id)
	team_mgr.heal(hero_id, amount)
	var healed: int = team_mgr.get_current_hp(hero_id) - before_hp
	_team_healed_turn += healed
	_team_healed_battle += healed
	# 수호 천사: 넘친 회복량만큼 그 아군에게 방어 (영웅 차례당 권능 값까지).
	if amount > healed and team_mgr.is_alive(hero_id):
		for _ohb_key in _active_powers.keys():
			if not _ohb_key.begins_with("power.overheal_block:") or not team_mgr.is_alive(_active_powers[_ohb_key].get("owner_id", "")):
				continue
			var _ohb_grant: int = mini(amount - healed, int(_active_powers[_ohb_key].get("value", 0)) - _overheal_block_turn)
			if _ohb_grant > 0:
				_overheal_block_turn += _ohb_grant
				_gain_block(hero_id, _ohb_grant)
				hero_block_vfx.emit(hero_id)
	# 성전 (잔다르크×나폴레옹): 잔다르크 차례에 실제로 회복시키면 나폴레옹 사기 +1 (차례당 1회)
	if healed > 0 and get_current_hero_id() == "joan_of_arc" and team_mgr.is_alive("napoleon") and _use_turn_effect("joan_of_arc", "synergy_holy_war"):
		_grant_morale("napoleon", 1)
		synergy_triggered.emit("synergy.joan_napoleon.name", "joan_of_arc")
	# 성녀의 방패 (성녀×통제사): 힐 적용 시 대상 방어구 +30
	if amount > 0 and team_mgr.is_alive("joan_of_arc") and team_mgr.is_alive("yi_sun_sin"):
		_hero_block[hero_id] = _hero_block.get(hero_id, 0) + _combat_literal(30)
		hero_block_vfx.emit(hero_id)
		synergy_triggered.emit("synergy.joan_yi.name", hero_id)
	return true

func _apply_status_to_hero(hero_id: String, status_type: String, stacks: int) -> void:
	if not _hero_status.has(hero_id):
		_hero_status[hero_id] = {}
	if status_type == "poison":
		_hero_status[hero_id]["poison_dmg"] = _hero_status[hero_id].get("poison_dmg", 0) + stacks
		_hero_status[hero_id]["poison_dur"] = 3
	elif status_type == "counter_pending":
		# 카운터 준비 — 중첩 X (binary). 항상 1 로 set.
		_hero_status[hero_id][status_type] = 1
	else:
		_hero_status[hero_id][status_type] = _hero_status[hero_id].get(status_type, 0) + stacks
	status_applied.emit(hero_id, status_type, stacks)

func _tick_hero_poison(hero_id: String) -> void:
	if debug_hero_invincible:
		return
	var status: Dictionary = _hero_status.get(hero_id, {})
	var dmg: int = status.get("poison_dmg", 0)
	var dur: int = status.get("poison_dur", 0)
	if dmg <= 0 or dur <= 0:
		return
	var tick_amt: int = dmg
	team_mgr.take_damage(hero_id, tick_amt)
	# 데미지 popup 표시용 — battle_scene._on_hero_damaged 가 popup·VFX 처리 (_tick_enemy_poison 대칭)
	hero_damaged.emit(hero_id, tick_amt, "poison", false)
	poison_tick_applied.emit(hero_id, tick_amt)
	dur -= 1
	if dur <= 0:
		_hero_status[hero_id]["poison_dmg"] = 0
		_hero_status[hero_id]["poison_dur"] = 0
	else:
		_hero_status[hero_id]["poison_dur"] = dur
	_check_lose_condition()

func _tick_enemy_poison(enemy_index: int) -> void:
	var dmg: int = _enemy_status[enemy_index].get("poison_dmg", 0)
	var dur: int = _enemy_status[enemy_index].get("poison_dur", 0)
	if dmg <= 0 or dur <= 0:
		return
	var tick_dmg: int = _consume_double_next_damage(dmg)
	var _hp_lost: int = mini(tick_dmg, _enemy_hp[enemy_index])
	_enemy_hp[enemy_index] = max(0, _enemy_hp[enemy_index] - tick_dmg)
	enemy_damaged.emit(enemy_index, tick_dmg, "poison", false)
	poison_tick_applied.emit("enemy_%d" % enemy_index, tick_dmg)
	SignatureSys.on_enemy_damaged(self, enemy_index, tick_dmg)
	var _poisoner: String = _mech_ledger_of(enemy_index).get("poison_owner", "")
	_mech_after_damage(enemy_index, tick_dmg, _hp_lost, "poison", _poisoner, true)
	dur -= 1
	if dur <= 0:
		_enemy_status[enemy_index]["poison_dmg"] = 0
		_enemy_status[enemy_index]["poison_dur"] = 0
	else:
		_enemy_status[enemy_index]["poison_dur"] = dur
	if _enemy_hp[enemy_index] == 0 and _enemy_alive[enemy_index] and not _mech_survives(enemy_index, _poisoner):
		_enemy_alive[enemy_index] = false
		_remove_from_queue(_actor_id_for_enemy(enemy_index))
		_fire_death_trigger(enemy_index)
		SignatureSys.on_enemy_death(self, enemy_index)
		if _mech_hooks.has(&"enemy_death"):
			Mechanics.fire_all(self, &"enemy_death", {"dead": enemy_index, "source_hero": _poisoner}, enemy_index)
		_cleanup_enemy_status_on_death(enemy_index)
		enemy_died.emit(enemy_index)
		_check_win_condition()

# Legacy 호환 — 테스트가 직접 호출. 모든 생존 적을 순차 진행.
func _execute_enemy_turn() -> void:
	if not is_battle_active:
		return
	enemy_turn_started.emit()
	var first: bool = true
	for i in range(_enemies.size()):
		if not _enemy_alive[i]:
			continue
		if not first and turn_interval > 0.0:
			await get_tree().create_timer(turn_interval * _turn_interval_mul()).timeout
		first = false
		await _run_one_enemy_turn(i, true)  # legacy 모드: 큐 카운터 진행 스킵
	_check_win_condition()
	_check_lose_condition()

# 단일 적 차례 처리 — 본인 차례 시작 (status -1, 시그니처 hook, charm, intent 실행).
# legacy=true 면 _advance_turn_counter 스킵 (테스트 호환용).
func _run_one_enemy_turn(i: int, legacy: bool = false) -> void:
	if not is_battle_active:
		return
	if i < 0 or i >= _enemies.size() or not _enemy_alive[i]:
		return
	if not legacy:
		_current_actor_id = _actor_id_for_enemy(i)
		_in_player_turn = false  # MIMIC 트래커 게이트 종료
		enemy_turn_started.emit()
		turn_started.emit(_current_actor_id)
		# 적 차례 시작 인터벌 — 사용자가 적 차례 인식 시간 (영웅 차례보다 짧게 느껴지지 않게 2배)
		if turn_interval > 0.0:
			await get_tree().create_timer(turn_interval * 2.0 * _turn_interval_mul()).timeout
		if not is_battle_active:
			return
	# time_limit (Okumura 영감) — turn_count 초과 시 광폭화 strength +5/turn 누적
	var _tlsrc: Resource = _enemies[i]
	var _tlturns: int = int(_tlsrc.get("time_limit_turns")) if _tlsrc.get("time_limit_turns") != null else 0
	if _tlturns > 0 and turn_count >= _tlturns:
		gain_authored_enemy_strength(i, 5, "time_limit")
	# dynamic_resistance (Kunino Quad-Converge 영감) — 매 enemy turn 시작 시 풀에서 1개 픽
	var _drpool: Array = _tlsrc.get("dynamic_resistance_pool") if _tlsrc.get("dynamic_resistance_pool") != null else []
	if not _drpool.is_empty():
		_enemy_status[i]["current_weakness"] = _drpool[randi() % _drpool.size()]
		status_applied.emit("enemy_%d" % i, "current_weakness", 1)
	# 시그니처 hook: 턴 시작 (휴브리스 pending 처리, 도교 음양, 일본 결계)
	# emit 된 passive_buff_applied 횟수만큼 VFX impact 대기 — 후속 intent VFX 와 순차 처리
	var _sig_buffs: int = SignatureSys.on_enemy_turn_start(self, i)
	for _b in range(_sig_buffs):
		await _await_vfx_impact(_VFX_WARRIOR_BUFF.IMPACT_DELAY + 0.5)
		if not is_battle_active:
			return
	if _mech_hooks.has(&"enemy_turn_start") and _enemy_alive[i]:
		Mechanics.fire_owner(self, &"enemy_turn_start", i, {})
		if not is_battle_active or not _enemy_alive[i]:  # 장치가 전투를 끝냈거나 이 적을 내보냈다 (도망·자폭)
			if not legacy:
				_advance_turn_counter(_current_actor_id)
				turn_ended.emit(_current_actor_id)
				_current_actor_id = ""
			return
	# weak/vulnerable: 자기 턴 시작 시 -1 (즉시 본인 행동에 영향 없음 — 표준 디버프 decay)
	# taunt: 부여 시점부터 N turn 유지가 자연스러우므로 turn 종료 시점에 decay (아래 turn_ended 직전)
	for stype: String in ["vulnerable"]:
		if _enemy_status[i].get(stype, 0) > 0:
			_enemy_status[i][stype] -= 1
	# speed_bonus / speed_penalty — Array of {value, dur}. 각 instance dur -1, dur<=0 제거
	for key in ["speed_bonus", "speed_penalty"]:
		var arr_e: Array = _enemy_status[i].get(key, [])
		if arr_e.is_empty():
			continue
		var kept_e: Array = []
		for ins in arr_e:
			var new_dur_e: int = int(ins.get("dur", 0)) - 1
			if new_dur_e > 0:
				kept_e.append({"value": int(ins.get("value", 0)), "dur": new_dur_e})
		_enemy_status[i][key] = kept_e
	# 본인 poison tick (영웅이 가한 독 — 본인 차례 시작 시 발동)
	var p_dmg: int = _enemy_status[i].get("poison_dmg", 0)
	var p_dur: int = _enemy_status[i].get("poison_dur", 0)
	if p_dmg > 0 and p_dur > 0:
		_tick_enemy_poison(i)
		# 독 적용 후 인터벌 — 공격과 분리해서 인식 시간 (2x — 독 데미지 popup 시각 확인 시간)
		if not legacy and turn_interval > 0.0:
			await get_tree().create_timer(turn_interval * 2.0 * _turn_interval_mul()).timeout
		if not _enemy_alive[i]:
			if not legacy:
				_advance_turn_counter(_current_actor_id)
				turn_ended.emit(_current_actor_id)
				_current_actor_id = ""
			return
	# T3-WARD: invuln 카운트 매 턴 감소 (만료 시 0)
	if _enemy_status[i].get("invuln", 0) > 0:
		_enemy_status[i]["invuln"] -= 1
	var charm: int = _enemy_status[i].get("charm", 0)
	var _charm_reduce_turn: int = 0
	for _cpk2 in _active_powers:
		if _cpk2.begins_with("power.charm_threshold_minus:"):
			_charm_reduce_turn += _active_powers[_cpk2].get("value", 0)
	var charm_threshold: int = max(1, _combat_literal(CHARM_THRESHOLD_BASE) + _enemy_status[i].get("charm_resistance", 0) - _charm_reduce_turn)
	if charm >= charm_threshold:
		_enemy_status[i]["charm"] = 0
		_enemy_status[i]["enthrall"] = _enemy_status[i].get("enthrall", 0) + 1
		status_applied.emit("enemy_%d" % i, "enthrall", 1)
		_trigger_active_powers("on_enthrall", {"enemy_index": i})
	var enthrall: int = _enemy_status[i].get("enthrall", 0)
	var _acted: bool = false  # 자기 행동을 했는가 (기절·반함으로 넘긴 차례는 아니다)
	if enthrall > 0:
		_enemy_status[i]["enthrall"] = enthrall - 1
		_emit_status_drop("enemy_%d" % i, "enthrall", _enemy_status[i]["enthrall"])
		var other_targets: Array = []
		for j in range(_enemies.size()):
			if j != i and _enemy_alive[j]:
				other_targets.append(j)
		if not other_targets.is_empty():
			var target_j: int = other_targets[randi() % other_targets.size()]
			var charm_pattern: Array = _get_active_pattern(i)
			if not charm_pattern.is_empty():
				var charm_intent: Resource = charm_pattern[_enemy_intent_index[i]]
				if charm_intent.action_type == IntentRes.ActionType.ATTACK:
					var _prev_hint: String = _mech_source_hint
					_mech_source_hint = MECH_NO_SOURCE  # 매혹된 적의 공격은 어느 영웅의 피해도 아니다
					_deal_damage_to_enemy(target_j, charm_intent.value)
					_mech_source_hint = _prev_hint
		var charm_pat: Array = _get_active_pattern(i)
		if not charm_pat.is_empty():
			_enemy_intent_index[i] = (_enemy_intent_index[i] + 1) % charm_pat.size()
	elif i < _enemy_status.size() and _enemy_status[i].get("stun", 0) > 0:
		# 스턴 — 이번 turn skip + stun -1. intent advance 도 차단.
		_enemy_status[i]["stun"] = max(0, _enemy_status[i]["stun"] - 1)
		var _new_stun: int = _enemy_status[i]["stun"]
		_emit_status_drop("enemy_%d" % i, "stun", _new_stun)
		# STUN popup 페이드 시간만큼 대기 (남은 스턴이 있을 때만 popup 표시됨)
		if _new_stun > 0:
			await get_tree().create_timer(0.9).timeout
	else:
		var pattern: Array = _get_active_pattern(i)
		if not pattern.is_empty():
			var intent: Resource = pattern[_enemy_intent_index[i]]
			_acted = true
			_vfx_caster = i  # 이 적이 공격자 — lightning 등 빔 VFX 시전자 좌표용
			await _execute_intent(i, intent)
			_vfx_caster = null
			# CHARGE_UP 진행 중이면 같은 intent 유지 (advance 차단)
			if i < _enemy_status.size() and _enemy_status[i].get("_charge_block_advance", false):
				_enemy_status[i].erase("_charge_block_advance")
			else:
				_enemy_intent_index[i] = (_enemy_intent_index[i] + 1) % pattern.size()
			# double_action (Renoir/Izanami Enrage 영감) — 적이 같은 turn 안 한 번 더 행동.
			# 매 사용 시 1 decrement. 적 사망 시 skip.
			if i < _enemy_status.size() and _enemy_alive[i] and _enemy_status[i].get("double_action", 0) > 0:
				_enemy_status[i]["double_action"] -= 1
				var pattern2: Array = _get_active_pattern(i)
				if not pattern2.is_empty():
					var intent2: Resource = pattern2[_enemy_intent_index[i]]
					_vfx_caster = i
					await _execute_intent(i, intent2)
					_vfx_caster = null
					if i < _enemy_status.size() and _enemy_status[i].get("_charge_block_advance", false):
						_enemy_status[i].erase("_charge_block_advance")
					else:
						_enemy_intent_index[i] = (_enemy_intent_index[i] + 1) % pattern2.size()
	# 적 turn 종료 시 도발 decay — 부여 시점부터 N turn 유지 보장 (시작 decay 대신).
	if i < _enemy_status.size():
		if _mech_hooks.has(&"enemy_turn_end") and is_battle_active and _enemy_alive[i]:
			Mechanics.fire_owner(self, &"enemy_turn_end", i, {"acted": _acted})
		_mech_ledger_of(i)["round"] = {}
		if _enemy_status[i].get("weak", 0) > 0:
			_enemy_status[i]["weak"] -= 1
		var t_cur: int = _enemy_status[i].get("taunt", 0)
		if t_cur > 0:
			_enemy_status[i]["taunt"] = t_cur - 1
			if _enemy_status[i]["taunt"] == 0 and _enemy_status[i].has("taunt_source"):
				_enemy_status[i].erase("taunt_source")
				status_applied.emit("enemy_%d" % i, "taunt", 0)
		var duel_turns: int = _enemy_status[i].get("duel_lock", 0)
		if duel_turns > 0:
			_enemy_status[i]["duel_lock"] = duel_turns - 1
			if _enemy_status[i]["duel_lock"] <= 0:
				_enemy_status[i].erase("duel_lock_owner")
			status_applied.emit("enemy_%d" % i, "duel_lock", _enemy_status[i]["duel_lock"])
	if not legacy:
		if is_battle_active:
			_advance_turn_counter(_current_actor_id)
		turn_ended.emit(_current_actor_id)
		_current_actor_id = ""

func _execute_intent(enemy_index: int, intent: Resource, dying: bool = false) -> void:
	# One action includes every CHARGE_UP payoff hit, but not double_action's
	# separate next intent. Local state also keeps overlapping death triggers
	# from clearing another action's targets.
	var action_block: Dictionary = {}
	_begin_enemy_action()
	await _execute_intent_effects(enemy_index, intent, action_block, dying)
	_expire_action_block(action_block)

# 동료에게 거는 행동의 대상
func _pick_enemy_ally(enemy_index: int, intent: Resource) -> int:
	if intent.target == IntentRes.TargetType.LOWEST_HP:
		return InteractionSys.pick_lowest_hp_ally(self, enemy_index)
	return InteractionSys.pick_random_ally(self, enemy_index)

# 적 행동 하나가 시작될 때 행동당 1회짜리 효과를 되돌린다 (시뮬레이션용 전투 관리자도 이 함수를 쓴다).
func _begin_enemy_action() -> void:
	_full_block_counter_fired = false

# 적 행동이 끝난 뒤, 공격 전에 쌓아 둔 방어 가운데 남은 것을 없애고 없앤 양을 돌려준다.
func _expire_action_block(action_block: Dictionary) -> int:
	var expired := 0
	for hero_id: String in action_block:
		# 거북의 권능: 공격 뒤 남은 방어 가운데 권능 값(%)만큼은 사라지지 않는다.
		var leftover: int = int(action_block[hero_id])
		var keep_pct: int = int(_active_powers.get("power.block_retain:" + hero_id, {}).get("value", 0))
		expired += _spend_block(hero_id, leftover - int(leftover * keep_pct / 100.0))
	return expired

# dying: 죽으면서 쓰는 마지막 행동. 이미 죽었어도 취소하지 않는다.
func _execute_intent_effects(enemy_index: int, intent: Resource, action_block: Dictionary, dying: bool = false) -> void:
	if _mech_is_gone(enemy_index):
		return  # 장치가 이미 내보낸 적 — 남은 충전 행동을 이어 가지 않는다
	if _mech_hooks.has(&"before_intent"):
		var _bi_ev := {"intent": intent}
		if Mechanics.fire_owner(self, &"before_intent", enemy_index, _bi_ev) or _mech_is_gone(enemy_index):
			return
		intent = _bi_ev["intent"]  # 장치가 다른 행동으로 바꿔 넣을 수 있다
	# 단일 타겟 인텐트는 시그널 emit 전에 영웅 타겟 미리 결정 — battle_scene 이 정확한 영웅 위치에 VFX 표시
	var pre_target_id: String = ""
	if intent.target != IntentRes.TargetType.ALL:
		# 영웅 공격성 인텐트 모두 action_type 전달 → _pick_hero_target 의 도발 우회 작동
		match intent.action_type:
			IntentRes.ActionType.ATTACK:
				pre_target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.ATTACK)
			IntentRes.ActionType.DEBUFF:
				pre_target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.DEBUFF)
			IntentRes.ActionType.MARK_TARGET:
				pre_target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.MARK_TARGET)
			IntentRes.ActionType.MIMIC:
				pre_target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.ATTACK)
			IntentRes.ActionType.DISPEL:
				pre_target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.DEBUFF)
			IntentRes.ActionType.SPECIAL:
				if special_look(intent.status_type) == "mark" and team_mgr:  # 장치와 같은 기준으로 고른다 (mechanics/doom.gd)
					pre_target_id = _pick_highest_hp(team_mgr.get_living_heroes().map(func(h: Resource) -> String: return h.hero_id).filter(func(id: String) -> bool: return _hero_status.get(id, {}).get("exiled", 0) <= 0))
	# 동료에게 거는 행동도 누구에게 걸지 미리 고른다 ("enemy_번호")
	var pre_ally := -1
	if intent.action_type in [IntentRes.ActionType.HEAL_ALLY, IntentRes.ActionType.BUFF_ALLY]:
		pre_ally = _pick_enemy_ally(enemy_index, intent)
		pre_target_id = "enemy_%d" % pre_ally if pre_ally >= 0 else ""
	# VFX 차지 시작 — battle_scene 이 받아 caster→target VFX 재생
	motion_wait = 0.0
	intent_vfx_charge_start.emit(enemy_index, intent, pre_target_id)
	var _wait := motion_wait
	var _delay := _intent_vfx_impact_delay(intent)
	if _delay > 0.0 or _wait > 0.0:
		# popup·SFX 동기화: fx.screen_effect 시점까지 대기 (fallback timer = _delay + 0.5s)
		if _delay > 0.0:
			await _await_vfx_impact(_delay + _wait + 0.5, _wait - 0.05)
		else:
			await get_tree().create_timer(_wait).timeout
		# 차지 중 전투 종료 / 적 사망 시 데미지 적용 스킵
		if not is_battle_active:
			return
		if not dying and enemy_index >= 0 and enemy_index < _enemy_alive.size() and not _enemy_alive[enemy_index]:
			return
	match intent.action_type:
		IntentRes.ActionType.ATTACK:
			# ── 공격자 측 DamageContext 구성 ──
			var _atk_ctx := DamageContext.new()
			_atk_ctx.base = intent.value
			# strength: 곱연산 → flat 합연산 (영웅 strength 와 동작 통일)
			_atk_ctx.flat = _enemy_status[enemy_index].get("strength", 0)
			# T3-COUNTER: 누적된 counter_pool 가산 후 소진
			var counter_pool: int = _enemy_status[enemy_index].get("counter_pool", 0)
			if counter_pool > 0:
				_atk_ctx.flat += counter_pool
				_enemy_status[enemy_index]["counter_pool"] = 0
				_enemy_status[enemy_index]["counter_ratio"] = 0.0
			# weak: −25%, FORM_SWITCH offense: +50% (out_pct 합산)
			if _enemy_status[enemy_index].get("weak", 0) > 0:
				_atk_ctx.out_pct -= 0.25
			# FORM_SWITCH offense — turn_modes index >= 1 = offense, 주는 damage 1.5x
			if _is_enemy_in_offense_mode(enemy_index):
				_atk_ctx.out_pct += 0.5
			if _mech_hooks.has(&"enemy_outgoing"):
				Mechanics.fire_owner(self, &"enemy_outgoing", enemy_index, {"ctx": _atk_ctx, "intent": intent, "preview": false})
			# CHANGE_AFFINITY override — intent.damage_type 대신 current_affinity 사용
			var resolved_dmg_type: String = _resolve_enemy_damage_type(enemy_index, intent.damage_type)
			intent_look = intent.look
			if intent.target == IntentRes.TargetType.ALL:
				if team_mgr:
					for hero in team_mgr.get_living_heroes():
						# 치명타: 영웅 status.marked_by 비어있지 않으면 +30%
						var _all_hm: bool = not _hero_status.get(hero.hero_id, {}).get("marked_by", []).is_empty() and not Mechanics.has_flag(self, "no_mark_crit")
						var _all_crit_e: Dictionary = _roll_crit_enemy(_all_hm)
						_atk_ctx.crit_mult = _all_crit_e["crit_mult"]
						var _all_outgoing: float = _outgoing_damage(_atk_ctx)
						if not action_block.has(hero.hero_id):
							action_block[hero.hero_id] = _hero_block.get(hero.hero_id, 0)
						_deal_damage_to_hero(hero.hero_id, _all_outgoing, resolved_dmg_type, _all_crit_e["is_crit"], enemy_index, action_block)
				_trigger_active_powers("enemy_attack", {"enemy_index": enemy_index, "target_hero_id": ""})
			else:
				# 미리 결정된 타겟 사용 (사망 시 fallback 으로 재결정)
				var target_id: String = pre_target_id
				if target_id == "" or (team_mgr and not team_mgr.is_alive(target_id)):
					target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.ATTACK)
				if target_id != "":
					# 치명타: 영웅 status.marked_by 비어있지 않으면 +30% (마킹한 적 한정 X — 모든 적)
					var has_mark: bool = not _hero_status.get(target_id, {}).get("marked_by", []).is_empty() and not Mechanics.has_flag(self, "no_mark_crit")
					var crit_result_e: Dictionary = _roll_crit_enemy(has_mark)
					_atk_ctx.crit_mult = crit_result_e["crit_mult"]
					var outgoing: float = _outgoing_damage(_atk_ctx)
					if not action_block.has(target_id):
						action_block[target_id] = _hero_block.get(target_id, 0)
					_deal_damage_to_hero(target_id, outgoing, resolved_dmg_type, crit_result_e["is_crit"], enemy_index, action_block)
					# 시그니처 hook: 적의 단일 타겟 공격 (이집트 저주 누적)
					SignatureSys.on_enemy_attack(self, enemy_index, target_id)
				_trigger_active_powers("enemy_attack", {"enemy_index": enemy_index, "target_hero_id": target_id})
			intent_look = ""
		IntentRes.ActionType.BUFF:
			if intent.status_type == "block" or intent.status_type == "":
				_enemy_block[enemy_index] += intent.value
			elif intent.status_type in ["speed_bonus", "speed_penalty"]:
				# 일정 효과 — value=강도, duration=지속 턴. instance append (누적)
				var _bs_aid: String = "enemy:%d" % enemy_index
				var _bs_old_sp: int = _actor_speed(_bs_aid)
				if not _enemy_status[enemy_index].has(intent.status_type) or typeof(_enemy_status[enemy_index][intent.status_type]) != TYPE_ARRAY:
					_enemy_status[enemy_index][intent.status_type] = []
				_enemy_status[enemy_index][intent.status_type].append({"value": intent.value, "dur": max(1, intent.duration)})
				_adjust_turn_queue_for_speed_change(_bs_aid, _bs_old_sp)
				status_applied.emit(_bs_aid, intent.status_type, intent.value)
			else:
				_apply_status_to_enemy(enemy_index, intent.status_type, intent.value)
		IntentRes.ActionType.DEBUFF:
			var stype: String = intent.status_type
			var _is_speed: bool = stype in ["speed_bonus", "speed_penalty"]
			if intent.target == IntentRes.TargetType.ALL:
				if team_mgr:
					for hero in team_mgr.get_living_heroes():
						if _is_speed:
							var _ds_aid: String = "hero:" + hero.hero_id
							var _ds_old_sp: int = _actor_speed(_ds_aid)
							if not _hero_status.has(hero.hero_id):
								_hero_status[hero.hero_id] = {}
							if not _hero_status[hero.hero_id].has(stype) or typeof(_hero_status[hero.hero_id][stype]) != TYPE_ARRAY:
								_hero_status[hero.hero_id][stype] = []
							_hero_status[hero.hero_id][stype].append({"value": intent.value, "dur": max(1, intent.duration)})
							_adjust_turn_queue_for_speed_change(_ds_aid, _ds_old_sp)
							status_applied.emit(hero.hero_id, stype, intent.value)
						else:
							_apply_status_to_hero(hero.hero_id, stype, intent.value)
			else:
				var target_id: String = pre_target_id
				if target_id == "" or (team_mgr and not team_mgr.is_alive(target_id)):
					target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.DEBUFF)
				if target_id != "":
					if _is_speed:
						var _ds_aid2: String = "hero:" + target_id
						var _ds_old_sp2: int = _actor_speed(_ds_aid2)
						if not _hero_status.has(target_id):
							_hero_status[target_id] = {}
						if not _hero_status[target_id].has(stype) or typeof(_hero_status[target_id][stype]) != TYPE_ARRAY:
							_hero_status[target_id][stype] = []
						_hero_status[target_id][stype].append({"value": intent.value, "dur": max(1, intent.duration)})
						_adjust_turn_queue_for_speed_change(_ds_aid2, _ds_old_sp2)
						status_applied.emit(target_id, stype, intent.value)
					elif stype == "taunt":
						# 적 부여 도발 — 같은 적 추가 부여 시 누적, 다른 적이면 덮어쓰기.
						_apply_taunt_to_hero(target_id, intent.value, enemy_index)
					else:
						_apply_status_to_hero(target_id, stype, intent.value)
		IntentRes.ActionType.SPECIAL:
			_execute_special(enemy_index, intent)
		IntentRes.ActionType.PREPARE:
			pass  # 준비 턴 — 아무 효과 없음
		IntentRes.ActionType.CHARGE_UP:
			# N턴 숨고르기. 첫 진입 시 charge_remaining 초기화. 매 적 턴 -1.
			# 0 도달 시 payoff_intents 순차 실행 + advance 정상. 그 외엔 advance 차단.
			if enemy_index < _enemy_status.size():
				var c_st: Dictionary = _enemy_status[enemy_index]
				if not c_st.has("charge_remaining"):
					c_st["charge_remaining"] = max(1, intent.charge_turns)
				c_st["charge_remaining"] = int(c_st["charge_remaining"]) - 1
				if c_st["charge_remaining"] > 0:
					c_st["_charge_block_advance"] = true  # caller 가 advance skip + flag erase
				else:
					c_st.erase("charge_remaining")
					for payoff in intent.payoff_intents:
						if payoff != null:
							await _execute_intent_effects(enemy_index, payoff, action_block)
		IntentRes.ActionType.HEAL_ALLY:
			# 동료 1명 HP 회복 (target=LOWEST_HP 우선, 그 외 무작위). 고른 동료가 그 사이에 쓰러졌으면 다시 고른다
			var target_idx: int = pre_ally if is_enemy_alive(pre_ally) else _pick_enemy_ally(enemy_index, intent)
			if target_idx >= 0:
				InteractionSys.heal_ally(self, enemy_index, target_idx, intent.value)
		IntentRes.ActionType.BUFF_ALLY:
			# 동료 1명에게 status 부여 (strength/block/weak 무관 status_type 따름)
			var target_idx: int = pre_ally if is_enemy_alive(pre_ally) else _pick_enemy_ally(enemy_index, intent)
			if target_idx >= 0:
				InteractionSys.buff_ally(self, enemy_index, target_idx, intent.status_type, intent.value)
		IntentRes.ActionType.COUNTER_PREPARE:
			# T3-COUNTER: 다음 ATTACK까지 받은 데미지의 N% 누적 (intent.value = 퍼센트, 30 = 30%)
			_enemy_status[enemy_index]["counter_ratio"] = float(intent.value) / 100.0
			_enemy_status[enemy_index]["counter_pool"] = 0
		IntentRes.ActionType.MARK_TARGET:
			# T3-MARK: 한 영웅 마킹 — 마킹 동안 그 enemy의 ATTACK +50% 데미지
			var mark_target: String = pre_target_id
			if mark_target == "" or (team_mgr and not team_mgr.is_alive(mark_target)):
				mark_target = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.MARK_TARGET)
			if mark_target != "" and team_mgr:
				if not _hero_status.has(mark_target):
					_hero_status[mark_target] = {}
				if not _hero_status[mark_target].has("marked_by"):
					_hero_status[mark_target]["marked_by"] = []
				if not _hero_status[mark_target]["marked_by"].has(enemy_index):
					_hero_status[mark_target]["marked_by"].append(enemy_index)
		IntentRes.ActionType.SACRIFICE:
			# T3-SACRIFICE: 자기 HP -10×value 깎고 strength +value (intent.value = strength gain)
			var hp_cost: int = intent.small_sacrifice_hp_cost if intent.small_sacrifice_hp_cost >= 0 else intent.value * _combat_literal(10)
			_enemy_hp[enemy_index] = max(1, _enemy_hp[enemy_index] - hp_cost)
			_apply_status_to_enemy(enemy_index, "strength", intent.value)
			enemy_damaged.emit(enemy_index, hp_cost, "", false)
		IntentRes.ActionType.WARD:
			# T3-WARD: N턴(intent.value) 동안 자기 invuln (모든 데미지 무시)
			_enemy_status[enemy_index]["invuln"] = intent.value
		IntentRes.ActionType.SUMMON:
			# T3-SUMMON: 같은 mythology 의 normals 모듈에서 팩토리 호출, value 마릿수 spawn
			# intent.status_type = 팩토리 함수 이름 (예: "scarab")
			var src: Resource = _enemies[enemy_index]
			var factory_name: String = intent.status_type
			if factory_name == "" or src == null or src.mythology == "":
				push_warning("[battle_manager] SUMMON 누락: factory_name 또는 mythology 미설정")
			else:
				var module_path: String = "res://resources/enemies/%s/%s_normals.gd" % [src.mythology, src.mythology]
				var module: GDScript = load(module_path)
				if module != null:
					for _i in range(max(1, intent.value)):
						if _enemies.size() >= MECH_MAX_ENEMIES:
							break  # 화면 자리가 없다(mech_spawn 과 같은 기준). 남은 마리는 부르지 않는다.
						var spawned: Resource = module.call(factory_name, src.character_scene)  # 장면이 없으면 화면에 회색 상자로 나온다
						if spawned != null:
							# 인원 보정을 받은 엘리트의 부하는 같은 비율로 줄여서 들인다.
							EliteCounters.fit_summon(src, spawned)
							# 소환자가 원하면 부하에게 신화 시그니처를 붙이지 않는다(옥황상제의 천계 사자).
							if src.has_meta("plain_summons"):
								spawned.signatures_enabled = false
							_add_enemy_to_battle(spawned)
		IntentRes.ActionType.MIMIC:
			# T3-MIMIC: 이전 플레이어 턴 누적 데미지의 N% 반사 (intent.value = 퍼센트, 50 = 50%)
			var ratio: float = float(intent.value) / 100.0
			var dmg: int = int(_player_damage_this_turn * ratio)
			if dmg > 0:
				var target_id: String = pre_target_id
				if target_id == "" or (team_mgr and not team_mgr.is_alive(target_id)):
					target_id = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.ATTACK)
				if target_id != "":
					if not action_block.has(target_id):
						action_block[target_id] = _hero_block.get(target_id, 0)
					_deal_damage_to_hero(target_id, dmg, intent.damage_type, false, enemy_index, action_block)
		IntentRes.ActionType.DISPEL:
			# 영웅 (또는 ALL) 의 status_type 키 제거 — Atlus Dekaja 영감.
			# intent.status_type = 제거할 키 (예: "strength", "block"). 빈 문자열 = 기본 buff 셋 (strength + block).
			var keys_to_remove: Array = [intent.status_type] if intent.status_type != "" else ["strength", "block"]
			var targets: Array = []
			if intent.target == IntentRes.TargetType.ALL:
				if team_mgr:
					for hero in team_mgr.get_living_heroes():
						targets.append(hero.hero_id)
			else:
				var tid: String = pre_target_id
				if tid == "" or (team_mgr and not team_mgr.is_alive(tid)):
					tid = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.DEBUFF)
				if tid != "":
					targets.append(tid)
			for tid in targets:
				for k in keys_to_remove:
					_dispel_hero_key(tid, k, intent.value)
		IntentRes.ActionType.FORM_SWITCH:
			# Form 전환 — turn_modes 순환. enemy.turn_modes = ["offense", "defense", ...] 면 status 의 current_mode_index +1.
			# Melancholia Zorba 영감. 효과는 보스별 phase_patterns / damage 처리에서 mode 키 참조.
			var src_enemy: Resource = _enemies[enemy_index]
			var modes: Array = src_enemy.get("turn_modes") if src_enemy.get("turn_modes") != null else []
			if not modes.is_empty():
				var cur_idx: int = _enemy_status[enemy_index].get("current_mode_index", 0)
				var new_idx: int = (cur_idx + 1) % modes.size()
				_enemy_status[enemy_index]["current_mode_index"] = new_idx
				_enemy_status[enemy_index]["current_mode"] = modes[new_idx]
				status_applied.emit("enemy_%d" % enemy_index, "form_" + str(modes[new_idx]), 1)
		IntentRes.ActionType.CHANGE_AFFINITY:
			# 자기 공격 damage_type 동적 변경 — Louis Unlock Affinity 영감.
			# dynamic_affinity_pool 에서 랜덤 1개 픽. 빈 풀이면 4 기본 속성.
			var src_enemy2: Resource = _enemies[enemy_index]
			var pool: Array = src_enemy2.get("dynamic_affinity_pool") if src_enemy2.get("dynamic_affinity_pool") != null else []
			if pool.is_empty():
				pool = ["holy_fire", "holy_strike", "holy_arrow", "holy_slash"]
			var chosen: String = pool[randi() % pool.size()]
			_enemy_status[enemy_index]["current_affinity"] = chosen
			status_applied.emit("enemy_%d" % enemy_index, "affinity_" + chosen, 1)
		IntentRes.ActionType.INFLICT_WEAKNESS:
			# 적이 영웅에 사용 시: 일시적 약점 부여 (영웅이 자기 일시 약점 받음).
			# 영웅 카드 측에서 적에게 사용하는 effect 는 카드 시스템에서 별도 처리.
			# 단순 status 부여 — intent.status_type = 약점 type (예: "weak_fire"), value = N턴
			var tid2: String = _pick_hero_target(intent.target, enemy_index, IntentRes.ActionType.DEBUFF)
			if tid2 != "":
				var st_key: String = intent.status_type if intent.status_type != "" else "weakness_inflicted"
				_apply_status_to_hero(tid2, st_key, intent.value)

# T3-SUMMON: 런타임에 적 1마리를 전투에 추가. 모든 _enemy_* 배열 동기화 + 시그널 발화.
func _add_enemy_to_battle(enemy: Resource) -> void:
	if enemy == null:
		return
	if combat_unit_divisor > 1 and preload("res://resources/balance/combat_scale.gd").enabled():
		enemy = preload("res://resources/balance/enemy_small_numbers.gd").convert(enemy)
	_enemies.append(enemy)
	_enemy_alive.append(true)
	_enemy_hp.append(enemy.max_hp)
	_enemy_block.append(0)
	_enemy_status.append({})
	_enemy_phase.append(0)
	_enemy_intent_index.append(0)
	var new_idx: int = _enemies.size() - 1
	# 큐 등재 — 평균 카운터 + 1턴 비용 (소환 즉시 행동 방지)
	var aid := _actor_id_for_enemy(new_idx)
	var avg: float = 0.0
	var n: int = _turn_queue_at.size()
	if n > 0:
		for v in _turn_queue_at.values():
			avg += v
		avg /= float(n)
	_turn_queue_at[aid] = avg + 1000.0 / max(1, _enemy_effective_speed(new_idx))
	_mech_sync()
	if _mech_hooks.has(&"on_attach"):
		Mechanics.fire_owner(self, &"on_attach", new_idx, {"spawned": true})
	enemy_spawned.emit(new_idx)

# DEATH-RATTLE: 사망 직후 1회 실행. 자기 자신은 이미 _enemy_alive=false 상태이므로
# BUFF_ALLY 등 동료 효과는 자신을 제외한 살아있는 동료에게만 적용됨.
func _fire_death_trigger(enemy_index: int) -> void:
	var enemy: Resource = _enemies[enemy_index]
	if enemy.get("death_trigger") == null:
		return
	_execute_intent(enemy_index, enemy.death_trigger, true)

# SPECIAL 액션 분기 — status_type 으로 변종 식별.
# 하위 호환: IntentResource.status_type 기본값 "weak"는 DEBUFF용으로, SPECIAL에선 미설정과 동일 취급 → remove_card.
func _execute_special(_enemy_index: int, intent: Resource) -> void:
	var variant: String = intent.status_type
	if variant == "" or variant == "weak":
		variant = "remove_card"
	match variant:
		"remove_card":
			# 카드 이번 전투 동안 빼앗김 — _enemy_stolen_cards 에 보관, 전투 종료 시 draw_pile 복원
			if deck_mgr:
				var pools: Array = [deck_mgr.draw_pile, deck_mgr.hand, deck_mgr.discard_pile]
				var removed_names: Array = []
				var removed_cards: Array = []
				for _i in range(intent.value):
					var avail: Array = pools.filter(func(p: Array) -> bool: return not p.is_empty())
					if avail.is_empty():
						break
					var pool: Array = avail[randi() % avail.size()]
					var pick_idx: int = randi() % pool.size()
					var card: Resource = pool[pick_idx]
					pool.remove_at(pick_idx)
					_enemy_stolen_cards.append(card)
					removed_names.append(tr(card.card_name))
					removed_cards.append(card)
				if not removed_names.is_empty():
					if _mech_hooks.has(&"cards_stolen"):
						Mechanics.fire_owner(self, &"cards_stolen", _enemy_index, {"cards": removed_cards})
					cards_exhausted_by_enemy.emit(removed_names)
					deck_mgr.hand_changed.emit()
		"cleanse_poison":
			_cleanse_enemy(_enemy_index, ["poison_dmg", "poison_dur"])
		"cleanse_debuff":
			_cleanse_enemy(_enemy_index, ["weak", "vulnerable"])
		"cleanse_marks":
			_cleanse_enemy(_enemy_index, ["marked_by"])
		_:
			if Mechanics.fire_special(self, _enemy_index, intent):  # "mech:<id>" — 장치가 맡은 새 행동
				return
			# 잘못된 데이터는 전투를 중단시키지 않고 무시한다. 상세 정보는 verbose 실행에서만 남긴다.
			print_verbose("[battle_manager] 알 수 없는 SPECIAL variant: %s" % variant)

# 영웅 상태 하나 지우기. value > 0 이면 그만큼만 줄인다(병사 일부 지우기).
# 방어는 _hero_status 가 아니라 _hero_block 에 있다.
func _dispel_hero_key(hero_id: String, key: String, amount: int = 0) -> void:
	if key == "block":
		if _hero_status.get(hero_id, {}).has("block"):
			_hero_status[hero_id]["block"] = 0  # 예전 경로로 상태에 들어간 방어도 함께 지운다
		var block: int = _hero_block.get(hero_id, 0)
		if block <= 0:
			return
		_hero_block[hero_id] = maxi(0, block - amount) if amount > 0 else 0
		status_applied.emit(hero_id, "block", _hero_block[hero_id])
		return
	if not _hero_status.has(hero_id) or int(_hero_status[hero_id].get(key, 0)) <= 0:
		return
	var left: int = maxi(0, int(_hero_status[hero_id][key]) - amount) if amount > 0 else 0
	_hero_status[hero_id][key] = left
	_emit_status_drop(hero_id, key, left)

# 엘리트 자기 정화 — 독·약화/취약·표식처럼 영웅이 쌓은 적 상태를 지운다.
func _cleanse_enemy(enemy_index: int, keys: Array) -> void:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return
	var status: Dictionary = _enemy_status[enemy_index]
	for k in keys:
		if not status.has(k):
			continue
		status[k] = [] if typeof(status[k]) == TYPE_ARRAY else 0
		status_applied.emit("enemy_%d" % enemy_index, k, 0)

# 가시 — 공격 카드로 맞을 때마다 때린 영웅에게 고정 피해. 영웅 방어가 먼저 막는다.
func _apply_thorns(enemy_index: int) -> void:
	if _thorns_attacker == "" or _firing_token or enemy_index >= _enemy_status.size():
		return
	var thorns: int = int(_enemy_status[enemy_index].get("thorns", 0))
	if thorns <= 0 or team_mgr == null or not team_mgr.is_alive(_thorns_attacker):
		return
	_deal_damage_to_hero(_thorns_attacker, thorns, "thorns")

# 적 사망 시 그 적이 부여한 영웅 status 정리 (taunt_source, marked_by).
# enemy_died.emit 전에 호출 — UI 가 갱신된 status 를 읽도록.
func _cleanup_enemy_status_on_death(enemy_index: int) -> void:
	for hid in _hero_status.keys():
		var status: Dictionary = _hero_status[hid]
		# 도발: source 가 이 적이면 즉시 해제
		if status.get("taunt_source", -1) == enemy_index:
			status["taunt"] = 0
			status.erase("taunt_source")
			status_applied.emit(hid, "taunt", 0)
		# marked_by: 이 적이 Array 에 있으면 제거 (다른 적이 부여한 마크는 유지)
		var marked: Array = status.get("marked_by", [])
		if marked.has(enemy_index):
			marked.erase(enemy_index)
			status["marked_by"] = marked
			status_applied.emit(hid, "marked_by", marked.size())

# 영웅 사망 시 그 영웅이 부여한 적 status 정리 (taunt_source, marked_by).
# 영웅이 부여한 도발은 그 영웅이 죽으면 강제 타겟이 없어지므로 해제.
# 마킹도 같이 — 그 영웅이 부여한 마크는 영웅 사망 시 의미 없음.
func _cleanup_hero_status_on_death(hero_id: String) -> void:
	for i in range(_enemy_status.size()):
		var status: Dictionary = _enemy_status[i]
		if status.get("taunt_source", "") == hero_id:
			status["taunt"] = 0
			status.erase("taunt_source")
			status_applied.emit("enemy_%d" % i, "taunt", 0)
		var marked: Array = status.get("marked_by", [])
		if marked.has(hero_id):
			marked.erase(hero_id)
			status["marked_by"] = marked
			status_applied.emit("enemy_%d" % i, "marked_by", marked.size())

var _test_disable_crit: bool = false  # 테스트 환경 — 정확한 데미지 검증 위해 crit 비활성

# 적 공격 전용 치명타 굴림 — 기본 5% + marked_by 보유 시 +30%.
# 아군 시너지(독날·초원의 결투사·신의 원정) 적용 안 함.
# 반환: {crit_mult: float, is_crit: bool}
func _roll_crit_enemy(has_mark: bool) -> Dictionary:
	if _test_disable_crit or tutorial_active:
		return {"crit_mult": 1.0, "is_crit": false}
	var rate: float = CRIT_BASE_RATE + (CRIT_MARK_BONUS if has_mark else 0.0)
	var is_crit: bool = randf() < rate
	var crit_mult: float = CRIT_MULTIPLIER if is_crit else 1.0
	return {"crit_mult": crit_mult, "is_crit": is_crit}

# 치명타 굴림 (배율 전용) — _apply_card_effects DAMAGE 분기에서 사용.
# 반환: {crit_mult: float, is_crit: bool}
func _roll_crit(target_enemy_index: int, has_mark: bool, attacker: String = "") -> Dictionary:
	if tutorial_active:
		return {"crit_mult": 1.0, "is_crit": false}
	# 초원의 결투사 (칭기즈칸×무사시): 무사시가 칭기즈칸 표식이 있는 적을 치면 표식을 지우고 치명타 확정 (차례당 1회).
	# 확률이 아닌 확정 규칙이라 테스트의 치명타 끄기보다 먼저 판정한다.
	var is_crit: bool = _steppe_duel_crit(target_enemy_index, attacker)
	if not is_crit:
		if _test_disable_crit:
			return {"crit_mult": 1.0, "is_crit": false}
		var rate: float = CRIT_BASE_RATE + (CRIT_MARK_BONUS if has_mark else 0.0)
		# 독날 (클레오파트라×무사시): 반함 상태 적에게 치명타 확률 100%
		if team_mgr != null and team_mgr.is_alive("cleopatra") and team_mgr.is_alive("musashi") and target_enemy_index < _enemy_status.size() and _enemy_status[target_enemy_index].get("enthrall", 0) > 0:
			rate = 1.0
		is_crit = randf() < rate
	var crit_mult: float = CRIT_MULTIPLIER
	# 신의 원정 (잔다르크×칭기즈칸): 아군 치명타 발동 시 아군 전체 힐 +30
	if is_crit and team_mgr != null and team_mgr.is_alive("joan_of_arc") and team_mgr.is_alive("genghis_khan"):
		synergy_triggered.emit("synergy.joan_genghis.name", "joan_of_arc")
		var _jg_ids: Array = []
		for _de_h in team_mgr.get_living_heroes():
			_jg_ids.append(_de_h.hero_id)
		if is_inside_tree():
			synergy_drain_vfx.emit(_jg_ids, _combat_literal(30), target_enemy_index)
		else:
			for _jg_id in _jg_ids:
				_heal_hero_safe(_jg_id, _combat_literal(30))
	return {"crit_mult": crit_mult if is_crit else 1.0, "is_crit": is_crit}

func _steppe_duel_crit(target_enemy_index: int, attacker: String) -> bool:
	if attacker != "musashi" or team_mgr == null or not team_mgr.is_alive("genghis_khan") or target_enemy_index < 0 or target_enemy_index >= _enemy_status.size():
		return false
	var marks: Array = _enemy_status[target_enemy_index].get("marked_by", []).duplicate()
	if not "genghis_khan" in marks or not _use_turn_effect("musashi", "synergy_steppe_duel"):
		return false
	marks.erase("genghis_khan")
	_enemy_status[target_enemy_index]["marked_by"] = marks
	status_applied.emit("enemy_%d" % target_enemy_index, "marked_by", marks.size())
	synergy_triggered.emit("synergy.genghis_musashi.name", attacker)
	return true

func _pick_highest_hp(hero_ids: Array) -> String:
	if hero_ids.is_empty():
		return ""
	var best_id: String = hero_ids[0]
	var best_hp: int = team_mgr.get_current_hp(best_id)
	for hid in hero_ids:
		var hp: int = team_mgr.get_current_hp(hid)
		if hp > best_hp:
			best_hp = hp
			best_id = hid
	return best_id

func _pick_hero_target(target_type: int, enemy_index: int, action_type: int = -1) -> String:
	if team_mgr == null:
		return ""
	var living_all: Array = team_mgr.get_living_heroes()
	# exiled 상태 영웅 제외 (Renoir Vanish 영감) — 적의 target select 에서 제외.
	var living: Array = []
	for h in living_all:
		if _hero_status.get(h.hero_id, {}).get("exiled", 0) <= 0:
			living.append(h)
	if living.is_empty():
		return ""
	# 도발 우회: 영웅 공격성 인텐트 (ATTACK / DEBUFF / MARK_TARGET / MIMIC) 가 영웅에게 도발당했으면
	# → 그 시전 영웅 강제 타겟. ALLY 타겟 (HEAL_ALLY / BUFF_ALLY) 은 도발 무관 (적간 효과).
	# 단 매혹/반함 (charm 또는 enthrall) 이 우선 — 매혹된 적은 도발 시전자에게 끌리지 않음.
	var is_hero_offensive: bool = action_type == IntentRes.ActionType.ATTACK \
		or action_type == IntentRes.ActionType.DEBUFF \
		or action_type == IntentRes.ActionType.MARK_TARGET \
		or action_type == IntentRes.ActionType.MIMIC
	if is_hero_offensive and enemy_index >= 0 and enemy_index < _enemy_status.size():
		var has_charm_cc: bool = _enemy_status[enemy_index].get("charm", 0) > 0 \
			or _enemy_status[enemy_index].get("enthrall", 0) > 0
		var taunt_v: int = _enemy_status[enemy_index].get("taunt", 0)
		var src_hid: String = _enemy_status[enemy_index].get("taunt_source", "")
		if taunt_v > 0 and src_hid != "" and team_mgr.is_alive(src_hid) and not has_charm_cc:
			return src_hid
	match target_type:
		IntentRes.TargetType.RANDOM:
			return living[randi() % living.size()].hero_id
		IntentRes.TargetType.LOWEST_HP:
			var lowest: Resource = living[0]
			for hero in living:
				if team_mgr.get_current_hp(hero.hero_id) < team_mgr.get_current_hp(lowest.hero_id):
					lowest = hero
			return lowest.hero_id
		IntentRes.TargetType.LAST_ATTACKER:
			var last_id: String = _last_attacker.get(enemy_index, "")
			if last_id != "" and team_mgr.is_alive(last_id):
				return last_id
			return living[randi() % living.size()].hero_id
	return ""

func debug_instant_win() -> void:
	if not is_battle_active:
		return
	for i in range(_enemies.size()):
		if _enemy_alive[i]:
			_enemy_hp[i] = 0
			_enemy_alive[i] = false
			_cleanup_enemy_status_on_death(i)
			enemy_died.emit(i)
	is_battle_active = false
	_mech_battle_end(true)
	_restore_stolen_cards()
	battle_won.emit()

func _check_win_condition() -> void:
	if not is_battle_active:
		return
	for alive in _enemy_alive:
		if alive:
			return
	# 적 전멸 — 영웅도 전멸이면 패배 우선 (동시 KO 시 패배)
	if team_mgr != null and team_mgr.get_living_heroes().is_empty():
		is_battle_active = false
		_mech_battle_end(false)
		_restore_stolen_cards()
		battle_lost.emit()
		return
	is_battle_active = false
	_mech_battle_end(true)
	_restore_stolen_cards()
	battle_won.emit()

func _check_lose_condition() -> void:
	if not is_battle_active:
		return
	if team_mgr == null:
		return
	if team_mgr.get_living_heroes().is_empty():
		is_battle_active = false
		_mech_battle_end(false)
		_restore_stolen_cards()
		battle_lost.emit()

# 적 SPECIAL 로 빼앗긴 카드 — 전투 종료 시 draw_pile 으로 복원
func _restore_stolen_cards() -> void:
	if deck_mgr == null or _enemy_stolen_cards.is_empty():
		return
	for card in _enemy_stolen_cards:
		deck_mgr.draw_pile.append(card)
	_enemy_stolen_cards.clear()

func _get_living_enemy_count() -> int:
	var count: int = 0
	for alive in _enemy_alive:
		if alive:
			count += 1
	return count

func get_enemy_hp(index: int) -> int:
	if index < 0 or index >= _enemy_hp.size():
		return 0
	return _enemy_hp[index]

func get_enemy_block(index: int) -> int:
	if index < 0 or index >= _enemy_block.size():
		return 0
	return _enemy_block[index]

func get_hero_block(hero_id: String) -> int:
	return _hero_block.get(hero_id, 0)

func is_enemy_alive(index: int) -> bool:
	if index < 0 or index >= _enemy_alive.size():
		return false
	return _enemy_alive[index]

# VFX 미리 결정용 — 카드의 charm stacks 가 적용되면 enthrall 발동할지 사전 판정
# (실제 적용은 _apply_status_to_enemy 가 수행. 여기서는 시각이펙트 분기만)
func will_enthrall_enemy(enemy_index: int, charm_stacks: int) -> bool:
	if enemy_index < 0 or enemy_index >= _enemy_status.size():
		return false
	if not _enemy_alive[enemy_index]:
		return false
	var current: int = _enemy_status[enemy_index].get("charm", 0)
	var new_charm: int = current + charm_stacks
	var charm_reduce: int = 0
	for _cpk in _active_powers:
		if _cpk.begins_with("power.charm_threshold_minus:"):
			charm_reduce += _active_powers[_cpk].get("value", 0)
	var threshold: int = max(1, _combat_literal(CHARM_THRESHOLD_BASE) + _enemy_status[enemy_index].get("charm_resistance", 0) - charm_reduce)
	return new_charm >= threshold

func get_enemy_current_intent(index: int) -> Resource:
	# 단일 intent — 첫 항목만 (기존 호환성).
	var arr := get_enemy_current_intents(index)
	return arr[0] if not arr.is_empty() else null

# 같은 턴에 동시 발동할 모든 intent (가로로 함께 표시되어야 하는 묶음).
# CHARGE_UP 마지막 턴이면 payoff_intents 전체, 그 외엔 [현재 intent] 단일.
# 카운터 윈도우 활성 — counter_window_intent.enabled + (이미 차지 중 OR 현재 의도가 CHARGE_UP).
# 워닝 의도 표시 시점부터 카운터 사용 가능 (charge_remaining 부여 전이라도).
func is_counter_window_active(index: int) -> bool:
	if index < 0 or index >= _enemies.size() or not _enemy_alive[index]:
		return false
	var w: Dictionary = _enemies[index].get("counter_window_intent") if _enemies[index].get("counter_window_intent") != null else {}
	if not bool(w.get("enabled", false)):
		return false
	if _enemy_status[index].get("charge_remaining", 0) > 0:
		return true
	for it in get_enemy_current_intents(index):
		if it != null and it.action_type == IntentRes.ActionType.CHARGE_UP:
			return true
	return false

func get_enemy_current_intents(index: int) -> Array:
	if index < 0 or index >= _enemies.size():
		return []
	var pattern: Array = _get_active_pattern(index)
	if pattern.is_empty():
		return []
	var intent: Resource = pattern[_enemy_intent_index[index]]
	if intent != null and intent.action_type == IntentRes.ActionType.CHARGE_UP:
		var st: Dictionary = _enemy_status[index] if index < _enemy_status.size() else {}
		var remaining: int = st.get("charge_remaining", max(1, intent.charge_turns))
		if remaining <= 1:
			var out: Array = []
			for p in intent.payoff_intents:
				if p != null:
					out.append(p)
			if not out.is_empty():
				return out
	return [intent] if intent != null else []

func get_enemy_count() -> int:
	return _enemies.size()

func get_enemy(index: int) -> Resource:
	if index < 0 or index >= _enemies.size():
		return null
	return _enemies[index]

func get_hero_status(hero_id: String) -> Dictionary:
	return _hero_status.get(hero_id, {}).duplicate()

func get_enemy_status(index: int) -> Dictionary:
	if index < 0 or index >= _enemy_status.size():
		return {}
	return _enemy_status[index].duplicate()

func get_active_power(key: String) -> Dictionary:
	return _active_powers.get(key, {}).duplicate()

func get_all_active_powers() -> Dictionary:
	return _active_powers.duplicate()

func clear() -> void:
	_enemy_strength_remainders.clear()
	tutorial_active = false
	tutorial_allowed_cards.clear()
	tutorial_allow_end_turn = false
	tutorial_effect_pending = false
	_enemies.clear()
	_enemy_hp.clear()
	_enemy_alive.clear()
	_enemy_block.clear()
	_enemy_status.clear()
	_enemy_intent_index.clear()
	_enemy_phase.clear()
	_hero_block.clear()
	_hero_status.clear()
	_last_attacker.clear()
	_mech_reset()
	is_battle_active = false
	is_player_turn = false
	turn_count = 0
	damage_taken_this_battle = 0

func _on_hero_revived_clear_state(hero_id: String) -> void:
	# 부활 시 블록·상태 초기화 (사망 전 독/출혈/블록 제거)
	_hero_block[hero_id] = 0
	_hero_status[hero_id] = {}
	_mech_hero.erase(hero_id)
	mech_notify(hero_id)
	# 부활 영웅 큐 재진입 — 평균 카운터 + 1턴 비용 (즉시 행동 방지)
	var aid := _actor_id_for_hero(hero_id)
	if not _turn_queue_at.has(aid):
		var avg: float = 0.0
		var n: int = _turn_queue_at.size()
		if n > 0:
			for v in _turn_queue_at.values():
				avg += v
			avg /= float(n)
		_turn_queue_at[aid] = avg + 1000.0 / max(1, _hero_effective_speed(hero_id))

func _on_hero_died_queue(hero_id: String) -> void:
	_remove_from_queue(_actor_id_for_hero(hero_id))
	_cleanup_hero_status_on_death(hero_id)

func _evaluate_condition(cond: String, card: Resource) -> bool:
	match cond:
		"hand_size_0":
			return deck_mgr != null and deck_mgr.get_hand(card.owner_id).is_empty()
		"owner_hp_below_50", "low_hp", "very_low_hp":
			var owner: Resource = team_mgr.get_hero(card.owner_id) if team_mgr else null
			var threshold := 30 if cond == "very_low_hp" else 50
			return owner != null and team_mgr.get_current_hp(card.owner_id) * 100 <= owner.max_hp * threshold
		"team_count_3":
			return team_mgr != null and team_mgr.get_living_heroes().size() >= 3
		"enemy_count_1":
			return _solo_condition_met(card.owner_id)
		"not_enemy_count_1":
			return not _solo_condition_met(card.owner_id)
		"team_hp_below_30":
			if team_mgr:
				for h in team_mgr.heroes:
					if team_mgr.is_alive(h.hero_id):
						var ratio: float = float(team_mgr.get_current_hp(h.hero_id)) / float(h.max_hp)
						if ratio <= 0.30:
							return true
			return false
		"dead_ally_any":
			if team_mgr:
				for hero in team_mgr.heroes:
					if not team_mgr.is_alive(hero.hero_id):
						return true
			return false
	return false  # 알 수 없는 조건 키는 조건 불충족으로 처리

func _get_active_pattern(enemy_index: int) -> Array:
	var enemy: Resource = _enemies[enemy_index]
	var phase: int = _enemy_phase[enemy_index]
	if not enemy.phase_patterns.is_empty() and phase < enemy.phase_patterns.size():
		return enemy.phase_patterns[phase]
	return enemy.intent_pattern

func _check_phase_transition(enemy_index: int) -> void:
	if not _enemy_alive[enemy_index]:
		return
	var enemy: Resource = _enemies[enemy_index]
	if enemy.phase_thresholds.is_empty():
		return
	var current_phase: int = _enemy_phase[enemy_index]
	if current_phase >= enemy.phase_thresholds.size():
		return
	var hp_ratio: float = float(_enemy_hp[enemy_index]) / float(enemy.max_hp)
	if hp_ratio <= enemy.phase_thresholds[current_phase]:
		_enemy_phase[enemy_index] += 1
		_enemy_intent_index[enemy_index] = 0
		boss_phase_changed.emit(enemy_index, _enemy_phase[enemy_index])
		if enemy.get("phase_heal_ratios") != null and current_phase < enemy.phase_heal_ratios.size():
			var heal_ratio: float = enemy.phase_heal_ratios[current_phase]
			if heal_ratio > 0.0:
				_enemy_hp[enemy_index] = int(enemy.max_hp * heal_ratio)
				# UI 갱신만 — enemy_damaged 는 데미지 popup 트리거하므로 사용 X.
				pending_damage_changed.emit(enemy_index)
		# Phase 전환 시 자동 status 부여 (광폭화·디스트레스 등)
		if enemy.get("phase_buffs") != null and current_phase < enemy.phase_buffs.size():
			var buffs: Array = enemy.phase_buffs[current_phase]
			for buff in buffs:
				var _bs_type: String = buff.get("status", "")
				var _bs_val: int = int(buff.get("value", 0))
				_apply_status_to_enemy(enemy_index, _bs_type, _bs_val)
				# 자동 BUFF VFX 트리거 — battle_scene 이 받아 warrior_buff 등 spawn
				passive_buff_applied.emit(enemy_index, _bs_type, _bs_val)


func _apply_synergy_bonus(card: Resource, target_enemy_index: int) -> void:
	if team_mgr == null:
		return
	var card_owner: String = card.get("owner_id") if card.get("owner_id") != null else ""
	for effect in card.effects:
		match effect.effect_type:
			EffectRes.EffectType.GAIN_MORALE:
				# 철벽 진군 (나폴레옹×이순신) — 사기 획득 시 아군 전원 방어도 +(획득 사기×5)
				if card_owner == "napoleon" and team_mgr.is_alive("yi_sun_sin"):
					for _iw_h in team_mgr.get_living_heroes():
						_hero_block[_iw_h.hero_id] = _hero_block.get(_iw_h.hero_id, 0) + _combat_literal(effect.value * 5)
						hero_block_vfx.emit(_iw_h.hero_id)
					synergy_triggered.emit("synergy.napoleon_yi.name", card_owner)
				# 정복자의 기세 (나폴레옹×칭기즈칸) — 사기 획득 카드 시 파트너도 동일 사기
				var _cs_partner: String = ""
				if card_owner == "napoleon" and team_mgr.is_alive("genghis_khan"):
					_cs_partner = "genghis_khan"
				elif card_owner == "genghis_khan" and team_mgr.is_alive("napoleon"):
					_cs_partner = "napoleon"
				if _cs_partner != "":
					synergy_triggered.emit("synergy.napoleon_genghis.name", card_owner)
					if is_inside_tree():
						# 파트너 사기 획득 — morale VFX 임팩트 시점에 적용
						synergy_ally_vfx.emit("morale", [_cs_partner], effect.value, 0)
					else:
						if not _hero_status.has(_cs_partner):
							_hero_status[_cs_partner] = {}
						var _cs_m: int = _hero_status[_cs_partner].get("morale", 0) + effect.value
						_hero_status[_cs_partner]["morale"] = _cs_m
						morale_changed.emit(_cs_partner, _cs_m)
			EffectRes.EffectType.SACRIFICE_HP:
				# 희생의 칼날 (잔다르크×무사시) — 체력 희생 시 파티 전원 속도 +5 (3턴) — 속도 버프 VFX 임팩트에 적용
				if card_owner == "joan_of_arc" and team_mgr.is_alive("musashi"):
					synergy_triggered.emit("synergy.joan_musashi.name", card_owner)
					var _jm_ids: Array = []
					for _bof_h in team_mgr.get_living_heroes():
						_jm_ids.append(_bof_h.hero_id)
					if is_inside_tree():
						synergy_ally_vfx.emit("speed_buff", _jm_ids, 5, 3)
					else:
						for _jm_id in _jm_ids:
							apply_speed_bonus(_jm_id, 5, 3)
			EffectRes.EffectType.APPLY_STATUS:
				# 성스러운 독 (성녀×파라오): 클레오파트라 독 부여 시 아군 전체 회복 +15 — 흡수 VFX 임팩트에 적용
				if card_owner == "cleopatra" and effect.status_type == "poison" and team_mgr.is_alive("joan_of_arc"):
					synergy_triggered.emit("synergy.joan_cleopatra.name", card_owner)
					var _hc_ids: Array = []
					for _hc_h in team_mgr.get_living_heroes():
						_hc_ids.append(_hc_h.hero_id)
					if is_inside_tree():
						synergy_drain_vfx.emit(_hc_ids, _combat_literal(15), target_enemy_index)
					else:
						for _hc_id in _hc_ids:
							_heal_hero_safe(_hc_id, _combat_literal(15))


func get_active_synergies() -> Array:
	if team_mgr == null:
		return []
	var synergies: Array = []
	var n: bool = team_mgr.is_alive("napoleon")
	var y: bool = team_mgr.is_alive("yi_sun_sin")
	var c: bool = team_mgr.is_alive("cleopatra")
	var j: bool = team_mgr.is_alive("joan_of_arc")
	var g: bool = team_mgr.is_alive("genghis_khan")
	var m: bool = team_mgr.is_alive("musashi")
	if n and y:
		synergies.append({"name_key": "synergy.napoleon_yi.name", "desc_key": "synergy.napoleon_yi.desc"})
	if y and c:
		synergies.append({"name_key": "synergy.yi_cleopatra.name", "desc_key": "synergy.yi_cleopatra.desc"})
	if n and c:
		synergies.append({"name_key": "synergy.napoleon_cleopatra.name", "desc_key": "synergy.napoleon_cleopatra.desc"})
	if j and n:
		synergies.append({"name_key": "synergy.joan_napoleon.name", "desc_key": "synergy.joan_napoleon.desc"})
	if g and c:
		synergies.append({"name_key": "synergy.genghis_cleopatra.name", "desc_key": "synergy.genghis_cleopatra.desc"})
	if m and y:
		synergies.append({"name_key": "synergy.musashi_yi.name", "desc_key": "synergy.musashi_yi.desc"})
	if j and y:
		synergies.append({"name_key": "synergy.joan_yi.name", "desc_key": "synergy.joan_yi.desc"})
	if j and c:
		synergies.append({"name_key": "synergy.joan_cleopatra.name", "desc_key": "synergy.joan_cleopatra.desc"})
	if j and g:
		synergies.append({"name_key": "synergy.joan_genghis.name", "desc_key": "synergy.joan_genghis.desc"})
	if j and m:
		synergies.append({"name_key": "synergy.joan_musashi.name", "desc_key": "synergy.joan_musashi.desc"})
	if n and g:
		synergies.append({"name_key": "synergy.napoleon_genghis.name", "desc_key": "synergy.napoleon_genghis.desc"})
	if n and m:
		synergies.append({"name_key": "synergy.napoleon_musashi.name", "desc_key": "synergy.napoleon_musashi.desc"})
	if y and g:
		synergies.append({"name_key": "synergy.yi_genghis.name", "desc_key": "synergy.yi_genghis.desc"})
	if g and m:
		synergies.append({"name_key": "synergy.genghis_musashi.name", "desc_key": "synergy.genghis_musashi.desc"})
	if c and m:
		synergies.append({"name_key": "synergy.cleopatra_musashi.name", "desc_key": "synergy.cleopatra_musashi.desc"})
	return synergies


func _any_enemy_poisoned() -> bool:
	for i in range(_enemy_status.size()):
		if _enemy_alive[i] and _enemy_status[i].get("poison_dmg", 0) > 0:
			return true
	return false

func has_synergy_bonus(card: Resource) -> bool:
	if team_mgr == null:
		return false
	var card_owner: String = card.get("owner_id") if card.get("owner_id") != null else ""
	for effect in card.effects:
		match effect.effect_type:
			EffectRes.EffectType.GAIN_MORALE:
				if card_owner == "napoleon" and (team_mgr.is_alive("yi_sun_sin") or team_mgr.is_alive("genghis_khan")):
					return true
			EffectRes.EffectType.CONSUME_MORALE:
				if card_owner == "napoleon" and (team_mgr.is_alive("cleopatra") or team_mgr.is_alive("musashi")) and _hero_status.get("napoleon", {}).get("morale", 0) >= effect.value:
					return true
			EffectRes.EffectType.REVIVE:
				if card_owner == "joan_of_arc" and team_mgr.is_alive("yi_sun_sin"):
					return true
			EffectRes.EffectType.PURGE_STATUS:
				if card_owner == "joan_of_arc" and team_mgr.is_alive("cleopatra"):
					return true
			EffectRes.EffectType.SACRIFICE_HP:
				if card_owner == "joan_of_arc" and team_mgr.is_alive("musashi"):
					return true
			EffectRes.EffectType.DAMAGE:
				if card_owner == "yi_sun_sin" and team_mgr.is_alive("cleopatra") and _any_enemy_poisoned():
					return true
				if card_owner == "yi_sun_sin" and effect.target == "ALL" and team_mgr.is_alive("genghis_khan"):
					return true
				if card_owner == "genghis_khan" and effect.target == "ALL" and team_mgr.is_alive("cleopatra"):
					return true
				if card_owner == "musashi" and (team_mgr.is_alive("genghis_khan") or team_mgr.is_alive("cleopatra")):
					return true
			EffectRes.EffectType.CONDITIONAL_DMG:
				if card_owner == "musashi" and effect.status_type == "enemy_count_1" and team_mgr.is_alive("yi_sun_sin"):
					return true
			EffectRes.EffectType.HEAL_ALL:
				if card_owner == "joan_of_arc" and (team_mgr.is_alive("napoleon") or team_mgr.is_alive("genghis_khan")):
					return true
			EffectRes.EffectType.DAMAGE_PER_TEAM_MORALE, EffectRes.EffectType.CONSUME_TEAM_MORALE, EffectRes.EffectType.DAMAGE_PER_TEAM_TOKEN:
				# 교차 영웅 빌드 카드 — 생존 영웅 2명 이상(팀)이면 후광
				var _team_n: int = 0
				for h in team_mgr.heroes:
					if team_mgr.is_alive(h.hero_id):
						_team_n += 1
				if _team_n >= 2:
					return true
	return false

func debug_add_dummy_enemy(max_count: int = 6) -> bool:
	if _enemies.size() >= max_count:
		return false
	var e := EnemyResource.new()
	e.enemy_name = "debug.dummy_enemy"
	e.max_hp = _combat_literal(100)
	_enemies.append(e)
	_enemy_hp.append(e.max_hp)
	_enemy_alive.append(true)
	_enemy_block.append(0)
	_enemy_status.append({})
	_enemy_intent_index.append(0)
	_enemy_phase.append(0)
	_mech_sync()
	return true

func debug_add_dummy_token(hero_id: String) -> void:
	if not _hero_status.has(hero_id):
		_hero_status[hero_id] = {}
	var cur: int = _hero_status[hero_id].get("tokens", 0)
	_hero_status[hero_id]["tokens"] = min(cur + 1, get_token_cap(hero_id))

func debug_set_enemy_hp(index: int, hp: int) -> void:
	if index < 0 or index >= _enemy_hp.size():
		return
	hp = max(0, hp)
	_enemy_hp[index] = hp
	if hp == 0 and _enemy_alive[index]:
		_enemy_alive[index] = false
		_remove_from_queue(_actor_id_for_enemy(index))
		_cleanup_enemy_status_on_death(index)
		enemy_died.emit(index)
		_check_win_condition()
	elif hp > 0 and not _enemy_alive[index]:
		_enemy_alive[index] = true
	# UI 갱신만 — enemy_damaged 는 데미지 popup ("Block" 등) 트리거하므로 사용 X.
	pending_damage_changed.emit(index)
	_check_phase_transition(index)


## ───────────────────────────────────────────────
## 몬스터 장치 — 상태 저장, 피해 기록, 장치가 쓰는 도우미
## ───────────────────────────────────────────────

func _mech_reset() -> void:
	_mech.clear()
	_mech_ledger.clear()
	_mech_hero.clear()
	_mech_global.clear()
	_mech_hooks.clear()
	_mech_source_hint = ""
	_mech_card_ctx = null

# 적 배열보다 짧으면 모자란 칸을 채운다 (setup_battle, 소환, 테스트가 적 배열에 직접 넣은 경우).
func _mech_sync() -> void:
	while _mech.size() < _enemies.size():
		var entry: Dictionary = Mechanics.entry_for(_enemies[_mech.size()])
		_mech.append(entry)
		for id: String in entry["ids"]:
			_mech_hooks.merge(Mechanics.hooks_of(id))
	while _mech_ledger.size() < _enemies.size():
		_mech_ledger.append({"total": {}, "round": {}, "last": {}})

# 장치의 전투 상태. 고칠 수 있는 Dictionary 를 돌려주고, 없으면 만든다. idx < 0 은 전역 장치.
func mech_state(idx: int, id: String) -> Dictionary:
	var store: Dictionary = _mech_global
	if idx >= 0:
		_mech_sync()
		if idx >= _mech.size():
			return {}
		store = _mech[idx]["s"]
	if not store.has(id):
		store[id] = {}
	return store[id]

# 적 데이터에 적힌 매개변수 (읽기 전용으로 쓸 것). 붙어 있지 않으면 빈 Dictionary.
func mech_params(idx: int, id: String) -> Dictionary:
	return _mech[idx]["p"].get(id, {}) if idx >= 0 and idx < _mech.size() else {}

func mech_hero_state(hero_id: String, id: String) -> Dictionary:
	if not _mech_hero.has(hero_id):
		_mech_hero[hero_id] = {}
	if not _mech_hero[hero_id].has(id):
		_mech_hero[hero_id][id] = {}
	return _mech_hero[hero_id][id]

func mech_has(idx: int, id: String) -> bool:
	return idx >= 0 and idx < _mech.size() and id in _mech[idx]["ids"]

func mech_has_global(id: String) -> bool:
	return _mech_global.has(id)

# 충전을 끊고 기절시킨다: 충전 취소, 패턴은 처음부터. 충전 중이 아니면 false.
func mech_break_charge(idx: int, stun_turns: int = 1) -> bool:
	if not mech_is_charging(idx):
		return false
	_enemy_status[idx].erase("charge_remaining")
	_enemy_status[idx].erase("_charge_block_advance")
	_enemy_intent_index[idx] = 0
	_apply_status_to_enemy(idx, "stun", stun_turns)
	return true

# 충전 중이거나 다음 행동이 충전인가 (카운터 카드 허용 여부인 counter_window_intent 와 무관).
func mech_is_charging(idx: int) -> bool:
	if idx < 0 or idx >= _enemies.size() or not _enemy_alive[idx]:
		return false
	if _enemy_status[idx].get("charge_remaining", 0) > 0:
		return true
	var pattern: Array = _get_active_pattern(idx)
	if pattern.is_empty():
		return false
	var intent: Resource = pattern[_enemy_intent_index[idx]]
	return intent != null and intent.action_type == IntentRes.ActionType.CHARGE_UP

# 죽음이 아닌 퇴장(도망·분열·자폭). 단말마·시그니처·enemy_death 훅·처치 보상이 없다.
func mech_remove_enemy(idx: int, reason: String) -> void:
	if idx < 0 or idx >= _enemies.size() or not _enemy_alive[idx]:
		return
	_mech_sync()
	_mech[idx]["removed"] = reason
	_enemy_hp[idx] = 0
	_enemy_alive[idx] = false
	_remove_from_queue(_actor_id_for_enemy(idx))
	_cleanup_enemy_status_on_death(idx)
	enemy_died.emit(idx)
	mech_notify("")  # 이 적이 걸어 둔 영웅 칩과 동료의 표시도 달라진다
	_check_win_condition()

# mech_remove_enemy 로 떠난 적인가 (죽은 적은 아니다 — 단말마는 죽은 뒤에도 실행된다).
func _mech_is_gone(idx: int) -> bool:
	return idx >= 0 and idx < _mech.size() and _mech[idx].has("removed")

# 전투 중에 적을 들인다. 새 번호를 돌려주고, 자리가 없으면 -1. 적 데이터는 옛 단위(×10)로 만든다.
func mech_spawn(enemy: Resource) -> int:
	if enemy == null or not is_battle_active or _enemies.size() >= MECH_MAX_ENEMIES:
		return -1
	_add_enemy_to_battle(enemy)
	return _enemies.size() - 1

# 이번 라운드(그 적의 지난 차례가 끝난 뒤)에 받은 피해. hero_id 를 주면 그 영웅의 몫만.
func mech_damage_round(idx: int, hero_id: String = "") -> int:
	if idx < 0 or idx >= _mech_ledger.size():
		return 0
	var dealt: Dictionary = _mech_ledger[idx]["round"]
	if hero_id != "":
		return int(dealt.get(hero_id, 0))
	var sum: int = 0
	for amount: int in dealt.values():
		sum += amount
	return sum

# 이 전투에서 받은 피해 {hero_id: 피해, "": 누구의 것도 아닌 피해}. 사본이다.
func mech_damage_total(idx: int) -> Dictionary:
	return _mech_ledger[idx]["total"].duplicate() if idx >= 0 and idx < _mech_ledger.size() else {}

# 장치 표시를 다시 그리게 한다. "enemy_3" / hero_id / ""(전부)
func mech_notify(target: String = "") -> void:
	mech_changed.emit(target)

# 화면의 표시 칩. 형식은 resources/enemies/mechanics/README.md
func mech_enemy_readouts(idx: int) -> Array:
	return Mechanics.enemy_readouts(self, idx) if _mech_hooks.has(&"readouts") and is_enemy_alive(idx) and idx < _mech.size() else []

func mech_hero_readouts(hero_id: String) -> Array:
	return Mechanics.hero_readouts(self, hero_id) if _mech_hooks.has(&"hero_readouts") else []

func mech_intent_info(idx: int, intent: Resource) -> Dictionary:
	if intent == null or (not _mech_hooks.has(&"intent_info") and Mechanics.parse_intent(intent).is_empty()):
		return {}
	return Mechanics.intent_info(self, idx, intent)

func _mech_ledger_of(idx: int) -> Dictionary:
	_mech_sync()
	return _mech_ledger[idx]

# 이 피해가 어느 영웅의 것인가: 넘겨받은 영웅 → 카드·병사·반사 표시 → 지금 차례인 영웅 → 없음("").
func _mech_source_of(source_owner: String) -> String:
	if source_owner != "":
		return source_owner
	if _mech_source_hint != "":
		return "" if _mech_source_hint == MECH_NO_SOURCE else _mech_source_hint
	return _current_actor_id.substr(5) if _current_actor_id.begins_with("hero:") else ""

func _mech_record_damage(idx: int, amount: int, source_hero: String) -> void:
	var ledger: Dictionary = _mech_ledger_of(idx)
	for key: String in ["total", "round"]:
		ledger[key][source_hero] = int(ledger[key].get(source_hero, 0)) + amount
	ledger["last"] = {"hero": source_hero, "amount": amount}

# amount 는 방어를 뺀 피해, hp_lost 는 그 가운데 실제로 줄어든 체력. 기록에는 hp_lost 만 남는다.
func _mech_after_damage(idx: int, amount: int, hp_lost: int, damage_type: String, source_hero: String, is_poison: bool) -> void:
	_mech_record_damage(idx, hp_lost, source_hero)
	if _mech_hooks.has(&"enemy_damaged"):
		Mechanics.fire_all(self, &"enemy_damaged", {"target": idx, "amount": amount, "hp_lost": hp_lost, "damage_type": damage_type,
			"source_hero": source_hero, "is_poison": is_poison, "card": null if is_poison else _mech_card_ctx, "hp_left": _enemy_hp[idx]}, idx)

# 체력 0 이 된 적을 장치가 살려 두는가. 살아남은 적의 체력은 최소 1이다.
func _mech_survives(idx: int, source_hero: String) -> bool:
	if not _mech_hooks.has(&"enemy_lethal") or not Mechanics.fire_owner(self, &"enemy_lethal", idx, {"source_hero": source_hero}):
		return false
	if _enemy_alive[idx]:  # 장치가 그 자리에서 내보냈으면(분열) 그대로 둔다
		_enemy_hp[idx] = maxi(1, _enemy_hp[idx])
	return true

func _mech_battle_end(won: bool) -> void:
	if _mech_hooks.has(&"battle_end"):
		Mechanics.fire_all(self, &"battle_end", {"won": won}, -1, true)

## ───────────────────────────────────────────────
## 데미지 파이프라인 — DamageContext + compute_damage
## ───────────────────────────────────────────────

## 데미지 계산에 필요한 모든 수치를 담는 값 객체.
## block 차감은 호출부 책임 — 이 구조체는 block을 다루지 않는다.
class DamageContext extends RefCounted:
	var base: float = 0.0
	var flat: int = 0            # 공격자 평탄 보너스 합산 (strength 등)
	var out_pct: float = 0.0     # 공격자 증폭 % 합산 풀 (weak −0.25, 황제의무도 +0.25 등)
	var crit_mult: float = 1.0   # 치명타 배율 (비치명타 시 1.0)
	var dnd_mult: float = 1.0    # double_next_damage 배율 (없으면 1.0)
	var in_pct: float = 0.0      # 받는 쪽 % 합산 풀 (vulnerable +0.5 등)
	var mitigation: Array = []   # 경감 곱연쇄 (방어모드 0.5, 내성 0.2 등) — Array[float]
	var invuln: bool = false      # 무적 — true면 데미지 0


## 순수 함수 — DamageContext를 받아 최종 데미지 정수를 반환한다.
## 공식: (base + flat) × (1 + out_pct) × crit_mult × dnd_mult × (1 + in_pct) × mitigation 곱연쇄
## block 차감은 호출부 책임이므로 이 함수는 block을 다루지 않는다.
static func compute_damage(ctx: DamageContext) -> int:
	var d := _unrounded_damage(ctx)
	if preload("res://resources/balance/combat_scale.gd").enabled() and d > 0.0:
		return maxi(1, int(floor(d)))
	return max(0, int(floor(d)))

# Attacker and receiver modifiers form one calculation in small units. Only
# the final HP/block outcome is rounded; the historical harness keeps its
# original intermediate truncation so before/after comparisons stay valid.
static func _outgoing_damage(ctx: DamageContext) -> float:
	return _unrounded_damage(ctx) if preload("res://resources/balance/combat_scale.gd").enabled() else float(compute_damage(ctx))

static func _unrounded_damage(ctx: DamageContext) -> float:
	if ctx.invuln:
		return 0.0
	var d: float = (ctx.base + ctx.flat) * (1.0 + ctx.out_pct) * ctx.crit_mult * ctx.dnd_mult * (1.0 + ctx.in_pct)
	for m in ctx.mitigation:
		d *= m
	return maxf(0.0, d)
