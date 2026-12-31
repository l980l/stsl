# scenes/map/map_scene.gd
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")
const ConfirmPopup := preload("res://scenes/ui/confirm_popup.gd")
const Difficulty := preload("res://autoload/run/difficulty.gd")
const MapNodeRes = preload("res://resources/map_node_resource.gd")
const MapDeckViewer := preload("res://scenes/map/map_deck_viewer.gd")

const NODE_SIZE := 56
const COL_GAP := 130  # MapGenerator.COLS=7 과 동기화: 7×130=910
const FLOOR_GAP := 180
const MAP_PAD_TOP := 48  # 보스 노드 위 여백
const MAP_PAD_BOT := 64  # floor 0 노드 아래 여백
const MAP_SCROLL_TOP := 150  # 스크롤 영역 시작 Y (타이틀·렐릭 아래)
# 방 아이콘 풀이: 파티 패널 아래 오른쪽 빈 곳
const LEGEND_POS := Vector2(1600, 776)
const LEGEND_W := 260.0
const LEGEND_ROW_H := 34.0
const LEGEND_ROOMS: Array[int] = [
	MapNodeRes.RoomType.BATTLE,
	MapNodeRes.RoomType.ELITE,
	MapNodeRes.RoomType.EVENT,
	MapNodeRes.RoomType.SHOP,
	MapNodeRes.RoomType.REST,
	MapNodeRes.RoomType.BOSS,
]
const _MAP_W := 7 * COL_GAP
const COL_X_BASE := int((1920 - _MAP_W) / 2.0) + int(COL_GAP / 2.0)

var _node_buttons: Dictionary = {}  # node_id → Button
var _relic_container: FlowContainer
var _map_scroll: ScrollContainer = null
var _map_content: Control = null
var _deck_viewer: MapDeckViewer = null
var _confirm_popup: CanvasLayer = null

# 스토리 오버레이 상태 (풀블랙 막 위 한 줄씩 노출 + 클릭 advance)
const _STORY_DWELL := 2.0  # 다음 줄 자동 노출까지 대기(초)
var _story_layer: CanvasLayer = null
var _story_root: Control = null
var _story_prompt: Label = null
var _story_timer: Timer = null
var _story_pulse: Tween = null
var _story_labels: Array[Label] = []
var _story_tweens: Array[Tween] = []
var _story_lines: Array[String] = []
var _story_idx: int = 0
var _story_active: bool = false
var _story_dismissing: bool = false


func _trf(key: String, args) -> String:
	var s := tr(key)
	if "%d" in s or "%s" in s or "%f" in s:
		return s % args
	return s


func _ready() -> void:
	_build_ui()
	_refresh_map()
	call_deferred("_init_map_scroll")
	_show_story_overlays()


# 스토리 오버레이 — 신역 진입(act 변경 시 1회) + 각성(런당 1회, act1 진입).
# 100% 불투명 검정 막 위에 문구를 한 줄씩 노출. 클릭하면 다음 줄 즉시, 마지막 줄 뒤 클릭하면 해제.
func _show_story_overlays() -> void:
	var lines: Array[String] = []
	# 각성 — 런당 1회(act1 진입). "눈을 뜬다" 가 신역 인식보다 먼저.
	if GameManager.claim_awakening_line():
		var ak: String = GameManager.pick_story_key("awakening")
		var at: String = tr(ak)
		if at != "" and at != ak:
			lines.append(at)
	# 신역 진입 — act 변경 시 1회.
	if GameManager.claim_realm_intro():
		var idx: int = GameManager.current_act - 1
		if idx >= 0 and idx < GameManager.act_mythologies.size():
			var rk: String = "story.realm.%s.intro" % GameManager.act_mythologies[idx]
			var rt: String = tr(rk)
			if rt != "" and rt != rk:
				lines.append(rt)
	if lines.is_empty():
		return
	_story_lines = lines
	_story_idx = 0
	_story_active = true
	_story_dismissing = false
	get_viewport().gui_release_focus()
	_build_story_overlay()


