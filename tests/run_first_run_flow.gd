extends SceneTree

# 처음 하는 사람이 만나는 흐름 — 첫 창 크기, 새 게임이 저장을 묻고 지우는지, 튜토리얼 권유,
# 쓰러진 채 들어온 영웅, 패배 뒤 결과 화면, 라이선스 전문.
#   bash tools/run_live_balance_checks.sh run_first_run_flow
#   STSL_SHOTS=<폴더> bash tools/run_live_balance_checks.sh --rendered run_first_run_flow   화면도 저장
#   STSL_CAPTURE_LOCALE=<언어>   그 언어로 (기본 ko)

const Settings := preload("res://autoload/game_settings.gd")
const MENU := "res://scenes/main_menu/main_menu_scene.tscn"

var passed := 0
var failed := 0
var gm: Node
var sm: Node
var pm: Node
var tm: Node
# 자동 로드를 이름으로 쓰는 스크립트라 자동 로드가 준비된 뒤에 부른다.
var ConfirmPopup: GDScript
var LicenseOverlay: GDScript


# 1080p 모니터인 척하고, 창을 실제로 바꾸는 대신 고른 크기만 적는다.
class SmallScreen extends "res://autoload/game_settings.gd":
	var applied: Array = []
	func _usable_size() -> Vector2i:
		return Vector2i(1920, 1032)
	func set_window_size(key: String) -> void:
		window_size_key = key
		applied.append(key)


