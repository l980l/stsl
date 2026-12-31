extends SceneTree

# 깨진 저장을 만났을 때의 안내와 보관, 쓰는 도중 꺼졌을 때, 전투 음악의 파일 짝.
#   bash tools/run_live_balance_checks.sh run_save_and_music
#   STSL_SHOTS=<폴더> bash tools/run_live_balance_checks.sh --rendered run_save_and_music   화면도 저장
#   STSL_CAPTURE_LOCALE=<언어>   그 언어로 (기본 ko)

const SafeFile := preload("res://autoload/safe_file.gd")
const MENU := "res://scenes/main_menu/main_menu_scene.tscn"
const BGM := "res://assets/audio/bgm/"

var passed := 0
var failed := 0
var gm: Node
var sm: Node
var tm: Node
var pm: Node
var audio: Node
var ConfirmPopup: GDScript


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
	tm = root.get_node("TeamManager")
	pm = root.get_node("ProgressManager")
	audio = root.get_node("AudioManager")
	ConfirmPopup = load("res://scenes/ui/confirm_popup.gd")
	var locale := OS.get_environment("STSL_CAPTURE_LOCALE")
	root.get_node("LocaleManager").set_locale(locale if locale != "" else "ko")
	pm.run_count = 1
	_check_music_names()
	_check_music_files()
	_check_safe_write()
	_check_good_save()
	_check_damaged_shapes()
	_check_progress()
	await _check_menu()
	print("Save and music: %d passed, %d failed" % [passed, failed])
	for player in audio.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)


func _check_music_names() -> void:
	print("[Music] 이름 짝")
	for pair in [["daoist", "chinese"], ["buddhist", "korean"], ["greek", "greek"]]:
		_check(
				audio.bgm_base_key("battle", pair[0]) == "bgm_battle_" + pair[1],
				"%s 전투는 %s 곡" % pair
		)
	_check(audio.bgm_base_key("shop", "") == "bgm_shop", "이름이 없는 화면은 그대로")
	for pair in [
		["eastern_king", "chiyou"], ["xuanwu", "erlang_shen"], ["jade_emperor", "pangu"],
		["mahavairocana", "dangun"], ["guanyin", "samsin_grandma"],
		["acalanatha", "gusamseung_halmang"],
	]:
		_check(
				audio.bgm_base_key("boss", pair[0]) == "bgm_boss_" + pair[1],
				"보스 %s 는 %s 곡" % pair
		)


# 음악은 Git 에 없다. 파일이 있는 폴더에서만 실제 재생까지 본다.
func _check_music_files() -> void:
	print("[Music] 모든 전투에 곡이 있다")
	if not ResourceLoader.exists(BGM + "bgm_menu_1.mp3"):
		print("  SKIP: 음악 파일이 없는 폴더")
		return
	var factory: GDScript = load("res://autoload/run/enemy_factory.gd")
	for myth: String in factory.MYTHOLOGIES:
		_check_plays("battle", myth, 0)
		for act in [1, 2, 3]:
			var boss: Resource = factory.make_boss(myth, act, 3)[0]
			var id: String = boss.enemy_name.split(".")[-1]
			for phase in boss.phase_thresholds.size() + 1:
				_check_plays("boss", id, phase)


func _check_plays(category: String, id: String, phase: int) -> void:
	audio._bgm_base_key = ""
	audio.play_bgm_dynamic(category, id, phase)
	var player: AudioStreamPlayer = audio._bgm_players[audio._bgm_cur]
	var key: String = audio.bgm_base_key(category, id, phase)
	_check(
			player.playing and player.stream.resource_path.get_file().begins_with(key),
			"%s %s 국면 %d → %s" % [category, id, phase + 1, player.stream.resource_path.get_file()]
	)


