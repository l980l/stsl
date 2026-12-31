extends SceneTree
# 묶음 R(코드 리뷰 결함 수리) 검사: 카드 피해의 주인, 처치 수, 부활, 뱃삯 문구, 석화·버팀돌·천적·재생 표시, 퇴장 알림.
# 옛 수치(STSL_LEGACY_COMBAT=1)로 돌리면 가루다 표시 검사(R7)만 한다.
const GM := preload("res://autoload/game_manager.gd")
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const CombatScale := preload("res://resources/balance/combat_scale.gd")
const Packs := preload("res://resources/enemies/escort_packs.gd")
const Probe := preload("res://tests/fixtures/mech_probe.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const Buddhist := preload("res://resources/enemies/buddhist/buddhist_normals.gd")
const Japanese := preload("res://resources/enemies/japanese/japanese_normals.gd")
const Greek := preload("res://resources/enemies/greek/greek_normals.gd")
const GreekAct1 := preload("res://resources/enemies/greek/greek_act1.gd")
const Norse := preload("res://resources/enemies/norse/norse_normals.gd")
const NorseAct2 := preload("res://resources/enemies/norse/norse_act2.gd")
const E := Effect.EffectType
const A := Intent.ActionType

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _same(got: Variant, want: Variant, label: String) -> void:
	if got == want:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster R %s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_predator_preview()
	if CombatScale.enabled():
		await _test_card_source()
		_test_card_source_now()
		await _test_overlapping_cards()
		await _test_death_trigger()
		await _test_petrify_overlap()
		_test_petrify_others()
		_test_kill_count()
		_test_revive()
		_test_toll_line()
		_test_brace()
		_test_hydra_chip()
		_test_leave_notice()
	print("Monster R: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 ───

func _battle(enemies: Array, ids: Array = ["musashi"], hero_hp: int = 1000) -> Object:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for i in range(ids.size()):
		var hero := Hero.new()
		hero.hero_id = ids[i]
		hero.max_hp = hero_hp
		hero.speed = 100 - i  # 적은 영웅만큼 먼저, 적힌 순서대로 움직인다
		bm.team_mgr.add_hero(hero)
	bm.setup_battle(enemies)
	return bm


# 씬 트리에 붙여 연출 대기가 실제로 도는 전투. 첫 영웅의 차례까지 연다.
func _live(enemies: Array, ids: Array = ["musashi"]) -> Object:
	for enemy: Resource in enemies:
		enemy.speed = 1
	var bm: Variant = _battle(enemies, ids)
	root.add_child(bm)
	bm.start_player_turn()
	await _until(func() -> bool: return bm.is_player_turn)
	_same(bm.get_current_hero_id(), ids[0], "첫 차례")
	return bm


func _until(done: Callable) -> void:
	var start := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - start < 30000:  # 컴퓨터가 바쁘면 첫 화면 한 장에 몇 초가 걸린다
		await process_frame


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	if bm.is_inside_tree():
		root.remove_child(bm)
	bm.free()


func _dummy(hp: int = 1000, myth: String = "") -> Resource:
	var enemy := Enemy.new()
	enemy.enemy_name = "debug.dummy_enemy"
	enemy.max_hp = hp * 10
	enemy.mythology = myth
	var wait := Intent.new()
	wait.action_type = A.PREPARE
	enemy.intent_pattern = [wait]
	return enemy


func _quiet(enemy: Resource) -> Resource:
	enemy.signatures_enabled = false  # 결계 없이 장치만 본다
	return enemy


func _card(
		owner_id: String,
		type: int,
		kind: int,
		value: int,
		damage_type: String = "",
		status: String = ""
) -> Resource:
	var card := Card.new()
	card.card_name = "test"
	card.owner_id = owner_id
	card.card_type = type
	card.cost = 0
	var effect := Effect.new()
	effect.effect_type = kind
	effect.value = value
	effect.damage_type = damage_type
	effect.status_type = status
	effect.target = "SELF" if kind == E.BLOCK else "SINGLE"
	card.effects = [effect]
	return card


func _attack(damage_type: String = "slash", value: int = 5) -> Resource:
	return _card("musashi", Card.CardType.ATTACK, E.DAMAGE, value, damage_type)


func _skill() -> Resource:
	return _card("musashi", Card.CardType.SKILL, E.BLOCK, 0)


func _play(bm: Object, card: Resource, target: int = 0) -> void:
	bm.deck_mgr.get_hand(card.owner_id).append(card)
	_same(bm.play_card(card, target), true, "카드를 낸다")


func _turn(bm: Object, i: int = 0) -> void:
	bm._current_actor_id = "enemy:%d" % i
	bm._run_one_enemy_turn(i, true)
	bm._current_actor_id = ""


func _hp(bm: Object, id: String = "musashi") -> int:
	return bm.team_mgr.get_current_hp(id)


# ─── R1 카드 피해의 주인 ───

const PAIR := ["cleopatra", "joan_of_arc"]


func _burst() -> Resource:
	return _card("cleopatra", Card.CardType.SKILL, E.POISON_BURST, 100, "poison")


func _test_card_source() -> void:
	for early: bool in [false, true]:
		var when := " (차례를 %s)" % ("먼저 넘김" if early else "넘기지 않음")
		# 독 폭발: 피해 기록과 인과응보
		var bm: Variant = await _live([_dummy(20, "buddhist"), _dummy()], PAIR)
		bm._enemy_status[0]["poison_dmg"] = 20
		bm._enemy_status[0]["poison_dur"] = 9
		_play(bm, _burst())
		_same(
				[bm.mech_damage_total(0), bm._mech_source_hint, bm._mech_card_ctx],
				[{}, "", null],
				"연출을 기다리는 동안 표시를 켜 두지 않는다" + when
		)
		if early:
			bm.end_player_turn()
			_same(bm.get_current_hero_id(), "joan_of_arc", "차례가 넘어갔다")
			bm._deal_damage_to_enemy(1, 3, "slash")
			_same(bm.mech_damage_total(1), {"joan_of_arc": 3}, "기다리는 사이의 다른 피해는 지금 차례인 영웅의 것")
		await _until(func() -> bool: return not bm.is_enemy_alive(0))
		_same(bm.mech_damage_total(0), {"cleopatra": 20}, "독 폭발은 카드 주인의 피해" + when)
		_same([_hp(bm, "cleopatra"), _hp(bm, "joan_of_arc")], [995, 1000], "인과응보는 카드 주인에게" + when)
		_same([bm._mech_source_hint, bm._mech_card_ctx], ["", null], "표시가 남지 않는다" + when)
		_free(bm)
		# 독 걸기
		bm = await _live([_dummy()], PAIR)
		_play(bm, _card("cleopatra", Card.CardType.SKILL, E.APPLY_STATUS, 9, "", "poison"))
		if early:
			bm.end_player_turn()
		await _until(func() -> bool: return bm._enemy_status[0].get("poison_dmg", 0) > 0)
		_same(bm._mech_ledger[0].get("poison_owner", ""), "cleopatra", "독의 주인은 카드 주인" + when)
		_free(bm)
	# 적 차례에 들어가도 주인이 있다.
	var bm: Variant = await _live([_dummy()], PAIR)
	bm._enemy_status[0]["poison_dmg"] = 20
	bm._enemy_status[0]["poison_dur"] = 9
	_play(bm, _burst())
	bm._current_actor_id = "enemy:0"
	await _until(func() -> bool: return bm._enemy_hp[0] < 1000)
	_same(bm.mech_damage_total(0), {"cleopatra": 20}, "적 차례에 들어간 카드 피해")
	_free(bm)


# 무기가 닿기를 기다리는 동안 다른 카드를 내도 타수·가시·처치 수·명중 신호가 섞이지 않는다.
func _test_overlapping_cards() -> void:
	# 선풍참: 나중에 낸 공격은 세지 않는다.
	var bm: Variant = await _swinging([_dummy()])
	var chain := _attack("slash", 3)
	chain.effects[0].rule_id = "attack_chain_hits"
	chain.effects[0].rule_params = {"max_hits": 4}
	chain.effects[0].hit_count = 2
	_play(bm, chain)
	_play(bm, _attack())
	_same(bm._enemy_hp[0], bm._enemies[0].max_hp, "무기가 닿기 전에는 피해가 없다")
	await create_timer(0.6).timeout
	_same(bm.mech_damage_total(0), {"musashi": 11}, "선풍참 두 번과 베기 한 번")
	_play(bm, chain)
	await create_timer(0.6).timeout
	_same(bm.mech_damage_total(0), {"musashi": 23}, "먼저 낸 공격 둘은 선풍참의 타수를 늘린다")
	_free(bm)
	# 가시: 기다리는 동안 스킬을 내도 찔린다. 스킬 차례에는 찔리지 않는다.
	bm = await _swinging([_dummy()])
	bm._enemy_status[0]["thorns"] = 20
	_play(bm, _attack())
	_play(bm, _skill())
	await create_timer(0.6).timeout
	_same([_hp(bm), bm._thorns_attacker], [980, ""], "기다리던 공격도 가시에 찔린다")
	_free(bm)
	# 처치 수: 앞 카드의 처치는 뒤 카드의 것이 아니다.
	bm = await _swinging([_dummy(), _dummy()])
	bm._enemy_hp[0] = 5
	_play(bm, _attack("slash", 50))
	await create_timer(0.1).timeout
	_play(bm, _attack(), 1)
	await create_timer(0.6).timeout
	_same([bm.is_enemy_alive(0), bm._kills_this_card], [false, 0], "뒤 카드의 처치 수")
	_free(bm)
	# 명중 신호: 무기가 닿기 전에 온 신호는 다른 카드의 것이다.
	bm = await _swinging([_dummy()])
	_play(bm, _attack("fire"))
	await create_timer(0.1).timeout
	bm.vfx_impact_resolved.emit()
	await create_timer(0.1).timeout
	_same(bm.mech_damage_total(0), {}, "다른 카드의 명중 신호")
	await _until(func() -> bool: return not bm.mech_damage_total(0).is_empty())
	_same(bm.mech_damage_total(0), {"musashi": 5}, "제 연출이 끝나면 들어간다")
	_free(bm)


# 단말마는 연출을 기다린 뒤에도 들어간다. 그 밖의 행동은 기다리는 사이에 죽으면 취소된다.
func _test_death_trigger() -> void:
	var weaken := _intent(A.DEBUFF, 2, "weak")
	weaken.target = Intent.TargetType.ALL
	var dying := _dummy()
	dying.death_trigger = weaken
	var cheer := _dummy()
	cheer.death_trigger = _intent(A.BUFF_ALLY, 30, "strength")
	var bm: Variant = await _live([dying, cheer, _dummy()])
	bm._deal_damage_to_enemy(0, 9999)
	bm._deal_damage_to_enemy(1, 9999)
	await create_timer(2.5).timeout
	_same(
			[
				bm._hero_status.get("musashi", {}).get("weak", 0),
				bm._enemy_status[2].get("strength", 0),
			],
			[2, 3],
			"죽은 적의 단말마"
	)
	bm._execute_intent(2, _intent(A.DEBUFF, 1, "vulnerable"))
	bm._enemy_alive[2] = false
	await create_timer(2.5).timeout
	_same(bm._hero_status.get("musashi", {}).get("vulnerable", 0), 0, "기다리는 사이에 죽은 적의 보통 행동")
	_free(bm)


func _intent(action: int, value: int, status: String) -> Resource:
	var intent := Intent.new()
	intent.action_type = action
	intent.value = value
	intent.status_type = status
	return intent


# 화면 대신 무기가 0.3초 뒤에 닿는다고 알려 주는 전투
func _swinging(enemies: Array) -> Object:
	var bm: Variant = await _live(enemies)
	bm.card_vfx_charge_start.connect(
			func(_c: Resource, _t: int, _h: String) -> void: bm.motion_wait = 0.3
	)
	return bm


func _test_card_source_now() -> void:
	var bm: Variant = _battle([_dummy()], ["genghis_khan", "cleopatra"])
	bm.start_player_turn()
	var volley := _card("genghis_khan", Card.CardType.ATTACK, E.MULTI_HIT_RANDOM, 4, "slash")
	volley.effects[0].hit_count = 3
	_play(bm, volley)
	_same(bm.mech_damage_total(0), {"genghis_khan": 12}, "대기 없는 카드는 전과 같다")
	bm._fire_token("cleopatra", 0, 0)
	_same(bm._mech_ledger[0]["last"]["hero"], "cleopatra", "병사 피해는 병사 주인")
	_same([bm._mech_source_hint, bm._mech_card_ctx], ["", null], "표시가 남지 않는다")
	_free(bm)
	# 효과 도중 전투가 끝나도 다음 전투에 남지 않는다.
	bm = _battle([_dummy(5)])
	bm.start_player_turn()
	_play(bm, _attack())
	_same(
			[bm.is_battle_active, bm._mech_source_hint, bm._mech_card_ctx],
			[false, "", null],
			"전투를 끝낸 카드"
	)
	_free(bm)
	# 장치가 받는 사건에 카드가 실린다: 공격 카드는 그 카드, 병사·독·주인 없는 피해는 null.
	Probe.reset()
	var watched := _dummy()
	watched.mechanics.append({"id": Probe.ID})
	bm = _battle([watched])
	bm.start_player_turn()
	var hit := _attack()
	_play(bm, hit)
	_same(
			[Probe.last("enemy_incoming")["ev"]["card"], Probe.last("enemy_damaged")["ev"]["card"]],
			[hit, hit],
			"사건에 실린 카드"
	)
	bm._mech_card_ctx = hit
	bm._fire_token("musashi", 0, 0)
	_same(
			[
				Probe.last("enemy_incoming")["ev"]["card"],
				Probe.last("enemy_damaged")["ev"]["card"],
				bm._mech_card_ctx,
			],
			[null, null, hit],
			"카드가 시킨 병사 공격은 카드 피해가 아니다"
	)
	bm._enemy_status[0]["poison_dmg"] = 5
	bm._enemy_status[0]["poison_dur"] = 3
	bm._tick_enemy_poison(0)
	_same(Probe.last("enemy_damaged")["ev"]["card"], null, "독 피해")
	bm._hero_status["musashi"] = {"counter_pending": 1}
	bm._deal_damage_to_hero("musashi", 7, "slash", false, 0)
	_same([Probe.last("enemy_damaged")["ev"]["card"], bm._mech_card_ctx], [null, hit], "반사 피해")
	bm._mech_card_ctx = null
	bm._deal_damage_to_enemy(0, 5)
	_same(Probe.last("enemy_damaged")["ev"]["card"], null, "카드가 아닌 피해")
	_free(bm)
	Probe.reset()


# ─── R5 석화 ───

func _stone(bm: Object) -> int:
	return int(bm.mech_hero_state("musashi", "petrify_gaze").get("n", 0))


func _test_petrify_overlap() -> void:
	for second: Array in [["스킬", 1], ["공격", 2]]:
		for slow: String in ["explosive", "blunt"]:
			var bm: Variant = await _live([GreekAct1.medusa(null)])
			var full: int = bm._enemy_hp[0]
			var last: Resource = _skill() if second[0] == "스킬" else _attack()
			_play(bm, _attack(slow))
			_same(bm._enemy_hp[0], full, "첫 카드는 아직 닿지 않았다")
			_play(bm, last)
			var want: int = full - (5 if second[0] == "스킬" else 10)
			await _until(func() -> bool: return bm._enemy_hp[0] <= want)
			_same(
					[full - bm._enemy_hp[0], _stone(bm)],
					[full - want, second[1]],
					"%s 연출이 끝나기 전에 %s" % [slow, second[0]]
			)
			_free(bm)
	# 거울도 같은 카드를 본다.
	var bm: Variant = await _live([GreekAct1.medusa(null)])
	bm._gain_block("musashi", 5)
	_play(bm, _attack("explosive"))
	_play(bm, _skill())
	await _until(func() -> bool: return bm.mech_state(0, "petrify_gaze")["self"] > 0)
	_same([bm.mech_state(0, "petrify_gaze")["self"], _stone(bm)], [1, 0], "늦게 닿은 카드도 거울이 돌려준다")
	_free(bm)


func _test_petrify_others() -> void:
	var bm: Variant = _battle([GreekAct1.medusa(null)])
	bm.start_player_turn()
	_play(bm, _attack())
	_same(_stone(bm), 1, "바로 닿는 공격 카드")
	var twice := _attack()
	twice.effects[0].hit_count = 3
	_play(bm, twice)
	_same(_stone(bm), 2, "여러 번 치는 카드도 한 번")
	bm._fire_token("musashi", 0, 0)
	bm._apply_status_to_enemy(0, "poison", 3)
	bm._tick_enemy_poison(0)
	bm._hero_status["musashi"] = {"counter_pending": 1}
	bm._deal_damage_to_hero("musashi", 4, "slash", false, 0)
	var bash := _card("musashi", Card.CardType.SKILL, E.DAMAGE, 4, "slash")
	_play(bm, bash)
	_same(_stone(bm), 2, "병사·독·반사·스킬 피해로는 쌓이지 않는다")
	_free(bm)


# ─── R2 처치 수 ───

func _finish(bm: Object) -> int:
	var gm := GM.new()
	gm._test_bm_override = bm
	gm._test_tm_override = bm.team_mgr
	gm.enemies_killed_this_run = 4
	gm.complete_battle(true)
	var added: int = gm.enemies_killed_this_run - 4
	gm.free()
	return added


func _test_kill_count() -> void:
	var bm: Variant = _battle([Buddhist.hungry_ghost(null), Buddhist.hungry_ghost(null)])
	bm.mech_remove_enemy(0, "leave")
	bm.mech_remove_enemy(1, "leave")
	_same([bm.is_battle_active, _finish(bm)], [false, 0], "떠난 아귀 둘은 처치가 아니다")
	_free(bm)
	bm = _battle([_dummy(), _dummy()])
	bm._deal_damage_to_enemy(0, 9999)
	bm._deal_damage_to_enemy(1, 9999)
	_same(_finish(bm), 2, "보통 처치")
	_free(bm)
	bm = _battle([_quiet(Japanese.gashadokuro(null))])
	bm._deal_damage_to_enemy(0, bm._enemy_hp[0] - 2)
	_turn(bm)
	_same(bm._enemy_alive, [false, true, true], "가샤도쿠로가 갈라졌다")
	bm._deal_damage_to_enemy(1, 9999)
	bm._deal_damage_to_enemy(2, 9999)
	_same([bm.is_battle_active, _finish(bm)], [false, 2], "갈라진 본체는 빼고 무더기 둘")
	_free(bm)


# ─── R3 부활 ───

func _test_revive() -> void:
	var bm: Variant = _battle(
			[GreekAct1.medusa(null), Buddhist.hungry_ghost(null)], ["musashi", "napoleon"]
	)
	for id: String in ["musashi", "napoleon"]:
		bm.mech_hero_state(id, "hero_weakness")["fire"] = 3
		bm.mech_hero_state(id, "petrify_gaze")["n"] = 2
	_same(_tips(bm, "musashi"), ["mech.hero_weakness.tip", "mech.petrify_gaze.tip"], "부활 전 칩")
	bm.team_mgr.take_damage("musashi", 9999)
	var told: Array = []
	bm.mech_changed.connect(func(target: String) -> void: told.append(target))
	bm.team_mgr.revive("musashi", 500)
	_same([bm.mech_hero_state("musashi", "hero_weakness"), _stone(bm)], [{}, 0], "부활하면 약점과 석화가 풀린다")
	var chips: Array = bm.mech_hero_readouts("musashi")
	_same(
			[chips.size(), chips[0]["text"], told.has("musashi") or told.has("")],
			[1, "0/3", true],
			"칩도 처음으로 돌아가고 다시 그린다"
	)
	_same(
			[
				bm.mech_hero_state("napoleon", "hero_weakness"),
				bm.mech_hero_state("napoleon", "petrify_gaze")["n"],
			],
			[{"fire": 3}, 2],
			"다른 영웅의 상태는 그대로"
	)
	_free(bm)
	# 선고는 적 쪽에 있다: 쓰러진 대상의 선고는 사라지고, 남의 부활로는 풀리지 않는다.
	for dead: String in ["musashi", "napoleon"]:
		bm = _battle([NorseAct2.norn(null)], ["musashi", "napoleon"])
		bm.team_mgr.take_damage("napoleon", 1)
		_turn(bm)
		var doom: Dictionary = bm.mech_state(0, "doom")
		_same([doom["active"], doom["target"]], [true, "musashi"], "선고")
		bm._deal_damage_to_hero(dead, 99999)
		bm.team_mgr.revive(dead, 500)
		var marked: Array = _tips(bm, "musashi")
		_same(
				[doom["active"], marked, bm.mech_enemy_readouts(0).size()],
				[
					dead != "musashi",
					["mech.doom.hero_tip"] if dead != "musashi" else [],
					int(dead != "musashi"),
				],
				dead + " 부활 뒤 선고와 칩이 맞다"
		)
		_free(bm)


func _tips(bm: Object, id: String) -> Array:
	return bm.mech_hero_readouts(id).map(func(chip: Dictionary) -> String: return chip["tip_key"])


# ─── R4 뱃삯 문구 ───

func _test_toll_line() -> void:
	var tm: Variant = TM.new()
	var gm := GM.new()
	gm._test_tm_override = tm
	gm.last_battle_toll = 15
	gm.current_node_id = -1
	for k in range(200):  # 비밀방의 0번 보상(카드)이 나오는 씨앗
		seed(k)
		if randi() % 4 == 0:
			seed(k)
			break
	gm._resolve_secret_room()
	_same(
			[gm.current_state, gm.last_battle_toll],
			[GM.GameState.CARD_PICK, 0],
			"전투 없는 카드 보상에는 뱃삯이 없다"
	)
	gm.free()
	tm.free()

# ─── R6 버팀돌 ───

func _troll() -> Object:
	var troll: Resource = NorseAct2.troll_warrior(null)
	return _battle(
			[troll] + Packs.build(NorseAct2, Norse, "troll_warrior", troll, 3),
			["napoleon", "musashi", "joan_of_arc"],
			100000
	)


# 자기 차례 하나에 늘어난 방어 가운데 버팀돌의 몫(패턴의 방어 행동은 뺀다).
func _braced(bm: Object) -> bool:
	var before: int = bm._enemy_block[0]
	var own: Resource = bm.get_enemy_current_intent(0)
	_turn(bm)
	return bm._enemy_block[0] - before > (own.value if own.action_type == A.BUFF else 0)


func _is_charge(bm: Object) -> bool:
	return bm._get_active_pattern(0)[bm._enemy_intent_index[0]].action_type == A.CHARGE_UP


func _test_brace() -> void:
	var bm: Variant = _troll()
	_same([_braced(bm), _braced(bm), _braced(bm)], [false, true, true], "충전을 앞두거나 충전 중이면 방어를 얻는다")
	_same([_is_charge(bm), bm._enemy_status[0]["charge_remaining"]], [true, 1], "충전 중")
	bm._enemy_status[0]["enthrall"] = 1
	_turn(bm)
	_same(
			[_is_charge(bm), bm._enemy_status[0].get("charge_remaining", 0)],
			[false, 1],
			"매혹이 충전을 끊고 낡은 값이 남았다"
	)
	var size: int = bm._get_active_pattern(0).size()
	for step in range(size):
		var next: int = (bm._enemy_intent_index[0] + 1) % size
		if bm._get_active_pattern(0)[next].action_type == A.CHARGE_UP:
			_same(_braced(bm), true, "다음이 다시 충전이면 방어를 얻는다")
			break
		_same(_braced(bm), false, "충전이 끊긴 뒤에는 방어가 없다 %d" % step)
	_free(bm)
	bm = _troll()
	for _i in range(3):
		_turn(bm)
	bm._enemy_status[0]["enthrall"] = 1
	_turn(bm)
	var at: int = bm._enemy_intent_index[0]
	bm._deal_damage_to_enemy(1, 99999)
	_same(
			[bm._enemy_intent_index[0], bm._enemy_status[0]["stun"]],
			[at, 1],
			"충전 중이 아닐 때 골렘이 죽으면 기절만 한다"
	)
	_free(bm)


# ─── R7 천적 ───

func _shown(bm: Object) -> int:
	var intent: Resource = bm.get_enemy_current_intent(0)
	return bm.get_intent_display_damage(0, intent) if intent.action_type == A.ATTACK else 0


func _test_predator_preview() -> void:
	for eggs: int in [0, 1, 2]:
		var pack: Array = [Buddhist.garuda(null)]
		for _i in range(eggs):
			pack.append(Buddhist.naga_spawn(null))
		var bm: Variant = _battle(pack, ["napoleon"], 100000)
		bm._enemy_hp[0] = 100000
		var drawn: Array = []  # 차례 도중 다시 그린 숫자
		bm.mech_changed.connect(func(_who: String) -> void: drawn.append(_shown(bm)))
		var pairs: Array = []
		for turn in range(6):
			var shown := _shown(bm)
			var before := _hp(bm, "napoleon")
			drawn.clear()
			_turn(bm)
			var real: int = before - _hp(bm, "napoleon")
			pairs.append([shown, real])
			_same(shown, real, "알 %d, 차례 %d: 표시와 실제" % [eggs, turn])
			drawn.erase(_shown(bm))  # 차례가 끝난 뒤의 다음 의도
			drawn = drawn.filter(func(n: int) -> bool: return n > 0)
			_same(
					drawn.is_empty() or drawn.back() == real,
					true,
					"알 %d, 차례 %d: 삼킨 뒤 치기 전의 표시 %s" % [eggs, turn, drawn]
			)
		if eggs == 0:
			var one: int = bm.combat_literal(60)
			var gain: int = pairs[3][0] - pairs[1][0]
			_same([pairs[1][0] > one, gain], [true, pairs[5][0] - pairs[3][0]], "알이 없으면 자기 힘만 오른다")
		_free(bm)
	# 삼킬 수 없는 차례에는 더하지 않는다.
	for blocker: String in ["stun", "enthrall"]:
		var bm: Variant = _battle(
				[Buddhist.garuda(null), Buddhist.naga_spawn(null)], ["napoleon"], 100000
		)
		_turn(bm)
		var ready := _shown(bm)
		bm._enemy_status[0][blocker] = 1
		_same(
				ready - _shown(bm),
				int(bm.mech_params(0, "predator").amt_strength),
				blocker + " 이면 삼킬 힘을 빼고 보인다"
		)
		_free(bm)


# ─── R8 재생 칩 ───

func _test_hydra_chip() -> void:
	var gray := Color(0.6, 0.6, 0.6)
	var bm: Variant = _battle([GreekAct1.hydra(null)], ["musashi"], 100000)
	var read := func() -> Dictionary: return bm.mech_enemy_readouts(0).filter(
			func(c: Dictionary) -> bool: return c["tip_key"] == "mech.hydra_regrow.tip"
	)[0]
	var first: Dictionary = read.call()
	_same([first["color"], first["tip_args"].size()], [gray, 3], "판정이 없는 첫 차례 동안 회색")
	bm._deal_damage_to_enemy(0, 1)
	_same(read.call()["color"], gray, "맞아도 첫 차례 전이면 회색")
	_turn(bm)
	_same(
			[read.call()["color"] == gray, read.call()["tip_key"]],
			[false, first["tip_key"]],
			"첫 차례가 지나면 제 색"
	)
	_free(bm)

# ─── R9 퇴장 알림 ───

func _test_leave_notice() -> void:
	# 아귀가 떠나면 영웅의 인과응보 칩도 사라진다.
	var bm: Variant = _battle([Buddhist.hungry_ghost(null), _dummy()], ["musashi"])
	bm._current_actor_id = "hero:musashi"
	bm._deal_damage_to_enemy(0, 8)
	var chips: Array = [bm.mech_hero_readouts("musashi").size()]
	bm.mech_changed.connect(func(who: String) -> void:
		if who in ["", "musashi"]:
			chips[0] = bm.mech_hero_readouts("musashi").size())
	_same(chips, [1], "떠나기 전의 칩")
	for _i in range(20):
		if bm.is_enemy_alive(0):
			_turn(bm)
			bm._start_hero_turn("musashi")
	_same([bm.is_enemy_alive(0), bm.is_battle_active, chips], [false, true, [0]], "아귀가 떠난 뒤 화면의 칩")
	_free(bm)
	# 다른 퇴장 장치도 떠난 뒤에 전체를 다시 그린다.
	for case: Array in [
		["불게", Greek.fire_crab(null)],
		["가샤도쿠로", _quiet(Japanese.gashadokuro(null))],
	]:
		bm = _battle([case[1], _dummy()], ["musashi"], 100000)
		var after: Array = []
		bm.mech_changed.connect(func(who: String) -> void:
			if who == "" and not bm.is_enemy_alive(0):
				after.append(who))
		if case[0] == "가샤도쿠로":
			bm._deal_damage_to_enemy(0, bm._enemy_hp[0] - 2)
		for _i in range(6):
			if bm.is_enemy_alive(0):
				_turn(bm)
		_same([bm._mech_is_gone(0), after.is_empty()], [true, false], case[0] + " 퇴장 뒤 전체 알림")
		_free(bm)
