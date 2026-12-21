extends SceneTree

# 언어별 글꼴 점검. 실행: bash tools/run_live_balance_checks.sh test_locale_fonts
# 그리스어 화면에서 한 단어 안에 글꼴이 섞이지 않게 한다(2026-12-21). 라틴 글꼴(Cinzel·IM Fell·Space Mono)과
# 옛 그리스어 제목 글꼴(Cormorant Garamond)은 그리스 글자를 Δ·Ω·μ·π 몇 개만 가져서, 이 글자만 다른 글꼴로 그려졌다.
# 1) 장면 코드는 assets/fonts의 글꼴 파일을 직접 불러 쓰지 않고 SacredTheme.font_for_file()을 거친다.
#    라틴 글자만 그리는 곳은 아래 허용 목록에 이유와 함께 둔다.
# 2) 그리스어에서 쓰는 글꼴(테마 글꼴, font_for_file()이 주는 글꼴, 영웅 이름 글꼴)은 주 글꼴이 그리스 글자
#    69자를 모두 가진다. 주 글꼴에 있는 글자는 대체 글꼴보다 먼저 쓰이므로, 몇 자만 가지면 그 글자만 튄다.
# 3) 다른 언어에서는 font_for_file()이 원래 파일을 그대로 돌려준다. 그리스어 말고는 화면이 바뀌지 않는다.

const ROOTS := ["res://scenes", "res://autoload"]
const FONT_DIR := "res://assets/fonts/"
# 글꼴 파일을 직접 불러도 되는 곳.
const ALLOWED_DIRECT := {
	"res://autoload/sacred_theme.gd": "언어별 글꼴 표를 가진 곳",
	"res://scenes/vfx/boss_death.gd": "보스 처치 연출의 \"Fallen\"(라틴 글자)만 그린다",
	"res://scenes/card/card_scene_v2.tscn": "카드 비용 숫자만 그린다",
}
# 현대 그리스어에 쓰는 69자: U+0386~U+03CE에서 문장부호·빈 자리를 뺀 대소문자, 끝 시그마, 강세 붙은 글자.
const GREEK_FROM := 0x0386
const GREEK_TO := 0x03CE
const GREEK_GAPS := [0x0387, 0x038B, 0x038D, 0x03A2]
# 그리스어 말고 원래 파일을 그대로 써야 하는 언어(라틴·한중일·키릴 대표).
const OTHER_LOCALES := ["ko", "en", "ja", "ru"]

var passed := 0
var failed := 0
var _call := RegEx.create_from_string("font_for_file\\(\"([^\"]+)\"\\)")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var theme_node: Node = root.get_node("SacredTheme")
	var locale: Node = root.get_node("LocaleManager")
	var consts: Dictionary = theme_node.get_script().get_script_constant_map()
	var file_roles: Dictionary = consts["_LATIN_FILE_ROLES"]

	print("[LocaleFonts] 글꼴 표의 파일이 모두 있다")
	var tables: Array = [consts["_LATIN_FONTS"]]
	for loc in consts["_LOCALE_FONTS"]:
		tables.append(consts["_LOCALE_FONTS"][loc])
	for table in tables:
		for role in table:
			_check(ResourceLoader.exists(FONT_DIR + table[role]), "글꼴 파일이 없다: %s" % table[role])

	print("[LocaleFonts] 장면 코드는 글꼴 파일을 직접 부르지 않고 font_for_file()을 쓴다")
	for root_dir in ROOTS:
		for path in _files(root_dir):
			var src := FileAccess.get_file_as_string(path)
			if not ALLOWED_DIRECT.has(path):
				_check(not src.contains(FONT_DIR), "%s: 글꼴 파일을 직접 부른다. SacredTheme.font_for_file()을 쓴다" % path)
			for m in _call.search_all(src):
				_check(file_roles.has(m.get_string(1)),
					"%s: font_for_file(\"%s\")는 _LATIN_FILE_ROLES에 없는 파일이다" % [path, m.get_string(1)])

	var prev: String = locale.current_locale
	print("[LocaleFonts] 그리스어: 주 글꼴이 그리스 글자 69자를 모두 가진다")
	locale.set_locale("el")
	var fonts := {}   # 이름 → Font
	var th: Theme = theme_node.theme
	fonts["테마 기본"] = th.default_font
	for type in th.get_font_type_list():
		for font_name in th.get_font_list(type):
			fonts["테마 %s/%s" % [type, font_name]] = th.get_font(font_name, type)
	for file in file_roles:
		fonts["font_for_file %s" % file] = theme_node.font_for_file(file)
	for hero_id in consts["_HERO_COUNTRY"]:
		fonts["영웅 이름 %s" % hero_id] = theme_node.get_hero_font(hero_id)
	for key in fonts:
		var missing := _missing_greek(fonts[key])
		_check(missing == "", "%s: 주 글꼴에 없는 그리스 글자 %s" % [key, missing])

	print("[LocaleFonts] 다른 언어: font_for_file()이 원래 파일을 그대로 준다")
	for loc in OTHER_LOCALES:
		locale.set_locale(loc)
		for file in file_roles:
			_check(theme_node.font_for_file(file) == load(FONT_DIR + file), "%s: %s 대신 다른 글꼴을 준다" % [loc, file])
	locale.set_locale(prev)

	print("Locale fonts: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL ", msg)

# 주 글꼴(대체 글꼴 말고)에 없는 그리스 글자를 모아 돌려준다. 다 있으면 "".
func _missing_greek(font: Font) -> String:
	if font == null:
		return "(글꼴 없음)"
	var ts := TextServerManager.get_primary_interface()
	var primary: RID = font.get_rids()[0]
	var out := ""
	for cp in range(GREEK_FROM, GREEK_TO + 1):
		if cp in GREEK_GAPS:
			continue
		if not ts.font_has_char(primary, cp):
			out += char(cp)
	return out

func _files(dir_path: String) -> Array:
	var out: Array = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(_files(dir_path.path_join(sub)))
	for f in dir.get_files():
		if f.get_extension() in ["gd", "tscn", "tres"]:
			out.append(dir_path.path_join(f))
	return out
