# scenes/shop/shop_scene.gd
extends Node2D

const PixelBackdrop := preload("res://scenes/components/pixel_backdrop.gd")
const CARD_SCENE := preload("res://scenes/card/card_scene_v2.tscn")
const CardChoiceOverlay := preload("res://scenes/components/card_choice_overlay.gd")
const ScreenParts := preload("res://scenes/components/screen_parts.gd")

const CARD_W := 140
const CARD_H := 200
const CARD_GAP := 20

const RELIC_PANEL_W := 400
const RELIC_PANEL_H := 200
const RELIC_PANEL_GAP := 18
const RELIC_TEXT_W := 288.0

const SVC_PANEL_W := 380
const SVC_PANEL_H := 110
const SVC_PANEL_GAP := 20

var _inventory: Dictionary = {}
var _upgrade_overlay: CardChoiceOverlay = null
var _card_tweens: Dictionary = {}
var _card_removed: bool = false
var _upgrade_btn_ref: Button = null
# 구매 가능 버튼 → 가격. 골드 변경 시 disabled 일괄 갱신용. 구매 완료된 버튼은 erase.
var _affordable_btns: Dictionary = {}


func _ready() -> void:
	_inventory = GameManager.generate_shop_inventory()
	_build_ui()
	AudioManager.play_bgm_dynamic("shop", "")
	# 언어 변경 시 진열 라벨·카드 노드만 다시 그림 (_inventory 는 유지 → 진열 reroll 방지)
	LocaleManager.locale_changed.connect(_on_locale_changed)


func _on_locale_changed(_v) -> void:
	_rebuild_ui()


func _rebuild_ui() -> void:
	if _upgrade_overlay:
		_upgrade_overlay.close()
	for tw in _card_tweens.values():
		if tw.is_valid():
			tw.kill()
	_card_tweens.clear()
	_upgrade_btn_ref = null
	_affordable_btns.clear()
	# tscn 에 박혀있는 자식(SettingsButton/SettingsOverlay 등 owner 가 root 인 노드)은 보존,
	# _build_ui 가 add 한 동적 자식만 제거.
	for c in get_children():
		if c.owner == self:
			continue
		c.queue_free()
	_build_ui()


# 구매 버튼 등록 — 가격 + 부가 조건(못 살 결정적 조건. 예: 강화 가능 카드 없음). 골드 변경 시 일괄 평가.
func _register_buy_btn(btn: Button, price: int, extra_disabled: bool = false) -> void:
	_affordable_btns[btn] = {"price": price, "extra": extra_disabled}
	btn.disabled = extra_disabled or GameManager.gold < price


func _refresh_affordable_btns() -> void:
	for btn in _affordable_btns.keys():
		if not is_instance_valid(btn):
			_affordable_btns.erase(btn)
			continue
		var meta: Dictionary = _affordable_btns[btn]
		btn.disabled = meta["extra"] or GameManager.gold < meta["price"]


