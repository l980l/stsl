# autoload/progress_manager.gd
class_name ProgressManagerClass
extends Node

signal hero_unlocked(hero_id: String)

const PROGRESS_PATH := "user://progress.json"
const _DEFAULT_HEROES := ["napoleon", "cleopatra", "yi_sun_sin"]
const Difficulty := preload("res://autoload/run/difficulty.gd")

var chapters_cleared: Array = []
var difficulty_cleared: int = 0  # 완주한 가장 높은 난이도
var difficulty_selected: int = 0  # 다음 판에 쓸 난이도
var unlocked_heroes: Array = []
var unlock_flags: Dictionary = {}
var run_count: int = 0  # 누적 런(각성) 횟수 — 스토리 변주("전에도 왔다")용. 영구 저장.
var discovered_cards: Array = []  # 도감 — 획득(보유)한 카드 키 목록. 영구 저장.
var seen_cards: Array = []  # 도감 — 관측(발견)만 한 카드 키 목록 (보상/상점 진열 등). 영구 저장.
var discovered_relics: Array = []  # 도감 — 획득(보유)한 렐릭 키(relic_name) 목록. 영구 저장.
var seen_relics: Array = []  # 도감 — 관측(발견)만 한 렐릭 키 목록 (보상/상점 진열 등). 영구 저장.
var discovered_monsters: Array = []  # 도감 — 전투에서 조우한 몬스터 키(enemy_name) 목록. 영구 저장.
var tutorial_completed: Array = []  # 완료한 튜토리얼 레슨 id 목록. 영구 저장.


func _ready() -> void:
	load_progress()


func reset_progress() -> void:
	chapters_cleared.clear()
	difficulty_cleared = 0
	difficulty_selected = 0
	unlocked_heroes = _DEFAULT_HEROES.duplicate()
	unlock_flags.clear()
	run_count = 0
	discovered_cards.clear()
	seen_cards.clear()
	discovered_relics.clear()
	seen_relics.clear()
	discovered_monsters.clear()
	tutorial_completed.clear()


# 런 시작 시 1회 호출 — 스토리 각성 라인 변주 기준.
func increment_run_count() -> void:
	run_count += 1
	save_progress()


# 도감 — 카드 획득(보유) 시 호출. 보유는 관측도 포함. 신규면 true + 저장.
func discover_card(card_id: String) -> bool:
	if card_id == "":
		return false
	var changed := false
	if card_id not in discovered_cards:
		discovered_cards.append(card_id)
		changed = true
	if card_id not in seen_cards:
		seen_cards.append(card_id)
		changed = true
	if changed:
		save_progress()
	return changed


# 도감 — 카드 관측(발견)만 했을 때 호출 (보상/상점 진열 등). 신규면 true + 저장.
func observe_card(card_id: String) -> bool:
	if card_id == "" or card_id in seen_cards:
		return false
	seen_cards.append(card_id)
	save_progress()
	return true


func is_card_discovered(card_id: String) -> bool:
	return card_id in discovered_cards


func is_card_seen(card_id: String) -> bool:
	return card_id in seen_cards


func discovered_card_count() -> int:
	return discovered_cards.size()


# 도감 — 렐릭 획득(보유) 시 호출. 보유는 관측도 포함. 신규면 true + 저장.
func discover_relic(relic_id: String) -> bool:
	if relic_id == "":
		return false
	var changed := false
	if relic_id not in discovered_relics:
		discovered_relics.append(relic_id)
		changed = true
	if relic_id not in seen_relics:
		seen_relics.append(relic_id)
		changed = true
	if changed:
		save_progress()
	return changed


# 도감 — 렐릭 관측(발견)만 했을 때 호출 (보상/상점 진열 등). 신규면 true + 저장.
func observe_relic(relic_id: String) -> bool:
	if relic_id == "" or relic_id in seen_relics:
		return false
	seen_relics.append(relic_id)
	save_progress()
	return true


func is_relic_discovered(relic_id: String) -> bool:
	return relic_id in discovered_relics


func is_relic_seen(relic_id: String) -> bool:
	return relic_id in seen_relics


# 도감 — 전투에서 몬스터 조우 시 호출. 조우 = 발견(seen)과 동일 상태. 신규면 true + 저장.
func discover_monster(monster_id: String) -> bool:
	if monster_id == "" or monster_id in discovered_monsters:
		return false
	discovered_monsters.append(monster_id)
	save_progress()
	return true


# 몬스터는 조우=발견 단일 상태 — discovered 와 seen 동일.
func is_monster_discovered(monster_id: String) -> bool:
	return monster_id in discovered_monsters


func is_monster_seen(monster_id: String) -> bool:
	return monster_id in discovered_monsters


# 튜토리얼 완료. 신규면 true + 저장.
func complete_tutorial(lesson_id: String) -> bool:
	if lesson_id == "" or lesson_id in tutorial_completed:
		return false
	tutorial_completed.append(lesson_id)
	save_progress()
	return true


func is_tutorial_completed(lesson_id: String) -> bool:
	return lesson_id in tutorial_completed


