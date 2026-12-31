# tests/test_enemy_mechanics.gd
# Phase 1 — phase_buffs 자동 적용 + SPECIAL 일반화 + 그리스 신화 tier 0/1 검증
class_name TestEnemyMechanics
extends RefCounted

const BattleManagerClass = preload("res://autoload/battle_manager.gd")
const TeamManagerClass = preload("res://autoload/team_manager.gd")
const DeckManagerClass = preload("res://autoload/deck_manager.gd")
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")
const HeroRes = preload("res://resources/hero_resource.gd")
const CardRes = preload("res://resources/card_resource.gd")
const InteractionSys = preload("res://autoload/enemy_interaction_system.gd")

const GreekNormals = preload("res://resources/enemies/greek/greek_normals.gd")
const NorseNormals = preload("res://resources/enemies/norse/norse_normals.gd")
const BuddhistNormals = preload("res://resources/enemies/buddhist/buddhist_normals.gd")
const JapaneseNormals = preload("res://resources/enemies/japanese/japanese_normals.gd")

var passed: int = 0
var failed: int = 0
var _to_free: Array = []


func run_all() -> Dictionary:
	test_phase_buffs_applied()
	test_special_remove_card_default_variant()
	test_special_unknown_variant_no_crash()
	test_ares_soldier_berserk_strength_on_phase()
	test_dryad_phase_transforms_pattern()
	# Phase 2 — 적간 상호작용
	test_heal_ally_recovers_hp()
	test_buff_ally_strength_on_ally()
	test_interaction_no_op_when_alone()
	test_pick_lowest_hp_ally_excludes_self()
	# Phase 2 — DEATH-RATTLE
	test_death_trigger_fires_on_death()
	test_death_trigger_buff_ally_to_remaining()
	# Phase 3 — 신화 시그니처 6종
	test_signature_greek_hubris()
	test_signature_norse_ragnarok()
	test_signature_egyptian_curse_stack()
	test_signature_buddhist_karma()
	test_signature_daoist_yin_yang()
	test_signature_japanese_ward()
	test_signatures_disabled_for_easy_encounter()
	# Phase 3-3 — T3-COUNTER + T3-MARK
	test_counter_prepare_accumulates_and_consumes()
	test_counter_pool_clears_on_attack()
	test_mark_target_increases_attack_damage()
	test_mark_target_does_not_affect_unmarked_hero()
	# Phase 3-4 — T3-SACRIFICE + T3-WARD
	test_sacrifice_self_hp_and_strength()
	test_ward_blocks_damage()
	test_ward_decrements_each_turn()
	test_ward_expires_then_normal_damage()
	# Phase 3-5 — T3-SUMMON
	test_summon_adds_enemy_to_battle()
	test_summon_value_2_adds_two_enemies()
	test_summon_emits_enemy_spawned_signal()
	# Phase 4 — 인카운터 #8~10 테마 시너지 통합
	test_theme_tank_heal_dps_norse_8()
	test_theme_summon_boss_buddhist_10()
	test_theme_ward_rotate_japanese_10()
	# Phase 5-1 — T3-MIMIC
	test_mimic_reflects_player_turn_damage()
	test_mimic_no_damage_when_no_player_damage()
	test_mimic_resets_on_player_turn_start()
	for n in _to_free:
		if is_instance_valid(n):
			n.free()
	_to_free.clear()
	return { "passed": passed, "failed": failed }


func _assert(condition: bool, msg: String) -> void:
	if condition:
		print("  PASS: " + msg)
		passed += 1
	else:
		print("  FAIL: " + msg)
		failed += 1


func _make_bm() -> BattleManagerClass:
	var bm := BattleManagerClass.new()
	bm._test_disable_crit = true  # 테스트 — 정확 데미지 검증
	bm.team_mgr = TeamManagerClass.new()
	bm.deck_mgr = DeckManagerClass.new()
	_to_free.append(bm)
	_to_free.append(bm.team_mgr)
	_to_free.append(bm.deck_mgr)
	return bm


func _make_hero(id: String, hp: int) -> Resource:
	var h := HeroRes.new()
	h.hero_id = id
	h.max_hp = hp
	return h


func _make_card(owner_id: String) -> Resource:
	var c := CardRes.new()
	c.owner_id = owner_id
	c.cost = 1
	c.effects = []
	return c


func _make_intent(
		action_type: int, value: int, target: int = IntentRes.TargetType.RANDOM
) -> Resource:
	var i := IntentRes.new()
	i.action_type = action_type
	i.value = value
	i.target = target
	return i


# 1) phase_buffs — phase 전환 시 자동 status 부여
func test_phase_buffs_applied() -> void:
	print("[TestEnemyMechanics] test_phase_buffs_applied")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 10)

	var enemy := EnemyRes.new()
	enemy.max_hp = 100
	enemy.intent_pattern = [intent]
	enemy.phase_thresholds = [0.5]
	enemy.phase_buffs = [[{"status": "strength", "value": 3}]]

	bm.setup_battle([enemy])
	bm.start_player_turn()
	# HP 100 → 40 (50% 이하) 으로 깎기
	bm._deal_damage_to_enemy(0, 60)
	_assert(bm._enemy_phase[0] == 1, "HP 50% 이하 도달 시 phase 0 → 1 전환")
	_assert(bm._enemy_status[0].get("strength", 0) == 3, "phase 전환 시 strength +3 자동 부여")


