# 튜토리얼 레슨을 실제 전투 화면에서 끝까지 해 보는 도우미. test_tutorial_integration 과 run_tutorial_layout 이 함께 쓴다.
# 클릭과 마우스 올리기는 화면에 입력을 넣고, 카드는 전투 화면의 끌기 함수로 낸다.
extends RefCounted

const LOCALES := ["ko", "en", "fr", "it", "es", "ja", "el", "zh", "zh_TW", "ru", "pt", "pl", "de"]

var tree: SceneTree
var root: Window
var gm: Node
var bm: Node
var dm: Node
var passed := 0
var failed := 0
var seen_keys: Dictionary = {}  # 화면에 나온 말의 번역 키


func _init(of: SceneTree) -> void:
	tree = of
	root = of.root
	gm = root.get_node("GameManager")
	bm = root.get_node("BattleManager")
	dm = root.get_node("DeckManager")


func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: " + message)


func wait_for(done: Callable, label: String, seconds: float = 12.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	var ok: bool = done.call()
	check(ok, label)
	return ok


## 저장 파일이 격리된 폴더에 있을 때만 true
func isolated() -> bool:
	var dir := ProjectSettings.globalize_path(
			root.get_node("ProgressManager").PROGRESS_PATH
	).get_base_dir()
	return (
			dir.get_file().begins_with("STSL-tutorial-validation-")
			and dir == ProjectSettings.globalize_path(
					root.get_node("SaveManager").SAVE_PATH
			).get_base_dir()
	)


func at(scene_file: String) -> bool:
	var curtain: Control = root.get_node("SceneTransition")._overlay
	return (
			tree.current_scene != null
			and tree.current_scene.scene_file_path.ends_with(scene_file)
			and curtain.mouse_filter == Control.MOUSE_FILTER_IGNORE  # 막이 걷혀 클릭을 받는다
	)


func coach() -> Node:
	var scene := tree.current_scene
	if scene == null or not scene.scene_file_path.ends_with("battle_scene.tscn"):
		return null
	return scene.get("_tutorial")


func in_lesson(id: String) -> bool:
	var c := coach()
	return c != null and c.lesson_id == id and bm.is_player_turn and not c._over


func move(to: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = to
	e.global_position = to
	root.push_input(e, true)


func click(to: Vector2) -> void:
	move(to)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = to
		e.global_position = to
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e, true)


func press(button: Button) -> void:
	click(button.get_global_transform_with_canvas() * (button.size * 0.5))


func key_of(c: Node) -> String:
	var say: Variant = c.step()["say"]
	return say.call(c) if say is Callable else say


## 레슨을 끝까지 한다. style: good(권하는 순서) / bad(거꾸로) / idle(스스로 정하는 차례에 아무것도 안 하고 넘긴다)
## on_step 은 말이 나올 때마다 불린다. 결과 창이 뜨면 그 창을 돌려준다.
func play(id: String, style: String = "good", on_step: Callable = Callable()) -> CanvasLayer:
	var c := coach()
	var scene := tree.current_scene
	var visited: Dictionary = {}
	var last := ""
	var idled := 0
	var moved := Time.get_ticks_msec()
	while is_instance_valid(c) and not c._over:
		await tree.process_frame
		if not is_instance_valid(c) or c._over:
			break
		if Time.get_ticks_msec() - moved > 12000:
			check(false, "%s/%s 가 %d단계에서 멈췄다 (%s)" % [id, style, c.index + 1, c.mode()])
			return null
		if not c._shown or not c._is_calm() or not c.guide.is_showing():
			continue
		var now := "%d/%d/%d/%.0f" % [
			c.index,
			c.played.size(),
			bm.turn_count,
			minf(c._hovered, c.HOVER_TIME) * 10.0,
		]
		if now != last:
			moved = Time.get_ticks_msec()
		var first_look: bool = (
				last.get_slice("/", 0) != str(c.index)
				or last.get_slice("/", 2) != str(bm.turn_count)
		)
		last = now
		if first_look:
			visited[c.index] = true
			seen_keys[key_of(c)] = true
			if on_step.is_valid():
				await on_step.call(c)
			continue
		match c.mode():
			"read":
				if c.guide._shown_for > 0.4:
					click(Vector2(960, 780))
			"hover":
				var spot: Vector2 = c.focus_rects()[0].get_center()
				if c._hovered < c.HOVER_TIME:
					move(spot)
				elif c.guide._shown_for > 0.4:
					click(spot)
					move(Vector2(960, 700))
			"end_turn":
				click(c.focus_rects()[0].get_center())
				move(Vector2(960, 700))
			_:
				var hand: Array = dm.get_hand(bm.get_current_hero_id()).filter(
						func(card: Resource) -> bool: return c.can_play(card)
				)
				if style == "bad":
					hand.reverse()
				var rest: bool = style == "idle" and c.is_free() and idled < 4
				if hand.is_empty() or rest:
					if c.is_free():
						idled += 1
						scene._on_end_turn_pressed()
					continue
				drag(scene, hand[0])
	check(
			visited.size() == c.steps.size(),
			"%s/%s: 모든 단계를 지난다 (%d / %d)" % [id, style, visited.size(), c.steps.size()]
	)
	if not await wait_for(
			func() -> bool: return result_window() != null, "%s/%s: 결과 창이 뜬다" % [id, style]
	):
		return null
	return result_window()


func drag(scene: Node, card: Resource) -> void:
	scene.drag.on_drag_started(card, Vector2(960, 700))
	if scene.drag.card != card:
		check(false, "쓸 수 있는 카드를 집지 못했다: " + card.card_name)
		return
	var to := Vector2(960, 560)
	if scene.drag.CardTargeting.target_type(card, scene.board) == "enemy":
		to = (
				scene._enemy_nodes[0]["panel"].get_global_transform_with_canvas()
				* (scene._enemy_nodes[0]["panel"].size * 0.5)
		)
	scene.drag.drop(to)


func result_window() -> CanvasLayer:
	var c := coach()
	if c == null:
		return null
	for child in c.get_children():
		if child is CanvasLayer and child.get("next_button") != null:
			return child
	return null


## 소리와 화면을 정리하고 끝낸다.
func finish(title: String) -> void:
	print("=== %s: %d passed, %d failed ===" % [title, passed, failed])
	bm.is_battle_active = false
	if tree.current_scene:
		tree.current_scene.queue_free()
	await tree.process_frame
	for child in root.get_node("AudioManager").get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
		elif child is Timer:
			child.stop()
	await tree.create_timer(0.1, true, false, true).timeout
	await tree.process_frame
	tree.quit(1 if failed else 0)
