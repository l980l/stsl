extends SceneTree

# 모든 카드와 모든 몬스터 행동을 한 번씩 실제 전투에서 써 보고, 이펙트의 자리와 시각을 적는다.
# godot --headless --fixed-fps 60 -s res://tests/run_vfx_audit.gd   (tools/run_vfx_audit.sh 가 나눠서
# 돌린다)
#   STSL_VFX_MODE=cards|foes|events, STSL_VFX_PART=0/4, STSL_VFX_OUT=<json>
const EffectRes := preload("res://resources/effect_resource.gd")
const IntentRes := preload("res://resources/intent_resource.gd")
const EnemyFactory := preload("res://autoload/run/enemy_factory.gd")

var gm: Node
var bm: Node
var tm: Node
var clock := 0.0
var log_: Array = []  # 지금 재는 행동의 기록
var before := {}
var rows: Array = []

var _seen: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not ProjectSettings.globalize_path("user://").get_base_dir().get_file().begins_with("STSL-"):
		printerr("Use an isolated user directory.")
		quit(2)
		return
	AudioServer.set_bus_mute(0, true)
	gm = root.get_node("GameManager")
	bm = root.get_node("BattleManager")
	tm = root.get_node("TeamManager")
	seed(7)
	process_frame.connect(_tick)
	var part := OS.get_environment("STSL_VFX_PART")
	var k := int(part.get_slice("/", 0)) if part != "" else 0
	var n := int(part.get_slice("/", 1)) if part != "" else 1
	if OS.get_environment("STSL_VFX_MODE") == "foes":
		await _foes(k, n)
	elif OS.get_environment("STSL_VFX_MODE") == "events":
		await _events()
	else:
		await _cards(k, n)
	var out := FileAccess.open(OS.get_environment("STSL_VFX_OUT"), FileAccess.WRITE)
	out.store_string(JSON.stringify(rows))
	out.close()
	print("VFX audit rows: %d" % rows.size())
	quit(0)


func _wait(sec: float) -> void:
	for i in int(sec * 60.0):
		await process_frame


func _open(heroes: Array, foes: Array) -> void:
	gm.start_run(heroes[0], 1, true)
	for id: String in heroes.slice(1):
		var hero: Resource = load("res://resources/heroes/hero_registry.gd").make_hero(id)
		tm.add_hero(hero)
		gm.add_starter_deck(hero)
	gm.pending_enemies = foes
	gm.request_scene("res://scenes/battle/battle_scene.tscn")
	for i in 1200:
		await process_frame
		if (
				current_scene != null
				and current_scene.scene_file_path.ends_with("battle_scene.tscn")
				and bm.is_battle_active
				and bm.is_player_turn
				and current_scene._card_buttons.size() > 0
		):
			break
	await _wait(1.0)
	current_scene.child_entered_tree.connect(_on_child)


func _on_child(n: Node) -> void:
	var s: Script = n.get_script()
	if (
			s == null
			or not "scenes/vfx/" in s.resource_path
			or s.resource_path.ends_with("pixel_fx.gd")
	):
		return
	var row := {
		"t": clock,
		"k": "fx",
		"name": s.resource_path.get_file().trim_suffix(".gd").trim_suffix("_gpu"),
	}
	log_.append(row)
	if n.has_signal("screen_effect"):
		n.screen_effect.connect(func() -> void:
			row["imp"] = clock
			(func() -> void: if is_instance_valid(
					n
			): row["gap"] = _gap(n)).call_deferred(), CONNECT_ONE_SHOT)
	if n.has_signal("launched"):
		n.connect("launched", func() -> void:
			row["out"] = clock
			row["from2"] = _v(n._caster))
	n.tree_exited.connect(func() -> void: row["end"] = clock)
	_seen.append([n, row])


# 몸에 거는 이펙트가 터질 때 그 몸에서 떨어진 거리(px). 몸에 거는 것이 아니면 0
func _gap(fx: Node2D) -> float:
	var at: Variant = fx.get("_target") if "_target" in fx else fx.get("_target_pos")
	if not at is Vector2:
		return 0.0
	for id: String in current_scene._hero_char_nodes:
		var node: Variant = current_scene._hero_char_nodes[id]
		if (
				is_instance_valid(node)
				and node.get("pixel") != null
				and node.global_position.distance_to(at) < 5.0
		):
			return snappedf(fx.position.distance_to(node.pixel.away()), 1.0)
	return 0.0


func _v(p: Variant) -> Variant:
	return [roundi(p.x), roundi(p.y)] if p is Vector2 else null


