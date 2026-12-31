extends SceneTree
# 묶음 B(보스 장치) 검사. 실행: bash tools/run_live_balance_checks.sh run_monster_b
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const A := Intent.ActionType
const T := Intent.TargetType
const PARTY := ["musashi", "napoleon", "yi_sun_sin"]

# [파일, 팩토리, 약점 속성, 약점 행동이 있는 페이즈]
const WEAK_BOSSES := [
	["greek/greek_act1", "hydra", "poison", [1]],
	["egyptian/egyptian_act1", "sekhmet", "fire", [1]],
	["buddhist/buddhist_act3", "acalanatha", "holy_fire", [1, 2]],
	["japanese/japanese_act2", "shuten_doji", "curse", [1, 2]],
	["japanese/japanese_act3", "yamata_no_orochi", "fire", [2]],
	["greek/greek_act3", "kronos", "holy_slash", [1, 2]],
	["egyptian/egyptian_act3", "ra_horakhty", "holy_fire", [1, 2]],
	["buddhist/buddhist_act2", "guanyin", "holy_strike", [1, 2]],
	["daoist/daoist_act1", "eastern_king", "lightning", [1, 2]],
]
const STANCE_BOSSES := [
	["norse/norse_act1", "fjorgynn"], ["norse/norse_act2", "surtr"],
	["norse/norse_act3", "jormungandr"],
	["daoist/daoist_act2", "xuanwu"], ["daoist/daoist_act3", "jade_emperor"],
	["japanese/japanese_act1", "raijin"], ["japanese/japanese_act3", "yamata_no_orochi"],
]

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster_b " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_inflict()
	_test_weak_damage()
	_test_weak_decay()
	_test_shift()
	_test_boss_patterns()
	_test_sekhmet_combo()
	_test_weak_intents()
	_test_stance()
	_test_time_limit()
	_test_cycle()
	_test_hydra_heal()
	_test_hydra_heads()
	_test_describe()
	_test_reset_and_solo()
	print("Monster B: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 (적 수치는 옛 단위) ───

func _intent(type: int, value: int = 0, status: String = "", element: String = "") -> Resource:
	var intent := Intent.new()
	intent.action_type = type
	intent.value = value
	intent.status_type = status
	intent.damage_type = element
	intent.target = T.ALL
	return intent


func _enemy(intents: Array, hp: int = 5000) -> Resource:
	var enemy := Enemy.new()
	enemy.max_hp = hp
	enemy.signatures_enabled = false
	enemy.intent_pattern = intents
	return enemy


func _boss(row: Array) -> Resource:
	return load("res://resources/enemies/%s.gd" % row[0]).call(row[1], null)


func _battle(enemies: Array, ids: Array = PARTY, hp: int = 1000) -> Object:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in ids:
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = hp
		bm.team_mgr.add_hero(hero)
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _weak(bm: Object, hid: String) -> Dictionary:
	return bm.mech_hero_state(hid, "hero_weakness")


func _hp(bm: Object, hid: String = "musashi") -> int:
	return bm.team_mgr.get_current_hp(hid)


# 적 차례 한 번에 이 영웅이 잃은 체력
func _hit(bm: Object, hid: String = "musashi") -> int:
	var before := _hp(bm, hid)
	bm._run_one_enemy_turn(0, true)
	return before - _hp(bm, hid)


func _hurt(bm: Object, amount: float, element: String) -> int:
	var before: int = bm._enemy_hp[0]
	bm._deal_damage_to_enemy(0, amount, element)
	return before - bm._enemy_hp[0]


func _heroes_end(bm: Object) -> void:
	for hero in bm.team_mgr.get_living_heroes():
		Mechanics.fire_all(bm, &"hero_turn_end", {"hero_id": hero.hero_id})


func _phase(bm: Object, phase: int) -> void:
	bm._enemy_phase[0] = phase
	bm._enemy_intent_index[0] = 0


func _name(element: String) -> String:
	return str(TranslationServer.translate("battle.element." + element))


func _family(id: String) -> String:
	return str(TranslationServer.translate("mech.weakness_cycle.family." + id))


func _filled(key: String, args: Array) -> String:
	var text: String = str(TranslationServer.translate(key))
	_check(text != key, key + " 문구가 있다")
	_same(text.replace("%%", "").count("%d") + text.count("%s"), args.size(), key + " 서식 자리와 값의 수")
	return text % args if not args.is_empty() else text


# ─── A2+A3 약점 부여·속성 변경 ───

func _inflict(element: String, turns: int) -> Resource:
	return _intent(A.SPECIAL, turns, "mech:hero_weakness:inflict:" + element)


func _shift(element: String, attacks: int) -> Resource:
	return _intent(A.SPECIAL, attacks, "mech:hero_weakness:shift:" + element)


func _test_inflict() -> void:
	for party: Array in [PARTY, ["musashi"]]:
		var bm: Variant = _battle([_enemy([_inflict("fire", 3)])], party)
		var notified: Array = []
		var toasts: Array = []
		bm.mech_changed.connect(func(target: String) -> void: notified.append(target))
		bm.mech_toast.connect(func(_i, key, args, _icon) -> void: toasts.append([key, args]))
		bm._run_one_enemy_turn(0, true)
		for hid: String in party:
			_same(_weak(bm, hid), {"fire": 3}, "%d명: %s 약점" % [party.size(), hid])
			_check(hid in notified, hid + " 상태 줄을 다시 그린다")
		_same(toasts, [["mech.hero_weakness.toast_inflict", [_name("fire")]]], "약점 알림은 한 번")
		_filled(toasts[0][0], toasts[0][1])
		_weak(bm, "musashi")["fire"] = 5
		bm._run_one_enemy_turn(0, true)
		_same(_weak(bm, "musashi"), {"fire": 5}, "더 긴 약점은 줄지 않는다")
		_free(bm)
	var bm: Variant = _battle([_enemy([_inflict("fire", 3)])])
	bm.team_mgr.take_damage("napoleon", 9999)
	bm._run_one_enemy_turn(0, true)
	_same(_weak(bm, "napoleon"), {}, "쓰러진 영웅에게는 걸리지 않는다")
	_free(bm)


func _test_weak_damage() -> void:
	var fire := _intent(A.ATTACK, 200, "", "fire")
	var blunt := _intent(A.ATTACK, 200, "", "blunt")
	var bm: Variant = _battle([_enemy([fire, blunt])])
	_same(_hit(bm), 20, "약점이 없으면 20")
	bm._enemy_intent_index[0] = 0
	for hid: String in PARTY:
		_weak(bm, hid)["fire"] = 9
	_same(_hit(bm), 30, "약점 속성은 30")
	_same(_hit(bm), 20, "다른 속성은 20")
	bm._hero_status["musashi"] = {"vulnerable": 9}
	_same(_hit(bm), 40, "취약과 합산해 40")
	bm._hero_status["musashi"] = {}
	bm._enemy_intent_index[0] = 0
	bm._hero_block["musashi"] = 10
	_same(_hit(bm), 20, "방어 10 은 배율 뒤에 뺀다")
	var before := _hp(bm)
	bm._deal_damage_to_hero("musashi", 20, "fire")
	_same(before - _hp(bm), 20, "적의 공격이 아닌 피해(인과응보)에는 붙지 않는다")
	before = _hp(bm)
	_weak(bm, "musashi")["poison"] = 9
	bm._hero_status["musashi"] = {"poison_dmg": 4, "poison_dur": 2}
	bm._tick_hero_poison("musashi")
	_same(before - _hp(bm), 4, "독 틱에는 붙지 않는다")
	_free(bm)
	# 전역과 명시가 같이 있어도 한 번만 붙는다.
	var enemy := _enemy([fire])
	enemy.mechanics = [{"id": "hero_weakness"}]
	bm = _battle([enemy])
	_weak(bm, "musashi")["fire"] = 9
	_same(_hit(bm), 30, "명시로 붙은 보스도 30")
	_free(bm)


func _test_weak_decay() -> void:
	var bm: Variant = _battle([_enemy([_inflict("fire", 3)])], ["musashi"])
	bm._run_one_enemy_turn(0, true)
	for left: int in [3, 2, 1]:
		var chips: Array = bm.mech_hero_readouts("musashi")
		_same([_weak(bm, "musashi"), chips.size()], [{"fire": left}, 1], "남은 턴 %d" % left)
		_same(chips[0]["text"], "%s %d" % [_name("fire"), left], "영웅 칩 글자")
		_same(chips[0]["tip_args"], [_name("fire"), 50, left], "영웅 칩 값")
		_filled(chips[0]["tip_key"], chips[0]["tip_args"])
		_heroes_end(bm)
	_same([_weak(bm, "musashi"), bm.mech_hero_readouts("musashi")], [{}, []], "세 번 끝나면 풀리고 칩도 없다")
	_free(bm)
	# 실제 차례 흐름에서도 준다.
	bm = _battle([_enemy([_intent(A.ATTACK, 10)])], ["musashi"])
	bm.start_player_turn()
	_weak(bm, "musashi")["fire"] = 2
	bm.end_player_turn()
	_same(_weak(bm, "musashi"), {"fire": 1}, "차례 종료를 누르면 1 준다")
	_free(bm)


func _test_shift() -> void:
	var enemy := _enemy(
			[
				_shift("fire", 1),
				_intent(A.ATTACK, 200, "", "blunt"),
				_intent(A.ATTACK, 200, "", "blunt"),
			]
	)
	enemy.mechanics = [{"id": "hero_weakness"}]
	var bm: Variant = _battle([enemy], ["musashi"])
	_weak(bm, "musashi")["fire"] = 9
	_same(bm.mech_enemy_readouts(0), [], "바꾸기 전에는 보스 칩이 없다")
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemy_status[0].get("current_affinity"), "fire", "속성이 바뀐다")
	var chips: Array = bm.mech_enemy_readouts(0)
	_same(
			[chips.size(), chips[0]["text"], chips[0]["tip_args"]],
			[1, _name("fire"), [1, _name("fire")]],
			"보스 칩"
	)
	_filled(chips[0]["tip_key"], chips[0]["tip_args"])
	_same(_hit(bm), 30, "바뀐 속성으로 친다")
	_same(
			[bm._enemy_status[0].has("current_affinity"), bm.mech_enemy_readouts(0)],
			[false, []],
			"한 번 치면 돌아온다"
	)
	_same(_hit(bm), 20, "그다음은 원래 속성")
	# 기절해서 못 치면 남아 있고, 한 차례에 두 번 쳐도 한 번으로 센다.
	bm._enemy_intent_index[0] = 0
	bm._run_one_enemy_turn(0, true)
	bm._enemy_status[0]["stun"] = 1
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemy_status[0].get("current_affinity"), "fire", "기절한 차례에는 줄지 않는다")
	bm._enemy_status[0]["double_action"] = 1
	_same(
			[_hit(bm), bm._enemy_status[0].has("current_affinity")],
			[60, false],
			"두 번 행동은 둘 다 바뀐 속성, 한 번으로 센다"
	)
	_free(bm)


