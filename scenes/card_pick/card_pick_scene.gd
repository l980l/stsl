# scenes/card_pick/card_pick_scene.gd
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const ArchetypeTally := preload("res://resources/cards/archetype_tally.gd")

const CELL_SIZE := Vector2(240.0, 432.0)
const CELL_GAP := 36.0
# 섹션 헤더 하단(~372) ~ 스킵 버튼 상단(940) 균등 분할
# 여백 = (940 - 372 - 432) / 2 ≈ 68 → 372 + 68 = 440
const CELL_Y := 440.0
const CARD_SCALE := 1.5
const CARD_SIZE := Vector2(210.0, 300.0)  # 140×200 카드의 1.5배
const CARD_TOP := 52.0

var _picked_count: int = 0
var _pick_max: int = 1
var _progress_lbl: Label = null
var _cells: Array[Panel] = []
var _cell_base_rects: Array = []
var _cell_cards: Array[Control] = []
var _cell_tweens: Array[Tween] = []
var _hovered_idx: int = -1


func _ready() -> void:
	if GameManager.card_rewards.is_empty():
		GameManager.complete_card_pick()
		return
	_pick_max = GameManager.card_rewards_pick_count
	_build_ui()


func _build_ui() -> void:
	var cx: float = 960.0
	PixelBackdrop.build(self)
	ScreenParts.add_card_header(
		self, tr("ui.reward.eyebrow"), tr("ui.reward.title"), tr("ui.reward.subtitle")
	)
	_build_tally(cx)
	_build_section_header(320.0, 1280.0, cx)
	_build_card_grid(cx)
	_build_skip(cx)


func _build_tally(cx: float) -> void:
	var entries := {
		"ui.reward.tally.turns": "%02d" % GameManager.last_battle_turns,
		"ui.reward.tally.damage": str(GameManager.last_battle_damage),
		"ui.reward.tally.gold": "+ %d" % GameManager.last_battle_gold,
	}
	var box_size := Vector2(240.0 if IconUtils.PixelSprite.enabled else 190.0, 62.0)  # 도트 글자가 더 넓다
	var gap: float = 28.0
	var total_w: float = box_size.x * 3.0 + gap * 2.0
	var start_x: float = cx - total_w * 0.5
	var x := start_x
	for key: String in entries:
		_build_tally_box(Rect2(Vector2(x, 226.0), box_size), tr(key), entries[key])
		x += box_size.x + gap

	# 카론에게 뱃삯을 잃었으면 집계 칸 아래에 한 줄로 알린다. 위의 획득 금화와 실제 잔액이 다른 까닭이다.
	if GameManager.last_battle_toll > 0:
		# 칸 아래(288)와 진행 표시(314) 사이. 글자 줄 높이는 23
		_build_toll_line(Rect2(start_x, 226.0 + box_size.y + 1.0, total_w, 23.0))


func _build_tally_box(rect: Rect2, label_text: String, value: String) -> void:
	var box := Panel.new()
	box.position = rect.position
	box.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.027, 0.020, 0.012, 0.6)
	style.border_color = SacredPalette.BRASS_700
	style.set_border_width_all(1)
	box.add_theme_stylebox_override("panel", style)
	add_child(box)
	SacredTheme.add_corner_brackets(box, SacredPalette.BRASS_500, 8, 3)

	var mono_font := SacredTheme.font_for_file("SpaceMono-Regular.ttf")
	var name_lbl := _make_tally_label(
		label_text, mono_font, SacredTheme.FS_SMALL, SacredPalette.BONE_400
	)
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_fill_tally_row(box, name_lbl, 7.0, 16.0, SacredTheme.FS_SMALL, SacredTheme.FS_SMALL)

	var display_font: Font = SacredTheme.theme.get_font("font", "TitleLabel")
	var value_lbl := _make_tally_label(value, display_font, 24, SacredPalette.BONE_100)
	_fill_tally_row(box, value_lbl, 28.0, 28.0, 24, 14)


