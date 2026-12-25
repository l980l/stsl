# scenes/card/card_scene_v2.gd
# 카드 디자인 modern — 노드 트리는 card_scene_v2.tscn 에 정의 (에디터 2D 뷰에서 직접 편집).
# 기존 CardScene 의 인터페이스 (signals + setup + methods) 와 시그니처 호환 — duck typing 으로 spawn 사이트 swap 가능.
extends Control

# ── 기존 CardScene 인터페이스 (시그니처 호환) ──
signal card_clicked(card)
signal card_drag_started(card, screen_pos)
signal card_drag_moved(card, screen_pos)
signal card_drag_released(card, screen_pos)
signal card_hovered(card)
signal card_unhovered(card)

enum Mode { HAND, REWARD, UPGRADE }
const DRAG_THRESHOLD := 10.0

var _card_res: Resource = null
var _mode: int = Mode.HAND
var _disabled: bool = false
var _owner_dead: bool = false
var _pick_selectable: bool = false
var _target_enemy_index: int = -1
var _press_pos: Vector2
var _pressing: bool = false
var _dragging_input: bool = false

const _HERO_PALETTES := {
	"napoleon":     {"frame": Color("#957421"), "accent": Color("#e8c878"), "base": Color("#1a1f2e"), "art_base": Color("#0f1320")},
	"cleopatra":    {"frame": Color("#c9a447"), "accent": Color("#f0d896"), "base": Color("#1a1812"), "art_base": Color("#0e0c08")},
	"yi_sun_sin":   {"frame": Color("#4a6b6e"), "accent": Color("#6ba89c"), "base": Color("#0e1518"), "art_base": Color("#07090b")},
	"joan_of_arc":  {"frame": Color("#c8c0ad"), "accent": Color("#ebe3d2"), "base": Color("#16161e"), "art_base": Color("#0a0a10")},
	"genghis_khan": {"frame": Color("#8b1a1f"), "accent": Color("#d94a50"), "base": Color("#1a0e0d"), "art_base": Color("#0d0706")},
	"musashi":      {"frame": Color("#2a2a34"), "accent": Color("#d8cfb9"), "base": Color("#0a0a0e"), "art_base": Color("#050507")},
}

const _GEM_COLORS := {
	"common":    {"hi": Color("#ffffff"), "mid": Color("#e5e0d2"), "lo": Color("#8b8676")},
	"uncommon":  {"hi": Color("#d8ecff"), "mid": Color("#4d8edb"), "lo": Color("#112a52")},
	"rare":      {"hi": Color("#e8d4ff"), "mid": Color("#a458d6"), "lo": Color("#3a124f")},
	"legendary": {"hi": Color("#fce6a8"), "mid": Color("#d4a948"), "lo": Color("#6b5418")},
	"divine":    {"hi": Color("#ffd2d4"), "mid": Color("#d94a50"), "lo": Color("#4a0d10")},
}

const PixelSprite := preload("res://characters/pixel_sprite.gd")
const CardFace := preload("res://assets/pixel/ui/card_face.gd")
const CARD_ART_DIR := "res://assets/art/cards/"
const PIXEL_ART_DIR := "res://assets/pixel/art/cards/"
# 도트 삽화 한 장에 세로로 이어 붙인 크기들 [가로, 세로, 시작 줄] (점). tools/pixel/art.py 의 CARD 와 같아야 한다.
const ART_SIZES := [[60, 50, 243], [84, 70, 173], [90, 75, 98], [118, 98, 0]]
const LIFTS := [0.0, 10.0, 20.0, 30.0, 40.0]  # 작은 카드에서 그림을 접는 높이 (화면 px)
static var _card_art_cache: Dictionary = {}
# Bounded by the six fixed palettes and five rarities; shared textures are read-only.
static var _cost_texture_cache: Dictionary = {}
static var _gem_texture_cache: Dictionary = {}
var _decor_hero := ""
var _decor_rarity := ""
var _decor_pixel := false

static func release_cached_textures() -> void:
	_card_art_cache.clear()
	_cost_texture_cache.clear()
	_gem_texture_cache.clear()