func _test_boss_patterns() -> void:
	for row: Array in WEAK_BOSSES:
		var boss := _boss(row)
		_check(
				boss.mechanics.any(func(m: Dictionary) -> bool: return m["id"] == "hero_weakness"),
				row[1] + " 장치가 붙어 있다"
		)
		_same(boss.dynamic_affinity_pool, [], row[1] + " 무작위 속성 풀이 비었다")
		var phases: Array = []
		for p in range(boss.phase_patterns.size()):
			var pattern: Array = boss.phase_patterns[p]
			for i in range(pattern.size()):
				_check(
						pattern[i].action_type not in [A.INFLICT_WEAKNESS, A.CHANGE_AFFINITY],
						row[1] + " 옛 행동이 없다"
				)
				if pattern[i].status_type == "mech:hero_weakness:inflict:" + row[2]:
					phases.append(p)
					_same([
						pattern[i].value,
						pattern[i + 1].status_type,
						pattern[i + 1].value,
						pattern[i + 2].action_type,
					],
						[3, "mech:hero_weakness:shift:" + row[2], 1, A.ATTACK],
						"%s %d단계: 약점 → 속성 → 강타" % [row[1], p])
		_same(phases, row[3], row[1] + " 약점을 거는 페이즈")


func _test_sekhmet_combo() -> void:
	var bm: Variant = _battle([_boss(WEAK_BOSSES[1])])
	_phase(bm, 1)
	for step in range(2):
		_same(_hit(bm), 0, "세크메트 준비 %d" % step)
		_heroes_end(bm)
	var before: Array = PARTY.map(func(hid: String) -> int: return _hp(bm, hid))
	bm._run_one_enemy_turn(0, true)
	for i in range(PARTY.size()):
		_same(before[i] - _hp(bm, PARTY[i]), 30, "세크메트 강타: " + PARTY[i])
	_free(bm)


