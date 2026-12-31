extends SceneTree
# 데모 영상용 장면. IN 표시와 카드를 놓는 순간(DROP)에 맞춰 잘라 쓴다(edit.py). 글은 편집에서 얹는다.
var d: RefCounted

const PAD := ["맞서는 일격", "버텨 내기", "맞서는 일격", "버텨 내기", "맞서는 일격", "맞서는 일격"]


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	d.mark("IN " + name)


func boss(id: String, act: int, chapter: int, team: Dictionary, limit: int) -> void:
	await d.cut(team, [id], id.get_slice(".", 0), act, chapter, 14)
	for h in team:
		d.hero_hp(h, 100)
	d.hp(0, ceili(d.bm.get_enemy(0).max_hp * d.bm.get_enemy(0).phase_thresholds[limit]) + 2)
	d.open_guard()
	await d.my_turn()
	await d.wait(0.5)
	shot(id)
	await d.play("맞서는 일격", 0, 4.2)


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(21):
		return
	d.captions = false
	d.clean = true
	d.show_cursor(false)
	root.get_node("GameSettings").hero_zoom_enabled = false  # 셋과 적이 한 화면에 보이게
	d.quiet = true
	await boss("greek.hydra", 1, 1, {"napoleon": PAD, "yi_sun_sin": PAD, "cleopatra": PAD}, 0)
	await boss(
			"japanese.yamata_no_orochi",
			3,
			2,
			{"musashi": PAD, "joan_of_arc": PAD, "napoleon": PAD},
			1
	)
	# 마지막 한 방
	await d.cut(
			{
				"napoleon": ["보로디노 포격", "버텨 내기", "맞서는 일격", "버텨 내기"],
				"yi_sun_sin": PAD,
				"cleopatra": PAD,
			},
			["norse.surtr"],
			"norse",
			2,
			1,
			14
	)
	for h in d.tm.heroes:
		d.hero_hp(h.hero_id, 100)
	await d.my_turn()
	while d.hero_now() != "napoleon":
		await d.end_turn()
		await d.my_turn()
	d.bm._hero_status.get_or_add("napoleon", {})["morale"] = 6
	d.bm._enemy_phase[0] = d.bm.get_enemy(0).phase_thresholds.size()
	d.open_guard()
	d.hp(0, 12)
	await d.wait(0.5)
	shot("final")
	await d.play("보로디노 포격", 0, 4.0)
	d.finish()
