extends SceneTree
# 묶음 J(불교·도교·일본 장치: 아귀·가루다·금강역사·시해선·가샤도쿠로) 검사. 실행: bash tools/run_live_balance_checks.sh
# run_monster_j
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Buddhist := preload("res://resources/enemies/buddhist/buddhist_normals.gd")
const Daoist := preload("res://resources/enemies/daoist/daoist_normals.gd")
const Japanese := preload("res://resources/enemies/japanese/japanese_normals.gd")
const TURN_LIMIT := 120

var passed := 0
var failed := 0
var events: Array = []  # 이 전투의 승패·사망·알림 기록


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster J " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_devour()
	_test_devour_return()
	_test_predator()
	_test_paired()
	_test_husk()
	_test_bone_split()
	_test_text()
	_test_always_ends()
	print("Monster J: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 ───

func _quiet(enemy: Resource) -> Resource:
	enemy.signatures_enabled = false  # 장치만 본다
	return enemy


func _card(
		owner_id: String, cost: int, value: int = 6, kind: int = Effect.EffectType.DAMAGE
) -> Resource:
	var card := Card.new()
	card.card_name = "%s cost %d" % [owner_id, cost]
	card.owner_id = owner_id
	card.cost = cost
	card.card_type = (
			Card.CardType.ATTACK
			if kind == Effect.EffectType.DAMAGE
			else Card.CardType.SKILL
	)
	var effect := Effect.new()
	effect.effect_type = kind
	effect.value = value
	effect.damage_type = "slash" if kind == Effect.EffectType.DAMAGE else ""
	card.effects = [effect]
	return card


# decks: 영웅마다의 카드 배열. 없으면 비용 1·0·2·1.
func _battle(
		enemies: Array, ids: Array = ["napoleon"], decks: Dictionary = {}, hero_hp: int = 1000
) -> Object:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in ids:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = hero_hp
		bm.team_mgr.add_hero(hero)
		for card: Resource in decks.get(
				id, [_card(id, 1), _card(id, 0), _card(id, 2), _card(id, 1)]
		):
			bm.deck_mgr.add_card_to_deck(card)
	events = []
	bm.battle_won.connect(func() -> void: events.append("won"))
	bm.battle_lost.connect(func() -> void: events.append("lost"))
	bm.enemy_died.connect(func(i: int) -> void: events.append("gone %d" % i))
	bm.mech_toast.connect(func(_i: int, key: String, args: Array, _icon: String) -> void:
		events.append(key.get_slice(".", 2))
		_check(_fits(key, args), "알림 문구와 값의 수: " + key))
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _enemy_turn(bm: Object, i: int) -> void:
	bm._current_actor_id = "enemy:%d" % i
	bm._run_one_enemy_turn(i, true)
	bm._current_actor_id = ""


# 영웅 차례를 열고(장치의 hero_turn_start 까지) 손패를 돌려준다.
func _hero_turn(bm: Object, id: String = "napoleon") -> Array:
	bm.deck_mgr.end_hero_turn(id)
	bm._start_hero_turn(id)
	return bm.deck_mgr.get_hand(id)


func _hit(bm: Object, i: int, amount: int) -> void:
	bm._current_actor_id = "hero:napoleon"
	bm._deal_damage_to_enemy(i, amount, "slash")


func _lost(bm: Object, id: String = "napoleon") -> int:
	return 1000 - bm.team_mgr.get_current_hp(id)


func _state(bm: Object, i: int, id: String) -> Dictionary:
	return bm._mech[i]["s"].get(id, {})


func _chip(bm: Object, i: int) -> Dictionary:
	var chips: Array = bm.mech_enemy_readouts(i)
	for chip: Dictionary in chips:
		_check(_fits(chip.tip_key, chip.get("tip_args", [])), "칩 문구와 값의 수: " + chip.tip_key)
	return chips[0] if chips.size() == 1 else {}


func _info(bm: Object, i: int) -> Dictionary:
	var info: Dictionary = bm.mech_intent_info(
			i, bm.get_enemy(i).intent_pattern[bm._enemy_intent_index[i]]
	)
	if not info.is_empty():
		_check(
				_fits(info.tip_key, info.tip_args) and _fits(info.label_key, []),
				"의도 문구와 값의 수: " + info.tip_key
		)
	return info


func _fits(key: String, args: Array) -> bool:
	var text := str(TranslationServer.translate(key))
	return text != key and text.replace("%%", "").count("%d") == args.size()


func _costs(cards: Array) -> Array:
	var costs: Array = cards.map(func(c: Resource) -> int: return c.cost)
	costs.sort()
	return costs


# ─── C8 아귀 ───

func _test_devour() -> void:
	var ghost := func() -> Resource: return Buddhist.hungry_ghost(null)  # 인과응보도 켜 둔다 — 퇴장에는 없어야 한다
	var bm: Variant = _battle([ghost.call()])
	_same(
			[_costs(_hero_turn(bm)), _state(bm, 0, "devour").eaten],
			[[0, 1, 1, 2], 0],
			"첫 영웅 차례에는 먹지 않는다"
	)
	_same([_chip(bm, 0).text, _chip(bm, 0).tip_key], ["0/3", "mech.devour.tip"], "먹기 전 칩")
	var names: Array = []
	bm.cards_exhausted_by_enemy.connect(func(list: Array) -> void: names.append_array(list))
	_enemy_turn(bm, 0)
	_same(
			[_state(bm, 0, "devour").hungry, _chip(bm, 0).tip_key],
			[true, "mech.devour.tip_hungry"],
			"행동하면 굶주린다"
	)
	_same(_costs(_hero_turn(bm)), [1, 1, 2], "가장 싼 카드를 먹는다")
	_same(
			[_costs(bm._enemy_stolen_cards), _chip(bm, 0).text, names],
			[[0], "1/3", ["napoleon cost 0"]],
			"먹은 카드 기록과 알림"
	)
	_hero_turn(bm)
	_same(
			[_state(bm, 0, "devour").eaten, bm.deck_mgr.get_hand("napoleon").size()],
			[1, 3],
			"행동하지 않았으면 더 먹지 않는다"
	)
	bm._enemy_status[0]["stun"] = 1
	_enemy_turn(bm, 0)
	_same(_state(bm, 0, "devour").hungry, false, "기절로 쉰 차례에는 굶주리지 않는다")
	_enemy_turn(bm, 0)
	_hero_turn(bm)
	_same([_state(bm, 0, "devour").eaten, bm.is_enemy_alive(0)], [2, true], "두 장까지는 남아 있다")
	_enemy_turn(bm, 0)
	var hp: int = bm.team_mgr.get_current_hp("napoleon")
	_hero_turn(bm)
	_same(
			[bm.is_enemy_alive(0), bm.is_battle_active, events],
			[false, false, ["toast_leave", "gone 0", "won"]],
			"세 장째에 떠나고 한 번 이긴다"
	)
	_same(
			[
				bm.team_mgr.get_current_hp("napoleon"),
				bm._enemy_stolen_cards.size(),
				_costs(bm.deck_mgr.get_full_deck()),
			],
			[hp, 0, [0, 1, 1, 2]],
			"퇴장에는 인과응보가 없고 카드는 전투 끝에 돌아온다"
	)
	_free(bm)
	# 손패가 비어도 센다
	bm = _battle([ghost.call()], ["napoleon"], {"napoleon": []})
	for _i in range(3):
		_enemy_turn(bm, 0)
		_hero_turn(bm)
	_same(
			[_state(bm, 0, "devour").eaten, events],
			[3, ["toast_empty", "toast_empty", "toast_empty", "toast_leave", "gone 0", "won"]],
			"빈 손만 세 번 핥아도 떠난다"
	)
	_free(bm)
	# 영웅 차례마다 한 장까지
	bm = _battle([ghost.call(), ghost.call(), ghost.call()])
	for i in range(3):
		_enemy_turn(bm, i)
	_same(
			[
				_hero_turn(bm).size(),
				range(3).map(func(i: int) -> int: return _state(bm, i, "devour").eaten),
			],
			[3, [1, 0, 0]],
			"혼자면 아귀 셋이어도 한 차례에 한 장"
	)
	_same(_state(bm, 1, "devour").hungry, true, "못 먹은 아귀는 굶주린 채 남는다")
	_same(
			[
				_hero_turn(bm).size(),
				range(3).map(func(i: int) -> int: return _state(bm, i, "devour").eaten),
			],
			[2, [1, 1, 0]],
			"다음 차례는 다음 아귀 몫"
	)
	_free(bm)
	var ids := ["napoleon", "musashi", "joan_of_arc"]
	bm = _battle([ghost.call(), ghost.call(), ghost.call()], ids)
	for i in range(3):
		_enemy_turn(bm, i)
	_same(
			ids.map(func(id: String) -> int: return _hero_turn(bm, id).size()),
			[3, 3, 3],
			"셋이면 한 장씩 나눠 먹힌다"
	)
	_free(bm)
	# 고르는 규칙
	var Devour := load("res://resources/enemies/mechanics/devour.gd")
	var hand := [_card("a", 1), _card("a", 2), _card("a", 1), _card("a", 2)]
	_check(
			Devour._pick(hand, "cheapest") == hand[0] and Devour._pick(hand, "priciest") == hand[1],
			"값이 같으면 손패 앞쪽"
	)
	_check(Devour._pick(hand, "random") in hand, "무작위도 손패 안에서")


func _test_devour_return() -> void:
	for on_turn: bool in [true, false]:
		var bm: Variant = _battle(
				[_quiet(Buddhist.hungry_ghost(null)), _quiet(Buddhist.yaksha(null))]
		)
		for _i in range(2):
			_enemy_turn(bm, 0)
			_hero_turn(bm)
		var eaten: Array = bm._enemy_stolen_cards.duplicate()
		_same(eaten.size(), 2, "두 장 먹힌 상태")
		var drawn: Array = []
		bm.deck_mgr.card_drawn.connect(func(card: Resource) -> void: drawn.append(card))
		bm._current_actor_id = "hero:napoleon" if on_turn else "enemy:1"
		bm._deal_damage_to_enemy(0, 999)
		var hand: Array = bm.deck_mgr.get_hand("napoleon")
		_same(
				[hand.slice(-2) == eaten, hand.size(), bm._enemy_stolen_cards.size(), events],
				[true, 4, 0, ["toast_return", "gone 0"]],
				"쓰러뜨리면 주인의 손으로 돌아온다"
		)
		_same(drawn, eaten if on_turn else [], "주인 차례일 때만 뽑기 알림이 간다")
		_free(bm)
	# 마지막 적으로 쓰러뜨려도 카드가 두 벌이 되지 않는다
	var last: Variant = _battle([_quiet(Buddhist.hungry_ghost(null))])
	_enemy_turn(last, 0)
	_hero_turn(last)
	_hit(last, 0, 999)
	_same(
			[events, _costs(last.deck_mgr.get_full_deck())],
			[["toast_return", "gone 0", "won"], [0, 1, 1, 2]],
			"마지막 아귀"
	)
	_free(last)
	# 주인이 쓰러져 있으면 전투가 끝날 때 돌아온다
	var bm: Variant = _battle(
			[_quiet(Buddhist.hungry_ghost(null)), _quiet(Buddhist.yaksha(null))],
			["napoleon", "musashi"]
	)
	_enemy_turn(bm, 0)
	_hero_turn(bm, "musashi")
	bm.team_mgr.take_damage("musashi", 9999)
	_hit(bm, 0, 999)
	_same([bm._enemy_stolen_cards.size(), events], [1, ["gone 0"]], "쓰러진 주인의 카드는 맡아 둔다")
	_hit(bm, 1, 999)
	_same(
			[bm._enemy_stolen_cards.size(), bm.deck_mgr.get_full_deck().size()],
			[0, 8],
			"전투가 끝나면 모두 돌아온다"
	)
	_free(bm)


# ─── C16 가루다와 나가 알 ───

func _test_predator() -> void:
	var bm: Variant = _battle([Buddhist.garuda(null), _quiet(Buddhist.naga_spawn(null))])
	_same(
			[_chip(bm, 0).text, _chip(bm, 0).tip_args, _chip(bm, 0).has("color")],
			["+2", [2, 2], false],
			"가루다 칩"
	)
	_same([_chip(bm, 1).tip_key, _chip(bm, 1).tip_args], ["mech.predator.tip_prey", [2, 2]], "알 칩")
	_enemy_turn(bm, 0)
	_same(
			[bm.is_enemy_alive(1), bm._enemy_status[0].get("strength"), _chip(bm, 0).has("color")],
			[true, 1, true],
			"첫 차례에는 삼키지 않는다"
	)
	var shown: int = bm.team_mgr.get_current_hp("napoleon")
	_enemy_turn(bm, 0)
	_same(
			[
				bm.is_enemy_alive(1),
				bm._enemy_status[0].strength,
				bm.get_enemy_hp(0),
				bm._enemy_status[0].poison_dur,
			],
			[false, 3, 26, 2],
			"둘째 차례에 삼키고 힘과 독을 받는다"
	)
	_same(
			[
				shown - bm.team_mgr.get_current_hp("napoleon"),
				bm._hero_status.get("napoleon", {}).get("poison_dmg", 0),
				events,
			],
			[9, 0, ["toast", "gone 1"]],
			"그 차례 공격은 그대로, 알의 독은 없다"
	)
	_same(bm.mech_enemy_readouts(0), [], "먹이가 없으면 칩도 없다")
	_free(bm)
	bm = _battle([Buddhist.garuda(null)])
	_same(bm.mech_enemy_readouts(0), [], "혼자면 칩이 없다")
	_enemy_turn(bm, 0)
	_enemy_turn(bm, 0)
	_same([bm._enemy_status[0].strength, _lost(bm)], [1, 7], "혼자면 전과 같다")
	_free(bm)
	bm = _battle([_quiet(Buddhist.naga_spawn(null))])
	_same(bm.mech_enemy_readouts(0), [], "가루다 없는 알에는 칩이 없다")
	_free(bm)
	bm = _battle([Buddhist.garuda(null), _quiet(Buddhist.naga_spawn(null))])
	_hit(bm, 1, 999)
	_same(
			[bm._hero_status["napoleon"].get("poison_dmg"), bm._enemy_status[0].get("strength", 0)],
			[2, 0],
			"직접 쓰러뜨린 알은 독을 뿌리고 가루다는 그대로다"
	)
	_same(bm.mech_enemy_readouts(0), [], "알이 쓰러지면 가루다 칩이 사라진다")
	_free(bm)
	for blocker: String in ["stun", "enthrall"]:
		bm = _battle([Buddhist.garuda(null), _quiet(Buddhist.naga_spawn(null))])
		_enemy_turn(bm, 0)
		bm._enemy_status[0][blocker] = 1
		_enemy_turn(bm, 0)
		_same(bm.is_enemy_alive(1), true, blocker + " 된 가루다는 삼키지 않는다")
		_free(bm)
	# 삼킨 독으로 쓰러질 수 있다
	bm = _battle([Buddhist.garuda(null), _quiet(Buddhist.naga_spawn(null))])
	_enemy_turn(bm, 0)
	bm._enemy_hp[0] = 2
	_enemy_turn(bm, 0)
	_same(
			[bm.is_battle_active, events],
			[false, ["toast", "gone 1", "gone 0", "won"]],
			"삼킨 독으로 쓰러지면 이긴다"
	)
	_free(bm)

# ─── C6 금강역사 ───

func _pair(count: int) -> Array:
	return range(count).map(func(_i: int) -> Resource: return _quiet(Buddhist.vajrapani(null)))


func _test_paired() -> void:
	var bm: Variant = _battle(_pair(2))
	_same(
			[bm._enemy_intent_index, _chip(bm, 0).text, _chip(bm, 1).text],
			[[0, 1], "+2", "+2"],
			"둘이면 엇박으로 시작한다"
	)
	var round := func() -> void:
		for i in range(2):
			_enemy_turn(bm, i)
	round.call()
	_same([_lost(bm), bm._enemy_block, bm._enemy_intent_index], [14, [0, 10], [1, 0]], "한 라운드 뒤")
	round.call()
	_same(
			[_lost(bm), bm._enemy_block, bm._enemy_intent_index],
			[28, [10, 0], [0, 1]],
			"방어는 자기 공격 차례에 풀린다"
	)
	bm._enemy_status[0]["stun"] = 1
	round.call()
	_check(bm._enemy_intent_index[0] != bm._enemy_intent_index[1], "기절해도 엇박이 유지된다")
	bm._enemy_status[0]["strength"] = 3
	_same(_chip(bm, 1).text, "+5", "물려받을 힘 표시")
	bm._enemy_block[0] = 0
	events.clear()
	_hit(bm, 0, 999)
	_same(
			[
				bm._enemy_status[1].strength,
				_state(bm, 1, "paired").inherited,
				_chip(bm, 1).tip_key,
				events,
			],
			[5, true, "mech.paired.tip_done", ["toast", "gone 0"]],
			"남은 쪽이 힘을 물려받는다"
	)
	bm._enemy_block[1] = 0
	_hit(bm, 1, 999)
	_same(
			[bm.is_battle_active, events.count("won"), events.count("toast")],
			[false, 1, 1],
			"둘 다 쓰러지면 끝난다"
	)
	_free(bm)
	bm = _battle(_pair(1))
	var beats: Array = [bm._enemy_intent_index[0]]
	for _i in range(2):
		_enemy_turn(bm, 0)
		beats.append(bm._enemy_intent_index[0])
	_same([beats, bm.mech_enemy_readouts(0)], [[0, 1, 0], []], "혼자여도 두 박자")
	bm._enemy_block[0] = 0
	_hit(bm, 0, 30)
	_same(
			[bm.get_enemy_hp(0), bm._enemy_status[0].get("strength", 0), bm._enemy_intent_index[0]],
			[20, 0, 0],
			"체력 문턱이 없다"
	)
	_free(bm)
	bm = _battle(_pair(3))
	_same([bm._enemy_intent_index, bm.mech_enemy_readouts(2)], [[0, 1, 0], []], "셋째는 혼자다")
	_free(bm)
	# 나중에 들어온 짝도 엇박으로 맞춘다
	bm = _battle(_pair(1))
	_enemy_turn(bm, 0)
	bm.mech_spawn(_pair(1)[0])
	_same(bm._enemy_intent_index, [1, 0], "소환된 짝")
	_free(bm)


# ─── C5 시해선 ───

func _test_husk() -> void:
	var fresh := func() -> Object: return _battle([Daoist.hermit_ghost(null)])
	var bm: Variant = fresh.call()
	_same([_chip(bm, 0).text, _chip(bm, 0).tip_args, _info(bm, 0)], ["1", [50], {}], "처음 칩")
	_hit(bm, 0, 33)
	_same([bm.get_enemy_hp(0), _state(bm, 0, "husk").get("phase", 0)], [1, 0], "쓰러지기 직전에는 그대로다")
	bm._enemy_status[0].merge({"weak": 2, "vulnerable": 2, "stun": 1, "strength": 4})
	_hit(bm, 0, 34)
	_same(
			[bm.is_enemy_alive(0), bm.get_enemy_hp(0), _state(bm, 0, "husk").phase, events],
			[true, 1, 1, ["toast_shed"]],
			"첫 죽음은 허물이 된다"
	)
	_same(
			[
				bm._enemy_status[0].get("stun", 0),
				bm._enemy_status[0].get("vulnerable", 0),
				bm._enemy_status[0].strength,
			],
			[0, 0, 4],
			"약한 상태는 벗고 힘은 남는다"
	)
	_same(
			[
				_chip(bm, 0).gray,
				_info(bm, 0).number,
				bm.get_intent_display_damage(0, bm.get_enemy(0).intent_pattern[0]),
			],
			[0.7, 17, 0],
			"허물의 표시"
	)
	_hit(bm, 0, 1)
	_same([bm.is_enemy_alive(0), events], [false, ["toast_shed", "gone 0", "won"]], "허물을 때리면 끝난다")
	_free(bm)
	bm = fresh.call()
	_enemy_turn(bm, 0)
	var before := _lost(bm)
	_hit(bm, 0, 99)
	_enemy_turn(bm, 0)
	_same(
			[
				bm.get_enemy_hp(0),
				_lost(bm) - before,
				bm._enemy_intent_index[0],
				_state(bm, 0, "husk").phase,
				bm.mech_enemy_readouts(0),
			],
			[17, 0, 0, 2, []],
			"그대로 두면 되살아나고 그 차례는 쉰다"
	)
	_enemy_turn(bm, 0)
	_same(_lost(bm) - before, 7, "다음 차례부터 처음 행동")
	_hit(bm, 0, 17)
	_same([events], [["toast_shed", "toast_revive", "gone 0", "won"]], "두 번째는 되살아나지 않는다")
	_free(bm)
	bm = fresh.call()
	bm._enemy_hp[0] = 2
	bm._enemy_status[0].merge({"poison_dmg": 2, "poison_dur": 3})
	_enemy_turn(bm, 0)
	_same(
			[bm.get_enemy_hp(0), _lost(bm), bm._enemy_status[0].get("poison_dmg", 0)],
			[1, 0, 0],
			"자기 차례의 독으로 허물이 되면 그 차례는 행동이 없다"
	)
	_enemy_turn(bm, 0)
	_same([bm.get_enemy_hp(0), _lost(bm), bm._enemy_intent_index[0]], [17, 0, 0], "다음 차례에 되살아난다")
	_free(bm)
	# 허물이 된 뒤 기절해도 되살아난다
	bm = fresh.call()
	_hit(bm, 0, 99)
	bm._enemy_status[0]["stun"] = 1
	_enemy_turn(bm, 0)
	_enemy_turn(bm, 0)
	_same([bm.get_enemy_hp(0), _lost(bm)], [17, 7], "기절이 겹쳐도 한 차례만 쉰다")
	_free(bm)

# ─── C19 가샤도쿠로 ───

func _test_bone_split() -> void:
	var skull := func() -> Resource: return _quiet(Japanese.gashadokuro(null))
	var bm: Variant = _battle([skull.call()])
	_hit(bm, 0, 34)
	_same(
			[
				bm.get_enemy_hp(0),
				_state(bm, 0, "bone_split").splitting,
				_chip(bm, 0).text,
				_info(bm, 0),
			],
			[36, false, "35", {}],
			"절반 위에서는 멀쩡하다"
	)
	_hit(bm, 0, 1)
	_same(
			[_state(bm, 0, "bone_split").splitting, _info(bm, 0).number, _chip(bm, 0).text, events],
			[true, 18, "18×2", ["toast_crack"]],
			"절반에서 무너지기 시작한다"
	)
	_same(bm.get_intent_display_damage(0, bm.get_enemy(0).intent_pattern[1]), 0, "무너지는 차례의 의도 숫자")
	_hit(bm, 0, 5)
	_same(_info(bm, 0).number, 15, "더 깎으면 무더기가 작아진다")
	_enemy_turn(bm, 0)
	_same(
			[bm._enemy_alive, bm._enemy_hp.slice(1), _lost(bm), bm.is_battle_active],
			[[false, true, true], [15, 15], 0, true],
			"둘로 갈라지고 본체는 떠난다"
	)
	var pile: Resource = bm.get_enemy(1)
	_same(
			[
				pile.max_hp,
				pile.intent_pattern[0].value,
				pile.art_id,
				pile.signatures_enabled,
				_chip(bm, 1).gray,
			],
			[15, 8, "enemy.japanese.gashadokuro", false, 0.35],
			"무더기"
	)
	_same(
			[events, pile.enemy_name != str(TranslationServer.translate(pile.enemy_name))],
			[["toast_crack", "toast_split", "gone 0"], true],
			"알림과 이름"
	)
	_enemy_turn(bm, 1)
	_same(_lost(bm), 8, "무더기의 공격")
	_hit(bm, 1, 10)
	_enemy_turn(bm, 1)
	_same(bm.get_enemy_count(), 3, "무더기는 다시 갈라지지 않는다")
	_hit(bm, 1, 99)
	_hit(bm, 2, 99)
	_same([bm.is_battle_active, events.count("won")], [false, 1], "무더기 둘을 치우면 이긴다")
	_free(bm)
	bm = _battle([skull.call()])
	_hit(bm, 0, 40)
	_hit(bm, 0, 30)
	_same(
			[bm.get_enemy_count(), events],
			[1, ["toast_crack", "gone 0", "won"]],
			"갈라지기 전에 쓰러뜨리면 무더기가 없다"
	)
	_free(bm)
	bm = _battle([skull.call()])
	_hit(bm, 0, 999)
	_same(events, ["gone 0", "won"], "한 번에 쓰러뜨리면 무너지지 않는다")
	_free(bm)
	bm = _battle([skull.call()])
	_hit(bm, 0, 41)
	_enemy_turn(bm, 0)
	_same(bm._enemy_hp.slice(1), [15, 15], "홀수 체력은 올려서 나눈다")
	_free(bm)
	# 기절하면 다음 행동 차례로 밀린다
	bm = _battle([skull.call()])
	_hit(bm, 0, 40)
	bm._enemy_status[0]["stun"] = 1
	_enemy_turn(bm, 0)
	_same([bm.get_enemy_count(), _state(bm, 0, "bone_split").done], [1, false], "기절한 차례에는 갈라지지 않는다")
	_enemy_turn(bm, 0)
	_same(bm.get_enemy_count(), 3, "다음 차례에 갈라진다")
	_free(bm)
	# 자리 상한
	var crowd := func(n: int) -> Object:
		var pack: Array = [skull.call()]
		for _i in range(n):
			pack.append(_quiet(Buddhist.yaksha(null)))
		return _battle(pack)
	bm = crowd.call(5)
	_hit(bm, 0, 40)
	_enemy_turn(bm, 0)
	_same(
			[
				bm.get_enemy_count(),
				bm.is_enemy_alive(0),
				bm._enemy_status[0].get("invuln", 0),
				bm.mech_enemy_readouts(0),
				_info(bm, 0),
			],
			[6, true, 1, [], {}],
			"자리가 없으면 평소대로 행동한다"
	)
	bm._enemy_status[0]["invuln"] = 0
	_hit(bm, 0, 1)
	_enemy_turn(bm, 0)
	_same([bm.get_enemy_count(), events.count("toast_crack")], [6, 1], "다시 시도하지 않는다")
	_free(bm)
	bm = crowd.call(4)
	_hit(bm, 0, 40)
	_enemy_turn(bm, 0)
	_same(
			[bm.get_enemy_count(), bm.get_enemy_hp(5), bm.get_enemy(5).max_hp],
			[6, 30, 30],
			"자리가 하나면 남은 체력을 다 갖는다"
	)
	_free(bm)

# ─── 문구 ───

func _test_text() -> void:
	var want := {"devour": [3], "predator": [2, 2], "paired": [2], "husk": [50], "bone_split": [50]}
	var seen: Array = []
	for enemy: Resource in [
		Buddhist.hungry_ghost(null),
		Buddhist.garuda(null),
		Buddhist.vajrapani(null),
		Daoist.hermit_ghost(null),
		Japanese.gashadokuro(null),
	]:
		for version: Resource in [enemy, SmallNumbers.convert(enemy)]:
			for text: Dictionary in Mechanics.describe(version):
				if want.has(text.id):
					seen.append(text.id)
					_same(text.desc_args, want[text.id], text.id + " 설명 값")
					_check(
							_fits(text.desc_key, text.desc_args) and _fits(text.name_key, []),
							text.id + " 설명 문구"
					)
	_same(seen.size(), 10, "장치 다섯의 설명이 모두 있다")
	_same(Mechanics.describe(_quiet(Buddhist.naga_spawn(null))), [], "먹이 쪽에는 설명이 없다")

# ─── 전투는 반드시 끝난다 ───

func _pack(stage: Array) -> Array:
	var module: GDScript = {"buddhist": Buddhist, "daoist": Daoist, "japanese": Japanese}[stage[0]]
	return stage.slice(1).map(func(factory: String) -> Resource: return module.call(factory, null))


# 카드를 하나도 안 내거나(play = false), 낼 수 있는 카드를 아무 적에게나 낸다. 걸린 영웅 차례 수를 돌려준다.
func _play_out(bm: Object, play: bool) -> int:
	bm.start_player_turn()
	var turns := 0
	while bm.is_battle_active and bm.is_player_turn and turns < TURN_LIMIT:
		turns += 1
		var id: String = bm.get_current_hero_id()
		if play:
			for card: Resource in bm.deck_mgr.get_hand(id).duplicate():
				var alive: Array = range(bm.get_enemy_count()).filter(bm.is_enemy_alive)
				if not alive.is_empty() and bm.is_battle_active:
					bm.play_card(card, alive.pick_random(), id)
		if bm.is_battle_active:
			bm.end_player_turn()
	return turns


func _test_always_ends() -> void:
	seed(20261226)
	var stages: Array = [
		["buddhist"] + Buddhist.encounters()[0], ["buddhist"] + Buddhist.encounters()[4],
		["buddhist"] + Buddhist.encounters()[5], ["buddhist"] + Buddhist.encounters()[8],
		["daoist"] + Daoist.encounters()[2], ["japanese"] + Japanese.encounters()[9],
		["buddhist", "garuda", "naga_spawn", "naga_spawn"],
		["buddhist", "vajrapani", "vajrapani", "deva_soldier"],
		["japanese", "gashadokuro"], ["buddhist", "hungry_ghost"],
	]
	for stage: Array in stages:
		var bm: Variant = _battle(_pack(stage), ["napoleon"], {}, 70)
		var turns := _play_out(bm, false)
		_check(
				not bm.is_battle_active and turns < TURN_LIMIT,
				"%s: 카드를 안 내도 끝난다 (%d 차례)" % [stage, turns]
		)
		_check("lost" in events or "hungry_ghost" in stage, "%s: 가만히 있으면 지거나 아귀가 떠난다" % [stage])
		_free(bm)
		for ids: Array in [["napoleon"], ["napoleon", "musashi", "joan_of_arc"]]:
			var decks := {}
			for id: String in ids:
				decks[id] = []
				for i in range(8):
					decks[id].append(
							_card(id, i % 3, 5)
									if i % 4
									else _card(id, 1, 5, Effect.EffectType.BLOCK)
					)
			bm = _battle(_pack(stage), ids, decks)
			turns = _play_out(bm, true)
			_same(
					[bm.is_battle_active, events.count("won"), events.count("lost")],
					[false, 1, 0],
					"%s 영웅 %d: 아무 카드나 내도 이겨서 끝난다 (%d 차례)" % [stage, ids.size(), turns]
			)
			_free(bm)
