# autoload/sacred_theme.gd
# Sacred UI Kit → Godot 전역 Theme 런타임 정의
# global_theme.tres를 로드하고 StyleBox·폰트·컬러를 프로그래밍으로 채운다.
extends Node

const _FONT_DIR := "res://assets/fonts/"
const _NOTO_PATH := "res://resources/theme/fonts/NotoSans-Regular.ttf"
const _NOTO_CJK := "res://resources/theme/fonts/NotoSansCJK-Regular.ttc"

# 글자 크기 하한 (1920×1080 설계 기준 — 1280×720 창에서는 2/3로 줄어든다).
# 장식 글리프(✦·▼)를 뜻하는 경우가 아니면 이보다 작은 숫자를 직접 쓰지 않는다.
const FS_SMALL := 14  # 모노/대문자 라벨, 아이콘 위 숫자처럼 자리가 좁은 글자
const FS_TEXT := 16  # 일반 글자·버튼·설명

const _HERO_COUNTRY := {
	"napoleon": "france",
	"joan_of_arc": "france",
	"cleopatra": "egypt",
	"genghis_khan": "mongolia",
	"musashi": "japan",
	"yi_sun_sin": "korea",
}
const _COUNTRY_FONTS := {
	"france": "CinzelDecorative-Regular.ttf",
	"egypt": "CinzelDecorative-Regular.ttf",
	"mongolia": "Cinzel-Bold.ttf",
}

# 역할별 라틴 폰트 기본값 (en/fr/it/es/de 등 라틴 계열 공통)
const _LATIN_FONTS := {
	"display": "Cinzel-Regular.ttf",
	"ui": "Inter-Regular.ttf",
	"mono": "SpaceMono-Regular.ttf",
	"italic": "IMFellEnglish-Italic.ttf",
	# serif: 테마에는 안 쓴다. 코드가 직접 고르는 바로 선 세리프(휴식처·이벤트 선택지 글자) — font_for_file()
	"serif": "IMFellEnglish-Regular.ttf",
}

# 로케일별 역할 폰트 — 파일이 없으면 _LATIN_FONTS로 자동 fallback
const _LOCALE_FONTS := {
	"ko": {
		"display": "ko/GowunBatang-Bold.ttf",
		"ui": "ko/Pretendard-Regular.otf",
		"mono": "ko/D2Coding.ttf",
		"italic": "ko/Hahmlet-Medium.ttf",
	},
	"ja": {
		"display": "ja/ZenOldMincho-Bold.ttf",
		"ui": "ja/NotoSansJP-Regular.ttf",
		"mono": "ja/HackGen-Regular.ttf",
		"italic": "ja/HinaMincho-Regular.ttf",
	},
	"zh": {
		"display": "zh_SC/SourceHanSerifSC-Bold.otf",
		"ui": "zh_SC/NotoSansSC-Regular.ttf",
		"mono": "zh_SC/SarasaMonoSC-Regular.ttf",
		"italic": "zh_SC/LXGWWenKai-Regular.ttf",
	},
	"zh_TW": {
		"display": "zh_TC/SourceHanSerifTC-Bold.otf",
		"ui": "zh_TC/NotoSansTC-Regular.ttf",
		"mono": "zh_TC/SarasaMonoTC-Regular.ttf",
		"italic": "zh_TC/LXGWWenKaiTC-Regular.ttf",
	},
	"el": {
		# display·serif: GFS Didot — 그리스 글자 69자를 모두 가진 세리프(docs/fonts_multilang.md 계획대로).
		# 전에 쓰던 Cormorant Garamond는 그리스 글자가 Δ·Ω·μ·π뿐이라 제목에서 이 글자만 섞였다(2026-12-21).
		"display": "el/GFSDidot-Regular.ttf",
		"serif": "el/GFSDidot-Regular.ttf",
		# ui: Inter 재사용 (이미 Greek 글리프 포함)
		"mono": "el/JetBrainsMono-Regular.ttf",
		"italic": "el/EBGaramond-Italic.ttf",
	},
	# ru: 키릴 — el/ 폰트들이 키릴도 포함하므로 path 재사용 (디스크 중복 회피)
	# pt/pl/de: 라틴 Ext — _LATIN_FONTS 가 모두 지원하므로 별도 매핑 불필요 (자동 fallback)
	"ru": {
		"display": "el/CormorantGaramond-Bold.ttf",
		# ui: Inter 재사용 (이미 Cyrillic 글리프 포함)
		"mono": "el/JetBrainsMono-Regular.ttf",
		"italic": "el/EBGaramond-Italic.ttf",
	},
}

# 코드가 직접 고르는 라틴 글꼴 파일과 그 역할 — font_for_file()이 언어에 맞는 글꼴로 바꿀 때 쓴다.
const _LATIN_FILE_ROLES := {
	"Cinzel-Regular.ttf": "display",
	"IMFellEnglish-Regular.ttf": "serif",
	"IMFellEnglish-Italic.ttf": "italic",
	"SpaceMono-Regular.ttf": "mono",
}
# 라틴 글꼴(Cinzel·IM Fell·Space Mono)이 그 언어 글자를 몇 개만 가진 언어. 그리스어는 Δ·Ω·μ·π만
# 들어 있어(수학 기호용) 라틴 글꼴을 그대로 쓰면 이 글자만 다른 글꼴로 그려진다. 다른 언어는 라틴
# 글꼴에 그 문자가 하나도 없어 단어 전체가 대체 글꼴로 넘어가므로 섞이지 않는다(2026-12-21 확인).
const _LOCALES_AVOIDING_LATIN_FILES: Array[String] = ["el"]

# 픽셀 모양 (tools/pixel/UI_KIT.md) — PixelSprite.enabled 가 false 면 전부 옛 모양 그대로다.
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const PixelBox := preload("res://assets/pixel/ui/pixel_box.gd")
const PixelUi := preload("res://assets/pixel/ui/pixel_ui.gd")
const DOT := 2  # 도트 하나 = 화면 2px
const _PIXEL_UI_DIR := "res://assets/pixel/ui/"

var theme: Theme
var _pixel_look := false  # 지금 화면에 적용된 모양
var _ui_shaders: Dictionary = {}  # 이름 → {shader, old: 옛 코드}
var _country_font_cache: Dictionary = {}
var _file_font_cache: Dictionary = {}  # 역할 → Font (지금 언어 기준, 언어가 바뀌면 비운다)
var _cursor_base_images: Dictionary = {}  # name → Image (32×32 베이스)
var _cursor_textures_cache: Dictionary = {}  # name → ImageTexture (현재 px 기준 리사이즈된 텍스처)
var _cursor_hotspots_cache: Dictionary = {}  # name → Vector2 (현재 px 기준 스케일된 핫스팟)

const _CURSOR_DEFAULT := 48  # 기본값 = settings_overlay 의 M 키 (px)
const _CURSOR_BASE_PX := 32  # 샘플 SVG viewBox 크기 (핫스팟 비례 기준)
const _CURSORS_DIR := "res://assets/art/ui/cursors/"
const _SETTINGS_PATH := "user://settings.cfg"

# 이름 → {shape: Input.CursorShape, hotspot: Vector2 (32px 기준), scale: float (시각 배율)}
# shape = -1 은 Godot 슬롯 매핑 없음 (수동 set_named_cursor 전용, 예: ally)
# scale 1.0 = 표준. SVG 내부 그래픽이 작게 그려진 커서(grabbing 등)는 1.0 이상으로 보정.
const _CURSOR_MAP := {
	"default": {"shape": Input.CURSOR_ARROW, "hotspot": Vector2(3, 3), "scale": 1.0},
	"pointer": {"shape": Input.CURSOR_POINTING_HAND, "hotspot": Vector2(16, 16), "scale": 1.0},
	"grab": {"shape": Input.CURSOR_CAN_DROP, "hotspot": Vector2(16, 16), "scale": 1.0},
	"grabbing": {"shape": Input.CURSOR_DRAG, "hotspot": Vector2(16, 16), "scale": 1.5},
	"attack": {"shape": Input.CURSOR_CROSS, "hotspot": Vector2(16, 16), "scale": 1.0},
	"inspect": {"shape": Input.CURSOR_HELP, "hotspot": Vector2(12, 12), "scale": 1.0},
	"denied": {"shape": Input.CURSOR_FORBIDDEN, "hotspot": Vector2(16, 16), "scale": 1.0},
	"wait": {"shape": Input.CURSOR_BUSY, "hotspot": Vector2(16, 16), "scale": 1.0},
	"ally": {"shape": -1, "hotspot": Vector2(16, 16), "scale": 1.0},
}

