class_name CharacterArtCache
extends RefCounted

const MAX_ENTRIES := 40
const PixelSprite := preload("res://characters/pixel_sprite.gd")

static var _textures: Dictionary = {}
static var _fifo_paths: Array[String] = []


# The exact actors already chosen for the next battle, not an entire chapter.
# Scene root names match character_placeholder's art ID conversion.
static func battle_paths(heroes: Array, enemies: Array) -> Array[String]:
	var paths: Array[String] = []
	for hero in heroes.slice(0, 3):
		var scene: PackedScene = hero.character_scene
		if scene != null:
			var id := String(scene.get_state().get_node_name(0)).to_snake_case()
			_append_existing(paths, _art("heroes", id))
	for enemy in enemies:
		if enemy.character_scene == null:
			continue  # Runtime fallback node does not use an illustration.
		var parts: PackedStringArray = String(enemy.enemy_name).split(".")
		var id: String = (
				"%s_%s" % [parts[1], parts[2]]
				if parts.size() >= 3
				else String(enemy.enemy_name)
		)
		_append_existing(paths, _art("enemies", id))
		# Only phase art belonging to this selected encounter; no chapter scan.
		for phase in range(1, enemy.phase_thresholds.size() + 1):
			_append_existing(paths, _art("enemies", "%s_p%d" % [id, phase]))
	return paths


# 전투에 실제로 나오는 그림. 픽셀 시트가 있으면 큰 일러스트는 불러오지 않는다.
static func _art(kind: String, id: String) -> String:
	return (
			PixelSprite.path(id)
			if PixelSprite.has(id)
			else "res://assets/art/%s/%s.png" % [kind, id]
	)


static func _append_existing(paths: Array[String], path: String) -> void:
	if path not in paths and ResourceLoader.exists(path):
		paths.append(path)
		var moves := path.replace("/characters/", "/moves/")  # 픽셀 시트에 딸린 동작 그림
		if moves != path and ResourceLoader.exists(moves):
			paths.append(moves)


static func get_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var cached: Texture2D = _textures.get(path)
	if cached != null:
		return cached
	var texture := load(path) as Texture2D
	if texture == null:
		return null
	while _fifo_paths.size() >= MAX_ENTRIES:
		_textures.erase(_fifo_paths.pop_front())
	_textures[path] = texture
	_fifo_paths.append(path)
	return texture


static func clear() -> void:
	_textures.clear()
	_fifo_paths.clear()


static func size() -> int:
	return _fifo_paths.size()


static func max_entries() -> int:
	return MAX_ENTRIES


static func has_texture(path: String) -> bool:
	return _textures.has(path)
