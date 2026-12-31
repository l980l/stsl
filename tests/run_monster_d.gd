extends SceneTree
# 묶음 D 그리스 몬스터 장치 검사. 실행: bash tools/run_live_balance_checks.sh run_monster_d
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const Counters := preload("res://resources/enemies/elite_counters.gd")
const Normals := preload("res://resources/enemies/greek/greek_normals.gd")
const Act1 := preload("res://resources/enemies/greek/greek_act1.gd")
const Act2 := preload("res://resources/enemies/greek/greek_act2.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const A := Intent.ActionType
const T := Card.CardType
const E := Effect.EffectType
const HID := "musashi"

var passed := 0
var failed := 0
var texts: Dictionary = {}  # 이 묶음의 문구 키 → 한국어
var toasts: Array = []  # 마지막 전투의 알림 [키, 인자]
var ended: Array = []  # 마지막 전투의 끝 ["won"/"lost"]


class FakeGM extends Node:
	var gold: int = 0
	func spend_gold(amount: int) -> bool:
		if gold < amount:
			return false
		gold -= amount
		return true


# 게임 관리자를 바꿔 끼우는 전투 관리자. gm 이 null 이면 게임 관리자가 없는 전투.
class Battle extends "res://autoload/battle_manager.gd":
	var gm: Object = null
	func _get_gm() -> Object:
		return gm


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var file := FileAccess.open("res://resources/translations/strings_mon_d.csv", FileAccess.READ)
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() > 1:
			texts[line[0]] = line[1]
	await _test_blind_rage()
	await _test_sleepy_heads()
	await _test_sleepy_heads_elite()
	await _test_petrify()
	await _test_petrify_mirror()
	await _test_petrify_old_gaze()
	await _test_ferry_toll()
	await _test_ferry_gold()
	await _test_fuse()
	await _test_battles_end()
	_test_describe()
	print("Monster D: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _same(got: Variant, want: Variant, label: String) -> void:
	if got == want:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster_d %s — 나온 값 %s, 기대 %s" % [label, got, want])


# ─── 준비물 (적 수치는 옛 단위, 영웅 체력은 그대로) ───

func _dummy(hp: int = 500) -> Resource:
	var wait := Intent.new()
	wait.action_type = A.PREPARE
	var enemy := Enemy.new()
	enemy.max_hp = hp
	enemy.intent_pattern = [wait]
	return enemy


func _battle(enemies: Array, hero_hp: int = 100, gm: Object = null) -> Object:
	var bm := Battle.new()
	bm.gm = gm
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	var hero := Hero.new()
	hero.hero_id = HID
	hero.max_hp = hero_hp
	bm.team_mgr.add_hero(hero)
	for enemy: Resource in enemies:
		enemy.signatures_enabled = false  # 신화 시그니처(다른 묶음)가 수치에 끼지 않게
	toasts = []
	ended = []
	bm.mech_toast.connect(func(_i: int, key: String, args: Array, _icon: String) -> void:
		_text_ok(key, args)
		toasts.append([key.trim_prefix("mech."), args]))
	bm.battle_won.connect(func() -> void: ended.append("won"))
	bm.battle_lost.connect(func() -> void: ended.append("lost"))
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _card(type: int, effects: Array) -> Resource:
	var card := Card.new()
	card.owner_id = HID
	card.card_type = type
	card.cost = 0
	for pair: Array in effects:
		var effect := Effect.new()
		effect.effect_type = pair[0]
		effect.value = pair[1]
		effect.damage_type = "slash" if pair[0] == E.DAMAGE else ""
		card.effects.append(effect)
	return card


func _play(bm: Object, card: Resource) -> void:
	bm.deck_mgr._heroes[HID]["hand"].append(card)
	_same(bm.play_card(card, 0), true, "카드를 낸다")


func _hit(bm: Object, times: int = 1) -> void:
	for _i in range(times):
		_play(bm, _card(T.ATTACK, [[E.DAMAGE, 2]]))


func _skill(bm: Object, times: int = 1) -> void:
	for _i in range(times):
		_play(bm, _card(T.SKILL, [[E.BLOCK, 0]]))


func _turns(bm: Object, times: int = 1) -> void:
	for _i in range(times):
		await bm._run_one_enemy_turn(0, true)


func _hp(bm: Object) -> int:
	return bm.team_mgr.get_current_hp(HID)


# 문구 키가 있고 서식 자리 수가 인자 수와 같은가
func _text_ok(key: String, args: Array) -> void:
	_same(texts.get(key, "").count("%d") if texts.has(key) else -1, args.size(), "문구 " + key)


func _checked(chips: Array) -> Array:
	for chip: Dictionary in chips:
		_text_ok(chip["tip_key"], chip.get("tip_args", []))
	return chips


func _chips(bm: Object) -> Array:
	return _checked(bm.mech_enemy_readouts(0))


func _hero_chips(bm: Object) -> Array:
	return _checked(bm.mech_hero_readouts(HID))


func _tips(chips: Array) -> Array:
	return chips.map(func(c: Dictionary) -> String: return c["tip_key"].trim_prefix("mech."))


# ─── C4 눈먼 사이클롭스 ───

func _test_blind_rage() -> void:
	var bm := _battle([Normals.cyclops(null)])
	_same(_tips(_chips(bm)), ["blind_rage.tip"], "약화 전 칩")
	await _turns(bm, 2)
	_same(_hp(bm), 76, "D4-1 약화가 없으면 평소대로")
	_free(bm)

	bm = _battle([Normals.cyclops(null), _dummy()])
	bm._apply_status_to_hero(HID, "exiled", 1)
	await _turns(bm)
	bm._apply_status_to_enemy(0, "weak", 1)
	await _turns(bm)
	_same([bm.get_enemy_hp(1), _hp(bm)], [32, 100], "D4-2 오폭")
	_same(bm.mech_damage_total(1), {"": 18}, "오폭은 어느 영웅의 피해도 아니다")
	_same(toasts, [["blind_rage.toast", []]], "오폭 알림")
	_same(bm._enemy_intent_index[0], 0, "오폭 뒤 순번이 넘어간다")
	_free(bm)

	bm = _battle([Normals.cyclops(null)])
	await _turns(bm)
	bm._apply_status_to_enemy(0, "weak", 1)
	_same(bm.mech_intent_info(0, bm.get_enemy_current_intent(0)), {}, "다른 적이 없으면 의도 표시는 그대로")
	await _turns(bm)
	_same(_hp(bm), 82, "D4-3 다른 적이 없으면 영웅을 친다")
	_free(bm)

	bm = _battle([Normals.cyclops(null), _dummy()])
	bm._apply_status_to_enemy(0, "weak", 1)
	_same(bm.mech_intent_info(0, bm.get_enemy_current_intent(0)), {}, "준비 차례의 의도 표시는 그대로")
	await _turns(bm, 2)
	_same([_hp(bm), bm.get_enemy_hp(1)], [76, 50], "D4-4 준비 전에 건 약화 1 은 풀린다")
	_free(bm)

	bm = _battle([Normals.cyclops(null), _dummy(100)])
	var died: Array = []
	bm.enemy_died.connect(func(i: int) -> void: died.append(i))
	bm._apply_status_to_hero(HID, "exiled", 1)
	bm._apply_status_to_enemy(0, "weak", 2)
	await _turns(bm, 2)
	_same(
			[died, bm.is_enemy_alive(0), bm.is_battle_active],
			[[1], true, true],
			"D4-5 오폭으로 동료가 죽어도 전투는 이어진다"
	)
	_free(bm)

	bm = _battle([Normals.cyclops(null), _dummy()])
	await _turns(bm)
	bm._apply_status_to_enemy(0, "weak", 1)
	var info: Dictionary = bm.mech_intent_info(0, bm.get_enemy_current_intent(0))
	_text_ok(info["tip_key"], info["tip_args"])
	_same(
			[info["tip_key"], info["tip_args"], info["number"]],
			["mech.blind_rage.intent_tip", [1, 1], 18],
			"D4-6 의도 표시"
	)
	_same(_tips(_chips(bm)), ["blind_rage.tip_on"], "약화 뒤 칩")
	_same(bm.mech_intent_info(1, bm.get_enemy_current_intent(1)), {}, "다른 적의 의도에는 답하지 않는다")
	# 무작위: 영웅과 다른 적이 모두 맞을 수 있고, 한 번에 하나만 맞는다.
	seed(7)
	var seen := {"hero": 0, "ally": 0}
	for _i in range(40):
		bm.team_mgr.heal(HID, 100)
		bm._enemy_hp[1] = 50
		bm._enemy_status[0]["weak"] = 2
		bm._enemy_intent_index[0] = 1
		await _turns(bm)
		_same((100 - _hp(bm)) + (50 - bm.get_enemy_hp(1)), 18, "한 번에 하나만 맞는다")
		seen["hero" if _hp(bm) < 100 else "ally"] += 1
	_same(seen["hero"] > 5 and seen["ally"] > 5, true, "영웅도 다른 적도 맞는다 %s" % seen)
	_free(bm)

	# 실제 차례 흐름(영웅 차례 → 적 차례)에서도 주인 없는 피해
	bm = _battle([Normals.cyclops(null), _dummy()])
	bm._apply_status_to_hero(HID, "exiled", 1)
	bm._enemy_intent_index[0] = 1
	bm._apply_status_to_enemy(0, "weak", 1)
	await bm._start_hero_turn(HID)
	while bm.mech_damage_total(1).is_empty() and bm.turn_count < 5:
		await bm.end_player_turn()
	_same(bm.mech_damage_total(1), {"": 18}, "실제 흐름의 오폭도 주인이 없다")
	_free(bm)

# ─── C7 케르베로스 ───

func _test_sleepy_heads() -> void:
	var bm := _battle([Normals.cerberus(null)])
	_same(bm.get_enemy_current_intents(0).size(), 3, "D7-1 의도 칩 셋")
	_same(_chips(bm)[0]["text"], "0/2", "잠든 머리 0")
	await _turns(bm)
	_same(_hp(bm), 91, "D7-1 셋이 문다")
	_free(bm)

	for pair: Array in [[1, 94], [2, 97], [3, 97]]:
		bm = _battle([Normals.cerberus(null)])
		await bm._start_hero_turn(HID)
		_play(bm, _card(T.ATTACK, [[E.DAMAGE, 1]]))
		_play(bm, _card(T.POWER, [[E.BLOCK, 0]]))
		_same(_chips(bm)[0]["text"], "0/2", "공격·파워 카드는 세지 않는다")
		_skill(bm, pair[0])
		await _turns(bm)
		_same(_hp(bm), pair[1], "D7-2 스킬 %d장" % pair[0])
		_free(bm)

	bm = _battle([Normals.cerberus(null), _dummy()])
	await bm._start_hero_turn(HID)
	_skill(bm)
	var bites: Array = bm.get_enemy_current_intents(0)
	_same(
			bites.map(func(it: Resource) -> int: return bm.get_intent_display_damage(0, it)),
			[3, 3, 0],
			"D7-3 표시 피해"
	)
	_same(
			bites.slice(0, 2).map(
					func(it: Resource) -> Dictionary: return bm.mech_intent_info(0, it)
			),
			[{}, {}],
			"깨어 있는 머리는 그대로"
	)
	var info: Dictionary = bm.mech_intent_info(0, bites[2])
	_text_ok(info["tip_key"], [])
	_text_ok(info["label_key"], [])
	_same([info["icon"], info["number"]], ["status:stun", -1], "D7-3 잠든 머리")
	_same(_chips(bm)[0]["text"], "1/2", "D7-3 칩")
	_same(bm.mech_intent_info(1, bm.get_enemy_current_intent(1)), {}, "다른 적의 의도에는 답하지 않는다")
	await _turns(bm)
	_same([_hp(bm), bm.mech_state(0, "sleepy_heads")["skills"]], [94, 0], "차례가 끝나면 모두 깬다")
	await _turns(bm)
	_same(_hp(bm), 85, "D7-4 다음 물기는 다시 세 번")
	_skill(bm, 2)
	_same(bm.get_intent_display_damage(0, bm.get_enemy_current_intent(0)), 9, "전체 공격은 표시도 그대로")
	await _turns(bm)
	_same(_hp(bm), 76, "D7-5 전체 공격은 잠들지 않는다")
	_skill(bm, 2)
	bm._apply_status_to_enemy(0, "stun", 1)
	await _turns(bm)
	_same([_hp(bm), _chips(bm)[0]["text"]], [76, "0/2"], "기절로 쉰 차례에도 깬다")
	_free(bm)

	bm = _battle([Normals.cerberus(null)])
	bm._deal_damage_to_enemy(0, 64)
	await _turns(bm)
	_same(_hp(bm), 88, "D7-6 힘은 물기마다 붙는다")
	_free(bm)

	bm = _battle([Normals.cerberus(null)])
	_same(bm.mech_has(0, "charge_break"), false, "D7-7 충전 끊기 없음")
	bm._deal_damage_to_enemy(0, 81)
	_same(
			[bm.get_enemy_status(0).get("stun", 0), bm.is_counter_window_active(0)],
			[0, false],
			"D7-7 크게 때려도 기절하지 않는다"
	)
	await _turns(bm)
	_same(_hp(bm), 88, "D7-7 그래도 세 번 문다")
	_free(bm)


func _test_sleepy_heads_elite() -> void:
	var bm := _battle([Act2.cerberus(null)], 1000)
	var pattern: Array = bm._get_active_pattern(0)
	_same(
			[pattern.size(), pattern[2].action_type, pattern[2].status_type, pattern[2].value],
			[5, A.DISPEL, "tokens", 3],
			"D7-8 병사 지우기 자리"
	)
	for at: int in [0, 1]:
		_same(
				pattern[at].payoff_intents.map(func(it: Resource) -> int: return it.value),
				[21, 21, 21],
				"D7-8 물기 값"
		)
	_same(bm.mech_has(0, "charge_break"), false, "엘리트도 충전 끊기 없음")
	await bm._start_hero_turn(HID)
	_skill(bm, 2)
	await _turns(bm)
	_same(_hp(bm), 979, "D7-8 둘이 잠들면 한 번")
	await _turns(bm)
	_same(_hp(bm), 916, "다음 물기는 세 번")
	_free(bm)
	var solo := Act2.cerberus(null)
	Counters.fit_party(solo, 1)
	bm = _battle([solo], 1000)
	_same(bm._get_active_pattern(0)[0].payoff_intents[0].value, 7, "D7-9 혼자일 때 물기 값")
	_free(bm)


# ─── C14 메두사 ───

func _stone(bm: Object) -> int:
	return int(bm.mech_hero_state(HID, "petrify_gaze").get("n", 0))


func _stun(bm: Object) -> int:
	return int(bm.get_hero_status(HID).get("stun", 0))


func _test_petrify() -> void:
	var bm := _battle([Act1.medusa(null)], 1000)
	await bm._start_hero_turn(HID)
	_same([_hero_chips(bm)[0]["text"], _chips(bm)[0]["text"]], ["0/3", "0/3"], "시작 칩")
	_hit(bm, 2)
	_same([_stone(bm), _stun(bm), _hero_chips(bm)[0]["text"]], [2, 0, "2/3"], "D14-1 두 장")
	_hit(bm)
	_same([_stone(bm), _stun(bm)], [0, 1], "D14-2 세 장째에 기절")
	_hit(bm, 3)
	_same([_stone(bm), _stun(bm)], [0, 1], "D14-2 기절은 겹치지 않는다")
	_same(toasts, [["petrify_gaze.toast_hero", []]], "기절 알림 한 번")
	var skipped: Array = []
	bm.hero_turn_skipped.connect(func(hid: String) -> void: skipped.append(hid))
	await bm._start_hero_turn(HID)
	_same(skipped, [HID], "다음 차례를 건너뛴다")
	_free(bm)

	bm = _battle([Act1.medusa(null)], 1000)
	await bm._start_hero_turn(HID)
	_play(bm, _card(T.ATTACK, [[E.DAMAGE, 2], [E.DAMAGE, 2], [E.DAMAGE, 2]]))
	_same([_stone(bm), bm.mech_damage_total(0)[HID]], [1, 6], "D14-3 여러 번 때려도 카드 한 장에 하나")
	_play(bm, _card(T.SKILL, [[E.DAMAGE, 2]]))
	_same(_stone(bm), 1, "D14-4 스킬 피해")
	bm._fire_token(HID, 0, 0)
	_same(_stone(bm), 1, "D14-4 병사")
	bm._apply_status_to_enemy(0, "poison", 3)
	bm._tick_enemy_poison(0)
	_same(_stone(bm), 1, "D14-4 독")
	# 같은 카드를 손에 되돌려 다시 내면 새로 센다
	var card := _card(T.ATTACK, [[E.DAMAGE, 2]])
	_play(bm, card)
	_same(_stone(bm), 2, "카드 한 장")
	bm.deck_mgr._heroes[HID]["discard"].erase(card)
	await bm._start_hero_turn(HID)
	_same(_stone(bm), 2, "석화는 차례가 바뀌어도 남는다")
	bm._enemy_hp[0] = 2
	_hit(bm)
	_same(
			[bm.is_enemy_alive(0), _stun(bm), _hero_chips(bm)],
			[false, 0, []],
			"D14-8 죽이는 타격으로는 기절하지 않는다"
	)
	_same(bm._mech_hero[HID].has("petrify_gaze"), false, "죽으면 석화 기록이 사라진다")
	_free(bm)


func _test_petrify_mirror() -> void:
	var bm := _battle([Act1.medusa(null)], 1000)
	for turn: int in [1, 2, 3]:
		await bm._start_hero_turn(HID)
		_same(_tips(_hero_chips(bm)), ["petrify_gaze.tip"], "차례 시작에는 거울이 없다")
		_play(bm, _card(T.SKILL, [[E.BLOCK, 5]]))
		_same(_tips(_hero_chips(bm)), ["petrify_gaze.tip", "petrify_gaze.mirror_tip"], "D14-5 거울 칩")
		_hit(bm, 2)
		if turn == 1:
			_same(
					[_stone(bm), bm.mech_state(0, "petrify_gaze")["self"]],
					[0, 1],
					"D14-5 차례당 하나만 돌아간다"
			)
			_same(_chips(bm)[0]["text"], "1/3", "메두사 칩")
		if turn == 2:
			_same(bm.get_enemy_status(0).get("stun", 0), 0, "D14-6 두 번으로는 굳지 않는다")
	_same(
			[
				bm.get_enemy_status(0).get("stun", 0),
				bm.mech_state(0, "petrify_gaze"),
				_chips(bm)[0]["text"],
			],
			[1, {"self": 0, "need": 5}, "0/5"],
			"D14-6 세 번째에 굳는다"
	)
	_same([toasts, _stone(bm)], [[["petrify_gaze.toast_self", []]], 0], "메두사 알림")
	var before: int = _hp(bm)
	await _turns(bm)
	_same([_hp(bm), bm._enemy_intent_index[0]], [before, 0], "굳은 차례는 쉬고 순번도 그대로")
	# 남아 있던 방어만으로는 거울이 아니다
	_same(bm.get_hero_block(HID) > 0, true, "방어가 남아 있다")
	await bm._start_hero_turn(HID)
	_hit(bm)
	_same([_stone(bm), _tips(_hero_chips(bm))], [1, ["petrify_gaze.tip"]], "D14-7 남은 방어는 거울이 아니다")
	# 한 카드가 방어를 먼저 주고 때리면 거울, 때린 뒤에 주면 아니다
	_play(bm, _card(T.ATTACK, [[E.DAMAGE, 2], [E.BLOCK, 3]]))
	_same(_stone(bm), 2, "때린 뒤에 얻은 방어")
	await bm._start_hero_turn(HID)
	_play(bm, _card(T.ATTACK, [[E.BLOCK, 3], [E.DAMAGE, 2]]))
	_same([_stone(bm), bm.mech_state(0, "petrify_gaze")["self"]], [2, 1], "방어를 먼저 얻고 때린 카드")
	_free(bm)


func _test_petrify_old_gaze() -> void:
	var bm := _battle([Act1.medusa(null)], 1000)
	await bm._start_hero_turn(HID)
	_hit(bm)
	bm._enemy_intent_index[0] = 2
	await _turns(bm)
	_same([_hp(bm), _stun(bm), _stone(bm)], [979, 1, 1], "D14-9 충전 시선은 그대로")
	_free(bm)


# ─── C17 카론 ───

func _charon_hits(bm: Object, times: int) -> void:
	for _i in range(times):
		bm._enemy_intent_index[0] = 2
		await _turns(bm)


func _test_ferry_toll() -> void:
	var bm := _battle([Act2.charon(null)], 1000)
	_same([_tips(_chips(bm)), _chips(bm)[0]["text"]], [["ferry_toll.tip"], "6"], "시작 칩")
	bm._gain_block(HID, 900)
	await _charon_hits(bm, 1)
	_same([_hp(bm), bm.mech_state(0, "ferry_toll")["purse"]], [1000, 0], "D17-1 다 막으면 뱃삯이 없다")
	bm._hero_block[HID] = 0
	bm._deal_damage_to_hero(HID, 5)
	_same(bm.mech_state(0, "ferry_toll")["purse"], 0, "카론이 때린 피해가 아니면 뱃삯이 없다")
	await _charon_hits(bm, 1)
	_same(
			[
				bm.mech_state(0, "ferry_toll")["purse"],
				_tips(_chips(bm)),
				_chips(bm)[1]["text"],
				_chips(bm)[0]["text"],
			],
			[8, ["ferry_toll.tip", "ferry_toll.purse_tip"], "8", "4"],
			"D17-1 체력을 잃으면 8"
	)
	_free(bm)

	bm = _battle([Act2.charon(null)], 9000)
	await _charon_hits(bm, 6)
	_same(bm.mech_state(0, "ferry_toll")["purse"], 40, "D17-2 상한")
	_free(bm)

	bm = _battle([Act2.charon(null)], 1000)
	await _turns(bm, 5)
	_same(
			[bm.mech_state(0, "ferry_toll")["purse"], bm.mech_state(0, "ferry_toll")["expired"]],
			[16, false],
			"다섯 차례 뒤"
	)
	bm._deal_damage_to_enemy(0, 9999)
	_same(
			[ended, bm.mech_state(0, "ferry_toll")],
			[["won"], {"purse": 0, "turns": 5, "expired": false, "loss": 0}],
			"D17-3 기한 안에 잡으면 돌려받는다"
	)
	_same(toasts, [["ferry_toll.toast_back", [16]]], "D17-3 알림")
	_free(bm)

	bm = _battle([Act2.charon(null)], 1000)
	await _turns(bm, 5)
	bm._apply_status_to_enemy(0, "stun", 1)
	await _turns(bm)
	_same(bm.mech_state(0, "ferry_toll")["expired"], true, "기절로 쉰 차례도 기한에 든다")
	_same([_tips(_chips(bm)), _chips(bm)[0]["text"]], [["ferry_toll.lost_tip"], "16"], "기한 뒤 칩")
	bm._deal_damage_to_enemy(0, 9999)
	_same([ended, bm.mech_state(0, "ferry_toll")["loss"]], [["won"], 16], "D17-4 기한이 지나면 잃는다")
	_same(toasts, [["ferry_toll.toast_expired", []], ["ferry_toll.toast_lost", [16]]], "D17-4 알림")
	_free(bm)

	bm = _battle([Act2.charon(null)], 1000)
	await _turns(bm, 6)
	bm._deal_damage_to_hero(HID, 99999)
	_same([ended, bm.mech_state(0, "ferry_toll")["loss"]], [["lost"], 0], "D17-5 진 전투에서는 정산하지 않는다")
	_free(bm)


func _test_ferry_gold() -> void:
	var gm := FakeGM.new()
	gm.gold = 5
	var bm := _battle([Act2.charon(null)], 1000, gm)
	await _charon_hits(bm, 1)
	_same(bm.mech_state(0, "ferry_toll")["purse"], 5, "D17-6 가진 만큼만 맡긴다")
	await _charon_hits(bm, 5)
	_same([bm.mech_state(0, "ferry_toll")["purse"], gm.gold], [5, 5], "전투 중에는 실제 금화가 그대로다")
	bm._deal_damage_to_enemy(0, 9999)
	_same([bm.mech_state(0, "ferry_toll")["loss"], gm.gold], [5, 0], "D17-6 전투가 끝나면 잃는다")
	_free(bm)
	bm = _battle([Act2.charon(null)], 1000, gm)
	await _charon_hits(bm, 6)
	bm._deal_damage_to_enemy(0, 9999)
	_same(
			[bm.mech_state(0, "ferry_toll")["loss"], gm.gold, toasts],
			[0, 0, [["ferry_toll.toast_expired", []]]],
			"금화가 없으면 아무 일도 없다"
	)
	_free(bm)
	gm.gold = 50
	bm = _battle([Act2.charon(null)], 1000, gm)
	await _turns(bm, 5)
	bm._deal_damage_to_enemy(0, 9999)
	_same(gm.gold, 50, "기한 안에 잡으면 금화가 그대로다")
	_free(bm)
	gm.free()


# ─── C20 불게 ───

func _test_fuse() -> void:
	var bm := _battle([Normals.fire_crab(null)])
	_same([_chips(bm)[0]["text"], _chips(bm)[0]["tip_args"]], ["3", [3, 10]], "D20-4 시작")
	_same(bm.mech_intent_info(0, bm.get_enemy_current_intent(0)), {}, "폭발 전 의도는 그대로")
	await _turns(bm)
	_same([_hp(bm), _chips(bm)[0]["text"]], [94, "2"], "D20-4 한 차례 뒤")
	bm._apply_status_to_enemy(0, "stun", 1)
	await _turns(bm)
	_same(_chips(bm)[0]["text"], "2", "D20-4 기절하면 그대로")
	await _turns(bm)
	var info: Dictionary = bm.mech_intent_info(0, bm.get_enemy_current_intent(0))
	_text_ok(info["tip_key"], info["tip_args"])
	_text_ok(info["label_key"], [])
	_same(
			[info["icon"], info["number"], bm.get_enemy_block(0), bm.is_enemy_alive(0)],
			["intent:attack_all", 10, 2, true],
			"폭발 직전"
	)
	await _turns(bm)
	_same([_hp(bm), bm.is_enemy_alive(0), ended], [84, false, ["won"]], "D20-1 폭발하고 사라진다")
	_same(toasts, [["fuse.toast", []]], "폭발 알림")
	_free(bm)

	bm = _battle([Normals.fire_crab(null)])
	await _turns(bm, 2)
	bm._deal_damage_to_enemy(0, 9999)
	_same([_hp(bm), ended, toasts], [94, ["won"], []], "D20-2 먼저 잡으면 터지지 않는다")
	_free(bm)

	# 반쯤 깎아도(페이즈 전환) 도화선은 처음으로 돌아가지 않는다. 직접 피해와 독 모두.
	for poison: bool in [false, true]:
		bm = _battle([Normals.fire_crab(null)])
		await _turns(bm, 2)
		bm._enemy_block[0] = 0
		if poison:
			bm._apply_status_to_enemy(0, "poison", 14)
			bm._tick_enemy_poison(0)
			bm._enemy_status[0]["poison_dur"] = 0
		else:
			bm._deal_damage_to_enemy(0, 14)
		_same(
				[bm.get_enemy_hp(0), bm.get_enemy_status(0).get("strength", 0), bm._enemy_phase[0]],
				[14, 1, 1],
				"D20-3 힘은 한 번만 붙는다"
		)
		_same([_chips(bm)[0]["text"], _chips(bm)[0]["tip_args"]], ["1", [1, 11]], "D20-3 도화선은 그대로")
		await _turns(bm)
		_same([_hp(bm), ended], [83, ["won"]], "D20-3 더 큰 폭발")
		_free(bm)

	var crab := Normals.fire_crab(null)
	var rattle := Intent.new()
	rattle.action_type = A.ATTACK
	rattle.value = 300
	rattle.target = Intent.TargetType.ALL
	crab.death_trigger = rattle
	bm = _battle([crab, _dummy()])
	await _turns(bm, 3)
	_same(
			[_hp(bm), bm._enemy_alive, bm.is_battle_active, bm.mech_enemy_readouts(0)],
			[84, [false, true], true, []],
			"D20-5 단말마 없이 떠나고 전투는 이어진다"
	)
	await bm._run_one_enemy_turn(0, true)
	_same(_hp(bm), 84, "떠난 불게는 다시 움직이지 않는다")
	_free(bm)

	bm = _battle([Normals.fire_crab(null)], 16)
	await _turns(bm, 3)
	_same([ended, toasts], [["lost"], []], "폭발로 전멸하면 패배가 먼저다")
	_free(bm)

# ─── 끝나는 전투, 남지 않는 상태 ───

func _test_battles_end() -> void:
	var cases := {
		"blind_rage": Normals.cyclops,
		"sleepy_heads": Normals.cerberus,
		"petrify_gaze": Act1.medusa,
		"ferry_toll": Act2.charon,
		"fuse": Normals.fire_crab,
	}
	for id: String in cases:
		var bm := _battle([cases[id].call(null)])
		_same(bm.mech_has(0, id), true, id + " 가 붙어 있다")
		await bm.start_player_turn()
		var turns: int = 0
		while bm.is_battle_active and turns < 60:
			turns += 1
			await bm.end_player_turn()
		_same([ended.size(), bm.is_battle_active], [1, false], "%s 혼자 싸워도 끝난다 (%d차례)" % [id, turns])
		bm.setup_battle([_dummy()])
		_same(
				[bm.mech_has(0, id), bm._mech[0]["s"], bm._mech_hero],
				[false, {}, {}],
				id + " 상태가 다음 전투에 남지 않는다"
		)
		_free(bm)


func _test_describe() -> void:
	for enemy: Resource in [
		Normals.cyclops(null),
		Normals.cerberus(null),
		Act1.medusa(null),
		Act2.cerberus(null),
		Act2.charon(null),
		Normals.fire_crab(null),
	]:
		enemy.signatures_enabled = false
		var ours: Array = Mechanics.describe(enemy).filter(
				func(d: Dictionary) -> bool: return texts.has(d["desc_key"])
		)
		_same(ours.size(), 1, enemy.enemy_name + " 도감 설명")
		_text_ok(ours[0]["name_key"], [])
		_text_ok(ours[0]["desc_key"], ours[0]["desc_args"])
