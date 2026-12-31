extends SceneTree

# 상점 머리말·영웅 전용 표시 점검. 실행: bash tools/run_live_balance_checks.sh test_shop_labels
# 작은 영어 머리말(— MARKET — 등)은 디자인 장식으로 두고, 뜻을 읽어야 하는 곳만 번역한다(2026-12-21 사용자 결정).
# 1) 상점 칸 머리말(카드·렐릭·기타 서비스)은 13개 언어 모두 번역이 붙어 있다. 전에는 카드·렐릭만 영어로 박혀 있었다.
# 2) 영웅 전용 유물 표시는 영웅 ID 대신 번역된 별칭을 쓴다. 전에는 'GENGHIS_KHAN ONLY'처럼 밑줄까지 보였다.
# 3) 그 표시가 칸(288px)에 글자 크기 하한(FS_SMALL)으로 두 줄 안에 들어간다.
# 4) 실제 상점에 전용 유물을 모두 진열했을 때 표시가 칸 밖으로 나가거나 설명과 겹치지 않고, 설명이 잘리지 않는다.

const SHOP_SCRIPT := "res://scenes/shop/shop_scene.gd"
const HERO_REGISTRY := "res://resources/heroes/hero_registry.gd"
const BOUND_LABEL_W := 288.0  # shop_scene.gd의 bound_lbl.size.x
const SECTION_KEYS := ["ui.shop.sec_cards", "ui.shop.sec_relics", "ui.shop.sec_service"]

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var theme_node: Node = root.get_node("SacredTheme")
	var locale: Node = root.get_node("LocaleManager")
	var font_size: int = theme_node.get_script().get_script_constant_map()["FS_SMALL"]
	var locales: Array = locale.get_script().get_script_constant_map()["LOCALES"]
	var shop: GDScript = load(SHOP_SCRIPT)
	var heroes: Array = load(HERO_REGISTRY).all_hero_ids()
	var prev: String = locale.current_locale

	print("[ShopLabels] %d개 언어 × 영웅 %d명" % [locales.size(), heroes.size()])
	for loc in locales:
		locale.set_locale(loc)
		for key in SECTION_KEYS:
			var t := String(TranslationServer.translate(key))
			_check(t != key and t != "", "%s: %s 번역이 없다" % [loc, key])
		var font := _eyebrow_font(theme_node.theme)
		for hero_id in heroes:
			var name_key := "hero.%s.name" % hero_id
			var who := String(TranslationServer.translate(name_key))
			_check(who != name_key, "%s: %s 번역이 없다" % [loc, name_key])
			var text: String = shop.hero_only_text(hero_id)
			_check(
					not text.contains("_") and text.contains(who),
					"%s: 영웅 전용 표시가 이상하다: %s" % [loc, text]
			)
			var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			# 길면 상점이 두 줄로 놓는다. 두 줄 안에 들고, 한 낱말이 칸을 넘지 않아야 한다.
			var lines: int = (
					1
					if w <= BOUND_LABEL_W
					else roundi(
							font.get_multiline_string_size(
									text, HORIZONTAL_ALIGNMENT_LEFT, BOUND_LABEL_W, font_size
							).y / font.get_height(font_size)
					)
			)
			_check(lines <= 2, "%s: '%s'가 %d줄이다" % [loc, text, lines])
	await _check_panels(locale, locales)
	locale.set_locale(prev)

	for player in root.get_node("AudioManager").find_children(
			"*", "AudioStreamPlayer", true, false
	):
		player.stop()
		player.stream = null
	await create_timer(0.5).timeout
	print("Shop labels: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _check_panels(locale: Node, locales: Array) -> void:
	var relics: Array = load("res://resources/relics/relics.gd").build_pool().filter(
			func(r: Resource) -> bool: return r.owner_hero_id != ""
	)
	_check(relics.size() >= 10, "전용 유물이 %d개뿐이다" % relics.size())
	change_scene_to_file("res://scenes/shop/shop_scene.tscn")
	await process_frame
	await process_frame
	var shop: Node = current_scene
	shop._inventory["relics"] = relics
	for loc in locales:
		locale.set_locale(loc)
		shop._rebuild_ui()
		for i in 12:  # 글자 크기를 한 프레임에 하나씩 줄인다
			await process_frame
		var panels: Array = shop.get_children().filter(
				func(n: Node) -> bool: return n is Panel and n.has_node("OwnerTag")
		)
		_check(panels.size() == relics.size(), "%s: 전용 표시가 %d개다" % [loc, panels.size()])
		for panel: Panel in panels:
			var tag: Label = panel.get_node("OwnerTag")
			var box: Control = panel.get_node("Desc")
			var desc: Label = box.get_child(0)
			var what := "%s '%s'" % [loc, tag.text]
			_check(tag.size.x <= BOUND_LABEL_W + 0.5, "%s: 폭이 %d" % [what, tag.size.x])
			_check(
					tag.position.y + tag.get_line_count() * tag.get_line_height()
							<= box.position.y + 0.5
							and tag.get_line_count() <= 2,
					"%s: 설명과 겹친다 (%d줄)" % [what, tag.get_line_count()]
			)
			_check(
					desc.get_line_count() * desc.get_line_height() <= box.size.y + 0.5,
					"%s: 설명이 잘린다 (%d > %d) %s" % [
						what,
						desc.get_line_count() * desc.get_line_height(),
						box.size.y,
						desc.text,
					]
			)


func _check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL ", msg)


# bound_lbl은 theme_type_variation "EyebrowLabel"이고 글꼴을 따로 정하지 않는다.
func _eyebrow_font(th: Theme) -> Font:
	for type in ["EyebrowLabel", "Label"]:
		if th.has_font("font", type):
			return th.get_font("font", type)
	return th.default_font
