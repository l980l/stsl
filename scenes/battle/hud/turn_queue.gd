# scenes/battle/hud/turn_queue.gd
# 왼쪽 위의 차례 미리보기. 이름 대신 초상화를 놓는다 — 긴 이름을 좁은 칸에 줄이지 않는다. 전체 이름은 툴팁.
extends HBoxContainer

const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const PixelSprite := preload("res://characters/pixel_sprite.gd")
const _CHIP := 48
const _COUNT := 5
const _ENEMY_COLOR := Color(0.7, 0.25, 0.25)
const _FACE_SHARE := 0.55  # 전신 그림 너비에서 얼굴 칸이 차지하는 몫
const _FACE_TOP := 0.06

var slots: Array[Dictionary] = []  # {root, style, face, initials}
var faces: Dictionary = {}  # 일러스트 경로 → 머리 쪽 정사각 AtlasTexture


func _init() -> void:
	position = Vector2(20, 14)
	size = Vector2(Layout.WINDOW_W - 40, _CHIP)
	add_theme_constant_override("separation", 6)
	for i in range(_COUNT):
		slots.append(_make_slot())
		add_child(slots[i]["root"])


func refresh() -> void:
	var upcoming := _upcoming_actors()
	for i in range(slots.size()):
		var slot: Dictionary = slots[i]
		slot["root"].visible = i < upcoming.size()
		if i < upcoming.size():
			_fill(slot, _describe(upcoming[i]), i == 0)


func _make_slot() -> Dictionary:
	var root := PanelContainer.new()
	root.custom_minimum_size = Vector2(_CHIP, _CHIP)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.05, 0.85)
	style.border_color = SacredPalette.BRASS_500
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(2)
	root.add_theme_stylebox_override("panel", style)
	var face := TextureRect.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(face)
	# 그림이 없을 때(로컬 에셋 미설치 등) 이름 앞 두 글자
	var initials := Label.new()
	initials.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	initials.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(initials)
	return {"root": root, "style": style, "face": face, "initials": initials}


# 지금 차례와 그다음 차례들. 행동 중인 캐릭터는 미리보기의 첫 칸에도 나오므로 한 번 뺀다.
func _upcoming_actors() -> Array:
	var current: String = BattleManager.get_current_actor_id()
	var next: Array = BattleManager.get_turn_queue_preview(_COUNT + 1)
	if current == "":
		return next.slice(0, _COUNT)
	if not next.is_empty() and next[0] == current:
		next = next.slice(1)
	return ([current] + next).slice(0, _COUNT)


func _fill(slot: Dictionary, actor: Dictionary, is_current: bool) -> void:
	var is_pixel: bool = PixelSprite.has(actor["pixel"])
	var face: Texture2D = (
			PixelSprite.face(actor["pixel"]) if is_pixel else _illustration_face(actor["art"]))
	slot["face"].texture = face
	slot["face"].texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST if is_pixel
			else CanvasItem.TEXTURE_FILTER_PARENT_NODE)
	slot["initials"].text = "" if face != null else actor["name"].left(2)
	SacredTheme.attach_tooltip(slot["root"], actor["name"])
	# 테두리 색은 진영, 지금 차례는 굵고 밝게
	slot["style"].border_color = actor["color"]
	slot["style"].set_border_width_all(3 if is_current else 1)
	slot["root"].modulate = Color.WHITE if is_current else Color(1.0, 1.0, 1.0, 0.7)


# actor_id 는 "hero:이름" 또는 "enemy:번호". pixel 은 도트 그림, art 는 일러스트를 찾는 이름.
func _describe(actor_id: String) -> Dictionary:
	if actor_id.begins_with("hero:"):
		var hero_id := actor_id.trim_prefix("hero:")
		var hero: Resource = TeamManager.get_hero(hero_id)
		var portrait := "res://assets/art/heroes/%s.png" % hero_id
		if hero != null and hero.portrait != null:
			portrait = hero.portrait.resource_path
		return {
			"name": BattleText.hero_name(hero_id), "color": SacredPalette.BRASS_500,
			"art": portrait, "pixel": hero_id,
		}
	var index := actor_id.trim_prefix("enemy:").to_int()
	var enemy: Resource = BattleManager.get_enemy(index)
	if enemy == null:
		return {"name": "enemy", "color": _ENEMY_COLOR, "art": "", "pixel": ""}
	# "enemy.{신화}.{이름}" → {신화}_{이름}.png (enemy_placeholder 와 같은 규칙)
	var parts := String(enemy.enemy_name).split(".")
	var art_id := "%s_%s" % [parts[1], parts[2]] if parts.size() >= 3 else ""
	return {
		"name": BattleText.enemy_name(index), "color": _ENEMY_COLOR,
		"art": "res://assets/art/enemies/%s.png" % art_id if art_id != "" else "",
		"pixel": art_id,
	}


# 전신 일러스트에서 머리 쪽(가운데 위 정사각)만 잘라 쓴다.
func _illustration_face(path: String) -> Texture2D:
	if path == "":
		return null
	if not faces.has(path):
		faces[path] = null
		var texture: Texture2D = CharacterArtCache.get_texture(path)
		if texture != null:
			var side := minf(texture.get_width(), texture.get_height()) * _FACE_SHARE
			var face := AtlasTexture.new()
			face.atlas = texture
			face.region = Rect2(
					(texture.get_width() - side) * 0.5, texture.get_height() * _FACE_TOP,
					side, side)
			faces[path] = face
	return faces[path]
