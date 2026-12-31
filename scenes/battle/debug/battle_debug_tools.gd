# scenes/battle/debug/battle_debug_tools.gd
# 디버그 빌드에서만 붙는 전투 단축키(Shift+글자)와 그 화면 표시.
extends Node

signal message_changed(text: String)

const ActorStage := preload("res://scenes/battle/board/actor_stage.gd")
const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const _MAX_ENEMIES := 6
const _SLOT_SIZE := Vector2(Layout.SLOT_W, Layout.SLOT_H)
# 병사 자리 눈금
const _CELL_COUNT := 6
const _CELL_SIZE := Vector2(111, 138)
const _CELL_PITCH := 115.0
const _HERO_BOX := Color(0.4, 0.85, 1.0)
const _ENEMY_BOX := Color(1.0, 0.4, 0.4)
const _SCENERY_BOX := Color(1.0, 0.85, 0.2)

var _board: BattleBoard
var _actors: ActorStage
var _badge := Label.new()
var _picking_hp_target := false
var _grid_visible := false
var _grid_nodes: Array[ColorRect] = []
var _soldier_hero := 0  # 다음 허수아비 병사를 받을 영웅의 차례
var _background_boxes: Node2D = null


func _init(board: BattleBoard, actors: ActorStage) -> void:
	_board = board
	_actors = actors
	_badge.position = Vector2(1500, 20)
	_badge.add_theme_font_size_override("font_size", 14)
	_badge.add_theme_color_override("font_color", Color.RED)
	_badge.visible = false
	board.stage.add_child(_badge)


# Shift+H 뒤의 영웅 클릭 → HP 설정. 적은 칸 단추가 받아 pick_enemy() 로 온다.
func _input(event: InputEvent) -> void:
	if not _picking_hp_target or not event is InputEventMouseButton:
		return
	if not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	for entry: Dictionary in _board.hero_slots:
		if entry["panel"].get_global_rect().has_point(event.global_position):
			_picking_hp_target = false
			message_changed.emit("")
			_open_hero_slot_hp_dialog(entry["hero_id"])
			get_viewport().set_input_as_handled()
			return


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or not event.shift_pressed:
		return
	match event.keycode:
		KEY_Q:
			BattleManager.debug_instant_win()
		KEY_I:
			BattleManager.debug_hero_invincible = not BattleManager.debug_hero_invincible
			_refresh_badge()
		KEY_E:
			DeckManager.debug_unlimited_energy = not DeckManager.debug_unlimited_energy
			_refresh_badge()
		KEY_D:
			_draw_card()
		KEY_H:
			_toggle_hp_picking()
		KEY_G:
			_grid_visible = not _grid_visible
			_refresh_grid()
			_refresh_badge()
		KEY_O:
			if BattleManager.debug_add_dummy_enemy(_MAX_ENEMIES):
				_actors.setup_enemies()
		KEY_S:
			_add_soldier()


## 적 칸을 눌렀다. HP 를 고칠 적을 고르는 중일 때만 반응한다.
func pick_enemy(index: int) -> void:
	if _picking_hp_target:
		_picking_hp_target = false
		_open_enemy_hp_dialog(index)


## 배경 물건과 캐릭터의 자리·z 를 상자로 보여 준다 (DebugManager 의 단축키).
func toggle_background_boxes() -> void:
	if is_instance_valid(_background_boxes):
		_background_boxes.queue_free()
		_background_boxes = null
		return
	_background_boxes = Node2D.new()
	_background_boxes.z_index = 5000
	_board.stage.add_child(_background_boxes)
	_box_scenery(_board.stage)
	for hero_id: String in _board.hero_chars:
		var hero := _board.unit_node(hero_id)
		if hero != null:
			_draw_box(hero, "HERO_%s" % hero_id, _HERO_BOX)
	for i in _board.enemy_chars.size():
		var enemy := _board.enemy_char(i)
		if enemy != null:
			_draw_box(enemy, "ENEMY_%d" % i, _ENEMY_BOX)


# 현재 차례 영웅에게 1장 draw (개체 차례 시스템). 차례 사이면 첫 영웅
func _draw_card() -> void:
	var hero_id: String = BattleManager.get_current_hero_id()
	if hero_id != "":
		DeckManager.draw_cards_h(hero_id, 1)
	else:
		DeckManager.draw_cards(1)


func _toggle_hp_picking() -> void:
	_picking_hp_target = not _picking_hp_target
	if _picking_hp_target:
		message_changed.emit("[DEBUG] 적 또는 영웅 슬롯을 클릭해 HP를 설정하세요 (다시 Shift+H 취소)")
	else:
		message_changed.emit("")


func _add_soldier() -> void:
	var living := TeamManager.get_living_heroes()
	if living.is_empty():
		return
	_soldier_hero %= living.size()
	BattleManager.debug_add_dummy_token(living[_soldier_hero].hero_id)
	_soldier_hero += 1


func _open_enemy_hp_dialog(index: int) -> void:
	var hp: int = BattleManager.get_enemy_hp(index)
	var title := "적[%d] HP 설정 (현재: %d)" % [index, hp]
	_open_hp_dialog(title, 320, hp, 2147483647, func(value: int) -> void:
		BattleManager.debug_set_enemy_hp(index, value)
		message_changed.emit("[DEBUG] 적[%d] HP → %d" % [index, value]))