# ── 노드 참조 (tscn 노드 트리에서) ──
@onready var _icons:       Node        = get_node("/root/IconUtils")  # 검사 스크립트가 autoload 보다 먼저 이 파일을 읽어서 이름으로 못 부른다
@onready var _frame:       Panel       = $Frame
@onready var _art_frame:   Panel       = $ArtFrame
@onready var _corner_tl:   Panel       = $CornerTL
@onready var _corner_tr:   Panel       = $CornerTR
@onready var _corner_bl:   Panel       = $CornerBL
@onready var _corner_br:   Panel       = $CornerBR
@onready var _cost_bg:     TextureRect = $CostBg
@onready var _cost_label:  Label       = $CostLabel
@onready var _title_label: Label       = $TitleLabel
@onready var _art_rect:    TextureRect = $ArtRect
@onready var _line_l:      TextureRect = $LineL
@onready var _line_r:      TextureRect = $LineR
@onready var _gem_tr:      TextureRect = $GemTr
@onready var _desc_label:  Label       = $DescLabel
@onready var _type_icon:   TextureRect = $TypeIcon

# Glow 상태 변수
var _glow_rect: ColorRect = null
var _glow_mat: ShaderMaterial = null
var _glow_color: Color = SacredPalette.BRASS_300
var _glow_tween: Tween = null
var _pulse_color_a: Color = Color.WHITE
var _pulse_color_b: Color = Color.WHITE
var _pulse_period: float = 0.0
var _pulse_age: float = 0.0

# 카드 데이터
var _card_name: String = "Card"
var _cost: int = 1
var _card_type: int = 0   # 0=ATTACK 1=SKILL 2=POWER
var _rarity_key: String = "common"
var _hero_key: String = "napoleon"
var _desc: String = ""
var _art_texture: Texture2D = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	var lm := get_node_or_null("/root/LocaleManager")
	if lm != null:
		lm.locale_changed.connect(_on_locale_changed)
	if _card_res != null:
		_refresh_from_card_res()
	for lbl: Label in [_cost_label, _title_label, _desc_label]:
		_plain[lbl] = [lbl.position, lbl.size, lbl.get_theme_font("font") if lbl.has_theme_font_override("font") else null,
			lbl.get_theme_constant("line_spacing")]
	for rect: TextureRect in [_cost_bg, _gem_tr, _type_icon, _art_rect]:
		_plain[rect] = [rect.position, rect.size, rect.modulate]
	_face = CardFace.new()
	add_child(_face)
	move_child(_face, 0)
	refresh()
	_create_glow_rect()
	set_notify_transform(true)

func _on_locale_changed(_locale: String) -> void:
	if _card_res != null:
		_refresh_from_card_res()
		refresh()

# ── 기존 CardScene 호환 API ──
func setup(card: Resource, mode: int) -> void:
	_card_res = card
	_mode = mode
	_refresh_from_card_res()
	if is_inside_tree():
		refresh()

func _refresh_from_card_res() -> void:
	if _card_res == null:
		return
	_card_name = tr(_card_res.card_name)
	_cost = _card_res.cost
	if _mode == Mode.HAND:
		var ml = Engine.get_main_loop()
		var dm = ml.root.get_node_or_null("DeckManager") if ml else null
		if dm:
			_cost = dm.get_effective_cost(_card_res.owner_id, _card_res)
	_card_type = _card_res.card_type
	_rarity_key = _rarity_to_key(_card_res.rarity)
	_hero_key = _card_res.owner_id if _card_res.owner_id != "" else "napoleon"
	_desc = _build_desc()
	_art_texture = _card_res.art if _card_res.art != null else _resolve_card_art(_card_res)

# 카드 전용 일러스트 로드 — assets/art/cards/<owner>/<slug>.png (없으면 null → art_base 패널 폴백).
# slug 은 i18n 키 card.<owner>.<slug>.name 의 중간 세그먼트.
func _resolve_card_art(card: CardResource) -> Texture2D:
	if card.owner_id == "":
		return null
	var parts := String(card.card_name).split(".")
	var slug := ""
	if parts.size() >= 4 and parts[1] == card.owner_id:
		slug = parts[2]
	elif parts.size() >= 3:
		slug = parts[1]
	if slug == "":
		return null
	var path := "%s%s/%s.png" % [PIXEL_ART_DIR, card.owner_id, slug]
	if not PixelSprite.enabled or not ResourceLoader.exists(path):
		path = "%s%s/%s.png" % [CARD_ART_DIR, card.owner_id, slug]
	if not _card_art_cache.has(path):
		_card_art_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _card_art_cache[path]

func _rarity_to_key(r: int) -> String:
	match r:
		CardResource.Rarity.UNCOMMON: return "uncommon"
		CardResource.Rarity.RARE:     return "rare"
		CardResource.Rarity.LEGENDARY:return "legendary"
		CardResource.Rarity.DIVINE:   return "divine"
		_: return "common"

