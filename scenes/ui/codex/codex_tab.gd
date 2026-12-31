# scenes/ui/codex/codex_tab.gd
# 도감 탭 하나의 바탕: 무엇을 모으고, 어떻게 거르고 늘어놓고, 한 칸을 어떻게 그리는지.
# 화면(codex_scene)은 탭 종류를 모르고 이 함수들만 부른다. 탭을 늘리려면 이 파일을 이어받는다.
extends RefCounted

const BoxStyle := preload("res://scenes/components/box_style.gd")
const Kit := preload("res://scenes/ui/codex/codex_kit.gd")

var state: State
var items: Array = []
var noun_key := ""  # 결과 줄의 단위 (카드·유물·몬스터)
var group_key := ""  # 묶어 보기 이름
var group_label_key := ""
var group_order: Array = []
var sort_keys: Array[String] = ["name"]
var realize_per_frame := 6  # 한 프레임에 그림을 만들 칸 수

var _gray := Kit.gray_material()


# 세션 내 유지하는 고르기 상태 (도감을 다시 열어도 보존, 탭별 독립)
class State:
	extends RefCounted
	var search := ""
	var sort := ""
	var dir := 1
	var grouped := true
	var picked := {}  # 거르기 이름 → 고른 값의 배열

	func picks(facet: String) -> Array:
		if not picked.has(facet):
			picked[facet] = []
		return picked[facet]

	func clear_filters() -> void:
		search = ""
		for facet: String in picked:
			picked[facet].clear()


func _init(tab_state: State = State.new()) -> void:
	state = tab_state
	_describe_tab()
	if state.sort == "":
		state.sort = sort_keys[0]


# items부터 realize_per_frame까지를 채운다.
func _describe_tab() -> void:
	pass


# 왼쪽 거르기 줄. {"title", "picks", "column", "chips": [{"text", "value", "accent", "icon"}]}
func facets() -> Array:
	return []


func key_of(_item: Resource) -> String:
	return ""


func name_of(_item: Resource) -> String:
	return ""


func group_of(_item: Resource) -> String:
	return ""


func group_title(group_id: String) -> String:
	return Kit.hero_name(group_id)


func group_accent(group_id: String) -> Color:
	return Kit.HERO_ACCENT.get(group_id, SacredPalette.BRASS_400)


func is_discovered(_item: Resource) -> bool:
	return false


func is_seen(_item: Resource) -> bool:
	return false


func make_cell(_item: Resource) -> Control:
	return null


# 셀의 실제 그림 생성 — 뷰포트 진입 시 1회 (가상 스크롤)
func _realize(_cell: Control) -> void:
	pass


# 그림이 아직 읽히는 중이면 false
func is_art_ready(_cell: Control) -> bool:
	return true


# 화면이 닫힐 때
func close() -> void:
	pass


func realize(cell: Control) -> void:
	if cell.get_meta("realized", true):
		return
	cell.set_meta("realized", true)
	_realize(cell)


func visible_items() -> Array:
	var list: Array = items.filter(passes)
	list.sort_custom(_is_before)
	return list


func discovered_count(list: Array) -> int:
	return list.filter(is_discovered).size()


func passes(item: Resource) -> bool:
	if not _passes_facets(item):
		return false
	if state.search == "":
		return true
	# 미발견은 검색 제외 (이름 노출 방지)
	return is_seen(item) and _matches_search(item)


func _passes_facets(_item: Resource) -> bool:
	return true


func _matches_search(item: Resource) -> bool:
	return state.search in name_of(item).to_lower()


# "owned" = 보유, "seen" = 발견(미보유). 빈 필터면 통과.
func _passes_collection(item: Resource) -> bool:
	var coll := state.picks("collection")
	if coll.is_empty():
		return true
	var owned := is_discovered(item)
	return ("owned" in coll and owned) or ("seen" in coll and is_seen(item) and not owned)


func _collection_facet() -> Dictionary:
	return {
		"title": tr("ui.codex.facet.collection"),
		"picks": state.picks("collection"),
		"chips": [
			{"text": tr("ui.codex.collection.owned"), "value": "owned", "accent": Color("6ba89c")},
			{"text": tr("ui.codex.collection.seen"), "value": "seen", "accent": Color("c8a24a")},
		],
	}


func _sort_value(item: Resource) -> Variant:
	return name_of(item)


# 1차 키가 같을 때 이름보다 먼저 보는 값
func _tie_value(_item: Resource) -> int:
	return 0


# 결정적 전순서 — 1차 키는 dir 적용, 동점은 항상 동일 순서로 깨서
# 필터 개수에 따라 배열이 흔들리지 않게 한다.
func _is_before(a: Resource, b: Resource) -> bool:
	var value_a: Variant = _sort_value(a)
	var value_b: Variant = _sort_value(b)
	if value_a != value_b:
		return value_a < value_b if state.dir > 0 else value_a > value_b
	if _tie_value(a) != _tie_value(b):
		return _tie_value(a) < _tie_value(b)
	var name_a := name_of(a)
	var name_b := name_of(b)
	if name_a != name_b:
		return name_a < name_b
	return key_of(a) < key_of(b)