func _init() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").get_base_dir().get_file().begins_with("STSL-"):
		printerr("Use an isolated user directory (tools/run_live_balance_checks.sh).")
		quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	gm = root.get_node("GameManager")
	sm = root.get_node("SaveManager")
	pm = root.get_node("ProgressManager")
	tm = root.get_node("TeamManager")
	ConfirmPopup = load("res://scenes/ui/confirm_popup.gd")
	LicenseOverlay = load("res://scenes/ui/license_overlay.gd")
	var locale := OS.get_environment("STSL_CAPTURE_LOCALE")
	root.get_node("LocaleManager").set_locale(locale if locale != "" else "ko")
	_check_window()
	_check_licenses()
	await _check_first_new_game()
	await _check_saved_new_game()
	await _check_fallen_hero_and_defeat()
	print("First run flow: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)


func _check_window() -> void:
	print("[FirstRun] 첫 창 크기")
	for c in [
		["1080p", Vector2i(1920, 1032), 31, "borderless", "1080p 모니터(작업 표시줄 있음)"],
		["1080p", Vector2i(1920, 1080), 31, "borderless", "1080p 모니터(작업 표시줄 숨김)"],
		["1080p", Vector2i(1366, 720), 31, "borderless", "1366×768 노트북"],
		["1080p", Vector2i(1920, 1152), 31, "1080p", "1920×1200 모니터"],
		["1080p", Vector2i(2560, 1392), 31, "1080p", "1440p 모니터"],
		["2160p", Vector2i(2560, 1392), 31, "borderless", "4K 창을 고른 뒤 작은 모니터로 옮김"],
		["720p", Vector2i(1920, 1032), 31, "720p", "직접 고른 작은 창"],
		["fullscreen", Vector2i(1366, 720), 31, "fullscreen", "직접 고른 전체 화면"],
		["1080p", Vector2i.ZERO, 0, "1080p", "화면 크기를 모를 때"],
	]:
		var got: String = Settings.window_key_for(c[0], c[1], c[2])
		_check(got == c[3], "%s: %s → %s" % [c[4], c[0], got])
	var cfg_path := ProjectSettings.globalize_path(Settings._CONFIG_PATH)
	if FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(cfg_path)
	var small := SmallScreen.new()
	small.load_settings()
	small.window_size_key = "1080p"
	small.save_settings()
	small.load_settings()
	_check(
			small.applied == ["borderless", "borderless"],
			"첫 실행과 저장된 설정 모두 화면에 맞춰 연다 (got %s)" % [small.applied]
	)
	_check(
			small.get_available_window_size_keys().has("720p")
					and not small.get_available_window_size_keys().has("1080p"),
			"설정 목록도 들어가는 크기만 보여 준다"
	)
	small.free()
	DirAccess.remove_absolute(cfg_path)


func _check_licenses() -> void:
	print("[FirstRun] 라이선스")
	var text: String = LicenseOverlay.full_text()
	for part in [
		"Godot Engine contributors",
		"SIL OPEN FONT LICENSE",
		"Lee Minseo",
		"Roman Czyborra",
		"Noto Naskh Arabic",
		"Ian Sly",
		"FreeType",
		"Kenney",
	]:
		_check(text.contains(part), "전문에 %s 이 있다" % part)


func _check_first_new_game() -> void:
	print("[FirstRun] 처음 하는 사람의 새 게임")
	sm.clear_save()
	pm.reset_progress()
	await _open(MENU)
	current_scene._on_new_game()
	await _shot("tutorial_offer")
	var popup := _popup()
	_check(popup != null, "튜토리얼을 권하는 창이 뜬다")
	_press(popup, 1)
	await _arrive("battle_scene.tscn")
	_check(
			_at("battle_scene.tscn") and gm.tutorial_lesson_id == "first_battle",
			"오른쪽 단추는 첫 레슨을 바로 연다"
	)
	gm.reset()
	await _open(MENU)
	current_scene._on_new_game()
	_press(_popup(), 0)
	await _arrive("chapter_select_scene.tscn")
	_check(_at("chapter_select_scene.tscn"), "왼쪽 단추는 바로 시작한다")
	pm.run_count = 1
	await _open(MENU)
	current_scene._on_new_game()
	_check(_popup() == null, "한 번이라도 해 봤으면 권하지 않는다")
	await _arrive("chapter_select_scene.tscn")


func _check_saved_new_game() -> void:
	print("[FirstRun] 하던 판이 있을 때의 새 게임")
	gm.start_run("cleopatra", 1)
	sm.save()
	var saved := FileAccess.get_file_as_string(sm.SAVE_PATH)
	await _open(MENU)
	await _shot("menu_with_save")
	var rows: Array = current_scene.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
	)
	_check(
			rows.find(tr("ui.main_menu.continue")) < rows.find(tr("ui.main_menu.new_game")),
			"이어하기가 새 게임보다 위에 있다"
	)
	current_scene._on_new_game()
	await _shot("confirm_new_game")
	_check(_popup() != null and sm.has_save(), "저장을 지우기 전에 묻는다")
	_press(_popup(), 1)
	await _wait(30)
	_check(
			_popup() == null and _at("main_menu_scene.tscn") and sm.has_save(),
			"취소하면 메뉴에 남고 저장도 그대로다"
	)
	current_scene._on_new_game()
	_escape()
	await _wait(30)
	_check(_popup() == null and _at("main_menu_scene.tscn") and sm.has_save(), "ESC 도 취소다")
	current_scene._on_new_game()
	_press(_popup(), 0)
	await _arrive("chapter_select_scene.tscn")
	_check(FileAccess.get_file_as_string(sm.SAVE_PATH) == saved, "챕터를 고르는 동안에도 저장이 남아 있다")
	gm.current_chapter = 1
	await _open("res://scenes/hero_select/hero_select_scene.tscn")
	current_scene._on_hero_selected("napoleon")
	var replaced := FileAccess.get_file_as_string(sm.SAVE_PATH)
	_check(replaced != saved and replaced.contains("napoleon"), "영웅을 골라 새 판이 시작되면 저장이 새 판으로 바뀐다")
	gm.reset()
	_check(
			sm.load_save()
					and tm.heroes.size() == 1
					and tm.heroes[0].hero_id == "napoleon"
					and not gm.available_node_ids.is_empty(),
			"그 저장으로 바로 이어할 수 있다"
	)
	await _arrive("map_scene.tscn")