func _test_weak_intents() -> void:
	var enemy := _enemy(
			[_inflict("fire", 3), _shift("fire", 1), _intent(A.ATTACK, 200, "", "blunt")]
	)
	enemy.mechanics = [{"id": "hero_weakness"}]
	var bm: Variant = _battle([enemy, _enemy([_intent(A.ATTACK, 10)])])
	var info: Dictionary = bm.mech_intent_info(0, enemy.intent_pattern[0])
	_same(
			[info["icon"], info["number"], info["tip_args"]],
			["intent:debuff", 3, [_name("fire"), 3, 50]],
			"약점 의도"
	)
	_filled(info["tip_key"], info["tip_args"])
	_filled(info["label_key"], [])
	info = bm.mech_intent_info(0, enemy.intent_pattern[1])
	_same(
			[info["icon"], info["number"], info["tip_args"]],
			["intent:special", -1, [_name("fire"), _name("fire"), 50]],
			"속성 의도"
	)
	_filled(info["tip_key"], info["tip_args"])
	_filled(info["label_key"], [])
	_same(bm.mech_intent_info(0, enemy.intent_pattern[2]), {}, "공격 의도는 그대로")
	_free(bm)


# ─── A4 태세 ───

func _test_stance() -> void:
	for row: Array in STANCE_BOSSES:
		var bm: Variant = _battle([_boss(row), _enemy([_intent(A.ATTACK, 10)])])
		var toasts: Array = []
		bm.mech_toast.connect(func(_i, key, args, _icon) -> void:
			if key.begins_with("mech.stance_readout"): toasts.append([key, args]))
		var modes: Array = bm.get_enemy(0).turn_modes
		var form := _intent(A.FORM_SWITCH)
		var stance := func() -> Array: return Mechanics.script_for("stance_readout").readouts(bm, 0)
		for step in range(modes.size() + 1):
			var mode: int = step % modes.size()
			var chips: Array = stance.call()
			_same(
					[chips.size(), chips[0]["text"], chips[0]["tip_key"]],
					[
						1,
						"-50%" if mode == 0 else "+50%",
						"mech.stance_readout.tip_" + ("def" if mode == 0 else "off"),
					],
					"%s 태세 칩 %d" % [row[1], step]
			)
			var tip := _filled(chips[0]["tip_key"], chips[0]["tip_args"])
			_check(not tip.contains("mech."), "%s 태세 이름이 번역돼 있다" % row[1])
			_check(chips[0] in bm.mech_enemy_readouts(0), row[1] + " 화면에 나온다")
			var next: int = (mode + 1) % modes.size()
			var info: Dictionary = bm.mech_intent_info(0, form)
			_same(
					[info["label_key"], info["tip_key"], info["number"]],
					[
						"mech.stance_readout.intent",
						"mech.stance_readout.intent_tip_" + ("def" if next == 0 else "off"),
						-1,
					],
					"%s 전환 의도 %d" % [row[1], step]
			)
			_filled(info["tip_key"], info["tip_args"])
			_same(bm.mech_intent_info(1, form), {}, "다른 적의 의도에는 답하지 않는다")
			bm._execute_intent(0, form)
			Mechanics.fire_owner(bm, &"enemy_turn_end", 0, {"acted": true})
			_same(toasts.size(), step + 1, "%s 전환 알림 %d" % [row[1], step])
		Mechanics.fire_owner(bm, &"enemy_turn_end", 0, {"acted": true})
		_same(toasts.size(), modes.size() + 1, row[1] + " 바뀌지 않으면 알리지 않는다")
		_free(bm)
	# 수치는 그대로다.
	var enemy := _enemy([_intent(A.ATTACK, 200), _intent(A.FORM_SWITCH)])
	enemy.turn_modes = ["coil", "strike"]
	var bm: Variant = _battle([enemy])
	_same(
			[
				_hurt(bm, 20, "slash"),
				bm.get_intent_display_damage(0, bm.get_enemy(0).intent_pattern[0]),
			],
			[10, 20],
			"방어 태세 수치"
	)
	bm._enemy_intent_index[0] = 1
	bm._run_one_enemy_turn(0, true)
	_same(
			[
				_hurt(bm, 20, "slash"),
				bm.get_intent_display_damage(0, bm.get_enemy(0).intent_pattern[0]),
			],
			[20, 30],
			"공격 태세 수치"
	)
	bm._deal_damage_to_enemy(0, 99999)
	_same(bm.mech_enemy_readouts(0), [], "죽으면 칩이 없다")
	_free(bm)