func _tick() -> void:
	clock += root.get_process_delta_time()
	for pair: Array in _seen:
		var n: Variant = pair[0]
		if not is_instance_valid(n):
			continue
		for key: String in ["_caster", "_caster_pos"]:
			if key in n:
				pair[1]["from"] = _v(n.get(key))
		for key: String in ["_target", "_target_pos"]:
			if key in n:
				pair[1]["to"] = _v(n.get(key))
		if not n.visible and not pair[1].has("shown"):
			pair[1]["hidden"] = true
		elif not pair[1].has("shown"):
			pair[1]["shown"] = clock
	_seen = _seen.filter(
			func(p: Array) -> bool: return is_instance_valid(p[0]) and p[0].is_inside_tree()
	)
	if before.is_empty():
		return
	var now := _state()
	for unit: String in now:
		for key: String in now[unit]:
			var was: Variant = before.get(unit, {}).get(key)
			if str(was) != str(now[unit][key]):
				log_.append(
						{
							"t": clock,
							"k": "set",
							"who": unit,
							"what": key,
							"was": str(was),
							"now": str(now[unit][key]),
						}
				)
		for key: String in before.get(unit, {}):
			if not now[unit].has(key):
				log_.append(
						{
							"t": clock,
							"k": "set",
							"who": unit,
							"what": key,
							"was": str(before[unit][key]),
							"now": "",
						}
				)
	before = now


func _state() -> Dictionary:
	var out := {}
	for h: Resource in tm.heroes:
		var id: String = h.hero_id
		var s: Dictionary = bm._hero_status.get(id, {}).duplicate(true)
		s["hp"] = tm.get_current_hp(id)
		s["block"] = bm._hero_block.get(id, 0)
		out[id] = s
	for i in bm._enemies.size():
		var s: Dictionary = bm._enemy_status[i].duplicate(true)
		s["hp"] = bm._enemy_hp[i]
		s["block"] = bm._enemy_block[i]
		out["enemy_%d" % i] = s
	out["powers"] = {}
	for key: String in bm._active_powers:
		out["powers"][key] = 1
	return out


func _reset() -> void:
	before = {}
	for h: Resource in tm.heroes:
		tm._hero_hp[h.hero_id] = maxi(2, h.max_hp / 2)
		bm._hero_block[h.hero_id] = 0
		bm._hero_status[h.hero_id] = {"morale": 3, "tokens": 1}
	for i in bm._enemies.size():
		if bm._enemy_alive[i]:
			bm._enemy_hp[i] = 9000 if bm._enemies[i].max_hp > 0 else 1
			bm._enemy_block[i] = 0
	bm._active_powers.clear()


func _nodes() -> Dictionary:
	var out := {}
	for id: String in current_scene._hero_char_nodes:
		if is_instance_valid(current_scene._hero_char_nodes[id]):
			out[id] = _v(current_scene._hero_char_nodes[id].global_position)
	for i in current_scene._enemy_char_nodes.size():
		if is_instance_valid(current_scene._enemy_char_nodes[i]):
			out["enemy_%d" % i] = _v(current_scene._enemy_char_nodes[i].global_position)
	return out


# 행동 하나를 재고 기록 한 줄을 만든다
func _measure(info: Dictionary, actor: Node2D, act: Callable) -> void:
	log_ = []
	before = _state()
	var from := clock
	info["at"] = _nodes()
	var done := [-1.0]
	var run := func() -> void:
		await act.call()
		done[0] = clock
	run.call()
	var px: Variant = actor.get("pixel") if is_instance_valid(actor) else null
	var hit := -1.0
	var quiet := 0
	var path: Array = []
	while clock - from < 6.0 and quiet < 25:
		await process_frame
		if px != null and is_instance_valid(px):
			if path.is_empty() or path[-1][1] != px._anim or path[-1][2] != px._frame:
				path.append([snappedf(clock - from, 0.01), px._anim, px._frame])
			if (
					hit < 0.0
					and px._anim != ""
					and not px._anim in ["idle", "fidget"]
					and not px._meta["anims"][px._anim].get("hits", []).is_empty()
					and not px._before_hit()
			):
				hit = clock - from
				info["anim"] = px._anim
				info["hand"] = _v(px.hand())
				info["rushed"] = _v(px.rushed())
		quiet = quiet + 1 if done[0] >= 0.0 and _seen.is_empty() else 0
	info["hit"] = hit
	info["done"] = done[0] - from if done[0] >= 0.0 else -1.0
	for r: Dictionary in log_:
		for key: String in ["t", "imp", "end", "out", "shown"]:
			if r.has(key):
				r[key] = snappedf(r[key] - from, 0.01)
	info["log"] = log_.duplicate()
	rows.append(info)
	before = {}


