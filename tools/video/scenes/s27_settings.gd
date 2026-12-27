extends SceneTree
var d: RefCounted
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	d = load("res://tools/video/director.gd").new(self)
	if not d.start(18): return
	var t := "설정"
	for c in CardCatalog.get_all_cards(): d.pm.discover_card(c.owner_id + "|" + c.card_name)
	await d.go("res://scenes/main_menu/main_menu_scene.tscn")
	d.scene().find_child("SettingsButton", true, false)._on_pressed()
	var ov: Node = d.scene().get_node("SettingsOverlay")
	await d.wait(0.8)
	await d.cap("소리와 화면 크기, 그래픽, *전투 연출 속도*를 바꿀 수 있습니다.", t, "bottom")
	for key in ov._tab_btns:
		await d.press(ov._tab_btns[key])
		await d.wait(1.5)
	await d.read()
	await d.cap("게임은 *13개 언어*를 지원합니다.", t, "bottom")
	await d.wait(1.6)
	ov.visible = false
	for code in ["en", "ja", "zh", "fr", "de", "ru", "ko"]:
		root.get_node("LocaleManager").set_locale(code)
		reload_current_scene()
		await d.wait(1.0)
	await d.read()
	await d.wait(0.6)
	d.finish()
