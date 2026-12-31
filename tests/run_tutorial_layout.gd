# 튜토리얼의 글과 자리를 13개 언어로 잰다.
# 단계마다: 말 상자가 화면 안에 있고, 볼 곳과 체력·예고를 가리지 않고, 글이 칸 안에 들어가고, 번역이 있다.
# 창 크기를 바꿔도 짚는 자리가 그대로다.
# 그리고 레슨 선택 화면, 결과 창, 패배 창.
# TUTORIAL_PART=first_battle|together|myth|screens 로 한 조각만 돌릴 수 있다 (네 조각을 동시에 돌리면 빠르다).
extends SceneTree

const Lessons := "res://scenes/tutorial/lessons.gd"

var t: RefCounted
var lm: Node
var worst := 0.0  # 가장 큰 말 상자의 높이


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	t = load("res://tests/tutorial_play.gd").new(self)
	if not t.isolated():
		printerr(
				"Use an isolated STSL-tutorial-validation-* user directory (docs/tutorial-validation.md)."
		)
		quit(2)
		return
	lm = root.get_node("LocaleManager")
	Engine.time_scale = 8.0
	root.get_node("ProgressManager").reset_progress()
	var part := OS.get_environment("TUTORIAL_PART")
	print("part: " + part)
	for id: String in load(Lessons).ORDER:
		if part != "" and id not in part.split(","):
			continue
		t.gm.start_tutorial(id)
		if await t.wait_for(t.in_lesson.bind(id), id + " 이 시작된다"):
			await t.play(id, "good", _measure)
			await _measure_windows(id)
	if part in ["", "screens"]:
		await _measure_select()
	print("가장 높은 말 상자: %d px" % worst)
	await t.finish("Tutorial layout")


func _clear_text(text: String, locale: String) -> bool:
	if text == "" or text.contains("{") or text.contains("*") or text.contains("tutorial."):
		return false
	if locale == "ko":
		return true
	for ch in text:
		var u := ch.unicode_at(0)
		if u >= 0xAC00 and u <= 0xD7A3:
			return false
	return true


func _measure(c: Node) -> void:
	var guide: CanvasLayer = c.guide
	for locale: String in t.LOCALES:
		lm.set_locale(locale)
		await process_frame
		await process_frame
		# 카메라가 움직이면 멈춘 뒤에 말 상자가 자리를 다시 잡는다.
		var still := 0
		var view: Transform2D = c._camera_view()
		while still < 3:
			await process_frame
			var busy: bool = (
					c._camera_moving
					or (guide._glide != null and guide._glide.is_running())
			)
			still = 0 if busy or c._camera_view() != view else still + 1
			view = c._camera_view()
		var where := "%s %d단계 [%s]" % [c.lesson_id, c.index + 1, locale]
		var box := Rect2(guide.panel.position, guide.panel.size)
		worst = maxf(worst, box.size.y)
		t.check(Rect2(8, 8, 1904, 1064).encloses(box), where + ": 화면 안에 있다 " + str(box))
		for r: Rect2 in c.focus_rects():
			t.check(not box.intersects(r), where + ": 볼 곳을 가리지 않는다 %s / %s" % [box, r])
		for r: Rect2 in c._heroes_hp() + [
			c._rect_of("enemy.hp"),
			c._rect_of("enemy.intent"),
			c._rect_of("end_turn"),
			c._rect_of("energy"),
		]:
			t.check(not box.intersects(r), where + ": 체력과 예고를 가리지 않는다 %s / %s" % [box, r])
		var body: RichTextLabel = guide.body
		t.check(
				body.get_content_height() <= body.size.y
						and body.get_content_width() <= body.size.x + 1.0,
				where + ": 글이 칸 안에 있다"
		)
		t.check(
				body.position.y + body.size.y <= guide._note.position.y, where + ": 글과 아랫줄이 겹치지 않는다"
		)
		t.check(
				_width_of(guide._note) + _width_of(guide._count) + 16.0 <= guide._note.size.x,
				where + ": 아랫줄이 한 줄에 들어간다"
		)
		t.check(
				_clear_text(body.get_parsed_text(), locale)
						and _clear_text(guide._note.text, locale),
				where + ": 번역이 있다 — " + body.get_parsed_text()
		)
	lm.set_locale("ko")
	await process_frame
	await process_frame
	await _measure_window_sizes(c)


