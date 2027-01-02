extends SceneTree

# 한 곡이 끝나면 다음 곡이 이어지는가: 킬캠의 느린 화면, 심한 끊김, 곡이 바뀌는 도중의 화면 이동.
# 곡 끝 근처로 감아 실제 빠르기로 본다. 음악은 Git 에 없으므로 파일이 있는 폴더에서만 돈다.
#   bash tools/run_live_balance_checks.sh run_music_continuity

const FADE_OUT := 1.2

var passed := 0
var failed := 0
var audio: Node
var BattleCamera: GDScript  # 오토로드를 쓰는 스크립트라 시작한 뒤에 불러온다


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
	audio = root.get_node("AudioManager")
	BattleCamera = load("res://scenes/battle/camera/battle_camera.gd")
	if not ResourceLoader.exists("res://assets/audio/bgm/bgm_menu_1.mp3"):
		print("SKIP: 음악 파일이 없는 폴더")
		quit(0)
		return
	for count: int in [0, 1, 3, 6]:
		await _check_kill_cams(count)
	await _check_kill_cam_in_fade()
	await _check_freeze()
	await _check_scene_change_in_fade()
	await _check_quick_changes()
	await _check_stop()
	print("Music continuity: %d passed, %d failed" % [passed, failed])
	for player in audio.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await _wait(0.5)
	quit(1 if failed else 0)


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _current() -> AudioStreamPlayer:
	return audio._bgm_players[audio._bgm_cur]


# 새 곡을 틀고 끝나기 left 초 전으로 감는다.
func _start_near_end(left: float) -> AudioStreamPlayer:
	audio.stop_bgm(0.05)
	await _wait(0.2)
	audio.play_bgm_dynamic("battle", "greek")
	await _wait(1.2)
	var player := _current()
	player.seek(player.stream.get_length() - left)
	audio._bgm_fadeout_timer.start(left - FADE_OUT)
	return player


func _check_next(before: AudioStreamPlayer, label: String) -> void:
	var now := _current()
	_check(
			now != before and now.playing and now.volume_db > -1.0 and not before.playing,
			"%s 다음 곡이 이어진다 (재생 %s, %.0f dB)" % [label, now.playing, now.volume_db]
	)


func _check_kill_cams(count: int) -> void:
	print("[Music] 킬캠 %d번" % count)
	var left := 3.0 + count * 1.3
	var before: AudioStreamPlayer = await _start_near_end(left)
	var started := Time.get_ticks_msec()
	var camera: Camera2D = BattleCamera.new(null)
	root.add_child(camera)
	for i in count:
		await camera.force_kill_cam(Vector2(1300, 500))
	var spent := (Time.get_ticks_msec() - started) / 1000.0
	_check(spent < left, "킬캠이 곡 안에서 끝난다 (%.1f초 / %.1f초)" % [spent, left])
	_check(is_equal_approx(Engine.time_scale, 1.0), "빠르기가 돌아왔다")
	camera.queue_free()
	await _wait(left - spent + 1.8)
	_check_next(before, "킬캠 %d번 뒤" % count)


func _check_kill_cam_in_fade() -> void:
	print("[Music] 곡이 작아지는 도중의 느린 화면")
	var before: AudioStreamPlayer = await _start_near_end(1.7)
	await _wait(0.6)
	Engine.time_scale = 0.3
	await _wait(2.6)
	Engine.time_scale = 1.0
	_check_next(before, "느린 화면이 이어져도")


func _check_freeze() -> void:
	print("[Music] 화면이 멈춘 사이 곡이 끝남")
	var before: AudioStreamPlayer = await _start_near_end(2.5)
	OS.delay_msec(3500)
	for i in 3:  # 멈춘 시간이 아래 기다림에 들어가지 않게
		await process_frame
	await _wait(1.8)
	_check_next(before, "멈췄다 풀리면")


func _check_scene_change_in_fade() -> void:
	print("[Music] 곡이 작아지는 도중의 화면 이동")
	await _start_near_end(2.0)
	await _wait(1.2)
	audio.play_bgm_dynamic("shop", "")
	await _wait(2.0)
	var file := _current().stream.resource_path.get_file()
	_check(_current().playing and file.begins_with("bgm_shop"), "앞 화면의 곡으로 돌아가지 않는다 (%s)" % file)


func _check_quick_changes() -> void:
	print("[Music] 화면을 빠르게 두 번 옮김")
	audio.play_bgm_dynamic("rest", "")
	await _wait(0.3)
	audio.play_bgm_dynamic("menu", "")
	await _wait(1.6)
	var file := _current().stream.resource_path.get_file()
	_check(
			_current().playing and _current().volume_db > -1.0 and file.begins_with("bgm_menu"),
			"마지막 화면의 곡이 나온다 (재생 %s, %s)" % [_current().playing, file]
	)


func _check_stop() -> void:
	print("[Music] 곡이 바뀌는 도중에 끔")
	audio.play_bgm_dynamic("shop", "")
	await _wait(0.3)
	audio.stop_bgm(0.3)
	await _wait(1.5)
	_check(
			not audio._bgm_players.any(func(p: AudioStreamPlayer) -> bool: return p.playing),
			"두 곡이 모두 멈추고 다시 나오지 않는다"
	)
