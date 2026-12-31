# tests/test_battle_manager.gd
class_name TestBattleManager
extends RefCounted

const BattleManagerClass = preload("res://autoload/battle_manager.gd")
const TeamManagerClass = preload("res://autoload/team_manager.gd")
const DeckManagerClass = preload("res://autoload/deck_manager.gd")
const EffectRes = preload("res://resources/effect_resource.gd")
const CardRes = preload("res://resources/card_resource.gd")
const HeroRes = preload("res://resources/hero_resource.gd")
const EnemyRes = preload("res://resources/enemy_resource.gd")
const IntentRes = preload("res://resources/intent_resource.gd")

var passed: int = 0
var failed: int = 0
var _to_free: Array = []


func run_all() -> Dictionary:
	test_setup_battle()
	test_play_card_damage()
	test_play_card_block()
	test_block_absorbs_damage()
	test_block_persists_on_player_turn()
	test_weak_reduces_damage()
	test_vulnerable_increases_damage()
	test_poison_tick_enemy()
	test_poison_tick_hero()
	test_enemy_turn_attacks_hero()
	test_enemy_intent_advances()
	test_win_condition()
	test_lose_condition()
	test_enemy_all_attack_hits_all_heroes()
	test_hero_damaged_emitted_with_zero_when_fully_blocked()
	test_enemy_damaged_emitted_with_zero_when_fully_blocked()
	test_harpy_special_removes_from_deck()
	test_charm_converts_to_enthrall_at_3()
	test_dead_hero_card_has_no_effect()
	test_get_hero_status_empty_by_default()
	test_get_enemy_status_after_apply()
	test_conditional_dmg_checks_owner_morale()
	test_morale_changed_signal_emitted()
	test_morale_changed_emitted_on_consume_success()
	test_morale_changed_not_emitted_on_consume_fail()
	test_cost_next_reduces_next_card_cost()
	test_enthrall_attacks_other_enemy()
	test_synergy_napoleon_yisunsin()
	test_synergy_yisunsin_cleopatra()
	test_synergy_napoleon_cleopatra()
	test_synergy_napoleon_cleopatra_no_morale()
	test_has_synergy_bonus()
	test_enemy_status_decrements_on_enemy_turn()
	test_hero_status_decrements_on_player_turn()
	test_synergy_joan_napoleon_heal_all()
	test_synergy_joan_napoleon_not_present()
	test_synergy_genghis_cleopatra_dmg_all()
	test_synergy_genghis_cleopatra_not_present()
	test_synergy_musashi_yisunsin_duel()
	test_synergy_musashi_yisunsin_not_present()
	test_synergy_joan_yi()
	test_synergy_joan_yi_not_present()
	test_synergy_joan_cleopatra()
	test_synergy_joan_cleopatra_not_present()
	test_on_enthrall_strength_trigger()
	test_draw_per_enthrall_fires()
	test_damage_per_charmed_enemy()
	test_on_enthrall_trigger_enemy_turn()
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


func _make_enemy(hp: int, intents: Array) -> Resource:
	var e := EnemyRes.new()
	e.max_hp = hp
	e.intent_pattern = intents
	return e


func _make_intent(action_type: int, value: int, target: int) -> Resource:
	var i := IntentRes.new()
	i.action_type = action_type
	i.value = value
	i.target = target
	return i


func _make_card(owner_id: String, cost: int, effects: Array) -> Resource:
	var c := CardRes.new()
	c.owner_id = owner_id
	c.cost = cost
	c.effects = effects
	return c


func _make_effect(effect_type: int, value: int, target: String) -> Resource:
	var e := EffectRes.new()
	e.effect_type = effect_type
	e.value = value
	e.target = target
	return e


func test_setup_battle() -> void:
	print("[TestBattleManager] test_setup_battle")
	var bm := _make_bm()
	var enemy := _make_enemy(30, [])
	bm.setup_battle([enemy])
	_assert(bm.get_enemy_hp(0) == 30, "적 HP == max_hp(30)")
	_assert(bm.is_enemy_alive(0), "셋업 후 적 생존")
	_assert(bm.is_battle_active, "배틀 활성")
	_assert(bm.get_enemy_block(0) == 0, "초기 블록 0")


func test_play_card_damage() -> void:
	print("[TestBattleManager] test_play_card_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])

	var effect := _make_effect(EffectRes.EffectType.DAMAGE, 10, "SINGLE")
	var card := _make_card("napoleon", 1, [effect])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	bm.is_player_turn = true

	var result := bm.play_card(card, 0)
	_assert(result, "카드 플레이 성공 반환")
	_assert(bm.get_enemy_hp(0) == 20, "피해 10 적용 → HP 30 → 20")


func test_play_card_block() -> void:
	print("[TestBattleManager] test_play_card_block")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])

	var effect := _make_effect(EffectRes.EffectType.BLOCK, 8, "SELF")
	var card := _make_card("napoleon", 1, [effect])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	bm.is_player_turn = true

	bm.play_card(card, 0)
	_assert(bm._hero_block.get("napoleon", 0) == 8, "블록 8 추가")


