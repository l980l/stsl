# scenes/ui/settings_overlay.gd
extends CanvasLayer

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const BoxStyle := preload("res://scenes/components/box_style.gd")
const DotGlyph := preload("res://scenes/ui/dot_glyph.gd")
const Dropdown := preload("res://scenes/ui/settings_dropdown.gd")

@onready var _lang_opt: OptionButton = $Panel/LangOpt
@onready var _title_lbl: Label = $Panel/Title
@onready var _lang_lbl: Label = $Panel/LangLbl
@onready var _btn_close: Button = $Panel/BtnClose
@onready var _btn_defaults: Button = $Panel/Footer/BtnDefaults
@onready var _btn_cancel: Button = $Panel/Footer/BtnCancel
@onready var _btn_apply: Button = $Panel/Footer/BtnApply

# 도감 등 자체 재번역 오버레이에서 연 경우 true — 언어 변경 시 씬 reload 를 건너뛴다
# (밑 씬 reload 가 오버레이를 파괴하지 않도록. 오버레이가 닫힐 때 직접 reload 처리.)
var skip_scene_reload: bool = false

const PopupFrame := preload("res://scenes/components/popup_frame.gd")

const _CURSOR_SIZES: Dictionary = {"S": 32, "M": 48, "L": 64, "XL": 96}
const _DEFAULT_KEY := "M"
const _TABS := [
	["graphics", "ui.settings.graphics"],
	["gameplay", "ui.settings.gameplay"],
	["sound", "ui.settings.sound"],
	["language", "ui.settings.language_tab"],
]

const _AUDIO_BUSES := [
	["master", "ui.settings.vol_master"],
	["music", "ui.settings.vol_music"],
	["sfx", "ui.settings.vol_sfx"],
	["ui", "ui.settings.vol_ui"],
]
const _AUDIO_DEFAULTS := {"master": 1.0, "music": 0.8, "sfx": 1.0, "ui": 1.0}
# 고르는 즉시 적용하고 취소하면 되돌리는 항목. property·setter는 GameSettings의 것이고,
# default가 참/거짓이면 켬/끔 단추가 되며, values가 있으면 배수(x0.5)로 보여 준다.
const _OPTIONS := {
	"window_size": {
		"property": "window_size_key",
		"setter": "set_window_size",
		"default": GameSettings.WINDOW_SIZE_DEFAULT,
	},
	"msaa": {
		"property": "msaa_key",
		"setter": "set_msaa",
		"default": GameSettings.MSAA_DEFAULT,
		"keys": GameSettings.MSAA_KEYS,
	},
	"particle": {
		"title": "ui.settings.particle_quality",
		"property": "particle_key",
		"setter": "set_particle_quality",
		"default": GameSettings.PARTICLE_DEFAULT,
		"keys": GameSettings.PARTICLE_KEYS,
		"values": GameSettings.PARTICLE_VALUES,
	},
	"hero_zoom": {
		"property": "hero_zoom_enabled",
		"setter": "set_hero_zoom_enabled",
		"default": GameSettings.HERO_ZOOM_DEFAULT,
	},
	"kill_cam": {
		"property": "kill_cam_enabled",
		"setter": "set_kill_cam_enabled",
		"default": GameSettings.KILL_CAM_DEFAULT,
	},
	"cam_zoom_speed": {
		"property": "cam_zoom_speed_key",
		"setter": "set_cam_zoom_speed",
		"default": GameSettings.CAM_ZOOM_SPEED_DEFAULT,
		"keys": GameSettings.CAM_ZOOM_SPEED_KEYS,
		"values": GameSettings.CAM_ZOOM_SPEED_VALUES,
	},
	"vfx_speed": {
		"property": "vfx_speed_key",
		"setter": "set_vfx_speed",
		"default": GameSettings.VFX_SPEED_DEFAULT,
		"keys": GameSettings.VFX_SPEED_KEYS,
		"values": GameSettings.VFX_SPEED_VALUES,
	},
	"anim_speed": {
		"property": "anim_speed_key",
		"setter": "set_anim_speed",
		"default": GameSettings.ANIM_SPEED_DEFAULT,
		"keys": GameSettings.ANIM_SPEED_KEYS,
		"values": GameSettings.ANIM_SPEED_VALUES,
	},
	"turn_interval": {
		"property": "turn_interval_key",
		"setter": "set_turn_interval",
		"default": GameSettings.TURN_INTERVAL_DEFAULT,
		"keys": GameSettings.TURN_INTERVAL_KEYS,
		"values": GameSettings.TURN_INTERVAL_VALUES,
	},
}
# 위에서부터 놓는 순서. 커서 크기는 따로 다룬다(픽셀 값을 바로 쓴다).
const _GRAPHICS_ROWS := ["window_size", "msaa", "particle", "cursor"]
const _GAMEPLAY_ROWS := [
	"hero_zoom", "kill_cam", "cam_zoom_speed", "vfx_speed", "anim_speed", "turn_interval"
]
const _FIRST_ROW_Y := 24.0
const _ROW_STEP := 56.0
const _PANEL_W := 600.0
const _CONTENT_Y := 112.0
const _CONTENT_H := 448.0