# ─── A6 시간 제한 ───

func _test_time_limit() -> void:
	var bm: Variant = _battle([_boss(STANCE_BOSSES[2])], ["musashi"], 100000)
	var chip := func(b: Object) -> Dictionary: return Mechanics.script_for(
			"time_limit_readout"
	).readouts(b, 0)[0]
	var limit: int = bm.get_enemy(0).time_limit_turns
	_same([limit, chip.call(bm)["text"], chip.call(bm)["tip_args"]], [25, "25", [25]], "요르문간드르 시작")
	_filled(chip.call(bm)["tip_key"], chip.call(bm)["tip_args"])
	bm.start_player_turn()
	_same(chip.call(bm)["text"], "24", "영웅 차례 하나 뒤")
	_free(bm)
	var enemy := _enemy([_intent(A.ATTACK, 10)])
	enemy.time_limit_turns = 3
	bm = _battle([enemy], ["musashi"])
	var toasts: Array = []
	bm.mech_toast.connect(func(_i, key, _args, _icon) -> void: toasts.append(key))
	bm.turn_count = 2
	bm._run_one_enemy_turn(0, true)
	_same(
			[
				chip.call(bm)["text"],
				chip.call(bm).has("color"),
				toasts,
				bm._enemy_status[0].get("strength", 0),
			],
			["1", true, [], 0],
			"폭주 직전"
	)
	bm.turn_count = 3
	bm._run_one_enemy_turn(0, true)
	bm._run_one_enemy_turn(0, true)
	_same(
			[chip.call(bm)["text"], chip.call(bm)["tip_key"]],
			["!", "mech.time_limit_readout.tip_enraged"],
			"폭주 칩"
	)
	_filled(chip.call(bm)["tip_key"], [])
	_same(toasts, ["mech.time_limit_readout.toast"], "폭주 알림은 한 번")
	_same(bm._enemy_status[0].get("strength", 0), 1, "힘 증가는 기존 규칙 그대로(두 차례에 옛 단위 10)")
	_free(bm)

