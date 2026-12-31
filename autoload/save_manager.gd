# autoload/save_manager.gd
class_name SaveManagerClass
extends Node

# UNSUPPORTED 는 더 새로운 게임이 쓴 저장처럼 파일은 멀쩡하지만 이 버전이 못 여는 것이다.
enum LoadResult { OK, MISSING, DAMAGED, UNSUPPORTED }

const SAVE_PATH := "user://save.json"
const CombatScale = preload("res://resources/balance/combat_scale.gd")
const SafeFile := preload("res://autoload/safe_file.gd")
const SaveShape := preload("res://autoload/save_shape.gd")

# Keep the container version stable: this is a units migration inside the
# established v2 format.  A legacy v2 file has no combat_unit_version.
const COMBAT_UNIT_VERSION := 2

# 마지막 load_save 가 실패한 까닭과, 깨진 파일을 보관한 이름. 메뉴가 안내할 때 읽는다.
var last_result: LoadResult = LoadResult.OK
var kept_name := ""


func save() -> void:
	# autoload는 Engine 싱글톤이 아니라 /root 아래 노드 — get_node_or_null로 접근
	var _gm: Node = get_node_or_null("/root/GameManager")
	var _tm: Node = get_node_or_null("/root/TeamManager")
	var _dm: Node = get_node_or_null("/root/DeckManager")
	if _gm == null or _tm == null or _dm == null:
		return
	# Practice battles must never overwrite the player's resumable run.
	if _gm.tutorial_lesson_id != "" or _gm.practice_run:
		return
	var data := {
		"version": 2,
		"combat_unit_version": COMBAT_UNIT_VERSION if CombatScale.enabled() else 1,
		"game_manager": _gm.to_dict(),
		"team_manager": _tm.to_dict(),
		"deck_manager": _dm.to_dict(),
		"relics": _serialize_relics(_gm),
	}
	# 이어하기를 누르지 않고 새 게임을 시작해도, 못 여는 저장을 덮어써 없애지 않는다.
	if FileAccess.file_exists(SAVE_PATH) and _inspect(SAVE_PATH) != LoadResult.OK:
		SafeFile.set_aside(SAVE_PATH)
	SafeFile.write_text(SAVE_PATH, JSON.stringify(data))


func load_save() -> bool:
	kept_name = ""
	last_result = LoadResult.MISSING if not has_save() else _inspect(SAVE_PATH)
	if last_result == LoadResult.DAMAGED:
		kept_name = SafeFile.set_aside(SAVE_PATH)
		if SafeFile.recover(SAVE_PATH) and _inspect(SAVE_PATH) == LoadResult.OK:
			last_result = LoadResult.OK
	if last_result != LoadResult.OK:
		return false
	var data := prepare_for_load(SafeFile.read_dict(SAVE_PATH))
	var _gm: Node = get_node_or_null("/root/GameManager")
	var _tm: Node = get_node_or_null("/root/TeamManager")
	var _dm: Node = get_node_or_null("/root/DeckManager")
	if _gm == null or _tm == null or _dm == null:
		return false
	_gm.from_dict(data["game_manager"])
	_tm.from_dict(data["team_manager"])
	_dm.from_dict(data["deck_manager"])
	_deserialize_relics(_gm, data.get("relics", []))
	return true


func _inspect(path: String) -> LoadResult:
	var data: Variant = SafeFile.read_dict(path)
	if data == null or not (data.get("version") is float or data.get("version") is int):
		return LoadResult.DAMAGED
	if int(data["version"]) != 2:
		push_warning("[SaveManager] 세이브 버전 %s 미지원 — 원본을 보존합니다." % data["version"])
		return LoadResult.UNSUPPORTED
	# A file written by a newer combat-unit migration must not be interpreted
	# with older rules or removed. This branch deliberately fails closed.
	if int(data.get("combat_unit_version", 1)) > COMBAT_UNIT_VERSION:
		push_warning("[SaveManager] 전투 단위 버전 %s 미지원 — 원본을 보존합니다." % data["combat_unit_version"])
		return LoadResult.UNSUPPORTED
	return LoadResult.OK if SaveShape.is_playable(data) else LoadResult.DAMAGED


# Load-time only conversion for historical v2 saves.  The source file is left
# untouched; the next normal save writes the explicit small-unit marker.  This
# keeps a failed/aborted load from destructively rewriting user data.
static func prepare_for_load(data: Dictionary) -> Dictionary:
	var prepared: Dictionary = data.duplicate(true)
	if (
			not CombatScale.enabled()
			or int(prepared.get("combat_unit_version", 1)) >= COMBAT_UNIT_VERSION
	):
		return prepared
	var team_data: Dictionary = prepared.get("team_manager", {})
	for hero_data in team_data.get("heroes", []):
		if not (hero_data is Dictionary):
			continue
		hero_data["max_hp"] = CombatScale.amount(int(hero_data.get("max_hp", 0)))
		hero_data["current_hp"] = CombatScale.amount(int(hero_data.get("current_hp", 0)))
	prepared["team_manager"] = team_data
	prepared["combat_unit_version"] = COMBAT_UNIT_VERSION
	return prepared


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or SafeFile.recover(SAVE_PATH)


func clear_save() -> void:
	var _gm: Node = get_node_or_null("/root/GameManager")
	if _gm != null and _gm.practice_run:
		return
	SafeFile.remove(SAVE_PATH)


func _serialize_relics(_gm: Object) -> Array:
	var result := []
	for relic in _gm.relics:
		result.append({"relic_name": relic.relic_name})
	return result


func _deserialize_relics(_gm: Object, data: Array) -> void:
	_gm.relics.clear()
	var RelicData: GDScript = load("res://resources/relics/relics.gd")
	var pool: Array = RelicData.build_pool()
	for entry in data:
		var rname: String = entry["relic_name"]
		# 성스러운 두루마리는 이벤트 전용이라 build_pool에 없음 — 팩토리로 복원
		if rname.begins_with("relic.sacred_scroll_"):
			var n: int = rname.trim_prefix("relic.sacred_scroll_").trim_suffix(".name").to_int()
			if n >= 1 and n <= 3:
				_gm.relics.append(RelicData._make_sacred_scroll(n))
			continue
		for r in pool:
			if r.relic_name == rname:
				_gm.relics.append(r)
				break