# 2) SPECIAL status_type 미지정 시 remove_card 동작 (하위 호환)
func test_special_remove_card_default_variant() -> void:
	print("[TestEnemyMechanics] test_special_remove_card_default_variant")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	for _i in range(3):
		bm.deck_mgr.draw_pile.append(_make_card("napoleon"))
	# status_type 미지정 — 기본 remove_card 분기로 빠져야 함
	var intent := _make_intent(IntentRes.ActionType.SPECIAL, 1)
	var enemy := EnemyRes.new()
	enemy.max_hp = 30
	enemy.intent_pattern = [intent]
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()
	_assert(bm.deck_mgr.get_full_deck().size() == 2, "SPECIAL status_type 빈 값 → remove_card (3→2)")


# 3) SPECIAL 알 수 없는 variant 입력 시 크래시 없이 경고만
func test_special_unknown_variant_no_crash() -> void:
	print("[TestEnemyMechanics] test_special_unknown_variant_no_crash")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.deck_mgr.draw_pile.append(_make_card("napoleon"))
	var intent := _make_intent(IntentRes.ActionType.SPECIAL, 1)
	intent.status_type = "unknown_variant_xyz"
	var enemy := EnemyRes.new()
	enemy.max_hp = 30
	enemy.intent_pattern = [intent]
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # 크래시 없이 통과해야
	_assert(bm.deck_mgr.get_full_deck().size() == 1, "알 수 없는 variant → 덱 변동 없음 + 크래시 없음")


# 4) 그리스 ares_soldier — T1-BERSERK
func test_ares_soldier_berserk_strength_on_phase() -> void:
	print("[TestEnemyMechanics] test_ares_soldier_berserk_strength_on_phase")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var ares: Resource = GreekNormals.ares_soldier(null)
	ares.signatures_enabled = false  # 큰 한 방에 붙는 휴브리스의 strength 를 섞지 않는다
	bm.setup_battle([ares])
	bm.start_player_turn()
	# HP 380 → 180 (50% 이하 = 190) 도달 위해 200 데미지
	bm._deal_damage_to_enemy(0, 200)
	_assert(bm._enemy_phase[0] == 1, "ares_soldier HP 50% 이하 → phase 1")
	_assert(bm._enemy_status[0].get("strength", 0) == 3, "광폭화 — strength +3 자동")


# 5) 그리스 dryad — T1-PHASE 패턴 교체 검증
func test_dryad_phase_transforms_pattern() -> void:
	print("[TestEnemyMechanics] test_dryad_phase_transforms_pattern")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var dryad: Resource = GreekNormals.dryad(null)
	bm.setup_battle([dryad])
	bm.start_player_turn()
	var p0_pattern: Array = bm._get_active_pattern(0)
	_assert(p0_pattern.size() == 3, "dryad 페이즈 0 패턴 길이 3")
	_assert(p0_pattern[0].action_type == IntentRes.ActionType.DEBUFF, "dryad 페이즈 0 첫 액션 = DEBUFF")
	# HP 270 → 130 (50% 이하 = 135) 도달 위해 140 데미지
	bm._deal_damage_to_enemy(0, 140)
	_assert(bm._enemy_phase[0] == 1, "dryad HP 50% 이하 → phase 1")
	var p1_pattern: Array = bm._get_active_pattern(0)
	_assert(
			p1_pattern[0].action_type == IntentRes.ActionType.ATTACK,
			"dryad 페이즈 1 첫 액션 = ATTACK (광기 ALL)"
	)
	_assert(p1_pattern[0].target == IntentRes.TargetType.ALL, "dryad 페이즈 1 첫 액션 ALL 타겟")


# ─────────────── Phase 2: 적간 상호작용 ───────────────

# HEAL_ALLY 인텐트 → 살아있는 동료 HP 회복
func test_heal_ally_recovers_hp() -> void:
	print("[TestEnemyMechanics] test_heal_ally_recovers_hp")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	# 적 0: 힐러 (HEAL_ALLY 30, LOWEST_HP 동료)
	var heal_intent := _make_intent(
			IntentRes.ActionType.HEAL_ALLY, 30, IntentRes.TargetType.LOWEST_HP
	)
	var healer := EnemyRes.new()
	healer.max_hp = 100
	healer.intent_pattern = [heal_intent]
	# 적 1: 평범 (HP 손상 상태)
	var ally_intent := _make_intent(IntentRes.ActionType.ATTACK, 5)
	var ally := EnemyRes.new()
	ally.max_hp = 100
	ally.intent_pattern = [ally_intent]
	bm.setup_battle([healer, ally])
	bm._enemy_hp[1] = 40  # 동료를 HP 40으로 손상시켜둠
	bm.start_player_turn()
	bm.end_player_turn()  # healer 턴 — HEAL_ALLY 발동
	_assert(bm._enemy_hp[1] == 70, "HEAL_ALLY 30 → 동료 HP 40 → 70 회복")