# ─── B2 옥황상제 ───

func _test_cycle() -> void:
	var bm: Variant = _battle([_boss(STANCE_BOSSES[4])], PARTY, 100000)
	bm._enemy_hp[0] = 480
	_same(bm.get_enemy(0).dynamic_resistance_pool, [], "무작위 약점 풀이 비었다")
	var cycle := Mechanics.script_for("weakness_cycle")
	for pair: Array in [["slash", 10], ["holy_slash", 10], ["blunt", 4], ["", 10]]:
		_same(_hurt(bm, 20, pair[0]), pair[1], "천계·베기 단계에서 '%s'" % pair[0])
	bm._enemy_status[0]["current_mode_index"] = 1
	_same([_hurt(bm, 20, "slash"), _hurt(bm, 20, "blunt")], [20, 4], "지상 태세")
	bm._enemy_status[0]["poison_dmg"] = 5
	bm._enemy_status[0]["poison_dur"] = 2
	var before: int = bm._enemy_hp[0]
	bm._tick_enemy_poison(0)
	_same(before - bm._enemy_hp[0], 5, "독 틱은 그대로")
	bm._enemy_status[0]["poison_dur"] = 0
	var order := ["slash", "shot", "blunt", "hex"]
	var sample := {"slash": "holy_slash", "shot": "bullet", "blunt": "holy_strike", "hex": "curse"}
	bm._enemy_status[0]["stun"] = 1  # 기절한 차례에도 돈다
	for step in range(1, 6):
		bm._run_one_enemy_turn(0, true)
		var now: String = order[step % 4]
		var next: String = order[(step + 1) % 4]
		var chip: Dictionary = cycle.readouts(bm, 0)[0]
		_same(
				[chip["text"], chip["tip_args"][0], chip["tip_args"][2], chip["tip_args"][3]],
				["%s → %s" % [_family(now), _family(next)], _family(now), 20, _family(next)],
				"약점 칩 %d" % step
		)
		_filled(chip["tip_key"], chip["tip_args"])
		bm._enemy_status[0]["current_mode_index"] = 1
		bm._enemy_block[0] = 0
		for family: String in order:
			_same(
					_hurt(bm, 20, sample[family]),
					20 if family == now else 4,
					"%s 단계에서 %s" % [now, sample[family]]
			)
		_same(bm._enemy_status[0].get("current_weakness", ""), "", "옛 약점 규칙은 돌지 않는다")
	_free(bm)
	# 매개변수: 태세와 곱하기, 허용 비율.
	var enemy := _enemy([_intent(A.ATTACK, 10)])
	enemy.turn_modes = ["heaven", "earth"]
	enemy.mechanics = [{
		"id": "weakness_cycle",
		"order": ["hex", "shot"],
		"pct_off": 20,
		"stack_stance": true,
	}]
	bm = _battle([enemy])
	_same([_hurt(bm, 20, "poison"), _hurt(bm, 20, "slash")], [10, 2], "stack_stance 는 태세와 곱한다")
	_free(bm)
	enemy.mechanics[0].merge({"stack_stance": false, "pct_off": 50}, true)
	bm = _battle([enemy])
	_same([_hurt(bm, 20, "poison"), _hurt(bm, 20, "slash")], [10, 10], "pct_off 50")
	_free(bm)

