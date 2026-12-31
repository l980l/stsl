# scenes/battle/board/actor_stage.gd
# 영웅과 적을 무대에 세운다: 칸을 만들고, 캐릭터와 그림자를 놓고, 앞뒤 순서를 맞춘다.
extends RefCounted

signal enemy_pressed(index: int)

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const GroundShadow := preload("res://scenes/battle/board/ground_shadow.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const SignatureBadge := preload("res://scenes/battle/chips/signature_badge.gd")
const UnitPanels := preload("res://scenes/battle/board/unit_panels.gd")
const UnitSlot := preload("res://scenes/battle/board/unit_slot.gd")
const _HERO_SLOTS := 3
const _MAX_ENEMY_COUNT := 6
const _HERO_SCALE := Vector2(1.44, 2.4)
const _ENEMY_SCALE := Vector2(-1.44, 2.4)  # 적은 왼쪽을 본다
const _CHAR_AT := Vector2(Layout.SLOT_W / 2.0, 174.0)
const _SHADOW_AT := Vector2(Layout.SLOT_W / 2.0, Layout.SLOT_H - 4.0)
const _SHADOW_RADIUS := Vector2(90.0, 16.0)

var _board: BattleBoard
var _panels: UnitPanels
var _slots: UnitSlot


func _init(board: BattleBoard, panels: UnitPanels) -> void:
	_board = board
	_panels = panels
	_slots = UnitSlot.new(board)


## 영웅 칸 셋은 늘 있고, 파티에 없는 자리는 숨겨 둔다.
func build_hero_slots() -> void:
	for i in range(_HERO_SLOTS):
		_board.hero_slots.append(_slots.make_hero(i))


func setup_heroes() -> void:
	var heroes: Array = TeamManager.heroes
	for i in range(mini(heroes.size(), _HERO_SLOTS)):
		var hero: Resource = heroes[i]
		var entry: Dictionary = _board.hero_slots[i]
		UnitSlot.set_shown(entry, true)
		entry["hero_id"] = hero.hero_id
		fit_hero_name(entry)
		if hero.character_scene != null:
			var node := _place_character(hero.character_scene, _board.hero_slot_pos(i), _HERO_SCALE)
			_board.hero_chars[hero.hero_id] = node
			UnitSlot.fit_to_art(entry, node)
			if not TeamManager.is_alive(hero.hero_id):
				node.show_dead()
				GroundShadow.fade_out(node)
		_board.hero_status_boxes[hero.hero_id] = entry["status_box"]
		_panels.update_hero(hero.hero_id)
	apply_ui_z()


## 적 칸을 모두 새로 만든다. 디버그 허수아비를 더할 때 다시 불린다.
func setup_enemies() -> void:
	_clear_enemies()
	var index := 0
	while index < _MAX_ENEMY_COUNT and BattleManager.get_enemy(index) != null:
		# 도감 — 전투 조우 기록
		var enemy_name: String = BattleManager.get_enemy(index).enemy_name
		if enemy_name != "":
			ProgressManager.discover_monster(enemy_name)
		add_enemy(index)
		index += 1


## 적 하나를 세운다. 전투 시작과 전투 중 소환이 같이 쓴다.
func add_enemy(index: int) -> void:
	var enemy: Resource = BattleManager.get_enemy(index)
	if enemy == null:
		return
	var entry := _slots.make_enemy(index)
	entry["btn"].pressed.connect(enemy_pressed.emit.bind(index))
	_board.enemy_slots.append(entry)
	_board.enemy_chars.append(null)
	_board.enemy_status_boxes.append(entry["status_box"])
	entry["panel"].visible = true
	entry["btn"].visible = true
	entry["name_lbl"].text = tr(enemy.enemy_name)
	# layout_mode=0 에서 add_child 후 size 가 minimum_size 로 덮어써질 수 있어 폭을 직접 준다
	LabelUtils.fit_text(
			entry["name_lbl"], SacredTheme.FS_TEXT, SacredTheme.FS_SMALL, UnitSlot.BAR_W)
	var badge := SignatureBadge.attach(_board.stage, entry["panel"], enemy)
	entry["sig_icon"] = badge
	if badge != null:
		entry["base_positions"]["sig_icon"] = badge.position
		entry["name_lbl"].set_meta("dot_avoid", badge)
	_board.enemy_chars[index] = _place_enemy(enemy, entry, _board.enemy_slot_pos(index))
	apply_ui_z()
	_panels.update_enemy(index)


## 무대의 직접 자식인 화면 UI 를 이펙트 위로 올리고(캐릭터 안 Body 는 건드리지 않는다),
## 캐릭터에 딸린 UI 는 자기 높이로 되돌린다.
func apply_ui_z() -> void:
	for child in _board.stage.get_children():
		if child is Control:
			child.z_index = Layout.Z_UI
	for entry: Dictionary in _board.hero_slots + _board.enemy_slots:
		UnitSlot.apply_z(entry)


func fit_hero_name(entry: Dictionary) -> void:
	entry["name_lbl"].text = tr(TeamManager.get_hero(entry["hero_id"]).hero_name)
	LabelUtils.fit_text(entry["name_lbl"], 16, SacredTheme.FS_SMALL, UnitSlot.BAR_W)


## 언어가 바뀌면 이름을 다시 쓴다.
func refresh_names() -> void:
	for i in _board.enemy_slots.size():
		_board.enemy_slots[i]["name_lbl"].text = tr(BattleManager.get_enemy(i).enemy_name)
	for entry: Dictionary in _board.hero_slots:
		if TeamManager.get_hero(entry["hero_id"]) != null:
			fit_hero_name(entry)


## 픽셀 그림과 옛 일러스트를 그 자리에서 바꾼다 (디버그 Shift+J).
func refresh_art() -> void:
	for entry: Dictionary in _board.hero_slots:
		var hero_id: String = entry["hero_id"]
		_refresh_character(_board.hero_chars.get(hero_id), entry, TeamManager.is_alive(hero_id))
	for i in _board.enemy_slots.size():
		var entry: Dictionary = _board.enemy_slots[i]
		_refresh_character(_board.enemy_chars[i], entry, BattleManager.is_enemy_alive(i))
		_panels.update_enemy(i)
		var enemy: Resource = BattleManager.get_enemy(i)
		if is_instance_valid(entry["sig_icon"]) and enemy != null:
			SignatureBadge.redraw(entry["sig_icon"], enemy.mythology)


func _clear_enemies() -> void:
	for node: Node2D in _board.enemy_chars:
		node.queue_free()
	for entry: Dictionary in _board.enemy_slots:
		entry["btn"].queue_free()
		for key: String in entry["base_positions"]:
			entry[key].queue_free()
	_board.enemy_chars.clear()
	_board.enemy_slots.clear()
	_board.enemy_status_boxes.clear()


func _refresh_character(node: Variant, entry: Dictionary, alive: bool) -> void:
	if not is_instance_valid(node) or not node.has_method("refresh_art"):
		return
	node.refresh_art()
	UnitSlot.fit_to_art(entry, node)
	if not alive:
		node.play_pixel("death")


func _place_enemy(enemy: Resource, entry: Dictionary, slot_pos: Vector2) -> Node2D:
	if enemy.character_scene == null:
		var fallback := _make_fallback(slot_pos)
		_board.stage.add_child(fallback)
		return fallback
	var node := _place_character(enemy.character_scene, slot_pos, _ENEMY_SCALE)
	# 이름을 받으면 일러스트를 읽는다. _ready 뒤라야 한다.
	if node.has_method("set_enemy_id"):
		node.set_enemy_id(enemy.art_id if enemy.art_id != "" else enemy.enemy_name)
	UnitSlot.fit_to_art(entry, node)
	return node


# 발 위치(= 칸 아랫변) 기준 z_index — fg sprite 와 같은 규칙.
# 그림자는 캐릭터보다 하나 아래에 두고, 쓰러질 때 지우도록 메타에 적어 둔다.
func _place_character(scene: PackedScene, slot_pos: Vector2, char_scale: Vector2) -> Node2D:
	var node: Node2D = scene.instantiate()
	node.position = slot_pos + _CHAR_AT
	node.scale = char_scale
	node.z_index = int(slot_pos.y + Layout.SLOT_H)
	var shadow := GroundShadow.add(
			_board.stage, slot_pos + _SHADOW_AT, _SHADOW_RADIUS, 0.45, node.z_index - 1)
	_board.stage.add_child(node)
	node.set_meta("ground_shadow", shadow)
	return node


# VFX, hit feedback and death animations share a Node2D character contract.
# Preserve the fallback rectangle's visual placement inside that contract.
func _make_fallback(slot_pos: Vector2) -> Node2D:
	var character := Node2D.new()
	character.position = slot_pos + Vector2(Layout.SLOT_W / 2.0 - 30.0, 40.0)
	character.z_index = int(slot_pos.y + Layout.SLOT_H)
	var body := ColorRect.new()
	body.color = Color(0.45, 0.45, 0.5, 0.6)
	body.size = Vector2(60, 120)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	character.add_child(body)
	return character