# BUFF_ALLY 인텐트 → 동료에게 strength 부여
func test_buff_ally_strength_on_ally() -> void:
	print("[TestEnemyMechanics] test_buff_ally_strength_on_ally")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var buff_intent := _make_intent(IntentRes.ActionType.BUFF_ALLY, 2)
	buff_intent.status_type = "strength"
	var buffer := EnemyRes.new()
	buffer.max_hp = 100
	buffer.intent_pattern = [buff_intent]
	var atk_intent := _make_intent(IntentRes.ActionType.ATTACK, 5)
	var ally := EnemyRes.new()
	ally.max_hp = 100
	ally.intent_pattern = [atk_intent]
	bm.setup_battle([buffer, ally])
	bm.start_player_turn()
	bm.end_player_turn()
	_assert(bm._enemy_status[1].get("strength", 0) == 2, "BUFF_ALLY strength 2 → 동료 strength = 2")
	_assert(bm._enemy_status[0].get("strength", 0) == 0, "buffer 자기 자신엔 부여 안 됨")


# 동료 0명일 때 HEAL_ALLY/BUFF_ALLY no-op
func test_interaction_no_op_when_alone() -> void:
	print("[TestEnemyMechanics] test_interaction_no_op_when_alone")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var heal_intent := _make_intent(
			IntentRes.ActionType.HEAL_ALLY, 50, IntentRes.TargetType.LOWEST_HP
	)
	var solo := EnemyRes.new()
	solo.max_hp = 100
	solo.intent_pattern = [heal_intent]
	bm.setup_battle([solo])
	bm._enemy_hp[0] = 30  # 자기 자신 HP 깎아둠
	bm.start_player_turn()
	bm.end_player_turn()
	_assert(bm._enemy_hp[0] == 30, "동료 없을 때 HEAL_ALLY no-op — 자기 자신 회복 X")


# pick_lowest_hp_ally가 자기 자신 제외하는지
func test_pick_lowest_hp_ally_excludes_self() -> void:
	print("[TestEnemyMechanics] test_pick_lowest_hp_ally_excludes_self")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var dummy := _make_intent(IntentRes.ActionType.ATTACK, 5)
	var e0 := EnemyRes.new()
	e0.max_hp = 100
	e0.intent_pattern = [dummy]
	var e1 := EnemyRes.new()
	e1.max_hp = 100
	e1.intent_pattern = [dummy]
	var e2 := EnemyRes.new()
	e2.max_hp = 100
	e2.intent_pattern = [dummy]
	bm.setup_battle([e0, e1, e2])
	bm._enemy_hp[0] = 10  # 가장 낮은 HP는 자기 자신
	bm._enemy_hp[1] = 50
	bm._enemy_hp[2] = 80
	var picked: int = InteractionSys.pick_lowest_hp_ally(bm, 0)
	_assert(picked == 1, "자기(idx 0, HP 10) 제외 → 동료 중 LOWEST_HP는 idx 1 (HP 50)")


# ─────────────── Phase 2: DEATH-RATTLE ───────────────

# 사망 시 death_trigger DEBUFF ALL 발동 → 영웅 모두 weak 부여
func test_death_trigger_fires_on_death() -> void:
	print("[TestEnemyMechanics] test_death_trigger_fires_on_death")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 100))
	var dummy := _make_intent(IntentRes.ActionType.ATTACK, 5)
	var dt := _make_intent(IntentRes.ActionType.DEBUFF, 2, IntentRes.TargetType.ALL)
	dt.status_type = "weak"
	var enemy := EnemyRes.new()
	enemy.max_hp = 30
	enemy.intent_pattern = [dummy]
	enemy.death_trigger = dt
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 30)  # 즉사
	_assert(not bm._enemy_alive[0], "적 사망")
	_assert(
			bm._hero_status["napoleon"].get("weak", 0) == 2,
			"death_trigger DEBUFF ALL → napoleon weak 2"
	)
	_assert(
			bm._hero_status["yi_sun_sin"].get("weak", 0) == 2,
			"death_trigger DEBUFF ALL → yi_sun_sin weak 2"
	)


# DEATH-RATTLE 의 BUFF_ALLY 가 자기 자신은 제외하고 동료에만 부여
func test_death_trigger_buff_ally_to_remaining() -> void:
	print("[TestEnemyMechanics] test_death_trigger_buff_ally_to_remaining")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var dummy := _make_intent(IntentRes.ActionType.ATTACK, 5)
	# 적 0: 죽으면 동료 strength +3
	var dt := _make_intent(IntentRes.ActionType.BUFF_ALLY, 3)
	dt.status_type = "strength"
	var dying := EnemyRes.new()
	dying.max_hp = 30
	dying.intent_pattern = [dummy]
	dying.death_trigger = dt
	# 적 1: 살아남는 동료
	var ally := EnemyRes.new()
	ally.max_hp = 100
	ally.intent_pattern = [dummy]
	bm.setup_battle([dying, ally])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 30)
	_assert(not bm._enemy_alive[0], "적 0 사망")
	_assert(bm._enemy_status[1].get("strength", 0) == 3, "death_trigger BUFF_ALLY → 동료 strength +3")
	_assert(bm._enemy_status[0].get("strength", 0) == 0, "사망한 자기 자신엔 부여 안 됨")


# ─────────────── Phase 3: 신화 시그니처 6종 ───────────────

