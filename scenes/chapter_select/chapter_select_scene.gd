# scenes/chapter_select/chapter_select_scene.gd
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const DifficultyPicker := preload("res://scenes/chapter_select/difficulty_picker.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")
const _ROMAN := ["", "I", "II", "III", "IV", "V", "VI"]
const _CRESTS := ["", "✦", "†", "❀", "☩", "∞", "?"]

const _CHAPTERS := [
	{
		"id": 1,
		"name_key": "ui.chapter_select.chapter1.name",
		"desc_key": "ui.chapter_select.chapter1.desc",
	},
	{
		"id": 2,
		"name_key": "ui.chapter_select.chapter2.name",
		"desc_key": "ui.chapter_select.chapter2.desc",
	},
]
const CARD_SIZE := Vector2(600.0, 560.0)
const CARD_TOP := 300.0


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	PixelBackdrop.build(self, SacredPalette.INK_900, 820.0, 0.31, Vector2(2.0, 0.8))

	# 상단 eyebrow
	var eyebrow := Label.new()
	eyebrow.theme_type_variation = "EyebrowLabel"
	eyebrow.text = "— THE PILGRIMAGE —"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.position = Vector2(660, 80)
	eyebrow.size = Vector2(600, 24)
	add_child(eyebrow)

	# 타이틀
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 56)
	title.add_theme_color_override("font_color", SacredPalette.BONE_100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = tr("ui.chapter_select.title")
	title.position = Vector2(560, 138)
	title.size = Vector2(800, 80)
	add_child(title)
	LabelUtils.fit_text(title, 56, 28)

	ScreenParts.add_gold_line(self, Vector2(580, 226), Vector2(760, 1))

	# 서브 타이틀
	var sub := Label.new()
	sub.theme_type_variation = "SubLabel"
	sub.text = "Each verdict opens the next door."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(660, 244)
	sub.size = Vector2(600, 30)
	add_child(sub)

	for i in range(_CHAPTERS.size()):
		_make_chapter_card(_CHAPTERS[i], i)

	var picker := DifficultyPicker.new()
	picker.position = Vector2(960.0 - DifficultyPicker.WIDTH / 2.0, CARD_TOP + CARD_SIZE.y + 36.0)
	add_child(picker)

	ScreenParts.add_back_button(self, _on_back)


func _make_chapter_card(chapter: Dictionary, idx: int) -> void:
	var id: int = chapter["id"]
	var unlocked: bool = ProgressManager.is_chapter_unlocked(id)
	var card := _make_card_button(id, idx, unlocked)
	_add_card_backing(card, unlocked)
	_add_badges(card, _ROMAN[id], unlocked)
	_add_crest(card, id, unlocked)

	# 하단 플레이트 구분선
	_add_rect(card, SacredPalette.BRASS_700, Rect2(0.0, 295.0, CARD_SIZE.x, 1.0))
	_add_card_text(card, chapter, unlocked)

	# 모서리 L자 브라켓
	var bracket_color := SacredPalette.BRASS_500 if unlocked else SacredPalette.BRASS_700
	SacredTheme.add_corner_brackets(card, bracket_color, 14, 8)

	if unlocked:
		card.mouse_entered.connect(_hover_card.bind(card, true))
		card.mouse_exited.connect(_hover_card.bind(card, false))
		# PrimaryButton과 동일 — 기본 희미한 후광, 호버 시 0.375
		SacredTheme.attach_outer_glow(card, 20.0, 0.1, 0.3)


# 카드 버튼 (전체가 클릭 영역)
func _make_card_button(id: int, idx: int, unlocked: bool) -> Button:
	var card := Button.new()
	card.theme_type_variation = "ChapterButton" if unlocked else "ChapterButtonLocked"
	card.position = Vector2(300.0 + idx * 700.0, CARD_TOP)
	card.size = CARD_SIZE
	card.flat = false
	card.clip_contents = false
	card.set_meta("_base_y", CARD_TOP)
	if unlocked:
		card.pressed.connect(_on_chapter_selected.bind(id))
	else:
		card.disabled = true
	add_child(card)
	return card


func _add_card_backing(card: Button, unlocked: bool) -> void:
	if not unlocked:
		var veil := ColorRect.new()
		veil.color = Color(0.05, 0.04, 0.09, 0.5)
		veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(veil)
		return
	# 상단 황금선
	_add_rect(card, SacredPalette.BRASS_400, Rect2(0.0, 0.0, CARD_SIZE.x, 2.0))
	# 호버 halo (방사형 금빛 후광) — 이른 add_child로 후속 자식들 뒤에 렌더링
	var halo := SacredTheme.make_halo()
	halo.position = Vector2.ZERO
	halo.size = CARD_SIZE
	card.add_child(halo)


# 로마 숫자 뱃지 (좌상단)와 상태 뱃지 (우상단)
func _add_badges(card: Button, roman: String, unlocked: bool) -> void:
	var roman_rect := Rect2(14.0, 14.0, 50.0, 34.0)
	_add_rect(card, SacredPalette.INK_1000, roman_rect)
	var numeral := _make_label("AccentLabel", roman, 16)
	numeral.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(card, numeral, roman_rect)

	var status_rect := Rect2(CARD_SIZE.x - 130.0, 14.0, 116.0, 26.0)
	_add_rect(card, SacredPalette.INK_1000, status_rect)
	var status := _make_label("EyebrowLabel", "OPEN" if unlocked else "SEALED")
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(card, status, status_rect)


# 크레스트 SVG 맵 (이모지 폴백)과 잠금 아이콘
func _add_crest(card: Button, id: int, unlocked: bool) -> void:
	if ResourceLoader.exists("res://assets/art/ui/chapter%d_crest.svg" % id):
		var crest := TextureRect.new()
		crest.texture = IconUtils.get_ui_icon("chapter%d_crest" % id)
		crest.texture_filter = IconUtils.icon_filter(crest.texture)  # 140×100점의 2배
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not unlocked:
			crest.modulate = Color(1, 1, 1, 0.4)
		_place(card, crest, Rect2(CARD_SIZE.x / 2.0 - 140.0, 55.0, 280.0, 200.0))
	else:
		var glyph := _make_label("", _CRESTS[id], 96)
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.add_theme_color_override(
			"font_color", SacredPalette.BRASS_300 if unlocked else SacredPalette.FG_4
		)
		_place(card, glyph, Rect2(0.0, 60.0, CARD_SIZE.x, 220.0))

	if not unlocked:
		var lock := TextureRect.new()
		lock.texture = IconUtils.get_ui_icon("lock_icon")
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		IconUtils.place_icon(lock, Rect2(CARD_SIZE.x / 2.0 - 30.0, 158.0, 60.0, 60.0), 48.0)
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(lock)


func _add_card_text(card: Button, chapter: Dictionary, unlocked: bool) -> void:
	var text_w := CARD_SIZE.x - 40.0
	var eyebrow := _make_label("EyebrowLabel", "— CHAPTER %s —" % _ROMAN[chapter["id"]])
	_place(card, eyebrow, Rect2(20.0, 310.0, text_w, 24.0))

	var name_lbl := _make_label("TitleLabel", tr(chapter["name_key"]), 26)
	_add_clipped(card, name_lbl, Rect2(20.0, 340.0, text_w, 60.0))
	LabelUtils.fit_text(name_lbl, 26, 14)

	var desc_lbl := _make_label("SubLabel", tr(chapter["desc_key"]))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_add_clipped(card, desc_lbl, Rect2(20.0, 408.0, text_w, 90.0))
	LabelUtils.fit_text(desc_lbl, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL)

	if not unlocked:
		var hint := _make_label("SubLabel", tr("ui.chapter_select.unlock_hint"))
		hint.add_theme_color_override("font_color", SacredPalette.BLOOD_300)
		_place(card, hint, Rect2(20.0, 500.0, text_w, 40.0))
		LabelUtils.fit_text(hint, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL)


# 가운데 맞춘 라벨. font_px 0이면 테마 크기 그대로.
func _make_label(variation: String, text: String, font_px: int = 0) -> Label:
	var lbl := Label.new()
	lbl.theme_type_variation = variation
	if font_px > 0:
		lbl.add_theme_font_size_override("font_size", font_px)
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return lbl


# 카드가 통째로 버튼이므로 얹는 것은 모두 마우스를 통과시킨다.
func _place(card: Control, item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(item)


func _add_rect(card: Button, color: Color, rect: Rect2) -> void:
	var item := ColorRect.new()
	item.color = color
	_place(card, item, rect)


func _add_clipped(card: Button, lbl: Label, rect: Rect2) -> void:
	var box := Control.new()
	box.clip_contents = true
	_place(card, box, rect)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _hover_card(card: Button, entering: bool) -> void:
	# Y 트윈 — base_y 기준으로 드리프트 없이 안정적 동작
	if card.has_meta("_ytween"):
		card.get_meta("_ytween").kill()
	var base_y: float = card.get_meta("_base_y") if card.has_meta("_base_y") else card.position.y
	var target_y := (
			base_y
			+ ((-6.0 if IconUtils.PixelSprite.enabled else -5.0) if entering else 0.0)
	)
	var yt := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	yt.tween_property(card, "position:y", target_y, 0.18)
	card.set_meta("_ytween", yt)

	# halo 트윈 — opacity + radius 동시 트윈 (안→밖 wave)
	for child in card.get_children():
		if child.get_meta("_halo", false):
			if child.has_meta("_htween"):
				child.get_meta("_htween").kill()
			var mat := child.material as ShaderMaterial
			if mat:
				var target_op := 1.0 if entering else 0.0
				var target_r := 1.0 if entering else 0.0
				var ht := SacredTheme.tween_glow_material(
						self, mat, target_op, target_r, 0.25, not entering
				)
				child.set_meta("_htween", ht)
			break


func _on_chapter_selected(chapter_id: int) -> void:
	GameManager.current_chapter = chapter_id
	SceneTransition.go("res://scenes/hero_select/hero_select_scene.tscn")


func _on_back() -> void:
	SceneTransition.go("res://scenes/main_menu/main_menu_scene.tscn")
