# scenes/battle/hud/battle_deck_viewer.gd
# 전투 중 덱 보기: 영웅마다 한 탭, 탭 안에 뽑을·버린·소멸 카드 세 줄.
extends "res://scenes/components/deck_viewer_frame.gd"

const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const _CARD_W := 194.0
const _CARD_SCALE := _CARD_W / 140.0
const _TAB_PAD := Vector2(16.0, 8.0)
const _PILES := [
	["draw", "ui.battle.deck_viewer.draw"],
	["discard", "ui.battle.deck_viewer.discard"],
	["exhaust", "ui.battle.deck_viewer.exhaust"],
]

var _focus_hero: String


## focus_hero 의 탭을 먼저 보여 준다. 그런 영웅이 없으면 첫 탭.
func _init(focus_hero: String) -> void:
	_focus_hero = focus_hero
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = SacredPalette.INK_900
	panel_style.border_color = SacredPalette.BRASS_700
	panel_style.set_border_width_all(1)
	super({
		"height": 680.0, "backdrop": Color(0.0, 0.0, 0.0, 0.72), "margin": Vector2(24, 18),
		"rule_y": 58.0, "close_y": 16.0, "panel_style": panel_style,
		"brackets": [SacredPalette.BRASS_700, 20, 8, 2],
	})


func _ready() -> void:
	var title := Label.new()
	title.text = tr("ui.battle.btn_deck_view")
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	var tabs := _make_tabs()
	body.add_child(tabs)
	var hero_ids: Array = DeckManager.hero_ids()
	for hero_id: String in hero_ids:
		tabs.add_child(_make_page(hero_id))
	tabs.current_tab = maxi(0, hero_ids.find(_focus_hero))
	super()


func _make_tabs() -> TabContainer:
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 글꼴과 색을 줄 제목(AccentLabel)과 맞춘다
	if SacredTheme.theme != null:
		tabs.add_theme_font_override("font", SacredTheme.theme.get_font("font", "AccentLabel"))
	tabs.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	tabs.add_theme_color_override("font_selected_color", SacredPalette.BRASS_400)
	tabs.add_theme_color_override("font_unselected_color", SacredPalette.BRASS_700)
	tabs.add_theme_color_override("font_hovered_color", SacredPalette.BRASS_300)
	# 탭의 크기는 모두 같고, 고른 탭만 창과 같은 바탕에 위쪽 줄이 있다
	var selected := _make_tab_style(SacredPalette.INK_900)
	selected.border_color = SacredPalette.BRASS_400
	selected.border_width_top = 2
	tabs.add_theme_stylebox_override("tab_selected", selected)
	tabs.add_theme_stylebox_override("tab_unselected", _make_tab_style(Color.TRANSPARENT))
	tabs.add_theme_stylebox_override("tab_hovered", _make_tab_style(Color.TRANSPARENT))
	return tabs


func _make_tab_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_border_width_all(0)
	style.content_margin_left = _TAB_PAD.x
	style.content_margin_right = _TAB_PAD.x
	style.content_margin_top = _TAB_PAD.y
	style.content_margin_bottom = _TAB_PAD.y
	return style


func _make_page(hero_id: String) -> Control:
	var page := Control.new()
	page.name = BattleText.hero_name(hero_id)
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 8)
	page.add_child(columns)
	for pile: Array in _PILES:
		var cards: Array = DeckManager.pile_of(hero_id, pile[0]).duplicate()
		if pile[0] == "draw":
			cards.shuffle()  # 뽑을 차례는 알려 주지 않는다
		if columns.get_child_count() > 0:
			columns.add_child(_make_divider())
		columns.add_child(_make_column("%s (%d)" % [tr(pile[1]), cards.size()], cards))
	return page


func _make_divider() -> TextureRect:
	var divider := TextureRect.new()
	divider.texture = SacredTheme.make_center_bright_v_tex()
	divider.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	divider.stretch_mode = TextureRect.STRETCH_SCALE
	divider.custom_minimum_size = Vector2(2, 0)
	divider.size_flags_vertical = Control.SIZE_EXPAND_FILL
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return divider


func _make_column(header: String, cards: Array) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	column.add_child(_make_label(header, "AccentLabel"))
	var clip := Control.new()
	clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip.clip_children = Control.CLIP_CHILDREN_ONLY
	column.add_child(clip)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	clip.add_child(scroll)
	SacredTheme.style_sacred_scrollbar(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	if cards.is_empty():
		grid.add_child(_make_label(tr("ui.battle.deck_viewer.empty"), "SubLabel"))
	for card: Resource in cards:
		grid.add_child(_make_card(card))
	return column


func _make_label(text: String, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	return label


func _make_card(card: Resource) -> Control:
	var cell := Control.new()
	cell.custom_minimum_size = Vector2(_CARD_W, 200.0 * _CARD_SCALE)
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var node: Control = CARD_SCENE.instantiate()
	# 아래 가운데(70, 200)를 기준으로 커지며 칸의 왼쪽과 위로 밀려나는 만큼 옮긴다
	var pivot := Vector2(70.0, 200.0)
	GameSettings.apply_card_transform(node, pivot * (_CARD_SCALE - 1.0), pivot, _CARD_SCALE)
	node.setup(card, node.Mode.REWARD)
	cell.add_child(node)
	return cell