# ─── C13 히드라 ───

func _hydra(party: Array = PARTY) -> Object:
	return _battle([_boss(WEAK_BOSSES[0])], party, 100000)


func _regrow(bm: Object) -> Array:
	return Mechanics.script_for("hydra_regrow").readouts(bm, 0)


func _start(bm: Object) -> void:
	Mechanics.fire_owner(bm, &"enemy_turn_start", 0, {})


func _test_hydra_heal() -> void:
	var bm: Variant = _hydra()
	bm._enemy_hp[0] = 400
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemy_hp[0], 400, "첫 차례에는 재생하지 않는다")
	bm._deal_damage_to_enemy(0, 30, "slash")
	var chip: Dictionary = _regrow(bm)[0]
	_same([chip["text"], chip["tip_args"]], ["30/45", [45, 18, 6]], "히드라 칩")
	_filled(chip["tip_key"], chip["tip_args"])
	bm._deal_damage_to_enemy(0, 14, "slash")
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemy_hp[0], 400 - 44 + 18, "44 로는 모자라 18 회복")
	bm._deal_damage_to_enemy(0, 45, "slash")
	_same(_regrow(bm)[0]["color"], Color(0.6, 0.6, 0.6), "채우면 회색")
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemy_hp[0], 374 - 45, "45 면 회복하지 않는다")
	# 자기 차례에 도는 독 피해도 다음 판정에 든다.
	bm._enemy_status[0]["poison_dmg"] = 50
	bm._enemy_status[0]["poison_dur"] = 1
	bm._deal_damage_to_enemy(0, 45, "slash")
	bm._run_one_enemy_turn(0, true)
	_same(_regrow(bm)[0]["text"], "50/45", "독 피해가 칩에 든다")
	var before: int = bm._enemy_hp[0]
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemy_hp[0], before, "독만으로 채워도 회복하지 않는다")
	# 기절한 차례에도 판정한다. 최대 체력을 넘지 않는다.
	bm._enemy_hp[0] = 445
	bm._enemy_status[0]["stun"] = 1
	bm._run_one_enemy_turn(0, true)
	_same([bm._enemy_hp[0], _regrow(bm)[0]["tip_args"][2]], [450, 4], "넘치지 않고, 두 번 썼다")
	bm._run_one_enemy_turn(0, true)
	_same(_regrow(bm)[0]["tip_args"][2], 4, "가득 차 있으면 횟수를 쓰지 않는다")
	bm._enemy_hp[0] = 320
	for n in range(4):
		_start(bm)
	_same([bm._enemy_hp[0], _regrow(bm)], [320 + 72, []], "여섯 번을 다 쓰면 칩이 없다")
	_start(bm)
	_same(bm._enemy_hp[0], 392, "일곱 번째는 없다")
	_free(bm)


