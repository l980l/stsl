extends SceneTree
# 배포 파일에서 카드·적·이벤트·영웅의 큰 원본은 빠지고, 게임이 읽는 그림은 남는지 내보내기 설정으로 검사한다.
# 카드 유형 그림(cardtypes)은 icon_utils.gd 와 card_scene_v2.tscn 이 읽으므로 빼면 안 된다.

const SOURCE_DIR := "res://assets/art/cards/"
const TYPE_DIR := "res://assets/art/cards/cardtypes/"
const CARD_DIR := "res://assets/card_art/"
const PixelSprite := preload("res://characters/pixel_sprite.gd")
# 도트 그림이 대신하는 원본 폴더와, 배포판이 그대로 읽는 폴더
const REPLACED_DIRS := [
	"res://assets/art/enemies/",
	"res://assets/art/events/",
	"res://assets/art/heroes/",
]
const KEPT_DIRS := ["ui", "chapters", "scenes", "backgrounds", "particles", "vfx"]

var _passed := 0
var _failed := 0


func _init() -> void:
	var text := FileAccess.get_file_as_string(
			ProjectSettings.globalize_path("res://").path_join("export_presets.cfg")
	)
	if text.is_empty():  # 격리 실행기는 폴더만 잇는다. tests/ 링크를 따라가 저장소의 설정을 읽는다.
		var real := DirAccess.open("res://").read_link("tests")
		text = FileAccess.get_file_as_string(real.get_base_dir().path_join("export_presets.cfg"))
	var cfg := ConfigFile.new()
	_check(not text.is_empty() and cfg.parse(text) == OK, "export_presets.cfg 를 읽는다")
	var cards := _files(CARD_DIR).filter(func(f: String) -> bool: return f.ends_with(".webp"))
	_check(cards.size() >= 224, "카드 그림이 224장 이상 있다 (%d)" % cards.size())
	# 원본을 빼려면 같은 이름의 도트 그림이 있어야 한다.
	var bare: Array = []
	for dir: String in REPLACED_DIRS:
		for f: String in _files(dir):
			var id := f.get_file().get_basename()
			if (
					f.ends_with(".png")
					and not (ResourceLoader.exists(
							"res://assets/pixel/art/events/%s.png" % id
					) if dir.ends_with(
							"events/"
					) else PixelSprite.has(id) and ResourceLoader.exists(PixelSprite.path(id)))
			):
				bare.append(f)
	_check(bare.is_empty(), "빼는 원본마다 도트 그림이 있다 (빠짐 %s)" % [bare.slice(0, 3)])
	var presets := 0
	for section in cfg.get_sections():
		if not cfg.has_section_key(section, "exclude_filter"):
			continue
		presets += 1
		var label: String = cfg.get_value(section, "name", section)
		var filters: PackedStringArray = String(
				cfg.get_value(section, "exclude_filter")
		).split(",", false)
		var included: PackedStringArray = String(
				cfg.get_value(section, "include_filter", "")
		).split(",", false)
		_check(
				_excluded("res://assets/licenses/third_party.txt", included),
				"%s: 라이선스 글을 함께 넣는다" % label
		)
		# 원본이 없는 체크아웃에서도 영웅 폴더가 빠졌는지 알 수 있게 카드 그림 경로를 원본 경로로 바꿔 본다.
		var sources := _files(SOURCE_DIR).filter(
				func(f: String) -> bool: return not f.begins_with(TYPE_DIR) and not f.ends_with(
						".gitkeep"
				)
		)
		for card: String in cards:
			sources.append(card.replace(CARD_DIR, SOURCE_DIR).get_basename() + ".png")
		for dir: String in REPLACED_DIRS:
			sources.append(dir + "sample.png")  # 원본이 없는 체크아웃에서도 폴더를 본다
			sources.append_array(_files(dir))
		var kept := sources.filter(func(f: String) -> bool: return not _excluded(f, filters))
		_check(kept.is_empty(), "%s: 원본이 빠진다 %s" % [label, kept.slice(0, 3)])
		var used: Array = cards.duplicate()
		for kind in ["attack", "skill", "power"]:
			used.append(TYPE_DIR + "card_type_%s.png" % kind)
		used.append_array(_files("res://assets/pixel/"))
		for dir: String in KEPT_DIRS:
			used.append("res://assets/art/%s/sample.png" % dir)
			used.append_array(_files("res://assets/art/%s/" % dir))
		var lost := used.filter(func(f: String) -> bool: return _excluded(f, filters))
		_check(lost.is_empty(), "%s: 게임이 읽는 그림은 남는다 %s" % [label, lost.slice(0, 3)])
	_check(presets == 3, "내보내기 설정이 세 개다 (%d)" % presets)
	print("Export filter: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed else 0)


func _excluded(path: String, filters: PackedStringArray) -> bool:
	for filter in filters:
		if path.trim_prefix("res://").matchn(filter.strip_edges()):
			return true
	return false


func _files(dir: String) -> Array:
	var out: Array = []
	for file in DirAccess.get_files_at(dir):
		out.append(dir + file)
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir + sub + "/"))
	return out


func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL " + message)