func _build_ui() -> void:
	PixelBackdrop.build(self, SacredPalette.INK_1000, 400.0)

	var eyebrow := Label.new()
	eyebrow.theme_type_variation = "EyebrowLabel"
	eyebrow.text = "— MARKET —"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.position = Vector2(760, 14)
	eyebrow.size = Vector2(400, 24)
	add_child(eyebrow)

	var title := Label.new()
	title.theme_type_variation = "TitleLabel"
	title.text = tr("ui.shop.title")
	title.position = Vector2(760, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	title.size = Vector2(400, 50)
	LabelUtils.fit_text(title, 32, 18)

	ScreenParts.add_gold_label(self)

	ScreenParts.add_gold_line(self, Vector2(360, 100), Vector2(1200, 2))

	_build_card_section()
	_build_relic_section()
	_build_service_section()

	var exit_btn := Button.new()
	exit_btn.theme_type_variation = "VowButton"
	exit_btn.text = tr("ui.shop.btn_exit")
	exit_btn.position = Vector2(860, 928)
	exit_btn.add_theme_font_size_override("font_size", 20)
	exit_btn.pressed.connect(_on_exit)
	add_child(exit_btn)
	exit_btn.size = Vector2(200, 50)
	LabelUtils.fit_text(exit_btn, 20, SacredTheme.FS_SMALL)
	SacredTheme.animate_button(exit_btn)


func _add_section_label(text: String, y: float) -> void:
	var lbl := Label.new()
	lbl.theme_type_variation = "EyebrowLabel"
	lbl.text = "— " + text + " —"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = Vector2(460.0, y)
	lbl.size = Vector2(1000.0, 26.0)
	add_child(lbl)


# 진열칸 n개를 화면 가운데에 놓을 때 i번째 칸의 왼쪽 x
static func _slot_x(i: int, n: int, slot_w: int, gap: int) -> int:
	return int((1920 - (n * slot_w + (n - 1) * gap)) / 2.0) + i * (slot_w + gap)


func _make_price_label(font_px: int, pos: Vector2, size: Vector2) -> Label:
	var lbl := Label.new()
	lbl.theme_type_variation = "EyebrowLabel"
	lbl.add_theme_font_size_override("font_size", font_px)
	lbl.position = pos
	lbl.size = size
	return lbl


func _make_buy_button(pos: Vector2, size: Vector2) -> Button:
	var btn := Button.new()
	btn.text = tr("ui.shop.btn_buy_simple")
	btn.position = pos
	btn.size = size
	btn.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	return btn


# 잘리는 설명 칸. 글자 크기는 줄바꿈이 정해진 뒤 칸 높이에 맞춘다.
func _add_description(panel: Panel, text: String, rect: Rect2) -> Control:
	var box := Control.new()
	box.position = rect.position
	box.size = rect.size
	box.custom_minimum_size = rect.size
	box.clip_children = Control.CLIP_CHILDREN_AND_DRAW
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)

	var lbl := Label.new()
	lbl.theme_type_variation = "SubLabel"
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	box.add_child(lbl)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	LabelUtils.fit_text(lbl, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL, -1.0, rect.size.y)
	return box


# ── 카드 섹션 ─────────────────────────────────────────────
func _build_card_section() -> void:
	var cards: Array = _inventory.get("cards", [])
	var prices: Array = _inventory.get("card_prices", [])
	_add_section_label(tr("ui.shop.sec_cards"), 142.0)

	# 도감 — 상점에 진열된 카드는 "관측(발견)" 처리 (구매 안 해도 발견 상태)
	for card: Resource in cards:
		if card != null and card.card_name != "":
			ProgressManager.observe_card(card.owner_id + "|" + card.card_name)

	for i in cards.size():
		var x := _slot_x(i, cards.size(), CARD_W, CARD_GAP)
		_build_card_slot(cards[i], prices[i] if i < prices.size() else 75, x)


func _build_card_slot(card: Resource, price: int, x: int) -> void:
	var node: Control = CARD_SCENE.instantiate()
	GameSettings.apply_card_transform(node, Vector2(x, 174), Vector2(CARD_W / 2.0, CARD_H), 1.0)
	node.setup(card, node.Mode.REWARD)
	add_child(node)
	node.mouse_entered.connect(_show_card_hover.bind(node))
	node.mouse_exited.connect(_clear_card_hover.bind(node))

	var price_lbl := _make_price_label(16, Vector2(x, 382), Vector2(CARD_W, 20))
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(price_lbl)
	IconUtils.set_gold_text(price_lbl, price)

	var btn := _make_buy_button(Vector2(x, 408), Vector2(CARD_W, 36))
	btn.pressed.connect(_on_buy_card.bind(card, btn, price))
	add_child(btn)
	SacredTheme.animate_button(btn)
	_register_buy_btn(btn, price)


