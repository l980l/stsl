# autoload/icon_utils.gd
extends Node

const STATUS_DIR := "res://assets/art/ui/status/"
const SYNERGY_DIR := "res://assets/art/ui/synergy/"
const RELIC_DIR := "res://assets/art/ui/relic/"
const MAP_DIR := "res://assets/art/ui/map/"
const INTENT_DIR := "res://assets/art/ui/intent/"
const HUD_DIR := "res://assets/art/ui/hud/"
const SIGNATURE_DIR := "res://assets/art/ui/signature/"
const TOAST_DIR := "res://assets/art/ui/toast/"
const UI_DIR := "res://assets/art/ui/"
const CARD_TYPE_DIR := "res://assets/art/cards/cardtypes/"
const PIXEL_DIR := "res://assets/pixel/icons/"  # tools/pixel/icons.py 가 만든다. 있으면 옛 아이콘보다 먼저 쓴다
const PixelSprite := preload("res://characters/pixel_sprite.gd")

const _ROOM_ICON_FILES := {
	0: "icon_room_battle",
	1: "icon_room_elite",
	2: "icon_room_rest",
	3: "icon_room_shop",
	4: "icon_room_boss",
	5: "icon_room_event",
}

const STATUS_FILE_ALIAS := {
	"poison_dmg": "poison",
	"counter_pending": "counter_block",  # 카운터 준비 — 방패 아이콘 재사용
	"duel_lock": "power_bonus_per_hit",  # 결투 — 검/피해 증가 아이콘 재사용
}

var _cache: Dictionary = {}

const _INTENT_ICON_FILES := {
	0: "attack",
	1: "buff",
	2: "debuff",
	3: "power",
	4: "prepare",
	13: "prepare",  # CHARGE_UP — prepare 아이콘 재활용
}

const _CARD_TYPE_ICON_FILES := {
	0: "attack",
	1: "skill",
	2: "power",
}

# 인텐트 종류별 단색 라인 아이콘 (intent/) — action_type/status_type/target 로 결정. 이모지 라벨 대체.
# action_type int: 0=ATTACK 1=BUFF 2=DEBUFF 3=SPECIAL 4=PREPARE 5=HEAL_ALLY 6=BUFF_ALLY
#   7=COUNTER_PREPARE 8=MARK_TARGET 9=SACRIFICE 10=WARD 11=SUMMON 12=MIMIC 13=CHARGE_UP
#   14=DISPEL 15=FORM_SWITCH 16=CHANGE_AFFINITY 17=INFLICT_WEAKNESS. TargetType.ALL == 3.
const _INTENT_STATUS_ICON := {
	"strength": "strength", "block": "block", "speed_bonus": "haste",
	"weak": "weak", "vulnerable": "vulnerable", "poison": "poison",
	"charm": "charm", "speed_penalty": "slow", "stun": "stun", "silence": "silence",
}
const _INTENT_ACTION_ICON := {
	4: "prepare", 5: "heal", 7: "counter", 8: "mark", 9: "sacrifice",
	10: "ward", 11: "summon", 12: "mimic", 13: "charge_up",
	3: "special", 14: "special", 15: "form_switch", 16: "special", 17: "debuff",
}


func get_status_icon(key: String) -> Texture2D:
	var fname: String = STATUS_FILE_ALIAS.get(key, key)
	var pixel := _pixel_icon("status", fname)
	if pixel != null:
		return pixel
	var svg_path := STATUS_DIR + fname + ".svg"
	if ResourceLoader.exists(svg_path):
		return _load(svg_path)
	return _load(STATUS_DIR + fname + ".png")


func get_synergy_icon(name_key: String) -> Texture2D:
	var fname := _strip(name_key)
	var pixel := _pixel_icon("synergy", fname)
	if pixel != null:
		return pixel
	var svg_path := SYNERGY_DIR + fname + ".svg"
	if ResourceLoader.exists(svg_path):
		return _load(svg_path)
	return _load(SYNERGY_DIR + fname + ".png")


func get_room_icon(room_type: int) -> Texture2D:
	var fname: String = _ROOM_ICON_FILES.get(room_type, "")
	if fname == "":
		return null
	var pixel := _pixel_icon("map", fname)
	if pixel != null:
		return pixel
	var svg_path := MAP_DIR + fname + ".svg"
	if ResourceLoader.exists(svg_path):
		return _load(svg_path)
	return _load(MAP_DIR + fname + ".png")


func get_relic_icon(name_key: String) -> Texture2D:
	var fname := _strip(name_key)
	# 변형 렐릭(sacred_scroll_1 등)은 끝의 _숫자를 떼고 base 아이콘을 공유
	var us := fname.rfind("_")
	var base := fname.substr(0, us) if us > 0 and fname.substr(us + 1).is_valid_int() else fname
	var pixel := _pixel_icon("relic", base)
	if pixel != null:
		return pixel
	var svg_path := RELIC_DIR + fname + ".svg"
	if ResourceLoader.exists(svg_path):
		return _load(svg_path)
	var png_path := RELIC_DIR + fname + ".png"
	if ResourceLoader.exists(png_path):
		return _load(png_path)
	if base != fname:
		return _load(RELIC_DIR + base + ".svg")
	return _load(png_path)


