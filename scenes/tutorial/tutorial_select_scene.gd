# scenes/tutorial/tutorial_select_scene.gd
# 튜토리얼 레슨 선택 — 레슨마다 그 전투의 배경에 영웅과 적이 마주 선 그림 한 장.
# 끝낸 레슨에는 완료 표시, 다음에 할 레슨에는 황동 테두리와 "여기부터"가 붙는다. 순서대로 하지 않아도 된다.
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const SceneBackground := preload("res://scenes/components/scene_background.gd")
const Lessons := preload("res://scenes/tutorial/lessons.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")

const MARGIN := 96.0
const GAP := 36.0
const TOP := 296.0
const PANEL := Vector2(552, 560)
const PICTURE_H := 332.0
const TEXT_X := 32.0
const VIEW := Vector2(640, 96)  # 전투 배경에서 잘라 올 자리의 왼쪽 위

# 그림에 세울 영웅들(앞사람이 끝)과 적
const CAST := {
	"first_battle": [["napoleon"], "greek_satyr"],
	"together": [["napoleon", "cleopatra"], "egyptian_mummy_warrior"],
	"myth": [["yi_sun_sin"], "japanese_oni"],
}

# 그리스어에서는 SacredTheme이 그리스어 고정폭 글꼴로 바꿔 준다(라틴 글꼴은 π만 가져 섞인다).
var _mono_font: Font = SacredTheme.font_for_file("SpaceMono-Regular.ttf")
var _opening_lesson: bool = false
var lesson_buttons: Dictionary = {}  # 레슨 id → Button


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = SacredPalette.INK_900
	bg.size = Vector2(1920, 1080)
	add_child(bg)
	var crosshatch := SacredTheme.make_crosshatch_overlay()
	crosshatch.size = Vector2(1920, 1080)
	add_child(crosshatch)
	PixelBackdrop.apply(bg, null, crosshatch)

	var root := Control.new()
	root.size = Vector2(1920, 1080)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	SacredTheme.add_corner_brackets(root, SacredPalette.LINE_2, 20, 42, 1)
	_stamp(root, "TUTORIAL · INDEX", Vector2(96, 40), HORIZONTAL_ALIGNMENT_LEFT, true)
	_stamp(root, "III LESSONS", Vector2(1224, 40), HORIZONTAL_ALIGNMENT_RIGHT, false)
	_stamp(root, "THE SCHOOLING · I", Vector2(1224, 1012), HORIZONTAL_ALIGNMENT_RIGHT, false)

	_label(
			root,
			tr("tutorial.select.eyebrow"),
			16,
			SacredPalette.FG_3,
			Rect2(MARGIN, 108, 900, 24),
			"EyebrowLabel"
	)
	_label(
			root,
			tr("tutorial.select.heading"),
			60,
			SacredPalette.BONE_100,
			Rect2(MARGIN, 144, 1100, 84),
			"TitleLabel"
	)
	var tag := _label(
			root,
			tr("tutorial.select.tagline"),
			22,
			SacredPalette.FG_3,
			Rect2(1920 - MARGIN - 760, 184, 760, 32),
			"TitleLabel"
	)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var rule := ColorRect.new()
	rule.color = SacredPalette.LINE_2
	rule.position = Vector2(MARGIN, 252)
	rule.size = Vector2(1920 - MARGIN * 2.0, 2)
	root.add_child(rule)

	var next := _next_lesson()
	for i in Lessons.ORDER.size():
		_add_lesson(root, i, Lessons.ORDER[i] == next)

	# 좌하단 뒤로가기 아이콘 (영웅/챕터 선택씬과 동일 위치·스타일)
	var btn_back := TextureButton.new()
	IconUtils.dress_button(btn_back, "back_arrow")
	btn_back.ignore_texture_size = true
	btn_back.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	btn_back.position = Vector2(60, 960)
	btn_back.size = Vector2(64, 44)
	btn_back.pressed.connect(_on_back)
	add_child(btn_back)
	SacredTheme.attach_icon_hover_anim(btn_back)


# 아직 끝내지 않은 첫 레슨. 다 끝냈으면 "".
func _next_lesson() -> String:
	for id in Lessons.ORDER:
		if not ProgressManager.is_tutorial_completed(id):
			return id
	return ""


