extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(8):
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
	d.start_hp = {0: 5}
	await d.cut(na, ["daoist.hermit_ghost", "daoist.jade_puppet"], "daoist", 1, 2)
	await d.cap("*시해선*은 쓰러지면 허물을 남겨요. 허물까지 없애야 끝나요.", t)
	await d.play("맞서는 일격", 0, 1.6)
	await d.tip(0, 2.2)
	await d.play("맞서는 일격", 0, 1.6)
	await d.read()
	d.start_hp = {0: 40}
	await d.cut(na, ["japanese.gashadokuro"], "japanese", 1, 2)
	await d.cap("*가샤도쿠로*는 체력이 절반 밑으로 떨어지면 둘로 갈라져요.", t)
	await d.tip(0, 2.0)
	await d.play("맞서는 일격", 0, 0.8)
	await d.play("맞서는 일격", 0, 1.0)
	await d.end_turn()
	await d.my_turn()
	await d.read(1.2)
	await d.cut(yi, ["buddhist.hungry_ghost", "buddhist.earth_spirit"], "buddhist", 1, 2)
	await d.cap("*아귀*는 손패에서 가장 싼 카드를 먹어 버려요. 잡으면 돌려받아요.", t)
	await d.tip(0, 2.4)
	await d.end_turn()
	await d.my_turn()
	await d.wait(2.0)
	await d.read(0.6)
	await d.cut(
			{"napoleon": ["참호 구축", "정찰", "버텨 내기", "전투 나팔", "맞서는 일격", "버텨 내기"]},
			["greek.cerberus.2"],
			"greek",
			2
	)
	await d.cap("머리 셋 달린 *케르베로스*. 스킬 카드를 쓰면 머리가 둘까지 잠들어요.", t)
	await d.tip(0, 2.4)
	await d.play("버텨 내기", null)
	await d.play("참호 구축", null, 1.6)
	await d.read()
	d.start_hp = {0: 4}
	await d.cut(na, ["greek.harpy", "greek.harpy"], "greek")
	d.intent(0, 3)
	await d.cap("*하르피아*는 카드를 훔쳐 가요. 잡아서 되찾으세요.", t)
	await d.end_turn()
	await d.my_turn()
	await d.play("맞서는 일격", 0, 2.4)
	await d.read()
	await d.wait(0.6)
	d.finish()
