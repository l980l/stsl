# scenes/ui/credits_overlay.gd
# 메인 메뉴 전용 크레딧 오버레이 — 사용 애셋·AI 도구·영감받은 작품·고증 면책 표시.
# 코드로 직접 빌드 (settings_overlay 의 패널/팝업 패턴을 따름). 닫으면 queue_free.
extends CanvasLayer

const DotGlyph := preload("res://scenes/ui/dot_glyph.gd")
const LicenseOverlay := preload("res://scenes/ui/license_overlay.gd")
const PopupFrame := preload("res://scenes/components/popup_frame.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")

const PANEL_W := 720.0
const PANEL_H := 824.0

# 고유 명사 — 번역하지 않고 그대로 노출 (사이트/도구/작품명/엔진/폰트)
const _SOUND_SOURCE := "Sound Effect Lab — soundeffect-lab.info"
const _AI_BGM := "ACE-Step 1.5"
const _AI_ILLUST := "Nano Banana · Z-Image Turbo · Qwen-Image"
const _AI_IMGEDIT := "Qwen Image Edit"
const _AI_SFX := "Stable Audio Open 1.0"
const _AI_VFXUI := "Claude"
const _AI_TRANSLATE := "Claude & Gemini"
# 번들 폰트 — 모두 SIL Open Font License (Latin·KO·JA·ZH·EL·도트, 변형 통합 표기)
const _FONTS := "Cinzel, Cinzel Decorative, IM Fell English, Inter, Space Mono, Pretendard, Hahmlet, Gowun Batang, D2Coding, Noto Sans JP, Hina Mincho, Zen Old Mincho, HackGen, Noto Sans SC, Noto Sans TC, Source Han Serif, LXGW WenKai, Sarasa Mono, Cormorant Garamond, EB Garamond, GFS Didot, JetBrains Mono, Galmuri, Fusion Pixel, GNU Unifont — SIL OFL"
# [작품명(고유명사·비번역), 영감받은 부분 i18n 키]
const _INSPIRED := [
	["Slay the Spire", "ui.credits.inspired.sts"],
	["Hades", "ui.credits.inspired.hades"],
	["Clair Obscur: Expedition 33", "ui.credits.inspired.expedition33"],
	["Persona", "ui.credits.inspired.persona"],
	["Metaphor: ReFantazio", "ui.credits.inspired.metaphor"],
	["Civilization", "ui.credits.inspired.civ"],
]

var _panel: Panel = null
var _popup_tween: Tween = null
var _content_w: float = PANEL_W - 96.0


func _ready() -> void:
	layer = 60
	_build()
	open()


func _build() -> void:
	PopupFrame.add_dim(self, close)
	_panel = Panel.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -PANEL_W / 2.0
	_panel.offset_right = PANEL_W / 2.0
	_panel.offset_top = -PANEL_H / 2.0
	_panel.offset_bottom = PANEL_H / 2.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	PopupFrame.dress(_panel)
	PopupFrame.add_top_glow(_panel)
	PopupFrame.add_title(_panel, tr("ui.credits.title"), PANEL_W)
	_add_close_button()
	var rule := ScreenParts.gold_line()
	rule.position = Vector2(48.0, 84.0)
	rule.size = Vector2(PANEL_W - 96.0, 1.0)
	_panel.add_child(rule)
	_fill_sections(_add_scroll())
	_add_bottom_button(
		tr("ui.credits.btn_licenses"),
		PANEL_W / 2.0 - 232.0,
		func() -> void: add_child(LicenseOverlay.new())
	)
	_add_bottom_button(tr("ui.credits.back"), PANEL_W / 2.0 + 12.0, close)


func _add_close_button() -> void:
	var button := Button.new()
	PopupFrame.dress_close_button(button, close)
	button.offset_left = PANEL_W - 52.0
	button.offset_top = 14.0
	button.offset_right = PANEL_W - 12.0
	button.offset_bottom = 54.0
	_panel.add_child(button)
	DotGlyph.dress(button, DotGlyph.CLOSE, "")