func test_block_absorbs_damage() -> void:
	print("[TestBattleManager] test_block_absorbs_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])
	bm._hero_block["napoleon"] = 10

	bm._deal_damage_to_hero("napoleon", 15)
	_assert(bm._hero_block.get("napoleon", -1) == 0, "블록 10 전부 소진")
	_assert(bm.team_mgr.get_current_hp("napoleon") == 65, "HP 70 → 65 (블록 10 흡수, 나머지 5 피해)")


func test_block_persists_on_player_turn() -> void:
	print("[TestBattleManager] test_block_persists_on_player_turn")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])
	bm._hero_block["napoleon"] = 5
	bm.is_battle_active = true

	bm.start_player_turn()
	_assert(bm._hero_block.get("napoleon", -1) == 5, "턴 시작 시 블록 유지 (리셋 안 함)")


func test_weak_reduces_damage() -> void:
	print("[TestBattleManager] test_weak_reduces_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])
	bm._hero_status["napoleon"] = {"weak": 1}

	var effect := _make_effect(EffectRes.EffectType.DAMAGE, 10, "SINGLE")
	var card := _make_card("napoleon", 1, [effect])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	bm.is_player_turn = true

	bm.play_card(card, 0)
	_assert(bm.get_enemy_hp(0) == 23, "약화 적용 → 피해 10 → 7 (HP 30 → 23)")


func test_vulnerable_increases_damage() -> void:
	print("[TestBattleManager] test_vulnerable_increases_damage")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])
	bm._enemy_status[0]["vulnerable"] = 1

	var effect := _make_effect(EffectRes.EffectType.DAMAGE, 10, "SINGLE")
	var card := _make_card("napoleon", 1, [effect])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	bm.is_player_turn = true

	bm.play_card(card, 0)
	_assert(bm.get_enemy_hp(0) == 15, "취약 적용 → 피해 10 → 15 (HP 30 → 15)")


func test_poison_tick_enemy() -> void:
	print("[TestBattleManager] test_poison_tick_enemy")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	var intent := _make_intent(IntentRes.ActionType.BUFF, 5, IntentRes.TargetType.RANDOM)
	var enemy := _make_enemy(200, [intent])
	bm.setup_battle([enemy])
	bm._enemy_status[0]["poison_dmg"] = 3
	bm._enemy_status[0]["poison_dur"] = 3

	# 현재 시스템은 적 자신의 턴 시작에 독이 1회 틱한다.
	bm._tick_enemy_poison(0)
	_assert(bm.get_enemy_hp(0) == 197, "독 3dmg 틱 → HP 200 → 197")
	_assert(bm._enemy_status[0].get("poison_dur", -1) == 2, "독 지속 3 → 2")


func test_poison_tick_hero() -> void:
	print("[TestBattleManager] test_poison_tick_hero")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])
	bm._hero_status["napoleon"] = {"poison_dmg": 4, "poison_dur": 3}
	bm.is_battle_active = true

	# 현재 시스템은 해당 영웅 차례 시작에 독이 1회 틱한다.
	bm._tick_hero_poison("napoleon")
	_assert(bm.team_mgr.get_current_hp("napoleon") == 66, "독 4dmg 틱 → HP 70 → 66")
	_assert(bm._hero_status["napoleon"].get("poison_dur", -1) == 2, "독 지속 3 → 2")


func test_enemy_turn_attacks_hero() -> void:
	print("[TestBattleManager] test_enemy_turn_attacks_hero")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 6, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(30, [intent])])

	bm._execute_enemy_turn()
	_assert(bm.team_mgr.get_current_hp("napoleon") == 64, "적 공격 6 → HP 70 → 64")


func test_enemy_intent_advances() -> void:
	print("[TestBattleManager] test_enemy_intent_advances")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	var intent0 := _make_intent(IntentRes.ActionType.ATTACK, 5, IntentRes.TargetType.RANDOM)
	var intent1 := _make_intent(IntentRes.ActionType.BUFF, 8, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(30, [intent0, intent1])])

	_assert(bm._enemy_intent_index[0] == 0, "초기 인덱스 0")
	bm._execute_enemy_turn()
	_assert(bm._enemy_intent_index[0] == 1, "1회 후 인덱스 1")
	bm._execute_enemy_turn()
	_assert(bm._enemy_intent_index[0] == 0, "2회 후 인덱스 0 (순환)")


func test_win_condition() -> void:
	print("[TestBattleManager] test_win_condition")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(10, [])])

	var signal_received := {"won": false}
	bm.battle_won.connect(func():
		signal_received["won"] = true
	)

	bm._deal_damage_to_enemy(0, 10)
	_assert(signal_received["won"], "모든 적 처치 → battle_won 발동")
	_assert(not bm.is_battle_active, "배틀 비활성")


