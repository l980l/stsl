# scenes/battle/camera/enemy_sidebar.gd
# 영웅을 확대하면 화면 밖으로 나가는 적의 이름·체력·행동을 화면 오른쪽 위에 한 줄로 모은다.
# 목록 안의 배치는 칸(panel)과의 거리를 그대로 쓴다. 적마다 transition_t 가 0(제자리)에서 1(목록)로 간다.
extends Node

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const BattleCamera := preload("res://scenes/battle/camera/battle_camera.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const RIGHT_X := 1620.0
# 가장 왼쪽 칸. HP 바는 칸에서 14px 안쪽이라 유물 줄(11개, 608 에서 끝난다)과 닿지 않는다
const LEFT_X := 604.0
const TOP_Y := 80.0  # 차례 줄(y 18~52) 아래, 캐릭터 칸 위
# 행동 칩부터 상태 줄까지. 목록은 한 줄이다 — 둘째 줄은 영웅 이름·HP 와 겹친다
const HEIGHT := 100.0
const GAP_MIN := 216.0  # hp_bar 폭 211 + 5px. 여섯이면 목록 전체가 오른쪽으로 64px 옮겨 간다
const GAP_MAX := 340.0  # 적이 적을 때는 상태 줄이 길어도 옆 칸에 닿지 않게 벌린다
const TOP_BAR_H := 56.0  # 화면 맨 위 차례 문구와 책·설정 단추가 쓰는 높이
const EDGE_PAD := 8.0  # 상태 줄이 화면 오른쪽 끝, 옆 칸의 상태 줄과 띄우는 거리
const _VIEW := Vector2(Layout.WINDOW_W, Layout.WINDOW_H)
const _MOVING_PARTS := [
	"name_lbl", "hp_bar", "hp_lbl", "block_lbl", "intent_lbl", "intent_box", "status_box",
	"sig_icon",
]

var count := 0  # 목록에 있는 적의 수 (칸 사이 거리를 정한다)
var tween: Tween = null

var _board: BattleBoard
var _camera: BattleCamera
var _status_x: Dictionary = {}  # 목록 칸 번호 → 상태 줄 왼쪽 끝 (화면 좌표)


func _init(board: BattleBoard, camera: BattleCamera) -> void:
	_board = board
	_camera = camera


## 카메라가 움직이는 동안에도 목록이 화면에 붙어 있도록 매 프레임 부른다.
func update() -> void:
	if _camera.in_kill_cam:
		return  # 킬캠 중에는 마지막 자리에 둔다
	for i in range(_board.enemy_slots.size()):
		var entry: Dictionary = _board.enemy_slots[i]
		if entry.has("base_positions"):
			apply_to(entry, i)


## 화면에 다 보이지 않게 될 적을 목록으로 보낸다.
func open() -> void:
	var stays := _stays_after_zoom()
	count = stays.count(false)
	var slot := 0
	for i in range(stays.size()):  # 빈칸 없이 오른쪽부터 놓는다
		if not stays[i]:
			_board.enemy_slots[i]["sidebar_slot_idx"] = slot
			slot += 1
	_slide(stays.map(func(stay: bool) -> float: return 0.0 if stay else 1.0))


## 모두 제자리로 돌려보낸다. count 는 그대로 두어 출발한 자리가 튀지 않게 한다.
func close() -> void:
	_slide(_board.enemy_slots.map(func(_entry: Dictionary) -> float: return 0.0))


func apply_to(entry: Dictionary, slot_idx: int) -> void:
	var base: Dictionary = entry["base_positions"]
	var t: float = entry.get("transition_t", 0.0)
	# 목록에 있을 때는 비어 있는 칸이 목록의 툴팁을 가리지 않게 한다
	for key: String in ["panel", "btn"]:
		if is_instance_valid(entry.get(key)):
			entry[key].mouse_filter = (
					Control.MOUSE_FILTER_IGNORE if t > 0.5 else Control.MOUSE_FILTER_STOP)
	var slot: int = entry.get("sidebar_slot_idx", slot_idx)
	var corner: Vector2 = slot_pos(slot, count) - base["panel"]
	var node_scale := Vector2.ONE.lerp(Vector2.ONE / _camera.zoom, t)
	for key: String in _MOVING_PARTS:
		var node: Variant = entry.get(key)
		if not is_instance_valid(node) or not base.has(key):
			continue
		var on_screen: Vector2 = corner + base[key]
		if key == "status_box" and t > 0.0:  # 화면에 남은 적은 예전 칸 번호를 들고 있으니 뺀다
			on_screen.x = _status_left(node, slot, on_screen.x)
		node.position = base[key].lerp(_camera.to_stage(on_screen), t)
		node.scale = node_scale
		if key == "status_box":
			# 목록으로 가지 않고 화면에 남은 적도 영웅 확대 때 긴 상태 줄이 오른쪽 밖으로 나간다
			var edge := _camera.to_stage(Vector2(Layout.WINDOW_W - EDGE_PAD, 0.0)).x
			var width: float = node.get_combined_minimum_size().x * node_scale.x
			node.position.x = minf(node.position.x, edge - width)


## 목록이 total 명일 때 index 번째 칸의 화면 좌표 (0 이 가장 오른쪽)
func slot_pos(index: int, total: int) -> Vector2:
	var gap := clampf((RIGHT_X - LEFT_X) / maxf(1.0, total - 1.0), GAP_MIN, GAP_MAX)
	return Vector2(maxf(RIGHT_X, LEFT_X + (total - 1) * gap) - index * gap, TOP_Y)


## 카메라가 focus 를 보며 확대했을 때 그 적의 칸이 화면에 다 들어오는가
func is_visible_after_zoom(entry: Dictionary, focus: Vector2) -> bool:
	var base: Dictionary = entry["base_positions"]
	# 카메라가 적 칸의 끝에 정확히 맞춰 설 때가 있다 — 끝자리 오차로 결과가 갈리지 않게 가운데에서 잰다
	var half := Vector2(Layout.SLOT_W, Layout.SLOT_H) / 2.0
	var center := _zoomed(base["panel"] + half, focus)
	var half_w: float = Layout.SLOT_W * BattleCamera.HERO_ZOOM.x * 0.5
	var half_h: float = Layout.SLOT_H * BattleCamera.HERO_ZOOM.y * 0.5
	# 키가 큰 적은 이름표가 머리 위로 올라가 맨 윗줄(차례 문구, 책·설정 단추)에 닿는다. 그때도 목록으로 보낸다.
	var label_top := _zoomed(base.get("intent_box", base["panel"]), focus).y
	return (
			center.x - half_w >= 0.0
			and center.x + half_w <= Layout.WINDOW_W
			and label_top >= TOP_BAR_H
			and center.y + half_h <= Layout.WINDOW_H)


## 화면에 남은 적의 이름·HP·행동 표시가 total 명짜리 목록 밑에 깔리는가
func is_label_covered(entry: Dictionary, focus: Vector2, total: int) -> bool:
	var base: Dictionary = entry["base_positions"]
	var right := _zoomed(base["panel"] + Vector2(Layout.SLOT_W, 0.0), focus).x
	var top := _zoomed(base.get("intent_box", base["panel"]), focus).y
	return right > slot_pos(total - 1, total).x and top < TOP_Y + HEIGHT


func _stays_after_zoom() -> Array:
	var hero := _board.unit_node(BattleManager.get_current_hero_id())
	var focus := _camera.hero_focus_pos(
			hero.global_position if hero != null else BattleCamera.HOME)
	var slots := _board.enemy_slots
	var stays: Array = slots.map(is_visible_after_zoom.bind(focus))
	var moved := stays.has(false)
	while moved:  # 하나를 보내면 목록이 왼쪽으로 길어지니 더 없을 때까지 본다
		moved = false
		for i in range(slots.size()):
			if stays[i] and is_label_covered(slots[i], focus, stays.count(false)):
				stays[i] = false
				moved = true
	return stays


func _slide(targets: Array) -> void:
	if tween != null:
		tween.kill()
	tween = create_tween().set_parallel(true)
	for i in range(targets.size()):
		var from: float = _board.enemy_slots[i].get("transition_t", 0.0)
		tween.tween_method(_set_transition.bind(i), from, targets[i], _camera.move_time()) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_transition(value: float, index: int) -> void:
	_board.enemy_slots[index]["transition_t"] = value


# 칩이 많으면 상태 줄이 화면 오른쪽 밖이나 오른쪽 칸의 상태 줄까지 나간다. 넘친 만큼만 왼쪽으로 당긴다
# (목록에서는 화면 배율 1 로 그려진다). 칩은 줄의 왼쪽부터 놓인다. 줄의 size 는 한번 늘면 줄지 않으니
# 칩이 실제로 차지하는 너비로 잰다. 오른쪽 칸이 먼저 계산된다 (칸 번호는 적 번호 순).
func _status_left(status_box: Control, slot: int, left: float) -> float:
	var limit: float = Layout.WINDOW_W
	if slot > 0:
		limit = _status_x.get(slot - 1, limit)
	var fitted := limit - EDGE_PAD - status_box.get_combined_minimum_size().x
	_status_x[slot] = minf(left, maxf(0.0, fitted))
	return _status_x[slot]


func _zoomed(pos: Vector2, focus: Vector2) -> Vector2:
	return (pos - focus) * BattleCamera.HERO_ZOOM + _VIEW * 0.5