func _cards(k: int, n: int) -> void:
	var parties := [
		["joan_of_arc", "napoleon", "yi_sun_sin"],
		["cleopatra", "genghis_khan", "musashi"],
	]
	var foes: Array = _make([["greek", "satyr"], ["norse", "ice_wolf"], ["greek", "snake"]])
	var party: Array = parties[k % 2]
	await _open(party, foes)
	var all: Array = load("res://resources/card_catalog.gd").get_all_cards().filter(
			func(c: Resource) -> bool: return c.owner_id in party
	)
	var step := maxi(1, n / 2)
	for i in all.size():
		if i % step != (k / 2) % step:
			continue
		var card: Resource = all[i]
		_reset()
		var kind: String = current_scene.drag.CardTargeting.target_type(card, current_scene.board)
		var ally: String = party[(party.find(card.owner_id) + 1) % 3]
		if kind == "dead_ally":
			tm._hero_hp[ally] = 0
		var hid := ally if "ally" in kind else ""
		var fx: Array = card.effects.map(func(e: Resource) -> String:
			return "%s:%s:%s:%s:%s" % [
				EffectRes.EffectType.keys()[e.effect_type],
				e.target,
				e.status_type,
				e.vfx_type(),
				e.rule_id,
			])
		var info := {
			"card": tr(card.card_name),
			"owner": card.owner_id,
			"aim": kind,
			"ally": hid,
			"fx": fx,
		}
		await _measure(
				info,
				current_scene._hero_char_nodes[card.owner_id],
				func() -> void: await bm._apply_card_effects(
						card, 1 if "enemy" in kind else -1, hid
				)
		)


func _make(list: Array) -> Array:
	var reg: Dictionary = EnemyFactory.MYTHOLOGIES
	var out: Array = []
	for pair: Array in list:
		for file: Variant in [reg[pair[0]]["normals"]] + reg[pair[0]]["acts"]:
			if file != null and file.has_method(pair[1]):
				out.append(file.call(pair[1], EnemyFactory.placeholder_scene()))
				break
	return out


func _foes(k: int, n: int) -> void:
	var reg: Dictionary = EnemyFactory.MYTHOLOGIES
	var names: Array = []
	for myth: String in reg:
		for file: Variant in [reg[myth]["normals"]] + reg[myth]["acts"]:
			if file == null:
				continue
			for m: Dictionary in file.get_script_method_list():
				if (
						m["args"].size() == 1
						and not m["name"].begins_with("_")
						and not [myth, m["name"]] in names
				):
					names.append([myth, m["name"]])
	var groups: Array = []
	for i in range(0, names.size(), 3):
		groups.append(names.slice(i, i + 3))
	for g in groups.size():
		if g % n != k:
			continue
		var made: Array = _make(groups[g]).filter(
				func(e: Variant) -> bool: return e is Resource and "intent_pattern" in e
		)
		if made.is_empty():
			continue
		await _open(["musashi", "cleopatra", "napoleon"], made)
		if not bm.is_battle_active:
			printerr("no battle: ", groups[g])
			continue
		var last: Array = []
		for i in made.size():
			var kinds := {}
			var lists: Array = [bm._enemies[i].intent_pattern] + bm._enemies[i].phase_patterns
			for list: Array in lists:
				for it: Resource in list:
					for one: Resource in [it] + it.payoff_intents:
						if one == null:
							continue
						var key := "%d:%s:%s:%d" % [
							one.action_type,
							one.vfx_type(),
							one.status_type if one.action_type != 0 else "",
							one.target,
						]
						if not kinds.has(key):
							kinds[key] = one
			for one: Resource in kinds.values():
				if one.action_type == IntentRes.ActionType.SUMMON:
					last.append([i, one])
				else:
					await _foe(i, one)
		for pair: Array in last:
			await _foe(pair[0], pair[1])


func _foe(i: int, one: Resource) -> void:
	if not bm._enemy_alive[i] or not bm.is_battle_active:
		return
	_reset()
	var node: Node2D = current_scene._enemy_char_nodes[i]
	var info := {
		"foe": node.sheet_id(),
		"i": i,
		"act": IntentRes.ActionType.keys()[one.action_type],
		"status": one.status_type,
		"look": one.vfx_type(),
		"target": IntentRes.TargetType.keys()[one.target],
		"holy": current_scene.board.is_holy_enemy(i),
	}
	await _measure(info, node, func() -> void: await bm._execute_intent(i, one))


