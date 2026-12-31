# scenes/ui/codex_scene.gd
# 도감 — 카드/렐릭/몬스터 탭. 전체를 자동 집계해 그룹·정렬·필터·검색으로 열람.
# 수집/잠금: ProgressManager 의 발견 기록. 미발견은 흑백/카드백으로 표시.
# 이 파일은 화면 틀과 가상 스크롤만 맡는다. 탭마다 다른 것(목록·거르기·칸 그림)은 scenes/ui/codex/ 의 탭이 정한다.
# 오버레이(CanvasLayer) — 메인메뉴/맵/배틀/상점 위에 열리고 닫으면 원래 씬으로 복귀.
extends CanvasLayer

const Dropdown := preload("res://scenes/ui/codex/codex_dropdown.gd")
const Kit := preload("res://scenes/ui/codex/codex_kit.gd")
const Tab := preload("res://scenes/ui/codex/codex_tab.gd")
const CardFront := preload("res://scenes/card/card_scene_v2.gd")
const BoxStyle := preload("res://scenes/components/box_style.gd")
const DotGlyph := preload("res://scenes/ui/dot_glyph.gd")
const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const SETTINGS_OVERLAY := preload("res://scenes/ui/settings_overlay.tscn")

const TABS := {
	"card": preload("res://scenes/ui/codex/codex_card_tab.gd"),
	"relic": preload("res://scenes/ui/codex/codex_relic_tab.gd"),
	"monster": preload("res://scenes/ui/codex/codex_monster_tab.gd"),
}
const REALIZE_BUDGET_USEC := 6000  # 칸 그림 만들기가 한 프레임을 넘기지 않게

# 세션 내 유지 (도감 다시 열어도 보존)
static var _tab_id: String = "card"
static var _states: Dictionary = {}  # 탭 → Tab.State

var _tab: Tab
var _tabs: Dictionary = {}  # 이번에 연 탭들. 썸네일을 읽는 중일 수 있어 닫을 때까지 둔다.
var _art_before: Array = []  # 열기 전에 이미 읽어 둔 카드 그림
var _chips: Array[Button] = []
var _ui_root: Control = null  # 본문 UI 루트 — 언어 변경 시 이 노드만 재생성 (설정 자식은 보존)
var _cell_cache: Dictionary = {}  # 항목 → 칸. 정렬/필터 시 재인스턴스화 없이 reparent 만
var _scroll: ScrollContainer = null  # 가상 스크롤 가시성 판정용
var _realize_pending: bool = false  # 점진 realize 중복 예약 방지
var _locale_dirty: bool = false  # 도감 열린 동안 언어 변경됨 → 닫을 때 밑 씬 reload
var _grid_host: VBoxContainer
var _result_lbl: Label
var _tally_num: Label
var _tally_bar: ColorRect
var _search_edit: LineEdit


func _ready() -> void:
	_art_before = CardFront.art_paths()
	layer = 50  # 설정 버튼(9)/설정 오버레이(10) 위
	_open_tab()
	_build_ui()
	_render()
	LocaleManager.locale_changed.connect(_rebuild)


func _open_tab() -> void:
	if not _states.has(_tab_id):
		_states[_tab_id] = Tab.State.new()
	if not _tabs.has(_tab_id):
		_tabs[_tab_id] = TABS[_tab_id].new(_states[_tab_id])
	_tab = _tabs[_tab_id]


# 본문 UI 전체 재생성 (탭 전환/언어 변경 공용) — 설정 오버레이 자식은 보존
func _rebuild_view() -> void:
	if is_instance_valid(_ui_root):
		_ui_root.queue_free()  # 트리 내 셀은 함께 free
	_free_orphan_cells()  # 트리 밖 캐시 셀 정리
	_cell_cache.clear()
	_chips.clear()
	_build_ui()
	_render()


# 언어 변경 시 본문 라벨 라이브 갱신. 밑 씬은 도감 닫을 때 reload (그 전엔 안 보임).
func _rebuild(_locale: String = "") -> void:
	_locale_dirty = true
	if not is_instance_valid(_ui_root):
		return
	_rebuild_view()