var _popup_tween: Tween = null
var _seg_buttons: Dictionary = {}
var _seg_base_styles: Dictionary = {}

var _initial_cursor_px: int = 32
var _initial_locale_idx: int = 0
var _pending_cursor_px: int = 32
var _pending_locale_idx: int = 0
var _applying: bool = false

var _initial_volumes: Dictionary = {}
var _volume_sliders: Dictionary = {}
var _volume_labels: Dictionary = {}

var _initial_keys: Dictionary = {}  # 항목 → 창을 열 때 값
var _pending_keys: Dictionary = {}  # 항목 → 지금 고른 값
var _marks: Dictionary = {}  # 항목 → 고른 값을 화면에 표시하는 함수

var _active_tab: String = "graphics"
var _tab_btns: Dictionary = {}
var _tab_panels: Dictionary = {}


func _ready() -> void:
	# tscn의 LangLbl/LangOpt는 언어 탭 패널로 대체
	_lang_lbl.visible = false
	_lang_opt.visible = false

	_title_lbl.text = tr("ui.settings.title")
	_title_lbl.theme_type_variation = "TitleLabel"
	LabelUtils.fit_text(_title_lbl, 28, 16, _PANEL_W)
	PopupFrame.dress_close_button(_btn_close, close)
	DotGlyph.dress(_btn_close, DotGlyph.CLOSE, "")
	_dress_footer()

	var panel := $Panel as Panel
	PopupFrame.dress(panel)
	PopupFrame.add_top_glow(panel)
	_add_h_line(panel, 67.5, 48.0, _PANEL_W - 48.0)
	_build_tab_bar(panel, _mono())
	_add_h_line(panel, _CONTENT_Y - 0.5, 0.0, _PANEL_W)
	for tab_entry in _TABS:
		var content := Control.new()
		content.offset_left = 0.0
		content.offset_top = _CONTENT_Y
		content.offset_right = _PANEL_W
		content.offset_bottom = _CONTENT_Y + _CONTENT_H
		content.mouse_filter = Control.MOUSE_FILTER_PASS
		panel.add_child(content)
		_tab_panels[tab_entry[0]] = content

	_build_sound_panel()
	_build_option_rows(_tab_panels["graphics"], _GRAPHICS_ROWS)
	_build_option_rows(_tab_panels["gameplay"], _GAMEPLAY_ROWS)
	_build_language_panel()
	_switch_tab("graphics")


func _mono() -> Font:
	return SacredTheme.font_for_file("SpaceMono-Regular.ttf")


func _dress_footer() -> void:
	_btn_defaults.theme_type_variation = "VowButton"
	_btn_cancel.theme_type_variation = "VowButton"
	var texts := {
		_btn_defaults: "ui.settings.btn_defaults",
		_btn_cancel: "ui.settings.btn_cancel",
		_btn_apply: "ui.settings.btn_apply",
	}
	for button: Button in texts:
		PopupFrame.set_footer_text(button, tr(texts[button]))
	SacredTheme.animate_button(_btn_apply)
	_btn_cancel.pressed.connect(close)
	_btn_apply.pressed.connect(_on_apply)
	_btn_defaults.pressed.connect(_on_defaults)


