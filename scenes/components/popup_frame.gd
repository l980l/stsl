# scenes/components/popup_frame.gd
# 설정·크레딧·라이선스처럼 화면 가운데 뜨는 창의 공통 모양과 여닫는 움직임.
extends RefCounted


static func dress(panel: Panel) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = SacredPalette.INK_900
	style.border_color = SacredPalette.BRASS_500
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	SacredTheme.add_corner_brackets(panel)


# 창 위쪽의 옅은 금빛
static func add_top_glow(panel: Panel) -> void:
	var glow := TextureRect.new()
	glow.texture = SacredTheme.make_top_fade_tex()
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 80.0
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(glow)


# 뒤 화면을 어둡게 덮는다. 누르면 on_press를 부른다.
static func add_dim(parent: Node, on_press: Callable, left_only: bool = false) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and event.pressed):
			return
		if not left_only or event.button_index == MOUSE_BUTTON_LEFT:
			on_press.call())
	parent.add_child(dim)


static func dress_close_button(button: Button, on_press: Callable) -> void:
	button.theme_type_variation = "IconButton"
	button.text = "✕"
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 20)
	button.custom_minimum_size = Vector2(40, 40)
	button.pressed.connect(on_press)


# 창 아래쪽 단추의 글자
static func set_footer_text(button: Button, text: String) -> void:
	button.text = text.to_upper()
	button.add_theme_font_override("font", SacredTheme.font_for_file("SpaceMono-Regular.ttf"))
	button.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)


static func add_title(panel: Panel, text: String, width: float) -> void:
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	title.text = text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0.0, 26.0)
	title.size = Vector2(width, 44.0)
	panel.add_child(title)


static func pop_in(panel: Panel) -> Tween:
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2(0.9, 0.9)
	panel.modulate.a = 0.0
	var tween := panel.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.15)
	tween.parallel().tween_property(panel, "modulate:a", 1.0, 0.15)
	return tween


static func pop_out(panel: Panel, on_done: Callable) -> Tween:
	panel.pivot_offset = panel.size / 2.0
	var tween := panel.create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(panel, "scale", Vector2(0.9, 0.9), 0.12)
	tween.parallel().tween_property(panel, "modulate:a", 0.0, 0.12)
	tween.tween_callback(on_done)
	return tween
