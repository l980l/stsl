# scenes/chapter_select/difficulty_picker.gd
# 챕터 카드 아래의 난이도 단추. 한 번도 완주하지 않았으면 여는 방법만 알린다.
extends VBoxContainer

const Difficulty := preload("res://autoload/run/difficulty.gd")

const WIDTH := 1000.0
const BUTTON_SIZE := Vector2(200, 46)

var _buttons: Array[Button] = []
var _description: Label = null


func _ready() -> void:
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 8)
	var highest: int = ProgressManager.highest_difficulty()
	if highest == 0:
		_add_label(tr("ui.difficulty.first_hint"), SacredPalette.FG_3)
		return
	_add_label(tr("ui.difficulty.title"), SacredPalette.BRASS_300)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	for level in Difficulty.LEVELS.size():
		row.add_child(_make_button(level, level > highest))
	_description = _add_label("", SacredPalette.BONE_300)
	if highest < Difficulty.MAX_LEVEL:
		_add_label(tr("ui.difficulty.next_hint"), SacredPalette.FG_3)
	_show_selection()


func _make_button(level: int, locked: bool) -> Button:
	var button := Button.new()
	button.text = Difficulty.title(level)
	button.custom_minimum_size = BUTTON_SIZE
	button.disabled = locked
	button.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	button.pressed.connect(_on_picked.bind(level))
	_buttons.append(button)
	return button


func _on_picked(level: int) -> void:
	ProgressManager.select_difficulty(level)
	_show_selection()


func _show_selection() -> void:
	var selected: int = ProgressManager.difficulty_selected
	for level in _buttons.size():
		var button := _buttons[level]
		button.theme_type_variation = "PrimaryButton" if level == selected else "VowButton"
	_description.text = Difficulty.description(selected)


func _add_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)
	return label
