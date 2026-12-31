extends SceneTree
# 데모 영상용 장면. IN 표시와 카드를 놓는 순간(DROP)에 맞춰 잘라 쓴다(edit.py). 글은 편집에서 얹는다.
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	d.mark("IN " + name)


func out() -> void:
	d.mark("OUT")


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(14):
		return
	d.captions = false
	d.clean = true
	d.show_cursor(false)
	root.get_node("GameSettings").hero_zoom_enabled = false  # 셋과 적이 한 화면에 보이게
	d.pm.run_count = 1
	var deck := {
		"napoleon": ["정찰", "맞서는 일격", "맞서는 일격", "버텨 내기", "버텨 내기", "경기병 돌격", "일기당천", "카운터"],
		"cleopatra": ["독침", "독의 향연", "유혹", "버텨 내기", "맞서는 일격"],
	}
	d.party(deck)
	d.gm.practice_run = false
	d.gm.add_gold(300)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1
	d.show_cursor(true)
	# 지도: 위에서 내려와 갈 곳을 누른다
	await d.go("res://scenes/map/map_scene.tscn")
	await d.wait(0.5)
	var sc: ScrollContainer = d.scene()._map_scroll
	var low: int = sc.scroll_vertical
	sc.scroll_vertical = 0
	var node: Control = d.scene()._node_buttons[d.gm.available_node_ids[0]]
	await d.move(Vector2(1180, 700))
	shot("map")
	create_tween().tween_property(sc, "scroll_vertical", low, 1.3).set_trans(Tween.TRANS_SINE)
	await d.wait(1.35)
	await d.move(d.rect(node).get_center(), 0.35)
	await d.wait(1.2)
	out()
	# 이벤트
	var pool: Dictionary = {}
	for file in DirAccess.get_files_at("res://resources/events"):
		if file.begins_with("events_") and file.ends_with(".gd"):
			for e in load("res://resources/events/" + file).build_pool():
				pool[e.event_name.get_slice(".", 2)] = e
	for id in ["oni_shogi", "hades_contract", "anubis_judgment"]:
		d.gm.pending_event = pool[id]
		await d.go("res://scenes/event/event_scene.tscn")
		await d.move(Vector2(1100, 800), 0.2)
		await d.wait(0.4)
		shot(id)
		await d.wait(0.9)
		await d.move(Vector2(620, 900), 0.5)
		await d.wait(1.6)
		out()
	# 상점: 유물과 카드를 산다
	await d.go("res://scenes/shop/shop_scene.tscn")
	var buys: Array = d.scene().find_children("*", "Button", true, false).filter(
			func(b: Button) -> bool: return b.is_visible_in_tree() and b.text == root.tr(
					"ui.shop.btn_buy_simple"
			)
	)
	await d.move(d.rect(buys[1]).get_center() + Vector2(0, -160), 0.2)
	await d.wait(0.4)
	shot("shop")
	for i in [2, 3]:
		await d.move(d.rect(buys[i]).get_center() + Vector2(0, -160), 0.25)
		await d.wait(0.35)
	await d.press(buys[3])
	await d.wait(1.6)
	out()
	# 전투 보상과 동료
	d.party(
			{
				"napoleon": ["맞서는 일격", "버텨 내기", "맞서는 일격", "버텨 내기", "경기병 돌격", "정찰"],
				"cleopatra": ["독침", "버텨 내기", "맞서는 일격", "독의 향연"],
			}
	)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1
	for h in ["joan_of_arc", "genghis_khan", "musashi"]:
		d.pm.unlock_hero(h)
	d.gm.request_scene("res://scenes/hero_select/hero_select_scene.tscn")
	await d.wait_for(d.in_scene.bind("hero_select_scene.tscn"), "영입")
	await d.wait(0.5)
	shot("recruit")
	for spot in [
		Vector2(618, 460),
		Vector2(951, 460),
		Vector2(1284, 460),
		Vector2(1284, 840),
		Vector2(951, 840),
		Vector2(618, 840),
	]:
		await d.move(spot, 0.18)
		await d.wait(0.2)
	await d.wait(1.0)
	out()
	d.finish()
