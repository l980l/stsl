extends SceneTree
# 보스의 힘 모으기를 카운터 카드로 끊는다
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(1): return
	var t := "카운터"
	await d.cut({"napoleon": ["스트라이크", "카운터", "디펜드", "스트라이크"]}, ["egyptian.sekhmet"], "egyptian", 1, 1, 14)
	d.hero_hp("napoleon", 100)
	d.bm._enemy_phase[0] = 1
	d.hp(0, ceili(d.bm.get_enemy(0).max_hp * d.bm.get_enemy(0).phase_thresholds[1]) + 2)
	await d.play("스트라이크", 0, 3.6)
	d.intent(0, 1)
	await d.cap("보스가 *힘을 모아요*. 그냥 두면 큰 공격이 와요.", t)
	await d.hover(d.scene()._enemy_nodes[0]["intent_box"])
	await d.read()
	await d.cap("이럴 때 *카운터*! 공격이 끊기고 보스가 기절해요.", t)
	await d.play("카운터", 0, 2.6)
	if d.bm._enemy_status[0].get("stun", 0) <= 0:
		d.problem("카운터가 적을 기절시키지 않았다")
	await d.end_turn()
	await d.my_turn()
	await d.read(1.0)
	d.finish()
