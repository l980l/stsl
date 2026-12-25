// 메뉴·지도·상점 같은 화면의 바탕 (scenes/components/pixel_backdrop.gd).
// SacredTheme 의 위쪽 빛 번짐과 사선 무늬를 2px 점으로 그린다. 번짐은 몇 단계로 나눠 점으로 잇는다.
shader_type canvas_item;
render_mode unshaded;

uniform vec4 base : source_color;
uniform float bloom_h = 0.0;   // 빛 번짐의 높이 (0 이면 없음)
uniform float focus_y = 0.0;
uniform vec2 aspect = vec2(1.0, 2.5);
uniform float dot_px = 2.0;

const vec2 SIZE = vec2(1920.0, 1080.0);
const vec3 BLOOM = vec3(0.722, 0.565, 0.165);
const vec3 HATCH = vec3(0.831, 0.663, 0.282);

float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0;
}

void fragment() {
	vec2 cell = floor(UV * SIZE / dot_px);
	vec2 p = (cell + 0.5) * dot_px;
	vec3 c = base.rgb;
	if (bloom_h > 0.0 && p.y < bloom_h) {
		float d = length((p / vec2(SIZE.x, bloom_h) - vec2(0.5, focus_y)) * aspect);
		float a = floor(smoothstep(0.7, 0.0, d) * 9.0 + dither(cell)) / 9.0;
		c = mix(c, BLOOM, a * 0.18);
	}
	if (mod(cell.x + cell.y, 18.0) == 9.0 || mod(cell.x - cell.y, 18.0) == 9.0) {
		c = mix(c, HATCH, 0.03);
	}
	COLOR = vec4(c, 1.0);
}
