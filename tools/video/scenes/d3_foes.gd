extends SceneTree
# 데모 영상용 장면. MARK IN 과 OUT 사이만 잘라 쓴다(edit.py).
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func shot(name: String) -> void: d.mark("IN " + name)
func out() -> void: d.mark("OUT")
var team := {"napoleon": ["스트라이크", "디펜드", "스트라이크", "디펜드", "스트라이크", "스트라이크"], "yi_sun_sin": ["스트라이크", "디펜드", "스트라이크", "디펜드"]}  # 셋이면 보스가 화면 밖으로 밀린다
func strike(i: int, settle: float) -> void:
	await d.my_turn()
	await d.play("스트라이크", i, settle)
func boss(id: String, act: int, chapter: int, limit: int = 0) -> void:
	await d.cut(team, [id], id.get_slice(".", 0), act, chapter, 14)
	await d.plate(root.tr(d.bm.get_enemy(0).enemy_name), "")
	for h in team: d.hero_hp(h, 100)
	d.hp(0, ceili(d.bm.get_enemy(0).max_hp * d.bm.get_enemy(0).phase_thresholds[limit]) + 2)
	d.open_guard()
	await d.wait(0.4)
	shot(id)
	await strike(0, 3.8)
	out()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(21): return
	d.captions = false
	d.show_cursor(false)
	d.quiet = true

	var solo := {"napoleon": ["스트라이크", "스트라이크", "스트라이크", "디펜드"]}
	await d.cut(solo, ["japanese.gashadokuro"], "japanese", 1, 2)
	d.hp(0, 40)
	await d.play("스트라이크", 0, 0.6)
	await d.play("스트라이크", 0, 0.6)
	await d.wait(0.6)
	shot("bones")
	await d.end_turn()
	await d.my_turn()
	out()
	await d.cut(solo, ["norse.skoll", "norse.ice_wolf", "norse.ice_wolf"], "norse")
	d.hp(1, 5)
	shot("wolves")
	await d.play("스트라이크", 1, 2.0)
	out()
	await d.cut({"yi_sun_sin": ["디펜드", "스트라이크", "디펜드", "스트라이크"]}, ["greek.medusa"], "greek")
	shot("medusa")
	await d.play("스트라이크", 0, 1.6)
	out()
	await boss("greek.hydra", 1, 1)
	await boss("norse.surtr", 2, 1)
	await boss("egyptian.ra_horakhty", 3, 1)
	await boss("japanese.shuten_doji", 2, 2)
	await boss("japanese.yamata_no_orochi", 3, 2, 1)
	d.finish()