func _build_story_overlay() -> void:
	_story_layer = CanvasLayer.new()
	_story_layer.layer = 128  # 맵·HUD 위
	add_child(_story_layer)

	_story_root = Control.new()
	_story_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_story_root.mouse_filter = Control.MOUSE_FILTER_STOP  # 뒤 맵 클릭 차단 + 입력 수집
	_story_root.modulate = Color(1, 1, 1, 0)
	_story_root.gui_input.connect(_on_story_gui_input)
	_story_layer.add_child(_story_root)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)  # 100% 불투명 검정
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_root.add_child(bg)

	_story_labels = []
	_story_tweens = []

	_story_prompt = Label.new()
	_story_prompt.text = tr("story.continue")
	_story_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_story_prompt.offset_top = -128
	_story_prompt.offset_bottom = -84
	_story_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story_prompt.add_theme_font_size_override("font_size", 16)
	_story_prompt.add_theme_color_override("font_color", Color(0.62, 0.60, 0.55))
	_story_prompt.modulate = Color(1, 1, 1, 0)
	_story_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_story_root.add_child(_story_prompt)

	_story_timer = Timer.new()
	_story_timer.one_shot = true
	_story_timer.timeout.connect(_story_step)
	_story_root.add_child(_story_timer)

	# 막 페이드 인 후 첫 줄.
	var tw := create_tween()
	tw.tween_property(_story_root, "modulate:a", 1.0, 0.3)
	tw.tween_callback(_story_step)


# 현재 인덱스 줄을 노출하고 다음 줄을 예약. 마지막이면 프롬프트 표시.
func _story_step() -> void:
	if not _story_active or _story_dismissing:
		return
	_story_timer.stop()
	if _story_idx >= _story_lines.size():
		return
	_spawn_story_line(_story_lines[_story_idx])
	_story_idx += 1
	if _story_idx < _story_lines.size():
		_story_timer.start(_STORY_DWELL)
	else:
		_show_story_prompt()


# 한 줄 라벨 추가 — 폭 1100 으로 1프레임 대기 후 실제 높이를 재서 전체를 세로 중앙에 배치.
func _spawn_story_line(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.theme_type_variation = "SubLabel"
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78))
	lbl.modulate = Color(1, 1, 1, 0)
	lbl.position = Vector2(410, 540)
	lbl.size = Vector2(1100, 10)
	_story_root.add_child(lbl)
	_story_labels.append(lbl)

	# 폭(1100) 기준 줄바꿈 확정을 위해 1프레임 대기 후 재배치.
	await get_tree().process_frame
	if not _story_active or _story_dismissing or not is_instance_valid(lbl):
		return
	_relayout_story_labels(lbl)


# 모든 줄의 실제 렌더 높이를 합해 세로 중앙 배치. 새 줄은 살짝 아래서 올라오며 페이드 인, 기존 줄은 새 위치로 이동.
func _relayout_story_labels(new_lbl: Label) -> void:
	for t in _story_tweens:
		if t and t.is_valid():
			t.kill()
	_story_tweens.clear()

	var gap := 24.0
	var heights: Array[float] = []
	var total := 0.0
	for lbl in _story_labels:
		var lh: float = float(lbl.get_line_height())
		var h: float = maxf(lbl.get_line_count(), 1) * lh
		lbl.size = Vector2(1100, h)
		heights.append(h)
		total += h
	total += gap * maxf(_story_labels.size() - 1, 0)

	var y: float = (1080.0 - total) / 2.0
	for i in _story_labels.size():
		var lbl: Label = _story_labels[i]
		var tw := create_tween()
		if lbl == new_lbl:
			lbl.position = Vector2(410, y + 14.0)  # 살짝 아래서 시작
			tw.set_parallel(true)
			tw.tween_property(lbl, "modulate:a", 0.96, 0.5)
			tw.tween_property(
					lbl, "position:y", y, 0.45
			).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			lbl.modulate.a = 0.96  # 이전 fade 가 중단됐을 수 있어 가시성 보장
			tw.tween_property(
					lbl, "position:y", y, 0.45
			).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_story_tweens.append(tw)
		y += heights[i] + gap


func _show_story_prompt() -> void:
	var tw := create_tween()
	tw.tween_property(_story_prompt, "modulate:a", 0.85, 0.6)
	tw.tween_callback(_start_story_pulse)


func _start_story_pulse() -> void:
	if not is_instance_valid(_story_prompt) or _story_dismissing:
		return
	_story_pulse = create_tween().set_loops()
	_story_pulse.tween_property(_story_prompt, "modulate:a", 0.45, 1.1).set_trans(Tween.TRANS_SINE)
	_story_pulse.tween_property(_story_prompt, "modulate:a", 0.85, 1.1).set_trans(Tween.TRANS_SINE)