func test_lose_condition() -> void:
	print("[TestBattleManager] test_lose_condition")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 10))
	bm.setup_battle([_make_enemy(30, [])])

	var signal_received := {"lost": false}
	bm.battle_lost.connect(func():
		signal_received["lost"] = true
	)

	bm._deal_damage_to_hero("napoleon", 10)
	_assert(signal_received["lost"], "모든 영웅 사망 → battle_lost 발동")
	_assert(not bm.is_battle_active, "배틀 비활성")


func test_enemy_all_attack_hits_all_heroes() -> void:
	print("[TestBattleManager] test_enemy_all_attack_hits_all_heroes")
	var bm := _make_bm()
	var hero1 := _make_hero("napoleon", 70)
	var hero2 := _make_hero("cleopatra", 60)
	bm.team_mgr.add_hero(hero1)
	bm.team_mgr.add_hero(hero2)
	# ALL 공격 인텐트 생성
	var intent := IntentRes.new()
	intent.action_type = IntentRes.ActionType.ATTACK
	intent.value = 10
	intent.target = IntentRes.TargetType.ALL
	var enemy := _make_enemy(30, [intent])
	bm.setup_battle([enemy])
	bm._execute_enemy_turn()  # 적 차례 직접 실행 (영구 큐 의존 제거)
	_assert(bm.team_mgr.get_current_hp("napoleon") == 60, "ALL 공격 → napoleon HP 70→60")
	_assert(bm.team_mgr.get_current_hp("cleopatra") == 50, "ALL 공격 → cleopatra HP 60→50")


func test_hero_damaged_emitted_with_zero_when_fully_blocked() -> void:
	print("[TestBattleManager] test_hero_damaged_emitted_with_zero_when_fully_blocked")
	var bm := _make_bm()
	var hero := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(hero)
	bm.setup_battle([_make_enemy(30, [])])
	bm.start_player_turn()

	bm._hero_block["napoleon"] = 10

	var damage_emitted: Array = []
	bm.hero_damaged.connect(func(_id, amt, _dtype, _is_crit): damage_emitted.append(amt))

	bm._deal_damage_to_hero("napoleon", 10)
	_assert(damage_emitted.size() == 1, "블록 완전 흡수 시에도 hero_damaged 발화")
	_assert(damage_emitted[0] == 0, "amount == 0 으로 발화")
	_assert(bm.team_mgr.get_current_hp("napoleon") == 70, "HP 변화 없음")


func test_enemy_damaged_emitted_with_zero_when_fully_blocked() -> void:
	print("[TestBattleManager] test_enemy_damaged_emitted_with_zero_when_fully_blocked")
	var bm := _make_bm()
	var hero := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(hero)
	bm.setup_battle([_make_enemy(30, [])])
	bm.start_player_turn()

	bm._enemy_block[0] = 10

	var damage_emitted: Array = []
	bm.enemy_damaged.connect(func(_idx, amt, _dtype, _is_crit): damage_emitted.append(amt))

	bm._deal_damage_to_enemy(0, 10)
	_assert(damage_emitted.size() == 1, "블록 완전 흡수 시에도 enemy_damaged 발화")
	_assert(damage_emitted[0] == 0, "amount == 0 으로 발화")
	_assert(bm.get_enemy_hp(0) == 30, "적 HP 변화 없음")


func test_harpy_special_removes_from_deck() -> void:
	print("[TestBattleManager] test_harpy_special_removes_from_deck")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	# 덱에 카드 3장 추가
	for i in range(3):
		var c := _make_card("napoleon", 1, [])
		bm.deck_mgr.draw_pile.append(c)
	var intent := _make_intent(IntentRes.ActionType.SPECIAL, 1, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(30, [intent])])
	bm.start_player_turn()
	bm.end_player_turn()  # 적 턴 실행
	_assert(bm.deck_mgr.get_full_deck().size() == 2, "SPECIAL → 덱에서 카드 1장 영구 제거 (3→2)")


func test_charm_converts_to_enthrall_at_3() -> void:
	print("[TestBattleManager] test_charm_converts_to_enthrall_at_3")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 10, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(30, [intent])])
	bm._enemy_status[0]["charm"] = 100  # 임계치 100 기준 (구: 3)
	bm.start_player_turn()
	bm.end_player_turn()  # charm 100 → enthrall 전환, 다른 적 없어 공격 스킵
	_assert(bm.team_mgr.get_current_hp("napoleon") == 70, "홀림 턴: 다른 적 없어 영웅 HP 불변")
	_assert(bm._enemy_status[0].get("charm", -1) == 0, "charm 스택 → 0 초기화")


func test_dead_hero_card_has_no_effect() -> void:
	print("[TestBattleManager] test_dead_hero_card_has_no_effect")
	var bm := _make_bm()
	var napoleon := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(napoleon)
	var enemy := _make_enemy(30, [])
	bm.setup_battle([enemy])
	bm.start_player_turn()

	# 나폴레옹을 사망 처리
	bm.team_mgr._hero_hp["napoleon"] = 0
	bm.team_mgr._hero_alive["napoleon"] = false

	# 사망 영웅 카드로 공격 시도
	var dmg_eff := _make_effect(EffectRes.EffectType.DAMAGE, 10, "SINGLE")
	var card := _make_card("napoleon", 0, [dmg_eff])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	bm.play_card(card, 0)

	_assert(bm.get_enemy_hp(0) == 30, "사망 영웅 카드 사용 시 효과 없음 → 적 HP 불변")