func _make_tally_label(text: String, font: Font, font_px: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", font_px)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _fill_tally_row(box: Panel, lbl: Label, y: float, h: float, max_px: int, min_px: int) -> void:
	var row := Control.new()
	row.position = Vector2(0.0, y)
	row.size = Vector2(box.size.x, h)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	row.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	LabelUtils.fit_text(lbl, max_px, min_px, box.size.x)


func _build_toll_line(rect: Rect2) -> void:
	var toll := Label.new()
	toll.name = "TollLine"
	toll.text = tr("mech.ferry_toll.toast_lost") % GameManager.last_battle_toll
	if TranslationServer.get_locale().begins_with("ko"):
		toll.text = EffectResource.fix_korean_number_particles(toll.text)  # "15을" → "15를"
	toll.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	toll.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	toll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toll.position = rect.position
	toll.size = rect.size
	add_child(toll)
	LabelUtils.fit_text(toll, SacredTheme.FS_SMALL, SacredTheme.FS_SMALL, rect.size.x)


func _build_section_header(sx: float, sw: float, cx: float) -> void:
	_progress_lbl = Label.new()
	_progress_lbl.text = tr("ui.reward.progress") % [_picked_count, _pick_max]
	_progress_lbl.theme_type_variation = "EyebrowLabel"
	_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_lbl.position = Vector2(sx, 314.0)
	_progress_lbl.size = Vector2(sw, 18.0)
	add_child(_progress_lbl)

	var row_y: float = 344.0
	var row_w: float = 1080.0
	var row_x: float = cx - row_w * 0.5

	# HBoxContainer: 텍스트 블록 중앙 고정 + 양쪽 가로선이 텍스트 길이에 맞게 자동 조절
	var row_hbox := HBoxContainer.new()
	row_hbox.position = Vector2(row_x, row_y)
	row_hbox.size = Vector2(row_w, 26.0)
	row_hbox.add_theme_constant_override("separation", 0)
	add_child(row_hbox)

	ScreenParts.add_flex_line(row_hbox, 40.0, SacredPalette.BRASS_700)

	var pad_l := Control.new()
	pad_l.custom_minimum_size = Vector2(16.0, 0.0)
	row_hbox.add_child(pad_l)

	var idx_lbl := Label.new()
	idx_lbl.text = tr("ui.reward.section.card_index")
	idx_lbl.theme_type_variation = "EyebrowLabel"
	idx_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idx_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	idx_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	idx_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_hbox.add_child(idx_lbl)

	var pad_mid := Control.new()
	pad_mid.custom_minimum_size = Vector2(10.0, 0.0)
	row_hbox.add_child(pad_mid)

	var sec_title := Label.new()
	sec_title.text = tr("ui.reward.section.card_title")
	sec_title.theme_type_variation = "AccentLabel"
	sec_title.add_theme_font_size_override("font_size", 19)
	sec_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sec_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sec_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row_hbox.add_child(sec_title)
	LabelUtils.fit_text(sec_title, 19, SacredTheme.FS_SMALL, 480.0)

	var pad_r := Control.new()
	pad_r.custom_minimum_size = Vector2(16.0, 0.0)
	row_hbox.add_child(pad_r)

	ScreenParts.add_flex_line(row_hbox, 40.0, SacredPalette.BRASS_700)


func _build_card_grid(cx: float) -> void:
	var cards: Array = GameManager.card_rewards
	# 도감 — 보상으로 진열된 카드는 "관측(발견)" 처리 (획득 안 해도 발견 상태)
	for card: Resource in cards:
		if card != null and card.card_name != "":
			ProgressManager.observe_card(card.owner_id + "|" + card.card_name)

	var total_w: float = cards.size() * CELL_SIZE.x + (cards.size() - 1) * CELL_GAP
	var deck: Array = DeckManager.get_full_deck()
	for i in cards.size():
		var x: float = cx - total_w * 0.5 + i * (CELL_SIZE.x + CELL_GAP)
		_build_cell(cards[i], deck, Vector2(x, CELL_Y))


func _build_cell(card: Resource, deck: Array, pos: Vector2) -> void:
	var cell := Panel.new()
	cell.position = pos
	cell.size = CELL_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.078, 0.063, 0.047, 0.4)
	style.border_color = SacredPalette.BRASS_700
	style.set_border_width_all(1)
	cell.add_theme_stylebox_override("panel", style)
	add_child(cell)
	SacredTheme.add_corner_brackets(cell, SacredPalette.BRASS_500, 12, 6)
	_add_archetype_label(cell, card, deck)

	var wrapper := Control.new()
	wrapper.custom_minimum_size = CARD_SIZE
	wrapper.position = Vector2((CELL_SIZE.x - CARD_SIZE.x) * 0.5, CARD_TOP)
	wrapper.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.add_child(wrapper)

	var pivot := Vector2(70.0, 200.0)
	var card_node: Control = CARD_SCENE.instantiate()
	GameSettings.apply_card_transform(card_node, pivot * (CARD_SCALE - 1.0), pivot, CARD_SCALE)
	card_node.setup(card, card_node.Mode.REWARD)
	wrapper.add_child(card_node)

	var take_btn := Button.new()
	take_btn.text = tr("ui.reward.btn_take").to_upper()
	take_btn.theme_type_variation = "VowButton"
	take_btn.add_theme_font_override("font", SacredTheme.font_for_file("SpaceMono-Regular.ttf"))
	take_btn.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	take_btn.position = Vector2(16.0, CARD_TOP + CARD_SIZE.y + 20.0)
	take_btn.size = Vector2(CELL_SIZE.x - 32.0, 36.0)
	SacredTheme.animate_button(take_btn)
	cell.add_child(take_btn)

	_cells.append(cell)
	_cell_base_rects.append(Rect2(pos, CELL_SIZE))
	_cell_cards.append(card_node)
	_cell_tweens.append(null)
	take_btn.pressed.connect(_on_card_selected.bind(card, cell, take_btn, card_node))
	card_node.card_clicked.connect(func(_c: Resource) -> void:
		_on_card_selected(card, cell, take_btn, card_node)
	)


