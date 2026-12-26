# scenes/hero_select/hero_select_scene.gd
extends Control

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const _HR = preload("res://resources/heroes/hero_registry.gd")

const CARD_W := 290
const CARD_H := 340
const COLS := 3

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	var P := SacredPalette
	# 영입 모드: Act1 보스 영입 또는 첫 ELITE 영입 — 둘 다 RECRUIT 모드로 표시
	var is_recruit: bool = GameManager.pending_boss_recruit or GameManager.first_elite_recruit_pending
	var pm = get_node_or_null("/root/ProgressManager")

	var owned_ids: Array = []
	if is_recruit:
		var tm = get_node_or_null("/root/TeamManager")
		if tm:
			for h in tm.heroes:
				owned_ids.append(h.hero_id)

	var bg := ColorRect.new()
	bg.color = P.INK_900
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var bloom := SacredTheme.make_top_ellipse_bloom(0.18, Vector2(2.0, 0.8))
	bloom.position = Vector2.ZERO
	bloom.size = Vector2(1920, 720)
	add_child(bloom)

	var crosshatch := SacredTheme.make_crosshatch_overlay()
	crosshatch.position = Vector2.ZERO
	crosshatch.size = Vector2(1920, 1080)
	add_child(crosshatch)
	PixelBackdrop.apply(bg, bloom, crosshatch)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_vbox)

	var top_spacer := Control.new()
	top_spacer.custom_minimum_size = Vector2(0, 26)
	root_vbox.add_child(top_spacer)

	var eyebrow := Label.new()
	eyebrow.theme_type_variation = "EyebrowLabel"
	eyebrow.text = "— RECRUIT —" if is_recruit else "— CHOOSE YOUR HERO —"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.custom_minimum_size = Vector2(0, 26)
	root_vbox.add_child(eyebrow)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = tr("ui.hero_select.title_recruit") if is_recruit else tr("ui.hero_select.title_start")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(0, 60)
	root_vbox.add_child(title)
	LabelUtils.fit_text(title, 36, 22)

	var div_gap1 := Control.new()
	div_gap1.custom_minimum_size = Vector2(0, 10)
	root_vbox.add_child(div_gap1)

	var div := TextureRect.new()
	div.texture = SacredTheme.make_center_bright_h_tex()
	div.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	div.stretch_mode = TextureRect.STRETCH_SCALE
	div.custom_minimum_size = Vector2(0, 1)
	div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(div)

	var div_gap2 := Control.new()
	div_gap2.custom_minimum_size = Vector2(0, 18)
	root_vbox.add_child(div_gap2)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	scroll.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(hbox)

	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 50)
	grid.add_theme_constant_override("v_separation", 40)
	hbox.add_child(grid)

	for hid in _HR.all_hero_ids():
		var info: Dictionary = _HR.get_display_info(hid)
		var already_owned: bool = is_recruit and hid in owned_ids
		var is_locked: bool = (not is_recruit) and pm != null and not pm.is_hero_unlocked(hid)
		var inactive: bool = already_owned or is_locked

		# 카드 패널 (Sacred 톤 StyleBox)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(CARD_W, CARD_H)
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.clip_contents = false
		var style := StyleBoxFlat.new()
		style.bg_color = P.INK_1000 if inactive else P.INK_800
		style.set_border_width_all(1)
		style.border_color = P.BRASS_700 if inactive else P.BRASS_500
		style.set_content_margin(SIDE_LEFT, 0)
		style.set_content_margin(SIDE_RIGHT, 0)
		style.set_content_margin(SIDE_TOP, 0)
		style.set_content_margin(SIDE_BOTTOM, 0)
		panel.add_theme_stylebox_override("panel", style)
		grid.add_child(panel)

		var card_vbox := VBoxContainer.new()
		panel.add_child(card_vbox)

		# 이름과 HP 를 같은 라벨에 두면 영웅별 폰트가 HP 에도 적용돼 글씨체 통일 안 됨.
		# Label 두 개로 분리 — 이름만 영웅 폰트, HP 는 공용 sacred 폰트.
		var name_lbl := Label.new()
		name_lbl.theme_type_variation = "AccentLabel"
		name_lbl.add_theme_font_override("font", SacredTheme.get_hero_font(hid))
		name_lbl.text = tr(info.get("name", hid) as String)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.custom_minimum_size = Vector2(0, 26)
		if PixelSprite.enabled:  # 도트 글자는 줄이 낮아 위 테두리에 붙는다. 긴 이름은 모서리 장식을 피한다
			name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var pad := StyleBoxEmpty.new()
			pad.content_margin_left = 18.0
			pad.content_margin_right = 18.0
			pad.content_margin_top = 4.0
			name_lbl.add_theme_stylebox_override("normal", pad)
		if inactive:
			name_lbl.modulate = Color(1, 1, 1, 0.45)
		card_vbox.add_child(name_lbl)

		var hp_lbl := Label.new()
		hp_lbl.theme_type_variation = "AccentLabel"
		hp_lbl.text = "HP %d" % (info.get("hp", 0) as int)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hp_lbl.custom_minimum_size = Vector2(0, 19)
		if inactive:
			hp_lbl.modulate = Color(1, 1, 1, 0.45)
		card_vbox.add_child(hp_lbl)

		var illust_path := "res://assets/art/heroes/%s.png" % hid
		if PixelSprite.has(hid):
			# 머리부터 허리까지 3배로 — 카드 아래쪽은 잘린다
			var window := Control.new()
			window.clip_contents = true
			window.size_flags_vertical = Control.SIZE_EXPAND_FILL
			window.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bust := Sprite2D.new()
			bust.texture = PixelSprite.still(hid)
			bust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			bust.centered = false
			bust.scale = Vector2(3, 3)
			bust.position = Vector2(roundf((CARD_W - bust.texture.get_width() * 3) * 0.5), 6)
			if inactive:
				bust.modulate = Color(1, 1, 1, 0.45)
			window.add_child(bust)
			window.resized.connect(func() -> void:  # 이름이 길어 카드가 넓어져도 가운데
				bust.position.x = roundf((window.size.x - bust.texture.get_width() * 3) * 0.5))
			card_vbox.add_child(window)
		elif ResourceLoader.exists(illust_path):
			# 전신 일러스트 → 위 8% 건너뛰고 35% (얼굴/상체) 영역 crop 으로 표시 (스캔 영역 아래로)
			var src_tex: Texture2D = load(illust_path)
			var src_size: Vector2 = src_tex.get_size()
			var atlas := AtlasTexture.new()
			atlas.atlas = src_tex
			atlas.region = Rect2(0, src_size.y * 0.03, src_size.x, src_size.y * 0.35)
			var illust := TextureRect.new()
			illust.texture = atlas
			illust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			illust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			illust.size_flags_vertical = Control.SIZE_EXPAND_FILL
			illust.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if inactive:
				illust.modulate = Color(1, 1, 1, 0.45)
			card_vbox.add_child(illust)
		else:
			var illust := ColorRect.new()
			illust.color = P.INK_1000 if is_locked else P.INK_900
			illust.size_flags_vertical = Control.SIZE_EXPAND_FILL
			illust.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_vbox.add_child(illust)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 55)
		if already_owned:
			btn.text = tr("ui.hero_select.already_owned")
			btn.disabled = true
		elif is_locked:
			btn.text = tr("ui.hero_select.locked")
			btn.disabled = true
		else:
			btn.theme_type_variation = "PrimaryButton"
			btn.text = tr("ui.hero_select.btn_recruit") % tr(info.get("name", hid) as String) if is_recruit \
					else tr("ui.hero_select.btn_select") % tr(info.get("name", hid) as String)
			var captured_id: String = hid
			btn.pressed.connect(func(): _on_hero_selected(captured_id))
		card_vbox.add_child(btn)

		# PanelContainer는 직접 자식을 풀사이즈로 강제하므로, 브라켓은 overlay Control에 붙임
		var bracket_overlay := Control.new()
		bracket_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(bracket_overlay)
		var bracket_color: Color = P.BRASS_700 if inactive else P.BRASS_500
		SacredTheme.add_corner_brackets(bracket_overlay, bracket_color, 10, 4)
		if is_locked:
			var lock_tex := TextureRect.new()
			lock_tex.texture = IconUtils.get_ui_icon("lock_icon")
			lock_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lock_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			IconUtils.place_icon(lock_tex, Rect2(CARD_W / 2.0 - 25, 120, 50, 50), 48.0)
			lock_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bracket_overlay.add_child(lock_tex)
			if PixelSprite.enabled:
				bracket_overlay.resized.connect(func() -> void:
					lock_tex.position.x = roundf((bracket_overlay.size.x - lock_tex.size.x) * 0.5))
		if not inactive:
			SacredTheme.animate_button(btn)

	# 뒤로 — 아이콘만 (Serif arrow), 리크루트 모드에서는 숨김
	if not is_recruit:
		var btn_back := TextureButton.new()
		IconUtils.dress_button(btn_back, "back_arrow")
		btn_back.ignore_texture_size = true
		btn_back.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn_back.position = Vector2(60, 960)
		btn_back.size = Vector2(64, 44)
		btn_back.pressed.connect(_on_back)
		add_child(btn_back)
		SacredTheme.attach_icon_hover_anim(btn_back)

func _on_back() -> void:
	SceneTransition.go("res://scenes/chapter_select/chapter_select_scene.tscn")

func _on_hero_selected(hero_id: String) -> void:
	# 영입 trigger 두 가지: 첫 ELITE 영입 / Act1 보스 영입. 둘 다 complete_hero_recruit 가 처리.
	if GameManager.pending_boss_recruit or GameManager.first_elite_recruit_pending:
		GameManager.complete_hero_recruit(hero_id)
	else:
		GameManager.start_run(hero_id, GameManager.current_chapter)
		SaveManager.save()  # 하던 판의 저장은 새 런이 시작된 이때 바뀐다
		SceneTransition.go("res://scenes/map/map_scene.tscn")
