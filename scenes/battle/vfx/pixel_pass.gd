# scenes/battle/vfx/pixel_pass.gd
# 화면 픽셀화 — 배경과 이펙트를 캐릭터와 같은 점 크기로 보이게 한다. 이름·HP·카드는 이 위에 그려져 또렷하다.
# 반격 이펙트도 화면을 읽으므로, 이펙트까지 그려진 화면을 새로 담는다 (BackBufferCopy).
extends BackBufferCopy

const Layout := preload("res://scenes/battle/battle_layout.gd")
const PixelFx := preload("res://scenes/vfx/pixel_fx.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _SHADER := preload("res://assets/shaders/pixel_pass.gdshader")
const _Z := 1199

var fx := PixelFx.new()  # 이펙트를 도트로 바꿔 그리는 겹

var _material := ShaderMaterial.new()


func _init(ui_layer: CanvasLayer) -> void:
	copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	z_index = _Z
	var rect := ColorRect.new()
	# 킬캠이 구석을 비춰도 빈 곳이 없게 넉넉히
	rect.position = Vector2(-Layout.WINDOW_W, -Layout.WINDOW_H)
	rect.size = Vector2(Layout.WINDOW_W, Layout.WINDOW_H) * 3.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material.shader = _SHADER
	rect.material = _material
	add_child(rect)
	fx.setup(ui_layer)
	add_child(fx)


func _ready() -> void:
	# 이펙트가 처음 나올 때 큰 화면을 만드느라 멈추지 않게 미리 만든다
	fx.layer_for(PixelFx.Z_FRONT, false)
	update()


## 점 격자를 월드에 붙인다 — 카메라가 움직이거나 커져도 점이 캐릭터의 점과 맞는다.
func update() -> void:
	visible = PixelSprite.enabled
	var xf := get_viewport().get_final_transform() * get_canvas_transform()
	_material.set_shader_parameter("dot_px", PixelSprite.DOT * xf.get_scale().x)
	_material.set_shader_parameter("origin", xf.origin)