# ── 글로벌 툴팁 시스템 ───────────────────────────────────────────────
# Godot 기본 PopupPanel 툴팁의 시각적 반투명(viewport 알파 합성/페이드) 회피.
# 모든 툴팁이 동일한 짙은 불투명 패널 + BONE 라벨로 통일.
var _gt_layer: CanvasLayer = null
var _gt_panel: Panel = null
var _gt_label: Label = null


func _ready() -> void:
	RenderingServer.set_default_clear_color(SacredPalette.INK_1000)
	# 항목을 하나 바꿀 때마다 화면 전체에 "테마가 바뀌었다"고 알리므로, 사본에 다 적은 뒤 한 번에 옮긴다.
	var shared: Theme = load("res://resources/theme/global_theme.tres")
	theme = shared.duplicate()
	_setup_fonts()
	_setup_buttons()
	_setup_panels()
	_setup_labels()
	_pixel_look = PixelSprite.enabled
	_setup_widgets(_pixel_look)
	shared.merge_with(theme)
	shared.default_font = theme.default_font
	shared.default_font_size = theme.default_font_size
	theme = shared
	_setup_cursor()
	LocaleManager.locale_changed.connect(_on_locale_changed)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)


func _on_locale_changed(_locale: String) -> void:
	_file_font_cache.clear()
	_setup_fonts()
	theme.changed.emit()
	_dress_all()


# ── 픽셀 모양 ─────────────────────────────────────────────────────────

func _on_node_added(node: Node) -> void:
	if PixelSprite.enabled:
		PixelUi.dress(node, LocaleManager.current_locale)


# Shift+J 로 PixelSprite.enabled 가 바뀌면 화면 전체를 그 자리에서 갈아입힌다.
func _process(_delta: float) -> void:
	if _pixel_look != PixelSprite.enabled:
		_pixel_look = PixelSprite.enabled
		for id in _ui_shaders:
			_ui_shaders[id].shader.code = _shader_code(id)
		_setup_widgets(_pixel_look)
		_cursor_base_images.clear()
		_setup_cursor()
		_dress_all()


func _dress_all() -> void:
	var todo: Array[Node] = [get_tree().root]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		PixelUi.dress(node, LocaleManager.current_locale)
		if node.has_meta("_px_redo"):  # 브라켓처럼 다시 놓아야 하는 장식
			(node.get_meta("_px_redo") as Callable).call()
		if node is CanvasItem:
			node.queue_redraw()
		todo.append_array(node.get_children())


## 화면 코드가 글자를 직접 그릴 때(draw_string·Label3D 등) 쓰는 도트 글꼴. 픽셀 모양이 꺼져 있으면 테마 글꼴.
## 크기도 pixel_size(px) 로 같이 바꿔야 또렷하다.
func pixel_size(px: int) -> int:
	return PixelUi.snap_size(px, LocaleManager.current_locale) if PixelSprite.enabled else px


func pixel_font(px: int) -> Font:
	return (
			PixelUi.font(px, LocaleManager.current_locale)
			if PixelSprite.enabled
			else theme.default_font
	)


## StyleBox 를 직접 그리거나(draw_style_box) 테마 밖에 둘 때 쓴다. 노드에 덧씌운 StyleBoxFlat 은 저절로 바뀐다.
func pixel_box(sb: StyleBox) -> StyleBox:
	return PixelBox.wrap(sb)


## assets/shaders/pixel_ui_<id>.gdshader 와 옛 셰이더 코드 중 지금 모양에 맞는 것. 켜고 끄면 같이 바뀐다.
func _ui_shader(id: String, old_code: String) -> Shader:
	if not _ui_shaders.has(id):
		_ui_shaders[id] = {"shader": Shader.new(), "old": old_code}
		_ui_shaders[id].shader.code = _shader_code(id)
	return _ui_shaders[id].shader


func _shader_code(id: String) -> String:
	if PixelSprite.enabled:
		return (load("res://assets/shaders/pixel_ui_%s.gdshader" % id) as Shader).code
	return _ui_shaders[id].old


# 엔진 기본(회색) 모양 그대로이던 부품들. 끄면 지워서 엔진 기본으로 되돌린다.
func _setup_widgets(on: bool) -> void:
	var field := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 10, 6)
	var field_on := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_400, 1, 10, 6)
	var track := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 0, 4)
	var fill := _make_box(SacredPalette.BRASS_600, SacredPalette.BRASS_400, 1, 0, 4)
	var bar := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 0, 4, 4)
	var grab := _make_box(SacredPalette.BRASS_600, SacredPalette.BRASS_400, 0, 4, 4)
	var grab_on := _make_box(SacredPalette.BRASS_400, SacredPalette.BRASS_200, 0, 4, 4)
	var popup := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_500, 1, 8, 8)
	var pick := _make_box(SacredPalette.INK_700, SacredPalette.BRASS_700, 1, 8, 4)
	var tab_off := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 16, 6)
	var tab_on := _make_box(SacredPalette.INK_700, SacredPalette.BRASS_400, 1, 16, 6)
	var none := StyleBoxEmpty.new()
	var boxes := {
		"LineEdit": {"normal": field, "focus": field_on, "read_only": field},
		"TextEdit": {"normal": field, "focus": field_on, "read_only": field},
		"HSlider": {"slider": track, "grabber_area": fill, "grabber_area_highlight": fill},
		"VSlider": {"slider": track, "grabber_area": fill, "grabber_area_highlight": fill},
		"HScrollBar": {
			"scroll": bar,
			"scroll_focus": bar,
			"grabber": grab,
			"grabber_highlight": grab_on,
			"grabber_pressed": grab_on,
		},
		"VScrollBar": {
			"scroll": bar,
			"scroll_focus": bar,
			"grabber": grab,
			"grabber_highlight": grab_on,
			"grabber_pressed": grab_on,
		},
		"ProgressBar": {"background": track, "fill": fill},
		"PopupMenu": {"panel": popup, "hover": pick},
		"PopupPanel": {"panel": popup},
		"AcceptDialog": {"panel": popup},
		"ItemList": {
			"panel": field,
			"focus": none,
			"selected": pick,
			"selected_focus": pick,
			"hovered": pick,
		},
		"TabContainer": {
			"panel": popup,
			"tab_selected": tab_on,
			"tab_hovered": tab_on,
			"tab_unselected": tab_off,
			"tab_disabled": tab_off,
			"tab_focus": none,
		},
		"CheckBox": {
			"normal": none,
			"hover": none,
			"pressed": none,
			"hover_pressed": none,
			"disabled": none,
			"focus": none,
		},
		"CheckButton": {
			"normal": none,
			"hover": none,
			"pressed": none,
			"hover_pressed": none,
			"disabled": none,
			"focus": none,
		},
	}
	var icons := {
		"CheckBox": {
			"checked": "check_on",
			"unchecked": "check_off",
			"checked_disabled": "check_on",
			"unchecked_disabled": "check_off",
			"radio_checked": "radio_on",
			"radio_unchecked": "radio_off",
		},
		"CheckButton": {
			"checked": "switch_on",
			"unchecked": "switch_off",
			"checked_disabled": "switch_on",
			"unchecked_disabled": "switch_off",
		},
		"PopupMenu": {
			"checked": "check_on",
			"unchecked": "check_off",
			"radio_checked": "radio_on",
			"radio_unchecked": "radio_off",
		},
		"HSlider": {"grabber": "knob", "grabber_highlight": "knob_on", "grabber_disabled": "knob"},
		"VSlider": {"grabber": "knob", "grabber_highlight": "knob_on", "grabber_disabled": "knob"},
		"OptionButton": {"arrow": "arrow_down"},
		"SpinBox": {"updown": "updown"},
		"Window": {"close": "close", "close_pressed": "close_on"},
	}
	for type in boxes:
		for slot in boxes[type]:
			if on:
				theme.set_stylebox(slot, type, PixelBox.wrap(boxes[type][slot]))
			elif theme.has_stylebox(slot, type):
				theme.clear_stylebox(slot, type)
	# 창(확인·고르기) 제목 줄. 상자는 제목 높이만큼 위로 넓힌다
	if on:
		var frame := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 0, 0)
		frame.set_expand_margin_all(6)
		frame.expand_margin_top = 36
		theme.set_stylebox("embedded_border", "Window", PixelBox.wrap(frame))
		theme.set_stylebox("embedded_unfocused_border", "Window", PixelBox.wrap(frame))
		theme.set_color("title_color", "Window", SacredPalette.BRASS_300)
		theme.set_constant("close_h_offset", "Window", 22)
		theme.set_constant("close_v_offset", "Window", 24)
	elif theme.has_stylebox("embedded_border", "Window"):
		theme.clear_stylebox("embedded_border", "Window")
		theme.clear_stylebox("embedded_unfocused_border", "Window")
		theme.clear_color("title_color", "Window")
		theme.clear_constant("close_h_offset", "Window")
		theme.clear_constant("close_v_offset", "Window")
	# 꺼진 버튼의 글자는 어두운 바탕에서 읽히게 덜 어둡게 한다
	for type in _button_text:
		theme.set_color(
				"font_disabled_color",
				type,
				(_button_text[type] as Color).darkened(0.3 if on else 0.5)
		)
	for type in icons:
		for slot in icons[type]:
			if on:
				theme.set_icon(slot, type, load(_PIXEL_UI_DIR + icons[type][slot] + ".png"))
			elif theme.has_icon(slot, type):
				theme.clear_icon(slot, type)
	# 툴팁은 global_theme.tres 의 상자를 감싼다 (끄면 스스로 원래대로 그린다)
	theme.set_stylebox(
			"panel", "TooltipPanel", PixelBox.wrap(theme.get_stylebox("panel", "TooltipPanel"))
	)


