extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(16):
		return
	d.party(
			{
				"napoleon": ["정찰", "맞서는 일격", "맞서는 일격", "버텨 내기", "버텨 내기", "경기병 돌격", "일기당천", "카운터"],
				"cleopatra": ["독침", "독의 향연", "유혹", "버텨 내기", "맞서는 일격"],
			}
	)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1

	var t := "휴식"
	d.tm._hero_hp["napoleon"] = 25
	d.tm.take_damage("cleopatra", 999)
	await d.go("res://scenes/rest/rest_scene.tscn")
	await d.wait(0.6)
	await d.cap("쉬면서 *체력을 회복*하거나 카드를 강화해요. 쓰러진 영웅을 *되살릴* 수도 있어요.", t, Vector2(520, 20), 880)
	for x in [560, 860, 1160]:
		await d.move(Vector2(x, 880))
		await d.wait(1.2)
	await d.read()
	d.cap_off()
	var label: Label = null
	for l in d.scene().find_children("*", "Label", true, false):
		if "살리기" in l.text:
			label = l
	await d.press(label)
	await d.wait_for(d.in_scene.bind("map_scene.tscn"), "지도", 8.0)
	await d.wait(1.2)
	await d.wait(0.6)
	d.finish()