func _make_signature_enemy(myth: String, hp: int = 100) -> Resource:
	var dummy := _make_intent(IntentRes.ActionType.ATTACK, 5)
	var e := EnemyRes.new()
	e.max_hp = hp
	e.mythology = myth
	e.intent_pattern = [dummy]
	e.signatures_enabled = true
	return e


# 그리스 휴브리스 — 한 번에 피해 150 이상(지금 수치 15) → 그 자리에서 strength +10, 전투마다 5번까지
func test_signature_greek_hubris() -> void:
	print("[TestEnemyMechanics] test_signature_greek_hubris")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var greek_enemy := _make_signature_enemy("greek", 2000)
	bm.setup_battle([greek_enemy])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 149, "", false, "napoleon")
	_assert(bm._enemy_status[0].get("strength", 0) == 0, "문턱 아래 피해 149 → 휴브리스 미발동")
	bm._deal_damage_to_enemy(0, 150, "", false, "napoleon")
	_assert(bm._enemy_status[0].get("strength", 0) == 10, "피해 150 → 차례를 넘기지 않고 strength +10")
	_assert(bm.mech_state(0, "sig_greek").get("n", 0) == 1, "발동 횟수 1")
	for _i in range(5):
		bm._deal_damage_to_enemy(0, 150, "", false, "napoleon")
	_assert(bm._enemy_status[0].get("strength", 0) == 50, "전투마다 5번까지 → strength 50 에서 멈춤")


# 북유럽 라그나로크 — HP 30% 미만 → 모든 적 strength +1 (1회)
func test_signature_norse_ragnarok() -> void:
	print("[TestEnemyMechanics] test_signature_norse_ragnarok")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var e0 := _make_signature_enemy("norse", 100)
	var e1 := _make_signature_enemy("norse", 100)
	bm.setup_battle([e0, e1])
	bm.start_player_turn()
	# e0 HP 100 → 25 (25%, < 30%)
	bm._deal_damage_to_enemy(0, 75)
	_assert(bm._enemy_status[0].get("strength", 0) == 1, "라그나로크 발동 → 자기 strength +1")
	_assert(bm._enemy_status[1].get("strength", 0) == 1, "라그나로크 발동 → 동료 strength +1")
	# 다시 한번 데미지 — 1회 제한
	bm._deal_damage_to_enemy(0, 5)
	_assert(bm._enemy_status[0].get("strength", 0) == 1, "두 번째 발동 차단 (1회 제한)")


# 이집트 저주 누적 — ATTACK 시 타겟에 vulnerable +1 자동
func test_signature_egyptian_curse_stack() -> void:
	print("[TestEnemyMechanics] test_signature_egyptian_curse_stack")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var atk := _make_intent(IntentRes.ActionType.ATTACK, 10, IntentRes.TargetType.RANDOM)
	var enemy := EnemyRes.new()
	enemy.max_hp = 100
	enemy.mythology = "egyptian"
	enemy.intent_pattern = [atk]
	enemy.signatures_enabled = true
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # 적 ATTACK 발동
	_assert(bm._hero_status["napoleon"].get("vulnerable", 0) >= 1, "이집트 ATTACK → vulnerable 자동 부여")


# 불교 인과응보 — 사망 시 피해를 준 영웅마다 그 영웅이 준 피해의 25%를 반환
func test_signature_buddhist_karma() -> void:
	print("[TestEnemyMechanics] test_signature_buddhist_karma")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var buddhist_enemy := _make_signature_enemy("buddhist", 100)
	bm.setup_battle([buddhist_enemy])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 100, "", false, "napoleon")  # 즉사
	_assert(not bm._enemy_alive[0], "불교 적 사망")
	# 25% 반환 = 25
	_assert(bm.team_mgr.get_current_hp("napoleon") == 175, "인과응보 → napoleon HP 200 - 25 = 175")
	# 둘이 나눠 때리면 각자 준 만큼만 돌려받는다.
	bm = _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	bm.team_mgr.add_hero(_make_hero("musashi", 200))
	bm.setup_battle([_make_signature_enemy("buddhist", 200)])
	bm._deal_damage_to_enemy(0, 120, "", false, "napoleon")
	bm._deal_damage_to_enemy(0, 80, "", false, "musashi")
	_assert(bm.team_mgr.get_current_hp("napoleon") == 170, "120 을 준 napoleon → 200 - 30 = 170")
	_assert(bm.team_mgr.get_current_hp("musashi") == 180, "80 을 준 musashi → 200 - 20 = 180")


# 도교 음양 — 자기 차례가 끝날 때마다 음(받는 피해 절반) ↔ 양(주는 피해 1.5배)
func test_signature_daoist_yin_yang() -> void:
	print("[TestEnemyMechanics] test_signature_daoist_yin_yang")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var daoist := _make_signature_enemy("daoist", 2000)
	bm.setup_battle([daoist])
	bm.start_player_turn()
	_assert(bm.mech_state(0, "sig_daoist").get("yang") == false, "첫 자리의 적은 음으로 시작")
	bm._deal_damage_to_enemy(0, 100)
	_assert(bm.get_enemy_hp(0) == 1950, "음 → 받는 피해 절반")
	bm.end_player_turn()
	_assert(bm.team_mgr.get_current_hp("napoleon") == 195, "음의 공격은 보통 세기 (200 - 5)")
	_assert(bm.mech_state(0, "sig_daoist").get("yang") == true, "차례가 끝나면 양")
	bm._deal_damage_to_enemy(0, 100)
	_assert(bm.get_enemy_hp(0) == 1850, "양 → 받는 피해 그대로")
	bm.end_player_turn()
	_assert(bm.team_mgr.get_current_hp("napoleon") == 188, "양의 공격은 1.5배 (195 - 7)")
	_assert(bm.mech_state(0, "sig_daoist").get("yang") == false, "다시 음")
	_assert(
			bm._enemy_status[0].get("strength", 0) == 0 and bm._enemy_block[0] == 0,
			"옛 효과(strength·block) 없음"
	)


