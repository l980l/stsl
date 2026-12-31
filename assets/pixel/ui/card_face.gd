# assets/pixel/ui/card_face.gd
# 카드 앞면의 틀·모서리·구분선을 도트로 그리고, 카드 글자를 맞춘다 (card_scene_v2.gd 가 쓴다).
# 카드는 화면마다 0.7~1.5배로 놓인다. 도트가 뭉개지지 않게, 배율을 거꾸로 걸어 화면의 실제 픽셀 위에 그린다.
extends Control

const PixelBox := preload("res://assets/pixel/ui/pixel_box.gd")
const PixelUi := preload("res://assets/pixel/ui/pixel_ui.gd")
const DOT := 2.0
const CARD := Vector2(196, 280)
const ART := Rect2(14, 44.8, 168, 140)

var k := 1.0  # 카드 1px 이 화면에서 차지하는 px
var frame_box: StyleBoxFlat
var tint := Color.WHITE  # 영웅 색
var lift := 0.0  # 긴 설명이 들어가게 그림 아래쪽과 구분선을 올린 만큼 (카드 px)


func _init() -> void:
	name = "PixelFace"
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 카드 안의 자리 r 을 화면 픽셀 격자에 맞춰 node 에 준다. sharp: 기울지 않아 정수 자리에 놓을 수 있다.
## zoom: 글자를 몇 배로 크게 그려 줄일지 (기운 카드의 계단 줄이기)
static func place(
		node: Control, r: Rect2, card: Control, scale_now: float, sharp: bool, zoom: float = 1.0
) -> void:
	var p := r.position * scale_now
	var e := r.end * scale_now
	if sharp:
		var o := card.get_global_transform().origin
		p = (o + p).round() - o
		e = (o + e).round() - o
	node.pivot_offset = Vector2.ZERO
	node.scale = Vector2.ONE / (scale_now * zoom)
	node.position = p / scale_now
	node.size = (e - p) * zoom


## 칸(화면 px)에 들어가는 가장 큰 글꼴을 고른다. [글꼴, 크기, 줄 사이]. 도트로는 안 들어가면 빈 배열.
## even: 같은 크기가 둘이면 좁은 쪽만 써서 카드마다 글자 폭이 들쭉날쭉하지 않게 한다. least: 이보다 작은 글꼴은 안 쓴다.
## narrow: false 면 폭이 좁은 글꼴을 건너뛴다.
## 큰 글자는 줄 사이가 넉넉할 때만 쓴다. 12px 이하는 줄을 붙여서라도 크기를 지킨다.
static func pick(text: String, locale: String, want: float, box: Vector2, wrap: bool,
		even: bool = false, least: int = 0, narrow: bool = true) -> Array:
	var rows := PixelUi.card_fonts(locale)
	for i in rows.size():
		var c: Array = rows[i]
		if (
				c[1] > want
				or c[1] < least
				or (even and i + 1 < rows.size() and rows[i + 1][1] == c[1])
				or (not narrow and c[0].has_meta("_narrow"))
		):
			continue
		var airy := maxi(1, roundi(c[1] * 0.15))
		for gap: int in ([airy, 0] if c[1] <= 12 else [airy]):
			if fits(text, c[0], c[1], c[2] + gap, box, wrap):
				return [c[0], c[1], gap]
	return []


static func fits(text: String, font: Font, px: int, line: float, box: Vector2, wrap: bool) -> bool:
	if not wrap:
		return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= box.x
	var para := TextParagraph.new()
	para.width = box.x
	para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	para.add_string(text, font, px)
	if para.get_line_count() * line - 1.0 > box.y:
		return false
	for i in para.get_line_count():
		if para.get_line_width(i) > box.x + 1.0:
			return false
	return true


func _dots(v: float) -> float:
	return maxf(1.0, roundf(v * k / DOT)) * DOT


func _draw() -> void:
	if frame_box == null:
		return
	var full := Rect2(Vector2.ZERO, size)
	draw_style_box(PixelBox.wrap(frame_box), full)
	# 아래로 갈수록 어두운 그늘을 여섯 단으로
	var band := floorf((size.y - DOT * 2.0) / (6.0 * DOT)) * DOT
	for i in range(1, 6):
		draw_rect(
				Rect2(DOT, size.y - DOT * 2.0 - band * (6 - i), size.x - DOT * 2.0, band),
				Color(0.027, 0.027, 0.039, 0.07 * i)
		)
	var gap := _dots(7.0)
	_ring(full.grow(-gap), Color(0.965, 0.945, 0.902, 0.08))
	# 네 모서리 꺾쇠
	var a := _dots(4.2)
	var n := _dots(11.2)
	for right: bool in [false, true]:
		for low: bool in [false, true]:
			var x := size.x - a - n if right else a
			var y := size.y - a - n if low else a
			draw_rect(Rect2(x, size.y - a - DOT if low else a, n, DOT), tint)
			draw_rect(
					Rect2(size.x - a - DOT if right else a, y if low else y + DOT, DOT, n - DOT),
					tint
			)
	# 삽화 테두리: 그림은 위에 그대로 얹히고 바깥 한 점만 보인다
	var art := Rect2((ART.position * k).round(), Vector2.ZERO)
	art.end = ((ART.end - Vector2(0, lift)) * k).round()
	draw_rect(art.grow(-1.0), Color.BLACK)
	_ring(art.grow(DOT), tint.darkened(0.5))
	# 구분선: 보석 쪽이 진하고 바깥으로 여섯 단 옅어진다
	var mid := roundf((192.0 - lift) * k / DOT) * DOT
	var c := roundf(size.x * 0.5)
	var from := _dots(9.0)
	var step := _dots(8.0)
	for i in 6:
		var col := Color(tint, 0.7 * (1.0 - i / 6.0))
		draw_rect(Rect2(c + from + i * step, mid, step, DOT), col)
		draw_rect(Rect2(c - from - (i + 1) * step, mid, step, DOT), col)


func _ring(r: Rect2, col: Color) -> void:
	draw_rect(Rect2(r.position, Vector2(r.size.x, DOT)), col)
	draw_rect(Rect2(r.position.x, r.end.y - DOT, r.size.x, DOT), col)
	draw_rect(Rect2(r.position.x, r.position.y + DOT, DOT, r.size.y - DOT * 2.0), col)
	draw_rect(Rect2(r.end.x - DOT, r.position.y + DOT, DOT, r.size.y - DOT * 2.0), col)
