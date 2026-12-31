# scenes/main_menu/main_menu_scene.gd
# 타이틀 화면 — 왼쪽에 워드마크와 장부형 메뉴(번호·라벨·메타), 오른쪽은 일러스트(tools/pixel/title.py 가 그린다).
# 색감은 SacredPalette 유지. 호버 시 행 = 황동 테두리 + 본 강조.
extends Node2D

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const ART := preload("res://assets/pixel/art/title.png")
const CreditsOverlay := preload("res://scenes/ui/credits_overlay.gd")
const CodexOverlayScene := preload("res://scenes/ui/codex_scene.tscn")
const Lessons := preload("res://scenes/tutorial/lessons.gd")
const ConfirmPopup := preload("res://scenes/ui/confirm_popup.gd")
# 그리스어에서는 SacredTheme이 그리스어 고정폭 글꼴로 바꿔 준다(라틴 글꼴은 π만 가져 섞인다).
var _mono_font: Font = SacredTheme.font_for_file("SpaceMono-Regular.ttf")
# 메뉴 아래쪽 빌드 표시. 버전은 project.godot 의 application/config/version 에서 읽고,
# 빌드 달은 릴리즈할 때 내보내기 설정(export_presets.cfg)의 버전과 함께 고친다.
const BUILD_MONTH := "2026.12"
const COLUMN_W := 660.0  # 이보다 넓으면 글자가 그림 속 신을 덮는다
const TITLE_SIZES := [112, 104, 96, 88, 80, 72]  # 두 줄에 들어가는 가장 큰 크기를 쓴다. 점 크기(TITLE_DOT)의 배수여야 한다

# 워드마크 — 도트 글꼴을 그대로 키우면 점이 10px 라 본문과 따로 논다.
# 원래 제목 글꼴을 작은 크기로 도트로 찍어 4배(점 4px)로 키운다.
const TITLE_DOT := 4


func _ready() -> void:
	AudioManager.play_bgm_dynamic("menu", "")
	_build_ui()


func _build_ui() -> void:
	var art := TextureRect.new()
	art.texture = ART
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = Vector2(1920, 1080)
	add_child(art)

	var root := Control.new()
	root.size = Vector2(1920, 1080)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# HUD 코너 브래킷 4종 (맵 노드와 동일 어휘)
	SacredTheme.add_corner_brackets(root, SacredPalette.LINE_2, 20, 42, 1)

	# 상단 프레임 스탬프 (브랜드/기술 chrome — ASCII)
	_stamp(root, "OF MYTH AND MEMORY · MAIN", Vector2(96, 40), HORIZONTAL_ALIGNMENT_LEFT, true)
	# 하단 프레임 스탬프
	var version_text := "V %s · BUILD %s" % [
		ProjectSettings.get_setting("application/config/version", "0.0.0"),
		BUILD_MONTH,
	]
	_stamp(root, version_text, Vector2(96, 1012), HORIZONTAL_ALIGNMENT_LEFT, false)
	_stamp(
			root,
			"STUDIO · UNSIGNED IMPRINT",
			Vector2(1224, 1012),
			HORIZONTAL_ALIGNMENT_RIGHT,
			false
	)

	# ── 왼쪽 한 열: 워드마크, 메뉴. 오른쪽은 일러스트를 가리지 않게 비운다 ──
	var left := VBoxContainer.new()
	left.position = Vector2(96, 112)
	left.size = Vector2(COLUMN_W, 860)
	left.add_theme_constant_override("separation", 0)
	root.add_child(left)

	var eyebrow := Label.new()
	eyebrow.theme_type_variation = "EyebrowLabel"
	eyebrow.add_theme_color_override("font_color", SacredPalette.FG_3)
	eyebrow.add_theme_font_size_override("font_size", 15)
	eyebrow.text = "— THE CARD GAME —"
	left.add_child(eyebrow)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	title.add_theme_constant_override("line_spacing", -8)
	# 긴 워드마크는 좌측 컬럼 폭에 맞춰 단어 단위로 스택
	title.autowrap_mode = TextServer.AUTOWRAP_WORD
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = tr("ui.main_menu.title")
	left.add_child(title)
	title.set_meta("_px_redo", _dress_title.bind(title))  # Shift+J 로 모양을 바꾸면 다시 부른다
	_dress_title(title)

	var brass_rule := ColorRect.new()
	brass_rule.color = SacredPalette.BRASS_600
	brass_rule.custom_minimum_size = Vector2(320, 1)
	var rule_mc := MarginContainer.new()
	rule_mc.add_theme_constant_override("margin_top", 24)
	rule_mc.add_theme_constant_override("margin_bottom", 20)
	rule_mc.add_child(brass_rule)
	left.add_child(rule_mc)

	var lspacer := Control.new()
	lspacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(lspacer)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	left.add_child(rows)

	# 메뉴 항목 — 번호 자동 부여
	var idx := 1
	if SaveManager.has_save():
		_add_ledger_row(rows, "%02d" % idx, tr("ui.main_menu.continue"), "", true, _on_continue)
		idx += 1
	_add_ledger_row(rows, "%02d" % idx, tr("ui.main_menu.new_game"), "", true, _on_new_game)
	idx += 1
	_add_ledger_row(rows, "%02d" % idx, tr("ui.main_menu.codex"), _codex_meta(), false, _on_codex)
	idx += 1
	_add_ledger_row(rows, "%02d" % idx, tr("tutorial.menu.entry"), "", false, _on_tutorial)
	idx += 1
	_add_ledger_row(rows, "%02d" % idx, tr("ui.main_menu.credits"), "", false, _on_credits)
	idx += 1
	_add_ledger_row(rows, "%02d" % idx, tr("ui.main_menu.quit"), "", false, _on_quit)


