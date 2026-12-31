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
	return sc.get_children().filter(
			func(n: Node) -> bool: return n.name.begins_with(
					"Soldier_"
			) and not n.is_queued_for_deletion()
	)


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
			_check(
					["idle", "march", "fire"].all(
							func(a: String) -> bool: return m["anims"].has(a)
					),
					"%s 병사: 서기·걷기·쏘기 동작이 있다" % id
			)
			_check(
					m["anims"]["march"]["loop"] and m["anims"]["march"]["holds"].size() >= 4,
					"%s 병사: 걷기는 4장 이상이고 되풀이된다" % id
			)
			_check(
					m["muzzle"][0] > 0 and m["muzzle"][1] < 0,
					"%s 병사: 쏘는 자리가 앞쪽 위에 있다 (%s)" % [id, m["muzzle"]]
			)
	root.get_node("DebugManager")._start_pixel_pilot(["satyr", "ice_wolf", "snake"], OWNERS)
	for i in 900:
		await process_frame
		if (
				current_scene != null
				and current_scene.scene_file_path.ends_with("battle_scene.tscn")
				and current_scene._card_buttons.size() > 2
		):
			break
	sc = current_scene
	await create_timer(0.5).timeout
	for i in 3:
		bm._enemy_hp[i] = 9999
	_check(_soldiers().is_empty(), "부르기 전에는 병사가 없다")
	for id: String in OWNERS:
		await _check_squad(id)
		await _check_shot(id)
	await _check_volley()
	await _check_summon()
	await _check_death_waits()
	await _check_scene_change()
	print("Soldiers: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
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
	var area: Vector2 = sc.board.soldier_area_pos()
	var shots := []
	var on_fire := func(_h: String, i: int, _e: int) -> void:
		shots.append(i)
		if i == 0:
			_check(_soldiers().size() == 6, "첫 발 전에 여섯이 모두 나왔다 (got %d)" % _soldiers().size())
			_check(
					_soldiers().all(
							func(s: Node2D) -> bool: return s.position.distance_to(
									Squad.slot(
											area,
											int(
													String(s.name).get_slice(
															"_", String(s.name).count("_")
													)
											),
											id
									)
							) < 20.0
					),
					"첫 발 때 모두 제자리에 섰다"
			)
	bm.token_attack_fired.connect(on_fire)
	var before: int = bm._enemy_hp.reduce(func(a: int, b: int) -> int: return a + b, 0)
	bm._run_token_attacks(id, 6)
	await create_timer(0.2).timeout
	var home: Vector2 = sc._hero_char_nodes[id].position + Vector2(0, 96)
	_check(
			_soldiers().size() == 6 and shots.is_empty() and _soldiers().any(
					func(s: Node2D) -> bool: return s.position.distance_to(home) > 10.0
			),
			"걸어 나오는 동안에는 쏘지 않는다"
	)
	for i in 240:
		await process_frame
		if shots.size() == 6:
			break
	bm.token_attack_fired.disconnect(on_fire)
	_check(shots == [0, 1, 2, 3, 4, 5], "여섯이 한 번씩 차례로 쏜다 (got %s)" % str(shots))
	_check(bm._enemy_hp.reduce(func(a: int, b: int) -> int: return a + b, 0) < before, "적이 피해를 입었다")
	_check(await _gone(), "다 쏘면 돌아가 사라진다")


# 효과가 그림의 총구·촉·포구에서, 쏘는 동작과 같은 순간에 시작하는지. 두 발을 잇따라 쏴 다시 겨누는 것도 본다.
func _check_shot(id: String) -> void:
	var m: Dictionary = PixelSprite.SHEETS["soldier_" + id]
	var sheet: Image = (load(PixelSprite.path("soldier_" + id)) as Texture2D).get_image()
	var before := sc.get_children()
	var seen := {}
	await create_timer(0.4).timeout  # 카메라가 영웅에게 다가간 상태에서 시작한다
	sc._soldiers.deploy(id, 1)
	sc.view.on_soldiers_called()
	sc.view.on_effects_finished()  # 걸어 나오는 동안 다른 효과가 끝난 상황
	for i in 2:
		bm._fire_token(id, 0)
	var s: Node2D = _soldiers()[0]
	var shots := 0
	var was := false
	for i in 400:
		await process_frame
		if not is_instance_valid(s) or s.leaving:
			break
		for fx in sc.get_children():
			if (
					seen.has(fx)
					or fx in before
					or fx.get_script() == null
					or not fx.get_script().resource_path.get_file() in [
						"arrow_shot_gpu.gd",
						"bullet_shot_gpu.gd",
						"explosion_blast_gpu.gd",
					]
			):
				continue
			seen[fx] = true
			var dot: Vector2 = (fx._caster - s.position) / PixelSprite.DOT
			_check(
					dot.distance_to(Vector2(m["muzzle"][0], m["muzzle"][1])) < 0.6
							and s.position == s._slot,
					"%s: 효과가 발사 자리에서 시작한다 (%s)" % [id, dot]
			)
			# 쏠 자세 그림에서 그 점이 정말 무기 끝인지: 둘레 2점 안에 그림이 있고, 앞쪽 3~8점은 비어 있다
			var a: String = "idle" if m["anims"].has("aim") else "fire"
			var at := Vector2i(
					m["root"][0] + int(dot.x),
					m["anims"][a]["row"] * m["h"] + m["root"][1] + int(dot.y)
			)
			_check(
					_solid(
							sheet, Rect2i(at - Vector2i(2, 2), Vector2i(5, 5)), m["w"]
					) and not _solid(sheet, Rect2i(at + Vector2i(3, -2), Vector2i(5, 5)), m["w"]),
					"%s: 그 자리가 무기 끝이다" % id
			)
			if fx.has_signal("launched"):
				_check(s._aiming, "%s: 조준선이 나오는 동안 겨눈다" % id)
		var firing: bool = s._pixel._anim == "fire" and not s._aiming
		if firing and not was:
			shots += 1
			var on_screen: Vector2 = s.get_global_transform_with_canvas().origin
			_check(
					Rect2(0, 0, 1920, 1080).has_point(on_screen),
					"%s: 쏠 때 병사가 화면 안에 있다 (%s)" % [id, on_screen]
			)
			var fresh: Array = seen.keys().filter(
					func(f: Variant) -> bool: return is_instance_valid(
							f
					) and (f._muzzle_age >= 0.0 and f._muzzle_age < 0.05 if f.has_signal(
							"launched"
					) else f._bomb_t >= 0.0 and f._bomb_t < 0.1)
			)
			_check(fresh.size() == 1, "%s: %d번째 쏘는 동작과 발사가 같은 순간이다" % [id, shots])
		was = firing
	_check(shots == 2 and seen.size() == 2, "%s: 두 발 모두 다시 겨누고 쏜다 (got %d)" % [id, shots])
	_check(await _gone(), "%s: 두 발 뒤 돌아간다" % id)
	for i in 400:
		if sc.view.state == sc.view.State.HERO_FOCUS:
			break
		await process_frame
	_check(sc.view.state == sc.view.State.HERO_FOCUS, "%s: 다 쏘면 카메라가 영웅에게 돌아온다" % id)


func _solid(img: Image, r: Rect2i, cell_w: int) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, mini(r.end.x, cell_w)):
			if img.get_pixel(x, y).a > 0.5:
				return true
	return false


