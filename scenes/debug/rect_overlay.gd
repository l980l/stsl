# scenes/debug/rect_overlay.gd
# 켠 순간 화면에 있던 라벨이나 버튼의 자리와 크기를 테두리와 숫자로 덧그린다.
extends CanvasLayer


static func show_labels(owner: Node) -> CanvasLayer:
	return _show(owner, Color(1.0, 1.0, 0.0), func(node: Node) -> bool: return node is Label)


static func show_buttons(owner: Node) -> CanvasLayer:
	return _show(owner, Color(0.2, 0.8, 1.0), func(node: Node) -> bool: return node is BaseButton)


static func _show(owner: Node, color: Color, matches: Callable) -> CanvasLayer:
	var overlay := new()
	overlay.layer = 99
	owner.add_child(overlay)
	overlay._mark_children(owner.get_tree().root, owner, color, matches)
	return overlay


# 디버그 화면(skip)이 만든 것은 재지 않는다.
func _mark_children(node: Node, skip: Node, color: Color, matches: Callable) -> void:
	if node == skip:
		return
	if matches.call(node):
		_mark(node, color)
	for child in node.get_children():
		_mark_children(child, skip, color, matches)


func _mark(control: Control, color: Color) -> void:
	var rect := control.get_global_rect()
	var p := rect.position
	var s := rect.size
	var fill := ColorRect.new()
	fill.position = p
	fill.size = s
	fill.color = Color(color, 0.06)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	var border := Line2D.new()
	for corner: Vector2 in [p, p + Vector2(s.x, 0.0), p + s, p + Vector2(0.0, s.y), p]:
		border.add_point(corner)
	border.width = 1.0
	border.default_color = Color(color, 0.9)
	add_child(border)
	var info := Label.new()
	info.text = "(%.0f, %.0f)  %.0f×%.0f" % [p.x, p.y, s.x, s.y]
	if control is Label:
		info.text += "  fs=%d" % control.get_theme_font_size("font_size")
	info.position = Vector2(p.x, p.y - 14.0)
	info.add_theme_font_size_override("font_size", 10)
	info.add_theme_color_override("font_color", color)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(info)