func _show_card_hover(node: Control) -> void:
	if node in _card_tweens:
		_card_tweens[node].kill()
	node.z_index = 50
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "scale", GameSettings.get_card_scale(1.5), 0.22)
	_card_tweens[node] = tw


func _clear_card_hover(node: Control) -> void:
	if node in _card_tweens:
		_card_tweens[node].kill()
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "scale", GameSettings.get_card_scale(1.0), 0.16)
	tw.tween_callback(func():
		if is_instance_valid(node):
			node.z_index = 0
	)
	_card_tweens[node] = tw


# ── 렐릭 섹션 ─────────────────────────────────────────────
func _build_relic_section() -> void:
	var relics: Array = _inventory.get("relics", [])
	var price: int = _inventory.get("relic_price", 150)
	_add_section_label(tr("ui.shop.sec_relics"), 484.0)

	if relics.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.theme_type_variation = "SubLabel"
		empty_lbl.text = tr("ui.shop.relic_empty")
		empty_lbl.position = Vector2(660, 480)
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.size = Vector2(600, 40)
		add_child(empty_lbl)
		return

	for i in relics.size():
		# 도감 — 상점 진열 = 관측(발견)
		ProgressManager.observe_relic(relics[i].relic_name)
		var x := _slot_x(i, relics.size(), RELIC_PANEL_W, RELIC_PANEL_GAP)
		_build_relic_panel(relics[i], price, x)


func _build_relic_panel(relic: Resource, price: int, x: int) -> void:
	var hero_col: Color = _hero_color(relic.owner_hero_id)
	var panel := Panel.new()
	panel.position = Vector2(x, 510)
	panel.size = Vector2(RELIC_PANEL_W, RELIC_PANEL_H)
	var style := StyleBoxFlat.new()
	style.bg_color = SacredPalette.INK_900
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	_add_relic_icon(panel, relic, hero_col)

	var name_lbl := Label.new()
	name_lbl.theme_type_variation = "AccentLabel"
	name_lbl.text = tr(relic.relic_name)
	name_lbl.position = Vector2(100, 12)
	name_lbl.size = Vector2(RELIC_TEXT_W, 30)
	panel.add_child(name_lbl)
	LabelUtils.fit_text(
		name_lbl, 22, SacredTheme.FS_SMALL, RELIC_TEXT_W if IconUtils.PixelSprite.enabled else -1.0
	)

	var desc_top := 64.0
	if relic.owner_hero_id != "":
		desc_top = _add_owner_tag(panel, relic.owner_hero_id, hero_col)
	var desc_box := _add_description(
		panel,
		relic.format_description(tr(relic.display_description_key())),
		Rect2(100.0, desc_top, RELIC_TEXT_W, 140.0 - desc_top)
	)
	desc_box.name = "Desc"

	var price_lbl := _make_price_label(18, Vector2(100, 150), Vector2(120, 34))
	panel.add_child(price_lbl)
	IconUtils.set_gold_text(price_lbl, price)

	var btn := _make_buy_button(Vector2(260, 140), Vector2(124, 38))
	btn.pressed.connect(_on_buy_relic.bind(relic, btn, price))
	panel.add_child(btn)
	SacredTheme.animate_button(btn)
	_register_buy_btn(btn, price)

	# 코너 브라켓 (마지막에 추가해서 가장 위에 렌더)
	SacredTheme.add_corner_brackets(panel, SacredPalette.BRASS_700)


# 원형 아이콘: 영웅 색상 링 + 어두운 내부
func _add_relic_icon(panel: Panel, relic: Resource, hero_col: Color) -> void:
	var ring := _add_disc(panel, Vector2(12, 12), 38, hero_col)
	var inner := _add_disc(ring, Vector2(4, 4), 34, SacredPalette.INK_900)

	var tex: Texture2D = IconUtils.get_relic_icon(relic.relic_name)
	if tex:
		var icon := TextureRect.new()
		icon.texture = tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		IconUtils.fit_icon(icon, 60.0, 48.0)  # 픽셀 아이콘은 네모라 원 안에 들어가는 48
		icon.size = icon.custom_minimum_size
		icon.position = (inner.size - icon.size) * 0.5
		inner.add_child(icon)
	else:
		var fallback := Label.new()
		fallback.text = "⚙"
		fallback.add_theme_font_size_override("font_size", 28)
		fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback.position = Vector2.ZERO
		fallback.size = inner.size
		inner.add_child(fallback)