# 일제 사격 카드: 준비 없이 한 프레임에 두 번씩 쏜다
func _check_volley() -> void:
	print("[Soldiers] 일제 사격")
	for v in 2:
		for i in 3:
			bm._fire_token("genghis_khan", i)
	_check(_soldiers().size() == 3, "두 번 쏴도 병사는 셋 그대로다 (got %d)" % _soldiers().size())
	_check(
			_soldiers().all(
					func(s: Node2D) -> bool: return s.busy_until > s.ready_at + 2 * s.GAP - 0.01
			),
			"두 번째 발은 첫 발 뒤에 쏜다"
	)
	_check(await _gone(), "일제 사격 뒤에도 돌아간다")


# 화살이 날아가는 동안 적의 체력이 0 이 되어도, 마지막 발이 맞을 때까지 적은 서 있고 체력 막대도 그대로다 (12-27 데모 영상에서 발견).
func _check_death_waits() -> void:
	print("[Soldiers] 마지막 발이 맞을 때 쓰러진다")
	var node: Node2D = sc._enemy_char_nodes[0]
	for i in range(1, bm.get_enemy_count()):
		bm._enemy_hp[i] = bm.get_enemy(i).max_hp
	# 한 병사가 두 발을 이어 쏘고, 둘째 발에 죽는다.
	bm._enemy_hp[0] = 9999
	bm._fire_token("genghis_khan", 0, 0)
	bm._enemy_hp[0] = 1
	bm._fire_token("genghis_khan", 0, 0)
	_check(sc.board.shots_flying[0].size() == 2, "두 발을 이어 쏜다")
	_check(not bm.is_enemy_alive(0), "계산은 바로 끝난다")
	_check(
			node.pixel._anim != "death"
					and not sc._enemy_nodes[0]["hp_lbl"].text.begins_with("0 /"),
			"화살이 떠나기 전에는 서 있다 (%s, %s)" % [node.pixel._anim, sc._enemy_nodes[0]["hp_lbl"].text]
	)
	var fell_early := false
	var one_left := false
	for i in 600:
		await process_frame
		if sc.board.shots_flying.is_empty():
			break
		one_left = one_left or sc.board.shots_flying[0].size() == 1
		fell_early = fell_early or node.pixel._anim == "death"
	_check(one_left and not fell_early, "첫 발이 맞아도 남은 발이 있으면 서 있다")
	_check(not fell_early and node.pixel._anim == "death", "화살이 맞는 순간 쓰러진다")
	_check(
			sc._enemy_nodes[0]["hp_lbl"].text.begins_with("0 /")
					and sc.shots._held_deaths.is_empty(),
			"그때 체력이 0 이 된다"
	)
	_check(await _gone(), "쏘고 돌아간다")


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