func _on_story_gui_input(ev: InputEvent) -> void:
	if not _story_active or _story_dismissing:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_story_root.accept_event()
		if _story_idx < _story_lines.size():
			_story_step()  # 다음 줄 즉시
		else:
			_story_dismiss()


# 키보드로도 진행 — Space/Enter 는 다음 줄, Esc 는 전체 건너뛰기.
func _story_handle_key(ev: InputEvent) -> void:
	if _story_dismissing or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	match ev.keycode:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_story_dismiss()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			get_viewport().set_input_as_handled()
			if _story_idx < _story_lines.size():
				_story_step()
			else:
				_story_dismiss()


func _story_dismiss() -> void:
	if _story_dismissing:
		return
	_story_dismissing = true
	if _story_timer:
		_story_timer.stop()
	if _story_pulse and _story_pulse.is_valid():
		_story_pulse.kill()
	for t in _story_tweens:
		if t and t.is_valid():
			t.kill()
	_story_tweens.clear()
	var tw := create_tween()
	tw.tween_property(_story_root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_free_story_overlay)


func _free_story_overlay() -> void:
	_story_active = false
	_story_dismissing = false
	if is_instance_valid(_story_layer):
		_story_layer.queue_free()
	_story_layer = null
	_story_root = null
	_story_prompt = null
	_story_timer = null
	_story_pulse = null
	_story_labels = []
	_story_tweens = []


func _input(ev: InputEvent) -> void:
	if _story_active:
		_story_handle_key(ev)
		return


func _unhandled_input(ev: InputEvent) -> void:
	if _story_active:
		return
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		if _deck_viewer:
			_deck_viewer.close()
			get_viewport().set_input_as_handled()


func _build_ui() -> void:
	# 배경
	PixelBackdrop.build(self)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = _trf("ui.map.act_title", GameManager.current_act)
	title.position = Vector2(760, 45)
	title.size = Vector2(400, 54)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	LabelUtils.fit_text(title, 40, 22)
	if GameManager.difficulty > 0:
		var trial := Label.new()
		trial.theme_type_variation = "AccentLabel"
		trial.text = Difficulty.title(GameManager.difficulty)
		trial.position = Vector2(760, 104)
		trial.size = Vector2(400, 26)
		trial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(trial)

	# 골드 소지량 (좌측 상단 — 상점씬과 동일)
	ScreenParts.add_gold_label(self)

	# 릴릭 표시
	_relic_container = FlowContainer.new()
	_relic_container.position = Vector2(20, 70)
	_relic_container.size = Vector2(1880, 72)
	_relic_container.add_theme_constant_override("h_separation", 6)
	_relic_container.add_theme_constant_override("v_separation", 4)
	add_child(_relic_container)
	_refresh_relics()

	# 타이틀~스크롤 구분선
	ScreenParts.add_gold_line(self, Vector2(64, 146), Vector2(1920 - 128, 2))

	# 맵 스크롤 영역
	var content_h := MAP_PAD_TOP + (MapGenerator.FLOORS - 1) * FLOOR_GAP + NODE_SIZE + MAP_PAD_BOT
	_map_scroll = ScrollContainer.new()
	_map_scroll.position = Vector2(0, MAP_SCROLL_TOP)
	_map_scroll.size = Vector2(1920, 1080 - MAP_SCROLL_TOP)
	_map_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_map_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_map_scroll)

	_map_content = Control.new()
	_map_content.custom_minimum_size = Vector2(1920, content_h)
	_map_scroll.add_child(_map_content)

	# 연결선 먼저 그리기 (버튼 뒤에)
	_draw_connections()

	# 노드 버튼 생성
	for node in GameManager.run_map:
		_create_node_button(node)

	# 오버레이 UI (스크롤 위에 렌더)
	# 덱 보기 — 아이콘만 (배틀씬과 동일 TextureButton 패턴 + 호버 트윈)
	const _DECK_ICON_PX := 76  # 픽셀 그림(38점)의 2배
	var deck_btn := TextureButton.new()
	IconUtils.dress_button(deck_btn, "icons/deck-fan")
	deck_btn.ignore_texture_size = true
	deck_btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	deck_btn.position = Vector2(50, 570)
	deck_btn.size = Vector2(_DECK_ICON_PX, _DECK_ICON_PX)
	deck_btn.pressed.connect(_show_deck_viewer)
	add_child(deck_btn)
	_attach_icon_hover_anim(deck_btn)

	ScreenParts.add_back_button(self, _on_back_pressed)

	_build_party_panel()
	_build_legend()


