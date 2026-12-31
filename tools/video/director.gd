# 영상 촬영 도우미 — 실제 게임 화면을 가짜 마우스로 조작하고 자막을 얹는다.
# 촬영은 tools/video/record.sh 로만 한다(저장 폴더 격리, 60fps 고정, 배경 음악은 끄고 나중에 입힌다).
# 기다림은 모두 프레임 수로 센다. 처치 장면의 슬로 모션과 촬영 속도에 흔들리지 않는다.
extends RefCounted

const FPS := 60.0
const SCREEN := Vector2(1920, 1080)
const HeroRegistryRes := preload("res://resources/heroes/hero_registry.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")

var tree: SceneTree
var root: Window
var gm: Node
var bm: Node
var dm: Node
var tm: Node
var pm: Node
var captions := true
var frame := 0
var at := Vector2(1300, 760)  # 가짜 마우스 자리
var dragging := false
var problems := 0
var covered := 0  # 창이 덮여 직접 그린 프레임 수
var quiet := false  # 데모 영상: 마우스를 끝까지 숨긴다
var clean := false  # 데모 영상: 카드를 집을 때 뜨는 계산 상자를 숨긴다
var _layer: CanvasLayer
var _cursor: Sprite2D
var _box: Panel
var _text: RichTextLabel
var _tag: Label
var _card: Control
var _until := 0

## 다음 전투를 시작할 때 적의 체력. {번호: 체력} 또는 {번호: "phase:0"} (그 단계로 넘어가기 직전).
## 싸우다 말고 hp() 로 깎으면 맞지도 않았는데 줄어든 것처럼 보인다.
var start_hp := {}


func _init(of: SceneTree) -> void:
	tree = of
	root = of.root
	gm = root.get_node("GameManager")
	bm = root.get_node("BattleManager")
	dm = root.get_node("DeckManager")
	tm = root.get_node("TeamManager")
	pm = root.get_node("ProgressManager")


## 저장 폴더가 임시 폴더가 아니면 촬영하지 않는다.
func start(seed_value: int = 7) -> bool:
	if not OS.get_user_data_dir().begins_with("/private/tmp/"):
		printerr("저장 폴더가 격리되지 않았다: " + OS.get_user_data_dir())
		tree.quit(2)
		return false
	seed(seed_value)
	captions = OS.get_environment("STSL_VIDEO_CAPTIONS") != "0"
	root.get_node("LocaleManager").set_locale("ko")
	for child in root.get_node("DebugManager").get_children():
		if child is CanvasLayer:
			child.visible = false
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	_build()
	tree.process_frame.connect(_tick)
	return true


func finish() -> void:
	mark("END")
	print("덮인 프레임 %d/%d" % [covered, frame])
	print("촬영 끝: %.1f초, 문제 %d" % [frame / FPS, problems])
	tree.quit(1 if problems else 0)


func problem(text: String) -> void:
	problems += 1
	printerr("문제: %s (%.1f초)" % [text, frame / FPS])


func mark(text: String) -> void:
	print("MARK %.2f %s" % [frame / FPS, text])


# ── 기다리기 ──

func wait(seconds: float) -> void:
	for i in int(round(seconds * FPS)):
		await tree.process_frame


func wait_for(done: Callable, label: String, seconds: float = 15.0) -> bool:
	for i in int(seconds * FPS):
		if done.call():
			return true
		await tree.process_frame
	problem("기다리다 끝남: " + label)
	return false


func in_scene(file: String) -> bool:
	return tree.current_scene != null and tree.current_scene.scene_file_path.ends_with(file) \
		and root.get_node("SceneTransition")._overlay.modulate.a < 0.02


func go(path: String, file: String = "") -> void:
	root.get_node("SceneTransition").go(path)
	await wait(0.3)
	await wait_for(in_scene.bind(file if file != "" else path.get_file()), path)
	await title_off()  # 제목 카드는 다음 화면이 준비되면 걷힌다


# ── 화면에 얹는 것 ──