func test_get_hero_status_empty_by_default() -> void:
	print("[TestBattleManager] test_get_hero_status_empty_by_default")
	var bm := BattleManagerClass.new()
	_to_free.append(bm)
	var status: Dictionary = bm.get_hero_status("napoleon")
	_assert(status.is_empty(), "영웅 상태 기본값 빈 딕셔너리")


func test_get_enemy_status_after_apply() -> void:
	print("[TestBattleManager] test_get_enemy_status_after_apply")
	var EnemyRes: GDScript = load("res://resources/enemy_resource.gd")
	var bm := BattleManagerClass.new()
	_to_free.append(bm)
	var enemy: Variant = EnemyRes.new()
	enemy.enemy_name = "테스트적"
	enemy.max_hp = 30
	bm.setup_battle([enemy])
	bm._apply_status_to_enemy(0, "poison", 3)
	var status: Dictionary = bm.get_enemy_status(0)
	_assert(status.get("poison_dmg", 0) == 3, "적 상태 poison_dmg 3 조회")
	var empty: Dictionary = bm.get_enemy_status(99)
	_assert(empty.is_empty(), "범위 밖 인덱스 빈 딕셔너리")


func test_conditional_dmg_checks_owner_morale() -> void:
	print("[TestBattleManager] test_conditional_dmg_checks_owner_morale")
	var bm := _make_bm()
	var hero := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(hero)
	var enemy := _make_enemy(100, [])
	bm.setup_battle([enemy])
	bm.start_player_turn()

	var card_no_morale := CardRes.new()
	card_no_morale.card_name = "보로디노 포격"
	card_no_morale.owner_id = "napoleon"
	card_no_morale.cost = 0
	var eff_cond := EffectRes.new()
	eff_cond.effect_type = EffectRes.EffectType.CONDITIONAL_DMG
	eff_cond.value = 14
	eff_cond.bonus_value = 20
	eff_cond.status_type = "morale"
	eff_cond.target = "SINGLE"
	card_no_morale.effects = [eff_cond]
	bm._apply_card_effects(card_no_morale, 0)
	_assert(bm.get_enemy_hp(0) == 86, "사기 0 → 14 피해 (100-14=86)")

	bm._hero_status["napoleon"] = {"morale": 1}
	bm._apply_card_effects(card_no_morale, 0)
	_assert(bm.get_enemy_hp(0) == 66, "사기 1 → 20 피해 (86-20=66)")


func test_morale_changed_signal_emitted() -> void:
	print("[TestBattleManager] test_morale_changed_signal_emitted")
	var bm := _make_bm()
	var hero := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(hero)
	bm.setup_battle([_make_enemy(30, [])])
	bm.start_player_turn()

	var signals_received: Array = []
	bm.morale_changed.connect(func(hid, val): signals_received.append([hid, val]))

	var card := CardRes.new()
	card.card_name = "gain_morale_test"
	card.owner_id = "napoleon"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.GAIN_MORALE
	eff.value = 2
	card.effects = [eff]
	bm._apply_card_effects(card, -1)

	_assert(signals_received.size() == 1, "morale_changed 시그널 1회 발화")
	_assert(signals_received[0][0] == "napoleon", "hero_id = napoleon")
	_assert(signals_received[0][1] == 2, "new morale value = 2")


func test_morale_changed_emitted_on_consume_success() -> void:
	print("[TestBattleManager] test_morale_changed_emitted_on_consume_success")
	var bm := _make_bm()
	var hero := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(hero)
	bm.setup_battle([_make_enemy(30, [])])
	bm.start_player_turn()
	bm._hero_status["napoleon"] = {"morale": 3}

	var signals_received: Array = []
	bm.morale_changed.connect(func(hid, val): signals_received.append([hid, val]))

	var card := CardRes.new()
	card.card_name = "consume_test"
	card.owner_id = "napoleon"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.CONSUME_MORALE
	eff.value = 3
	eff.bonus_value = 10
	card.effects = [eff]
	bm._apply_card_effects(card, 0)

	_assert(signals_received.size() == 1, "소비 성공 시 morale_changed 1회 발화")
	_assert(signals_received[0][1] == 0, "소비 후 사기 = 0")


func test_morale_changed_not_emitted_on_consume_fail() -> void:
	print("[TestBattleManager] test_morale_changed_not_emitted_on_consume_fail")
	var bm := _make_bm()
	var hero := _make_hero("napoleon", 70)
	bm.team_mgr.add_hero(hero)
	bm.setup_battle([_make_enemy(30, [])])
	bm.start_player_turn()
	bm._hero_status["napoleon"] = {"morale": 1}

	var signals_received: Array = []
	bm.morale_changed.connect(func(hid, val): signals_received.append([hid, val]))

	var card := CardRes.new()
	card.card_name = "consume_fail_test"
	card.owner_id = "napoleon"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.CONSUME_MORALE
	eff.value = 3
	eff.bonus_value = 10
	card.effects = [eff]
	bm._apply_card_effects(card, 0)

	_assert(signals_received.is_empty(), "사기 부족 시 morale_changed 미발화")


