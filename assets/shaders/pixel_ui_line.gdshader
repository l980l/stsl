// 버튼 위아래 장식선 — sacred_theme.gd 의 옛 셰이더와 같은 모양을 2px 점과 디더로 그린다
shader_type canvas_item;

varying vec2 v;

float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0;
}

void vertex() {
	VERTEX.y = UV.y * 2.0;  // 1px 자리에 한 점 굵기로
	v = VERTEX;
}

void fragment() {
	vec2 cell = floor(v / 2.0);
	vec2 size = v / max(UV, vec2(0.00001));
	vec2 uv = (cell * 2.0 + 1.0) / size;
	float a = smoothstep(0.0, 0.5, uv.x) * smoothstep(1.0, 0.5, uv.x);
	COLOR.rgb = vec3(0.478, 0.361, 0.118);
	COLOR.a = floor(max(a / 0.25 - 0.12, 0.0) + dither(cell)) * 0.25;
}
