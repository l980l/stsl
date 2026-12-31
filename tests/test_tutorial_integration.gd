# 튜토리얼 세 레슨을 실제 전투 화면에서 해 본다: 모든 단계와 갈림말, 잘못된 조작, 결과 창, 나가기, 패배, 저장 보존.
# 격리된 저장 폴더에서만 돈다 (docs/tutorial-validation.md). 글이 칸에 맞는지는 run_tutorial_layout.gd 가 본다.
extends SceneTree

const SELECT := "tutorial_select_scene.tscn"

var t: RefCounted
var gm: Node
var bm: Node
var dm: Node
var pm: Node
var sm: Node
var saved_run := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	t = load("res://tests/tutorial_play.gd").new(self)
	if not t.isolated():
		printerr(
				"Use an isolated STSL-tutorial-validation-* user directory (docs/tutorial-validation.md)."
		)
		quit(2)
		return
	gm = t.gm
	bm = t.bm
	dm = t.dm
	pm = root.get_node("ProgressManager")
	sm = root.get_node("SaveManager")
	Engine.time_scale = 8.0
	# 하던 판을 저장해 두고, 튜토리얼이 그것을 건드리지 않는지 본다.
	gm.start_run("napoleon", 1)
	gm.gold = 321
	sm.save()
	saved_run = FileAccess.get_file_as_string(sm.SAVE_PATH)
	pm.reset_progress()
	await _course()
	await _other_ways()
	await _exit()
	await _loss()
	_check_all_lines_seen()
	t.check(FileAccess.get_file_as_string(sm.SAVE_PATH) == saved_run, "하던 판의 저장이 그대로다")
	t.check(
			sm.load_save() and gm.gold == 321 and gm.tutorial_lesson_id == "",
			"튜토리얼 뒤에 하던 판을 이어서 할 수 있다"
	)
	pm.load_progress()
	for id in ["first_battle", "together", "myth"]:
		t.check(pm.is_tutorial_completed(id), "완료 기록이 파일에 남는다: " + id)
	await t.finish("Tutorial integration")


# 레슨 1 → 다음 레슨 → 목록 → 목록에서 레슨 3 → 메인 메뉴
func _course() -> void:
	gm.start_tutorial("first_battle")
	await t.wait_for(t.in_lesson.bind("first_battle"), "레슨 1이 시작된다")
	sm.save()
	t.check(FileAccess.get_file_as_string(sm.SAVE_PATH) == saved_run, "레슨 도중의 저장은 무시된다")
	var done: CanvasLayer = await t.play("first_battle", "good", _try_wrong_moves)
	t.check(pm.is_tutorial_completed("first_battle"), "레슨 1을 완료로 적는다")
	t.press(done.next_button)
	await t.wait_for(t.in_lesson.bind("together"), "다음 레슨 단추가 레슨 2를 연다")
	done = await t.play("together", "good", _try_wrong_moves)
	t.press(done.list_button)
	await t.wait_for(t.at.bind(SELECT), "목록 단추가 선택 화면으로 간다")
	t.check(not bm.tutorial_active and gm.tutorial_lesson_id == "", "선택 화면에서는 튜토리얼 상태가 풀려 있다")
	t.check(current_scene._next_lesson() == "myth", "다음에 할 레슨으로 레슨 3을 권한다")
	t.press(current_scene.lesson_buttons["myth"])
	await t.wait_for(t.in_lesson.bind("myth"), "선택 화면에서 레슨 3을 연다")
	done = await t.play("myth", "good", _try_wrong_moves)
	t.press(done.next_button)
	await t.wait_for(t.at.bind("main_menu_scene.tscn"), "하던 판이 있으면 마지막 단추는 메인 메뉴로 간다")