# 아키타입 태그 + 이미 덱에 있는 같은 아키타입 장수 — 보상을 고를 때 덱 방향을 판단하게 한다.
# 태그가 없는 카드는 기존 ✦ 장식을 둔다.
func _add_archetype_label(cell: Panel, card: Resource, deck: Array) -> void:
	var lbl := Label.new()
	lbl.theme_type_variation = "AccentLabel"
	lbl.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.position = Vector2(8.0, 12.0)
	lbl.size = Vector2(CELL_SIZE.x - 16.0, 36.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(lbl)

	var tally := ArchetypeTally.of(card, deck)
	if tally.is_empty():
		lbl.text = "✦"
		lbl.add_theme_font_size_override("font_size", 28)
		return
	lbl.name = "ArchetypeTag"
	if IconUtils.PixelSprite.enabled:
		# 긴 말은 줄이지 않고 두 줄로. 글자보다 먼저 켜야 칸이 글자 길이만큼 넓어지지 않는다.
		# 말줄임은 켜지 않는다 (둘째 줄로 넘기지 않고 첫 줄에서 끊는다)
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.position = Vector2(20.0, 4.0)  # 모서리 장식을 피한다
		lbl.size = Vector2(CELL_SIZE.x - 40.0, 48.0)
		lbl.add_theme_constant_override("line_spacing", -3)  # 둘째 줄이 카드 테두리에 붙지 않게
	lbl.text = tr("ui.reward.archetype_owned") % [tally["label"], tally["owned"]]
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	if not IconUtils.PixelSprite.enabled:
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		LabelUtils.fit_text(lbl, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL, CELL_SIZE.x - 16.0)


# 마우스를 올린 칸은 8px 떠오르고 테두리와 카드가 빛난다.
func _set_cell_lit(i: int, lit: bool) -> void:
	var cell := _cells[i]
	if _cell_tweens[i] and _cell_tweens[i].is_valid():
		_cell_tweens[i].kill()
	var tw := cell.create_tween().set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT if lit else Tween.EASE_IN)
	tw.tween_property(cell, "position:y", CELL_Y - 8.0 if lit else CELL_Y, 0.18)
	_cell_tweens[i] = tw
	var style: StyleBoxFlat = cell.get_theme_stylebox("panel")
	style.border_color = SacredPalette.BRASS_400 if lit else SacredPalette.BRASS_700
	if lit:
		_cell_cards[i].set_glow_color(SacredPalette.BRASS_300)
	_cell_cards[i].tween_glow(1.0 if lit else 0.0, 0.20)


func _build_skip(cx: float) -> void:
	var mono_font := SacredTheme.font_for_file("SpaceMono-Regular.ttf")
	var skip_btn := Button.new()
	skip_btn.text = tr("ui.reward.btn_skip").to_upper()
	skip_btn.theme_type_variation = "VowButton"
	skip_btn.add_theme_font_override("font", mono_font)
	skip_btn.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	# 카드 하단(~872) ~ 화면 하단(1080) 중앙 = 976, 버튼 높이 40 → y=956
	skip_btn.position = Vector2(cx - 140.0, 940.0)
	skip_btn.size = Vector2(280.0, 40.0)
	skip_btn.pressed.connect(_on_skip)
	SacredTheme.animate_button(skip_btn)
	# 글자가 길면(그리스어) 단추가 오른쪽으로만 넓어진다 — 넓어진 만큼 다시 가운데로
	skip_btn.resized.connect(
			func() -> void: skip_btn.position.x = roundf(cx - skip_btn.size.x * 0.5)
	)
	add_child(skip_btn)


func _process(_dt: float) -> void:
	if _cells.is_empty():
		return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var found: int = -1
	for i in _cells.size():
		var cell: Panel = _cells[i]
		if not is_instance_valid(cell):
			continue
		if cell.modulate.r < 0.9:
			continue
		if _cell_base_rects[i].has_point(mouse_pos):
			found = i
			break
	if found == _hovered_idx:
		return
	if _hovered_idx >= 0:
		_set_cell_lit(_hovered_idx, false)
	if found >= 0:
		_set_cell_lit(found, true)
	_hovered_idx = found


func _on_card_selected(card: Resource, cell: Panel, cta: Button, card_node: Control) -> void:
	if _picked_count >= _pick_max:
		return
	DeckManager.add_card_to_deck(card)
	cell.modulate = Color(0.45, 0.45, 0.45)
	cta.disabled = true
	card_node.tween_glow(0.0, 0.10)
	_picked_count += 1
	if _progress_lbl:
		_progress_lbl.text = tr("ui.reward.progress") % [_picked_count, _pick_max]
	if _picked_count >= _pick_max:
		GameManager.complete_card_pick()


func _on_skip() -> void:
	GameManager.complete_card_pick()
