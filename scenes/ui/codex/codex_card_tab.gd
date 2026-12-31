# scenes/ui/codex/codex_card_tab.gd
# 도감의 카드 탭. 카드는 실제 카드 장면(card_scene_v2)을 그대로 줄여 쓴다.
extends "res://scenes/ui/codex/codex_tab.gd"

const CardFront := preload("res://scenes/card/card_scene_v2.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")

const RARITY_KEYS := ["common", "uncommon", "rare", "legendary", "divine"]
const TYPE_KEYS := ["attack", "skill", "power"]
const CARD_SIZE := Vector2(132.0, 132.0 / 0.7)  # 도감 카드 표시 크기 (카드 비율 0.7)
const CELL_W := 150.0

# 모던 카드(card_scene_v2)와 동일한 희귀도 보석 색 — 도감 필터 보석 칩에 사용
const GEM_COLORS := {
	"common": {"hi": Color("#ffffff"), "mid": Color("#e5e0d2"), "lo": Color("#8b8676")},
	"uncommon": {"hi": Color("#d8ecff"), "mid": Color("#4d8edb"), "lo": Color("#112a52")},
	"rare": {"hi": Color("#e8d4ff"), "mid": Color("#a458d6"), "lo": Color("#3a124f")},
	"legendary": {"hi": Color("#fce6a8"), "mid": Color("#d4a948"), "lo": Color("#6b5418")},
	"divine": {"hi": Color("#ffd2d4"), "mid": Color("#d94a50"), "lo": Color("#4a0d10")},
}


func _describe_tab() -> void:
	items = CardCatalog.shown_cards()
	noun_key = "ui.codex.cards"
	group_key = "hero"
	group_label_key = "ui.codex.group.hero"
	group_order = CardCatalog.HERO_ORDER
	sort_keys = ["cost", "rarity", "type", "name"]


func facets() -> Array:
	var rarities: Array = []
	for i in RARITY_KEYS.size():
		rarities.append({
			"value": i,
			"accent": GEM_COLORS[RARITY_KEYS[i]]["mid"],
			"icon": _make_gem(GEM_COLORS[RARITY_KEYS[i]]),
		})
	var types: Array = []
	for i in TYPE_KEYS.size():
		types.append({"value": i, "icon": IconUtils.get_card_type_icon(i)})
	var heroes: Array = []
	for hero_id: String in CardCatalog.HERO_ORDER:
		heroes.append(
			{"text": Kit.hero_name(hero_id), "value": hero_id, "accent": Kit.HERO_ACCENT[hero_id]}
		)
	return [
		{"title": tr("ui.codex.facet.rarity"), "picks": state.picks("rarity"), "chips": rarities},
		{"title": tr("ui.codex.facet.type"), "picks": state.picks("type"), "chips": types},
		{"title": tr("ui.codex.facet.cost"), "picks": state.picks("cost"), "chips": _cost_chips()},
		{
			"title": tr("ui.codex.facet.hero"),
			"picks": state.picks("hero"),
			"column": true,
			"chips": heroes,
		},
		_collection_facet(),
	]


func key_of(card: Resource) -> String:
	return CardCatalog.card_key(card)


func name_of(card: Resource) -> String:
	return tr(card.card_name)


func group_of(card: Resource) -> String:
	return card.owner_id


func is_discovered(card: Resource) -> bool:
	return ProgressManager.is_card_discovered(key_of(card))


func is_seen(card: Resource) -> bool:
	return ProgressManager.is_card_seen(key_of(card))


