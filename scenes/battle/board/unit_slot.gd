# scenes/battle/board/unit_slot.gd
# 영웅·적 칸 하나(이름, HP 막대, 방어도, 의도, 상태 줄, 클릭 칸)를 만들고 캐릭터 그림에 맞춘다.
# 칸은 Dictionary 로 돌려준다 (내용은 battle_board.gd 의 hero_slots / enemy_slots 설명).
extends RefCounted

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const HpBar := preload("res://scenes/battle/board/hp_bar.gd")
const HpBarSkin := preload("res://scenes/battle/board/hp_bar_skin.gd")
const HudLabel := preload("res://scenes/battle/chips/hud_label.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const SlotBrackets := preload("res://scenes/battle/board/slot_brackets.gd")
# 캐릭터 스프라이트 영역 — character_placeholder._SPRITE_W/H (80) × char_node.scale (1.44, 2.4)
const _SPRITE_AREA := Vector2(115.2, 192.0)
const _SPRITE_CENTER_Y := 174.0
const BAR_W := 211.0
const _STATUS_ROW_H := 26.0
const _BLOCK_TINT := Color(0.5, 0.8, 1.0)
const _INTENT_TINT := Color(1.0, 0.8, 0.2)
# 캐릭터 UI 차등 z — fg(0~1080)·VFX(1150)·화면 픽셀화(1199) 위.
# 라벨이 hp_bar 자식 bloom 위로 올라오게 한다.
const _Z := {
	"panel": 1200,  # 배경 panel + bracket
	"hp_bar": 1210,  # hp_bar + bg/fill/bloom/ghost (z_as_relative)
	"name_lbl": 1220,
	"hp_lbl": 1220,
	"block_lbl": 1220,
	"btn": 1220,
	"status_box": 1220,
	"intent_lbl": 1230,  # btn 보다 위 (tooltip hover)
	"intent_box": 1230,
}
# 그림 키에 맞춰 함께 오르내리는 것들
const _LIFTED := [
	"name_lbl", "hp_bar", "hp_lbl", "block_lbl", "status_box", "intent_lbl", "intent_box",
	"sig_icon",
]

var _board: BattleBoard
var _skin := HpBarSkin.new()


func _init(board: BattleBoard) -> void:
	_board = board


func make_hero(index: int) -> Dictionary:
	var pos := _board.hero_slot_pos(index)
	var entry := _make_frame(pos)
	entry["hero_id"] = ""
	entry["name_lbl"] = _make_name(pos + Vector2(_bar_x(), 4), 22, 16)
	entry["hp_bar"] = _make_hp_bar(pos + Vector2(_bar_x(), 26), false)
	_add_numbers(entry, pos + Vector2(_bar_x(), 23))
	BattleDots.attach_text(entry["name_lbl"])
	# HP 바 아래 — 42 는 너무 가깝고 56 은 너무 멀다
	entry["status_box"] = _make_status_box(pos + Vector2(_bar_x(), 49))
	set_shown(entry, false)
	return entry


func make_enemy(index: int) -> Dictionary:
	var pos := _board.enemy_slot_pos(index)
	var enemy: Resource = BattleManager.get_enemy(index)
	var is_boss: bool = enemy != null and enemy.grade == EnemyResource.Grade.BOSS
	var entry := _make_frame(pos)
	entry["intent_lbl"] = _make_intent_label(pos)
	entry["intent_box"] = _make_intent_box(pos)
	entry["btn"] = _make_button(pos)
	# 높아진 HP 바(18px)와 겹치지 않게
	entry["name_lbl"] = _make_name(pos + Vector2(_bar_x(), 24), 18, SacredTheme.FS_SMALL)
	entry["hp_bar"] = _make_hp_bar(pos + Vector2(_bar_x(), 46), is_boss)
	_add_numbers(entry, pos + Vector2(_bar_x(), 43))
	for lbl: Label in [entry["intent_lbl"], entry["name_lbl"]]:
		BattleDots.attach_text(lbl)
	entry["intent_lbl"].set_meta("dot_color", Color.WHITE)  # 색은 modulate 가 정한다
	entry["status_box"] = _make_status_box(pos + Vector2(_bar_x(), 74.0 if is_boss else 66.0))
	entry["sig_icon"] = null
	# 목록(사이드바)이 돌아올 자리. panel 은 계산 기준점이고 스스로 움직이지 않는다
	var home := {}
	for key: String in [
			"panel", "name_lbl", "hp_bar", "hp_lbl", "block_lbl", "intent_lbl", "intent_box",
			"status_box"]:
		home[key] = entry[key].position
	entry["base_positions"] = home
	return entry


static func set_shown(entry: Dictionary, shown: bool) -> void:
	for key: String in ["panel", "name_lbl", "hp_bar", "hp_lbl", "block_lbl", "status_box"]:
		entry[key].visible = shown


static func apply_z(entry: Dictionary) -> void:
	for key: String in _Z:
		if entry.has(key) and is_instance_valid(entry[key]):
			entry[key].z_index = _Z[key]


## 픽셀 캐릭터는 액자 없이 서고 키가 제각각이다. 이름·HP 묶음을 머리 위로 올리고 클릭 칸을 몸 크기까지 넓힌다.
## 일러스트로 바꾸면 lift 가 0 이 되어 제자리로 돌아온다.
static func fit_to_art(entry: Dictionary, char_node: Node2D) -> void:
	var px: Sprite2D = char_node.get("pixel")
	var panel: ColorRect = entry["panel"]
	var slot := Rect2(panel.position, panel.size)
	var body := slot
	if px != null:
		body = Rect2(char_node.position + px.box().position, px.box().size)
	var home: Dictionary = entry.get("base_positions", {})
	var old_lift: float = entry.get("lift", 0.0)
	var status_y: float = home.get("status_box", entry["status_box"].position).y
	var lift := 0.0
	if px != null:
		lift = maxf(0.0, status_y + old_lift + _STATUS_ROW_H - body.position.y)
	entry["lift"] = lift
	for key: String in _LIFTED:
		if entry.get(key) != null:
			entry[key].position.y += old_lift - lift
		if home.has(key):
			home[key].y += old_lift - lift
	if home.has("panel"):  # 옆줄(사이드바)은 panel 과의 거리로 놓이므로 함께 올려야 간격이 그대로다
		home["panel"].y += old_lift - lift
	entry["frame"].visible = px == null
	SlotBrackets.fit(panel, slot, body, px != null)
	if entry.has("btn"):
		var hit := slot.merge(body)
		entry["btn"].position = hit.position
		entry["btn"].size = hit.size


static func _bar_x() -> float:
	return (Layout.SLOT_W - BAR_W) / 2.0


func _make_frame(pos: Vector2) -> Dictionary:
	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0)
	panel.position = pos
	panel.size = Vector2(Layout.SLOT_W, Layout.SLOT_H)
	panel.visible = false
	_board.stage.add_child(panel)
	# 패널 전체(240×280) L자 코너 브래킷
	SlotBrackets.attach(panel)
	# Museum Mat 프레임 — 안쪽 art 영역 = 실제 스프라이트 영역(115.2×192) 정합
	# 매트 4px 추가하여 외곽, 스프라이트 중심(y+174) 기준 세로 중앙·패널 가로 중앙
	var outer := _SPRITE_AREA + Vector2.ONE * MuseumMatFrame.MAT_INSET * 2
	var at := Vector2((Layout.SLOT_W - outer.x) / 2.0, _SPRITE_CENTER_Y - outer.y / 2.0)
	return {"panel": panel, "frame": SacredTheme.add_museum_mat_frame(panel, Rect2(at, outer))}


