extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(13):
		return
	d.party(
			{
				"napoleon": ["정찰", "맞서는 일격", "맞서는 일격", "버텨 내기", "버텨 내기", "경기병 돌격", "일기당천", "카운터"],
				"cleopatra": ["독침", "독의 향연", "유혹", "버텨 내기", "맞서는 일격"],
			}
	)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1

	var t := "카드 강화"
	await d.go("res://scenes/card_upgrade/card_upgrade_scene.tscn")
	await d.cap(
			"카드는 휴식처나 상점에서, 또 보스를 이긴 뒤에 *강화*할 수 있어요. 마우스를 올리면 강화 전후를 비교해 줘요.",
			t,
			Vector2(1070, 730),
			720
	)
	var nodes: Array = d.scene().find_children("*", "", true, false).filter(
			func(c: Node) -> bool: return c is Control and c.has_signal(
					"card_clicked"
			) and c.is_visible_in_tree()
	)
	for c in nodes.slice(0, 5):
		await d.hover(c)
		await d.wait(1.5)
	await d.read()
	d.cap_off()
	await d.press(nodes[4])
	await d.wait_for(d.in_scene.bind("map_scene.tscn"), "지도")
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