# 일본 결계 — 공격 한 번을 막고 벗겨진다. 자기 차례가 2번 끝나면 다시 생긴다
func test_signature_japanese_ward() -> void:
	print("[TestEnemyMechanics] test_signature_japanese_ward")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var japanese := _make_signature_enemy("japanese", 3000)
	bm.setup_battle([japanese])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 100)
	_assert(
			bm.get_enemy_hp(0) == 3000 and bm.mech_state(0, "sig_japanese").get("ward") == 0,
			"첫 공격은 0, 결계가 벗겨진다"
	)
	bm._deal_damage_to_enemy(0, 100)
	_assert(bm.get_enemy_hp(0) == 2900, "벗겨진 뒤에는 그대로 맞는다")
	bm.end_player_turn()
	_assert(bm.mech_state(0, "sig_japanese").get("ward") == 0, "차례 한 번으로는 돌아오지 않는다")
	bm._deal_damage_to_enemy(0, 100)
	_assert(bm.get_enemy_hp(0) == 2800, "결계 없는 라운드")
	bm.end_player_turn()
	_assert(bm.mech_state(0, "sig_japanese").get("ward") == 1, "차례가 두 번 끝나면 다시 생긴다")
	bm._deal_damage_to_enemy(0, 100)
	_assert(bm.get_enemy_hp(0) == 2800, "다시 생긴 결계가 막는다")
	_assert(bm._enemy_block[0] == 0, "옛 효과(block) 없음")


# signatures_enabled = false 인 적은 모든 시그니처 미발동
func test_signatures_disabled_for_easy_encounter() -> void:
	print("[TestEnemyMechanics] test_signatures_disabled_for_easy_encounter")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var greek_easy := _make_signature_enemy("greek", 2000)
	greek_easy.signatures_enabled = false
	bm.setup_battle([greek_easy])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 500, "", false, "napoleon")
	bm.end_player_turn()
	_assert(bm._enemy_status[0].get("strength", 0) == 0, "signatures_enabled=false → 휴브리스 미발동")
	_assert(not bm.mech_has(0, "sig_greek"), "장치도 붙지 않는다")


# ─────────────── Phase 3-3: T3-COUNTER + T3-MARK ───────────────

# COUNTER_PREPARE 후 받은 데미지 누적, 다음 ATTACK에 가산
func test_counter_prepare_accumulates_and_consumes() -> void:
	print("[TestEnemyMechanics] test_counter_prepare_accumulates_and_consumes")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	# 적 패턴: COUNTER_PREPARE(50%) → ATTACK(20)
	var i_counter := _make_intent(IntentRes.ActionType.COUNTER_PREPARE, 50)
	var i_atk := _make_intent(IntentRes.ActionType.ATTACK, 20)
	var enemy := EnemyRes.new()
	enemy.max_hp = 200
	enemy.intent_pattern = [i_counter, i_atk]
	enemy.signatures_enabled = false  # 시그니처 영향 배제
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # 적 턴 1: COUNTER_PREPARE 발동 (counter_ratio=0.5)
	_assert(
			abs(bm._enemy_status[0].get("counter_ratio", 0.0) - 0.5) < 0.001, "counter_ratio 0.5 설정"
	)
	# 플레이어 턴: 40 데미지 → counter_pool += 20
	bm._deal_damage_to_enemy(0, 40)
	_assert(bm._enemy_status[0].get("counter_pool", 0) == 20, "counter_pool = 20 (40 × 0.5)")
	bm.end_player_turn()  # 적 턴 2: ATTACK 20 + counter 20 = 40 데미지
	_assert(
			bm.team_mgr.get_current_hp("napoleon") == 160,
			"ATTACK 20 + counter 20 = 40 데미지 (200 → 160)"
	)


# counter_pool 소진 후 다음 ATTACK은 정상
func test_counter_pool_clears_on_attack() -> void:
	print("[TestEnemyMechanics] test_counter_pool_clears_on_attack")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var i_counter := _make_intent(IntentRes.ActionType.COUNTER_PREPARE, 100)
	var i_atk := _make_intent(IntentRes.ActionType.ATTACK, 10)
	var enemy := EnemyRes.new()
	enemy.max_hp = 200
	enemy.intent_pattern = [i_counter, i_atk, i_atk]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # COUNTER_PREPARE
	bm._deal_damage_to_enemy(0, 30)  # counter_pool += 30
	bm.end_player_turn()  # ATTACK 10 + counter 30 = 40 → napoleon HP 200-40=160
	bm.end_player_turn()  # ATTACK 10 (counter_pool 소진됨) → napoleon HP 160-10=150
	_assert(bm.team_mgr.get_current_hp("napoleon") == 150, "두 번째 ATTACK은 counter 없이 10 데미지만")
	_assert(bm._enemy_status[0].get("counter_pool", 0) == 0, "counter_pool 0 유지")


