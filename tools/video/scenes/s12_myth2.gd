extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(5): return
	var t := "신화의 규칙"
	var yi := {"yi_sun_sin": ["디펜드", "스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크"]}
	var na := {"napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "일기당천", "디펜드", "스트라이크"]}
	await d.cut(na, ["buddhist.deva_soldier", "buddhist.rakshasa"], "buddhist", 1, 2)
	await d.cap("불교 *인과응보*: 적이 쓰러질 때, 그 적에게 준 피해의 일부가 때린 영웅에게 돌아옵니다.", t)
	await d.sig_tip(0)
	d.hp(1, 5)
	await d.play("스트라이크", 1, 2.4)
	await d.read()
	await d.cut(yi, ["daoist.celestial_lion", "daoist.earth_dragon"], "daoist", 1, 2)
	await d.cap("도교 *음양*: 적의 차례가 끝날 때마다 음과 양이 바뀝니다. 때릴 때와 막을 때가 다릅니다.", t)
	await d.sig_tip(0)
	await d.battle({"yi_sun_sin": [[["디펜드", null]], []]}, t)
	await d.sig_tip(0, 1.6)
	await d.read()
	await d.cut({"musashi": ["이도 입문", "이도 베기", "스트라이크", "디펜드"]}, ["japanese.samurai_ghost", "japanese.oni"], "japanese", 1, 2)
	await d.cap("일본 *결계*: 공격 한 번을 통째로 막습니다. 여러 번 때리는 카드로 먼저 벗깁니다.", t)
	await d.sig_tip(0)
	await d.play("이도 입문", 0, 1.8)
	await d.play("스트라이크", 0, 1.4)
	await d.read()
	await d.wait(0.6)
	d.finish()
