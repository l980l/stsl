extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(17):
		return
	var t := "도감"
	for c in CardCatalog.get_all_cards():
		d.pm.discover_card(c.owner_id + "|" + c.card_name)
	for r in RelicCatalog.get_all_relics():
		d.pm.discover_relic(r.relic_name)
	for m in load("res://resources/monster_catalog.gd").get_all_monsters():
		d.pm.discover_monster(m.enemy_name)
	await d.go("res://scenes/main_menu/main_menu_scene.tscn")
	await d.press(d.button("도감"))
	await d.wait(1.0)
	await d.cap("한 번 만난 카드와 렐릭, 몬스터는 *도감*에 남아요. 카드 216장, 몬스터 193종을 다 모으면 이런 모습이에요.", t, "bottom")
	await d.wheel(10, Vector2(1100, 600))
	await d.read()
	await d.wheel(-10)
	await d.cap("영웅, 희귀도, 종류, 비용별로 골라 볼 수 있고, 이름이나 효과로 *검색*도 돼요.", t, "bottom")
	var ov: Node = d.scene().get_node("CodexOverlay")
	await d.press(d.button("검객", ov))
	await d.wait(1.6)
	await d.press(d.button("검객", ov))
	await d.hover(ov._search_edit)
	ov._search_edit.text = "독"
	ov._search_edit.text_changed.emit("독")
	await d.wait(2.6)
	await d.read()
	ov._search_edit.text = ""
	ov._search_edit.text_changed.emit("")
	await d.press(d.button("렐릭", ov))
	await d.wait(0.8)
	await d.cap("*렐릭*은 45개예요. 센 만큼 대가가 따르는 저주 렐릭도 있어요.", t, "bottom")
	await d.wheel(8, Vector2(1100, 600))
	await d.read()
	await d.press(d.button("몬스터", ov))
	await d.wait(0.8)
	await d.cap("*몬스터*는 신화별로 모여 있어요. 변신하는 적은 변신한 모습도 볼 수 있어요.", t, "bottom")
	await d.wheel(22, Vector2(1100, 600))
	await d.read()
	await d.wait(0.6)
	d.finish()
