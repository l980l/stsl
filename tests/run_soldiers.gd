extends SceneTree

# 병사 — 차례가 오면 함께 나와 줄을 서고, 선 뒤에 쏘고, 다 쏘면 돌아가 사라지는지. 실제 전투 화면에서 본다.
#   bash tools/run_live_balance_checks.sh run_soldiers

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const OWNERS := ["napoleon", "yi_sun_sin", "genghis_khan"]

var passed := 0
var failed := 0
var bm: Node
var Squad: GDScript  # 자동 로드를 이름으로 쓰므로 실행 중에 불러온다
var sc: Node

func _init() -> void:
	call_deferred("_run")

func _check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("  PASS: " + msg)
	else:
		failed += 1
		print("  FAIL: " + msg)

func _soldiers() -> Array:
	return sc.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Soldier_") and not n.is_queued_for_deletion())

func _run() -> void:
	if not ProjectSettings.globalize_path("user://").get_base_dir().get_file().begins_with("STSL-"):
		printerr("Use an isolated user directory (tools/run_live_balance_checks.sh).")
		quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	bm = root.get_node("BattleManager")
	Squad = load("res://scenes/battle/soldier_squad.gd")
	_check(is_equal_approx(bm.SOLDIER_MARCH_TIME, Squad.MARCH), "규칙과 화면의 걸어 나오는 시간이 같다")
	for id: String in OWNERS:
		_check(PixelSprite.has("soldier_" + id), "%s 병사 시트가 있다" % id)
		if PixelSprite.has("soldier_" + id):
			var m: Dictionary = PixelSprite.SHEETS["soldier_" + id]
			_check(["idle", "march", "fire"].all(func(a: String) -> bool: return m["anims"].has(a)), "%s 병사: 서기·걷기·쏘기 동작이 있다" % id)
			_check(m["anims"]["march"]["loop"] and m["anims"]["march"]["holds"].size() >= 4, "%s 병사: 걷기는 4장 이상이고 되풀이된다" % id)
			_check(m["muzzle"][0] > 0 and m["muzzle"][1] < 0, "%s 병사: 쏘는 자리가 앞쪽 위에 있다 (%s)" % [id, m["muzzle"]])
	root.get_node("DebugManager")._start_pixel_pilot(["satyr", "ice_wolf", "snake"], OWNERS)
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("battle_scene.tscn") and current_scene._card_buttons.size() > 2:
			break
	sc = current_scene
	await create_timer(0.5).timeout
	for i in 3:
		bm._enemy_hp[i] = 9999
	_check(_soldiers().is_empty(), "부르기 전에는 병사가 없다")
	for id: String in OWNERS:
		await _check_squad(id)
	await _check_volley()
	await _check_summon()
	await _check_scene_change()
	print("Soldiers: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)

func _gone(limit := 5.0) -> bool:
	var t := 0.0
	while t < limit and not _soldiers().is_empty():
		await process_frame
		t += root.get_process_delta_time()
	return _soldiers().is_empty()

func _check_squad(id: String) -> void:
	print("[Soldiers] ", id)
	var area: Vector2 = sc._summon_area_pos(sc._SHARED_TOKEN_GRID_AREA_IDX)
	var shots := []
	var on_fire := func(_h: String, i: int, _e: int) -> void:
		shots.append(i)
		if i == 0:
			_check(_soldiers().size() == 6, "첫 발 전에 여섯이 모두 나왔다 (got %d)" % _soldiers().size())
			_check(_soldiers().all(func(s: Node2D) -> bool: return s.position.distance_to(Squad.slot(area, int(String(s.name).get_slice("_", String(s.name).count("_"))), id)) < 20.0), "첫 발 때 모두 제자리에 섰다")
	bm.token_attack_fired.connect(on_fire)
	var before: int = bm._enemy_hp.reduce(func(a: int, b: int) -> int: return a + b, 0)
	bm._run_token_attacks(id, 6)
	await create_timer(0.2).timeout
	var home: Vector2 = sc._hero_char_nodes[id].position + Vector2(0, 96)
	_check(_soldiers().size() == 6 and shots.is_empty() and _soldiers().any(func(s: Node2D) -> bool: return s.position.distance_to(home) > 10.0), "걸어 나오는 동안에는 쏘지 않는다")
	for i in 240:
		await process_frame
		if shots.size() == 6:
			break
	bm.token_attack_fired.disconnect(on_fire)
	_check(shots == [0, 1, 2, 3, 4, 5], "여섯이 한 번씩 차례로 쏜다 (got %s)" % str(shots))
	_check(bm._enemy_hp.reduce(func(a: int, b: int) -> int: return a + b, 0) < before, "적이 피해를 입었다")
	_check(await _gone(), "다 쏘면 돌아가 사라진다")

# 일제 사격 카드: 준비 없이 한 프레임에 두 번씩 쏜다
func _check_volley() -> void:
	print("[Soldiers] 일제 사격")
	for v in 2:
		for i in 3:
			bm._fire_token("genghis_khan", i)
	_check(_soldiers().size() == 3, "두 번 쏴도 병사는 셋 그대로다 (got %d)" % _soldiers().size())
	_check(_soldiers().all(func(s: Node2D) -> bool: return s.busy_until > s.ready_at + 2 * s.GAP - 0.01), "두 번째 발은 첫 발 뒤에 쏜다")
	_check(await _gone(), "일제 사격 뒤에도 돌아간다")

func _check_summon() -> void:
	print("[Soldiers] 소환 카드")
	sc._soldiers.summon("napoleon", 2, 3)
	_check(_soldiers().size() == 3, "새 병사만 나타난다")
	_check(await _gone(), "잠시 섰다가 영웅에게 간다")

func _check_scene_change() -> void:
	bm._run_token_attacks("napoleon", 6)
	await create_timer(0.3).timeout
	PixelSprite.enabled = false
	sc._soldiers.summon("yi_sun_sin", 0, 1)
	_check(_soldiers().size() == 7, "옛 그림 보기에서도 병사가 나온다")
	PixelSprite.enabled = true
	_check(await _gone(), "섞여 있어도 모두 돌아간다")