@warning_ignore("shadowed_variable_base_class")
func _setup_cursor() -> void:
	if _cursor_base_images.is_empty() and not PixelSprite.enabled:
		for name in _CURSOR_MAP.keys():
			var tex: Texture2D = load(_CURSORS_DIR + name + ".svg") as Texture2D
			if tex != null:
				_cursor_base_images[name] = tex.get_image()
	apply_cursor_size(load_cursor_size())


@warning_ignore("shadowed_variable_base_class")
func apply_cursor_size(px: int) -> void:
	var pixel: bool = PixelSprite.enabled
	if _cursor_base_images.is_empty() and not pixel:
		_setup_cursor()
		return
	for name in _CURSOR_MAP.keys():
		if not pixel and not _cursor_base_images.has(name):
			continue
		var info: Dictionary = _CURSOR_MAP[name]
		var visual_scale: float = float(info.get("scale", 1.0))
		var actual_px: int = int(round(float(px) * visual_scale))
		var img: Image
		if pixel:
			img = _pixel_cursor(name, px, actual_px)
		else:
			img = (_cursor_base_images[name] as Image).duplicate() as Image
			img.resize(actual_px, actual_px, Image.INTERPOLATE_LANCZOS)
		var tex := ImageTexture.create_from_image(img)
		var hotspot: Vector2 = (info["hotspot"] as Vector2) * (float(actual_px) / float(
				_CURSOR_BASE_PX
		))
		_cursor_textures_cache[name] = tex
		_cursor_hotspots_cache[name] = hotspot
		var shape: int = int(info["shape"])
		if shape >= 0:
			Input.set_custom_mouse_cursor(tex, shape, hotspot)


# 커서 도트는 설정의 크기(32·48·64·96)마다 따로 있다 — 어느 크기에서도 점 하나가 2px.
func _pixel_cursor(cursor: String, px: int, actual_px: int) -> Image:
	var best := 32
	for size in [32, 48, 64, 96]:
		if absi(size - px) < absi(best - px):
			best = size
	var img := (load(_PIXEL_UI_DIR + "cursors/%s_%d.png" % [cursor, best]) as Texture2D).get_image()
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.resize(actual_px, actual_px, Image.INTERPOLATE_NEAREST)
	return img


# 임시 커서 오버라이드 — 카드 드래그 → 아군 타겟팅 등 컨텍스트별 수동 적용.
# CURSOR_ARROW 슬롯에 일시 덮어쓰기 후 clear_named_cursor 로 기본 매핑 복원.
@warning_ignore("shadowed_variable_base_class")
func set_named_cursor(name: String) -> void:
	if not _cursor_textures_cache.has(name):
		return
	Input.set_custom_mouse_cursor(_cursor_textures_cache[name], Input.CURSOR_ARROW,
		_cursor_hotspots_cache[name])


func clear_named_cursor() -> void:
	# default 의 텍스처·핫스팟을 ARROW 슬롯에 다시 등록 (전체 재리사이즈 불필요)
	if _cursor_textures_cache.has("default"):
		Input.set_custom_mouse_cursor(_cursor_textures_cache["default"], Input.CURSOR_ARROW,
			_cursor_hotspots_cache["default"])


func load_cursor_size() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(_SETTINGS_PATH) == OK:
		return int(cfg.get_value("cursor", "size", _CURSOR_DEFAULT))
	return _CURSOR_DEFAULT


func save_cursor_size(px: int) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_SETTINGS_PATH)
	cfg.set_value("cursor", "size", px)
	cfg.save(_SETTINGS_PATH)


# ── 폰트 ──────────────────────────────────────────────────────────────

func _load_font(filename: String) -> FontFile:
	var path := _FONT_DIR + filename
	if ResourceLoader.exists(path):
		return load(path) as FontFile
	return null


func make_font(primary_file: String) -> Font:
	var primary := _load_font(primary_file)
	if primary == null:
		return load(_NOTO_PATH) as Font

	var v := FontVariation.new()
	v.base_font = primary
	var fallbacks: Array[Font] = []
	if ResourceLoader.exists(_NOTO_PATH):
		fallbacks.append(load(_NOTO_PATH) as Font)
	if ResourceLoader.exists(_NOTO_CJK):
		fallbacks.append(load(_NOTO_CJK) as Font)
	v.fallbacks = fallbacks
	return v


func _make_font_for_role(role: String) -> Font:
	var locale := LocaleManager.current_locale
	var locale_map: Dictionary = _LOCALE_FONTS.get(locale, {})
	var locale_file: String = locale_map.get(role, "")
	var latin_file: String = _LATIN_FONTS.get(role, "")

	var primary: FontFile = null
	var using_locale_font := false
	if locale_file != "":
		primary = _load_font(locale_file)
		if primary != null:
			using_locale_font = true
	if primary == null and latin_file != "":
		primary = _load_font(latin_file)
	if primary == null:
		return load(_NOTO_PATH) as Font

	var v := FontVariation.new()
	v.base_font = primary
	var fallbacks: Array[Font] = []
	if using_locale_font and latin_file != "":
		var latin := _load_font(latin_file)
		if latin:
			fallbacks.append(latin)
	if ResourceLoader.exists(_NOTO_PATH):
		fallbacks.append(load(_NOTO_PATH) as Font)
	if ResourceLoader.exists(_NOTO_CJK):
		fallbacks.append(load(_NOTO_CJK) as Font)
	v.fallbacks = fallbacks
	return v


