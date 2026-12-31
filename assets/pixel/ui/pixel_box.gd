# assets/pixel/ui/pixel_box.gd
# StyleBoxFlat 하나를 감싸 같은 색·여백·테두리를 2px 도트로 그린다. 원본을 나중에 바꿔도 따라간다.
# PixelSprite.enabled 가 false 면 원본을 그대로 그린다 (디버그 Shift+J).
extends StyleBox

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const DOT := 2.0

@export var source: StyleBoxFlat:
	set(v):
		if source != null and source.changed.is_connected(_sync):
			source.changed.disconnect(_sync)
		source = v
		if source != null:
			source.changed.connect(_sync)
			_sync()


## 같은 원본에는 같은 상자를 돌려준다. StyleBoxFlat 이 아니면 그대로 돌려준다.
static func wrap(sb: StyleBox) -> StyleBox:
	if not (sb is StyleBoxFlat):
		return sb
	var ref: WeakRef = sb.get_meta("_px_box") if sb.has_meta("_px_box") else null
	if ref != null and ref.get_ref() != null and ref.get_ref().source == sb:
		return ref.get_ref()
	var box: StyleBox = load("res://assets/pixel/ui/pixel_box.gd").new()
	box.source = sb
	sb.set_meta("_px_box", weakref(box))
	return box


func _sync() -> void:
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		set_content_margin(side, source.get_margin(side))
	emit_changed()


func _get_draw_rect(rect: Rect2) -> Rect2:
	if source == null:
		return rect
	var r := rect.grow_individual(source.expand_margin_left, source.expand_margin_top,
		source.expand_margin_right, source.expand_margin_bottom)
	return r.merge(Rect2(r.position + source.shadow_offset, r.size).grow(source.shadow_size + DOT))


func _draw(ci: RID, rect: Rect2) -> void:
	if source == null:
		return
	if not PixelSprite.enabled or source.skew != Vector2.ZERO:
		source.draw(ci, rect)
		return
	var r := rect.grow_individual(source.expand_margin_left, source.expand_margin_top,
		source.expand_margin_right, source.expand_margin_bottom)
	r = Rect2(r.position.round(), r.size.round())
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	# 가는 선으로 쓰는 상자는 한 점 굵기로 채운다
	if minf(r.size.x, r.size.y) < DOT * 2.0:
		var edge := (
				source.get_border_width_min() > 0
				or not source.draw_center
				or source.bg_color.a == 0.0
		)
		var line := source.border_color if edge else source.bg_color
		_fill(ci, Rect2(r.position, r.size.max(Vector2(DOT, DOT))), line)
		return

	var bw := [0.0, 0.0, 0.0, 0.0]  # 왼 위 오른 아래
	var any := false
	for side in 4:
		var w := source.get_border_width(side)
		bw[side] = 0.0 if w <= 0 else maxf(DOT, roundf(w / DOT) * DOT)
		any = any or w > 0
	var max_r := floorf(minf(r.size.x, r.size.y) / (DOT * 2.0))
	var full: bool = bw.min() > 0.0
	var rad := []  # 왼위 오른위 오른아래 왼아래 (점 수)
	for c in 4:
		var px := source.get_corner_radius(c)
		var d := minf(roundf(px / DOT), max_r)
		# 각진 상자도 네 면에 테두리가 있으면 모서리 한 점을 깎는다
		rad.append(maxf(d, 1.0) if px > 0 or (full and minf(r.size.x, r.size.y) >= 12.0) else 0.0)

	if source.shadow_size > 0 and source.shadow_color.a > 0.0:
		_glow(ci, r)
	# _px_bg: 도트일 때만 쓰는 바탕색 (꺼진 버튼은 뒤 그림이 비치지 않게 불투명하다)
	var bg: Color = source.get_meta("_px_bg", source.bg_color)
	if source.draw_center and bg.a > 0.0:
		_shape(ci, r, rad, [0.0, 0.0, 0.0, 0.0], bg, true)
		if full and bg.a > 0.5 and r.size.y >= 28.0 and r.size.x >= 28.0 and rad.max() <= 6.0:
			_bevel(ci, r, bw, rad)
	if any and source.border_color.a > 0.0:
		_shape(ci, r, rad, bw, source.border_color, false)