func _add_disc(parent: Control, pos: Vector2, radius: int, color: Color) -> Panel:
	var disc := Panel.new()
	disc.position = pos
	disc.size = Vector2.ONE * radius * 2.0
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	disc.add_theme_stylebox_override("panel", style)
	parent.add_child(disc)
	return disc


# 영웅 전용 태그. 태그 아래에서 설명이 시작될 y를 돌려준다.
func _add_owner_tag(panel: Panel, hero_id: String, hero_col: Color) -> float:
	var desc_top := 64.0
	var tag := Label.new()
	tag.theme_type_variation = "EyebrowLabel"
	tag.text = hero_only_text(hero_id)
	tag.modulate = Color(hero_col, 0.85)
	tag.add_theme_font_size_override("font_size", SacredTheme.FS_SMALL)
	tag.position = Vector2(100, 40)
	tag.name = "OwnerTag"
	# 별칭이 긴 언어(독일어·프랑스어 등)에서는 두 줄로 놓고 설명을 그만큼 내린다.
	# 먼저 줄바꿈을 켜야 칸이 글자 폭만큼 늘어나지 않는다
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tag.max_lines_visible = 2
	panel.add_child(tag)
	if hero_only_width(tag) > RELIC_TEXT_W:
		tag.position.y = 36.0
		desc_top = tag.position.y + 2.0 * tag.get_line_height()
	tag.size = Vector2(RELIC_TEXT_W, desc_top - tag.position.y)
	return desc_top


# ── 서비스 섹션 ───────────────────────────────────────────
func _build_service_section() -> void:
	_add_section_label(tr("ui.shop.sec_service"), 750.0)
	var services := _services()
	for i in services.size():
		var btn := _build_service_panel(
			services[i], _slot_x(i, services.size(), SVC_PANEL_W, SVC_PANEL_GAP)
		)
		if services[i]["icon"] == "svc_upgrade":
			_upgrade_btn_ref = btn


func _services() -> Array:
	var heal_price: int = _inventory.get("heal_price", 30)
	var heal_amount: int = _inventory.get("heal_amount", 20)
	var remove_price: int = _inventory.get("remove_price", 100)
	var upgrade_price: int = _inventory.get("upgrade_price", 150)
	return [
		{
			"glyph": "♥",
			"icon": "svc_heal",
			"name": tr("ui.shop.svc_heal_name"),
			"desc": tr("ui.shop.svc_heal_desc") % heal_amount,
			"price": heal_price,
			"accent": SacredPalette.EMERALD_400,
			"callback": _on_heal.bind(heal_amount, heal_price),
			"enabled": true,
		},
		{
			"glyph": "✕",
			"icon": "svc_remove",
			"name": tr("ui.shop.svc_remove_name"),
			"desc": tr("ui.shop.svc_remove_desc"),
			"price": remove_price,
			"accent": SacredPalette.BLOOD_400,
			"callback": _open_removal.bind(remove_price),
			"enabled": not _card_removed and not DeckManager.get_full_deck().is_empty(),
		},
		{
			"glyph": "✦",
			"icon": "svc_upgrade",
			"name": tr("ui.shop.svc_upgrade_name"),
			"desc": tr("ui.shop.svc_upgrade_desc"),
			"price": upgrade_price,
			"accent": SacredPalette.AMETHYST_400,
			"callback": _show_upgrade_panel.bind(upgrade_price),
			"enabled": not DeckManager.get_first_hero_upgradeable_cards().is_empty(),
		},
	]


