extends SceneTree

# 번역 문구 정적 점검. 실행: bash tools/run_live_balance_checks.sh test_localized_text
# 1) 플레이어에게 보이는 코드(scenes·autoload)에 한국어 문구를 직접 쓰지 않는다. 문구는 번역 키(tr)로
#    읽어야 영어 화면에 한국어가 남지 않는다. 주석, 로그 출력, 디버그 빌드 전용 코드, 아래 허용 목록은 뺀다.
# 2) 번역 CSV의 모든 언어 칸이 차 있고, 한국어와 같은 서식 자리를 가진다. %s·%d 같은 자리는 `%` 서식이
#    순서대로 채우므로 순서까지 같아야 하고, {amount} 같은 자리는 replace로 채우므로 이름만 같으면 된다.
# 3) 번체 중국어(zh_TW) 칸에 간체 글자가 없다. 2026-12-21까지 번체 칸 2,089개 중 911개에 간체가 섞여 있었다
#    (OpenCC 사전으로 바꾸고 뜻이 갈리는 글자는 손으로 확인함). 글자 목록과 만든 방법은 ZH_TW_SIMPLIFIED에 있다.
# 4) 번체 중국어 칸에 대만에서 쓰지 않는 본토식 낱말이 없다(ZH_TW_MAINLAND_WORDS). 글자는 번체여도 낱말이
#    본토식이던 칸이 9개 있었다(2026-12-21, 主菜單·設置·恢復默認·幾率·光標 등).

const ROOTS := ["res://scenes", "res://autoload"]
# 디버그 빌드에서만 보이는 화면·도구.
const EXCLUDED := ["res://scenes/debug", "res://autoload/debug_manager.gd"]
# 일부러 둔 한국어: 그 줄에 들어 있는 글자 조각.
const ALLOWED_TEXT := {
	"res://autoload/locale_manager.gd": ["\"한국어\""],  # 언어 고르기에 쓰는 그 언어 고유의 이름
	"res://autoload/sacred_theme.gd": ["shader_type"],  # 셰이더 소스 문자열 안의 주석
	"res://scenes/battle/debug/battle_debug_tools.gd": ["[DEBUG]"],  # Shift+H 디버그 안내(디버그 빌드 전용)
}
# 일부러 둔 한국어: 디버그 빌드에서만 불리는 함수.
const ALLOWED_FUNCS := {
	"res://scenes/battle/debug/battle_debug_tools.gd": [
		"_open_enemy_hp_dialog",
		"_open_hero_slot_hp_dialog",
		"_open_hp_dialog",
	],
}
const CSV_DIR := "res://resources/translations"
const ZH_TW_SIMPLIFIED := "res://tests/zh_tw_simplified_chars.txt"
# 본토식 낱말 → 대만식 낱말. 다른 뜻으로도 쓰는 낱말(設置 '설치하다', 打開 '열다', 關閉 '닫다')은 넣지 않는다.
const ZH_TW_MAINLAND_WORDS := {"菜單": "選單", "默認": "預設", "幾率": "機率", "光標": "游標"}

