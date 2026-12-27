extends SceneTree

# Rendered captures of the main text-heavy screens for before/after readability
# review. Run through tools/run_live_balance_checks.sh --rendered so user:// is
# isolated. Not a pass/fail layout test: it only records what is on screen.
const SCENES := [
	["main_menu", "res://scenes/main_menu/main_menu_scene.tscn"],
	["tutorial_select", "res://scenes/tutorial/tutorial_select_scene.tscn"],
	["hero_select", "res://scenes/hero_select/hero_select_scene.tscn"],
	["chapter_select", "res://scenes/chapter_select/chapter_select_scene.tscn"],
	["map", "res://scenes/map/map_scene.tscn"],
	["shop", "res://scenes/shop/shop_scene.tscn"],
	["rest", "res://scenes/rest/rest_scene.tscn"],
	["event", "res://scenes/event/event_scene.tscn"],
	["card_pick", "res://scenes/card_pick/card_pick_scene.tscn"],
	["card_upgrade", "res://scenes/card_upgrade/card_upgrade_scene.tscn"],
	["chapter_clear", "res://scenes/chapter_clear/chapter_clear_scene.tscn"],
	["game_over", "res://scenes/game_over/game_over_scene.tscn"],
	["codex", "res://scenes/ui/codex_scene.tscn"],
]

var gm: Node

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var out := _output()
	gm = root.get_node("GameManager")
	# 게임처럼 LocaleManager로 바꿔야 SacredTheme이 그 언어의 글꼴로 바꾼다.
	# TranslationServer만 바꾸면 문구만 바뀌고 글꼴은 처음 언어(한국어) 그대로 찍힌다.
	var locale := OS.get_environment("STSL_CAPTURE_LOCALE") if OS.get_environment("STSL_CAPTURE_LOCALE") != "" else "ko"
	root.get_node("LocaleManager").set_locale(locale)
	gm.start_run("napoleon", 1)
	# Skip the one-shot story overlays so the map itself is captured.
	gm._awakening_shown_run = true
	gm._realm_intro_act = gm.current_act
	for entry in SCENES:
		_prepare(entry[0])
		change_scene_to_file(entry[1])
		await _settle(90)
		await _shot(out, entry[0])
		await _overlays(out, entry[0])
	gm.start_tutorial("first_battle")
	await _settle(240)
	await _shot(out, "battle")
	await _battle_extras(out)
	print("UI text captures written to %s" % ProjectSettings.globalize_path(out))
	quit(0)

# Scenes that bounce back to the map without pending run state.
func _prepare(id: String) -> void:
	match id:
		"event":
			gm.pending_event = gm._get_random_event()
		"card_pick":
			gm.card_rewards = gm._generate_card_rewards()
		"game_over":
			gm.run_won = false

func _overlays(out: String, id: String) -> void:
	match id:
		"main_menu":
			current_scene._on_credits()
			await _settle(30)
			await _shot(out, "credits")
		"map":
			var settings: Node = load("res://scenes/ui/settings_overlay.tscn").instantiate()
			current_scene.add_child(settings)
			settings.open()
			await _settle(30)
			await _shot(out, "settings")
			settings.queue_free()
		"rest":
			current_scene._show_upgrade_panel()
			await _settle(60)
			await _shot(out, "rest_upgrade")
			current_scene._hide_upgrade_panel()
			await _rest_revive(out)
		"card_upgrade":
			await _upgrade_hover(out, "card_upgrade_hover")

# 동료가 쓰러진 휴식처: 1명(카드 4장)과 2명(5장). 찍은 뒤 팀을 처음 상태로 되돌린다.
func _rest_revive(out: String) -> void:
	var team: Node = root.get_node("TeamManager")
	var registry: GDScript = load("res://resources/heroes/hero_registry.gd")
	var added: Array = []
	for id in ["cleopatra", "yi_sun_sin"]:
		var hero: Resource = registry.make_hero(id)
		team.add_hero(hero)
		added.append(hero)
		team.take_damage(id, 9999)
		change_scene_to_file("res://scenes/rest/rest_scene.tscn")
		await _settle(90)
		await _shot(out, "rest_revive_%d" % added.size())
	for hero in added:
		team.heroes.erase(hero)
		team._hero_hp.erase(hero.hero_id)
		team._hero_alive.erase(hero.hero_id)

# 첫 카드에 마우스를 올린 상태(빛 효과 + 강화 전후 미리보기)를 찍는다.
func _upgrade_hover(out: String, id: String) -> void:
	var grid: Node = current_scene.find_children("*", "GridContainer", true, false)[0]
	var node: Control = grid.get_child(0)
	node.card_hovered.emit(node._card_res)
	await _settle(30)
	await _shot(out, id)

func _battle_extras(out: String) -> void:
	var bm := root.get_node("BattleManager")
	var scene: Node = current_scene
	var hid: String = bm.get_current_hero_id()
	# 행동 순서 칩: 마우스를 올렸을 때의 이름 툴팁, 일러스트가 없을 때의 이니셜 대체 표시.
	var sacred: Node = root.get_node("SacredTheme")
	sacred._on_tip_enter(scene._turn_queue_slots[1]["root"])
	await _settle(20)
	await _shot(out, "battle_queue_tooltip")
	sacred._on_tip_exit()
	var cached: Dictionary = scene._turn_queue_faces.duplicate()
	for path in scene._turn_queue_faces.keys():
		scene._turn_queue_faces[path] = null
	scene._refresh_turn_queue_widget()
	await _settle(5)
	await _shot(out, "battle_queue_initials")
	scene._turn_queue_faces = cached
	scene._refresh_turn_queue_widget()
	# Status badges, block and enemy debuffs as they would appear mid-fight.
	for s in [["strength", 2], ["weak", 1]]:
		bm._apply_status_to_hero(hid, s[0], s[1])
	bm._gain_block(hid, 12)
	for s in [["poison", 4], ["vulnerable", 2], ["weak", 1]]:
		bm._apply_status_to_enemy(0, s[0], s[1])
	# 상태 이름 popup 은 1초 남짓 떠오르며 사라진다. 아직 선명할 때 한 장 더 찍는다.
	await _settle(10)
	await _shot(out, "battle_status_popup")
	await _settle(50)
	await _shot(out, "battle_status")
	scene._show_deck_viewer_in_battle()
	await _settle(30)
	await _shot(out, "battle_deck")

func _settle(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(out: String, id: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if id.begins_with("battle_queue_"):
		# 왼쪽 위 행동 순서 칩 주변만 2배로 저장한다.
		var crop := image.get_region(Rect2i(0, 0, 480, 160))
		crop.resize(960, 320, Image.INTERPOLATE_NEAREST)
		crop.save_png(out.path_join(id + ".png"))
		return
	image.save_png(out.path_join(id + ".png"))
	if id == "battle":
		# Turn-queue chips (top-left) at 2× for close inspection.
		var queue := image.get_region(Rect2i(0, 0, 340, 80))
		queue.resize(680, 160, Image.INTERPOLATE_NEAREST)
		queue.save_png(out.path_join("battle_queue.png"))

func _output() -> String:
	var directory := OS.get_environment("STSL_UI_CAPTURE_OUTPUT")
	if directory == "":
		directory = "user://ui-text-captures"
	DirAccess.make_dir_recursive_absolute(directory)
	return directory