func _setup_fonts() -> void:
	var font_display := _make_font_for_role("display")
	var font_ui := _make_font_for_role("ui")
	var font_mono := _make_font_for_role("mono")
	var font_italic := _make_font_for_role("italic")

	# 전역 기본폰트
	theme.default_font = font_ui
	theme.default_font_size = 16

	# Label 폰트 변형 등록 — theme_type_variation 으로 사용
	for variant in ["TitleLabel", "EyebrowLabel", "SubLabel", "AccentLabel"]:
		theme.set_type_variation(variant, "Label")

	theme.set_font("font", "TitleLabel", font_display)
	theme.set_font_size("font_size", "TitleLabel", 28)
	theme.set_color("font_color", "TitleLabel", SacredPalette.BONE_100)

	theme.set_font("font", "EyebrowLabel", font_mono)
	theme.set_font_size("font_size", "EyebrowLabel", FS_SMALL)
	theme.set_color("font_color", "EyebrowLabel", SacredPalette.BRASS_400)

	theme.set_font("font", "SubLabel", font_italic)
	theme.set_font_size("font_size", "SubLabel", FS_TEXT)
	theme.set_color("font_color", "SubLabel", SacredPalette.FG_3)

	theme.set_font("font", "AccentLabel", font_display)
	theme.set_font_size("font_size", "AccentLabel", 16)
	theme.set_color("font_color", "AccentLabel", SacredPalette.BRASS_400)

	theme.set_type_variation("ToastLabel", "Label")
	theme.set_font("font", "ToastLabel", font_mono)
	theme.set_font_size("font_size", "ToastLabel", FS_SMALL)
	theme.set_color("font_color", "ToastLabel", SacredPalette.BRASS_300)


# ── 영웅별 장식체 폰트 ────────────────────────────────────────────────

## 코드가 라틴 글꼴 파일을 직접 고를 때 쓴다(assets/fonts 안의 파일 이름, 예: "SpaceMono-Regular.ttf").
## 보통은 그 파일을 그대로 돌려주고, 그리스어에서는 같은 역할의 그리스어 글꼴을 돌려준다.
func font_for_file(filename: String) -> Font:
	var role: String = _LATIN_FILE_ROLES.get(filename, "")
	if role == "" or not (LocaleManager.current_locale in _LOCALES_AVOIDING_LATIN_FILES):
		return _load_font(filename)
	if not _file_font_cache.has(role):
		_file_font_cache[role] = _make_font_for_role(role)
	return _file_font_cache[role]


func get_hero_font(hero_id: String) -> Font:
	# 그리스어: 영웅별 Cinzel 장식체도 Δ·Ω·μ·π만 가져 이름 안에서 섞인다 → 그리스어 제목 글꼴
	if LocaleManager.current_locale in _LOCALES_AVOIDING_LATIN_FILES:
		return font_for_file("Cinzel-Regular.ttf")
	if _country_font_cache.has(hero_id):
		return _country_font_cache[hero_id]
	var country: String = _HERO_COUNTRY.get(hero_id, "")
	var filename: String = _COUNTRY_FONTS.get(country, "Cinzel-Regular.ttf")
	var font := make_font(filename)
	_country_font_cache[hero_id] = font
	return font


# ── StyleBoxFlat 헬퍼 ─────────────────────────────────────────────────

func _make_box(bg: Color, border: Color, bw: int = 1,
		pad_h: int = 28, pad_v: int = 13,
		shadow_c: Color = Color.TRANSPARENT, shadow_sz: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(bw)
	s.border_color = border
	s.set_content_margin(SIDE_LEFT, pad_h)
	s.set_content_margin(SIDE_RIGHT, pad_h)
	s.set_content_margin(SIDE_TOP, pad_v)
	s.set_content_margin(SIDE_BOTTOM, pad_v)
	s.shadow_color = shadow_c
	s.shadow_size = shadow_sz
	return s

# ── 버튼 ──────────────────────────────────────────────────────────────

var _button_text := {}  # 버튼 종류 → 글자색


func _apply_button_styles(type: String, normal: StyleBoxFlat, hover: StyleBoxFlat,
		pressed: StyleBoxFlat, font_col: Color, font_sz: int = FS_TEXT) -> void:
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = SacredPalette.BRASS_500
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color.a = 0.4
	if normal.bg_color.a > 0.5:
		disabled.set_meta("_px_bg", SacredPalette.INK_1000.lerp(Color(normal.bg_color, 1.0), 0.4))
	_button_text[type] = font_col

	theme.set_stylebox("normal", type, PixelBox.wrap(normal))
	theme.set_stylebox("hover", type, PixelBox.wrap(hover))
	theme.set_stylebox("pressed", type, PixelBox.wrap(pressed))
	theme.set_stylebox("focus", type, PixelBox.wrap(focus))
	theme.set_stylebox("disabled", type, PixelBox.wrap(disabled))
	theme.set_color("font_color", type, font_col)
	theme.set_color("font_hover_color", type, font_col.lightened(0.25))
	theme.set_color("font_pressed_color", type, font_col)
	theme.set_color("font_disabled_color", type, font_col.darkened(0.5))
	theme.set_font_size("font_size", type, font_sz)


func _setup_buttons() -> void:
	# ── 기본 Button (.sbtn) ──
	var btn_normal := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 16, 8)
	var btn_hover := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_500, 1, 16, 8)
	var btn_pressed := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_600, 1, 16, 9)
	_apply_button_styles("Button", btn_normal, btn_hover, btn_pressed, SacredPalette.BONE_100)
	# CSS: .sbtn:hover { color: var(--brass-300) }
	theme.set_color("font_hover_color", "Button", SacredPalette.BRASS_300)

	# ── PrimaryButton (.sbtn--primary) ──
	theme.set_type_variation("PrimaryButton", "Button")
	var pri_bg := Color(
			SacredPalette.INK_900.r + 0.04,
			SacredPalette.INK_900.g + 0.02,
			SacredPalette.INK_900.b + 0.06
	)
	var pri_normal := _make_box(pri_bg, SacredPalette.BRASS_500, 1, 28, 13)
	var pri_hover := _make_box(pri_bg, SacredPalette.BRASS_400, 1, 28, 13)
	var pri_pressed := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_500, 1, 28, 14)
	_apply_button_styles(
			"PrimaryButton", pri_normal, pri_hover, pri_pressed, SacredPalette.BRASS_300
	)
	# CSS: .sbtn--primary:hover { color: var(--bone-100) } — 호버 시 텍스트 흰색
	theme.set_color("font_hover_color", "PrimaryButton", SacredPalette.BONE_100)

	# ── SacramentButton (.sbtn--sacrament) ──
	theme.set_type_variation("SacramentButton", "Button")
	var sac_normal := _make_box(SacredPalette.BLOOD_700, SacredPalette.BLOOD_500)
	var sac_hover := _make_box(SacredPalette.BLOOD_600, SacredPalette.BLOOD_400, 1, 28, 13,
			Color(
					SacredPalette.BLOOD_500.r,
					SacredPalette.BLOOD_500.g,
					SacredPalette.BLOOD_500.b,
					0.4
			), 6)
	var sac_pressed := _make_box(SacredPalette.BLOOD_700, SacredPalette.BLOOD_500, 1, 28, 14)
	_apply_button_styles(
			"SacramentButton", sac_normal, sac_hover, sac_pressed, SacredPalette.BONE_100
	)

	# ── VowButton (.sbtn--vow, ghost/cancel) ──
	theme.set_type_variation("VowButton", "Button")
	var vow_normal := _make_box(Color(0, 0, 0, 0), SacredPalette.LINE_2, 1, 16, 8)
	var vow_hover := _make_box(Color(0, 0, 0, 0), SacredPalette.BONE_400, 1, 16, 8)
	var vow_pressed := _make_box(Color(0, 0, 0, 0.08), SacredPalette.BONE_400, 1, 16, 9)
	_apply_button_styles("VowButton", vow_normal, vow_hover, vow_pressed, SacredPalette.FG_2)

	# ── IconButton (.sbtn--icon, 정사각) ──
	theme.set_type_variation("IconButton", "Button")
	var ico_normal := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 0, 0)
	var ico_hover := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_500, 1, 0, 0,
			Color(
					SacredPalette.BRASS_400.r,
					SacredPalette.BRASS_400.g,
					SacredPalette.BRASS_400.b,
					0.18
			), 4)
	var ico_pressed := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_600, 1, 0, 1)
	_apply_button_styles("IconButton", ico_normal, ico_hover, ico_pressed, SacredPalette.BRASS_400)
	theme.set_constant("icon_max_width", "IconButton", 18)

	# ── ChapterButton (챕터 선택 카드 전체가 버튼) ──
	theme.set_type_variation("ChapterButton", "Button")
	var ch_normal := _make_box(SacredPalette.INK_800, SacredPalette.BRASS_700, 1, 0, 0)
	var ch_hover := _make_box(SacredPalette.INK_700, SacredPalette.BRASS_400, 1, 0, 0)
	var ch_pressed := _make_box(SacredPalette.INK_800, SacredPalette.BRASS_500, 1, 0, 0)
	_apply_button_styles(
			"ChapterButton", ch_normal, ch_hover, ch_pressed, SacredPalette.BONE_100, 16
	)

	var ch_locked_normal := _make_box(SacredPalette.INK_1000, SacredPalette.LINE_1, 1, 0, 0)
	var ch_locked_hover := _make_box(SacredPalette.INK_1000, SacredPalette.LINE_2, 1, 0, 0)
	theme.set_type_variation("ChapterButtonLocked", "Button")
	_apply_button_styles("ChapterButtonLocked",
			ch_locked_normal, ch_locked_hover, ch_locked_normal, SacredPalette.FG_4, 16)

	# ── RoomButton (맵 노드 기본) ──
	theme.set_type_variation("RoomButton", "Button")
	var room_normal := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_700, 1, 10, 6)
	var room_hover := _make_box(SacredPalette.INK_1000, SacredPalette.BRASS_500, 1, 10, 6)
	var room_pressed := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_600, 1, 10, 7)
	_apply_button_styles(
			"RoomButton", room_normal, room_hover, room_pressed, SacredPalette.BONE_100, FS_TEXT
	)
	theme.set_color("font_hover_color", "RoomButton", SacredPalette.BRASS_300)

	# ── EliteRoomButton (엘리트 방 — AMETHYST 톤) ──
	theme.set_type_variation("EliteRoomButton", "Button")
	var elite_bg := Color(
			SacredPalette.INK_1000.r + 0.03,
			SacredPalette.INK_1000.g,
			SacredPalette.INK_1000.b + 0.06
	)
	var elite_normal := _make_box(elite_bg, SacredPalette.AMETHYST_500, 1, 10, 6)
	var elite_hover := _make_box(elite_bg, SacredPalette.AMETHYST_400, 1, 10, 6)
	var elite_pressed := _make_box(SacredPalette.INK_1000, SacredPalette.AMETHYST_500, 1, 10, 7)
	_apply_button_styles(
			"EliteRoomButton", elite_normal, elite_hover, elite_pressed, SacredPalette.AMETHYST_300,
			FS_TEXT
	)

	# ── BossRoomButton (보스 방 — BLOOD 톤) ──
	theme.set_type_variation("BossRoomButton", "Button")
	var boss_bg := Color(
			SacredPalette.INK_1000.r + 0.06, SacredPalette.INK_1000.g, SacredPalette.INK_1000.b
	)
	var boss_normal := _make_box(boss_bg, SacredPalette.BLOOD_500, 1, 10, 6)
	var boss_hover := _make_box(boss_bg, SacredPalette.BLOOD_400, 1, 10, 6)
	var boss_pressed := _make_box(SacredPalette.INK_1000, SacredPalette.BLOOD_500, 1, 10, 7)
	_apply_button_styles(
			"BossRoomButton", boss_normal, boss_hover, boss_pressed, SacredPalette.BLOOD_300,
			FS_TEXT
	)

	# ── DangerButton (이벤트 도박/저주 — 투명 배경 + BLOOD 테두리) ──
	theme.set_type_variation("DangerButton", "Button")
	var danger_normal := _make_box(Color(0, 0, 0, 0), SacredPalette.BLOOD_500)
	var danger_hover := _make_box(Color(0, 0, 0, 0), SacredPalette.BLOOD_400)
	var danger_pressed := _make_box(Color(0, 0, 0, 0.08), SacredPalette.BLOOD_400)
	_apply_button_styles(
			"DangerButton", danger_normal, danger_hover, danger_pressed, SacredPalette.BLOOD_300
	)


