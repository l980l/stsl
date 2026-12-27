# 적과 영웅마다 필요한 동작을 뽑는다 → tools/pixel/moves/need.json (동작을 짤 때 보는 표)
# HOME=<임시 폴더> Godot --headless --path . -s res://tools/pixel/need.gd
extends SceneTree

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const Intent := preload("res://resources/intent_resource.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var pick := load("res://characters/motion_pick.gd")
	var out := {}
	for card: Resource in load("res://resources/card_catalog.gd").get_all_cards():
		var dtype: String = pick.card_damage_type(card)
		var name: String = (dtype if dtype != "" else "attack") + ("_strong" if pick.is_strong(card) else "") if dtype != "" or int(card.card_type) == 0 else _support(pick, card)
		_add(out, card.owner_id, name)
	for enemy: Resource in load("res://resources/monster_catalog.gd").get_all_monsters():
		var id: String = enemy.enemy_name.trim_prefix("enemy.").replace(".", "_")
		var lists: Array = [enemy.intent_pattern] + enemy.phase_patterns
		var low := 99999
		var high := 0
		for list: Array in lists:
			for it: Resource in list:
				if it.action_type == Intent.ActionType.ATTACK:
					low = mini(low, it.value)
					high = maxi(high, it.value)
		for p in lists.size():
			for it: Resource in lists[p]:
				var name := "cast"
				if it.action_type == Intent.ActionType.ATTACK:
					name = it.damage_type if it.damage_type != "" else "attack"
					if it.value >= high and high >= low * 1.4:
						name += "_strong"
				else:
					name = pick.kind(it)
				var sheet := id if p == 0 else "%s_p%d" % [id, p]
				_add(out, sheet if PixelSprite.has(sheet) else id, name)
	var f := FileAccess.open("res://tools/pixel/moves/need.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "", true) .replace("},", "},\n") + "\n")
	f.close()
	print("필요한 동작 %d명" % out.size())
	quit()

func _support(pick: GDScript, card: Resource) -> String:
	for e: Resource in card.effects:
		if pick._support(e) != "":
			return pick._support(e)
	return "cast"

func _add(out: Dictionary, id: String, name: String) -> void:
	var d: Dictionary = out.get_or_add(id, {})
	d[name] = d.get(name, 0) + 1