func get_intent_icon(action_type: int) -> Texture2D:
	var fname: String = _INTENT_ICON_FILES.get(action_type, "")
	if fname == "":
		return null
	return _load(INTENT_DIR + fname + ".svg")


func get_intent_icon_for(intent) -> Texture2D:
	if intent == null:
		return null
	var at: int = intent.action_type
	var fname: String = ""
	if at == 0:  # ATTACK — target ALL 이면 광역 아이콘
		fname = "attack_all" if int(intent.target) == 3 else "attack"
	elif at == 1 or at == 6:  # BUFF / BUFF_ALLY — 부여 스탯 아이콘
		fname = _INTENT_STATUS_ICON.get(intent.status_type, "buff")
	elif at == 2:  # DEBUFF — 상태이상 아이콘
		fname = _INTENT_STATUS_ICON.get(intent.status_type, "debuff")
	else:
		fname = _INTENT_ACTION_ICON.get(at, "")
	if fname == "":
		return null
	var pixel := _pixel_icon("intent", fname)
	if pixel != null:
		return pixel
	return _load(INTENT_DIR + fname + ".svg")


# intent/ 의 임의 라인 아이콘 (warning, dead 등 — action_type 비의존)
func get_intent_named(name: String) -> Texture2D:
	var pixel := _pixel_icon("intent", name)
	return pixel if pixel != null else _load(INTENT_DIR + name + ".svg")


# 신화 시그니처 아이콘 (signature_name: hubris/ragnarok/karma/kekkai/egyptian_curse/yin_yang)
func get_signature_icon(name: String) -> Texture2D:
	var pixel := _pixel_icon("signature", name)
	return pixel if pixel != null else _load(SIGNATURE_DIR + name + ".svg")


# 토스트 아이콘 (victory/defeat 등)
func get_toast_icon(name: String) -> Texture2D:
	var pixel := _pixel_icon("toast", name)
	return pixel if pixel != null else _load(TOAST_DIR + name + ".svg")


func get_card_type_icon(card_type: int) -> Texture2D:
	var fname: String = _CARD_TYPE_ICON_FILES.get(card_type, "")
	if fname == "":
		return null
	var pixel := _pixel_icon("card", fname)
	return pixel if pixel != null else _load(CARD_TYPE_DIR + "card_type_" + fname + ".png")


func get_energy_icon() -> Texture2D:
	return get_ui_icon("hud/energy")


func get_counter_icon() -> Texture2D:
	return get_ui_icon("clock")


func get_power_icon(base_key: String) -> Texture2D:
	var fname := base_key.replace(".", "_")
	var pixel := _pixel_icon("status", fname)
	return pixel if pixel != null else _load(STATUS_DIR + fname + ".svg")


# 화면 단추·장식 아이콘. path 는 assets/art/ui 아래 경로(확장자 빼고, 예: "icons/deck-fan")
func get_ui_icon(path: String) -> Texture2D:
	var pixel := _pixel_icon("ui", path.get_file())
	return pixel if pixel != null else _load(UI_DIR + path + ".svg")


func _pixel_icon(kind: String, fname: String) -> Texture2D:
	var path := PIXEL_DIR + kind + "/" + fname + ".png"
	return _load(path) if PixelSprite.enabled and ResourceLoader.exists(path) else null


func is_pixel_icon(tex: Texture2D) -> bool:
	return tex != null and tex.resource_path.begins_with(PIXEL_DIR)


# 아이콘 칸 크기. 픽셀 아이콘은 점이 고르게 보이도록 pixel_slot(없으면 slot)에 가장 가까운 정수배로 키우고 흐리지 않게 그린다.
func fit_icon(rect: TextureRect, slot: float, pixel_slot: float = slot) -> void:
	var side := slot
	if is_pixel_icon(rect.texture):
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		side = maxf(1.0, roundf(pixel_slot / rect.texture.get_width())) * rect.texture.get_width()
	rect.custom_minimum_size = Vector2(side, side)


# 화면 위 렐릭·시너지 줄의 픽셀 칸. 보통 2배(48), room 개를 넘을 만큼 많으면 이름표를 가리지 않게 1배(24).
func hud_slot(count: int, room: int) -> float:
	return 48.0 if count <= room else 24.0


# 아이콘만 있는 단추(TextureButton). 칸이 픽셀 그림의 정수배(2배)여야 점이 고르다.
func dress_button(btn: TextureButton, path: String) -> void:
	btn.texture_normal = get_ui_icon(path)
	btn.texture_filter = icon_filter(btn.texture_normal)