func _switch_tab(tab_id: String) -> void:
	if tab_id == _tab_id:
		return
	_tab_id = tab_id
	_open_tab()
	_rebuild_view()


# ─────────────────────────── UI ───────────────────────────
func _build_ui() -> void:
	# 본문 UI 루트 — 언어 변경 시 이 노드만 재생성 (설정 오버레이 자식과 분리)
	_ui_root = Control.new()
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ui_root)
	move_child(_ui_root, 0)  # 설정 오버레이 자식보다 아래에 그려지도록
	_build_background()

	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	_ui_root.add_child(root)
	root.add_child(_build_header())
	_add_h_line(root)
	root.add_child(_build_tab_bar())
	_add_h_line(root)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root.add_child(body)
	body.add_child(_build_rail())

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	body.add_child(main)
	main.add_child(_build_toolbar())
	_result_lbl = Kit.eyebrow("", SacredPalette.BONE_400, 11)
	main.add_child(_with_margins(_result_lbl, 40, 10, 0, 0))
	main.add_child(_build_grid_area())

	# 설정 버튼 — 다른 씬과 동일한 우상단 코너 위치 (본문 위에 그림)
	_ui_root.add_child(_make_settings_button())


func _build_background() -> void:
	var bg := ColorRect.new()
	bg.color = SacredPalette.INK_1000
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP  # 하단 씬 입력 차단
	_ui_root.add_child(bg)
	# 격자 무늬 — 맵/메인메뉴와 동일한 crosshatch 오버레이
	var crosshatch := SacredTheme.make_crosshatch_overlay()
	crosshatch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root.add_child(crosshatch)
	PixelBackdrop.apply(bg, null, crosshatch)


func _build_grid_area() -> ScrollContainer:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 스크롤: 사용자 스크롤(value_changed)은 레이아웃 정착 후이므로 즉시 평가.
	# 리사이즈는 정착 대기 후 평가(레이아웃 중 셀이 (0,0)으로 잡혀 전부 realize 되는 것 방지).
	_scroll.get_v_scroll_bar().value_changed.connect(
		func(_value: float) -> void: _update_visible_cells()
	)
	_scroll.resized.connect(_update_visible_deferred)

	_grid_host = VBoxContainer.new()
	_grid_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_host.add_theme_constant_override("separation", 30)
	var margins := _with_margins(_grid_host, 40, 18, 40, 60)
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(margins)
	return _scroll


func _with_margins(
	content: Control, left: int, top: int, right: int, bottom: int
) -> MarginContainer:
	var box := MarginContainer.new()
	var margins := {"left": left, "top": top, "right": right, "bottom": bottom}
	for side: String in margins:
		if margins[side] != 0:
			box.add_theme_constant_override("margin_" + side, margins[side])
	box.add_child(content)
	return box


func _build_tab_bar() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN  # 좌측 정렬
	row.add_theme_constant_override("separation", 8)
	for tab_id: String in TABS:
		var active := tab_id == _tab_id
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = tr("ui.codex.tab." + tab_id)
		button.custom_minimum_size = Vector2(132, 36)
		button.add_theme_font_size_override("font_size", Kit.fs(14))
		var fill := Color(SacredPalette.BRASS_500, 0.18) if active else Kit.DIM_FILL
		var style := BoxStyle.make(
				fill, SacredPalette.BRASS_400 if active else SacredPalette.BRASS_700, Vector2(8, 8)
		)
		BoxStyle.dress(button, style, style)
		button.add_theme_color_override(
				"font_color", SacredPalette.BONE_100 if active else SacredPalette.BONE_400
		)
		button.add_theme_color_override("font_hover_color", SacredPalette.BONE_100)
		button.pressed.connect(_switch_tab.bind(tab_id))
		row.add_child(button)
	return _with_margins(row, 40, 10, 0, 10)