func _test_hydra_heads() -> void:
	var bm: Variant = _hydra()
	bm._run_one_enemy_turn(0, true)
	bm._deal_damage_to_enemy(0, 150, "slash")
	_same([bm._enemies.size(), bm._enemy_phase[0]], [1, 0], "66% 위에서는 돋지 않는다")
	bm._deal_damage_to_enemy(0, 10, "slash")
	_same([bm._enemies.size(), bm._enemy_phase[0]], [1, 1], "페이즈가 바뀐 순간이 아니라")
	bm._run_one_enemy_turn(0, true)
	_same(
			[bm._enemies.size(), bm._enemies[1].enemy_name, bm._enemies[1].max_hp],
			[2, "enemy.greek.hydra_head", 40],
			"다음 차례 시작에 하나"
	)
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemies.size(), 2, "같은 페이즈에서는 더 돋지 않는다")
	bm._deal_damage_to_enemy(0, 200, "slash")
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemies.size(), 3, "33% 아래에서 하나 더")
	bm._deal_damage_to_enemy(0, 9999, "slash")
	_check(bm.is_battle_active, "머리가 남아 있으면 전투가 이어진다")
	for i: int in [1, 2]:
		bm._deal_damage_to_enemy(i, 9999, "slash")
	_check(not bm.is_battle_active, "머리까지 쓰러뜨리면 끝난다")
	_free(bm)
	bm = _hydra()
	bm._deal_damage_to_enemy(0, 310, "slash")
	bm._deal_damage_to_enemy(0, 5, "slash")
	bm._run_one_enemy_turn(0, true)
	_same([bm._enemy_phase[0], bm._enemies.size()], [2, 3], "한 라운드에 두 페이즈를 넘으면 둘")
	_free(bm)
	# 자리가 없으면 부르지 않는다. 인원 보정은 머리에도 붙는다.
	for extra: int in [4, 5]:
		var pack: Array = [_boss(WEAK_BOSSES[0])]
		for _i in range(extra):
			pack.append(_enemy([_intent(A.ATTACK, 10)]))
		bm = _battle(pack, PARTY, 100000)
		bm._deal_damage_to_enemy(0, 310, "slash")
		bm._deal_damage_to_enemy(0, 5, "slash")
		bm._run_one_enemy_turn(0, true)
		_same(bm._enemies.size(), 6, "적은 여섯까지 (처음 %d)" % (extra + 1))
		_free(bm)
	bm = _hydra()
	bm._enemies[0].set_meta("party_scale", 0.5)
	bm._deal_damage_to_enemy(0, 160, "slash")
	bm._run_one_enemy_turn(0, true)
	_same(bm._enemies[1].max_hp, 20, "머리도 인원 보정을 따른다")
	_free(bm)


