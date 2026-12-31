extends SceneTree
# 새 이름, 영웅 소개·해금 조건, 지도 범례, 상점 회복, 메뉴 문구, 내보내기 아이콘을 실제 화면으로 검사한다.

const HeroRegistry := preload("res://resources/heroes/hero_registry.gd")
const RelicData := preload("res://resources/relics/relics.gd")
const LOCALES := ["ko", "en", "fr", "it", "es", "ja", "el", "zh", "zh_TW", "ru", "pt", "pl", "de"]
const OLD_NAMES := ["스트라이크", "디펜드", "버닝 블러드", "Strike", "Defend", "Burning Blood"]

var _passed := 0
var _failed := 0


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	_test_names()
	_test_relic_texts()
	_test_export_info()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		await _test_hero_select(locale)
		await _test_map(locale)
	TranslationServer.set_locale("ko")
	await _test_menu()
	_test_shop_heal()
	print("Names and screens: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _test_names() -> void:
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		for hero_id: String in HeroRegistry.all_hero_ids():
			for kind: String in ["strike", "defend"]:
				var key := "card.%s.%s.name" % [hero_id, kind]
				_check(tr(key) != key and tr(key) not in OLD_NAMES, "%s %s 새 이름" % [locale, key])
		_check(tr("relic.burning_blood.name") not in OLD_NAMES, "%s 유물 새 이름" % locale)
	# 저장 파일이 쓰는 내부 이름은 그대로다
	var ids: Array = RelicData.build_pool().map(func(r: Resource) -> String: return r.relic_name)
	_check("relic.burning_blood.name" in ids, "유물 내부 이름은 그대로다")


func _test_relic_texts() -> void:
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		_check(
			tr("relic.war_drum.desc") != tr("relic.tacticians_map.desc"),
			"%s 전쟁 북과 전술가의 지도 설명이 다르다" % locale
		)


func _test_export_info() -> void:
	var folder := ProjectSettings.globalize_path("res://")
	if not FileAccess.file_exists(folder.path_join("export_presets.cfg")):
		folder = DirAccess.open("res://").read_link("tests").get_base_dir()
	var cfg := ConfigFile.new()
	_check(cfg.load(folder.path_join("export_presets.cfg")) == OK, "내보내기 설정을 읽는다")
	for section: String in ["preset.1.options", "preset.2.options"]:
		_check(cfg.get_value(section, "application/modify_resources", false), section + " 정보 기록")
		for key: String in ["icon", "company_name", "file_description", "copyright"]:
			_check(cfg.get_value(section, "application/" + key, "") != "", section + " " + key)
	var icon := FileAccess.get_file_as_string(folder.path_join("icon.svg"))
	_check(not icon.is_empty() and "#478cbf" not in icon, "아이콘이 Godot 기본 그림이 아니다")


func _test_hero_select(locale: String) -> void:
	var progress := root.get_node("ProgressManager")
	var scene: Node = load("res://scenes/hero_select/hero_select_scene.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var ids: Array = HeroRegistry.all_hero_ids()
	var taglines := scene.find_children("Tagline*", "Label", true, false)
	_check(_named(scene, "Tagline").size() == ids.size(), locale + " 영웅마다 소개가 있다")
	var locked := ids.filter(func(id: String) -> bool: return not progress.is_hero_unlocked(id))
	_check(not locked.is_empty(), "새 게임에는 잠긴 영웅이 있다")
	var unlocks := _named(scene, "UnlockCondition")
	_check(unlocks.size() == locked.size(), locale + " 잠긴 영웅마다 여는 방법이 있다")
	for label: Label in taglines + unlocks:
		_check(not label.text.contains("hero."), locale + " 번역된 글이다")
	for label: Label in _named(scene, "Tagline"):
		_check(label.get_line_count() <= 2, "%s 소개는 두 줄 안이다: %s" % [locale, label.text])
	var scroll: ScrollContainer = scene.find_children("*", "ScrollContainer", true, false)[0]
	var bar := scroll.get_v_scroll_bar()
	_check(bar.max_value <= bar.page, locale + " 영웅 여섯이 한 화면에 들어온다")
	await _capture("hero_select", locale)
	scene.queue_free()
	await process_frame


func _test_map(locale: String) -> void:
	var gm := root.get_node("GameManager")
	gm.start_run("napoleon", 1)
	var team := root.get_node("TeamManager")
	for id: String in ["cleopatra", "yi_sun_sin"]:
		team.add_hero(HeroRegistry.make_hero(id))
	gm.claim_awakening_line()  # 첫 진입 이야기 막이 지도를 덮지 않게 한다
	gm.claim_realm_intro()
	var scene: Node = load("res://scenes/map/map_scene.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var legend: Control = scene.find_child("MapLegend", true, false)
	_check(legend != null, locale + " 지도에 범례가 있다")
	var rows := legend.find_children("*", "HBoxContainer", true, false)
	_check(rows.size() == 6, "방 여섯 가지를 풀이한다")
	for row: Node in rows:
		_check((row.get_child(0) as TextureRect).texture != null, "범례 그림이 있다")
		_check(not (row.get_child(1) as Label).text.begins_with("ui."), "범례 글이 번역됐다")
	var area := legend.get_global_rect()
	_check(root.get_visible_rect().encloses(area), locale + " 범례가 화면 안이다")
	for label: Label in scene.find_children("*", "Label", true, false):
		if not legend.is_ancestor_of(label) and label.is_visible_in_tree():
			_check(
				not area.intersects(label.get_global_rect()),
				"%s 범례가 다른 글과 겹치지 않는다: %s" % [locale, label.text]
			)
	for button: Button in scene.find_children("*", "Button", true, false):
		_check(not area.intersects(button.get_global_rect()), "범례가 방을 가리지 않는다")
	await _capture("map", locale)
	scene.queue_free()
	await process_frame


func _test_menu() -> void:
	var scene: Node = load("res://scenes/main_menu/main_menu_scene.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	for label: Label in scene.find_children("*", "Label", true, false):
		_check("UNSIGNED" not in label.text, "메뉴에 임시 문구가 없다")
	await _capture("main_menu", "ko")
	scene.queue_free()
	await process_frame


func _test_shop_heal() -> void:
	var gm := root.get_node("GameManager")
	var shop: Dictionary = gm.generate_shop_inventory()
	_check(shop.heal_amount == 10 and shop.heal_price == 30, "상점은 30골드에 체력 10을 회복한다")


func _named(scene: Node, prefix: String) -> Array:
	return scene.find_children("*", "Label", true, false).filter(
		func(l: Node) -> bool: return l.name.trim_prefix("@").begins_with(prefix)
	)


func _capture(scene_name: String, locale: String) -> void:
	var folder := OS.get_environment("STSL_SHOTS")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	for i in 20:
		await process_frame
	var path := folder.path_join("%s_%s.png" % [scene_name, locale])
	root.get_texture().get_image().save_png(path)


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL " + message)
