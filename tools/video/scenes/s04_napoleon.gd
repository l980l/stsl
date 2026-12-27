extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(3): return
	var t := "영웅 · 나폴레옹"
	var team := {"napoleon": ["제국 보병 소집", "정찰", "디펜드", "스트라이크", "경기병 돌격", "보로디노 포격", "군단의 진격", "일기당천", "포병 일제사격", "군단의 진격"]}
	d.party(team, 1, 1, "greek")

	await d.title("아우스터리츠의 태양", "나폴레옹", "사기를 모아 터뜨리고 병사를 지휘합니다")
	d.fight(team, ["greek.minotaur"])
	await d.wait(0.2)
	await d.wait_for(func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()

	await d.battle({"napoleon": [
		["*병사*를 부르면 내 차례가 올 때마다 스스로 적을 공격합니다.", ["제국 보병 소집", null], "*사기*는 쌓아 두었다가 강한 카드에 쓰는 힘입니다.", ["정찰", 0]],
		["차례가 돌아오자 병사들이 먼저 공격했습니다.", ["경기병 돌격", 0], "모은 사기를 한꺼번에 쏟는 *보로디노 포격*.", ["보로디노 포격", 0, 1.6]],
		["병사를 내보내 큰 피해로 바꿀 수도 있습니다. *군단의 진격*.", ["군단의 진격", 0, 1.6]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