func _build_legend() -> void:
	var legend := VBoxContainer.new()
	legend.name = "MapLegend"
	legend.position = LEGEND_POS
	legend.add_theme_constant_override("separation", 0)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(legend)
	var header := Label.new()
	header.text = "— MAP LEGEND —"
	header.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	header.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.custom_minimum_size = Vector2(LEGEND_W, 26)
	legend.add_child(header)
	for room_type: int in LEGEND_ROOMS:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = LEGEND_ROW_H
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		legend.add_child(row)
		var icon := TextureRect.new()
		icon.texture = IconUtils.get_room_icon(room_type)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(LEGEND_ROW_H, LEGEND_ROW_H)
		row.add_child(icon)
		var label := Label.new()
		label.text = _room_type_text(room_type)
		label.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		label.add_theme_color_override("font_color", SacredPalette.BONE_300)
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(label)


func _build_party_panel() -> void:
	var tm := get_node_or_null("/root/TeamManager")
	if tm == null or (tm as Object).get("heroes") == null or tm.heroes.is_empty():
		return

	var mono_font := SacredTheme.font_for_file("SpaceMono-Regular.ttf")
	var hdr := Label.new()
	hdr.text = "— PARTY —"
	if mono_font:
		hdr.add_theme_font_override("font", mono_font)
	hdr.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	hdr.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.position = Vector2(1610, 492)
	hdr.size = Vector2(260, 20)
	add_child(hdr)

	var panel_x := 1600.0
	var panel_y := 518.0
	var bar_w := 260.0

	var party_vbox := VBoxContainer.new()
	party_vbox.add_theme_constant_override("separation", 18)
	party_vbox.position = Vector2(panel_x, panel_y)
	party_vbox.size = Vector2(bar_w, 400)
	add_child(party_vbox)

	for hero in tm.heroes:
		var cur_hp: int = (
				tm.get_current_hp(hero.hero_id)
				if tm.has_method("get_current_hp")
				else hero.max_hp
		)
		var ratio: float = float(cur_hp) / float(hero.max_hp)

		var hero_col := VBoxContainer.new()
		hero_col.add_theme_constant_override("separation", 4)
		party_vbox.add_child(hero_col)

		var name_lbl := Label.new()
		name_lbl.text = tr(hero.hero_name)
		name_lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		name_lbl.add_theme_color_override("font_color", SacredPalette.BRASS_300)
		hero_col.add_child(name_lbl)

		var bar := _make_map_hp_bar(bar_w, ratio)
		hero_col.add_child(bar)

		var hp_lbl := Label.new()
		hp_lbl.text = "%d / %d" % [cur_hp, hero.max_hp]
		hp_lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
		var hp_color: Color
		if ratio <= 0.15:
			hp_color = SacredPalette.BLOOD_300
		elif ratio <= 0.5:
			hp_color = SacredPalette.BLOOD_400
		else:
			hp_color = SacredPalette.BONE_300
		hp_lbl.add_theme_color_override("font_color", hp_color)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hero_col.add_child(hp_lbl)