# ── 패널 ──────────────────────────────────────────────────────────────

func _setup_panels() -> void:
	var panel_style := _make_box(SacredPalette.INK_900, SacredPalette.BRASS_700, 1, 16, 16)
	theme.set_stylebox("panel", "Panel", PixelBox.wrap(panel_style))
	theme.set_stylebox("panel", "PanelContainer", PixelBox.wrap(panel_style))

# ── 라벨 기본색 ───────────────────────────────────────────────────────

func _setup_labels() -> void:
	theme.set_color("font_color", "Label", SacredPalette.BONE_100)


func _ensure_global_tooltip() -> void:
	if _gt_panel != null and is_instance_valid(_gt_panel):
		return
	var root: Window = Engine.get_main_loop().root
	_gt_layer = CanvasLayer.new()
	_gt_layer.layer = 100
	root.add_child(_gt_layer)
	_gt_panel = Panel.new()
	_gt_panel.visible = false
	_gt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.025, 0.08, 0.8)
	sb.border_color = Color(SacredPalette.BRASS_700, 0.8)
	sb.set_border_width_all(1)
	_gt_panel.add_theme_stylebox_override("panel", sb)
	_gt_layer.add_child(_gt_panel)
	_gt_label = Label.new()
	_gt_label.position = Vector2(12, 8)
	_gt_label.add_theme_font_size_override("font_size", FS_TEXT)
	_gt_label.add_theme_color_override("font_color", SacredPalette.BONE_100)
	_gt_panel.add_child(_gt_label)


# Control 에 글로벌 툴팁 부착. 같은 컨트롤에 다시 호출 시 텍스트만 갱신.
func attach_tooltip(ctrl: Control, text: String) -> void:
	if ctrl == null:
		return
	if text.is_empty():
		if ctrl.has_meta("_sacred_tip"):
			ctrl.remove_meta("_sacred_tip")
		return
	ctrl.set_meta("_sacred_tip", text)
	if ctrl.has_meta("_sacred_tip_bound"):
		return
	ctrl.set_meta("_sacred_tip_bound", true)
	ctrl.mouse_entered.connect(_on_tip_enter.bind(ctrl))
	ctrl.mouse_exited.connect(_on_tip_exit)
	ctrl.tree_exited.connect(_on_tip_exit)


func _on_tip_enter(ctrl: Control) -> void:
	if not is_instance_valid(ctrl):
		return
	var text: String = ctrl.get_meta("_sacred_tip", "")
	if text.is_empty():
		return
	_ensure_global_tooltip()
	# 자연 너비 측정 — 짧은 텍스트는 그대로, 긴 텍스트만 max_w wrap
	const MAX_W := 360.0
	_gt_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_gt_label.custom_minimum_size = Vector2.ZERO
	_gt_label.text = text
	_gt_label.reset_size()
	var w: float = _gt_label.size.x
	var h: float = _gt_label.size.y
	if w > MAX_W:
		_gt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_gt_label.custom_minimum_size = Vector2(MAX_W, 0)
		_gt_label.size = Vector2(MAX_W, 0)
		w = MAX_W
		# autowrap 적용 후 wrap 된 높이 — 줄 수 × line_height
		var line_h: float = (
				_gt_label.get_line_height()
				if PixelSprite.enabled
				else _gt_label.get_theme_default_font().get_height(
						_gt_label.get_theme_default_font_size()
				)
		)
		var line_count: int = _gt_label.get_line_count()
		if line_count <= 0:
			line_count = max(1, ceili(_gt_label.get_total_character_count() / 30.0))
		h = line_h * line_count + 4.0
		if PixelSprite.enabled:  # 도트 글꼴은 줄 사이(line_spacing)를 따로 둔다
			h += (line_count - 1) * _gt_label.get_theme_constant("line_spacing")
	_gt_panel.size = Vector2(w + 24.0, h + 16.0)
	var mp := _gt_panel.get_viewport().get_mouse_position()
	var pos := mp + Vector2(16, 24)
	pos.x = clampf(pos.x, 8.0, 1916.0 - _gt_panel.size.x)
	pos.y = clampf(pos.y, 8.0, 1076.0 - _gt_panel.size.y)
	_gt_panel.position = pos
	_gt_panel.visible = true


func _on_tip_exit() -> void:
	if _gt_panel != null and is_instance_valid(_gt_panel):
		_gt_panel.visible = false


# ── 모서리 L자 브라켓 장식 ───────────────────────────────────────────
# CSS .sacred-window__corner / .sacred-popup__corner 대응
# node 의 4모서리에 L자 ColorRect 8개를 자식으로 추가한다.
# node.size 가 확정된 후 호출할 것.

