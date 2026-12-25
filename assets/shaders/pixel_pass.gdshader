// 화면을 캐릭터와 같은 점 크기로 다시 그린다 (battle_scene._setup_pixel_pass).
// dot_px: 점 하나의 화면 크기, origin: 월드 원점의 화면 위치 — 점 격자를 월드에 붙여 카메라가 움직여도 점이 흐르지 않는다.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float dot_px = 2.0;
uniform vec2 origin = vec2(0.0);
uniform float tones = 32.0;  // 색 하나의 단계 수 — tools/pixel/build.py 의 TONES 와 같아야 한다

// 4×4 점 섞기 무늬 — 단계 사이의 띠를 점으로 풀어 준다
float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0 - 0.5;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 cell = floor((SCREEN_UV * res - origin) / dot_px);
	vec3 c = textureLod(screen_tex, ((cell + 0.5) * dot_px + origin) / res, 0.0).rgb;
	COLOR = vec4(clamp(floor(c * tones + 0.5 + dither(cell) * 0.7) / tones, 0.0, 1.0), 1.0);
}