func test_cost_next_reduces_next_card_cost() -> void:
	print("[TestBattleManager] test_cost_next_reduces_next_card_cost")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	bm.setup_battle([_make_enemy(30, [])])
	bm.start_player_turn()

	var card_cn := CardRes.new()
	card_cn.card_name = "cost_next_card"
	card_cn.owner_id = "napoleon"
	card_cn.cost = 0
	var eff_cn := EffectRes.new()
	eff_cn.effect_type = EffectRes.EffectType.COST_NEXT
	eff_cn.value = 1
	card_cn.effects = [eff_cn]
	bm.deck_mgr.hand.append(card_cn)
	bm.play_card(card_cn, -1)
	_assert(bm.deck_mgr.pending_cost_reduction == 1, "COST_NEXT 사용 후 pending_cost_reduction == 1")


func test_enthrall_attacks_other_enemy() -> void:
	print("[TestBattleManager] test_enthrall_attacks_other_enemy")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 70))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 10, IntentRes.TargetType.RANDOM)
	var enemy0 := _make_enemy(50, [intent])
	var enemy1 := _make_enemy(50, [intent])
	bm.setup_battle([enemy0, enemy1])
	bm._enemy_status[0]["enthrall"] = 1  # 홀림 1턴 직접 부여
	bm.start_player_turn()
	bm.end_player_turn()

	var napoleon_hp: int = bm.team_mgr.get_current_hp("napoleon")
	var enemy1_hp: int = bm.get_enemy_hp(1)
	_assert(napoleon_hp == 60, "enemy1이 napoleon 공격 → HP 70-10=60")
	_assert(enemy1_hp == 40, "홀림된 enemy0가 enemy1 공격 → enemy1 HP 50-10=40")
	_assert(bm._enemy_status[0].get("enthrall", -1) == 0, "홀림 스택 1→0 소모")


func test_synergy_napoleon_yisunsin() -> void:
	print("[TestBattleManager] test_synergy_napoleon_yisunsin")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 50))
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 50))
	bm.setup_battle([_make_enemy(50, [])])
	bm.start_player_turn()

	var card: Variant = CardRes.new()
	card.card_name = "사기_부여_테스트"
	card.owner_id = "napoleon"
	card.cost = 0
	var eff: Variant = EffectRes.new()
	eff.effect_type = EffectRes.EffectType.GAIN_MORALE
	eff.value = 1
	card.effects = [eff]
	bm.deck_mgr.hand.append(card)

	bm.play_card(card, -1)
	_assert(bm.get_hero_block("yi_sun_sin") == 5,
		"철벽 진군: 나폴레옹 GAIN_MORALE 1 → 이순신 BLOCK +5 (사기×5)")
	_assert(bm.get_hero_block("napoleon") == 5,
		"철벽 진군: 아군 전원 적용 — 나폴레옹 BLOCK +5")


func test_synergy_yisunsin_cleopatra() -> void:
	print("[TestBattleManager] test_synergy_yisunsin_cleopatra")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 1000))
	bm.team_mgr.add_hero(_make_hero("cleopatra", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._deal_damage_to_hero("yi_sun_sin", 10, "", false, 0)
	_assert(bm._enemy_status[0].get("poison_dmg", 0) == 30,
		"독침 반격: 파티원 피격 → 공격한 적 poison_dmg +30")


func test_synergy_napoleon_cleopatra() -> void:
	print("[TestBattleManager] test_synergy_napoleon_cleopatra")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 1000))
	bm.team_mgr.add_hero(_make_hero("cleopatra", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._hero_status["napoleon"] = {"tokens": 1}
	bm._phase_hero_pre("napoleon")
	_assert(bm._enemy_status[0].get("charm", 0) == 3,
		"혼란의 돌격: 나폴레옹 병사 공격 → 적 charm +3")


func test_synergy_napoleon_cleopatra_no_morale() -> void:
	print("[TestBattleManager] test_synergy_napoleon_cleopatra_no_morale")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._hero_status["napoleon"] = {"tokens": 1}
	bm._phase_hero_pre("napoleon")
	_assert(bm._enemy_status[0].get("charm", 0) == 0,
		"혼란의 돌격: 클레오파트라 없으면 charm 미부여")


func test_has_synergy_bonus() -> void:
	print("[TestBattleManager] test_has_synergy_bonus")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 50))
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 50))
	bm.setup_battle([_make_enemy(30, [])])

	var card: Variant = CardRes.new()
	card.owner_id = "napoleon"
	card.cost = 0
	var eff: Variant = EffectRes.new()
	eff.effect_type = EffectRes.EffectType.GAIN_MORALE
	eff.value = 2
	card.effects = [eff]
	_assert(bm.has_synergy_bonus(card) == true,
		"napoleon GAIN_MORALE + yi_sun_sin 생존 → true")

	bm.team_mgr.clear()
	bm.team_mgr.add_hero(_make_hero("napoleon", 50))
	_assert(bm.has_synergy_bonus(card) == false,
		"napoleon GAIN_MORALE 혼자 → false")


