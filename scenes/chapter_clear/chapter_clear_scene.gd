# scenes/chapter_clear/chapter_clear_scene.gd
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")
const Difficulty := preload("res://autoload/run/difficulty.gd")
const StatPanel := preload("res://scenes/components/stat_panel.gd")
const _ROMAN := ["", "I", "II", "III", "IV", "V", "VI"]
const _ToastScene = preload("res://scenes/ui/hero_unlock_toast.tscn")


func _ready() -> void:
	add_child(_ToastScene.instantiate())
	_build_ui()


func _build_ui() -> void:
	var cleared: int = GameManager.current_chapter
	var has_next: bool = cleared < GameManager.MAX_CHAPTERS
	var roman: String = _ROMAN[cleared] if cleared < _ROMAN.size() else str(cleared)

	PixelBackdrop.build(self, SacredPalette.INK_900, 820.0, 0.31, Vector2(2.0, 0.8))

	# eyebrow
	var eyebrow := Label.new()
	eyebrow.theme_type_variation = "EyebrowLabel"
	eyebrow.text = tr("ui.chapter_clear.eyebrow")
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.position = Vector2(660, 80)
	eyebrow.size = Vector2(600, 24)
	add_child(eyebrow)

	# 타이틀
	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", SacredPalette.BONE_100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = tr("ui.chapter_clear.title_chapter") % roman if has_next \
			else tr("ui.chapter_clear.title_all_complete")
	# 굵은 도트 글꼴에서 그리스어 제목은 1155px 이다. 칸보다 길면 Label 이 오른쪽으로만 늘어나 가운데를 벗어난다.
	title.position = Vector2(320, 138)
	title.size = Vector2(1280, 80)
	add_child(title)
	LabelUtils.fit_text(title, 60, 28, 1280.0)

	# 디바이더
	ScreenParts.add_gold_line(self, Vector2(580, 226), Vector2(760, 1))

	# 서브
	var sub := Label.new()
	sub.theme_type_variation = "SubLabel"
	sub.text = tr("ui.chapter_clear.subtitle_next") if has_next \
			else tr("ui.chapter_clear.subtitle_all_complete")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(580, 244)
	sub.size = Vector2(760, 30)
	add_child(sub)

	# 통계 패널
	const PANEL_Y := 300
	var stats := [
		[tr("ui.chapter_clear.stat_floor"), str(GameManager.current_floor + 1)],
		[tr("ui.chapter_clear.stat_gold"), str(GameManager.gold)],
		[tr("ui.chapter_clear.stat_relics"), str(GameManager.relics.size())],
		[tr("ui.chapter_clear.stat_survivors"), _get_survivor_count()],
	]
	StatPanel.add(
			self,
			Vector2(660, PANEL_Y),
			600,
			_panel_title(),
			stats
	)

	_build_buttons(PANEL_Y + StatPanel.height(stats.size()) + 60, has_next)


func _build_buttons(y: int, has_next: bool) -> void:
	if has_next:
		_add_button(
			"PrimaryButton",
			"ui.chapter_clear.btn_next_chapter",
			Rect2(740, y, 240, 52),
			Vector2i(18, SacredTheme.FS_SMALL),
			_on_next_chapter
		)
		_add_button(
			"VowButton",
			"ui.chapter_clear.btn_main_menu",
			Rect2(1000, y, 180, 52),
			Vector2i(SacredTheme.FS_TEXT, SacredTheme.FS_SMALL),
			_on_main_menu
		)
	else:
		_add_button(
			"PrimaryButton",
			"ui.chapter_clear.btn_main_menu",
			Rect2(810, y, 300, 52),
			Vector2i(20, 14),
			_on_main_menu
		)


# font_px는 가장 큰 글자 크기와 가장 작은 글자 크기
func _add_button(
	variation: String, key: String, rect: Rect2, font_px: Vector2i, on_pressed: Callable
) -> void:
	var btn := Button.new()
	btn.theme_type_variation = variation
	btn.text = tr(key)
	btn.position = rect.position
	btn.size = rect.size
	btn.add_theme_font_size_override("font_size", font_px.x)
	btn.pressed.connect(on_pressed)
	add_child(btn)
	LabelUtils.fit_text(btn, font_px.x, font_px.y)
	SacredTheme.animate_button(btn)


func _get_survivor_count() -> String:
	var tm: Node = get_node_or_null("/root/TeamManager")
	if tm:
		return str(tm.get_living_heroes().size())
	return "?"


func _on_next_chapter() -> void:
	SceneTransition.go("res://scenes/chapter_select/chapter_select_scene.tscn")


func _on_main_menu() -> void:
	SceneTransition.go("res://scenes/main_menu/main_menu_scene.tscn")


# 챕터 이름. 기본보다 어려운 판이면 난이도를 붙인다.
func _panel_title() -> String:
	var title := tr("ui.chapter_select.chapter%d.name" % GameManager.current_chapter)
	if GameManager.difficulty > 0:
		title += " (%s)" % Difficulty.title(GameManager.difficulty)
	return title
