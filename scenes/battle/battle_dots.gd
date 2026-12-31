# scenes/battle/battle_dots.gd
# 전투 화면의 글자·HP 막대를 화면 점에 딱 맞춰 다시 그린다 (픽셀 모양일 때만).
# 이름·HP·의도는 카메라 확대(1.5배)를 같이 받아 도트 글꼴의 점이 들쭉날쭉해진다.
# 원래 노드(글·자리·색·보임)는 그대로 두고, 그 위에 화면 좌표로 또렷하게 그린다.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const PixelUi := preload("res://assets/pixel/ui/pixel_ui.gd")
const EDGE := Color(0.04, 0.03, 0.06)
const TIERS: Array[int] = [20, 24, 36, 48, 60, 72, 96, 120, 132]
const SMALL_TIERS: Array[int] = [15, 12, 10]
const ASK := {24: 26, 15: 16}  # PixelUi 에 이 크기를 달라고 해야 그 칸이 나온다

static var _chevrons := {}


## 라벨 글자를 외곽선 있는 도트 글자로 바꿔 그린다.
## keep_size: 화면에 고정된 라벨. 이미 정해진 도트 크기를 그대로 쓴다.
## free_width: 라벨 폭에 맞춰 줄이지 않는다 (팝업).
static func attach_text(lbl: Label, keep_size: bool = false, free_width: bool = false) -> void:
	var t := DotText.new()
	t.lbl = lbl
	t.keep_size = keep_size
	t.free_width = free_width
	lbl.add_child(t)


## 카메라가 커지고 작아질 때 쓰는 글꼴 크기를 미리 만든다. 글꼴 하나를 처음 쓸 때 25ms 쯤 걸린다.
static func warm_fonts() -> void:
	var locale := TranslationServer.get_locale()
	for t: int in TIERS + SMALL_TIERS:
		if t <= 72:
			var ask: int = ASK.get(t, t)
			PixelUi.font(ask, locale).get_string_size(
					"0", HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUi.snap_size(ask, locale)
			)


static func attach_bar(wrapper: Control, is_boss: bool, notches: Array) -> void:
	var b := DotBar.new()
	b.bar = wrapper
	b.is_boss = is_boss
	b.notches = notches
	b.z_index = 6  # 원래 테두리(5) 위
	wrapper.add_child(b)


## 끌기 화살표 하나. 점 half 개 크기, 열여섯 방향 가운데 가까운 쪽으로 미리 그려 둔다. 흰색이라 modulate 로 물들인다.
static func chevron(half: int, angle: float) -> ImageTexture:
	var turn := posmod(roundi(angle / TAU * 16.0), 16)
	var key := half * 16 + turn
	if _chevrons.has(key):
		return _chevrons[key]
	var r := half + 3
	var img := Image.create(r * 2 + 1, r * 2 + 1, false, Image.FORMAT_RGBA8)
	var thick := maxf(1.0, half * 0.32)
	for pass_edge: bool in [true, false]:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := Vector2(x, y).rotated(-turn * TAU / 16.0)
				var grow := 1.0 if pass_edge else 0.0
				if (
						absf(q.y) <= half * 0.85 + grow
						and absf(q.x - (half * 0.5 - absf(q.y))) <= thick + grow * 1.4
				):
					img.set_pixel(x + r, y + r, EDGE if pass_edge else Color.WHITE)
	_chevrons[key] = ImageTexture.create_from_image(img)
	return _chevrons[key]


# 노드를 화면의 정수 자리에 놓고, 부모가 받은 확대를 되돌려 1 = 화면 unit 픽셀로 만든다.
# (Control 이 아니라 Node2D: Control 은 제 크기 칸이 화면 밖이면 통째로 안 그려진다)
class Pinned extends Node2D:
	func _pin(xf: Transform2D, unit: float) -> void:
		var zoom := maxf(xf.get_scale().x, 0.01)
		position = (xf.origin.round() - xf.origin) / zoom
		scale = Vector2.ONE * unit / zoom