func _make_map_hp_bar(bar_w: float, ratio: float) -> Control:
	var height := 12.0

	var outer := Panel.new()
	outer.custom_minimum_size = Vector2(bar_w, height)
	var sb := StyleBoxFlat.new()
	sb.bg_color = SacredPalette.INK_1000
	sb.border_color = SacredPalette.BRASS_700
	sb.set_border_width_all(1)
	outer.add_theme_stylebox_override("panel", sb)

	var inset := 2.0 if IconUtils.PixelSprite.enabled else 1.0  # 도트 테두리는 2px
	var inner_w := bar_w - inset * 2.0
	var inner_h := height - inset * 2.0

	var g := Gradient.new()
	if ratio <= 0.15:
		g.set_color(0, SacredPalette.BLOOD_500)
		g.set_offset(0, 0.0)
		g.set_color(1, SacredPalette.BLOOD_300)
		g.set_offset(1, 1.0)
	elif ratio <= 0.5:
		g.set_color(0, SacredPalette.BLOOD_600)
		g.set_offset(0, 0.0)
		g.set_color(1, SacredPalette.BLOOD_400)
		g.set_offset(1, 1.0)
	else:
		g.set_color(0, SacredPalette.BLOOD_700)
		g.set_offset(0, 0.0)
		g.set_color(1, SacredPalette.BLOOD_400)
		g.set_offset(1, 1.0)
		g.add_point(0.6, SacredPalette.BLOOD_500)
	var tex := GradientTexture1D.new()
	tex.gradient = g

	var fill_w := maxf(ratio * inner_w, 1.0 if ratio > 0.0 else 0.0)
	if IconUtils.PixelSprite.enabled:
		fill_w = ceilf(fill_w / 2.0) * 2.0
	var fill := TextureRect.new()
	fill.position = Vector2(inset, inset)
	fill.texture = tex
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.size = Vector2(fill_w, inner_h)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(fill)

	var hg := Gradient.new()
	hg.set_color(0, Color(1.0, 0.92, 0.82, 0.18))
	hg.set_color(1, Color(1.0, 0.92, 0.82, 0.0))
	var hg_tex := GradientTexture2D.new()
	hg_tex.gradient = hg
	hg_tex.fill = GradientTexture2D.FILL_LINEAR
	hg_tex.fill_from = Vector2(0.5, 0.0)
	hg_tex.fill_to = Vector2(0.5, 0.5)
	hg_tex.width = 4
	hg_tex.height = 16
	var highlight := TextureRect.new()
	highlight.texture = hg_tex
	highlight.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	highlight.stretch_mode = TextureRect.STRETCH_SCALE
	highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_child(highlight)

	return outer


func _draw_connections() -> void:
	for node in GameManager.run_map:
		var from := _node_center(node)
		for conn_id in node.connections:
			var to := _node_center(GameManager.run_map[conn_id])
			if IconUtils.PixelSprite.enabled:
				_map_content.add_child(_dot_line(from, to))
				continue
			var line := Line2D.new()
			line.add_point(from)
			line.add_point(to)
			line.width = 2.0
			line.default_color = Color(
					SacredPalette.BRASS_700.r,
					SacredPalette.BRASS_700.g,
					SacredPalette.BRASS_700.b,
					0.4
			)
			_map_content.add_child(line)


# 2픽셀 점을 계단처럼 이은 선 (비스듬한 선이 매끈하지 않게)
func _dot_line(from: Vector2, to: Vector2) -> Node2D:
	var line := Node2D.new()
	var steps := int(maxf(absf(to.x - from.x), absf(to.y - from.y)) / 2.0)
	line.draw.connect(func() -> void:
		for i in steps + 1:
			line.draw_rect(
					Rect2(
							(from.lerp(to, float(i) / maxi(steps, 1)) / 2.0).round() * 2.0,
							Vector2(2, 2)
					),
					Color(SacredPalette.BRASS_700, 0.4)
			))
	return line


func _create_node_button(node: Resource) -> void:
	var btn := Button.new()
	btn.position = _node_top_left(node)
	btn.size = Vector2(NODE_SIZE, NODE_SIZE)
	var icon: Texture2D = IconUtils.get_room_icon(node.room_type)
	if icon != null:
		btn.icon = icon
		btn.texture_filter = IconUtils.icon_filter(icon)
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	else:
		btn.text = _room_type_text(node.room_type)
		btn.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		LabelUtils.fit_text(btn, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL)
	match node.room_type:
		MapNodeRes.RoomType.ELITE:
			btn.theme_type_variation = "EliteRoomButton"
		MapNodeRes.RoomType.BOSS:
			btn.theme_type_variation = "BossRoomButton"
		_:
			btn.theme_type_variation = "RoomButton"
	var captured_id: int = node.node_id
	btn.pressed.connect(func(): GameManager.enter_node(captured_id))
	_map_content.add_child(btn)
	_node_buttons[node.node_id] = btn
	SacredTheme.animate_button(btn)
	# 헤럴딕 코너 틱 — 타입별 색 (HTML --node-line 매핑)
	var bracket_color: Color
	match node.room_type:
		MapNodeRes.RoomType.ELITE:
			bracket_color = SacredPalette.BRASS_400
		MapNodeRes.RoomType.BOSS:
			bracket_color = SacredPalette.BLOOD_500
		_:
			bracket_color = SacredPalette.BONE_300
	SacredTheme.add_corner_brackets(btn, bracket_color, 8, 2, 1)
	# visited 체크마크 — 우측 하단 작은 ✓, 초기 비활성
	var check: Control
	if IconUtils.PixelSprite.enabled:
		var mark := TextureRect.new()
		mark.texture = IconUtils.get_ui_icon("check")
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		check = mark
	else:
		var mark := Label.new()
		mark.text = "✓"
		mark.add_theme_color_override("font_color", SacredPalette.BONE_100)
		mark.add_theme_font_size_override("font_size", 22)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		check = mark
	check.position = Vector2(NODE_SIZE - 22, NODE_SIZE - 24)
	check.size = Vector2(22, 18) if IconUtils.PixelSprite.enabled else Vector2(22, 22)
	check.visible = false
	check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check.set_meta("_visited_check", true)
	btn.add_child(check)
	# disabled 시 배경 stylebox alpha 0.4 → 1.0 (normal stylebox 복제로 불투명 유지)
	var disabled_sb: StyleBox = btn.get_theme_stylebox("normal").duplicate()
	btn.add_theme_stylebox_override("disabled", disabled_sb)