# 권하지 않는 순서로 해도 막히지 않고, 한 일에 맞는 말이 나온다.
func _other_ways() -> void:
	for way: Array in [
		["first_battle", "bad"],
		["first_battle", "idle"],
		["together", "bad"],
		["myth", "bad"],
		["myth", "idle"],
	]:
		gm.start_tutorial(way[0])
		if await t.wait_for(t.in_lesson.bind(way[0]), "%s 를 다시 시작한다" % way[0]):
			await t.play(way[0], way[1], _check_words_are_true)


# 화면의 말이 지금 전투와 맞는지 본다.
func _check_words_are_true(c: Node) -> void:
	var where := "%s %d단계" % [c.lesson_id, c.index + 1]
	var strikes: int = dm.get_hand("napoleon").filter(
			func(card: Resource) -> bool: return card.card_name == "card.napoleon.strike.name"
	).size()
	var reach: int = mini(strikes, dm.current_energy) * 10  # 레슨 1의 스트라이크는 한 장에 10
	match t.key_of(c):
		"tutorial.first_battle.no_attack_waste":
			t.check(bm.get_hero_block("napoleon") > 0, where + ": 방어가 남는다고 할 때 정말 남아 있다")
		"tutorial.first_battle.decide":
			t.check(c.enemy_hp() <= reach, where + ": 먼저 쓰러뜨리라고 할 때 그럴 수 있다")
		"tutorial.first_battle.decide_block":
			t.check(c.enemy_hp() > reach, where + ": 막으라고 할 때는 이번에 쓰러뜨릴 수 없다")
			var names: Array = dm.get_hand("napoleon").map(
					func(card: Resource) -> String: return card.card_name
			)
			t.check("card.napoleon.defend.name" in names, where + ": 막을 카드가 손에 있다")
	t.check(
			(current_scene._enemy_nodes[0]["sig_icon"] != null) == bm.get_enemy(
					0
			).signatures_enabled,
			where + ": 신화 규칙을 쓰는 적에게만 문양이 붙는다"
	)


# 단계마다 허락하지 않은 조작이 먹히지 않는지 본다.
func _try_wrong_moves(c: Node) -> void:
	_check_words_are_true(c)
	var scene := current_scene
	var where := "%s %d단계" % [c.lesson_id, c.index + 1]
	var index: int = c.index
	var turn: int = bm.turn_count
	var hand: Array = dm.get_hand(bm.get_current_hero_id()).duplicate()
	if not c.is_free():
		for card: Resource in hand:
			if c.mode() != "play" or not card.card_name in c.step()["cards"]:
				t.check(not bm.play_card(card, 0), where + ": 다른 카드는 쓸 수 없다")
				scene.drag.on_drag_started(card, Vector2(960, 700))
				t.check(scene.drag.card == null, where + ": 다른 카드는 집을 수 없다")
		if c.mode() != "end_turn":
			scene._on_end_turn_pressed()
			bm.end_player_turn()
			t.check(bm.turn_count == turn and bm.is_player_turn, where + ": 아직 턴을 끝낼 수 없다")
	if c.mode() == "hover":
		await create_timer(0.6).timeout
		t.click(Vector2(960, 780))
		await process_frame
		t.check(c.index == index, where + ": 설명을 보기 전에는 넘어가지 않는다")
	elif c.mode() == "read":
		var space := InputEventKey.new()
		space.keycode = KEY_SPACE
		space.pressed = true
		await create_timer(0.6).timeout
		root.push_input(space, true)
		await process_frame
		t.check(c.index == index + 1, where + ": Space 로도 넘어간다")
	t.check(c.guide.exit_button.disabled == false, where + ": 언제든 나갈 수 있다")


# 레슨 파일의 말은 모두 한 번씩 화면에 나와야 한다. 나오지 않는 말은 죽은 문구다.
func _check_all_lines_seen() -> void:
	var skip := ["name", "desc", "learn1", "learn2", "learn3"]
	var file := FileAccess.open(
			"res://resources/translations/strings_tutorial.csv", FileAccess.READ
	)
	while file != null and not file.eof_reached():
		var key: String = file.get_csv_line()[0]
		var parts := key.split(".")
		if (
				parts.size() == 3
				and parts[1] in ["first_battle", "together", "myth"]
				and not parts[2] in skip
		):
			t.check(t.seen_keys.has(key), "화면에 나온 적이 있는 말: " + key)


