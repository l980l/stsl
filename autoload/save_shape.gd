# 저장 내용이 이어할 수 있는 모양인지 본다. 불러오다 멈추면 반쯤 채워진 판이 남으므로 먼저 확인한다.
extends RefCounted

const HeroRegistry := preload("res://resources/heroes/hero_registry.gd")
const _NODE_NUMBERS := ["node_id", "floor_num", "column", "room_type"]
const _RUN_NUMBERS := [
	"current_chapter", "current_act", "current_floor", "gold", "battles_completed",
	"enemies_killed_this_run", "current_node_id",
]


static func is_playable(data: Dictionary) -> bool:
	return (
			_run_ok(data.get("game_manager"))
			and _team_ok(data.get("team_manager"))
			and _deck_ok(data.get("deck_manager"))
			and _all_dicts(data.get("relics", []), func(relic: Dictionary) -> bool:
				return relic.get("relic_name") is String)
	)


static func _run_ok(run: Variant) -> bool:
	if not run is Dictionary or not run.get("encounter_history", {}) is Dictionary:
		return false
	for key: String in _RUN_NUMBERS:
		if run.has(key) and not _is_number(run[key]):
			return false
	var route: Variant = run.get("run_map")
	if not _all_dicts(route, _node_ok) or route.is_empty():
		return false
	var open: Variant = run.get("available_node_ids", [])
	return (
			open is Array
			and open.all(func(id: Variant) -> bool:
				return _is_number(id) and int(id) >= 0 and int(id) < route.size())
			and int(run.get("current_node_id", -1)) < route.size()
	)


static func _node_ok(node: Dictionary) -> bool:
	return (
			_NODE_NUMBERS.all(func(key: String) -> bool: return _is_number(node.get(key)))
			and node.get("connections") is Array
			and node.get("parents", []) is Array
			and node.get("visited") is bool
	)


static func _team_ok(team: Variant) -> bool:
	if not team is Dictionary or not team.get("hero_alive", {}) is Dictionary:
		return false
	var known := HeroRegistry.all_hero_ids()
	var heroes: Variant = team.get("heroes")
	return (
			_all_dicts(heroes, func(hero: Dictionary) -> bool:
				return (
						hero.get("hero_id") in known
						and hero.get("hero_name") is String
						and _is_number(hero.get("max_hp"))
						and _is_number(hero.get("current_hp"))
				))
			and not heroes.is_empty()
	)


static func _deck_ok(deck: Variant) -> bool:
	return (
			deck is Dictionary
			and _all_dicts(deck.get("full_deck"), func(card: Dictionary) -> bool:
				return _all_dicts(card.get("effects", [])))
	)


static func _all_dicts(list: Variant, check := Callable()) -> bool:
	return (
			list is Array
			and list.all(func(item: Variant) -> bool:
				return item is Dictionary and (not check.is_valid() or check.call(item)))
	)


static func _is_number(value: Variant) -> bool:
	return value is float or value is int