func _dress_title(title: Label) -> void:
	title.label_settings = null
	title.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	var src := SacredTheme.theme.get_font("font", "TitleLabel")
	var base: Font = src.base_font if src is FontVariation else src
	for size: int in TITLE_SIZES:
		var dots := (
				_dot_font(base as FontFile, size)
				if PixelSprite.enabled and base is FontFile
				else null
		)
		var fits := _title_lines(dots if dots != null else src, size, title.text) <= 2
		if not fits and size != TITLE_SIZES.back():
			continue
		title.add_theme_font_size_override("font_size", size)
		if dots != null:
			var look := LabelSettings.new()
			look.font = dots
			look.font_size = size
			look.font_color = SacredPalette.BRASS_300
			look.line_spacing = -8
			title.label_settings = look
			title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return


func _title_lines(font: Font, size: int, text: String) -> int:
	var lines := TextParagraph.new()
	lines.width = COLUMN_W
	lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	lines.add_string(text, font, size)
	return lines.get_line_count()


func _dot_font(src: FontFile, size: int) -> FontFile:
	var dots := FontFile.new()
	dots.data = src.data
	dots.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	dots.hinting = TextServer.HINTING_NONE
	dots.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	dots.fixed_size = size / TITLE_DOT
	dots.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	if src.resource_path.contains("Cinzel"):
		dots.set_embolden(0, 0.3)  # 획이 한 점보다 얇아 O 윗부분이 끊긴다
	return dots


# 도감 메타 — 카드 수집 진행도 (보유 / 전체)
func _codex_meta() -> String:
	var pm := get_node_or_null("/root/ProgressManager")
	if pm == null:
		return ""
	var total: int = CardCatalog.shown_cards().size()
	return "%d / %d" % [pm.discovered_card_count(), total]


# 프레임 chrome 스탬프 (모노, ASCII). dot=true 면 앞에 황동 점.
func _stamp(parent: Control, text: String, pos: Vector2, halign: int, dot: bool) -> void:
	if dot:
		var d := ColorRect.new()
		d.color = SacredPalette.BRASS_400
		d.position = Vector2(pos.x, pos.y + 7)
		d.size = Vector2(4, 4)
		parent.add_child(d)
	var lbl := _make_stamp_label(text, SacredPalette.FG_4)
	lbl.position = Vector2(pos.x + (12 if dot else 0), pos.y)
	lbl.size = Vector2(600, 18)
	lbl.horizontal_alignment = halign
	# 우측 정렬은 pos.x 를 우측 끝(1824)에 맞추기 위해 폭 기준 보정
	if halign == HORIZONTAL_ALIGNMENT_RIGHT:
		lbl.position = Vector2(1824 - 600, pos.y)
	parent.add_child(lbl)


func _make_stamp_label(text: String, color: Color) -> Label:
	var lbl := Label.new()
	lbl.add_theme_font_override("font", _mono_font)
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("line_spacing", 0)
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


