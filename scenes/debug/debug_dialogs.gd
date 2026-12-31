# scenes/debug/debug_dialogs.gd
# 디버그 단축키가 여는 고르기 창. 무엇을 고르고 무엇을 할지는 부르는 쪽이 정한다.
extends RefCounted


# 여러 개 고르기. options: [글자, 값, 글자색(선택)]의 배열. on_confirm은 고른 값의 배열을 받는다.
static func pick_many(
	title: String, options: Array, confirm_text: String, on_confirm: Callable,
	show_select_all: bool = false
) -> void:
	var dlg := make(title, confirm_text, Vector2i(900, 580))
	var checks: Array = []
	for opt: Array in options:
		checks.append(_make_check(opt[0], opt[1], opt[2] if opt.size() >= 3 else null))
	if show_select_all:
		_add_select_all(dlg, checks)
	var outer := VBoxContainer.new()
	outer.add_child(_make_search_row(checks))
	outer.add_child(_make_scroll(checks, 460))
	dlg.add_child(outer)
	dlg.confirmed.connect(func() -> void:
		var picked: Array = []
		for check: CheckBox in checks:
			if check.button_pressed:
				picked.append(check.get_meta("payload"))
		on_confirm.call(picked)
	)
	open(dlg)


# 하나 고르기. options: [글자, 값, 고를 수 있는지, 글자색]의 배열.
static func pick_one(
	title: String, options: Array, confirm_text: String, on_confirm: Callable
) -> void:
	var dlg := make(title, confirm_text, Vector2i(900, 560))
	var group := ButtonGroup.new()
	var checks: Array = []
	for opt: Array in options:
		var check := _make_check(opt[0], opt[1], opt[3])
		check.button_group = group
		check.disabled = not opt[2]
		checks.append(check)
	dlg.add_child(_make_scroll(checks, 480))
	dlg.confirmed.connect(func() -> void:
		var pressed := group.get_pressed_button()
		if pressed != null:
			on_confirm.call(pressed.get_meta("payload"))
	)
	open(dlg)


static func notice(title: String, text: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = title
	dlg.dialog_text = text
	open(dlg)


static func make(title: String, confirm_text: String, min_size: Vector2i) -> AcceptDialog:
	var dlg := AcceptDialog.new()
	dlg.title = title
	dlg.get_ok_button().text = confirm_text
	dlg.add_cancel_button("닫기")
	dlg.min_size = min_size
	return dlg


# 확인이나 닫기를 누르면 사라진다.
static func open(dlg: AcceptDialog, brackets: bool = true) -> void:
	dlg.confirmed.connect(dlg.queue_free)
	dlg.canceled.connect(dlg.queue_free)
	Engine.get_main_loop().root.add_child(dlg)
	if brackets:
		SacredTheme.attach_popup_brackets_to_dialog(dlg)
	dlg.popup_centered()


static func _make_check(text: String, payload: Variant, color: Variant) -> CheckBox:
	var check := CheckBox.new()
	check.text = text
	check.set_meta("payload", payload)
	if color != null:
		check.add_theme_color_override("font_color", color)
	return check


static func _make_scroll(checks: Array, height: float) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, height)
	var vbox := VBoxContainer.new()
	scroll.add_child(vbox)
	for check: CheckBox in checks:
		vbox.add_child(check)
	return scroll


static func _add_select_all(dlg: AcceptDialog, checks: Array) -> void:
	var button := dlg.add_button("전체 선택", false)
	button.pressed.connect(func() -> void:
		var on := button.text == "전체 선택"
		button.text = "전체 해제" if on else "전체 선택"
		for check: CheckBox in checks:
			if check.visible:
				check.button_pressed = on
	)


# 검색 입력 — 한글/영문 대소문자 무관 substring 매칭. 항목 즉시 visibility 토글.
static func _make_search_row(checks: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "검색"
	row.add_child(label)
	var edit := LineEdit.new()
	edit.placeholder_text = "이름·ID·효과 일부 입력 (자동 필터)"
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(func(text: String) -> void:
		var query := text.strip_edges().to_lower()
		for check: CheckBox in checks:
			check.visible = query.is_empty() or check.text.to_lower().contains(query)
	)
	row.add_child(edit)
	return row
