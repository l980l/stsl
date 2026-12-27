extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(4): return
	var t := "신화의 규칙"
	var yi := {"yi_sun_sin": ["디펜드", "스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크"]}
	var na := {"napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "일기당천", "디펜드", "스트라이크"]}
	await d.title("적", "신화의 규칙", "여섯 신화의 적은 저마다 다른 규칙으로 싸웁니다")
	d.cut({"napoleon": ["보로디노 포격", "일기당천", "디펜드", "디펜드"]}, ["greek.minotaur"], "greek")
	await d.wait(0.2)
	await d.wait_for(d.in_scene.bind("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()
	d.bm._hero_status.get_or_add("napoleon", {})["morale"] = 6
	await d.cap("그리스 *휴브리스*: 한 번에 큰 피해를 받으면 즉시 힘이 오릅니다. 나누어 때리면 피할 수 있습니다.", t)
	await d.sig_tip(0)
	await d.play("보로디노 포격", 0, 2.0)
	if d.bm.mech_state(0, "sig_greek")["n"] < 1: d.problem("휴브리스가 발동하지 않았다")
	await d.read()
	await d.cut(na, ["norse.berserker", "norse.ice_wolf"], "norse")
	await d.cap("북유럽 *라그나로크*: 하나가 쓰러질 위기에 놓이면 모든 적의 힘이 오릅니다.", t)
	await d.sig_tip(0)
	d.hp(0, 16)
	await d.play("스트라이크", 0, 2.2)
	await d.read()
	await d.cut(yi, ["egyptian.sand_scout", "egyptian.clay_soldier"], "egyptian")
	await d.cap("이집트 *영원의 저주*: 저주가 영웅에게 차츰 쌓입니다. 오래 끌수록 불리합니다.", t)
	await d.sig_tip(0)
	await d.battle({"yi_sun_sin": [[["디펜드", null]], []]}, t)
	await d.read()
	await d.wait(0.6)
	d.finish()
