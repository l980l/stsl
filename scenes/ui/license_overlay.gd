# scenes/ui/license_overlay.gd
# 오픈소스 라이선스 전문. 크레딧의 "라이선스 보기"가 연다. 법적 문서라 번역하지 않는다.
# Godot 과 Godot 이 쓰는 라이브러리의 문구는 실행 중인 엔진에서 받으므로 엔진을 올려도 따로 고칠 것이 없다.
extends CanvasLayer

const PopupFrame := preload("res://scenes/components/popup_frame.gd")

# 글꼴·파티클 — export_presets.cfg 의 include_filter 로 배포 파일에 넣는다
const THIRD_PARTY := "res://assets/licenses/third_party.txt"
const PANEL := Vector2(1200.0, 900.0)


static func full_text() -> String:
	var out := _heading("Godot Engine") + Engine.get_license_text().strip_edges()
	out += "\n\n" + FileAccess.get_file_as_string(THIRD_PARTY).strip_edges()
	out += "\n\n" + _heading("Components used by Godot Engine")
	for component in Engine.get_copyright_info():
		out += "%s\n" % component["name"]
		for part in component["parts"]:
			for line in part["copyright"]:
				out += "Copyright (c) %s\n" % line
			out += "License: %s\n" % part["license"]
		out += "\n"
	var licenses: Dictionary = Engine.get_license_info()
	for license_name in licenses:
		out += _heading(license_name) + licenses[license_name].strip_edges() + "\n\n"
	return out


static func _heading(text: String) -> String:
	var bar := "=".repeat(60)
	return "%s\n%s\n%s\n\n" % [bar, text, bar]


func _ready() -> void:
	layer = 61  # 크레딧(60) 위
	PopupFrame.add_dim(self, queue_free, true)
	var panel := Panel.new()
	panel.position = (Vector2(1920.0, 1080.0) - PANEL) * 0.5
	panel.size = PANEL
	add_child(panel)
	PopupFrame.dress(panel)
	PopupFrame.add_title(panel, tr("ui.credits.licenses.title"), PANEL.x)

	var body := RichTextLabel.new()
	body.threaded = true  # 글이 길어 한 번에 놓으면 화면이 멈춘다
	body.selection_enabled = true
	body.add_theme_font_size_override("normal_font_size", SacredTheme.FS_TEXT)
	body.add_theme_color_override("default_color", SacredPalette.BONE_100)
	body.position = Vector2(48.0, 92.0)
	body.size = Vector2(PANEL.x - 96.0, PANEL.y - 182.0)
	panel.add_child(body)
	body.text = full_text()

	var back := Button.new()
	back.theme_type_variation = "VowButton"
	PopupFrame.set_footer_text(back, tr("ui.credits.back"))
	back.position = Vector2(PANEL.x * 0.5 - 110.0, PANEL.y - 62.0)
	back.size = Vector2(220.0, 40.0)
	back.pressed.connect(queue_free)
	panel.add_child(back)
	SacredTheme.animate_button(back)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
