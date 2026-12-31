# tests/test_tutorial.gd
# 튜토리얼 레슨 재료의 단위 검사. 실제 화면에서 해 보는 검사는 test_tutorial_integration.gd.
class_name TestTutorial
extends RefCounted

const BM = preload("res://autoload/battle_manager.gd")
const Lessons = preload("res://scenes/tutorial/lessons.gd")
const MODES := ["read", "hover", "play", "end_turn", "turn", "win"]

var passed: int = 0
var failed: int = 0


func run_all() -> Dictionary:
	test_no_random_crit_while_learning()
	test_tutorial_completed_roundtrip()
	test_modern_card_glow_sets_opacity()
	test_lesson_order()
	test_lessons_are_well_formed()
	test_card_names_differ_in_a_lesson()
	test_stack_draw()
	test_keep_words()
	return {"passed": passed, "failed": failed}


func _assert(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func test_no_random_crit_while_learning() -> void:
	print("[TestTutorial] test_no_random_crit_while_learning")
	var bm: Variant = BM.new()
	bm.setup_battle([], true)
	var crit := false
	for i in range(200):
		crit = crit or bm._roll_crit(0, true).is_crit or bm._roll_crit_enemy(true).is_crit
	_assert(not crit, "학습 중 우연한 치명타는 비활성")
	bm.setup_battle([])
	_assert(not bm.tutorial_active, "정규 전투 시작 시 튜토리얼 설정 초기화")
	bm.free()


func test_tutorial_completed_roundtrip() -> void:
	print("[TestTutorial] test_tutorial_completed_roundtrip")
	var PM: GDScript = load("res://autoload/progress_manager.gd")
	var pm: Variant = PM.new()
	pm.reset_progress()
	_assert(not pm.is_tutorial_completed("first_battle"), "초기 미완료")
	_assert(pm.complete_tutorial("first_battle"), "신규 완료 true")
	_assert(not pm.complete_tutorial("first_battle"), "중복 완료 false")
	var pm2: Variant = PM.new()
	pm2.from_dict(pm.to_dict())
	_assert(pm2.is_tutorial_completed("first_battle"), "직렬화 복원")
	pm.free()
	pm2.free()


func test_modern_card_glow_sets_opacity() -> void:
	print("[TestTutorial] test_modern_card_glow_sets_opacity")
	var scn: PackedScene = load("res://scenes/card/card_scene_v2.tscn")
	var card: Variant = scn.instantiate()
	# _create_glow_rect() 를 직접 호출 (테스트에서 트리 추가 불가)
	card._create_glow_rect()
	card.show_glow(1.0)
	var op: Variant = card._glow_mat.get_shader_parameter("opacity")
	_assert(op == 1.0, "show_glow 시 opacity=1.0")
	card.hide_glow()
	_assert(card._glow_mat.get_shader_parameter("opacity") == 0.0, "hide_glow 시 opacity=0.0")
	card.free()


func test_lesson_order() -> void:
	print("[TestTutorial] test_lesson_order")
	_assert(
			Lessons.next_of("first_battle") == "together" and Lessons.next_of("together") == "myth",
			"레슨은 정해진 차례로 이어진다"
	)
	_assert(Lessons.next_of("myth") == "", "마지막 레슨 뒤에는 없다")
	_assert(not Lessons.has("basics"), "없어진 옛 레슨은 시작할 수 없다")


func test_lessons_are_well_formed() -> void:
	print("[TestTutorial] test_lessons_are_well_formed")
	for id in Lessons.ORDER:
		var lesson: GDScript = Lessons.script_of(id)
		var steps: Array = lesson.steps()
		_assert(
				steps.all(
						func(s: Dictionary) -> bool: return s.has("say") and s.get(
								"do", ""
						) in MODES
				),
				id + ": 단계 형식"
		)
		_assert(steps[-1]["do"] == "win", id + ": 마지막 단계는 스스로 이기기")
		_assert(
				steps.all(
						func(s: Dictionary) -> bool: return s["do"] != "hover" or not s.get(
								"look", []
						).is_empty()
				),
				id + ": 마우스를 올릴 곳이 적혀 있다"
		)
		var decks: Dictionary = lesson.decks()
		var hands: Dictionary = lesson.hands()
		_assert(hands.keys() == decks.keys(), id + ": 영웅마다 덱과 손패")
		var names: Array = []
		for hero in decks:
			var deck: Array = decks[hero].map(func(c: Resource) -> String: return c.card_name)
			names.append_array(deck)
			_assert(
					decks[hero].all(func(c: Resource) -> bool: return c.owner_id == hero),
					id + ": 카드 주인이 " + hero
			)
			for hand: Array in hands[hero]:
				_assert(
						hand.all(func(n: String) -> bool: return deck.count(n) >= hand.count(n)),
						id + ": 손패가 덱에 있는 카드로 이루어진다"
				)
		for step: Dictionary in steps:
			if step["do"] == "play":
				_assert(
						step["cards"].all(func(n: String) -> bool: return n in names),
						id + ": 쓰라는 카드가 덱에 있다"
				)


# 말에서 카드를 이름으로 부르므로, 한 레슨에 이름이 같은 다른 카드가 있으면 안 된다.
func test_card_names_differ_in_a_lesson() -> void:
	print("[TestTutorial] test_card_names_differ_in_a_lesson")
	var file := FileAccess.open("res://resources/translations/strings_card.csv", FileAccess.READ)
	var locales: PackedStringArray = file.get_csv_line()
	var names: Dictionary = {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		names[row[0]] = row
	for id: String in Lessons.ORDER:
		var decks: Dictionary = Lessons.script_of(id).decks()
		var same: Array = []
		for hero: String in decks:  # 영웅이 다르면 손패도 따로라 이름이 같아도 헷갈리지 않는다
			var keys: Dictionary = {}
			for card: Resource in decks[hero]:
				keys[card.card_name] = true
			for i in range(1, locales.size()):
				var used: Dictionary = {}
				for key: String in keys:
					used[names[key][i]] = true
				if used.size() < keys.size():
					same.append("%s %s" % [hero, locales[i]])
		_assert(same.is_empty(), "%s: 한 영웅의 카드 이름은 언어마다 서로 다르다 %s" % [id, same])


func test_stack_draw() -> void:
	print("[TestTutorial] test_stack_draw")
	var dm: Variant = load("res://autoload/deck_manager.gd").new()
	var cards: Array = Lessons.cards("napoleon", ["strike", "strike", "defend", "defend"])
	for card in cards:
		dm.add_card_to_deck(card)
	var strike := "card.napoleon.strike.name"
	var defend := "card.napoleon.defend.name"
	dm.setup_for_battle(["napoleon"])
	var pile: Dictionary = dm._heroes["napoleon"]
	pile["hand"] = []
	pile["discard"] = [cards[0], cards[2]]
	pile["draw"] = [cards[1], cards[3]]
	dm.stack_draw("napoleon", [defend, strike, defend])
	var draw: Array = pile["draw"].map(func(c: Resource) -> String: return c.card_name)
	draw.reverse()  # 끝에서부터 뽑는다
	_assert(draw == [defend, strike, defend, strike], "적은 순서대로 뽑히고 나머지는 밑에 남는다")
	_assert(pile["discard"].is_empty() and pile["draw"].size() == 4, "버린 더미까지 모아 한 장도 잃지 않는다")
	dm.free()


func test_keep_words() -> void:
	print("[TestTutorial] test_keep_words")
	var before := TranslationServer.get_locale()
	var font := ThemeDB.fallback_font
	var text := "적의 *체력을 먼저* 0으로 만들면 이깁니다."
	TranslationServer.set_locale("ko")
	var out := LabelUtils.keep_words(text, font, 20, 120.0)
	_assert(out.contains("\n") and out.replace("\n", " ") == text, "한국어는 띄어쓰기에서만 줄을 바꾼다")
	TranslationServer.set_locale("en")
	_assert(LabelUtils.keep_words(text, font, 20, 120.0) == text, "다른 언어는 건드리지 않는다")
	TranslationServer.set_locale(before)