class DotText extends Pinned:
	var lbl: Label
	var keep_size := false
	var free_width := false
	var _seen: Array = []

	func _ready() -> void:
		_process(0.0)

	func _process(_delta: float) -> void:
		visible = PixelSprite.enabled
		lbl.self_modulate.a = 0.0 if visible else 1.0
		if not is_visible_in_tree():
			return
		var beside: Label = _beside()
		var now := [lbl.get_global_transform_with_canvas(), lbl.text, lbl.size, lbl.get_meta(
				"icon_marks", []
		),
			_base_size(), lbl.get_theme_color("font_color"), TranslationServer.get_locale(),
			beside.text if beside != null and beside.visible else ""]
		if now != _seen:
			_seen = now
			_pin(now[0], 1.0)
			queue_redraw()

	func _beside() -> Label:
		return lbl.get_meta("dot_beside") if lbl.has_meta("dot_beside") else null

	func _base_size() -> int:
		return lbl.get_meta("_px_font_size", [lbl.get_theme_font_size("font_size")])[0]

	# 글을 [그림 또는 글] 조각으로 나눈다. IconUtils.set_label_icons 가 그림 자리를 빈칸으로 비워 둔다.
	func _parts(from: Label) -> Array:
		var out: Array = []
		var done := 0
		for mark: Array in from.get_meta("icon_marks", []):
			var at: int = mark[1].length()
			out.append(from.text.substr(done, at - done))
			out.append(mark[0])
			done = at
			while done < from.text.length() and from.text[done] == "\u00a0":
				done += 1
		out.append(from.text.substr(done))
		return out

	func _parts_width(parts: Array, font: Font, size_px: int, zoom: float) -> float:
		var w := 0.0
		for p in parts:
			w += p.get_width() * _icon_dot(zoom) + 4.0 if p is Texture2D \
				else font.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		return w

	func _icon_dot(zoom: float) -> float:
		return maxf(2.0, roundf(2.0 * zoom))

	func _sizes(zoom: float) -> Array[int]:
		var out: Array[int] = []
		if keep_size:
			out.append(_base_size())
			return out
		var want := _base_size() * zoom
		var best := 0
		for t in TIERS:
			if t == 20 and zoom > 1.25:
				continue
			if best == 0 or absf(t - want) <= absf(best - want):
				best = t
		out.append(best)
		if not free_width and not (lbl.get_parent() is Container):  # 자리가 좁으면 한 칸씩 줄인다
			for i in range(TIERS.size() - 1, -1, -1):
				if TIERS[i] < best:
					out.append(TIERS[i])
			out.append_array(SMALL_TIERS)
		return out

	func _draw() -> void:
		var xf := lbl.get_global_transform_with_canvas()
		var zoom := xf.get_scale().x
		if zoom < 0.05 or lbl.text.is_empty():
			return
		var box := Rect2(Vector2.ZERO, lbl.size * zoom)  # 화면 픽셀 단위
		var beside: Label = _beside()
		var parts := _parts(lbl)
		var font: Font
		var px := 0
		for t in _sizes(zoom):
			var ask: int = t if keep_size else ASK.get(t, t)
			font = PixelUi.font(ask, TranslationServer.get_locale())
			px = PixelUi.snap_size(ask, TranslationServer.get_locale())
			var room := box.size.x
			if beside != null and beside.visible and beside.text != "":
				room -= _parts_width(_parts(beside), font, px, zoom) + 6.0
			if lbl.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and beside == null:
				room *= 1.12  # 이름은 막대보다 조금 넓어도 된다. 한 칸 줄면 획이 얇아진다
			if keep_size or _parts_width(parts, font, px, zoom) <= room:
				break
		if beside != null and beside.visible and beside.text != "":
			var taken := _parts_width(_parts(beside), font, px, zoom) + 6.0
			box.position.x += taken
			box.size.x -= taken
		var dot := clampi(roundi(px / 12.0), 1, 4)
		var ink: Color = lbl.get_meta("dot_color", lbl.get_theme_color("font_color"))
		var edge := (
				lbl.get_theme_color("font_outline_color")
				if lbl.has_theme_color_override("font_outline_color")
				else EDGE
		)
		edge.a = 1.0
		var up := font.get_ascent(px)
		var line_h := font.get_height(px)
		if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF and keep_size:
			var all := font.get_multiline_string_size(
					lbl.text, lbl.horizontal_alignment, box.size.x, px
			)
			var at := Vector2(box.position.x, box.get_center().y - all.y * 0.5 + up).round()
			for o in _ring(dot):
				draw_multiline_string(
						font, at + o, lbl.text, lbl.horizontal_alignment, box.size.x, px, -1, edge
				)
			draw_multiline_string(
					font, at, lbl.text, lbl.horizontal_alignment, box.size.x, px, -1, ink
			)
			return
		var rows: Array = [parts] if parts.size() > 1 else Array(lbl.text.split("\n")).map(
				func(l: String) -> Array: return [l]
		)
		var y := box.get_center().y - line_h * rows.size() * 0.5
		for row: Array in rows:
			var x := box.position.x
			var free := box.size.x - _parts_width(row, font, px, zoom)
			if lbl.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
				x += free * 0.5
			elif lbl.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
				x += free
			if lbl.has_meta("dot_avoid"):  # 오른쪽 시그니처 그림과 겹치면 왼쪽으로 비킨다
				var other := (lbl.get_meta(
						"dot_avoid"
				) as Control).get_global_transform_with_canvas()
				var mine := lbl.get_global_transform_with_canvas().origin
				var gap := other.origin - mine
				if gap.y < y + line_h and gap.y + 28.0 * other.get_scale().y > y:
					x = minf(x, gap.x - 4.0 - _parts_width(row, font, px, zoom))
			for p in row:
				if p is Texture2D:
					var sz: Vector2 = p.get_size() * _icon_dot(zoom)
					var m := lbl.modulate  # 글자 색조가 그림에 묻지 않게
					draw_texture_rect(p, Rect2(
							Vector2(x, y + (line_h - sz.y) * 0.5).round(), sz
					), false,
						Color(1.0 / maxf(m.r, 0.01), 1.0 / maxf(m.g, 0.01), 1.0 / maxf(m.b, 0.01)))
					x += sz.x + 4.0
				elif p != "":
					var at := Vector2(x, y + up).round()
					for o in _ring(dot):
						draw_string(font, at + o, p, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge)
					draw_string(font, at, p, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
					x += font.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			y += line_h

	# 글자 둘레 여덟 방향으로 한 점씩
	func _ring(dot: int) -> Array[Vector2]:
		var out: Array[Vector2] = []
		for dy in [-dot, 0, dot]:
			for dx in [-dot, 0, dot]:
				if dx != 0 or dy != 0:
					out.append(Vector2(dx, dy))
		return out


class DotBar extends Pinned:
	var bar: Control
	var is_boss := false
	var notches: Array = []
	var _seen: Array = []

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_process(0.0)

	func _process(_delta: float) -> void:
		visible = PixelSprite.enabled
		var fill: TextureRect = bar.get_node("Fill")
		fill.get_node("Bloom").visible = not visible
		if not is_visible_in_tree():
			return
		var ghost: ColorRect = bar.get_node("Ghost")
		var shield: TextureRect = bar.get_node("Shield")
		var now := [
			bar.get_global_transform_with_canvas(),
			fill.size.x,
			fill.texture,
			ghost.position.x,
			ghost.size.x,
			shield.visible,
			shield.position.x,
			shield.size.x,
			_glow(),
		]
		if now != _seen:
			_seen = now
			_pin(now[0], _dot(now[0]))
			queue_redraw()

	func _dot(xf: Transform2D) -> float:
		return maxf(2.0, roundf(2.0 * xf.get_scale().x))

	# 체력이 낮을 때 숨 쉬는 빛의 세기. 열 단계로 끊는다.
	func _glow() -> float:
		var mat := bar.get_node("Fill/Bloom").material as ShaderMaterial
		return snappedf(float(mat.get_shader_parameter("intensity")), 0.12)

	func _draw() -> void:
		var xf := bar.get_global_transform_with_canvas()
		var zoom := xf.get_scale().x
		if zoom < 0.05:
			return
		var dot := _dot(xf)  # 여기부터 1 = 한 점
		var w := roundi(bar.size.x * zoom / dot)
		var h := roundi(bar.size.y * zoom / dot)
		var per := w / bar.size.x
		var fill: TextureRect = bar.get_node("Fill")
		var ghost: ColorRect = bar.get_node("Ghost")
		var shield: TextureRect = bar.get_node("Shield")
		var end := clampi(roundi(fill.size.x * per), 0, w - 1)
		if fill.size.x > 0.0:
			end = maxi(end, 3)
		var glow := _glow()
		if glow > 0.0 and end > 0:
			var hue: Color = (fill.get_node(
					"Bloom"
			).material as ShaderMaterial).get_shader_parameter("glow_color")
			for ring in [[3, 0.22], [2, 0.45]]:
				var g: int = ring[0]
				draw_rect(
						Rect2(-g + 1, -g, end + g * 2 - 2, h + g * 2),
						Color(hue, minf(glow * ring[1], 1.0))
				)
				draw_rect(
						Rect2(-g, -g + 1, end + g * 2, h + g * 2 - 2),
						Color(hue, minf(glow * ring[1], 1.0))
				)
		draw_rect(Rect2(-1, 0, w + 2, h), EDGE)
		draw_rect(Rect2(0, -1, w, h + 2), EDGE)
		draw_rect(
				Rect2(0, 0, w, h), SacredPalette.BRASS_500 if is_boss else SacredPalette.BRASS_700
		)
		draw_rect(Rect2(1, 1, w - 2, h - 2), SacredPalette.INK_1000)
		var grad: Gradient = (fill.texture as GradientTexture1D).gradient
		var x := 1
		while x < end:  # 다섯 점마다 한 색
			var run := mini(5, end - x)
			var c := grad.sample((x + run * 0.5) / float(end))
			draw_rect(Rect2(x, 1, run, h - 2), c)
			draw_rect(Rect2(x, 1, run, 1), c.lightened(0.3))
			draw_rect(Rect2(x, h - 2, run, 1), c.darkened(0.35))
			x += run
		_cell_rect(
				ghost.position.x * per,
				ghost.size.x * per,
				w,
				h,
				Color(ghost.color, ghost.color.a * ghost.modulate.a)
		)
		if shield.visible:
			var a := maxi(1, roundi(shield.position.x * per))
			var b := mini(w - 1, roundi((shield.position.x + shield.size.x) * per))
			if b > a:
				draw_texture_rect_region(
						shield.texture, Rect2(a, 1, b - a, h - 2), Rect2(0, 0, b - a, h - 2)
				)
		var line := Color(0.91, 0.78, 0.47, 0.4) if is_boss else Color(0, 0, 0, 0.6)
		for pct: float in notches:
			draw_rect(Rect2(roundi(w * pct / 100.0), 1, 1, h - 2), line)

	func _cell_rect(from: float, width: float, w: int, h: int, color: Color) -> void:
		var a := maxi(1, roundi(from))
		var b := mini(w - 1, roundi(from + width))
		if b > a:
			draw_rect(Rect2(a, 1, b - a, h - 2), color)
