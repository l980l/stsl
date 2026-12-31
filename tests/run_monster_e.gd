extends SceneTree
# 묶음 E (이집트·북유럽 장치) 검사: riddle · veil · chained · doom. 지금 수치 기준.
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const Counters := preload("res://resources/enemies/elite_counters.gd")
const Egyptian := preload("res://resources/enemies/egyptian/egyptian_normals.gd")
const NorseAct2 := preload("res://resources/enemies/norse/norse_act2.gd")
const NorseAct3 := preload("res://resources/enemies/norse/norse_act3.gd")
const Heroes := preload("res://resources/heroes/hero_registry.gd")
const Riddle := preload("res://resources/enemies/mechanics/riddle.gd")
const Card := preload("res://resources/card_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const A := Intent.ActionType
const T := Intent.TargetType
const LOCALES := ["ko", "en", "fr", "it", "es", "ja", "el", "zh", "zh_TW", "ru", "pt", "pl", "de"]

var passed := 0
var failed := 0
var toasts: Array = []  # 마지막 전투의 알림 키
var changes: Array = []  # 마지막 전투의 mech_changed 대상
var ends: Array = []  # 마지막 전투의 승패
var texts: Dictionary = {}  # 검사 도중 화면에 나온 문구 {키: 값의 수}
var icons: Dictionary = {}

const THREE := {"musashi": 80, "napoleon": 100, "cleopatra": 60}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster_e " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_cub()
	_test_riddle_kinds()
	_test_riddle_edges()
	_test_riddle_solvable()
	_test_adult()
	_test_veil()
	_test_chained()
	_test_chained_edges()
	_test_doom()
	_test_doom_edges()
	_test_doom_ends_battle()
	_test_long_battles()
	_test_texts()
	await _test_screen()
	for player in root.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await create_timer(0.3).timeout
	print("Monster E: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 ───

func _battle(enemies: Array, hps: Dictionary = {"musashi": 100}) -> Object:
	var heroes: Array = []
	for id: String in hps:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = hps[id]
		heroes.append(hero)
	return _battle_with(enemies, heroes, [])


func _battle_with(enemies: Array, heroes: Array, deck: Array) -> Object:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	toasts = []
	changes = []
	ends = []
	bm.mech_toast.connect(func(_i: int, key: String, args: Array, icon: String) -> void:
		toasts.append(key)
		texts[key] = args.size()
		icons[icon] = true)
	bm.mech_changed.connect(func(target: String) -> void: changes.append(target))
	bm.battle_won.connect(func() -> void: ends.append("won"))
	bm.battle_lost.connect(func() -> void: ends.append("lost"))
	for hero in heroes:
		bm.team_mgr.add_hero(hero)
	for card in deck:
		bm.deck_mgr.add_card_to_deck(card)
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _turn(bm: Object, i: int = 0) -> void:
	bm._run_one_enemy_turn(i, true)


func _hp(bm: Object, id: String = "musashi") -> int:
	return bm.team_mgr.get_current_hp(id)


# 영웅 차례 하나: 시작 훅 → 효과 없는 카드 여러 장.
func _hero_turn(bm: Object, types: Array = [], id: String = "musashi") -> void:
	Mechanics.fire_all(bm, &"hero_turn_start", {"hero_id": id})
	bm.is_player_turn = true
	for type: int in types:
		var card := Card.new()
		card.owner_id = id
		card.card_type = type
		card.cost = 0
		bm.deck_mgr._heroes[id]["hand"].append(card)
		_check(bm.play_card(card, 0), "카드를 낸다")
	bm.is_player_turn = false


func _seen(info: Dictionary) -> Dictionary:
	if info.has("tip_key"):
		texts[info["tip_key"]] = info.get("tip_args", []).size()
	if info.has("label_key"):
		texts[info["label_key"]] = info.get("label_args", []).size()
	icons[info.get("icon", "")] = true
	return info


func _chips(bm: Object, i: int = 0) -> Array:
	return bm.mech_enemy_readouts(i).map(_seen)


func _hero_chips(bm: Object, id: String) -> Array:
	return bm.mech_hero_readouts(id).map(_seen)


func _info(bm: Object, i: int = 0) -> Dictionary:
	return _seen(bm.mech_intent_info(i, bm.get_enemy_current_intent(i)))


func _shown(bm: Object, i: int = 0) -> int:
	return bm.get_intent_display_damage(i, bm.get_enemy_current_intent(i))


func _stun(bm: Object, i: int = 0) -> int:
	return bm._enemy_status[i].get("stun", 0)


func _shape(bm: Object, i: int = 0) -> Array:
	return bm.get_enemy(i).intent_pattern.map(
			func(it: Resource) -> Array: return [
				it.action_type,
				it.value,
				it.status_type if it.action_type != A.ATTACK else "",
				it.target if it.action_type != A.SPECIAL else -1,
			]
	)


# 수수께끼를 낸 상태로 만든다. nth = 몇 번째 문제인가(0부터).
func _posed(nth: int = 0, hps: Dictionary = {"musashi": 100}) -> Object:
	var bm: Variant = _battle([Egyptian.sphinx_cub(null)], hps)
	bm.mech_state(0, "riddle")["n"] = nth
	bm._enemy_intent_index[0] = 2
	_turn(bm)
	return bm


# ─── C3 수수께끼 ───

func _test_cub() -> void:
	var bm: Variant = _battle([Egyptian.sphinx_cub(null)])
	_same(
			_shape(bm),
			[
				[A.ATTACK, 8, "", T.RANDOM],
				[A.ATTACK, 8, "", T.RANDOM],
				[A.SPECIAL, 0, "mech:riddle", -1],
				[A.ATTACK, 12, "", T.RANDOM],
			],
			"새끼 패턴"
	)
	_same(
			[bm.get_enemy(0).max_hp, bm.mech_has(0, "card_thief"), bm.mech_has(0, "riddle")],
			[35, false, true],
			"새끼 체력, 도둑이 아니다"
	)
	_same(_chips(bm)[0]["tip_key"], "mech.riddle.tip_idle", "수수께끼 전 표시")
	_turn(bm)
	_turn(bm)
	_same(_hp(bm), 84, "새끼 두 번 공격")
	_same(
			[_info(bm).get("label_key"), _info(bm).get("number")],
			["mech.riddle.intent", -1],
			"수수께끼 의도 표시"
	)
	_turn(bm)
	var s: Dictionary = bm.mech_state(0, "riddle")
	_same([s["kind"], s["active"], _hp(bm)], ["no_attack", true, 84], "첫 수수께끼")
	_same(
			_chips(bm),
			[{"icon": "intent:attack", "text": "X", "tip_key": "mech.riddle.tip.no_attack"}],
			"수수께끼 칩"
	)
	_same(
			_info(bm),
			{"icon": "intent:attack", "number": 12, "tip_key": "mech.riddle.strike_tip"},
			"안 어긴 강타 표시"
	)
	# 지킨다: 스킬만 낸다.
	_hero_turn(bm, [Card.CardType.SKILL, Card.CardType.SKILL])
	_turn(bm)
	_same(
			[_hp(bm), _stun(bm), bm._enemy_intent_index[0], s["active"]],
			[84, 0, 0, false],
			"지키면 강타 없이 기절로 한 차례를 쉰다"
	)
	_check("mech.riddle.toast_solved" in toasts, "정답 알림")
	_turn(bm)
	_same(_hp(bm), 76, "다음 차례에는 다시 공격한다")
	_free(bm)
	# 어긴다.
	bm = _posed()
	_hero_turn(bm, [Card.CardType.ATTACK])
	_same(_chips(bm)[0]["tip_key"], "mech.riddle.tip.broken", "어긴 표시")
	_same([_info(bm), _shown(bm)], [{}, 12], "어긴 뒤에는 평범한 공격 표시")
	_turn(bm)
	_same([_hp(bm), _stun(bm), bm._enemy_intent_index[0]], [88, 0, 0], "어기면 강타")
	_same(
			toasts,
			["mech.riddle.toast.no_attack", "mech.riddle.toast_broken", "mech.riddle.toast_failed"],
			"어긴 알림"
	)
	_same(_chips(bm)[0]["tip_key"], "mech.riddle.tip_idle", "판정 뒤에는 남는 표시가 없다")
	_free(bm)


func _test_riddle_kinds() -> void:
	var skill: int = Card.CardType.SKILL
	for count: int in [0, 2, 3]:
		var bm: Variant = _posed(1)
		var types: Array = []
		types.resize(count)
		types.fill(skill)
		_hero_turn(bm, types)
		var s: Dictionary = bm.mech_state(0, "riddle")
		_same(
				[s["kind"], s["limit"], s["broken"]],
				["max_cards", 2, count == 3],
				"카드 수 제한, %d장" % count
		)
		_same(_chips(bm)[0]["text"], "%d/2" % count, "카드 수 칩, %d장" % count)
		_turn(bm)
		_same(_hp(bm), 88 if count == 3 else 100, "카드 %d장의 결과" % count)
		_free(bm)
	var bm: Variant = _posed(1, {"musashi": 100, "napoleon": 100, "cleopatra": 100})
	_same(bm.mech_state(0, "riddle")["limit"], 6, "셋이면 여섯 장")
	# 파티 전체를 합쳐 센다.
	for id: String in ["musashi", "napoleon", "cleopatra"]:
		_hero_turn(bm, [skill, skill], id)
	_same(
			[_chips(bm)[0]["text"], bm.mech_state(0, "riddle")["broken"]],
			["6/6", false],
			"여섯 장까지 지킨 것이다"
	)
	_hero_turn(bm, [skill], "musashi")
	_check(bm.mech_state(0, "riddle")["broken"], "일곱 장째에 어긴다")
	_free(bm)
	for type: int in [Card.CardType.ATTACK, Card.CardType.POWER, skill]:
		bm = _posed(2)
		_hero_turn(bm, [type])
		_same(
				[bm.mech_state(0, "riddle")["kind"], bm.mech_state(0, "riddle")["broken"]],
				["no_skill", type == skill],
				"스킬 금지, 카드 종류 %d" % type
		)
		_same(_chips(bm)[0]["icon"], "intent:skill", "스킬 금지 칩")
		_free(bm)
	bm = _posed(3)
	_same(bm.mech_state(0, "riddle")["kind"], "no_attack", "네 번째는 처음 문제로")
	_free(bm)


func _test_riddle_edges() -> void:
	# 영웅 차례가 한 번도 없었다: 공짜 기절도 강타도 없이 같은 문제를 다시 낸다.
	var bm: Variant = _posed(1)
	_turn(bm)
	var s: Dictionary = bm.mech_state(0, "riddle")
	_same(
			[_hp(bm), _stun(bm), s["active"], s["kind"], s["n"]],
			[100, 0, true, "max_cards", 2],
			"영웅 차례가 없으면 같은 문제를 다시 낸다"
	)
	_hero_turn(bm)
	_turn(bm)
	_same([_hp(bm), s["active"], bm._enemy_intent_index[0]], [100, false, 0], "그 뒤에는 보통 때처럼 풀린다")
	_free(bm)
	# 이미 기절한 스핑크스
	bm = _posed()
	bm._enemy_status[0]["stun"] = 1
	_hero_turn(bm)
	Mechanics.fire_owner(bm, &"enemy_turn_start", 0, {})
	_same([_stun(bm), bm._enemy_intent_index[0]], [1, 0], "이미 기절했으면 기절을 더하지 않는다")
	_free(bm)
	# 어긴 채 기절시키면 강타는 다음 차례로 밀린다.
	bm = _posed()
	_hero_turn(bm, [Card.CardType.ATTACK])
	bm._enemy_status[0]["stun"] = 1
	_turn(bm)
	_same([_hp(bm), bm._enemy_intent_index[0]], [100, 3], "기절한 차례에는 강타가 없다")
	_turn(bm)
	_same([_hp(bm), bm._enemy_intent_index[0]], [88, 0], "깨어나면 강타")
	_free(bm)
	# 낸 채로 죽으면 남는 표시도 오류도 없다.
	bm = _posed()
	bm._deal_damage_to_enemy(0, 9999)
	_same([ends, _chips(bm), _info(bm)], [["won"], [], {}], "낸 채로 죽는다")
	_free(bm)
	# 두 마리는 따로 센다.
	bm = _battle([Egyptian.sphinx_cub(null), Egyptian.sphinx_cub(null)])
	bm._enemy_intent_index[1] = 2
	bm.mech_state(1, "riddle")["n"] = 2
	bm._enemy_intent_index[0] = 2
	_turn(bm, 0)
	_turn(bm, 1)
	_hero_turn(bm, [Card.CardType.SKILL])
	_same(
			[bm.mech_state(0, "riddle")["broken"], bm.mech_state(1, "riddle")["broken"]],
			[false, true],
			"스핑크스 둘은 문제도 답도 따로"
	)
	_free(bm)


func _test_riddle_solvable() -> void:
	var order: Array = Egyptian.sphinx_cub(null).mechanics[0]["order"]
	for kind: String in order:
		for type: int in [Card.CardType.ATTACK, Card.CardType.SKILL, Card.CardType.POWER]:
			_check(not Riddle.is_broken(kind, type, 0, 0), "%s 는 카드를 안 내면 언제나 참" % kind)
	for id: String in Heroes.all_hero_ids():
		var deck: Array = load("res://resources/cards/cards_%s.gd" % id).starter_deck()
		for type: int in [Card.CardType.ATTACK, Card.CardType.SKILL]:
			_check(
					deck.filter(func(c: Resource) -> bool: return c.card_type == type).size() >= 3,
					"%s 시작 덱에 종류 %d 카드가 3장 이상" % [id, type]
			)
		for nth in range(order.size()):
			var bm: Variant = _battle_with(
					[Egyptian.sphinx_cub(null)],
					[Heroes.make_hero(id)],
					load("res://resources/cards/cards_%s.gd" % id).starter_deck()
			)
			bm.mech_state(0, "riddle")["n"] = nth
			bm._enemy_intent_index[0] = 2
			bm.start_player_turn()
			for _i in range(6):  # 실제 차례 순서로, 카드 없이 차례만 끝낸다
				if "mech.riddle.toast_solved" in toasts:
					break
				bm.end_player_turn()
			_same(
					[toasts, bm.mech_state(0, "riddle")["kind"]],
					[["mech.riddle.toast." + order[nth], "mech.riddle.toast_solved"], order[nth]],
					"%s 혼자 %s 를 푼다" % [id, order[nth]]
			)
			_free(bm)


func _test_adult() -> void:
	var bm: Variant = _battle([Egyptian.sphinx_adult(null)], {"musashi": 1000})
	_same(
			_shape(bm),
			[
				[A.ATTACK, 14, "", T.RANDOM],
				[A.ATTACK, 14, "", T.RANDOM],
				[A.ATTACK, 14, "", T.RANDOM],
				[A.SPECIAL, 0, "mech:riddle", -1],
				[A.ATTACK, 22, "", T.LOWEST_HP],
			],
			"성체 패턴"
	)
	_check(not bm.mech_has(0, "card_thief"), "성체도 도둑이 아니다")
	_free(bm)
	for broken: bool in [true, false]:
		bm = _battle([Egyptian.sphinx_adult(null)], {"musashi": 1000})
		bm._enemy_intent_index[0] = 3
		_turn(bm)
		_hero_turn(bm, [Card.CardType.ATTACK] if broken else [])
		bm._deal_damage_to_enemy(0, 40)
		_same([bm._enemy_phase[0], bm._enemy_intent_index[0]], [1, 0], "체력 절반에서 순번이 처음으로")
		_same(_info(bm).get("number"), 23, "순번이 되돌아가도 강타 숫자를 보여 준다")
		var hp: int = _hp(bm)
		_turn(bm)
		_same(
				[hp - _hp(bm), bm._enemy_intent_index[0]],
				[23, 0] if broken else [0, 0],
				"성체 판정 (어김 %s)" % broken
		)
		_free(bm)


# ─── C18 모래 장막 ───

func _test_veil() -> void:
	var bm: Variant = _battle([Egyptian.desert_scorpion(null), Egyptian.sand_wraith(null)])
	_same(
			[_shape(bm, 1), bm.get_enemy(1).max_hp],
			[
				[
					[A.DEBUFF, 1, "weak", T.RANDOM],
					[A.ATTACK, 7, "", T.RANDOM],
					[A.DEBUFF, 1, "vulnerable", T.RANDOM],
					[A.ATTACK, 7, "", T.RANDOM],
				],
				31,
			],
			"망령 패턴과 체력은 그대로"
	)
	_same(
			[_info(bm, 0).get("hidden"), _info(bm, 0).get("tip_key")],
			[true, "mech.veil.hidden_tip"],
			"전갈의 의도가 가려진다"
	)
	_same(_info(bm, 1), {}, "망령 자신은 보인다")
	_same([_chips(bm, 0), _chips(bm, 1).size()], [[], 1], "원인은 망령에 표시된다")
	_same(
			[bm.get_enemy_current_intents(0), _shown(bm, 0)],
			[[bm.get_enemy(0).intent_pattern[0]], 9],
			"봇이 읽는 값은 그대로"
	)
	bm._enemy_status[1]["stun"] = 1
	_turn(bm, 1)
	_check(_info(bm, 0).get("hidden", false), "망령이 기절해도 가린다")
	bm.mech_spawn(Egyptian.sand_scout(null))
	_check(_info(bm, 2).get("hidden", false), "전투 중 소환된 적도 가린다")
	changes.clear()
	bm._deal_damage_to_enemy(1, 9999)
	_same([_info(bm, 0), _info(bm, 2)], [{}, {}], "망령을 잡으면 모두 드러난다")
	_check("" in changes and toasts == ["mech.veil.toast_lifted"], "화면을 다시 그리고 알린다")
	_free(bm)
	bm = _battle([Egyptian.sand_wraith(null)])
	_same(_info(bm), {}, "망령 혼자면 가려진 것이 없다")
	bm._deal_damage_to_enemy(0, 9999)
	_same([ends, toasts], [["won"], []], "드러날 적이 없으면 알림도 없다")
	_free(bm)
	bm = _battle(
			[Egyptian.sand_wraith(null), Egyptian.sand_wraith(null), Egyptian.desert_scorpion(null)]
	)
	_same([_info(bm, 0), _info(bm, 1), _info(bm, 2).get("hidden")], [{}, {}, true], "망령끼리는 가리지 않는다")
	bm._deal_damage_to_enemy(0, 9999)
	_same([_info(bm, 2).get("hidden"), toasts], [true, []], "망령이 하나 남으면 여전히 가린다")
	_free(bm)
	# 자기 표시가 있는 적도 가린다 (번호가 앞이어도).
	bm = _battle([Egyptian.sphinx_cub(null), Egyptian.sand_wraith(null)])
	bm._enemy_intent_index[0] = 2
	_check(_info(bm, 0).get("hidden", false), "스핑크스의 수수께끼 의도도 가린다")
	_free(bm)

# ─── C9 사슬 ───

func _test_chained() -> void:
	var bm: Variant = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	bm._hero_status["musashi"] = {"morale": 4}
	var s: Dictionary = bm.mech_state(0, "chained")
	_same([bm.get_enemy(0).max_hp, s["chained"], s["need"]], [380, true, 95], "사슬에 묶여 시작한다")
	_same(_chips(bm).map(func(c: Dictionary) -> String: return c["text"]), ["0/95", "3"], "사슬 칩")
	_same(_chips(bm)[0]["tip_args"], [95, 3, 2], "사슬 설명 값")
	for left: int in [2, 1]:
		_turn(bm)
		_same(
				[s["chained"], s["left"], _chips(bm)[1]["text"]],
				[true, left, str(left)],
				"남은 차례 %d" % left
		)
	_turn(bm)
	_same(
			[
				_hp(bm),
				bm._hero_status["musashi"].get("morale", 0),
				bm._enemy_status[0].get("strength", 0),
			],
			[1000, 0, 1],
			"묶인 동안 공격은 없고 포효·힘은 그대로"
	)
	_same(
			[s["chained"], s["rage"], bm._enemy_intent_index[0], _shown(bm)],
			[false, 2, 3, 82],
			"세 차례 뒤 풀려나 곧바로 물 준비"
	)
	_same([_chips(bm)[0]["text"], _chips(bm)[0]["tip_args"], _info(bm)], ["x2", [2], {}], "풀린 표시")
	var hits: Array = []
	for i in range(9):
		var before: int = _hp(bm)
		var shown: int = _shown(bm) if bm.get_enemy_current_intent(0).action_type == A.ATTACK else 0
		_turn(bm)
		_same(before - _hp(bm), shown, "화면 숫자와 실제 피해가 같다 (%d번째)" % i)
		if shown > 0:
			hits.append(shown)
	_same([hits, s["rage"], _chips(bm)], [[82, 84, 43], 0, []], "두 배는 두 번뿐")
	_free(bm)
	# 피해로 끊는다.
	bm = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	bm._deal_damage_to_enemy(0, 94)
	_same(
			[bm.mech_state(0, "chained")["chained"], _chips(bm)[0]["text"], toasts],
			[true, "94/95", []],
			"피해 94 는 모자라다"
	)
	bm._deal_damage_to_enemy(0, 1)
	_same(
			[bm.mech_state(0, "chained")["chained"], bm._enemy_intent_index[0], _shown(bm), toasts],
			[false, 3, 80, ["mech.chained.toast"]],
			"피해 95 에 풀린다"
	)
	_turn(bm)
	_same(1000 - _hp(bm), 80, "풀려난 다음 차례에 문다")
	_free(bm)


func _test_chained_edges() -> void:
	var bm: Variant = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	bm._enemy_intent_index[0] = 3
	_same(
			[_shown(bm), _info(bm).get("label_key"), _info(bm).get("number")],
			[0, "mech.chained.intent", -1],
			"묶인 채 공격 순번: 표시"
	)
	_turn(bm)
	_same(_hp(bm), 1000, "묶인 채 공격 순번: 피해 없음")
	_free(bm)
	bm = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	for _i in range(3):
		bm._enemy_status[0]["stun"] = 1
		_turn(bm)
	_same(
			[bm.mech_state(0, "chained")["chained"], bm._enemy_intent_index[0]],
			[false, 3],
			"기절만 시켜도 사슬은 풀린다"
	)
	bm._enemy_status[0]["stun"] = 1
	_turn(bm)
	_same([bm.mech_state(0, "chained")["rage"], _shown(bm)], [2, 80], "풀린 뒤 기절하면 두 배는 남는다")
	bm._enemy_status[0]["weak"] = 1
	_same(_shown(bm), 70, "약화는 더해서 계산한다")
	_turn(bm)
	_same(1000 - _hp(bm), 70, "약화된 두 배 공격")
	_free(bm)
	var alone := NorseAct3.fenrir_cub(null)
	Counters.fit_party(alone, 1)
	bm = _battle([alone])
	_same([bm.get_enemy(0).max_hp, bm.mech_state(0, "chained")["need"]], [127, 32], "혼자일 때 문턱")
	bm._deal_damage_to_enemy(0, 32)
	_same(_shown(bm), 26, "혼자일 때 두 배 공격")
	_free(bm)
	bm = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	bm._deal_damage_to_enemy(0, 209)
	_same(
			[
				bm.mech_state(0, "chained")["chained"],
				bm._enemy_phase[0],
				bm._enemy_intent_index[0],
				_shown(bm),
			],
			[false, 1, 0, 88],
			"한 방에 절반 아래로: 풀림과 페이즈 전환이 겹친다"
	)
	_free(bm)
	# 병사·독도 센다.
	bm = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	bm._fire_token("musashi", 0, 0)
	var soldier: int = 380 - bm.get_enemy_hp(0)
	_check(soldier > 0, "병사가 피해를 준다")
	bm._enemy_status[0]["poison_dmg"] = 10
	bm._enemy_status[0]["poison_dur"] = 3
	_turn(bm)
	_same(bm.mech_state(0, "chained")["dmg"], soldier + 10, "병사와 독 피해를 합쳐 센다")
	_free(bm)
	# 자기 차례의 독으로 문턱을 넘으면 예고한 행동을 마치고 풀린다. 다음 차례가 두 배 공격이다.
	bm = _battle([NorseAct3.fenrir_cub(null)], {"musashi": 1000})
	bm._deal_damage_to_enemy(0, 90)
	bm._enemy_status[0]["poison_dmg"] = 10
	bm._enemy_status[0]["poison_dur"] = 1
	_turn(bm)
	_same(
			[
				_hp(bm),
				bm._enemy_status[0].get("strength", 0),
				bm.mech_state(0, "chained")["chained"],
				_shown(bm),
			],
			[1000, 1, false, 82],
			"독으로 풀려도 예고 없이 물지 않는다"
	)
	_free(bm)
	bm = _battle([NorseAct3.fenrir_cub(null)])
	bm._deal_damage_to_enemy(0, 9999)
	_same([ends, toasts, _chips(bm)], [["won"], [], []], "묶인 채 죽으면 풀림 알림이 없다")
	_free(bm)


# ─── C15 운명 선고 ───

func _norn(hps: Dictionary) -> Object:
	return _battle([NorseAct2.norn(null)], hps)


func _test_doom() -> void:
	var bm: Variant = _norn(THREE)
	_same(
			_shape(bm),
			[
				[A.SPECIAL, 0, "mech:doom", -1],
				[A.DEBUFF, 2, "vulnerable", T.ALL],
				[A.DEBUFF, 2, "weak", T.ALL],
				[A.SPECIAL, 0, "cleanse_debuff", -1],
				[A.ATTACK, 60, "", T.RANDOM],
			],
			"노른 패턴"
	)
	_same(
			[_info(bm).get("number"), _info(bm).get("tip_args"), _info(bm).get("label_key")],
			[78, [3, 78, 247], "mech.doom.intent"],
			"선고 의도 표시"
	)
	_same([_chips(bm), _hero_chips(bm, "napoleon")], [[], []], "선고 전에는 표시가 없다")
	_turn(bm)
	var s: Dictionary = bm.mech_state(0, "doom")
	_same(
			[s["target"], s["left"], s["dmg"], s["need"]],
			["napoleon", 3, 78, 247],
			"체력이 가장 많은 영웅에게 선고"
	)
	_same(
			[
				_hero_chips(bm, "napoleon")[0]["text"],
				_hero_chips(bm, "napoleon")[0]["tip_args"],
				_hero_chips(bm, "musashi"),
				_chips(bm)[0]["text"],
				_chips(bm)[0]["tip_args"],
			],
			["3", [3, 78, 247], [], "0/247", [247, 3, 78]],
			"선고 표시"
	)
	bm._hero_status.clear()
	_turn(bm)
	bm._hero_status.clear()  # 취약은 영웅 차례 끝마다 줄어 발동 전에 사라진다
	_same([s["left"], _hero_chips(bm, "napoleon")[0]["text"]], [2, "2"], "두 번째 차례")
	_turn(bm)
	_same([s["left"], _hp(bm, "napoleon")], [1, 100], "세 번째 차례")
	bm._enemy_status[0]["weak"] = 3
	_turn(bm)
	_same(
			[_hp(bm, "napoleon"), _hp(bm, "musashi"), _hp(bm, "cleopatra"), s["active"]],
			[22, 80, 60, false],
			"네 번째 차례 시작에 선고가 닥친다"
	)
	_same(
			[bm._enemy_status[0].get("weak", 0), _hero_chips(bm, "napoleon"), _chips(bm)],
			[0, [], []],
			"그 차례 행동은 정화, 표시는 사라진다"
	)
	_turn(bm)
	_turn(bm)
	_same(
			[s["active"], s["left"], s["done"], toasts.count("mech.doom.toast_set")],
			[true, 3, 0, 2],
			"여섯 번째 차례에 새 선고 하나"
	)
	_free(bm)
	# 피해로 푼다.
	bm = _norn(THREE)
	_turn(bm)
	bm._deal_damage_to_enemy(0, 246)
	_same(
			[
				bm.mech_state(0, "doom")["active"],
				_chips(bm)[0]["text"],
				_hero_chips(bm, "napoleon")[0]["tip_args"],
			],
			[true, "246/247", [3, 78, 1]],
			"피해 246 은 모자라다"
	)
	bm._deal_damage_to_enemy(0, 1)
	_same(
			[bm.mech_state(0, "doom")["active"], _hero_chips(bm, "napoleon"), toasts.back()],
			[false, [], "mech.doom.toast_broken"],
			"피해 247 에 풀린다"
	)
	for _i in range(3):
		_turn(bm)
	_same(_hp(bm, "napoleon"), 100, "풀린 선고는 닥치지 않는다")
	_free(bm)


# 선고가 바로 다음 노른 차례에 닥치는 상태.
func _due(hps: Dictionary) -> Object:
	var bm: Variant = _norn(hps)
	_turn(bm)
	bm.mech_state(0, "doom")["left"] = 1
	bm._enemy_intent_index[0] = 3
	return bm


func _test_doom_edges() -> void:
	var bm: Variant = _due({"musashi": 100})
	bm._hero_block["musashi"] = 30
	_turn(bm)
	_same(_hp(bm), 52, "방어로 막는다")
	_free(bm)
	bm = _due({"musashi": 150})
	bm._hero_status["musashi"] = {"vulnerable": 1}
	_turn(bm)
	_same(_hp(bm), 33, "취약이면 117")
	_free(bm)
	# 대상이 먼저 쓰러진다 → 옮겨 가지 않고, 되살아나도 돌아오지 않는다.
	bm = _due(THREE)
	bm._deal_damage_to_hero("napoleon", 9999)
	_same([bm.mech_state(0, "doom")["active"], _chips(bm)], [false, []], "대상이 쓰러지면 선고도 사라진다")
	bm.team_mgr.revive("napoleon", 50)
	_check(bm.team_mgr.is_alive("napoleon"), "되살렸다")
	_turn(bm)
	_same(
			[_hp(bm, "napoleon"), _hp(bm, "musashi"), _hp(bm, "cleopatra")],
			[50, 80, 60],
			"다른 영웅에게도, 되살아난 영웅에게도 닥치지 않는다"
	)
	_free(bm)
	# 독처럼 피해 훅 없이 쓰러진 경우
	bm = _due(THREE)
	bm.team_mgr.take_damage("napoleon", 9999)
	_same([_chips(bm), _hero_chips(bm, "napoleon")], [[], []], "독으로 쓰러진 대상에는 표시가 없다")
	_turn(bm)
	_same(
			[_hp(bm, "musashi"), _hp(bm, "cleopatra"), bm.mech_state(0, "doom")["active"]],
			[80, 60, false],
			"독으로 쓰러진 대상의 선고"
	)
	_free(bm)
	# 노른이 먼저 쓰러진다.
	bm = _battle([NorseAct2.norn(null), Egyptian.sand_scout(null)], THREE)
	_turn(bm)
	changes.clear()
	bm._deal_damage_to_enemy(0, 9999)
	_same(
			[
				bm.mech_state(0, "doom")["active"],
				_hero_chips(bm, "napoleon"),
				"" in changes,
				toasts,
			],
			[false, [], true, ["mech.doom.toast_set"]],
			"노른을 잡으면 선고가 사라진다"
	)
	_check(bm.is_battle_active, "남은 적과 전투는 이어진다")
	_free(bm)
	# 기절해도 운명은 다가온다.
	bm = _norn({"musashi": 100})
	_turn(bm)
	bm._enemy_status[0]["stun"] = 1
	_turn(bm)
	_same([bm.mech_state(0, "doom")["left"], bm._enemy_intent_index[0]], [2, 1], "기절한 차례에도 줄어든다")
	_free(bm)
	# 추방된 영웅은 고르지 않는다. 한 번에 한 명.
	bm = _norn(THREE)
	bm._hero_status["napoleon"] = {"exiled": 1}
	_turn(bm)
	_same(bm.mech_state(0, "doom")["target"], "musashi", "추방된 영웅은 건너뛴다")
	bm._hero_status.clear()
	bm._enemy_intent_index[0] = 0
	_turn(bm)
	_same(
			[
				bm.mech_state(0, "doom")["target"],
				bm.mech_state(0, "doom")["left"],
				toasts.count("mech.doom.toast_set"),
			],
			["musashi", 2, 1],
			"선고가 살아 있으면 새로 하지 않는다"
	)
	_free(bm)
	var alone := NorseAct2.norn(null)
	Counters.fit_party(alone, 1)
	bm = _battle([alone])
	_turn(bm)
	var s: Dictionary = bm.mech_state(0, "doom")
	_same(
			[
				bm.get_enemy(0).max_hp,
				bm.get_enemy(0).intent_pattern[4].value,
				s["dmg"],
				s["need"],
				s["target"],
			],
			[127, 20, 26, 83, "musashi"],
			"혼자일 때 값"
	)
	_free(bm)


func _test_doom_ends_battle() -> void:
	# 선고로 마지막 영웅이 쓰러진다: 한 번 지고, 그 차례의 행동은 없다.
	var bm: Variant = _due({"musashi": 50})
	bm._enemy_status[0]["weak"] = 3
	_turn(bm)
	_same(
			[ends, bm.is_battle_active, bm._enemy_status[0]["weak"]],
			[["lost"], false, 3],
			"선고로 지면 노른은 더 행동하지 않는다"
	)
	_free(bm)
	# 반사로 노른이 죽는다: 선고 피해는 절반, 노른의 공격은 나가지 않는다.
	bm = _due({"musashi": 100})
	bm._enemy_intent_index[0] = 4
	bm._enemy_hp[0] = 30
	bm._hero_status["musashi"] = {"counter_pending": 1}
	_turn(bm)
	_same(
			[ends, _hp(bm), bm.mech_state(0, "doom")["active"], _hero_chips(bm, "musashi")],
			[["won"], 61, false, []],
			"반사로 노른이 죽는다"
	)
	_free(bm)
	# 실제 차례 순서에서도 같은 두 경우가 멈춤 없이 끝난다.
	for reflect: bool in [false, true]:
		bm = _due({"musashi": 50})
		bm._enemy_hp[0] = 30
		bm._hero_status["musashi"] = {"counter_pending": 1 if reflect else 0}
		bm.start_player_turn()  # 노른이 더 빠르면 여기서 이미 끝난다
		bm.end_player_turn()
		_same(
				[ends, bm.is_player_turn, bm._current_actor_id],
				[["won" if reflect else "lost"], false, ""],
				"차례 줄에서 선고로 끝난다 (반사 %s)" % reflect
		)
		_free(bm)


# ─── 끝까지 돌리기 ───

func _test_long_battles() -> void:
	var packs := {
		"riddle": func() -> Array: return [Egyptian.sphinx_cub(null)],
		"riddle+veil": func() -> Array: return [
			Egyptian.sphinx_adult(null),
			Egyptian.sand_wraith(null),
		],
		"veil": func() -> Array: return [
			Egyptian.desert_scorpion(null),
			Egyptian.sand_wraith(null),
		],
		"chained": func() -> Array: return [NorseAct3.fenrir_cub(null)],
		"doom": func() -> Array: return [NorseAct2.norn(null)],
	}
	for label: String in packs:
		var bm: Variant = _battle(packs[label].call())
		bm.start_player_turn()
		var turns := 0
		while bm.is_battle_active and turns < 60:
			_check(bm.is_player_turn, "%s: 영웅 차례가 돌아온다" % label)
			turns += 1
			bm.end_player_turn()
		_same(ends, ["lost"], "%s: 영웅 혼자 카드 없이 60차례 안에 끝난다" % label)
		bm.setup_battle(packs[label].call())
		for i in range(bm.get_enemy_count()):
			for id: String in ["riddle", "doom"]:
				_check(bm.mech_state(i, id).is_empty(), "%s: 새 전투에 남은 상태가 없다" % label)
		_free(bm)

# ─── 문구·아이콘 ───

func _test_texts() -> void:
	for enemy: Resource in [
		Egyptian.sphinx_cub(null),
		Egyptian.sphinx_adult(null),
		Egyptian.sand_wraith(null),
		NorseAct3.fenrir_cub(null),
		NorseAct2.norn(null),
	]:
		var found: Array = Mechanics.describe(enemy)
		_same(found.size(), 1, enemy.enemy_name + " 도감 설명")
		for text: Dictionary in found:
			texts[text["name_key"]] = 0
			texts[text["desc_key"]] = text["desc_args"].size()
	_same(texts.size(), 37, "검사 도중 나온 문구 수가 번역 줄 수와 같다")
	var before := TranslationServer.get_locale()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		for key: String in texts:
			var text: String = str(TranslationServer.translate(key))
			_check(
					text != key and text.replace("%%", "").count("%d") == texts[key],
					"%s %s 번역과 서식 자리" % [locale, key]
			)
	TranslationServer.set_locale(before)
	var utils := root.get_node("IconUtils")
	for icon: String in icons:
		if icon == "":
			continue
		var name_part := icon.get_slice(":", 1)
		var tex: Texture2D = null
		match icon.get_slice(":", 0):
			"intent":
				tex = utils.get_intent_named(name_part)
			"status":
				tex = utils.get_status_icon(name_part)
			"ui":
				tex = utils.get_ui_icon(name_part)
		_check(tex != null, "아이콘 " + icon)

# ─── 실제 전투 화면 ───

func _labels(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
	)


func _drawn(box: Node) -> Array:
	return box.get_children().filter(
			func(n: Node) -> bool: return n.has_meta(
					"mech_readout"
			) and not n.is_queued_for_deletion()
	).map(_labels)


func _wait(done: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while not done.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return done.call()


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
	tm.add_hero(gm._make_hero_by_id("musashi"))
	for card in load("res://resources/cards/cards_musashi.gd").starter_deck():
		dm.add_card_to_deck(card)
	var scene_res: PackedScene = load("res://characters/enemies/enemy_placeholder.tscn")
	var pack: Array = [
		NorseAct2.norn(scene_res),
		Egyptian.sand_wraith(scene_res),
		NorseAct3.fenrir_cub(scene_res),
	]
	for enemy in pack:
		enemy.speed = 1  # 영웅이 먼저, 적은 천천히
	gm.pending_enemies = pack
	Engine.time_scale = 8
	change_scene_to_file("res://scenes/battle/battle_scene.tscn")
	if not await _wait(func() -> bool: return bm.is_player_turn):
		_check(false, "전투 화면이 영웅 차례까지 간다")
		return
	var scene: Variant = current_scene
	var tip: String = str(TranslationServer.translate("mech.veil.hidden_tip"))
	_same(
			[
				_labels(scene._enemy_nodes[0]["intent_box"]),
				scene._enemy_nodes[0]["btn"].get_meta("_sacred_tip", ""),
			],
			[[], tip],
			"화면: 노른의 의도가 가려진다"
	)
	_same(_drawn(scene.board.enemy_status_boxes[2]), [["0/95"], ["3"]], "화면: 사슬 칩")
	bm._deal_damage_to_enemy(1, 9999)
	await process_frame
	_same(
			[
				_labels(scene._enemy_nodes[0]["intent_box"]),
				scene._enemy_nodes[0]["btn"].get_meta("_sacred_tip", "") != tip,
			],
			[["78"], true],
			"화면: 망령을 잡으면 선고 의도가 드러난다"
	)
	bm.mech_remove_enemy(2, "test")
	Mechanics.fire_special(bm, 0, bm.get_enemy(0).intent_pattern[0])
	await process_frame
	_same(
			[
				_drawn(scene.board.hero_status_boxes["musashi"]),
				_drawn(scene.board.enemy_status_boxes[0]),
			],
			[[["3"]], [["0/247"]]],
			"화면: 선고 칩"
	)
	# 실제 시간으로 도는 노른 차례에서 선고로 전투가 끝난다.
	bm.mech_state(0, "doom")["left"] = 1
	bm.team_mgr.take_damage("musashi", _hp(bm) - 5)
	var result: Array = []
	bm.battle_lost.connect(func() -> void: result.append("lost"))
	bm._turn_queue_at["enemy:0"] = 0.0  # 다음은 노른 차례
	bm.end_player_turn()
	await _wait(func() -> bool: return not bm.is_battle_active)
	_same([result, bm.is_battle_active], [["lost"], false], "화면: 선고로 전투가 끝난다")
	Engine.time_scale = 1
