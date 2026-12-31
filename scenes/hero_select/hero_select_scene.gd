# scenes/hero_select/hero_select_scene.gd
extends Control

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")
const _HR = preload("res://resources/heroes/hero_registry.gd")

const CARD_W := 400
const CARD_H := 398
const TEXT_PAD := 16
const TAGLINE_H := 44  # 두 줄
const COLS := 3
const INACTIVE_TINT := Color(1.0, 1.0, 1.0, 0.45)

# 영입 모드: Act1 보스 영입 또는 첫 ELITE 영입 — 둘 다 RECRUIT 모드로 표시
var _is_recruit: bool = false


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	_is_recruit = _is_recruit_pending()
	var bg := ColorRect.new()
	bg.color = SacredPalette.INK_900
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	PixelBackdrop.cover(bg, 720.0, 0.18, Vector2(2.0, 0.8))

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	_build_header(column)

	var grid := _build_grid(column)
	for hero_id: String in _HR.all_hero_ids():
		_build_hero_card(grid, hero_id)

	# 리크루트 모드에서는 돌아갈 곳이 없어 숨김
	if not _is_recruit:
		ScreenParts.add_back_button(self, _on_back)


static func _is_recruit_pending() -> bool:
	return GameManager.pending_boss_recruit or GameManager.first_elite_recruit_pending


func _build_header(column: VBoxContainer) -> void:
	_add_gap(column, 26.0)
	var eyebrow := Label.new()
	eyebrow.theme_type_variation = "EyebrowLabel"
	eyebrow.text = "— RECRUIT —" if _is_recruit else "— CHOOSE YOUR HERO —"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.custom_minimum_size = Vector2(0, 26)
	column.add_child(eyebrow)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = tr("ui.hero_select.title_recruit" if _is_recruit else "ui.hero_select.title_start")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(0, 60)
	column.add_child(title)
	LabelUtils.fit_text(title, 36, 22)

	_add_gap(column, 10.0)
	var line := ScreenParts.gold_line()
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(line)
	_add_gap(column, 18.0)


func _add_gap(column: VBoxContainer, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, height)
	column.add_child(gap)


func _build_grid(column: VBoxContainer) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	scroll.add_child(margin)

	var center := HBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(center)

	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 50)
	grid.add_theme_constant_override("v_separation", 40)
	center.add_child(grid)
	return grid


func _build_hero_card(grid: GridContainer, hero_id: String) -> void:
	var info: Dictionary = _HR.get_display_info(hero_id)
	var owned: bool = _is_recruit and TeamManager.has_hero(hero_id)
	var locked: bool = not _is_recruit and not ProgressManager.is_hero_unlocked(hero_id)
	var inactive: bool = owned or locked

	# 카드 패널 (Sacred 톤 StyleBox)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_W, CARD_H)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = false
	var style := StyleBoxFlat.new()
	style.bg_color = SacredPalette.INK_1000 if inactive else SacredPalette.INK_800
	style.set_border_width_all(1)
	style.border_color = SacredPalette.BRASS_700 if inactive else SacredPalette.BRASS_500
	style.set_content_margin_all(0.0)
	panel.add_theme_stylebox_override("panel", style)
	grid.add_child(panel)

	var column := VBoxContainer.new()
	panel.add_child(column)
	_add_name_and_hp(column, hero_id, info, inactive)
	_add_portrait(column, hero_id, inactive, locked)
	_add_intro(column, info, locked)

	var btn := _make_pick_button(hero_id, tr(info.get("name", hero_id)), owned, locked)
	column.add_child(btn)
	_add_brackets(panel, inactive, locked)
	if not inactive:
		SacredTheme.animate_button(btn)


# 이름과 HP 를 같은 라벨에 두면 영웅별 폰트가 HP 에도 적용돼 글씨체 통일 안 됨.
# Label 두 개로 분리 — 이름만 영웅 폰트, HP 는 공용 sacred 폰트.
func _add_name_and_hp(
	column: VBoxContainer, hero_id: String, info: Dictionary, inactive: bool
) -> void:
	var name_lbl := Label.new()
	name_lbl.theme_type_variation = "AccentLabel"
	name_lbl.add_theme_font_override("font", SacredTheme.get_hero_font(hero_id))
	name_lbl.text = tr(info.get("name", hero_id))
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.custom_minimum_size = Vector2(0, 26)
	if PixelSprite.enabled:  # 도트 글자는 줄이 낮아 위 테두리에 붙는다. 긴 이름은 모서리 장식을 피한다
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var pad := StyleBoxEmpty.new()
		pad.content_margin_left = 18.0
		pad.content_margin_right = 18.0
		pad.content_margin_top = 4.0
		name_lbl.add_theme_stylebox_override("normal", pad)
	column.add_child(name_lbl)

	var hp_lbl := Label.new()
	hp_lbl.theme_type_variation = "AccentLabel"
	hp_lbl.text = "HP %d" % info.get("hp", 0)
	hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_lbl.custom_minimum_size = Vector2(0, 19)
	column.add_child(hp_lbl)
	if inactive:
		name_lbl.modulate = INACTIVE_TINT
		hp_lbl.modulate = INACTIVE_TINT


