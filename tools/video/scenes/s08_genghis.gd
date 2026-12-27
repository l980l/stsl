extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(7): return
	var t := "영웅 · 칭기즈 칸"
	var team := {"genghis_khan": ["천만의 군세", "기병 소집", "디펜드", "디펜드", "대칸의 명령", "기마 돌격", "측면 우회", "징기스의 분노", "토큰 일제 사격", "화살 세례", "디펜드", "디펜드"]}
	d.party(team, 1, 1, "norse")

	await d.title("초원의 정복자", "칭기즈 칸", "기병과 함께 카드를 몰아칩니다")
	d.fight(team, ["norse.skoll", "norse.ice_wolf", "norse.ice_wolf"])
	await d.wait(0.2)
	await d.wait_for(func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()

	await d.battle({"genghis_khan": [
		["기병을 모읍니다. 기병도 차례마다 *스스로 공격*합니다.", ["천만의 군세", null], ["기병 소집", null]],
		["*대칸의 명령*으로 다음 카드의 비용을 줄이고 연달아 냅니다.", ["대칸의 명령", null], ["기마 돌격", 0], ["측면 우회", null], "한 차례에 낸 카드가 많을수록 *징기스의 분노*가 강해집니다.", ["징기스의 분노", null, 1.6], func() -> void: d.hero_hp("genghis_khan", 100); d.intent(0, 0); d.intent(1, 0); d.intent(2, 0)],
		["기병 전원이 한꺼번에 공격하는 *토큰 일제 사격*.", ["토큰 일제 사격", null, 2.2]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