# title 을 화면 중앙에 두기 위해 좌/우 래퍼를 동일 비율로 확장한다.
func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 96)
	row.add_child(_make_back_area())
	row.add_child(_make_title())
	row.add_child(_make_tally())
	return _with_margins(row, 40, 24, 40, 16)


func _make_back_area() -> Control:
	var area := HBoxContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.alignment = BoxContainer.ALIGNMENT_BEGIN
	var back := Button.new()
	back.theme_type_variation = "VowButton"
	back.text = "‹  " + tr("ui.codex.back")
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	DotGlyph.dress(back, DotGlyph.BACK, tr("ui.codex.back"))
	back.pressed.connect(_on_back)
	SacredTheme.animate_button(back)
	area.add_child(back)
	return area


func _make_title() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var icon := TextureRect.new()
	icon.texture = IconUtils.get_ui_icon("icon_codex")
	IconUtils.fit_icon(icon, 28.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", Kit.fs(36))
	title.add_theme_color_override("font_color", SacredPalette.BONE_100)
	title.text = tr("ui.codex.title")
	row.add_child(title)
	box.add_child(row)
	return box


# 모은 수와 막대. 오른쪽에 설정 버튼과 겹치지 않을 만큼 빈자리를 둔다.
func _make_tally() -> Control:
	var area := HBoxContainer.new()
	area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.alignment = BoxContainer.ALIGNMENT_END
	area.add_theme_constant_override("separation", 16)
	var tally := VBoxContainer.new()
	tally.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tally.alignment = BoxContainer.ALIGNMENT_CENTER
	_tally_num = Label.new()
	_tally_num.theme_type_variation = "TitleLabel"
	_tally_num.add_theme_font_size_override("font_size", Kit.fs(24))
	_tally_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tally.add_child(_tally_num)
	var caption := Kit.eyebrow(tr("ui.codex.tally"), SacredPalette.BRASS_400, 9)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tally.add_child(caption)
	var bar_bg := ColorRect.new()
	bar_bg.color = SacredPalette.INK_600
	bar_bg.custom_minimum_size = Vector2(168, 4 if PixelSprite.enabled else 3)
	_tally_bar = ColorRect.new()
	_tally_bar.color = SacredPalette.BRASS_400
	_tally_bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	bar_bg.add_child(_tally_bar)
	tally.add_child(bar_bg)
	area.add_child(tally)
	var corner_pad := Control.new()
	corner_pad.custom_minimum_size = Vector2(32, 0)
	area.add_child(corner_pad)
	return area


# 설정 버튼 (아이콘) — 표준 settings_button.tscn 과 동일한 우상단 코너 위치
func _make_settings_button() -> Button:
	var b := Button.new()
	b.theme_type_variation = "IconButton"
	b.focus_mode = Control.FOCUS_NONE
	b.expand_icon = true
	b.anchor_left = 1.0
	b.anchor_top = 0.0
	b.anchor_right = 1.0
	b.anchor_bottom = 0.0
	b.offset_left = -50.0
	b.offset_top = 10.0
	b.offset_right = -10.0
	b.offset_bottom = 50.0
	IconUtils.dress_icon_button(b, "icon_settings")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.modulate = SacredPalette.BRASS_300
	b.tooltip_text = tr("ui.settings.title")
	b.pressed.connect(_on_settings)
	SacredTheme.animate_button(b)
	return b


# 설정 오버레이 — 도감 자식으로 띄우고 layer 를 도감(50) 위로 올려 가림 방지
func _on_settings() -> void:
	var overlay := get_node_or_null("SettingsOverlay")
	if overlay == null:
		overlay = SETTINGS_OVERLAY.instantiate()
		overlay.name = "SettingsOverlay"
		overlay.layer = 60  # 도감(50) 위
		add_child(overlay)
	# 언어 변경 시 밑 씬 reload 로 도감이 파괴되지 않도록 — 도감은 자체 재번역(_rebuild),
	# 밑 씬 reload 는 도감 닫을 때(_on_back) 직접 처리
	overlay.skip_scene_reload = true
	overlay.open()


func _build_rail() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(256, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(256, 0)
	rail.add_theme_constant_override("separation", 22)
	scroll.add_child(_with_margins(rail, 24, 22, 20, 40))

	var reset := Button.new()
	reset.theme_type_variation = "VowButton"
	reset.text = "✕  " + tr("ui.codex.reset")
	reset.add_theme_font_size_override("font_size", Kit.fs(10))
	reset.pressed.connect(_on_reset)
	rail.add_child(reset)
	for facet: Dictionary in _tab.facets():
		rail.add_child(Kit.eyebrow(facet["title"], SacredPalette.BRASS_400, 9))
		rail.add_child(_build_facet(facet))
	return scroll


func _build_facet(facet: Dictionary) -> Container:
	var column: bool = facet.get("column", false)
	var box: Container = VBoxContainer.new() if column else HFlowContainer.new()
	if column:
		box.add_theme_constant_override("separation", 4)
	else:
		box.add_theme_constant_override("h_separation", 6)
		box.add_theme_constant_override("v_separation", 6)
	for chip: Dictionary in facet["chips"]:
		var button := _make_chip(chip, facet["picks"])
		if column:
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_chips.append(button)
		box.add_child(button)
	return box


func _build_toolbar() -> Control:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)

	_add_tool_label(bar, tr("ui.codex.group"))
	var group_labels := {
		_tab.group_key: tr(_tab.group_label_key), "none": tr("ui.codex.group.flat")
	}
	var grouping := _tab.group_key if _tab.state.grouped else "none"
	_add_dropdown(bar, group_labels, grouping, func(key: String) -> void:
		_tab.state.grouped = key != "none")

	# 정렬 키가 하나뿐이면 방향 버튼만 둔다.
	_add_tool_label(bar, tr("ui.codex.sort"))
	if _tab.sort_keys.size() > 1:
		var sort_labels := {}
		for key: String in _tab.sort_keys:
			sort_labels[key] = tr("ui.codex.sort." + key)
		_add_dropdown(bar, sort_labels, _tab.state.sort, func(key: String) -> void:
			_tab.state.sort = key)
	bar.add_child(_make_dir_button())

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	bar.add_child(_make_search_edit())
	return _with_margins(bar, 40, 16, 40, 12)


func _add_tool_label(bar: HBoxContainer, text: String) -> void:
	var label := Kit.eyebrow(text, SacredPalette.BONE_400, 9)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(label)


func _add_dropdown(
	bar: HBoxContainer, labels: Dictionary, current: String, on_pick: Callable
) -> void:
	var dropdown := Dropdown.new(labels, current, _ui_root)
	dropdown.picked.connect(func(key: String) -> void:
		on_pick.call(key)
		_render())
	bar.add_child(dropdown)


# 오름/내림차순 토글 버튼 — sort 와 분리
func _make_dir_button() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(34, 30)
	b.add_theme_font_size_override("font_size", Kit.fs(13))
	var normal := BoxStyle.make(SacredPalette.INK_900, SacredPalette.BRASS_700)
	BoxStyle.dress(b, normal, BoxStyle.with_border(normal, SacredPalette.BRASS_500))
	b.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	b.add_theme_color_override("font_hover_color", SacredPalette.BONE_100)
	b.add_theme_color_override("font_pressed_color", SacredPalette.BONE_100)
	b.tooltip_text = tr("ui.codex.sort.dir")
	_refresh_dir_button(b)
	b.pressed.connect(func() -> void:
		_tab.state.dir *= -1
		_refresh_dir_button(b)
		_render())
	return b


func _refresh_dir_button(b: Button) -> void:
	b.text = "↑" if _tab.state.dir > 0 else "↓"


# 검색 LineEdit — 자체 StyleBox 적용 (테마 통일)
func _make_search_edit() -> LineEdit:
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "⌕  " + tr("ui.codex.search")
	_search_edit.text = _tab.state.search  # 유지된 검색어 복원
	_search_edit.custom_minimum_size = Vector2(190, 30)
	_search_edit.size_flags_horizontal = Control.SIZE_SHRINK_END
	_search_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_search_edit.add_theme_font_size_override("font_size", Kit.fs(11))
	_search_edit.clear_button_enabled = true
	if PixelSprite.enabled:
		_search_edit.add_theme_icon_override("clear", DotGlyph.texture(DotGlyph.CLOSE))
	_search_edit.keep_editing_on_text_submit = true  # 엔터 후에도 포커스 유지 → 이어서 입력
	_search_edit.caret_blink = true  # 포커스 시 커서 깜빡임
	var normal := BoxStyle.make(SacredPalette.INK_900, SacredPalette.BRASS_700, Vector2(10, 5))
	var focus := BoxStyle.with_border(normal, SacredPalette.BRASS_400)
	_search_edit.add_theme_stylebox_override("normal", normal)
	_search_edit.add_theme_stylebox_override("focus", focus)
	_search_edit.add_theme_color_override("font_color", SacredPalette.BONE_100)
	_search_edit.add_theme_color_override("font_placeholder_color", SacredPalette.BONE_400)
	_search_edit.add_theme_color_override("caret_color", SacredPalette.BRASS_300)
	_search_edit.text_changed.connect(func(t: String) -> void:
		_tab.state.search = t.strip_edges().to_lower()
		_render())
	return _search_edit


# chip: {"text" 또는 "icon", "value", "accent"(선택), "width"(선택)}. 고르면 picks에 value를 넣고 뺀다.
func _make_chip(chip: Dictionary, picks: Array) -> Button:
	var value: Variant = chip["value"]
	var accent: Color = chip.get("accent", SacredPalette.BRASS_500)
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var normal := BoxStyle.make(Kit.DIM_FILL, SacredPalette.BRASS_700, Vector2(10, 6))
	if chip.has("icon"):
		# 아이콘 칩 (희귀도 보석 / 카드 타입) — 텍스트/툴팁 없이 아이콘만. 정사각으로 왜곡 방지
		b.icon = chip["icon"]
		b.expand_icon = true
		b.custom_minimum_size = Vector2(40, 40)
		if PixelSprite.enabled:
			b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if IconUtils.is_pixel_icon(b.icon):
				normal.set_content_margin_all(4)  # 16점 그림이 2배(32)로 들어가게
	else:
		b.text = chip["text"]
		b.add_theme_font_size_override("font_size", Kit.fs(11))
		if chip.has("width"):
			b.custom_minimum_size = Vector2(chip["width"], 0)
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var picked := BoxStyle.with_border(normal, accent)
	picked.bg_color = Color(accent, 0.18)
	BoxStyle.dress(b, normal, normal)
	b.add_theme_stylebox_override("pressed", picked)
	b.add_theme_stylebox_override("hover_pressed", picked)
	b.add_theme_color_override("font_color", SacredPalette.BONE_400)
	b.add_theme_color_override("font_pressed_color", SacredPalette.BONE_100)
	b.add_theme_color_override("font_hover_color", SacredPalette.BONE_200)
	b.set_pressed_no_signal(value in picks)  # 유지된 필터 상태 반영
	b.toggled.connect(func(on: bool) -> void:
		picks.erase(value)
		if on:
			picks.append(value)
		_render())
	return b


func _add_h_line(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = SacredPalette.BRASS_700
	line.custom_minimum_size = Vector2(0, Kit.line_height())
	parent.add_child(line)


# ─────────────────────────── 툴바 핸들러 ───────────────────────────
func _on_reset() -> void:
	_tab.state.clear_filters()
	_search_edit.text = ""
	for chip in _chips:
		chip.set_pressed_no_signal(false)
	_render()


func _on_back() -> void:
	# 도감 열린 동안 언어가 바뀌었고 밑 씬이 라이브 갱신을 안 하는 경우(메뉴/맵 등) 닫으면서 reload
	# — 전투/상점은 자체 재번역하므로 reload 불필요(상태 보존). reload 가 도감도 함께 정리.
	if _locale_dirty:
		var gm := get_node_or_null("/root/GameManager")
		var live: bool = (
				gm != null
				and (gm.current_state in [gm.GameState.BATTLE, gm.GameState.SHOP])
		)
		if not live:
			get_tree().reload_current_scene()
			return
	queue_free()  # 오버레이 닫기 → 하단 씬으로 복귀


# ─────────────────────────── 렌더 ───────────────────────────
func _render() -> void:
	# 캐시된 카드 셀을 먼저 떼어내 컨테이너 free 시 함께 삭제되지 않게 함 (재인스턴스화 회피)
	for cell: Control in _cell_cache.values():
		if cell.get_parent() != null:
			cell.get_parent().remove_child(cell)
	for c in _grid_host.get_children():
		c.queue_free()  # 헤더·플로우 등 경량 컨테이너만 재생성

	var list := _tab.visible_items()
	_update_tally()
	_result_lbl.text = "%d / %d  %s" % [list.size(), _tab.items.size(), tr(_tab.noun_key)]
	if list.is_empty():
		_grid_host.add_child(_make_empty_note())
		return
	if _tab.state.grouped:
		for group_id: String in _tab.group_order:
			var in_group: Array = list.filter(
				func(item: Resource) -> bool: return _tab.group_of(item) == group_id
			)
			if not in_group.is_empty():
				_grid_host.add_child(_group_header(group_id, in_group))
				_grid_host.add_child(_grid_of(in_group))
	else:
		_grid_host.add_child(_grid_of(list))
	_update_visible_deferred()  # 레이아웃 후 가시 셀만 생성 (가상 스크롤)


func _make_empty_note() -> Label:
	var note := Label.new()
	note.theme_type_variation = "SubLabel"
	note.add_theme_color_override("font_color", SacredPalette.BONE_400)
	note.text = "—  " + tr("ui.codex.empty") + "  —"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return note


func _group_header(group_id: String, in_group: Array) -> Control:
	var accent := _tab.group_accent(group_id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var crest := ColorRect.new()
	crest.color = accent
	crest.custom_minimum_size = Vector2(10, 10) if PixelSprite.enabled else Vector2(9, 9)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(crest)

	var name_lbl := Label.new()
	name_lbl.theme_type_variation = "TitleLabel"
	name_lbl.add_theme_font_size_override("font_size", Kit.fs(24))
	name_lbl.add_theme_color_override("font_color", SacredPalette.BONE_100)
	name_lbl.text = _tab.group_title(group_id)
	row.add_child(name_lbl)

	var count := "%d / %d" % [_tab.discovered_count(in_group), in_group.size()]
	var meta := Kit.eyebrow(count, SacredPalette.BONE_400, 10)
	meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meta.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(meta)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var line := ColorRect.new()
	line.color = Color(accent, 0.26)
	line.custom_minimum_size = Vector2(0, Kit.line_height())
	box.add_child(line)
	return box


func _grid_of(list: Array) -> Control:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 18)
	flow.add_theme_constant_override("v_separation", 26)
	for item: Resource in list:
		flow.add_child(_get_cell(item))
	return flow


# 셀 — 한 번만 인스턴스화해 캐시. 정렬/필터 재렌더 시 재사용.
func _get_cell(item: Resource) -> Control:
	if not _cell_cache.has(item):
		_cell_cache[item] = _tab.make_cell(item)
	return _cell_cache[item]


# 트리에 붙지 않은(필터로 빠진) 캐시 셀 해제 — 고아 노드 누수 방지
func _free_orphan_cells() -> void:
	for cell: Control in _cell_cache.values():
		if cell.get_parent() == null:
			cell.free()


func _exit_tree() -> void:
	for tab: Tab in _tabs.values():
		tab.close()
	_free_orphan_cells()
	CardFront.trim_art(_art_before)


# 뷰포트(+상하 1화면 버퍼) 안의 미생성 셀만 realize.
# 셀의 "콘텐츠 내 상대 y"(스크롤 무관) vs scroll_vertical 로 판정 — get_global_rect 의
# 스크롤 트랜스폼 적용 타이밍에 의존하지 않아 value_changed 콜백에서도 정확.
func _update_visible_cells() -> void:
	if not is_instance_valid(_scroll) or _scroll.size.y <= 0.0:
		return
	var budget := _tab.realize_per_frame
	var waiting := false
	var from := Time.get_ticks_usec()
	for cell: Control in _cell_cache.values():
		if budget <= 0:
			break
		if cell.get_meta("realized") or not _is_near_view(cell):
			continue
		if not _tab.is_art_ready(cell):
			waiting = true
			continue
		_tab.realize(cell)
		budget -= 1
		if Time.get_ticks_usec() - from > REALIZE_BUDGET_USEC:
			budget = 0
	if budget <= 0 or waiting:
		_schedule_more_realize()  # 남은 가시 셀은 다음 프레임에 이어서


# 보이는 화면과 위아래 한 화면 안에 걸치는지
func _is_near_view(cell: Control) -> bool:
	if cell.get_parent() == null or not cell.is_visible_in_tree():
		return false
	var view := _scroll.size.y
	var y := cell.global_position.y - _grid_host.global_position.y  # 콘텐츠 내 상대 y
	return y + cell.size.y >= _scroll.scroll_vertical - view \
			and y <= _scroll.scroll_vertical + view * 2.0


# 점진 realize — 다음 프레임에 _update_visible_cells 재실행 (중복 예약 방지)
func _schedule_more_realize() -> void:
	if _realize_pending:
		return
	_realize_pending = true
	var tree := get_tree()
	if tree == null:
		_realize_pending = false
		return
	await tree.process_frame
	_realize_pending = false
	if is_inside_tree():
		_update_visible_cells()


# 레이아웃 정착 후 가시 셀 갱신 — _render 끝에서 fire-and-forget.
# 콘텐츠 높이가 뷰포트 이상이 될 때까지 대기(중첩 컨테이너 min_size 전파 완료 신호).
# 그 전엔 전 셀이 (0,0) 근처로 잡혀 전부 realize 되므로 정착을 기다려야 함.
# 콘텐츠가 뷰포트보다 짧으면 어차피 전부 보이므로 전부 realize 해도 무방.
func _update_visible_deferred() -> void:
	# tree 를 미리 잡아둠 — 언어 변경/씬 reload 로 도감이 트리에서 빠진 뒤
	# get_tree() 가 null 이 되어 터지는 것 방지 (await 재개 시 노드가 freed/detached 가능).
	var tree := get_tree()
	if tree == null:
		return
	for i in 12:
		await tree.process_frame
		if (
				not is_inside_tree()
				or not is_instance_valid(_scroll)
				or not is_instance_valid(_grid_host)
		):
			return
		if _grid_host.size.y >= _scroll.size.y:
			break
	if is_inside_tree():
		_update_visible_cells()


func _update_tally() -> void:
	var total := _tab.items.size()
	var have := _tab.discovered_count(_tab.items)
	_tally_num.text = "%d / %d" % [have, total]
	_tally_bar.anchor_right = clampf(float(have) / float(total), 0.0, 1.0) if total > 0 else 0.0
	_tally_bar.offset_right = 0.0


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		_on_back()
		get_viewport().set_input_as_handled()


# 검색창 밖을 클릭/터치하면 포커스 해제 (모바일 가상 키보드 닫힘).
# 배경 ColorRect 가 mouse 이벤트를 먹어 _unhandled_input 엔 안 오므로 _input 으로 선처리.
# 이벤트는 소비하지 않음 → 밑의 칩/버튼 클릭도 정상 동작.
func _input(ev: InputEvent) -> void:
	if not is_instance_valid(_search_edit) or not _search_edit.has_focus():
		return
	var pos
	if ev is InputEventMouseButton and ev.pressed:
		pos = ev.position
	elif ev is InputEventScreenTouch and ev.pressed:
		pos = ev.position
	else:
		return
	if not _search_edit.get_global_rect().has_point(pos):
		_search_edit.release_focus()
