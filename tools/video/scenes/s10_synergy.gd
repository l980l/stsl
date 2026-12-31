extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(3):
		return
	var t := "시너지"
	await d.title("팀", "시너지", "둘이 만나면 새 힘이 생겨요. 모두 열다섯 가지")
	d.cut(
			{
				"napoleon": ["정찰", "버텨 내기", "맞서는 일격", "버텨 내기"],
				"yi_sun_sin": ["버텨 내기", "맞서는 일격", "버텨 내기", "맞서는 일격"],
			},
			["greek.myrmidon", "greek.satyr"],
			"greek"
	)
	await d.wait(0.2)
	await d.wait_for(d.in_scene.bind("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()
	await d.cap("*철벽 진군*: 이 둘이 함께하면, 사기를 얻을 때마다 모두 방어도가 올라요.", t, Vector2(480, 64), 580)
	await d.hover(d.scene().relics.get_child(0))
	await d.read()
	await d.battle({"napoleon": [[["정찰", 0, 1.6]]]}, t)
	await d.read(0.5)
	await d.cut(
			{
				"cleopatra": ["독침", "독의 향연", "버텨 내기", "맞서는 일격"],
				"joan_of_arc": ["버텨 내기", "맞서는 일격", "버텨 내기", "맞서는 일격"],
			},
			["greek.lamia", "greek.snake"],
			"greek"
	)
	d.hero_hp("cleopatra", 30)
	d.hero_hp("joan_of_arc", 40)
	await d.cap("*성스러운 독*: 성녀와 파라오가 함께하면, 독을 걸 때마다 모두 회복해요.", t, Vector2(480, 64), 580)
	await d.hover(d.scene().relics.get_child(0))
	await d.read()
	await d.battle({"cleopatra": [[["독침", 0, 1.6], ["독의 향연", 1, 1.6]]]}, t)
	await d.cut(
			{
				"genghis_khan": ["기병 소집", "버텨 내기", "버텨 내기", "맞서는 일격"],
				"yi_sun_sin": ["수군 소집", "버텨 내기", "버텨 내기", "맞서는 일격"],
			},
			["greek.cyclops"],
			"greek"
	)
	await d.cap("*수륙 협공*: 두 영웅의 병사가 함께 공격해요.", t)
	await d.battle(
			{
				"genghis_khan": [[["기병 소집", null, 1.2]], ["턴이 오면 병사들이 먼저 나서요."]],
				"yi_sun_sin": [[["수군 소집", null, 1.2]], []],
			},
			t
	)
	await d.wait(1.0)
	await d.wait(0.6)
	d.finish()