# 화면은 늘 1920×1080 으로 그리고 창에 맞춰 늘인다. 짚는 자리는 창 크기와 상관없이 같아야 한다.
func _measure_window_sizes(c: Node) -> void:
	var before := root.size
	var spots: Dictionary = {}
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(3840, 2160)]:
		root.size = size
		await process_frame
		while c._camera_moving:
			await process_frame
		spots[size] = c.focus_rects()
		t.check(
				is_equal_approx(root.get_final_transform().get_scale().x, size.x / 1920.0),
				"창 크기 %s 가 적용된다" % size
		)
	root.size = before
	await process_frame
	var base: Array = spots[Vector2i(1920, 1080)]
	for size: Vector2i in spots:
		var same: bool = spots[size].size() == base.size()
		for i in base.size() if same else 0:
			# 숨 쉬는 동작만큼은 움직인다
			same = same and base[i].get_center().distance_to(spots[size][i].get_center()) < 24.0
		t.check(
				same,
				"%s %d단계 창 %s: 짚는 자리가 같다 %s / %s" % [
					c.lesson_id,
					c.index + 1,
					size,
					base,
					spots[size],
				]
		)


func _width_of(control: Control) -> float:
	return control.get_theme_font("font").get_string_size(
			control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")
	).x


func _measure_windows(id: String) -> void:
	for locale: String in t.LOCALES:
		lm.set_locale(locale)
		await process_frame
		var window: CanvasLayer = load(
				"res://scenes/tutorial/tutorial_result.gd"
		).open(root, id, Callable(), Callable())
		await process_frame
		var where := "결과 창 %s [%s]" % [id, locale]
		t.check(window.panel.size.y <= 1000.0, where + ": 화면 안에 있다 %d" % window.panel.size.y)
		for button: Button in [window.list_button, window.next_button]:
			t.check(
					_width_of(button) + 24.0 <= button.size.x,
					where + ": 단추 글이 들어간다 — " + button.text
			)
		for label: Label in window.panel.find_children("*", "Label", false, false):
			t.check(
					label.position.y + label.size.y <= window.next_button.position.y,
					where + ": 글과 단추가 겹치지 않는다"
			)
			t.check(
					label.autowrap_mode != TextServer.AUTOWRAP_OFF
							or _width_of(label) <= label.size.x,
					where + ": 제목이 들어간다 — " + label.text
			)
			t.check(_clear_text(label.text, locale), where + ": 번역이 있다 — " + label.text)
		window.queue_free()
		var popup: CanvasLayer = load("res://scenes/ui/confirm_popup.gd").open(
				root,
				tr("tutorial.defeat.message"),
				[tr("tutorial.exit"), Callable()],
				[tr("tutorial.defeat.retry"), Callable()]
		)
		await process_frame
		await process_frame
		t.check(
				popup._msg.get_line_count() * popup._msg.get_line_height() <= popup._msg.size.y,
				"패배 창 [%s]: 글이 들어간다" % locale
		)
		for button: Button in popup.find_children("*", "Button", true, false):
			t.check(
					_width_of(button) + 16.0 <= button.size.x,
					"패배 창 [%s]: 단추 글이 들어간다 — %s" % [locale, button.text]
			)
		popup.queue_free()
		await process_frame
	lm.set_locale("ko")


func _measure_select() -> void:
	for done: Array in [[], ["first_battle", "together", "myth"]]:
		root.get_node("ProgressManager").tutorial_completed = done.duplicate()
		for locale: String in t.LOCALES:
			lm.set_locale(locale)
			change_scene_to_file("res://scenes/tutorial/tutorial_select_scene.tscn")
			await create_timer(0.8).timeout
			for id: String in current_scene.lesson_buttons:
				var where := "선택 화면 %s [%s]" % [id, locale]
				var button: Button = current_scene.lesson_buttons[id]
				var labels: Array = button.find_children("*", "Label", false, false)
				t.check(
						labels.size() == (4 if id == "first_battle" or not done.is_empty() else 3),
						where + ": 글 개수 %d" % labels.size()
				)
				for label: Label in labels:
					t.check(_clear_text(label.text, locale), where + ": 번역이 있다 — " + label.text)
					if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
						t.check(
								_width_of(label) <= label.size.x,
								where + ": 한 줄에 들어간다 — " + label.text
						)
					else:
						t.check(
								label.get_line_count() * label.get_line_height() <= 104,
								where + ": 설명이 칸에 들어간다 — " + label.text
						)
