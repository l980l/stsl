// 배경의 빗금 격자 — sacred_theme.gd 의 옛 셰이더와 같은 간격을 2px 점 계단으로 그린다
shader_type canvas_item;

uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float line_alpha : hint_range(0.0, 0.2) = 0.025;
uniform float period : hint_range(8.0, 96.0) = 36.0;
uniform vec4 line_color : source_color = vec4(0.831, 0.663, 0.282, 1.0);
varying vec2 v;

void vertex() {
	v = VERTEX;
}

void fragment() {
	vec2 cell = floor(v / 2.0);
	float n = floor(period / 2.0);
	bool on = mod(cell.x + cell.y, n) < 0.5 || mod(cell.x - cell.y + n * 1000.0, n) < 0.5;
	COLOR = vec4(line_color.rgb, on ? line_alpha * opacity : 0.0);
}