# 네모 테두리 단추(IconButton 테마). 픽셀 아이콘은 테마의 18칸 대신 2배 크기로 놓고, 작은 그림(_small)이 따로 있으면 그것을 쓴다.
func dress_icon_button(btn: Button, path: String) -> void:
	var small := _pixel_icon("ui", path + "_small")
	btn.icon = small if small != null else get_ui_icon(path)
	btn.texture_filter = icon_filter(btn.icon)
	if is_pixel_icon(btn.icon):
		btn.add_theme_constant_override("icon_max_width", btn.icon.get_width() * 2)
	else:
		btn.remove_theme_constant_override("icon_max_width")


# 칸(box) 한가운데에 놓는다. 픽셀 아이콘은 pixel_slot 에 맞춘 정수배, 옛 아이콘은 칸 크기 그대로.
func place_icon(rect: TextureRect, box: Rect2, pixel_slot: float) -> void:
	fit_icon(rect, box.size.x, pixel_slot)
	rect.size = rect.custom_minimum_size
	rect.position = (box.position + (box.size - rect.size) * 0.5).round()


func icon_filter(tex: Texture2D) -> CanvasItem.TextureFilter:
	return (
			CanvasItem.TEXTURE_FILTER_NEAREST
			if is_pixel_icon(tex)
			else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	)


# 라벨 글 앞에 작은 그림을 끼운다. parts: [[ui 그림 이름, 옛 글자, 글], ...]. 그림은 라벨이 다시 그려질 때 글자 위치에 맞춰 놓인다.
func set_label_icons(lbl: Label, parts: Array) -> void:
	var text := ""
	var marks: Array = []  # [그림, 앞에 오는 글]
	for part: Array in parts:
		if text != "":
			text += " "
		var tex := _pixel_icon("ui", part[0])
		if tex == null:
			text += part[1] + part[2]
			continue
		marks.append([tex, text])
		var space := _label_text_width(lbl, " ")
		text += "\u00a0".repeat(
				ceili((tex.get_width() * 2 + 4) / maxf(space, 1.0))
		) + part[2].strip_edges()
	lbl.set_meta("icon_marks", marks)
	lbl.texture_filter = (
			CanvasItem.TEXTURE_FILTER_PARENT_NODE
			if marks.is_empty()
			else CanvasItem.TEXTURE_FILTER_NEAREST
	)
	lbl.text = text
	if not marks.is_empty() and not lbl.draw.is_connected(_draw_label_icons):
		lbl.draw.connect(_draw_label_icons.bind(lbl))
	lbl.queue_redraw()


func set_gold_text(lbl: Label, amount: int) -> void:
	set_label_icons(lbl, [["gold", "⛬ ", "%dg" % amount]])


func _label_text_width(lbl: Label, text: String) -> float:
	return lbl.get_theme_font("font").get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")
	).x


func _draw_label_icons(lbl: Label) -> void:
	var left := 0.0
	var free_w := lbl.size.x - _label_text_width(lbl, lbl.text)
	if lbl.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		left = free_w * 0.5
	elif lbl.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		left = free_w
	var line_h: float = lbl.get_theme_font("font").get_height(lbl.get_theme_font_size("font_size"))
	var mid := (
			lbl.size.y * 0.5
			if lbl.vertical_alignment == VERTICAL_ALIGNMENT_CENTER
			else line_h * 0.5
	)
	var m := lbl.modulate
	# 글자 색조가 그림에 묻지 않게
	var keep := Color(1.0 / maxf(m.r, 0.01), 1.0 / maxf(m.g, 0.01), 1.0 / maxf(m.b, 0.01))
	for mark: Array in lbl.get_meta("icon_marks", []):
		var size: Vector2 = mark[0].get_size() * 2.0
		var at := Vector2(left + _label_text_width(lbl, mark[1]), mid - size.y * 0.5).round()
		lbl.draw_texture_rect(mark[0], Rect2(at, size), false, keep)


# 점 dots 개짜리 둥근 구슬 (카드 비용·희귀도 보석). 색 네 단계, 테두리 한 점.
func dot_circle(hi: Color, mid: Color, lo: Color, ring: Color, dots: int) -> ImageTexture:
	var img := Image.create(dots, dots, false, Image.FORMAT_RGBA8)
	var c := Vector2.ONE * (dots - 1) * 0.5
	var r := dots * 0.5
	var inside := func(x: int, y: int) -> bool: return Vector2(x, y).distance_to(c) < r
	for y in dots:
		for x in dots:
			if not inside.call(x, y):
				continue
			if not (inside.call(
					x - 1, y
			) and inside.call(x + 1, y) and inside.call(x, y - 1) and inside.call(x, y + 1)):
				img.set_pixel(x, y, ring)
				continue
			var t := clampf(
					Vector2(x, y).distance_to(Vector2(0.32, 0.28) * dots) / (dots * 0.6), 0.0, 1.0
			)
			img.set_pixel(
					x,
					y,
					hi if t < 0.2 else (mid if t < 0.6 else mid.lerp(lo, 0.5 if t < 0.85 else 1.0))
			)
	return ImageTexture.create_from_image(img)


func _strip(key: String) -> String:
	var parts := key.split(".")
	return parts[1] if parts.size() >= 2 else key


func _load(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = tex
	return tex
