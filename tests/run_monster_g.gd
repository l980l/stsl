extends SceneTree
# 묶음 G(조우 변형, 엘리트·보스 호위, 도감·보상 화면 연결) 검사. 실행: bash tools/run_live_balance_checks.sh run_monster_g
const GM := preload("res://autoload/game_manager.gd")
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const Mechanics := preload("res://autoload/enemy_mechanic_system.gd")
const Monsters := preload("res://resources/monster_catalog.gd")
const Packs := preload("res://resources/enemies/escort_packs.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const Card := preload("res://resources/card_resource.gd")
const Effect := preload("res://resources/effect_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Norse := preload("res://resources/enemies/norse/norse_normals.gd")
const EncounterPicker := preload("res://autoload/run/encounter_picker.gd")
const HEROES := ["napoleon", "musashi", "joan_of_arc"]
const TURN_LIMIT := 120
# 본체 → [신화, 막, 호위, 셋일 때 호위 수]
const FIGHTS := {
	"skoll": ["norse", 1, "ice_wolf", 2], "scarab_queen": ["egyptian", 1, "scarab", 2],
	"medusa": ["greek", 1, "snake", 2],
	"troll_warrior": ["norse", 2, "runestone_golem", 1],
	"valkyrie": ["norse", 3, "einherjar_ghost", 2],
	"shuten_doji": ["japanese", 2, "shuten_minion", 2],
}

var passed := 0
var failed := 0
var events: Array = []  # 이 전투의 승패·알림 기록


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster G " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	seed(20261226)
	_test_variant_table()
	_test_stage_window()
	_test_solo()
	_test_repeat_and_ratio()
	_test_alternation()
	_test_without_variants()
	_test_escort_counts()
	_test_escort_numbers()
	_test_pack()
	_test_brace()
	_test_sake()
	_test_mend()
	_test_always_ends()
	_test_catalog()
	_test_codex_cell()
	_test_toll()
	print("Monster G: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# ─── 준비물 ───

func _team(count: int) -> Object:
	var tm: Variant = TM.new()
	for id: String in HEROES.slice(0, count):
		var hero := Hero.new()
		hero.hero_id = id
		hero.max_hp = 1000
		tm.add_hero(hero)
	return tm


func _gm(myth: String, act: int, tm: Object) -> Object:
	var gm := GM.new()
	gm.current_act = act
	gm.act_mythologies.assign(["greek", "greek", "greek"])
	gm.act_mythologies[act - 1] = myth
	gm._test_tm_override = tm
	return gm


# 게임이 만드는 그대로의 엘리트·보스 전투(막 배율 전, 옛 단위).
func _fight(main: String, living: int) -> Array:
	var tm: Variant = _team(living)
	var gm: Variant = _gm(FIGHTS[main][0], FIGHTS[main][1], tm)
	var act_mod: GDScript = Monsters._ACTS[FIGHTS[main][0]][FIGHTS[main][1] - 1]
	var enemies: Array = []
	if main == act_mod.boss():
		enemies = gm._make_boss_enemies()
	else:
		var scope: String = "elite:" + FIGHTS[main][0]
		for other: String in act_mod.elites():
			gm.encounters.counts[EncounterPicker.key(scope, [other])] = 0 if other == main else 99
		enemies = gm._make_elite_enemies()
	gm.free()
	tm.free()
	return enemies


func _card(owner_id: String, cost: int, value: int, kind: int) -> Resource:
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


func _battle(enemies: Array, heroes: int = 1) -> Object:
	var bm: Variant = BM.new()
	bm.team_mgr = _team(heroes)
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for hero: Resource in bm.team_mgr.heroes:
		for i in range(8):
			bm.deck_mgr.add_card_to_deck(
					_card(
							hero.hero_id,
							i % 2,
							15,
							Effect.EffectType.DAMAGE if i % 4 else Effect.EffectType.BLOCK
					)
			)
	events = []
	bm.battle_won.connect(func() -> void: events.append("won"))
	bm.battle_lost.connect(func() -> void: events.append("lost"))
	bm.mech_toast.connect(func(_i: int, key: String, args: Array, _icon: String) -> void:
		if key.begins_with("mech.escort"):
			events.append(key.get_slice(".", 1))
			_check(_fits(key, args), "알림 문구와 값: " + key))
	bm.setup_battle(enemies)
	return bm


func _free(bm: Object) -> void:
	bm.deck_mgr.free()
	bm.team_mgr.free()
	bm.free()


func _turn(bm: Object, i: int) -> void:
	bm._current_actor_id = "enemy:%d" % i
	bm._run_one_enemy_turn(i, true)
	bm._current_actor_id = ""


func _kill(bm: Object, i: int) -> void:
	bm._current_actor_id = "hero:napoleon"
	bm._enemy_block[i] = 0
	for _hit in range(2):  # 결계가 첫 타를 막는 적(일본)이 있다
		if bm.is_enemy_alive(i):
			bm._deal_damage_to_enemy(i, 9999, "slash")


func _lost_hp(bm: Object) -> int:
	return 1000 - bm.team_mgr.get_current_hp("napoleon")


# 문구가 있고, 서식 자리의 수와 종류가 값과 맞는가.
func _fits(key: String, args: Array) -> bool:
	var text := str(TranslationServer.translate(key)).replace("%%", "")
	var slots := RegEx.create_from_string("%[ds]").search_all(text).map(
			func(m: RegExMatch) -> String: return m.get_string()
	)
	return text != key and slots == args.map(
			func(a: Variant) -> String: return "%s" if a is String else "%d"
	)


# escort_* 장치의 칩 하나. 없으면 {}.
func _chip(bm: Object, i: int) -> Dictionary:
	for chip: Dictionary in bm.mech_enemy_readouts(i):
		if str(chip.get("tip_key", "")).begins_with("mech.escort"):
			_check(_fits(chip.tip_key, chip.tip_args), "칩 문구와 값: " + chip.tip_key)
			_check(_icon_exists(chip.icon), "칩 아이콘: " + chip.icon)
			return chip
	return {}


func _icon_exists(spec: String) -> bool:
	return ResourceLoader.exists(
			"res://assets/pixel/icons/%s/%s.png" % [spec.get_slice(":", 0), spec.get_slice(":", 1)]
	)


func _next(bm: Object, i: int) -> Resource:
	return bm._get_active_pattern(i)[bm._enemy_intent_index[i]]


# ─── 조우 변형 ───

func _test_variant_table() -> void:
	var counts := {}
	var bad: Array = []
	for myth: String in Monsters.MYTH_ORDER:
		var mod: GDScript = Monsters._NORMALS[myth]
		var base: Array = mod.encounters()
		var species := {}
		var known := {}
		for pack: Array in base:
			known[_sorted(pack)] = true
			for factory: String in pack:
				species[factory] = true
		_same([base.size(), species.size()], [10, 20], myth + " 기본 조합 10개·20종")
		var variants: Array = mod.encounter_variants()
		counts[myth] = variants.size()
		var stages := {}
		for v: Dictionary in variants:
			var exists := func(f: String) -> bool: return species.has(f) and mod.has_method(f)
			if (
					v.stage < 1
					or v.stage > 10
					or stages.has(v.stage)
					or known.has(_sorted(v.pack))
					or v.pack.size() > 4
					or not v.pack.all(exists)
			):
				bad.append([myth, v])
			stages[v.stage] = true
	_same(
			counts,
			{"greek": 3, "egyptian": 3, "norse": 3, "buddhist": 5, "daoist": 3, "japanese": 3},
			"변형 20개"
	)
	_same(bad, [], "변형의 단계·구성")
	_same(Monsters.get_all_monsters().size(), 193, "도감 종 수")


func _sorted(pack: Array) -> Array:
	var copy := pack.duplicate()
	copy.sort()
	return copy


func _stage_of(mod: GDScript, pack: Array) -> int:
	var at: int = mod.encounters().find(pack)
	if at >= 0:
		return at + 1
	for v: Dictionary in mod.encounter_variants():
		if v.pack == pack:
			return v.stage
	return 0


func _is_variant(mod: GDScript, pack: Array) -> bool:
	return pack not in mod.encounters()


func _pick(gm: Object, myth: String, floor_idx: int, with_variants: bool = true) -> Array:
	var mod: GDScript = Monsters._NORMALS[myth]
	return gm._pick_weighted_encounter(
			mod.encounters(),
			floor_idx,
			"normal:" + myth,
			mod.encounter_variants() if with_variants else []
	)


func _test_stage_window() -> void:
	var tm: Variant = _team(3)
	var gm: Variant = _gm("greek", 1, tm)
	var outside := 0
	for myth: String in Monsters.MYTH_ORDER:
		for floor_idx in range(13):
			var weights: Array[float] = EncounterPicker.floor_weights(10, floor_idx)
			for _i in range(200):
				outside += int(
						weights[_stage_of(
								Monsters._NORMALS[myth], _pick(gm, myth, floor_idx)
						) - 1] <= 0.0
				)
	_same(outside, 0, "층의 난이도 창을 벗어난 조우")
	_same(
			gm.encounters.pick_fresh_stage(
					[["a"]], [{"stage": 1, "pack": ["b"]}], [0.0] as Array[float], "normal:x"
			),
			[],
			"열린 단계가 없으면 빈 조합"
	)
	gm.free()
	tm.free()


func _test_solo() -> void:
	var tm: Variant = _team(1)
	var gm: Variant = _gm("greek", 1, tm)
	var hard := 0
	var met := {}
	for i in range(2000):
		var myth: String = Monsters.MYTH_ORDER[i % 6]
		var mod: GDScript = Monsters._NORMALS[myth]
		var pack := _pick(gm, myth, (i / 6) % 13)
		hard += int(_stage_of(mod, pack) > 6)
		if _is_variant(mod, pack):
			met["%s %d" % [myth, _stage_of(mod, pack)]] = true
	_same(hard, 0, "혼자면 7단계 이상을 만나지 않는다")
	_same(_sorted(met.keys()), ["buddhist 6", "daoist 6", "egyptian 6"], "혼자 만나는 변형은 6단계 셋")
	gm.free()
	tm.free()


func _test_repeat_and_ratio() -> void:
	var tm: Variant = _team(3)
	var gm: Variant = _gm("greek", 1, tm)
	var floors := [0, 2, 4, 5, 7, 8, 10, 12]
	var repeats := 0
	for myth: String in Monsters.MYTH_ORDER:
		var share := {}
		for with_variants: bool in [false, true]:
			var counts: Array = []
			counts.resize(10)
			counts.fill(0)
			for run in range(2000):
				gm.encounters.counts.clear()
				gm.encounters.species_counts.clear()
				gm.encounters.last.clear()
				var previous: Array = []
				for floor_idx: int in floors:
					var pack := _pick(gm, myth, floor_idx, with_variants)
					repeats += int(pack == previous)
					previous = pack
					counts[_stage_of(Monsters._NORMALS[myth], pack) - 1] += 1
			share[with_variants] = counts.map(
					func(n: int) -> float: return n / (2000.0 * floors.size())
			)
		var gap: float = range(10).map(
				func(i: int) -> float: return absf(share[true][i] - share[false][i])
		).max()
		_check(gap <= 0.02, "%s 단계 비율 차이 %.3f" % [myth, gap])
	_same(repeats, 0, "같은 조합이 연달아 나오지 않는다")
	gm.free()
	tm.free()


func _test_alternation() -> void:
	var gm: Variant = _gm("greek", 1, null)
	var base := [["a"], ["b"]]
	var only: Array[float] = [0.0, 1.0]
	for _run in range(20):
		gm.encounters.counts.clear()
		gm.encounters.last.clear()
		gm.encounters.species_counts.clear()
		var got: Array = range(4).map(
				func(_i: int) -> String: return gm.encounters.pick_fresh_stage(
						base, [{"stage": 2, "pack": ["c"]}], only, "normal:x"
				)[0]
		)
		_check(
				got.count("b") == 2 and got[0] != got[1] and got[1] != got[2],
				"한 단계 안에서 번갈아 나온다: %s" % [got]
		)
	gm.free()


func _test_without_variants() -> void:
	var gm: Variant = _gm("greek", 1, null)
	var encounters: Array = Monsters._NORMALS["greek"].encounters()
	var results: Array = []
	for direct: bool in [true, false]:
		gm.encounters.counts.clear()
		gm.encounters.species_counts.clear()
		gm.encounters.last.clear()
		seed(77)
		results.append(range(13).map(func(f: int) -> Array:
			if direct:
				return gm.encounters.pick_fresh(
						encounters, EncounterPicker.floor_weights(10, f), "normal:greek"
				)
			return gm._pick_weighted_encounter(encounters, f, "normal:greek")))
	_same(results[1], results[0], "변형을 안 넘기면 전과 같은 결과")
	gm.free()


# ─── 호위 ───

func _test_escort_counts() -> void:
	for main: String in FIGHTS:
		var full: int = FIGHTS[main][3]
		for living in range(4):
			var enemies := _fight(main, living)
			var want: int = [0, 1, 1, full][living]
			_same(
					[enemies.size() - 1, enemies[0].enemy_name.get_slice(".", 2)],
					[want, main],
					"%s 영웅 %d: 호위 수와 0번" % [main, living]
			)
			_check(
					enemies[0].grade
							== (Enemy.Grade.BOSS if main == "shuten_doji" else Enemy.Grade.ELITE),
					main + " 등급"
			)
			for escort: Resource in enemies.slice(1):
				_same(
						[escort.enemy_name, escort.grade],
						["enemy.%s.%s" % [FIGHTS[main][0], FIGHTS[main][2]], Enemy.Grade.NORMAL],
						main + " 호위 종류"
				)
	for act_mod: GDScript in Monsters.MYTH_ORDER.map(
			func(m: String) -> Array: return Monsters._ACTS[m]
	).reduce(func(a: Array, b: Array) -> Array: return a + b, []):
		if act_mod.has_method("escorts"):
			for main: String in act_mod.escorts():
				_check(
						FIGHTS.has(main) and main in act_mod.elites() + [act_mod.boss()],
						"호위 표의 이름: " + main
				)


func _attacks(enemy: Resource) -> Array:
	return enemy.intent_pattern.filter(
			func(i: Resource) -> bool: return i.action_type == Intent.ActionType.ATTACK
	).map(func(i: Resource) -> int: return i.value)


func _test_escort_numbers() -> void:
	var hp: Array = []
	var attack: Array = []
	for living in [1, 2, 3]:
		var wolf: Resource = SmallNumbers.convert(_fight("skoll", living)[1])
		hp.append(wolf.max_hp)
		attack.append(_attacks(_fight("skoll", living)[1])[0])
	_same([hp, attack], [[6, 13, 19], [12, 24, 36]], "얼음 늑대의 체력과 공격")
	for main: String in FIGHTS:
		for living in [1, 2, 3]:
			var enemies := _fight(main, living)
			var act_mod: GDScript = Monsters._ACTS[FIGHTS[main][0]][FIGHTS[main][1] - 1]
			var alone: Resource = act_mod.call(main, null)
			if main != "shuten_doji":
				Packs.Counters.fit_party(alone, living)
			var want: Array = _attacks(alone)
			if main in ["medusa", "skoll"]:
				want = want.map(
						func(v: int) -> int: return roundi(v * (0.9 if main == "medusa" else 0.85))
				)
			_same(
					[enemies[0].max_hp, _attacks(enemies[0])],
					[alone.max_hp, want],
					"%s 영웅 %d: 본체 수치" % [main, living]
			)
	var medusa: Resource = SmallNumbers.convert(_fight("medusa", 3)[0])
	_same([medusa.max_hp, _attacks(medusa)], [340, [41, 57]], "메두사")
	_same(SmallNumbers.convert(_fight("valkyrie", 3)[1]).intent_pattern[0].value, 12, "유령의 회복")


# ─── 스콜 ───

func _plain_wolf() -> Resource:
	var wolf: Resource = Norse.ice_wolf(null)
	wolf.signatures_enabled = false
	return wolf


func _test_pack() -> void:
	var enemies := _fight("skoll", 3)
	for enemy: Resource in enemies:
		enemy.signatures_enabled = false  # 라그나로크의 힘 +1 이 섞이지 않게
	var bm: Variant = _battle(enemies)
	var bite: Resource = bm.get_enemy(0).intent_pattern[1]
	var shown: Array = [bm.get_intent_display_damage(0, bite)]
	_same([_chip(bm, 0).text, _chip(bm, 1).tip_key], ["+0%", "mech.escort_pack.tip_escort"], "처음 칩")
	for wolf in [1, 2]:
		_kill(bm, wolf)
		shown.append(bm.get_intent_display_damage(0, bite))
	_same(
			[shown, _chip(bm, 0).text, events],
			[[42, 52, 63], "+50%", ["escort_pack", "escort_pack"]],
			"늑대가 쓰러질 때마다 의도 숫자가 오른다"
	)
	var extra: int = bm.mech_spawn(_plain_wolf())
	_kill(bm, extra)
	_same([bm.get_intent_display_damage(0, bite), events.size()], [63, 2], "나중에 온 늑대는 세지 않는다")
	bm._enemy_intent_index[0] = 1
	_turn(bm, 0)
	_same(_lost_hp(bm), 63, "실제 피해도 같다")
	_free(bm)
	# 독으로 쓰러져도 센다
	bm = _battle(_fight("skoll", 1))
	bm._enemy_status[1].merge({"poison_dmg": 99, "poison_dur": 3})
	_turn(bm, 1)
	_same([bm.is_enemy_alive(1), _chip(bm, 0).text], [false, "+25%"], "독으로 쓰러진 늑대")
	_free(bm)
	# 본체가 먼저 쓰러지면 평범한 늑대가 된다
	bm = _battle(_fight("skoll", 3))
	_kill(bm, 0)
	_same([_chip(bm, 1), _chip(bm, 2)], [{}, {}], "본체가 없으면 칩도 없다")
	_kill(bm, 1)
	_kill(bm, 2)
	_same(events, ["won"], "본체가 먼저 쓰러져도 한 번 이긴다")
	_free(bm)


# ─── 트롤 전사 ───

func _test_brace() -> void:
	# 패턴: 공격 → 방어 6 → 충전(2차례) → 방어 부수기 → 전체 공격
	var bm: Variant = _battle(_fight("troll_warrior", 3))
	var gains: Array = []
	for _i in range(5):
		var before: int = bm._enemy_block[0]
		_turn(bm, 0)
		gains.append(bm._enemy_block[0] - before)
	_same(gains, [0, 16, 10, 0, 0], "충전이 다음 행동이거나 진행 중일 때만 차례 끝에 방어 10")
	_same(
			[_chip(bm, 0).text, _chip(bm, 0).icon, _chip(bm, 1).tip_key],
			["10", "intent:block", "mech.escort_brace.tip_escort"],
			"칩"
	)
	_free(bm)
	# 충전 중에 골렘 처치
	bm = _battle(_fight("troll_warrior", 3))
	for _i in range(3):
		_turn(bm, 0)
	_same(bm._enemy_status[0].get("charge_remaining", 0), 1, "충전 중")
	_kill(bm, 1)
	_same(
			[
				bm._enemy_status[0].has("charge_remaining"),
				bm._enemy_intent_index[0],
				bm._enemy_status[0].stun,
				events,
				_chip(bm, 0),
			],
			[false, 0, 1, ["escort_brace"], {}],
			"골렘이 쓰러지면 충전이 풀리고 기절한다"
	)
	var block: int = bm._enemy_block[0]
	for _i in range(3):
		_turn(bm, 0)
	_same([bm._enemy_block[0] - block, bm._enemy_status[0].stun], [6, 0], "골렘이 없으면 자기 방어 6 뿐이다")
	var golem: int = bm.mech_spawn(Norse.runestone_golem(null))
	_kill(bm, golem)
	_same([bm._enemy_status[0].stun, events.size()], [0, 1], "두 번째 골렘에는 반응하지 않는다")
	_free(bm)
	# 충전이 아닐 때 / 이미 기절했을 때
	bm = _battle(_fight("troll_warrior", 3))
	_kill(bm, 1)
	_same([bm._enemy_status[0].stun, bm._enemy_intent_index[0]], [1, 0], "충전이 아니면 기절만")
	_free(bm)
	bm = _battle(_fight("troll_warrior", 3))
	bm._enemy_status[0]["stun"] = 1
	_kill(bm, 1)
	_same(bm._enemy_status[0].stun, 1, "이미 기절했으면 더하지 않는다")
	_free(bm)
	bm = _battle(_fight("troll_warrior", 3))
	bm._enemy_intent_index[0] = 2
	bm._enemy_status[0]["stun"] = 1
	_turn(bm, 0)
	_same(bm._enemy_block[0], 0, "기절로 쉰 차례에는 방어를 얻지 않는다")
	bm._enemy_status[0]["stun"] = 1
	_kill(bm, 1)
	_same([bm._enemy_status[0].stun, bm._enemy_intent_index[0]], [1, 0], "기절해 있어도 충전은 풀린다")
	_free(bm)
	bm = _battle(_fight("troll_warrior", 1))
	_same(_chip(bm, 0).text, "3", "혼자면 방어도 1/3")
	_free(bm)

# ─── 슈텐도지 ───

func _test_sake() -> void:
	var bm: Variant = _battle(_fight("shuten_doji", 3))
	_same([bm._enemy_intent_index, _chip(bm, 0).text], [[0, 0, 1], "2"], "졸개 둘은 엇박으로 시작한다")
	bm._enemy_hp[0] = 100
	_turn(bm, 2)
	_same(bm.get_enemy_hp(0), 100, "공격 차례에는 따르지 않는다")
	var info: Dictionary = bm.mech_intent_info(2, _next(bm, 2))
	_same(
			[info.icon, info.number, info.label_key, info.tip_args.slice(1)],
			["intent:heal", -1, "mech.escort_sake.intent", [1, 3]],
			"술 따르기 의도"
	)
	_check(_fits(info.label_key, []) and _fits(info.tip_key, info.tip_args), "의도 문구")
	_same(
			[bm.mech_intent_info(1, _next(bm, 1)), bm.mech_intent_info(0, _next(bm, 0))],
			[{}, {}],
			"공격하는 졸개와 본체의 의도는 그대로다"
	)
	_turn(bm, 2)
	_same(
			[
				bm._enemy_status[0].get("strength", 0),
				bm.get_enemy_hp(0),
				bm._enemy_status[2].get("strength", 0),
				bm._enemy_intent_index[2],
				events,
			],
			[1, 114, 0, 3, ["escort_sake"]],
			"본체가 힘 1과 체력 3%를 받는다"
	)
	bm._enemy_hp[0] = 478
	bm._enemy_intent_index[2] = 2
	_turn(bm, 2)
	_same(bm.get_enemy_hp(0), 480, "최대 체력에서 멈춘다")
	bm._enemy_intent_index[2] = 2
	bm._enemy_status[2]["enthrall"] = 1
	_turn(bm, 2)
	_same(bm._enemy_status[0].strength, 2, "매혹된 졸개는 따르지 못한다")
	_kill(bm, 1)
	_same(_chip(bm, 0).text, "1", "졸개가 쓰러지면 수가 준다")
	_kill(bm, 0)
	bm._enemy_intent_index[2] = 2
	_same(bm.mech_intent_info(2, _next(bm, 2)), {}, "본체가 쓰러지면 원래 의도")
	_turn(bm, 2)
	_same(bm._enemy_status[2].get("strength", 0), 1, "본체가 쓰러지면 자기 힘을 올린다")
	_free(bm)

# ─── 발키리 ───

func _test_mend() -> void:
	var bm: Variant = _battle(_fight("valkyrie", 3))
	bm._enemy_hp[0] = 100
	bm._enemy_hp[2] = 10
	_turn(bm, 1)
	_same([bm.get_enemy_hp(0), bm.get_enemy_hp(2)], [112, 10], "유령은 언제나 발키리를 회복한다")
	_kill(bm, 0)
	bm._enemy_intent_index[1] = 0
	_turn(bm, 1)
	_same(bm.get_enemy_hp(2), 22, "발키리가 없으면 다른 동료를 회복한다")
	_free(bm)

# ─── 전투는 반드시 끝난다 ───

func _play_out(bm: Object) -> int:
	bm.start_player_turn()
	var turns := 0
	while bm.is_battle_active and bm.is_player_turn and turns < TURN_LIMIT:
		turns += 1
		var id: String = bm.get_current_hero_id()
		for card: Resource in bm.deck_mgr.get_hand(id).duplicate():
			var alive: Array = range(bm.get_enemy_count()).filter(bm.is_enemy_alive)
			if not alive.is_empty() and bm.is_battle_active:
				bm.play_card(card, alive.pick_random(), id)
		if bm.is_battle_active:
			bm.end_player_turn()
	return turns


func _test_always_ends() -> void:
	for main: String in FIGHTS:
		for living in [1, 3]:
			var bm: Variant = _battle(_fight(main, living), living)
			for i in range(bm.get_enemy_count() - 1, -1, -1):
				_kill(bm, i)
			_same(
					[bm.is_battle_active, events.count("won")],
					[false, 1],
					"%s 영웅 %d: 모두 쓰러뜨리면 한 번 이긴다" % [main, living]
			)
			bm.setup_battle([Norse.ice_wolf(null)])
			_check(
					bm._mech[0]["s"].keys().all(
							func(id: String) -> bool: return not id.begins_with("escort")
					),
					main + " 다음 전투에 상태가 남지 않는다"
			)
			_free(bm)
			bm = _battle(_fight(main, living), living)
			var turns := _play_out(bm)
			_check(
					not bm.is_battle_active and turns < TURN_LIMIT,
					"%s 영웅 %d: 아무 카드나 내도 전투가 끝난다 (%d 차례)" % [main, living, turns]
			)
			_check(bm.get_enemy_count() <= 3, main + " 적 수")
			_free(bm)


# ─── 도감·보상 화면 ───

func _test_catalog() -> void:
	var by_name := {}
	for mon: Resource in Monsters.get_all_monsters():
		by_name["%s|%d" % [mon.enemy_name, mon.grade]] = mon
		for text: Dictionary in Monsters.mechanic_texts(mon):
			_check(
					not text.name.begins_with("mech.")
							and not text.desc.begins_with("mech.")
							and not text.desc.contains("%d")
							and not text.desc.contains("%s"),
					"%s 의 %s 설명" % [mon.enemy_name, text.id]
			)
	var ids := func(key: String) -> Array: return Monsters.mechanic_texts(by_name[key]).map(
			func(t: Dictionary) -> String: return t.id
	)
	_check(
			"escort_pack" in ids.call("enemy.norse.skoll|1")
					and "shared_mark" in ids.call("enemy.norse.skoll|1"),
			"스콜: 무리 사냥과 표식"
	)
	_check("escort_brace" in ids.call("enemy.norse.troll_warrior|1"), "트롤 전사: 버팀돌")
	_check("escort_sake" in ids.call("enemy.japanese.shuten_doji|2"), "슈텐도지: 술 시중")
	_same(ids.call("enemy.norse.ice_wolf|0"), [], "얼음 늑대에는 장치가 없다")
	for entry: Array in [["skoll", 25], ["troll_warrior", 10], ["shuten_doji", 1]]:
		var grade: int = 2 if entry[0] == "shuten_doji" else 1
		var mon: Resource = by_name["enemy.%s.%s|%d" % [FIGHTS[entry[0]][0], entry[0], grade]]
		var found: Array = Mechanics.describe(mon).filter(
				func(t: Dictionary) -> bool: return t.id.begins_with("escort")
		)
		_check(
				found.size() == 1
						and _fits(found[0].desc_key, found[0].desc_args)
						and entry[1] in found[0].desc_args,
				entry[0] + " 도감 설명 값"
		)


func _labels(node: Node) -> Array:
	return node.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
	)


func _test_codex_cell() -> void:
	var pm: Node = root.get_node("ProgressManager")
	var skoll: Resource = null
	var wolf: Resource = null
	for mon: Resource in Monsters.get_all_monsters():
		match mon.enemy_name:
			"enemy.norse.skoll":
				skoll = mon
			"enemy.norse.ice_wolf":
				wolf = mon
	var tab: RefCounted = load("res://scenes/ui/codex/codex_monster_tab.gd").new()
	pm.discovered_monsters = [wolf.enemy_name]
	var hidden: Control = tab.make_cell(skoll)
	var plain: Control = tab.make_cell(wolf)
	pm.discovered_monsters = [skoll.enemy_name]
	var known: Control = tab.make_cell(skoll)
	var names: Array = Monsters.mechanic_texts(skoll).map(
			func(t: Dictionary) -> String: return t.name
	)
	_check(
			" · ".join(names) in _labels(known) and names.size() == 2,
			"발견한 스콜의 장치 이름 줄: %s" % [names]
	)
	_check(not " · ".join(names) in _labels(hidden), "발견하지 못하면 장치를 알려 주지 않는다")
	var tips := func(cell: Control) -> Array: return cell.find_children(
			"*", "Control", true, false
	).filter(func(c: Node) -> bool: return c.has_meta("_sacred_tip"))
	_same(
			[tips.call(known).size(), tips.call(hidden).size(), tips.call(plain).size()],
			[1, 0, 0],
			"툴팁은 장치가 있는 발견한 칸에만"
	)
	var tip: Control = tips.call(known)[0]
	_check(
			str(tip.get_meta("_sacred_tip")).split("\n").size() == 2
					and tip.mouse_filter == Control.MOUSE_FILTER_STOP,
			"툴팁 두 줄, 마우스를 받는다"
	)
	_same(
			known.get_combined_minimum_size().y,
			plain.get_combined_minimum_size().y,
			"장치가 있든 없든 칸 높이가 같다"
	)
	for cell: Control in [hidden, plain, known]:
		cell.free()


func _test_toll() -> void:
	var gm: Node = root.get_node("GameManager")
	var old_toll: int = gm.last_battle_toll
	for loss: int in [16, 0]:
		var bm: Variant = _battle([Monsters._ACTS["greek"][1].charon(null), Norse.ice_wolf(null)])
		bm.mech_state(0, "ferry_toll")["loss"] = loss
		_same(gm._toll_lost(bm), loss, "뱃삯 %d 을 읽는다" % loss)
		_free(bm)
		gm.last_battle_toll = loss
		var scene: Variant = load("res://scenes/card_pick/card_pick_scene.gd").new()
		scene._build_tally(960.0)
		var line: Node = scene.get_node_or_null("TollLine")
		_check((line != null) == (loss > 0), "뱃삯 %d 일 때의 보상 화면 줄" % loss)
		if line != null:
			_check(
					line.text.contains("16")
							and line.position.y >= 288.0
							and line.position.y + line.size.y <= 314.0,
					"문구와 자리: %s %s" % [line.text, line.position]
			)
		scene.free()
	gm.last_battle_toll = old_toll