func _add_scroll() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.offset_left = 40.0
	scroll.offset_top = 102.0
	scroll.offset_right = PANEL_W - 24.0
	scroll.offset_bottom = PANEL_H - 78.0
	_panel.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 10)
	scroll.add_child(rows)
	return rows


# 고증 → 영감받은 작품 → 에셋(폰트·효과음) → AI 도구 → 게임 엔진
func _fill_sections(rows: VBoxContainer) -> void:
	_add_section(rows, tr("ui.credits.section.disclaimer"), [tr("ui.credits.disclaimer.body")])
	_add_inspired(rows)
	_add_section(rows, tr("ui.credits.section.assets"), [
		"%s — %s" % [tr("ui.credits.assets.fonts"), _FONTS],
		"%s — %s" % [tr("ui.credits.section.sound"), _SOUND_SOURCE],
	])
	_add_section(rows, tr("ui.credits.section.ai"), [
		"%s — %s" % [tr("ui.credits.ai.bgm"), _AI_BGM],
		"%s — %s" % [tr("ui.credits.ai.illust"), _AI_ILLUST],
		"%s — %s" % [tr("ui.credits.section.sound"), _AI_SFX],
		"%s — %s" % [tr("ui.credits.ai.imgedit"), _AI_IMGEDIT],
		"%s — %s" % [tr("ui.credits.ai.vfxui"), _AI_VFXUI],
		"%s — %s" % [tr("ui.credits.ai.translation"), _AI_TRANSLATE],
	])
	var v := Engine.get_version_info()
	var engine := "Godot Engine %d.%d.%d" % [v.major, v.minor, v.patch]
	_add_section(rows, tr("ui.credits.section.engine"), [engine])


func _add_bottom_button(text: String, x: float, handler: Callable) -> void:
	var btn := Button.new()
	btn.theme_type_variation = "VowButton"
	PopupFrame.set_footer_text(btn, text)
	btn.offset_left = x
	btn.offset_right = x + 220.0
	btn.offset_top = PANEL_H - 62.0
	btn.offset_bottom = PANEL_H - 22.0
	btn.pressed.connect(handler)
	_panel.add_child(btn)
	SacredTheme.animate_button(btn)


# 섹션 = 머리글(BRASS) + 본문 줄들(BONE, 자동 줄바꿈)
func _add_section(rows: VBoxContainer, header: String, lines: Array) -> void:
	_add_section_head(rows, header)
	for line: String in lines:
		_add_line(rows, line, SacredPalette.BONE_100).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_section_gap(rows)


# 영감 섹션 — 작품명(밝게) + 영감받은 부분(어둡게) 반복
func _add_inspired(rows: VBoxContainer) -> void:
	_add_section_head(rows, tr("ui.credits.section.inspired"))
	for work: Array in _INSPIRED:
		_add_line(rows, work[0], SacredPalette.BONE_100)
		var what := _add_line(rows, tr(work[1]), SacredPalette.BONE_400)
		what.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.custom_minimum_size.x = _content_w - 16.0
	_add_section_gap(rows)


func _add_section_head(rows: VBoxContainer, text: String) -> void:
	var head := Label.new()
	head.theme_type_variation = "EyebrowLabel"
	head.text = text
	head.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	head.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	head.custom_minimum_size = Vector2(_content_w, 0)
	rows.add_child(head)


func _add_line(rows: VBoxContainer, text: String, color: Color) -> Label:
	var line := Label.new()
	line.theme_type_variation = "SubLabel"
	line.text = text
	line.add_theme_color_override("font_color", color)
	line.custom_minimum_size = Vector2(_content_w, 0)
	rows.add_child(line)
	return line


func _add_section_gap(rows: VBoxContainer) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	rows.add_child(gap)


func open() -> void:
	if _popup_tween:
		_popup_tween.kill()
	visible = true
	_popup_tween = PopupFrame.pop_in(_panel)


func close() -> void:
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = PopupFrame.pop_out(_panel, queue_free)


func _unhandled_input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