func _add_portrait(column: VBoxContainer, hero_id: String, inactive: bool, locked: bool) -> void:
	var art_path := "res://assets/art/heroes/%s.png" % hero_id
	var portrait: Control = null
	if PixelSprite.has(hero_id):
		portrait = _make_pixel_bust(hero_id, inactive)
	elif ResourceLoader.exists(art_path):
		portrait = _make_illustration(load(art_path), inactive)
	else:
		var blank := ColorRect.new()
		blank.color = SacredPalette.INK_1000 if locked else SacredPalette.INK_900
		portrait = blank
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(portrait)


# 머리부터 허리까지 3배로 — 카드 아래쪽은 잘린다
func _make_pixel_bust(hero_id: String, inactive: bool) -> Control:
	var window := Control.new()
	window.clip_contents = true
	var bust := Sprite2D.new()
	bust.texture = PixelSprite.still(hero_id)
	bust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bust.centered = false
	bust.scale = Vector2(3, 3)
	bust.position = Vector2(roundf((CARD_W - bust.texture.get_width() * 3) * 0.5), 6)
	if inactive:
		bust.modulate = INACTIVE_TINT
	window.add_child(bust)
	window.resized.connect(func() -> void:  # 이름이 길어 카드가 넓어져도 가운데
		bust.position.x = roundf((window.size.x - bust.texture.get_width() * 3) * 0.5)
	)
	return window


# 전신 일러스트 → 위 3% 건너뛰고 35% (얼굴/상체) 영역 crop 으로 표시 (스캔 영역 아래로)
func _make_illustration(art: Texture2D, inactive: bool) -> TextureRect:
	var art_size: Vector2 = art.get_size()
	var atlas := AtlasTexture.new()
	atlas.atlas = art
	atlas.region = Rect2(0, art_size.y * 0.03, art_size.x, art_size.y * 0.35)
	var illust := TextureRect.new()
	illust.texture = atlas
	illust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if inactive:
		illust.modulate = INACTIVE_TINT
	return illust


# 어떤 영웅인지 한 줄로 알리고, 잠긴 영웅은 여는 방법을 함께 적는다
func _add_intro(column: VBoxContainer, info: Dictionary, locked: bool) -> void:
	var pad := MarginContainer.new()
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, TEXT_PAD)
	for side: String in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 6)
	column.add_child(pad)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	pad.add_child(lines)
	var tagline := _intro_label(tr(info["tagline"]), SacredPalette.BONE_300)
	tagline.name = "Tagline"
	tagline.custom_minimum_size.y = TAGLINE_H
	lines.add_child(tagline)
	if locked:
		var unlock := _intro_label(tr(info["unlock_description"]), SacredPalette.BRASS_300)
		unlock.name = "UnlockCondition"
		lines.add_child(unlock)


func _intro_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _make_pick_button(hero_id: String, hero_name: String, owned: bool, locked: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 55)
	if owned or locked:
		btn.text = tr("ui.hero_select.already_owned" if owned else "ui.hero_select.locked")
		btn.disabled = true
	else:
		btn.theme_type_variation = "PrimaryButton"
		var key := "ui.hero_select.btn_recruit" if _is_recruit else "ui.hero_select.btn_select"
		btn.text = tr(key) % hero_name
		btn.pressed.connect(_on_hero_selected.bind(hero_id))
	return btn


# PanelContainer는 직접 자식을 풀사이즈로 강제하므로, 브라켓은 overlay Control에 붙임
func _add_brackets(panel: PanelContainer, inactive: bool, locked: bool) -> void:
	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(overlay)
	var color: Color = SacredPalette.BRASS_700 if inactive else SacredPalette.BRASS_500
	SacredTheme.add_corner_brackets(overlay, color, 10, 4)
	if not locked:
		return
	var lock := TextureRect.new()
	lock.texture = IconUtils.get_ui_icon("lock_icon")
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	IconUtils.place_icon(lock, Rect2(CARD_W / 2.0 - 25, 120, 50, 50), 48.0)
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(lock)
	if PixelSprite.enabled:
		overlay.resized.connect(func() -> void:
			lock.position.x = roundf((overlay.size.x - lock.size.x) * 0.5)
		)


func _on_back() -> void:
	SceneTransition.go("res://scenes/chapter_select/chapter_select_scene.tscn")


func _on_hero_selected(hero_id: String) -> void:
	# 영입 trigger 두 가지: 첫 ELITE 영입 / Act1 보스 영입. 둘 다 complete_hero_recruit 가 처리.
	if _is_recruit_pending():
		GameManager.complete_hero_recruit(hero_id)
	else:
		GameManager.start_run(hero_id, GameManager.current_chapter)
		SaveManager.save()  # 하던 판의 저장은 새 런이 시작된 이때 바뀐다
		SceneTransition.go("res://scenes/map/map_scene.tscn")