const _MUSEUM_MAT_FRAME = preload("res://scenes/components/museum_mat_frame.gd")


# Museum Mat 프레임 (ui_sample portraits.css .pf--square 대응) 부착.
# parent 의 rect.position 위치에 rect.size 크기로 자식 Control 추가.
# 매트 밴드(16px) + 외곽 브라스 1px 테두리 + 안쪽 art 테두리 + 4코너 L자 + 외곽 후광.
func add_museum_mat_frame(parent: Control, rect: Rect2,
		frame_color: Color = SacredPalette.BRASS_500) -> Control:
	var frame: Control = _MUSEUM_MAT_FRAME.new()
	frame.position = rect.position
	frame.size = rect.size
	frame.frame_color = frame_color
	parent.add_child(frame)
	return frame


func add_corner_brackets(node: Control,
		color: Color = SacredPalette.BRASS_500,
		bracket_len: int = 14,
		inset: int = 6,
		thickness: int = 1) -> void:
	_place_brackets(node, color, bracket_len, inset, thickness)
	var redo := func() -> void:
		for child in node.get_children():
			if child.get_meta("_corner_bracket", false):
				child.queue_free()
		_place_brackets(node, color, bracket_len, inset, thickness)
	node.resized.connect(redo)
	node.set_meta("_px_redo", redo)


func _place_brackets(node: Control, color: Color,
		bl: int, inset: int, t: int) -> void:
	var w := node.size.x
	var h := node.size.y
	if w <= 0 or h <= 0:
		return
	if PixelSprite.enabled:  # 점 굵기(2px)와 짝수 자리에 맞춘다
		w = floorf(w)
		h = floorf(h)
		t = maxi(DOT, roundi(t / float(DOT)) * DOT)
		bl = maxi(DOT * 3, roundi(bl / float(DOT)) * DOT)
		inset = roundi(inset / float(DOT)) * DOT
	var specs: Array[Array] = [
		# TL
		[Vector2(inset, inset ), Vector2(bl, t )],
		[Vector2(inset, inset ), Vector2(t, bl)],
		# TR
		[Vector2(w - inset - bl, inset ), Vector2(bl, t )],
		[Vector2(w - inset - t, inset ), Vector2(t, bl)],
		# BL
		[Vector2(inset, h - inset - t), Vector2(bl, t )],
		[Vector2(inset, h - inset - bl), Vector2(t, bl)],
		# BR
		[Vector2(w - inset - bl, h - inset - t ), Vector2(bl, t )],
		[Vector2(w - inset - t, h - inset - bl), Vector2(t, bl)],
	]
	for spec in specs:
		var rect := ColorRect.new()
		rect.color = color
		rect.position = spec[0]
		rect.size = spec[1]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_meta("_corner_bracket", true)
		node.add_child(rect)


# ── 아이콘 버튼 호버 트윈 (글로벌 헬퍼) ─────────────────────────────
# TextureButton 등 아이콘 전용 버튼의 호버 시 위로 살짝 이동 + 살짝 커짐.
# 배틀씬 _attach_icon_hover_anim 과 동일 동작. 챕터선택/영웅선택/맵 뒤로 가기 등에서 재사용.

func attach_icon_hover_anim(btn: Control, lift: float = -4.0, scale_target: float = 1.12,
		hover_modulate: Color = Color(1.063, 1.181, 2.275, 1.0)) -> void:
	# 기본 hover_modulate = BRASS_300(#f0d870) 황금 SVG × 본 값 = 정확한 흰색
	# (modulate 곱셈, RGB > 1.0 over-bright 가능). 다른 색 아이콘은 호출자가 override.
	btn.pivot_offset = (btn.size * 0.5).floor()
	var base_pos: Vector2 = btn.position
	var base_modulate: Color = btn.modulate
	var tw_ref: Array = [null]
	btn.mouse_entered.connect(func() -> void:
		if tw_ref[0] != null:
			(tw_ref[0] as Tween).kill()
		var tw := btn.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(
				Tween.TRANS_CUBIC
		)
		tw.tween_property(btn, "position", base_pos + Vector2(0, lift), 0.14)
		tw.tween_property(btn, "scale", Vector2(scale_target, scale_target), 0.14)
		tw.tween_property(btn, "modulate", hover_modulate, 0.14)
		tw_ref[0] = tw
	)
	btn.mouse_exited.connect(func() -> void:
		if tw_ref[0] != null:
			(tw_ref[0] as Tween).kill()
		var tw := btn.create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(
				Tween.TRANS_CUBIC
		)
		tw.tween_property(btn, "position", base_pos, 0.14)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.14)
		tw.tween_property(btn, "modulate", base_modulate, 0.14)
		tw_ref[0] = tw
	)

# ── 팝업 브라켓 (틱 마크 포함) ──────────────────────────────────────
# CSS .sacred-popup__corner 대응 — L자 + 양 끝 틱 마크

func attach_popup_brackets_to_dialog(dlg: AcceptDialog) -> void:
	var overlay := Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.z_index = 10
	dlg.add_child(overlay)
	add_popup_brackets(overlay)


func add_popup_brackets(node: Control,
		color: Color = SacredPalette.BRASS_500,
		bracket_len: int = 14,
		inset: int = 6,
		thickness: int = 1,
		tick_gap: int = 3,
		tick_len: int = 4) -> void:
	_place_popup_brackets(node, color, bracket_len, inset, thickness, tick_gap, tick_len)
	var redo := func() -> void:
		for child in node.get_children():
			if child.get_meta("_popup_bracket", false):
				child.queue_free()
		_place_popup_brackets(node, color, bracket_len, inset, thickness, tick_gap, tick_len)
	node.resized.connect(redo)
	node.set_meta("_px_redo", redo)


func _place_popup_brackets(node: Control, color: Color,
		bl: int, inset: int, t: int, tg: int, tl: int) -> void:
	var w := node.size.x
	var h := node.size.y
	if w <= 0 or h <= 0:
		return
	if PixelSprite.enabled:  # 점 굵기(2px)와 짝수 자리에 맞춘다
		w = floorf(w)
		h = floorf(h)
		t = maxi(DOT, roundi(t / float(DOT)) * DOT)
		bl = maxi(DOT * 3, roundi(bl / float(DOT)) * DOT)
		inset = roundi(inset / float(DOT)) * DOT
		tg = DOT * 2
		tl = DOT * 2
	var specs: Array[Array] = [
		# TL — H바, V바, H틱, V틱
		[Vector2(inset, inset ), Vector2(bl, t )],
		[Vector2(inset, inset ), Vector2(t, bl)],
		[Vector2(inset + bl + tg, inset ), Vector2(tl, t )],
		[Vector2(inset, inset + bl + tg ), Vector2(t, tl)],
		# TR
		[Vector2(w - inset - bl, inset ), Vector2(bl, t )],
		[Vector2(w - inset - t, inset ), Vector2(t, bl)],
		[Vector2(w - inset - bl - tg - tl, inset ), Vector2(tl, t )],
		[Vector2(w - inset - t, inset + bl + tg ), Vector2(t, tl)],
		# BL
		[Vector2(inset, h - inset - t ), Vector2(bl, t )],
		[Vector2(inset, h - inset - bl ), Vector2(t, bl)],
		[Vector2(inset + bl + tg, h - inset - t ), Vector2(tl, t )],
		[Vector2(inset, h - inset - bl - tg - tl), Vector2(t, tl)],
		# BR
		[Vector2(w - inset - bl, h - inset - t ), Vector2(bl, t )],
		[Vector2(w - inset - t, h - inset - bl ), Vector2(t, bl)],
		[Vector2(w - inset - bl - tg - tl, h - inset - t ), Vector2(tl, t )],
		[Vector2(w - inset - t, h - inset - bl - tg - tl), Vector2(t, tl)],
	]
	for spec in specs:
		var rect := ColorRect.new()
		rect.color = color
		rect.position = spec[0]
		rect.size = spec[1]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_meta("_popup_bracket", true)
		node.add_child(rect)


# ── 버튼 ::before/::after 장식선 + 호버 트랜지션 ────────────────────