func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	root.add_child(_layer)
	_box = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(SacredPalette.INK_1000, 0.94)
	sb.border_color = SacredPalette.BRASS_500
	sb.set_border_width_all(2)
	_box.add_theme_stylebox_override("panel", sb)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	_layer.add_child(_box)
	_tag = Label.new()
	_tag.add_theme_font_size_override("font_size", 18)
	_tag.add_theme_color_override("font_color", SacredPalette.BRASS_300)
	_tag.position = Vector2(24, 19)
	_box.add_child(_tag)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text.add_theme_font_size_override("normal_font_size", 28)
	_text.add_theme_color_override("default_color", SacredPalette.BONE_100)
	_text.add_theme_constant_override("line_separation", 4)
	_box.add_child(_text)
	_cursor = Sprite2D.new()
	_cursor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cursor.centered = false
	_layer.add_child(_cursor)
	_cursor.texture = load("res://assets/pixel/ui/cursors/default_64.png")


func _tick() -> void:
	frame += 1
	# 다른 창이 녹화 창을 덮으면 macOS 가 그리기를 멈춰 영상이 얼어붙는다. 그때는 직접 그린다.
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
		covered += 1
		RenderingServer.force_draw(false, 1.0 / FPS)
	_cursor.position = at.round()
	if clean and scene() != null and scene().get("readout") != null:
		scene().readout.modulate.a = 0.0
	var shape := "default"
	if dragging:
		shape = "grabbing"
	else:
		var under := root.gui_get_hovered_control()
		if under != null and under.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND:
			shape = "pointer"
	_cursor.texture = load("res://assets/pixel/ui/cursors/%s_64.png" % shape)
	# 게임의 설명 풍선은 진짜 마우스 자리에 뜬다. 가짜 마우스 옆으로 옮긴다.
	var theme := root.get_node("SacredTheme")
	if theme._gt_panel != null and is_instance_valid(theme._gt_panel) and theme._gt_panel.visible:
		var p := at + Vector2(24, 40)
		theme._gt_panel.position = Vector2(
				clampf(p.x, 8, 1912 - theme._gt_panel.size.x),
				clampf(p.y, 8, 1072 - theme._gt_panel.size.y)
		)


func show_cursor(on: bool) -> void:
	_cursor.visible = on and not quiet


