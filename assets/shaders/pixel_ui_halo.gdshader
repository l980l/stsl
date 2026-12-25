// 챕터 카드 뒤 금빛 후광 — sacred_theme.gd 의 옛 셰이더와 같은 모양을 2px 점과 디더로 그린다
shader_type canvas_item;

uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float radius : hint_range(0.0, 1.0) = 1.0;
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
	float t = clamp(length((uv - vec2(0.5, 0.35)) * vec2(1.0, 1.5)) / 0.55, 0.0, 1.0);
	float fall = (exp(-pow(t / 0.20, 2.0)) + exp(-pow(t / 0.50, 2.0)) * 0.60 + exp(-pow(t / 0.95, 2.0)) * 0.30) / 1.90;
	float reveal = smoothstep(radius + 0.20, radius - 0.20, t);
	float a = fall * reveal * 0.40 * opacity;
	COLOR.rgb = vec3(0.788, 0.659, 0.298);
	COLOR.a = floor(max(a / 0.05 - 0.12, 0.0) + dither(cell)) * 0.05;
}
