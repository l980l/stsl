extends SceneTree

# 카드 피해는 그 카드의 공격 연출이 맞는 순간에 들어간다. 함께 나오는 다른 연출(희생·강화)이 먼저 터져도 앞당겨지지 않는다.
#   bash tools/run_live_balance_checks.sh run_card_impact_sync
# 12-28 트레일러에서 발견: 성녀의 화염은 피해 숫자가 뜬 뒤에 화염구가 날아갔다.

const SLACK := 0.2
var passed := 0
var failed := 0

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
	root.get_node("DebugManager")._start_pixel_pilot(["satyr", "ice_wolf", "snake"], heroes)
	for i in 900:
		await process_frame
		if current_scene != null and current_scene.scene_file_path.ends_with("battle_scene.tscn") and current_scene._card_buttons.size() > 2:
			break
	await create_timer(0.5).timeout
	var clock := [0.0]
	process_frame.connect(func() -> void: clock[0] += root.get_process_delta_time())
	var hit := [-1.0]
	var landed := [-1.0]
	bm.enemy_damaged.connect(func(_i: int, _a: int, _d: String = "", _c: bool = false) -> void:
		if hit[0] < 0.0: hit[0] = clock[0])
	current_scene.child_entered_tree.connect(func(n: Node) -> void:
		if n.get_script() != null and n.get_script().resource_path == _beam_path and n.has_signal("screen_effect"):
			n.screen_effect.connect(func() -> void:
				if landed[0] < 0.0: landed[0] = clock[0]))
	var tested := 0
	for id: String in heroes:
		for card: Resource in _cards(id):
			var groups := {}
			var dtype := ""
			for e: Resource in card.effects:
				var g: String = bm._effect_vfx_group(e)
				if g != "none":
					groups[g] = true
				if g == "attack" and dtype == "":
					dtype = e.damage_type
			if not groups.has("attack") or bm._effect_vfx_group(card.effects[0]) in ["attack", "none"]:
				continue  # 공격보다 먼저 뜨는 연출이 있는 카드만
			_beam_path = current_scene._caster_beam_script(dtype).resource_path if current_scene._caster_beam_script(dtype) != null else ""
			if _beam_path == "":
				continue
			for i in 3:
				bm._enemy_hp[i] = 9999
			hit[0] = -1.0
			landed[0] = -1.0
			bm._apply_card_effects(card, 0, id)
			var from: float = clock[0]
			while clock[0] - from < 4.0 and (hit[0] < 0.0 or landed[0] < 0.0):
				await process_frame
			if hit[0] < 0.0:
				continue  # 조건이 맞아야 피해를 주는 카드
			tested += 1
			_check(landed[0] >= 0.0 and absf(hit[0] - landed[0]) <= SLACK, "%s: 피해 %.2f초, 명중 %.2f초" % [tr(card.card_name), hit[0] - from, landed[0] - from])
			await create_timer(0.8).timeout
			root.get_node("TeamManager")._hero_hp[id] = 100
	_check(tested >= 1, "살펴본 카드 %d장" % tested)
	print("Card impact sync: %d passed, %d failed" % [passed, failed])
	for player in root.get_node("AudioManager").find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	quit(1 if failed else 0)

var _beam_path := ""

func _cards(id: String) -> Array:
	return load("res://resources/card_catalog.gd").get_all_cards().filter(func(c: Resource) -> bool: return c.owner_id == id)