func _build_desc() -> String:
	if _card_res == null:
		return _desc
	var lines: Array = []
	for eff in _card_res.effects:
		if eff.effect_type == EffectResource.EffectType.BLOCK and eff.value == 0 and eff.rule_id == "":
			continue
		if _mode == Mode.HAND and eff.effect_type == EffectResource.EffectType.DAMAGE:
			# autoload 를 트리 안 root 에서 상대경로 조회 — 카드가 트리 밖(setup)일 때도 안전(절대경로 오류 방지)
			var _ml = Engine.get_main_loop()
			var bm = _ml.root.get_node_or_null("BattleManager") if _ml else null
			var v: int = bm.estimate_effect_damage(eff, _card_res.owner_id, _target_enemy_index) if bm else int(eff.value)
			lines.append(eff.display_text(v))
		else:
			lines.append(eff.display_text())
	var tags: Array = []
	if _card_res.is_exhaust:  tags.append("[%s]" % tr("card.tag.exhaust"))
	if _card_res.is_ethereal: tags.append("[%s]" % tr("card.tag.ethereal"))
	if _card_res.is_retain:   tags.append("[%s]" % tr("card.tag.retain"))
	if _card_res.is_innate:   tags.append("[%s]" % tr("card.tag.innate"))
	if tags.size() > 0:
		lines.append(" ".join(tags))
	return " ".join(lines)

func set_target_enemy_index(idx: int) -> void:
	if _target_enemy_index == idx:
		return
	_target_enemy_index = idx
	if _card_res != null:
		_desc = _build_desc()
		if _desc_label != null:
			_desc_label.text = _desc
			if PixelSprite.enabled and not _laid_for.is_empty():
				_layout_pixel()

func set_disabled(v: bool) -> void:
	_disabled = v
	if _owner_dead:
		return
	if _mode == Mode.HAND:
		if _cost_label != null:
			# 낼 수 없는 카드 — 어두운 비용 원(#070710) 위에서도 읽히는 밝은 산호색
			_cost_label.modulate = Color(1.0, 0.55, 0.5) if v else Color.WHITE
	else:
		modulate = Color(0.5, 0.5, 0.5) if v else Color.WHITE

func set_owner_dead(v: bool) -> void:
	_owner_dead = v
	if v:
		modulate = Color(0.75, 0.05, 0.05, 0.85)
	else:
		modulate = Color.WHITE
		set_disabled(_disabled)

func set_highlight(v: bool) -> void:
	modulate = Color(1.2, 1.2, 0.8) if v else Color.WHITE

func set_pick_selectable(v: bool) -> void:
	_pick_selectable = v

# 튜토리얼 — 비용(코스트) 표시(원 + 숫자)에 커졌다 작아졌다 펄스. 비용 개념 강조용.
var _cost_pulse_tween: Tween = null
func pulse_cost(on: bool) -> void:
	if _cost_pulse_tween != null and _cost_pulse_tween.is_valid():
		_cost_pulse_tween.kill()
		_cost_pulse_tween = null
	if not on:
		_apply_cost_scale(1.0)
		return
	_cost_pulse_tween = create_tween().set_loops()
	_cost_pulse_tween.tween_method(_apply_cost_scale, 1.0, 1.35, 0.5).set_trans(Tween.TRANS_SINE)
	_cost_pulse_tween.tween_method(_apply_cost_scale, 1.35, 1.0, 0.5).set_trans(Tween.TRANS_SINE)

func _apply_cost_scale(s: float) -> void:
	# 도트 앞면은 배율을 거꾸로 걸어 두었으므로 그 배율에 곱하고, 가운데가 제자리에 남게 옮긴다
	if _cost_home.is_empty():
		return
	_cost_bg.scale = Vector2.ONE * s * _orb_scale
	_cost_bg.position = _cost_home[0] + _cost_bg.size * _orb_scale * (1.0 - s) * 0.5
	_cost_label.scale = Vector2.ONE * s * _text_scale
	_cost_label.position = _cost_home[1] + _cost_label.size * _text_scale * (1.0 - s) * 0.5

