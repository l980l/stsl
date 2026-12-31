extends SceneTree

const CARD := preload("res://scenes/card/card_scene_v2.tscn")
const SCRIPT := preload("res://scenes/card/card_scene_v2.gd")
var _checks := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failed += 1
		printerr("FAIL: ", label)


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").get_base_dir().get_file().begins_with(
			"STSL-campaign-bot-"
	):
		quit(2)
		return
	var card: Variant = CARD.instantiate()
	root.add_child(card)
	await process_frame
	var before: PackedByteArray = card._cost_bg.texture.get_image().get_data()
	var texture: Variant = card._cost_bg.texture
	var style: Variant = card._frame.get_theme_stylebox("panel")
	card._cost = 3
	card._desc = "Updated description"
	card.refresh()
	_check(
			card._cost_label.text == "3" and card._desc_label.text == "Updated description",
			"dynamic text"
	)
	_check(card._cost_bg.texture.get_image().get_data() == before, "unchanged ornament pixels")
	_check(
			card._cost_bg.texture == texture and card._frame.get_theme_stylebox("panel") == style,
			"refresh reuses decoration"
	)
	var second: Variant = CARD.instantiate()
	root.add_child(second)
	_check(second._cost_bg.texture == texture, "instances share immutable ornament")
	second.queue_free()
	var old_gem: PackedByteArray = card._gem_tr.texture.get_image().get_data()
	card._rarity_key = "rare"
	card.refresh()
	_check(card._gem_tr.texture.get_image().get_data() != old_gem, "rarity invalidation")
	card._hero_key = "cleopatra"
	card.refresh()
	_check(card._cost_bg.texture.get_image().get_data() != before, "hero invalidation")
	# Every supported palette/rarity must retain the original generator's pixels.
	for hero in SCRIPT._HERO_PALETTES:
		for rarity in SCRIPT._GEM_COLORS:
			card._hero_key = hero
			card._rarity_key = rarity
			card.refresh()
			var frame: Color = SCRIPT._HERO_PALETTES[hero].frame
			var gem: Dictionary = SCRIPT._GEM_COLORS[rarity]
			var expected: Variant = card._make_circle_texture(
					gem.hi, gem.mid, gem.lo, frame, 0.08, 64, 0.65
			)
			_check(
					card._gem_tr.texture.get_image().get_data() == expected.get_image().get_data(),
					"gem pixels " + hero + rarity
			)
	card.queue_free()
	await process_frame
	var bm: Node = root.get_node("BattleManager")
	var dm: Node = root.get_node("DeckManager")
	var hand_script: GDScript = load("res://scenes/battle/hand/hand_view.gd")
	var stage := Node2D.new()
	var board: Variant = hand_script.BattleBoard.new(stage)
	board.ui_layer = CanvasLayer.new()
	root.add_child(board.ui_layer)
	var readout: Variant = hand_script.CardReadoutPanel.new()
	var hand_view: Variant = hand_script.new(board, readout)
	var starter: Array = load("res://resources/cards/cards_cleopatra.gd").starter_deck()
	bm._current_actor_id = "hero:cleopatra"
	dm._heroes["cleopatra"] = {"hand": [starter[0], starter[1]], "energy": 3,
		"pending_all_cost_zero": false, "pending_cost_reduction": 0}
	hand_view.refresh()
	var first: Variant = hand_view.cards[0]
	hand_view.refresh()
	_check(
			hand_view.cards[0] == first and first._owner_dead,
			"same hand preserves nodes and reapplies gating"
	)
	dm._heroes["cleopatra"].pending_all_cost_zero = true
	hand_view.refresh()
	_check(
			hand_view.cards[0] == first and first._cost_label.text == "0",
			"same hand updates effective cost"
	)
	hand_view.refresh(true)
	_check(
			hand_view.cards[0] != first and hand_view.cards[0].get_script() == SCRIPT,
			"forced refresh rebuilds card nodes"
	)
	first = hand_view.cards[0]
	dm._heroes["cleopatra"].hand.reverse()
	hand_view.refresh()
	_check(
			hand_view.cards[0] != first and hand_view.cards[0].get_meta("_card_res") == starter[1],
			"reordered hand rebuilds"
	)
	bm._current_actor_id = "enemy:0"
	hand_view.refresh()
	_check(hand_view.cards.is_empty(), "enemy turn clears hand")
	board.ui_layer.queue_free()
	hand_view.free()
	readout.free()
	stage.free()
	await process_frame
	texture = null
	style = null
	SCRIPT.release_cached_textures()
	for shape in range(Input.CURSOR_ARROW, Input.CURSOR_HELP + 1):
		Input.set_custom_mouse_cursor(null, shape)
	var theme: Node = root.get_node_or_null("SacredTheme")
	if theme:
		theme._cursor_textures_cache.clear()
		theme._cursor_hotspots_cache.clear()
	await process_frame
	print("Card refresh regression: ", _checks, " checks, ", _failed, " failures")
	quit(0 if _failed == 0 else 1)