func _get_line_shader() -> Shader:
	# CSS: linear-gradient(90deg, transparent, brass-700, transparent)
	return _ui_shader(
			"line",
			"shader_type canvas_item;\nvoid fragment() {\n\tfloat fade = smoothstep(0.0, 0.5, UV.x) * smoothstep(1.0, 0.5, UV.x);\n\tCOLOR = vec4(0.478, 0.361, 0.118, fade);\n}\n"
	)


func _get_btn_glow_shader() -> Shader:
	return _ui_shader(
			"btn_glow",
			"shader_type canvas_item;\nuniform float opacity : hint_range(0.0, 1.0) = 0.0;\nuniform float radius : hint_range(0.0, 1.0) = 1.0;\nuniform vec2 edge_uv = vec2(0.1, 0.25);\nvoid fragment() {\n\tvec2 d2 = abs(UV - vec2(0.5)) - (vec2(0.5) - edge_uv);\n\tfloat outside = step(0.0, max(d2.x, d2.y));\n\tvec2 dn = max(d2, vec2(0.0)) / edge_uv;\n\tfloat t = clamp(length(dn), 0.0, 1.0);\n\tfloat g1 = exp(-pow(t / 0.20, 2.0));\n\tfloat g2 = exp(-pow(t / 0.50, 2.0)) * 0.60;\n\tfloat g3 = exp(-pow(t / 0.95, 2.0)) * 0.30;\n\tfloat falloff = (g1 + g2 + g3) / 1.90;\n\tfloat reveal = smoothstep(radius + 0.20, radius - 0.20, t);\n\tfloat alpha = falloff * reveal * opacity * 0.65 * outside;\n\tCOLOR = vec4(0.788, 0.659, 0.298, alpha);\n}\n"
	)


func _get_card_glow_shader() -> Shader:
	return _ui_shader(
			"card_glow",
			"shader_type canvas_item;\nuniform float opacity : hint_range(0.0, 1.0) = 0.0;\nuniform float radius  : hint_range(0.0, 1.0) = 0.0;\nuniform vec2  edge_uv = vec2(0.110, 0.080);\nuniform vec4  glow_color : source_color = vec4(0.788, 0.659, 0.298, 1.0);\nvoid fragment() {\n\tvec2 d2 = abs(UV - vec2(0.5)) - (vec2(0.5) - edge_uv);\n\t// round 모서리 거리 — max 대신 length(max(d2,0)) + min(0, max(d2.x,d2.y)) 으로 둥근 외곽\n\tvec2 dpos = max(d2, vec2(0.0));\n\tfloat ext = length(dpos) + min(0.0, max(d2.x, d2.y));\n\tfloat outside = smoothstep(-0.004, 0.012, ext);\n\tvec2 dn = dpos / edge_uv;\n\tfloat t = clamp(length(dn), 0.0, 1.0);\n\tfloat g1 = exp(-pow(t / 0.15, 2.0));\n\tfloat g2 = exp(-pow(t / 0.40, 2.0)) * 0.60;\n\tfloat g3 = exp(-pow(t / 0.70, 2.0)) * 0.30;\n\tfloat falloff = (g1 + g2 + g3) / 1.90;\n\tfloat reveal = smoothstep(radius + 0.20, radius - 0.20, t);\n\tfloat alpha = min(1.0, falloff * reveal * opacity * 1.6) * outside;\n\tCOLOR = vec4(glow_color.rgb, alpha);\n}\n"
	)


func animate_button(btn: Button) -> void:
	var line_shader := _get_line_shader()
	var variation := btn.theme_type_variation
	var is_vow := variation == "VowButton" or variation == "DangerButton"

	if variation == "BossRoomButton":
		add_corner_brackets(btn, SacredPalette.BLOOD_500, 8, 4)

	# ::before — CSS: left:8px right:8px top:3px height:1px gradient
	var top_line := ColorRect.new()
	top_line.anchor_left = 0.0
	top_line.anchor_right = 1.0
	top_line.anchor_top = 0.0
	top_line.anchor_bottom = 0.0
	top_line.offset_left = 8.0
	top_line.offset_right = -8.0
	top_line.offset_top = 3.0
	top_line.offset_bottom = 4.0
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top_mat := ShaderMaterial.new()
	top_mat.shader = line_shader
	top_line.material = top_mat
	btn.add_child(top_line)

	# ::after — CSS: left:8px right:8px bottom:3px height:1px gradient
	var bot_line := ColorRect.new()
	bot_line.anchor_left = 0.0
	bot_line.anchor_right = 1.0
	bot_line.anchor_top = 1.0
	bot_line.anchor_bottom = 1.0
	bot_line.offset_left = 8.0
	bot_line.offset_right = -8.0
	bot_line.offset_top = -4.0
	bot_line.offset_bottom = -3.0
	bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bot_mat := ShaderMaterial.new()
	bot_mat.shader = line_shader
	bot_line.material = bot_mat
	btn.add_child(bot_line)

	# 외부 후광 — VowButton 제외 (CSS: vow hover { box-shadow: none })
	# CSS Primary: 기본 희미한 후광 → 호버 시 강해짐
	if not is_vow:
		var is_primary := variation == "PrimaryButton"
		attach_outer_glow(btn, 24.0, 0.1 if is_primary else 0.0, 0.3 if is_primary else 0.2)

	# 장식선 hover 색상 — CSS: ::before/::after brass-700 → brass-400 on hover
	var line_mod_hover := Color(
		SacredPalette.BRASS_400.r / max(SacredPalette.BRASS_700.r, 0.001),
		SacredPalette.BRASS_400.g / max(SacredPalette.BRASS_700.g, 0.001),
		SacredPalette.BRASS_400.b / max(SacredPalette.BRASS_700.b, 0.001)
	)

	var tw := [null]
	btn.mouse_entered.connect(func():
		if tw[0]: tw[0].kill()
		tw[0] = btn.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw[0].tween_property(top_line, "modulate", line_mod_hover, 0.16)
		tw[0].parallel().tween_property(bot_line, "modulate", line_mod_hover, 0.16)
	)
	btn.mouse_exited.connect(func():
		if tw[0]: tw[0].kill()
		tw[0] = btn.create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		tw[0].tween_property(top_line, "modulate", Color.WHITE, 0.16)
		tw[0].parallel().tween_property(bot_line, "modulate", Color.WHITE, 0.16)
	)


# ── 글로우 material 트윈 헬퍼 — opacity + radius 동시 트윈 ──────────────
# ease_in=false → EASE_OUT (호버 진입), ease_in=true → EASE_IN (호버 이탈)

func tween_glow_material(
		node: Node,
		mat: ShaderMaterial,
		op_target: float,
		r_target: float,
		duration: float,
		ease_in: bool
) -> Tween:
	var cur_op_v: Variant = mat.get_shader_parameter("opacity")
	var cur_op: float = cur_op_v if cur_op_v != null else 0.0
	var cur_r_v: Variant = mat.get_shader_parameter("radius")
	var cur_r: float = cur_r_v if cur_r_v != null else 1.0
	var ease_type := Tween.EASE_IN if ease_in else Tween.EASE_OUT
	var tw := node.create_tween().set_ease(ease_type).set_trans(
			Tween.TRANS_CUBIC
	).set_parallel(true)
	tw.tween_method(
			func(v: float): mat.set_shader_parameter("opacity", v), cur_op, op_target, duration
	)
	tw.tween_method(
			func(v: float): mat.set_shader_parameter("radius", v), cur_r, r_target, duration
	)
	return tw

# ── 버튼 외곽 후광 (box-shadow 방식) — animate_button 및 챕터 카드에서 재사용 ──
# CSS: 0 0 24px rgba(212,169,72,0.18). VowButton은 호출하지 않을 것.

