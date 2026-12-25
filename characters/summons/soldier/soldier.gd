# characters/summons/soldier/soldier.gd
# 영웅의 병사 하나. 원점 = 발밑. 영웅 곁에서 나와 자리에 서고(come), 쏘고(fire), 돌아가 사라진다(leave).
# 그림은 assets/pixel 의 soldier_<영웅> 시트. 시트가 없거나 옛 그림 보기(Shift+J)면 예전의 갈색 상자를 쓴다.
extends Node2D

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _STRIDE := 125.0  # 걷기 그림이 제 속도일 때 1초에 나아가는 거리(px)
const GAP := 0.35  # 한 병사가 잇따라 두 번 쏠 때의 간격(초)

var ready_at := 0.0    # 자리에 도착하는 때 (초, clock 기준)
var busy_until := 0.0  # 다음 발을 쏠 수 있는 때
var done_at := 0.0    # 마지막 쏘는 동작까지 끝나는 때
var leaving := false
var clock := 0.0
var _pixel: Sprite2D = null
var _muzzle := Vector2(0.0, -50.0)
var _tween: Tween = null

func setup(hero_id: String) -> void:
	var id := "soldier_" + hero_id
	if PixelSprite.has(id):
		_pixel = PixelSprite.new()
		add_child(_pixel)
		_pixel.setup(id)
		_pixel.position = Vector2.ZERO
		var m: Array = PixelSprite.SHEETS[id]["muzzle"]
		_muzzle = Vector2(m[0], m[1]) * PixelSprite.DOT
		return
	var box := ColorRect.new()
	box.color = Color(0.6, 0.5, 0.25)
	box.size = Vector2(80.0, 100.0)
	box.position = Vector2(-40.0, -100.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

func _process(delta: float) -> void:
	clock += delta
	z_index = int(position.y)
	# 쏜 뒤에는 마지막 자세로 멈춰 있다가 돌아선다 (서기 자세는 활을 다시 당긴 모습이라 이어지지 않는다)
	if _pixel != null and _pixel._anim == "fire" and _pixel._frame == _pixel._meta["anims"]["fire"]["holds"].size() - 1:
		_pixel.set_process(false)

func muzzle() -> Vector2:
	return global_position + _muzzle * Vector2(scale.x, 1.0)

func come(from: Vector2, to: Vector2, time: float) -> void:
	position = from
	z_index = int(from.y)
	ready_at = clock + time
	busy_until = ready_at
	done_at = ready_at
	_walk(to, time, false)
	if from == to:
		_play("idle")  # 소환 빛기둥에서 바로 나타날 때
	_tween.tween_callback(_play.bind("aim" if _has("aim") else "idle"))

# 돌아갈 때는 뒤돌아 걷고, 영웅 곁에 닿으며 사라진다.
func leave(to: Vector2, time: float) -> void:
	leaving = true
	_walk(to, time, true)
	_tween.tween_callback(queue_free)

# 자리에 닿은 뒤, 앞 발사와 GAP 만큼 띄워 쏜다. on_shot 이 효과를 띄우고, 효과의 조준선이 끝나는 aim 초 뒤에 쏘는 동작을 한다.
func fire(on_shot: Callable, aim: float, extra: float = 0.0) -> void:
	var at := maxf(maxf(clock, ready_at) + extra, busy_until)
	busy_until = at + GAP
	done_at = busy_until + aim
	var tw := create_tween()
	tw.tween_interval(maxf(at - clock, 0.001))
	tw.tween_callback(func() -> void:
		on_shot.call())
	if aim > 0.0:
		tw.tween_interval(aim)
	tw.tween_callback(_play.bind("fire"))

func _walk(to: Vector2, time: float, fade_out: bool) -> void:
	if _tween != null:
		_tween.kill()
	scale.x = -1.0 if to.x < position.x else 1.0
	_play("march")
	if _pixel != null:  # 걸음이 이동 속도를 따라가게 (너무 빠르면 다리가 떨려 보여 2.2배까지만)
		_pixel._speed = clampf(position.distance_to(to) / maxf(time, 0.01) / _STRIDE, 0.6, 2.2)
	modulate.a = 1.0 if fade_out else 0.0
	_tween = create_tween()
	_tween.tween_property(self, "position", to, time)
	var fade := minf(time, 0.15)
	_tween.parallel().tween_property(self, "modulate:a", 0.0 if fade_out else 1.0, fade).set_delay(time - fade if fade_out else 0.0)
	if not fade_out:
		_tween.tween_property(self, "scale:x", 1.0, 0.0)  # 자리에 서면 적을 본다

func _has(anim: String) -> bool:
	return _pixel != null and _pixel._meta["anims"].has(anim)

func _play(anim: String) -> void:
	if _pixel != null:
		_pixel.play(anim)
