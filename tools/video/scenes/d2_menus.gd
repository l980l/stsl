extends SceneTree
# 데모 영상용 장면. MARK IN 과 OUT 사이만 잘라 쓴다(edit.py).
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func shot(name: String) -> void: d.mark("IN " + name)
func out() -> void: d.mark("OUT")
func card(name: String, big: String, small: String, seconds: float) -> void:
	shot(name)
	d.title("", big, small, seconds)
	d._card.pivot_offset = Vector2(960, 540)
	d._card.scale = Vector2(1.5, 1.5)
	await d.wait(seconds)
	out()
	d._card.queue_free()
	d._card = null
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(21): return
	d.captions = false
	d.show_cursor(false)
	d.quiet = true

	await d.wait(0.5)
	await card("t1", "신화가 적이라면", "누구와 함께 싸우시겠습니까?", 2.6)
	await card("t2", "역사 속 영웅 여섯 명", "저마다 다른 덱, 다른 싸움", 1.9)
	await card("t3", "216장의 카드", "모으고, 강화하고, 조합하세요", 1.9)
	await card("t4", "193종의 몬스터", "신화마다 싸우는 법이 다릅니다", 1.9)
	await card("t5", "신들은 모습을 바꿉니다", "열여덟 명의 보스", 1.9)
	await card("end", "Of Myth and Memory", "덱빌딩 로그라이크", 4.5)
	for h in ["joan_of_arc", "genghis_khan", "musashi"]: d.pm.unlock_hero(h)
	d.pm.mark_chapter_cleared(1)
	await d.go("res://scenes/hero_select/hero_select_scene.tscn")
	await d.wait(3.4)
	shot("select")
	for spot in [Vector2(618, 460), Vector2(951, 460), Vector2(1284, 460), Vector2(1284, 840), Vector2(951, 840), Vector2(618, 840)]:
		await d.move(spot, 0.2)
		await d.wait(0.25)
	out()
	for c in CardCatalog.get_all_cards(): d.pm.discover_card(c.owner_id + "|" + c.card_name)
	await d.go("res://scenes/main_menu/main_menu_scene.tscn")
	d.scene()._on_codex()
	await d.wait(2.0)
	await d.move(Vector2(1100, 600))
	shot("codex")
	await d.wheel(30)
	out()
	d.party({"napoleon": ["스트라이크", "디펜드"], "cleopatra": ["독침"], "yi_sun_sin": ["디펜드"]})
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1
	await d.go("res://scenes/map/map_scene.tscn")
	await d.wait(0.6)
	var sc: ScrollContainer = d.scene()._map_scroll
	shot("map")
	create_tween().tween_property(sc, "scroll_vertical", 0, 2.6).set_trans(Tween.TRANS_SINE)
	await d.wait(2.8)
	out()
	d.finish()
