extends SceneTree

var passed := 0
var failed := 0
var bm
var dm
var tm
var gm


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + message)


func _run() -> void:
	var sm: Node = root.get_node("SaveManager")
	if not ProjectSettings.globalize_path(sm.SAVE_PATH).get_base_dir().get_file().begins_with(
			"STSL-tutorial-validation-"
	):
		printerr("Use an isolated STSL-tutorial-validation-* project.")
		quit(2)
		return
	bm = root.get_node("BattleManager")
	dm = root.get_node("DeckManager")
	tm = root.get_node("TeamManager")
	gm = root.get_node("GameManager")
	gm.reset()
	tm.clear()
	dm.clear()
	for id in ["musashi", "yi_sun_sin", "napoleon"]:
		tm.add_hero(gm._make_hero_by_id(id))
		for card in load("res://resources/card_catalog.gd")._HERO_CARDS[id].starter_deck():
			dm.add_card_to_deck(card)
	var enemy: Variant = load("res://resources/enemy_resource.gd").new()
	enemy.max_hp = 5000
	enemy.speed = 1
	enemy.signatures_enabled = false
	enemy.character_scene = load("res://characters/enemies/enemy_placeholder.tscn")
	var intent: Variant = load("res://resources/intent_resource.gd").new()
	intent.action_type = 3
	enemy.intent_pattern = [intent]
	gm.pending_enemies = [enemy]
	Engine.time_scale = 8.0
	change_scene_to_file("res://scenes/battle/battle_scene.tscn")
	var deadline := Time.get_ticks_msec() + 15000
	while not bm.is_player_turn and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(bm.is_player_turn, "real battle starts an owner turn")
	var scene: Variant = current_scene
	var original_locale := TranslationServer.get_locale()
	for locale in ["ko", "en"]:
		TranslationServer.set_locale(locale)
		var badge: Control = scene.panels.statuses.make(
				"duel_lock", 3, {"duel_lock_owner": "musashi"}
		)
		var tooltip: String = badge.get_meta("_sacred_tip", "")
		_check(
				tooltip.contains("50%") and tooltip.contains("3"),
				"duel badge damage and remaining turns (" + locale + ")"
		)
		_check(
				tooltip.contains(tr("hero.musashi.name")),
				"duel badge identifies its caster (" + locale + ")"
		)
		badge.free()
	TranslationServer.set_locale(original_locale)
	var cards: Dictionary = {}
	for card in load("res://resources/card_catalog.gd").get_all_cards():
		cards[card.card_name] = card
	var frame := "modern"
	bm._current_actor_id = "hero:musashi"
	var meditation: Variant = cards["card.musashi.meditation.name"].duplicate(true)
	var sword: Variant = cards["card.musashi.void_sword.name"].duplicate(true)
	dm._heroes["musashi"]["hand"] = [meditation, sword]
	dm.set_energy_h("musashi", 3)
	scene.hand.refresh()
	await process_frame
	bm.turn_interval = 0.0
	_check(bm.play_card(meditation, -1), frame + " meditation playable")
	while not bm.is_discard_pick_optional():
		await process_frame
	_check(
			scene.pick.in_progress and scene.pick.owner_id == "musashi",
			frame + " optional own-hand selector opens"
	)
	_check(scene.pick.overlay != null, frame + " skip overlay present")
	scene.pick.skip()
	_check(
			dm.get_hand("musashi").has(sword) and bm._pending_discard_pick.is_empty(),
			frame + " actual skip handler preserves sword"
	)
	dm.reserve_cost_reduction("musashi", 1, 1, true)
	scene.hand.refresh()
	await process_frame
	var button: Variant = scene._card_buttons[0]
	_check(button.get_node("CostLabel").text == "0", "modern displays effective discounted cost")
	_check(
			scene.drag.CardTargeting.target_type(
					cards["card.yi_sun_sin.bloody_battle.name"], scene.board
			) == "enemy_ally",
			"bloodbattle requests enemy then ally"
	)
	_check(
			scene.drag.CardTargeting.target_type(
					cards["card.joan_of_arc.shield_prayer.name"], scene.board
			) == "ally",
			"prayer targets living ally"
	)
	_check(
			scene.drag.CardTargeting.target_type(
					cards["card.genghis_khan.horde_volley.name"], scene.board
			) == "none",
			"area volley does not require a single target"
	)
	_check(
			scene.drag.CardTargeting.is_counter(cards["card.counter.name"]),
			"counter retains charge highlight classification"
	)
	await _check_ally_step(
			scene, bm, dm, cards["card.yi_sun_sin.bloody_battle.name"].duplicate(true)
	)
	bm.is_battle_active = false
	current_scene.queue_free()
	await process_frame
	await process_frame
	for child in root.get_node("AudioManager").get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
		elif child is Timer:
			child.stop()
	await create_timer(0.1, true, false, true).timeout
	await process_frame
	print("Card revision UI: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


# 혈전 — 적에게 놓은 뒤 창 없이 아군을 바로 클릭한다. 클릭은 실제 입력으로 넣는다.
func _check_ally_step(scene: Node, bm: Node, dm: Node, card: Resource) -> void:
	var tm: Node = root.get_node("TeamManager")
	var ids: Array = tm.heroes.map(func(h: Resource) -> String: return h.hero_id)
	var owner_id: String = ids[0]
	var ally_id: String = ids[1]
	card.owner_id = owner_id
	bm._current_actor_id = "hero:" + owner_id
	bm.is_player_turn = true
	scene.camera.zoom_out()
	scene.sidebar.close()
	await create_timer(4.0).timeout
	var give := func() -> void:
		dm._heroes[owner_id]["hand"] = [card]
		dm.set_energy_h(owner_id, 3)
		scene.hand.refresh()
	var center := func(entry: Dictionary) -> Vector2:
		return entry["panel"].get_global_rect().get_center()
	var enemy_pos: Vector2 = center.call(scene._enemy_nodes[0])
	var ally_entry: Dictionary = scene._hero_nodes.filter(
			func(e: Dictionary) -> bool: return e["hero_id"] == ally_id
	)[0]
	var drop := func() -> void:
		scene.drag.on_drag_started(card, Vector2(960, 950))
		scene.drag.on_drag_released(card, enemy_pos)
	var press := func(pos: Vector2, button: MouseButton) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = true
		ev.position = pos
		ev.global_position = pos
		root.push_input(ev, true)
	give.call()
	_check(not scene.drag.CardTargeting.needs_ally_step(card), "본인 체력이 절반보다 많으면(회복 없음) 아군을 묻지 않는다")
	tm._hero_hp[owner_id] = int(tm.get_hero(owner_id).max_hp * 0.4)
	tm._hero_hp[ally_id] = int(tm.get_hero(ally_id).max_hp * 0.4)
	var ally_hp: int = tm.get_current_hp(ally_id)
	drop.call()
	_check(
			scene.drag.ally_step_enemy == 0 and dm.get_hand(owner_id).has(card),
			"적에게 놓으면 아군 고르기로 넘어가고 카드는 손에 남는다"
	)
	_check(not scene.get_children().any(func(n: Node) -> bool: return n is Window), "선택 창이 뜨지 않는다")
	_check(
			scene.drag.cursor_for(center.call(ally_entry)) == "ally"
					and scene.drag.cursor_for(enemy_pos) == "denied",
			"아군 위에서만 고를 수 있다고 보인다"
	)
	for case in [
		["우클릭", center.call(ally_entry), MOUSE_BUTTON_RIGHT],
		["빈 곳 클릭", Vector2(960, 200), MOUSE_BUTTON_LEFT],
	]:
		if scene.drag.ally_step_enemy < 0:
			drop.call()
		press.call(case[1], case[2])
		_check(scene.drag.ally_step_enemy < 0 and scene.drag.card == null and dm.get_hand(
				owner_id
		).has(card) and dm.get_energy(owner_id) == 3,
			"%s — 취소되고 손패와 에너지가 그대로다" % case[0])
	drop.call()
	press.call(center.call(ally_entry), MOUSE_BUTTON_LEFT)
	_check(
			scene.drag.ally_step_enemy < 0 and not dm.get_hand(owner_id).has(card),
			"아군을 클릭하면 카드를 쓴다"
	)
	var deadline := Time.get_ticks_msec() + 8000
	while tm.get_current_hp(ally_id) == ally_hp and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(
			tm.get_current_hp(ally_id) > ally_hp,
			"고른 아군이 회복된다 (%d → %d)" % [ally_hp, tm.get_current_hp(ally_id)]
	)