func _add_h_line(parent: Control, y: float, x1: float, x2: float) -> void:
	var line := TextureRect.new()
	line.texture = SacredTheme.make_center_bright_h_tex()
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.offset_left = x1
	line.offset_top = y
	line.offset_right = x2
	line.offset_bottom = y + 1.0
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _build_tab_bar(panel: Control, mono: Font) -> void:
	var box := HBoxContainer.new()
	box.offset_left = 0.0
	box.offset_top = 68.0
	box.offset_right = _PANEL_W
	box.offset_bottom = _CONTENT_Y
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)

	for tab_entry in _TABS:
		var key: String = tab_entry[0]
		var label: String = tab_entry[1]
		var btn := Button.new()
		btn.text = tr(label)
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.add_theme_font_override("font", mono)
		btn.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
		btn.pressed.connect(_switch_tab.bind(key))
		box.add_child(btn)
		_tab_btns[key] = btn


func _switch_tab(key: String) -> void:
	_active_tab = key

	for k in _tab_btns:
		var btn: Button = _tab_btns[k]
		var active: bool = k == key

		var s := StyleBoxFlat.new()
		s.bg_color = Color.TRANSPARENT
		s.border_width_top = 0
		s.border_width_left = 0
		s.border_width_right = 0
		s.border_width_bottom = 1 if active else 0
		s.border_color = SacredPalette.BRASS_400 if active else Color.TRANSPARENT
		s.set_content_margin(SIDE_TOP, 12)
		s.set_content_margin(SIDE_BOTTOM, 12)
		s.set_content_margin(SIDE_LEFT, 20)
		s.set_content_margin(SIDE_RIGHT, 20)

		btn.add_theme_stylebox_override("normal", s)
		btn.add_theme_stylebox_override("hover", s)
		btn.add_theme_stylebox_override("pressed", s)
		btn.add_theme_stylebox_override("focus", s)
		btn.add_theme_color_override(
				"font_color", SacredPalette.BRASS_300 if active else SacredPalette.BONE_400
		)
		btn.add_theme_color_override("font_hover_color", SacredPalette.BONE_100)
		btn.add_theme_color_override("font_pressed_color", SacredPalette.BRASS_300)

	for k in _tab_panels:
		(_tab_panels[k] as Control).visible = k == key


func open() -> void:
	_initial_cursor_px = SacredTheme.load_cursor_size()
	_initial_locale_idx = LocaleManager.LOCALES.find(LocaleManager.current_locale)
	_pending_cursor_px = _initial_cursor_px
	_pending_locale_idx = _initial_locale_idx
	_applying = false
	_refresh_seg()

	for bus_entry in _AUDIO_BUSES:
		var bkey: String = bus_entry[0]
		var vol := AudioManager.get_bus_volume(bkey)
		_initial_volumes[bkey] = vol
		if _volume_sliders.has(bkey):
			(_volume_sliders[bkey] as HSlider).value = vol

	for id: String in _marks:
		_initial_keys[id] = _read_option(id)
		_pick(id, _initial_keys[id])

	if _popup_tween:
		_popup_tween.kill()
	visible = true
	_popup_tween = PopupFrame.pop_in($Panel)


func close() -> void:
	if not _applying:
		_revert_pending()
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = PopupFrame.pop_out($Panel, hide)


func _on_apply() -> void:
	_applying = true
	SacredTheme.save_cursor_size(_pending_cursor_px)
	GameSettings.save_settings()  # graphics/gameplay segment 저장 (set 은 클릭 시 즉시)
	_initial_keys = _pending_keys.duplicate()  # close 시 되돌리지 않도록
	var locale_changed := _pending_locale_idx != _initial_locale_idx
	if locale_changed:
		# LocaleManager 가 locale_changed signal 발산 → 카드/적/상점 등이 자체 라벨 갱신
		LocaleManager.set_locale(LocaleManager.LOCALES[_pending_locale_idx])
	close()
	# 라이브 갱신을 처리한 씬 (BATTLE, SHOP) 은 reload 스킵 — 그 외 씬은 라벨이 tr() 결과를
	# 캐싱하고 있어 reload 없이는 새 locale 반영 안 됨. BATTLE reload 시 전투 상태 초기화 버그 회피.
	if locale_changed:
		var gm := get_node_or_null("/root/GameManager")
		var live_states := [gm.GameState.BATTLE, gm.GameState.SHOP] if gm != null else []
		# skip_scene_reload: 도감 등 자체 재번역 오버레이가 연 경우 — 씬 reload 안 함
		if not skip_scene_reload and (gm == null or not (gm.current_state in live_states)):
			get_tree().reload_current_scene.call_deferred()
		else:
			# 씬 reload 안 하는 경우 settings 인스턴스 자체 free — 다음 open 시
			# 새로 instantiate → _ready 가 새 locale 로 tr() 재호출
			call_deferred("queue_free")


