extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(11): return
	d.pm.run_count = 1
	d.party({"napoleon": ["정찰", "스트라이크", "스트라이크", "디펜드", "디펜드", "경기병 돌격", "일기당천", "카운터"], "cleopatra": ["독침", "독의 향연", "유혹", "디펜드", "스트라이크"]})
	d.gm.practice_run = false
	d.gm.add_gold(80)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1
	for r in ["war_drum", "burning_blood", "ancient_shield"]: d.gm.add_relic(d.relic(r))
	await d.go("res://scenes/map/map_scene.tscn")
	await d.cap("막마다 *15층짜리 지도*가 새로 만들어집니다. 갈림길에서 어디로 갈지 고릅니다.", "지도", Vector2(60, 170), 640)
	await d.wheel(-14, Vector2(1180, 620))
	await d.wait(1.0)
	await d.wheel(16)
	await d.read()
	var kinds := {"전투": "이기면 카드와 금화를 얻습니다.", "엘리트": "엘리트. 강하지만 카드를 두 장 고릅니다. 1막의 첫 엘리트를 이기면 동료가 들어옵니다.", "이벤트": "이벤트. 무엇이 나올지 모릅니다.", "상점": "상점. 카드와 렐릭을 사고, 카드를 강화하거나 지웁니다.", "휴식": "휴식. 회복하거나 카드를 강화합니다. 1막에서 오래 혼자라면 동료를 맞을 수도 있습니다.", "보스": "보스. 맨 위층에서 기다립니다."}
	var types := [0, 1, 2, 4, 3, 5]
	var enumv: Dictionary = load("res://resources/map_node_resource.gd").RoomType
	var order := [["BATTLE", "전투"], ["ELITE", "엘리트"], ["EVENT", "이벤트"], ["SHOP", "상점"], ["REST", "휴식"], ["BOSS", "보스"]]
	for o in order:
		var pick: Control = null
		d.cap_off()
		for id in d.scene()._node_buttons:
			if d.gm.run_map[id].room_type == enumv[o[0]]:
				pick = d.scene()._node_buttons[id]
				if d.rect(pick).get_center().x > 940: break
		if pick == null:
			continue
		var sc: ScrollContainer = d.scene()._map_scroll
		var goal: float = clampf(sc.scroll_vertical + d.rect(pick).get_center().y - 620.0, 0.0, 99999.0)
		create_tween().tween_property(sc, "scroll_vertical", int(goal), 0.5)
		await d.wait(0.55)
		await d.hover(pick)
		await d.cap("*" + o[1] + "*. " + kinds[o[1]].trim_prefix(o[1] + ". "), "지도", Vector2(60, 170), 640)
		await d.read()
	d.scene()._map_scroll.scroll_vertical = 99999
	await d.cap("왼쪽 카드 그림을 누르면 *지금 가진 덱*을 봅니다. 오른쪽에는 파티의 체력이 나옵니다.", "지도", Vector2(60, 170), 640)
	await d.move(Vector2(1730, 600))
	await d.read()
	d.cap_off()
	await d.click(Vector2(88, 608))
	await d.wait(1.6)
	await d.move(Vector2(700, 450))
	await d.wait(1.2)
	await d.key(KEY_ESCAPE)
	await d.wait(0.8)
	for r in d.scene()._relic_container.get_children().slice(0, 3):
		await d.hover(r)
		await d.wait(1.0)
	await d.click(d.rect(d.scene()._node_buttons[d.gm.available_node_ids[0]]).get_center())
	await d.wait(1.2)
	await d.wait(0.6)
	d.finish()
