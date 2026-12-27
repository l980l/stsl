extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(15): return
	d.party({"napoleon": ["정찰", "스트라이크", "스트라이크", "디펜드", "디펜드", "경기병 돌격", "일기당천", "카운터"], "cleopatra": ["독침", "독의 향연", "유혹", "디펜드", "스트라이크"]})
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1

	var t := "상점"
	d.gm.gold = 900
	for h in d.tm.heroes: d.tm._hero_hp[h.hero_id] = 30
	await d.go("res://scenes/shop/shop_scene.tscn")
	await d.cap("상점에서는 카드와 렐릭을 삽니다. *렐릭*은 가지고 있으면 저절로 효과를 냅니다.", t, Vector2(24, 930), 780)
	var buys: Array = d.scene().find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and b.text == root.tr("ui.shop.btn_buy_simple"))
	for b in buys.slice(0, 3):
		await d.hover(b, Vector2(0, -160))
		await d.wait(1.0)
	await d.press(buys[1])
	await d.wait(1.0)
	await d.read()
	for b in buys.filter(func(x: Button) -> bool: return d.rect(x).position.y > 480).slice(0, 1):
		await d.press(b)
		await d.wait(1.0)
	d.cap_off()
	await d.wait(0.3)
	await d.cap("금화로 *파티를 회복*하거나 카드를 *지우고 강화*할 수도 있습니다. 덱은 얇을수록 원하는 카드가 자주 나옵니다.", t, Vector2(24, 930), 780)
	var svc: Array = d.scene().find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text in [root.tr("ui.shop.svc_heal_name"), root.tr("ui.shop.svc_remove_name"), root.tr("ui.shop.svc_upgrade_name")])
	for l in svc:
		await d.hover(l)
		await d.wait(1.0)
	await d.read()
	d.cap_off()
	d.scene()._open_removal(100)
	await d.wait(1.4)
	await d.move(Vector2(800, 520))
	await d.wait(1.4)
	await d.key(KEY_ESCAPE)
	await d.wait(0.6)
	await d.wait(0.6)
	d.finish()
