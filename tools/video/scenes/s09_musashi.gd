extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(8): return
	var t := "영웅 · 미야모토 무사시"
	var team := {"musashi": ["이도 입문", "선풍참", "방어 자세", "디펜드", "무심 방출", "이도 베기", "비연참", "청풍명월", "마지막 결투", "정점의 겨냥", "디펜드", "디펜드"]}
	d.party(team, 1, 1, "japanese")

	await d.title("두 자루의 검객", "미야모토 무사시", "쌍검으로 여러 번 베고, 손을 비워 깨달음에 닿습니다")
	d.fight(team, ["japanese.invincible_ronin"])
	await d.wait(0.2)
	await d.wait_for(func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()

	await d.battle({"musashi": [
		["한 장으로 *두 번 베는* 카드가 많습니다. 먼저 낸 공격이 많을수록 선풍참이 더 돕니다.", ["방어 자세", null], ["이도 입문", 0], ["선풍참", 0, 1.4]],
		["손패를 모두 비우면 *무심*의 경지에 듭니다.", ["무심 방출", null], ["이도 베기", 0], ["비연참", 0], "손이 비었을 때 내는 *청풍명월*은 피해가 훨씬 큽니다.", ["청풍명월", 0, 1.8]],
		["적이 하나뿐이면 *마지막 결투*가 가장 강해집니다.", func() -> void: d.open_guard(), ["마지막 결투", 0, 2.0]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
