// 도트 물체의 바람 — wind_sway 와 같은 흔들림(위쪽일수록 많이)을 줄마다 점 단위로 옮긴다. 점이 기울거나 뭉개지지 않는다.
shader_type canvas_item;

uniform float reach = 2.0;   // 꼭대기가 움직이는 폭 (점)
uniform float speed = 1.0;
uniform float phase = 0.0;
uniform float foot = 0.0;    // 발밑이 그림의 몇 번째 줄인지
uniform float full = 1.0;    // 발밑에서 꼭대기까지 (점)
uniform vec2 span = vec2(0.0, 1.0);  // 이 조각이 차지하는 칸 — 옆 조각이 비치지 않게 한다

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 at = floor(UV / TEXTURE_PIXEL_SIZE);
	at.x -= round(sin(TIME * speed + phase) * reach * clamp((foot - at.y) / full, 0.0, 1.0));
	COLOR = at.x < span.x || at.x >= span.y ? vec4(0.0) : texture(TEXTURE, (at + 0.5) * TEXTURE_PIXEL_SIZE) * tint;
}
