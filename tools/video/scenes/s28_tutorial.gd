extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(19):
		return
	var t := "튜토리얼"
	await d.go("res://scenes/tutorial/tutorial_select_scene.tscn")
	await d.cap("처음이라면 *튜토리얼*부터 해 보세요. 레슨 셋이면 기본은 다 익혀요.", t, Vector2(520, 20), 880)
	for id in d.scene().lesson_buttons:
		await d.hover(d.scene().lesson_buttons[id])
		await d.wait(1.0)
	await d.read()
	d.cap_off()
	await d.press(d.scene().lesson_buttons["first_battle"])
	await d.wait_for(
			func() -> bool: return d.in_scene(
					"battle_scene.tscn"
			) and d.scene()._tutorial != null and d.bm.is_player_turn,
			"레슨"
	)
	for i in 60:
		var c: Node = d.scene()._tutorial
		if not await d.wait_for(
				func() -> bool:
					return (
							c._over
							or (
									c._shown
									and c._is_calm()
									and c.guide.is_showing()
									and c.guide._shown_for > 1.0
							)
					),
				"안내"
		):
			return
		if c._over:
			break
		await d.wait(1.4)
		match c.mode():
			"read":
				await d.click(Vector2(960, 780))
			"hover":
				await d.move(c.focus_rects()[0].get_center())
				await d.wait(1.6)
				await d.click(d.at)
			"end_turn":
				await d.click(c.focus_rects()[0].get_center())
			_:
				var hand: Array = d.dm.get_hand(d.hero_now()).filter(
						func(x: Resource) -> bool: return c.can_play(x)
				)
				if hand.is_empty():
					await d.end_turn()
				else:
					await d.play(root.tr(hand[0].card_name), 0, 0.8)
		await d.wait(0.3)
	if not d.scene()._tutorial._over:
		d.problem("튜토리얼이 끝나지 않았다")
	await d.wait(2.0)
	d.finish()