func _fill(ci: RID, r: Rect2, c: Color) -> void:
	if r.size.x > 0.0 and r.size.y > 0.0:
		RenderingServer.canvas_item_add_rect(ci, r, c)


## 반지름 n점 모서리에서 y번째 줄이 안으로 들어가는 점 수
func _inset(n: float, y: float) -> float:
	if n <= 0.0 or y >= n:
		return 0.0
	if n == 1.0:
		return 1.0
	return roundf(n - sqrt(maxf(0.0, n * n - (n - y - 0.5) * (n - y - 0.5))))


# solid: 속까지 채운다. 아니면 bw 두께의 테두리만.
func _shape(ci: RID, r: Rect2, rad: Array, bw: Array, c: Color, solid: bool) -> void:
	var top := maxf(maxf(rad[0], rad[1]), ceilf(bw[1] / DOT))
	var bottom := maxf(maxf(rad[3], rad[2]), ceilf(bw[3] / DOT))
	var rows := []  # [y, h, 줄 번호(위/아래에서), 아래쪽인지, 가운데인지]
	for i in int(top):
		rows.append([r.position.y + i * DOT, DOT, float(i), false, false])
	var mid := r.size.y - (top + bottom) * DOT
	if mid > 0.0:
		rows.append([r.position.y + top * DOT, mid, 0.0, false, true])
	for i in int(bottom):
		rows.append([r.end.y - (i + 1) * DOT, DOT, float(i), true, false])
	for row in rows:
		var lr: float = 0.0 if row[4] else (rad[3] if row[3] else rad[0])
		var rr: float = 0.0 if row[4] else (rad[2] if row[3] else rad[1])
		var x0 := r.position.x + _inset(lr, row[2]) * DOT
		var x1 := r.end.x - _inset(rr, row[2]) * DOT
		var edge: float = (bw[3] if row[3] else bw[1]) / DOT
		if solid or (not row[4] and row[2] < edge):
			_fill(ci, Rect2(x0, row[0], x1 - x0, row[1]), c)
			continue
		# 안쪽 모서리는 테두리 두께만큼 작은 원
		if bw[0] > 0.0:
			var ix: float = r.position.x + bw[0] + _inset(
					maxf(lr - bw[0] / DOT, 0.0), row[2] - edge
			) * DOT
			_fill(ci, Rect2(x0, row[0], maxf(ix - x0, DOT), row[1]), c)
		if bw[2] > 0.0:
			var jx: float = r.end.x - bw[2] - _inset(
					maxf(rr - bw[2] / DOT, 0.0), row[2] - edge
			) * DOT
			_fill(ci, Rect2(minf(jx, x1 - DOT), row[0], maxf(x1 - jx, DOT), row[1]), c)


# 위는 밝게 아래는 어둡게 한 줄씩 — 도트 상자의 두께감
func _bevel(ci: RID, r: Rect2, bw: Array, rad: Array) -> void:
	var gap: float = maxf(rad.max() - 1.0, 0.0) * DOT
	var x: float = r.position.x + bw[0] + gap
	var w: float = r.size.x - bw[0] - bw[2] - gap * 2.0
	_fill(
			ci,
			Rect2(x, r.position.y + bw[1], w, DOT),
			Color(source.border_color.lightened(0.2), 0.16)
	)
	_fill(ci, Rect2(x, r.end.y - bw[3] - DOT, w, DOT), Color(0, 0, 0, 0.35))


# 번지는 빛·그림자 대신 바깥으로 갈수록 옅어지는 계단 테
func _glow(ci: RID, r: Rect2) -> void:
	var n := maxi(1, int(roundf(source.shadow_size / DOT)))
	var step := maxi(1, int(ceilf(n / 4.0)))
	var i := 0
	while i < n:
		var g := Rect2(r.position + source.shadow_offset, r.size).grow((i + step) * DOT)
		var k := 1.0 - (i + 0.5 * step) / n
		var col := Color(source.shadow_color, source.shadow_color.a * k)
		var t := step * DOT
		_shape(ci, g, [step + 1.0, step + 1.0, step + 1.0, step + 1.0], [t, t, t, t], col, false)
		i += step
