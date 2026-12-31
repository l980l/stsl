# scenes/battle/board/unit_panels.gd
# 전투 상태를 읽어 영웅·적 칸(HP, 방어도, 의도, 상태 줄)을 다시 그린다.
extends RefCounted

signal hero_changed(hero_id: String)

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const IntentChips := preload("res://scenes/battle/chips/intent_chips.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const StatusChips := preload("res://scenes/battle/chips/status_chips.gd")
const _SIG_ICON_LEFT := 196.0  # 신화 문양(칸 안 x 202~234) 왼쪽에서 행동 칩이 멈추는 자리
const _DEAD_HERO := Color(0.4, 0.4, 0.4)
const _DEAD_ENEMY := Color(0.3, 0.3, 0.3)
const _DOOMED := Color(0.5, 0.5, 0.5, 1.0)
const _CC_COLOR := Color(1.0, 0.85, 0.45)

var intents := IntentChips.new()
var statuses := StatusChips.new()

var _board: BattleBoard


func _init(board: BattleBoard) -> void:
	_board = board


func update_all_heroes() -> void:
	for entry: Dictionary in _board.hero_slots:
		if entry["hero_id"] != "":
			update_hero(entry["hero_id"])


func update_hero(hero_id: String) -> void:
	hero_changed.emit(hero_id)
	var hero: Resource = TeamManager.get_hero(hero_id)
	if hero == null:
		return
	for entry: Dictionary in _board.hero_slots:
		if entry["hero_id"] == hero_id:
			_draw_hero(entry, hero)
			return


func update_all_enemies() -> void:
	for i in _board.enemy_slots.size():
		update_enemy(i)


func update_enemy(index: int) -> void:
	if index < 0 or index >= _board.enemy_slots.size():
		return  # setup_battle 중 PASSIVE relic 이 터지면 아직 칸이 없다
	var entry: Dictionary = _board.enemy_slots[index]
	var enemy: Resource = BattleManager.get_enemy(index)
	if enemy == null:
		return
	var flying: Array = _board.shots_flying.get(index, [])
	_draw_enemy_health(entry, index, enemy.max_hp, flying)
	if not flying.is_empty() and not BattleManager.is_enemy_alive(index):
		entry["btn"].disabled = true  # 겨눌 수는 없지만, 마지막 발이 맞을 때까지 서 있다
		return
	_draw_intent(entry, index)
	_place_intent_chips(entry)
	refresh_enemy_status(index)


func refresh_hero_status(hero_id: String) -> void:
	var box: HBoxContainer = _board.hero_status_boxes.get(hero_id)
	if box != null:
		statuses.fill_hero_row(box, hero_id)


func refresh_enemy_status(index: int) -> void:
	if index >= _board.enemy_status_boxes.size():
		return
	_apply_mech_gray(index, statuses.fill_enemy_row(_board.enemy_status_boxes[index], index))


## 몬스터 장치가 바뀌었다. target 은 "enemy_번호" 나 영웅 id, 비었으면 모두.
func refresh_mechanics(target: String) -> void:
	for i in range(_board.enemy_slots.size()):
		if target == "" or target == "enemy_%d" % i:
			update_enemy(i)  # 상태 줄도 함께 다시 그린다
	for hero_id: String in _board.hero_status_boxes:
		if target == "" or target == hero_id:
			refresh_hero_status(hero_id)


func _draw_hero(entry: Dictionary, hero: Resource) -> void:
	var hero_id: String = hero.hero_id
	var hp: int = TeamManager.get_current_hp(hero_id)
	var block: int = BattleManager.get_hero_block(hero_id)
	var morale: int = BattleManager.get_hero_status(hero_id).get("morale", 0)
	entry["hp_bar"].show_health(hp, hero.max_hp, block)
	entry["hp_lbl"].text = "%d / %d" % [hp, hero.max_hp]
	var gains: Array = []
	if block > 0:
		gains.append(["block", "🛡", str(block)])
	# 픽셀 화면은 바로 아래 상태 줄의 깃발이 사기를 보여 준다
	if morale > 0 and not PixelSprite.enabled:
		gains.append(["morale", "★", str(morale)])
	var block_lbl: Label = entry["block_lbl"]
	IconUtils.set_label_icons(block_lbl, gains)
	block_lbl.tooltip_text = tr("keyword.block.lifetime") if block > 0 else ""
	block_lbl.mouse_filter = (
			Control.MOUSE_FILTER_PASS if block > 0 else Control.MOUSE_FILTER_IGNORE)
	if not TeamManager.is_alive(hero_id):
		entry["panel"].modulate = _DEAD_HERO
	refresh_hero_status(hero_id)


func _draw_enemy_health(entry: Dictionary, index: int, max_hp: int, flying: Array) -> void:
	var hp: int = BattleManager.get_enemy_hp(index)
	entry["hp_seen"] = hp
	# 날아가는 중인 병사의 발은 계산이 이미 끝났다. 맞을 때까지는 그만큼 체력을 남겨 보인다.
	for shot: Dictionary in flying:
		hp += shot["lost"]
	var block: int = BattleManager.get_enemy_block(index)
	entry["hp_bar"].show_health(hp, max_hp, block)
	entry["hp_lbl"].text = "%d / %d" % [hp, max_hp]
	# 차지 중 카드의 예측 데미지 — 사망 예정 표시 + btn 비활성화 + panel dim
	var pending: int = BattleManager.get_pending_dmg(index)
	if pending > 0:
		entry["hp_lbl"].text += "  (-%d)" % pending
	IconUtils.set_label_icons(entry["block_lbl"], [["block", "🛡", str(block)]] if block > 0 else [])
	var doomed: bool = BattleManager.is_enemy_doomed(index)
	entry["panel"].modulate = _DOOMED if doomed else Color.WHITE
	if doomed:  # 다시 켜는 일은 차례가 바뀔 때 한다
		entry["btn"].disabled = true


# 의도 표시 — 아이콘 칩(intent_box) / CC 는 글(intent_lbl). 둘 중 하나만 보인다.
func _draw_intent(entry: Dictionary, index: int) -> void:
	var lbl: Label = entry["intent_lbl"]
	var box: HBoxContainer = entry["intent_box"]
	for chip in box.get_children():
		# 다음 의도를 같은 프레임에 추가한다. queue_free()는 기존 칩을 한 프레임 더
		# 컨테이너에 남겨 중앙 정렬 폭이 순간적으로 넓어져 아이콘이 옆으로 튀게 한다.
		chip.free()
	lbl.visible = false
	box.visible = true
	if not BattleManager.is_enemy_alive(index):
		entry["panel"].modulate = _DEAD_ENEMY
		entry["btn"].disabled = true
		box.add_child(intents.make_icon("dead", Color(0.6, 0.6, 0.6), 32))
		return
	var cc_label := intents.cc_label(index)
	if cc_label != "":
		lbl.text = cc_label
		lbl.modulate = _CC_COLOR
		lbl.visible = true
		box.visible = false
		SacredTheme.attach_tooltip(lbl, cc_label)
		SacredTheme.attach_tooltip(entry["btn"], cc_label)
		return
	# CHARGE_UP 페이오프 등 한 턴에 여러 효과면 칩을 가로로 모두 표시
	var planned: Array = BattleManager.get_enemy_current_intents(index)
	if planned.is_empty():
		box.visible = false
		return
	SacredTheme.attach_tooltip(entry["btn"], intents.fill_row(box, index, planned))


# 행동 칩은 가운데에 놓되, 오른쪽 위 신화 문양에 닿을 만큼 넓으면(세 번 때리기, 충전 경고) 문양 왼쪽에 붙인다.
func _place_intent_chips(entry: Dictionary) -> void:
	var box: HBoxContainer = entry["intent_box"]
	var gap: int = box.get_theme_constant("separation")
	var chips_w: float = -gap
	for chip: Control in box.get_children():
		chips_w += chip.get_combined_minimum_size().x + gap
	var tight: bool = (
			entry["sig_icon"] != null and (Layout.SLOT_W + chips_w) * 0.5 > _SIG_ICON_LEFT)
	box.alignment = BoxContainer.ALIGNMENT_END if tight else BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = _SIG_ICON_LEFT if tight else float(Layout.SLOT_W)
	box.size.x = box.custom_minimum_size.x
	box.queue_sort()


# 장치가 몸을 흐리게 하는 정도. 바뀔 때만 적용한다.
func _apply_mech_gray(index: int, level: float) -> void:
	var node := _board.enemy_char(index)
	if node == null or not node.has_method("set_gray_level"):
		return
	if not BattleManager.is_enemy_alive(index):
		return
	if is_equal_approx(float(node.get_meta("mech_gray", 0.0)), level):
		return
	node.set_meta("mech_gray", level)
	node.set_gray_level(level)