func _check_fallen_hero_and_defeat() -> void:
	print("[FirstRun] 쓰러진 영웅과 패배")
	gm.start_run("napoleon", 1)
	var hero: Resource = load("res://resources/heroes/hero_registry.gd").make_hero("cleopatra")
	tm.add_hero(hero)
	tm.take_damage("cleopatra", 9999)
	sm.save()
	gm.battles_completed = 3
	gm.enemies_killed_this_run = 7
	gm.gold = 42
	var node: Resource = gm.run_map[gm.available_node_ids[0]]
	gm.enter_node(node.node_id)
	gm.current_floor = 8
	await _arrive("battle_scene.tscn")
	await _wait(40)
	await _shot("fallen_hero")
	var scene: Node = current_scene
	var fallen: Node2D = scene._hero_char_nodes["cleopatra"]
	var standing: Node2D = scene._hero_char_nodes["napoleon"]
	var last: int = fallen.pixel._meta["anims"]["death"]["holds"].size() - 1
	_check(
			fallen.pixel._anim == "death" and fallen.pixel._frame == last,
			"앞 전투에서 쓰러진 영웅은 쓰러진 자세로 시작한다"
	)
	_check(
			fallen._flash_mat.get_shader_parameter("desat") == 1.0
					and not fallen.has_meta("ground_shadow"),
			"회색이고 그림자가 없다"
	)
	_check(
			standing.pixel._anim != "death" and standing.has_meta("ground_shadow"),
			"살아 있는 영웅은 그대로 서 있다"
	)
	_check(
			scene.find_children("*", "Label", true, false).any(
					func(l: Label) -> bool: return l.text == "— ACT 1 · FLOOR 9 —"
			),
			"층을 1부터 센다"
	)
	tm.revive("cleopatra", 30)
	await _wait(5)
	_check(
			fallen.pixel._anim == "idle" and fallen._flash_mat.get_shader_parameter("desat") == 0.0,
			"부활하면 다시 일어난다"
	)
	var foes: Array = gm.pending_enemies.map(func(e: Resource) -> String: return tr(e.enemy_name))
	root.get_node("BattleManager")._enemy_alive[0] = false  # 하나는 쓰러뜨리고 진다
	for id in ["cleopatra", "napoleon"]:
		tm.take_damage(id, 9999)
	root.get_node("BattleManager").battle_lost.emit()
	await _arrive("game_over_scene.tscn")
	_check(_at("game_over_scene.tscn"), "패배하면 결과 화면으로 간다")
	await _shot("game_over")
	var texts: Array = current_scene.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
	)
	_check(texts.has("ACT 1 · FLOOR 9 / 15"), "도달한 층이 맞다")
	_check(
			texts.any(func(t: String) -> bool: return t.contains(foes[0])),
			"마지막 상대가 나온다 (%s)" % foes[0]
	)
	_check(texts.has("3") and texts.has("8") and texts.has("42"), "이긴 전투·처치한 적·골드가 나온다")
	_check(not sm.has_save(), "진 판의 저장은 지운다")
	current_scene._on_main_menu()
	await _arrive("main_menu_scene.tscn")
	current_scene._on_credits()
	await _wait(20)
	await _shot("credits")
	var credits: Node = current_scene.get_node("CreditsOverlay")
	for button: Button in credits.find_children("*", "Button", true, false):
		if button.text == tr("ui.credits.btn_licenses").to_upper():
			button.pressed.emit()
	await _wait(60)
	var licenses: Array = credits.get_children().filter(
			func(c: Node) -> bool: return c.get_script() == LicenseOverlay
	)
	_check(licenses.size() == 1, "크레딧의 단추가 라이선스 창을 연다")
	await _shot("licenses")
	_escape()
	await _wait(5)
	_check(not is_instance_valid(licenses[0]) and credits.visible, "ESC 는 라이선스 창만 닫고 크레딧은 남긴다")


func _popup() -> CanvasLayer:
	for child in current_scene.get_children():
		if child.get_script() == ConfirmPopup and not child._closing:
			return child
	return null


func _press(popup: CanvasLayer, index: int) -> void:
	popup.find_children("*", "Button", true, false)[index].pressed.emit()


func _escape() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	root.push_input(ev)


func _at(file: String) -> bool:
	return current_scene != null and current_scene.scene_file_path.ends_with(file)


func _open(path: String) -> void:
	change_scene_to_file(path)
	await _wait(3)
	await _arrive(path.get_file())


func _arrive(file: String) -> void:
	for i in 900:
		if _at(file):
			break
		await process_frame
	await _wait(3)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(shot_name: String) -> void:
	var dir := OS.get_environment("STSL_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(45)
	root.get_texture().get_image().save_png(
			"%s/%s_%s.png" % [dir, TranslationServer.get_locale(), shot_name]
	)