func _exit() -> void:
	pm.tutorial_completed.erase("myth")
	gm.start_tutorial("myth")
	if not await t.wait_for(t.in_lesson.bind("myth"), "나가기 검사용 레슨이 시작된다"):
		return
	var c: Node = t.coach()
	var button: Button = c.guide.exit_button
	await t.wait_for(func() -> bool: return not button.disabled, "나가기 단추가 켜진다")
	var before := TranslationServer.get_locale()
	for locale in t.LOCALES:
		root.get_node("LocaleManager").set_locale(locale)
		await process_frame
		await process_frame
		var rect := button.get_global_rect()
		var codex: Rect2 = current_scene.get_node("CodexButton/Btn").get_global_rect()
		t.check(rect == Rect2(1770, 10, 40, 40), "나가기 단추의 자리: " + locale)
		t.check(
				rect.end.x + 10.0 == codex.position.x and rect.position.y == codex.position.y,
				"도감 단추 바로 왼쪽: " + locale
		)
		t.check(
				button.icon != null
						and button.text == ""
						and button.tooltip_text == tr("tutorial.exit")
						and tr("tutorial.exit") != "tutorial.exit",
				"그림 단추와 번역된 설명: " + locale
		)
	root.get_node("LocaleManager").set_locale(before)
	await process_frame
	t.press(button)
	await t.wait_for(t.at.bind(SELECT), "나가기 단추가 선택 화면으로 간다")
	t.check(not pm.is_tutorial_completed("myth"), "나가면 완료로 적지 않는다")
	t.check(gm.tutorial_lesson_id == "" and not bm.tutorial_active, "나가면 튜토리얼 상태가 풀린다")
	pm.complete_tutorial("myth")


func _loss() -> void:
	pm.tutorial_completed.erase("together")
	for choice in 3:  # 0: 다시 하기, 1: 선택 화면으로, 2: ESC
		if choice != 1:
			gm.start_tutorial("together")
		if not await t.wait_for(t.in_lesson.bind("together"), "패배 검사용 레슨이 시작된다"):
			return
		var first: Node = t.coach()
		var first_id := first.get_instance_id()
		for hero in ["cleopatra", "napoleon"]:
			root.get_node("TeamManager").take_damage(hero, 99999)
		bm._check_lose_condition()
		var popup: Array = [null]
		await t.wait_for(func() -> bool:
			for child in t.coach().get_children():
				if child is CanvasLayer and child.get("_msg") != null:
					popup[0] = child
			return popup[0] != null, "쓰러지면 다시 할지 묻는 창이 뜬다")
		if popup[0] == null:
			return
		var buttons: Array = popup[0].find_children("*", "Button", true, false)
		await create_timer(0.4).timeout
		if choice == 2:
			var esc := InputEventKey.new()
			esc.keycode = KEY_ESCAPE
			esc.pressed = true
			root.push_input(esc, true)
		else:
			t.press(buttons[1 - choice])
		if choice == 0:
			await t.wait_for(
					func() -> bool: return t.in_lesson(
							"together"
					) and t.coach().get_instance_id() != first_id,
					"다시 하기가 같은 레슨을 처음부터 연다"
			)
			t.check(t.coach().index == 0, "첫 단계부터 시작한다")
		else:
			await t.wait_for(
					t.at.bind(SELECT),
					"%s 선택 화면으로 돌아간다" % ("ESC 로 닫아도 갇히지 않고" if choice == 2 else "나가기 단추로")
			)
	t.check(is_equal_approx(Engine.time_scale, 8.0), "쓰러지는 연출 뒤 게임 속도가 돌아온다")
	t.check(not pm.is_tutorial_completed("together"), "지면 완료로 적지 않는다")
	pm.complete_tutorial("together")
