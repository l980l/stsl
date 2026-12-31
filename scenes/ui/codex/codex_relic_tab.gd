# scenes/ui/codex/codex_relic_tab.gd
# 도감의 유물 탭. 칸은 아이콘 + 이름 + 설명이다.
# 보유=컬러 / 발견(미보유)=흑백 아이콘 / 미발견=? 카드백.
extends "res://scenes/ui/codex/codex_tab.gd"

const CELL_W := 212.0
const ICON_BOX := 100.0


func _describe_tab() -> void:
	items = RelicCatalog.get_all_relics()
	noun_key = "ui.codex.relics"
	group_key = "owner"
	group_label_key = "ui.codex.group.hero"
	group_order = RelicCatalog.OWNER_ORDER


func facets() -> Array:
	# 공용 + 영웅별 ("영웅" 라벨로 표기)
	var owners: Array = []
	for owner_id: String in group_order:
		owners.append({
			"text": group_title(owner_id), "value": owner_id, "accent": group_accent(owner_id)
		})
	var cursed := {"text": tr("ui.codex.cursed"), "value": "cursed", "accent": Kit.CURSED_RED}
	return [
		{
			"title": tr("ui.codex.facet.hero"),
			"picks": state.picks("owner"),
			"column": true,
			"chips": owners,
		},
		{"title": tr("ui.codex.facet.cursed"), "picks": state.picks("cursed"), "chips": [cursed]},
		_collection_facet(),
	]


func key_of(relic: Resource) -> String:
	return RelicCatalog.relic_key(relic)


func name_of(relic: Resource) -> String:
	return tr(relic.relic_name)


func group_of(relic: Resource) -> String:
	return relic.owner_hero_id


func group_title(group_id: String) -> String:
	return tr("ui.codex.relic.common") if group_id == "" else super(group_id)


func is_discovered(relic: Resource) -> bool:
	return ProgressManager.is_relic_discovered(key_of(relic))


func is_seen(relic: Resource) -> bool:
	return ProgressManager.is_relic_seen(key_of(relic))


# 이름과 설명은 바로 만들고, 아이콘은 보일 때 만든다.
func make_cell(relic: Resource) -> Control:
	var owned := is_discovered(relic)
	var shown := owned or is_seen(relic)

	var cell := VBoxContainer.new()
	# 도트 글자는 넓어 설명이 두 줄이 된다 — 둘째 줄 자리를 준다
	cell.custom_minimum_size = Vector2(CELL_W, 202.0 if Kit.PixelSprite.enabled else 176.0)
	cell.add_theme_constant_override("separation", 7)

	var icon_row := HBoxContainer.new()
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var panel := _make_icon_panel(
			Kit.CURSED_RED if shown and relic.is_cursed else SacredPalette.BRASS_700
	)
	icon_row.add_child(panel)
	cell.add_child(icon_row)
	if not shown:
		panel.add_child(Kit.question_mark(40))

	var name_color := SacredPalette.BONE_400
	if shown:
		name_color = SacredPalette.BONE_100 if owned else SacredPalette.BONE_300
	var name_lbl := Kit.cell_label(name_of(relic) if shown else Kit.HIDDEN_TEXT, name_color, 12)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cell.add_child(name_lbl)
	if shown:
		cell.add_child(_make_description(relic))

	cell.set_meta("relic_name", relic.relic_name)
	cell.set_meta("holder", panel)
	cell.set_meta("owned", owned)
	cell.set_meta("realized", not shown)
	return cell


func _realize(cell: Control) -> void:
	var holder: Control = cell.get_meta("holder")
	var icon := TextureRect.new()
	icon.texture = IconUtils.get_relic_icon(cell.get_meta("relic_name"))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	if IconUtils.is_pixel_icon(icon.texture):
		IconUtils.fit_icon(icon, 64.0)
		icon.size = icon.custom_minimum_size
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	else:
		icon.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8
		)
	if not cell.get_meta("owned"):
		icon.material = _gray  # 발견(미보유) 흑백


func _passes_facets(relic: Resource) -> bool:
	var owners := state.picks("owner")
	if not owners.is_empty() and relic.owner_hero_id not in owners:
		return false
	if not state.picks("cursed").is_empty() and not relic.is_cursed:
		return false
	return _passes_collection(relic)


func _matches_search(relic: Resource) -> bool:
	if super(relic):
		return true
	if relic.description == "":
		return false
	return state.search in _describe(relic).to_lower()


func _describe(relic: Resource) -> String:
	return relic.format_description(tr(relic.display_description_key()))


func _make_icon_panel(border: Color) -> Panel:
	var panel := Panel.new()
	panel.custom_minimum_size = Vector2.ONE * ICON_BOX
	var style := BoxStyle.make(Kit.CARD_BACK_FILL, border)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_description(relic: Resource) -> Label:
	var desc := Kit.cell_label(_describe(relic), SacredPalette.BONE_400, 9)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.clip_text = true
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if Kit.PixelSprite.enabled:  # 두 줄을 넘으면 글자 중간이 아니라 말줄임표로 끝낸다
		desc.max_lines_visible = 2
		desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		desc.custom_minimum_size.y = 54.0  # 이름이 두 줄이어도 설명 두 줄 자리는 남긴다
		desc.mouse_filter = Control.MOUSE_FILTER_PASS
		desc.resized.connect(func() -> void:  # 말줄임된 설명은 올려 두면 전체가 보인다
			var cut := desc.get_line_count() > desc.max_lines_visible
			desc.tooltip_text = desc.text if cut else "")
	return desc