func _init_map_scroll() -> void:
	if _map_scroll == null:
		return
	# 현재 층 노드가 화면 중앙에 오도록 초기 스크롤 설정
	var cur_floor: int = GameManager.current_floor if GameManager.current_floor >= 0 else 0
	var node_y := MAP_PAD_TOP + (MapGenerator.FLOORS - 1 - cur_floor) * FLOOR_GAP + int(
			NODE_SIZE / 2.0
	)
	var visible_h := 1080 - MAP_SCROLL_TOP
	_map_scroll.scroll_vertical = max(0, int(node_y - visible_h * 0.5))


func _refresh_map() -> void:
	for node_id in _node_buttons:
		var btn: Button = _node_buttons[node_id]
		var node: Resource = GameManager.run_map[node_id]

		# 체크마크 (visited) 토글
		for child in btn.get_children():
			if child.has_meta("_visited_check") and child.get_meta("_visited_check"):
				child.visible = node.visited
				break

		var is_available: bool = (not node.visited) and (node_id in GameManager.available_node_ids)

		if node.visited:
			btn.disabled = true
			btn.modulate = Color(0.55, 0.55, 0.55, 1.0)  # 불투명 회색 (saturate 감소)
		elif is_available:
			btn.disabled = false
			btn.modulate = Color.WHITE  # 아이콘 본연 색 보존 (modulate 곱셈 회피)
		else:
			btn.disabled = true
			btn.modulate = Color(0.5, 0.5, 0.55, 1.0)  # locked — 불투명, 어둡고 차가운 톤

		if node_id == GameManager.current_node_id:
			# 현재 위치 — 살짝 황색 톤 정적 강조 (펄스 X, 색 너무 덮지 않게 0.7)
			btn.modulate = Color(1.0, 1.0, 0.7)


func _node_jitter(node: Resource) -> Vector2:
	var rng := RandomNumberGenerator.new()
	rng.seed = node.node_id * 7919 + 31337
	return Vector2(rng.randf_range(-35.0, 35.0), rng.randf_range(-28.0, 28.0))


func _node_center(node: Resource) -> Vector2:
	var base := Vector2(
		COL_X_BASE + node.column * COL_GAP,
		MAP_PAD_TOP + (MapGenerator.FLOORS - 1 - node.floor_num) * FLOOR_GAP + int(NODE_SIZE / 2.0)
	)
	return base + _node_jitter(node)


func _node_top_left(node: Resource) -> Vector2:
	return _node_center(node) - Vector2(NODE_SIZE / 2.0, NODE_SIZE / 2.0)


