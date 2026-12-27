// 튜토리얼에서 볼 곳만 남기고 어둡게 덮는다 (scenes/tutorial/tutorial_guide.gd).
// 가장자리는 2px 점무늬로 끊어 다른 도트 화면과 맞춘다.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 tint : source_color = vec4(0.03, 0.02, 0.07, 1.0);
uniform float strength = 0.6;
uniform vec4 holes[4];  // x, y, 너비, 높이 (화면 픽셀)
uniform int hole_count = 0;

const vec2 SIZE = vec2(1920.0, 1080.0);
const float DOT = 2.0;
const float FEATHER = 18.0;

float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0;
}

void fragment() {
	vec2 cell = floor(UV * SIZE / DOT);
	vec2 p = (cell + 0.5) * DOT;
	float away = FEATHER;
	for (int i = 0; i < hole_count; i++) {
		vec2 half_size = holes[i].zw * 0.5;
		vec2 q = abs(p - holes[i].xy - half_size) - half_size;
		away = min(away, length(max(q, vec2(0.0))));
	}
	float dark = step(dither(cell), clamp(away / FEATHER, 0.0, 1.0));
	COLOR = vec4(tint.rgb, strength * dark);
}