var passed := 0
var failed := 0
var _zh_simplified := {}  # 글자 → true
var _zh_tw_cells := 0
var _log_call := RegEx.create_from_string("\\b(print\\w*|push_warning|push_error|assert)\\(")
var _func_decl := RegEx.create_from_string("^(static\\s+)?func\\s+(\\w+)")
var _fmt_slot := RegEx.create_from_string("%(?:%|[-+0-9.]*[sdfi])")
var _name_slot := RegEx.create_from_string("\\{[a-z_0-9]+\\}")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("[LocalizedText] 코드에 박힌 한국어 문구")
	for root_dir in ROOTS:
		for path in _scripts(root_dir):
			_check_script(path)
	print("[LocalizedText] 번역 CSV 서식 자리, 번체 중국어 칸의 간체 글자")
	_zh_simplified = _load_chars(ZH_TW_SIMPLIFIED)
	if _zh_simplified.size() < 1000:
		failed += 1
		printerr("FAIL: 간체 글자 목록이 비었거나 짧다 (%d자): %s" % [_zh_simplified.size(), ZH_TW_SIMPLIFIED])
	for path in _csv_files():
		_check_csv(path)
	print("  번체 중국어 칸 %d개를 간체 글자 %d자와 대조" % [_zh_tw_cells, _zh_simplified.size()])
	print("Localized text: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _check_script(path: String) -> void:
	var src := FileAccess.get_file_as_string(path)
	if not _has_hangul(src):
		passed += 1
		return
	var lines := src.split("\n")
	var funcs: Array = []  # 줄마다 그 줄이 속한 최상위 함수 이름
	var current := ""
	for line in lines:
		var m := _func_decl.search(line)
		if m != null:
			current = m.get_string(2)
		funcs.append(current)
	var bad := 0
	for lit in _string_literals(src):
		var line_no: int = lit[0]
		if not _has_hangul(lit[1]):
			continue
		var line: String = lines[line_no - 1]
		if _log_call.search(line) != null or _allowed(path, line, funcs[line_no - 1]):
			continue
		bad += 1
		printerr("FAIL: %s:%d 한국어 문구를 직접 씀: %s" % [path, line_no, line.strip_edges()])
	if bad == 0:
		passed += 1
	else:
		failed += bad


func _allowed(path: String, line: String, func_name: String) -> bool:
	for piece in ALLOWED_TEXT.get(path, []):
		if line.contains(piece):
			return true
	return func_name in ALLOWED_FUNCS.get(path, [])


# 문자열 리터럴을 [시작 줄 번호, 내용]으로 모은다. 주석은 건너뛰고, 따옴표 세 개짜리 여러 줄 문자열도 읽는다.
func _string_literals(src: String) -> Array:
	var out: Array = []
	var i := 0
	var line := 1
	var n := src.length()
	while i < n:
		var c := src[i]
		if c == "\n":
			line += 1
			i += 1
		elif c == "#":
			while i < n and src[i] != "\n":
				i += 1
		elif c == "\"" or c == "'":
			var quote := c.repeat(3) if src.substr(i, 3) == c.repeat(3) else c
			var start_line := line
			var buf := ""
			i += quote.length()
			while i < n:
				if src[i] == "\\" and i + 1 < n:
					buf += src.substr(i, 2)
					i += 2
					continue
				if src.substr(i, quote.length()) == quote:
					i += quote.length()
					break
				if src[i] == "\n":
					line += 1
				buf += src[i]
				i += 1
			out.append([start_line, buf])
		else:
			i += 1
	return out


func _check_csv(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var header := f.get_csv_line()
	var row_no := 1
	while not f.eof_reached():
		var row := f.get_csv_line()
		row_no += 1
		if row.size() <= 1 and (row.is_empty() or row[0] == ""):
			continue
		var where := "%s:%d %s" % [path.get_file(), row_no, row[0]]
		if row.size() != header.size():
			failed += 1
			printerr("FAIL: %s 칸 수 %d (머리줄 %d)" % [where, row.size(), header.size()])
			continue
		var ko_fmt := _fmt_slots(row[1])
		var ko_names := _name_slots(row[1])
		var ok := true
		for col in range(1, row.size()):
			var lang: String = header[col]
			if row[col].strip_edges() == "":
				ok = false
				printerr("FAIL: %s %s 칸이 비었음" % [where, lang])
			elif _fmt_slots(row[col]) != ko_fmt:
				ok = false
				printerr(
						"FAIL: %s %s 서식 자리 %s (한국어 %s)" % [
							where,
							lang,
							_fmt_slots(row[col]),
							ko_fmt,
						]
				)
			elif _name_slots(row[col]) != ko_names:
				ok = false
				printerr(
						"FAIL: %s %s 이름 자리 %s (한국어 %s)" % [
							where,
							lang,
							_name_slots(row[col]),
							ko_names,
						]
				)
			elif lang == "zh_TW":
				_zh_tw_cells += 1
				var simplified := _simplified_in(row[col])
				if simplified != "":
					ok = false
					printerr("FAIL: %s zh_TW 칸에 간체 글자 %s: %s" % [where, simplified, row[col]])
				for word in ZH_TW_MAINLAND_WORDS:
					if row[col].contains(word):
						ok = false
						printerr(
								"FAIL: %s zh_TW 칸에 본토식 낱말 %s (대만식 %s): %s" % [
									where,
									word,
									ZH_TW_MAINLAND_WORDS[word],
									row[col],
								]
						)
		if ok:
			passed += 1
		else:
			failed += 1


# '#'로 시작하는 줄을 뺀 모든 글자(공백 제외)를 모은다.
func _load_chars(path: String) -> Dictionary:
	var out := {}
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("#"):
			continue
		for i in line.length():
			if line[i].strip_edges() != "":
				out[line[i]] = true
	return out


func _simplified_in(text: String) -> String:
	var found := ""
	for i in text.length():
		if _zh_simplified.has(text[i]) and not found.contains(text[i]):
			found += text[i]
	return found


func _fmt_slots(text: String) -> Array:
	var out: Array = []
	for m in _fmt_slot.search_all(text):
		if m.get_string() != "%%":
			out.append(m.get_string())
	return out


func _name_slots(text: String) -> Array:
	var out: Array = []
	for m in _name_slot.search_all(text):
		if not out.has(m.get_string()):
			out.append(m.get_string())
	out.sort()
	return out


# 한글 음절(가~힣)이나 낱자(ㄱ~ㅣ)가 들어 있는지.
func _has_hangul(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 0xAC00 and c <= 0xD7A3) or (c >= 0x3131 and c <= 0x318E):
			return true
	return false


func _scripts(dir_path: String) -> Array:
	var out: Array = []
	if dir_path in EXCLUDED:
		return out
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for file in dir.get_files():
		var path := dir_path.path_join(file)
		if file.ends_with(".gd") and not path in EXCLUDED:
			out.append(path)
	for sub in dir.get_directories():
		out.append_array(_scripts(dir_path.path_join(sub)))
	return out


func _csv_files() -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(CSV_DIR):
		if file.ends_with(".csv"):
			out.append(CSV_DIR.path_join(file))
	return out
