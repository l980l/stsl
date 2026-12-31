extends SceneTree
# 난이도: 기본은 원래 수치 그대로, 단계마다 체력·공격만 오르고, 완주해야 열리며, 저장에 남는다.

const Difficulty := preload("res://autoload/run/difficulty.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const EnemySmallNumbers := preload("res://resources/balance/enemy_small_numbers.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const LOCALES := ["ko", "en", "fr", "it", "es", "ja", "el", "zh", "zh_TW", "ru", "pt", "pl", "de"]
const SCENES := {
	"map": "res://scenes/map/map_scene.tscn",
	"chapter_clear": "res://scenes/chapter_clear/chapter_clear_scene.tscn",
	"game_over": "res://scenes/game_over/game_over_scene.tscn",
}

var _passed := 0
var _failed := 0


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	_test_scaling()
	_test_unlock()
	_test_saves()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		await _test_picker(locale)
	TranslationServer.set_locale("ko")
	await _test_labels()
	print("Difficulty: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


# 모든 막의 보스로 본다. 난이도를 안 넘긴 값과 0단계가 같고, 위 단계는 낮아지지 않는다.
func _test_scaling() -> void:
	for myth: String in EnemyFactory.MYTHOLOGIES:
		for act in [1, 2, 3]:
			var plain := _power(myth, act, -1)
			_check(_power(myth, act, 0) == plain, "%s %d막 기본 수치가 그대로다" % [myth, act])
			var before := plain
			for level in [1, 2, 3]:
				var now := _power(myth, act, level)
				_check(now.x >= before.x and now.y >= before.y, "%s %d막 %d단계" % [myth, act, level])
				_check(now != before, "%s %d막 %d단계는 앞 단계와 다르다" % [myth, act, level])
				before = now
			_check(_power(myth, act, 1).y == plain.y, "1단계는 공격을 올리지 않는다")


# 화면에 나오는 작은 수로 바꾼 뒤의 (체력 합, 공격 합)
func _power(myth: String, act: int, level: int) -> Vector2i:
	var enemies := EnemyFactory.make_boss(myth, act, 3)
	if level < 0:
		EnemyFactory.scale_for_act(enemies, act)
	else:
		EnemyFactory.scale_for_act(enemies, act, level)
	var total := Vector2i.ZERO
	for raw: Resource in enemies:
		var enemy := EnemySmallNumbers.convert(raw)
		total.x += enemy.max_hp
		for pattern: Array in [enemy.intent_pattern] + enemy.phase_patterns:
			for intent: Resource in pattern:
				if intent != null and intent.action_type == IntentRes.ActionType.ATTACK:
					total.y += intent.value
	return total


func _test_unlock() -> void:
	var progress := root.get_node("ProgressManager")
	progress.reset_progress()
	_check(progress.highest_difficulty() == 0, "완주 전에는 기본만 있다")
	progress.select_difficulty(2)
	_check(progress.difficulty_selected == 0, "잠긴 단계는 고를 수 없다")
	progress.mark_chapter_cleared(1)
	_check(progress.highest_difficulty() == 1, "완주하면 1단계가 열린다")
	for level in [1, 2, 3]:
		progress.mark_chapter_cleared(1, level)
		_check(progress.highest_difficulty() == mini(level + 1, 3), "%d단계 완주" % level)
	progress.mark_chapter_cleared(2, 0)
	_check(progress.highest_difficulty() == 3, "낮은 단계를 다시 깨도 닫히지 않는다")


func _test_saves() -> void:
	var progress := root.get_node("ProgressManager")
	var gm := root.get_node("GameManager")
	progress.select_difficulty(2)
	gm.start_run("napoleon", 1)
	_check(gm.difficulty == 2, "고른 난이도로 시작한다")
	progress.select_difficulty(0)
	_check(gm.difficulty == 2, "하던 판의 난이도는 바뀌지 않는다")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gm.to_dict()))
	gm.start_run("napoleon", 1)
	_check(gm.difficulty == 0, "기본으로 시작한다")
	gm.from_dict(saved)
	_check(gm.difficulty == 2, "이어 하면 난이도가 돌아온다")
	saved.erase("difficulty")
	gm.from_dict(saved)
	_check(gm.difficulty == 0, "예전 저장은 기본 난이도다")
	progress.select_difficulty(1)
	gm.start_run("napoleon", 1, true)
	_check(gm.difficulty == 0, "연습 판은 늘 기본이다")

	var kept: Dictionary = JSON.parse_string(JSON.stringify(progress.to_dict()))
	progress.reset_progress()
	progress.from_dict(kept)
	_check(progress.difficulty_selected == 1 and progress.highest_difficulty() == 3, "진행 저장")
	kept.erase("difficulty_cleared")
	kept.erase("difficulty_selected")
	progress.from_dict(kept)
	_check(progress.highest_difficulty() == 1, "예전에 완주한 저장은 1단계가 열려 있다")
	_check(progress.difficulty_selected == 0, "예전 저장은 기본을 고른 상태다")


