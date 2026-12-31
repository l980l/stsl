extends SceneTree
var d: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(15):
		return
	d.party(
			{
				"napoleon": ["정찰", "맞서는 일격", "맞서는 일격", "버텨 내기", "버텨 내기", "경기병 돌격", "일기당천", "카운터"],
				"cleopatra": ["독침", "독의 향연", "유혹", "버텨 내기", "맞서는 일격"],
			}
	)
	d.gm._awakening_shown_run = true
	d.gm._realm_intro_act = 1

	var t := "상점"
	d.gm.gold = 900
	for h in d.tm.heroes:
		d.tm._hero_hp[h.hero_id] = 30
	await d.go("res://scenes/shop/shop_scene.tscn")
	await d.cap("카드와 렐릭을 팔아요. *렐릭*은 갖고만 있어도 효과가 나요.", t, Vector2(24, 930), 780)
	var buys: Array = d.scene().find_children("*", "Button", true, false).filter(
			func(b: Button) -> bool: return b.is_visible_in_tree() and b.text == root.tr(
					"ui.shop.btn_buy_simple"
			)
	)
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
	await d.cap(
			"*체력 회복*, 카드 *제거*와 *강화*도 돼요. 안 쓰는 카드를 빼면 좋은 카드가 손에 더 자주 들어와요.", t, Vector2(24, 930), 780
	)
	var svc: Array = d.scene().find_children("*", "Label", true, false).filter(
			func(l: Label) -> bool: return l.text in [
				root.tr("ui.shop.svc_heal_name"),
				root.tr("ui.shop.svc_remove_name"),
				root.tr("ui.shop.svc_upgrade_name"),
			]
	)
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
