extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(6): return
	var t := "영웅 · 잔 다르크"
	var team := {"joan_of_arc": ["순교의 의지", "신성 강타", "순교의 의지", "디펜드", "기적의 부활", "신성 화살", "디펜드", "디펜드", "성녀의 화염", "신성 강타", "디펜드", "디펜드"], "napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드"]}
	d.party(team, 1, 1, "norse")
	d.tm.take_damage("napoleon", 999)
	d.tm._hero_hp["joan_of_arc"] = 70
	await d.title("오를레앙의 성녀", "잔 다르크", "자신의 체력을 바쳐 동료를 살립니다")
	d.fight(team, ["norse.nidhogg_larva", "norse.ice_wolf"])
	await d.wait(0.2)
	await d.wait_for(func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()

	await d.battle({"joan_of_arc": [
		["*희생* 카드는 자기 체력을 내고 팀 전체를 회복시킵니다.", ["순교의 의지", null], ["신성 강타", 0], ["순교의 의지", null]],
		["쓰러진 동료도 *되살릴 수 있습니다*.", ["기적의 부활", "napoleon", 2.4], ["신성 화살", 0], func() -> void: d.intent(0, 2)],
		["그동안 바친 체력이 불길이 됩니다. *성녀의 화염*.", ["성녀의 화염", null, 2.2]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
