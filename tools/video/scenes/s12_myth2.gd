extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(5):
		return
	var t := "신화의 규칙"
	var yi := {"yi_sun_sin": [
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
	]}
	var na := {"napoleon": [
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"버텨 내기",
		"맞서는 일격",
		"일기당천",
		"버텨 내기",
		"맞서는 일격",
	]}
	d.start_hp = {1: 5}
	await d.cut(na, ["buddhist.deva_soldier", "buddhist.rakshasa"], "buddhist", 1, 2)
	await d.cap("불교 *인과응보*: 적을 쓰러뜨리면, 그동안 준 피해의 일부가 돌아와요.", t)
	await d.sig_tip(0)
	await d.play("맞서는 일격", 1, 2.4)
	await d.read()
	await d.cut(yi, ["daoist.celestial_lion", "daoist.earth_dragon"], "daoist", 1, 2)
	await d.cap("도교 *음양*: 턴마다 뒤바뀌어요. *양*이면 세게 때리고, *음*이면 덜 다쳐요.", t)
	await d.sig_tip(0)
	await d.battle({"yi_sun_sin": [[["버텨 내기", null]], []]}, t)
	await d.sig_tip(0, 1.6)
	await d.read()
	await d.cut(
			{"musashi": ["이도 입문", "이도 베기", "맞서는 일격", "버텨 내기"]},
			["japanese.samurai_ghost", "japanese.oni"],
			"japanese",
			1,
			2
	)
	await d.cap("일본 *결계*: 공격 한 번을 통째로 막아요. 약한 공격으로 먼저 깨세요.", t)
	await d.sig_tip(0)
	await d.play("이도 입문", 0, 1.8)
	await d.play("맞서는 일격", 0, 1.4)
	await d.read()
	await d.wait(0.6)
	d.finish()
