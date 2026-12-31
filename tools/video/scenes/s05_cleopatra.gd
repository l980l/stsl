extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(4):
		return
	var t := "마지막 파라오"
	var team := {"cleopatra": [
		"파라오의 입맞춤",
		"유혹",
		"버텨 내기",
		"버텨 내기",
		"독의 향연",
		"아스프의 독니",
		"나일의 안개",
		"버텨 내기",
		"파라오의 독력",
		"버텨 내기",
		"버텨 내기",
		"버텨 내기",
		"파라오의 역병",
		"독침",
		"버텨 내기",
		"버텨 내기",
	]}
	d.party(team, 1, 1, "egyptian")

	await d.title("영웅", "마지막 파라오", "독을 쌓고 적을 홀리는 여왕")
	d.fight(team, ["egyptian.obelisk_guardian", "egyptian.mummy_warrior"])
	await d.wait(0.2)
	await d.wait_for(
			func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투"
	)
	await d.title_off()
	await d.my_turn()

	await d.battle({"cleopatra": [
		[
			func() -> void: d.intent(1, 1),
			"*매혹*이 가득 차면 적이 반해서 자기편을 때려요.",
			["파라오의 입맞춤", 1],
			["유혹", 1, 1.5],
		],
		["*독*은 적의 턴마다 피해를 줘요. 겹칠수록 아파요.", ["독의 향연", 0], ["아스프의 독니", 0], ["나일의 안개", null]],
		[
			"*파라오의 독력*은 남은 에너지를 다 써서 독을 몇 배로 불려요.",
			["파라오의 독력", null, 1.8],
			func() -> void: d.intent(0, 0); d.hero_hp("cleopatra", 100),
		],
		["쌓인 독을 *파라오의 역병*으로 한 번에 터뜨려요.", ["파라오의 역병", null, 2.2]]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