# 셀 프레임 — 크기는 미리 확정(레이아웃·스크롤 정확). 보유/발견 카드 비주얼은
# 뷰포트에 들어올 때 지연 생성(가상 스크롤). 미발견 카드백은 경량이라 즉시.
func make_cell(card: Resource) -> Control:
	var shown := is_discovered(card) or is_seen(card)
	var holder := Control.new()
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.custom_minimum_size = CARD_SIZE
	if not shown:
		holder.add_child(_make_card_back())

	var cell := VBoxContainer.new()
	cell.custom_minimum_size = Vector2(CELL_W, CARD_SIZE.y + 26.0)
	cell.add_theme_constant_override("separation", 9)
	cell.add_child(holder)

	# 캡션 (희귀도 · 타입) — 보유/발견 시 노출 (미발견은 가림)
	var caption := Kit.HIDDEN_TEXT
	if shown:
		caption = "%s · %s" % [
			tr("ui.reward.rarity.%s" % RARITY_KEYS[card.rarity]),
			tr("card_type.%s.name" % TYPE_KEYS[card.card_type]),
		]
	var label := Kit.eyebrow(caption, SacredPalette.BONE_400, 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(label)

	cell.set_meta("card", card)
	cell.set_meta("holder", holder)
	cell.set_meta("realized", not shown)
	return cell


# 카드 그림은 다른 스레드에서 읽는다. 다 읽은 칸만 카드를 만든다.
func is_art_ready(cell: Control) -> bool:
	if cell.has_meta("art"):
		return true
	var card: Resource = cell.get_meta("card")
	var path: String = CardFront.art_path(card)
	if path == "" or CardFront.has_art(card) or not ResourceLoader.exists(path):
		return true
	if not cell.has_meta("art_asked"):
		cell.set_meta("art_asked", true)
		ResourceLoader.load_threaded_request(path)
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return false
	cell.set_meta("art", ResourceLoader.load_threaded_get(path))
	return true


func _realize(cell: Control) -> void:
	var card: Resource = cell.get_meta("card")
	var face: Control = CARD_SCENE.instantiate()
	var native: Vector2 = face.custom_minimum_size
	if native.x <= 0.0:
		native = Vector2(140, 200)
	face.scale = Vector2.ONE * (CARD_SIZE.x / native.x)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.setup(card, 1)  # Mode.REWARD
	if not is_discovered(card):
		# 발견(관측)만 — 흑백 (자식 트리는 _ready 후 생성되므로 ready 시점에 적용)
		face.ready.connect(_turn_gray.bind(face), CONNECT_ONE_SHOT)
	cell.get_meta("holder").add_child(face)
	cell.remove_meta("art")  # 카드가 제 그림을 들고 있다


func _passes_facets(card: Resource) -> bool:
	var values := {
		"rarity": card.rarity, "type": card.card_type, "cost": card.cost, "hero": card.owner_id
	}
	for facet: String in values:
		var picks := state.picks(facet)
		if not picks.is_empty() and values[facet] not in picks:
			return false
	return _passes_collection(card)


func _matches_search(card: Resource) -> bool:
	if super(card):
		return true
	var texts: PackedStringArray = []
	for effect: Resource in card.effects:
		texts.append(effect.display_text())
	return state.search in " ".join(texts).to_lower()


func _sort_value(card: Resource) -> Variant:
	match state.sort:
		"rarity":
			return card.rarity
		"type":
			return card.card_type
		"name":
			return name_of(card)
	return card.cost


func _tie_value(card: Resource) -> int:
	return card.cost


func _cost_chips() -> Array:
	var costs: Array = []
	for card: Resource in items:
		if card.cost not in costs:
			costs.append(card.cost)
	costs.sort()
	# 비용 칩 동일 크기
	return costs.map(func(cost: int) -> Dictionary:
		return {"text": str(cost), "value": cost, "width": 38}
	)


# 흑백 처리 — 루트에 머티리얼, 전 자식 use_parent_material
func _turn_gray(face: CanvasItem) -> void:
	face.material = _gray
	_use_parent_material(face)


func _use_parent_material(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasItem:
			# 카드 뒤의 빛(자기 셰이더로 투명해지는 네모)까지 흑백 재질로 바꾸면 회색 판이 된다
			if child.material != null and not child.has_meta("_px_grad"):
				continue
			child.use_parent_material = true
			_use_parent_material(child)


func _make_card_back() -> Control:
	var panel := Panel.new()
	panel.custom_minimum_size = CARD_SIZE
	panel.size = CARD_SIZE
	var style := BoxStyle.make(Kit.CARD_BACK_FILL, SacredPalette.BRASS_700)
	style.set_corner_radius_all(3)
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(Kit.question_mark(48))

	var stamp := Kit.eyebrow(tr("ui.codex.collection.locked"), SacredPalette.BONE_400, 7)
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stamp.offset_top = -22.0
	stamp.offset_bottom = -8.0
	if Kit.PixelSprite.enabled and SacredTheme.pixel_size(SacredTheme.FS_SMALL) > 15:
		# 유니폰트(중국어·그리스어·러시아어)는 글자가 아래로 처져 테두리를 덮는다
		stamp.offset_top -= 4.0
		stamp.offset_bottom -= 4.0
	panel.add_child(stamp)
	return panel


# 모던 카드 보석 텍스처 생성 (card_scene_v2._make_circle_texture 미러, ring = lo 색)
static func _make_gem(colors: Dictionary) -> ImageTexture:
	var mid: Color = colors["mid"]
	var lo: Color = colors["lo"]
	var soft_hi := mid.lerp(colors["hi"], 0.65)
	if Kit.PixelSprite.enabled:
		return IconUtils.dot_circle(soft_hi, mid, lo, lo, 10)
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center := Vector2.ONE * size * 0.5
	var outer_r := size * 0.5
	var light := Vector2(size * 0.35, size * 0.30)
	var inner_r := outer_r - size * 0.08
	var reach := inner_r + center.distance_to(light)
	for y in size:
		for x in size:
			var p := Vector2(x, y)
			var from_center := p.distance_to(center)
			if from_center > outer_r:
				continue
			var alpha := minf(1.0, outer_r - from_center)
			var color := lo
			if from_center <= inner_r:
				var t := clampf(p.distance_to(light) / reach, 0.0, 1.0)
				color = soft_hi.lerp(mid, t / 0.5) if t < 0.5 else mid.lerp(lo, (t - 0.5) / 0.5)
			img.set_pixel(x, y, Color(color, color.a * alpha))
	return ImageTexture.create_from_image(img)
