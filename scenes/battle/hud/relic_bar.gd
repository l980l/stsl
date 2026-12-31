# scenes/battle/hud/relic_bar.gd
# 왼쪽 위의 시너지와 유물 아이콘 줄.
extends FlowContainer

const BattleText := preload("res://scenes/battle/chips/battle_text.gd")
const Layout := preload("res://scenes/battle/battle_layout.gd")
const _PER_ROW := 11
const _ICON_SIZE := 28.0
const _SYNERGY_COLOR := Color(1.0, 0.0, 1.0)
const _RELIC_COLOR := Color(1.0, 0.85, 0.3)


func _init() -> void:
	position = Vector2(20, 70)
	size = Vector2(Layout.WINDOW_W / 3.0 - 20.0, 144)  # 유물이 많으면 줄을 바꾼다
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 4)
	# 아이콘만 마우스를 받는다 — 옆 목록의 신화 아이콘을 가리지 않는다
	mouse_filter = Control.MOUSE_FILTER_PASS


func refresh() -> void:
	for child: Node in get_children():
		child.queue_free()
	var synergies: Array = BattleManager.get_active_synergies()
	var slot: float = IconUtils.hud_slot(
			synergies.size() + GameManager.relics.size(), _PER_ROW * 2)
	for synergy: Dictionary in synergies:
		var key: String = synergy["desc_key"]
		var title := tr(synergy["name_key"])
		_add_icon(
				IconUtils.get_synergy_icon(synergy["name_key"]), title, _SYNERGY_COLOR, slot,
				"%s\n%s" % [title, BattleText.trf(key, BattleText.desc_args(key))])
	for relic: Resource in GameManager.relics:
		_add_icon(
				IconUtils.get_relic_icon(relic.relic_name), tr(relic.relic_name), _RELIC_COLOR,
				slot, _relic_tooltip(relic))


func _relic_tooltip(relic: Resource) -> String:
	var tip := "%s\n%s" % [
		tr(relic.relic_name), relic.format_description(tr(relic.display_description_key())),
	]
	var lore_key: String = relic.lore_key()
	var lore := tr(lore_key) if lore_key != "" else ""
	if lore != "" and lore != lore_key:
		tip += "\n\n「%s」" % lore
	return tip


# 그림이 없으면 이름을 글자로 보여 준다.
func _add_icon(
		texture: Texture2D, title: String, title_color: Color, slot: float, tip: String) -> void:
	var item: Control
	if texture != null:
		var icon := TextureRect.new()
		icon.texture = texture
		IconUtils.fit_icon(icon, _ICON_SIZE, slot)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		item = icon
	else:
		var label := Label.new()
		label.text = "[%s]" % title
		label.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
		label.modulate = title_color
		item = label
	item.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(item)
	SacredTheme.attach_tooltip(item, tip)
