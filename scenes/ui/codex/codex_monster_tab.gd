# scenes/ui/codex/codex_monster_tab.gd
# 도감의 몬스터 탭. 칸은 배틀씬과 같은 액자의 일러스트 + 이름 + 장치 이름 + 페이즈 선택이다.
extends "res://scenes/ui/codex/codex_tab.gd"

const MonsterThumbs := preload("res://scenes/ui/codex/monster_thumbs.gd")

const ART_DIR := "res://assets/art/enemies/"
# 배틀씬 적 스프라이트 영역 비율(= 외부 scale 1.44:2.4 = 0.6) + cover-crop + 좌우 반전 + museum mat 프레임 재현.
# 내부 art = 프레임 - MAT_INSET*2(=8). 내부 120×200(0.6) → 프레임 128×208.
const FRAME_SIZE := Vector2(128, 208)
# 픽셀 그림은 온몸을 2배로 세운다 — 가장 큰 보스가 99×164점이라 내부 200×332 가 필요하다.
const PIXEL_FRAME_SIZE := Vector2(208, 340)
const CELL_W := 156.0

var _thumbs := MonsterThumbs.new()


func _describe_tab() -> void:
	items = MonsterCatalog.get_all_monsters()
	noun_key = "ui.codex.monsters"
	group_key = "myth"
	group_label_key = "ui.codex.group.myth"
	group_order = MonsterCatalog.MYTH_ORDER
	realize_per_frame = 12  # 썸네일을 비동기 로딩하므로 칸 하나는 가볍다


func close() -> void:
	_thumbs.close()


func facets() -> Array:
	var myths: Array = []
	for myth: String in group_order:
		myths.append(
			{"text": group_title(myth), "value": myth, "accent": SacredPalette.BRASS_400}
		)
	return [{
		"title": tr("ui.codex.facet.myth"),
		"picks": state.picks("myth"),
		"column": true,
		"chips": myths,
	}]


func key_of(monster: Resource) -> String:
	return MonsterCatalog.monster_key(monster)


func name_of(monster: Resource) -> String:
	return tr(monster.enemy_name)


func group_of(monster: Resource) -> String:
	return monster.mythology


func group_title(group_id: String) -> String:
	return tr("ui.codex.myth.%s" % group_id)


func group_accent(_group_id: String) -> Color:
	return SacredPalette.BRASS_400


func is_discovered(monster: Resource) -> bool:
	return ProgressManager.is_monster_discovered(key_of(monster))


func is_seen(monster: Resource) -> bool:
	return ProgressManager.is_monster_seen(key_of(monster))


# 몬스터 셀 — 일러스트는 가상 스크롤로 지연 생성하고 이름과 페이즈 버튼은 바로 만든다.
func make_cell(monster: Resource) -> Control:
	var discovered := is_discovered(monster)
	var base := _art_base(monster)
	var has_dots := Kit.PixelSprite.has(base)
	var frame_size := PIXEL_FRAME_SIZE if has_dots else FRAME_SIZE

	var cell := VBoxContainer.new()
	cell.custom_minimum_size = Vector2(maxf(CELL_W, frame_size.x), frame_size.y + 78.0)
	cell.add_theme_constant_override("separation", 6)

	var art_row := HBoxContainer.new()
	art_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var frame := Control.new()
	frame.custom_minimum_size = frame_size
	art_row.add_child(frame)
	cell.add_child(art_row)
	var holder := _fill_frame(frame, has_dots)
	if not discovered:
		holder.add_child(Kit.question_mark(48))

	var shown_name := name_of(monster) if discovered else Kit.HIDDEN_TEXT
	var name_lbl := Kit.cell_label(
			shown_name, SacredPalette.BONE_100 if discovered else SacredPalette.BONE_400, 12
	)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cell.add_child(name_lbl)
	_add_mechanics(cell, frame, MonsterCatalog.mechanic_texts(monster) if discovered else [])

	cell.set_meta("art_base", base)
	cell.set_meta("holder", holder)
	cell.set_meta("phase", 1)
	cell.set_meta("realized", not discovered)
	if discovered:
		_add_phase_buttons(cell, _phase_count(base))
	return cell


# 배틀씬과 동일: cover-crop(영역 채움) + 좌우 반전(flip_h — 배틀의 음수 x scale 재현).
func _realize(cell: Control) -> void:
	var illust := TextureRect.new()
	illust.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	illust.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	illust.flip_h = true
	illust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.get_meta("holder").add_child(illust)
	illust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cell.set_meta("illust", illust)
	_show_phase(cell, cell.get_meta("phase"))