func _create_glow_rect() -> void:
	const PAD := 14.0
	const INSET := 8.0
	const W := 196.0 + PAD * 2.0
	const H := 280.0 + PAD * 2.0
	var glow := ColorRect.new()
	var mat := ShaderMaterial.new()
	var _theme := get_node_or_null("/root/SacredTheme") if is_inside_tree() else null
	if _theme:
		mat.shader = _theme._get_card_glow_shader()
	mat.set_shader_parameter("opacity", 0.0)
	mat.set_shader_parameter("radius", 0.0)
	mat.set_shader_parameter("edge_uv", Vector2((PAD + INSET) / W, (PAD + INSET) / H))
	mat.set_shader_parameter("glow_color", Vector4(_glow_color.r, _glow_color.g, _glow_color.b, 1.0))
	glow.material = mat
	glow.position = Vector2(-PAD, -PAD)
	glow.size = Vector2(W, H)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	move_child(glow, 0)
	_glow_rect = glow
	_glow_mat = mat
	set_process(false)  # 펄스 활성(start_glow_pulse) 전까지 매 프레임 처리 비활성

func show_glow(intensity: float = 1.0) -> void:
	if _glow_mat:
		_glow_mat.set_shader_parameter("opacity", intensity)
		_glow_mat.set_shader_parameter("radius", 1.0)

func hide_glow() -> void:
	if _glow_mat:
		_glow_mat.set_shader_parameter("opacity", 0.0)
		_glow_mat.set_shader_parameter("radius", 0.0)

func set_glow_color(color: Color) -> void:
	_glow_color = color
	_pulse_period = 0.0
	if _glow_mat:
		_glow_mat.set_shader_parameter("glow_color", Vector4(color.r, color.g, color.b, 1.0))

func start_glow_pulse(color_a: Color, color_b: Color, period: float = 1.2) -> void:
	_pulse_color_a = color_a
	_pulse_color_b = color_b
	_pulse_period = period
	_pulse_age = 0.0
	set_process(true)

func stop_glow_pulse() -> void:
	_pulse_period = 0.0
	set_process(false)

func _process(delta: float) -> void:
	if _pulse_period > 0.0 and _glow_mat:
		_pulse_age += delta
		var t: float = (sin(_pulse_age * TAU / _pulse_period) + 1.0) * 0.5
		var c: Color = _pulse_color_a.lerp(_pulse_color_b, t)
		_glow_mat.set_shader_parameter("glow_color", Vector4(c.r, c.g, c.b, 1.0))

func tween_glow(alpha: float, duration: float) -> void:
	if not _glow_mat:
		return
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	var entering := alpha > 0.0
	var _theme2 := get_node_or_null("/root/SacredTheme")
	if _theme2:
		_glow_tween = _theme2.tween_glow_material(self, _glow_mat, alpha, 1.0 if entering else 0.0, duration, not entering)

func _gui_input(event: InputEvent) -> void:
	if (_disabled or _owner_dead) and not _pick_selectable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressing = true
			_press_pos = event.position
		else:
			if _dragging_input:
				card_drag_released.emit(_card_res, get_global_mouse_position())
			elif _pressing:
				card_clicked.emit(_card_res)
			_pressing = false
			_dragging_input = false
	elif event is InputEventMouseMotion and _pressing:
		if not _dragging_input and event.position.distance_to(_press_pos) > DRAG_THRESHOLD:
			_dragging_input = true
			card_drag_started.emit(_card_res, get_global_mouse_position())
		elif _dragging_input:
			card_drag_moved.emit(_card_res, get_global_mouse_position())

func _on_mouse_entered() -> void:
	card_hovered.emit(_card_res)

func _on_mouse_exited() -> void:
	card_unhovered.emit(_card_res)

func refresh() -> void:
	var hero: String = _hero_key if _HERO_PALETTES.has(_hero_key) else "napoleon"
	var rarity: String = _rarity_key if _GEM_COLORS.has(_rarity_key) else "common"
	if _decor_hero != hero or _decor_rarity != rarity or _decor_pixel != PixelSprite.enabled:
		if _decor_pixel != PixelSprite.enabled and _card_res != null and _card_res.art == null:
			_art_texture = _resolve_card_art(_card_res)
		_refresh_decoration(hero, rarity)
	# Text/cost/damage previews can change without rebuilding immutable ornaments.
	_cost_label.text = str(_cost)
	_title_label.text = _card_name
	_desc_label.text = _desc
	_art_rect.texture = _art_texture
	_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_type_icon.texture = _icons.get_card_type_icon(_card_type if _card_type in [1, 2] else 0)
	_type_icon.texture_filter = _icons.icon_filter(_type_icon.texture)
	if PixelSprite.enabled:
		_layout_pixel()
		return
	LabelUtils.fit_text(_title_label, 15, 10)
	# 손패·보상 화면에서 카드는 0.7~1.5배로 그려지므로 설명은 14px부터 시작해 넘칠 때만 줄인다.
	# 줄바꿈 라벨은 글이 길면 스스로 키가 커지므로 원래 설명 칸 높이(70)를 기준으로 판단한다.
	LabelUtils.fit_text(_desc_label, 14, 9, -1.0, 70.0)

