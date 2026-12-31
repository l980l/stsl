extends "res://tests/run_archetype_deck_balance.gd"

# 엘리트 파티 인원 보정 측정 (docs/game_design/elite_counter_design.md "파티 인원 보정").
# 막의 엘리트 전부 × 덱 18개 × 파티 1명(덱 주인)·2명(다른 영웅 5명 각각)·3명(고리 동료 5쌍) × 시드 2.
# 체력 100%로 들어가 엘리트전 1회에 잃은 파티 체력 비율을 잰다. 1·2명은 보정 전(3인 배율 그대로)도 잰다.
# STSL_ELITE_ACT=1|2|3 (기본 1). STSL_ELITE_ONLY=jackal_warrior,... 로 일부 엘리트만 잴 수 있다.
const Counters = preload("res://resources/enemies/elite_counters.gd")
const SEEDS := [101, 202]
var _initial_team_hp := 0


func _on_battle_ready(bm: Object) -> void:
	super._on_battle_ready(bm)
	_initial_team_hp = _team_hp(bm)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_set_legacy_combat(true)
	_all_enemies = true
	_keep = false
	_cap = 120
	_hp_percent = 100
	for card in Catalog.get_all_cards():
		_sources[card.card_name] = card
	var act := clampi(int(OS.get_environment("STSL_ELITE_ACT")), 1, 3)
	var only: PackedStringArray = OS.get_environment("STSL_ELITE_ONLY").split(",", false)
	var factories: Array = []
	for myth in Monsters.MYTH_ORDER:
		var mod: Variant = Monsters._ACTS[myth][act - 1]
		for fn in mod.elites():
			if only.is_empty() or only.has(fn):
				factories.append([mod, fn])
	var rows: Array = []
	var started := Time.get_ticks_msec()
	for definition in Definitions.DECKS:
		_owner = definition.hero
		_package = definition.cards
		var others: Array = []
		for d in Definitions.DECKS:
			if d.hero != _owner and d.hero not in others:
				others.append(d.hero)
		var parties: Array = [[_owner]]
		for other in others:
			parties.append([_owner, other])
		for i in range(others.size()):
			parties.append([_owner, others[i], others[(i + 1) % others.size()]])
		for heroes in parties:
			for variant in (["fitted"] if heroes.size() == 3 else ["fitted", "full"]):
				for pair in factories:
					for seed_value in SEEDS:
						var elite: Resource = pair[0].call(pair[1], null)
						if variant == "fitted":
							Counters.fit_party(elite, heroes.size())
						_encounter.clear()
						_encounter.append(elite)
						var segment := {
							"label": definition.id,
							"hero_ids": heroes,
							"probe_card": "",
						}
						var result := await _simulate(elite, segment, 0, seed_value, true)
						var loss := 1.0 - float(result.remaining_hp) / float(
								maxi(1, _initial_team_hp)
						)
						rows.append(
								{
									"deck": definition.id,
									"party": heroes.size(),
									"heroes": heroes.duplicate(),
									"variant": variant,
									"elite": elite.enemy_name,
									"seed": seed_value,
									"outcome": result.outcome,
									"loss": loss,
									"turns": result.hero_input_turns,
								}
						)
		print(
				"Elite party deck completed: %s (%d battles, %ds)" % [
					definition.id,
					rows.size(),
					(Time.get_ticks_msec() - started) / 1000,
				]
		)
	var report := {
		"schema": 1,
		"act": act,
		"only": only,
		"seeds": SEEDS,
		"party_scale": Counters.PARTY_SCALE,
		"policy": "first affordable hand-order; base cards; owner starter10+6 rewards, partners starter10; 100 percent entry HP",
		"summary": _party_groups(rows),
		"by_elite_solo": _elite_groups(
				rows.filter(func(r: Dictionary) -> bool: return r.party == 1)
		),
		"runs": rows,
	}
	var path := "user://elite_party_balance.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("Elite party report: " + ProjectSettings.globalize_path(path))
	print(JSON.stringify(report.summary))
	quit(0)


func _stats(group: Array) -> Dictionary:
	var losses: Array = group.map(func(r: Dictionary) -> float: return r.loss)
	losses.sort()
	var wins := group.filter(func(r: Dictionary) -> bool: return r.outcome == "win").size()
	var mean := 0.0
	for value in losses:
		mean += value
	return {
		"battles": group.size(),
		"win_rate": float(wins) / group.size(),
		"mean_loss": mean / losses.size(),
		"median_loss": losses[losses.size() / 2],
		"p90_loss": losses[int(losses.size() * 0.9)],
		"capped": group.filter(func(r: Dictionary) -> bool: return r.outcome == "capped").size(),
	}


func _party_groups(rows: Array) -> Dictionary:
	var groups := {}
	for row in rows:
		var key := "%d:%s" % [row.party, row.variant]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(row)
	var result := {}
	for key in groups:
		result[key] = _stats(groups[key])
	return result


func _elite_groups(rows: Array) -> Dictionary:
	var groups := {}
	for row in rows:
		var key := "%s:%s" % [row.elite, row.variant]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(row)
	var result := {}
	for key in groups:
		result[key] = _stats(groups[key])
	return result