func _passes_facets(monster: Resource) -> bool:
	var myths := state.picks("myth")
	return myths.is_empty() or monster.mythology in myths


# 액자 안쪽(MAT_INSET 만큼)에 일러스트를 담을 칸을 만들어 돌려준다. 매트·테두리는 그 위에 얹는다.
func _fill_frame(frame: Control, has_dots: bool) -> Control:
	var holder := Control.new()
	holder.clip_contents = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(holder)
	holder.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MuseumMatFrame.MAT_INSET
	)
	var bg := ColorRect.new()
	# 도트 그림은 배경이 없어 어두운 몸이 묻히지 않게 밝힌다
	bg.color = Color(0.20, 0.21, 0.27) if has_dots else Color(0.06, 0.05, 0.10, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := MuseumMatFrame.new()
	frame.add_child(mat)
	mat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return holder


# 장치 이름 한 줄. 칸 높이가 같도록 장치가 없거나 발견하지 못한 칸은 빈 줄로 둔다. 설명은 그림의 툴팁에 있다.
func _add_mechanics(cell: Control, frame: Control, mechanics: Array) -> void:
	var names := mechanics.map(func(m: Dictionary) -> String: return m["name"])
	var label := Kit.cell_label(" · ".join(names), SacredPalette.BRASS_300, 10)
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.add_child(label)
	var lines := mechanics.map(
		func(m: Dictionary) -> String: return "%s — %s" % [m["name"], m["desc"]]
	)
	SacredTheme.attach_tooltip(frame, "\n".join(lines))


# "enemy.{myth}.{slug}" → "{myth}_{slug}" (art 파일 베이스)
func _art_base(monster: Resource) -> String:
	var parts: PackedStringArray = monster.enemy_name.split(".")
	return "%s_%s" % [parts[1], parts[2]] if parts.size() >= 3 else monster.enemy_name


# 페이즈 phase(1=기본, 2=_p1, ...) 의 그림 이름
func _sheet(base: String, phase: int) -> String:
	return base if phase <= 1 else "%s_p%d" % [base, phase - 1]


func _art_path(sheet: String) -> String:
	return ART_DIR + sheet + ".png"


# 보여 줄 수 있는 페이즈 수 (기본 + _p1, _p2, ...). 배포판에는 큰 원본이 없어 도트 시트를 먼저 본다.
func _phase_count(base: String) -> int:
	var count := 1
	while true:
		var next := _sheet(base, count + 1)
		if not Kit.PixelSprite.has(next) and not ResourceLoader.exists(_art_path(next)):
			break
		count += 1
	return count


# 페이즈 일러스트 적용 — 썸네일 비동기 요청 (캐시되어 있으면 즉시)
func _show_phase(cell: Control, phase: int) -> void:
	cell.set_meta("phase", phase)
	var illust: TextureRect = cell.get_meta("illust")
	var sheet := _sheet(cell.get_meta("art_base"), phase)
	if not Kit.PixelSprite.has(sheet):
		_thumbs.request(_art_path(sheet), illust)
		return
	illust.texture = Kit.PixelSprite.still(sheet)
	illust.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	illust.set_anchors_preset(Control.PRESET_TOP_LEFT)
	illust.size = illust.texture.get_size() * Kit.PixelSprite.DOT
	var room: Vector2 = illust.get_parent().size
	illust.position = Vector2(
		roundf((room.x - illust.size.x) * 0.5), room.y - illust.size.y - 2.0
	)


func _add_phase_buttons(cell: Control, count: int) -> void:
	if count <= 1:
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	for phase in range(1, count + 1):
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.text = str(phase)
		button.custom_minimum_size = Vector2(28, 24)
		button.add_theme_font_size_override("font_size", Kit.fs(10))
		button.pressed.connect(func() -> void:
			realize(cell)  # 아직 화면에 들어오지 않아 그림이 없을 수 있다
			_show_phase(cell, phase)
			_mark_phase(row, phase))
		row.add_child(button)
	cell.add_child(row)
	_mark_phase(row, 1)


func _mark_phase(row: HBoxContainer, active: int) -> void:
	for button: Button in row.get_children():
		var on := button.text == str(active)
		var style := BoxStyle.make(
			Color(SacredPalette.BRASS_500, 0.22) if on else Kit.DIM_FILL,
			SacredPalette.BRASS_400 if on else SacredPalette.BRASS_700
		)
		style.set_corner_radius_all(2)
		BoxStyle.dress(button, style, style)
		button.add_theme_color_override(
				"font_color", SacredPalette.BONE_100 if on else SacredPalette.BONE_400
		)