# ── 도트 앞면 ──
# 글자·틀·구슬은 카드 배율과 상관없이 화면의 실제 픽셀에 맞춰 놓는다. 배율이나 기울기가 바뀌면 멈춘 뒤 다시 놓는다.
var _face: Control = null
var _plain := {}            # 노드 → 원래 자리·크기·글꼴 (도트를 껐을 때 되돌린다)
var _cost_home := []        # 비용 원·숫자의 제자리 (펄스가 되돌아올 곳)
var _orb_scale := 1.0
var _text_scale := 1.0      # 비용 숫자의 기본 배율 (펄스가 곱해 쓴다)
var _laid_for := []         # 마지막으로 놓은 배율·기울기·자리의 소수점
var _settling := false

## SacredTheme 이 도트 켜고 끄기(Shift+J)를 알릴 때 부른다.
func dress_pixel() -> void:
	if _decor_pixel != PixelSprite.enabled:  # 두 번 맞추면 글자가 한 단계 더 줄어든다
		refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and PixelSprite.enabled and _face != null and not _settling:
		if _pose() != _laid_for:
			_settle()

func _pose() -> Array:
	var xf := get_global_transform()
	var tilted := absf(xf.get_rotation()) > 0.002
	return [snappedf(xf.get_scale().x, 0.0005), tilted, Vector2.ZERO if tilted else (xf.origin - xf.origin.floor()).snapped(Vector2(0.02, 0.02))]

func _settle() -> void:
	_settling = true
	var last := []
	while last != _pose():  # 커지는 중에는 그대로 늘려 보이고, 한 프레임 멈추면 다시 놓는다
		last = _pose()
		await get_tree().process_frame
		if not is_inside_tree():
			break
	_settling = false
	if is_inside_tree() and PixelSprite.enabled and _pose() != _laid_for:
		_layout_pixel()

func _layout_pixel() -> void:
	_laid_for = _pose()
	var k: float = maxf(get_global_transform().get_scale().x, 0.05)  # 반올림하지 않은 값이라야 글자가 번지지 않는다
	var sharp: bool = not _laid_for[1]
	CardFace.place(_face, Rect2(0, 0, 196, 280), self, k, sharp)
	_face.k = k
	var locale := TranslationServer.get_locale()
	var lift := _desc_lift(k, locale)
	_face.lift = lift
	_face.queue_redraw()
	if _art_texture != null and _art_texture.resource_path.begins_with(PIXEL_ART_DIR):
		_layout_art(k, sharp, lift)
	# 구슬과 종류 표시는 점 하나가 화면 2px 이 되는 크기
	var dots := _orb_dots(29.4, k)
	_cost_bg.texture = _orb_texture(false, dots)
	_place_middle(_cost_bg, Vector2(24.5, 24.5), dots * 2.0, k, sharp)
	_orb_scale = _cost_bg.scale.x
	dots = _orb_dots(14.0, k)
	_gem_tr.texture = _orb_texture(true, dots)
	_place_middle(_gem_tr, Vector2(98.0, 192.5 - lift), dots * 2.0, k, sharp)
	var icon := 16.0 * maxf(1.0, roundf(k))
	CardFace.place(_type_icon, Rect2(Vector2(182.0, 201.0 - lift) - Vector2.ONE * (icon + 2.0) / k, Vector2.ONE * icon / k), self, k, sharp)
	_type_icon.modulate = Color(1.5, 1.5, 1.5, 0.9)
	_fit_label(_cost_label, Rect2(9.8, 9.8, 29.4, 29.4), 17.0, k, sharp, locale)
	_text_scale = _cost_label.scale.x
	_cost_home = [_cost_bg.position, _cost_label.position]
	_fit_label(_title_label, Rect2(47.0, 11.0, 134.0, 28.0), 15.0, k, sharp, locale)
	_fit_label(_desc_label, _desc_box(lift), 14.0, k, sharp, locale)

func _desc_box(lift: float) -> Rect2:
	return Rect2(10.0, 200.0 - lift, 176.0, 72.0 + lift)