func _check_safe_write() -> void:
	print("[Save] 쓰는 도중 꺼짐")
	var path := "user://safe_file_check.json"
	_check(SafeFile.write_text(path, "{\"n\": 1}"), "처음 쓰기")
	_check(SafeFile.write_text(path, "{\"n\": 2}"), "덮어쓰기")
	_check(
			SafeFile.read_dict(path) == {"n": 2.0} and not FileAccess.file_exists(path + ".tmp"),
			"새 내용만 남고 임시 파일은 없다"
	)
	_put(path + ".tmp", "{\"n\": 3")
	_check(SafeFile.read_dict(path) == {"n": 2.0}, "임시 파일을 쓰다 꺼져도 앞의 저장은 그대로다")
	SafeFile.remove(path)
	_check(not SafeFile.recover(path), "반만 쓴 임시 파일은 되살리지 않는다")
	_put(path + ".tmp", "{\"n\": 4}")
	_check(
			SafeFile.recover(path) and SafeFile.read_dict(path) == {"n": 4.0},
			"원본을 지운 순간에 꺼지면 다 쓴 임시 파일을 되살린다"
	)
	SafeFile.remove(path)
	DirAccess.make_dir_absolute(path + ".tmp")
	_put(path, "{\"n\": 5}")
	_check(
			not SafeFile.write_text(path, "{}") and SafeFile.read_dict(path) == {"n": 5.0},
			"쓰지 못하면 원본을 건드리지 않는다"
	)
	DirAccess.remove_absolute(path + ".tmp")
	SafeFile.remove(path)


func _check_good_save() -> void:
	print("[Save] 정상 저장")
	_start()
	var text := FileAccess.get_file_as_string(sm.SAVE_PATH)
	gm.reset()
	_check(sm.load_save() and tm.heroes.size() == 1 and not gm.run_map.is_empty(), "그대로 열린다")
	sm.save()
	_check(SafeFile.read_dict(sm.SAVE_PATH) == JSON.parse_string(text), "다시 저장해도 내용이 같다")
	_check(_backups().is_empty(), "정상 저장은 따로 보관하지 않는다")
	# 작은 숫자 이전의 저장에는 combat_unit_version, 신화 순서, 만난 적 기록이 없다.
	var old: Dictionary = JSON.parse_string(text)
	old.erase("combat_unit_version")
	old.erase("relics")
	old["game_manager"].erase("act_mythologies")
	old["game_manager"].erase("encounter_history")
	old["game_manager"].erase("first_elite_recruit_done")
	old["team_manager"].erase("hero_alive")
	for node: Dictionary in old["game_manager"]["run_map"]:
		node.erase("parents")
	_put(sm.SAVE_PATH, JSON.stringify(old))
	_check(sm.load_save() and tm.heroes.size() == 1, "옛 저장도 열린다")
	sm.clear_save()
	_check(not sm.has_save(), "진 판의 저장은 되살아나지 않는다")


func _check_damaged_shapes() -> void:
	print("[Save] 깨진 저장")
	_start()
	var good := FileAccess.get_file_as_string(sm.SAVE_PATH)
	var cases := {
		"빈 파일": "",
		"중간에 잘림": good.left(good.length() / 2),
		"목록": "[]",
		"판 번호만": "{\"version\": 2}",
	}
	for edit in [
		["빈 지도", "game_manager", "run_map", []],
		["지도가 글자", "game_manager", "run_map", "x"],
		["지도 칸이 빔", "game_manager", "run_map", [{}]],
		["없는 칸으로 가는 길", "game_manager", "available_node_ids", [9999]],
		["영웅 없음", "team_manager", "heroes", []],
		["모르는 영웅", "team_manager", "heroes",
			[{"hero_id": "?", "hero_name": "?", "max_hp": 1, "current_hp": 1}]],
		["카드 목록 없음", "deck_manager", "full_deck", null],
	]:
		var data: Dictionary = JSON.parse_string(good)
		data[edit[1]][edit[2]] = edit[3]
		cases[edit[0]] = JSON.stringify(data)
	for label: String in cases:
		_clear_backups()
		_put(sm.SAVE_PATH, cases[label])
		gm.gold = 777
		var opened: bool = sm.load_save()
		_check(
				not opened and sm.last_result == sm.LoadResult.DAMAGED and gm.gold == 777
						and not sm.has_save() and _backups() == [sm.kept_name]
						and FileAccess.get_file_as_string("user://" + sm.kept_name) == cases[label],
				"%s: 열지 않고 원본을 그대로 보관한다" % label
		)
	_clear_backups()
	_put(sm.SAVE_PATH, "{")
	_put(sm.SAVE_PATH + ".tmp", good)
	_check(sm.load_save() and _backups().size() == 1, "다 쓴 임시 파일이 있으면 그것으로 이어한다")
	_clear_backups()
	_put(sm.SAVE_PATH, "{")
	sm.save()
	_check(
			_backups().size() == 1 and sm.load_save(),
			"이어하기를 누르지 않고 새로 시작해도 깨진 파일을 보관한다"
	)
	_clear_backups()
	var newer: Dictionary = JSON.parse_string(good)
	newer["version"] = 3
	_put(sm.SAVE_PATH, JSON.stringify(newer))
	_check(
			not sm.load_save() and sm.last_result == sm.LoadResult.UNSUPPORTED and sm.has_save(),
			"더 새로운 게임의 저장은 제자리에 둔다"
	)
	sm.clear_save()