func _refresh_relics() -> void:
	for child in _relic_container.get_children():
		child.queue_free()
	# 한 줄
	var pixel_slot: float = IconUtils.hud_slot(
			BattleManager.get_active_synergies().size() + GameManager.relics.size(), 34
	)
	for s in BattleManager.get_active_synergies():
		var tip: String = "%s\n%s" % [tr(s["name_key"]), tr(s["desc_key"])]
		var tex: Texture2D = IconUtils.get_synergy_icon(s["name_key"])
		if tex != null:
			var rect := TextureRect.new()
			rect.texture = tex
			IconUtils.fit_icon(rect, 28.0, pixel_slot)
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.mouse_filter = Control.MOUSE_FILTER_STOP
			_relic_container.add_child(rect)
			SacredTheme.attach_tooltip(rect, tip)
		else:
			var lbl := Label.new()
			lbl.text = "[%s]" % tr(s["name_key"])
			lbl.mouse_filter = Control.MOUSE_FILTER_STOP
			lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
			lbl.modulate = SacredPalette.AMETHYST_300
			_relic_container.add_child(lbl)
			SacredTheme.attach_tooltip(lbl, tip)
	for relic in GameManager.relics:
		var tip: String = "%s\n%s" % [
			tr(relic.relic_name),
			relic.format_description(tr(relic.display_description_key())),
		]
		var _lk: String = relic.lore_key()
		if _lk != "":
			var _lt: String = tr(_lk)
			if _lt != "" and _lt != _lk:
				tip += "\n\n「%s」" % _lt
		var tex: Texture2D = IconUtils.get_relic_icon(relic.relic_name)
		if tex != null:
			var rect := TextureRect.new()
			rect.texture = tex
			IconUtils.fit_icon(rect, 28.0, pixel_slot)
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.mouse_filter = Control.MOUSE_FILTER_STOP
			_relic_container.add_child(rect)
			SacredTheme.attach_tooltip(rect, tip)
		else:
			var lbl := Label.new()
			lbl.text = "[%s]" % tr(relic.relic_name)
			lbl.mouse_filter = Control.MOUSE_FILTER_STOP
			lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
			lbl.modulate = SacredPalette.BRASS_300
			_relic_container.add_child(lbl)
			SacredTheme.attach_tooltip(lbl, tip)


func _room_type_text(room_type: int) -> String:
	match room_type:
		MapNodeRes.RoomType.BATTLE:
			return tr("ui.map.room_battle")
		MapNodeRes.RoomType.ELITE:
			return tr("ui.map.room_elite")
		MapNodeRes.RoomType.REST:
			return tr("ui.map.room_rest")
		MapNodeRes.RoomType.SHOP:
			return tr("ui.map.room_shop")
		MapNodeRes.RoomType.BOSS:
			return tr("ui.map.room_boss")
		MapNodeRes.RoomType.EVENT:
			return tr("ui.map.room_event")
		MapNodeRes.RoomType.SECRET:
			return tr("ui.map.room_type.secret")
		_:
			return "?"


func _attach_icon_hover_anim(btn: TextureButton) -> void:
	# 호버 시 살짝 위로 + 살짝 커짐 (배틀씬 _attach_icon_hover_anim 와 동일 패턴)
	btn.pivot_offset = btn.size * 0.5
	var base_pos: Vector2 = btn.position
	var tw_ref: Array = [null]
	btn.mouse_entered.connect(func() -> void:
		if tw_ref[0] != null:
			(tw_ref[0] as Tween).kill()
		var tw := btn.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(
				Tween.TRANS_CUBIC
		)
		tw.tween_property(btn, "position", base_pos + Vector2(0, -3), 0.12)
		tw.tween_property(btn, "scale", Vector2(1.08, 1.08), 0.12)
		tw_ref[0] = tw
	)
	btn.mouse_exited.connect(func() -> void:
		if tw_ref[0] != null:
			(tw_ref[0] as Tween).kill()
		var tw := btn.create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(
				Tween.TRANS_CUBIC
		)
		tw.tween_property(btn, "position", base_pos, 0.12)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.12)
		tw_ref[0] = tw
	)


func _show_deck_viewer() -> void:
	if _deck_viewer != null:
		return
	var cards: Array = DeckManager.draw_pile + DeckManager.discard_pile + DeckManager.hand
	_deck_viewer = MapDeckViewer.new(_trf("ui.map.deck_list_title", cards.size()), cards)
	_deck_viewer.closing.connect(_on_deck_viewer_closing)
	add_child(_deck_viewer)


func _on_deck_viewer_closing() -> void:
	_deck_viewer = null


func _on_back_pressed() -> void:
	_show_confirm_popup()


func _show_confirm_popup() -> void:
	if is_instance_valid(_confirm_popup):
		return
	_confirm_popup = ConfirmPopup.open(self, tr("ui.map.confirm_back.message"),
		[tr("ui.map.confirm_back.ok"), _on_confirm_back],
		[tr("ui.map.confirm_back.cancel"), Callable()])


func _on_confirm_back() -> void:
	GameManager.reset()
	SceneTransition.go("res://scenes/chapter_select/chapter_select_scene.tscn")
