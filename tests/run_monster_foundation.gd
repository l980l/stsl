extends SceneTree
# 몬스터 장치 공통 기반 검사. 실행: bash tools/run_live_balance_checks.sh run_monster_foundation
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const Signatures := preload("res://autoload/enemy_signature_system.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const Probe := preload("res://tests/fixtures/mech_probe.gd")
const Trace := preload("res://tests/fixtures/mech_trace.gd")
const BLANK := "res://tests/fixtures/mech_blank.gd"
const FLAG := "res://tests/fixtures/mech_flag.gd"
const A := Intent.ActionType

var passed := 0
var failed := 0


# 적의 치명타 굴림에 "표식이 있다"가 넘어왔는지 적는 전투 관리자.
class CritSpy extends "res://autoload/battle_manager.gd":
	var marks: Array = []
	func _roll_crit_enemy(has_mark: bool) -> Dictionary:
		marks.append(has_mark)
		return super(has_mark)


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: foundation " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_ids()
	_test_numbers()
	_test_turn_order()
	_test_kill_and_steal()
	_test_special_and_global()
	_test_answers()
	_test_attribution()
	_test_charge_break()
	_test_leave_and_spawn()
	_test_turn_edge_cases()
	_test_real_damage()
	_test_flags()
	_test_hook_promises()
	_test_self_removal()
	_test_signature_text()
	_test_unchanged()
	await _test_screen()
	Probe.reset()
	# 소리가 재생되는 채로 끝내면 엔진이 "resources still in use" 오류를 남길 때가 있다.
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await create_timer(0.3).timeout
	print("Monster foundation: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 (적 수치는 옛 단위) ───

func _intent(type: int, value: int = 0, status: String = "") -> Resource:
	var intent := Intent.new()
	intent.action_type = type
	intent.value = value
	intent.status_type = status
	return intent


func _enemy(probe: bool = true, intents: Array = [], hp: int = 5000) -> Resource:
	var enemy := Enemy.new()
	enemy.max_hp = hp
	enemy.signatures_enabled = false
	enemy.intent_pattern = intents if not intents.is_empty() else [_intent(A.ATTACK, 100)]
	if probe:
		enemy.mechanics = [{"id": Probe.ID}]
	return enemy


func _battle(enemies: Array, ids: Array = ["musashi"], manager: Script = BM) -> Object:
	Probe.reset()
	var bm: Variant = manager.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in ids:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = 1000
		bm.team_mgr.add_hero(hero)
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _card(owner_id: String, value: int, kind: int = Effect.EffectType.DAMAGE) -> Resource:
	var card := Card.new()
	card.owner_id = owner_id
	card.card_type = Card.CardType.ATTACK
	card.cost = 0
	var effect := Effect.new()
	effect.effect_type = kind
	effect.value = value
	effect.damage_type = "slash" if kind == Effect.EffectType.DAMAGE else ""
	card.effects = [effect]
	return card


func _play(bm: Object, card: Resource, target: int = 0) -> bool:
	bm.deck_mgr._heroes[card.owner_id]["hand"].append(card)
	return bm.play_card(card, target)


# ─── 장치 목록 ───

func _test_ids() -> void:
	var enemy := _enemy(false, [_intent(A.ATTACK, 100)])
	enemy.mechanics = [{"id": "no_such_mechanic"}, {"id": BLANK, "n_x": 2}]
	_same(
			Mechanics.ids_for(enemy).map(func(m: Dictionary) -> String: return m["id"]),
			[BLANK],
			"파일이 없는 장치는 조용히 건너뛴다"
	)
	# 암시 표: 실제 장치 파일이 있든 없든 같은 결과가 나오도록 빈 장치를 끼워 넣고 본다.
	var implied := [
		"charge_break",
		"card_thief",
		"stance_readout",
		"time_limit_readout",
		"sig_greek",
		"sig_daoist",
		"sig_japanese",
		"sig_buddhist",
	]
	for id: String in implied + Mechanics.GLOBAL_IDS:
		Mechanics._scripts[id] = load(BLANK)
		Mechanics._hooks[id] = {}
	var ids := func(e: Resource) -> Array: return Mechanics.ids_for(e).map(
			func(m: Dictionary) -> String: return m["id"]
	)
	var charge := _intent(A.CHARGE_UP)
	charge.payoff_intents = [_intent(A.SPECIAL, 1, "remove_card")]
	enemy = _enemy(false)
	_same(ids.call(enemy), [], "평범한 적에게는 암시 장치가 없다")
	enemy.phase_patterns = [[_intent(A.ATTACK, 10)], [charge]]
	_same(ids.call(enemy), ["charge_break", "card_thief"], "페이즈·충전 뒤 행동까지 훑는다")
	enemy = _enemy(false, [_intent(A.SPECIAL, 1, "weak"), _intent(A.SPECIAL, 1, "mech:riddle")])
	enemy.turn_modes = ["coil", "strike"]
	enemy.time_limit_turns = 25
	_same(ids.call(enemy), ["card_thief", "stance_readout", "time_limit_readout"], "도둑·태세·시간 제한")
	_same(
			ids.call(
					_enemy(
							false,
							[
								_intent(A.SPECIAL, 1, "cleanse_poison"),
								_intent(A.SPECIAL, 1, "mech:riddle"),
							]
					)
			),
			[],
			"다른 특수 행동은 도둑이 아니다"
	)
	for myth: String in ["greek", "daoist", "japanese", "buddhist", "norse", "egyptian"]:
		enemy = _enemy(false)
		enemy.mythology = myth
		_same(ids.call(enemy), [], myth + " 시그니처가 꺼진 적")
		enemy.signatures_enabled = true
		_same(
				ids.call(enemy),
				["sig_" + myth] if myth not in ["norse", "egyptian"] else [],
				myth + " 시그니처 장치"
		)
	enemy = _enemy(false, [charge])
	enemy.mechanics = [{"id": BLANK}, {"id": "charge_break", "pct_break": 30}]
	_same(ids.call(enemy), ["card_thief", BLANK, "charge_break"], "암시 다음 명시, 겹치면 명시가 덮는다")
	_same(Mechanics.ids_for(enemy)[2].get("pct_break"), 30, "덮은 매개변수")
	enemy.mechanics = [{"id": "charge_break", "off": true}]
	_same(ids.call(enemy), ["card_thief"], "off 는 암시를 끈다")
	_same(Mechanics.global_ids(), ["hero_weakness", "shared_mark"], "전역 장치 id")
	Mechanics._scripts.clear()
	Mechanics._hooks.clear()
	enemy = _enemy()
	enemy.mechanics[0]["n_value"] = 4
	_same(
			Mechanics.describe(enemy),
			[{
				"id": Probe.ID,
				"name_key": "probe.name",
				"desc_key": "probe.desc",
				"desc_args": [4],
			}],
			"도감용 설명"
	)
	_same(Mechanics.hooks_of(Probe.ID).size(), Mechanics.HOOKS.size(), "가짜 장치가 모든 훅을 구현한다")


func _test_numbers() -> void:
	var live: bool = SmallNumbers.CombatScale.enabled()
	var enemy := _enemy(false)
	enemy.art_id = "enemy.greek.hydra"
	enemy.mechanics = [{
		"id": BLANK,
		"amt_break": 150,
		"pct_break": 150,
		"n_turns": 150,
		"other": 150,
	}]
	var once := SmallNumbers.convert(enemy)
	var twice := SmallNumbers.convert(once)
	for converted: Resource in [once, twice]:
		_same(
				converted.mechanics[0],
				{
					"id": BLANK,
					"amt_break": 15 if live else 150,
					"pct_break": 150,
					"n_turns": 150,
					"other": 150,
				},
				"amt_ 만 한 번 나뉜다"
		)
		_same(converted.art_id, "enemy.greek.hydra", "그림 id 가 따라온다")
	_same(enemy.mechanics[0]["amt_break"], 150, "원본 적 데이터는 그대로")
	var bm: Variant = _battle([enemy])
	_same(bm.mech_params(0, BLANK).get("amt_break"), 15 if live else 150, "전투 안의 매개변수")
	_check(
			bm.mech_has(0, BLANK) and not bm.mech_has(0, "x") and not bm.mech_has(9, BLANK),
			"mech_has"
	)
	bm.mech_state(0, BLANK)["n"] = 1
	bm.mech_hero_state("musashi", BLANK)["n"] = 2
	bm.mech_state(-1, "g")["n"] = 3
	_same(
			[bm.mech_state(0, BLANK), bm.mech_hero_state("musashi", BLANK), bm.mech_state(-1, "g")],
			[{"n": 1}, {"n": 2}, {"n": 3}],
			"상태 저장소는 고칠 수 있는 Dictionary"
	)
	bm.setup_battle([enemy])
	_same(
			[bm.mech_state(0, BLANK), bm.mech_hero_state("musashi", BLANK)],
			[{}, {}],
			"새 전투는 빈 상태로 시작한다"
	)
	bm.debug_add_dummy_enemy()
	_same([bm._mech.size(), bm._mech_ledger.size()], [2, 2], "디버그로 더한 적도 칸이 맞는다")
	bm.clear()
	_same(
			[bm._mech.size(), bm._mech_ledger.size(), bm._mech_hooks.size()],
			[0, 0, 0],
			"clear 뒤 남는 것이 없다"
	)
	_free(bm)


# ─── 훅이 불리는 때 ───

func _test_turn_order() -> void:
	var bm: Variant = _battle([_enemy(), _enemy(false)])
	_same(Probe.calls, [{"hook": "on_attach", "me": 0, "ev": {"spawned": false}}], "전투 준비")
	Probe.calls.clear()
	bm.start_player_turn()
	_same(
			Probe.calls,
			[{"hook": "hero_turn_start", "me": 0, "ev": {"hero_id": "musashi"}}],
			"영웅 차례 시작"
	)
	Probe.calls.clear()
	var card := _card("musashi", 7)
	_check(_play(bm, card, 0), "카드를 낸다")
	_same(Probe.names(), ["card_played", "enemy_incoming", "enemy_damaged"], "카드 한 장의 순서")
	_same(
			Probe.last("card_played")["ev"],
			{"card": card, "owner_id": "musashi", "target": 0},
			"card_played 값"
	)
	var ev: Dictionary = Probe.last("enemy_incoming")["ev"]
	_same(
			[ev["damage_type"], ev["source_hero"], ev["is_crit"], ev["cancel"], ev["ctx"].base],
			["slash", "musashi", false, false, 7.0],
			"enemy_incoming 값"
	)
	_same(ev["card"], card, "enemy_incoming 의 카드")
	_same(
			Probe.last("enemy_damaged")["ev"],
			{
				"target": 0,
				"amount": 7,
				"hp_lost": 7,
				"damage_type": "slash",
				"source_hero": "musashi",
				"is_poison": false,
				"card": card,
				"hp_left": bm.combat_literal(5000) - 7,
			},
			"enemy_damaged 값"
	)
	Probe.calls.clear()
	_play(bm, _card("musashi", 5), 1)
	_same(Probe.names(), ["card_played", "enemy_damaged"], "다른 적이 맞으면 받는 쪽이 모두인 훅만 온다")
	_same(
			[Probe.last("enemy_damaged")["me"], Probe.last("enemy_damaged")["ev"]["target"]],
			[0, 1],
			"맞은 적 번호"
	)
	Probe.calls.clear()
	bm._enemy_status[1]["stun"] = 1
	bm.end_player_turn()
	var hit: int = bm.combat_literal(100)
	var expected := [
		"hero_turn_end",
		"enemy_turn_start",
		"before_intent",
		"enemy_outgoing",
		"hero_incoming",
		"hero_damaged",
		"enemy_turn_end",
	]
	_same(Probe.names().slice(0, 7), expected, "영웅 차례 끝에서 적 차례 끝까지")
	_same(
			Probe.last("hero_damaged")["ev"],
			{
				"hero_id": "musashi",
				"amount": hit,
				"absorbed": 0,
				"damage_type": "",
				"from_enemy": 0,
			},
			"hero_damaged 값"
	)
	_same(Probe.last("hero_incoming")["ev"]["from_enemy"], 0, "hero_incoming 의 때린 적")
	_same(Probe.last("enemy_outgoing")["ev"]["preview"], false, "실제 공격은 preview 가 아니다")
	_same(Probe.last("enemy_turn_end")["ev"], {"acted": true}, "행동한 차례")
	Probe.calls.clear()
	bm._enemy_status[0]["stun"] = 1
	bm._run_one_enemy_turn(0, true)
	_same(
			Probe.calls,
			[
				{"hook": "enemy_turn_start", "me": 0, "ev": {}},
				{"hook": "enemy_turn_end", "me": 0, "ev": {"acted": false}},
			],
			"기절한 차례"
	)
	_free(bm)
	# 도발로 막은 피해: 방어가 받아 낸 양
	bm = _battle([_enemy()])
	bm._hero_block["musashi"] = 1
	bm._run_one_enemy_turn(0, true)
	_same(
			[
				Probe.last("hero_damaged")["ev"]["amount"],
				Probe.last("hero_damaged")["ev"]["absorbed"],
			],
			[hit - 1, 1],
			"방어가 막은 양"
	)
	_free(bm)
	# 충전 뒤 행동과 카드 카운터 행동도 before_intent 를 지난다.
	var charge := _intent(A.CHARGE_UP)
	charge.charge_turns = 1
	charge.payoff_intents = [_intent(A.ATTACK, 10), _intent(A.ATTACK, 10)]
	bm = _battle([_enemy(true, [charge])])
	Probe.calls.clear()
	bm._run_one_enemy_turn(0, true)
	_same(Probe.names().count("before_intent"), 3, "충전 + 뒤 행동 둘")
	_free(bm)


func _test_kill_and_steal() -> void:
	var bm: Variant = _battle([_enemy(true, [], 100), _enemy(true, [], 100)])
	bm._current_actor_id = "hero:musashi"
	Probe.calls.clear()
	bm._deal_damage_to_enemy(0, 9999)
	_same(
			Probe.names(),
			[
				"enemy_incoming",
				"enemy_damaged",
				"enemy_damaged",
				"enemy_lethal",
				"enemy_death",
				"enemy_death",
			],
			"죽음의 순서"
	)
	_same(
			Probe.calls.slice(4).map(func(c: Dictionary) -> int: return c["me"]),
			[0, 1],
			"죽은 적 자신과 남은 적이 모두 듣는다"
	)
	_same(Probe.last("enemy_death")["ev"], {"dead": 0, "source_hero": "musashi"}, "enemy_death 값")
	_same(Probe.last("enemy_lethal")["ev"], {"source_hero": "musashi"}, "enemy_lethal 값")
	Probe.calls.clear()
	bm._enemy_status[1]["poison_dmg"] = 9999
	bm._enemy_status[1]["poison_dur"] = 3
	bm._run_one_enemy_turn(1, true)
	_same(
			Probe.names(),
			[
				"enemy_turn_start",
				"enemy_damaged",
				"enemy_lethal",
				"enemy_death",
				"battle_end",
				"battle_end",
			],
			"독으로 죽는 순서, 전투 끝은 죽은 적도 듣는다"
	)
	_same(Probe.last("enemy_damaged")["ev"]["is_poison"], true, "독 피해 표시")
	_same(Probe.last("battle_end")["ev"], {"won": true}, "이긴 전투")
	_free(bm)
	bm = _battle([_enemy()])
	bm.debug_instant_win()
	_same(Probe.last("battle_end").get("ev"), {"won": true}, "디버그 즉시 승리")
	_free(bm)
	bm = _battle([_enemy(true, [_intent(A.ATTACK, 99990)])])
	bm._run_one_enemy_turn(0, true)
	_same(
			[Probe.names().count("battle_end"), Probe.last("battle_end").get("ev")],
			[1, {"won": false}],
			"진 전투는 한 번만 끝난다"
	)
	_free(bm)
	bm = _battle([_enemy(true, [_intent(A.SPECIAL, 2, "remove_card")])])
	var cards := [_card("musashi", 1), _card("musashi", 2), _card("musashi", 3)]
	bm.deck_mgr.draw_pile.assign(cards)
	var order: Array = []
	Probe.act["cards_stolen"] = func(_bm, _me, _ev): order.append("hook")
	bm.cards_exhausted_by_enemy.connect(func(_names: Array) -> void: order.append("signal"))
	bm._run_one_enemy_turn(0, true)
	var stolen: Array = Probe.last("cards_stolen").get("ev", {}).get("cards", [])
	_check(stolen.size() == 2 and stolen == bm._enemy_stolen_cards, "빼앗은 카드 두 장이 그대로 넘어온다")
	_same(order, ["hook", "signal"], "화면 알림보다 먼저")
	_free(bm)


func _test_special_and_global() -> void:
	# 붙어 있지 않은 적이 써도 그 장치 파일이 불린다.
	var bm: Variant = _battle(
			[_enemy(
					false,
					[
						_intent(A.SPECIAL, 3, "mech:" + Probe.ID + ":heads"),
						_intent(A.SPECIAL, 0, "mech:no_such_mechanic"),
					]
			)]
	)
	bm._run_one_enemy_turn(0, true)
	_same(Probe.names(), ["special"], "mech: 행동")
	_same(
			[
				Probe.last("special")["me"],
				Probe.last("special")["ev"]["arg"],
				Probe.last("special")["ev"]["intent"].value,
			],
			[0, "heads", 3],
			"special 값"
	)
	bm._run_one_enemy_turn(0, true)
	_check(bm.is_battle_active and Probe.names() == ["special"], "없는 장치의 행동은 아무 일도 없이 지나간다")
	_free(bm)
	_same(
			Mechanics.parse_intent(_intent(A.SPECIAL, 0, "mech:riddle")),
			{"id": "riddle", "arg": ""},
			"행동 이름 나누기"
	)
	_same(
			Mechanics.parse_intent(_intent(A.SPECIAL, 0, "mech:riddle:two:x")),
			{"id": "riddle", "arg": "two:x"},
			"행동 이름과 인자 나누기"
	)
	_same(Mechanics.parse_intent(_intent(A.SPECIAL, 0, "remove_card")), {}, "보통 특수 행동")
	# 전역 장치: 적과 무관하게 한 번, me = -1, 적 장치보다 먼저.
	Mechanics._scripts["shared_mark"] = Probe
	Mechanics._hooks["shared_mark"] = Mechanics.hooks_of(Probe.ID)
	bm = _battle([_enemy(), _enemy(false)])
	_same(Probe.calls.map(func(c: Dictionary) -> int: return c["me"]), [-1, 0], "전역이 먼저 붙는다")
	_check(bm.mech_has_global("shared_mark"), "mech_has_global")
	Probe.calls.clear()
	bm._run_one_enemy_turn(1, true)
	_same(
			Probe.names(),
			["hero_incoming", "hero_incoming", "hero_damaged", "hero_damaged"],
			"전역은 받는 쪽이 모두인 훅을 듣는다"
	)
	_same(
			Probe.calls.map(func(c: Dictionary) -> int: return c["me"]),
			[-1, 0, -1, 0],
			"전역 → 적 번호 순서"
	)
	Probe.calls.clear()
	bm.mech_spawn(_enemy())
	_same(
			Probe.calls,
			[{"hook": "on_attach", "me": 2, "ev": {"spawned": true}}],
			"소환된 적은 자기 장치만 붙인다"
	)
	_free(bm)
	Mechanics._scripts.erase("shared_mark")
	Mechanics._hooks.erase("shared_mark")


# ─── 훅의 답 ───

func _test_answers() -> void:
	var bm: Variant = _battle([_enemy()])
	Probe.act["before_intent"] = func(_bm, _me, _ev): return true
	bm._run_one_enemy_turn(0, true)
	_same(bm.team_mgr.get_current_hp("musashi"), 1000, "before_intent true 면 기본 행동을 건너뛴다")
	Probe.act["before_intent"] = func(_bm, _me, ev): ev["intent"] = _intent(A.BUFF, 4, "block")
	bm._run_one_enemy_turn(0, true)
	_same(
			[bm.team_mgr.get_current_hp("musashi"), bm.get_enemy_block(0)],
			[1000, 4],
			"before_intent 가 행동을 바꿔 넣는다"
	)
	_free(bm)
	bm = _battle([_enemy(true, [], 100)])
	var died: Array = []
	bm.enemy_died.connect(func(i: int) -> void: died.append(i))
	Probe.act["enemy_lethal"] = func(b, me, _ev):
		b._enemy_hp[me] = 6
		return true
	bm._deal_damage_to_enemy(0, 9999)
	_check(
			bm.is_enemy_alive(0)
					and bm.get_enemy_hp(0) == 6
					and died.is_empty()
					and bm.is_battle_active,
			"enemy_lethal true 면 죽지 않는다"
	)
	_same(Probe.names().count("enemy_death"), 0, "살아남으면 죽음 훅도 없다")
	Probe.act["enemy_lethal"] = func(_bm, _me, _ev): return true
	bm._enemy_status[0]["poison_dmg"] = 9999
	bm._enemy_status[0]["poison_dur"] = 3
	bm._tick_enemy_poison(0)
	_check(
			bm.is_enemy_alive(0) and bm.get_enemy_hp(0) == 1 and died.is_empty(),
			"독에도 살아남고 체력은 최소 1"
	)
	Probe.act.clear()
	bm._deal_damage_to_enemy(0, 9999)
	_check(died == [0] and not bm.is_battle_active, "답이 없으면 그대로 죽는다")
	_free(bm)
	# 죽는 순간 둘로 갈라지고 본체는 떠난다.
	bm = _battle([_enemy(true, [], 100)])
	Probe.act["enemy_lethal"] = func(b, me, _ev):
		b.mech_spawn(_enemy(false, [], 100))
		b.mech_spawn(_enemy(false, [], 100))
		b.mech_remove_enemy(me, "split")
		return true
	bm._deal_damage_to_enemy(0, 9999)
	_same(
			[bm._enemy_alive, bm.get_enemy_hp(0), bm.is_battle_active],
			[[false, true, true], 0, true],
			"갈라진 적"
	)
	_free(bm)
	bm = _battle([_enemy()])
	var shown: Array = []
	bm.enemy_damaged.connect(
			func(_i: int, amount: int, _t: String, _c: bool) -> void: shown.append(amount)
	)
	var full: int = bm.get_enemy_hp(0)
	Probe.act["enemy_incoming"] = func(_bm, _me, ev): ev["cancel"] = true
	bm._deal_damage_to_enemy(0, 50)
	_same([bm.get_enemy_hp(0), shown, bm.mech_damage_round(0)], [full, [0], 0], "cancel 이면 피해 0")
	Probe.act["enemy_incoming"] = func(_bm, _me, ev): ev["ctx"].mitigation.append(0.5)
	bm._deal_damage_to_enemy(0, 50)
	_same(bm.get_enemy_hp(0), full - 25, "받는 피해 절반")
	_free(bm)
	bm = _battle([_enemy()])
	Probe.act["enemy_outgoing"] = func(_bm, _me, ev):
		ev["ctx"].out_pct += 1.0
		ev["ctx"].flat += 3
	bm._enemy_status[0]["strength"] = 2
	var preview: int = bm.get_intent_display_damage(0, bm.get_enemy_current_intent(0))
	_same(preview, (bm.combat_literal(100) + 5) * 2, "의도 숫자")
	_same(Probe.last("enemy_outgoing")["ev"]["preview"], true, "의도 숫자는 preview")
	bm._run_one_enemy_turn(0, true)
	_same(bm.team_mgr.get_current_hp("musashi"), 1000 - preview, "실제 피해가 의도 숫자와 같다")
	Probe.calls.clear()
	bm.get_intent_display_damage(0, _intent(A.HEAL_ALLY, 5))
	_same(Probe.calls, [], "공격이 아닌 행동의 숫자는 건드리지 않는다")
	Probe.act.clear()
	Probe.act["hero_incoming"] = func(_bm, _me, ev): ev["ctx"].in_pct += 0.5
	bm._enemy_status[0].erase("strength")
	var before: int = bm.team_mgr.get_current_hp("musashi")
	bm._run_one_enemy_turn(0, true)
	_same(
			bm.team_mgr.get_current_hp("musashi"),
			before - bm.combat_literal(100) * 3 / 2,
			"hero_incoming 이 받는 피해를 바꾼다"
	)
	# 화면 답: 가리는 답이 먼저, 그다음 첫 답.
	_same(bm.mech_intent_info(0, bm.get_enemy_current_intent(0)), {}, "의도 정보가 없으면 빈 값")
	_free(bm)
	bm = _battle([_enemy(), _enemy()])
	Probe.act["intent_info"] = func(_bm, me, ev):
		return {} if ev["index"] != 0 else ({"number": 3} if me == 0 else {"hidden": true})
	_same(
			bm.mech_intent_info(0, bm.get_enemy_current_intent(0)),
			{"hidden": true},
			"다른 적이 가리면 가려진다"
	)
	bm.mech_remove_enemy(1, "test")
	_same(bm.mech_intent_info(0, bm.get_enemy_current_intent(0)), {"number": 3}, "가리던 적이 떠나면 보인다")
	Probe.act["readouts"] = func(_bm, me): return [{"text": str(me)}]
	Probe.act["hero_readouts"] = func(_bm, _me, hero_id): return [{"text": hero_id}]
	_same(
			[
				bm.mech_enemy_readouts(0),
				bm.mech_enemy_readouts(1),
				bm.mech_hero_readouts("musashi"),
			],
			[[{"text": "0"}], [], [{"text": "musashi"}]],
			"표시 칩은 살아 있는 적의 것만"
	)
	_free(bm)

# ─── 피해 귀속 ───

func _test_attribution() -> void:
	var ids := ["yi_sun_sin", "genghis_khan", "cleopatra"]
	var bm: Variant = _battle([_enemy(false), _enemy(false)], ids)
	bm._current_actor_id = "hero:yi_sun_sin"
	bm._apply_card_effects(_card("yi_sun_sin", 5), 0)
	bm._deal_damage_to_enemy(0, 2, "slash")
	_same(bm.mech_damage_total(0), {"yi_sun_sin": 7}, "카드 피해는 낸 영웅, 주인을 안 넘긴 피해는 차례인 영웅")
	bm._fire_token("genghis_khan", 0, 0)
	var token: int = bm.combat_literal(BM.TOKEN_DMG_PER_STACK)
	_same(
			bm.mech_damage_total(0),
			{"yi_sun_sin": 7, "genghis_khan": token},
			"병사 피해는 병사 주인 — 남의 차례에 쏴도"
	)
	_same(bm._mech_ledger[0]["last"], {"hero": "genghis_khan", "amount": token}, "마지막 피해")
	var poison: int = bm._enemy_status[0]["poison_dmg"]
	_same(poison, bm.combat_literal(5), "약탈과 독 시너지가 독을 건다")
	bm._current_actor_id = "enemy:0"
	bm._tick_enemy_poison(0)
	_same(bm.mech_damage_total(0)["genghis_khan"], token + poison, "독 피해는 독을 건 영웅")
	bm._current_actor_id = "hero:cleopatra"
	bm._apply_status_to_enemy(0, "poison", 1)
	bm._current_actor_id = "enemy:0"
	bm._tick_enemy_poison(0)
	_same(bm.mech_damage_total(0)["cleopatra"], poison + 1, "마지막에 독을 건 영웅에게 간다")
	_same(
			[bm.mech_damage_round(0), bm.mech_damage_round(0, "yi_sun_sin")],
			[7 + token + poison * 2 + 1, 7],
			"이번 라운드 피해"
	)
	bm._run_one_enemy_turn(0, true)
	_same(bm.mech_damage_round(0), 0, "적 차례가 끝나면 라운드가 비워진다")
	_check(
			bm.mech_damage_total(0)["yi_sun_sin"] == 7 and bm.mech_damage_total(1).is_empty(),
			"누적은 남고 다른 적과 섞이지 않는다"
	)
	bm.mech_damage_total(0)["yi_sun_sin"] = 999
	_same(bm.mech_damage_total(0)["yi_sun_sin"], 7, "돌려준 기록은 사본이다")
	_same(bm._mech_source_hint, "", "표시가 남지 않는다")
	_free(bm)
	bm = _battle([_enemy(false)], ["musashi", "napoleon"])
	bm._hero_status["musashi"] = {"counter_pending": 1}
	bm._current_actor_id = "enemy:0"
	bm._deal_damage_to_hero("musashi", 20, "slash", false, 0)
	_same(bm.mech_damage_total(0), {"musashi": 20}, "반사 피해는 반사한 영웅")
	_free(bm)
	bm = _battle([_enemy(false), _enemy(false)], ["musashi"])
	bm._current_actor_id = "hero:musashi"
	bm._enemy_status[0]["enthrall"] = 1
	bm._run_one_enemy_turn(0, true)
	_same(bm.mech_damage_total(1), {"": bm.combat_literal(100)}, "매혹된 적의 공격은 누구의 것도 아니다")
	_free(bm)
	# 라운드 기록은 적 차례 끝 훅보다 뒤에 비워진다.
	bm = _battle([_enemy()])
	var seen: Array = []
	Probe.act["enemy_turn_start"] = func(b, me, _ev): seen.append(b.mech_damage_round(me))
	Probe.act["enemy_turn_end"] = func(b, me, _ev): seen.append(b.mech_damage_round(me))
	Probe.act["enemy_damaged"] = func(b, me, _ev): seen.append(b.mech_damage_round(me))
	bm._deal_damage_to_enemy(0, 9)
	bm._run_one_enemy_turn(0, true)
	_same(seen, [9, 9, 9], "맞은 순간·적 차례 시작·끝에서 라운드 피해를 읽는다")
	_free(bm)

# ─── 충전 끊기 ───

func _charging_enemy(window: bool = true) -> Resource:
	var charge := _intent(A.CHARGE_UP)
	charge.charge_turns = 3
	charge.payoff_intents = [_intent(A.ATTACK, 400)]
	var enemy := _enemy(false, [_intent(A.ATTACK, 10), charge])
	enemy.mechanics = [{"id": "charge_break", "off": true}]
	if window:
		enemy.counter_window_intent = {"enabled": true}
	return enemy


func _test_charge_break() -> void:
	var results: Array = []
	for way: String in ["mechanic", "card", "rule"]:
		var bm: Variant = _battle([_charging_enemy()])
		bm._run_one_enemy_turn(0, true)
		_check(bm.mech_is_charging(0), "충전이 다음 행동이면 충전 중으로 본다")
		bm._run_one_enemy_turn(0, true)
		_same(bm._enemy_status[0].get("charge_remaining"), 2, "충전이 시작됐다")
		var seen: Array = []
		bm.status_applied.connect(
				func(target: String, kind: String, stacks: int) -> void: seen.append(
						[target, kind, stacks]
				)
		)
		var card := _card("musashi", 0, Effect.EffectType.COUNTER_REFLECT)
		if way == "rule":
			card.effects[0].rule_id = "counter_reflect"
		if way == "mechanic":
			_check(bm.mech_break_charge(0), "충전을 끊는다")
		else:
			bm._apply_card_effects(card, -1)
		results.append(
				[
					bm._enemy_status[0],
					bm._enemy_intent_index[0],
					seen,
					bm.is_counter_window_active(0),
				]
		)
		_check(not bm.mech_break_charge(0), "이미 끊긴 충전은 다시 끊을 수 없다")
		_free(bm)
	_same(results[0], [{"stun": 1}, 0, [["enemy_0", "stun", 1]], false], "끊은 결과")
	_check(results[0] == results[1] and results[0] == results[2], "카운터 카드 두 경로와 장치가 같은 결과")
	var other: Variant = _battle([_charging_enemy(false)])
	_check(not other.mech_break_charge(0), "충전 중이 아니면 false")
	other._enemy_intent_index[0] = 1
	_check(
			not other.is_counter_window_active(0) and other.mech_break_charge(0, 1),
			"카운터 카드가 안 통하는 적도 장치는 끊는다"
	)
	_free(other)


# ─── 퇴장·소환 ───

func _test_leave_and_spawn() -> void:
	var doomed := _enemy()
	doomed.death_trigger = _intent(A.ATTACK, 500)
	var bm: Variant = _battle([doomed, _enemy()])
	var died: Array = []
	var won: Array = []
	bm.enemy_died.connect(func(i: int) -> void: died.append(i))
	bm.battle_won.connect(func() -> void: won.append(true))
	bm._hero_status["musashi"] = {"marked_by": [0, 1]}
	Probe.calls.clear()
	bm.mech_remove_enemy(0, "fled")
	_check(
			not bm.is_enemy_alive(0) and died == [0] and bm.is_battle_active and won.is_empty(),
			"한 마리가 떠나도 전투는 이어진다"
	)
	_check(
			not bm._turn_queue_at.has("enemy:0") and bm._hero_status["musashi"]["marked_by"] == [1],
			"차례와 표식이 정리된다"
	)
	_check(
			Probe.calls.is_empty()
					and bm.team_mgr.get_current_hp("musashi") == 1000
					and bm._kills_this_card == 0,
			"퇴장은 죽음이 아니다"
	)
	bm.mech_remove_enemy(0, "again")
	_same(died, [0], "두 번 떠나지 않는다")
	bm.mech_remove_enemy(1, "fled")
	_check(won.size() == 1 and not bm.is_battle_active, "모두 떠나면 이긴다")
	_same(Probe.names(), ["battle_end", "battle_end"], "전투 끝 훅")
	_same([bm.mech_spawn(_enemy()), bm.get_enemy_count()], [-1, 2], "끝난 전투에는 들어오지 않는다")
	_free(bm)
	bm = _battle([_enemy()])
	var added: Array = []
	for _i in range(6):
		added.append(bm.mech_spawn(_enemy(false, [], 200)))
	_same(added, [1, 2, 3, 4, 5, -1], "소환은 6마리까지")
	_same(
			[bm.get_enemy_hp(1), bm._mech.size(), bm._mech_ledger.size()],
			[bm.combat_literal(200), 6, 6],
			"소환된 적의 수치와 저장소"
	)
	_same(bm.mech_spawn(null), -1, "빈 적")
	bm.mech_remove_enemy(1, "fled")
	_same(bm.mech_spawn(_enemy()), -1, "떠난 적도 자리를 차지한다")
	_free(bm)


func _test_turn_edge_cases() -> void:
	# 자기 차례 시작에 떠나는 적: 행동하지 않고 다음 차례로 넘어간다.
	var bm: Variant = _battle([_enemy(true), _enemy(false)])
	bm.start_player_turn()
	Probe.act["enemy_turn_start"] = func(b, me, _ev): b.mech_remove_enemy(me, "fled")
	Probe.calls.clear()
	bm.end_player_turn()
	_check(not bm.is_enemy_alive(0) and bm.is_player_turn, "떠난 뒤에도 차례가 돌아 영웅에게 온다")
	_check(
			not Probe.names().has("before_intent") and not Probe.names().has("enemy_turn_end"),
			"떠난 적은 행동하지 않는다"
	)
	_free(bm)
	# 혼자 남은 적이 자기 차례에 떠나면 전투가 끝난다.
	bm = _battle([_enemy()])
	bm.start_player_turn()
	Probe.act["enemy_turn_start"] = func(b, me, _ev): b.mech_remove_enemy(me, "fled")
	bm.end_player_turn()
	_check(not bm.is_battle_active and Probe.last("battle_end")["ev"]["won"], "마지막 적이 떠나면 승리")
	_free(bm)
	# 충전 뒤 행동 도중 떠나면 남은 행동을 하지 않는다.
	var burst := _intent(A.CHARGE_UP)
	burst.charge_turns = 1
	burst.payoff_intents = [_intent(A.SPECIAL, 0, "mech:" + Probe.ID), _intent(A.ATTACK, 100)]
	bm = _battle([_enemy(true, [burst]), _enemy(false)])
	Probe.act["special"] = func(b, me, _ev): b.mech_remove_enemy(me, "burst")
	bm._run_one_enemy_turn(0, true)
	_check(
			not bm.is_enemy_alive(0) and bm.team_mgr.get_current_hp("musashi") == 1000,
			"떠난 적의 남은 행동은 취소된다"
	)
	_free(bm)
	# 영웅 차례 시작에 장치가 그 영웅을 쓰러뜨리면 다음 영웅 차례로 넘어간다.
	bm = _battle([_enemy(true)], ["musashi", "napoleon"])
	bm._enemies[0].speed = 1
	Probe.act["hero_turn_start"] = func(b, _me, ev):
		if ev["hero_id"] == "musashi":
			b._deal_damage_to_hero("musashi", 99999)
	bm.start_player_turn()
	for _i in range(3):
		if bm.get_current_hero_id() != "napoleon" or bm.team_mgr.is_alive("musashi"):
			bm.end_player_turn()
	_check(
			bm.is_player_turn
					and bm.get_current_hero_id() == "napoleon"
					and not bm.team_mgr.is_alive("musashi"),
			"쓰러진 영웅의 차례가 열린 채 멈추지 않는다"
	)
	_free(bm)

	# 적 차례 시작에 전투가 끝나도 그 차례는 닫힌다 (신호·지금 차례 표시).
	bm = _battle([_enemy()])
	bm.start_player_turn()
	var closed: Array = []
	bm.turn_ended.connect(func(actor: String) -> void: closed.append(actor))
	Probe.act["enemy_turn_start"] = func(b, me, _ev): b.mech_remove_enemy(me, "fled")
	bm._run_one_enemy_turn(0)
	_same(
			[closed, bm._current_actor_id, bm.is_battle_active],
			[["enemy:0"], "", false],
			"전투가 끝난 차례도 닫힌다"
	)
	_free(bm)


# ─── 다른 묶음에게 약속한 것 ───

func _test_real_damage() -> void:
	var bm: Variant = _battle([_enemy(true, [], 100), _enemy(true, [], 100)])
	var full: int = bm.combat_literal(100)
	bm._current_actor_id = "hero:musashi"
	bm._enemy_block[0] = 3
	Probe.act["enemy_lethal"] = func(_bm, _me, _ev): return true
	bm._deal_damage_to_enemy(0, full + 53)
	var ev: Dictionary = Probe.last("enemy_damaged")["ev"]
	_same(
			[ev["amount"], ev["hp_lost"], ev["hp_left"]],
			[full + 50, full, 0],
			"넘친 피해: amount 는 그대로, hp_lost 는 줄어든 체력"
	)
	_same(
			[bm.mech_damage_total(0), bm.mech_damage_round(0), bm._mech_ledger[0]["last"]],
			[{"musashi": full}, full, {"hero": "musashi", "amount": full}],
			"기록은 줄어든 체력만"
	)
	Probe.act.clear()
	bm._apply_status_to_enemy(1, "poison", full + 20)
	var tick: int = bm._enemy_status[1]["poison_dmg"]
	bm._tick_enemy_poison(1)
	ev = Probe.last("enemy_damaged")["ev"]
	_same(
			[ev["is_poison"], ev["amount"], ev["hp_lost"], bm.mech_damage_total(1)],
			[true, tick, full, {"musashi": full}],
			"넘친 독도 줄어든 체력만 기록한다"
	)
	_check(tick > full, "독이 실제로 체력을 넘겼다")
	_free(bm)


func _test_flags() -> void:
	# 실제 shared_mark 장치도 이 깃발을 든다. 깃발이 없는 전투를 보려고 이 검사 동안만 비워 둔다.
	Mechanics._scripts["shared_mark"] = null
	Mechanics._hooks["shared_mark"] = {}
	var flagged := func() -> Resource:
		var enemy := _enemy(false, [_intent(A.ATTACK, 10)])
		enemy.mechanics = [{"id": FLAG}]
		return enemy
	var bm: Variant = _battle([_enemy(), _enemy(false)])
	_check(not Mechanics.has_flag(bm, "no_mark_crit"), "깃발을 든 장치가 없다")
	bm.mech_spawn(flagged.call())
	_check(
			Mechanics.has_flag(bm, "no_mark_crit") and not Mechanics.has_flag(bm, "other"),
			"소환된 적의 깃발"
	)
	bm.mech_remove_enemy(2, "fled")
	_check(not Mechanics.has_flag(bm, "no_mark_crit"), "떠난 적의 깃발은 내려간다")
	bm.setup_battle([flagged.call(), _enemy(false)])
	_check(Mechanics.has_flag(bm, "no_mark_crit"), "새 전투의 깃발")
	bm._deal_damage_to_enemy(0, 99999)
	_check(not Mechanics.has_flag(bm, "no_mark_crit"), "죽은 적의 깃발은 내려간다")
	bm.setup_battle([flagged.call()])
	bm.setup_battle([_enemy(false)])
	_check(not Mechanics.has_flag(bm, "no_mark_crit"), "지난 전투의 깃발이 남지 않는다")
	_free(bm)
	# 표식이 찍힌 영웅을 때릴 때: 깃발이 없으면 표식이 치명타를 올리고, 있으면(적이든 전역이든) 올리지 않는다.
	for way: String in ["none", "enemy", "global"]:
		if way == "global":
			Mechanics._scripts["shared_mark"] = load(FLAG)
			Mechanics._hooks["shared_mark"] = {}
		for target: int in [Intent.TargetType.ALL, Intent.TargetType.RANDOM]:
			var hit := _intent(A.ATTACK, 10)
			hit.target = target
			var pack := [_enemy(false, [hit])]
			if way == "enemy":
				pack.append(flagged.call())
			bm = _battle(pack, ["musashi"], CritSpy)
			bm._run_one_enemy_turn(0, true)
			bm._hero_status["musashi"] = {"marked_by": [0]}
			bm._run_one_enemy_turn(0, true)
			_same(bm.marks, [false, way == "none"], "표식 치명타 (깃발 %s, 대상 %d)" % [way, target])
			_free(bm)
	Mechanics._scripts.erase("shared_mark")
	Mechanics._hooks.erase("shared_mark")


func _test_hook_promises() -> void:
	# 매혹으로 못 움직인 차례도 시작·끝에 불리고, 시작은 독보다 앞이다.
	for way: String in ["enthrall", "stun"]:
		var bm: Variant = _battle([_enemy(), _enemy(false)])
		bm._enemy_status[0][way] = 1
		bm._enemy_status[0]["poison_dmg"] = 1
		bm._enemy_status[0]["poison_dur"] = 2
		Probe.calls.clear()
		bm._run_one_enemy_turn(0, true)
		_same(
				Probe.names().slice(0, 2),
				["enemy_turn_start", "enemy_damaged"],
				way + ": 차례 시작이 독보다 먼저"
		)
		_same(
				[
					Probe.last("enemy_damaged")["ev"]["is_poison"] or way == "enthrall",
					Probe.names().back(),
					Probe.last("enemy_turn_end")["ev"],
				],
				[true, "enemy_turn_end", {"acted": false}],
				way + ": 못 움직인 차례의 끝"
		)
		_check(not Probe.names().has("before_intent"), way + ": 자기 행동은 없다")
		_free(bm)
	# 받는 피해 훅의 ctx 는 방어 태세 절반이 붙는 바로 그 계산이다.
	var guarded := _enemy()
	guarded.turn_modes = ["coil", "strike"]
	var bm: Variant = _battle([guarded])
	var full: int = bm.get_enemy_hp(0)
	Probe.act["enemy_incoming"] = func(_bm, _me, ev): ev["ctx"].mitigation.append(0.5)
	bm._deal_damage_to_enemy(0, 40)
	_same(
			[bm.get_enemy_hp(0), Probe.last("enemy_incoming")["ev"]["ctx"].mitigation],
			[full - 10, [0.5, 0.5]],
			"장치의 절반과 방어 태세의 절반이 한 계산에 든다"
	)
	_free(bm)
	# 충전 뒤 행동 하나하나가 before_intent 와 숫자 미리보기를 지난다.
	var burst := _intent(A.CHARGE_UP)
	burst.charge_turns = 1
	burst.payoff_intents = [_intent(A.ATTACK, 100), _intent(A.ATTACK, 200)]
	bm = _battle([_enemy(true, [burst])])
	var shown: Array = bm.get_enemy_current_intents(0)
	_same(shown.size(), 2, "화면이 읽는 의도는 뒤 행동 둘")
	Probe.calls.clear()
	for intent: Resource in shown:
		bm.get_intent_display_damage(0, intent)
	var asked: Array = Probe.calls.map(
			func(c: Dictionary) -> Array: return [c["hook"], c["ev"]["intent"], c["ev"]["preview"]]
	)
	_same(
			asked,
			[["enemy_outgoing", shown[0], true], ["enemy_outgoing", shown[1], true]],
			"뒤 행동마다 미리보기"
	)
	Probe.calls.clear()
	bm._run_one_enemy_turn(0, true)
	_same(
			Probe.calls.filter(
					func(c: Dictionary) -> bool: return c["hook"] == "before_intent"
			).map(func(c: Dictionary) -> Resource: return c["ev"]["intent"]),
			[bm.get_enemy(0).intent_pattern[0]] + shown,
			"뒤 행동마다 before_intent"
	)
	_free(bm)
	# 전체 공격도 주는 피해 훅은 의도당 한 번.
	var sweep := _intent(A.ATTACK, 10)
	sweep.target = Intent.TargetType.ALL
	bm = _battle([_enemy(true, [sweep])], ["musashi", "napoleon"])
	Probe.calls.clear()
	bm._run_one_enemy_turn(0, true)
	_same(
			[Probe.names().count("enemy_outgoing"), Probe.names().count("hero_damaged")],
			[1, 2],
			"전체 공격: 주는 피해 한 번, 맞는 영웅 둘"
	)
	_free(bm)
	# 차례 끝 훅은 의도 순번이 넘어간 뒤이고, 거기서 순번을 고치면 그대로 남는다.
	bm = _battle(
			[_enemy(
					true,
					[
						_intent(A.BUFF, 1, "block"),
						_intent(A.BUFF, 2, "block"),
						_intent(A.BUFF, 3, "block"),
					]
			)]
	)
	var seen: Array = []
	Probe.act["enemy_turn_end"] = func(b, me, _ev):
		seen.append(b._enemy_intent_index[me])
		b._enemy_intent_index[me] = 2
	bm._run_one_enemy_turn(0, true)
	_same(
			[seen, bm.get_enemy_current_intent(0).value],
			[[1], bm.get_enemy(0).intent_pattern[2].value],
			"차례 끝에서 다음 의도를 정한다"
	)
	_free(bm)
	# 기절한 영웅의 차례에도 불린다. 기절은 아직 줄지 않았다.
	bm = _battle([_enemy()], ["musashi"])
	bm._hero_status["musashi"] = {"stun": 1}
	var stuns: Array = []
	Probe.act["hero_turn_start"] = func(b, _me, ev): stuns.append(
			b._hero_status[ev["hero_id"]].get("stun", 0)
	)
	bm.start_player_turn()
	_same(stuns.slice(0, 2), [1, 0], "기절한 영웅의 차례와 그다음 차례")
	_free(bm)
	# 같은 장치가 전역이면서 적에게도 붙는다.
	Mechanics._scripts["shared_mark"] = Probe
	Mechanics._hooks["shared_mark"] = Mechanics.hooks_of(Probe.ID)
	var both := _enemy(false)
	both.mechanics = [{"id": "shared_mark", "n_x": 3}]
	bm = _battle([both])
	_same(Probe.calls.map(func(c: Dictionary) -> int: return c["me"]), [-1, 0], "전역과 명시가 함께 붙는다")
	bm.mech_state(-1, "shared_mark")["n"] = 1
	_same(
			[
				bm.mech_state(0, "shared_mark"),
				bm.mech_params(0, "shared_mark").get("n_x"),
				bm.mech_params(-1, "shared_mark"),
			],
			[{}, 3, {}],
			"상태와 매개변수는 따로"
	)
	_free(bm)
	Mechanics._scripts.erase("shared_mark")
	Mechanics._hooks.erase("shared_mark")
	# 가리는 답은 자기 답이 있는 적의 의도도 가린다. 자기 행동의 장치가 먼저 답해도 마찬가지다.
	bm = _battle([_enemy(true, [_intent(A.SPECIAL, 0, "mech:" + Probe.ID)]), _enemy()])
	Probe.act["intent_info"] = func(_bm, me, ev):
		return {"number": 5} if me == ev["index"] else {"hidden": true}
	_same(
			bm.mech_intent_info(0, bm.get_enemy_current_intent(0)),
			{"hidden": true},
			"자기 답보다 가리는 답이 먼저"
	)
	_free(bm)


# 자기 차례 도중에 스스로 떠나는 적: 행동 직전·차례 끝, 둘을 불러들이면서, 혼자일 때까지.
func _test_self_removal() -> void:
	for hook: String in ["before_intent", "enemy_turn_end"]:
		for spawns: int in [0, 2]:
			for answer: bool in [false, true]:
				var label := "%s 에서 퇴장 (소환 %d, 답 %s)" % [hook, spawns, answer]
				var bm: Variant = _battle([_enemy(), _enemy(false)])
				bm.start_player_turn()
				bm._enemy_status[0]["double_action"] = 1
				Probe.act[hook] = func(b, me, _ev):
					for _i in range(spawns):
						b.mech_spawn(_enemy(false, [], 100))
					b.mech_remove_enemy(me, "split")
					return answer
				Probe.calls.clear()
				var hp: int = bm.team_mgr.get_current_hp("musashi")
				bm._run_one_enemy_turn(0)
				_same(
						[bm._enemy_alive.count(true), bm.is_battle_active, bm._current_actor_id],
						[1 + spawns, true, ""],
						label
				)
				_check(
						not bm._turn_queue_at.has("enemy:0")
								and bm._turn_queue_at.size() == 2 + spawns,
						label + ": 차례 줄에 되살아나지 않는다"
				)
				_same(Probe.names().count(hook), 1, label + ": 떠난 뒤 다시 불리지 않는다")
				if hook == "before_intent":
					_same(
							[
								bm.team_mgr.get_current_hp("musashi"),
								Probe.names().has("enemy_turn_end"),
							],
							[hp, false],
							label + ": 남은 행동도 차례 끝 훅도 없다"
					)
				# 전투가 이어진다: 다음 차례들이 돌아 영웅에게 온다.
				Probe.act.clear()
				bm._run_next_actor_turn()
				_check(bm.is_player_turn and bm.is_battle_active, label + ": 다음 차례로 넘어간다")
				_free(bm)
		var alone: Variant = _battle([_enemy()])
		var ends: Array = []
		alone.battle_won.connect(func() -> void: ends.append("won"))
		alone.start_player_turn()
		Probe.act[hook] = func(b, me, _ev): b.mech_remove_enemy(me, "fled")
		alone.end_player_turn()
		_same(
				[ends, alone.is_battle_active, alone.is_player_turn],
				[["won"], false, false],
				hook + " 에서 마지막 적이 떠나면 한 번 이기고 멈춘다"
		)
		_free(alone)
	# 영웅 차례 시작에 마지막 적이 떠난다. 기절한 영웅이어도 차례를 더 돌리지 않는다.
	for stun: int in [0, 1]:
		var bm: Variant = _battle([_enemy()])
		var ends: Array = []
		bm.battle_won.connect(func() -> void: ends.append("won"))
		bm.hero_turn_skipped.connect(func(_hid: String) -> void: ends.append("skipped"))
		bm._hero_status["musashi"] = {"stun": stun}
		Probe.act["hero_turn_start"] = func(b, me, _ev): b.mech_remove_enemy(me, "fled")
		bm.start_player_turn()
		_same(
				[ends, bm.is_battle_active, bm.turn_count, Probe.names().count("battle_end")],
				[["won"], false, 1, 1],
				"영웅 차례 시작에 이긴다 (기절 %d)" % stun
		)
		_check(not _play(bm, _card("musashi", 5), 0), "끝난 전투에서는 카드를 낼 수 없다")
		bm.end_player_turn()
		_same([ends, bm.turn_count], [["won"], 1], "끝난 뒤 차례 종료를 눌러도 그대로다")
		_free(bm)


# ─── 시그니처 문구 ───

func _test_signature_text() -> void:
	_same(Signatures.desc_key("greek"), "signature.greek.desc", "신화 설명 키")
	_same(Signatures.desc_key("kekkai"), "battle.signature.kekkai.desc", "시그니처 설명 키")
	_same(
			[
				Signatures.sig_of("battle.signature.hubris.desc"),
				Signatures.sig_of("signature.norse.desc"),
				Signatures.sig_of("synergy.joan_yi.desc"),
				Signatures.sig_of("battle.signature.hubris.toast"),
			],
			["hubris", "norse", "", ""],
			"키에서 이름 읽기"
	)
	for sig: String in Signatures.MYTHOLOGIES + [
		"hubris",
		"ragnarok",
		"egyptian_curse",
		"karma",
		"yin_yang",
		"kekkai",
	]:
		var text: String = str(TranslationServer.translate(Signatures.desc_key(sig)))
		_check(
				text != Signatures.desc_key(sig) and text.replace(
						"%%", ""
				).count("%d") + text.count("%s") == Signatures.desc_args(sig).size(),
				sig + " 서식 자리와 값의 수가 같다"
		)

# ─── 동작 불변 ───

func _test_unchanged() -> void:
	var attach := func(id: String) -> Callable:
		return func(pack: Array) -> void:
			for enemy in pack:
				enemy.mechanics.append({"id": id})
	for case: Array in Trace.CASES:
		Probe.reset()
		var plain := Trace.run(case)
		_check(plain.size() > 20, "%s 기록이 비지 않았다" % case[2][0])
		_check(plain == Trace.run(case, attach.call(BLANK)), "%s: 빈 장치를 붙여도 전투가 같다" % case[2][0])
		_check(
				plain == Trace.run(case, attach.call(Probe.ID)),
				"%s: 모든 훅을 듣기만 하는 장치를 붙여도 전투가 같다" % case[2][0]
		)
		_check(Probe.calls.size() > 20, "%s: 듣는 장치가 실제로 불렸다" % case[2][0])

# ─── 전투 화면 ───

func _chips(box: Node) -> Array:
	return box.get_children().filter(
			func(n: Node) -> bool: return n.has_meta(
					"mech_readout"
			) and not n.is_queued_for_deletion()
	)


func _texts(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
	)


func _test_screen() -> void:
	var sm := root.get_node("SaveManager")
	if not ProjectSettings.globalize_path(sm.SAVE_PATH).get_base_dir().get_file().begins_with(
			"STSL-tutorial-validation-"
	):
		_check(false, "tools/run_live_balance_checks.sh 로 실행할 것 (저장 폴더 격리)")
		return
	Probe.reset()
	var bm := root.get_node("BattleManager")
	var gm := root.get_node("GameManager")
	var tm := root.get_node("TeamManager")
	var dm := root.get_node("DeckManager")
	gm.reset()
	tm.clear()
	dm.clear()
	tm.add_hero(gm._make_hero_by_id("musashi"))
	for card in load("res://resources/cards/cards_musashi.gd").starter_deck():
		dm.add_card_to_deck(card)
	var pack: Array = []
	for i in range(2):
		var enemy := _enemy(true, [_intent(A.ATTACK, 100)])
		enemy.speed = 1
		enemy.enemy_name = "enemy.greek.satyr"
		enemy.character_scene = load("res://characters/enemies/enemy_placeholder.tscn")
		pack.append(enemy)
	pack[1].art_id = "enemy.greek.hydra"
	var tip := "battle.weakness.tooltip"
	Probe.act["readouts"] = func(_bm, me): return [
		{
			"icon": "status:vulnerable",
			"text": "12",
			"tip_key": tip,
			"color": Color.RED,
			"gray": 0.6,
		},
		{"icon": "", "text": "x"},
	] if me == 0 else []
	Probe.act["hero_readouts"] = func(_bm, me, _hero_id): return [{
		"icon": "intent:warning",
		"text": "2",
		"tip_key": tip,
	}] if me == 1 else []
	Probe.act["intent_info"] = func(_bm, me, ev): return {
		"icon": "intent:debuff",
		"number": 77,
		"tip_key": tip,
	} if me == 0 and ev["index"] == 0 else {}
	gm.pending_enemies = pack
	Engine.time_scale = 8
	change_scene_to_file("res://scenes/battle/battle_scene.tscn")
	var deadline := Time.get_ticks_msec() + 20000
	while not bm.is_player_turn and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(bm.is_player_turn, "전투 화면이 영웅 차례까지 간다")
	if not bm.is_player_turn:
		return
	var scene: Variant = current_scene
	bm.mech_notify("")
	await process_frame
	var tip_text: String = str(TranslationServer.translate(tip))
	var enemy_box: Node = scene.board.enemy_status_boxes[0]
	var chips := _chips(enemy_box)
	_same(chips.size(), 2, "적 표시 칩(Q1)")
	if chips.size() == 2:
		_same(
				chips[0].find_children("*", "TextureRect", true, false).map(
						func(t: TextureRect) -> Texture2D: return t.texture
				),
				[root.get_node("IconUtils").get_status_icon("vulnerable")],
				"칩 아이콘"
		)
		_same([_texts(chips[0]), _texts(chips[1])], [["12"], ["x"]], "칩 글자")
		_same(
				[chips[0].get_meta("_sacred_tip", ""), chips[1].has_meta("_sacred_tip")],
				[tip_text, false],
				"칩 툴팁"
		)
	_same(_chips(scene.board.enemy_status_boxes[1]).size(), 0, "다른 적에는 칩이 없다")
	var hero_chips := _chips(scene.board.hero_status_boxes["musashi"])
	_same(hero_chips.map(func(c: Node) -> Array: return _texts(c)), [["2"]], "영웅 표시 칩(Q2)")
	var intent_box: Node = scene._enemy_nodes[0]["intent_box"]
	_same(_texts(intent_box), ["77"], "의도 숫자(Q3)")
	_same(
			[
				intent_box.get_child(0).get_meta("_sacred_tip", ""),
				scene._enemy_nodes[0]["btn"].get_meta("_sacred_tip", ""),
			],
			[tip_text, tip_text],
			"의도 툴팁(Q3)"
	)
	_same(
			_texts(scene._enemy_nodes[1]["intent_box"]),
			[str(bm.combat_literal(100))],
			"장치가 말하지 않은 의도는 그대로"
	)
	var node: Node = scene._enemy_char_nodes[0]
	_check(is_equal_approx(node._flash_mat.get_shader_parameter("desat"), 0.6), "회색 표시")
	_same(
			[node._enemy_id, scene._enemy_char_nodes[1]._enemy_id],
			["greek_satyr", "greek_hydra"],
			"art_id 가 그림을 정한다"
	)
	# 장치 상태가 바뀌면 mech_notify 로 다시 그린다. 가려진 의도, 감춘 상태 키, 원색 복귀.
	Probe.act["readouts"] = func(_bm, _me): return []
	Probe.act["hero_readouts"] = func(_bm, _me, _hero_id): return []
	Probe.act["intent_info"] = func(_bm, _me, ev):
		return {"hidden": true} if ev["index"] == 0 else {}
	bm._enemy_status[0]["mech_probe_secret"] = 5
	bm._hero_status["musashi"] = {"mech_probe_secret": 5}
	bm.mech_notify("enemy_0")
	await process_frame
	_same(
			[_chips(enemy_box).size(), enemy_box.get_child_count()],
			[0, 0],
			"칩이 사라지고 mech_ 상태는 그리지 않는다"
	)
	_same(_chips(scene.board.hero_status_boxes["musashi"]).size(), 1, "알린 대상만 다시 그린다")
	bm.mech_notify("musashi")
	await process_frame
	_same(scene.board.hero_status_boxes["musashi"].get_child_count(), 0, "영웅도 다시 그린다")
	var hidden_tip: String = str(TranslationServer.translate("mech.hidden_intent.tip"))
	_check(hidden_tip != "mech.hidden_intent.tip", "가려진 의도 문구가 번역돼 있다")
	_same(
			[
				intent_box.get_child_count(),
				_texts(intent_box),
				intent_box.get_child(0).get_meta("_sacred_tip", ""),
				scene._enemy_nodes[0]["btn"].get_meta("_sacred_tip", ""),
			],
			[1, [], hidden_tip, hidden_tip],
			"가려진 의도는 칩 하나"
	)
	_check(is_zero_approx(node._flash_mat.get_shader_parameter("desat")), "원색으로 돌아온다")
	# 알림 하나로 체력 막대·숫자·방어도 다시 그린다. 칩 글자는 번역하지 않는다.
	bm._enemy_hp[0] = bm.get_enemy(0).max_hp / 2
	bm._enemy_block[0] = 13
	Probe.act["readouts"] = func(_bm, me): return [{"text": tip}] if me == 0 else []
	Probe.act["hero_readouts"] = func(_bm, me, _hero_id): return [{"text": tip}] if me == 0 else []
	bm.mech_notify("enemy_0")
	bm.mech_notify("musashi")
	await process_frame
	var drawn: Dictionary = scene._enemy_nodes[0]
	_check(
			drawn["hp_lbl"].text.begins_with("%d /" % bm._enemy_hp[0])
					and drawn["block_lbl"].text.contains("13"),
			"알림 뒤 체력·방어 숫자"
	)
	_check(
			is_equal_approx(
					drawn["hp_bar"].get_node("Fill").size.x,
					drawn["hp_bar"].size.x * bm._enemy_hp[0] / float(bm.get_enemy(0).max_hp)
			),
			"알림 뒤 체력 막대"
	)
	_same(
			[
				_chips(enemy_box).map(_texts),
				_chips(scene.board.hero_status_boxes["musashi"]).map(_texts),
			],
			[[[tip]], [[tip]]],
			"칩 글자는 적은 그대로"
	)
	for icon: String in [
		"ui:lock_icon",
		"ui:clock",
		"status:death_rattle",
		"intent:charge_up",
		"intent:stun",
	]:
		_check(scene.panels.intents.IconDisc.texture_of(icon) != null, "아이콘 " + icon)
	bm.mech_toast.emit(0, tip, [], "signature:hubris")
	bm.mech_toast.emit(0, tip, [], "")
	var toasts := get_nodes_in_group("mech_toast")
	_check(
			toasts.size() == 2
					and _texts(toasts[0]) == [tip_text]
					and toasts[1].position.y > toasts[0].position.y,
			"알림 두 개가 겹치지 않는다"
	)
	# 소환된 적도 같은 규칙으로 그려진다.
	Probe.act["readouts"] = func(_bm, me): return [{"text": "n"}] if me == 2 else []
	var summoned := _enemy()
	summoned.enemy_name = "enemy.greek.satyr"
	summoned.art_id = "enemy.greek.medusa"
	summoned.character_scene = load("res://characters/enemies/enemy_placeholder.tscn")
	_same(bm.mech_spawn(summoned), 2, "화면이 있는 전투에서 소환")
	await process_frame
	_same(
			[
				_chips(scene.board.enemy_status_boxes[2]).size(),
				scene._enemy_char_nodes[2]._enemy_id,
			],
			[1, "greek_medusa"],
			"소환된 적의 칩과 그림"
	)
	bm.mech_remove_enemy(2, "fled")
	await process_frame
	_check(
			_chips(scene.board.enemy_status_boxes[2]).is_empty() and bm.is_battle_active,
			"떠난 적의 칩이 사라진다"
	)
	Engine.time_scale = 1