# MARK_TARGET → 마킹된 영웅이 받는 적 공격 피해 +50% 확정 (치명타 확률 증가는 없다)
func test_mark_target_increases_attack_damage() -> void:
	print("[TestEnemyMechanics] test_mark_target_increases_attack_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var i_mark := _make_intent(IntentRes.ActionType.MARK_TARGET, 0, IntentRes.TargetType.LOWEST_HP)
	var i_atk := _make_intent(IntentRes.ActionType.ATTACK, 40, IntentRes.TargetType.LOWEST_HP)
	var enemy := EnemyRes.new()
	enemy.max_hp = 200
	enemy.intent_pattern = [i_mark, i_atk]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # MARK 발동
	_assert(
			bm._hero_status.get("napoleon", {}).get("marked_by", []).has(0),
			"napoleon에 marked_by[0] 추가"
	)
	bm.end_player_turn()  # ATTACK 40 × 1.5
	var dmg_taken: int = 200 - bm.team_mgr.get_current_hp("napoleon")
	_assert(dmg_taken == 60, "마킹된 영웅 공격 — 40 × 1.5 = 60 데미지 (실제: %d)" % dmg_taken)


# 마킹 안 된 영웅엔 보너스 미적용
func test_mark_target_does_not_affect_unmarked_hero() -> void:
	print("[TestEnemyMechanics] test_mark_target_does_not_affect_unmarked_hero")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 50))  # LOWEST_HP — 마킹 대상
	var i_mark := _make_intent(IntentRes.ActionType.MARK_TARGET, 0, IntentRes.TargetType.LOWEST_HP)
	# napoleon 타겟 ATTACK (마킹 안 됨)
	var i_atk_napoleon := IntentRes.new()
	i_atk_napoleon.action_type = IntentRes.ActionType.ATTACK
	i_atk_napoleon.value = 40
	i_atk_napoleon.target = IntentRes.TargetType.LAST_ATTACKER  # 가짜 타겟 — 첫 사이클엔 random fallback
	var enemy := EnemyRes.new()
	enemy.max_hp = 200
	enemy.intent_pattern = [i_mark]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm._execute_enemy_turn()  # MARK yi_sun_sin
	_assert(bm._hero_status.get("yi_sun_sin", {}).get("marked_by", []).has(0), "yi_sun_sin 마킹됨")
	_assert(not bm._hero_status.get("napoleon", {}).get("marked_by", []).has(0), "napoleon은 미마킹")


# ─────────────── Phase 3-4: T3-SACRIFICE + T3-WARD ───────────────

# SACRIFICE → 자기 HP -10×value, strength +value
func test_sacrifice_self_hp_and_strength() -> void:
	print("[TestEnemyMechanics] test_sacrifice_self_hp_and_strength")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var sac := _make_intent(IntentRes.ActionType.SACRIFICE, 5)  # HP -50, strength +5
	var enemy := EnemyRes.new()
	enemy.max_hp = 200
	enemy.intent_pattern = [sac]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # SACRIFICE 발동
	_assert(bm._enemy_hp[0] == 150, "SACRIFICE → HP 200 - 50 = 150")
	_assert(bm._enemy_status[0].get("strength", 0) == 5, "SACRIFICE → strength +5")


