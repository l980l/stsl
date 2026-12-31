# scenes/components/screen_parts.gd
# 전투 밖 화면들이 함께 쓰는 작은 조각: 금빛 가로선, 골드, 뒤로 단추, 보상·강화 화면 머리말.
extends RefCounted


# 가운데가 밝은 금빛 가로선. 자리와 크기는 쓰는 쪽이 정한다.
static func gold_line(
	color: Color = SacredPalette.BRASS_300, mid_alpha: float = 0.75
) -> TextureRect:
	var line := TextureRect.new()
	line.texture = SacredTheme.make_center_bright_h_tex(color, mid_alpha)
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func add_gold_line(parent: Node, pos: Vector2, size: Vector2) -> void:
	var line := gold_line()
	line.position = pos
	line.size = size
	parent.add_child(line)


# 가로 상자 안에서 남는 폭을 채우는 가로선. 제목·장식 양옆에 하나씩 둔다.
static func add_flex_line(
	row: HBoxContainer,
	min_w: float,
	color: Color = SacredPalette.BRASS_300,
) -> void:
	var line := gold_line(color)
	line.custom_minimum_size = Vector2(min_w, 1.0)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(line)


# 왼쪽 위 골드 소지량(맵·상점). 바뀌면 쓰는 쪽이 "GoldLabel"을 찾아 고친다.
static func add_gold_label(parent: Node) -> void:
	var lbl := Label.new()
	lbl.name = "GoldLabel"
	lbl.theme_type_variation = "EyebrowLabel"
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.position = Vector2(30.0, 22.0)
	lbl.size = Vector2(200.0, 32.0)
	parent.add_child(lbl)
	IconUtils.set_gold_text(lbl, GameManager.gold)
	LabelUtils.fit_text(lbl, 21, SacredTheme.FS_SMALL)


# 뒤로 — 아이콘만 (Serif arrow), 호버 시 살짝 위로 + 커짐
static func add_back_button(parent: Node, on_pressed: Callable) -> void:
	var btn := TextureButton.new()
	IconUtils.dress_button(btn, "back_arrow")
	btn.ignore_texture_size = true
	btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn.position = Vector2(60.0, 960.0)
	btn.size = Vector2(64.0, 44.0)
	btn.pressed.connect(on_pressed)
	parent.add_child(btn)
	SacredTheme.attach_icon_hover_anim(btn)


# 카드 보상·카드 강화 화면의 머리말: 작은 표제 · 제목 · 부제 · ✦ 가로줄
static func add_card_header(
	parent: Node, eyebrow_text: String, title_text: String, sub_text: String
) -> void:
	_add_header_label(parent, eyebrow_text, "EyebrowLabel", 62.0, 18.0)

	var title := _add_header_label(parent, title_text, "TitleLabel", 86.0, 68.0, 52)
	LabelUtils.fit_text(title, 52, 28)

	var sub := _add_header_label(parent, sub_text, "SubLabel", 162.0, 26.0)
	LabelUtils.fit_text(sub, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL)

	# 수평 룰 라인
	var rule := gold_line(SacredPalette.BRASS_400, 0.9)
	rule.mouse_filter = Control.MOUSE_FILTER_PASS
	rule.position = Vector2(820.0, 200.0)
	rule.size = Vector2(280.0, 1.0)
	parent.add_child(rule)

	# ✦ 배경 마스크 (INK_1000으로 룰 선을 가림)
	var gem_rect := Rect2(944.0, 190.0, 32.0, 20.0)
	var mask := ColorRect.new()
	mask.color = SacredPalette.INK_1000
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.position = gem_rect.position
	mask.size = gem_rect.size
	parent.add_child(mask)

	# ✦ 글리프 — 룰 라인 중앙에 정확히 정렬
	var gem := Label.new()
	gem.text = "✦"
	gem.theme_type_variation = "AccentLabel"
	gem.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	gem.add_theme_font_size_override("font_size", 14)  # 장식 글리프 — 글자 크기 하한 예외
	gem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gem.position = gem_rect.position
	gem.size = gem_rect.size
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gem)


static func _add_header_label(
	parent: Node, text: String, variation: String, y: float, height: float, font_px: int = 0
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.theme_type_variation = variation
	if font_px > 0:
		lbl.add_theme_font_size_override("font_size", font_px)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(320.0, y)
	lbl.size = Vector2(1280.0, height)
	parent.add_child(lbl)
	return lbl