func _test_picker(locale: String) -> void:
	var progress := root.get_node("ProgressManager")
	progress.reset_progress()
	var scene := await _open("res://scenes/chapter_select/chapter_select_scene.tscn")
	_check(_level_buttons(scene).is_empty(), "완주 전에는 단추가 없다")
	_check_inside(scene, locale)
	await _capture("chapter_select_first", locale)
	scene.queue_free()
	progress.mark_chapter_cleared(1, 1)
	scene = await _open("res://scenes/chapter_select/chapter_select_scene.tscn")
	var buttons := _level_buttons(scene)
	_check(buttons.size() == 4, locale + " 기본과 세 단계가 있다")
	_check(not buttons[2].disabled and buttons[3].disabled, "열린 단계만 누를 수 있다")
	buttons[2].pressed.emit()
	await process_frame
	_check(progress.difficulty_selected == 2, "누른 단계를 고른다")
	for button: Button in buttons:
		_check(button.size.x <= 200.0, "%s 단추 글이 칸 안이다: %s" % [locale, button.text])
	_check_inside(scene, locale)
	await _capture("chapter_select", locale)
	scene.queue_free()
	await process_frame


func _test_labels() -> void:
	var gm := root.get_node("GameManager")
	root.get_node("ProgressManager").select_difficulty(2)
	gm.start_run("napoleon", 1)
	gm.claim_awakening_line()  # 첫 진입 이야기 막이 지도를 덮지 않게 한다
	gm.claim_realm_intro()
	for level in [2, 0]:
		gm.difficulty = level
		for scene_name: String in SCENES:
			var scene := await _open(SCENES[scene_name])
			var shown := scene.find_children("*", "Label", true, false).any(
				func(l: Label) -> bool: return Difficulty.title(2) in l.text
			)
			_check(shown == (level == 2), "%s 난이도 표시 (%d단계)" % [scene_name, level])
			if level == 2:
				await _capture(scene_name, "ko")
			scene.queue_free()
			await process_frame


func _open(path: String) -> Node:
	var scene: Node = load(path).instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene


func _picker(scene: Node) -> Control:
	return scene.get_children().filter(func(n: Node) -> bool: return n is VBoxContainer)[0]


func _level_buttons(scene: Node) -> Array:
	return _picker(scene).find_children("*", "Button", true, false)


func _check_inside(scene: Node, locale: String) -> void:
	var picker := _picker(scene)
	var area := picker.get_global_rect()
	_check(root.get_visible_rect().encloses(area), locale + " 난이도 칸이 화면 안이다")
	_check(area.size.x <= 1000.0, locale + " 난이도 글이 폭 안이다")


func _capture(scene_name: String, locale: String) -> void:
	var folder := OS.get_environment("STSL_SHOTS")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in 20:
		await process_frame
	var path := folder.path_join("%s_%s.png" % [scene_name, locale])
	root.get_texture().get_image().save_png(path)


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL " + message)