func _on_defaults() -> void:
	_set_pending_cursor(_CURSOR_SIZES[_DEFAULT_KEY])
	for bkey in _AUDIO_DEFAULTS:
		var dv: float = _AUDIO_DEFAULTS[bkey]
		AudioManager.set_bus_volume(bkey, dv)
		if _volume_sliders.has(bkey):
			(_volume_sliders[bkey] as HSlider).value = dv
	for id: String in _marks:
		_choose(id, _default_key(id))


func _set_pending_cursor(px: int) -> void:
	_pending_cursor_px = px
	SacredTheme.apply_cursor_size(px)
	_refresh_seg()


func _revert_pending() -> void:
	SacredTheme.apply_cursor_size(_initial_cursor_px)
	for bkey in _initial_volumes:
		AudioManager.set_bus_volume(bkey, _initial_volumes[bkey])
	for id: String in _initial_keys:
		_pending_keys[id] = _initial_keys[id]
		_apply_option(id, _initial_keys[id])


func _read_option(id: String) -> String:
	if id == "language":
		return LocaleManager.current_locale
	return _to_key(GameSettings.get(_OPTIONS[id]["property"]))


func _default_key(id: String) -> String:
	match id:
		"language":
			return LocaleManager.LOCALES[_initial_locale_idx]
		"window_size":
			return GameSettings.fit_window_size_key(GameSettings.WINDOW_SIZE_DEFAULT)
	return _to_key(_OPTIONS[id]["default"])


func _to_key(value: Variant) -> String:
	if value is bool:
		return "on" if value else "off"
	return value


func _apply_option(id: String, key: String) -> void:
	if id == "language":
		_pending_locale_idx = LocaleManager.LOCALES.find(key)
		return
	var value: Variant = key == "on" if _OPTIONS[id]["default"] is bool else key
	GameSettings.call(_OPTIONS[id]["setter"], value)


# 고른 값을 바로 적용한다 (취소하면 되돌린다).
func _choose(id: String, key: String) -> void:
	_apply_option(id, key)
	_pick(id, key)


func _pick(id: String, key: String) -> void:
	_pending_keys[id] = key
	_marks[id].call(key)


func _refresh_seg() -> void:
	var nearest := _DEFAULT_KEY
	var best := INF
	for k in _CURSOR_SIZES:
		var d := absf(_pending_cursor_px - _CURSOR_SIZES[k])
		if d < best:
			best = d
			nearest = k
	_mark_segment(nearest, _seg_buttons)


func _mark_segment(key: String, buttons: Dictionary) -> void:
	for k: String in buttons:
		_apply_seg_style(buttons[k], k == key)


func _apply_seg_style(btn: Button, is_active: bool) -> void:
	btn.get_node("_hl").visible = is_active
	if is_active:
		var active := BoxStyle.make(Color(SacredPalette.BRASS_700, 0.35), SacredPalette.BRASS_400)
		btn.add_theme_stylebox_override("normal", active)
		btn.add_theme_stylebox_override("hover", active)
		btn.add_theme_color_override("font_color", SacredPalette.BONE_100)
	else:
		btn.add_theme_stylebox_override("normal", _seg_base_styles[btn])
		btn.remove_theme_stylebox_override("hover")
		btn.remove_theme_color_override("font_color")


# ─── 탭 패널 컨텐츠 ───

# 조절 칸이 시작하는 x. 도트 글꼴은 넓어서 독일어·포르투갈어 이름이 칸 밑으로 들어가므로 오른쪽 빈자리로 옮긴다.
func _col_x() -> float:
	return 244.0 if PixelSprite.enabled else 180.0


