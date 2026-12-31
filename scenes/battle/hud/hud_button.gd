# scenes/battle/hud/hud_button.gd
# 오른쪽 아래의 그림 단추 (덱 보기, 턴 종료).
extends TextureButton

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const SIZE := 76  # 픽셀 그림(38점)의 2배
const _HOVER_TIME := 0.12

var _icon: String
var _home: Vector2
var _hover_tween: Tween = null


func _init(icon: String, center_x: float, top: float) -> void:
	_icon = icon
	ignore_texture_size = true
	stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	_home = Vector2(center_x - SIZE / 2.0, top)
	position = _home
	size = Vector2(SIZE, SIZE)
	pivot_offset = size * 0.5
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	refresh_look()


func refresh_look() -> void:
	IconUtils.dress_button(self, _icon)


## TextureButton 은 disabled 일 때 스스로 흐려지지 않는다.
func set_enabled(on: bool) -> void:
	disabled = not on
	self_modulate = Color.WHITE if on else Color(1, 1, 1, 0.4)


func _on_mouse_entered() -> void:
	if _hover_tween != null:
		_hover_tween.kill()
	if PixelSprite.enabled:  # 확대하면 점 크기가 어긋난다. 두 점 올리고 밝게
		position = _home + Vector2(0, -4)
		modulate = Color(1.25, 1.25, 1.25)
		return
	_animate(_home + Vector2(0, -3), Vector2(1.08, 1.08), Tween.EASE_OUT)


func _on_mouse_exited() -> void:
	if _hover_tween != null:
		_hover_tween.kill()
	modulate = Color.WHITE
	_animate(_home, Vector2.ONE, Tween.EASE_IN)


func _animate(to: Vector2, to_scale: Vector2, ease_type: Tween.EaseType) -> void:
	_hover_tween = create_tween().set_parallel(true).set_ease(ease_type) \
			.set_trans(Tween.TRANS_CUBIC)
	_hover_tween.tween_property(self, "position", to, _HOVER_TIME)
	_hover_tween.tween_property(self, "scale", to_scale, _HOVER_TIME)
