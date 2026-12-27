extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(7): return
	var t := "특별한 적"
	var yi := {"yi_sun_sin": ["디펜드", "스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크"]}
	var na := {"napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "일기당천", "디펜드", "스트라이크"]}
	await d.cut(na, ["norse.fenrir_cub"], "norse", 3)
	await d.cap("*펜리르 새끼*는 사슬에 묶여 있습니다. 시간이 지나거나 피해를 많이 받으면 풀려나 날뜁니다.", t)
	await d.tip(0)
	await d.play("일기당천" if d.hand_card("일기당천") != null else "스트라이크", 0)
	for i in 4:
		if not d.bm.mech_state(0, "chained")["chained"]: break
		await d.end_turn()
		await d.my_turn()
	if d.bm.mech_state(0, "chained")["chained"]: d.problem("펜리르가 풀려나지 않았다")
	await d.read(1.0)
	await d.cut({"napoleon": ["디펜드", "스트라이크", "디펜드", "스트라이크"], "cleopatra": ["독침", "디펜드", "디펜드", "스트라이크"]}, ["norse.norn"], "norse", 2)
	await d.cap("*운명의 여신 노른*은 한 영웅에게 죽음을 선고합니다. 정해진 때가 오기 전에 충분한 피해를 줘야 풀립니다.", t)
	await d.end_turn()
	await d.my_turn()
	await d.end_turn()
	await d.my_turn()
	await d.tip(0)
	await d.read()
	await d.cut(yi, ["greek.fire_crab", "greek.stone_shard"], "greek")
	await d.cap("*불게*의 도화선은 세 번째 차례에 터집니다. 그 전에 잡거나 막을 준비를 해야 합니다.", t)
	await d.tip(0, 2.0)
	await d.battle({"yi_sun_sin": [[["디펜드", null, 0.5]], [["디펜드", null, 0.5]], [["디펜드", null, 0.5]], []]}, t)
	await d.read(0.8)
	await d.cut(na, ["buddhist.vajrapani", "buddhist.vajrapani"], "buddhist", 1, 2)
	await d.cap("*금강역사* 한 쌍은 한쪽이 때리면 다른 쪽이 막습니다. 하나가 쓰러지면 남은 쪽이 힘을 물려받습니다.", t)
	await d.tip(0)
	d.hp(0, 5)
	await d.play("스트라이크", 0, 2.4)
	await d.read()
	await d.wait(0.6)
	d.finish()