func test_enemy_status_decrements_on_enemy_turn() -> void:
	print("[TestBattleManager] test_enemy_status_decrements_on_enemy_turn")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 1000))
	var intent := _make_intent(IntentRes.ActionType.BUFF, 0, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(500, [intent])])
	bm._enemy_status[0]["weak"] = 2
	bm._enemy_status[0]["vulnerable"] = 3
	bm._execute_enemy_turn()
	_assert(bm._enemy_status[0].get("weak", -1) == 1, "적 weak 2 → 1 (적 턴마다 감소)")
	_assert(bm._enemy_status[0].get("vulnerable", -1) == 2, "적 vulnerable 3 → 2 (적 턴마다 감소)")


func test_hero_status_decrements_on_player_turn() -> void:
	print("[TestBattleManager] test_hero_status_decrements_on_player_turn")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("napoleon", 1000))
	bm.setup_battle([_make_enemy(30, [])])
	bm._hero_status["napoleon"] = {"weak": 2, "vulnerable": 1}
	bm.is_battle_active = true
	bm.start_player_turn()
	# 영웅 status 감소는 플레이어 턴 종료 시(_phase_player_post)에 일어남 — 적 status 감소(_execute_enemy_turn)와 대칭
	bm.end_player_turn()
	_assert(bm._hero_status["napoleon"].get("weak", -1) == 1, "영웅 weak 2 → 1 (플레이어 턴 종료 시 감소)")
	_assert(bm._hero_status["napoleon"].get("vulnerable", -1) == 0, "영웅 vulnerable 1 → 0")


func test_synergy_joan_napoleon_heal_all() -> void:
	print("[TestBattleManager] test_synergy_joan_napoleon_heal_all")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("joan_of_arc", 1000))
	bm.team_mgr.add_hero(_make_hero("napoleon", 1000))
	bm.setup_battle([_make_enemy(100, [])])
	bm.start_player_turn()
	bm._current_actor_id = "hero:joan_of_arc"
	bm.team_mgr.take_damage("joan_of_arc", 300)
	var card := CardRes.new()
	card.card_name = "성가_테스트"
	card.owner_id = "joan_of_arc"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.HEAL_ALL
	eff.value = 60
	card.effects = [eff]
	bm.deck_mgr.hand.append(card)
	bm.play_card(card, -1)
	_assert(bm.team_mgr.get_current_hp("joan_of_arc") == 760 and bm._hero_status.get(
			"napoleon", {}
	).get("morale", 0) == 1,
		"성전: 잔다르크 회복은 증폭 없이 760, 실제 회복이 있으면 나폴레옹 사기 +1")
	bm._apply_card_effects(card, -1)
	_assert(bm._hero_status.get("napoleon", {}).get("morale", 0) == 1,
		"성전: 나폴레옹 사기는 잔다르크 차례당 1회만")


func test_synergy_joan_napoleon_not_present() -> void:
	print("[TestBattleManager] test_synergy_joan_napoleon_not_present")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("joan_of_arc", 1000))
	bm.setup_battle([_make_enemy(100, [])])
	bm.start_player_turn()
	bm.team_mgr.take_damage("joan_of_arc", 300)
	var card := CardRes.new()
	card.card_name = "성가_나폴레옹없음"
	card.owner_id = "joan_of_arc"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.HEAL_ALL
	eff.value = 60
	card.effects = [eff]
	bm.deck_mgr.hand.append(card)
	bm.play_card(card, -1)
	_assert(bm.team_mgr.get_current_hp("joan_of_arc") == 760,
		"성전: 나폴레옹 없으면 힐 증폭 없음 (잔다르크 700→760)")


