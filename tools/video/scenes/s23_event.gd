extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(14):
		return
	d.party(
			{
				"napoleon": ["정찰", "맞서는 일격", "맞서는 일격", "버텨 내기", "버텨 내기", "경기병 돌격", "일기당천", "카운터"],
				"cleopatra": ["독침", "독의 향연", "유혹", "버텨 내기", "맞서는 일격"],
			}
	)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1

	var t := "이벤트"
	d.gm.add_gold(120)
	var pool: Dictionary = {}
	for file in DirAccess.get_files_at("res://resources/events"):
		if file.begins_with("events_") and file.ends_with(".gd"):
			for e in load("res://resources/events/" + file).build_pool():
				pool[e.event_name.get_slice(".", 2)] = e
	await d.title("여정", "이벤트", "신화 속에서 벌어지는 60가지 이야기")
	var first := true
	for id in [
		"golden_chest",
		"hades_contract",
		"anubis_judgment",
		"ragnarok_prophecy",
		"oni_shogi",
		"peach_of_immortality",
	]:
		if not pool.has(id):
			d.problem("이벤트가 없다: " + id)
			continue
		d.gm.pending_event = pool[id]
		await d.go("res://scenes/event/event_scene.tscn")
		await d.wait(0.6)
		if first:
			await d.cap("이야기를 읽고 어떻게 할지 골라요. *얻는 것과 잃는 것*은 선택지에 적혀 있어요.", t, Vector2(560, 20), 800)
			await d.move(Vector2(760, 900))
			await d.wait(1.2)
			await d.move(Vector2(1160, 900))
			await d.read(0.5)
			d.cap_off()
			first = false
		else:
			await d.move(Vector2(700, 900))
			await d.wait(1.0)
			await d.move(Vector2(1200, 900))
			await d.wait(1.0)
	await d.wait(0.6)
	d.finish()