func _build_service_panel(svc: Dictionary, x: int) -> Button:
	var accent: Color = svc["accent"]
	var panel := Panel.new()
	panel.position = Vector2(x, 778)
	panel.size = Vector2(SVC_PANEL_W, SVC_PANEL_H)
	var style := StyleBoxFlat.new()
	style.bg_color = SacredPalette.INK_900
	style.border_color = Color(accent, 0.35)
	style.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	# 왼쪽 강조 줄
	var stripe := ColorRect.new()
	stripe.color = Color(accent, 0.7)
	stripe.position = Vector2.ZERO
	stripe.size = Vector2(4, SVC_PANEL_H)
	panel.add_child(stripe)

	_add_service_glyph(panel, svc)

	var name_lbl := Label.new()
	name_lbl.theme_type_variation = "AccentLabel"
	name_lbl.text = svc["name"]
	name_lbl.add_theme_font_size_override("font_size", SacredTheme.FS_TEXT)
	name_lbl.position = Vector2(68, 14)
	name_lbl.size = Vector2(184, 26)
	panel.add_child(name_lbl)
	LabelUtils.fit_text(name_lbl, SacredTheme.FS_TEXT, SacredTheme.FS_SMALL)

	_add_description(panel, svc["desc"], Rect2(68.0, 42.0, 184.0, 54.0))

	var price_lbl := _make_price_label(16, Vector2(260, 14), Vector2(108, 26))
	price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(price_lbl)
	IconUtils.set_gold_text(price_lbl, svc["price"])

	var btn := _make_buy_button(Vector2(260, 60), Vector2(108, 35))
	btn.pressed.connect(svc["callback"])
	panel.add_child(btn)
	_register_buy_btn(btn, svc["price"], not svc["enabled"])
	if not btn.disabled:
		SacredTheme.animate_button(btn)
	return btn


# 글리프 아이콘. 도트 화면에서는 같은 자리에 도트 아이콘을 놓고 글자는 숨긴다.
func _add_service_glyph(panel: Panel, svc: Dictionary) -> void:
	var glyph := Label.new()
	glyph.text = svc["glyph"]
	glyph.add_theme_font_size_override("font_size", 30)
	glyph.modulate = svc["accent"]
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.position = Vector2(12, int((SVC_PANEL_H - 40) / 2.0))
	glyph.size = Vector2(48, 40)
	panel.add_child(glyph)
	if IconUtils.PixelSprite.enabled:
		var icon := TextureRect.new()
		icon.texture = IconUtils.get_ui_icon(svc["icon"])
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		IconUtils.place_icon(icon, Rect2(glyph.position, glyph.size), 32.0)
		panel.add_child(icon)
		glyph.hide()


# ── 헬퍼 ──────────────────────────────────────────────────
## 영웅 전용 유물 표시 — 예: "— 초원의 정복자 전용 —".
## 전에는 영웅 ID를 대문자로 바꿔 써서 모든 언어에서 'GENGHIS_KHAN ONLY'처럼 밑줄까지 보였다(2026-12-21).
## 실존 인물의 이름은 쓰지 않고 별칭(hero.<id>.name)을 쓴다(2026-12-27 사용자 결정).
## tests/test_shop_labels.gd가 13개 언어 폭을 잰다.
static func hero_only_text(hero_id: String) -> String:
	var fmt := String(TranslationServer.translate("ui.shop.hero_only"))
	var who := String(TranslationServer.translate("hero.%s.name" % hero_id))
	return "— " + (fmt % who) + " —"


static func hero_only_width(lbl: Label) -> float:
	return lbl.get_theme_font("font").get_string_size(
			lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")
	).x


func _hero_color(hero_id: String) -> Color:
	match hero_id:
		"napoleon":
			return Color("#c9a84c")
		"cleopatra":
			return Color("#f0d870")
		"yi_sun_sin":
			return Color("#4cb870")
		"joan_of_arc":
			return Color("#ebe3d2")
		"genghis_khan":
			return Color("#d94a50")
		"musashi":
			return Color("#d8cfb9")
	return SacredPalette.BRASS_700


