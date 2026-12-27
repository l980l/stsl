extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(12): return
	var t := "보상과 동료"
	var na := {"napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드", "경기병 돌격", "정찰"]}
	await d.title("성장", "보상", "이길 때마다 덱이 강해지고 동료가 늘어납니다")
	d.party(na)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1
	var types: Dictionary = load("res://resources/map_node_resource.gd").RoomType
	for n in d.gm.run_map:
		if n.room_type == types.ELITE:
			d.gm.current_node_id = n.node_id
			break
	await d.fight(na, ["greek.minotaur"], 6)
	d.hp(0, 5)
	await d.cap("엘리트를 이기면 카드를 두 장 고릅니다.", t)
	await d.read()
	d.cap_off()
	await d.play("스트라이크", 0, 1.0)
	await d.wait_for(d.in_scene.bind("card_pick_scene.tscn"), "보상")
	await d.wait(0.5)
	await d.cap("나온 카드 중에서 *덱에 넣을 카드*를 고릅니다. 원하는 카드가 없으면 건너뛸 수 있습니다.", t, Vector2(40, 440), 480)
	var cells: Array = d.scene()._cell_base_rects
	for r in cells:
		await d.move(r.get_center() + Vector2(0, -40))
		await d.wait(1.1)
	await d.read()
	d.cap_off()
	var takes: Array = d.scene().find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text == root.tr("ui.reward.btn_take"))
	await d.press(takes[0])
	await d.wait(0.9)
	await d.press(takes[1])
	await d.wait_for(d.in_scene.bind("hero_select_scene.tscn"), "영입")
	await d.wait(0.5)
	await d.cap("1막의 첫 엘리트와 1막 보스를 이기면 *새 영웅이 합류*합니다. 최대 세 명까지 함께합니다.", "", Vector2(1490, 420), 400)
	for spot in [Vector2(618, 370), Vector2(951, 370), Vector2(1284, 370)]:
		await d.move(spot)
		await d.wait(0.9)
	await d.read()
	d.cap_off()
	await d.press(d.button("불패의 통제사"))
	await d.wait_for(d.in_scene.bind("map_scene.tscn"), "지도")
	await d.wait(0.5)
	await d.cap("새 영웅은 *자기 덱*을 가지고 들어옵니다.", t, Vector2(210, 170), 700)
	await d.move(Vector2(1730, 620))
	await d.read()
	await d.wait(0.6)
	d.finish()
