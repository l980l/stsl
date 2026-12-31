extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(11):
		return
	d.pm.run_count = 1
	d.party(
			{
				"napoleon": ["정찰", "맞서는 일격", "맞서는 일격", "버텨 내기", "버텨 내기", "경기병 돌격", "일기당천", "카운터"],
				"cleopatra": ["독침", "독의 향연", "유혹", "버텨 내기", "맞서는 일격"],
			}
	)
	d.gm.practice_run = false
	d.gm.add_gold(80)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1
	for r in ["war_drum", "burning_blood", "ancient_shield"]:
		d.gm.add_relic(d.relic(r))
	await d.go("res://scenes/map/map_scene.tscn")
	await d.cap("지도는 막마다 새로 짜여요. *15층* 꼭대기까지 갈 길을 골라 보세요.", "지도", Vector2(60, 170), 640)
	await d.wheel(-14, Vector2(1180, 620))
	await d.wait(1.0)
	await d.wheel(16)
	await d.read()
	var kinds := {
		"전투": "이기면 카드와 골드를 받아요.",
		"엘리트": "엘리트. 센 대신 카드를 두 장 줘요. 1막에서 처음 이기면 동료도 생겨요.",
		"이벤트": "이벤트. 무슨 일이 생길지는 가 봐야 알아요.",
		"상점": "상점. 카드와 렐릭을 사고, 덱도 손볼 수 있어요.",
		"휴식": "휴식. 체력을 채우거나 카드를 강화해요. 1막 내내 혼자였다면 동료를 만나기도 해요.",
		"보스": "보스. 꼭대기에서 기다려요.",
	}
	var types := [0, 1, 2, 4, 3, 5]
	var enumv: Dictionary = load("res://resources/map_node_resource.gd").RoomType
	var order := [
		["BATTLE", "전투"],
		["ELITE", "엘리트"],
		["EVENT", "이벤트"],
		["SHOP", "상점"],
		["REST", "휴식"],
		["BOSS", "보스"],
	]
	for o in order:
		var pick: Control = null
		d.cap_off()
		for id in d.scene()._node_buttons:
			if d.gm.run_map[id].room_type == enumv[o[0]]:
				pick = d.scene()._node_buttons[id]
				if d.rect(pick).get_center().x > 940:
					break
		if pick == null:
			continue
		var sc: ScrollContainer = d.scene()._map_scroll
		var goal: float = clampf(
				sc.scroll_vertical + d.rect(pick).get_center().y - 620.0, 0.0, 99999.0
		)
		create_tween().tween_property(sc, "scroll_vertical", int(goal), 0.5)
		await d.wait(0.55)
		await d.hover(pick)
		await d.cap(
				"*" + o[1] + "*. " + kinds[o[1]].trim_prefix(o[1] + ". "),
				"지도",
				Vector2(60, 170),
				640
		)
		await d.read()
	d.scene()._map_scroll.scroll_vertical = 99999
	await d.cap("왼쪽 카드 그림을 누르면 *내 덱*이 나와요. 오른쪽은 파티의 체력이에요.", "지도", Vector2(60, 170), 640)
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
