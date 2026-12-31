extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(7):
		return
	var t := "특별한 적"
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
	await d.cut(na, ["norse.fenrir_cub"], "norse", 3)
	await d.cap("사슬에 묶인 *펜리르 새끼*예요. 오래 두거나 많이 때리면 사슬을 끊고 날뛰어요.", t)
	await d.tip(0)
	await d.play("일기당천" if d.hand_card("일기당천") != null else "맞서는 일격", 0)
	for i in 4:
		if not d.bm.mech_state(0, "chained")["chained"]:
			break
		await d.end_turn()
		await d.my_turn()
	if d.bm.mech_state(0, "chained")["chained"]:
		d.problem("펜리르가 풀려나지 않았다")
	await d.read(1.0)
	await d.cut(
			{
				"napoleon": ["버텨 내기", "맞서는 일격", "버텨 내기", "맞서는 일격"],
				"cleopatra": ["독침", "버텨 내기", "버텨 내기", "맞서는 일격"],
			},
			["norse.norn"],
			"norse",
			2
	)
	await d.cap("*노른*이 영웅 하나를 찍으면 몇 턴 뒤 큰 피해가 와요. 그 전에 노른을 충분히 때리면 풀려요.", t)
	await d.end_turn()
	await d.my_turn()
	await d.end_turn()
	await d.my_turn()
	await d.tip(0)
	await d.read()
	await d.cut(yi, ["greek.fire_crab", "greek.stone_shard"], "greek")
	await d.cap("*불게*는 세 번째 턴에 터져요. 그 전에 잡거나 방어도를 쌓아 두세요.", t)
	await d.tip(0, 2.0)
	await d.battle(
			{"yi_sun_sin": [
				[["버텨 내기", null, 0.5]],
				[["버텨 내기", null, 0.5]],
				[["버텨 내기", null, 0.5]],
				[],
			]},
			t
	)
	await d.read(0.8)
	d.start_hp = {0: 5}
	await d.cut(na, ["buddhist.vajrapani", "buddhist.vajrapani"], "buddhist", 1, 2)
	await d.cap("*금강역사*는 둘이 번갈아 때리고 막아요. 하나가 쓰러지면 남은 쪽이 강해져요.", t)
	await d.tip(0)
	await d.play("맞서는 일격", 0, 2.4)
	await d.read()
	await d.wait(0.6)
	d.finish()
