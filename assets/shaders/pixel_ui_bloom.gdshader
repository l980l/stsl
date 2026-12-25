// 화면 위쪽 금빛 번짐 — sacred_theme.gd 의 옛 셰이더와 같은 모양을 2px 점과 디더로 그린다
shader_type canvas_item;

uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform float focus_y : hint_range(0.0, 1.0) = 0.0;
uniform vec2 aspect = vec2(1.0, 2.5);
varying vec2 v;

float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0;
}

void vertex() {
	v = VERTEX;
}

void fragment() {
	vec2 cell = floor(v / 2.0);
	vec2 size = v / max(UV, vec2(0.00001));
	vec2 uv = (cell * 2.0 + 1.0) / size;
	float a = smoothstep(0.7, 0.0, length((uv - vec2(0.5, focus_y)) * aspect)) * 0.18 * opacity;
	COLOR.rgb = vec3(0.722, 0.565, 0.165);
	COLOR.a = floor(max(a / 0.03 - 0.12, 0.0) + dither(cell)) * 0.03;
}