func test_synergy_genghis_cleopatra_dmg_all() -> void:
	print("[TestBattleManager] test_synergy_genghis_cleopatra_dmg_all")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("genghis_khan", 1000))
	bm.team_mgr.add_hero(_make_hero("cleopatra", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._hero_status["genghis_khan"] = {"tokens": 1}
	bm._phase_hero_pre("genghis_khan")
	_assert(bm._enemy_status[0].get("poison_dmg", 0) == 5,
		"약탈과 독: 칭기즈칸 병사 공격 → 적 poison_dmg +5")


func test_synergy_genghis_cleopatra_not_present() -> void:
	print("[TestBattleManager] test_synergy_genghis_cleopatra_not_present")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("genghis_khan", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._hero_status["genghis_khan"] = {"tokens": 1}
	bm._phase_hero_pre("genghis_khan")
	_assert(bm._enemy_status[0].get("poison_dmg", 0) == 0,
		"약탈과 독: 클레오파트라 없으면 poison 미부여")


func test_synergy_musashi_yisunsin_duel() -> void:
	print("[TestBattleManager] test_synergy_musashi_yisunsin_duel")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("musashi", 1000))
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	var card := CardRes.new()
	card.card_name = "공격_테스트"
	card.owner_id = "musashi"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.DAMAGE
	eff.value = 30
	eff.base_value = 30
	eff.target = "SINGLE"
	card.effects = [eff]
	bm.deck_mgr.hand.append(card)
	bm.play_card(card, 0)
	var m_spd: int = bm._sum_speed_instances(
			bm._hero_status.get("musashi", {}).get("speed_bonus", [])
	)
	var y_spd: int = bm._sum_speed_instances(
			bm._hero_status.get("yi_sun_sin", {}).get("speed_bonus", [])
	)
	_assert(m_spd == 0 and y_spd == 0,
		"검사의 약속: 이순신에게 방어가 없으면 무사시 공격으로 속도가 오르지 않음")


func test_synergy_musashi_yisunsin_not_present() -> void:
	print("[TestBattleManager] test_synergy_musashi_yisunsin_not_present")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("musashi", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	var card := CardRes.new()
	card.card_name = "공격_이순신없음"
	card.owner_id = "musashi"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.DAMAGE
	eff.value = 30
	eff.base_value = 30
	eff.target = "SINGLE"
	card.effects = [eff]
	bm.deck_mgr.hand.append(card)
	bm.play_card(card, 0)
	var m_spd: int = bm._sum_speed_instances(
			bm._hero_status.get("musashi", {}).get("speed_bonus", [])
	)
	_assert(m_spd == 0,
		"검사의 약속: 이순신 없으면 속도 미부여")


func test_synergy_joan_yi() -> void:
	print("[TestBattleManager] test_synergy_joan_yi")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("joan_of_arc", 1000))
	bm.team_mgr.add_hero(_make_hero("yi_sun_sin", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._heal_hero_safe("joan_of_arc", 10)
	_assert(bm._hero_block.get("joan_of_arc", 0) == 30,
		"성녀의 방패: 힐 적용 → 대상 방어구 +30")


func test_synergy_joan_yi_not_present() -> void:
	print("[TestBattleManager] test_synergy_joan_yi_not_present")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("joan_of_arc", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm._heal_hero_safe("joan_of_arc", 10)
	_assert(bm._hero_block.get("joan_of_arc", 0) == 0,
		"성녀의 방패: 통제사 없으면 방어구 미부여")


func test_synergy_joan_cleopatra() -> void:
	print("[TestBattleManager] test_synergy_joan_cleopatra")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("joan_of_arc", 1000))
	bm.team_mgr.add_hero(_make_hero("cleopatra", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm.team_mgr.take_damage("joan_of_arc", 100)
	var card := CardRes.new()
	card.card_name = "독부여_테스트"
	card.owner_id = "cleopatra"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.APPLY_STATUS
	eff.status_type = "poison"
	eff.value = 10
	eff.target = "SINGLE"
	card.effects = [eff]
	bm._apply_synergy_bonus(card, 0)
	_assert(bm.team_mgr.get_current_hp("joan_of_arc") == 915,
		"성스러운 독: 클레오파트라 독 부여 → 아군 전체 회복 +15")


func test_synergy_joan_cleopatra_not_present() -> void:
	print("[TestBattleManager] test_synergy_joan_cleopatra_not_present")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("cleopatra", 1000))
	bm.setup_battle([_make_enemy(500, [])])
	bm.start_player_turn()
	bm.team_mgr.take_damage("cleopatra", 100)
	var card := CardRes.new()
	card.card_name = "독부여_잔다르크없음"
	card.owner_id = "cleopatra"
	card.cost = 0
	var eff := EffectRes.new()
	eff.effect_type = EffectRes.EffectType.APPLY_STATUS
	eff.status_type = "poison"
	eff.value = 10
	eff.target = "SINGLE"
	card.effects = [eff]
	bm._apply_synergy_bonus(card, 0)
	_assert(bm.team_mgr.get_current_hp("cleopatra") == 900,
		"성스러운 독: 잔다르크 없으면 회복 미부여")


func test_on_enthrall_strength_trigger() -> void:
	print("[TestBattleManager] test_on_enthrall_strength_trigger")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("cleopatra", 200))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 10, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(100, [intent])])
	bm.start_player_turn()
	# 뱀의 의식: power.on_enthrall_strength +1 등록
	bm._active_powers["power.on_enthrall_strength:cleopatra"] = {
		"value": 1, "owner_id": "cleopatra", "params": {}
	}
	# CHARM 100 부여 → 즉시 enthrall 전환 → on_enthrall 트리거 발동
	bm._apply_status_to_enemy(0, "charm", 100)
	var str_val: int = bm._active_powers.get("power.strength_player:cleopatra", {}).get("value", 0)
	_assert(str_val == 1, "on_enthrall_strength: enthrall 1회 발동 시 strength +1 등록")
	# 한 번 더 — charm 100 재부여 → enthrall 2회
	bm._apply_status_to_enemy(0, "charm", 100)
	str_val = bm._active_powers.get("power.strength_player:cleopatra", {}).get("value", 0)
	_assert(str_val == 2, "on_enthrall_strength: enthrall 누적 2회 → strength +2")


func test_draw_per_enthrall_fires() -> void:
	print("[TestBattleManager] test_draw_per_enthrall_fires")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("cleopatra", 200))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 10, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(100, [intent])])
	bm.start_player_turn()
	# deck에 더미 카드 충분히 추가
	for _i in range(5):
		bm.deck_mgr._heroes["cleopatra"]["draw"].append(_make_card("cleopatra", 0, []))
	# 클레오파트라의 입맞춤: CHARM 100 SINGLE + DRAW_PER_ENTHRALL 2
	var ea := EffectRes.new()
	ea.effect_type = EffectRes.EffectType.CHARM
	ea.value = 100
	ea.target = "SINGLE"
	var eb := EffectRes.new()
	eb.effect_type = EffectRes.EffectType.DRAW_PER_ENTHRALL
	eb.value = 2
	var card := _make_card("cleopatra", 0, [ea, eb])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	var drawn_before: int = bm._cards_drawn_this_turn
	bm.play_card(card, 0)
	# CHARM 100 → enthrall 발동 → DRAW_PER_ENTHRALL 2 → _cards_drawn_this_turn +2
	_assert(bm._cards_drawn_this_turn >= drawn_before + 2,
		"DRAW_PER_ENTHRALL: enthrall 발동 시 카드 2장 드로우 발생")


