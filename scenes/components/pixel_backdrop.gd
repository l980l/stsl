# scenes/components/pixel_backdrop.gd
# 전투가 아닌 화면의 배경을 도트로 바꾼다. 배경 층만 건드리므로 글자·버튼·카드는 그대로 또렷하다.
# Shift+J 로 끄면(PixelSprite.enabled = false) 아무것도 하지 않아 옛 배경이 나온다.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _BACKDROP := preload("res://assets/shaders/pixel_backdrop.gdshader")
const _FADE := preload("res://assets/shaders/pixel_fade.gdshader")


# 바탕색 + 빛 번짐(없으면 null) + 사선 무늬 세 장을 바탕 한 장으로 합쳐 그린다.
static func apply(bg: ColorRect, bloom: ColorRect, hatch: ColorRect) -> void:
	if not PixelSprite.enabled:
		return
	var mat := ShaderMaterial.new()
	mat.shader = _BACKDROP
	mat.set_shader_parameter("base", bg.color)
	mat.set_shader_parameter("dot_px", PixelSprite.DOT)
	if bloom != null:
		mat.set_shader_parameter("bloom_h", bloom.size.y)
		for key in ["focus_y", "aspect"]:
			mat.set_shader_parameter(
					key, (bloom.material as ShaderMaterial).get_shader_parameter(key)
			)
		bloom.visible = false
	hatch.visible = false
	bg.material = mat


# 배경 그림을 assets/pixel/bg/ 의 도트 그림으로 바꾼다. 도트 그림이 없으면 옛 그림을 쓴다.
static func picture(rect: TextureRect, path: String) -> void:
	var pixel := "res://assets/pixel/bg/" + path.get_file()
	if PixelSprite.enabled and ResourceLoader.exists(pixel):
		rect.texture = load(pixel)
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	else:
		rect.texture = load(path)


# 도트 그림 위에 덮는 그라데이션도 점으로 끊는다.
static func fade(rect: TextureRect) -> void:
	if not PixelSprite.enabled:
		return
	var mat := ShaderMaterial.new()
	mat.shader = _FADE
	mat.set_shader_parameter("size", rect.size)
	mat.set_shader_parameter("dot_px", PixelSprite.DOT)
	rect.material = mat


# 화면 전체 바탕(잉크색 + 위쪽 빛 번짐 + 사선 무늬)을 parent에 깐다.
static func build(
	parent: Node,
	color: Color = SacredPalette.INK_1000,
	bloom_h: float = 560.0,
	focus_y: float = 0.0,
	aspect: Vector2 = Vector2(1.0, 2.5),
) -> void:
	var bg := ColorRect.new()
	bg.color = color
	bg.size = Vector2(1920.0, 1080.0)
	parent.add_child(bg)
	cover(bg, bloom_h, focus_y, aspect)


# 이미 있는 바탕색 위에 빛 번짐과 사선 무늬를 얹는다.
static func cover(
	bg: ColorRect,
	bloom_h: float = 560.0,
	focus_y: float = 0.0,
	aspect: Vector2 = Vector2(1.0, 2.5),
) -> void:
	var bloom := SacredTheme.make_top_ellipse_bloom(focus_y, aspect)
	bloom.size = Vector2(1920.0, bloom_h)
	bg.get_parent().add_child(bloom)

	var hatch := SacredTheme.make_crosshatch_overlay()
	hatch.size = Vector2(1920.0, 1080.0)
	bg.get_parent().add_child(hatch)
	apply(bg, bloom, hatch)