# ── 구매 콜백 ─────────────────────────────────────────────
func _on_buy_card(card: Resource, btn: Button, price: int) -> void:
	if not GameManager.spend_gold(price):
		return
	DeckManager.add_card_to_deck(card)
	btn.disabled = true
	btn.text = tr("ui.shop.btn_purchased")
	_affordable_btns.erase(btn)
	_refresh_gold_label()
	_refresh_upgrade_btn()


func _on_buy_relic(relic: Resource, btn: Button, price: int) -> void:
	if not GameManager.spend_gold(price):
		return
	GameManager.add_relic(relic)
	btn.disabled = true
	btn.text = tr("ui.shop.btn_purchased")
	_affordable_btns.erase(btn)
	_refresh_gold_label()


func _on_heal(amount: int, price: int) -> void:
	if not GameManager.spend_gold(price):
		return
	for hero in TeamManager.heroes:
		TeamManager.heal(hero.hero_id, amount)
	_refresh_gold_label()


# ── 카드 제거 패널 ────────────────────────────────────────
func _open_removal(price: int) -> void:
	var deck: Array = DeckManager.get_full_deck()
	if deck.is_empty():
		return
	var overlay := CardChoiceOverlay.new()
	add_child(overlay)
	overlay.confirmed.connect(func(card: Resource) -> void:
		if not GameManager.spend_gold(price):
			return
		_card_removed = true
		DeckManager.remove_from_deck(card)
		_refresh_gold_label()
		_refresh_upgrade_btn()
	)
	overlay.open(deck, {
		"cancelable": true,
		"title_text": tr("ui.shop.remove_prompt") % price,
		"confirm_text": tr("ui.shop.btn_confirm_remove"),
	})


func _refresh_gold_label() -> void:
	var lbl := get_node_or_null("GoldLabel")
	if lbl:
		IconUtils.set_gold_text(lbl, GameManager.gold)
	_refresh_affordable_btns()


func _refresh_upgrade_btn() -> void:
	if not is_instance_valid(_upgrade_btn_ref):
		return
	var can := not DeckManager.get_first_hero_upgradeable_cards().is_empty()
	if _affordable_btns.has(_upgrade_btn_ref):
		_affordable_btns[_upgrade_btn_ref]["extra"] = not can
	var was_disabled: bool = _upgrade_btn_ref.disabled
	_refresh_affordable_btns()
	if was_disabled and not _upgrade_btn_ref.disabled:
		SacredTheme.animate_button(_upgrade_btn_ref)


# ── 카드 강화 패널 ────────────────────────────────────────
func _show_upgrade_panel(price: int) -> void:
	if _upgrade_overlay:
		_upgrade_overlay.close()
		return
	var upgradeable := DeckManager.get_upgradeable_cards()
	if upgradeable.is_empty():
		return
	_upgrade_overlay = CardChoiceOverlay.new()
	add_child(_upgrade_overlay)
	_upgrade_overlay.closing.connect(func() -> void: _upgrade_overlay = null)
	_upgrade_overlay.confirmed.connect(_on_confirm_upgrade.bind(price))
	_upgrade_overlay.open(upgradeable, {
		"title_text": tr("ui.shop.upgrade_prompt") % price,
		"confirm_text": tr("ui.shop.btn_confirm_upgrade"),
		"wheel_after_hover": true,
	})


func _on_confirm_upgrade(card: Resource, price: int) -> void:
	if not GameManager.spend_gold(price):
		return
	GameManager.upgrade_card(card)
	_refresh_gold_label()
	if is_instance_valid(_upgrade_btn_ref):
		_upgrade_btn_ref.disabled = DeckManager.get_first_hero_upgradeable_cards().is_empty()


func _on_exit() -> void:
	GameManager.complete_shop()