func test_damage_per_charmed_enemy() -> void:
	print("[TestBattleManager] test_damage_per_charmed_enemy")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("cleopatra", 200))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 5, IntentRes.TargetType.RANDOM)
	bm.setup_battle([
		_make_enemy(500, [intent]),
		_make_enemy(500, [intent]),
		_make_enemy(500, [intent]),
	])
	bm.start_player_turn()
	# 적 0,1번에 charm 50 부여 (미반함), 2번은 charm 0
	bm._enemy_status[0]["charm"] = 50
	bm._enemy_status[1]["charm"] = 50
	# 황금 왕좌: DAMAGE 0 ALL + DAMAGE_PER_CHARMED_ENEMY 20 ALL
	var ea := EffectRes.new()
	ea.effect_type = EffectRes.EffectType.DAMAGE
	ea.value = 0
	ea.target = "ALL"
	var eb := EffectRes.new()
	eb.effect_type = EffectRes.EffectType.DAMAGE_PER_CHARMED_ENEMY
	eb.value = 20
	eb.target = "ALL"
	var card := _make_card("cleopatra", 0, [ea, eb])
	bm.deck_mgr.hand.append(card)
	bm.deck_mgr.current_energy = 3
	bm.play_card(card, 0)
	# 매혹된 적 2마리 × 20 = 40 ALL dmg (모든 3마리에게)
	_assert(bm.get_enemy_hp(0) == 460, "DAMAGE_PER_CHARMED_ENEMY: 매혹 2마리×20=40 → 적0 HP 460")
	_assert(bm.get_enemy_hp(1) == 460, "DAMAGE_PER_CHARMED_ENEMY: 매혹 2마리×20=40 → 적1 HP 460")
	_assert(bm.get_enemy_hp(2) == 460, "DAMAGE_PER_CHARMED_ENEMY: ALL 대상 → 매혹 없는 적2도 40 피해")


func test_on_enthrall_trigger_enemy_turn() -> void:
	print("[TestBattleManager] test_on_enthrall_trigger_enemy_turn")
	var bm := _make_bm()
	bm.team_mgr.add_hero(_make_hero("cleopatra", 200))
	var intent := _make_intent(IntentRes.ActionType.ATTACK, 10, IntentRes.TargetType.RANDOM)
	bm.setup_battle([_make_enemy(100, [intent])])
	bm.start_player_turn()
	# 뱀의 의식 등록
	bm._active_powers["power.on_enthrall_strength:cleopatra"] = {
		"value": 1, "owner_id": "cleopatra", "params": {}
	}
	# charm 99 부여 (임계치 미달) → 적 턴 charm 평가에서 반함 안 됨
	bm._enemy_status[0]["charm"] = 99
	bm.end_player_turn()  # 적 턴: charm 99 < 100 → enthrall 미발동
	var str_val: int = bm._active_powers.get("power.strength_player:cleopatra", {}).get("value", 0)
	_assert(str_val == 0, "charm 99 < 임계치 100: 적 턴에 enthrall 미발동, strength 불변")
	# charm을 다시 100으로 올려서 적 턴에 enthrall 발동 확인
	bm.start_player_turn()
	bm._enemy_status[0]["charm"] = 100
	bm.end_player_turn()  # 적 턴: charm 100 >= 100 → enthrall + on_enthrall_strength 발동
	str_val = bm._active_powers.get("power.strength_player:cleopatra", {}).get("value", 0)
	_assert(str_val == 1, "charm 100 적 턴 도달: enthrall 발동 → strength +1")