func _open_hero_slot_hp_dialog(hero_id: String) -> void:
	var hp: int = TeamManager.get_current_hp(hero_id)
	var hero: Resource = TeamManager.get_hero(hero_id)
	var max_hp: int = hero.max_hp if hero else 9999
	var hero_name: String = tr(hero.hero_name) if hero else hero_id
	var title := "%s HP 설정 (현재: %d / %d)" % [hero_name, hp, max_hp]
	_open_hp_dialog(title, 340, hp, max_hp, func(value: int) -> void:
		_set_hero_hp(hero_id, value)
		message_changed.emit("[DEBUG] %s HP → %d" % [hero_name, value]))


func _open_hp_dialog(title: String, width: int, hp: int, max_hp: int, apply: Callable) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.add_cancel_button("취소")
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = max_hp
	spin.value = hp
	spin.step = 1
	dialog.add_child(spin)
	dialog.min_size = Vector2i(width, 100)
	dialog.confirmed.connect(func() -> void:
		apply.call(int(spin.value))
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	_board.stage.add_child(dialog)
	dialog.popup_centered()
	spin.get_line_edit().grab_focus()
	spin.get_line_edit().select_all()


func _set_hero_hp(hero_id: String, value: int) -> void:
	if value <= 0:
		if TeamManager.is_alive(hero_id):
			TeamManager.take_damage(hero_id, TeamManager.get_current_hp(hero_id))
	elif not TeamManager.is_alive(hero_id):
		TeamManager.revive(hero_id, value)
	else:
		TeamManager.set_hp(hero_id, value)


func _refresh_badge() -> void:
	var parts: Array[String] = []
	if BattleManager.debug_hero_invincible:
		parts.append("INV")
	if DeckManager.debug_unlimited_energy:
		parts.append("E∞")
	if _grid_visible:
		parts.append("GRID")
	_badge.visible = not parts.is_empty()
	_badge.text = "[DEBUG: " + ", ".join(parts) + "]"


func _refresh_grid() -> void:
	for node in _grid_nodes:
		node.queue_free()
	_grid_nodes.clear()
	if not _grid_visible:
		return
	for i in range(_board.hero_slots.size()):
		_outline(Rect2(_board.hero_slot_pos(i), _SLOT_SIZE), Color(0.3, 0.6, 1.0, 0.8))
	for i in range(_CELL_COUNT):
		var cell := Rect2(
				_board.soldier_area_pos() + Vector2(i * _CELL_PITCH, 0.0), _CELL_SIZE)
		_add_grid_rect(cell, Color(0.8, 0.8, 0.2, 0.12))
		_outline(cell, Color(0.9, 0.9, 0.3, 0.6))
	for i in range(_board.enemy_slots.size()):
		_outline(Rect2(_board.enemy_slot_pos(i), _SLOT_SIZE), Color(1.0, 0.3, 0.3, 0.8))


func _outline(rect: Rect2, color: Color) -> void:
	var across := Vector2(rect.size.x, 1.0)
	var down := Vector2(1.0, rect.size.y)
	_add_grid_rect(Rect2(rect.position, across), color)
	_add_grid_rect(Rect2(rect.position + Vector2(0.0, rect.size.y - 1.0), across), color)
	_add_grid_rect(Rect2(rect.position, down), color)
	_add_grid_rect(Rect2(rect.position + Vector2(rect.size.x - 1.0, 0.0), down), color)


func _add_grid_rect(rect: Rect2, color: Color) -> void:
	var node := ColorRect.new()
	node.color = color
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.stage.add_child(node)
	_grid_nodes.append(node)


# 배경 물건의 그림(먼 겹 안의 것까지)을 모두 찾아 상자를 친다. 무대의 직접 자식이면 앞쪽(FG)이다.
func _box_scenery(node: Node) -> void:
	for child in node.get_children():
		if child == _background_boxes:
			continue
		if child is Sprite2D and child.texture != null:
			var path: String = child.texture.resource_path
			if path.contains("backgrounds/objects") or path.contains("pixel/bg/"):
				_draw_box(child, "FG" if child.get_parent() == _board.stage else "BG", _SCENERY_BOX)
		_box_scenery(child)


func _draw_box(node: Node2D, label: String, color: Color) -> void:
	# 캐릭터는 그림 크기를 모르므로 발(position.y + 96)까지의 어림 상자
	var rect := Rect2(node.global_position - Vector2(60, 96), Vector2(120, 192))
	if node is Sprite2D:
		var local: Rect2 = node.get_rect()  # centered/offset 이 적용된 값
		rect = Rect2(node.global_position + local.position * node.scale, local.size * node.scale)
	var line := Line2D.new()
	line.points = PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y), rect.position,
	])
	line.default_color = color
	line.width = 2.0
	_background_boxes.add_child(line)
	var lbl := Label.new()
	lbl.text = "%s\nx=%d  pos.y=%d  z=%d  foot=%d" % [
		label, int(node.global_position.x), int(node.global_position.y), node.z_index,
		int(rect.end.y),
	]
	lbl.position = Vector2(rect.position.x, rect.position.y - 50)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	_background_boxes.add_child(lbl)
