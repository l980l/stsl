# scenes/components/choice_card.gd
# 이벤트·휴식처의 선택지 카드 한 장: [왼쪽 강조 막대 | 로마 숫자 | 세로선 | 글과 태그].
# 화면마다 다른 것(고를 수 없을 때의 모습, 힌트, 태그 내용, 누른 뒤의 일)은 쓰는 쪽이 정한다.
extends Panel

const ROMAN: Array[String] = ["I", "II", "III", "IV", "V"]
const HOVER_TIME := 0.18

var _quiet: bool = false
var _base_style: StyleBoxFlat = null
var _hover_style: StyleBoxFlat = null
var _accent: ColorRect = null
var _content: VBoxContainer = null


# quiet: "떠나기"처럼 눈에 덜 띄는 회색 카드.
func _init(quiet: bool = false) -> void:
	_quiet = quiet
	if quiet:
		_base_style = _make_style(Color(0.078, 0.078, 0.11, 0.40), SacredPalette.INK_600)
		_hover_style = _make_style(Color(0.10, 0.10, 0.16, 0.55), SacredPalette.BONE_400)
	else:
		_base_style = _make_style(Color(0.027, 0.020, 0.012, 0.55), SacredPalette.BRASS_700)
		_hover_style = _make_style(Color(0.09, 0.068, 0.040, 0.60), SacredPalette.BRASS_400)
	add_theme_stylebox_override("panel", _base_style)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(0.0, 100.0)


# 선택지 번호. index는 0부터.
static func roman(index: int) -> String:
	return ROMAN[index] if index < ROMAN.size() else str(index + 1)


# 화면에 붙인 뒤 부른다(글자 크기를 칸에 맞춘다).
# tags: [{text, color}]. wrap_tags면 도트 글자에서 자리가 모자란 태그를 다음 줄로 넘긴다.
func build(
	numeral: String, text: String, tags: Array, hint: String = "", wrap_tags: bool = false
) -> void:
	_build_accent()
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 0)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if IconUtils.PixelSprite.enabled:  # 세로선이 2px 테두리를 덮지 않게
		inner.offset_top = 2.0
		inner.offset_bottom = -2.0
	add_child(inner)

	_build_numeral(inner, numeral)
	var vdiv := ColorRect.new()
	vdiv.color = _base_style.border_color
	vdiv.custom_minimum_size = Vector2(2.0 if IconUtils.PixelSprite.enabled else 1.0, 0.0)
	vdiv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(vdiv)

	_build_content(inner)
	_build_text(text)
	if hint != "":
		_add_hint(hint)
	if not tags.is_empty():
		_add_tags(tags, wrap_tags)
	_add_content_spacer()


# 카드 전체를 덮는 투명 버튼(호버 + 클릭).
func add_button() -> Button:
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(btn)
	return btn


func light_on_hover(btn: Button) -> void:
	btn.mouse_entered.connect(_set_lit.bind(true))
	btn.mouse_exited.connect(_set_lit.bind(false))


func _set_lit(lit: bool) -> void:
	add_theme_stylebox_override("panel", _hover_style if lit else _base_style)
	create_tween().tween_property(_accent, "modulate:a", 1.0 if lit else 0.0, HOVER_TIME)


static func _make_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	return style


# 좌측 액센트 바 (호버 시 페이드인)
func _build_accent() -> void:
	_accent = ColorRect.new()
	_accent.color = _hover_style.border_color
	_accent.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_accent.offset_right = 4.0 if IconUtils.PixelSprite.enabled else 3.0
	_accent.modulate.a = 0.0
	add_child(_accent)


func _build_numeral(inner: HBoxContainer, numeral: String) -> void:
	var box := CenterContainer.new()
	box.custom_minimum_size = Vector2(70.0, 0.0)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(box)

	var lbl := Label.new()
	lbl.text = numeral
	var italic_font := SacredTheme.font_for_file("IMFellEnglish-Italic.ttf")
	if italic_font:
		lbl.add_theme_font_override("font", italic_font)
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override(
		"font_color", SacredPalette.BONE_400 if _quiet else SacredPalette.BRASS_300
	)
	box.add_child(lbl)


func _build_content(inner: HBoxContainer) -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(margin)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 6)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(_content)
	_add_content_spacer()


func _add_content_spacer() -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(spacer)


func _build_text(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	var font := SacredTheme.font_for_file("IMFellEnglish-Regular.ttf")
	if font:
		lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override(
		"font_color", SacredPalette.BONE_300 if _quiet else SacredPalette.BONE_100
	)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(lbl)
	LabelUtils.fit_text(lbl, 20, SacredTheme.FS_SMALL)


func _add_hint(text: String) -> void:
	var hint := Label.new()
	hint.text = text
	hint.add_theme_color_override("font_color", SacredPalette.BLOOD_400)
	hint.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	_content.add_child(hint)


func _add_tags(tags: Array, wrap_tags: bool) -> void:
	var wraps: bool = wrap_tags and IconUtils.PixelSprite.enabled
	var row: Container = HFlowContainer.new() if wraps else HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	if wrap_tags:
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
	_content.add_child(row)
	var mono_font := SacredTheme.font_for_file("SpaceMono-Regular.ttf")
	for tag: Dictionary in tags:
		var color: Color = tag["color"]
		var lbl := Label.new()
		lbl.text = tag["text"]
		if mono_font:
			lbl.add_theme_font_override("font", mono_font)
		lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
		lbl.add_theme_color_override("font_color", color)
		var style := _make_style(Color(0.027, 0.020, 0.012, 0.70), color)
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		lbl.add_theme_stylebox_override("normal", style)
		row.add_child(lbl)
