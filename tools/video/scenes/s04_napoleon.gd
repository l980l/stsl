extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(3):
		return
	var t := "아우스터리츠의 태양"
	var team := {"napoleon": [
		"제국 보병 소집",
		"정찰",
		"버텨 내기",
		"맞서는 일격",
		"경기병 돌격",
		"보로디노 포격",
		"군단의 진격",
		"일기당천",
		"포병 일제사격",
		"군단의 진격",
	]}
	d.party(team, 1, 1, "greek")

	await d.title("영웅", "아우스터리츠의 태양", "병사를 이끌고 대포를 쏘는 지휘관")
	d.fight(team, ["greek.minotaur"])
	await d.wait(0.2)
	await d.wait_for(
			func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투"
	)
	await d.title_off()
	await d.my_turn()

	await d.battle({"napoleon": [
		["*병사*를 부르면 턴마다 알아서 싸워 줘요.", ["제국 보병 소집", null], "*사기*도 모아 둬요. 센 카드를 쓸 때 필요해요.", ["정찰", 0]],
		["턴이 오면 병사들이 먼저 쏴요.", ["경기병 돌격", 0], "모은 사기를 전부 태워 *보로디노 포격*!", ["보로디노 포격", 0, 1.6]],
		["*군단의 진격*은 병사를 잃는 대신 크게 때려요.", ["군단의 진격", 0, 1.6]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
