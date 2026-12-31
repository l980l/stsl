extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(6):
		return
	var t := "오를레앙의 성녀"
	var team := {
		"joan_of_arc": [
			"순교의 의지",
			"신성 강타",
			"순교의 의지",
			"버텨 내기",
			"기적의 부활",
			"신성 화살",
			"버텨 내기",
			"버텨 내기",
			"성녀의 화염",
			"신성 강타",
			"버텨 내기",
			"버텨 내기",
		],
		"napoleon": ["맞서는 일격", "버텨 내기", "맞서는 일격", "버텨 내기"],
	}
	d.party(team, 1, 1, "norse")
	d.tm.take_damage("napoleon", 999)
	d.tm._hero_hp["joan_of_arc"] = 70
	await d.title("영웅", "오를레앙의 성녀", "자기 체력을 바쳐 동료를 살리는 기사")
	d.fight(team, ["norse.nidhogg_larva", "norse.ice_wolf"])
	await d.wait(0.2)
	await d.wait_for(
			func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투"
	)
	await d.title_off()
	await d.my_turn()

	await d.battle({"joan_of_arc": [
		["*희생* 카드는 내 체력을 깎아 팀 전체를 회복시켜요.", ["순교의 의지", null], ["신성 강타", 0], ["순교의 의지", null]],
		[
			"쓰러진 동료도 *되살려요*.",
			["기적의 부활", "napoleon", 2.4],
			["신성 화살", 0],
			func() -> void: d.intent(0, 2),
		],
		["*성녀의 화염*은 바친 체력이 많을수록 세져요.", ["성녀의 화염", null, 2.2]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