func _col_right() -> float:
	return 568.0 if PixelSprite.enabled else 520.0


func _build_sound_panel() -> void:
	var p := _tab_panels["sound"] as Control
	for i in _AUDIO_BUSES.size():
		var bkey: String = _AUDIO_BUSES[i][0]
		var display: String = _AUDIO_BUSES[i][1]
		var row_y := 24.0 + i * 44.0

		var lbl := _add_row_label(p, row_y, tr(display))

		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = AudioManager.get_bus_volume(bkey)
		slider.offset_left = _col_x()
		slider.offset_top = row_y + 8.0
		slider.offset_right = 520.0
		slider.offset_bottom = row_y + 36.0
		_style_slider(slider)
		slider.value_changed.connect(_on_volume_changed.bind(bkey))
		p.add_child(slider)
		_volume_sliders[bkey] = slider

		var val_lbl := Label.new()
		val_lbl.text = "%d%%" % roundi(slider.value * 100.0)
		val_lbl.theme_type_variation = "SubLabel"
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.offset_left = 528.0
		val_lbl.offset_top = row_y
		val_lbl.offset_right = 580.0
		val_lbl.offset_bottom = row_y + 36.0
		p.add_child(val_lbl)
		_volume_labels[bkey] = val_lbl
		if PixelSprite.enabled:  # 이름·막대·숫자를 한 줄에 맞춘다
			for l: Label in [lbl, val_lbl]:
				l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				l.offset_top = row_y + 4.0
				l.offset_bottom = row_y + 40.0