# WARD → invuln 동안 받은 데미지 0
func test_ward_blocks_damage() -> void:
	print("[TestEnemyMechanics] test_ward_blocks_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var ward := _make_intent(IntentRes.ActionType.WARD, 2)  # 2턴 무적
	var enemy := EnemyRes.new()
	enemy.max_hp = 100
	enemy.intent_pattern = [ward]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # WARD 발동 → invuln=2, 그 후 턴 종료에서 -1 → invuln=1
	_assert(bm._enemy_status[0].get("invuln", 0) >= 1, "WARD 후 invuln 활성")
	bm._deal_damage_to_enemy(0, 50)
	_assert(bm._enemy_hp[0] == 100, "invuln 중엔 데미지 무시")


# WARD 카운트 매 턴 감소 — 적용 시 N, 다음 적 턴 시작에서 -1
func test_ward_decrements_each_turn() -> void:
	print("[TestEnemyMechanics] test_ward_decrements_each_turn")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var ward := _make_intent(IntentRes.ActionType.WARD, 3)
	var dummy := _make_intent(IntentRes.ActionType.PREPARE, 0)
	var enemy := EnemyRes.new()
	enemy.max_hp = 100
	enemy.intent_pattern = [ward, dummy, dummy, dummy]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # WARD 적용 → invuln=3
	_assert(bm._enemy_status[0].get("invuln", 0) == 3, "WARD 적용 직후 invuln=3")
	bm.end_player_turn()  # 다음 적 턴 시작 → 3→2
	_assert(bm._enemy_status[0].get("invuln", 0) == 2, "다음 턴 시작 invuln=2")
	bm.end_player_turn()  # 다음 적 턴 시작 → 2→1
	_assert(bm._enemy_status[0].get("invuln", 0) == 1, "다음 턴 시작 invuln=1")


# WARD 만료 후 정상 데미지 — invuln=1 적용 후 다음 턴 시작에서 0으로 감소
func test_ward_expires_then_normal_damage() -> void:
	print("[TestEnemyMechanics] test_ward_expires_then_normal_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var ward := _make_intent(IntentRes.ActionType.WARD, 1)  # 1턴만 무적
	var dummy := _make_intent(IntentRes.ActionType.PREPARE, 0)
	var enemy := EnemyRes.new()
	enemy.max_hp = 100
	enemy.intent_pattern = [ward, dummy, dummy]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm.end_player_turn()  # WARD 적용 → invuln=1
	bm.end_player_turn()  # 다음 적 턴 시작 → invuln 1→0
	_assert(bm._enemy_status[0].get("invuln", 0) == 0, "WARD 만료 (invuln=0)")
	bm._deal_damage_to_enemy(0, 30)
	_assert(bm._enemy_hp[0] == 70, "WARD 만료 후 정상 데미지 (100 → 70)")


# ─────────────── Phase 3-5: T3-SUMMON ───────────────

# SUMMON value=1 → _enemies 길이 +1, 새 적 정상 등록
func test_summon_adds_enemy_to_battle() -> void:
	print("[TestEnemyMechanics] test_summon_adds_enemy_to_battle")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	# 부모 적: norse, frost_wight 1마리 소환
	var summon := IntentRes.new()
	summon.action_type = IntentRes.ActionType.SUMMON
	summon.value = 1
	summon.status_type = "frost_wight"
	var parent := EnemyRes.new()
	parent.max_hp = 100
	parent.mythology = "norse"
	parent.intent_pattern = [summon]
	parent.signatures_enabled = false
	bm.setup_battle([parent])
	bm.start_player_turn()
	_assert(bm._enemies.size() == 1, "초기 적 1마리")
	bm.end_player_turn()  # SUMMON 발동
	_assert(bm._enemies.size() == 2, "SUMMON 후 적 2마리")
	_assert(bm._enemy_alive[1], "신규 적 alive")
	_assert(bm._enemy_hp[1] == bm._enemies[1].max_hp, "신규 적 HP = max_hp (frost_wight 기본 HP)")
	_assert(bm._enemy_status[1].is_empty(), "신규 적 status 빈 dict")


# SUMMON value=2 → 2마리 추가
func test_summon_value_2_adds_two_enemies() -> void:
	print("[TestEnemyMechanics] test_summon_value_2_adds_two_enemies")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var summon := IntentRes.new()
	summon.action_type = IntentRes.ActionType.SUMMON
	summon.value = 2
	summon.status_type = "pishacha"
	var parent := EnemyRes.new()
	parent.max_hp = 100
	parent.mythology = "buddhist"
	parent.intent_pattern = [summon]
	parent.signatures_enabled = false
	bm.setup_battle([parent])
	bm.start_player_turn()
	bm.end_player_turn()
	_assert(bm._enemies.size() == 3, "SUMMON value=2 → 적 3마리 (1 + 2)")


# SUMMON 발동 시 enemy_spawned 시그널 발화
func test_summon_emits_enemy_spawned_signal() -> void:
	print("[TestEnemyMechanics] test_summon_emits_enemy_spawned_signal")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 100))
	var summon := IntentRes.new()
	summon.action_type = IntentRes.ActionType.SUMMON
	summon.value = 1
	summon.status_type = "yuki_onna"
	var parent := EnemyRes.new()
	parent.max_hp = 100
	parent.mythology = "japanese"
	parent.intent_pattern = [summon]
	parent.signatures_enabled = false
	var spawned_indices: Array = []
	bm.enemy_spawned.connect(func(idx): spawned_indices.append(idx))
	bm.setup_battle([parent])
	bm.start_player_turn()
	bm.end_player_turn()
	_assert(spawned_indices.size() == 1, "enemy_spawned 1회 발화")
	_assert(spawned_indices[0] == 1, "spawn 시그널의 인덱스 = 1 (적 두 번째 슬롯)")


# ─────────────── Phase 4: 인카운터 #8~10 테마 시너지 ───────────────

# 헬퍼: 인카운터 패턴에서 특정 ActionType 가진 적 인덱스 찾기
func _find_action_type_in_encounter(encounter: Array, action_type: int) -> Array:
	var indices: Array = []
	for i in range(encounter.size()):
		var enemy: Resource = encounter[i]
		var pat: Array = enemy.intent_pattern
		for intent in pat:
			if intent.action_type == action_type:
				indices.append(i)
				break
	return indices