# 장부형 메뉴 행 — 번호 + 라벨 + 메타 + 하단 구분선. 호버 시 황동 강조.
func _add_ledger_row(
		parent: VBoxContainer,
		num_str: String,
		label_text: String,
		meta_text: String,
		primary: bool,
		handler: Callable
) -> void:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, 76)
	row.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus"]:
		row.add_theme_stylebox_override(s, empty)
	parent.add_child(row)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 24)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hb)

	var num := Label.new()
	num.add_theme_font_override("font", _mono_font)
	num.add_theme_font_size_override("font_size", 16)
	num.add_theme_color_override(
			"font_color", SacredPalette.BRASS_400 if primary else SacredPalette.FG_3
	)
	num.text = num_str
	num.custom_minimum_size = Vector2(56, 0)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(num)

	var lbl := Label.new()
	lbl.theme_type_variation = "TitleLabel"
	lbl.add_theme_font_size_override("font_size", 42)
	lbl.add_theme_color_override(
			"font_color", SacredPalette.BONE_100 if primary else SacredPalette.FG_2
	)
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(lbl)

	var meta := Label.new()
	meta.add_theme_font_override("font", _mono_font)
	meta.add_theme_font_size_override("font_size", 15)
	meta.add_theme_color_override("font_color", SacredPalette.FG_2)
	meta.text = meta_text
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(meta)

	var rule := ColorRect.new()
	rule.color = SacredPalette.LINE_1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(rule)
	rule.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rule.offset_top = -2.0 if PixelSprite.enabled else -1.0
	rule.offset_bottom = 0.0

	row.mouse_entered.connect(func() -> void:
		lbl.add_theme_color_override("font_color", SacredPalette.BONE_100)
		num.add_theme_color_override("font_color", SacredPalette.BRASS_400)
		rule.color = SacredPalette.BRASS_400)
	row.mouse_exited.connect(func() -> void:
		lbl.add_theme_color_override(
				"font_color", SacredPalette.BONE_100 if primary else SacredPalette.FG_2
		)
		num.add_theme_color_override(
				"font_color", SacredPalette.BRASS_400 if primary else SacredPalette.FG_3
		)
		rule.color = SacredPalette.LINE_1)
	row.pressed.connect(handler)


# 저장은 영웅을 골라 새 런이 시작될 때 바뀐다(hero_select_scene). 고르다 돌아오면 하던 판이 그대로 남는다.
func _on_new_game() -> void:
	if SaveManager.has_save():
		ConfirmPopup.open(self, tr("ui.main_menu.confirm_new.message"),
			[tr("ui.main_menu.confirm_new.ok"), _offer_tutorial],
			[tr("ui.map.confirm_back.cancel"), Callable()])
	else:
		_offer_tutorial()


# 런도 튜토리얼도 해 본 적이 없으면 튜토리얼을 먼저 권한다.
func _offer_tutorial() -> void:
	if ProgressManager.run_count == 0 and ProgressManager.tutorial_completed.is_empty():
		ConfirmPopup.open(self, tr("ui.main_menu.tutorial_offer.message"),
			[tr("ui.main_menu.tutorial_offer.skip"), _go_chapter_select],
			[tr("tutorial.menu.entry"), GameManager.start_tutorial.bind(Lessons.ORDER[0])])
	else:
		_go_chapter_select()


func _go_chapter_select() -> void:
	SceneTransition.go("res://scenes/chapter_select/chapter_select_scene.tscn")


func _on_continue() -> void:
	if SaveManager.load_save():
		SceneTransition.go("res://scenes/map/map_scene.tscn")
	else:
		_explain_failed_load()


# 빈 지도로 들어가는 대신 까닭을 알리고, 파일을 어디에 남겼는지 보여 준다.
func _explain_failed_load() -> void:
	var damaged: bool = SaveManager.last_result == SaveManager.LoadResult.DAMAGED
	var message := tr("ui.main_menu.save_unsupported.message")
	if damaged:
		message = tr("ui.main_menu.save_damaged.message")
		if SaveManager.kept_name != "":
			message += "\n" + tr("ui.main_menu.save_damaged.kept") % SaveManager.kept_name
	var back := _reload if damaged else Callable()  # 사라진 이어하기 줄을 지운다
	ConfirmPopup.open(self, message,
		[tr("ui.game_over.btn_main_menu"), back],
		[tr("ui.main_menu.new_game"), _on_new_game], back)


func _reload() -> void:
	SceneTransition.go("res://scenes/main_menu/main_menu_scene.tscn")


func _on_codex() -> void:
	if get_node_or_null("CodexOverlay") != null:
		return
	var ov := CodexOverlayScene.instantiate()
	ov.name = "CodexOverlay"
	add_child(ov)


func _on_tutorial() -> void:
	SceneTransition.go("res://scenes/tutorial/tutorial_select_scene.tscn")


func _on_credits() -> void:
	if get_node_or_null("CreditsOverlay") != null:
		return
	var overlay := CreditsOverlay.new()
	overlay.name = "CreditsOverlay"
	add_child(overlay)


func _on_quit() -> void:
	get_tree().quit()
