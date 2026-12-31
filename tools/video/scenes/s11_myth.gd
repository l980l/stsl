extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(4):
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
	await d.title("적", "신화의 규칙", "여섯 신화의 적은 저마다 다른 규칙으로 싸워요")
	d.cut({"napoleon": ["보로디노 포격", "일기당천", "버텨 내기", "버텨 내기"]}, ["greek.minotaur"], "greek")
	await d.wait(0.2)
	await d.wait_for(d.in_scene.bind("battle_scene.tscn"), "전투")
	await d.title_off()
	await d.my_turn()
	d.bm._hero_status.get_or_add("napoleon", {})["morale"] = 6
	await d.cap("그리스 *휴브리스*: 한 방에 크게 때리면 적이 강해져요. 나눠서 때리세요.", t)
	await d.sig_tip(0)
	await d.play("보로디노 포격", 0, 2.0)
	if d.bm.mech_state(0, "sig_greek")["n"] < 1:
		d.problem("휴브리스가 발동하지 않았다")
	await d.read()
	d.start_hp = {0: 16}
	await d.cut(na, ["norse.berserker", "norse.ice_wolf"], "norse")
	await d.cap("북유럽 *라그나로크*: 하나가 죽기 직전이 되면 적이 모두 강해져요.", t)
	await d.sig_tip(0)
	await d.play("맞서는 일격", 0, 2.2)
	await d.read()
	await d.cut(yi, ["egyptian.sand_scout", "egyptian.clay_soldier"], "egyptian")
	await d.cap("이집트 *영원의 저주*: 맞을 때마다 취약에 걸려요. 다음 공격이 더 아파져요.", t)
	await d.sig_tip(0)
	await d.battle({"yi_sun_sin": [[["버텨 내기", null]], []]}, t)
	await d.read()
	await d.wait(0.6)
	d.finish()
