extends SceneTree

# 카드 피해는 그 카드의 공격 연출이 맞는 순간에 들어간다. 함께 나오는 다른 연출(희생·강화)이 먼저 터져도 앞당겨지지 않는다.
#   bash tools/run_live_balance_checks.sh run_card_impact_sync
#   STSL_SYNC_PARTY=2 를 앞에 붙이면 나머지 영웅 셋. 하나에 3분쯤 걸리므로 둘을 동시에 돌린다.
# 12-28 트레일러에서 발견: 성녀의 화염은 피해 숫자가 뜬 뒤에 화염구가 날아갔다.

const SLACK := 0.2
var passed := 0
var failed := 0

var _beam_path := ""


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if ok:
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
	var bm: Node = root.get_node("BattleManager")
	var heroes := ["joan_of_arc", "napoleon", "yi_sun_sin"]
	if OS.get_environment("STSL_SYNC_PARTY") == "2":
		heroes = ["cleopatra", "genghis_khan", "musashi"]
	root.get_node("DebugManager")._start_pixel_pilot(["satyr", "ice_wolf", "snake"], heroes)
	for i in 900:
		await process_frame
		if (
				current_scene != null
				and current_scene.scene_file_path.ends_with("battle_scene.tscn")
				and current_scene._card_buttons.size() > 2
		):
			break
	await create_timer(0.5).timeout
	var clock := [0.0]
	process_frame.connect(func() -> void: clock[0] += root.get_process_delta_time())
	var hit := [-1.0]
	var landed := [-1.0]
	bm.enemy_damaged.connect(func(_i: int, _a: int, _d: String = "", _c: bool = false) -> void:
		if hit[0] < 0.0: hit[0] = clock[0])
	current_scene.child_entered_tree.connect(func(n: Node) -> void:
		if (
				n.get_script() != null
				and n.get_script().resource_path == _beam_path
				and n.has_signal("screen_effect")
		):
			n.screen_effect.connect(func() -> void:
				if landed[0] < 0.0: landed[0] = clock[0]))
	var last := [-1.0]
	bm.vfx_impact_resolved.connect(func() -> void: last[0] = clock[0])
	var settings: Node = root.get_node("GameSettings")
	for speed: float in [1.0, 1.5, 0.5]:
		settings.vfx_speed_multiplier = speed
		var tested := 0
		var blocks := 0
		for id: String in heroes:
			for card: Resource in _cards(id):
				var groups := {}
				for e: Resource in card.effects:
					groups[bm._effect_vfx_group(e)] = true
				groups.erase("none")
				if groups.size() < 2:
					continue  # 연출이 하나뿐이면 섞일 신호가 없다
				var dtype := ""
				for e: Resource in card.effects:
					if e.damage_type != "" and dtype == "":
						dtype = e.damage_type
				var beam: Dictionary = current_scene.effects.Catalog.BEAMS.get(dtype, {})
				var script: GDScript = beam.get("script")
				_beam_path = script.resource_path if script != null else ""
				for i in 3:
					bm._enemy_hp[i] = 9999
				for h: String in heroes:
					root.get_node("TeamManager")._hero_hp[h] = 100
				hit[0] = -1.0
				landed[0] = -1.0
				last[0] = -1.0
				var from: float = clock[0]
				var finished := [-1.0]
				_apply(bm, card, id, func() -> void: finished[0] = clock[0])
				# 늦게 끝난 카드의 남은 연출이 다음 카드에 섞이지 않게
				while (
						clock[0] - from < 4.0
						and (
								finished[0] < 0.0
								or clock[0] - from < 1.6
								or clock[0] - finished[0] < 0.6
						)
				):
					await process_frame
				var label := "%s (속도 %.1f)" % [tr(card.card_name), speed]
				if hit[0] >= 0.0 and landed[0] >= 0.0:
					tested += 1
					_check(
							absf(hit[0] - landed[0]) <= SLACK,
							"%s: 피해 %.2f초, 명중 %.2f초" % [label, hit[0] - from, landed[0] - from]
					)
				# 모든 효과가 마지막 연출이 터질 때까지는 들어가야 한다.
				if last[0] >= 0.0:
					blocks += 1
					_check(
							finished[0] >= 0.0 and finished[0] - last[0] <= SLACK,
							"%s: 효과 끝 %.2f초, 마지막 연출 %.2f초" % [
								label,
								finished[0] - from,
								last[0] - from,
							]
					)
		_check(
				tested >= 3 and blocks >= tested,
				"속도 %.1f에서 살펴본 카드 %d장(공격 %d장)" % [speed, blocks, tested]
		)
	print("Card impact sync: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)


func _cards(id: String) -> Array:
	return load("res://resources/card_catalog.gd").get_all_cards().filter(
			func(c: Resource) -> bool: return c.owner_id == id
	)


func _apply(bm: Node, card: Resource, id: String, done: Callable) -> void:
	await bm._apply_card_effects(card, 0, id)
	done.call()
