# scenes/battle/board/battle_board.gd
# 전투판의 현재 상태: 칸과 캐릭터 노드, 그리고 "누가 어디 서 있나"에 대한 답.
# 화면 부품들이 서로를 모르고도 같은 칸을 볼 수 있게 함께 들고 다닌다.
extends RefCounted

const Layout := preload("res://scenes/battle/battle_layout.gd")
const _SOLDIER_AREA := "SummonArea2"  # 병사는 영웅이 달라도 가운데 자리를 함께 쓴다

var stage: Node2D  # 전투 장면. 이펙트와 칸은 모두 이 노드의 직접 자식이다
var ui_layer: CanvasLayer = null  # 카메라 확대의 영향을 받지 않는 층 (카드·단추·알림)
# hero entry: {panel, frame, name_lbl, hp_bar, hp_lbl, block_lbl, status_box, hero_id}
# enemy entry: 위와 같고 {intent_lbl, intent_box, btn, base_positions, sig_icon} 이 더 있다
var hero_slots: Array = []
var enemy_slots: Array = []
var hero_chars: Dictionary = {}  # hero_id → Node2D
var enemy_chars: Array = []  # index → Node2D
var hero_status_boxes: Dictionary = {}  # hero_id → HBoxContainer
var enemy_status_boxes: Array = []
# 적 번호 → 아직 맞지 않은 병사의 발들. 피해 계산은 쏘는 순간 끝나므로,
# 그 적의 체력 막대와 쓰러지는 연출은 마지막 발이 맞을 때까지 늦춘다.
var shots_flying: Dictionary = {}


func _init(battle_stage: Node2D) -> void:
	stage = battle_stage


static func foot_pos(char_node: Node2D) -> Vector2:
	if char_node == null:
		return Vector2.ZERO
	return char_node.global_position + Layout.FOOT_OFFSET


## UI 층에 넣는다. 아직 없으면 전투 장면에 바로 넣는다.
func add_ui(node: Node) -> void:
	if ui_layer:
		ui_layer.add_child(node)
	else:
		stage.add_child(node)


func hero_slot_pos(index: int) -> Vector2:
	return _marker_pos("HeroSlot%d" % (index + 1))


func enemy_slot_pos(index: int) -> Vector2:
	return _marker_pos("EnemySlot%d" % (index + 1))


func soldier_area_pos() -> Vector2:
	return _marker_pos(_SOLDIER_AREA)


## "enemy_번호" 또는 영웅 id 의 캐릭터 노드. 없으면 null
func unit_node(unit: String) -> Node2D:
	var node: Variant = null
	if unit.begins_with("enemy_"):
		var i := unit.trim_prefix("enemy_").to_int()
		node = enemy_chars[i] if i >= 0 and i < enemy_chars.size() else null
	else:
		node = hero_chars.get(unit)
	return node if is_instance_valid(node) else null


func enemy_char(index: int) -> Node2D:
	return unit_node("enemy_%d" % index)


## 보이는 칸의 panel. 비었거나 숨은 칸이면 null
func visible_panel(unit: String) -> ColorRect:
	if unit.begins_with("enemy_"):
		var i := unit.trim_prefix("enemy_").to_int()
		if i < enemy_slots.size() and enemy_slots[i]["panel"].visible:
			return enemy_slots[i]["panel"]
		return null
	for entry: Dictionary in hero_slots:
		if entry["hero_id"] == unit and entry["panel"].visible:
			return entry["panel"]
	return null


## 숫자·상태 글자가 뜨는 자리. 칸이 비었거나 숨었으면 INF
func popup_pos(unit: String) -> Vector2:
	var panel := visible_panel(unit)
	if panel == null:
		return Vector2.INF
	return panel.position + Vector2(Layout.SLOT_W / 2.0 - 20.0, Layout.SLOT_H / 3.0)


## 화면 좌표 pos 에 있는, 겨눌 수 있는 적의 번호. 없으면 -1
func enemy_at(pos: Vector2) -> int:
	for i in range(enemy_slots.size()):
		var panel: ColorRect = enemy_slots[i]["panel"]
		if (
				panel.visible and BattleManager.is_enemy_alive(i)
				and panel.get_global_rect().has_point(pos)
		):
			return i
	return -1


## 화면 좌표 pos 에 있는 영웅의 id. alive 는 산 영웅을 찾는지 쓰러진 영웅을 찾는지. 없으면 ""
func hero_at(pos: Vector2, alive: bool) -> String:
	for entry: Dictionary in hero_slots:
		if (
				entry["panel"].visible
				and TeamManager.is_alive(entry["hero_id"]) == alive
				and entry["panel"].get_global_rect().has_point(pos)
		):
			return entry["hero_id"]
	return ""


## 모든 살아있는 영웅의 좌표
func living_hero_positions() -> Array:
	return _living_hero_nodes().map(func(node: Node2D) -> Vector2: return node.global_position)


## 첫 살아있는 영웅의 좌표 — 단일 타겟 적 인텐트의 시각적 대표
func first_living_hero_pos() -> Vector2:
	var living := _living_hero_nodes()
	return Vector2.ZERO if living.is_empty() else living[0].global_position


## 첫 살아있는 영웅의 발치 좌표
func first_living_hero_foot() -> Vector2:
	var living := _living_hero_nodes()
	return Vector2.ZERO if living.is_empty() else foot_pos(living[0])


## 그 영웅의 좌표 — 사망/미지정 시 첫 살아있는 영웅
func hero_pos_or_first(hero_id: String) -> Vector2:
	if hero_id != "":
		var node: Node2D = hero_chars.get(hero_id)
		if node and TeamManager.is_alive(hero_id):
			return node.global_position
	return first_living_hero_pos()


## 신성한 적인가 — holy_* 공격 의도가 하나라도 있으면 그렇다 (국면별 의도까지 본다).
func is_holy_enemy(index: int) -> bool:
	var enemy: Resource = BattleManager.get_enemy(index)
	if enemy == null:
		return false
	for pattern: Array in [enemy.intent_pattern] + enemy.phase_patterns:
		for intent: Resource in pattern:
			if intent.damage_type.begins_with("holy_"):
				return true
	return false


func _living_hero_nodes() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for entry: Dictionary in hero_slots:
		var hero_id: String = entry["hero_id"]
		if hero_id == "" or not TeamManager.is_alive(hero_id):
			continue
		var node: Node2D = hero_chars.get(hero_id)
		if node:
			out.append(node)
	return out


func _marker_pos(marker: String) -> Vector2:
	return (stage.get_node(marker) as Marker2D).position