func _add_row_label(parent: Control, row_y: float, text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.theme_type_variation = "SubLabel"
	lbl.offset_left = 32.0
	lbl.offset_top = row_y
	lbl.offset_right = _col_x() - 10.0
	lbl.offset_bottom = row_y + 36.0
	parent.add_child(lbl)
	LabelUtils.fit_text(lbl, 16, SacredTheme.FS_SMALL)
	return lbl


func _build_option_rows(panel: Control, ids: Array) -> void:
	for i in ids.size():
		var id: String = ids[i]
		var row_y := _FIRST_ROW_Y + i * _ROW_STEP
		match id:
			"cursor":
				_add_row_label(panel, row_y, tr("ui.settings.cursor_size"))
				_seg_buttons = _build_segments(
					panel, row_y, _CURSOR_SIZES.keys(), {},
					func(key: String) -> void: _set_pending_cursor(_CURSOR_SIZES[key])
				)
				_refresh_seg()
			"window_size":
				# resizable=false 라 설정창에서만 변경.
				_add_row_label(panel, row_y, tr("ui.settings.window_size"))
				_add_dropdown(panel, row_y, id, _window_size_labels())
			_:
				_add_segment_option(panel, row_y, id)


func _add_segment_option(panel: Control, row_y: float, id: String) -> void:
	var option: Dictionary = _OPTIONS[id]
	_add_row_label(panel, row_y, tr(option.get("title", "ui.settings." + id)))
	var keys: Array = option.get("keys", ["off", "on"])
	var labels := {}
	if option.has("values"):
		for i in keys.size():
			labels[keys[i]] = "x" + str(option["values"][i])  # GDScript 는 %g 미지원 → str() 사용
	else:
		labels = {"off": tr("ui.settings.off"), "on": tr("ui.settings.on")}
	if id == "msaa":
		labels = {"off": tr("ui.settings.msaa.off")}
	_register_option(id, _mark_segment.bind(
		_build_segments(panel, row_y, keys, labels, func(key: String) -> void: _choose(id, key))
	))


func _add_dropdown(panel: Control, row_y: float, id: String, labels: Dictionary) -> void:
	var dropdown := Dropdown.new(panel, labels, _col_x(), row_y, _col_right())
	dropdown.picked.connect(func(key: String) -> void: _choose(id, key))
	_register_option(id, dropdown.show_key)


func _register_option(id: String, mark: Callable) -> void:
	_marks[id] = mark
	_initial_keys[id] = _read_option(id)
	_pick(id, _initial_keys[id])


# fullscreen/borderless 옆에 모니터 해상도 표시 (예: "전체 화면 (1920 x 1080)")
func _window_size_labels() -> Dictionary:
	var screen := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	var labels := {
		"720p": "1280 x 720",
		"1080p": "1920 x 1080",
		"1440p": "2560 x 1440",
		"2160p": "3840 x 2160",
	}
	for mode: String in ["fullscreen", "borderless"]:
		var mode_name := tr("ui.settings.window_size." + mode)
		labels[mode] = "%s (%d x %d)" % [mode_name, screen.x, screen.y]
	var available := {}
	for key: String in GameSettings.get_available_window_size_keys():
		available[key] = labels.get(key, key)
	return available


# 이어 붙인 단추 줄. 돌려주는 값은 key → 단추, 이름이 없는 key는 그대로 보여 준다.
func _build_segments(
	parent: Control, row_y: float, keys: Array, labels: Dictionary, on_press: Callable
) -> Dictionary:
	var row := HBoxContainer.new()
	row.offset_left = _col_x()
	row.offset_top = row_y
	row.offset_right = _col_right()
	row.offset_bottom = row_y + 30.0
	row.add_theme_constant_override("separation", 0)
	parent.add_child(row)

	var buttons: Dictionary = {}
	for key: String in keys:
		var btn := Button.new()
		btn.text = labels.get(key, key)
		btn.custom_minimum_size = Vector2(0, 30)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", _mono())
		btn.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
		btn.pressed.connect(on_press.bind(key))
		var base := BoxStyle.make(Color(SacredPalette.INK_900, 0.8), SacredPalette.BRASS_700)
		if not buttons.is_empty():
			base.border_width_left = 0
		btn.add_theme_stylebox_override("normal", base)
		btn.add_theme_stylebox_override("focus", base)
		_seg_base_styles[btn] = base
		row.add_child(btn)
		_add_highlight(btn)
		buttons[key] = btn
	return buttons


func _add_highlight(btn: Button) -> void:
	var hl := TextureRect.new()
	hl.name = "_hl"
	hl.texture = SacredTheme.make_top_fade_tex(SacredPalette.BRASS_300, 0.30)
	hl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hl.stretch_mode = TextureRect.STRETCH_SCALE
	hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hl.visible = false
	btn.add_child(hl)
	hl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_language_panel() -> void:
	var labels: Dictionary = {}
	for code: String in LocaleManager.LOCALES:
		labels[code] = LocaleManager.get_display_name(code)
	var panel: Control = _tab_panels["language"]
	_add_row_label(panel, _FIRST_ROW_Y, tr("ui.settings.language"))
	_add_dropdown(panel, _FIRST_ROW_Y, "language", labels)


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(
			SacredPalette.INK_900.r, SacredPalette.INK_900.g, SacredPalette.INK_900.b, 0.8
	)
	track.border_color = SacredPalette.BRASS_700
	track.set_border_width_all(1)
	track.set_corner_radius_all(2)
	slider.add_theme_stylebox_override("slider", track)

	var fill := StyleBoxFlat.new()
	fill.bg_color = SacredPalette.BRASS_600
	fill.set_corner_radius_all(2)
	slider.add_theme_stylebox_override("grabber_area", fill)

	slider.add_theme_constant_override("grabber_offset", 0)
	if PixelSprite.enabled:
		return  # 손잡이는 테마의 도트 그림(knob)
	slider.add_theme_icon_override("grabber", _make_grabber_icon())
	slider.add_theme_icon_override("grabber_highlight", _make_grabber_icon(true))


func _make_grabber_icon(highlight: bool = false) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var fill_col := SacredPalette.BRASS_300 if highlight else SacredPalette.BONE_100
	for x in 16:
		for y in 16:
			var dx := x - 7.5
			var dy := y - 7.5
			var r2 := dx * dx + dy * dy
			if r2 <= 49.0:
				img.set_pixel(x, y, SacredPalette.BRASS_500 if r2 >= 36.0 else fill_col)
	return ImageTexture.create_from_image(img)


func _on_volume_changed(value: float, bus_key: String) -> void:
	AudioManager.set_bus_volume(bus_key, value)
	if _volume_labels.has(bus_key):
		(_volume_labels[bus_key] as Label).text = "%d%%" % roundi(value * 100.0)


func _unhandled_input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
