extends SceneTree

# 휴식처 '살리기' 선택지 — 실제 휴식처 장면과 자동 로드(TeamManager·GameManager)로 확인한다.
# 영어로 띄운 휴식처 화면에 한국어 글자가 남지 않는지도 본다.
# 휴식처 스크립트는 AudioManager 같은 자동 로드를 이름으로 쓰므로, 자동 로드가 붙기 전인
# test_runner(_init 단계)에서는 컴파일되지 않는다. 그래서 따로, 자동 로드가 준비된 뒤에 돈다:
#   bash tools/run_live_balance_checks.sh run_rest_revive
# 같은 이유로 이 파일도 자동 로드 이름을 직접 쓰지 않고 root 에서 찾아 쓴다.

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
	var rest_script: GDScript = load("res://scenes/rest/rest_scene.gd")
	var registry: GDScript = load("res://resources/heroes/hero_registry.gd")
	var team: Node = root.get_node("TeamManager")
	var game: Node = root.get_node("GameManager")
	game.start_run("napoleon", 1)
	team.add_hero(registry.make_hero("cleopatra"))
	team.add_hero(registry.make_hero("yi_sun_sin"))

	print("[RestRevive] 선택지 구성")
	var rest: Node = rest_script.new()
	var fmt: String = rest.tr("ui.rest.btn_revive_format")
	_check(fmt.contains("%s"), "살리기 문구 번역이 있고 이름 자리가 있다 (got %s)" % fmt)
	if not fmt.contains("%s"):
		rest.free()
		_finish()
		return
	_check(rest._rest_choices(team).size() == 3, "모두 살아 있으면 회복·강화·떠나기 3장")
	team.take_damage("cleopatra", 9999)
	var cleo_label: String = fmt % rest.tr(team.get_hero("cleopatra").hero_name)
	var one: Array = rest._rest_choices(team)
	_check(
			one.size() == 4
					and one[2]["label"] == cleo_label
					and not one[2]["disabled"]
					and one[3]["leave"],
			"1명 쓰러지면 살리기 1장이 강화 다음, 떠나기 앞에 (got %s)" % str(one.map(func(c): return c["label"]))
	)
	team.take_damage("yi_sun_sin", 9999)
	var two: Array = rest._rest_choices(team)
	_check(two.map(func(c): return c["roman"]) == ["I", "II", "III", "IV", "V"],
		"2명 쓰러지면 살리기 2장, 모두 5장에 번호 I~V (got %s)" % str(two.map(func(c): return c["roman"])))
	# 강화 카드의 태그가 제목과 같은 말("카드 강화" / "Upgrade Cards")이던 적이 있다. 태그는 얻는 것을 보여 준다.
	var prev_tag_locale := TranslationServer.get_locale()
	var locales: Array = root.get_node(
			"LocaleManager"
	).get_script().get_script_constant_map()["LOCALES"]
	var echoed: Array = []
	for loc in locales:
		TranslationServer.set_locale(loc)
		for c in rest._rest_choices(team):
			for t in c["tags"]:
				if t["text"] == c["label"] or String(t["text"]).begins_with("ui."):
					echoed.append("%s: %s / %s" % [loc, c["label"], t["text"]])
	TranslationServer.set_locale(prev_tag_locale)
	_check(echoed.is_empty() and locales.size() == 13,
		"%d개 언어 모두 선택지 태그가 번역돼 있고 제목을 되풀이하지 않는다 (got %s)" % [locales.size(), str(echoed)])
	rest.free()

	print("[RestRevive] 살리기 규칙")
	var yi_max: int = team.get_hero("yi_sun_sin").max_hp
	_check(rest_script._revive_hero(
			team, "yi_sun_sin"
	) and team.get_current_hp("yi_sun_sin") == int(yi_max * 0.5),
		"쓰러진 영웅은 최대 체력 50%%(%d)로 돌아온다 (got %d)" % [
			int(yi_max * 0.5),
			team.get_current_hp("yi_sun_sin"),
		])
	_check(not rest_script._revive_hero(
			team, "yi_sun_sin"
	) and team.get_current_hp("yi_sun_sin") == int(yi_max * 0.5),
		"이미 살아난 영웅은 다시 살리지 않는다")
	_check(not rest_script._revive_hero(team, "musashi"), "파티에 없는 영웅은 무시한다")
	_check(not rest_script._revive_hero(null, "cleopatra"), "팀이 없으면 무시한다")
	var tiny: Node = load("res://autoload/team_manager.gd").new()
	var weak: Resource = registry.make_hero("napoleon")
	weak.max_hp = 1
	tiny.add_hero(weak)
	tiny.take_damage("napoleon", 9999)
	rest_script._revive_hero(tiny, "napoleon")
	_check(
			tiny.get_current_hp("napoleon") == 1,
			"최대 체력이 작아도 최소 1로 돌아온다 (got %d)" % tiny.get_current_hp("napoleon")
	)
	tiny.free()

	print("[RestRevive] 영어 화면에 한국어가 남지 않는다")
	# 머리말("— 선택하라 —")과 강화 태그("카드 강화")가 코드에 한국어로 박혀 있던 적이 있다.
	var prev_locale := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var heal_en: String = TranslationServer.translate("ui.rest.btn_heal")
	_check(
			heal_en != "ui.rest.btn_heal" and not _has_hangul(heal_en),
			"영어 번역이 붙어 있다 (회복 = %s)" % heal_en
	)
	var en_scene: Node = load("res://scenes/rest/rest_scene.tscn").instantiate()
	root.add_child(en_scene)
	await process_frame
	# 보이는 글자만 본다. 설정 창(.tscn)의 옛 "언어" 라벨은 스크립트가 늘 숨긴다.
	var en_texts: Array = en_scene.find_children("*", "Label", true, false) \
			.filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	_check(en_texts.has(heal_en), "휴식처 화면이 영어로 그려진다")
	var korean: Array = en_texts.filter(func(t): return _has_hangul(t))
	_check(korean.is_empty(), "영어 화면 글자에 한글이 없다 (got %s)" % str(korean))
	# 장식 영어 'Rest'와 영어 제목 'Rest'가 겹쳐 "— Rest · Rest —"로 나온 적이 있다.
	var doubled: Array = en_texts.filter(func(t): return "Rest · Rest" in t)
	_check(
			doubled.is_empty() and en_texts.has("— Rest —"),
			"영어 머리말이 '— Rest —' 하나로 나온다 (겹침 %s)" % str(doubled)
	)
	en_scene.queue_free()
	await process_frame
	TranslationServer.set_locale(prev_locale)

	print("[RestRevive] 실제 장면에서 살리기 누르기")
	team.take_damage("napoleon", 40)
	var napoleon_hp: int = team.get_current_hp("napoleon")
	var yi_hp: int = team.get_current_hp("yi_sun_sin")
	var states: Dictionary = game.get_script().GameState
	game.change_state(states.REST)
	var scene: Node = load("res://scenes/rest/rest_scene.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var button := _choice_button(scene, cleo_label)
	_check(button != null, "화면에 '%s' 카드가 있고 누를 수 있다" % cleo_label)
	if button != null:
		button.pressed.emit()
		var cleo_max: int = team.get_hero("cleopatra").max_hp
		_check(team.is_alive("cleopatra") and team.get_current_hp("cleopatra") == int(
				cleo_max * 0.5
		),
			"cleopatra가 최대 체력 50%%(%d)로 돌아온다 (got %d)" % [
				int(cleo_max * 0.5),
				team.get_current_hp("cleopatra"),
			])
		_check(team.get_current_hp("napoleon") == napoleon_hp and team.get_current_hp(
				"yi_sun_sin"
		) == yi_hp,
			"살아 있던 영웅은 회복되지 않는다 (회복 대신 고르는 선택지)")
		_check(game.current_state == states.MAP, "휴식처를 마치고 지도로 넘어간다")
		# 지도 전환(페이드 아웃 → 장면 교체 → 페이드 인)이 끝난 뒤 끝내야 종료 때 남는 객체가 없다.
		var transition: Node = root.get_node("SceneTransition")
		var deadline := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < deadline:
			await process_frame
			if (
					current_scene != null
					and current_scene.scene_file_path == "res://scenes/map/map_scene.tscn"
					and transition._overlay.modulate.a <= 0.0
			):
				break
		_check(
				current_scene != null
						and current_scene.scene_file_path == "res://scenes/map/map_scene.tscn",
				"지도 장면으로 바뀐다"
		)
	scene.queue_free()
	await process_frame
	await _check_recruit(rest_script, registry, team, game)
	_finish()


# 1막에서 늦게까지 혼자면 휴식처가 동료를 내준다. 엘리트 영입과 합쳐 한 번뿐이다.
func _check_recruit(rest_script: GDScript, registry: GDScript, team: Node, game: Node) -> void:
	print("[RestRecruit] 휴식처에서 동료 맞이하기")
	var states: Dictionary = game.get_script().GameState
	var floor_min: int = game.REST_RECRUIT_FLOOR
	game.start_run("napoleon", 1)
	var rest: Node = rest_script.new()
	var label: String = rest.tr("ui.rest.btn_recruit")
	var offered := func() -> bool: return rest._rest_choices(team).any(
			func(c): return c["label"] == label
	)
	game.current_floor = floor_min - 1
	_check(not offered.call(), "%d층 전에는 나오지 않는다" % floor_min)
	game.current_floor = floor_min
	_check(
			offered.call() and rest._rest_choices(team).size() == 4,
			"%d층부터 혼자면 나온다 (모두 4장)" % floor_min
	)
	game.current_act = 2
	_check(not offered.call(), "2막에서는 나오지 않는다")
	game.current_act = 1
	game.first_elite_recruit_done = true
	_check(not offered.call(), "이미 영입했으면 나오지 않는다")
	game.first_elite_recruit_done = false
	team.add_hero(registry.make_hero("cleopatra"))
	_check(not offered.call(), "동료가 있으면 나오지 않는다")
	rest.free()
	var prev := TranslationServer.get_locale()
	var missing: Array = []
	for loc in root.get_node("LocaleManager").get_script().get_script_constant_map()["LOCALES"]:
		TranslationServer.set_locale(loc)
		for key in ["ui.rest.btn_recruit", "ui.rest.recruit_tag"]:
			if TranslationServer.translate(key) == key:
				missing.append(loc + " " + key)
	TranslationServer.set_locale(prev)
	_check(missing.is_empty(), "모든 언어에 번역이 있다 (got %s)" % str(missing))

	game.start_run("napoleon", 1)
	var node: Resource = game.run_map.filter(
			func(n): return n.room_type == n.RoomType.REST and n.floor_num >= floor_min
	)[0]
	game.current_node_id = node.node_id
	game.current_floor = node.floor_num
	team.take_damage("napoleon", 20)
	var hp: int = team.get_current_hp("napoleon")
	var scene: Node = load("res://scenes/rest/rest_scene.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var button := _choice_button(scene, label)
	_check(button != null, "화면에 '%s' 카드가 있고 누를 수 있다" % label)
	if button == null:
		scene.queue_free()
		return
	button.pressed.emit()
	scene.queue_free()
	_check(
			game.current_state == states.HERO_RECRUIT
					and await _reach("hero_select/hero_select_scene"),
			"영입 화면으로 간다"
	)
	current_scene._on_hero_selected("yi_sun_sin")
	_check(team.heroes.size() == 2 and team.has_hero(
			"yi_sun_sin"
	) and team.get_current_hp("napoleon") == hp,
		"고른 영웅이 오고, 회복은 하지 않는다")
	_check(
			await _reach("map/map_scene") and game.available_node_ids == node.connections,
			"지도로 돌아와 다음 방으로 갈 수 있다"
	)
	_check(
			game.first_elite_recruit_done and not game.first_elite_recruit_pending,
			"이 런의 1막 영입은 끝났다"
	)
	# 이 표시가 저장되지 않아, 이어하기 뒤 첫 엘리트에서 한 명이 더 오던 적이 있다.
	var saved: Dictionary = game.to_dict()
	game.first_elite_recruit_done = false
	game.from_dict(saved)
	_check(game.first_elite_recruit_done, "이어하기 뒤에도 영입을 마친 것으로 남는다")


# 장면 전환(페이드까지)이 끝나기를 기다린다.
func _reach(scene_name: String) -> bool:
	var path := "res://scenes/%s.tscn" % scene_name
	var overlay: Control = root.get_node("SceneTransition")._overlay
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if (
				current_scene != null
				and current_scene.scene_file_path == path
				and overlay.modulate.a <= 0.0
		):
			return true
	return false


# 한글 음절(가~힣)이 들어 있는지.
func _has_hangul(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3:
			return true
	return false


# 선택지 카드 안의 제목 라벨로 그 카드의 버튼을 찾는다. 비활성 카드에는 버튼이 없다.
func _choice_button(scene: Node, label: String) -> Button:
	for lbl in scene.find_children("*", "Label", true, false):
		if lbl.text != label:
			continue
		var node: Node = lbl
		while node != null and not (node is Panel):
			node = node.get_parent()
		if node == null:
			return null
		for child in node.get_children():
			if child is Button:
				return child
	return null


func _finish() -> void:
	print("Rest revive: %d passed, %d failed" % [passed, failed])
	# 휴식처 음악·클릭음이 재생 중인 채로 끝나면 재생 객체가 종료 때 남는다.
	# 멈춘 재생은 오디오 서버가 다음 믹싱 때 놓으므로, 한 프레임이 아니라 잠깐 기다린다.
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)