# ─── 도감 문구 ───

func _test_describe() -> void:
	var seen: Dictionary = {}
	for row: Array in WEAK_BOSSES + STANCE_BOSSES:
		for boss: Resource in [_boss(row), SmallNumbers.convert(_boss(row))]:
			for text: Dictionary in Mechanics.describe(boss):
				if text["id"] not in [
					"hero_weakness",
					"stance_readout",
					"time_limit_readout",
					"weakness_cycle",
					"hydra_regrow",
				]:
					continue
				seen[text["id"]] = true
				_filled(text["name_key"], [])
				var line := _filled(text["desc_key"], text["desc_args"])
				_check(
						not line.contains("mech.") and not line.contains("battle."),
						"%s %s 설명에 키가 남지 않는다" % [row[1], text["id"]]
				)
				if text["id"] == "hydra_regrow":
					_same(text["desc_args"], [45, 18, 6, 66, 33], "히드라 설명 값")
				if text["id"] == "hero_weakness" and row.size() > 2:
					_same(text["desc_args"], [_name(row[2]), 3, 50], row[1] + " 약점 설명 값")
	_same(seen.size(), 5, "다섯 장치 모두 설명이 있다")

# ─── 전투가 끝난 뒤, 혼자일 때 ───

func _test_reset_and_solo() -> void:
	for row: Array in WEAK_BOSSES + STANCE_BOSSES:
		var bm: Variant = _battle([_boss(row)], ["musashi"], 1000000)
		bm.start_player_turn()
		for turn in range(24):
			if turn in [6, 14]:  # 페이즈를 차례로 넘긴다
				bm._enemy_hp[0] = int(bm.get_enemy(0).max_hp * (0.5 if turn == 6 else 0.2))
				bm._check_phase_transition(0)
			_check(bm.is_player_turn and bm.is_battle_active, "%s 혼자 %d번째 차례가 온다" % [row[1], turn])
			bm.end_player_turn()
		_check(bm.turn_count >= 24, row[1] + " 스무 차례 넘게 돈다")
		_same(bm._enemy_phase[0], 2, row[1] + " 마지막 페이즈까지 간다")
		_weak(bm, "musashi")["fire"] = 9
		for i in range(bm._enemies.size()):
			while bm.is_enemy_alive(i):
				bm._deal_damage_to_enemy(i, 999999)
		_check(not bm.is_battle_active, row[1] + " 전투가 끝난다")
		_same(bm.mech_enemy_readouts(0), [], row[1] + " 죽은 보스의 칩이 없다")
		var fresh := _boss(row)
		bm.setup_battle([fresh])
		_same(
				[
					_weak(bm, "musashi"),
					bm.mech_hero_readouts("musashi"),
					bm._enemy_status[0].has("current_affinity"),
					bm._enemies.size(),
				],
				[{}, [], false, 1],
				row[1] + " 새 전투에 남는 것이 없다"
		)
		_free(bm)