func mark_chapter_cleared(chapter: int, difficulty: int = 0) -> void:
	if chapter not in chapters_cleared:
		chapters_cleared.append(chapter)
	difficulty_cleared = maxi(difficulty_cleared, Difficulty.clamp_level(difficulty))
	save_progress()


# 고를 수 있는 가장 높은 난이도. 어느 챕터든 완주하면 1단계, 그 뒤로는 완주한 단계의 다음까지.
func highest_difficulty() -> int:
	if chapters_cleared.is_empty():
		return 0
	return Difficulty.clamp_level(difficulty_cleared + 1)


func select_difficulty(level: int) -> void:
	difficulty_selected = clampi(level, 0, highest_difficulty())
	save_progress()


func is_chapter_unlocked(chapter: int) -> bool:
	if chapter <= 1:
		return true
	return (chapter - 1) in chapters_cleared


func is_hero_unlocked(hero_id: String) -> bool:
	return hero_id in unlocked_heroes


func unlock_hero(hero_id: String) -> bool:
	if hero_id in unlocked_heroes:
		return false
	unlocked_heroes.append(hero_id)
	save_progress()
	return true


func set_flag(flag_key: String) -> void:
	unlock_flags[flag_key] = true
	save_progress()


func has_flag(flag_key: String) -> bool:
	return unlock_flags.get(flag_key, false)


func increment_flag(flag_key: String, amount: int = 1) -> int:
	var cur: Variant = unlock_flags.get(flag_key, 0)
	if typeof(cur) != TYPE_INT:
		cur = 0
	cur += amount
	unlock_flags[flag_key] = cur
	save_progress()
	return cur


func get_flag_int(flag_key: String) -> int:
	var v: Variant = unlock_flags.get(flag_key, 0)
	return v if typeof(v) == TYPE_INT else 0


func check_unlock_conditions() -> Array:
	var newly: Array = []
	var HR: GDScript = load("res://resources/heroes/hero_registry.gd")
	for hid in HR.all_hero_ids():
		if is_hero_unlocked(hid):
			continue
		var hero: Variant = HR.make_hero(hid)
		if _evaluate_condition(hero.unlock_condition):
			unlock_hero(hid)
			newly.append(hid)
			hero_unlocked.emit(hid)
	return newly


func _evaluate_condition(cond: String) -> bool:
	if cond == "default" or cond == "":
		return true
	if cond == "clear_chapter_1":
		return 1 in chapters_cleared
	if cond == "clear_chapter_2":
		return 2 in chapters_cleared
	if cond.begins_with("flag:"):
		return has_flag(cond.substr(5))
	if ">=" in cond:
		var parts := cond.split(">=")
		if parts.size() == 2:
			return get_flag_int(parts[0]) >= int(parts[1])
	return false


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"chapters_cleared": chapters_cleared.duplicate(),
		"difficulty_cleared": difficulty_cleared,
		"difficulty_selected": difficulty_selected,
		"unlocked_heroes": unlocked_heroes.duplicate(),
		"unlock_flags": unlock_flags.duplicate(),
		"run_count": run_count,
		"discovered_cards": discovered_cards.duplicate(),
		"seen_cards": seen_cards.duplicate(),
		"discovered_relics": discovered_relics.duplicate(),
		"seen_relics": seen_relics.duplicate(),
		"discovered_monsters": discovered_monsters.duplicate(),
		"tutorial_completed": tutorial_completed.duplicate(),
	}


func from_dict(data: Dictionary) -> void:
	chapters_cleared = data.get("chapters_cleared", []).duplicate()
	difficulty_cleared = Difficulty.clamp_level(int(data.get("difficulty_cleared", 0)))
	difficulty_selected = clampi(int(data.get("difficulty_selected", 0)), 0, highest_difficulty())
	var heroes: Variant = data.get("unlocked_heroes", [])
	if heroes.is_empty():
		heroes = _DEFAULT_HEROES.duplicate()
	unlocked_heroes = heroes.duplicate()
	unlock_flags = data.get("unlock_flags", {}).duplicate()
	run_count = int(data.get("run_count", 0))
	discovered_cards = data.get("discovered_cards", []).duplicate()
	seen_cards = data.get("seen_cards", []).duplicate()
	discovered_relics = data.get("discovered_relics", []).duplicate()
	seen_relics = data.get("seen_relics", []).duplicate()
	discovered_monsters = data.get("discovered_monsters", []).duplicate()
	tutorial_completed = data.get("tutorial_completed", []).duplicate()


func save_progress() -> void:
	var file := FileAccess.open(PROGRESS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(to_dict()))
		file.close()


func load_progress() -> void:
	if not FileAccess.file_exists(PROGRESS_PATH):
		reset_progress()
		return
	var file := FileAccess.open(PROGRESS_PATH, FileAccess.READ)
	if not file:
		reset_progress()
		return
	var text := file.get_as_text()
	file.close()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		reset_progress()
		return
	from_dict(data)


func clear_progress_file() -> void:
	if FileAccess.file_exists(PROGRESS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS_PATH))
	reset_progress()
