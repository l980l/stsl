extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(9): return
	var t := "엘리트와 호위"
	var na := {"napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "일기당천", "디펜드", "스트라이크"]}
	await d.title("적", "엘리트", "강한 적이 부하를 데리고 나오기도 합니다")
	await d.cut(na, ["norse.skoll", "norse.ice_wolf", "norse.ice_wolf"], "norse")
	await d.cap("*무리 사냥*: 스콜은 함께 온 늑대가 쓰러질수록 거세집니다. 누구를 먼저 칠지가 중요합니다.", t)
	d.hp(1, 5)
	await d.play("스트라이크", 1, 2.2)
	await d.read()
	await d.cut(na, ["buddhist.garuda", "buddhist.naga_spawn", "buddhist.naga_spawn"], "buddhist", 1, 2)
	await d.cap("*천적*: 가루다는 나가 알을 삼켜 강해지지만, 그 대신 독에 걸립니다.", t)
	await d.tip(0, 2.0)
	await d.end_turn()
	await d.my_turn()
	await d.end_turn()
	await d.my_turn()
	await d.read(0.6)
	await d.cut({"yi_sun_sin": ["수군 소집", "디펜드", "디펜드", "디펜드", "디펜드"]}, ["buddhist.mara_general"], "buddhist", 1, 2)
	await d.cap("전투 중에 *부하를 불러내는* 적도 있습니다.", t)
	d.root.get_node("GameSettings").hero_zoom_enabled = false  # 불려 나온 부하까지 한 화면에 보이게
	await d.end_turn()
	await d.my_turn()
	await d.read(1.0)
	await d.wait(0.6)
	d.finish()