# 상점처럼 작은 카드에서 설명이 10px 글자로 안 들어가면, 들어갈 때까지 그림 아래쪽을 5점씩(최대 20점) 접는다.
func _desc_lift(k: float, locale: String) -> float:
	if k >= 0.9:
		return 0.0
	for px: float in LIFTS:
		if not CardFace.pick(_desc_label.text, locale, 14.0 * k * 1.2 + 0.4, (_desc_box(px / k).size * k).floor(), true, locale != "ko", 10).is_empty():
			return px / k
	return LIFTS[-1] / k

# 삽화: 칸을 채우는 가장 작은 크기를 골라, 남는 가장자리를 잘라 점 하나를 화면 2px 로 맞춘다.
func _layout_art(k: float, sharp: bool, lift: float) -> void:
	var box := Rect2((CardFace.ART.position * k).round(), Vector2.ZERO)
	box.end = ((CardFace.ART.end - Vector2(0, lift)) * k).round()
	CardFace.place(_art_rect, Rect2(box.position / k, box.size / k), self, k, sharp)
	var need := box.size / 2.0
	var pick: Array = ART_SIZES[-1]
	for one: Array in ART_SIZES:
		if one[0] >= need.x - 0.6 and one[1] >= need.y - 0.6:
			pick = one
			break
	var whole := Vector2(pick[0], pick[1])
	var part := need.min(whole) if need.x > whole.x * 0.92 and need.x <= whole.x + 0.6 else whole
	var view := AtlasTexture.new()
	view.atlas = _art_texture
	view.region = Rect2(Vector2(0, pick[2]) + ((whole - part) * Vector2(0.5, 0.35)).floor(), part)
	_art_rect.texture = view
	_art_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_art_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _orb_dots(px: float, k: float) -> int:
	return maxi(4, roundi(px * k / 2.0))

func _place_middle(node: Control, middle: Vector2, px: float, k: float, sharp: bool) -> void:
	CardFace.place(node, Rect2(middle - Vector2.ONE * px * 0.5 / k, Vector2.ONE * px / k), self, k, sharp)

func _fit_label(lbl: Label, box: Rect2, want: float, k: float, sharp: bool, locale: String) -> void:
	var zoom := 1.0 if sharp else 2.0
	var wrap := lbl == _desc_label
	var room := (box.size * k).floor()
	var most := want * k * 1.2 + 0.4
	var got := []
	if wrap:
		got = CardFace.pick(lbl.text, locale, most, room, true, k < 0.9 and locale != "ko")
	else:
		# 카드 이름: 한 줄 → 두 줄 → 8px 한 줄
		got = CardFace.pick(lbl.text, locale, most, room, false, false, 10)
		if got.is_empty() and lbl == _title_label:
			var tall := box.grow_individual(0, 3.0, 0, 3.0)
			got = CardFace.pick(lbl.text, locale, minf(most, 12.0), (tall.size * k).floor(), true, false, 10)
			if not got.is_empty():
				wrap = true
				box = tall
		if got.is_empty():
			got = CardFace.pick(lbl.text, locale, most, room, false)
	if got.is_empty():
		# 도트로는 안 들어가는 긴 글: 원래 글꼴을 화면 크기에 맞는 가장 큰 크기로
		_set_plain_font(lbl)
		if lbl == _title_label:  # 이름은 한 줄로 작게 하느니 두 줄로
			wrap = true
			box = box.grow_individual(0, 3.0, 0, 3.0)
			room = (box.size * k).floor()
		var f := lbl.get_theme_font("font")
		var px := maxi(6, int(want * k))
		var squeeze := func() -> int: return -roundi(px * 0.2) if wrap else 0  # 줄 사이를 좁혀 글자를 키운다
		while px > 6 and not CardFace.fits(lbl.text, f, px, f.get_height(px) + squeeze.call(), room, wrap):
			px -= 1
		got = [f, px, squeeze.call()]
	else:
		lbl.add_theme_font_override("font", got[0])
	lbl.add_theme_font_size_override("font_size", int(got[1] * zoom))
	lbl.add_theme_constant_override("line_spacing", int(got[2] * zoom))
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD if wrap else TextServer.AUTOWRAP_OFF
	lbl.clip_text = true  # 줄바꿈 라벨이 옛 글자 크기로 잰 키를 고집하지 않게 한다
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 배율을 거꾸로 건 자리는 소수점 끝이 어긋나 부드러운 필터로는 번진다
	lbl.texture_filter = TEXTURE_FILTER_NEAREST if sharp and lbl.get_theme_font("font").has_meta("_px") else TEXTURE_FILTER_PARENT_NODE
	# 라벨은 칸을 조금이라도 넘는 줄을 통째로 숨기므로 위아래로 여유를 둔다
	CardFace.place(lbl, box.grow_individual(0, 6.0 / k, 0, 6.0 / k) if wrap else box, self, k, sharp, zoom)
	# 가운데 맞춤이 반 픽셀에 걸리면 글자가 번지므로 남는 높이를 짝수로 맞춘다
	var lines := maxi(1, lbl.get_line_count())
	var spare := int(lbl.size.y) - lines * lbl.get_line_height() - (lines - 1) * int(got[2] * zoom)
	if spare % 2 != 0:
		lbl.size.y += 1.0

