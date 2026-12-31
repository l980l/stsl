extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(9):
		return
	var t := "엘리트와 호위"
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
	await d.title("적", "엘리트", "훨씬 강하고, 부하를 데려오기도 해요")
	d.start_hp = {1: 5}
	await d.cut(na, ["norse.skoll", "norse.ice_wolf", "norse.ice_wolf"], "norse")
	await d.cap("*스콜*은 곁의 늑대가 쓰러질 때마다 세져요. 누구부터 잡을까요?", t)
	await d.play("맞서는 일격", 1, 2.2)
	await d.read()
	await d.cut(
			na, ["buddhist.garuda", "buddhist.naga_spawn", "buddhist.naga_spawn"], "buddhist", 1, 2
	)
	await d.cap("*가루다*는 나가의 알을 삼켜요. 힘이 세지는 대신 독에 걸려요.", t)
	await d.tip(0, 2.0)
	await d.end_turn()
	await d.my_turn()
	await d.end_turn()
	await d.my_turn()
	await d.read(0.6)
	await d.cut(
			{"yi_sun_sin": ["수군 소집", "버텨 내기", "버텨 내기", "버텨 내기", "버텨 내기"]},
			["buddhist.mara_general"],
			"buddhist",
			1,
			2
	)
	await d.cap("싸우다 말고 *부하를 부르는* 적도 있어요.", t)
	d.root.get_node("GameSettings").hero_zoom_enabled = false  # 불려 나온 부하까지 한 화면에 보이게
	await d.end_turn()
	await d.my_turn()
	await d.read(1.0)
	await d.wait(0.6)
	d.finish()
