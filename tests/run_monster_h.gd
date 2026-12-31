extends SceneTree
# 묶음 H(난이도 조정, 소환 상한, 장치 칩 너비) 검사. 지금 수치 기준. 실행: bash tools/run_live_balance_checks.sh run_monster_h
const BM := preload("res://autoload/battle_manager.gd")
const TM := preload("res://autoload/team_manager.gd")
const DM := preload("res://autoload/deck_manager.gd")
const GM := preload("res://autoload/game_manager.gd")
const Counters := preload("res://resources/enemies/elite_counters.gd")
const SmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const Enemy := preload("res://resources/enemy_resource.gd")
const Hero := preload("res://resources/hero_resource.gd")
const Intent := preload("res://resources/intent_resource.gd")
const GreekAct1 := preload("res://resources/enemies/greek/greek_act1.gd")
const GreekAct2 := preload("res://resources/enemies/greek/greek_act2.gd")
const GreekAct3 := preload("res://resources/enemies/greek/greek_act3.gd")
const EgyptianAct3 := preload("res://resources/enemies/egyptian/egyptian_act3.gd")
const NorseAct3 := preload("res://resources/enemies/norse/norse_act3.gd")
const DaoistAct3 := preload("res://resources/enemies/daoist/daoist_act3.gd")
const Daoist := preload("res://resources/enemies/daoist/daoist_normals.gd")
const Norse := preload("res://resources/enemies/norse/norse_normals.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const PixelUi := preload("res://assets/pixel/ui/pixel_ui.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const A := Intent.ActionType
const T := Intent.TargetType
const TRIO := ["musashi", "napoleon", "cleopatra"]

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL: monster_h " + label)


func _same(got: Variant, want: Variant, label: String) -> void:
	_check(got == want, "%s — 나온 값 %s, 기대 %s" % [label, got, want])


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_test_boss_attacks()
	_test_summon_cap()
	_test_plain_summons()
	_test_one_hit()
	_test_late_one_hits()
	_test_jormungandr_poison()
	_test_kronos_haste()
	_test_heal_ally()
	await _test_chip_width()
	_test_number_particles()
	await _test_zoomed_status_row()
	await _test_toasts()
	await _test_summon_art()
	await _test_enemy_list()
	await create_timer(0.3).timeout
	print("Monster H: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# 숫자 뒤 조사: 번역문은 "%d을"처럼 하나로 적혀 있고, 한국어 화면에서는 채운 숫자에 맞게 고친다(카드 설명과 같은 규칙).
# _test_chip_width 가 열어 둔 전투 화면을 그대로 쓴다.
func _test_number_particles() -> void:
	var locales := root.get_node("LocaleManager")
	var gm := root.get_node("GameManager")
	var before: String = locales.current_locale
	var scene: Node = current_scene
	locales.set_locale("ko")
	_check(
			scene.BattleText.trf("mech.ferry_toll.lost_tip", [15]).contains("금화 15를"),
			"전투 화면 15를 — %s" % scene.BattleText.trf("mech.ferry_toll.lost_tip", [15])
	)
	_check(scene.BattleText.trf("mech.ferry_toll.lost_tip", [13]).contains("금화 13을"), "전투 화면 13을")
	_check(
			scene.BattleText.trf("mech.petrify_gaze.tip", [2]).contains("2가 되면"),
			"전투 화면 2가 — %s" % scene.BattleText.trf("mech.petrify_gaze.tip", [2])
	)
	_check(scene.BattleText.trf("mech.petrify_gaze.tip", [3]).contains("3이 되면"), "전투 화면 3이")
	_check(
			scene.BattleText.trf("mech.chained.tip", [9, 3, 2]).contains("피해 9를")
					and scene.BattleText.trf("mech.chained.tip", [8, 3, 2]).contains("피해 8을"),
			"전투 화면 9를·8을"
	)
	# 도감: 호위·장치 설명 전부에서 숫자 뒤 조사가 숫자와 맞는다.
	var wrong: Array = []
	var re := RegEx.new()
	re.compile("(\\d)(을|를|이|가|은|는|과|와)(?=[\\s.,)\\]]|$)")
	var seen := 0
	for monster: Resource in MonsterCatalog.get_all_monsters():
		for entry: Dictionary in MonsterCatalog.mechanic_texts(monster):
			for m: RegExMatch in re.search_all(entry["desc"]):
				seen += 1
				var vowel: bool = m.get_string(1) in ["2", "4", "5", "9"]
				if vowel != (m.get_string(2) in ["를", "가", "는", "와"]):
					wrong.append("%s: %s" % [entry["id"], entry["desc"]])
	_check(seen > 0 and wrong.is_empty(), "도감 장치 설명의 숫자 뒤 조사 %d곳 — 어긋난 것 %s" % [seen, wrong])
	# 보상 화면의 뱃삯 줄
	var kept: int = gm.last_battle_toll
	for pair: Array in [[15, "15를"], [16, "16을"]]:
		gm.last_battle_toll = pair[0]
		var pick: Variant = load("res://scenes/card_pick/card_pick_scene.gd").new()
		pick._build_tally(960.0)
		var line: Node = pick.get_node_or_null("TollLine")
		_check(
				line != null and line.text.contains(pair[1]),
				"보상 화면 %s — %s" % [pair[1], line.text if line != null else "줄 없음"]
		)
		pick.free()
	gm.last_battle_toll = kept
	# 다른 언어는 고치지 않는다.
	locales.set_locale("en")
	_same(
			scene.BattleText.trf("mech.ferry_toll.lost_tip", [15]),
			tr("mech.ferry_toll.lost_tip") % [15],
			"영어는 채우기만 한다"
	)
	locales.set_locale(before)


# 아래 셋도 _test_chip_width 가 열어 둔 전투 화면(무사시 × 옥황상제)을 그대로 쓴다.

# 영웅을 확대해도 화면에 남는 적의 긴 상태 줄은 화면 오른쪽 밖으로 나가지 않고, 짧은 줄은 제자리다.
func _test_zoomed_status_row() -> void:
	var scene: Node = current_scene
	var entry: Dictionary = scene._enemy_nodes[0]
	var row: Control = entry["status_box"]
	var cam: Camera2D = scene.camera
	var kept := [cam.position, cam.zoom, entry.get("transition_t", 0.0)]
	scene.set_process(false)
	entry["transition_t"] = 0.0
	cam.zoom = scene.camera.HERO_ZOOM
	var chips_w: float = row.get_combined_minimum_size().x
	var base_x: float = entry["base_positions"]["status_box"].x
	# 줄의 오른쪽 끝이 화면 끝보다 40 밖에 놓이는 카메라 자리
	cam.position.x = base_x + chips_w - (scene.Layout.WINDOW_W * 0.5 + 40.0) / cam.zoom.x
	scene.sidebar.apply_to(entry, 0)
	var right: float = (
			(row.position.x + chips_w * row.scale.x - cam.position.x) * cam.zoom.x
			+ scene.Layout.WINDOW_W * 0.5
	)
	_check(
			chips_w > 0.0
					and right <= scene.Layout.WINDOW_W
					and right > scene.Layout.WINDOW_W - scene.sidebar.EDGE_PAD - 1.0,
			"확대 화면에 남은 적의 상태 줄 오른쪽 끝 %.0f ≤ %d" % [right, scene.Layout.WINDOW_W]
	)
	cam.position.x += 200.0
	scene.sidebar.apply_to(entry, 0)
	_check(absf(row.position.x - base_x) < 0.5, "넘치지 않는 상태 줄은 제자리")
	cam.position = kept[0]
	cam.zoom = kept[1]
	entry["transition_t"] = kept[2]
	scene.set_process(true)


# 신화 규칙·장치·기절·카드 소멸 알림이 한꺼번에 떠도, 먼저 뜬 것이 사라진 뒤에 떠도 서로 겹치지 않는다.
func _test_toasts() -> void:
	var scene: Node = current_scene
	scene.signatures.shown_this_turn.clear()
	scene.signatures.on_fired(0, "yin_yang")
	scene.toasts.on_mechanic(0, "mech.paired.toast", [], "status:strength")
	scene._on_hero_turn_skipped("musashi")
	scene.toasts.on_cards_exhausted(["A", "B"])
	var toasts := _toasts(scene)
	_same([toasts.size(), _toast_overlaps(toasts)], [4, 0], "알림 넷이 겹치지 않는다")
	if toasts.is_empty():
		return
	_same(toasts[0].position.y, scene.toasts.TOP, "첫 알림은 원래 자리")
	toasts[0].free()
	scene.toasts.on_mechanic(0, "mech.paired.toast", [], "status:strength")
	toasts = _toasts(scene)
	_same([toasts.size(), _toast_overlaps(toasts)], [4, 0], "빈자리에 새 알림이 떠도 겹치지 않는다")
	for toast: Control in toasts:
		toast.free()
	# 이름이 길어 줄이 늘어난 소멸 알림도 다음 알림을 덮지 않는다.
	scene.toasts.on_cards_exhausted(
			["오스테를리츠의 태양이 떠오른다", "오스테를리츠의 태양이 떠오른다", "오스테를리츠의 태양이 떠오른다", "오스테를리츠의 태양이 떠오른다"]
	)
	scene.toasts.on_mechanic(0, "mech.paired.toast", [], "status:strength")
	await process_frame
	toasts = _toasts(scene)
	_check(
			toasts.size() == 2 and _toast_overlaps(toasts) == 0 and toasts[0].size.y > 80.0,
			"긴 소멸 알림(높이 %.0f)과 다음 알림이 겹치지 않는다" % (
					toasts[0].size.y if not toasts.is_empty() else 0.0
			)
	)
	for toast: Control in toasts:
		toast.queue_free()
	await process_frame


# 화면 가운데 알림: Toasts.TOP 아래에 놓인 z 2000 의 것들 (예전 코드에서도 찾을 수 있게 모양으로 고른다)
func _toasts(scene: Node) -> Array:
	return scene.find_children("*", "Control", true, false).filter(func(c: Control) -> bool:
		return (
				c.z_index == 2000
				and c.position.y >= scene.toasts.TOP
				and c.size.x >= 400.0
				and c.size.y < 200.0
				and not c.is_queued_for_deletion()
		))


func _toast_overlaps(toasts: Array) -> int:
	var hits := 0
	for a in range(toasts.size()):
		for b in range(a + 1, toasts.size()):
			if Rect2(toasts[a].position, toasts[a].size).intersects(
					Rect2(toasts[b].position, toasts[b].size)
			):
				hits += 1
	return hits


# 전투 중 불려 나온 부하도 처음부터 있던 적처럼 그림으로 선다(회색 상자가 아니다).
func _test_summon_art() -> void:
	var bm := root.get_node("BattleManager")
	var scene: Node = current_scene
	var body: PackedScene = load("res://characters/enemies/enemy_placeholder.tscn")
	var summoner := _enemy([_intent(A.SUMMON, 1)])
	summoner.character_scene = body
	var at: int = bm.mech_spawn(summoner)
	summoner = bm.get_enemy(at)  # 전투는 수치를 바꾼 사본을 쓴다
	for pair: Array in [
		["buddhist", "pishacha"],
		["norse", "frost_wight"],
		["daoist", "celestial_lion"],
	]:
		summoner.mythology = pair[0]
		summoner.intent_pattern[0].status_type = pair[1]
		var count: int = bm._enemies.size()
		bm._run_one_enemy_turn(at, true)
		await _wait(func() -> bool: return bm._enemies.size() > count)  # 소환은 마법진 이펙트가 끝난 뒤에 일어난다
		await process_frame
		var node: Node = (
				scene._enemy_char_nodes[count]
				if scene._enemy_char_nodes.size() > count
				else null
		)
		_check(
				node != null and node.has_method("set_enemy_id") and node.get("pixel") != null,
				"불려 나온 %s 에 그림이 있다" % pair[1]
		)
	# 히드라가 페이즈를 넘기며 내미는 머리
	var hydra: Resource = GreekAct1.hydra(body)
	var bare: Variant = _battle([hydra])
	bare._enemy_phase[0] = 1
	load("res://resources/enemies/mechanics/hydra_regrow.gd").enemy_turn_start(bare, 0, {})
	_check(
			bare._enemies.size() > 1 and bare.get_enemy(1).character_scene == body,
			"히드라의 새 머리에 그림이 있다"
	)
	_free(bare)


# ─── 준비물 ───

func _battle(enemies: Array, heroes: Array = ["musashi"], hp: int = 1000) -> Object:
	var bm: Variant = BM.new()
	bm.team_mgr = TM.new()
	bm.deck_mgr = DM.new()
	bm._test_disable_crit = true
	for id: String in heroes:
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


func _intent(action: int, value: int, status: String = "", target: int = T.RANDOM) -> Resource:
	var it := Intent.new()
	it.action_type = action
	it.value = value
	it.status_type = status
	it.target = target
	return it


func _enemy(pattern: Array, hp: int = 1000, myth: String = "norse") -> Resource:
	var e := Enemy.new()
	e.enemy_name = "enemy.test"
	e.max_hp = hp
	e.mythology = myth
	e.signatures_enabled = false
	e.intent_pattern = pattern
	return e


func _lost(bm: Object, id: String) -> int:
	return 1000 - bm.team_mgr.get_current_hp(id)


func _find(enemy: Resource, wanted: Callable) -> Resource:
	for pattern: Array in [enemy.intent_pattern] + enemy.phase_patterns:
		for it: Resource in pattern:
			if wanted.call(it):
				return it
	return null


# ─── 보스 공격 도우미 ───

func _test_boss_attacks() -> void:
	var normal := _intent(A.ATTACK, 150)
	var after_shift := _intent(A.ATTACK, 220)
	var later := _intent(A.ATTACK, 180)
	var payoff := _intent(A.ATTACK, 260)
	var payoff_debuff := _intent(A.DEBUFF, 3, "vulnerable")
	var charge := _intent(A.CHARGE_UP, 0)
	charge.charge_turns = 2
	charge.payoff_intents = [payoff, payoff_debuff]
	var shift := _intent(A.SPECIAL, 1, "mech:hero_weakness:shift:curse")
	var e := _enemy([], 4800)
	# normal 과 charge 는 두 페이즈가 같이 쓴다. intent_pattern 은 첫 페이즈와 같은 배열이다.
	e.phase_patterns = [[normal, charge], [shift, after_shift, later, normal, charge]]
	e.intent_pattern = e.phase_patterns[0]
	Counters.boss_attacks(e, 1.25, 2.5, 1.5)
	_same(
			[normal.value, payoff.value, after_shift.value, later.value],
			[190, 650, 330, 230],
			"기본·충전·약점 배율, 10 단위 반올림, 같은 의도는 한 번만"
	)
	_same(
			[payoff_debuff.value, shift.value, charge.value, charge.charge_turns],
			[3, 1, 0, 2],
			"공격이 아닌 값은 그대로"
	)
	_same(e.max_hp, 4800, "체력은 바뀌지 않는다")
	# 배율을 생략하면 기본 배율. 페이즈가 없는 적도 된다.
	var a := _intent(A.ATTACK, 100)
	var b := _intent(A.ATTACK, 100)
	var c := _intent(A.CHARGE_UP, 0)
	c.payoff_intents = [_intent(A.ATTACK, 100)]
	Counters.boss_attacks(_enemy([a, shift, b, c]), 1.4)
	_same([a.value, b.value, c.payoff_intents[0].value], [140, 140, 140], "생략한 배율은 기본 배율")
	var hydra: Resource = GreekAct1.hydra(null)
	_same(
			[
				hydra.max_hp,
				hydra.phase_patterns[0][0].value,
				_find(
						hydra, func(i: Resource) -> bool: return i.action_type == A.CHARGE_UP
				).payoff_intents[0].value,
			],
			[4500, 180, 650],
			"히드라: 충전 강타만 오른다"
	)

# ─── 소환 상한 ───

func _summoner(count: int) -> Resource:
	return _enemy([_intent(A.SUMMON, count, "ice_wolf"), _intent(A.ATTACK, 100)])


func _test_summon_cap() -> void:
	for start: int in [4, 5, 6]:
		var pack: Array = [_summoner(2)]
		while pack.size() < start:
			pack.append(_enemy([_intent(A.BUFF, 1, "strength")]))
		var bm: Variant = _battle(pack)
		var spawned: Array = []
		bm.enemy_spawned.connect(func(i: int) -> void: spawned.append(i))
		bm._run_one_enemy_turn(0, true)
		_same([bm._enemies.size(), spawned.size()], [6, 6 - start], "%d마리에서 둘을 부른다" % start)
		_same(
				[
					bm._enemy_hp.size(),
					bm._enemy_alive.size(),
					bm._mech.size(),
					bm.is_battle_active,
					bm._enemy_intent_index[0],
				],
				[6, 6, 6, true, 1],
				"%d마리: 배열이 맞고 전투와 차례가 이어진다" % start
		)
		var before: int = _lost(bm, "musashi")
		bm._run_one_enemy_turn(0, true)
		_same(_lost(bm, "musashi") - before, 10, "%d마리: 다음 차례의 공격은 그대로 나간다" % start)
		_free(bm)
	# 죽은 적도 자리를 차지한다(mech_spawn 과 같은 기준).
	var full: Array = [_summoner(1)]
	for _i in range(5):
		full.append(_enemy([_intent(A.BUFF, 1, "strength")]))
	var bm: Variant = _battle(full)
	bm._deal_damage_to_enemy(5, 9999)
	bm._run_one_enemy_turn(0, true)
	_same(
			[bm._enemies.size(), bm.mech_spawn(Norse.ice_wolf(null)), bm.is_battle_active],
			[6, -1, true],
			"죽은 적의 자리에는 부르지 않는다"
	)
	_free(bm)


func _test_plain_summons() -> void:
	var emperor: Resource = DaoistAct3.jade_emperor(null)
	emperor.intent_pattern = [_find(
			emperor, func(i: Resource) -> bool: return i.action_type == A.SUMMON
	)]
	emperor.phase_patterns = []
	emperor.phase_thresholds = []
	var bm: Variant = _battle([emperor])
	bm._run_one_enemy_turn(0, true)
	_same(range(1, bm._enemies.size()).map(
			func(i: int) -> Array: return [bm.get_enemy(i).enemy_name, bm.mech_has(i, "sig_daoist")]
	),
		[["enemy.daoist.celestial_lion", false], ["enemy.daoist.celestial_lion", false]],
		"옥황상제가 부른 사자에는 음양이 없다")
	_check(bm.mech_has(0, "sig_daoist"), "옥황상제 자신의 음양은 그대로다")
	_free(bm)
	bm = _battle([Daoist.celestial_lion(null)])
	_check(bm.mech_has(0, "sig_daoist"), "일반 조우의 사자에는 음양이 있다")
	_free(bm)
	# 다른 소환자의 부하는 음양을 그대로 쓴다.
	bm = _battle([_enemy([_intent(A.SUMMON, 1, "celestial_lion")], 1000, "daoist")])
	bm._run_one_enemy_turn(0, true)
	_check(bm._enemies.size() == 2 and bm.mech_has(1, "sig_daoist"), "표시가 없는 소환자의 사자에는 음양이 있다")
	_free(bm)


# ─── 한 방 피해 (막 배율 포함, 영웅 최대 체력 100 기준) ───

# 막 배율까지 곱한 적에서 고른 공격 하나만 하는 적을 만들어 실제로 때린다. 영웅마다 받은 피해를 돌려준다.
func _strike(source: Resource, act: int, hit: Resource, status: Dictionary) -> Array:
	var gm := GM.new()
	EnemyFactory.scale_for_act([source], act)
	gm.free()
	var bm: Variant = _battle([_enemy([hit])], TRIO)
	for id: String in TRIO:
		bm._hero_status[id] = status.duplicate(true)
	bm._run_one_enemy_turn(0, true)
	var out: Array = TRIO.map(func(id: String) -> int: return _lost(bm, id))
	_free(bm)
	return out


func _payoff(e: Resource) -> Resource:
	return _find(
			e, func(i: Resource) -> bool: return i.action_type == A.CHARGE_UP
	).payoff_intents[0]


func _test_one_hit() -> void:
	var valkyrie: Resource = NorseAct3.valkyrie(null)
	var hit := _find(
			valkyrie,
			func(i: Resource) -> bool: return i.action_type == A.ATTACK and i.target == T.LOWEST_HP
	)
	_same(
			SmallNumbers.convert(valkyrie).intent_pattern.filter(
					func(i: Resource) -> bool: return i.action_type == A.ATTACK
			).map(func(i: Resource) -> int: return i.value),
			[56, 60],
			"발키리 공격 값"
	)
	var marked: int = _strike(valkyrie, 3, hit, {"marked_by": [0]}).max()
	_check(marked > 100 and marked <= 130, "발키리: 표식 한 방이 막 배율 포함 130 이하 (%d)" % marked)
	var tiger: Resource = DaoistAct3.white_tiger(null)
	hit = _find(tiger, func(i: Resource) -> bool: return i.action_type == A.ATTACK)
	marked = _strike(tiger, 3, hit, {"marked_by": [0]}).max()
	_check(marked > 80 and marked <= 130, "백호선군: 표식 한 방이 막 배율 포함 130 이하 (%d)" % marked)
	var hades: Resource = GreekAct2.hades(null)
	_same(_payoff(hades).value, 450, "하데스 충전 값")
	var all := _strike(hades, 2, _payoff(hades), {"vulnerable": 3})
	_check(all.min() > 54 and all.max() < 100, "하데스: 충전 전체가 취약이어도 100 미만 %s" % [all])
	var ra: Resource = EgyptianAct3.ra_horakhty(null)
	_same(_payoff(ra).value, 390, "라-호라크티 충전 값")
	all = _strike(ra, 3, _payoff(ra), {"vulnerable": 3})
	_check(all.min() > 55 and all.max() < 100, "라-호라크티: 충전 전체가 취약이어도 100 미만 %s" % [all])


# 2·3막 엘리트의 예고 없는 공격(충전 강타가 아닌 것)은 막 배율을 곱해도 100(영웅 최대 체력) 미만이다.
func _test_late_one_hits() -> void:
	var gm := GM.new()
	var registry: Dictionary = EnemyFactory.MYTHOLOGIES
	var over: Array = []
	var seen := 0
	for myth: String in registry:
		for act: int in [2, 3]:
			var act_file: GDScript = registry[myth]["acts"][act - 1]
			for method: Variant in act_file.elites():
				var enemy: Resource = act_file.call(method[0] if method is Array else method, null)
				EnemyFactory.scale_for_act([enemy], act)
				var converted: Resource = SmallNumbers.convert(enemy)
				for pattern: Array in [converted.intent_pattern] + converted.phase_patterns:
					for it: Resource in pattern:
						if it.action_type == A.ATTACK:
							seen += 1
							if it.value >= 100:
								over.append("%d막 %s %d" % [act, enemy.enemy_name, it.value])
	gm.free()
	_check(
			seen >= 72 and over.is_empty(),
			"2·3막 엘리트: 예고 없는 한 방이 막 배율 포함 100 미만 (공격 %d개, 넘는 것 %s)" % [seen, over]
	)
	# 이시스는 스스로 취약을 건 뒤에 때린다. 실제로 들어오는 피해로 본다.
	var isis: Resource = EgyptianAct3.isis_phantom(null)
	var hit := _find(
			isis,
			func(i: Resource) -> bool: return i.action_type == A.ATTACK and i.target == T.LOWEST_HP
	)
	var single: int = _strike(isis, 3, hit, {"vulnerable": 3}).max()
	_check(single > 90 and single <= 130, "이시스의 환영: 취약 뒤 한 방이 막 배율 포함 130 이하 (%d)" % single)
	isis = EgyptianAct3.isis_phantom(null)
	hit = _find(
			isis, func(i: Resource) -> bool: return i.action_type == A.ATTACK and i.target == T.ALL
	)
	var all := _strike(isis, 3, hit, {"vulnerable": 3})
	_check(all.min() > 70 and all.max() < 100, "이시스의 환영: 전체 공격이 취약이어도 100 미만 %s" % [all])


# 요르문간드르의 독은 3턴 지속인데 세 행동마다 다시 걸려 끊기지 않고 쌓인다. 값을 조금만 올려도 크게 아프다.
func _test_jormungandr_poison() -> void:
	var boss: Resource = SmallNumbers.convert(NorseAct3.jormungandr(null))
	var poison: Array = boss.phase_patterns.map(func(pattern: Array) -> int:
		return pattern.filter(
				func(i: Resource) -> bool:
					return i.action_type == A.DEBUFF and i.status_type == "poison"
		)[0].value)
	_same(poison, [3, 4, 6], "요르문간드르: 페이즈별 독")


# ─── 기존 결함 수리 ───

func _test_kronos_haste() -> void:
	var bm: Variant = _battle([GreekAct3.kronos(null)])
	var hp: int = bm.get_enemy(0).max_hp
	bm._deal_damage_to_enemy(0, ceili(hp * 0.5))
	_same(
			[bm._enemy_phase[0], bm._enemy_status[0].get("double_action", 0)],
			[1, 0],
			"크로노스: 둘째 페이즈에는 두 번 행동이 없다"
	)
	bm._deal_damage_to_enemy(0, ceili(hp * 0.25))
	_same(
			[bm._enemy_phase[0], bm._enemy_status[0].get("double_action", 0)],
			[2, 2],
			"크로노스: 마지막 페이즈에 두 번 행동 2"
	)
	_free(bm)
	var last: Array = SmallNumbers.convert(GreekAct3.kronos(null)).phase_patterns[2]
	_same(
			[_find_in(last, A.CHARGE_UP).payoff_intents[0].value, last[-1].value],
			[22, 22],
			"크로노스: 마지막 페이즈의 전체 공격"
	)


func _find_in(pattern: Array, action: int) -> Resource:
	return pattern.filter(func(i: Resource) -> bool: return i.action_type == action)[0]


func _test_heal_ally() -> void:
	var bm: Variant = _battle(
			[_enemy([_intent(A.HEAL_ALLY, 200, "", T.LOWEST_HP)]), _enemy([_intent(A.ATTACK, 10)])]
	)
	bm._enemy_hp[1] = 50
	var numbers: Array = []
	var redraws: Array = []
	bm.enemy_damaged.connect(
			func(i: int, _amount: int, _type: String = "", _crit: bool = false) -> void:
				numbers.append(
					i
			)
	)
	bm.pending_damage_changed.connect(func(i: int) -> void: redraws.append(i))
	bm._run_one_enemy_turn(0, true)
	_same([bm.get_enemy_hp(1), numbers, 1 in redraws], [70, [], true], "동료 회복: 피해 숫자 없이 체력만 다시 그린다")
	_free(bm)


# ─── 장치 칩의 자리 너비 (실제 전투 화면) ───

func _wait(done: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 20000
	while not done.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return done.call()


func _chip_labels(scene: Node) -> Array:
	var out: Array = []
	for box: Node in scene.board.enemy_status_boxes + scene.board.hero_status_boxes.values():
		for chip: Node in box.get_children():
			if chip.has_meta("mech_readout") and not chip.is_queued_for_deletion():
				out.append_array(chip.find_children("*", "Label", true, false))
	return out


# 그리는 쪽(battle_dots.gd)의 글꼴·크기 고르기를 그대로 불러 잰 너비.
func _drawn_width(lbl: Label) -> float:
	var dots: Node = lbl.get_children().filter(
			func(n: Node) -> bool: return n.has_method("_parts_width")
	)[0]
	var locale := TranslationServer.get_locale()
	var ask: int = dots._sizes(1.0)[0]
	return dots._parts_width(
			[lbl.text], PixelUi.font(ask, locale), PixelUi.snap_size(ask, locale), 1.0
	)


func _test_chip_width() -> void:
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
	var body: PackedScene = load("res://characters/enemies/enemy_placeholder.tscn")
	var emperor: Resource = DaoistAct3.jade_emperor(body)
	emperor.speed = 1
	gm.pending_enemies = [emperor]
	change_scene_to_file("res://scenes/battle/battle_scene.tscn")
	if not await _wait(func() -> bool: return bm.is_player_turn):
		_check(false, "전투 화면이 영웅 차례까지 간다")
		return
	var scene: Node = current_scene
	bm._enemy_status[0]["current_mode"] = "heaven"
	var locales := root.get_node("LocaleManager")
	var before: String = locales.current_locale
	for enabled: bool in [true, false]:
		PixelSprite.enabled = enabled
		for locale: String in ["ko", "en", "ja", "zh_TW", "ru"]:
			locales.set_locale(locale)
			bm.mech_notify("")
			await process_frame
			await process_frame
			var labels := _chip_labels(scene)
			_check(
					labels.any(func(l: Label) -> bool: return " → " in l.text),
					"%s: 약점 순환 칩이 있다" % locale
			)
			for lbl: Label in labels:
				if enabled:
					_check(
							lbl.size.x >= _drawn_width(lbl),
							"%s: '%s' 자리 %.0f ≥ 그린 너비 %.0f" % [
								locale,
								lbl.text,
								lbl.size.x,
								_drawn_width(lbl),
							]
					)
				else:
					_check(
							lbl.size.x >= lbl.get_combined_minimum_size().x
									and lbl.custom_minimum_size.x == 0.0,
							"%s: 도트 글꼴이 꺼지면 원래 너비" % locale
					)
	PixelSprite.enabled = true
	locales.set_locale(before)
	bm.mech_notify("")
	await process_frame
	await process_frame
	# 영웅 확대 화면의 적 목록: 칩이 많아 긴 상태 줄도 화면 오른쪽 밖으로 나가지 않는다.
	var entry: Dictionary = scene._enemy_nodes[0]
	var row: Control = entry["status_box"]
	var kept_t: float = entry.get("transition_t", 0.0)
	entry["transition_t"] = 1.0
	entry["sidebar_slot_idx"] = 0
	scene.sidebar.apply_to(entry, 0)
	var cam: Camera2D = scene.camera
	var left: float = (row.position.x - cam.position.x) * cam.zoom.x + scene.Layout.WINDOW_W * 0.5
	# 칩이 실제로 차지하는 너비 (줄의 size 는 한번 늘면 줄지 않는다)
	var chips_w: float = row.get_combined_minimum_size().x
	var right: float = left + chips_w * row.scale.x * cam.zoom.x
	var unclamped: float = (
			scene.sidebar.RIGHT_X
			+ (entry["base_positions"]["status_box"].x - entry["base_positions"]["panel"].x)
	)
	_check(
			unclamped + chips_w > scene.Layout.WINDOW_W,
			"옥황상제의 칩 %.0f 은 제자리(%.0f)에서 화면을 넘는다" % [chips_w, unclamped]
	)
	_check(
			right <= scene.Layout.WINDOW_W,
			"목록의 상태 줄 오른쪽 끝 %.0f ≤ 화면 너비 %d" % [right, scene.Layout.WINDOW_W]
	)
	_check(
			right >= scene.Layout.WINDOW_W - scene.sidebar.EDGE_PAD - 1.0,
			"넘친 만큼만 당긴다 — 오른쪽 끝 %.0f" % right
	)
	_check(left >= 0.0, "목록의 상태 줄 왼쪽 끝 %.0f ≥ 0" % left)
	# 짧은 줄은 당기지 않는다: 칩을 비우면 원래 자리(목록 칸 + 원래 간격)다.
	for chip: Node in row.get_children():
		chip.visible = false
	scene.sidebar.apply_to(entry, 0)
	_check(
			absf(
					(row.position.x - cam.position.x) * cam.zoom.x
							+ scene.Layout.WINDOW_W * 0.5
							- unclamped
			) < 0.5,
			"짧은 상태 줄은 제자리"
	)
	for chip: Node in row.get_children():
		chip.visible = true
	entry["transition_t"] = kept_t
	scene.sidebar.apply_to(entry, 0)
	# 다른 글자 칩도 같은 함수를 지난다: 태세, 시간 제한, 호위.
	for text: String in ["-50%", "+50%", "+25%", "133/247", "폭주"]:
		var chip: Control = scene.panels.statuses.make_readout(
				{"icon": "status:strength", "text": text}
		)
		scene.add_child(chip)
		await process_frame
		var lbl: Label = chip.find_children("*", "Label", true, false)[0]
		_check(
				lbl.size.x >= _drawn_width(lbl),
				"'%s' 자리 %.0f ≥ 그린 너비 %.0f" % [text, lbl.size.x, _drawn_width(lbl)]
		)
		chip.queue_free()


# ─── 영웅 확대 화면의 적 목록 ───

func _screen_rect(scene: Node, node: Control, size: Vector2) -> Rect2:
	var cam: Camera2D = scene.camera
	return Rect2(
			(node.position - cam.position) * cam.zoom + Vector2(
					scene.Layout.WINDOW_W, scene.Layout.WINDOW_H
			) * 0.5,
			size * node.scale * cam.zoom
	)


func _list_enemies(scene: Node, count: int) -> void:
	scene.sidebar.count = count
	for i in range(count):
		scene._enemy_nodes[i]["transition_t"] = 1.0
		scene._enemy_nodes[i]["sidebar_slot_idx"] = i
		scene.sidebar.apply_to(scene._enemy_nodes[i], i)


# 신화 문양은 행동 칩·HP 바·화면 맨 위 단추와 겹치지 않고, 목록은 유물 줄을 덮지 않는다.
func _test_sig_icon(scene: Node, total: int) -> void:
	var bm := root.get_node("BattleManager")
	var relics: Array = load("res://resources/relic_catalog.gd").get_all_relics()
	var before: Array = root.get_node("GameManager").relics.duplicate()
	root.get_node("GameManager").relics.assign(
			relics.slice(0, 22 - bm.get_active_synergies().size())
	)
	scene.relics.refresh()
	for i in 3:
		await process_frame
	scene.camera.move_tween.kill()
	scene.sidebar.tween.kill()
	var icons: Array = scene.relics.get_children().filter(
			func(n: Node) -> bool: return not n.is_queued_for_deletion()
	)
	_same([icons.size(), icons[0].size.x], [22, 48.0], "유물 22개가 큰 그림으로 놓인다")
	# 케르베로스(3번)는 세 번 때리고, 크로노스(4번)는 충전 중이라 양옆에 경고가 붙는다.
	bm._enemy_phase[4] = 2
	bm._enemy_intent_index[4] = 4
	bm._enemy_status[4]["charge_remaining"] = 1
	scene.panels.update_enemy(4)
	await process_frame
	var counts: Array = [3, 4].map(
			func(i: int) -> int: return scene._enemy_nodes[i]["intent_box"].get_child_count()
	)
	_same(counts, [3, 4], "케르베로스 칩 셋, 충전 중인 크로노스 칩 넷")
	var cam: Camera2D = scene.camera
	var bad: Array = []
	for zoomed: bool in [false, true]:
		cam.zoom = scene.camera.HERO_ZOOM if zoomed else Vector2.ONE
		for count in range(1, total + 1) if zoomed else [total]:
			if zoomed:
				_list_enemies(scene, count)
			else:
				for i in range(total):
					scene._enemy_nodes[i]["transition_t"] = 0.0
					scene.sidebar.apply_to(scene._enemy_nodes[i], i)
			for i in range(count):
				var entry: Dictionary = scene._enemy_nodes[i]
				var box: Control = entry["intent_box"]
				var sig: Control = entry["sig_icon"]
				var art: Control = sig.get_child(0)
				var sig_rect := _screen_rect(scene, sig, sig.size)
				sig_rect = Rect2(
						sig_rect.position + art.position * sig.scale * cam.zoom,
						art.size * sig.scale * cam.zoom
				)
				var chips := Rect2(box.get_child(0).position, Vector2.ZERO)
				for chip: Control in box.get_children():
					chips = chips.merge(Rect2(chip.position, chip.size))
				chips = Rect2(
						_screen_rect(
								scene, box, box.size
						).position + chips.position * box.scale * cam.zoom,
						chips.size * box.scale * cam.zoom
				)
				var where := "%s 적 %d 중 %d번" % ["목록" if zoomed else "전장", count, i]
				if chips.intersects(sig_rect):
					bad.append("%s: 칩 끝 %.0f > 문양 %.0f" % [where, chips.end.x, sig_rect.position.x])
				if sig_rect.intersects(_screen_rect(scene, entry["hp_bar"], entry["hp_bar"].size)):
					bad.append("%s: 문양과 HP 바" % where)
				if zoomed:
					for icon: Control in icons:
						if (
								chips.intersects(icon.get_global_rect())
								or _screen_rect(
										scene, entry["hp_bar"], entry["hp_bar"].size
								).intersects(icon.get_global_rect())
						):
							bad.append("%s: 유물을 덮는다" % where)
	_check(bad.is_empty(), "문양·칩·HP 바·유물 줄이 겹치지 않는다 %s" % [bad.slice(0, 4)])
	# 키가 달라 이름표가 올라가는 양이 달라도, 확대 화면에 남는 적의 이름표는 맨 윗줄에 닿지 않는다.
	var kept := 0
	var high: Array = []
	for hero_id: String in TRIO:
		var hero_pos: Vector2 = scene._hero_char_nodes[hero_id].global_position
		for slot in range(total):
			for lift in range(0, 151, 2):
				var top: Vector2 = scene.board.enemy_slot_pos(slot) - Vector2(0, lift)
				var entry := {"base_positions": {"panel": top, "intent_box": top - Vector2(0, 9)}}
				if scene.sidebar.is_visible_after_zoom(entry, Vector2(top.x - 400.0, hero_pos.y)):
					kept += 1
					if (
							(top.y - 9.0 - hero_pos.y) * scene.camera.HERO_ZOOM.y
									+ scene.Layout.WINDOW_H * 0.5
							< 50.0
					):
						high.append("%s 칸 %d 올림 %d" % [hero_id, slot, lift])
	_check(
			kept > 0 and high.is_empty(),
			"확대 화면에 남는 적의 이름표가 책·설정 단추 아래에 있다 (남는 경우 %d) %s" % [kept, high.slice(0, 3)]
	)
	root.get_node("GameManager").relics.assign(before)
	scene.relics.refresh()
	bm._enemy_phase[4] = 0
	bm._enemy_intent_index[4] = 0
	bm._enemy_status[4].erase("charge_remaining")
	scene.panels.update_enemy(4)


# 적이 1~6이고 어느 영웅의 차례든 목록은 영웅의 이름·HP 를 가리지 않고, 옆 칸끼리도 겹치지 않는다.
func _test_enemy_list() -> void:
	var sm := root.get_node("SaveManager")
	if not ProjectSettings.globalize_path(sm.SAVE_PATH).get_base_dir().get_file().begins_with(
			"STSL-tutorial-validation-"
	):
		return  # _test_chip_width 가 이미 실패로 적었다
	var bm := root.get_node("BattleManager")
	var gm := root.get_node("GameManager")
	var tm := root.get_node("TeamManager")
	var dm := root.get_node("DeckManager")
	bm.is_battle_active = false
	bm.is_player_turn = false
	gm.reset()
	tm.clear()
	dm.clear()
	for hero_id: String in TRIO:
		tm.add_hero(gm._make_hero_by_id(hero_id))
		for card in load("res://resources/cards/cards_%s.gd" % hero_id).starter_deck():
			dm.add_card_to_deck(card)
	var body: PackedScene = load("res://characters/enemies/enemy_placeholder.tscn")
	var pack: Array = [
		GreekAct1.medusa(body),
		DaoistAct3.jade_emperor(body),
		GreekAct2.charon(body),
		GreekAct2.cerberus(body),
		GreekAct3.kronos(body),
		GreekAct1.medusa(body),
	]
	for enemy: Resource in pack:
		enemy.speed = 1
	gm.pending_enemies = pack
	change_scene_to_file("res://scenes/battle/battle_scene.tscn")
	await process_frame
	await process_frame
	if not await _wait(func() -> bool: return bm.is_player_turn):
		_check(false, "적 여섯 전투가 영웅 차례까지 간다")
		return
	var scene: Node = current_scene
	await _test_sig_icon(scene, pack.size())
	for i in range(pack.size()):
		for status: String in ["weak", "vulnerable", "strength"]:
			bm._apply_status_to_enemy(i, status, 12)  # 상태 줄을 길게
	for i in 5:
		await process_frame
	scene.camera.move_tween.kill()
	scene.sidebar.tween.kill()
	var cam: Camera2D = scene.camera
	cam.zoom = scene.camera.HERO_ZOOM
	var on_screen := func(node: Control, size: Vector2) -> Rect2: return _screen_rect(
			scene, node, size
	)
	var hits: Array = []
	var crossed: Array = []
	var left := INF
	var longest := 0.0
	for hero_id: String in TRIO:
		cam.position = scene.camera.hero_focus_pos(scene._hero_char_nodes[hero_id].global_position)
		var hero_rects: Array = []
		for entry: Dictionary in scene._hero_nodes:
			for key: String in ["name_lbl", "hp_bar"]:
				hero_rects.append(on_screen.call(entry[key], entry[key].size))
		for count in range(1, pack.size() + 1):
			_list_enemies(scene, count)
			var rows: Array = []
			for i in range(count):
				var entry: Dictionary = scene._enemy_nodes[i]
				rows.append(
						on_screen.call(
								entry["status_box"], entry["status_box"].get_combined_minimum_size()
						)
				)
				longest = maxf(longest, rows[i].size.x)
				for rect: Rect2 in [
					on_screen.call(entry["intent_box"], entry["intent_box"].size),
					on_screen.call(entry["hp_bar"], entry["hp_bar"].size),
					rows[i],
				]:
					left = minf(left, rect.position.x)
					for hero_rect: Rect2 in hero_rects:
						if rect.intersects(hero_rect):
							hits.append(
									"%s 차례 적 %d 중 %d번: %s 와 %s" % [
										hero_id,
										count,
										i,
										rect,
										hero_rect,
									]
							)
				if i > 0 and rows[i].intersects(rows[i - 1]):
					crossed.append("적 %d 중 %d번" % [count, i])
	_check(hits.is_empty(), "적 목록이 영웅 이름·HP 를 가리지 않는다 %s" % [hits.slice(0, 3)])
	_check(
			longest > scene.sidebar.GAP_MIN and crossed.is_empty(),
			"상태 줄이 길어도(%.0f) 옆 칸과 겹치지 않는다 %s" % [longest, crossed.slice(0, 3)]
	)
	_check(left >= 0.0, "목록 왼쪽 끝 %.0f 이 화면 안" % left)
