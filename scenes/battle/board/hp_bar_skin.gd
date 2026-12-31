# scenes/battle/board/hp_bar_skin.gd
# HP 막대들이 함께 쓰는 그림. 막대마다 새로 만들지 않고 처음 쓸 때 한 번 만들어 나눠 쓴다.
extends RefCounted

const _BLOOM_CODE := """shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.5) = 0.4;
uniform vec4 glow_color : source_color = vec4(0.85, 0.16, 0.19, 1.0);
uniform vec2 inner = vec2(0.18, 0.45);
void fragment() {
	vec2 d = abs(UV - vec2(0.5)) - (vec2(0.5) - inner);
	float outside = step(0.0, max(d.x, d.y));
	vec2 dn = max(d, vec2(0.0)) / inner;
	float t = length(dn);
	float alpha = smoothstep(1.0, 0.0, t) * intensity * outside;
	COLOR = vec4(glow_color.rgb, alpha);
}
"""

var _cache: Dictionary = {}


func gradient(state: String) -> GradientTexture1D:
	if _cache.has(state):
		return _cache[state]
	# Gradient.new()는 기본 2점(0=검정, 1=흰색) — 두 점 모두 덮어써야 흰색 방지
	var g := Gradient.new()
	match state:
		"std_normal":
			g.set_color(0, SacredPalette.BLOOD_700)
			g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BLOOD_400)
			g.set_offset(1, 1.0)
			g.add_point(0.6, SacredPalette.BLOOD_500)
		"std_low":
			g.set_color(0, SacredPalette.BLOOD_600)
			g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BLOOD_400)
			g.set_offset(1, 1.0)
		"std_crit":
			g.set_color(0, SacredPalette.BLOOD_500)
			g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BLOOD_300)
			g.set_offset(1, 1.0)
		"boss":
			g.set_color(0, SacredPalette.BLOOD_700)
			g.set_offset(0, 0.0)
			g.set_color(1, SacredPalette.BRASS_500)
			g.set_offset(1, 1.0)
			g.add_point(0.5, SacredPalette.BLOOD_500)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	_cache[state] = tex
	return tex


func highlight() -> GradientTexture2D:
	if _cache.has("highlight"):
		return _cache["highlight"]
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.92, 0.82, 0.20))
	g.set_color(1, Color(1.0, 0.92, 0.82, 0.0))
	g.set_offset(0, 0.0)
	g.set_offset(1, 1.0)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 0.5)
	tex.width = 4
	tex.height = 32
	_cache["highlight"] = tex
	return tex


func shield() -> ImageTexture:
	if _cache.has("shield"):
		return _cache["shield"]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	var c1: Color = SacredPalette.BONE_300
	var c2: Color = SacredPalette.BONE_400
	for y in range(12):
		for x in range(12):
			var d: int = (x + y) % 6
			img.set_pixel(x, y, c1 if d < 3 else c2)
	var tex := ImageTexture.create_from_image(img)
	_cache["shield"] = tex
	return tex


func bloom_shader() -> Shader:
	if _cache.has("bloom_shader"):
		return _cache["bloom_shader"]
	var sh := Shader.new()
	sh.code = _BLOOM_CODE
	_cache["bloom_shader"] = sh
	return sh