func _make_label(pos: Vector2, sz: Vector2, font_size: int) -> Label:
	var lbl := Label.new()
	lbl.position = pos
	lbl.size = sz
	lbl.add_theme_font_size_override("font_size", font_size)
	_board.stage.add_child(lbl)
	return lbl


func _make_name(pos: Vector2, height: float, font_size: int) -> Label:
	var lbl := _make_label(pos, Vector2(BAR_W, height), font_size)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.theme_type_variation = "AccentLabel"
	HudLabel.outline(lbl, SacredPalette.BRASS_400)
	return lbl


func _make_hp_bar(pos: Vector2, is_boss: bool) -> HpBar:
	var bar := HpBar.new(_skin, pos, BAR_W, is_boss)
	_board.stage.add_child(bar)
	return bar


# HP 막대 위에 겹쳐 쓰는 숫자 둘: 가운데 HP, 왼쪽 방어도
func _add_numbers(entry: Dictionary, pos: Vector2) -> void:
	var hp_lbl := _make_number(pos, HORIZONTAL_ALIGNMENT_CENTER, SacredPalette.BONE_100)
	var block_lbl := _make_number(pos, HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE)
	block_lbl.modulate = _BLOCK_TINT
	hp_lbl.set_meta("dot_beside", block_lbl)  # 방어 숫자 자리를 비켜 HP 를 쓴다
	entry["hp_lbl"] = hp_lbl
	entry["block_lbl"] = block_lbl


func _make_number(pos: Vector2, alignment: HorizontalAlignment, color: Color) -> Label:
	var lbl := _make_label(pos, Vector2(BAR_W, 24), SacredTheme.FS_SMALL)
	lbl.horizontal_alignment = alignment
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.theme_type_variation = "EyebrowLabel"
	HudLabel.outline(lbl, color)
	BattleDots.attach_text(lbl)
	return lbl


func _make_status_box(pos: Vector2) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.position = pos
	box.size = Vector2(BAR_W, 18)
	_board.stage.add_child(box)
	return box


func _make_intent_label(pos: Vector2) -> Label:
	var lbl := _make_label(pos - Vector2(0, 4), Vector2(Layout.SLOT_W, 22), 18)
	lbl.theme_type_variation = "EyebrowLabel"
	lbl.modulate = _INTENT_TINT
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_STOP  # tooltip hover
	return lbl


# 인텐트 아이콘 칩 행 (이모지 텍스트 대체). intent_lbl 과 같은 자리 — 상황에 따라 하나만 visible.
# 32px 칩이 이름(pos.y+24)을 가리지 않도록 이름 바로 위에서 끝낸다.
func _make_intent_box(pos: Vector2) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.position = pos - Vector2(0, 9)
	box.size = Vector2(Layout.SLOT_W, 32)
	box.custom_minimum_size = Vector2(Layout.SLOT_W, 32)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.visible = false
	_board.stage.add_child(box)
	return box


func _make_button(pos: Vector2) -> Button:
	var btn := Button.new()
	btn.flat = true
	btn.position = pos
	btn.size = Vector2(Layout.SLOT_W, Layout.SLOT_H)
	btn.visible = false
	btn.set_meta("no_ui_sound", true)
	_board.stage.add_child(btn)
	return btn
