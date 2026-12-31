extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(7):
		return
	var t := "초원의 정복자"
	var team := {"genghis_khan": [
		"천만의 군세",
		"기병 소집",
		"버텨 내기",
		"버텨 내기",
		"대칸의 명령",
		"기마 돌격",
		"측면 우회",
		"정복자의 분노",
		"토큰 일제 사격",
		"화살 세례",
		"버텨 내기",
		"버텨 내기",
	]}
	d.party(team, 1, 1, "norse")

	await d.title("영웅", "초원의 정복자", "기병을 몰고 카드를 쏟아붓는 전사")
	d.fight(team, ["norse.skoll", "norse.ice_wolf", "norse.ice_wolf"])
	await d.wait(0.2)
	await d.wait_for(
			func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투"
	)
	await d.title_off()
	await d.my_turn()

	await d.battle({"genghis_khan": [
		["기병을 모아요. 기병도 턴마다 *알아서 공격*해요.", ["천만의 군세", null], ["기병 소집", null]],
		[
			"*대칸의 명령*으로 비용을 줄이고, 카드를 몰아서 써요.",
			["대칸의 명령", null],
			["기마 돌격", 0],
			["측면 우회", null],
			"*정복자의 분노*는 이번 턴에 쓴 카드가 많을수록 세요.",
			["정복자의 분노", null, 1.6],
			func() -> void: d.hero_hp(
					"genghis_khan", 100
			); d.intent(0, 0); d.intent(1, 0); d.intent(2, 0),
		],
		["마무리는 *토큰 일제 사격*. 기병이 한꺼번에 쏴요.", ["토큰 일제 사격", null, 2.2]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
