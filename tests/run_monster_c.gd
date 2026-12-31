extends SceneTree
# 묶음 C 검사 — 충전 끊기(charge_break), 카드 도둑(card_thief), 표식(shared_mark). 지금 수치.
# 실행: bash tools/run_live_balance_checks.sh run_monster_c
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const Monsters := preload("res://resources/monster_catalog.gd")
const Counters := preload("res://resources/enemies/elite_counters.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const A := Intent.ActionType
const T := Intent.TargetType

var passed := 0
var failed := 0
var toasts: Array = []  # [문구 키, 인자]


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_charge_threshold()
	_test_charge_grades()
	_test_charge_what_counts()
	_test_charge_factories()
	_test_charge_with_counter_card()
	_test_charge_death_and_solo()
	_test_thief_returns()
	_test_thief_edges()
	_test_mark_damage()
	_test_mark_rules()
	_test_coverage()
	await _test_screen()
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await create_timer(0.3).timeout
	print("Monster C: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 (적 수치는 옛 단위 ×10, 영웅 체력은 그대로) ───

func _intent(type: int, value: int = 0, status: String = "", target: int = T.LOWEST_HP) -> Resource:
	var intent := Intent.new()
	intent.action_type = type
	intent.value = value
	intent.status_type = status
	intent.target = target
	return intent


func _enemy(intents: Array, hp: int = 1000) -> Resource:
	var enemy := Enemy.new()
	enemy.max_hp = hp
	enemy.signatures_enabled = false
	enemy.intent_pattern = intents
	return enemy


func _attacker(value: int = 200, target: int = T.LOWEST_HP) -> Resource:
	return _enemy([_intent(A.ATTACK, value, "", target)])


# 공격 5 → 충전 2턴 뒤 강타 30 → 공격 5
func _charger(params: Dictionary = {}, grade: int = Enemy.Grade.NORMAL) -> Resource:
	var charge := _intent(A.CHARGE_UP)
	charge.charge_turns = 2
	charge.payoff_intents = [_intent(A.ATTACK, 300)]
	var enemy := _enemy([_intent(A.ATTACK, 50), charge, _intent(A.ATTACK, 50)])
	enemy.grade = grade
	if not params.is_empty():
		enemy.mechanics = [{"id": "charge_break"}.merged(params)]
	return enemy


func _thief(count: int = 1) -> Resource:
	return _enemy([_intent(A.SPECIAL, count, "remove_card")])


func _marker(then: int = 400) -> Resource:
	return _enemy([_intent(A.MARK_TARGET), _intent(A.ATTACK, then)])


func _battle(enemies: Array, ids: Array = ["musashi"], hero_hp: int = 100) -> Object:
	toasts.clear()
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in ids:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = hero_hp
		bm.team_mgr.add_hero(hero)
	bm.setup_battle(enemies)
	bm.mech_toast.connect(
			func(_i: int, key: String, args: Array, _icon: String) -> void: toasts.append(
					[key, args]
			)
	)
	return bm


# 충전이 의도에 뜬 상태의 전투
func _charging_battle(enemy: Resource) -> Object:
	var bm: Variant = _battle([enemy])
	bm._enemy_intent_index[0] = 1
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _turn(bm: Object, me: int = 0) -> void:
	bm._run_one_enemy_turn(me, true)


func _hp(bm: Object, id: String = "musashi") -> int:
	return bm.team_mgr.get_current_hp(id)


func _stun(bm: Object, me: int = 0) -> int:
	return bm._enemy_status[me].get("stun", 0)


func _state(bm: Object, id: String = "charge_break", me: int = 0) -> Dictionary:
	return bm.mech_state(me, id)


func _chip_text(bm: Object, me: int = 0) -> Array:
	return bm.mech_enemy_readouts(me).map(func(r: Dictionary) -> String: return r["text"])


func _deck(bm: Object, owner: String = "musashi", count: int = 5) -> Array:
	var cards: Array = []
	for i in range(count):
		var card := Card.new()
		card.owner_id = owner
		card.card_name = "card_%d" % i
		cards.append(card)
	bm.deck_mgr._heroes[owner]["draw"].assign(cards)
	return cards


# 덱의 카드가 빠지거나 겹치지 않고 정확히 그대로인가
func _whole(bm: Object, cards: Array) -> bool:
	var full: Array = bm.deck_mgr.get_full_deck()
	return full.size() == cards.size() and cards.all(
			func(c: Resource) -> bool: return full.count(c) == 1
	)


# ─── C1 충전 끊기 ───

func _test_charge_threshold() -> void:
	var bm: Variant = _battle([_charger()])
	bm._deal_damage_to_enemy(0, 50)
	_same([_stun(bm), bm.mech_enemy_readouts(0)], [0, []], "충전 중이 아니면 세지 않는다")
	bm._enemy_hp[0] = 1000
	_turn(bm)
	bm._deal_damage_to_enemy(0, 39)
	var chip: Dictionary = bm.mech_enemy_readouts(0)[0]
	_same(
			[_stun(bm), chip["text"], chip["tip_key"], chip["tip_args"], chip["icon"]],
			[0, "39/40", "mech.charge_break.tip", [1, 40], "intent:charge_up"],
			"문턱 직전"
	)
	var told: Array = []
	bm.mech_changed.connect(func(who: String) -> void: told.append(who))
	bm._deal_damage_to_enemy(0, 1)
	_same(
			[
				_stun(bm),
				bm._enemy_status[0].has("charge_remaining"),
				bm._enemy_intent_index[0],
				bm.mech_enemy_readouts(0),
				_state(bm)["breaks"],
			],
			[1, false, 0, [], 1],
			"문턱에서 끊긴다"
	)
	_same([toasts, told], [[["mech.charge_break.toast", []]], ["enemy_0"]], "알림과 화면 갱신")
	var hp: int = _hp(bm)
	_turn(bm)
	_same([_hp(bm), _stun(bm), bm._enemy_intent_index[0]], [hp, 0, 0], "다음 차례를 쉬고 패턴 처음부터")
	# 두 번째는 처음 문턱의 150%
	_turn(bm)
	bm._deal_damage_to_enemy(0, 59)
	_same([_stun(bm), _chip_text(bm)], [0, ["59/60"]], "두 번째 문턱 직전")
	bm._deal_damage_to_enemy(0, 1)
	_same([_stun(bm), _state(bm)["breaks"]], [1, 2], "두 번째 문턱")
	bm.setup_battle([_charger()])
	_same([_state(bm), bm.mech_enemy_readouts(0)], [{}, []], "새 전투는 빈 상태로 시작한다")
	_free(bm)
	# 라운드마다 0 부터
	bm = _charging_battle(_charger())
	bm._deal_damage_to_enemy(0, 39)
	_turn(bm)
	_same(
			[_chip_text(bm), bm._enemy_status[0]["charge_remaining"]],
			[["0/40"], 1],
			"적 차례가 지나면 0 부터"
	)
	bm._deal_damage_to_enemy(0, 39)
	_same([_stun(bm), _chip_text(bm)], [0, ["39/40"]], "지난 라운드 피해는 합치지 않는다")
	_turn(bm)
	_same(
			[_hp(bm), bm._enemy_intent_index[0], bm.mech_enemy_readouts(0)],
			[70, 2, []],
			"못 끊으면 강타가 나간다"
	)
	_free(bm)


func _test_charge_grades() -> void:
	for case: Array in [
		[Enemy.Grade.NORMAL, {}, 40],
		[Enemy.Grade.ELITE, {}, 20],
		[Enemy.Grade.BOSS, {}, 20],
		[Enemy.Grade.BOSS, {"pct_break": 30}, 30],
	]:
		var enemy := _charger(case[1], case[0])
		var bm: Variant = _charging_battle(enemy)
		bm._deal_damage_to_enemy(0, case[2] - 1)
		_same(
				[_stun(bm), _chip_text(bm)],
				[0, ["%d/%d" % [case[2] - 1, case[2]]]],
				"등급 %d %s 직전" % [case[0], case[1]]
		)
		bm._deal_damage_to_enemy(0, 1)
		_same(_stun(bm), 1, "등급 %d %s 문턱" % [case[0], case[1]])
		_same(Mechanics.describe(enemy).filter(
				func(d: Dictionary) -> bool: return d["id"] == "charge_break"
		),
			[{
				"id": "charge_break",
				"name_key": "mech.charge_break.name",
				"desc_key": "mech.charge_break.desc",
				"desc_args": [case[2], 50],
			}], "설명의 숫자")
		_free(bm)
	var off: Variant = _charging_battle(_charger({"off": true}))
	off._deal_damage_to_enemy(0, 90)
	_same(
			[
				off.mech_has(0, "charge_break"),
				_stun(off),
				off.mech_enemy_readouts(0),
				off.mech_is_charging(0),
			],
			[false, 0, [], true],
			"off 면 칩도 판정도 없다"
	)
	_free(off)


func _test_charge_what_counts() -> void:
	var bm: Variant = _charging_battle(_charger())
	bm._enemy_block[0] = 10
	bm._deal_damage_to_enemy(0, 45)
	_same([_state(bm)["dmg"], _stun(bm)], [35, 0], "방어로 막힌 피해는 세지 않는다")
	_free(bm)
	# 독이 차례 시작에 문턱을 채우면 그 차례의 강타가 나가지 않는다.
	bm = _charging_battle(_charger())
	_turn(bm)
	bm._deal_damage_to_enemy(0, 35)
	bm._enemy_status[0].merge({"poison_dmg": 5, "poison_dur": 3}, true)
	_turn(bm)
	_same(
			[_hp(bm), _stun(bm), bm._enemy_intent_index[0], _state(bm)["breaks"]],
			[100, 0, 0, 1],
			"독으로 끊으면 그 차례를 쉰다"
	)
	_free(bm)
	bm = _charging_battle(_charger())
	bm._enemy_status[0]["invuln"] = 1
	bm._deal_damage_to_enemy(0, 90)
	_same([_state(bm).get("dmg", 0), _stun(bm), _chip_text(bm)], [0, 0, ["0/40"]], "무적이면 0")
	_free(bm)
	# 강타를 때리다 반사로 받은 피해는 세지 않는다.
	bm = _charging_battle(_charger({"pct_break": 20}))
	_turn(bm)
	bm._hero_status["musashi"] = {"counter_pending": 1}
	_turn(bm)
	_same(
			[
				bm.get_enemy_hp(0),
				_stun(bm),
				bm._enemy_intent_index[0],
				_state(bm)["breaks"] if _state(bm).has("breaks") else 0,
			],
			[70, 0, 2, 0],
			"강타 중의 반사"
	)
	_same([_state(bm)["dmg"], _state(bm)["acting"]], [0, false], "차례가 끝나면 정리된다")
	_free(bm)
	# 다른 적이 맞은 피해는 세지 않는다.
	bm = _battle([_charger(), _attacker()])
	bm._enemy_intent_index[0] = 1
	bm._deal_damage_to_enemy(1, 60)
	_same([_state(bm).get("dmg", 0), _stun(bm)], [0, 0], "다른 적의 피해")
	_free(bm)
	# 반한 차례에 충전 의도를 지나가면 낡은 charge_remaining 이 남아도 칩이 없다.
	bm = _battle([_charger(), _attacker()])
	bm._enemy_intent_index[0] = 1
	_turn(bm)
	bm._enemy_status[0]["enthrall"] = 1
	_turn(bm)
	bm._deal_damage_to_enemy(0, 60)
	_same(
			[bm._enemy_intent_index[0], bm.mech_enemy_readouts(0), _stun(bm)],
			[2, [], 0],
			"반한 뒤에는 충전 중이 아니다"
	)
	_free(bm)


func _test_charge_factories() -> void:
	var ChargeBreak: GDScript = load("res://resources/enemies/mechanics/charge_break.gd")
	for case: Array in [
		["japanese/japanese_normals.gd", "hannya", 28], ["greek/greek_act1.gd", "medusa", 68],
		["norse/norse_act2.gd", "troll_warrior", 82],
		["egyptian/egyptian_act1.gd", "sekhmet", 90], ["greek/greek_act3.gd", "kronos", 104],
	]:
		var bm: Variant = _battle([load("res://resources/enemies/" + case[0]).call(case[1], null)])
		_same(
				[bm.mech_has(0, "charge_break"), ChargeBreak.threshold(bm, 0)],
				[true, case[2]],
				"실제 문턱 " + case[1]
		)
		_free(bm)
	var alone: Resource = load("res://resources/enemies/greek/greek_act1.gd").medusa(null)
	Counters.fit_party(alone, 1)
	var bm: Variant = _battle([alone])
	_same(ChargeBreak.threshold(bm, 0), 23, "혼자 만난 메두사")
	_free(bm)


func _test_charge_with_counter_card() -> void:
	var boss := _charger({}, Enemy.Grade.BOSS)
	boss.counter_window_intent = {"enabled": true}
	var bm: Variant = _charging_battle(boss)
	bm._deal_damage_to_enemy(0, 5)
	var card := Card.new()
	card.owner_id = "musashi"
	var effect := Effect.new()
	effect.effect_type = Effect.EffectType.COUNTER_REFLECT
	card.effects = [effect]
	bm._apply_card_effects(card, 0)
	_same(
			[_stun(bm), bm._enemy_intent_index[0], _state(bm).get("breaks", 0), toasts],
			[1, 0, 0, []],
			"카운터 카드는 문턱과 무관하게 끊고 문턱을 올리지 않는다"
	)
	_turn(bm)
	bm._enemy_intent_index[0] = 1
	_same(_chip_text(bm), ["0/20"], "카운터 뒤의 문턱")
	_free(bm)


func _test_charge_death_and_solo() -> void:
	var bm: Variant = _charging_battle(_charger())
	var won: Array = []
	bm.battle_won.connect(func() -> void: won.append(true))
	bm._enemy_hp[0] = 40
	bm._deal_damage_to_enemy(0, 45)
	_same(
			[bm.is_enemy_alive(0), toasts, _stun(bm), won, bm.mech_enemy_readouts(0)],
			[false, [], 0, [true], []],
			"문턱을 넘기며 쓰러뜨리면 알림 없이 이긴다"
	)
	_free(bm)
	var medusa: Resource = load("res://resources/enemies/greek/greek_act1.gd").medusa(null)
	Counters.fit_party(medusa, 1)
	bm = _battle([medusa], ["musashi"], 1000)
	var rounds := 0
	var broke := 0
	while bm.is_battle_active and rounds < 30:
		rounds += 1
		bm._deal_damage_to_enemy(0, 23 if bm.mech_is_charging(0) else 5)
		if bm.is_battle_active:
			broke = int(_state(bm).get("breaks", 0))
			_turn(bm)
	_check(
			not bm.is_battle_active and rounds < 30 and broke >= 1 and _hp(bm) > 0,
			"혼자서도 메두사를 끊어 가며 이긴다 (%d차례, %d번 끊음)" % [rounds, broke]
	)
	_free(bm)


# ─── C2 카드 도둑 ───

func _test_thief_returns() -> void:
	for way: String in ["hit", "poison"]:
		var bm: Variant = _battle([_thief(), _attacker()])
		var cards := _deck(bm)
		_same(bm.mech_enemy_readouts(0), [], "빼앗기 전에는 칩이 없다")
		_turn(bm)
		var held: Array = _state(bm, "card_thief")["cards"]
		_same(
				[held.size(), bm._enemy_stolen_cards, bm.deck_mgr.get_full_deck().size()],
				[1, held, 4],
				"한 장을 빼앗겼다"
		)
		var chip: Dictionary = bm.mech_enemy_readouts(0)[0]
		_same(
				[chip["icon"], chip["text"], chip["tip_key"], chip["tip_args"]],
				["intent:special", "1", "mech.card_thief.tip", [1, held[0].card_name]],
				"가진 카드 칩"
		)
		var back: Resource = held[0]
		if way == "hit":
			bm._deal_damage_to_enemy(0, 100)
		else:
			bm._enemy_status[0].merge({"poison_dmg": 100, "poison_dur": 3}, true)
			_turn(bm)
		_same(
				[bm.deck_mgr.get_hand("musashi"), bm._enemy_stolen_cards, bm.is_battle_active],
				[[back], [], true],
				"주인의 손으로 돌아온다 (%s)" % way
		)
		_same(
				[toasts, _state(bm, "card_thief")["cards"]],
				[[["mech.card_thief.toast", [1]]], []],
				"되찾은 알림 (%s)" % way
		)
		_check(_whole(bm, cards), "덱 5장이 그대로다 (%s)" % way)
		_free(bm)
	# 도둑 둘은 저마다 가진 카드만 돌려준다.
	var two: Variant = _battle([_thief(), _thief()])
	var deck := _deck(two)
	_turn(two, 0)
	_turn(two, 1)
	var mine: Resource = _state(two, "card_thief", 0)["cards"][0]
	var other: Resource = _state(two, "card_thief", 1)["cards"][0]
	two._deal_damage_to_enemy(0, 100)
	_same(
			[two.deck_mgr.get_hand("musashi"), two._enemy_stolen_cards],
			[[mine], [other]],
			"쓰러진 도둑의 카드만"
	)
	# 마지막 도둑을 잡고 이긴다: 겹치거나 빠진 카드가 없다.
	two._deal_damage_to_enemy(1, 100)
	_check(
			not two.is_battle_active and _whole(two, deck) and two._enemy_stolen_cards.is_empty(),
			"마지막 적이 도둑이어도 덱이 정확하다"
	)
	_free(two)
	# 주인의 차례에 잡으면 뽑은 카드처럼 알리고, 다른 영웅의 차례면 손만 늘어난다.
	for actor: String in ["musashi", "napoleon"]:
		var bm: Variant = _battle([_thief(2), _attacker()], ["musashi", "napoleon"])
		_deck(bm)
		_turn(bm)
		var drawn: Array = []
		var changed: Array = []
		bm.deck_mgr.card_drawn.connect(func(c: Resource) -> void: drawn.append(c))
		bm.deck_mgr.hand_changed.connect(func() -> void: changed.append(true))
		bm._current_actor_id = "hero:" + actor
		bm._deal_damage_to_enemy(0, 100)
		_same(
				[
					drawn.size(),
					changed.size(),
					bm.deck_mgr.get_hand("musashi").size(),
					bm.deck_mgr.get_hand("napoleon").size(),
				],
				[2 if actor == "musashi" else 0, 1, 2, 0],
				actor + " 차례에 되찾기"
		)
		_free(bm)


func _test_thief_edges() -> void:
	# 주인이 쓰러져 있으면 전투 끝에 돌아온다.
	var bm: Variant = _battle([_thief(), _attacker()], ["musashi", "napoleon"])
	var cards := _deck(bm)
	_turn(bm)
	bm.team_mgr.take_damage("musashi", 9999)
	bm._deal_damage_to_enemy(0, 100)
	_same(
			[bm.deck_mgr.get_hand("musashi"), bm._enemy_stolen_cards.size(), toasts],
			[[], 1, []],
			"주인이 쓰러졌으면 남겨 둔다"
	)
	bm._deal_damage_to_enemy(1, 100)
	_check(
			not bm.is_battle_active and bm._enemy_stolen_cards.is_empty() and _whole(bm, cards),
			"전투 끝에 돌아온다"
	)
	_free(bm)
	# 도둑이 살아 있는 채 진 전투
	bm = _battle([_thief()])
	cards = _deck(bm)
	_turn(bm)
	bm._deal_damage_to_hero("musashi", 9999)
	_check(
			not bm.is_battle_active and bm._enemy_stolen_cards.is_empty() and _whole(bm, cards),
			"져도 카드는 돌아온다"
	)
	_free(bm)
	# 떠난 도둑은 그 자리에서 돌려주지 않는다.
	bm = _battle([_thief(), _attacker()])
	cards = _deck(bm)
	_turn(bm)
	bm.mech_remove_enemy(0, "fled")
	_same([bm.deck_mgr.get_hand("musashi"), bm._enemy_stolen_cards.size()], [[], 1], "떠난 도둑")
	bm.debug_instant_win()
	_check(_whole(bm, cards), "떠난 도둑의 카드도 전투 끝에 돌아온다")
	bm.setup_battle([_thief()])
	_same([_state(bm, "card_thief"), bm._enemy_stolen_cards], [{}, []], "새 전투는 빈 상태로 시작한다")
	_free(bm)
	# 빈손으로 쓰러진 도둑은 조용하다.
	bm = _battle([_thief(), _attacker()])
	bm._deal_damage_to_enemy(0, 100)
	_same(toasts, [], "빼앗은 것이 없으면 알림도 없다")
	_free(bm)
	bm = _battle([_thief(), _enemy([_intent(A.SPECIAL, 1, "cleanse_poison")])])
	var info: Dictionary = bm.mech_intent_info(0, bm.get_enemy_current_intent(0))
	_same(
			[info.get("tip_key"), info.get("tip_args"), info.get("number")],
			["mech.card_thief.intent_tip", [1], 1],
			"빼앗기 의도"
	)
	_same(bm.mech_intent_info(1, bm.get_enemy_current_intent(1)), {}, "다른 특수 행동은 건드리지 않는다")
	_free(bm)
	bm = _battle([load("res://resources/enemies/norse/norse_act3.gd").valkyrie(null), _attacker()])
	_deck(bm)
	var pattern: Array = bm.get_enemy(0).intent_pattern
	bm._enemy_intent_index[0] = pattern.find_custom(
			func(i: Resource) -> bool: return i.action_type == A.SPECIAL
	)
	_turn(bm)
	_same(_chip_text(bm), ["2"], "발키리는 두 장을 빼앗는다")
	bm._deal_damage_to_enemy(0, 9999)
	_same(bm.deck_mgr.get_hand("musashi").size(), 2, "발키리를 잡으면 두 장이 돌아온다")
	_free(bm)


# ─── C21 표식 ───

func _test_mark_damage() -> void:
	var bm: Variant = _battle(
			[_marker(), _attacker(), _attacker(100, T.ALL)], ["musashi", "napoleon"], 1000
	)
	bm.team_mgr.take_damage("musashi", 10)
	var lost := func(id: String, me: int) -> int:
		var before: int = _hp(bm, id)
		_turn(bm, me)
		return before - _hp(bm, id)
	_turn(bm, 0)
	_same(
			[
				bm._hero_status["musashi"]["marked_by"],
				bm._hero_status.get("napoleon", {}).get("marked_by", []),
			],
			[[0], []],
			"체력이 가장 낮은 영웅을 찍는다"
	)
	_same(lost.call("musashi", 0), 60, "찍은 적의 공격 40 → 60")
	_same(lost.call("musashi", 1), 30, "찍지 않은 적의 공격 20 → 30")
	var other_hp: int = _hp(bm, "napoleon")
	_same([lost.call("musashi", 2), other_hp - _hp(bm, "napoleon")], [15, 10], "전체 공격은 찍힌 영웅만 +50%")
	bm._hero_block["musashi"] = 30
	bm._enemy_intent_index[0] = 1
	_same([lost.call("musashi", 0), bm._hero_block["musashi"]], [30, 0], "늘어난 피해에서 방어를 뺀다")
	bm._hero_status["musashi"]["vulnerable"] = 2
	bm._enemy_intent_index[0] = 1
	_same(lost.call("musashi", 0), 80, "취약과 합산 (×2.0)")
	bm._hero_status["musashi"]["vulnerable"] = 0
	bm._hero_status["musashi"]["marked_by"] = [0, 1]
	bm._enemy_intent_index[0] = 1
	_same(lost.call("musashi", 0), 60, "두 적이 찍어도 +50% 한 번")
	bm._hero_status["musashi"]["marked_by"] = [0]
	var hp: int = _hp(bm)
	bm._deal_damage_to_hero("musashi", 20, "thorns")
	_same(hp - _hp(bm), 20, "때린 적이 없는 피해에는 붙지 않는다")
	bm._deal_damage_to_enemy(0, 100)
	_same(
			[bm._hero_status["musashi"]["marked_by"], lost.call("musashi", 1)],
			[[], 20],
			"찍은 적을 쓰러뜨리면 풀린다"
	)
	_free(bm)
	# 찍히지 않은 영웅
	bm = _battle([_marker(), _attacker()], ["musashi", "napoleon"], 1000)
	bm._hero_status["napoleon"] = {"marked_by": [0]}
	bm.team_mgr.take_damage("musashi", 10)
	_turn(bm, 1)
	_same([_hp(bm), _hp(bm, "napoleon")], [970, 1000], "찍히지 않은 영웅은 그대로 20")
	bm.setup_battle([_attacker()])
	_same(
			[
				bm._hero_status.get("napoleon", {}).get("marked_by", []),
				bm.mech_has_global("shared_mark"),
			],
			[[], true],
			"새 전투에 표식이 남지 않는다"
	)
	_free(bm)
	# 실제 발키리: 표식 → 공격 60 (혼자 싸워도 진행된다)
	bm = _battle(
			[load("res://resources/enemies/norse/norse_act3.gd").valkyrie(null)], ["musashi"], 1000
	)
	bm._enemy_intent_index[0] = bm.get_enemy(0).intent_pattern.find_custom(
			func(i: Resource) -> bool: return i.action_type == A.MARK_TARGET
	)
	_turn(bm)
	_same(bm.get_enemy_current_intent(0).value, 60, "표식 다음 공격의 기본 피해")
	_turn(bm)
	_same(1000 - _hp(bm), 90, "발키리 60 → 90")
	_free(bm)


func _test_mark_rules() -> void:
	seed(20261226)
	var bm: Variant = _battle([_attacker(10)], ["musashi"], 1000000)
	_check(Mechanics.has_flag(bm, "no_mark_crit"), "표식 치명타를 끄는 깃발")
	bm._hero_status["musashi"] = {"marked_by": [0]}
	bm._test_disable_crit = false
	var crits: Array = [0]
	bm.hero_damaged.connect(
			func(_id: String, _amount: int, _type: String, is_crit: bool) -> void: crits[0] += int(
					is_crit
			)
	)
	for i in range(2000):
		_turn(bm)
	_check(crits[0] >= 40 and crits[0] <= 180, "표식이 치명타 확률을 올리지 않는다 (2000번에 %d번)" % crits[0])
	_free(bm)
	bm = _battle([_marker(), _attacker()])
	var info: Dictionary = bm.mech_intent_info(0, bm.get_enemy_current_intent(0))
	_same(
			[info.get("tip_key"), info.get("tip_args"), info.get("number")],
			["mech.shared_mark.intent_tip", [50], -1],
			"표식 의도"
	)
	_same(bm.mech_intent_info(1, bm.get_enemy_current_intent(1)), {}, "공격 의도는 그대로")
	_free(bm)


# ─── 실제 몬스터 전체 ───

func _has(enemy: Resource, test: Callable) -> bool:
	var pending: Array = enemy.intent_pattern.duplicate()
	for pattern: Array in enemy.phase_patterns:
		pending.append_array(pattern)
	while not pending.is_empty():
		var intent: Resource = pending.pop_back()
		if intent == null:
			continue
		if test.call(intent):
			return true
		pending.append_array(intent.payoff_intents)
	return false


func _test_coverage() -> void:
	var SharedMark: GDScript = load("res://resources/enemies/mechanics/shared_mark.gd")
	var seen := [0, 0, 0]
	for enemy: Resource in Monsters.get_all_monsters():
		var ids: Array = Mechanics.ids_for(enemy).map(func(m: Dictionary) -> String: return m["id"])
		var off: bool = enemy.mechanics.any(
				func(m: Dictionary) -> bool: return m["id"] == "charge_break" and m.get(
						"off", false
				)
		)
		var charges: bool = _has(
				enemy, func(i: Resource) -> bool: return i.action_type == A.CHARGE_UP
		)
		var steals: bool = _has(
				enemy,
				func(i: Resource) -> bool: return i.action_type == A.SPECIAL and i.status_type in [
					"",
					"weak",
					"remove_card",
				]
		)
		var marks: bool = _has(
				enemy, func(i: Resource) -> bool: return i.action_type == A.MARK_TARGET
		)
		_same(
				[
					"charge_break" in ids,
					"card_thief" in ids,
					not SharedMark.describe(enemy, {}).is_empty(),
				],
				[charges and not off, steals, marks],
				enemy.enemy_name + " 장치"
		)
		seen[0] += int(charges)
		seen[1] += int(steals)
		seen[2] += int(marks)
	_check(seen.min() > 0, "충전·도둑·표식 몬스터가 실제로 있다 %s" % [seen])


# ─── 전투 화면 ───

func _test_screen() -> void:
	var sm := root.get_node("SaveManager")
	if not ProjectSettings.globalize_path(sm.SAVE_PATH).get_base_dir().get_file().begins_with(
			"STSL-tutorial-validation-"
	):
		_check(false, "tools/run_live_balance_checks.sh 로 실행할 것 (저장 폴더 격리)")
		return
	var bm := root.get_node("BattleManager")
	var gm := root.get_node("GameManager")
	var tm := root.get_node("TeamManager")
	var dm := root.get_node("DeckManager")
	gm.reset()
	tm.clear()
	dm.clear()
	for id: String in ["musashi", "napoleon"]:
		tm.add_hero(gm._make_hero_by_id(id))
		for card in load("res://resources/cards/cards_%s.gd" % id).starter_deck():
			dm.add_card_to_deck(card)
	var pack := [_charger(), _thief(), _marker()]
	for enemy: Resource in pack:
		enemy.speed = 1
		enemy.enemy_name = "enemy.greek.satyr"
		enemy.character_scene = load("res://characters/enemies/enemy_placeholder.tscn")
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
	var actor: String = bm._current_actor_id.substr(5)
	var total: int = dm.get_full_deck().size()
	bm._enemy_intent_index[0] = 1
	bm._deal_damage_to_enemy(0, 7)
	bm._execute_special(1, pack[1].intent_pattern[0])
	await process_frame
	var tips: Array = []
	for i in range(2):
		for chip: Node in scene.board.enemy_status_boxes[i].get_children():
			if chip.has_meta("mech_readout") and not chip.is_queued_for_deletion():
				tips.append(chip.get_meta("_sacred_tip", ""))
				_check(
						chip.get_child(0) is TextureRect and chip.get_child(0).texture != null,
						"칩 아이콘 %d" % i
				)
	tips.append(scene._enemy_nodes[1]["intent_box"].get_child(0).get_meta("_sacred_tip", ""))
	tips.append(scene._enemy_nodes[2]["intent_box"].get_child(0).get_meta("_sacred_tip", ""))
	_same(tips.size(), 4, "충전·도둑 칩과 의도 툴팁")
	for tip: String in tips:
		_check(
				tip != ""
						and not tip.contains("mech.")
						and not tip.contains("%d")
						and not tip.contains("%s")
						and not tip.contains("%%"),
				"번역된 툴팁: " + tip
		)
	# 주인의 차례든 다른 영웅의 차례든 되찾은 카드가 손에 들어오고 화면이 멈추지 않는다.
	var owner: String = _state(bm, "card_thief", 1)["cards"][0].owner_id
	var before: int = dm.get_hand(owner).size()
	bm._deal_damage_to_enemy(1, 999)
	bm._deal_damage_to_enemy(0, 40)
	await process_frame
	_same(
			[dm.get_hand(owner).size(), dm.get_full_deck().size()],
			[before + 1, total],
			"되찾은 카드 (주인 %s, 지금 차례 %s)" % [owner, actor]
	)
	_check(get_nodes_in_group("mech_toast").size() == 2 and bm.is_battle_active, "되찾기·끊기 알림")
	Engine.time_scale = 1
