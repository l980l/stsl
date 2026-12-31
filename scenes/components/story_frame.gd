# scenes/components/story_frame.gd
# 이벤트·휴식처가 함께 쓰는 화면 틀: 위쪽 그림(배지·제목·이야기)과 아래쪽 선택지 줄.
# 그림과 이야기, 선택지 내용은 각 화면이 채운다.
extends Panel

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")
const MARGIN_L := 80.0
const MARGIN_T := 80.0
const FRAME_W := 1920.0 - MARGIN_L * 2.0  # 1760
const FRAME_H := 1080.0 - MARGIN_T - 40.0  # 960
const ILLO_H := 680.0
const NARR_H := 270.0
const NARR_PAD_X := 120.0
const CHOICE_PAD := 24.0
const PLATE_W := 480.0
const CLOSED_SCALE := Vector2(0.97, 0.97)

var _illo: Control = null
var _popup_tween: Tween = null


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.078, 0.059, 0.047, 0.92)
	style.border_color = SacredPalette.BRASS_500
	style.set_border_width_all(1)
	add_theme_stylebox_override("panel", style)
	position = Vector2(MARGIN_L, MARGIN_T)
	size = Vector2(FRAME_W, FRAME_H)
	pivot_offset = Vector2(FRAME_W * 0.5, FRAME_H * 0.5)


func _ready() -> void:
	SacredTheme.add_corner_brackets(self)


# 위쪽 그림 칸: 그림, 배지, 제목. 제목 아래를 채울 세로 칸을 돌려준다.
# picture는 그림이 없으면 null. dotted면 그림 위 빛과 그늘도 도트 화면에서 점으로 끊는다.
func add_illustration(
	picture: TextureRect, plate_text: String, title_text: String, dotted: bool = false
) -> VBoxContainer:
	_illo = Control.new()
	_illo.position = Vector2.ZERO
	_illo.size = Vector2(FRAME_W, ILLO_H)
	_illo.clip_contents = true
	add_child(_illo)
	if picture != null:
		_cover(picture, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		_illo.add_child(picture)
	_add_shade(_ambient_texture(), dotted)
	_add_plate(plate_text)
	_add_shade(_vignette_texture(), dotted)
	return _add_narration(title_text)


# 아래쪽 선택지 영역. 선택지 카드를 넣을 가로 줄을 돌려준다.
func add_choice_row() -> HBoxContainer:
	ScreenParts.add_gold_line(self, Vector2(0.0, ILLO_H), Vector2(FRAME_W, 1.0))

	var area := VBoxContainer.new()
	area.position = Vector2(56.0, ILLO_H + CHOICE_PAD)
	area.size = Vector2(FRAME_W - 112.0, FRAME_H - ILLO_H - CHOICE_PAD - 34.0)
	area.add_theme_constant_override("separation", 12)
	add_child(area)

	# "— 선택하라 —" 머리말
	var header := Label.new()
	header.text = tr("ui.event.choose_header")
	_use_mono_font(header)
	header.add_theme_color_override("font_color", SacredPalette.BRASS_400)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	area.add_child(header)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	area.add_child(row)
	return row


func play_open() -> void:
	scale = CLOSED_SCALE
	_restart_popup_tween(Tween.TRANS_CUBIC, Tween.EASE_OUT)
	_popup_tween.tween_property(self, "scale", Vector2.ONE, 0.28)


# 닫히는 움직임을 시작하고 곧바로 on_closed를 부른다(화면 전환이 움직임을 덮는다).
func play_close(on_closed: Callable) -> void:
	_restart_popup_tween(Tween.TRANS_QUAD, Tween.EASE_IN)
	_popup_tween.tween_property(self, "scale", CLOSED_SCALE, 0.20)
	on_closed.call()


func _restart_popup_tween(trans: Tween.TransitionType, easing: Tween.EaseType) -> void:
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup_tween.set_trans(trans).set_ease(easing)


func _cover(rect: TextureRect, stretch: TextureRect.StretchMode) -> void:
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = stretch
	rect.size = Vector2(FRAME_W, ILLO_H)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _add_shade(texture: Texture2D, dotted: bool) -> void:
	var shade := TextureRect.new()
	shade.texture = texture
	_cover(shade, TextureRect.STRETCH_SCALE)
	if dotted:
		PixelBackdrop.fade(shade)  # 붙이기 전에 — 테마가 자기 점 무늬를 덧씌우지 않게
	_illo.add_child(shade)


# 중앙 금빛 환경광
func _ambient_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(SacredPalette.BRASS_300, 0.17))
	gradient.set_color(1, Color(SacredPalette.BRASS_300, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.35)
	tex.fill_to = Vector2(1.0, 0.35)
	tex.width = 64
	tex.height = 64
	return tex


# 하단 비네트 — 이야기 글자 뒤에 깔리는 고정 배경
func _vignette_texture() -> GradientTexture2D:
	var ink := Color(0.027, 0.020, 0.012)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(ink, 0.0))
	gradient.set_color(1, Color(ink, 0.96))
	gradient.add_point(0.52, Color(ink, 0.0))
	gradient.add_point(0.76, Color(ink, 0.72))
	var tex := GradientTexture2D.new()
	tex.gradient = gradient
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func _add_plate(text: String) -> void:
	var plate := Label.new()
	plate.text = text
	_use_mono_font(plate)
	plate.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.027, 0.020, 0.012, 0.80)
	style.border_color = SacredPalette.BRASS_500
	style.set_border_width_all(1)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	plate.add_theme_stylebox_override("normal", style)
	plate.size = Vector2(PLATE_W, 32.0)
	plate.position = Vector2((FRAME_W - PLATE_W) * 0.5, 24.0)
	_illo.add_child(plate)


func _add_narration(title_text: String) -> VBoxContainer:
	var narr := VBoxContainer.new()
	narr.add_theme_constant_override("separation", 12)
	narr.position = Vector2(NARR_PAD_X, ILLO_H - NARR_H - 20.0)
	narr.size = Vector2(FRAME_W - NARR_PAD_X * 2.0, NARR_H)
	_illo.add_child(narr)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narr.add_child(title)
	LabelUtils.fit_text(title, 60, 30)

	_add_gem_divider(narr)
	return narr


# 구분선 + ✦
func _add_gem_divider(narr: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	narr.add_child(row)

	ScreenParts.add_flex_line(row, 120.0)
	var gem := Label.new()
	gem.text = "✦"
	gem.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	gem.add_theme_font_size_override("font_size", 13)  # 장식 글리프 — 글자 크기 하한 예외
	row.add_child(gem)
	ScreenParts.add_flex_line(row, 120.0)


func _use_mono_font(lbl: Label) -> void:
	var font := SacredTheme.font_for_file("SpaceMono-Regular.ttf")
	if font:
		lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