# 카드나 행동이 아니라 전투 중에 저절로 나오는 이펙트
func _events() -> void:
	await _open(
			["musashi", "yi_sun_sin", "joan_of_arc"],
			_make([["buddhist", "hungry_ghost"], ["norse", "ice_wolf"], ["japanese", "kappa"]])
	)
	var hero: Node2D = current_scene._hero_char_nodes["musashi"]
	var foe: Node2D = current_scene._enemy_char_nodes[1]
	var list := {
		"독 피해(적)": [
			foe,
			func() -> void: bm._tick_enemy_poison(1),
			func() -> void: bm._enemy_status[1].merge({"poison_dmg": 5, "poison_dur": 3}, true),
		],
		"독 피해(영웅)": [
			hero,
			func() -> void: bm._tick_hero_poison("musashi"),
			func() -> void: bm._hero_status["musashi"].merge(
					{"poison_dmg": 5, "poison_dur": 3}, true
			),
		],
		"반격": [
			hero,
			func() -> void: bm._deal_damage_to_hero("musashi", 6, "slash", false, 1),
			func() -> void: bm._hero_status["musashi"]["counter_pending"] = 1,
		],
		"기절해서 차례를 넘김": [
			hero,
			func() -> void: current_scene._on_hero_turn_skipped("musashi"),
			Callable(),
		],
		"따라오는 방어": [hero, func() -> void: bm._heal_hero_safe("musashi", 5), Callable()],
		"쓰러진 영웅 부활": [hero, func() -> void: tm.revive("musashi", 20), func() -> void:
			tm._hero_hp["musashi"] = 1
			tm.take_damage("musashi", 5)],
		"인과응보": [current_scene._enemy_char_nodes[0], func() -> void:
			bm._mech_source_hint = "musashi"
			bm._deal_damage_to_enemy(0, 9999, "slash", false, "musashi")
			bm._mech_source_hint = "", Callable()],
	}
	for title: String in list:
		_reset()
		if list[title][2].is_valid():
			list[title][2].call()
			await _wait(4.0)
		await _measure({"event": title, "owner": "musashi"}, list[title][0], list[title][1])
	await _quick()
	await _full_squad()


# 카드를 빨리 이어 내도 결과가 달라지지 않는지: 공격이 닿은 뒤 연출을 기다리는 사이에 벌어지는 일
func _quick() -> void:
	# 방어부터 적힌 카드: 방어 연출이 터지기 전에 다음 공격 강화가 들어 있어야 한다
	for c: Resource in load("res://resources/card_catalog.gd").get_all_cards():
		if (
				c.effects.size() == 2
				and c.effects[0].effect_type == EffectRes.EffectType.BLOCK
				and c.effects[1].rule_id in ["next_attack_first_hit_bonus", "duel_preparation"]
		):
			_reset()
			bm._apply_card_effects(c, -1, "")
			await process_frame
			rows.append(
					{
						"event": "빠르게 이어 내기: " + tr(c.card_name),
						"at": {},
						"log": [],
						"hit": -1.0,
						"done": 0.0,
						"wrong": bm._hero_status["musashi"].get(
								"next_attack_first_hit_bonus", 0
						) <= 0,
					}
			)
			await _wait(1.5)
	for rule: String in ["next_attack_first_hit_bonus", "block_if_target_survives"]:
		var card: Resource = null
		for c: Resource in load("res://resources/card_catalog.gd").get_all_cards():
			if (
					c.owner_id == "musashi"
					and c.effects.size() > 1
					and c.effects[0].effect_type == EffectRes.EffectType.DAMAGE
					and c.effects.any(func(e: Resource) -> bool: return e.rule_id == rule)
			):
				card = c
		_reset()
		var hp: int = bm._enemy_hp[1]
		bm._apply_card_effects(card, 1, "")
		for _i in 300:
			await process_frame
			if bm._enemy_hp[1] < hp:
				break
		var good: bool = bm._hero_status["musashi"].get("next_attack_first_hit_bonus", 0) > 0
		if rule == "block_if_target_survives":
			bm._deal_damage_to_enemy(1, 99999, "slash", false, "")
			await _wait(2.0)
			good = bm._hero_block["musashi"] > 0
		rows.append(
				{
					"event": "빠르게 이어 내기: " + rule,
					"at": {},
					"log": [],
					"hit": -1.0,
					"done": 0.0,
					"wrong": not good,
				}
		)


# 병사가 상한에 찬 채로 상한을 늘리며 소환하는 카드: 늘어난 자리만큼 소환 이펙트가 떠야 한다
func _full_squad() -> void:
	await _open(["musashi", "cleopatra", "napoleon"], _make([["norse", "ice_wolf"]]))
	for card: Resource in load("res://resources/card_catalog.gd").get_all_cards():
		if not card.effects.any(func(e: Resource) -> bool: return e.rule_id == "raise_token_cap"):
			continue
		for full: int in [5, 6]:
			_reset()
			bm._token_cap_bonus.clear()
			bm._hero_status["napoleon"]["tokens"] = full
			await _measure(
					{"event": "%s, 병사 %d" % [tr(card.card_name), full], "owner": "napoleon"},
					current_scene._hero_char_nodes["napoleon"],
					func() -> void: await bm._apply_card_effects(card, -1, "")
			)
			rows[-1]["wrong"] = not rows[-1]["log"].any(
					func(r: Dictionary) -> bool: return r.get("name", "") == "summon_burst"
			)
