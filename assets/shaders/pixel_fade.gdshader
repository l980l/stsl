// 도트 그림 위에 덮는 그라데이션(어둠·빛)을 같은 점 크기로 끊는다. size 는 덮는 칸의 크기.
shader_type canvas_item;

uniform vec2 size = vec2(1920.0, 1080.0);
uniform float dot_px = 2.0;
uniform float steps = 14.0;

float dither(vec2 p) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(m[int(mod(p.y, 4.0)) * 4 + int(mod(p.x, 4.0))]) + 0.5) / 16.0;
}

void fragment() {
	vec2 cell = floor(UV * size / dot_px);
	vec4 c = texture(TEXTURE, (cell + 0.5) * dot_px / size);
	COLOR = vec4(c.rgb, floor(c.a * steps + dither(cell)) / steps);
}
