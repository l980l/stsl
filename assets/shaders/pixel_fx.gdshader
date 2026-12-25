// 이펙트 한 겹을 손으로 찍은 도트처럼 바꾼다 (scenes/vfx/pixel_fx.gd).
// 투명 배경에 그려진 원래 크기의 이펙트(fx_tex)를 2×2 칸마다 점 하나로 줄이면서
// 번짐은 몇 단계 띠로, 띠 사이는 점 섞기로, 색은 적은 단계로 끊는다. 가장자리는 단단하다.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D fx_tex : filter_nearest, repeat_disable;
uniform vec2 phase = vec2(0.0);  // 점 섞기 무늬를 월드에 붙인다
float bayer(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0 - 0.5;
}

float strength(vec4 c) {
	return max(c.a, max(c.r, max(c.g, c.b)));
}

// 번짐의 세기를 네 단계로 끊는다
float band(float k) {
	return k < 0.07 ? 0.0 : (k < 0.17 ? 0.16 : (k < 0.34 ? 0.34 : (k < 0.55 ? 0.66 : 1.0)));
}

void fragment() {
	ivec2 cell = ivec2(FRAGCOORD.xy);
	// 네 점 가운데 가장 진한 것을 쓴다 — 얇은 선과 작은 불티가 끊기지 않는다
	vec4 c = vec4(0.0);
	float s = -1.0;
	for (int i = 0; i < 4; i++) {
		vec4 t = texelFetch(fx_tex, cell * 2 + ivec2(i & 1, i >> 1), 0);
		float k = strength(t);
		if (k > s) { s = k; c = t; }
	}
	float d = bayer(vec2(cell) + phase) * 0.09;  // 띠의 경계만 점으로 섞는다
	float light = band(s + d);
	vec3 rgb = clamp(c.rgb / max(s, 0.001), 0.0, 1.0);
	float v = max(rgb.r, max(rgb.g, rgb.b));
	// 색조는 그대로 두고 짙기만 끊는다 — 이펙트마다 몇 가지 색만 남고, 흰빛에 초록·분홍 얼룩이 끼지 않는다
	vec3 tint = rgb / max(v, 0.001);
	float sat = 1.0 - min(tint.r, min(tint.g, tint.b));
	tint = 1.0 - (1.0 - tint) * (floor(sat * 8.0 + 0.5) / 8.0 / max(sat, 0.001));
	// 속이 찬 색은 두 단계 — 어두운 겉 / 밝은 속
	v = floor(v * (light == 1.0 && s + d < 0.78 ? 0.84 : 1.0) * 7.0 + 0.5) / 7.0;
	// 색은 빛의 세기만큼 더하고, 뒤를 가리는 정도는 따로 끊는다 — 더하기로 그린 빛기둥은 원래처럼 캐릭터가 비친다
	COLOR = vec4(tint * v * light, min(band(c.a + d), light));
}