# Norse #8 — TH-TANK-HEAL-DPS: GUARD + HEALER + DPS 구성 검증
func test_theme_tank_heal_dps_norse_8() -> void:
	print("[TestEnemyMechanics] test_theme_tank_heal_dps_norse_8")
	var enemies: Array = [
		NorseNormals.runestone_golem(null),
		NorseNormals.night_hag(null),
		NorseNormals.lindworm_spawn(null),
		NorseNormals.einherjar_ghost(null),
	]
	# GUARD 역할 (BUFF_ALLY block)
	var guards: Array = _find_action_type_in_encounter(enemies, IntentRes.ActionType.BUFF_ALLY)
	_assert(guards.size() >= 1, "Norse #8 TH-TANK-HEAL-DPS — BUFF_ALLY 보유 적 1+ (GUARD)")
	# HEALER 역할 (HEAL_ALLY)
	var healers: Array = _find_action_type_in_encounter(enemies, IntentRes.ActionType.HEAL_ALLY)
	_assert(healers.size() >= 1, "Norse #8 — HEAL_ALLY 보유 적 1+ (HEALER)")
	# DEATH-RATTLE 보유 적 (night_hag)
	var death_carriers: int = 0
	for e in enemies:
		if e.death_trigger != null:
			death_carriers += 1
	_assert(death_carriers >= 1, "Norse #8 — death_trigger 보유 적 1+")


# Buddhist #10 — TH-SUMMON-BOSS: SUMMON 보유 적이 인카운터 구성에 있고 spawn이 동작
func test_theme_summon_boss_buddhist_10() -> void:
	print("[TestEnemyMechanics] test_theme_summon_boss_buddhist_10")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var enemies: Array = [
		BuddhistNormals.mara_general(null),
		BuddhistNormals.hell_guardian(null),
	]
	var summons: Array = _find_action_type_in_encounter(enemies, IntentRes.ActionType.SUMMON)
	_assert(summons.size() >= 1, "Buddhist #10 TH-SUMMON-BOSS — SUMMON 보유 적 1+")
	bm.setup_battle(enemies)
	var initial_count: int = bm._enemies.size()
	bm.start_player_turn()
	bm.end_player_turn()  # 적 턴 — mara_general SUMMON 발동 예상
	_assert(bm._enemies.size() > initial_count, "Buddhist #10 — 적 턴 후 새 적 spawn (size 증가)")


# Japanese #10 — TH-WARD-ROTATE: 두 마리 모두 WARD 보유
func test_theme_ward_rotate_japanese_10() -> void:
	print("[TestEnemyMechanics] test_theme_ward_rotate_japanese_10")
	var enemies: Array = [
		JapaneseNormals.gashadokuro(null),
		JapaneseNormals.hannya(null),
	]
	var wards: Array = _find_action_type_in_encounter(enemies, IntentRes.ActionType.WARD)
	_assert(
			wards.size() == 2,
			"Japanese #10 TH-WARD-ROTATE — WARD 보유 적 정확히 2 (gashadokuro + hannya)"
	)


# ─────────────── Phase 5-1: T3-MIMIC ───────────────

# 플레이어 턴 동안 가한 데미지가 누적되어 MIMIC 인텐트 발동 시 비율로 반사
func test_mimic_reflects_player_turn_damage() -> void:
	print("[TestEnemyMechanics] test_mimic_reflects_player_turn_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	# MIMIC 50% 인텐트만 가진 적
	var mimic := _make_intent(IntentRes.ActionType.MIMIC, 50, IntentRes.TargetType.LOWEST_HP)
	var enemy := EnemyRes.new()
	enemy.max_hp = 300
	enemy.intent_pattern = [mimic]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	# 플레이어 턴: 적에게 100 데미지 가함
	bm._deal_damage_to_enemy(0, 100)
	_assert(bm._player_damage_this_turn == 100, "_player_damage_this_turn 100 누적")
	bm.end_player_turn()  # 적 턴 — MIMIC 발동 → 100 × 0.5 = 50 데미지
	_assert(bm.team_mgr.get_current_hp("napoleon") == 150, "MIMIC 50% → napoleon HP 200 - 50 = 150")


# 플레이어가 데미지 없이 턴 종료하면 MIMIC도 0 데미지
func test_mimic_no_damage_when_no_player_damage() -> void:
	print("[TestEnemyMechanics] test_mimic_no_damage_when_no_player_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var mimic := _make_intent(IntentRes.ActionType.MIMIC, 50, IntentRes.TargetType.LOWEST_HP)
	var enemy := EnemyRes.new()
	enemy.max_hp = 300
	enemy.intent_pattern = [mimic]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	# 데미지 없이 턴 종료
	bm.end_player_turn()
	_assert(bm.team_mgr.get_current_hp("napoleon") == 200, "MIMIC — 데미지 없음 → 영웅 HP 불변")


# _player_damage_this_turn 은 매 플레이어 턴 시작 시 리셋
func test_mimic_resets_on_player_turn_start() -> void:
	print("[TestEnemyMechanics] test_mimic_resets_on_player_turn_start")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 200))
	var dummy := _make_intent(IntentRes.ActionType.PREPARE, 0)
	var enemy := EnemyRes.new()
	enemy.max_hp = 300
	enemy.intent_pattern = [dummy]
	enemy.signatures_enabled = false
	bm.setup_battle([enemy])
	bm.start_player_turn()
	bm._deal_damage_to_enemy(0, 80)
	_assert(bm._player_damage_this_turn == 80, "1턴 차 80 누적")
	bm.end_player_turn()  # 적 턴
	bm.start_player_turn()  # 다음 플레이어 턴 시작
	_assert(bm._player_damage_this_turn == 0, "다음 플레이어 턴 시작 시 0 리셋")
