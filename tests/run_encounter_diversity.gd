extends SceneTree

const GM = preload("res://autoload/game_manager.gd")
const Maps = preload("res://autoload/map_generator.gd")
const Room = preload("res://resources/map_node_resource.gd")
const Catalog = preload("res://resources/monster_catalog.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")
const EncounterPicker := preload("res://autoload/run/encounter_picker.gd")
var passed := 0
var failed := 0
var checks: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks.append({"ok": ok, "label": label})
	if ok:
		passed += 1
	else:
		failed += 1
		push_error("ENCOUNTER DIVERSITY: " + label)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_unit_checks()
	_save_file_checks()
	var rows := _sample_paths()
	var summary := {}
	var unique_paths := {}
	for row in rows:
		unique_paths[row.path_hash] = true
		for arm in row.arms:
			if not summary.has(arm):
				summary[arm] = {
					"normals": 0,
					"normal_repeats": 0,
					"normal_consecutive": 0,
					"species_repeats": 0,
					"species_visits": 0,
					"elites": 0,
					"elite_repeats": 0,
					"elite_consecutive": 0,
					"band_violations": 0,
					"normal_index_sum": 0,
					"unique_sequences": {},
				}
			var totals: Dictionary = summary[arm]
			for key in row.arms[arm]:
				if key != "sequence":
					totals[key] += int(row.arms[arm][key])
			totals.unique_sequences[JSON.stringify(row.arms[arm].sequence).sha256_text()] = true
	for arm in summary:
		summary[arm].unique_sequences = summary[arm].unique_sequences.size()
	_check(rows.size() == 3600, "six myths x three acts x hundred seeds x two paths")
	_check(summary.new.band_violations == 0, "new selector never leaves difficulty window")
	_check(
			summary.new.normal_consecutive == 0 and summary.new.elite_consecutive == 0,
			"authored pools never repeat consecutive same-kind encounters"
	)
	_check(
			summary.new.normal_repeats < summary.old.normal_repeats,
			"normal repeated packs decrease versus old policy"
	)
	_check(
			summary.new.elite_repeats < summary.old.elite_repeats,
			"elite repeated packs decrease versus old policy"
	)
	_check(checks.size() == 61, "all mandatory rule and real-save checks executed")
	var sources := {}
	for path in [
		"autoload/game_manager.gd",
		"autoload/map_generator.gd",
		"autoload/save_manager.gd",
		"resources/map_node_resource.gd",
		"tests/run_encounter_diversity.gd",
	]:
		sources[path] = FileAccess.get_sha256("res://" + path)
	for myth in Catalog.MYTH_ORDER:
		for suffix in ["normals", "act1", "act2", "act3"]:
			var path: String = "resources/enemies/%s/%s_%s.gd" % [myth, myth, suffix]
			sources[path] = FileAccess.get_sha256("res://" + path)
	var report := {
		"schema": 1,
		"contract": "docs/game_design/encounter_diversity.md",
		"source_commit": OS.get_environment("STSL_BOT_SOURCE_COMMIT"),
		"dirty": OS.get_environment("STSL_BOT_SOURCE_DIRTY"),
		"source_sha256": sources,
		"unit": "one authored-map act path, not a won campaign",
		"seeds": "0..99",
		"paths": ["left", "right"],
		"unique_path_fixtures": unique_paths.size(),
		"passed": passed,
		"failed": failed,
		"checks": checks,
		"summary": summary,
		"runs": rows,
	}
	var file := FileAccess.open("user://encounter_diversity.json", FileAccess.WRITE)
	if file == null:
		push_error("Cannot write encounter diversity report")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print(
			"Encounter diversity report: "
					+ ProjectSettings.globalize_path("user://encounter_diversity.json")
	)
	print(JSON.stringify(summary))
	print("Encounter diversity: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)


func _unit_checks() -> void:
	var gm := GM.new()
	var packs: Array = [["a"], ["b"], ["c"], ["d"]]
	var seen := {}
	var previous := ""
	for i in range(8):
		var chosen: Array = gm.encounters.pick_fresh(packs, [1.0, 1.0, 1.0, 1.0], "normal:test")
		var key := EncounterPicker.key("normal:test", chosen)
		_check(key != previous, "no consecutive pack " + str(i))
		if i < 4:
			_check(not seen.has(key), "unseen pack first " + str(i))
		seen[key] = true
		previous = key
	_check(
			gm.encounters.counts.values().all(func(n: int) -> bool: return n == 2),
			"exhausted pool uses every pack twice"
	)
	_check(
			EncounterPicker.key(
					"normal:test", ["a", "b"]
			) == EncounterPicker.key("normal:test", ["b", "a"]),
			"order aliases share history"
	)
	_check(
			EncounterPicker.key(
					"normal:test", ["a", "a"]
			) != EncounterPicker.key("normal:test", ["a"]),
			"pack multiplicity remains meaningful"
	)
	gm.reset()
	gm.encounters.pick_fresh([["rat", "rat", "rat"]], [1.0], "normal:test")
	_check(gm.encounters.species_counts.get("test:rat", 0) == 1, "same-battle swarm counts once")
	_check(
			gm.encounters.pick_fresh([["rat"]], [1.0], "normal:other") == ["rat"],
			"myth namespaces do not collide"
	)
	gm.reset()
	gm.encounters.species_counts["test:shared"] = 1
	_check(
			gm.encounters.pick_fresh(
					[["shared", "x"], ["fresh"]], [1.0, 1.0], "normal:test"
			) == ["fresh"],
			"unseen species break unused-pack tie"
	)
	gm.reset()
	gm.encounters.pick_fresh([["only"], ["only"]], [1.0, 1.0], "normal:test")
	_check(
			gm.encounters.pick_fresh([["only"], ["only"]], [1.0, 1.0], "normal:test") == ["only"],
			"duplicate aliases cannot empty the fallback pool"
	)
	_check(gm.encounters.pick_fresh([], [], "normal:test").is_empty(), "empty pool is safe")
	_check(
			gm.encounters.pick_fresh([["forbidden"]], [0.0], "normal:test").is_empty(),
			"no expansion beyond zero-weight difficulty window"
	)
	_check(
			EncounterPicker.floor_weights(10, 9) != EncounterPicker.floor_weights(10, 12),
			"late progress no longer saturates at floor9"
	)
	_check(
			EncounterPicker.floor_weights(10, 12)[9] == 4.0,
			"last normal floor reaches final encounter peak"
	)
	for floor_idx in range(13):
		var solo: Array[float] = EncounterPicker.solo_weights(
				EncounterPicker.floor_weights(10, floor_idx)
		)
		_check(solo.slice(EncounterPicker.SOLO_STAGES).all(
				func(w: float) -> bool: return w == 0.0
		) and solo.any(func(w: float) -> bool: return w > 0.0),
			"solo hero never meets the hard packs on floor %d" % floor_idx)
	_check(
			EncounterPicker.solo_weights(
					EncounterPicker.floor_weights(10, 0)
			) == EncounterPicker.floor_weights(10, 0),
			"early floors are unchanged for a solo hero"
	)
	var base: Array = range(10).map(func(i: int) -> Array: return ["base%d" % i])
	var extra: Array = range(10).map(
			func(i: int) -> Dictionary: return {"stage": i + 1, "pack": ["variant%d" % i]}
	)
	var outside := 0
	var solo_hard := 0
	var solo_variants := 0
	for floor_idx in range(13):
		var full: Array[float] = EncounterPicker.floor_weights(10, floor_idx)
		var alone: Array[float] = EncounterPicker.solo_weights(full)
		for _i in range(100):
			if full[int(
					gm._pick_weighted_encounter(base, floor_idx, "normal:test", extra)[0].right(1)
			)] <= 0.0:
				outside += 1
			var met: String = gm.encounters.pick_fresh_stage(base, extra, alone, "normal:alone")[0]
			solo_variants += int(met.begins_with("variant"))
			solo_hard += int(int(met.right(1)) >= EncounterPicker.SOLO_STAGES)
	_check(outside == 0, "variants never leave the difficulty window of their stage")
	_check(
			solo_hard == 0 and solo_variants > 0,
			"solo hero meets variants only up to the solo stage limit"
	)
	gm.reset()
	gm.act_mythologies = ["egyptian", "greek", "norse"]
	for _i in range(2):
		gm._make_normal_enemies()
	var first_elites := {}
	for _i in range(3):
		var elite: Resource = gm._make_elite_enemies()[0]
		_check(not first_elites.has(elite.enemy_name), "each elite occurs before reuse")
		first_elites[elite.enemy_name] = true
	var saved: Dictionary = JSON.parse_string(JSON.stringify(gm.to_dict()))
	var restored := GM.new()
	restored.from_dict(saved)
	_check(restored.act_mythologies == gm.act_mythologies, "JSON load preserves mythology order")
	_check(
			restored.encounters.counts == gm.encounters.counts
					and restored.encounters.species_counts == gm.encounters.species_counts
					and restored.encounters.last == gm.encounters.last,
			"JSON load preserves all encounter history"
	)
	saved.encounter_history.counts.clear()
	_check(not gm.encounters.counts.is_empty(), "saved data is detached from live history")
	var last_elite: String = restored.encounters.last["elite:egyptian"]
	var next_elite: Resource = restored._make_elite_enemies()[0]
	_check(
			EncounterPicker.key(
					"elite:egyptian", [next_elite.enemy_name.get_slice(".", 2)]
			) != last_elite,
			"loaded elite still avoids previous elite"
	)
	var history_before: Dictionary = restored.encounters.counts.duplicate(true)
	restored.start_next_act()
	_check(restored.encounters.counts == history_before, "act transition retains run history")
	var amount_before: int = _count(restored.encounters.counts)
	restored.start_event_battle(0, {})
	_check(
			_count(restored.encounters.counts) == amount_before + 1,
			"event battle shares normal history"
	)
	amount_before = _count(restored.encounters.counts)
	restored._make_boss_enemies()
	Maps.generate(2, 77)
	_check(
			_count(restored.encounters.counts) == amount_before,
			"boss and unvisited map generation do not consume packs"
	)
	restored.reset()
	_check(
			restored.encounters.counts.is_empty()
					and restored.encounters.species_counts.is_empty()
					and restored.encounters.last.is_empty(),
			"new run clears all history"
	)
	restored.from_dict({"current_chapter": 1, "current_act": 2})
	_check(
			restored.act_mythologies.size() == 3 and restored.encounters.counts.is_empty(),
			"old save without history is supported without stale state"
	)
	restored.from_dict(
			{"encounter_history": {
				"counts": {"bad": -2, "bad2": "x", "good": 2.0},
				"species_counts": [],
				"last": {"bad": 2},
			}}
	)
	_check(
			restored.encounters.counts == {"good": 2}
					and restored.encounters.species_counts.is_empty()
					and restored.encounters.last.is_empty(),
			"invalid saved entries are ignored"
	)
	gm.free()
	restored.free()


func _count(counts: Dictionary) -> int:
	var total := 0
	for value in counts.values():
		total += int(value)
	return total


func _save_file_checks() -> void:
	var sm: Node = root.get_node("SaveManager")
	var path: String = ProjectSettings.globalize_path(sm.SAVE_PATH)
	var isolated: bool = path.get_base_dir().get_file().begins_with("STSL-tutorial-validation-")
	_check(isolated, "real SaveManager file checks use isolated user directory")
	if not isolated:
		return
	var gm: GM = root.get_node("GameManager")
	gm.reset()
	gm.start_run("napoleon", 1)  # 지도와 영웅이 없는 저장은 깨진 것으로 본다
	gm.act_mythologies.assign(["norse", "greek", "egyptian"])
	gm.encounters.pick_fresh([["a"], ["b"]], [1.0, 1.0], "normal:norse")
	var counts: Dictionary = gm.encounters.counts.duplicate(true)
	var species: Dictionary = gm.encounters.species_counts.duplicate(true)
	var last: Dictionary = gm.encounters.last.duplicate(true)
	sm.save()
	_check(FileAccess.file_exists(path), "SaveManager writes additive history format")
	gm.reset()
	_check(sm.load_save(), "SaveManager loads current save container")
	_check(
			gm.act_mythologies == ["norse", "greek", "egyptian"]
					and gm.encounters.counts == counts
					and gm.encounters.species_counts == species
					and gm.encounters.last == last,
			"actual save file restores mythology and encounter history"
	)
	gm.reset()
	root.get_node("TeamManager").clear()  # 남은 영웅 수가 아래의 조우 추첨을 바꾼다
	root.get_node("DeckManager").clear()


func _path(nodes: Array, right: bool) -> Array:
	var starts: Array = nodes.filter(func(node: Resource) -> bool: return node.floor_num == 0)
	starts.sort_custom(func(a: Resource, b: Resource) -> bool: return a.column < b.column)
	var node: Resource = starts[-1] if right else starts[0]
	var result: Array = []
	while true:
		result.append(node)
		if node.connections.is_empty():
			break
		var children: Array = node.connections.map(func(id: int) -> Resource: return nodes[id])
		children.sort_custom(func(a: Resource, b: Resource) -> bool: return a.column < b.column)
		node = children[-1] if right else children[0]
	return result


func _sample_paths() -> Array:
	var gm := GM.new()
	var registry: Dictionary = EnemyFactory.MYTHOLOGIES
	var rows: Array = []
	for myth in Catalog.MYTH_ORDER:
		var encounters: Array = registry[myth].normals.encounters()
		var variants: Array = registry[myth].normals.encounter_variants()
		for act in [1, 2, 3]:
			var elite_names: Array = registry[myth].acts[act - 1].elites()
			for seed_value in range(100):
				var nodes: Array = Maps.generate(act, seed_value)
				for right in [false, true]:
					var path := _path(nodes, right)
					var path_data: Array = path.map(
							func(node: Resource) -> Array: return [
								node.floor_num,
								node.column,
								int(node.room_type),
							]
					)
					var row := {
						"myth": myth,
						"act": act,
						"seed": seed_value,
						"route": "right" if right else "left",
						"path": path_data,
						"path_hash": JSON.stringify([myth, act, path_data]).sha256_text(),
						"arms": {},
					}
					for arm in ["old", "weights_only", "new"]:
						seed(seed_value + act * 1000 + Catalog.MYTH_ORDER.find(myth) * 10000)
						gm.encounters.counts.clear()
						gm.encounters.species_counts.clear()
						gm.encounters.last.clear()
						row.arms[arm] = _sample_arm(
								gm, path, encounters, variants, elite_names, myth, arm
						)
					rows.append(row)
		print("Encounter paths completed: " + myth)
	gm.free()
	return rows


func _sample_arm(
		gm: Node,
		path: Array,
		packs: Array,
		variants: Array,
		elite_names: Array,
		myth: String,
		arm: String
) -> Dictionary:
	var result := {
		"normals": 0,
		"normal_repeats": 0,
		"normal_consecutive": 0,
		"species_repeats": 0,
		"species_visits": 0,
		"elites": 0,
		"elite_repeats": 0,
		"elite_consecutive": 0,
		"band_violations": 0,
		"normal_index_sum": 0,
		"sequence": [],
	}
	var seen := {}
	var species := {}
	var previous := {"normal": "", "elite": ""}
	for node in path:
		var chosen: Array = []
		var kind := ""
		if node.room_type == Room.RoomType.BATTLE:
			kind = "normal"
			if arm == "new":
				chosen = gm._pick_weighted_encounter(
						packs, node.floor_num, "normal:" + myth, variants
				)
			else:
				var weights: Array[float] = EncounterPicker.floor_weights(
						packs.size(), node.floor_num
				)
				if arm == "old":
					weights.clear()
					var target: float = clampf(node.floor_num / 9.0, 0.0, 1.0) * (packs.size() - 1)
					for i in range(packs.size()):
						weights.append(maxf(0.0, 4.0 - absf(i - target)))
				chosen = EncounterPicker.weighted_pick(packs, weights)
			var index: int = packs.find(chosen)
			if index < 0:
				index = int(
						variants.filter(
								func(v: Dictionary) -> bool: return v["pack"] == chosen
						)[0]["stage"]
				) - 1
			result.normal_index_sum += index
			result.normals += 1
			if EncounterPicker.floor_weights(packs.size(), node.floor_num)[index] <= 0.0:
				result.band_violations += 1
		elif node.room_type == Room.RoomType.ELITE:
			kind = "elite"
			if arm == "new":
				var elite_packs: Array = elite_names.map(func(name: String) -> Array: return [name])
				var weights: Array[float] = []
				weights.resize(elite_names.size())
				weights.fill(1.0)
				chosen = gm.encounters.pick_fresh(elite_packs, weights, "elite:" + myth)
			else:
				chosen = [elite_names.pick_random()]
			result.elites += 1
		else:
			continue
		var key: String = EncounterPicker.key(kind + ":" + myth, chosen)
		var prefix := "normal" if kind == "normal" else "elite"
		if seen.has(key):
			result[prefix + "_repeats"] += 1
		if previous[kind] == key:
			result[prefix + "_consecutive"] += 1
		seen[key] = true
		previous[kind] = key
		var unique: Dictionary = {}
		for name in chosen:
			unique[str(name)] = true
		for name in unique:
			if kind == "normal":
				result.species_visits += 1
			if kind == "normal" and species.has(name):
				result.species_repeats += 1
			species[name] = true
		result.sequence.append({"floor": node.floor_num, "kind": kind, "pack": chosen.duplicate()})
	return result
