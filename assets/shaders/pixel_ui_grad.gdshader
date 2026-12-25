// 그라데이션 텍스처를 2px 점으로 끊고 알파를 디더로 나눈다. 2px 보다 가는 선은 2px 로 늘린다.
shader_type canvas_item;

uniform vec2 size = vec2(100.0, 100.0);
uniform bool dithered = true;
uniform float steps = 16.0;
varying vec2 v;

float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0;
}

void vertex() {
	vec2 full = max(size, vec2(2.0));
	VERTEX += UV * (full - size);
	v = UV * full;
}

void fragment() {
	if (dithered) {
		vec2 cell = floor(v / 2.0);
		vec4 c = texture(TEXTURE, clamp((cell * 2.0 + 1.0) / max(size, vec2(2.0)), 0.0, 1.0));
		COLOR = vec4(c.rgb, floor(c.a * steps + dither(cell)) / steps);
	}
}