func _set_plain_font(lbl: Label) -> void:
	if _plain[lbl][2] != null:
		lbl.add_theme_font_override("font", _plain[lbl][2])
	else:
		lbl.remove_theme_font_override("font")

# 도트 앞면과 원래 앞면을 바꿔 보인다.
func _show_pixel(on: bool) -> void:
	_face.visible = on
	for part: String in ["Frame", "ShadowOverlay", "InnerRule", "CornerTL", "CornerTR", "CornerBL", "CornerBR", "ArtFrame", "LineL", "LineR"]:
		(get_node(part) as CanvasItem).visible = not on
	if on:
		return
	_laid_for = []
	_orb_scale = 1.0
	_text_scale = 1.0
	for node: Control in _plain:
		node.scale = Vector2.ONE
		if node is Label:
			_set_plain_font(node)
			node.clip_text = node == _title_label
			node.autowrap_mode = TextServer.AUTOWRAP_WORD if node == _desc_label else TextServer.AUTOWRAP_OFF
			node.texture_filter = TEXTURE_FILTER_PARENT_NODE
			node.add_theme_constant_override("line_spacing", _plain[node][3])
		else:
			node.modulate = _plain[node][2]
	_cost_label.add_theme_font_size_override("font_size", 17)
	_title_label.add_theme_font_size_override("font_size", 15)
	_desc_label.add_theme_font_size_override("font_size", 14)
	for node: Control in _plain:  # 글자 크기를 되돌린 뒤라야 칸이 큰 글자에 밀려 늘어나지 않는다
		node.position = _plain[node][0]
		node.size = _plain[node][1]
	_cost_home = [_cost_bg.position, _cost_label.position]

func _refresh_decoration(hero: String, rarity: String) -> void:
	var pal: Dictionary = _HERO_PALETTES.get(_hero_key, _HERO_PALETTES["napoleon"])
	var frame_col: Color = pal["frame"]
	var base_col: Color = pal["base"]
	var art_base_col: Color = pal["art_base"]
	# Frame bg + border — tscn 의 alpha/디자인 유지, RGB hue 만 영웅별 교체
	var fsb: StyleBoxFlat = _frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	fsb.bg_color = base_col
	fsb.border_color = Color(frame_col.r, frame_col.g, frame_col.b, fsb.border_color.a)
	_frame.add_theme_stylebox_override("panel", fsb)
	# Corner ticks — tscn alpha 유지
	for c in [_corner_tl, _corner_tr, _corner_bl, _corner_br]:
		var csb: StyleBoxFlat = c.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		csb.border_color = Color(frame_col.r, frame_col.g, frame_col.b, csb.border_color.a)
		c.add_theme_stylebox_override("panel", csb)
	# Art frame bg
	var asb: StyleBoxFlat = _art_frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	asb.bg_color = art_base_col
	_art_frame.add_theme_stylebox_override("panel", asb)
	# Gem 라인 fade 색
	_apply_line_color(_line_l, frame_col, true)
	_apply_line_color(_line_r, frame_col, false)
	_decor_hero = hero
	_decor_pixel = PixelSprite.enabled
	_decor_rarity = rarity
	_cost_bg.texture = _orb_texture(false, 15)
	_gem_tr.texture = _orb_texture(true, 7)
	if _decor_pixel:
		var box := fsb.duplicate() as StyleBoxFlat
		box.shadow_offset = Vector2(0, 6)
		_face.frame_box = box
		_face.tint = frame_col
	_show_pixel(_decor_pixel)
	for orb: TextureRect in [_cost_bg, _gem_tr]:
		orb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if _decor_pixel else CanvasItem.TEXTURE_FILTER_PARENT_NODE

