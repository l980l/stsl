extends SceneTree

# 상점 머리말·영웅 전용 표시 점검. 실행: bash tools/run_live_balance_checks.sh test_shop_labels
# 작은 영어 머리말(— MARKET — 등)은 디자인 장식으로 두고, 뜻을 읽어야 하는 곳만 번역한다(2026-12-21 사용자 결정).
# 1) 상점 칸 머리말(카드·렐릭·기타 서비스)은 13개 언어 모두 번역이 붙어 있다. 전에는 카드·렐릭만 영어로 박혀 있었다.
# 2) 영웅 전용 유물 표시는 영웅 ID 대신 번역된 실제 인물 이름을 쓴다. 전에는 'GENGHIS_KHAN ONLY'처럼 밑줄까지 보였다.
# 3) 그 표시가 칸(288px)에 글자 크기 하한(FS_SMALL)으로 들어간다. 한 줄 칸이라 넘치면 패널 밖으로 삐져나간다.

const SHOP_SCRIPT := "res://scenes/shop/shop_scene.gd"
const HERO_REGISTRY := "res://resources/heroes/hero_registry.gd"
const BOUND_LABEL_W := 288.0   # shop_scene.gd의 bound_lbl.size.x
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
			var figure_key := "hero.%s.figure" % hero_id
			var who := String(TranslationServer.translate(figure_key))
			_check(who != figure_key, "%s: %s 번역이 없다" % [loc, figure_key])
			var text: String = shop.hero_only_text(hero_id)
			_check(not text.contains("_") and text.contains(who), "%s: 영웅 전용 표시가 이상하다: %s" % [loc, text])
			var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_check(w <= BOUND_LABEL_W, "%s: '%s'가 %dpx라 칸(%dpx)을 넘는다" % [loc, text, int(w), int(BOUND_LABEL_W)])
	locale.set_locale(prev)

	print("Shop labels: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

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
