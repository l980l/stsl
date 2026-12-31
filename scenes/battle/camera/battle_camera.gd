# scenes/battle/camera/battle_camera.gd
# 전투 카메라의 움직임: 영웅에게 다가가기, 전체로 물러나기, 처치 순간의 킬캠.
# 언제 움직일지는 battle_view.gd 가 정한다.
extends Camera2D

const BattleBoard := preload("res://scenes/battle/board/battle_board.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const HERO_ZOOM := Vector2(1.5, 1.5)  # 픽셀 그림의 점 하나가 화면 3픽셀이 되는 배율
const HOME := Vector2(960, 540)
const _MOVE_TIME := 0.3
const _KILL_ZOOM := Vector2(1.5, 1.5)
const _KILL_TIME_SCALE := 0.3
const _VIEW := Vector2(Layout.WINDOW_W, Layout.WINDOW_H)

var move_tween: Tween = null
var in_kill_cam := false

var _board: BattleBoard
var _normal_time_scale := 1.0


func _init(board: BattleBoard) -> void:
	_board = board
	position = HOME


func _ready() -> void:
	make_current()


func _exit_tree() -> void:
	# Leaving a lesson during the death camera cancels this scene's coroutine.
	# Restore the global speed even when its normal cleanup never resumes.
	if in_kill_cam:
		Engine.time_scale = _normal_time_scale


## 카메라가 한 번 움직이는 시간 (설정의 속도가 클수록 짧다)
func move_time() -> float:
	var speed: float = GameSettings.cam_zoom_speed_multiplier
	return _MOVE_TIME / (speed if speed > 0.0 else 1.0)


func focus_hero(hero_id: String) -> void:
	if in_kill_cam:
		return
	if not GameSettings.hero_zoom_enabled:
		zoom_out()
		return
	var node := _board.unit_node(hero_id)
	if node != null:
		_move(HERO_ZOOM, hero_focus_pos(node.global_position), Tween.EASE_OUT)


func zoom_out() -> void:
	if not in_kill_cam:
		_move(Vector2.ONE, HOME, Tween.EASE_IN_OUT)


## 영웅을 확대했을 때 카메라 위치. 영웅을 가운데 두되, 화면 오른쪽 끝에 반쯤 걸리는 적 칸이 있으면
## 그 칸이 다 보이도록 옮긴다. 그러면 영웅 칸이 화면 밖으로 밀릴 때는 대신 그 칸을 화면 밖으로 뺀다.
func hero_focus_pos(hero_pos: Vector2) -> Vector2:
	var half_w: float = Layout.WINDOW_W * 0.5 / HERO_ZOOM.x
	var hero_left := hero_pos.x - Layout.SLOT_W / 2.0
	var lefts: Array[float] = []
	for i in range(_board.enemy_slots.size()):
		var entry: Dictionary = _board.enemy_slots[i]
		if entry.has("base_positions") and BattleManager.is_enemy_alive(i):
			lefts.append(entry["base_positions"]["panel"].x)
	lefts.sort()
	var cam_x := hero_pos.x
	for left: float in lefts:
		var right := left + Layout.SLOT_W
		if left >= cam_x + half_w or right <= cam_x + half_w:
			continue  # 화면 밖이거나 이미 다 보임
		if right - 2.0 * half_w <= hero_left:
			cam_x = right - half_w
		else:
			cam_x = left - half_w
			break
	return Vector2(cam_x, hero_pos.y)


## 화면 좌표 → 전투 장면 좌표
func to_stage(screen_pos: Vector2) -> Vector2:
	return (screen_pos - _VIEW * 0.5) / zoom + position


## 처치 순간 시간을 늦추고 다가간다 (설정에서 켰을 때).
func play_kill_cam(target_pos: Vector2) -> void:
	if GameSettings.kill_cam_enabled:
		force_kill_cam(target_pos)


func is_moving() -> bool:
	return in_kill_cam or (move_tween != null and move_tween.is_running())


## 설정과 상관없이 킬캠을 튼다 (디버그 Shift+K).
func force_kill_cam(target_pos: Vector2) -> void:
	if in_kill_cam:
		return
	in_kill_cam = true
	_normal_time_scale = Engine.time_scale
	Engine.time_scale = _KILL_TIME_SCALE
	await _glide(create_tween(), _KILL_ZOOM, target_pos, 0.10, Tween.EASE_OUT).finished
	await get_tree().create_timer(0.18).timeout  # 느린 시간 0.18초 ≈ 실제 0.6초
	Engine.time_scale = _normal_time_scale
	await _glide(create_tween(), Vector2.ONE, HOME, 0.20, Tween.EASE_IN_OUT).finished
	in_kill_cam = false


func _move(to_zoom: Vector2, to_pos: Vector2, ease_type: Tween.EaseType) -> void:
	if move_tween != null:
		move_tween.kill()
	move_tween = _glide(create_tween(), to_zoom, to_pos, move_time(), ease_type)


func _glide(
		tween: Tween, to_zoom: Vector2, to_pos: Vector2, time: float,
		ease_type: Tween.EaseType) -> Tween:
	tween.set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(ease_type)
	tween.tween_property(self, "zoom", to_zoom, time)
	tween.tween_property(self, "position", to_pos, time)
	return tween
