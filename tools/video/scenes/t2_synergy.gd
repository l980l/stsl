extends SceneTree
# 데모 영상용 장면. IN 표시와 카드를 놓는 순간(DROP)에 맞춰 잘라 쓴다(edit.py). 글은 편집에서 얹는다.
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	d.mark("IN " + name)


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(3):
		return
	d.captions = false
	d.clean = true
	d.show_cursor(false)
	root.get_node("GameSettings").hero_zoom_enabled = false  # 셋과 적이 한 화면에 보이게
	d.quiet = true
	var pad := ["버텨 내기", "맞서는 일격", "버텨 내기", "맞서는 일격"]
	# 철벽 진군: 사기를 얻으면 모두 방어
	await d.cut(
			{"napoleon": ["정찰", "버텨 내기", "맞서는 일격", "버텨 내기"], "yi_sun_sin": pad, "musashi": pad},
			["greek.myrmidon", "greek.satyr"],
			"greek"
	)
	await d.my_turn()
	while d.hero_now() != "napoleon":
		await d.end_turn()
		await d.my_turn()
	for h in d.tm.heroes:
		d.hero_hp(h.hero_id, 100)
	await d.wait(0.4)
	shot("iron_march")
	await d.play("정찰", 0, 2.6)
	# 성스러운 독: 독을 걸면 모두 회복
	await d.cut(
			{"cleopatra": ["독의 향연", "독침", "버텨 내기", "맞서는 일격"], "joan_of_arc": pad, "napoleon": pad},
			["japanese.oni", "japanese.ronin_ghost"],
			"japanese",
			1,
			2
	)
	await d.my_turn("cleopatra")
	d.hero_hp("cleopatra", 42)
	d.hero_hp("joan_of_arc", 55)
	d.hero_hp("napoleon", 38)
	d.open_guard(0)
	d.open_guard(1)
	await d.wait(0.4)
	shot("holy_poison")
	await d.play("독의 향연", 0, 2.6)
	# 수륙 협공: 두 영웅의 병사가 함께 공격
	await d.cut(
			{
				"genghis_khan": ["기병 소집", "버텨 내기", "버텨 내기", "맞서는 일격"],
				"yi_sun_sin": ["수군 소집", "버텨 내기", "버텨 내기", "맞서는 일격"],
				"cleopatra": pad,
			},
			["norse.frost_giant", "norse.berserker"],
			"norse"
	)
	for h in d.tm.heroes:
		d.hero_hp(h.hero_id, 100)
	for i in 2:
		d.hp(i, d.bm.get_enemy(i).max_hp)
	for n in 6:
		await d.my_turn()
		var me: String = d.hero_now()
		if n < 3 and me == "genghis_khan":
			await d.play("기병 소집", null, 1.0)
		if n < 3 and me == "yi_sun_sin":
			await d.play("수군 소집", null, 1.0)
		shot("joint%d" % n)
		await d.end_turn()
	await d.wait(2.0)
	d.finish()