# 비용 원(gem=false)·희귀도 보석 그림. 도트일 때는 가로 점 수마다 따로 만든다.
func _orb_texture(gem: bool, dots: int) -> ImageTexture:
	var ring: Color = _HERO_PALETTES[_decor_hero]["frame"]
	var look := "/px%d" % dots if PixelSprite.enabled else ""
	if gem:
		var key := _decor_hero + "/" + _decor_rarity + look
		if not _gem_texture_cache.has(key):
			var col: Dictionary = _GEM_COLORS[_decor_rarity]
			# highlight_strength 0.65 (보석 highlight 보이되 과하지 않게)
			_gem_texture_cache[key] = _make_circle_texture(col["hi"], col["mid"], col["lo"], ring, 0.08, 64, 0.65, dots)
		return _gem_texture_cache[key]
	if not _cost_texture_cache.has(_decor_hero + look):
		# highlight_strength 0.25 (HTML rgba alpha 0.18 매칭). 도트는 숫자를 가리지 않게 반짝임을 줄인다
		_cost_texture_cache[_decor_hero + look] = _make_circle_texture(
			Color(0.96, 0.94, 0.90, 1.0), Color("#070710"), Color("#070710"),
			ring, 0.04, 64, 0.06 if look != "" else 0.25, dots)
	return _cost_texture_cache[_decor_hero + look]

func _apply_line_color(rect: TextureRect, fc: Color, _left_side: bool) -> void:
	# 라인 RGB 만 영웅별 교체 — tscn 의 alpha (fade 방향) / offsets / width 유지.
	# 매번 새 GradientTexture1D + Gradient 생성 (sub_resource 가 instance 간 공유될 수 있어
	# tex.gradient 만 교체하면 다른 카드 인스턴스에 영향. 텍스처 자체를 instance별로 분리).
	var src_tex: GradientTexture1D = rect.texture as GradientTexture1D
	if src_tex == null or src_tex.gradient == null:
		return
	var src_g: Gradient = src_tex.gradient
	var new_g := Gradient.new()
	new_g.offsets = src_g.offsets.duplicate()
	var new_colors := PackedColorArray()
	for i in src_g.colors.size():
		var orig: Color = src_g.colors[i]
		new_colors.append(Color(fc.r, fc.g, fc.b, orig.a))
	new_g.colors = new_colors
	var new_tex := GradientTexture1D.new()
	new_tex.gradient = new_g
	new_tex.width = src_tex.width
	rect.texture = new_tex

# 원형 텍스처 직접 생성 — 셰이더 의존 X.
@warning_ignore("shadowed_variable_base_class")
func _make_circle_texture(hi: Color, mid: Color, lo: Color, ring: Color,
		ring_width_ratio: float = 0.08, size: int = 64,
		highlight_strength: float = 0.65, dots: int = 7) -> ImageTexture:
	# highlight_strength: 0 = highlight 없음 (hi → mid 완전 동일), 1 = full hi.
	# HTML 의 hi 알파 / 강도 매핑 — cost rgba(...,0.18) ≈ 0.25, gem solid ≈ 0.65.
	var soft_hi := mid.lerp(hi, highlight_strength)
	if PixelSprite.enabled:
		return _icons.dot_circle(soft_hi, mid, lo, ring, dots)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var s := float(size)
	var center := Vector2(s * 0.5, s * 0.5)
	var outer_r := s * 0.5
	var hi_pos := Vector2(s * 0.35, s * 0.30)
	var ring_w := s * ring_width_ratio
	var inner_edge := outer_r - ring_w
	var max_d := inner_edge + center.distance_to(hi_pos)
	for y in size:
		for x in size:
			var p := Vector2(x, y)
			var dc := p.distance_to(center)
			if dc > outer_r:
				continue
			var aa := 1.0
			if dc > outer_r - 1.0:
				aa = outer_r - dc
			if dc > inner_edge:
				img.set_pixel(x, y, Color(ring.r, ring.g, ring.b, ring.a * aa))
			else:
				var dh := p.distance_to(hi_pos)
				var t: float = clampf(dh / max_d, 0.0, 1.0)
				var c: Color
				if t < 0.5:
					c = soft_hi.lerp(mid, t / 0.5)
				else:
					c = mid.lerp(lo, (t - 0.5) / 0.5)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * aa))
	return ImageTexture.create_from_image(img)

func set_demo_data(card_name: String, cost: int, card_type: int, rarity_key: String,
		desc: String, hero_key: String, art: Texture2D = null) -> void:
	_card_name = card_name
	_cost = cost
	_card_type = card_type
	_rarity_key = rarity_key
	_hero_key = hero_key
	_desc = desc
	_art_texture = art
	if is_inside_tree():
		refresh()