## 자막. *별표* 안은 강조색. pos: top(전투) / bottom(메뉴) / Vector2(상자 왼쪽 위). 상자는 글 길이에 맞춘다. 기다리지 않는다.
func cap(text: String, tag: String = "", pos: Variant = "top", width: float = 960.0) -> void:
	mark("CAP " + text)
	if not captions:
		return
	var font: Font = _text.get_theme_font("normal_font")
	# 전투 자막은 왼쪽 위에 붙인다. 가운데에 두면 카메라가 움직일 때 적의 이름과 행동 예고를 가린다.
	var edge := 64.0 if gm.relics.is_empty() else 190.0
	if pos is String and pos == "top":
		width = minf(
				width,
				(860.0 if bm.is_battle_active and bm.get_enemy_count() >= 3 else 1040.0) - edge
		)
	var px := 28
	_tag.text = tag
	_tag.visible = tag != ""
	var left := 24.0
	if tag != "":
		left += _tag.get_theme_font("font").get_string_size(
				tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 18
		).x + 22.0
	var wrapped := LabelUtils.keep_words(text, font, px, width - left - 28.0)
	var wide := 0.0
	for line in wrapped.replace("*", "").split("\n"):
		wide = maxf(wide, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var parts := wrapped.split("*")
	var rich := ""
	for i in parts.size():
		rich += (
				parts[i]
				if i % 2 == 0
				else "[color=#%s]%s[/color]" % [SacredPalette.BRASS_300.to_html(false), parts[i]]
		)
	_text.position = Vector2(left, 13)
	_text.size = Vector2(wide + 12.0, 10)
	_text.text = rich
	_box.visible = true
	_box.modulate.a = 0.0
	await tree.process_frame
	_text.size.y = _text.get_content_height()
	var size := Vector2(ceilf(left + wide + 28.0), 26.0 + _text.get_content_height())
	_box.size = size
	if pos is Vector2:
		_box.position = pos
	elif pos == "bottom":
		_box.position = Vector2((SCREEN.x - size.x) / 2, SCREEN.y - size.y - 36).round()
	else:
		_box.position = Vector2(edge, 64)
	_box.create_tween().tween_property(_box, "modulate:a", 1.0, 0.15)
	_until = frame + int((1.3 + text.length() * 0.075) * FPS)


func cap_off() -> void:
	_box.visible = false


## 지금 자막을 다 읽을 때까지 기다린다. 그동안 한 일의 시간은 뺀다.
func read(extra: float = 0.0) -> void:
	while captions and frame < _until:
		await tree.process_frame
	await wait(extra)


func say(text: String, tag: String = "", pos: Variant = "top", width: float = 960.0) -> void:
	await cap(text, tag, pos, width)
	await read()


## 장 제목 카드
func title(number: String, name: String, line: String, seconds: float = 2.6) -> void:
	mark("TITLE " + name)
	cap_off()
	show_cursor(false)
	_card = Control.new()
	_layer.add_child(_card)
	var bg := ColorRect.new()
	bg.color = SacredPalette.INK_1000
	bg.size = SCREEN
	_card.add_child(bg)
	for row in [
		[number, 30, SacredPalette.BRASS_300, 400.0],
		[name, 84, SacredPalette.BONE_100, 455.0],
		[line, 30, SacredPalette.FG_2, 600.0],
	]:
		var l := Label.new()
		l.text = row[0]
		l.add_theme_font_size_override("font_size", row[1])
		l.add_theme_color_override("font_color", row[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(0, row[3])
		l.size = Vector2(1920, 100)
		_card.add_child(l)
		if row[1] == 84:
			# 굵은 글꼴은 "통"이 "동"으로 읽힌다. 획이 가는 글꼴을 한 점(6px) 밀어 겹쳐 굵게 한다.
			# 라벨의 글꼴은 SacredTheme 이 도트 글꼴로 다시 입히므로 직접 그린다.
			l.text = ""
			var face: Font = load("res://assets/pixel/fonts/Galmuri14.woff")
			l.draw.connect(func() -> void:
				for x in [-3.0, 3.0]:
					l.draw_string(
							face,
							Vector2(x, 92),
							row[0],
							HORIZONTAL_ALIGNMENT_CENTER,
							1920,
							90,
							row[2]
					))
	for x in [660.0, 1000.0]:
		var rule := ColorRect.new()
		rule.color = SacredPalette.BRASS_500
		rule.position = Vector2(x, 575)
		rule.size = Vector2(260, 2)
		_card.add_child(rule)
	await wait(seconds)


func title_off() -> void:
	if _card == null:
		return
	var card_now := _card
	_card = null  # 두 곳에서 불러도 한 번만 걷는다
	var tw := card_now.create_tween()
	tw.tween_property(card_now, "modulate:a", 0.0, 0.3)
	await wait(0.35)
	card_now.queue_free()
	show_cursor(true)


# ── 마우스 ──

func _push_motion(from: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.relative = at - from
	root.push_input(e, true)


func move(to: Vector2, seconds: float = -1.0) -> void:
	var from := at
	if seconds < 0.0:
		seconds = clampf(from.distance_to(to) / 1700.0, 0.2, 0.75)
	var n := maxi(1, int(seconds * FPS))
	for i in n:
		var k := float(i + 1) / n
		k = k * k * (3.0 - 2.0 * k)
		var before := at
		at = from.lerp(to, k)
		_push_motion(before)
		await tree.process_frame


func click(to: Vector2) -> void:
	await move(to)
	await wait(0.12)
	var ring := _ring()
	ring.visible = not quiet
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.pressed = down
		root.push_input(e, true)
		await wait(0.06)
	ring.queue_free()


func _ring() -> Line2D:
	var ring := Line2D.new()
	ring.closed = true
	ring.width = 4
	ring.default_color = SacredPalette.BRASS_300
	for i in 24:
		ring.add_point(Vector2.from_angle(TAU * i / 24.0) * 26.0)
	ring.position = at
	_layer.add_child(ring)
	return ring


func wheel(steps: int, to: Vector2 = Vector2(-1, -1)) -> void:
	if to.x >= 0:
		await move(to)
	for i in absi(steps):
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.position = at
			e.global_position = at
			e.button_index = MOUSE_BUTTON_WHEEL_DOWN if steps > 0 else MOUSE_BUTTON_WHEEL_UP
			e.pressed = down
			root.push_input(e, true)
		await wait(0.08)


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e, true)
		await tree.process_frame


func rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


func hover(c: Control, offset: Vector2 = Vector2.ZERO) -> void:
	if c == null or not is_instance_valid(c):
		problem("가리킬 것이 없다")
		return
	await move(rect(c).get_center() + offset)


func press(c: Control, offset: Vector2 = Vector2.ZERO) -> void:
	if c == null or not is_instance_valid(c):
		problem("누를 것이 없다")
		return
	await click(rect(c).get_center() + offset)


## 보이는 단추를 글자로 찾는다 (단추 안의 Label 글자도 본다)
func button(text: String, under: Node = null) -> Control:
	for b: Node in (under if under != null else root).find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree():
			continue
		if b.get("text") != null and text in b.text:
			return b
		for l: Label in b.find_children("*", "Label", true, false):
			if text in l.text:
				return b
	problem("단추를 찾지 못함: " + text)
	return null


# ── 전투 ──

func scene() -> Node:
	return tree.current_scene


func card(hero: String, name: String, upgraded: bool = false) -> Resource:
	for c: Resource in CardCatalog.get_all_cards():
		if c.owner_id == hero and root.tr(c.card_name) == name:
			var copy: Resource = c.duplicate(true)
			if upgraded:
				gm.upgrade_card(copy)
			return copy
	problem("카드가 없다: %s/%s" % [hero, name])
	return null


func relic(name: String) -> Resource:
	for r: Resource in RelicCatalog.get_all_relics():
		if root.tr(r.relic_name) == name or r.relic_name == "relic.%s.name" % name:
			return r
	problem("유물이 없다: " + name)
	return null


## party: {"napoleon": ["정찰", …]} — 적은 순서대로 뽑힌다(첫 차례 4장).
func party(heroes: Dictionary, chapter: int = 1, act: int = 1, myth: String = "greek") -> void:
	gm.start_run(heroes.keys()[0], chapter, true)
	gm.current_act = act
	gm.act_mythologies = [myth, myth, myth] as Array[String]
	dm.clear()
	for id: String in heroes:
		if not tm.has_hero(id):
			tm.add_hero(HeroRegistryRes.make_hero(id))
		for n: String in heroes[id]:
			var c := card(id, n.trim_suffix("+"), n.ends_with("+"))
			if c != null:
				dm.add_card_to_deck(c)


## "greek.satyr" 같은 이름으로 적을 만든다. 일반 → 1·2·3막 순서로 찾는다.
func foe(id: String) -> Resource:
	var myth := id.get_slice(".", 0)
	var fn := id.get_slice(".", 1)
	var reg: Dictionary = EnemyFactory.MYTHOLOGIES[myth]
	var act := int(id.get_slice(".", 2)) if id.get_slice_count(".") > 2 else 0
	var files: Array = [reg["normals"]] + reg["acts"]
	if act > 0:
		files = [reg["acts"][act - 1]]
	for file in files:
		if file != null and file.has_method(fn):
			var e: Resource = file.call(fn, EnemyFactory.placeholder_scene())
			if file != reg["normals"] and file.boss() != fn:
				e.grade = preload("res://resources/enemy_resource.gd").Grade.ELITE
			return e
	problem("적이 없다: " + id)
	return null


func fight(heroes: Dictionary, foes: Array, floor_num: int = 2) -> void:
	gm.current_floor = floor_num
	gm.pending_enemies = foes.map(func(f: Variant) -> Resource: return foe(f) if f is String else f)
	bm.battle_started.connect(_stack.bind(heroes), CONNECT_ONE_SHOT)
	await go("res://scenes/battle/battle_scene.tscn")
	await my_turn()


func _stack(heroes: Dictionary) -> void:
	for id: String in heroes:
		stack(id, heroes[id])
	for i: int in start_hp:
		var v: Variant = start_hp[i]
		bm._enemy_hp[i] = _before_phase(i, int(v.get_slice(":", 1))) if v is String else int(v)
	start_hp = {}


func _before_phase(i: int, phase: int) -> int:
	return ceili(bm.get_enemy(i).max_hp * bm.get_enemy(i).phase_thresholds[phase]) + 1


## 다음에 뽑을 카드를 정한다
func stack(id: String, names: Array) -> void:
	var pile: Array = dm._heroes[id]["draw"] + dm._heroes[id]["discard"]
	var top: Array = []
	for n: String in names:
		for c: Resource in pile:
			if root.tr(c.card_name).trim_suffix("+") == n.trim_suffix("+"):
				pile.erase(c)
				top.push_front(c)
				break
	dm._heroes[id]["draw"] = pile + top
	dm._heroes[id]["discard"] = []


func cam_still() -> bool:
	var s := scene()
	return (
			s.get("camera") == null
			or s.camera.move_tween == null
			or not s.camera.move_tween.is_running()
	)


func calm() -> bool:
	return bm.is_battle_active and bm.is_player_turn and scene().drag.card == null \
		and not bm.tutorial_effect_pending and cam_still()


func my_turn(id: String = "") -> bool:
	return await wait_for(func() -> bool:
		return not bm.is_battle_active or (calm() and (id == "" or bm.get_current_hero_id() == id) \
			and not scene()._card_buttons.is_empty()), "내 차례 " + id, 40.0)


func hero_now() -> String:
	return bm.get_current_hero_id()


func hand_card(name: String) -> Control:
	for b: Control in scene()._card_buttons:
		if (
				is_instance_valid(b)
				and not b.is_queued_for_deletion()
				and root.tr(b.get_meta("_card_res").card_name).trim_suffix("+") == name
		):
			return b
	return null


func enemy_spot(i: int) -> Vector2:
	return rect(scene()._enemy_nodes[i]["panel"]).get_center()


func hero_spot(id: String) -> Vector2:
	for e: Dictionary in scene()._hero_nodes:
		if e["hero_id"] == id:
			return rect(e["panel"]).get_center()
	return Vector2(600, 500)


## 손패의 카드를 집어 끌어다 놓는다. to: 적 번호(int) / 영웅 id / null(가운데)
func play(name: String, to: Variant = 0, settle: float = 1.1, hold: float = 0.0) -> bool:
	if not bm.is_battle_active:
		return false
	var node := hand_card(name)
	if node == null:
		problem(
				"손에 없는 카드: %s (손패 %s)" % [
					name,
					dm.get_hand(hero_now()).map(
							func(c: Resource) -> String: return root.tr(c.card_name)
					),
				]
		)
		return false
	var res: Resource = node.get_meta("_card_res")
	var s := scene()
	await hover(node, Vector2(0, -20))
	await wait(0.22 + hold)
	dragging = true
	s.drag.on_drag_started(res, at)
	if s.drag.card != res:
		dragging = false
		problem("집지 못한 카드: " + name)
		return false
	await wait(0.1)
	if to == null and s.drag.CardTargeting.target_type(res, s.board) == "ally":
		to = hero_now()
	var goal := Vector2(960, 520)
	if to is int and s.drag.CardTargeting.target_type(res, s.board) in ["enemy", "enemy_ally"]:
		goal = Vector2.INF
	elif to is String:
		goal = Vector2.ZERO
	var from := at
	for i in 32:
		var end := goal
		if goal == Vector2.INF:
			end = enemy_spot(to)
		elif goal == Vector2.ZERO:
			end = hero_spot(to)
		var k := (i + 1) / 32.0
		var before := at
		at = from.lerp(end, k * k * (3.0 - 2.0 * k))
		_push_motion(before)
		s.drag.on_drag_moved(res, at)
		await tree.process_frame
	await wait(0.18 + hold)
	mark("DROP " + name)
	s.drag.on_drag_released(res, at)
	dragging = false
	await wait(settle)
	await wait_for(
			func() -> bool: return not bm.is_battle_active or not bm.tutorial_effect_pending,
			"카드 효과"
	)
	if bm.is_battle_active and res in dm.get_hand(hero_now()):
		problem(
				"카드가 나가지 않았다: %s (알림 %s, 상태 %s, 종류 %s)" % [
					name,
					scene().banner.message.text,
					bm._hero_status.get(hero_now()),
					scene().drag.CardTargeting.target_type(res, scene().board),
				]
		)
		return false
	mark("PLAYED " + name)
	return true


func end_turn() -> void:
	if not bm.is_battle_active:
		return
	var before := hero_now()
	await press(scene().end_turn_btn)
	for i in 180:  # 차례가 정말 넘어갈 때까지
		if not bm.is_battle_active or not bm.is_player_turn or hero_now() != before:
			break
		await tree.process_frame
	await wait(0.3)


func hp(i: int, value: int) -> void:
	bm._enemy_hp[i] = value
	scene().panels.update_enemy(i)


## 결정타가 막히지 않게 결계와 방어도를 걷어 둔다
func open_guard(i: int = 0) -> void:
	bm._enemy_block[i] = 0
	var ward: Dictionary = bm.mech_state(i, "sig_japanese")
	if ward.has("ward"):
		ward["ward"] = 0
		ward["cd"] = 1
	scene().panels.update_enemy(i)


func hero_hp(id: String, value: int) -> void:
	tm._hero_hp[id] = value
	scene().panels.update_hero(id)


## 영웅마다 차례별로 할 일을 적어 두고 싸운다.
## plan = {"napoleon": [[할 일…], [둘째 차례…]]}. 할 일: ["카드", 대상] / "자막" / Callable. 계획이 끝난 영웅은 차례만 넘긴다.
func battle(plan: Dictionary, tag: String, turns: int = 99) -> void:
	var used := {}
	while turns > 0 and bm.is_battle_active:
		await my_turn()
		if not bm.is_battle_active:
			problem("할 일이 남았는데 전투가 끝났다")
			return
		var id := hero_now()
		var n: int = used.get(id, 0)
		used[id] = n + 1
		var todo: Array = plan[id][n] if plan.has(id) and n < plan[id].size() else []
		for item: Variant in todo:
			if item is String:
				await read()
				await cap(item, tag)
			elif item is Callable:
				await item.call()
			else:
				await play(
						item[0],
						item[1] if item.size() > 1 else 0,
						item[2] if item.size() > 2 else 0.9
				)
			if not bm.is_battle_active:
				return
		var left := false
		for h: String in plan:
			left = left or used.get(h, 0) < plan[h].size()
		if not left:
			await read(0.3)
			return
		turns -= 1
		await end_turn()


## 새 파티와 새 적으로 바로 넘어간다. act 는 막, floor_num 은 층.
func cut(
		heroes: Dictionary,
		foes: Array,
		myth: String,
		act: int = 1,
		chapter: int = 1,
		floor_num: int = 6
) -> void:
	cap_off()
	party(heroes, chapter, act, myth)
	await fight(heroes, foes, floor_num)


## 적의 다음 행동을 고른다
func intent(i: int, index: int) -> void:
	bm._enemy_intent_index[i] = index
	scene().panels.update_enemy(i)


## 특별한 규칙 표시(장치 칩)에 마우스를 올려 게임의 설명을 띄운다
## 신화 규칙 표시가 앞에 오므로 마지막 칩이 그 몬스터만의 규칙이다
func tip(i: int, seconds: float = 2.6) -> void:
	await wait_for(cam_still, "카메라")
	await wait(0.2)
	var last: Control = null
	for box: String in ["status_box", "intent_box"]:
		var node: Node = scene()._enemy_nodes[i][box]
		for c: Node in node.find_children("*", "HBoxContainer", true, false):
			if c.has_meta("mech_readout") and c.is_visible_in_tree():
				last = c
	if last != null:
		await hover(last)
		await wait(seconds)
		return
	problem("장치 표시가 없다: 적 %d" % i)


func sig_tip(i: int, seconds: float = 2.8) -> void:
	await hover(scene()._enemy_nodes[i]["sig_icon"])
	await wait(seconds)


## 보스: 등장 → 자막 → 체력을 문턱까지 낮추고 한 대 → 모습이 바뀐다
func boss(
		id: String,
		act: int,
		chapter: int,
		text: String,
		phases: int = 1,
		plan: Callable = Callable()
) -> void:
	var team := {
		"napoleon": ["맞서는 일격", "일기당천", "맞서는 일격", "경기병 돌격", "맞서는 일격", "맞서는 일격", "일기당천", "맞서는 일격"],
		"joan_of_arc": ["신성 화살", "맞서는 일격", "맞서는 일격", "신성 강타", "맞서는 일격", "맞서는 일격"],
	}
	start_hp = {0: "phase:0"}
	await cut(team, [id], id.get_slice(".", 0), act, chapter, 14)
	for h in tm.heroes:
		tm._hero_hp[h.hero_id] = h.max_hp
	await cap(text, root.tr(bm.get_enemy(0).enemy_name))
	if plan.is_valid():
		await plan.call()
	await read()
	var limits: Array = bm.get_enemy(0).phase_thresholds
	for p in mini(phases, limits.size()):
		await my_turn()
		if not bm.is_battle_active:
			return
		var me := hero_now()
		open_guard()
		hp(0, _before_phase(0, p))
		var hit := ""
		for n: String in ["맞서는 일격", "신성 화살", "일기당천", "경기병 돌격", "신성 강타"]:
			if hand_card(n) != null and dm.can_play(hand_card(n).get_meta("_card_res")):
				hit = n
				break
		if hit == "":
			problem("보스를 칠 카드가 없다: " + me)
			return
		await play(hit, 0, 1.2)
		if bm._enemy_phase[0] <= p:
			problem("모습이 바뀌지 않았다: " + id)
		if p + 1 < mini(phases, limits.size()):
			hp(0, _before_phase(0, p + 1))  # 모습이 바뀌는 빛에 가려진 동안
		await wait(2.8)
