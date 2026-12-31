extends SceneTree

# 도트 배경 — 물체마다 도트 그림이 있는지, 원본 svg 와 크기·발밑이 맞는지, 끄면 옛 배경으로 돌아가는지.
# 전투 화면은 자동 로드를 이름으로 쓰므로 test_runner 가 아니라 따로 돈다:
#   bash tools/run_live_balance_checks.sh run_pixel_background

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const BACKDROP_SHADER := preload("res://assets/shaders/pixel_backdrop.gdshader")
const Sheets := preload("res://assets/pixel/bg/bg_sheets.gd")
const DIR := "res://assets/pixel/bg/"
const SLACK := 3.0  # 점 — 외곽선과 반올림 몫

var passed := 0
var failed := 0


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
	_check_objects()
	_check_pieces()
	_check_toggle()
	await _check_battle()
	await _check_screens()
	print("Pixel background: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)


func _all_ids(myth: String) -> Array:
	var ids: Array = []
	for pool: Array in SceneBackground.OBJECTS[myth].values():
		ids.append_array(pool)
	return ids


# 원본 svg 에서 alpha 보다 진한 부분의 칸 (발밑 한가운데 = 0,0, 점 단위)
func _source_box(myth: String, id: String, suffix: String, sc: float, alpha: float) -> Rect2:
	var img := Image.new()
	var err := img.load_svg_from_string(
			FileAccess.get_file_as_string(
					"res://assets/art/backgrounds/objects/%s/%s%s.svg" % [myth, id, suffix]
			),
			sc
	)
	if err != OK:
		return Rect2()
	var lo := img.get_size()
	var hi := Vector2i(-1, -1)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > alpha:
				lo = lo.min(Vector2i(x, y))
				hi = hi.max(Vector2i(x + 1, y + 1))
	var at := Vector2(lo) - Vector2(img.get_width() * 0.5, img.get_height())
	return Rect2(at / PixelSprite.DOT, Vector2(hi - lo) / PixelSprite.DOT)


func _check_objects() -> void:
	print("[PixelBG] 전투 물체")
	for myth: String in SceneBackground.OBJECTS:
		var missing: Array = []
		var empty: Array = []
		var off: Array = []
		var count := 0
		for id: String in _all_ids(myth):
			var suffixes: Array = SceneBackground._split_suffixes(id)
			if suffixes.is_empty():
				suffixes = [""]
			var path := "%s%s/%s.png" % [DIR, myth, id]
			if not Sheets.OBJECTS.has(id) or not ResourceLoader.exists(path):
				missing.append(id)
				continue
			var img := Image.load_from_file(ProjectSettings.globalize_path(path))
			for suffix: String in suffixes:
				var tiers: Array = Sheets.OBJECTS[id].get(suffix.trim_prefix("_"), [])
				if tiers.is_empty():
					missing.append(id + suffix)
					continue
				count += 1
				for i in tiers.size():
					var m: Array = tiers[i]
					var at := Rect2i(m[0], m[1], m[2], m[3])
					if (
							not Rect2i(Vector2i.ZERO, img.get_size()).encloses(at)
							or img.get_region(at).is_invisible()
					):
						empty.append("%s%s:%d" % [id, suffix, i])
				var tier := mini(6, tiers.size() - 1)
				# 또렷한 부분은 빠짐없이 들어 있고, 옅은 부분(연기·모래·바닥 그림자)까지 친 윤곽은 넘지 않는다
				var solid := _source_box(myth, id, suffix, Sheets.TIERS[tier], 0.6)
				var whole := _source_box(myth, id, suffix, Sheets.TIERS[tier], 0.02)
				var got := Rect2(tiers[tier][4], tiers[tier][5], tiers[tier][2], tiers[tier][3])
				if not (solid.has_area() and whole.grow(
						SLACK
				).encloses(got) and got.grow(SLACK).encloses(solid)):
					off.append("%s%s 원본 %s 도트 %s" % [id, suffix, solid, got])
		_check(
				missing.is_empty(),
				"%s — 물체 %d조각 모두 도트 그림이 있다 (빠짐 %s)" % [myth, count, str(missing)]
		)
		_check(empty.is_empty(), "%s — 모든 크기가 그림 안에 있고 비어 있지 않다 (got %s)" % [myth, str(empty)])
		_check(
				off.is_empty(),
				"%s — 크기와 발밑이 원본과 %d점 안에서 맞는다 (어긋남 %s)" % [myth, int(SLACK), str(off)]
		)
	var worst := 0.0
	for i in 81:  # 화면에 놓이는 배율 0.18~0.98
		var sc := 0.18 + i * 0.01
		worst = maxf(
				worst,
				absf(Sheets.TIERS[SceneBackground.pixel_tier(sc, Sheets.TIERS.size())] / sc - 1.0)
		)
	_check(worst <= 0.1, "가장 가까운 크기를 골라도 원래 배율과 10%% 안이다 (최대 %.1f%%)" % (worst * 100.0))


func _check_pieces() -> void:
	print("[PixelBG] 하늘·땅·휴식처 그림")
	var names := ["sun", "moon", "halo", "halo_small", "rain", "snow_big", "snow_small", "bird"]
	for i in 6:
		names.append("cloud_%d" % i)
	for i in 4:
		names.append("ridge_%d" % i)
	for myth: String in SceneBackground.OBJECTS:
		names.append("ground_" + myth)
	for file in DirAccess.get_files_at("res://assets/art/scenes"):
		if file.ends_with(".png"):
			names.append(file.get_basename())
	var lost: Array = names.filter(
			func(n: String) -> bool: return not ResourceLoader.exists(DIR + n + ".png")
	)
	_check(lost.is_empty(), "조각 그림 %d장이 모두 있다 (빠짐 %s)" % [names.size(), str(lost)])


func _sprites(host: Node) -> Array:
	return host.get_children().filter(
			func(n: Node) -> bool: return n is Sprite2D and not n.is_queued_for_deletion()
	)


func _check_toggle() -> void:
	print("[PixelBG] 켜고 끄기")
	for myth: String in SceneBackground.OBJECTS:
		var bg := SceneBackground.new()
		var host := Node2D.new()
		root.add_child(bg)
		root.add_child(host)
		PixelSprite.enabled = true
		bg.force_env(myth, 2, 11, "day", "cloudy")
		bg.spawn_front(host)
		var specs := str(bg.front_specs)
		var on := _sprites(host)
		_check(not on.is_empty() and on.all(
				func(s: Sprite2D) -> bool: return s.texture.resource_path.begins_with(
						DIR
				) and s.scale == Vector2.ONE * PixelSprite.DOT
		),
				"%s — 켜면 물체 %d조각이 모두 같은 점 크기의 도트 그림이다" % [myth, on.size()])
		PixelSprite.enabled = false
		bg.rebuild()
		var off := _sprites(host)
		_check(
				off.size() == on.size() and off.all(
						func(s: Sprite2D) -> bool: return s.texture.resource_path.ends_with(".svg")
				),
				"%s — 끄면 옛 svg 로 돌아간다" % myth
		)
		_check(str(bg.front_specs) == specs, "%s — 켜고 꺼도 물체가 같은 자리에 놓인다" % myth)
		var moving := func(list: Array) -> int: return list.filter(
				func(s: Sprite2D) -> bool: return s.material != null
		).size()
		_check(
				moving.call(on) == moving.call(off) and moving.call(on) > 0,
				"%s — 흔들리는 조각 수가 같다 (%d)" % [myth, moving.call(on)]
		)
		PixelSprite.enabled = true
		bg.rebuild()
		_check(
				_sprites(host).size() == on.size() and str(bg.front_specs) == specs,
				"%s — 다시 켜면 처음과 같다" % myth
		)
		bg.free()
		host.free()


func _check_battle() -> void:
	print("[PixelBG] 전투 화면")
	root.get_node("DebugManager")._start_pixel_pilot(["satyr"])
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("battle_scene.tscn"):
			break
	var sc: Node = current_scene
	for i in 5:
		await process_frame
	var paths := func() -> Array: return sc.backdrop.scenery._front_nodes.filter(
			func(n: Node) -> bool: return n is Sprite2D
	).map(func(s: Sprite2D) -> String: return s.texture.resource_path)
	_check(
			paths.call().all(
					func(p: String) -> bool: return p.begins_with(DIR)
			) and not paths.call().is_empty(),
			"전투 물체가 도트 그림이다"
	)
	PixelSprite.enabled = false
	sc.refresh_pixel_look()
	_check(
			paths.call().all(
					func(p: String) -> bool: return p.ends_with(".svg")
			) and not paths.call().is_empty(),
			"Shift+J 로 끄면 전투 배경이 옛 그림이다"
	)
	PixelSprite.enabled = true
	sc.refresh_pixel_look()
	_check(paths.call().all(func(p: String) -> bool: return p.begins_with(DIR)), "다시 켜면 도트 배경이다")
	for weather in ["rain", "snow"]:
		sc.backdrop.weather.setup(weather)
		var live: Array = sc.backdrop.weather.get_children().filter(
				func(n: Node) -> bool: return not n.is_queued_for_deletion()
		)
		_check(
				not live.is_empty() and live.all(
						func(p: GPUParticles2D) -> bool: return p.texture.resource_path.begins_with(
								DIR
						) and p.visibility_rect.size.y > 1080.0
				),
				"%s — 도트 알갱이이고 확대해도 잘리지 않는다" % weather
		)


func _check_screens() -> void:
	print("[PixelBG] 다른 화면")
	change_scene_to_file("res://scenes/main_menu/main_menu_scene.tscn")
	for i in 4:
		await process_frame
	var arts: Array = current_scene.find_children("*", "TextureRect", true, false).filter(
			func(t: TextureRect) -> bool:
				return t.texture != null and t.texture.resource_path.ends_with(
					"art/title.png"
			)
	)
	var got: Array = arts.map(
			func(t: TextureRect) -> Array: return [t.size / t.texture.get_size(), t.texture_filter]
	)
	_check(
			got == [[Vector2.ONE * PixelSprite.DOT, CanvasItem.TEXTURE_FILTER_NEAREST]],
			"첫 화면 그림은 점 하나가 2픽셀이고 번지지 않는다 (got %s)" % [got]
	)
	for path in [
		"shop/shop",
		"hero_select/hero_select",
		"chapter_select/chapter_select",
		"rest/rest",
	]:
		var looks: Array = []
		for on in [true, false]:
			PixelSprite.enabled = on
			change_scene_to_file("res://scenes/%s_scene.tscn" % path)
			for i in 4:
				await process_frame
			var rects: Array = current_scene.find_children("*", "ColorRect", true, false)
			looks.append(rects.any(func(r: ColorRect) -> bool:
				return r.material is ShaderMaterial and r.material.shader == BACKDROP_SHADER))
		PixelSprite.enabled = true
		_check(looks == [true, false], "%s — 켜면 도트 바탕, 끄고 다시 열면 옛 바탕 (got %s)" % [path, str(looks)])
