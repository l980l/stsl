# scenes/battle/hud/turn_banner.gd
# 화면 맨 위 배너: 막·층과 지금 누구 차례인지(또는 무엇을 고르는지).
extends Control

const BattleDots := preload("res://scenes/battle/battle_dots.gd")
const BrassRule := preload("res://scenes/battle/hud/brass_rule.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _WIDTH := 600.0

var message := Label.new()

var _eyebrow := Label.new()
var _backing := BrassRule.make_strip(Rect2(0, 18, _WIDTH, 48), Color(0.0, 0.0, 0.0, 0.65))


func _init() -> void:
	position = Vector2(Layout.WINDOW_W / 2.0 - _WIDTH / 2.0, 0)
	size = Vector2(_WIDTH, 72)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eyebrow.theme_type_variation = "EyebrowLabel"
	_eyebrow.text = "— ACT %d · FLOOR %d —" % [
		GameManager.current_act, GameManager.current_floor + 1,
	]
	_eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_eyebrow.position = Vector2(0, 6)
	_eyebrow.size = Vector2(_WIDTH, 18)
	_eyebrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_eyebrow)
	BattleDots.attach_text(_eyebrow)
	add_child(_backing)
	message.theme_type_variation = "TitleLabel"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 26)
	message.position = Vector2(0, 24)
	message.size = Vector2(_WIDTH, 36)
	add_child(message)
	BattleDots.attach_text(message, true)
	add_child(BrassRule.make_line(Vector2(0, 63), _WIDTH, 0.5))
	add_child(BrassRule.make_diamond(Vector2(0, 57), _WIDTH))
	refresh_look()


## 픽셀 배너: 어두운 띠가 막·층 글자까지 덮고(글자는 띠 위로), 띠 끝이 회색으로 뜨지 않게 검정으로 사라진다.
func refresh_look() -> void:
	var on := PixelSprite.enabled
	_eyebrow.z_index = 1 if on else 0
	_eyebrow.position.y = 3.0 if on else 6.0
	_backing.position.y = 0.0 if on else 18.0
	_backing.size.y = 66.0 if on else 48.0
	var gradient: Gradient = (_backing.texture as GradientTexture1D).gradient
	for i: int in [0, 2]:
		gradient.set_color(i, Color(0, 0, 0, 0) if on else Color.TRANSPARENT)