func _check_progress() -> void:
	print("[Save] 해금·도감 기록")
	_clear_backups()
	pm.run_count = 5
	pm.save_progress()
	pm.run_count = 0
	pm.load_progress()
	_check(pm.run_count == 5, "정상 기록은 그대로 열린다")
	_put(pm.PROGRESS_PATH, "{\"run_count\": 5")
	pm.load_progress()
	_check(pm.run_count == 0 and _backups("progress").size() == 1, "깨진 기록은 보관하고 처음부터 센다")
	pm.run_count = 1
	pm.save_progress()


func _check_menu() -> void:
	print("[Save] 메뉴 안내")
	_start()
	_clear_backups()
	var good := FileAccess.get_file_as_string(sm.SAVE_PATH)
	_put(sm.SAVE_PATH, good.left(good.length() / 2))
	gm.reset()
	await _open(MENU)
	current_scene._on_continue()
	await _shot("save_damaged")
	var popup := _popup()
	_check(popup != null and _at("main_menu_scene.tscn"), "지도 대신 안내 창이 뜬다")
	var shown: String = popup._msg.text if popup != null else ""
	_check(
			shown.contains(tr("ui.main_menu.save_damaged.message"))
					and shown.contains(sm.kept_name),
			"까닭과 보관한 파일 이름이 나온다"
	)
	_press(popup, 0)
	await _wait(90)
	_check(
			_at("main_menu_scene.tscn") and not _labels().has(tr("ui.main_menu.continue")),
			"메뉴로 돌아오면 이어하기가 없다"
	)
	_put(sm.SAVE_PATH, "{")
	await _open(MENU)
	current_scene._on_continue()
	_press(_popup(), 1)
	await _arrive("chapter_select_scene.tscn")
	_check(_at("chapter_select_scene.tscn"), "안내 창에서 바로 새 게임을 시작할 수 있다")
	var newer: Dictionary = JSON.parse_string(good)
	newer["version"] = 3
	_put(sm.SAVE_PATH, JSON.stringify(newer))
	await _open(MENU)
	current_scene._on_continue()
	await _shot("save_unsupported")
	popup = _popup()
	_check(
			popup != null and popup._msg.text == tr("ui.main_menu.save_unsupported.message"),
			"다른 버전의 저장은 업데이트를 권한다"
	)
	_put(sm.SAVE_PATH, good)
	await _open(MENU)
	current_scene._on_continue()
	await _arrive("map_scene.tscn")
	_check(_at("map_scene.tscn") and not gm.run_map.is_empty(), "정상 저장은 지도로 이어진다")


func _start() -> void:
	gm.reset()
	gm.start_run("napoleon", 1)
	sm.save()


func _put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _backups(kind := "save") -> Array:
	return Array(DirAccess.get_files_at("user://")).filter(
			func(file: String) -> bool: return file.begins_with(kind + "_backup_")
	)


func _clear_backups() -> void:
	for file: String in _backups() + _backups("progress"):
		DirAccess.remove_absolute("user://" + file)


func _labels() -> Array:
	return current_scene.find_children("*", "Label", true, false).map(
			func(l: Label) -> String: return l.text
	)


func _popup() -> CanvasLayer:
	for child in current_scene.get_children():
		if child.get_script() == ConfirmPopup and not child._closing:
			return child
	return null


func _press(popup: CanvasLayer, index: int) -> void:
	popup.find_children("*", "Button", true, false)[index].pressed.emit()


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
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