func attach_outer_glow(
		btn: Button, pad: float = 24.0, default_opacity: float = 0.0, hover_opacity: float = 1.0
) -> void:
	var og_mat := ShaderMaterial.new()
	og_mat.shader = _get_btn_glow_shader()
	og_mat.set_shader_parameter("opacity", default_opacity)
	og_mat.set_shader_parameter("radius", 1.0 if default_opacity > 0.0 else 0.0)
	var glow_size := btn.size + Vector2(pad * 2.0, pad * 2.0)
	og_mat.set_shader_parameter("edge_uv", Vector2(pad / glow_size.x, pad / glow_size.y))
	var outer_glow := ColorRect.new()
	outer_glow.show_behind_parent = true
	outer_glow.position = Vector2(-pad, -pad)
	outer_glow.size = glow_size
	outer_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_glow.material = og_mat
	btn.add_child(outer_glow)
	btn.resized.connect(func():
		var new_gs := btn.size + Vector2(pad * 2.0, pad * 2.0)
		outer_glow.position = Vector2(-pad, -pad)
		outer_glow.size = new_gs
		og_mat.set_shader_parameter("edge_uv", Vector2(pad / new_gs.x, pad / new_gs.y))
	)
	var ogtw := [null]
	var rest_r := 1.0 if default_opacity > 0.0 else 0.0
	btn.mouse_entered.connect(func():
		if ogtw[0]: ogtw[0].kill()
		ogtw[0] = tween_glow_material(btn, og_mat, hover_opacity, 1.0, 0.20, false)
	)
	btn.mouse_exited.connect(func():
		if ogtw[0]: ogtw[0].kill()
		ogtw[0] = tween_glow_material(btn, og_mat, default_opacity, rest_r, 0.20, true)
	)

# ── 챕터 카드 halo (방사형 금빛 후광) ────────────────────────────────

func _get_halo_shader() -> Shader:
	return _ui_shader(
			"halo",
			"shader_type canvas_item;\nuniform float opacity : hint_range(0.0, 1.0) = 0.0;\nuniform float radius : hint_range(0.0, 1.0) = 1.0;\nvoid fragment() {\n\tvec2 focus = vec2(0.5, 0.35);\n\tfloat t = clamp(length((UV - focus) * vec2(1.0, 1.5)) / 0.55, 0.0, 1.0);\n\tfloat g1 = exp(-pow(t / 0.20, 2.0));\n\tfloat g2 = exp(-pow(t / 0.50, 2.0)) * 0.60;\n\tfloat g3 = exp(-pow(t / 0.95, 2.0)) * 0.30;\n\tfloat falloff = (g1 + g2 + g3) / 1.90;\n\tfloat reveal = smoothstep(radius + 0.20, radius - 0.20, t);\n\tCOLOR = vec4(0.788, 0.659, 0.298, falloff * reveal * 0.40 * opacity);\n}\n"
	)


func make_halo() -> ColorRect:
	var halo := ColorRect.new()
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.set_meta("_halo", true)
	var mat := ShaderMaterial.new()
	mat.shader = _get_halo_shader()
	mat.set_shader_parameter("opacity", 0.0)
	mat.set_shader_parameter("radius", 0.0)
	halo.material = mat
	return halo


# ── 그라데이션 텍스처 헬퍼 ────────────────────────────────────────────────
# 팝업 헤더 하이라이트·구분선·컬럼 구분선에 공통 사용

func make_top_fade_tex(
		color: Color = SacredPalette.BRASS_300, top_alpha: float = 0.18
) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(color.r, color.g, color.b, top_alpha))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func make_center_bright_h_tex(
		color: Color = SacredPalette.BRASS_300, mid_alpha: float = 0.75
) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(color.r, color.g, color.b, 0.0))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	g.add_point(0.5, Color(color.r, color.g, color.b, mid_alpha))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.0, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func make_center_bright_v_tex(
		color: Color = SacredPalette.BRASS_300, mid_alpha: float = 0.5
) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(color.r, color.g, color.b, 0.0))
	g.set_color(1, Color(color.r, color.g, color.b, 0.0))
	g.add_point(0.5, Color(color.r, color.g, color.b, mid_alpha))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func make_top_ellipse_bloom(focus_y: float = 0.0, aspect: Vector2 = Vector2(1.0, 2.5)) -> ColorRect:
	var sh := _ui_shader(
			"bloom",
			"shader_type canvas_item;\nuniform float opacity : hint_range(0.0, 1.0) = 1.0;\nuniform float focus_y : hint_range(0.0, 1.0) = 0.0;\nuniform vec2 aspect = vec2(1.0, 2.5);\nvoid fragment() {\n\tvec2 focus = vec2(0.5, focus_y);\n\tfloat d = length((UV - focus) * aspect);\n\tfloat a = smoothstep(0.7, 0.0, d) * 0.18 * opacity;\n\tCOLOR = vec4(0.722, 0.565, 0.165, a);\n}\n"
	)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("opacity", 1.0)
	mat.set_shader_parameter("focus_y", focus_y)
	mat.set_shader_parameter("aspect", aspect)
	rect.material = mat
	return rect


func make_crosshatch_overlay(opacity: float = 1.0, line_alpha: float = 0.025,
		period: float = 36.0) -> ColorRect:
	var sh := _ui_shader("crosshatch", "shader_type canvas_item;\n" \
		+ "uniform float opacity : hint_range(0.0, 1.0) = 1.0;\n" \
		+ "uniform float line_alpha : hint_range(0.0, 0.2) = 0.025;\n" \
		+ "uniform float period : hint_range(8.0, 96.0) = 36.0;\n" \
		+ "uniform vec2 node_size = vec2(1920.0, 1080.0);\n" \
		+ "uniform vec4 line_color : source_color = vec4(0.831, 0.663, 0.282, 1.0);\n" \
		+ "void fragment() {\n" \
		+ "    vec2 p = UV * node_size;\n" \
		+ "    float h = period * 0.5;\n" \
		+ "    float d1 = mod(p.x + p.y, period);\n" \
		+ "    float d2 = mod(p.x - p.y, period);\n" \
		+ "    float a1 = smoothstep(h - 0.5, h, d1) - smoothstep(h + 1.0, h + 1.5, d1);\n" \
		+ "    float a2 = smoothstep(h - 0.5, h, d2) - smoothstep(h + 1.0, h + 1.5, d2);\n" \
		+ "    float a = max(a1, a2) * line_alpha * opacity;\n" \
		+ "    COLOR = vec4(line_color.rgb, a);\n" \
		+ "}\n")
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("opacity", opacity)
	mat.set_shader_parameter("line_alpha", line_alpha)
	mat.set_shader_parameter("period", period)
	rect.material = mat
	return rect


# ── 모달 dim 배경 (CanvasLayer에 반투명 차폐막 추가) ────────────────────
# 클릭 차단 포함. CanvasLayer.add_child 전에 호출해야 z 순서가 맞다.

func attach_modal_dim(layer: CanvasLayer) -> ColorRect:
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	return dim

# ── Sacred 스크롤바 — 황금 세로선 트랙 + 마름모 그래버 ──────────────────

func style_sacred_scrollbar(scroll: ScrollContainer) -> void:
	var vsb: VScrollBar = scroll.get_v_scroll_bar()
	vsb.custom_minimum_size = Vector2(2, 0)

	# 화살표 버튼 숨김 — 1×1 투명 텍스처로 대체해 버튼 영역 0px
	var empty_img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	empty_img.fill(Color(0, 0, 0, 0))
	var empty_tex := ImageTexture.create_from_image(empty_img)
	for icon_name: String in [
		"increment",
		"decrement",
		"increment_highlight",
		"decrement_highlight",
	]:
		vsb.add_theme_icon_override(icon_name, empty_tex)

	var track := StyleBoxFlat.new()
	track.bg_color = SacredPalette.BRASS_700
	track.set_content_margin_all(0)
	vsb.add_theme_stylebox_override("scroll", track)
	vsb.add_theme_stylebox_override("scroll_focus", track)

	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var bright: bool = state != "grabber"
		var sbt := StyleBoxTexture.new()
		sbt.texture = _make_grabber_line_tex(bright)
		vsb.add_theme_stylebox_override(state, sbt)
	PixelUi.scrollbar(vsb)


func _make_grabber_line_tex(bright: bool) -> GradientTexture2D:
	var g := Gradient.new()
	var edge: Color = SacredPalette.BRASS_700
	var mid: Color = SacredPalette.BRASS_200 if bright else SacredPalette.BRASS_400
	g.set_color(0, edge)
	g.set_color(1, edge)
	g.add_point(0.5, mid)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 2
	tex.height = 64
	return tex