func _add_lesson(root: Control, i: int, is_next: bool) -> void:
	var id: String = Lessons.ORDER[i]
	var btn := Button.new()
	btn.position = Vector2(MARGIN + i * (PANEL.x + GAP), TOP)
	btn.size = PANEL
	btn.pivot_offset = PANEL * 0.5
	btn.focus_mode = Control.FOCUS_NONE
	var rest := _box(
			SacredPalette.INK_800, SacredPalette.BRASS_500 if is_next else SacredPalette.LINE_2
	)
	var hover := _box(SacredPalette.INK_700, SacredPalette.BRASS_300)
	btn.add_theme_stylebox_override("normal", rest)
	for state in ["hover", "pressed"]:
		btn.add_theme_stylebox_override(state, hover)
	root.add_child(btn)
	lesson_buttons[id] = btn
	btn.add_child(_picture(id))

	var text_w := PANEL.x - TEXT_X * 2.0
	var y := PICTURE_H + 26.0
	var num := _label(btn, "%02d" % (i + 1), 16, SacredPalette.BRASS_400, Rect2(TEXT_X, y, 120, 24))
	num.add_theme_font_override("font", _mono_font)
	var title := _label(
			btn,
			tr("tutorial.%s.name" % id),
			38,
			SacredPalette.BONE_100,
			Rect2(TEXT_X, y + 28.0, text_w, 52),
			"TitleLabel"
	)
	LabelUtils.fit_text(title, 38, 24, text_w)
	var desc := _label(btn, "", 20, SacredPalette.FG_2, Rect2(TEXT_X, y + 90.0, text_w, 96))
	desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text = LabelUtils.keep_words(
			tr("tutorial.%s.desc" % id),
			desc.get_theme_font("font"),
			desc.get_theme_font_size("font_size"),
			text_w
	)

	if ProgressManager.is_tutorial_completed(id):
		_note(
				btn,
				y,
				tr("tutorial.select.done"),
				SacredPalette.FG_3,
				IconUtils.get_ui_icon("check")
		)
	elif is_next:
		_note(btn, y, tr("tutorial.select.start"), SacredPalette.BRASS_300, null)

	btn.mouse_entered.connect(
			func() -> void: title.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	)
	btn.mouse_exited.connect(
			func() -> void: title.add_theme_color_override("font_color", SacredPalette.BONE_100)
	)
	btn.pressed.connect(func() -> void:
		if not _opening_lesson:
			_opening_lesson = true
			GameManager.start_tutorial(id))


# 번호 줄 오른쪽 끝의 한마디
func _note(btn: Button, y: float, text: String, color: Color, icon: Texture2D) -> void:
	var lbl := _label(btn, text, 16, color, Rect2(PANEL.x - TEXT_X - 300.0, y, 300, 24))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if icon == null:
		return
	var mark := TextureRect.new()
	mark.texture = icon
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.size = Vector2(24, 24)
	var text_w := lbl.get_theme_font("font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")
	).x
	mark.position = Vector2(PANEL.x - TEXT_X - text_w - 36.0, y).round()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(mark)


# 레슨의 전투 배경 한 조각에 영웅과 적을 세운다. 한 번만 그린다.
func _picture(id: String) -> Control:
	var box := SubViewportContainer.new()
	box.position = Vector2(2, 2)
	box.size = Vector2(PANEL.x - 4.0, PICTURE_H)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.size = Vector2i(box.size)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	box.add_child(view)
	var scenery := SceneBackground.new()
	scenery.force_env(Lessons.script_of(id).mythology(), 1, 7, "day", "clear")
	view.add_child(scenery)
	for layer in scenery.get_children():
		if layer is CanvasLayer:
			layer.offset = -VIEW
	var floor_y := box.size.y - 26.0
	var heroes: Array = CAST[id][0]
	for k in heroes.size():
		_stand(view, heroes[k], Vector2(150.0 + (k - (heroes.size() - 1) * 0.5) * 128.0, floor_y))
	_stand(view, CAST[id][1], Vector2(box.size.x - 130.0, floor_y))
	return box


func _stand(view: SubViewport, id: String, foot: Vector2) -> void:
	var body := Sprite2D.new()
	body.texture = PixelSprite.still(id)
	body.centered = false
	body.scale = Vector2.ONE * PixelSprite.DOT
	var size := body.texture.get_size() * PixelSprite.DOT
	body.position = (foot - Vector2(size.x * 0.5, size.y)).round()
	var shade := ColorRect.new()  # 발밑 그림자
	shade.color = Color(0, 0, 0, 0.35)
	shade.size = Vector2(size.x * 0.8, 8)
	shade.position = (foot - Vector2(size.x * 0.4, 6)).round()
	view.add_child(shade)
	view.add_child(body)


func _box(fill: Color, line: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line
	box.set_border_width_all(2)
	return box


func _label(
		parent: Control, text: String, px: int, color: Color, rect: Rect2, variation: String = ""
) -> Label:
	var lbl := Label.new()
	lbl.theme_type_variation = variation
	lbl.add_theme_font_size_override("font_size", px)
	lbl.add_theme_color_override("font_color", color)
	lbl.text = text
	lbl.position = rect.position
	lbl.size = rect.size
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl


func _on_back() -> void:
	SceneTransition.go("res://scenes/main_menu/main_menu_scene.tscn")


# 프레임 chrome 스탬프 (모노 ASCII). dot=true 면 앞에 황동 점. (main_menu 패턴)
func _stamp(parent: Control, text: String, pos: Vector2, halign: int, dot: bool) -> void:
	if dot:
		var d := ColorRect.new()
		d.color = SacredPalette.BRASS_400
		d.position = Vector2(pos.x, pos.y + 7)
		d.size = Vector2(4, 4)
		parent.add_child(d)
	var lbl := Label.new()
	lbl.add_theme_font_override("font", _mono_font)
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	lbl.add_theme_color_override("font_color", SacredPalette.FG_4)
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.position = Vector2(pos.x + (12 if dot else 0), pos.y)
	lbl.size = Vector2(600, 18)
	lbl.horizontal_alignment = halign
	if halign == HORIZONTAL_ALIGNMENT_RIGHT:
		lbl.position = Vector2(1824 - 600, pos.y)
	parent.add_child(lbl)
