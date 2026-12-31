extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(5):
		return
	var t := "불패의 통제사"
	var team := {"yi_sun_sin": [
		"버텨 내기",
		"거북선 방패",
		"연속 방어",
		"맞서는 일격",
		"버텨 내기",
		"철갑 충각",
		"맞서는 일격",
		"거북선 방패",
		"거북선 돌격",
		"반격",
		"버텨 내기",
		"수군 소집",
	]}
	d.party(team, 1, 1, "japanese")

	await d.title("영웅", "불패의 통제사", "방어도를 무기로 쓰는 장군")
	d.fight(team, ["japanese.ushi_oni"])
	await d.wait(0.2)
	await d.wait_for(
			func() -> bool: return d.scene() != null and d.in_scene("battle_scene.tscn"), "전투"
	)
	await d.title_off()
	await d.my_turn()

	await d.battle({"yi_sun_sin": [
		[
			"먼저 방어도를 쌓아요. 이 영웅은 *방어가 곧 공격*이에요.",
			["버텨 내기", null],
			["거북선 방패", "yi_sun_sin"],
			["연속 방어", null],
		],
		[
			"*철갑 충각*은 방어도만큼 모든 적을 때려요.",
			["버텨 내기", null],
			func() -> void: d.open_guard(),
			["철갑 충각", null, 1.8],
		],
		[
			"*거북선 돌격*은 방어도를 써 버리지만 훨씬 세요.",
			["버텨 내기", null],
			func() -> void: d.open_guard(),
			["거북선 돌격", 0, 1.8],
		]]}, t)
	await d.wait(0.8)
	await d.wait(0.6)
	d.finish()
