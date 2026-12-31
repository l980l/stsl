extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(8):
		return
	var t := "두 자루의 검객"
	var team := {"musashi": [
		"이도 입문",
		"선풍참",
		"방어 자세",
		"버텨 내기",
		"무심 방출",
		"이도 베기",
		"비연참",
		"청풍명월",
		"마지막 결투",
		"정점의 겨냥",
		"버텨 내기",
		"버텨 내기",
	]}
	d.party(team, 1, 1, "japanese")

	await d.title("영웅", "두 자루의 검객", "손패를 비울수록 강해지는 쌍검의 달인")
	d.fight(team, ["japanese.invincible_ronin"])
	await d.wait(0.2)
	await d.wait_for(
			func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투"
	)
	await d.title_off()
	await d.my_turn()

	await d.battle({"musashi": [
		[
			["방어 자세", null],
			"카드 한 장으로 *두 번* 베요.",
			["이도 입문", 0],
			"*선풍참*은 이번 턴에 낸 공격 카드가 많을수록 여러 번 베요.",
			["선풍참", 0, 1.4],
		],
		[
			"손패를 다 쓰면 더 세지는 카드가 있어요.",
			["무심 방출", null],
			["이도 베기", 0],
			["비연참", 0],
			"*청풍명월*은 마지막 한 장으로 쓸 때 가장 세요.",
			["청풍명월", 0, 1.8],
		],
		["*마지막 결투*는 적이 하나만 남았을 때 가장 세요.", func() -> void: d.open_guard(), ["마지막 결투", 0, 2.0]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
