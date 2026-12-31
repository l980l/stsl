# scenes/components/stat_panel.gd
# 런이 끝난 화면(챕터 완료·패배)의 결과표. 머리글 한 줄과 [이름, 값] 줄들을 그린다.
extends RefCounted

const ROW_H := 52


static func height(rows: int) -> int:
	return 72 + rows * ROW_H


static func add(parent: Node, pos: Vector2, width: int, header: String, stats: Array) -> void:
	var panel := Control.new()
	panel.position = pos
	panel.size = Vector2(width, height(stats.size()))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)

	_rect(
			panel,
			Color(
					SacredPalette.INK_1000.r,
					SacredPalette.INK_1000.g,
					SacredPalette.INK_1000.b,
					0.7
			),
			Vector2.ZERO,
			panel.size
	)
	_rect(panel, SacredPalette.BRASS_500, Vector2.ZERO, Vector2(width, 2))

	var title := Label.new()
	title.theme_type_variation = "EyebrowLabel"
	title.text = header
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(20, 14)
	title.size = Vector2(width - 40, 24)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(title)
	LabelUtils.fit_text(title, SacredTheme.FS_SMALL, SacredTheme.FS_SMALL)

	_rect(
			panel,
			Color(
					SacredPalette.BRASS_700.r,
					SacredPalette.BRASS_700.g,
					SacredPalette.BRASS_700.b,
					0.5
			),
			Vector2(20, 46),
			Vector2(width - 40, 1)
	)

	for i in range(stats.size()):
		var y := 60 + i * ROW_H
		_label(
				panel,
				"SubLabel",
				stats[i][0],
				HORIZONTAL_ALIGNMENT_LEFT,
				Vector2(30, y),
				Vector2(280, 36)
		)
		var value := _label(
				panel,
				"AccentLabel",
				stats[i][1],
				HORIZONTAL_ALIGNMENT_RIGHT,
				Vector2(320, y),
				Vector2(width - 350, 36)
		)
		LabelUtils.fit_text(value, 16, SacredTheme.FS_SMALL, value.size.x)  # 길면 두 줄로 접는다
	SacredTheme.add_corner_brackets(panel, SacredPalette.BRASS_500, 14, 8)


static func _rect(parent: Control, color: Color, pos: Vector2, size: Vector2) -> void:
	var rect := ColorRect.new()
	rect.color = color
	rect.position = pos
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)


static func _label(
		parent: Control, variation: String, text: String, align: int, pos: Vector2, size: Vector2
) -> Label:
	var lbl := Label.new()
	lbl.theme_type_variation = variation
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.position = pos
	lbl.size = size
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl
