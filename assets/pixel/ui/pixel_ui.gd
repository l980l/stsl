# assets/pixel/ui/pixel_ui.gd
# 화면에 올라오는 Control 을 하나씩 픽셀 모양으로 갈아입힌다 (SacredTheme 이 부른다).
# 화면 코드가 정한 글꼴·글자 크기·StyleBoxFlat 은 그대로 두고, 그 값을 읽어 도트 글꼴과 도트 상자를 덧씌운다.
# 그래서 화면 코드는 고칠 필요가 없고, PixelSprite.enabled 를 끄면 원래 것으로 되돌아간다.
extends RefCounted

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const PixelBox := preload("res://assets/pixel/ui/pixel_box.gd")
const GRAD_SHADER := preload("res://assets/shaders/pixel_ui_grad.gdshader")
const FONTS := "res://assets/pixel/fonts/"

# 글꼴 한 칸 크기(px) → 파일. 도트 글꼴은 제 크기의 정수배에서만 또렷해 이 크기들만 쓴다.
# 갈무리: 한글·라틴·가나·일본 한자. 9·11·14 는 이름이고 실제 한 칸은 10·12·15px.
const _GALMURI := {10: "Galmuri9.woff", 12: "Galmuri11.woff", 15: "Galmuri14.woff"}
# 중국어·그리스어·러시아어: 본문은 유니폰트 16px(획이 많은 한자도 읽힌다), 제목은 퓨전 픽셀 10·12px 의 배수.
const _WIDE := {10: "fusion10-%s.woff", 12: "fusion12-%s.woff", 16: ""}  # 16 은 언어별 유니폰트
const _WIDE_LOCALES: Array[String] = ["zh", "zh_TW", "el", "ru"]
const _TIERS_GALMURI: Array[int] = [10, 12, 15, 20, 24, 30, 36, 48, 60, 72, 84, 96, 108, 120, 132]
# 큰 제목(24px 부터)은 굵게. 갈무리 굵은체에 없는 글자(폴란드·가나·키릴·그리스)와 중국어는 직접 만든 굵은 글꼴이다.
# 만드는 법: tools/pixel/bold_fonts.py. 거기에도 없는 글자는 보통 굵기로 나온다.
const _BOLD := {"Galmuri11.woff": ["Galmuri11-Bold.woff", "bold_g12.woff"],
	"unifont.woff": ["bold_u16_zh.woff"], "unifont_t.woff": ["bold_u16_zh_tw.woff"],
	"fusion12-zh_hans.woff": ["bold_f12_zh.woff"], "fusion12-zh_tw.woff": ["bold_f12_zh_tw.woff"]}
# 중국어 큰 제목은 획이 많아 10·12px 칸으로는 뭉개진다 → 유니폰트 16px 의 배수만
const _TIERS_HAN: Array[int] = [10, 12, 16, 20, 24, 32, 48, 64, 80, 96, 112, 128]
# 그리스어·러시아어 큰 제목은 한국어와 같은 갈무리 굵은체(12px 의 배수)
const _TIERS_WIDE: Array[int] = [10, 12, 16, 20, 24, 32, 36, 48, 60, 72, 84, 96, 108, 120, 132]

const _BOX_NAMES := {
	"Button": ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"],
	"Panel": ["panel"], "PanelContainer": ["panel"], "ScrollContainer": ["panel", "focus"],
	"Label": ["normal"], "RichTextLabel": ["normal", "focus"],
	"LineEdit": ["normal", "focus", "read_only"], "TextEdit": ["normal", "focus", "read_only"],
	"Slider": ["slider", "grabber_area", "grabber_area_highlight"],
	"ScrollBar": ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"],
	"ProgressBar": ["background", "fill"],
	"ItemList": ["panel", "focus", "selected", "selected_focus", "hovered"],
	"TabContainer": [
		"panel",
		"tab_selected",
		"tab_hovered",
		"tab_unselected",
		"tab_disabled",
		"tab_focus",
		"tabbar_background",
	],
	"TabBar": ["tab_selected", "tab_hovered", "tab_unselected", "tab_disabled", "tab_focus"],
	"PopupMenu": ["panel", "hover"], "PopupPanel": ["panel"], "AcceptDialog": ["panel"],
}
const _RICH_FONTS := {
	"normal_font": "normal_font_size",
	"bold_font": "bold_font_size",
	"italics_font": "italics_font_size",
	"bold_italics_font": "bold_italics_font_size",
	"mono_font": "mono_font_size",
}
const _TITLE_FONT := {"title_font": "title_font_size"}  # 창 제목 줄
const _PLAIN_FONT := {"font": "font_size"}

static var _font_cache := {}  # "언어묶음/크기" → Font
static var _file_cache := {}  # 파일 → 불러온 FontFile
static var _data_cache := {}  # "파일@고정 크기" → FontFile

# ── 글꼴 ─────────────────────────────────────────────────────────────

## px 로 달라고 한 글자가 실제로 그려지는 크기.
## 20px 까지는 바로 아래(14·16 은 본문 크기로 올림), 20~37px 는 갈무리가 넓은 만큼 조금 낮춘다.
static func snap_size(px: int, locale: String) -> int:
	var wide := locale in _WIDE_LOCALES
	var han := locale in ["zh", "zh_TW"]
	var tiers := _TIERS_HAN if han else (_TIERS_WIDE if wide else _TIERS_GALMURI)
	if px >= 14 and px < 20:
		return 16 if wide else 15
	if px >= 34 and px < 38 and not han:
		return 36  # 제목이 많이 쓰는 크기. 한 단계 낮추면 굵은 글꼴이 없는 30px 이 된다
	var limit := float(px) if px <= 20 or px >= 38 or wide else maxf(20.0, px * 0.95)
	if han and px >= 30:
		limit = px * 1.07  # 단계 사이가 넓어 조금 큰 쪽은 받아들인다 (45 → 48)
	var out := tiers[0]
	for t in tiers:
		if t <= limit:
			out = t
	return out


## px 자리에 쓸 도트 글꼴. font_size 는 snap_size(px) 를 같이 써야 또렷하다.
static func font(px: int, locale: String) -> Font:
	var size := snap_size(px, locale)
	var small := size <= 12
	var group := locale if locale in _WIDE_LOCALES else "ko"
	var key := "%s/%d" % [group, size]
	if _font_cache.has(key):
		return _font_cache[key]
	var wide := locale in _WIDE_LOCALES
	var han := "zh_tw" if locale == "zh_TW" else "zh_hans"
	var uni := "unifont_t.woff" if locale == "zh_TW" else "unifont.woff"
	var table := (
			_WIDE
			if wide and (locale in ["zh", "zh_TW"] or size < 24 or size % 12 != 0)
			else _GALMURI
	)
	var file := ""
	for base: int in ([
		12,
		15,
		16,
		10,
	] if size >= 36 and not (locale in ["zh", "zh_TW"]) else [15, 16, 12, 10]):
		if table.has(base) and size % base == 0:
			file = uni if base == 16 else table[base].replace("%s", han)
			break
	var v := FontVariation.new()
	var spare: Array[Font] = []
	# 중국어용 굵은 유니폰트에는 그리스·키릴 글자가 없어, 쓰면 문장 부호만 굵어진다
	if size >= 24 and _BOLD.has(file) and not (file == uni and locale in ["ru", "el"]):
		for more: String in _BOLD[file].slice(1) + [file]:
			spare.append(_dots(more))
		file = _BOLD[file][0]
	v.base_font = _dots(file)
	if small:
		# 줄 높이는 글자 칸 + 1px. 대체 글꼴의 키가 줄 높이를 부풀리지 않게 같이 낮춘다.
		var spare_uni := _dots(uni, 16)
		_line(v.base_font, size, size, 1)
		_line(spare_uni, 16, 9, 1)
		v.fallbacks = [spare_uni] as Array[Font]
		v.set_meta("_px", true)
		_font_cache[key] = v
		return v
	if file != uni:
		spare.append(_dots(uni, 16 * maxi(1, int(size / 16.0 + 0.3))))
	for path in [
		"res://resources/theme/fonts/NotoSans-Regular.ttf",
		"res://resources/theme/fonts/NotoSansCJK-Regular.ttc",
	]:
		if ResourceLoader.exists(path):
			spare.append(load(path))
	v.fallbacks = spare
	v.set_meta("_px", true)
	_font_cache[key] = v
	return v


static func _line(f: FontFile, px: int, up: int, down: int) -> void:
	f.set_cache_ascent(0, px, up)
	f.set_cache_descent(0, px, down)


static func _card_rows(locale: String) -> Array:
	var han := "zh_tw" if locale == "zh_TW" else "zh_hans"
	var uni := "unifont_t.woff" if locale == "zh_TW" else "unifont.woff"
	var f12 := "fusion12-%s.woff" % han
	var f10 := "fusion10-%s.woff" % han
	var narrow := "Galmuri11-Condensed.woff"
	var rows := []  # [파일, 대체 파일, 크기, 글자 한 칸]
	if locale in _WIDE_LOCALES:
		rows = [
			[f12, _GALMURI[12], 24, 12],
			[f10, _GALMURI[10], 20, 10],
			[uni, _GALMURI[12], 16, 16],
			[f12, _GALMURI[12], 12, 12],
		]
		if locale == "ru":
			rows.append([narrow, f12, 12, 12])
		rows.append([f10, _GALMURI[10], 10, 10])
	else:
		rows = [
			[_GALMURI[12], f12, 24, 12],
			[_GALMURI[10], f10, 20, 10],
			[_GALMURI[15], uni, 15, 15],
			[_GALMURI[12], f12, 12, 12],
		]
		if locale != "ja":
			rows.append([narrow, _GALMURI[12], 12, 12])
		rows.append([_GALMURI[10], f10, 10, 10])
		if locale != "ja":  # 8px 한자는 읽을 수 없다
			rows.append(["Galmuri7.woff", f10, 8, 8])
	return rows


## 카드 글꼴을 한 프레임에 하나씩 미리 푼다. 안 하면 첫 카드가 뜰 때 0.14초 멈춘다.
static func warm_card_fonts(locale: String, tree: SceneTree) -> void:
	var files := {}
	for r: Array in _card_rows(locale):
		files[r[0]] = files.get(r[0], []) + [r]
		files[r[1]] = files.get(r[1], []) + [r]
	for file: String in files:
		var f := _dots(file, 0, true)
		for r: Array in files[file]:
			for zoom: int in [1, 2]:
				f.get_height(r[2] * zoom)  # 이 크기로 처음 여는 값
		await tree.process_frame
	card_fonts(locale)


## 카드 앞면 글꼴을 큰 것부터: [글꼴, 크기, 줄 높이]. 칸이 좁아 폭이 좁은 갈무리11 Condensed 도 쓴다.
static func card_fonts(locale: String) -> Array:
	var key := "card/" + (locale if locale in _WIDE_LOCALES or locale in ["ja", "ko"] else "en")
	if _font_cache.has(key):
		return _font_cache[key]
	var narrow := "Galmuri11-Condensed.woff"
	var rows := _card_rows(locale)
	var out := []
	for r: Array in rows:
		var v := FontVariation.new()
		var spare := _dots(r[1], 0, true)
		v.base_font = _dots(r[0], 0, true)
		v.fallbacks = [spare] as Array[Font]
		v.set_meta("_px", true)
		# 줄 높이 = 글자 칸 + 한 점 (유니폰트·갈무리7 은 칸 안에 여백이 있다)
		var up: int = 14 if r[3] == 16 else (7 if r[3] == 8 else r[2])
		var down: int = 2 if r[3] == 16 else r[2] / r[3]
		for zoom: int in [1, 2]:  # 2: 기운 카드는 두 배로 그려 줄인다
			for f: FontFile in [v.base_font, spare]:
				_line(f, r[2] * zoom, up * zoom, down * zoom)
		if r[0] == narrow:
			v.set_meta("_narrow", true)
		out.append([v, r[2], up + down])
	_font_cache[key] = out
	return out


# fixed: 대체 글꼴은 제 칸 크기가 달라 크기를 고정한다 (고정하면 테두리가 안 그려져 주 글꼴에는 쓰지 않는다)
# card: 카드 앞면은 줄 높이를 따로 정하므로 글꼴도 따로 둔다
static func _dots(file: String, fixed: int = 0, card: bool = false) -> FontFile:
	var key := "%s@%d%s" % [file, fixed, "/card" if card else ""]
	if _data_cache.has(key):
		return _data_cache[key]
	var f := FontFile.new()
	if not _file_cache.has(file):
		_file_cache[file] = load(FONTS + file)  # 쥐고 있지 않으면 크기마다 파일을 다시 읽는다
	f.data = (_file_cache[file] as FontFile).data
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.disable_embedded_bitmaps = true
	f.fixed_size = fixed
	if file.begins_with("bold_"):  # 모자란 글자(폴란드 글자, 한글 옆의 − 등)만 담겨 있어 엔진이 라틴·한글을 모르는 글꼴로 보고 건너뛴다
		for script: String in ["Latn", "Hang"]:
			f.set_script_support_override(script, true)
	_data_cache[key] = f
	return f


# ── 옷 입히기 ────────────────────────────────────────────────────────

## node 하나를 지금 설정(PixelSprite.enabled)에 맞춘다. 여러 번 불러도 된다.
static func dress(node: Node, locale: String) -> void:
	if not (node is Control or node is Window):
		return
	if node.has_method("dress_pixel") and node.is_node_ready():  # 스스로 갈아입는 것: 카드 앞면, 이벤트 그림
		node.dress_pixel()
	if _is_card(node):  # 카드는 배율에 맞춰 스스로 놓는다 (card_scene_v2.gd)
		return
	if PixelSprite.enabled:
		if not node.has_meta("_px_on"):
			node.set_meta("_px_on", true)
			var again := func() -> void: refit(node)
			node.theme_changed.connect(again)
		_dress_fonts(node, locale)
		_dress_boxes(node)
		_dress_rect(node)
	elif node.has_meta("_px_on"):
		_undress(node)


## 화면 코드가 글자 크기나 상자를 바꾼 뒤 다시 맞춘다 (theme_changed 신호)
static func refit(node: Node) -> void:
	if PixelSprite.enabled and node.is_inside_tree():
		_dress_fonts(node, TranslationServer.get_locale())
		_dress_boxes(node)


static func _font_slots(node: Node) -> Dictionary:
	if node is RichTextLabel:
		return _RICH_FONTS
	if (
			node is Label
			or node is Button
			or node is LineEdit
			or node is ProgressBar
			or node is TabContainer
			or node is TabBar
			or node is ItemList
			or node is TextEdit
			or node is LinkButton
			or node is PopupMenu
	):
		return _PLAIN_FONT
	if node is Window:
		return _TITLE_FONT
	return {}


static func _dress_fonts(node: Node, locale: String) -> void:
	if node is Label and node.label_settings != null:
		return
	var slots := _font_slots(node)
	for slot in slots:
		# 글자 크기: 화면 코드가 준 값을 기억하고 도트 크기로 바꿔 덧씌운다
		var size_slot: String = slots[slot]
		var px: int = node.get_theme_font_size(size_slot)
		var memo: Array = node.get_meta("_px_" + size_slot, [])  # [원래 크기, 덧씌운 크기, 원래도 덧씌운 값이었나]
		if memo.is_empty() or px != memo[1]:
			memo = [px, snap_size(px, locale), node.has_theme_font_size_override(size_slot)]
		else:
			memo[1] = snap_size(memo[0], locale)  # 언어가 바뀌었을 수 있다
		node.set_meta("_px_" + size_slot, memo)
		if px != memo[1]:
			node.add_theme_font_size_override(size_slot, memo[1])
		var want := font(memo[0], locale)
		var now: Font = node.get_theme_font(slot)
		if now == want:
			continue
		if not now.has_meta("_px"):  # 원래 글꼴을 기억해 둔다 (덧씌운 것이 아니면 [null])
			node.set_meta("_px_" + slot, [now if node.has_theme_font_override(slot) else null])
		node.add_theme_font_override(slot, want)


static func _dress_boxes(node: Node) -> void:
	for type in _BOX_NAMES:
		if not node.is_class(type):
			continue
		for slot in _BOX_NAMES[type]:
			if node.has_theme_stylebox_override(slot):
				var sb: StyleBox = node.get_theme_stylebox(slot)
				if sb is StyleBoxFlat:
					node.add_theme_stylebox_override(slot, PixelBox.wrap(sb))


static func _is_card(node: Node) -> bool:
	var root := node if node.scene_file_path != "" else node.owner
	return root != null and root.scene_file_path.begins_with("res://scenes/card/")


# 그라데이션 그림은 도트로 끊고, 1px 선은 한 점(2px) 굵기로 늘린다.
static func _dress_rect(node: Node) -> void:
	if (
			node.has_meta("_px_grad")
			or not (node is TextureRect or node is ColorRect)
			or node.material != null
			or node.use_parent_material
			or _in_effect(node)
	):
		return
	var grad: bool = (
			node is TextureRect
			and (node.texture is GradientTexture2D or node.texture is GradientTexture1D)
	)
	var thin: bool = (
			node is ColorRect
			and node.size.x > 0.0
			and node.size.y > 0.0
			and minf(node.size.x, node.size.y) < 2.0
	)
	if not grad and not thin:
		# 컨테이너나 앵커가 나중에 크기를 정하는 선은 크기가 정해진 뒤 다시 본다
		if (
				node is ColorRect
				and (node.size.x < 2.0 or node.size.y < 2.0)
				and not node.has_meta("_px_watch")
		):
			node.set_meta("_px_watch", true)
			var again := func() -> void:
				if PixelSprite.enabled:
					_dress_rect(node)
			node.resized.connect(again)
		return
	var mat := ShaderMaterial.new()
	mat.shader = GRAD_SHADER
	mat.set_shader_parameter("dithered", grad)
	mat.set_shader_parameter("size", node.size)
	node.material = mat
	node.set_meta("_px_grad", true)
	var fit := func() -> void: mat.set_shader_parameter("size", node.size)
	node.resized.connect(fit)


static func _in_effect(node: Node) -> bool:
	var n := node
	for i in 6:
		if n == null:
			return false
		var s: Script = n.get_script()
		if s != null and s.resource_path.begins_with("res://scenes/vfx/"):
			return true
		n = n.get_parent()
	return false


static func _undress(node: Node) -> void:
	for slot in _font_slots(node):
		if node.has_meta("_px_" + slot) and node.get_theme_font(slot).has_meta("_px"):
			var old: Font = node.get_meta("_px_" + slot)[0]
			if old != null:
				node.add_theme_font_override(slot, old)
			else:
				node.remove_theme_font_override(slot)
		var size_slot: String = _font_slots(node)[slot]
		var memo: Array = node.get_meta("_px_" + size_slot, [])
		if not memo.is_empty() and node.get_theme_font_size(size_slot) == memo[1]:
			if memo[2]:
				node.add_theme_font_size_override(size_slot, memo[0])
			else:
				node.remove_theme_font_size_override(size_slot)
			node.remove_meta("_px_" + size_slot)
	if node.has_meta("_px_grad"):
		node.material = null
		node.remove_meta("_px_grad")
	# 상자(PixelBox)는 스스로 원본을 그린다
	if node is CanvasItem:
		node.queue_redraw()


## style_sacred_scrollbar 의 2px 금색 선 손잡이를 도트 토막으로 바꾼다.
static func scrollbar(bar: ScrollBar) -> void:
	if not PixelSprite.enabled:
		return
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#c9a84c") if state == "grabber" else Color("#f5e89a")
		sb.expand_margin_left = 2.0
		sb.expand_margin_right = 2.0
		bar.add_theme_stylebox_override(state, PixelBox.wrap(sb))
